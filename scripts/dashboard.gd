class_name Dashboard
extends Control
## Salpicadero inferior: manómetro doble de los calderines, cuentarrevoluciones con marcha,
## velocímetro, combustible, altura de suspensión y fila de testigos luminosos.

const W := 940.0
const H := 196.0
var truck: Truck
var fuel := 100.0
var fuel_max := 100.0
var hitched := true
var handbrake_req := false
var blink := 0.0

func _ready() -> void:
	size = Vector2(W, H)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(delta: float) -> void:
	blink += delta
	queue_redraw()

func _font() -> Font:
	return ThemeDB.fallback_font

func _text(center: Vector2, t: String, sz: int, col: Color, w := 160.0) -> void:
	draw_string(_font(), center + Vector2(-w * 0.5, sz * 0.36), t, HORIZONTAL_ALIGNMENT_CENTER, w, sz, col)

func _gauge(c: Vector2, R: float, vmin: float, vmax: float, major: float, minor: float,
		red_from: float, red_to: float, label: String, fmt_div := 1.0, numbers := true) -> void:
	draw_circle(c, R + 6, Color(0.55, 0.57, 0.6))
	draw_circle(c, R + 3, Color(0.05, 0.05, 0.06))
	var a0 := deg_to_rad(135.0)
	var sweep := deg_to_rad(270.0)
	var ang := func(v: float) -> float: return a0 + sweep * clampf((v - vmin) / (vmax - vmin), 0.0, 1.0)
	if red_to > red_from:
		draw_arc(c, R - 5, ang.call(red_from), ang.call(red_to), 24, Color(0.9, 0.12, 0.1), 7)
	var v := vmin
	while v <= vmax + 0.001:
		var d := Vector2.from_angle(ang.call(v))
		var big := is_zero_approx(fmod(v - vmin + 0.0001, major)) or fmod(v - vmin + 0.0001, major) < 0.001
		draw_line(c + d * (R - (13.0 if big else 6.0)), c + d * R, Color.WHITE, 2.5 if big else 1.2)
		if big and numbers:
			var num := v / fmt_div
			_text(c + d * (R - 26), str(snappedf(num, 0.1)).trim_suffix(".0"), 15, Color.WHITE, 40)
		v += minor
	_text(c + Vector2(0, R * 0.62), label, 13, Color(0.75, 0.78, 0.8), R * 2)

func _needle(c: Vector2, R: float, vmin: float, vmax: float, value: float, col: Color, width := 4.0) -> void:
	var a := deg_to_rad(135.0) + deg_to_rad(270.0) * clampf((value - vmin) / (vmax - vmin), 0.0, 1.0)
	draw_line(c - Vector2.from_angle(a) * 10, c + Vector2.from_angle(a) * (R - 8), col, width)

func _light(r: Rect2, t: String, on: bool, col: Color) -> void:
	draw_rect(r, col if on else Color(0.13, 0.13, 0.15))
	draw_rect(r, Color(0.35, 0.35, 0.38), false, 1.5)
	_text(r.get_center(), t, 15, Color.WHITE if on else Color(0.42, 0.42, 0.45), r.size.x)

func _draw() -> void:
	if truck == null:
		return
	# Fondo
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.08, 0.08, 0.09, 0.88)
	bg.set_corner_radius_all(18)
	bg.border_color = Color(0.3, 0.3, 0.33)
	bg.set_border_width_all(2)
	draw_style_box(bg, Rect2(Vector2.ZERO, size))

	# ---- Testigos (fila superior)
	var air_lo := truck.air_min() < Truck.AIR_WARN
	var blink_on := fmod(blink, 0.6) < 0.35
	var lights := [
		["(P)", truck.spring_brake, Color(0.85, 0.1, 0.08)],
		["AIRE", air_lo and blink_on, Color(0.85, 0.1, 0.08)],
		["FRENO", truck.braking, Color(0.7, 0.2, 0.1)],
		["4x4" if truck.awd else "4x2", truck.awd, Color(0.15, 0.6, 0.25)],
		["LOW", truck.low_range, Color(0.9, 0.55, 0.05)],
		["AUTO" if truck.auto_gearbox else "MAN", true, Color(0.15, 0.4, 0.8)],
		["REMOLQUE", hitched, Color(0.15, 0.6, 0.25)],
		["RESERVA", fuel < fuel_max * 0.15, Color(0.9, 0.55, 0.05)],
	]
	var lw := (W - 30.0 - 7 * 6.0) / lights.size()
	for i in lights.size():
		_light(Rect2(Vector2(15 + i * (lw + 6.0), 10), Vector2(lw, 26)), lights[i][0], lights[i][1], lights[i][2])

	var gy := 118.0
	# ---- Manómetro doble de calderines (bar)
	var ca := Vector2(95, gy)
	_gauge(ca, 66, 0, 12, 2, 1, 0, Truck.AIR_WARN, "AIRE  bar")
	_needle(ca, 66, 0, 12, truck.air[0], Color(1, 0.3, 0.25))
	_needle(ca, 66, 0, 12, truck.air[1], Color(0.3, 0.95, 0.4), 3.0)
	draw_circle(ca, 6, Color(0.3, 0.3, 0.3))
	_text(ca + Vector2(0, 24), "%.1f  %.1f" % [truck.air[0], truck.air[1]], 13, Color(0.95, 0.95, 0.95), 90)

	# ---- Cuentarrevoluciones con marcha
	var ct := Vector2(300, gy)
	_gauge(ct, 72, 0, 3000, 500, 100, Truck.RED_RPM, 3000, "rpm x1000", 1000.0)
	_needle(ct, 72, 0, 3000, truck.rpm, Color(1, 0.5, 0.1))
	draw_circle(ct, 7, Color(0.3, 0.3, 0.3))
	var gcol := Color(1, 0.85, 0.2) if truck.shift_timer <= 0.0 else Color(0.5, 0.5, 0.5)
	var gname := truck.gear_name() + ("L" if truck.low_range and truck.gear >= 2 else "")
	_text(ct + Vector2(0, -28), gname, 34, gcol, 80)

	# ---- Velocímetro
	var cs := Vector2(510, gy)
	var kmh := absf(truck.speed()) / 40.0 * 3.6
	_gauge(cs, 72, 0, 120, 20, 10, 90, 120, "km/h")
	_needle(cs, 72, 0, 120, kmh, Color(1, 0.5, 0.1))
	draw_circle(cs, 7, Color(0.3, 0.3, 0.3))
	_text(cs + Vector2(0, 28), "%d" % int(kmh), 26, Color.WHITE, 80)

	# ---- Combustible
	var cf := Vector2(680, gy + 8)
	_gauge(cf, 48, 0, 1, 0.5, 0.25, 0, 0.15, "COMBUST.", 1.0, false)
	_needle(cf, 48, 0, 1, fuel / fuel_max, Color(1, 0.5, 0.1), 3.0)
	_text(cf + Vector2(-26, -2), "E", 14, Color.WHITE, 20)
	_text(cf + Vector2(26, -2), "F", 14, Color.WHITE, 20)
	_text(cf + Vector2(0, 18), "%d L" % int(fuel), 14, Color.WHITE, 60)

	# ---- Suspensión
	var sx := 790.0
	_text(Vector2(sx + 60, 54), "SUSPENSIÓN", 14, Color(0.8, 0.82, 0.85), 140)
	var bar := Rect2(Vector2(sx + 44, 70), Vector2(32, 104))
	draw_rect(bar, Color(0.16, 0.16, 0.18))
	var h := bar.size.y * truck.suspension_pct()
	draw_rect(Rect2(bar.position + Vector2(0, bar.size.y - h), Vector2(bar.size.x, h)), Color(0.35, 0.72, 0.95))
	var th := bar.size.y * (truck.susp_target - Truck.SUSP_MIN) / (Truck.SUSP_MAX - Truck.SUSP_MIN)
	draw_line(Vector2(bar.position.x - 6, bar.end.y - th), Vector2(bar.end.x + 6, bar.end.y - th), Color.WHITE, 2.5)
	draw_rect(bar, Color(0.4, 0.4, 0.43), false, 1.5)
	var up_key := Settings.keys_text("susp_up")
	var dn_key := Settings.keys_text("susp_down")
	_text(Vector2(sx + 16, 88), "▲ " + up_key, 15, Color.WHITE, 60)
	_text(Vector2(sx + 16, 156), "▼ " + dn_key, 15, Color.WHITE, 60)
	_text(Vector2(sx + 104, 122), "%d%%" % int(truck.suspension_pct() * 100), 15, Color.WHITE, 50)
