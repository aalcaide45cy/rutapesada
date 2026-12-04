class_name TruckArt
extends RefCounted
## Dibujo de ruedas de camión (neumático con dibujo, llanta, tuercas). Arte original hecho con polígonos.

static func make_wheel(radius: float, mass: float) -> RigidBody2D:
	var w := RigidBody2D.new()
	w.mass = mass
	w.can_sleep = false
	w.collision_layer = Util.L_VEHICLE
	w.collision_mask = Util.L_TERRAIN | Util.L_CRATE
	w.physics_material_override = Util.material(1.4)
	var cs := CollisionShape2D.new()
	var s := CircleShape2D.new()
	s.radius = radius
	cs.shape = s
	w.add_child(cs)
	var tire := Color(0.1, 0.1, 0.11)
	# Tacos del neumático
	for i in 16:
		var a := TAU * i / 16.0
		var lug := Util.rect_points(Vector2(5, 6), Vector2(radius - 1, 0))
		for j in lug.size():
			lug[j] = lug[j].rotated(a)
		Util.add_poly(w, lug, tire, 2)
	Util.add_poly(w, Util.circle_points(radius - 2, 28), Color(0.16, 0.16, 0.17), 2)
	Util.add_poly(w, Util.circle_points(radius * 0.62, 24), Color(0.62, 0.64, 0.68), 2)
	Util.add_poly(w, Util.circle_points(radius * 0.52, 24), Color(0.8, 0.82, 0.86), 2)
	Util.add_poly(w, Util.circle_points(radius * 0.24, 16), Color(0.55, 0.56, 0.6), 2)
	for i in 8:
		Util.add_poly(w, Util.circle_points(1.8, 6, Vector2.from_angle(TAU * i / 8.0) * radius * 0.36), Color(0.3, 0.3, 0.32), 2)
	# Marca para ver el giro
	Util.add_poly(w, Util.rect_points(Vector2(radius * 0.3, 3), Vector2(radius * 0.4, 0)), Color(0.85, 0.2, 0.15), 2)
	return w
