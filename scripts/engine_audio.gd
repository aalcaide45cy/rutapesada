class_name EngineAudio
extends Node
## Sonido sintetizado en tiempo real (sin archivos de audio, todo original).
##
## Motor diésel de 6 cilindros en línea, 4 tiempos: cada explosión es un pulso de presión que
## pasa por el escape (tubo + silencioso), el bloque y el traqueteo de los inyectores.
## Todo sale del estado real de la simulación:
##  - RPM → frecuencia de las explosiones (3 por vuelta) y resonancias.
##  - Carga (+ tirando / − reteniendo) → fuerza de las explosiones y ronquido; sin gasóleo
##    (retención) solo se oyen compresión y mecánica.
##  - Presión de turbo → silbido y soplido; al soltar con presión, "flutter" del compresor.
##  - Freno de escape → ronquido áspero con contrapresión.
##  - Velocidad y marcha → zumbido de la caja, rodadura y viento.
##  - Suspensión → golpes secos y traqueteo del chasis en los baches.
##  - Compresor de aire, motor de arranque, cambio neumático, freno de aire, claxon, bocina,
##    intermitente, lluvia y zumbador.
##
## Latencia baja: solo ~60 ms de audio en cola, y RPM/carga se interpolan muestra a muestra.

const RATE := 22050.0
const TARGET_LATENCY := 0.06

class Biquad:
	var b0 := 0.0
	var b1 := 0.0
	var b2 := 0.0
	var a1 := 0.0
	var a2 := 0.0
	var z1 := 0.0
	var z2 := 0.0
	func bandpass(f: float, q: float) -> void:
		var w := TAU * clampf(f, 20.0, RATE * 0.45) / RATE
		var alpha := sin(w) / (2.0 * q)
		var a0 := 1.0 + alpha
		b0 = alpha / a0
		b1 = 0.0
		b2 = -alpha / a0
		a1 = -2.0 * cos(w) / a0
		a2 = (1.0 - alpha) / a0
	func lowpass(f: float, q: float) -> void:
		var w := TAU * clampf(f, 20.0, RATE * 0.45) / RATE
		var alpha := sin(w) / (2.0 * q)
		var a0 := 1.0 + alpha
		var c := cos(w)
		b0 = (1.0 - c) * 0.5 / a0
		b1 = (1.0 - c) / a0
		b2 = b0
		a1 = -2.0 * c / a0
		a2 = (1.0 - alpha) / a0
	func highpass(f: float, q: float) -> void:
		var w := TAU * clampf(f, 20.0, RATE * 0.45) / RATE
		var alpha := sin(w) / (2.0 * q)
		var a0 := 1.0 + alpha
		var c := cos(w)
		b0 = (1.0 + c) * 0.5 / a0
		b1 = -(1.0 + c) / a0
		b2 = b0
		a1 = -2.0 * c / a0
		a2 = (1.0 - alpha) / a0
	func process(x: float) -> float:
		var y := b0 * x + z1
		z1 = b1 * x - a1 * y + z2
		z2 = b2 * x - a2 * y
		return y

## Tres salidas, cada una en su bus de sonido (Opciones → Sonido):
##  player     → bus "Motor"    (combustión, turbo, caja, motor de arranque)
##  player_fx  → bus "Efectos"  (aire, frenos, cambio, golpes, claxon, bocina, intermitente, zumbador)
##  player_amb → bus "Ambiente" (rodadura, viento, lluvia)
var player: AudioStreamPlayer
var player_fx: AudioStreamPlayer
var player_amb: AudioStreamPlayer
var playback: AudioStreamGeneratorPlayback
var playback_fx: AudioStreamGeneratorPlayback
var playback_amb: AudioStreamGeneratorPlayback
var buffer_frames := 0

# ---- Entradas (las pone main.gd cada paso de física)
var rpm := 0.0
var engine_load := 0.0         # compatibilidad (0..1)
var load_signal := 0.0         # -1..1: + tirando, − reteniendo
var boost := 0.0               # 0..1
var exhaust_brake := false
var retarder_on := false
var speed_kmh := 0.0
var gear_ratio := 0.0          # relación de la marcha engranada (0 = punto muerto / embrague abierto)
var bump := 0.0                # 0..1 golpe de suspensión
var scrape := 0.0              # 0..1 bajos rozando (chirrido metálico)
var compressor := false
var running := false
var cranking := false
var horn := false
var air_horn := false
var rain := 0.0
var warning := false
var volume := 0.8

# ---- Estado interno
var _rpm_prev := 0.0
var _load_prev := 0.0
var _boost_s := 0.0
var _boost_prev := 0.0
var _phase := 0.0
var _cyl := 0
var _env := 0.0                # envolvente del pulso de combustión
var _tick := 0.0               # golpe del inyector
var _flow := 0.0               # caudal de gases (envolvente lenta)
var _jitter := 0.0
var _crank_phase := 0.0        # para el compresor de aire (1 por vuelta)
var _comp_env := 0.0
var _exhaust := Biquad.new()
var _pipe := Biquad.new()
var _growl := Biquad.new()
var _muffler := Biquad.new()
var _block := Biquad.new()
var _body := Biquad.new()        # cuerpo del escape (~150 Hz): lo que da peso al ralentí en altavoces normales
var _lope := 1.0                 # irregularidad de cada ciclo (2 vueltas): el "borboteo" de un diésel grande
var _clatter := Biquad.new()
var _roar := Biquad.new()
var _intake := Biquad.new()
var _jake := Biquad.new()
var _turbo_bp := Biquad.new()
var _road := Biquad.new()
var _wind := Biquad.new()
var _thud := Biquad.new()
var _scrape_bp := Biquad.new()
var _scrape_lo := Biquad.new()
var _comp_bp := Biquad.new()
var _out_lp := Biquad.new()
var _dc := Biquad.new()
var _fx_lp := Biquad.new()
var _fx_dc := Biquad.new()
var _amb_lp := Biquad.new()
var _amb_dc := Biquad.new()
var _hiss_bp := Biquad.new()
var _rain_lp := Biquad.new()
var _turbo_phase := 0.0
var _whine_phase := 0.0
var _flutter := 0.0
var _flutter_t := 0.0
var _hiss := 0.0
var _shift_air := 0.0
var _clunk := 0.0
var _clunk_t := 0.0
var _click := 0.0
var _bump_env := 0.0
var _rattle := 0.0
var _starter_phase := 0.0
var _horn_p := [0.0, 0.0]
var _air_p := [0.0, 0.0, 0.0]
var _horn_env := 0.0
var _air_env := 0.0
var _buzz_t := 0.0
var _buzz_phase := 0.0
var _rng := RandomNumberGenerator.new()
## Pequeñas diferencias entre cilindros (orden de encendido 1-5-3-6-2-4): dan el "latido" del 6 en línea
const CYL_GAIN := [1.0, 0.9, 0.97, 0.86, 1.05, 0.93]

func _init() -> void:
	_out_lp.lowpass(4200.0, 0.6)
	_dc.highpass(28.0, 0.7)
	_fx_lp.lowpass(7500.0, 0.6)
	_fx_dc.highpass(28.0, 0.7)
	_amb_lp.lowpass(6000.0, 0.6)
	_amb_dc.highpass(28.0, 0.7)
	_hiss_bp.bandpass(3800.0, 0.9)
	_rain_lp.lowpass(1800.0, 0.6)
	_wind.bandpass(1400.0, 0.5)
	_thud.bandpass(70.0, 2.0)
	_scrape_bp.bandpass(3200.0, 1.3)
	_scrape_lo.bandpass(420.0, 1.8)
	_comp_bp.bandpass(110.0, 2.5)
	_update_filters(600.0, 0.0)

func _make_player(bus: String) -> AudioStreamPlayer:
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = RATE
	gen.buffer_length = 0.1
	buffer_frames = int(RATE * gen.buffer_length)
	var p := AudioStreamPlayer.new()
	p.stream = gen
	p.volume_db = 2.0
	p.bus = bus if AudioServer.get_bus_index(bus) >= 0 else "Master"
	add_child(p)
	p.play()
	return p

func _ready() -> void:
	player = _make_player(Settings.BUS_ENGINE)
	player_fx = _make_player(Settings.BUS_SFX)
	player_amb = _make_player(Settings.BUS_AMBIENT)
	playback = player.get_stream_playback()
	playback_fx = player_fx.get_stream_playback()
	playback_amb = player_amb.get_stream_playback()

func air_hiss(strength := 1.0) -> void:
	_hiss = maxf(_hiss, strength)

## Cambio de la caja automatizada: actuador neumático ("tchk") y engrane.
func gear_shift() -> void:
	_shift_air = 0.6
	_clunk = 0.45
	_clunk_t = 0.0

## Golpe metálico (enganche de la quinta rueda).
func gear_clunk() -> void:
	_clunk = 1.0
	_clunk_t = 0.0

## Campanilla de dos notas: caja entregada / dinero cobrado.
var _chime := 0.0
var _chime_t := 0.0
func chime() -> void:
	_chime = 1.0
	_chime_t = 0.0

func click() -> void:
	_click = 1.0

func _update_filters(r: float, ld: float) -> void:
	var pull := maxf(ld, 0.0)
	# Diésel grande: las resonancias del escape y del bloque son casi FIJAS (lo que cambia con las
	# vueltas es el ritmo de los golpes). Si los filtros "suben" con las rpm suena a moto acelerando.
	_exhaust.bandpass(42.0 + r * 0.012, 1.4)                 # retumbe grave del tubo de escape
	_pipe.bandpass(105.0 + r * 0.02, 1.1)                    # "chug" del tubo (se oye en altavoces pequeños)
	_growl.bandpass(190.0 + r * 0.02, 0.8)                   # cuerpo del escape, ancho y ruidoso
	_muffler.lowpass(230.0 + r * 0.05 + pull * 140.0, 0.8)   # silencioso: se abre algo con la carga
	_block.bandpass(430.0, 1.2)                              # bloque y culata (fijo)
	_body.bandpass(150.0 + r * 0.015, 0.9)                   # cuerpo grave del escape
	_clatter.bandpass(1050.0 + r * 0.12, 1.4)                # golpeteo de combustión del diésel (sordo)
	_roar.lowpass(260.0 + r * 0.08 + pull * 220.0, 0.7)      # caudal de gases (ronquido)
	_intake.bandpass(750.0 + r * 0.12, 0.8)                  # admisión
	_jake.bandpass(180.0 + r * 0.12, 1.4)                    # freno de escape (contrapresión)
	_turbo_bp.bandpass(1800.0 + _boost_s * 2200.0, 2.5)      # soplido del turbo
	_road.lowpass(140.0 + speed_kmh * 3.0, 0.8)              # rodadura

func _process(delta: float) -> void:
	if playback == null:
		return
	var avail := mini(playback.get_frames_available(), mini(playback_fx.get_frames_available(), playback_amb.get_frames_available()))
	var queued := buffer_frames - avail
	var want := int(RATE * TARGET_LATENCY) - queued
	if want > 0:
		fill(mini(want, avail), delta)

func fill(n: int, delta: float) -> PackedVector2Array:
	var out_buf := PackedVector2Array()
	var push := playback != null
	if not push:
		out_buf.resize(n)
	if n <= 0:
		return out_buf
	var r_target := rpm if (running or cranking or rpm > 30.0) else 0.0
	var ld_target := load_signal if running else 0.0
	_boost_s = lerpf(_boost_s, boost if running else 0.0, clampf(delta * 6.0, 0.0, 1.0))
	# Al soltar el gas con el turbo soplando: flutter del compresor
	if _boost_prev > 0.55 and ld_target < 0.1 and _load_prev > 0.4:
		_flutter = _boost_prev
		_flutter_t = 0.0
	_boost_prev = _boost_s
	_update_filters(maxf(r_target, 200.0), ld_target)
	var spd := speed_kmh
	var road_amp := clampf(spd / 90.0, 0.0, 1.0)
	var wind_amp := clampf(spd / 100.0, 0.0, 1.0)
	wind_amp *= wind_amp
	var whine_amp := 0.0
	if gear_ratio != 0.0 and running:
		whine_amp = clampf(absf(gear_ratio) / 8.0, 0.15, 1.0) * clampf(spd / 25.0, 0.0, 1.0) * 0.012
	var bump_in := bump
	if bump_in > _bump_env + 0.15:
		_bump_env = bump_in
		_rattle = maxf(_rattle, bump_in)
	var horn_target := 1.0 if horn else 0.0
	var air_target := 1.0 if air_horn else 0.0
	for i in n:
		var t := float(i) / n
		var r := lerpf(_rpm_prev, r_target, t)
		var ld := lerpf(_load_prev, ld_target, t)
		var pull := maxf(ld, 0.0)
		var drag := maxf(-ld, 0.0)
		var noise := _rng.randf_range(-1.0, 1.0)
		var s := 0.0          # motor
		var fx := 0.0         # efectos
		var amb := 0.0        # ambiente
		if r > 40.0:
			var fire_hz := r / 20.0               # 6 cilindros / 2 vueltas = 3 explosiones por vuelta
			_phase += fire_hz * (1.0 + _jitter) / RATE
			_crank_phase += r / 60.0 / RATE
			if _crank_phase >= 1.0:
				_crank_phase -= 1.0
				if compressor and running:
					_comp_env = 1.0
			if _phase >= 1.0:
				_phase -= 1.0
				_cyl = (_cyl + 1) % 6
				if _cyl == 0:                       # cada ciclo completo, el ralentí "respira" un poco distinto
					_lope = 1.0 + _rng.randf_range(-0.12, 0.12) * clampf((1100.0 - r) / 500.0, 0.0, 1.0)
				_jitter = _rng.randf_range(-0.025, 0.025) * (1.4 if r < 800.0 else 0.7)
				var strength: float
				if running:
					# Con gasóleo: explosión. Reteniendo: casi solo compresión.
					strength = 0.42 + 0.58 * pull - 0.22 * drag
				else:
					strength = 0.3                  # arrastre con el motor de arranque / parando
				_env = CYL_GAIN[_cyl] * _lope * (0.92 + _rng.randf() * 0.16) * maxf(strength, 0.12)
				_tick = (1.0 - pull * 0.55) * (1.0 if running else 0.25) * (0.55 if r < 800.0 else 0.8)
			# Pulso de presión: subida rápida, caída exponencial (más larga con carga)
			# Pulso ancho y blando (cilindrada grande, escape largo con silencioso)
			var exc := _env * (0.8 + 0.2 * noise)
			_env *= 0.9978 - pull * 0.0008
			_flow = lerpf(_flow, _env, 0.004)
			# Al ralentí, más cuerpo y armónicos en 60-300 Hz (en altavoces de PC el retumbe de 30-60 Hz
			# no se oye y, si solo quedan los golpes de medios, suena a ciclomotor)
			var idle_k := clampf((1150.0 - r) / 550.0, 0.0, 1.0) * (1.0 - pull)
			var ex := _exhaust.process(exc) * (2.2 + 1.2 * pull) * (1.0 - 0.35 * idle_k)
			ex += _pipe.process(exc) * (2.0 + 1.4 * pull + 1.2 * idle_k)
			ex += _body.process(exc) * (1.2 + 0.8 * pull + 2.2 * idle_k)
			var e := _muffler.process(ex) * 1.3
			e += sin(_phase * TAU) * _env * (0.12 + 0.1 * pull)        # fundamental del encendido
			# Armónicos del encendido (2º a 8º): un rumor tonal grave, como un 6 en línea de 13 litros
			var hm := 0.0
			for k in range(2, 9):
				hm += sin(_phase * TAU * k + k * 0.7) / k
			e += hm * _env * (0.05 + 0.16 * idle_k)
			# Medios ruidosos (no tonales): el soplido del escape y el bloque
			e += _growl.process(noise * _env) * (0.5 + 1.0 * pull)
			e += _block.process(noise * _env) * (0.18 + 0.18 * pull)
			e += _clatter.process(_tick * noise) * 0.2
			_tick *= 0.9
			e += _roar.process(noise * _flow) * (0.5 + 2.2 * pull)
			e += _intake.process(noise) * (0.004 + 0.018 * pull) * clampf(r / 1500.0, 0.3, 1.4)
			if exhaust_brake and drag > 0.05:
				e += _jake.process(noise * (0.35 + _env * 2.5)) * drag * 1.6
			s += e * 0.8
		# Compresor de aire: un golpecito por vuelta mientras carga
		if _comp_env > 0.001:
			fx += _comp_bp.process(_comp_env * noise * 0.2) * 1.5
			_comp_env *= 0.995
		# Motor de arranque: piñón y motor eléctrico
		if cranking:
			_starter_phase += 82.0 / RATE
			_starter_phase -= floorf(_starter_phase)
			var st := sin(_starter_phase * TAU) * 0.5 + sin(_starter_phase * TAU * 3.0) * 0.25 + sin(_starter_phase * TAU * 11.0) * 0.08
			s += st * 0.09 + noise * 0.015
		# Turbo: silbido (frecuencia según presión) + soplido
		if _boost_s > 0.01:
			_turbo_phase += (2600.0 + _boost_s * 4200.0) / RATE
			_turbo_phase -= floorf(_turbo_phase)
			s += sin(_turbo_phase * TAU) * _boost_s * _boost_s * 0.018
			s += _turbo_bp.process(noise) * _boost_s * (0.025 + 0.05 * pull)
		if _flutter > 0.01:
			_flutter_t += 1.0 / RATE
			var am := 0.5 + 0.5 * sin(_flutter_t * TAU * 19.0)
			s += _turbo_bp.process(noise) * _flutter * am * 0.18
			_flutter *= 0.99985
		# Zumbido de la caja (dientes de engranaje)
		if whine_amp > 0.0:
			_whine_phase += r * 0.38 / RATE
			_whine_phase -= floorf(_whine_phase)
			s += sin(_whine_phase * TAU) * whine_amp * (0.6 + 0.8 * drag)
		# Rodadura y viento
		if road_amp > 0.0:
			amb += _road.process(noise) * road_amp * 0.09
			amb += _wind.process(noise) * wind_amp * 0.05
		# Baches: golpe sordo + traqueteo metálico del chasis y el remolque
		if _bump_env > 0.01:
			fx += _thud.process(noise * _bump_env) * 2.0
			_bump_env *= 0.9992
		if _rattle > 0.01:
			if _rng.randf() < 0.004 * _rattle:
				_click = maxf(_click, 0.35 * _rattle)
			_rattle *= 0.99975
		var o := tanh(s * 1.1) * 0.9
		var e_out := o
		o = fx
		# Bajos rozando: chirrido metálico con chasquidos
		if scrape > 0.01:
			var crack := 1.0 if _rng.randf() < 0.002 else 0.0
			o += (_scrape_bp.process(noise) * 0.5 + _scrape_lo.process(noise) * 0.7 + crack * noise) * scrape * 0.35
		# Freno de aire
		if _hiss > 0.002:
			o += _hiss_bp.process(noise) * _hiss * 0.45
			_hiss *= 0.99986
		if _shift_air > 0.002:
			o += _hiss_bp.process(noise) * _shift_air * 0.18
			_shift_air *= 0.9993
		# Golpe metálico
		if _clunk > 0.002:
			_clunk_t += 1.0 / RATE
			o += (sin(TAU * 95.0 * _clunk_t) + 0.4 * sin(TAU * 410.0 * _clunk_t)) * _clunk * 0.18
			_clunk *= 0.9991
		if _chime > 0.002:
			_chime_t += 1.0 / RATE
			var f := 1318.5 if _chime_t > 0.09 else 987.8
			o += (sin(TAU * f * _chime_t) + 0.3 * sin(TAU * f * 2.0 * _chime_t)) * _chime * 0.1
			_chime *= 0.99975
		# Relé del intermitente / clics
		if _click > 0.002:
			o += noise * _click * 0.14
			_click *= 0.985
		# Claxon eléctrico (dos tonos)
		_horn_env = move_toward(_horn_env, horn_target, 1.0 / (RATE * 0.02))
		if _horn_env > 0.001:
			for k in 2:
				_horn_p[k] += [415.0, 520.0][k] / RATE
				_horn_p[k] -= floorf(_horn_p[k])
				o += (0.07 if _horn_p[k] < 0.5 else -0.07) * _horn_env
		# Bocina de aire (acorde grave)
		_air_env = move_toward(_air_env, air_target, 1.0 / (RATE * (0.12 if air_horn else 0.08)))
		if _air_env > 0.001:
			for k in 3:
				_air_p[k] += [185.0, 233.0, 277.0][k] / RATE
				_air_p[k] -= floorf(_air_p[k])
				o += (_air_p[k] * 2.0 - 1.0) * 0.07 * _air_env
		# Lluvia
		if rain > 0.01:
			amb += _rain_lp.process(noise) * rain * 0.22
		# Zumbador de aviso
		if warning:
			_buzz_t += 1.0 / RATE
			if fmod(_buzz_t, 0.5) < 0.25:
				_buzz_phase += 880.0 / RATE
				_buzz_phase -= floorf(_buzz_phase)
				o += 0.022 if _buzz_phase < 0.5 else -0.022
		var oe := clampf(_dc.process(_out_lp.process(e_out)) * volume, -1.0, 1.0)
		var of := clampf(_fx_dc.process(_fx_lp.process(o)) * volume, -1.0, 1.0)
		var oa := clampf(_amb_dc.process(_amb_lp.process(amb)) * volume, -1.0, 1.0)
		if push:
			playback.push_frame(Vector2(oe, oe))
			playback_fx.push_frame(Vector2(of, of))
			playback_amb.push_frame(Vector2(oa, oa))
		else:
			var m := clampf(oe + of + oa, -1.0, 1.0)
			out_buf[i] = Vector2(m, m)
	_rpm_prev = r_target
	_load_prev = ld_target
	return out_buf
