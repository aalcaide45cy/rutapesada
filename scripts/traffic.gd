class_name Traffic
extends Node2D
## Tráfico de la carretera: otros camiones que circulan por el carril del fondo, en los dos sentidos.
## No chocan con el jugador (van por el otro carril): dan vida a la ruta y referencia de velocidad.
## Se dibujan con los mismos camiones del concesionario, algo más pequeños y apagados (más lejos).

const DEPTH := 0.84                    # tamaño respecto al camión del jugador (carril del fondo)
const LANE_UP := 11.0                  # px por encima de la calzada del jugador
const TINT := Color(0.74, 0.77, 0.83)
const BOX_COLORS := [Color(0.86, 0.87, 0.88), Color(0.2, 0.36, 0.6), Color(0.62, 0.16, 0.14), Color(0.2, 0.45, 0.3), Color(0.85, 0.62, 0.15), Color(0.3, 0.31, 0.34)]

var main: Node
var density := 1.0                     # vehículos a la vez, aprox. (según la zona)
var _cars: Array = []                  # {node, v, len}
var _rng := RandomNumberGenerator.new()
var _wait := 2.0

func _ready() -> void:
	z_index = -1
	_rng.randomize()

func _process(delta: float) -> void:
	if main == null or not is_instance_valid(main.cam):
		return
	var cx: float = main.cam.global_position.x
	var half: float = 760.0 / main.cam.zoom.x
	for i in range(_cars.size() - 1, -1, -1):
		var c: Dictionary = _cars[i]
		var n: Node2D = c.node
		n.position.x += float(c.v) * delta
		_place(n, float(c.len))
		for w in c.wheels:
			w.rotation += float(c.v) * delta / 20.0
		if absf(n.position.x - cx) > half + 2600.0:
			n.queue_free()
			_cars.remove_at(i)
	_wait -= delta
	if _wait <= 0.0 and _cars.size() < int(ceil(density * 2.0)):
		_wait = _rng.randf_range(5.0, 16.0) / maxf(0.2, density)
		_spawn(cx, half)

## Apoya el vehículo en la calzada, con la inclinación del tramo que pisa.
func _place(n: Node2D, length: float) -> void:
	var x := n.position.x
	var y0: float = main.height_at(x - length * 0.4)
	var y1: float = main.height_at(x + length * 0.4)
	n.position.y = (y0 + y1) * 0.5 - LANE_UP
	n.rotation = atan2(y1 - y0, length * 0.8)

func _spawn(cx: float, half: float, force := 0, at := 0.0) -> void:
	var oncoming := _rng.randf() < 0.6 if force == 0 else force < 0
	var pv: float = main.truck.speed()
	var v := _rng.randf_range(55.0, 85.0) * TruckSystems.PX_PER_KMH * (-1.0 if oncoming else 1.0)
	# Los del mismo sentido salen por detrás si van más deprisa que el jugador, o por delante si van más lentos
	var side := 1.0 if oncoming else (-1.0 if v > pv else 1.0)
	var x := cx + side * (half + 700.0)
	if force != 0:
		x = at
		v = 0.0
	elif x < main.WORLD_X.x + 2500.0 or x > main.PAD_ZONE.x - 1500.0:
		return
	var spec: Dictionary = TruckDB.TRUCKS[_rng.randi() % TruckDB.TRUCKS.size()]
	var n := Node2D.new()
	n.modulate = TINT
	var k := TruckDB.scale_of(spec) * DEPTH
	var tex := TruckDB.texture(spec)
	var a: Dictionary = spec.art
	var body := Node2D.new()             # todo se dibuja mirando a la derecha y se voltea entero
	n.add_child(body)
	var wheels: Array = []
	var wr := float(a.r) * TruckDB.WHEEL_FILL * k
	var ground := 0.0
	var front_x := float(a.front) * k
	var wtex: Texture2D = load("res://art/wheel.png")
	for ax in a.arches:
		var w := Sprite2D.new()
		w.texture = wtex
		w.scale = Vector2.ONE * (wr * 2.0 / wtex.get_width())
		w.position = Vector2(float(ax) * k - front_x, ground - wr)
		body.add_child(w)
		wheels.append(w)
	var s := Sprite2D.new()
	s.texture = tex
	s.centered = false
	s.scale = Vector2(k, k)
	s.position = Vector2(-front_x, ground - wr - float(a.cy) * k)
	body.add_child(s)
	var length := float(tex.get_width()) * k
	if _rng.randf() < 0.65 or force != 0:
		length += _box_trailer(body, Vector2(float(a.rear) * k - front_x, ground), wr, wtex, wheels)
	if oncoming:
		body.scale.x = -1.0
	n.position.x = x
	add_child(n)
	_place(n, length)
	_cars.append({"node": n, "v": v, "len": length, "wheels": wheels})

## Semirremolque de caja cerrada dibujado por código (sobre la quinta rueda, hacia atrás).
func _box_trailer(body: Node2D, fifth: Vector2, wr: float, wtex: Texture2D, wheels: Array) -> float:
	var col: Color = BOX_COLORS[_rng.randi() % BOX_COLORS.size()]
	var L := _rng.randf_range(300.0, 360.0) * DEPTH
	var H := 104.0 * DEPTH
	var floor_y := fifth.y - wr * 2.0 - 8.0
	var x1 := fifth.x + 46.0 * DEPTH        # frente de la caja, sobre la quinta rueda
	var x0 := x1 - L
	# Bastidor y bajos
	var frame := Polygon2D.new()
	frame.polygon = PackedVector2Array([Vector2(x0, floor_y), Vector2(x1, floor_y), Vector2(x1, floor_y + 9), Vector2(x0, floor_y + 9)])
	frame.color = Color(0.13, 0.13, 0.15)
	body.add_child(frame)
	for i in 3:
		var w := Sprite2D.new()
		w.texture = wtex
		w.scale = Vector2.ONE * (wr * 2.0 / wtex.get_width())
		w.position = Vector2(x0 + 42.0 * DEPTH + i * (wr * 2.0 + 5.0), fifth.y - wr)
		body.add_child(w)
		wheels.append(w)
	# Patas de apoyo recogidas, cajón de palés y barra antiempotramiento
	_rect(body, Rect2(x1 - 78.0 * DEPTH, floor_y + 9, 7, 20), Color(0.2, 0.2, 0.22))
	_rect(body, Rect2(x0 + L * 0.42, floor_y + 9, 62.0 * DEPTH, 20), Color(0.17, 0.17, 0.19))
	_rect(body, Rect2(x0 + 2, floor_y + 9, 5, 22), Color(0.2, 0.2, 0.22))
	_rect(body, Rect2(x0, floor_y + 29, 16, 4), Color(0.75, 0.75, 0.75))
	# Caja de lona: sombreado vertical, cantoneras, montantes, franja de color y tensores
	var box := Polygon2D.new()
	box.polygon = PackedVector2Array([Vector2(x0, floor_y - H), Vector2(x1 - 10, floor_y - H), Vector2(x1, floor_y - H + 12), Vector2(x1, floor_y), Vector2(x0, floor_y)])
	box.vertex_colors = PackedColorArray([col.lightened(0.16), col.lightened(0.16), col.lightened(0.1), col.darkened(0.24), col.darkened(0.24)])
	body.add_child(box)
	var accent := col.lightened(0.45) if col.v < 0.6 else col.darkened(0.35)
	_rect(body, Rect2(x0 + 6, floor_y - H * 0.62, L - 22, H * 0.16), Color(accent, 0.55))
	_rect(body, Rect2(x0 + 6, floor_y - H * 0.42, L - 22, 2.5), Color(accent, 0.45))
	_rect(body, Rect2(x0, floor_y - H, L - 10, 5), col.darkened(0.5))
	_rect(body, Rect2(x0, floor_y - 6, L, 6), col.darkened(0.55))
	var np := int(L / 44.0)
	for i in np + 1:
		var xx := x0 + (L - 4.0) * i / np
		_rect(body, Rect2(xx, floor_y - H + 5, 2.5 if i > 0 and i < np else 4.0, H - 11), Color(col.darkened(0.38), 0.55 if i > 0 and i < np else 1.0))
		if i < np:
			for kx in 3:
				_rect(body, Rect2(xx + 9.0 + kx * 11.0, floor_y - 12, 2, 6), Color(0.1, 0.1, 0.1, 0.6))
	var lamp := Polygon2D.new()
	lamp.polygon = PackedVector2Array([Vector2(x0 - 1, floor_y + 1), Vector2(x0 + 5, floor_y + 1), Vector2(x0 + 5, floor_y + 8), Vector2(x0 - 1, floor_y + 8)])
	lamp.color = Color(0.9, 0.1, 0.08)
	body.add_child(lamp)
	return L

func _rect(parent: Node2D, r: Rect2, col: Color) -> void:
	var p := Polygon2D.new()
	p.polygon = PackedVector2Array([r.position, r.position + Vector2(r.size.x, 0), r.end, r.position + Vector2(0, r.size.y)])
	p.color = col
	parent.add_child(p)
