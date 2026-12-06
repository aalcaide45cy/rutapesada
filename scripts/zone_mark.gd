class_name ZoneMark
extends Node2D
## Marca pintada en el suelo para saber dónde dejar el camión: un recuadro sobre la calzada con
## líneas discontinuas, flechas en los extremos y un rótulo. Amarillo mientras no estás bien
## colocado; verde cuando el punto que cuenta (remolque o cabina) está dentro y vas parado.

const OFF := Color(1.0, 0.78, 0.15)
const ON := Color(0.32, 0.95, 0.45)
const TOP := -24.0          # borde de atrás del recuadro (sobre la calzada, en vista lateral)
const BOTTOM := 6.0         # borde de delante (justo por debajo de la línea de apoyo)
const STEP := 32.0

var x0 := 0.0
var x1 := 0.0
var text := ""
var height: Callable        # func(x) -> y de la calzada
var check: Callable         # func() -> 0 fuera, 1 dentro pero moviéndose, 2 bien colocado
var state := -1
var _t := 0.0
var _label: Label

static func make(parent: Node, a: float, b: float, caption: String, h: Callable, ok: Callable) -> ZoneMark:
	var z := ZoneMark.new()
	z.x0 = a
	z.x1 = b
	z.text = caption
	z.height = h
	z.check = ok
	parent.add_child(z)
	return z

func _ready() -> void:
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 17)
	_label.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.05))
	_label.add_theme_constant_override("outline_size", 6)
	var f := load("res://fonts/BarlowSemiCondensed-Bold.ttf") if ResourceLoader.exists("res://fonts/BarlowSemiCondensed-Bold.ttf") else null
	if f:
		_label.add_theme_font_override("font", f)
	add_child(_label)
	_set_state(0)

func _process(delta: float) -> void:
	_t += delta
	var s: int = check.call() if check.is_valid() else 0
	if s != state:
		_set_state(s)
	if state == 1:
		queue_redraw()          # parpadeo suave mientras estás dentro pero aún te mueves

func _set_state(s: int) -> void:
	state = s
	var c := ON if s == 2 else OFF
	_label.text = (text + "  ✔") if s == 2 else text
	_label.add_theme_color_override("font_color", c)
	_label.reset_size()
	var mx := (x0 + x1) * 0.5
	_label.position = Vector2(mx - _label.get_minimum_size().x * 0.5, float(height.call(mx)) + BOTTOM + 8.0)
	queue_redraw()

func _draw() -> void:
	var c := ON if state == 2 else OFF
	if state == 1:
		c = OFF.lerp(ON, 0.5 + 0.5 * sin(_t * 9.0))
	var back := PackedVector2Array()
	var front := PackedVector2Array()
	var x := x0
	while x < x1:
		var y: float = height.call(x)
		back.append(Vector2(x, y + TOP))
		front.append(Vector2(x, y + BOTTOM))
		x += STEP
	back.append(Vector2(x1, float(height.call(x1)) + TOP))
	front.append(Vector2(x1, float(height.call(x1)) + BOTTOM))
	# Relleno translúcido
	var poly := back.duplicate()
	var rev := front.duplicate()
	rev.reverse()
	poly.append_array(rev)
	var fill := c
	fill.a = 0.22 if state == 2 else 0.13
	draw_colored_polygon(poly, fill)
	# Bordes: largos discontinuos (como las plazas de un aparcamiento) y extremos continuos
	_dashed(back, c, 4.0)
	_dashed(front, c, 5.0)
	for e in [0, back.size() - 1]:
		draw_line(back[e], front[e], c, 6.0)
	# Flechas hacia dentro en los extremos y raya del centro
	var mx := (x0 + x1) * 0.5
	var my: float = height.call(mx)
	draw_line(Vector2(mx, my + TOP + 4.0), Vector2(mx, my + BOTTOM - 4.0), c, 3.0)
	for side in [-1.0, 1.0]:
		var ex: float = x0 if side < 0.0 else x1
		var ey: float = float(height.call(ex)) + (TOP + BOTTOM) * 0.5
		var tip := Vector2(ex - side * 46.0, ey)
		var base := Vector2(ex - side * 18.0, ey)
		draw_colored_polygon(PackedVector2Array([tip, base + Vector2(0, -11), base + Vector2(0, 11)]), c)

func _dashed(pts: PackedVector2Array, c: Color, w: float) -> void:
	for i in range(pts.size() - 1):
		if i % 2 == 0:
			draw_line(pts[i], pts[i + 1], c, w)
