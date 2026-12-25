class_name Dashboard
extends Control
## Cuadro de instrumentos de camión: manómetro doble de aire, cuentarrevoluciones, pantalla
## central (marcha, velocidad, tacógrafo, crucero, retarder, pesos por eje...), velocímetro,
## gasóleo/AdBlue y temperatura del motor, con una tira de testigos con símbolos (no texto).
## Todo es vectorial: se ve nítido a cualquier resolución (diseño base 1280×720, escala hasta 4K).
## Al dar contacto hace el autotest real: barrido de agujas y todos los testigos encendidos.

const W := 900.0
const H := 222.0
const H_COMPACT := 104.0             # cuadro compacto: testigos + una fila con lo esencial
var compact := false

## Alto que ocupa ahora mismo (completo o compacto).
func cur_h() -> float:
	return H_COMPACT if compact else H
const FACE := Color(0.035, 0.037, 0.042)
const TICK := Color(0.94, 0.94, 0.9)
const NEEDLE := Color(1.0, 0.36, 0.08)
const OFF := Color(1, 1, 1, 0.055)            # testigo apagado (apenas se intuye)
const RED := Color(1.0, 0.16, 0.1)
const AMB := Color(1.0, 0.62, 0.0)
const GRN := Color(0.15, 0.95, 0.35)
const BLU := Color(0.2, 0.5, 1.0)

var truck: Truck
var sys: TruckSystems
var env: WorldEnv
var hitched := true
var trailer_load := 0.0
var blink := 0.0
## Presión de turbo a plena carga (bar relativos): un diésel de camión moderno sopla 2,2-2,5 bar;
## la zona roja (sobrepresión, 2,7) no se alcanza funcionando bien.
const TURBO_FULL_BAR := 2.3
var trip_pc: TripComputer             # páginas del ordenador de a bordo (Tab) en la pantalla central
var speed_limit := 0                  # límite del tramo (marca roja en el velocímetro)

# Agujas con inercia (como las de verdad) y autotest al dar contacto
var _n := {"rpm": 0.0, "kmh": 0.0, "air0": 0.0, "air1": 0.0, "fuel": 0.0, "temp": 0.0, "adblue": 0.0,
	"boost": 0.0, "oilp": 0.0, "oilc": 40.0, "volts": 0.0, "brk": 0.0, "gbox": 40.0, "lph": 0.0, "susp": 0.0}
var _was_contact := false
var _selftest := 0.0
var _susp_popup := 0.0
var _last_susp_target := -1.0
var _gear_flash := 0.0
var _last_gear := ""

func _ready() -> void:
	custom_minimum_size = Vector2(W, H)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(delta: float) -> void:
	blink += delta
	if truck == null or sys == null:
		return
	var powered := sys.contact or truck.engine_running
	if powered and not _was_contact:
		_selftest = 2.2
	_was_contact = powered
	_selftest = maxf(0.0, _selftest - delta)
	if absf(truck.susp_target - _last_susp_target) > 0.01:
		if _last_susp_target >= 0.0:
			_susp_popup = 2.5
		_last_susp_target = truck.susp_target
	_susp_popup = maxf(0.0, _susp_popup - delta)
	if truck.gear_name() != _last_gear:
		_last_gear = truck.gear_name()
		_gear_flash = 0.35
	_gear_flash = maxf(0.0, _gear_flash - delta)

	var kmh := absf(truck.speed()) / TruckSystems.PX_PER_KMH
	var targets := {
		"rpm": truck.rpm, "kmh": kmh, "air0": truck.air[0], "air1": truck.air[1],
		"fuel": sys.fuel / sys.fuel_max if powered else 0.0,
		"temp": sys.coolant if powered else 40.0,
		"adblue": sys.adblue / TruckSystems.ADBLUE_MAX if powered else 0.0,
		"boost": truck.boost * TURBO_FULL_BAR if truck.engine_running else 0.0,
		"oilp": sys.oil_bar if powered else 0.0,
		"oilc": maxf(40.0, sys.oil_c) if powered else 40.0,
		"volts": sys.volts if powered else 16.0,
		"brk": truck.brake_temp if powered else 0.0,
		"gbox": maxf(40.0, sys.gearbox_c) if powered else 40.0,
		"lph": sys.fuel_rate * 3600.0 if powered else 0.0,
		"susp": _susp_bar() if powered else 0.0,
	}
	if _selftest > 0.0:
		# Barrido: sube al máximo y vuelve
		var k := sin(clampf((2.2 - _selftest) / 1.6, 0.0, 1.0) * PI)
		targets["rpm"] = maxf(targets["rpm"], k * 2500.0)
		targets["kmh"] = maxf(kmh, k * 125.0)
		targets["fuel"] = maxf(targets["fuel"], k)
		targets["temp"] = maxf(targets["temp"], 40.0 + k * 80.0)
		targets["adblue"] = maxf(targets["adblue"], k)
		for key2 in [["boost", 3.0], ["oilp", 6.0], ["oilc", 150.0], ["volts", 32.0], ["brk", 600.0], ["gbox", 150.0], ["lph", 120.0], ["susp", 10.0]]:
			targets[key2[0]] = maxf(targets[key2[0]], k * key2[1])
	for key in _n:
		var speed := 9.0 if key in ["rpm", "kmh", "boost"] else 3.0
		_n[key] = lerpf(_n[key], targets[key], clampf(delta * speed, 0.0, 1.0))
	queue_redraw()

# ---------------------------------------------------------------- utilidades de dibujo
func _text(c: Vector2, t: String, size: float, col: Color, font: Font = HudTheme.FONT_SEMI) -> void:
	Telltales._text(self, c, t, size, col, font)

func _text_l(p: Vector2, t: String, size: float, col: Color, font: Font = HudTheme.FONT) -> void:
	draw_string(font, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, int(round(size)), col)

func _text_r(p: Vector2, t: String, size: float, col: Color, font: Font = HudTheme.FONT) -> void:
	var fs := int(round(size))
	var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(font, p - Vector2(w, 0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)

## Ángulo de una esfera de 270° (de abajo-izquierda a abajo-derecha, en sentido horario).
func _ang(v: float, vmin: float, vmax: float, a0 := 135.0, sweep := 270.0) -> float:
	return deg_to_rad(a0 + sweep * clampf((v - vmin) / (vmax - vmin), 0.0, 1.0))

## Anillo con degradado vertical (bisel cromado / satinado).
func _ring(c: Vector2, r_in: float, r_out: float, top: Color, bottom: Color, segs := 64) -> void:
	for i in segs:
		var a0 := TAU * i / segs
		var a1 := TAU * (i + 1) / segs
		var d0 := Vector2.from_angle(a0)
		var d1 := Vector2.from_angle(a1)
		var t0 := (d0.y + 1.0) * 0.5
		var t1 := (d1.y + 1.0) * 0.5
		var c0 := top.lerp(bottom, t0)
		var c1 := top.lerp(bottom, t1)
		draw_polygon(PackedVector2Array([c + d0 * r_in, c + d0 * r_out, c + d1 * r_out, c + d1 * r_in]),
			PackedColorArray([c0, c0, c1, c1]))

## Esfera: bisel, fondo con viñeteado y un reflejo suave del cristal.
func _face(c: Vector2, R: float) -> void:
	draw_circle(c + Vector2(0, 3), R + 9, Color(0, 0, 0, 0.45))
	_ring(c, R + 1.5, R + 8, Color(0.62, 0.64, 0.68), Color(0.16, 0.17, 0.19))
	_ring(c, R, R + 1.8, Color(0.05, 0.05, 0.06), Color(0.32, 0.33, 0.36))
	for i in 6:
		var t := float(i) / 5.0
		draw_circle(c, R * (1.0 - t * 0.55), FACE.lerp(Color(0.085, 0.09, 0.1), t))

func _glass(c: Vector2, R: float) -> void:
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	for i in 21:
		var a := deg_to_rad(200.0 + 110.0 * i / 20.0)
		pts.append(c + Vector2.from_angle(a) * R * 0.96)
		cols.append(Color(1, 1, 1, 0.0))
	for i in 21:
		var a := deg_to_rad(310.0 - 110.0 * i / 20.0)
		pts.append(c + Vector2.from_angle(a) * R * 0.55 + Vector2(0, -R * 0.12))
		cols.append(Color(1, 1, 1, 0.045))
	draw_polygon(pts, cols)

## Escala: marcas, números y zonas de color.
func _scale(c: Vector2, R: float, vmin: float, vmax: float, major: float, minor: float,
		labels: Array, zones: Array, a0 := 135.0, sweep := 270.0, num_size := 15.0, tick_len := 11.0) -> void:
	for z in zones:
		draw_arc(c, R - 3.5, _ang(z[0], vmin, vmax, a0, sweep), _ang(z[1], vmin, vmax, a0, sweep), 32, z[2], 4.0, true)
	var steps := int(round((vmax - vmin) / minor))
	var every := maxi(1, int(round(major / minor)))
	for k in steps + 1:
		var v := vmin + k * minor
		var d := Vector2.from_angle(_ang(v, vmin, vmax, a0, sweep))
		var big := k % every == 0
		var half := (not big) and every % 2 == 0 and k % (every / 2) == 0
		var l := tick_len if big else (tick_len * 0.7 if half else tick_len * 0.45)
		draw_line(c + d * (R - 6.0 - l), c + d * (R - 6.0), TICK if big else Color(TICK, 0.75), 2.4 if big else 1.3, true)
	for lb in labels:
		var d := Vector2.from_angle(_ang(lb[0], vmin, vmax, a0, sweep))
		_text(c + d * (R - 6.0 - tick_len - num_size * 0.75), lb[1], num_size, TICK, HudTheme.FONT_SEMI)

## Aguja afilada con sombra y tapón central.
func _needle(c: Vector2, R: float, a: float, col := NEEDLE, width := 5.0, tail := 14.0, cap := 8.0) -> void:
	var d := Vector2.from_angle(a)
	var n := Vector2(-d.y, d.x)
	for pass_i in 2:
		var off := Vector2(2.0, 3.0) if pass_i == 0 else Vector2.ZERO
		var cc := c + off
		var shape := PackedVector2Array([cc - d * tail + n * width * 0.45, cc + n * width * 0.5, cc + d * (R - 4.0) + n * 0.8,
			cc + d * (R - 4.0) - n * 0.8, cc - n * width * 0.5, cc - d * tail - n * width * 0.45])
		draw_colored_polygon(shape, Color(0, 0, 0, 0.45) if pass_i == 0 else col)
	draw_line(c + d * (R * 0.35), c + d * (R - 5.0), col.lightened(0.35), 1.0, true)
	draw_circle(c, cap + 1.5, Color(0.02, 0.02, 0.02))
	draw_circle(c, cap, Color(0.2, 0.21, 0.23))
	draw_circle(c + Vector2(-cap * 0.25, -cap * 0.3), cap * 0.45, Color(0.38, 0.39, 0.42))

## Reloj pequeño de arco (gasóleo, temperatura): pivote abajo, arco de 100° arriba.
func _small_gauge(c: Vector2, R: float, value: float, vmin: float, vmax: float, left: String, right: String,
		zones: Array, icon: String, icon_col: Color) -> void:
	var a0 := -140.0
	var sweep := 100.0
	for z in zones:
		draw_arc(c, R - 2.0, _ang(z[0], vmin, vmax, a0, sweep), _ang(z[1], vmin, vmax, a0, sweep), 16, z[2], 4.0, true)
	for k in 5:
		var d := Vector2.from_angle(deg_to_rad(a0 + sweep * k / 4.0))
		var big := k % 2 == 0
		draw_line(c + d * (R - (11.0 if big else 7.0)), c + d * (R - 1.0), TICK, 2.2 if big else 1.2, true)
	var dl := Vector2.from_angle(deg_to_rad(a0))
	var dr := Vector2.from_angle(deg_to_rad(a0 + sweep))
	_text(c + dl * (R + 9.0), left, 12, TICK, HudTheme.FONT_SEMI)
	_text(c + dr * (R + 9.0), right, 12, TICK, HudTheme.FONT_SEMI)
	Telltales.draw(self, icon, c + Vector2(0, -R * 0.42), 8.0, icon_col)
	_needle(c, R, _ang(value, vmin, vmax, a0, sweep), NEEDLE, 4.0, 6.0, 5.5)

# ---------------------------------------------------------------- dibujo
func _draw() -> void:
	if truck == null or sys == null:
		return
	_housing()
	var powered := sys.contact or truck.engine_running
	var test := _selftest > 0.0
	var ox := floorf((size.x - W) * 0.5)
	if not compact:
		_wings(ox, powered)
	draw_set_transform(Vector2(ox, 0))
	_strip()
	_telltales(powered, test)
	if compact:
		_compact_row(powered)
		draw_set_transform(Vector2.ZERO)
		return
	_air_gauge(Vector2(96, 134), 54.0)
	_tacho(Vector2(268, 130), 82.0)
	_display(Rect2(Vector2(362, 46), Vector2(176, 166)), powered)
	_speedo(Vector2(632, 130), 82.0)
	# Gasóleo (con AdBlue debajo) y temperatura del refrigerante
	var fc := Vector2(806, 114)
	_face_rect(Rect2(Vector2(744, 48), Vector2(124, 164)))
	_small_gauge(fc, 50.0, _n["fuel"], 0.0, 1.0, "0", "1", [[0.0, 0.12, RED]], "fuel", TICK if powered else OFF)
	_text(fc + Vector2(0, -50 - 6), "½", 12, TICK)
	_adblue_bar(Rect2(fc + Vector2(-30, 10), Vector2(60, 6)), _n["adblue"])
	var tc := Vector2(806, 198)
	_small_gauge(tc, 50.0, _n["temp"], 40.0, 120.0, "40", "120", [[105.0, 120.0, RED]], "coolant", TICK if powered else OFF)
	draw_set_transform(Vector2.ZERO)
	if not powered:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.12))

## Barra horizontal con rótulo y valor (cuadro compacto).
func _hbar(r: Rect2, frac: float, col: Color, label: String, value: String, on: bool) -> void:
	_text_l(r.position + Vector2(0, -4), label, 10, HudTheme.INK_DIM if on else OFF, HudTheme.FONT_SEMI)
	_text_r(r.position + Vector2(r.size.x, -4), value if on else "", 11, HudTheme.INK, HudTheme.FONT_SEMI)
	draw_rect(r, Color(1, 1, 1, 0.09))
	if on:
		draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(frac, 0.0, 1.0), r.size.y)), col)

## Fila del cuadro compacto: aire y gasóleo, vueltas, marcha, velocidad, temperatura y tacógrafo.
func _compact_row(powered: bool) -> void:
	var ink := HudTheme.INK
	var dim := HudTheme.INK_DIM
	# Izquierda: aire y gasóleo
	var airv := minf(_n["air0"], _n["air1"])
	_hbar(Rect2(Vector2(30, 60), Vector2(132, 6)), airv / 12.0, RED if airv < Truck.AIR_WARN else GRN, "AIRE", "%.1f bar" % airv, powered)
	_hbar(Rect2(Vector2(30, 88), Vector2(132, 6)), _n["fuel"], AMB if _n["fuel"] < 0.12 else TICK, "GASÓLEO", "%d %%" % int(round(_n["fuel"] * 100.0)), powered)
	# Vueltas: barra con la zona verde (par máximo) y la roja (regulador)
	var rb := Rect2(Vector2(188, 62), Vector2(196, 12))
	draw_rect(rb, Color(1, 1, 1, 0.09))
	var gx0 := rb.position.x + rb.size.x * Truck.PEAK_RPM / 2500.0
	var gx1 := rb.position.x + rb.size.x * Truck.PEAK_END_RPM / 2500.0
	var rx0 := rb.position.x + rb.size.x * (Truck.RED_RPM + 100.0) / 2500.0
	draw_rect(Rect2(Vector2(gx0, rb.end.y + 2), Vector2(gx1 - gx0, 3)), Color(GRN, 0.9))
	draw_rect(Rect2(Vector2(rx0, rb.end.y + 2), Vector2(rb.end.x - rx0, 3)), Color(RED, 0.95))
	var rf := clampf(_n["rpm"] / 2500.0, 0.0, 1.0)
	var rcol := RED if _n["rpm"] > Truck.RED_RPM + 100.0 else (GRN if _n["rpm"] >= Truck.PEAK_RPM and _n["rpm"] <= Truck.PEAK_END_RPM else NEEDLE)
	draw_rect(Rect2(rb.position, Vector2(rb.size.x * rf, rb.size.y)), rcol)
	for k in 6:
		var tx := rb.position.x + rb.size.x * k / 5.0
		draw_line(Vector2(tx, rb.position.y - 3), Vector2(tx, rb.position.y), Color(TICK, 0.5), 1.0)
	_text_l(Vector2(rb.position.x, 56), "r/min", 10, dim, HudTheme.FONT_SEMI)
	_text_r(Vector2(rb.end.x, 56), "%d" % (int(round(_n["rpm"] / 10.0)) * 10), 13, ink if powered else OFF, HudTheme.FONT_SEMI)
	# Turbo debajo, fino
	_hbar(Rect2(Vector2(188, 92), Vector2(196, 4)), _n["boost"] / 3.0, HudTheme.INFO, "", "", powered)
	# Marcha
	var gb := Rect2(Vector2(402, 44), Vector2(66, 52))
	var gsb := StyleBoxFlat.new()
	gsb.bg_color = Color(0.07, 0.075, 0.085).lerp(Color(0.25, 0.2, 0.1), _gear_flash / 0.35 * 0.6)
	gsb.set_corner_radius_all(6)
	gsb.border_color = Color(1, 1, 1, 0.14)
	gsb.set_border_width_all(1)
	draw_style_box(gsb, gb)
	if powered:
		var gtxt: String = truck.gear_names[truck.gear]
		var gcol := ink if truck.shift_timer <= 0.0 else Color(ink, 0.45)
		if truck.gear == 0:
			gcol = Color(1, 0.85, 0.3)
		draw_rect(Rect2(gb.position + Vector2(4, 4), Vector2(14, 14)), HudTheme.ACCENT if truck.auto_gearbox else HudTheme.INFO)
		_text(gb.position + Vector2(11, 11.4), "A" if truck.auto_gearbox else "M", 11, Color(0.05, 0.05, 0.05), HudTheme.FONT_BOLD)
		_text(gb.position + Vector2(gb.size.x * 0.58, 29), gtxt, 36 if gtxt.length() == 1 else 30, gcol, HudTheme.FONT_BOLD)
		if truck.low_range:
			_text(gb.position + Vector2(11, 40), "L", 11, AMB, HudTheme.FONT_BOLD)
	# Velocidad, con el límite del tramo al lado
	var kmh := absf(truck.speed()) / TruckSystems.PX_PER_KMH
	var over := speed_limit > 0 and kmh > float(speed_limit) + 3.0
	_text_r(Vector2(566, 88), "%d" % int(round(kmh)) if powered else "", 46, RED if over else ink, HudTheme.FONT_BOLD)
	_text_l(Vector2(570, 88), "km/h", 11, dim)
	var cr := ""
	var cr_col := dim
	if sys.cruise_on:
		cr = "CRUCERO %d" % int(sys.cruise_kmh)
		cr_col = GRN
	elif truck.susp_speed_limit() > 0.0:
		cr = "SUSP máx %d" % int(truck.susp_speed_limit())
		cr_col = AMB
	elif sys.limiter_on:
		cr = ("LIM AUTO %d" if sys.limiter_auto else "LIM %d") % int(sys.limiter_kmh)
	if powered:
		_text_l(Vector2(570, 60), cr, 10, cr_col, HudTheme.FONT_SEMI)
		if truck.retarder > 0:
			_text_l(Vector2(570, 73), ["", "F. ESCAPE", "RETARDER 2", "RETARDER 3"][truck.retarder], 10, HudTheme.INFO, HudTheme.FONT_SEMI)
	# Derecha: temperatura (o frenos calientes) y tacógrafo
	if truck.brake_temp > 300.0 and powered:
		_hbar(Rect2(Vector2(668, 60), Vector2(202, 6)), truck.brake_temp / 600.0, RED if truck.brake_temp > 450.0 else AMB, "FRENOS", "%d °C" % int(truck.brake_temp), true)
	else:
		_hbar(Rect2(Vector2(668, 60), Vector2(202, 6)), (_n["temp"] - 40.0) / 80.0, RED if _n["temp"] > 105.0 else TICK, "MOTOR", "%d °C" % int(_n["temp"]), powered)
	var near := sys.drive_min > TruckSystems.DRIVE_LIMIT_MIN - 15.0
	_hbar(Rect2(Vector2(668, 88), Vector2(202, 6)), sys.drive_min / TruckSystems.DRIVE_LIMIT_MIN, HudTheme.BAD if near else HudTheme.ACCENT,
		"TACÓGRAFO", "%d:%02d / 4:30" % [int(sys.drive_min) / 60, int(sys.drive_min) % 60], powered)

## Presión de las balonas (bar) a partir de la carga del eje trasero.
func _susp_bar() -> float:
	var ax: Array = truck.axle_loads()
	return clampf(1.0 + float(ax[0]) * 0.6, 0.0, 10.0)

## Alas del cuadro: relojes pequeños a izquierda (motor) y derecha (chasis), si caben.
func _wings(ox: float, powered: bool) -> void:
	var ww := ox - 20.0
	if ww < 110.0:
		return
	var col := TICK if powered else OFF
	var left := [
		["TURBO", "bar", "boost", 0.0, 3.0, ["0", "3"], [[2.7, 3.0, RED]]],
		["ACEITE", "bar", "oilp", 0.0, 6.0, ["0", "6"], [[0.0, 0.9, RED]]],
		["ACEITE", "°C", "oilc", 40.0, 150.0, ["40", "150"], [[130.0, 150.0, RED]]],
		["BATERÍA", "V", "volts", 16.0, 32.0, ["16", "32"], [[16.0, 24.0, RED]]],
	]
	var right := [
		["FRENOS", "°C", "brk", 0.0, 600.0, ["0", "600"], [[300.0, 450.0, AMB], [450.0, 600.0, RED]]],
		["CAJA", "°C", "gbox", 40.0, 150.0, ["40", "150"], [[120.0, 150.0, RED]]],
		["CONSUMO", "L/h", "lph", 0.0, 120.0, ["0", "120"], []],
		["BALONAS", "bar", "susp", 0.0, 10.0, ["0", "10"], [[8.5, 10.0, RED]]],
	]
	_wing(Rect2(Vector2(14, 44), Vector2(ww, H - 54)), left, col)
	_wing(Rect2(Vector2(size.x - 14 - ww, 44), Vector2(ww, H - 54)), right, col)

func _wing(r: Rect2, gauges: Array, col: Color) -> void:
	_face_rect(r)
	var cols := 2 if r.size.x < 330.0 else 4
	var rows := 2 if cols == 2 else 1
	var cw := r.size.x / cols
	var rh := r.size.y / rows
	var R := clampf(minf(cw * 0.5 - 12.0, rh * 0.5 - 8.0), 18.0, 44.0)
	for i in gauges.size():
		var g: Array = gauges[i]
		var c := r.position + Vector2(cw * (i % cols + 0.5), rh * (i / cols + 0.5) - 2.0)
		_mini_gauge(c, R, _n[g[2]], g[3], g[4], g[5], g[6], g[0], g[1], col)

## Reloj pequeño redondo (270°): escala, zonas, título, unidad y aguja.
func _mini_gauge(c: Vector2, R: float, value: float, vmin: float, vmax: float, labels: Array, zones: Array,
		title: String, unit: String, col: Color) -> void:
	draw_circle(c, R + 3.0, Color(0.22, 0.23, 0.26))
	draw_circle(c, R + 1.5, Color(0.01, 0.01, 0.012))
	draw_circle(c, R, FACE)
	for z in zones:
		draw_arc(c, R - 2.5, _ang(z[0], vmin, vmax), _ang(z[1], vmin, vmax), 16, z[2], 3.0, true)
	for k in 9:
		var d := Vector2.from_angle(deg_to_rad(135.0 + 270.0 * k / 8.0))
		var big := k % 2 == 0
		draw_line(c + d * (R - (7.0 if big else 4.0)), c + d * (R - 1.0), Color(col, 1.0 if big else 0.6), 1.6 if big else 1.0, true)
	var fs := clampf(R * 0.3, 8.0, 12.0)
	_text(c + Vector2.from_angle(deg_to_rad(125.0)) * (R * 0.64), labels[0], fs, col, HudTheme.FONT)
	_text(c + Vector2.from_angle(deg_to_rad(55.0)) * (R * 0.64), labels[1], fs, col, HudTheme.FONT)
	_text(c + Vector2(0, -R * 0.36), unit, fs, HudTheme.INK_DIM, HudTheme.FONT)
	_text(c + Vector2(0, R + 9.0), title, fs + 0.5, HudTheme.INK_DIM if col != OFF else OFF, HudTheme.FONT_SEMI)
	_needle(c, R, _ang(value, vmin, vmax), NEEDLE, 3.0, 5.0, 4.0)

func _housing() -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.032, 0.036, 0.97)
	sb.set_corner_radius_all(26)
	sb.corner_radius_bottom_left = 14
	sb.corner_radius_bottom_right = 14
	sb.border_color = Color(0.2, 0.21, 0.23)
	sb.set_border_width_all(2)
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = 10
	sb.anti_aliasing = true
	if compact:      # compacto: solo el ancho del cuadro, centrado, para dejar ver el paisaje a los lados
		var cx := floorf((size.x - W) * 0.5)
		draw_style_box(sb, Rect2(Vector2(cx, 0), Vector2(W, size.y)))
		return
	draw_style_box(sb, Rect2(Vector2.ZERO, size))
	# Brillo del borde superior (visera)
	draw_line(Vector2(30, 2.5), Vector2(size.x - 30, 2.5), Color(1, 1, 1, 0.08), 1.5, true)

func _strip() -> void:
	# Franja de testigos
	var strip := StyleBoxFlat.new()
	strip.bg_color = Color(0.012, 0.012, 0.015)
	strip.set_corner_radius_all(8)
	strip.border_color = Color(1, 1, 1, 0.05)
	strip.set_border_width_all(1)
	draw_style_box(strip, Rect2(Vector2(22, 7), Vector2(W - 44, 30)))

func _face_rect(r: Rect2) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = FACE
	sb.set_corner_radius_all(14)
	sb.border_color = Color(0.3, 0.31, 0.34)
	sb.set_border_width_all(2)
	sb.anti_aliasing = true
	draw_style_box(sb, r)

func _telltales(powered: bool, test: bool) -> void:
	var bl := fmod(blink, 0.6) < 0.35
	var running := truck.engine_running
	var stop := running and (sys.oil_bar < 0.9 or sys.coolant > 110.0 or truck.air_min() < Truck.AIR_SPRING)
	var left := [
		["park", truck.spring_brake and powered, RED],
		["brake", powered and truck.air_min() < Truck.AIR_WARN and (bl or not running), RED],
		["stop", stop and bl, RED],
		["oil", powered and sys.oil_bar < 0.9, RED],
		["coolant", sys.coolant > 105.0 and bl, RED],
		["battery", powered and sys.volts < 25.0, RED],
		["engine", powered and (sys.dmg_engine > 20.0 or sys.dmg_clutch > 60.0 or sys.dmg_diff > 50.0), AMB],
		["glow", sys.contact and not running and sys.preheat < 1.0, AMB],
		["adblue", powered and sys.adblue < TruckSystems.ADBLUE_MAX * 0.1, AMB],
		["fuel", powered and sys.fuel < sys.fuel_max * 0.12, AMB],
		["brake_temp", powered and truck.brake_temp > 300.0, AMB],
	]
	var right := [
		["diff", powered and truck.diff_lock, AMB],
		["awd", powered and truck.awd, AMB],
		["low", powered and truck.low_range, AMB],
		["trailer", powered and hitched, GRN],
		["beacon", sys.beacon, AMB],
		["limiter", powered and sys.limiter_on, AMB],
		["cruise", sys.cruise_on, GRN],
		["position", sys.lights_mode >= 1, GRN],
		["lowbeam", sys.lights_mode == 2, GRN],
		["highbeam", sys.high_beam, BLU],
	]
	var step := 31.0
	for i in left.size():
		_lamp(left[i][0], Vector2(46 + i * step, 22), left[i][1] or (test and powered), left[i][2])
	for i in right.size():
		_lamp(right[i][0], Vector2(W - 46 - (right.size() - 1 - i) * step, 22), right[i][1] or (test and powered), right[i][2])
	# Intermitentes y emergencia en el centro, sobre la pantalla
	var on_l := sys.blink_on and (sys.indicator == -1 or sys.hazards)
	var on_r := sys.blink_on and (sys.indicator == 1 or sys.hazards)
	_lamp("ind_l", Vector2(W * 0.5 - 40, 22), on_l or (test and powered), GRN)
	_lamp("hazard", Vector2(W * 0.5, 22), (sys.hazards and sys.blink_on) or (test and powered), RED)
	_lamp("ind_r", Vector2(W * 0.5 + 40, 22), on_r or (test and powered), GRN)

func _lamp(id: String, c: Vector2, on: bool, col: Color) -> void:
	if on:
		draw_circle(c, 12.5, Color(col, 0.12))
		Telltales.draw(self, id, c, 10.0, col)
	else:
		Telltales.draw(self, id, c, 10.0, OFF)

func _air_gauge(c: Vector2, R: float) -> void:
	_face(c, R)
	_scale(c, R, 0, 12, 2, 1, [[0, "0"], [4, "4"], [8, "8"], [12, "12"]], [[0.0, Truck.AIR_WARN, Color(RED, 0.9)]], 135.0, 270.0, 13.0, 8.0)
	_text(c + Vector2(0, R * 0.38), "bar", 11, HudTheme.INK_DIM, HudTheme.FONT)
	_text(c + Vector2(-R * 0.36, R * 0.72), "I", 12, Color(1, 0.45, 0.35), HudTheme.FONT_BOLD)
	_text(c + Vector2(R * 0.36, R * 0.72), "II", 12, Color(0.45, 1.0, 0.55), HudTheme.FONT_BOLD)
	_glass(c, R)
	_needle(c, R, _ang(_n["air1"], 0, 12), Color(0.35, 0.95, 0.45), 4.0, 10.0, 0.0)
	_needle(c, R, _ang(_n["air0"], 0, 12), Color(1.0, 0.35, 0.25), 4.0, 10.0, 6.5)

func _tacho(c: Vector2, R: float) -> void:
	_face(c, R)
	var labels := []
	for v in [0, 5, 10, 15, 20, 25]:
		labels.append([v * 100.0, str(v)])
	# Zona verde: par máximo / consumo mínimo. Roja: a partir del regulador.
	_scale(c, R, 0, 2500, 500, 100, labels, [[Truck.PEAK_RPM, Truck.PEAK_END_RPM, Color(0.2, 0.85, 0.35, 0.9)],
		[Truck.RED_RPM + 100.0, 2500.0, Color(RED, 0.95)]], 135.0, 270.0, 17.0)
	_text(c + Vector2(0, R * 0.36), "x100 r/min", 11, HudTheme.INK_DIM, HudTheme.FONT)
	# Contador de horas de motor (como en la esfera real)
	var hrs := 12480.0 + sys.day_drive_min / 60.0
	_odometer(c + Vector2(0, R * 0.62), "%06.1f h" % hrs, 11.0)
	_glass(c, R)
	_needle(c, R, _ang(_n["rpm"], 0, 2500))

func _speedo(c: Vector2, R: float) -> void:
	_face(c, R)
	var labels := []
	for v in range(0, 140, 20):
		labels.append([float(v), str(v)])
	_scale(c, R, 0, 125, 20, 5, labels, [], 135.0, 270.0, 17.0)
	# Marca del limitador (90) y del crucero
	var a90 := _ang(sys.limiter_kmh, 0, 125)
	var d90 := Vector2.from_angle(a90)
	draw_line(c + d90 * (R - 2), c + d90 * (R - 9), AMB if sys.limiter_on else Color(TICK, 0.3), 3.0, true)
	if speed_limit > 0:
		var dl := Vector2.from_angle(_ang(float(speed_limit), 0, 125))
		var nl := Vector2(-dl.y, dl.x)
		draw_colored_polygon(PackedVector2Array([c + dl * (R + 1), c + dl * (R - 10) + nl * 4.5, c + dl * (R - 10) - nl * 4.5]), RED)
	if sys.cruise_on:
		var ac := _ang(sys.cruise_kmh, 0, 125)
		var d := Vector2.from_angle(ac)
		var n := Vector2(-d.y, d.x)
		draw_colored_polygon(PackedVector2Array([c + d * (R - 1), c + d * (R - 11) + n * 5, c + d * (R - 11) - n * 5]), GRN)
	_text(c + Vector2(0, R * 0.36), "km/h", 11, HudTheme.INK_DIM, HudTheme.FONT)
	_odometer(c + Vector2(0, R * 0.62), "%07.1f km" % sys.odo_km, 11.0)
	_glass(c, R)
	_needle(c, R, _ang(_n["kmh"], 0, 125))

## Cuentakilómetros / horas: ventanita retroiluminada.
func _odometer(c: Vector2, txt: String, sz: float) -> void:
	var r := Rect2(c - Vector2(34, 8), Vector2(68, 16))
	draw_rect(r, Color(0.01, 0.01, 0.012))
	draw_rect(r, Color(1, 1, 1, 0.08), false, 1.0)
	_text(c + Vector2(0, 0.5), txt, sz, Color(0.9, 0.9, 0.85, 0.85), HudTheme.FONT)

func _adblue_bar(r: Rect2, v: float) -> void:
	var segs := 5
	var gap := 2.0
	var sw := (r.size.x - gap * (segs - 1)) / segs
	for i in segs:
		var on := v > (i + 0.5) / segs or (i == 0 and v > 0.02)
		var col := (BLU.lightened(0.2) if v > 0.1 else AMB) if on else Color(1, 1, 1, 0.08)
		draw_rect(Rect2(r.position + Vector2(i * (sw + gap), 0), Vector2(sw, r.size.y)), col)
	_text(r.position + Vector2(r.size.x * 0.5, r.size.y + 9), "AdBlue", 10, HudTheme.INK_DIM, HudTheme.FONT)

# ---------------------------------------------------------------- pantalla central
func _display(r: Rect2, powered: bool) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.01, 0.012, 0.016)
	sb.set_corner_radius_all(10)
	sb.border_color = Color(0.26, 0.27, 0.3)
	sb.set_border_width_all(2)
	sb.anti_aliasing = true
	draw_style_box(sb, r)
	if not powered:
		return
	var x0 := r.position.x
	var y0 := r.position.y
	var rw := r.size.x
	var ink := HudTheme.INK
	var dim := HudTheme.INK_DIM
	if _selftest > 1.0:
		_text(r.get_center() + Vector2(0, -8), "RUTA PESADA", 18, ink, HudTheme.FONT_BOLD)
		_text(r.get_center() + Vector2(0, 14), "Comprobando sistemas…", 11, dim, HudTheme.FONT)
		return
	# Barra superior: hora y temperatura exterior
	var hour := env.time_text() if env else "--:--"
	_text_l(Vector2(x0 + 9, y0 + 16), hour, 13, ink, HudTheme.FONT_SEMI)
	var amb := "%d °C" % int(env.ambient_c()) if env else ""
	_text_r(Vector2(x0 + rw - 9, y0 + 16), amb, 13, ink, HudTheme.FONT_SEMI)
	if env and env.rain > 0.1:
		_text(Vector2(x0 + rw * 0.5, y0 + 11), "NIEVE" if env.snow else "LLUVIA", 10, HudTheme.INFO, HudTheme.FONT_SEMI)
	draw_line(Vector2(x0 + 6, y0 + 22), Vector2(x0 + rw - 6, y0 + 22), Color(1, 1, 1, 0.1), 1.0)
	if trip_pc and trip_pc.page > 0 and _susp_popup <= 0.0:
		_computer_page(r)
		return

	# Marcha: recuadro con modo (A/M), número grande e indicadores de rango
	var gb := Rect2(Vector2(x0 + 8, y0 + 28), Vector2(70, 62))
	var gsb := StyleBoxFlat.new()
	gsb.bg_color = Color(0.07, 0.075, 0.085).lerp(Color(0.25, 0.2, 0.1), _gear_flash / 0.35 * 0.6)
	gsb.set_corner_radius_all(6)
	gsb.border_color = Color(1, 1, 1, 0.12)
	gsb.set_border_width_all(1)
	draw_style_box(gsb, gb)
	var mode := "A" if truck.auto_gearbox else "M"
	var gtxt: String = truck.gear_names[truck.gear]
	var gcol := ink if truck.shift_timer <= 0.0 else Color(ink, 0.45)
	if truck.gear == 0:
		gcol = Color(1, 0.85, 0.3)
	draw_rect(Rect2(gb.position + Vector2(4, 4), Vector2(15, 15)), HudTheme.ACCENT if truck.auto_gearbox else HudTheme.INFO)
	_text(gb.position + Vector2(11.5, 11.8), mode, 12, Color(0.05, 0.05, 0.05), HudTheme.FONT_BOLD)
	_text(gb.position + Vector2(gb.size.x * 0.56, 36), gtxt, 42 if gtxt.length() == 1 else 36, gcol, HudTheme.FONT_BOLD)
	if truck.low_range:
		_text(gb.position + Vector2(gb.size.x - 10, 11.5), "L", 11, AMB, HudTheme.FONT_BOLD)
	# Flechas de cambio aconsejado (en manual)
	if not truck.auto_gearbox and truck.gear >= 2 and truck.engine_running:
		var up := truck.rpm > 1650.0 and truck.gear < truck.gears.size() - 1
		var down := truck.rpm < 950.0 and truck.gear > 2 and absf(truck.speed()) > 30.0
		_arrow(gb.position + Vector2(gb.size.x - 10, 30), -1.0, GRN if up else Color(1, 1, 1, 0.1))
		_arrow(gb.position + Vector2(gb.size.x - 10, 48), 1.0, AMB if down else Color(1, 1, 1, 0.1))

	# Velocidad digital
	var kmh := absf(truck.speed()) / TruckSystems.PX_PER_KMH
	_text_r(Vector2(x0 + rw - 30, y0 + 70), "%d" % int(round(kmh)), 40, ink, HudTheme.FONT_BOLD)
	_text_l(Vector2(x0 + rw - 28, y0 + 70), "km/h", 10, dim)
	# Crucero / limitador / retarder
	var cr := ""
	var cr_col := dim
	if sys.cruise_on:
		cr = "CRUCERO %d" % int(sys.cruise_kmh)
		cr_col = GRN
	elif truck.susp_speed_limit() > 0.0:
		cr = "SUSP %s  máx %d" % ["▲" if truck.susp_target > Truck.SUSP_HIGH_FROM or truck.susp_len > Truck.SUSP_HIGH_FROM else "▼", int(truck.susp_speed_limit())]
		cr_col = AMB
	elif sys.limiter_on:
		cr = ("LIM AUTO %d" if sys.limiter_auto else "LIM %d") % int(sys.limiter_kmh)
		if sys.limiter_auto:
			cr_col = HudTheme.INFO
	_text_l(Vector2(x0 + 86, y0 + 87), cr, 11, cr_col, HudTheme.FONT_SEMI)
	if truck.retarder > 0:
		var rt: String = ["", "ESC", "RET 2", "RET 3"][truck.retarder]
		var rc := HudTheme.INFO if (truck.exhaust_brake_on or truck.retarder >= 2) else dim
		_text_r(Vector2(x0 + rw - 8, y0 + 87), rt, 11, rc, HudTheme.FONT_SEMI)

	draw_line(Vector2(x0 + 6, y0 + 95), Vector2(x0 + rw - 6, y0 + 95), Color(1, 1, 1, 0.1), 1.0)
	if _susp_popup > 0.0:
		_susp_page(Rect2(Vector2(x0, y0 + 96), Vector2(rw, r.size.y - 96)))
		return
	# Datos
	var ly := y0 + 112
	var lh := 15.0
	var drive_h := int(sys.drive_min) / 60
	var drive_m := int(sys.drive_min) % 60
	var near := sys.drive_min > TruckSystems.DRIVE_LIMIT_MIN - 15.0
	_row(Vector2(x0 + 9, ly), "Conducción", "%d:%02d / 4:30" % [drive_h, drive_m], HudTheme.BAD if near else ink)
	var frac := clampf(sys.drive_min / TruckSystems.DRIVE_LIMIT_MIN, 0.0, 1.0)
	draw_rect(Rect2(Vector2(x0 + 9, ly + 3), Vector2(rw - 18, 2)), Color(1, 1, 1, 0.08))
	draw_rect(Rect2(Vector2(x0 + 9, ly + 3), Vector2((rw - 18) * frac, 2)), HudTheme.BAD if near else HudTheme.ACCENT)
	if sys.break_min > 1.0 and sys.drive_min > 0.0:
		_row(Vector2(x0 + 9, ly + lh + 2), "Pausa", "%d / 45 min" % int(sys.break_min), HudTheme.GOOD)
	else:
		_row(Vector2(x0 + 9, ly + lh + 2), "Consumo", ("%.0f L/100" % sys.consumption_l100) if sys.consumption_l100 > 0.5 else "-- L/100", ink)
	var loads := truck.axle_loads()
	var trl := (" · %.1f" % trailer_load) if hitched else ""
	_row(Vector2(x0 + 9, ly + lh * 2 + 2), "Ejes" + (" · rem." if hitched else ""), "%.1f / %.1f%s t" % [loads[1], loads[0], trl], HudTheme.BAD if loads[0] > 13.0 else ink)
	# Aviso más importante (o aceite y batería)
	var warn := ""
	if truck.brake_temp > 300.0:
		warn = "FRENOS %d °C" % int(truck.brake_temp)
	elif sys.dmg_chassis > 25.0:
		warn = "BAJOS DAÑADOS %d %%" % int(sys.dmg_chassis)
	elif sys.damage_total() > 5.0:
		warn = "AVERÍAS %d %%" % int(sys.damage_total())
	if warn != "":
		_text_l(Vector2(x0 + 9, ly + lh * 3 + 2), warn, 11, AMB, HudTheme.FONT_SEMI)
	else:
		_row(Vector2(x0 + 9, ly + lh * 3 + 2), "Aceite · Bat.", "%.1f bar · %.1f V" % [sys.oil_bar, sys.volts], dim)

## Página del ordenador de a bordo: marcha y velocidad en pequeño arriba y 7 datos.
func _computer_page(r: Rect2) -> void:
	var x0 := r.position.x
	var y0 := r.position.y
	var rw := r.size.x
	var ink := HudTheme.INK
	var dim := HudTheme.INK_DIM
	# Cabecera compacta: marcha (con A/M), crucero/limitador y velocidad
	var gb := Rect2(Vector2(x0 + 8, y0 + 27), Vector2(50, 24))
	var gsb := StyleBoxFlat.new()
	gsb.bg_color = Color(0.07, 0.075, 0.085).lerp(Color(0.25, 0.2, 0.1), _gear_flash / 0.35 * 0.6)
	gsb.set_corner_radius_all(4)
	gsb.border_color = Color(1, 1, 1, 0.12)
	gsb.set_border_width_all(1)
	draw_style_box(gsb, gb)
	draw_rect(Rect2(gb.position + Vector2(3, 5), Vector2(13, 13)), HudTheme.ACCENT if truck.auto_gearbox else HudTheme.INFO)
	_text(gb.position + Vector2(9.5, 11.6), "A" if truck.auto_gearbox else "M", 11, Color(0.05, 0.05, 0.05), HudTheme.FONT_BOLD)
	var gtxt: String = truck.gear_names[truck.gear]
	_text(gb.position + Vector2(33, 12), gtxt + ("L" if truck.low_range else ""), 17, ink if truck.shift_timer <= 0.0 else Color(ink, 0.45), HudTheme.FONT_BOLD)
	var kmh := absf(truck.speed()) / TruckSystems.PX_PER_KMH
	_text_r(Vector2(x0 + rw - 34, y0 + 46), "%d" % int(round(kmh)), 22, ink, HudTheme.FONT_BOLD)
	_text_l(Vector2(x0 + rw - 32, y0 + 46), "km/h", 9, dim)
	var cr := ""
	var cr_col := dim
	if sys.cruise_on:
		cr = "CRU %d" % int(sys.cruise_kmh)
		cr_col = GRN
	elif sys.limiter_on:
		cr = ("LIM A%d" if sys.limiter_auto else "LIM %d") % int(sys.limiter_kmh)
		cr_col = HudTheme.INFO if sys.limiter_auto else dim
	_text(Vector2(x0 + rw * 0.5 + 2, y0 + 39), cr, 10, cr_col, HudTheme.FONT_SEMI)
	# Título de la página con su número
	draw_rect(Rect2(Vector2(x0 + 6, y0 + 56), Vector2(rw - 12, 15)), Color(1, 0.58, 0.12, 0.14))
	_text_l(Vector2(x0 + 10, y0 + 67.5), TripComputer.PAGES[trip_pc.page], 11, HudTheme.ACCENT, HudTheme.FONT_BOLD)
	_text_r(Vector2(x0 + rw - 10, y0 + 67.5), "%d/%d  %s" % [trip_pc.page, TripComputer.PAGES.size() - 1, Settings.keys_text("trip_computer")], 9, dim, HudTheme.FONT)
	var ly := y0 + 84.0
	for row in trip_pc.rows():
		_text_l(Vector2(x0 + 9, ly), row[0], 10.5, dim)
		_text_r(Vector2(x0 + rw - 9, ly), row[1], 11.5, row[2], HudTheme.FONT_SEMI)
		ly += 12.6

func _row(p: Vector2, label: String, value: String, col: Color) -> void:
	_text_l(p, label, 11, HudTheme.INK_DIM)
	_text_r(p + Vector2(158, 0), value, 12, col, HudTheme.FONT_SEMI)

func _arrow(c: Vector2, dir: float, col: Color) -> void:
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, dir * 6), c + Vector2(-6, -dir * 4), c + Vector2(6, -dir * 4)]), col)

## Página de suspensión (aparece al subir o bajar): silueta del camión y nivel.
func _susp_page(r: Rect2) -> void:
	var c := r.position + Vector2(r.size.x * 0.42, r.size.y * 0.55)
	var pct := truck.suspension_pct()
	var tgt := (truck.susp_target - truck.susp_min) / (truck.susp_max - truck.susp_min)
	var lift := (pct - 0.5) * 16.0
	var ink := HudTheme.INK
	draw_line(c + Vector2(-60, 22), c + Vector2(60, 22), Color(1, 1, 1, 0.25), 1.0)
	draw_circle(c + Vector2(-38, 15), 7, ink)
	draw_circle(c + Vector2(40, 15), 7, ink)
	draw_rect(Rect2(c + Vector2(-58, 2 - lift), Vector2(116, 5)), ink)
	draw_rect(Rect2(c + Vector2(18, -22 - lift), Vector2(36, 24)), ink, false, 1.5)
	var bx := r.position.x + r.size.x - 22
	var bar := Rect2(Vector2(bx, r.position.y + 8), Vector2(8, r.size.y - 24))
	draw_rect(bar, Color(1, 1, 1, 0.1))
	draw_rect(Rect2(Vector2(bx, bar.end.y - bar.size.y * pct), Vector2(8, bar.size.y * pct)), HudTheme.INFO)
	var ty := bar.end.y - bar.size.y * tgt
	draw_line(Vector2(bx - 4, ty), Vector2(bx + 12, ty), ink, 2.0)
	_text(r.position + Vector2(r.size.x * 0.42, r.size.y - 7), "Suspensión %d %%" % int(pct * 100.0), 11, HudTheme.INK_DIM, HudTheme.FONT)
