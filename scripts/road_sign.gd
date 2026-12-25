class_name RoadSign
extends Node2D
## Señales de la ruta dibujadas por código (nítidas a cualquier zoom): límite de velocidad,
## aviso de radar, poste del radar, cartel de servicios (gasolinera / área de descanso) y el
## mobiliario del área de descanso. El origen es el pie del poste, sobre el terreno.

var kind := "limit"            # limit · radar_warn · radar · services · rest_area
var value := 0                 # km/h del límite
var text := ""                 # texto del cartel de servicios
var icon := ""                 # "fuel" o "rest"
var light := 0                 # semáforo de obras: 0 verde, 1 ámbar, 2 rojo

const RED := Color(0.82, 0.08, 0.06)
const BLUE := Color(0.08, 0.3, 0.72)
const POLE := Color(0.55, 0.57, 0.6)

static func make(parent: Node, k: String, foot: Vector2, v := 0, t := "", ic := "") -> RoadSign:
	var s := RoadSign.new()
	s.kind = k
	s.value = v
	s.text = t
	s.icon = ic
	s.position = foot
	s.z_index = -2
	parent.add_child(s)
	return s

func _font() -> Font:
	return HudTheme.FONT_BOLD

func _ctext(c: Vector2, t: String, size: int, col: Color) -> void:
	var f := _font()
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size)
	draw_string(f, c + Vector2(-w.x * 0.5, size * 0.36), t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

func _pole(h: float) -> void:
	draw_rect(Rect2(Vector2(-2.5, -h), Vector2(5, h + 4)), POLE)
	draw_rect(Rect2(Vector2(-2.5, -h), Vector2(1.6, h + 4)), POLE.lightened(0.3))

func _draw() -> void:
	_draw_works()
	match kind:
		"limit":
			_pole(118)
			var c := Vector2(0, -134)
			draw_circle(c, 27, Color(0.15, 0.15, 0.15))
			draw_circle(c, 26, Color.WHITE)
			draw_circle(c, 23.5, RED)
			draw_circle(c, 17.5, Color.WHITE)
			_ctext(c, str(value), 22 if value < 100 else 18, Color(0.06, 0.06, 0.06))
		"radar_warn":
			_pole(112)
			var r := Rect2(Vector2(-30, -168), Vector2(60, 56))
			draw_rect(r.grow(1.5), Color(0.15, 0.15, 0.15))
			draw_rect(r, BLUE)
			draw_rect(r.grow(-3), Color.WHITE, false, 1.5)
			_camera(Vector2(0, -147), 1.0, Color.WHITE)
			_ctext(Vector2(0, -122), "RADAR", 11, Color.WHITE)
		"radar":
			# Cabina del radar fijo sobre un poste gris
			draw_rect(Rect2(Vector2(-4, -150), Vector2(8, 154)), Color(0.42, 0.44, 0.47))
			var b := Rect2(Vector2(-20, -196), Vector2(40, 52))
			draw_rect(b.grow(1.5), Color(0.1, 0.1, 0.1))
			draw_rect(b, Color(0.86, 0.86, 0.82))
			draw_rect(Rect2(b.position + Vector2(0, 30), Vector2(40, 8)), Color(0.95, 0.75, 0.05))
			draw_circle(b.position + Vector2(20, 16), 9, Color(0.1, 0.1, 0.12))
			draw_circle(b.position + Vector2(20, 16), 5, Color(0.25, 0.35, 0.5))
			draw_circle(b.position + Vector2(18, 14), 1.8, Color(1, 1, 1, 0.7))
		"services":
			_pole(130)
			var r2 := Rect2(Vector2(-58, -214), Vector2(116, 86))
			draw_rect(r2.grow(1.5), Color(0.15, 0.15, 0.15))
			draw_rect(r2, BLUE)
			draw_rect(r2.grow(-3), Color.WHITE, false, 1.5)
			var ic := Vector2(0, -188)
			if icon == "fuel":
				_pump(ic, Color.WHITE)
			else:
				_ctext(ic + Vector2(0, 2), "P", 34, Color.WHITE)
			_ctext(Vector2(0, -152), text, 12, Color.WHITE)
			_ctext(Vector2(0, -137), "ÁREA DE DESCANSO" if icon == "rest" else "GASÓLEO · ADBLUE", 9, Color(1, 1, 1, 0.85))
		"rest_area":
			# Merendero: mesa con bancos y papelera
			var g := Color(0.42, 0.28, 0.16)
			draw_rect(Rect2(Vector2(-60, -34), Vector2(90, 7)), g)
			draw_rect(Rect2(Vector2(-52, -27), Vector2(6, 27)), g.darkened(0.2))
			draw_rect(Rect2(Vector2(16, -27), Vector2(6, 27)), g.darkened(0.2))
			draw_rect(Rect2(Vector2(-74, -16), Vector2(118, 5)), g.lightened(0.1))
			draw_rect(Rect2(Vector2(54, -26), Vector2(16, 26)), Color(0.2, 0.45, 0.25))
			draw_rect(Rect2(Vector2(52, -29), Vector2(20, 4)), Color(0.15, 0.3, 0.18))

## Cambia la luz del semáforo de obras.
func set_light(v: int) -> void:
	if v != light:
		light = v
		queue_redraw()

func _draw_works() -> void:
	match kind:
		"works_warn":
			# Triángulo de obras sobre fondo amarillo, con la distancia debajo
			_pole(110)
			var c := Vector2(0, -150)
			var tri := PackedVector2Array([c + Vector2(0, -34), c + Vector2(36, 28), c + Vector2(-36, 28)])
			draw_colored_polygon(tri, RED)
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -22), c + Vector2(25, 21), c + Vector2(-25, 21)]), Color(1.0, 0.82, 0.1))
			# Obrero con pala (pictograma)
			draw_circle(c + Vector2(-3, -6), 3.6, Color(0.06, 0.06, 0.06))
			draw_line(c + Vector2(-3, -2), c + Vector2(-6, 10), Color(0.06, 0.06, 0.06), 3.5)
			draw_line(c + Vector2(-4, 2), c + Vector2(8, 8), Color(0.06, 0.06, 0.06), 2.5)
			draw_line(c + Vector2(-6, 10), c + Vector2(-11, 18), Color(0.06, 0.06, 0.06), 3.0)
			draw_line(c + Vector2(-6, 10), c + Vector2(0, 18), Color(0.06, 0.06, 0.06), 3.0)
			draw_colored_polygon(PackedVector2Array([c + Vector2(6, 12), c + Vector2(17, 18), c + Vector2(4, 18)]), Color(0.06, 0.06, 0.06))
			var r := Rect2(Vector2(-40, -118), Vector2(80, 20))
			draw_rect(r.grow(1.5), Color(0.15, 0.15, 0.15))
			draw_rect(r, Color.WHITE)
			_ctext(r.get_center(), text, 12, Color(0.06, 0.06, 0.06))
		"works_light":
			# Semáforo portátil de obra: trípode amarillo y tres luces; línea de detención en el suelo
			draw_rect(Rect2(Vector2(-26, -6), Vector2(52, 6)), Color(0.9, 0.72, 0.05))
			draw_rect(Rect2(Vector2(-3, -120), Vector2(6, 116)), Color(0.9, 0.72, 0.05))
			var b := Rect2(Vector2(-17, -214), Vector2(34, 96))
			draw_rect(b.grow(2.0), Color(0.9, 0.72, 0.05))
			draw_rect(b, Color(0.07, 0.07, 0.08))
			var cols := [Color(0.1, 0.95, 0.3), Color(1.0, 0.7, 0.05), Color(1.0, 0.12, 0.08)]
			for i in 3:
				var cc := b.position + Vector2(17, 18 + (2 - i) * 30)
				var on := light == i
				if on:
					draw_circle(cc, 20.0, Color(cols[i], 0.22))
				draw_circle(cc, 11.5, cols[i] if on else Color(cols[i].darkened(0.82), 1.0))
			draw_rect(Rect2(Vector2(-4, 2), Vector2(8, 5)), Color(1, 1, 1, 0.9))
		"works_site":
			# Tramo en obras en el carril del fondo: vallas rojiblancas, conos y un montón de grava
			var n := int(value)
			for i in n:
				var x := i * 150.0
				draw_rect(Rect2(Vector2(x + 8, -44), Vector2(4, 44)), Color(0.5, 0.5, 0.52))
				draw_rect(Rect2(Vector2(x + 96, -44), Vector2(4, 44)), Color(0.5, 0.5, 0.52))
				for j in 6:
					draw_rect(Rect2(Vector2(x + j * 18.0, -46), Vector2(18, 15)), RED if j % 2 == 0 else Color.WHITE)
				var cx := x + 128.0
				draw_colored_polygon(PackedVector2Array([Vector2(cx - 9, 0), Vector2(cx + 9, 0), Vector2(cx + 2.5, -30), Vector2(cx - 2.5, -30)]), Color(1.0, 0.42, 0.05))
				draw_rect(Rect2(Vector2(cx - 5.5, -17), Vector2(11, 5)), Color.WHITE)
				draw_rect(Rect2(Vector2(cx - 12, -3), Vector2(24, 4)), Color(0.15, 0.15, 0.16))
			var gx := n * 75.0
			var pile := PackedVector2Array()
			for k in 13:
				var t := k / 12.0
				pile.append(Vector2(gx - 70.0 + 140.0 * t, -46.0 - sin(t * PI) * 44.0))
			pile.append(Vector2(gx + 70, -46))
			draw_colored_polygon(pile, Color(0.45, 0.43, 0.4))

func _camera(c: Vector2, k: float, col: Color) -> void:
	draw_rect(Rect2(c + Vector2(-13, -8) * k, Vector2(22, 15) * k), col)
	draw_colored_polygon(PackedVector2Array([c + Vector2(9, -4) * k, c + Vector2(16, -8) * k, c + Vector2(16, 8) * k, c + Vector2(9, 4) * k]), col)
	draw_circle(c + Vector2(-2, -0.5) * k, 4.0 * k, BLUE)

func _pump(c: Vector2, col: Color) -> void:
	draw_rect(Rect2(c + Vector2(-12, -16), Vector2(18, 30)), col)
	draw_rect(Rect2(c + Vector2(-9, -12), Vector2(12, 8)), BLUE)
	draw_line(c + Vector2(6, -8), c + Vector2(13, -2), col, 3.0)
	draw_line(c + Vector2(13, -2), c + Vector2(13, 10), col, 3.0)
