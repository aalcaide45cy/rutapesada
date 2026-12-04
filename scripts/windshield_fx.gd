class_name WindshieldFx
extends Control
## Gotas de lluvia en "la luna" (pantalla) que el limpiaparabrisas barre.

var env: WorldEnv
var sys: TruckSystems
var drops: Array = []     # [pos, radio, alfa]
var wiper_t := 0.0
var wiper_angle := -1.0   # -1 = parado
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)

func _process(delta: float) -> void:
	if env == null:
		return
	if env.rain > 0.05 and drops.size() < 260:
		var n := int(env.rain * 40.0 * delta + _rng.randf())
		for i in n:
			drops.append([Vector2(_rng.randf_range(0, size.x), _rng.randf_range(0, 470)), _rng.randf_range(2.0, 6.0), _rng.randf_range(0.25, 0.5)])
	# Limpiaparabrisas: intermitente cada 3 s, rápido cada 0,9 s
	if sys and sys.wipers > 0:
		wiper_t += delta
		var period := 3.0 if sys.wipers == 1 else 0.9
		if wiper_t >= period:
			wiper_t = 0.0
			wiper_angle = 0.0
	if wiper_angle >= 0.0:
		wiper_angle += delta * 2.6
		var sweep_x := size.x * sin(clampf(wiper_angle, 0.0, PI))
		var keep := []
		for d in drops:
			if absf(d[0].x - sweep_x) > 70.0:
				keep.append(d)
		drops = keep
		if wiper_angle >= PI:
			wiper_angle = -1.0
	# Se escurren poco a poco
	for d in drops:
		d[0].y += delta * 6.0 * d[1]
	drops = drops.filter(func(d): return d[0].y < 490.0)
	if env.rain < 0.05 and drops.size() > 0 and _rng.randf() < delta * 3.0:
		drops.pop_front()
	queue_redraw()

func _draw() -> void:
	for d in drops:
		draw_circle(d[0], d[1], Color(0.85, 0.9, 1.0, d[2]))
		draw_circle(d[0] + Vector2(-d[1] * 0.3, -d[1] * 0.3), d[1] * 0.35, Color(1, 1, 1, d[2] * 0.9))
	if wiper_angle >= 0.0:
		var x := size.x * sin(clampf(wiper_angle, 0.0, PI))
		draw_line(Vector2(x - 30, 0), Vector2(x + 10, 520), Color(0.05, 0.05, 0.05, 0.85), 7)
