class_name Trailer
extends Node2D
## Remolque con caja basculante: la caja (bed) gira sobre una bisagra trasera
## movida por el motor del PinJoint2D (como un pistón hidráulico).

const HITCH_LOCAL := Vector2(157, -14)   # pivote: el bulón (king pin) del cuello dibujado en tframe.png
const BED_HINGE := Vector2(-131, -8)
const BED_LEN := 252.0
const TIP_ANGLE := 58.0  # grados
const PISTON_K := 1.2e7
const PISTON_D := 6.0e5
const PISTON_MAX := 4.0e6

var frame: RigidBody2D
var wheels: Array[RigidBody2D] = []
var bed: RigidBody2D
var bed_area: Area2D
var bed_joint: PinJoint2D
var tailgate: CollisionShape2D
var leg_shape: CollisionShape2D
var springs: Array[DampedSpringJoint2D] = []
var spring_anchors: Array[Vector2] = []
var leg_vis: Polygon2D
var leg_vis_up: Polygon2D
var tailgate_vis: Polygon2D
var kind := "volquete"               # volquete · plataforma · caja · cisterna (lo pone main.gd antes de build)

## Solo el volquete bascula; los demás se descargan parados en el muelle.
func tips() -> bool:
	return kind == "volquete"

func build(pos: Vector2) -> void:
	frame = RigidBody2D.new()
	frame.mass = 1.6
	frame.can_sleep = false
	frame.position = pos
	frame.collision_layer = Util.L_VEHICLE
	frame.collision_mask = Util.L_TERRAIN | Util.L_CRATE | Util.L_BELLY
	frame.center_of_mass_mode = RigidBody2D.CENTER_OF_MASS_MODE_CUSTOM
	frame.center_of_mass = Vector2(-20, 6)
	add_child(frame)
	Util.add_box(frame, Vector2(262, 16), Vector2.ZERO, Color(0.22, 0.22, 0.25))
	Util.add_box(frame, Vector2(44, 8), Vector2(146, -4), Color(0.22, 0.22, 0.25))  # lanza
	# Patas de apoyo: con el remolque suelto bajan y lo dejan a la altura del enganche
	leg_shape = Util.add_box(frame, Vector2(10, 36), Vector2(110, 32), Color(0.4, 0.4, 0.42), false)
	leg_vis = Util.add_poly(frame, Util.rect_points(Vector2(8, 36), Vector2(110, 32)), Color(0.4, 0.4, 0.42))
	leg_vis_up = Util.add_poly(frame, Util.rect_points(Vector2(8, 14), Vector2(110, 15)), Color(0.4, 0.4, 0.42))
	set_legs(false)

	for wx in [-82.0, -32.0]:
		var w := TruckArt.make_wheel(22, 0.5)
		w.position = pos + Vector2(wx, 28)
		w.angular_damp = 0.3
		add_child(w)
		wheels.append(w)
		# Suspensión del remolque (ballesta): ranura + muelle
		var g := GrooveJoint2D.new()
		g.position = w.position + Vector2(0, -20)
		g.length = 52             # recorrido extra para la elevación neumática
		g.initial_offset = 20
		add_child(g)
		g.node_a = frame.get_path()
		g.node_b = w.get_path()
		var s := DampedSpringJoint2D.new()
		s.position = w.position + Vector2(0, -34)
		s.length = 34
		s.rest_length = 40
		s.stiffness = 240
		s.damping = 14
		add_child(s)
		s.node_a = frame.get_path()
		s.node_b = w.get_path()
		springs.append(s)
		spring_anchors.append(frame.to_local(s.global_position))
	# Guardabarros y luces del remolque
	var arch := PackedVector2Array()
	for i in 13:
		arch.append(Vector2(-57, 26) + Vector2(cos(PI + PI * i / 12.0) * 62, sin(PI + PI * i / 12.0) * 30))
	Util.add_poly(frame, arch, Color(0.1, 0.1, 0.1), 1)
	Util.add_poly(frame, Util.rect_points(Vector2(6, 6), Vector2(-133, -2)), Color(0.9, 0.15, 0.1), 2)

	bed = RigidBody2D.new()
	bed.mass = 0.8
	bed.can_sleep = false
	bed.position = pos + BED_HINGE
	bed.collision_layer = Util.L_VEHICLE
	bed.collision_mask = Util.L_TERRAIN | Util.L_CRATE | Util.L_BELLY
	bed.physics_material_override = Util.material(0.35)
	add_child(bed)
	var bed_col := Color(0.95, 0.75, 0.15)
	# Panel lateral (solo visual, detrás de la carga)
	Util.add_poly(bed, Util.rect_points(Vector2(BED_LEN - 6, 66), Vector2(BED_LEN * 0.5 + 2, -43)), bed_col.darkened(0.45), -1)
	Util.add_box(bed, Vector2(BED_LEN, 10), Vector2(BED_LEN * 0.5, -5), bed_col)          # suelo
	Util.add_box(bed, Vector2(10, 76), Vector2(BED_LEN - 5, -43), bed_col)                # pared frontal
	# Compuerta trasera: se abre sola al bascular más de 12°
	tailgate = Util.add_box(bed, Vector2(8, 46), Vector2(4, -33), bed_col.darkened(0.1), false)
	tailgate_vis = Util.add_poly(bed, Util.rect_points(Vector2(8, 46), Vector2(4, -33)), bed_col.darkened(0.1))
	for i in 4:
		Util.add_poly(bed, Util.rect_points(Vector2(4, 66), Vector2(40 + i * 56, -43)), bed_col.darkened(0.3), -1)

	bed_area = Area2D.new()
	bed_area.collision_layer = 0
	bed_area.collision_mask = Util.L_CRATE
	bed.add_child(bed_area)
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(BED_LEN - 10, 90)
	cs.shape = r
	cs.position = Vector2(BED_LEN * 0.5, -52)
	bed_area.add_child(cs)

	# Remolques cerrados (caja, cisterna): techo y compuerta fija, la carga no puede salirse
	if kind in ["caja", "cisterna"]:
		Util.add_box(bed, Vector2(BED_LEN, 8), Vector2(BED_LEN * 0.5, -86), bed_col, false)
		Util.add_box(bed, Vector2(8, 84), Vector2(4, -46), bed_col, false)

	# Bisagra trasera. (Los límites/motor de PinJoint2D no funcionan bien entre
	# dos cuerpos dinámicos en Godot 4.3, así que el "pistón" es un control PD.)
	bed_joint = Util.pin(self, bed.position, frame, bed)

## Freno del remolque: con el freno de servicio, o freno de emergencia si va suelto.
func apply_brake(b: float, delta: float, t_full := Truck.BRAKE_T) -> void:
	var t := 0.0
	var v := frame.linear_velocity.dot(Vector2.RIGHT.rotated(frame.rotation))
	for w in wheels:
		t += Truck.apply_wheel_brake(w, b, delta, t_full, v)
	frame.apply_torque(-t * Truck.BRAKE_REACTION)

## Peso que cargan los ejes del remolque (toneladas "de juego").
func axle_load() -> float:
	var total := 0.0
	for i in springs.size():
		var length := frame.to_global(spring_anchors[i]).distance_to(wheels[i].global_position)
		total += maxf(0.0, springs[i].stiffness * (springs[i].rest_length - length))
	return total / 980.0 * Truck.TONS_PER_MASS

func set_legs(down: bool) -> void:
	leg_shape.set_deferred("disabled", not down)
	leg_vis.visible = down
	leg_vis_up.visible = not down

func bodies() -> Array[RigidBody2D]:
	var arr: Array[RigidBody2D] = [frame, bed]
	arr.append_array(wheels)
	return arr

func hitch_global() -> Vector2:
	return frame.to_global(HITCH_LOCAL)

func bed_center_global() -> Vector2:
	return bed.to_global(Vector2(BED_LEN * 0.5, -30))

func bed_tilt_deg() -> float:
	return rad_to_deg(wrapf(frame.rotation - bed.rotation, -PI, PI))

var raising := false
var hydraulics_on := true
var target := 0.0   # ángulo objetivo (rad, negativo = levantada)

## Elevación de la suspensión neumática del remolque (va conectada a la de la tractora): px extra de altura.
var ride_lift := 0.0
func set_ride_lift(target: float, delta: float) -> void:
	ride_lift = move_toward(ride_lift, clampf(target, 0.0, 18.0), Truck.SUSP_RATE * delta)
	for s in springs:
		s.rest_length = 40.0 + ride_lift

func set_dump(r: bool) -> void:
	raising = r

func _physics_process(delta: float) -> void:
	if not bed:
		return
	var goal := -deg_to_rad(TIP_ANGLE) if raising else 0.0
	# Sin hidráulica (suelto o motor parado) la válvula queda cerrada: la caja no sube ni baja
	if hydraulics_on:
		target = move_toward(target, goal, (0.6 if raising else 1.2) * delta)
	var rel := wrapf(bed.rotation - frame.rotation, -PI, PI)
	var rel_vel := bed.angular_velocity - frame.angular_velocity
	var torque := PISTON_K * (target - rel) - PISTON_D * rel_vel
	torque = clampf(torque, -PISTON_MAX, PISTON_MAX)
	var open := bed_tilt_deg() > 12.0
	if tailgate.disabled != open:
		tailgate.set_deferred("disabled", open)
		tailgate_vis.visible = not open
	bed.apply_torque(torque)
	frame.apply_torque(-torque)
