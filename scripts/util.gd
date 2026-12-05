class_name Util
extends RefCounted
## Helpers to build placeholder shapes and bodies from code.

const L_TERRAIN := 1
const L_VEHICLE := 2
const L_CRATE := 4
const L_BELLY := 8      # lomo central de los montículos: solo chasis y remolque

static func rect_points(size: Vector2, center := Vector2.ZERO) -> PackedVector2Array:
	var h := size * 0.5
	return PackedVector2Array([
		center + Vector2(-h.x, -h.y), center + Vector2(h.x, -h.y),
		center + Vector2(h.x, h.y), center + Vector2(-h.x, h.y)])

static func circle_points(r: float, n := 24, center := Vector2.ZERO) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		pts.append(center + Vector2.from_angle(TAU * i / n) * r)
	return pts

static func add_poly(parent: Node, pts: PackedVector2Array, color: Color, z := 0) -> Polygon2D:
	var p := Polygon2D.new()
	p.polygon = pts
	p.color = color
	p.z_index = z
	parent.add_child(p)
	return p

static func add_box(body: Node, size: Vector2, center: Vector2, color: Color, visual := true) -> CollisionShape2D:
	var cs := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = size
	cs.shape = shape
	cs.position = center
	body.add_child(cs)
	if visual:
		add_poly(body, rect_points(size, center), color)
	return cs

static func material(friction: float, bounce := 0.0) -> PhysicsMaterial:
	var m := PhysicsMaterial.new()
	m.friction = friction
	m.bounce = bounce
	return m

static func make_wheel(radius: float, mass: float, tire: Color, rim: Color) -> RigidBody2D:
	var w := RigidBody2D.new()
	w.mass = mass
	w.can_sleep = false
	w.collision_layer = L_VEHICLE
	w.collision_mask = L_TERRAIN | L_CRATE
	w.physics_material_override = material(1.4)
	var cs := CollisionShape2D.new()
	var s := CircleShape2D.new()
	s.radius = radius
	cs.shape = s
	w.add_child(cs)
	add_poly(w, circle_points(radius), tire, 2)
	add_poly(w, circle_points(radius * 0.58), rim, 2)
	for i in 3:
		var spoke := rect_points(Vector2(radius * 1.1, 4))
		for j in spoke.size():
			spoke[j] = spoke[j].rotated(PI * i / 3.0)
		add_poly(w, spoke, tire.lerp(rim, 0.4), 2)
	add_poly(w, circle_points(radius * 0.15), tire, 2)
	return w

static func pin(parent: Node, at: Vector2, a: PhysicsBody2D, b: PhysicsBody2D) -> PinJoint2D:
	var j := PinJoint2D.new()
	j.position = at
	parent.add_child(j)
	j.node_a = a.get_path()
	j.node_b = b.get_path()
	return j
