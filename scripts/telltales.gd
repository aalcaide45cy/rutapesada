class_name Telltales
extends RefCounted
## Testigos del cuadro dibujados con vectores (símbolos al estilo ISO 2575, no texto).
## Cada símbolo cabe en un cuadrado de lado 2·s centrado en `c`.

static func _w(s: float) -> float:
	return maxf(1.2, s * 0.15)

static func draw(ci: CanvasItem, id: String, c: Vector2, s: float, col: Color) -> void:
	var w := _w(s)
	match id:
		"park":
			_brake_ring(ci, c, s, col, w)
			_letter(ci, c, s, "P", col)
		"brake":
			_brake_ring(ci, c, s, col, w)
			_letter(ci, c, s, "!", col)
		"brake_temp":
			_brake_ring(ci, c, s, col, w)
			_thermo(ci, c + Vector2(0, -s * 0.05), s * 0.42, col, w * 0.8)
		"stop":
			var r := Rect2(c - Vector2(s, s * 0.55), Vector2(s * 2, s * 1.1))
			ci.draw_rect(r, col, false, w)
			_text(ci, c, "STOP", s * 0.78, col, HudTheme.FONT_BOLD)
		"oil":
			var pts := PackedVector2Array([c + Vector2(-s * 0.85, -s * 0.15), c + Vector2(-s * 0.45, -s * 0.15),
				c + Vector2(-s * 0.3, -s * 0.38), c + Vector2(s * 0.15, -s * 0.38), c + Vector2(s * 0.85, -s * 0.62),
				c + Vector2(s * 0.3, s * 0.35), c + Vector2(-s * 0.45, s * 0.35), c + Vector2(-s * 0.45, s * 0.05),
				c + Vector2(-s * 0.85, s * 0.05)])
			pts.append(pts[0])
			ci.draw_polyline(pts, col, w, true)
			ci.draw_line(c + Vector2(-s * 0.15, -s * 0.38), c + Vector2(-s * 0.15, -s * 0.62), col, w, true)
			ci.draw_line(c + Vector2(-s * 0.35, -s * 0.62), c + Vector2(s * 0.05, -s * 0.62), col, w, true)
			ci.draw_circle(c + Vector2(s * 0.85, -s * 0.05), s * 0.13, col)
		"coolant":
			_thermo(ci, c + Vector2(0, -s * 0.2), s * 0.7, col, w)
			for k in 2:
				var y := c.y + s * (0.55 + k * 0.3)
				var pl := PackedVector2Array()
				for i in 9:
					var x := -s * 0.9 + i * s * 0.225
					pl.append(Vector2(c.x + x, y + sin(i * PI * 0.5) * s * 0.08))
				ci.draw_polyline(pl, col, w * 0.8, true)
		"battery":
			var r := Rect2(c + Vector2(-s * 0.85, -s * 0.45), Vector2(s * 1.7, s * 1.05))
			ci.draw_rect(r, col, false, w)
			ci.draw_rect(Rect2(c + Vector2(-s * 0.6, -s * 0.62), Vector2(s * 0.3, s * 0.17)), col)
			ci.draw_rect(Rect2(c + Vector2(s * 0.3, -s * 0.62), Vector2(s * 0.3, s * 0.17)), col)
			ci.draw_line(c + Vector2(-s * 0.6, 0.05 * s), c + Vector2(-s * 0.2, 0.05 * s), col, w, true)
			ci.draw_line(c + Vector2(-s * 0.4, -0.15 * s), c + Vector2(-s * 0.4, 0.25 * s), col, w, true)
			ci.draw_line(c + Vector2(s * 0.2, 0.05 * s), c + Vector2(s * 0.6, 0.05 * s), col, w, true)
		"engine":
			var e := PackedVector2Array([c + Vector2(-s * 0.55, -s * 0.35), c + Vector2(s * 0.35, -s * 0.35),
				c + Vector2(s * 0.5, -s * 0.15), c + Vector2(s * 0.85, -s * 0.15), c + Vector2(s * 0.85, s * 0.45),
				c + Vector2(s * 0.5, s * 0.45), c + Vector2(s * 0.3, s * 0.6), c + Vector2(-s * 0.4, s * 0.6),
				c + Vector2(-s * 0.55, s * 0.35), c + Vector2(-s * 0.8, s * 0.35), c + Vector2(-s * 0.8, -s * 0.05),
				c + Vector2(-s * 0.55, -s * 0.05)])
			e.append(e[0])
			ci.draw_polyline(e, col, w, true)
			ci.draw_line(c + Vector2(-s * 0.2, -s * 0.35), c + Vector2(-s * 0.2, -s * 0.6), col, w, true)
			ci.draw_line(c + Vector2(-s * 0.45, -s * 0.6), c + Vector2(s * 0.05, -s * 0.6), col, w, true)
		"glow":
			# Bujía de precalentamiento: resistencia en espiral
			var pl := PackedVector2Array()
			for i in 49:
				var t := float(i) / 48.0
				var a := t * TAU * 3.0
				pl.append(c + Vector2(lerpf(-s * 0.75, s * 0.75, t) + sin(a) * s * 0.22, -cos(a) * s * 0.4))
			ci.draw_polyline(pl, col, w, true)
		"fuel":
			ci.draw_rect(Rect2(c + Vector2(-s * 0.7, -s * 0.7), Vector2(s * 0.95, s * 1.45)), col, false, w)
			ci.draw_rect(Rect2(c + Vector2(-s * 0.55, -s * 0.55), Vector2(s * 0.65, s * 0.4)), col)
			ci.draw_polyline(PackedVector2Array([c + Vector2(s * 0.25, -s * 0.2), c + Vector2(s * 0.55, -s * 0.2),
				c + Vector2(s * 0.55, s * 0.45), c + Vector2(s * 0.8, s * 0.45), c + Vector2(s * 0.8, -s * 0.4),
				c + Vector2(s * 0.6, -s * 0.65)]), col, w, true)
		"adblue":
			var d := PackedVector2Array()
			for i in 17:
				var a := PI * i / 16.0
				d.append(c + Vector2(cos(a) * s * 0.42, s * 0.28 + sin(a) * s * 0.42))
			d.append(c + Vector2(0, -s * 0.75))
			d.append(d[0])
			ci.draw_polyline(d, col, w, true)
			for k in 3:
				var y := c.y + s * (0.85 - k * 0.0)
				ci.draw_line(Vector2(c.x - s * 0.9 + k * s * 0.65, y), Vector2(c.x - s * 0.55 + k * s * 0.65, y), col, w, true)
		"diff":
			ci.draw_line(c + Vector2(-s * 0.7, 0), c + Vector2(s * 0.7, 0), col, w, true)
			ci.draw_rect(Rect2(c + Vector2(-s * 0.95, -s * 0.5), Vector2(s * 0.3, s)), col)
			ci.draw_rect(Rect2(c + Vector2(s * 0.65, -s * 0.5), Vector2(s * 0.3, s)), col)
			ci.draw_circle(c, s * 0.32, col, false, w, true)
			ci.draw_line(c + Vector2(-s * 0.22, -s * 0.22), c + Vector2(s * 0.22, s * 0.22), col, w, true)
			ci.draw_line(c + Vector2(-s * 0.22, s * 0.22), c + Vector2(s * 0.22, -s * 0.22), col, w, true)
		"awd":
			for y in [-0.55, 0.55]:
				ci.draw_rect(Rect2(c + Vector2(-s * 0.95, s * y - s * 0.2), Vector2(s * 0.32, s * 0.4)), col)
				ci.draw_rect(Rect2(c + Vector2(s * 0.63, s * y - s * 0.2), Vector2(s * 0.32, s * 0.4)), col)
				ci.draw_line(c + Vector2(-s * 0.63, s * y), c + Vector2(s * 0.63, s * y), col, w, true)
			ci.draw_line(c + Vector2(0, -s * 0.55), c + Vector2(0, s * 0.55), col, w, true)
		"low":
			# Tortuga (marchas muy cortas / reductora)
			var sh := PackedVector2Array()
			for i in 13:
				var a := PI + PI * i / 12.0
				sh.append(c + Vector2(cos(a) * s * 0.62, s * 0.2 + sin(a) * s * 0.55))
			sh.append(sh[0])
			ci.draw_polyline(sh, col, w, true)
			ci.draw_line(c + Vector2(-s * 0.62, s * 0.2), c + Vector2(s * 0.62, s * 0.2), col, w, true)
			ci.draw_circle(c + Vector2(s * 0.82, -s * 0.05), s * 0.17, col)
			ci.draw_line(c + Vector2(-s * 0.4, s * 0.2), c + Vector2(-s * 0.5, s * 0.5), col, w, true)
			ci.draw_line(c + Vector2(s * 0.35, s * 0.2), c + Vector2(s * 0.45, s * 0.5), col, w, true)
			ci.draw_line(c + Vector2(-s * 0.2, -s * 0.05), c + Vector2(s * 0.2, -s * 0.05), col, w * 0.7, true)
		"trailer":
			ci.draw_rect(Rect2(c + Vector2(-s * 0.95, -s * 0.6), Vector2(s * 1.5, s * 0.9)), col, false, w)
			ci.draw_line(c + Vector2(s * 0.55, s * 0.15), c + Vector2(s * 0.95, s * 0.15), col, w, true)
			ci.draw_circle(c + Vector2(-s * 0.6, s * 0.5), s * 0.2, col)
			ci.draw_circle(c + Vector2(-s * 0.1, s * 0.5), s * 0.2, col)
		"beacon":
			var dome := PackedVector2Array()
			for i in 9:
				var a := PI + PI * i / 8.0
				dome.append(c + Vector2(cos(a) * s * 0.4, s * 0.3 + sin(a) * s * 0.5))
			ci.draw_colored_polygon(dome, col)
			ci.draw_rect(Rect2(c + Vector2(-s * 0.55, s * 0.3), Vector2(s * 1.1, s * 0.25)), col)
			for a in [-150.0, -115.0, -65.0, -30.0]:
				var d := Vector2.from_angle(deg_to_rad(a))
				ci.draw_line(c + Vector2(0, s * 0.1) + d * s * 0.62, c + Vector2(0, s * 0.1) + d * s * 0.95, col, w, true)
		"limiter", "cruise":
			ci.draw_arc(c + Vector2(0, s * 0.25), s * 0.75, deg_to_rad(200), deg_to_rad(340), 18, col, w, true)
			var a := deg_to_rad(300.0 if id == "cruise" else 250.0)
			ci.draw_line(c + Vector2(0, s * 0.25), c + Vector2(0, s * 0.25) + Vector2.from_angle(a) * s * 0.6, col, w, true)
			ci.draw_circle(c + Vector2(0, s * 0.25), s * 0.12, col)
			if id == "limiter":
				_text(ci, c + Vector2(0, s * 0.72), "LIM", s * 0.55, col, HudTheme.FONT_BOLD)
			else:
				ci.draw_colored_polygon(PackedVector2Array([c + Vector2(s * 0.5, s * 0.75), c + Vector2(s * 0.95, s * 0.75), c + Vector2(s * 0.72, s * 0.45)]), col)
		"position":
			for sgn in [-1.0, 1.0]:
				var cc := c + Vector2(sgn * s * 0.42, 0)
				ci.draw_arc(cc, s * 0.32, PI * 0.5 if sgn > 0 else -PI * 0.5, PI * 1.5 if sgn > 0 else PI * 0.5, 10, col, w, true)
				for k in 3:
					var y := (k - 1) * s * 0.3
					ci.draw_line(cc + Vector2(sgn * s * 0.1, y), cc + Vector2(sgn * s * 0.5, y), col, w * 0.8, true)
		"lowbeam", "highbeam":
			var lc := c + Vector2(-s * 0.3, 0)
			var lamp := PackedVector2Array()
			for i in 11:
				var a := -PI * 0.5 + PI * i / 10.0
				lamp.append(lc + Vector2(cos(a) * s * 0.45, sin(a) * s * 0.55))
			lamp.append(lamp[0])
			ci.draw_polyline(lamp, col, w, true)
			for k in 4:
				var y := -s * 0.45 + k * s * 0.3
				if id == "highbeam":
					ci.draw_line(Vector2(c.x + s * 0.25, c.y + y), Vector2(c.x + s * 0.95, c.y + y), col, w, true)
				else:
					ci.draw_line(Vector2(c.x + s * 0.25, c.y + y - s * 0.12), Vector2(c.x + s * 0.9, c.y + y + s * 0.1), col, w, true)
		"hazard":
			var tri := PackedVector2Array([c + Vector2(0, -s * 0.85), c + Vector2(s * 0.95, s * 0.75), c + Vector2(-s * 0.95, s * 0.75), c + Vector2(0, -s * 0.85)])
			ci.draw_polyline(tri, col, w * 1.2, true)
			var tri2 := PackedVector2Array([c + Vector2(0, -s * 0.3), c + Vector2(s * 0.45, s * 0.45), c + Vector2(-s * 0.45, s * 0.45), c + Vector2(0, -s * 0.3)])
			ci.draw_polyline(tri2, col, w, true)
		"ind_l", "ind_r":
			var sg := -1.0 if id == "ind_l" else 1.0
			var arrow := PackedVector2Array([c + Vector2(sg * s, 0), c + Vector2(sg * s * 0.15, -s * 0.8), c + Vector2(sg * s * 0.15, -s * 0.35),
				c + Vector2(-sg * s * 0.9, -s * 0.35), c + Vector2(-sg * s * 0.9, s * 0.35), c + Vector2(sg * s * 0.15, s * 0.35), c + Vector2(sg * s * 0.15, s * 0.8)])
			ci.draw_colored_polygon(arrow, col)

static func _brake_ring(ci: CanvasItem, c: Vector2, s: float, col: Color, w: float) -> void:
	ci.draw_arc(c, s * 0.58, 0, TAU, 28, col, w, true)
	ci.draw_arc(c, s * 0.88, deg_to_rad(130), deg_to_rad(230), 10, col, w, true)
	ci.draw_arc(c, s * 0.88, deg_to_rad(-50), deg_to_rad(50), 10, col, w, true)

static func _thermo(ci: CanvasItem, c: Vector2, s: float, col: Color, w: float) -> void:
	ci.draw_line(c + Vector2(0, -s * 0.9), c + Vector2(0, s * 0.45), col, w * 1.3, true)
	ci.draw_circle(c + Vector2(0, s * 0.6), s * 0.3, col)
	for k in 3:
		var y := -s * 0.75 + k * s * 0.35
		ci.draw_line(c + Vector2(s * 0.12, y), c + Vector2(s * 0.42, y), col, w * 0.8, true)

static func _letter(ci: CanvasItem, c: Vector2, s: float, t: String, col: Color) -> void:
	_text(ci, c, t, s * 0.95, col, HudTheme.FONT_BOLD)

## Texto centrado en `c` (vertical y horizontalmente).
static func _text(ci: CanvasItem, c: Vector2, t: String, size: float, col: Color, font: Font) -> void:
	var fs := int(round(size))
	var sz := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var asc := font.get_ascent(fs)
	var desc := font.get_descent(fs)
	ci.draw_string(font, Vector2(c.x - sz.x * 0.5, c.y + (asc - desc) * 0.5 - fs * 0.06), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
