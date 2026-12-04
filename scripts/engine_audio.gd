class_name EngineAudio
extends Node
## Sonido sintetizado en tiempo real (sin archivos de audio).
## Motor diésel de 6 cilindros: cada explosión es un impulso corto que excita varios
## resonadores (escape, bloque, garganta, traqueteo de inyección). Además: motor de arranque,
## turbo, freno de aire, golpe de cambio, claxon, bocina de aire, intermitente, lluvia y zumbador.
##
## Latencia baja: solo se mantienen ~45 ms de audio en cola y las RPM se interpolan muestra
## a muestra, así el sonido sigue a la aguja sin retraso.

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
		var w := TAU * f / RATE
		var alpha := sin(w) / (2.0 * q)
		var a0 := 1.0 + alpha
		b0 = alpha / a0
		b1 = 0.0
		b2 = -alpha / a0
		a1 = -2.0 * cos(w) / a0
		a2 = (1.0 - alpha) / a0
	func lowpass(f: float, q: float) -> void:
		var w := TAU * f / RATE
		var alpha := sin(w) / (2.0 * q)
		var a0 := 1.0 + alpha
		var c := cos(w)
		b0 = (1.0 - c) * 0.5 / a0
		b1 = (1.0 - c) / a0
		b2 = b0
		a1 = -2.0 * c / a0
		a2 = (1.0 - alpha) / a0
	func process(x: float) -> float:
		var y := b0 * x + z1
		z1 = b1 * x - a1 * y + z2
		z2 = b2 * x - a2 * y
		return y

var player: AudioStreamPlayer
var playback: AudioStreamGeneratorPlayback
var buffer_frames := 0

# Entradas (las pone main.gd cada fotograma)
var rpm := 0.0
var engine_load := 0.0
var running := false
var cranking := false
var horn := false
var air_horn := false
var rain := 0.0
var warning := false
var volume := 0.8

var _rpm_prev := 0.0
var _load_s := 0.0
var _phase := 0.0
var _cyl := 0
var _env := 0.0
var _exhaust := Biquad.new()
var _block := Biquad.new()
var _mid := Biquad.new()
var _clatter := Biquad.new()
var _intake := Biquad.new()
var _out_lp := Biquad.new()
var _hiss_bp := Biquad.new()
var _rain_lp := Biquad.new()
var _turbo := 0.0
var _turbo_phase := 0.0
var _hiss := 0.0
var _clunk := 0.0
var _clunk_t := 0.0
var _click := 0.0
var _starter_phase := 0.0
var _horn_p := [0.0, 0.0]
var _air_p := [0.0, 0.0, 0.0]
var _horn_env := 0.0
var _air_env := 0.0
var _buzz_t := 0.0
var _buzz_phase := 0.0
var _rng := RandomNumberGenerator.new()
const CYL_GAIN := [1.0, 0.86, 0.95, 0.9, 1.04, 0.88]   # pequeñas diferencias entre cilindros

func _init() -> void:
	_out_lp.lowpass(2400.0, 0.7)
	_hiss_bp.bandpass(3500.0, 0.8)
	_rain_lp.lowpass(1800.0, 0.6)
	_update_filters(650.0)

func _ready() -> void:
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = RATE
	gen.buffer_length = 0.1
	player = AudioStreamPlayer.new()
	player.stream = gen
	player.volume_db = 2.0
	add_child(player)
	player.play()
	playback = player.get_stream_playback()
	buffer_frames = int(RATE * gen.buffer_length)

func air_hiss(strength := 1.0) -> void:
	_hiss = maxf(_hiss, strength)

func gear_clunk() -> void:
	_clunk = 1.0
	_clunk_t = 0.0

func click() -> void:
	_click = 1.0

func _update_filters(r: float) -> void:
	_exhaust.bandpass(70.0 + r * 0.02, 1.4)          # retumbe del escape
	_block.bandpass(260.0 + r * 0.08, 1.6)           # cuerpo del motor
	_mid.bandpass(520.0 + r * 0.12, 1.4)             # "garganta" del escape
	_clatter.bandpass(1100.0 + r * 0.2, 1.8)         # traqueteo de inyección
	_intake.lowpass(400.0 + r * 0.35, 0.8)           # aspiración

func _process(delta: float) -> void:
	if playback == null:
		return
	# Solo rellenar hasta TARGET_LATENCY de audio en cola (menos retraso que llenar todo el búfer)
	var queued := buffer_frames - playback.get_frames_available()
	var want := int(RATE * TARGET_LATENCY) - queued
	if want > 0:
		fill(mini(want, playback.get_frames_available()), delta)

func fill(n: int, delta: float) -> PackedVector2Array:
	var out_buf := PackedVector2Array()
	var push := playback != null
	if not push:
		out_buf.resize(n)
	if n <= 0:
		return out_buf
	var r_target := rpm if (running or cranking) else 0.0
	_load_s = lerpf(_load_s, engine_load if running else 0.0, clampf(delta * 12.0, 0.0, 1.0))
	var ld := _load_s
	_update_filters(maxf(r_target, 300.0))
	_turbo = lerpf(_turbo, ld * clampf((r_target - 900.0) / 1100.0, 0.0, 1.0), clampf(delta * 2.0, 0.0, 1.0))
	var decay := exp(-1.0 / (RATE * lerpf(0.004, 0.0025, ld)))
	var horn_target := 1.0 if horn else 0.0
	var air_target := 1.0 if air_horn else 0.0
	for i in n:
		var t := float(i) / n
		var r := lerpf(_rpm_prev, r_target, t)       # interpolación muestra a muestra
		var noise := _rng.randf_range(-1.0, 1.0)
		var s := 0.0
		if r > 60.0:
			var fire_hz := r / 60.0 * 3.0               # 6 cilindros, 4 tiempos
			_phase += fire_hz / RATE
			if _phase >= 1.0:
				_phase -= 1.0
				_cyl = (_cyl + 1) % 6
				var strength := (0.45 + 0.55 * ld) if running else 0.35   # arrastre sin combustión
				_env = CYL_GAIN[_cyl] * (0.9 + _rng.randf() * 0.2) * strength
			var exc := _env * (0.7 + 0.3 * noise)
			_env *= decay
			s += _exhaust.process(exc) * 2.2
			s += _block.process(exc) * 2.6
			s += _mid.process(exc) * (1.2 + 1.0 * ld)
			s += _clatter.process(exc * noise) * (0.5 + 0.8 * ld) * (1.0 if running else 0.3)
			s += _intake.process(noise) * (0.02 + 0.06 * ld)
		# Motor de arranque (zumbido eléctrico)
		if cranking:
			_starter_phase += 95.0 / RATE
			_starter_phase -= floorf(_starter_phase)
			s += (_starter_phase * 2.0 - 1.0) * 0.12 + noise * 0.03
		# Turbo
		_turbo_phase += (1800.0 + r * 1.1) / RATE
		_turbo_phase -= floorf(_turbo_phase)
		s += sin(_turbo_phase * TAU) * _turbo * 0.02
		var o := tanh(s * 0.9)
		# Freno de aire
		if _hiss > 0.002:
			o += _hiss_bp.process(noise) * _hiss * 0.5
			_hiss *= 0.99988
		# Golpe de cambio
		if _clunk > 0.002:
			_clunk_t += 1.0 / RATE
			o += sin(TAU * 90.0 * _clunk_t) * _clunk * 0.25
			_clunk *= 0.9993
		# Clic del intermitente
		if _click > 0.002:
			o += noise * _click * 0.15
			_click *= 0.99
		# Claxon eléctrico (dos tonos)
		_horn_env = move_toward(_horn_env, horn_target, 1.0 / (RATE * 0.02))
		if _horn_env > 0.001:
			for k in 2:
				_horn_p[k] += [415.0, 520.0][k] / RATE
				_horn_p[k] -= floorf(_horn_p[k])
				o += (0.07 if _horn_p[k] < 0.5 else -0.07) * _horn_env
		# Bocina de aire (acorde grave de sierra)
		_air_env = move_toward(_air_env, air_target, 1.0 / (RATE * (0.12 if air_horn else 0.08)))
		if _air_env > 0.001:
			for k in 3:
				_air_p[k] += [185.0, 233.0, 277.0][k] / RATE
				_air_p[k] -= floorf(_air_p[k])
				o += (_air_p[k] * 2.0 - 1.0) * 0.07 * _air_env
		# Lluvia
		if rain > 0.01:
			o += _rain_lp.process(noise) * rain * 0.22
		# Zumbador de aviso
		if warning:
			_buzz_t += 1.0 / RATE
			if fmod(_buzz_t, 0.5) < 0.25:
				_buzz_phase += 880.0 / RATE
				_buzz_phase -= floorf(_buzz_phase)
				o += 0.05 if _buzz_phase < 0.5 else -0.05
		o = clampf(_out_lp.process(o) * volume, -1.0, 1.0)
		if push:
			playback.push_frame(Vector2(o, o))
		else:
			out_buf[i] = Vector2(o, o)
	_rpm_prev = r_target
	return out_buf
