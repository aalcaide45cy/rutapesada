class_name RouteBar
extends Control
## Línea de la ruta (arriba): de la CARGA a la DESCARGA, con el camión avanzando y las señales de
## lo que viene: gasolineras, áreas de descanso, radares, cuestas fuertes, montículos y puentes
## bajos. Debajo, una franja de color con el límite de velocidad de cada tramo.
## A la izquierda, el límite del tramo actual; a la derecha, lo recorrido y lo siguiente.

const H := 60.0
const RED := Color(0.86, 0.1, 0.08)

var main: Node
var rules: RouteRules

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(_d: float) -> void:
	queue_redraw()

func _font(bold := false) -> Font:
	return HudTheme.FONT_BOLD if bold else HudTheme.FONT_SEMI

func _ctext(c: Vector2, t: String, sz: int, col: Color, bold := false) -> void:
	var f := _font(bold)
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	draw_string(f, c + Vector2(-w * 0.5, sz * 0.36), t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)

func _ltext(p: Vector2, t: String, sz: int, col: Color, bold := false) -> void:
	draw_string(_font(bold), p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)

func _rtext(p: Vector2, t: String, sz: int, col: Color, bold := false) -> void:
	var f := _font(bold)
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	draw_string(f, p - Vector2(w, 0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)

static func limit_color(v: int) -> Color:
	if v >= 90: return Color(0.25, 0.75, 0.4)
	if v >= 80: return Color(0.45, 0.8, 0.35)
	if v >= 70: return Color(0.8, 0.8, 0.25)
	if v >= 60: return Color(0.95, 0.65, 0.2)
	if v >= 50: return Color(0.95, 0.45, 0.15)
	return Color(0.9, 0.22, 0.12)

func _draw() -> void:
	if main == null or rules == null or main.truck == null:
		return
	var w := size.x
	var sb: StyleBoxFlat = HudTheme.panel(10, 0.0)
	draw_style_box(sb, Rect2(Vector2.ZERO, size))
	var map: Dictionary = main.map
	var x0: float = (main.LOAD_ZONE.x + main.LOAD_ZONE.y) * 0.5
	var x1: float = (main.PAD_ZONE.x + main.PAD_ZONE.y) * 0.5
	var tx: float = main.truck.chassis.global_position.x
	# Límite actual (señal redonda)
	var lc := Vector2(31, H * 0.5)
	var over: bool = rules.over_time > 0.6
	var pulse := over and fmod(Time.get_ticks_msec() / 1000.0, 0.5) < 0.25
	draw_circle(lc, 23, Color.WHITE if not pulse else Color(1, 0.8, 0.8))
	draw_circle(lc, 20.5, RED)
	draw_circle(lc, 15.5, Color.WHITE)
	_ctext(lc, str(rules.limit), 17, Color(0.05, 0.05, 0.05), true)
	# Texto a la derecha: recorrido y lo próximo
	var km_done := maxf(0.0, (tx - x0) / MapDB.KM_PX)
	var km_tot := (x1 - x0) / MapDB.KM_PX
	var right_w := 150.0
	_rtext(Vector2(w - 10, 22), "%.1f / %.1f km" % [km_done, km_tot], 15, HudTheme.INK, true)
	var nxt := _next_event(tx)
	if nxt != "":
		_rtext(Vector2(w - 10, 41), nxt, 12, HudTheme.INK_DIM)
	var td: float = main.sys.drive_min
	var tcol := HudTheme.BAD if td > RouteRules.TACHO_WARN_MIN else HudTheme.INK_DIM
	_rtext(Vector2(w - 10, 56), "Tacógrafo %s / 4:30" % RouteRules._hm(td), 11, tcol)
	# Línea
	var lx := 64.0
	var rx := w - right_w - 14.0
	var ly := 33.0
	var span := maxf(1.0, x1 - x0)
	var to_px := func(x: float) -> float: return lx + clampf((x - x0) / span, 0.0, 1.0) * (rx - lx)
	# Franja de límites
	if not main.flat_test:
		for z in MapDB.limits(map):
			var a: float = to_px.call(float(z[0]))
			var b: float = to_px.call(float(z[1]))
			if b > a:
				draw_rect(Rect2(Vector2(a, ly + 6), Vector2(b - a, 4)), Color(limit_color(int(z[2])), 0.75))
	draw_line(Vector2(lx, ly), Vector2(rx, ly), Color(1, 1, 1, 0.22), 4.0, true)
	var tp: float = to_px.call(tx)
	draw_line(Vector2(lx, ly), Vector2(tp, ly), HudTheme.ACCENT, 4.0, true)
	# Marcas de km
	var k := 1
	while k < km_tot:
		var px: float = to_px.call(x0 + k * MapDB.KM_PX)
		draw_line(Vector2(px, ly - 3), Vector2(px, ly + 3), Color(1, 1, 1, 0.35), 1.0)
		if k % 2 == 0 or km_tot < 8.0:
			_ctext(Vector2(px, ly + 18), str(k), 10, HudTheme.INK_FAINT)
		k += 1
	# Señales de lo que hay en la ruta (si dos se pisan, se dibuja solo la más importante)
	if not main.flat_test:
		var used: Array = []
		for st in rules.stops:
			if st.get("base", false):
				continue
			var p: float = to_px.call(float(st.x))
			used.append(p)
			if st.kind == "fuel":
				_icon_fuel(Vector2(p, ly - 14))
			else:
				_icon_rest(Vector2(p, ly - 14))
		for r in rules.radars:
			if not r.hidden:
				var p2: float = to_px.call(float(r.x))
				if _free(used, p2, 14.0):
					used.append(p2)
					_icon_radar(Vector2(p2, ly - 13))
		for m in MapDB.mounds(map):
			var p3: float = to_px.call(float(m))
			if _free(used, p3, 14.0):
				used.append(p3)
				_icon_mound(Vector2(p3, ly - 12))
		for b in MapDB.bridges(map):
			var p4: float = to_px.call(float(b))
			if _free(used, p4, 14.0):
				used.append(p4)
				_icon_bridge(Vector2(p4, ly - 12))
		for c in MapDB.climbs(map):
			var p5: float = to_px.call(float(c.x))
			if _free(used, p5, 22.0):
				used.append(p5)
				_icon_climb(Vector2(p5, ly - 11), int(c.pct))
	# Inicio y meta
	_ctext(Vector2(lx, ly - 14), "CARGA", 9, HudTheme.INK_DIM, true)
	_icon_flag(Vector2(rx, ly - 13))
	# Camión
	var tc := Vector2(tp, ly)
	draw_circle(tc, 7.5, Color(0.05, 0.05, 0.05))
	draw_circle(tc, 6.0, HudTheme.ACCENT)
	draw_colored_polygon(PackedVector2Array([tc + Vector2(3, -3.5), tc + Vector2(8.5, 0), tc + Vector2(3, 3.5)]), Color(0.05, 0.05, 0.05))

func _free(used: Array, p: float, gap: float) -> bool:
	for u in used:
		if absf(float(u) - p) < gap:
			return false
	return true

## "Gasolinera en 1,2 km" (lo más cercano por delante: parada, radar señalizado u obstáculo).
func _next_event(tx: float) -> String:
	var best := INF
	var label := ""
	for st in rules.stops:
		var d := float(st.x) - tx
		if d > 60.0 and d < best and not st.get("base", false):
			best = d
			label = "Gasolinera" if st.kind == "fuel" else "Área de descanso"
	for r in rules.radars:
		var d2 := float(r.x) - tx
		if d2 > 0.0 and d2 < best and not r.hidden:
			best = d2
			label = "Radar"
	if label == "":
		var dp: float = main.PAD_ZONE.x - tx
		return ("Descarga en %s" % main._metres_text(dp)) if dp > 0.0 else ""
	return "%s en %s" % [label, main._metres_text(best)]

# ---------------------------------------------------------------- iconos
func _badge(c: Vector2, col: Color, r := 8.5) -> void:
	draw_circle(c, r + 1.2, Color(0.02, 0.02, 0.02))
	draw_circle(c, r, col)

func _icon_fuel(c: Vector2) -> void:
	_badge(c, Color(0.12, 0.62, 0.3))
	draw_rect(Rect2(c + Vector2(-4.5, -5), Vector2(6, 10)), Color.WHITE)
	draw_rect(Rect2(c + Vector2(-3.5, -4), Vector2(4, 3)), Color(0.12, 0.62, 0.3))
	draw_line(c + Vector2(1.5, -2), c + Vector2(4.5, 0), Color.WHITE, 1.5)
	draw_line(c + Vector2(4.5, 0), c + Vector2(4.5, 4), Color.WHITE, 1.5)

func _icon_rest(c: Vector2) -> void:
	draw_rect(Rect2(c - Vector2(9, 9), Vector2(18, 18)), Color(0.02, 0.02, 0.02))
	draw_rect(Rect2(c - Vector2(8, 8), Vector2(16, 16)), Color(0.1, 0.35, 0.8))
	_ctext(c + Vector2(0, 0.5), "P", 13, Color.WHITE, true)

func _icon_radar(c: Vector2) -> void:
	_badge(c, Color(0.25, 0.27, 0.3), 7.5)
	draw_rect(Rect2(c + Vector2(-4.5, -3), Vector2(7, 6)), Color.WHITE)
	draw_circle(c + Vector2(-1, 0), 1.8, Color(0.25, 0.27, 0.3))
	draw_colored_polygon(PackedVector2Array([c + Vector2(2.5, -1.5), c + Vector2(5.5, -3.5), c + Vector2(5.5, 3.5), c + Vector2(2.5, 1.5)]), Color.WHITE)

func _icon_climb(c: Vector2, pct: int) -> void:
	var up := pct > 0
	var col := Color(1.0, 0.7, 0.15) if up else Color(0.55, 0.75, 1.0)
	var tri := PackedVector2Array([c + Vector2(-6, 4), c + Vector2(6, 4), c + Vector2(6 if up else -6, -5)])
	draw_colored_polygon(tri, col)
	_ctext(c + Vector2(0, -10), "%d%%" % absi(pct), 9, col, true)

func _icon_mound(c: Vector2) -> void:
	var pts := PackedVector2Array()
	for i in 9:
		var t := i / 8.0
		pts.append(c + Vector2(-8 + 16 * t, 5 - sin(t * PI) * 9))
	draw_colored_polygon(pts, Color(0.72, 0.5, 0.3))

func _icon_bridge(c: Vector2) -> void:
	var col := Color(0.75, 0.78, 0.82)
	draw_rect(Rect2(c + Vector2(-8, -6), Vector2(16, 3)), col)
	draw_rect(Rect2(c + Vector2(-8, -6), Vector2(3, 11)), col)
	draw_rect(Rect2(c + Vector2(5, -6), Vector2(3, 11)), col)

func _icon_flag(c: Vector2) -> void:
	draw_line(c + Vector2(-5, 8), c + Vector2(-5, -8), Color.WHITE, 1.5)
	for i in 3:
		for j in 2:
			var col := Color.WHITE if (i + j) % 2 == 0 else Color(0.1, 0.1, 0.1)
			draw_rect(Rect2(c + Vector2(-4 + i * 4, -8 + j * 4), Vector2(4, 4)), col)
