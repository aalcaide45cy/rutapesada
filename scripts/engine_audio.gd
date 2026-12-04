class_name EngineAudio
extends Node
## Sonido de motor diésel sintetizado en tiempo real (sin archivos de audio).
## Modelo: cada explosión de cilindro (6 cilindros, 4 tiempos) es un impulso corto que
## excita varios resonadores (escape, bloque motor, traqueteo mecánico). Así suena a
## "brrrum" grave y no a pitido. Encima: aspiración/turbo suaves, freno de aire y cambio.

const RATE := 22050.0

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
var rpm := 650.0
var engine_load := 0.0
var volume := 0.8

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
var _turbo := 0.0
var _turbo_phase := 0.0
var _hiss := 0.0
var _clunk := 0.0
var _clunk_t := 0.0
var _smooth_rpm := 650.0
var _smooth_load := 0.0
var _rng := RandomNumberGenerator.new()
const CYL_GAIN := [1.0, 0.86, 0.95, 0.9, 1.04, 0.88]   # pequeñas diferencias entre cilindros

func _init() -> void:
	_out_lp.lowpass(2200.0, 0.7)
	_hiss_bp.bandpass(3500.0, 0.8)
	_update_filters()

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

func air_hiss(strength := 1.0) -> void:
	_hiss = strength

## Zumbador de aviso (baja presión de aire)
var warning := false
var _buzz_phase := 0.0
var _buzz_t := 0.0

func gear_clunk() -> void:
	_clunk = 1.0
	_clunk_t = 0.0

func _update_filters() -> void:
	var r := _smooth_rpm
	_exhaust.bandpass(70.0 + r * 0.02, 1.4)          # retumbe del escape
	_block.bandpass(260.0 + r * 0.08, 1.6)           # cuerpo del motor
	_mid.bandpass(520.0 + r * 0.12, 1.4)             # "garganta" del escape
	_clatter.bandpass(1100.0 + r * 0.2, 1.8)         # traqueteo de inyección diésel
	_intake.lowpass(400.0 + r * 0.35, 0.8)           # aspiración

func _process(delta: float) -> void:
	if playback == null:
		return
	fill(playback.get_frames_available(), delta)

func fill(n: int, delta: float) -> PackedVector2Array:
	_smooth_rpm = lerpf(_smooth_rpm, rpm, clampf(delta * 12.0, 0.0, 1.0))
	_smooth_load = lerpf(_smooth_load, engine_load, clampf(delta * 6.0, 0.0, 1.0))
	_update_filters()
	_turbo = lerpf(_turbo, _smooth_load * clampf((_smooth_rpm - 1000.0) / 1300.0, 0.0, 1.0), clampf(delta * 1.5, 0.0, 1.0))
	var fire_hz := _smooth_rpm / 60.0 * 3.0
	var ld := _smooth_load
	var decay := exp(-1.0 / (RATE * lerpf(0.004, 0.0025, ld)))
	var out_buf := PackedVector2Array()
	var push := playback != null
	if not push:
		out_buf.resize(n)
	for i in n:
		_phase += fire_hz / RATE
		if _phase >= 1.0:
			_phase -= 1.0
			_cyl = (_cyl + 1) % 6
			_env = CYL_GAIN[_cyl] * (0.9 + _rng.randf() * 0.2) * (0.45 + 0.55 * ld)
		var noise := _rng.randf_range(-1.0, 1.0)
		var exc := _env * (0.7 + 0.3 * noise)
		_env *= decay
		var s := _exhaust.process(exc) * 2.2
		s += _block.process(exc) * 2.6
		s += _mid.process(exc) * (1.2 + 1.0 * ld)
		s += _clatter.process(exc * noise) * (0.5 + 0.8 * ld)
		s += _intake.process(noise) * (0.02 + 0.06 * ld)
		# Turbo: silbido suave
		_turbo_phase += (1800.0 + _smooth_rpm * 1.1) / RATE
		_turbo_phase -= floorf(_turbo_phase)
		s += sin(_turbo_phase * TAU) * _turbo * 0.02
		# Freno de aire
		if _hiss > 0.002:
			s += _hiss_bp.process(noise) * _hiss * 0.5
			_hiss *= 0.99988
		# Golpe de cambio
		if _clunk > 0.002:
			_clunk_t += 1.0 / RATE
			s += sin(TAU * 90.0 * _clunk_t) * _clunk * 0.25
			_clunk *= 0.9993
		var o := _out_lp.process(tanh(s * 0.9)) * volume
		if warning:
			_buzz_t += 1.0 / RATE
			if fmod(_buzz_t, 0.5) < 0.25:
				_buzz_phase += 880.0 / RATE
				_buzz_phase -= floorf(_buzz_phase)
				o += (0.06 if _buzz_phase < 0.5 else -0.06) * volume
		if push:
			playback.push_frame(Vector2(o, o))
		else:
			out_buf[i] = Vector2(o, o)
	return out_buf
