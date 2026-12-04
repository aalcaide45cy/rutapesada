class_name WorldEnv
extends Node2D
## Reloj del juego, ciclo de día y noche (oscurece la escena), cielo y lluvia.
## 1 segundo real = 1 minuto de juego: un día completo dura 24 minutos.

const MIN_PER_SEC := 1.0
const DAY_SKY := Color(0.56, 0.76, 0.93)
const NIGHT_SKY := Color(0.03, 0.04, 0.1)
const DUSK_SKY := Color(0.95, 0.55, 0.35)

var clock_min := 8.0 * 60.0
var rain := 0.0                     # intensidad actual 0..1
var rain_target := 0.0
var wetness := 0.0                  # el asfalto tarda en secarse
var daylight := 1.0
var cam: Camera2D
var modulate_node: CanvasModulate
var rain_fx: CPUParticles2D
var _weather_timer := 60.0
var _rng := RandomNumberGenerator.new()

func setup(camera: Camera2D) -> void:
	cam = camera
	modulate_node = CanvasModulate.new()
	add_child(modulate_node)
	rain_fx = CPUParticles2D.new()
	rain_fx.amount = 700
	rain_fx.lifetime = 0.9
	rain_fx.local_coords = false
	rain_fx.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	rain_fx.emission_rect_extents = Vector2(1600, 10)
	rain_fx.direction = Vector2(-0.25, 1)
	rain_fx.spread = 3
	rain_fx.gravity = Vector2.ZERO
	rain_fx.initial_velocity_min = 1500
	rain_fx.initial_velocity_max = 1900
	var img := Image.create(2, 22, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.8, 0.85, 1.0, 0.55))
	rain_fx.texture = ImageTexture.create_from_image(img)
	rain_fx.particle_flag_align_y = true
	rain_fx.emitting = false
	rain_fx.z_index = 30
	add_child(rain_fx)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hora="):
			clock_min = float(a.substr(7)) * 60.0
		if a == "--lluvia":
			rain_target = 1.0
			rain = 1.0
			_weather_timer = 9999.0

func time_text() -> String:
	var m := int(clock_min) % 1440
	return "%02d:%02d" % [m / 60, m % 60]

func ambient_c() -> float:
	return lerpf(10.0, 24.0, daylight) - rain * 4.0

func is_dark() -> bool:
	return daylight < 0.55

func _process(delta: float) -> void:
	clock_min = fmod(clock_min + delta * MIN_PER_SEC, 1440.0)
	var h := clock_min / 60.0
	# Luz del día: amanece de 5:30 a 8:00 y anochece de 19:00 a 21:30
	if h < 5.5 or h > 21.5:
		daylight = 0.0
	elif h < 8.0:
		daylight = smoothstep(5.5, 8.0, h)
	elif h < 19.0:
		daylight = 1.0
	else:
		daylight = 1.0 - smoothstep(19.0, 21.5, h)
	var dusk := clampf(1.0 - absf(daylight - 0.5) * 2.0, 0.0, 1.0)   # máximo a media luz
	var dim := lerpf(1.0, 0.75, rain)
	var night_col := Color(0.16, 0.18, 0.32)
	var col := night_col.lerp(Color.WHITE, daylight).lerp(Color(1.0, 0.75, 0.6), dusk * 0.35) * dim
	col.a = 1.0
	modulate_node.color = col
	var sky := NIGHT_SKY.lerp(DAY_SKY, daylight).lerp(DUSK_SKY, dusk * 0.5).lerp(Color(0.45, 0.5, 0.55), rain * 0.6 * daylight)
	RenderingServer.set_default_clear_color(sky)
	# Tiempo: cada cierto rato puede empezar o parar de llover
	_weather_timer -= delta
	if _weather_timer <= 0.0:
		_weather_timer = _rng.randf_range(90.0, 200.0)
		rain_target = _rng.randf_range(0.4, 1.0) if _rng.randf() < 0.35 else 0.0
	rain = move_toward(rain, rain_target, delta * 0.08)
	wetness = move_toward(wetness, 1.0 if rain > 0.15 else 0.0, delta * (0.2 if rain > 0.15 else 0.01))
	rain_fx.emitting = rain > 0.05
	rain_fx.speed_scale = 0.8 + 0.4 * rain
	rain_fx.modulate.a = clampf(rain * 1.4, 0.0, 1.0)
	if cam:
		rain_fx.global_position = cam.global_position + Vector2(200, -900)
