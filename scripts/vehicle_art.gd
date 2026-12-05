class_name VehicleArt
extends Node
## "Piel" de sprites para el camión y el remolque (arte generado con Higgsfield, original).
## No toca la física: oculta los Polygon2D de truck.gd / trailer.gd / truck_art.gd y
## cuelga Sprite2D de los mismos RigidBody2D, alineando los pasos de rueda con los ejes.

const ART := "res://art/"
const FILTER := CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

# Orden de dibujo (z absoluto)
const Z_WHEEL := 1
const Z_CAB := 2
const Z_TRAILER_FRAME := 3
const Z_BED_BACK := 4
const Z_CRATE := 5
const Z_BED_FRONT := 6

## Datos medidos sobre cada textura de tractora (px de la textura de 1024 de ancho):
## centro X del paso de rueda trasero y delantero, Y de la parte alta del paso trasero,
## boca del tubo de escape y piloto trasero.
const CABS := {
	"red": {"tex": "cab_red.png", "rear": 137.65, "front": 835.7, "apex": 459.0, "stack": Vector2(527, 14), "tail": Vector2(12, 438)},
	"blue": {"tex": "cab_blue.png", "rear": 143.5, "front": 842.9, "apex": 467.2, "stack": Vector2(517, 14), "tail": Vector2(10, 450)},
}
const CAB_APEX_Y := 25.0          # Y local del chasis donde queda lo alto del paso de rueda

# Chasis de remolque (tframe.png, 1024x248): pasos de rueda y parte alta del paso
const TF_ARCH := [167.6, 335.2]
const TF_APEX := 151.6
## Las ruedas del remolque quedan con el centro en y≈29,5 (radio 22): lo alto del paso de rueda va justo
## encima de la rueda. (Con 25 las ruedas quedaban metidas en el chasis y las patas llegaban al suelo.)
const TF_APEX_Y := 6.5

static var cab_skin := "red"

static func tex(name: String) -> Texture2D:
	return load(ART + name)

static func sprite(parent: Node, texture: Texture2D, z: int) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = texture
	s.centered = false
	s.z_index = z
	s.z_as_relative = false
	s.texture_filter = FILTER
	parent.add_child(s)
	return s

## Oculta el dibujo de polígonos. Respeta las luces (Polygon2D con z_index >= 4,
## de truck_lights.gd) y cualquier nodo que no sea Polygon2D/Line2D.
static func hide_shapes(node: Node, keep: Array = []) -> void:
	for c in node.get_children():
		if (c is Polygon2D or c is Line2D) and not keep.has(c) and c.z_index < 4:
			c.visible = false

## Bocanada de humo suave (círculo difuminado) para las partículas del escape.
static func smoke_texture() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.9))
	g.set_color(1, Color(1, 1, 1, 0.0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.5, 0.0)
	t.width = 64
	t.height = 64
	return t

static func skin_wheel(w: RigidBody2D) -> void:
	hide_shapes(w)
	var r := 24.0
	for c in w.get_children():
		if c is CollisionShape2D and c.shape is CircleShape2D:
			r = c.shape.radius
	var s := sprite(w, tex("wheel.png"), Z_WHEEL)
	s.centered = true
	s.scale = Vector2.ONE * (2.0 * r / s.texture.get_width())

# ---------------------------------------------------------------- camión
static func skin_truck(truck: Truck, skin := "") -> void:
	if skin == "":
		skin = cab_skin
	var d: Dictionary = CABS[skin]
	var c := truck.chassis
	hide_shapes(c)
	var s := sprite(c, tex(d.tex), Z_CAB)
	var k: float = (Truck.WHEEL_X[1] - Truck.WHEEL_X[0]) / (d.front - d.rear)
	s.scale = Vector2(k, k)
	s.position = Vector2(Truck.WHEEL_X[0] - d.rear * k, CAB_APEX_Y - d.apex * k)
	var to_local := func(p: Vector2) -> Vector2: return s.position + p * k
	# Humo saliendo de la boca del escape dibujado
	truck.exhaust.position = to_local.call(d.stack)
	truck.exhaust.texture = smoke_texture()
	truck.exhaust.scale_amount_min = 0.35
	truck.exhaust.scale_amount_max = 0.6
	# Piloto de freno: un brillo sobre el piloto del sprite (truck.gd sigue cambiando su color)
	for bl in truck.brake_lights:
		bl.polygon = Util.circle_points(4.5, 12, to_local.call(d.tail))
		bl.z_index = Z_CAB + 1
		bl.z_as_relative = false
	for w in truck.wheels:
		skin_wheel(w)
	var helper := VehicleArt.new()
	helper.name = "VehicleArtHelper"
	helper.set_meta("truck", truck)
	truck.add_child(helper)

## Camión de la flota (TruckDB): sprite sin ruedas, una rueda dibujada por paso de rueda.
## Las ruedas físicas son dos (centro del grupo trasero y del delantero); las dibujadas siguen
## su giro y su recorrido de suspensión. Devuelve las posiciones de las luces en local del chasis.
static func skin_truck_spec(truck: Truck, spec: Dictionary) -> Dictionary:
	var a: Dictionary = spec.art
	var k := TruckDB.scale_of(spec)
	var c := truck.chassis
	hide_shapes(c)
	var s := sprite(c, TruckDB.texture(spec), Z_CAB)
	s.scale = Vector2(k, k)
	s.position = Vector2(truck.visual_rear_x - a.rear * k, TruckDB.ARCH_CY_GAME - a.cy * k)
	var to_local := func(p: Vector2) -> Vector2: return s.position + p * k
	# Humo: boca de la chimenea; si no tiene (escape bajo), sale por debajo detrás de la cabina
	var st = a.get("stack")
	truck.exhaust.position = to_local.call(Vector2(st[0], st[1])) if st != null else to_local.call(Vector2(a.front - a.r * 2.6, a.cy - a.r * 0.6))
	if st == null:
		truck.exhaust.direction = Vector2(-1, 0.2)
	truck.exhaust.texture = smoke_texture()
	truck.exhaust.scale_amount_min = 0.35
	truck.exhaust.scale_amount_max = 0.6
	# Piloto trasero: en la trasera del bastidor, a la altura del paso de rueda (no flotando en el aire)
	var tail: Vector2 = to_local.call(Vector2(a.xl + 8, a.cy - a.r * 0.55))
	for bl in truck.brake_lights:
		bl.polygon = Util.circle_points(4.5, 12, tail)
		bl.z_index = Z_CAB + 1
		bl.z_as_relative = false
	# Ruedas: ocultar las físicas y dibujar una por paso de rueda
	var wtex := tex("wheel.png")
	var visual: Array = []
	for w in truck.wheels:
		hide_shapes(w)
	var nfront := 2 if spec.axles == 4 else 1
	for i in a.arches.size():
		var ws := sprite(c, wtex, Z_WHEEL)
		ws.centered = true
		ws.scale = Vector2.ONE * (2.0 * TruckDB.ARCH_R_GAME * TruckDB.WHEEL_FILL / wtex.get_width())
		var lx: float = to_local.call(Vector2(a.arches[i], 0)).x
		ws.position = Vector2(lx, Truck.WHEEL_Y + Truck.WHEEL_R - TruckDB.ARCH_R_GAME * TruckDB.WHEEL_FILL)
		var phys: int = 1 if i >= a.arches.size() - nfront else 0
		visual.append([ws, lx, phys, 0.0])
	var helper := VehicleArt.new()
	helper.name = "VehicleArtHelper"
	helper.set_meta("truck", truck)
	helper.set_meta("wheels", visual)
	truck.add_child(helper)
	var head: Vector2 = to_local.call(Vector2(a.head[0] - 6, a.head[1]))
	var roof: Vector2 = to_local.call(Vector2(a.roof[0], a.roof[1] + 6))
	return {
		"head": head,
		"front_ind": head + Vector2(-6, 10),
		"markers": [roof + Vector2(-8, 0), roof, roof + Vector2(8, 0)],
		"rear_ind": tail + Vector2(2, 8),
		"reverse": tail + Vector2(0, -6),
		"beacon": roof + Vector2(-a.r * k, -2),
	}

# ---------------------------------------------------------------- remolque
static func skin_trailer(trailer: Trailer) -> void:
	var f := trailer.frame
	hide_shapes(f)
	var fs := sprite(f, tex("tframe.png"), Z_TRAILER_FRAME)
	var wx := [-82.0, -32.0]
	var k: float = (wx[1] - wx[0]) / (TF_ARCH[1] - TF_ARCH[0])
	fs.scale = Vector2(k, k)
	fs.position = Vector2(wx[0] - TF_ARCH[0] * k, TF_APEX_Y - TF_APEX * k)
	for w in trailer.wheels:
		skin_wheel(w)

	# Caja basculante: fondo oscurecido (pared interior) detrás de la carga y,
	# delante, la franja baja del costado + los dos testeros, para que las cajas se vean dentro.
	var b := trailer.bed
	hide_shapes(b)
	var bt := tex("bed.png")
	var bk: float = Trailer.BED_LEN / bt.get_width()
	var h: float = bt.get_height()
	var origin := Vector2(0, -h * bk)
	var back := sprite(b, bt, Z_BED_BACK)
	back.scale = Vector2(bk, bk)
	back.position = origin
	back.modulate = Color(0.55, 0.5, 0.45)
	var rail_y := h * 0.6
	var rail := sprite(b, bt, Z_BED_FRONT)
	rail.region_enabled = true
	rail.region_rect = Rect2(0, rail_y, bt.get_width(), h - rail_y)
	rail.scale = Vector2(bk, bk)
	rail.position = origin + Vector2(0, rail_y * bk)
	var front_wall := sprite(b, bt, Z_BED_FRONT)
	front_wall.region_enabled = true
	front_wall.region_rect = Rect2(900, 0, bt.get_width() - 900, rail_y)
	front_wall.scale = Vector2(bk, bk)
	front_wall.position = origin + Vector2(900 * bk, 0)
	var gate := sprite(b, bt, Z_BED_FRONT)
	gate.region_enabled = true
	gate.region_rect = Rect2(0, 0, 58, rail_y)
	gate.scale = Vector2(bk, bk)
	gate.position = origin
	var helper := VehicleArt.new()
	helper.name = "VehicleArtHelper"
	helper.set_meta("trailer", trailer)
	helper.set_meta("gate", gate)
	trailer.add_child(helper)

# ---------------------------------------------------------------- carga
static func skin_crate(c: RigidBody2D, size := 32.0) -> void:
	hide_shapes(c)
	var s := sprite(c, tex("crate.png"), Z_CRATE)
	s.centered = true
	s.scale = Vector2(size / s.texture.get_width(), size / s.texture.get_height())
	# Variación sutil de tono para que no sean todas iguales
	s.modulate = Color(1, 1, 1).lerp(Color(0.85, 0.78, 0.7), randf())

# ---------------------------------------------------------------- por frame
func _process(delta: float) -> void:
	if has_meta("truck"):
		var t: Truck = get_meta("truck")
		for bl in t.brake_lights:
			bl.visible = bl.color.r > 0.9
		if has_meta("wheels"):
			for v in get_meta("wheels"):
				var w: RigidBody2D = t.wheels[v[2]]
				var lp := t.chassis.to_local(w.global_position)
				v[0].position = Vector2(v[1], lp.y + Truck.WHEEL_R - TruckDB.ARCH_R_GAME * TruckDB.WHEEL_FILL)   # apoyada en el suelo
				# La rueda dibujada es más pequeña que la física: gira más deprisa para no "patinar"
				# (giro = distancia recorrida / radio dibujado)
				v[3] += (w.angular_velocity - t.chassis.angular_velocity) * delta * Truck.WHEEL_R / (TruckDB.ARCH_R_GAME * TruckDB.WHEEL_FILL)
				v[0].rotation = wrapf(v[3], -PI, PI)
	if has_meta("trailer"):
		var tr: Trailer = get_meta("trailer")
		var gate: Sprite2D = get_meta("gate")
		gate.visible = tr.tailgate_vis.visible
