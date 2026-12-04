class_name Dashboard
extends Control
## Salpicadero: dos filas de testigos, manómetro doble de aire, cuentarrevoluciones con la marcha,
## velocímetro, combustible, relojes pequeños (temperatura, aceite, batería, AdBlue, frenos),
## pantalla digital (hora, tacógrafo, crucero, retarder, consumo, peso por eje) y suspensión.

const W := 1250.0
const H := 212.0
var truck: Truck
var sys: TruckSystems
var env: WorldEnv
var hitched := true
var trailer_load := 0.0
var blink := 0.0

func _ready() -> void:
	size = Vector2(W, H)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(delta: float) -> void:
	blink += delta
	queue_redraw()

func _text(center: Vector2, t: String, sz: int, col: Color, w := 160.0) -> void:
	draw_string(ThemeDB.fallback_font, center + Vector2(-w * 0.5, sz * 0.36), t, HORIZONTAL_ALIGNMENT_CENTER, w, sz, col)

func _text_left(pos: Vector2, t: String, sz: int, col: Color) -> void:
	draw_string(ThemeDB.fallback_font, pos, t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)

func _ang(v: float, vmin: float, vmax: float) -> float:
	return deg_to_rad(135.0) + deg_to_rad(270.0) * clampf((v - vmin) / (vmax - vmin), 0.0, 1.0)

func _gauge(c: Vector2, R: float, vmin: float, vmax: float, major: float, minor: float,
		red_from: float, red_to: float, label: String, fmt_div := 1.0, numbers := true) -> void:
	draw_circle(c, R + 6, Color(0.55, 0.57, 0.6))
	draw_circle(c, R + 3, Color(0.05, 0.05, 0.06))
	if red_to > red_from:
		draw_arc(c, R - 5, _ang(red_from, vmin, vmax), _ang(red_to, vmin, vmax), 24, Color(0.9, 0.12, 0.1), 7)
	var steps := int(round((vmax - vmin) / minor))
	var every := int(round(major / minor))
	for k in steps + 1:
		var v := vmin + k * minor
		var d := Vector2.from_angle(_ang(v, vmin, vmax))
		var big := k % every == 0
		draw_line(c + d * (R - (12.0 if big else 6.0)), c + d * R, Color.WHITE, 2.5 if big else 1.2)
		if big and numbers:
			_text(c + d * (R - 24), str(snappedf(v / fmt_div, 0.1)).trim_suffix(".0"), 14, Color.WHITE, 40)
	_text(c + Vector2(0, R * 0.62), label, 12, Color(0.75, 0.78, 0.8), R * 2)

func _needle(c: Vector2, R: float, vmin: float, vmax: float, value: float, col: Color, width := 4.0) -> void:
	var a := _ang(value, vmin, vmax)
	draw_line(c - Vector2.from_angle(a) * 8, c + Vector2.from_angle(a) * (R - 7), col, width)
	draw_circle(c, 6, Color(0.3, 0.3, 0.3))

## Reloj pequeño de barra vertical
func _bar(x: float, label: String, value: float, vmin: float, vmax: float, txt: String, warn: bool, warn_low := false) -> void:
	var r := Rect2(Vector2(x, 66), Vector2(22, 96))
	draw_rect(r, Color(0.14, 0.14, 0.16))
	var f := clampf((value - vmin) / (vmax - vmin), 0.0, 1.0)
	var col := Color(0.9, 0.15, 0.1) if warn else Color(0.35, 0.8, 0.45)
	draw_rect(Rect2(r.position + Vector2(0, r.size.y * (1.0 - f)), Vector2(r.size.x, r.size.y * f)), col)
	draw_rect(r, Color(0.4, 0.4, 0.43), false, 1.2)
	_text(Vector2(x + 11, 176), txt, 12, Color.WHITE, 60)
	_text(Vector2(x + 11, 194), label, 10, Color(0.75, 0.78, 0.8), 60)

func _light(r: Rect2, t: String, on: bool, col: Color) -> void:
	draw_rect(r, col if on else Color(0.13, 0.13, 0.15))
	draw_rect(r, Color(0.33, 0.33, 0.36), false, 1.2)
	_text(r.get_center(), t, 12, Color.WHITE if on else Color(0.4, 0.4, 0.43), r.size.x)

func _draw() -> void:
	if truck == null or sys == null:
		return
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.07, 0.07, 0.08, 0.9)
	bg.set_corner_radius_all(16)
	bg.border_color = Color(0.3, 0.3, 0.33)
	bg.set_border_width_all(2)
	draw_style_box(bg, Rect2(Vector2.ZERO, size))

	var bl := fmod(blink, 0.6) < 0.35
	var running := truck.engine_running
	var c_on := sys.contact or running
	var air_lo := truck.air_min() < Truck.AIR_WARN
	var RED := Color(0.85, 0.1, 0.08)
	var AMB := Color(0.9, 0.55, 0.05)
	var GRN := Color(0.15, 0.6, 0.25)
	var BLU := Color(0.15, 0.4, 0.85)
	var lights := [
		["(P)", truck.spring_brake, RED],
		["AIRE", air_lo and bl and c_on, RED],
		["FRENO", truck.braking, RED],
		["ACEITE", c_on and sys.oil_bar < 0.9, RED],
		["TEMP", sys.coolant > 105.0 and bl, RED],
		["BATERÍA", c_on and sys.volts < 25.0, RED],
		["MOTOR", sys.dmg_engine > 20.0 or sys.dmg_clutch > 60.0, AMB],
		["PRECAL.", sys.contact and not running and sys.preheat < 1.0, AMB],
		["ADBLUE", sys.adblue < TruckSystems.ADBLUE_MAX * 0.1, AMB],
		["RESERVA", sys.fuel < TruckSystems.FUEL_MAX * 0.12, AMB],
		["FRENOS °C", truck.brake_temp > 300.0, AMB],
		["4x4" if truck.awd else "4x2", truck.awd, GRN],
		["DIF", truck.diff_lock, AMB],
		["LOW", truck.low_range, AMB],
		["AUTO" if truck.auto_gearbox else "MAN", true, BLU],
		["◄", sys.blink_on and (sys.indicator == -1 or sys.hazards), GRN],
		["►", sys.blink_on and (sys.indicator == 1 or sys.hazards), GRN],
		["⚠", sys.hazards and sys.blink_on, RED],
		["POSICIÓN", sys.lights_mode >= 1, GRN],
		["CRUCE", sys.lights_mode == 2, GRN],
		["LARGAS", sys.high_beam, BLU],
		["ROTATIVO", sys.beacon, AMB],
		["REMOLQUE", hitched, GRN],
		["LIMIT 90", sys.limiter_on, BLU],
	]
	var per_row := 12
	var lw := (W - 24.0 - (per_row - 1) * 4.0) / per_row
	for i in lights.size():
		var row := i / per_row
		var col := i % per_row
		_light(Rect2(Vector2(12 + col * (lw + 4.0), 8 + row * 24), Vector2(lw, 20)), lights[i][0], lights[i][1], lights[i][2])

	var gy := 134.0
	# Manómetro doble de los calderines
	var ca := Vector2(80, gy)
	_gauge(ca, 60, 0, 12, 2, 1, 0, Truck.AIR_WARN, "AIRE bar")
	_needle(ca, 60, 0, 12, truck.air[0], Color(1, 0.3, 0.25))
	_needle(ca, 60, 0, 12, truck.air[1], Color(0.3, 0.95, 0.4), 3.0)

	# Cuentarrevoluciones + marcha
	var ct := Vector2(232, gy)
	_gauge(ct, 66, 0, 3000, 500, 100, Truck.RED_RPM, 3000, "rpm x1000", 1000.0)
	_needle(ct, 66, 0, 3000, truck.rpm, Color(1, 0.5, 0.1))
	var gcol := Color(1, 0.85, 0.2) if truck.shift_timer <= 0.0 else Color(0.5, 0.5, 0.5)
	var gname := truck.gear_name() + (" L" if truck.low_range else "")
	_text(ct + Vector2(0, -26), gname, 28, gcol, 90)

	# Velocímetro
	var cs := Vector2(392, gy)
	var kmh := absf(truck.speed()) / TruckSystems.PX_PER_KMH
	_gauge(cs, 66, 0, 120, 20, 10, 90, 120, "km/h")
	if sys.cruise_on:
		var a := _ang(sys.cruise_kmh, 0, 120)
		draw_circle(cs + Vector2.from_angle(a) * 52, 4, Color(0.3, 0.8, 1.0))
	_needle(cs, 66, 0, 120, kmh, Color(1, 0.5, 0.1))
	_text(cs + Vector2(0, 26), "%d" % int(kmh), 22, Color.WHITE, 80)

	# Combustible
	var cf := Vector2(528, gy + 6)
	_gauge(cf, 44, 0, 1, 0.5, 0.25, 0, 0.12, "GASÓLEO", 1.0, false)
	_needle(cf, 44, 0, 1, sys.fuel / TruckSystems.FUEL_MAX, Color(1, 0.5, 0.1), 3.0)
	_text(cf + Vector2(-24, -2), "E", 13, Color.WHITE, 20)
	_text(cf + Vector2(24, -2), "F", 13, Color.WHITE, 20)
	_text(cf + Vector2(0, -14), "%d L" % int(sys.fuel), 12, Color.WHITE, 60)

	# Relojes pequeños
	var bx := 600.0
	_bar(bx, "AGUA", sys.coolant, 40, 120, "%d" % int(sys.coolant), sys.coolant > 105.0)
	_bar(bx + 46, "ACEITE", sys.oil_bar, 0, 5, "%.1f" % sys.oil_bar, c_on and sys.oil_bar < 0.9)
	_bar(bx + 92, "VOLT", sys.volts, 18, 30, "%.1f" % sys.volts, c_on and sys.volts < 25.0)
	_bar(bx + 138, "ADBLUE", sys.adblue, 0, TruckSystems.ADBLUE_MAX, "%d%%" % int(sys.adblue / TruckSystems.ADBLUE_MAX * 100.0), sys.adblue < TruckSystems.ADBLUE_MAX * 0.1)
	_bar(bx + 184, "FRENOS", truck.brake_temp, 0, 600, "%d" % int(truck.brake_temp), truck.brake_temp > 300.0)

	# Pantalla digital
	var lcd := Rect2(Vector2(822, 60), Vector2(290, 144))
	draw_rect(lcd, Color(0.06, 0.12, 0.1))
	draw_rect(lcd, Color(0.3, 0.45, 0.4), false, 1.5)
	var lc := Color(0.55, 1.0, 0.75)
	var x := lcd.position.x + 8
	var y := lcd.position.y + 17
	var ret_txt: String = ["OFF", "ESCAPE", "RET 2", "RET 3"][truck.retarder]
	var drive_h := int(sys.drive_min) / 60
	var drive_m := int(sys.drive_min) % 60
	var tacho_col := Color(1, 0.4, 0.3) if sys.drive_min > TruckSystems.DRIVE_LIMIT_MIN - 15.0 else lc
	var loads := truck.axle_loads()
	var lines := [
		["%s   %d °C   %s" % [env.time_text() if env else "--:--", int(env.ambient_c()) if env else 20, ("LLUVIA" if env and env.rain > 0.1 else "")], lc],
		["TACÓGRAFO  %d h %02d min" % [drive_h, drive_m] + ("   PAUSA %d'" % int(sys.break_min) if sys.break_min > 1.0 else ""), tacho_col],
		["CRUCERO %s   RETARDER %s" % [("%d" % int(sys.cruise_kmh)) if sys.cruise_on else "OFF", ret_txt], lc],
		["CONSUMO %s L/100   LIMPIAS %s" % [("%d" % int(sys.consumption_l100)) if sys.consumption_l100 > 0.5 else "--", ["OFF", "INT", "RÁP"][sys.wipers]], lc],
		["EJE 1 %.1f t  EJE 2 %.1f t" % [loads[1], loads[0]], Color(1, 0.4, 0.3) if loads[0] > 11.5 else lc],
		["REMOLQUE %.1f t   AVERÍAS %d%%" % [trailer_load, int(sys.damage_total())], Color(1, 0.6, 0.3) if sys.damage_total() > 5.0 else lc],
	]
	for i in lines.size():
		_text_left(Vector2(x, y + i * 22), lines[i][0], 13, lines[i][1])

	# Suspensión
	var sx := 1122.0
	_text(Vector2(sx + 60, 64), "SUSPENSIÓN", 12, Color(0.8, 0.82, 0.85), 120)
	var bar := Rect2(Vector2(sx + 46, 78), Vector2(28, 96))
	draw_rect(bar, Color(0.16, 0.16, 0.18))
	var h := bar.size.y * truck.suspension_pct()
	draw_rect(Rect2(bar.position + Vector2(0, bar.size.y - h), Vector2(bar.size.x, h)), Color(0.35, 0.72, 0.95))
	var th := bar.size.y * (truck.susp_target - Truck.SUSP_MIN) / (Truck.SUSP_MAX - Truck.SUSP_MIN)
	draw_line(Vector2(bar.position.x - 5, bar.end.y - th), Vector2(bar.end.x + 5, bar.end.y - th), Color.WHITE, 2.5)
	draw_rect(bar, Color(0.4, 0.4, 0.43), false, 1.5)
	_text(Vector2(sx + 20, 92), "▲ " + Settings.keys_text("susp_up"), 13, Color.WHITE, 50)
	_text(Vector2(sx + 20, 160), "▼ " + Settings.keys_text("susp_down"), 13, Color.WHITE, 50)
	_text(Vector2(sx + 60, 190), "%d%%  (%s)" % [int(truck.suspension_pct() * 100), Settings.keys_text("susp_preset")], 12, Color.WHITE, 120)
