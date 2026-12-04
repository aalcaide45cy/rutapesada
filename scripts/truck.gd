class_name Truck
extends Node2D
## Tractora: chasis rígido + 2 ejes con suspensión neumática regulable
## (GrooveJoint2D + DampedSpringJoint2D) y una transmisión simulada:
## motor con curva de par y RPM, caja de 6 marchas + R, reductora y 4x4/4x2.

const HITCH_LOCAL := Vector2(-90, -12)   # pivote sobre la quinta rueda
const WHEEL_X := [-80.0, 100.0]      # [0] = eje trasero (siempre motriz), [1] = delantero
const WHEEL_Y := 38.0
const WHEEL_R := 24.0
const AIR_TORQUE := 60000.0
const BRAKE_T := 70000.0             # par de freno por rueda (a plena presión)
const LOCK_SPIN := 1.2               # rad/s: por debajo, el freno bloquea la rueda del todo
const ROLL_RES := 0.012              # resistencia a la rodadura (fracción del peso)
const AERO := 0.00035                # resistencia del aire (· v²)
const REACTION := 0.25               # parte del par motor que vuelve al chasis (cabeceo al acelerar)

# ---- Motor
const IDLE_RPM := 650.0
const PEAK_RPM := 1000.0             # par máximo de 1000 a 1500 rpm (meseta típica de un diésel)
const PEAK_END_RPM := 1500.0
const RED_RPM := 2100.0
const LIMIT_RPM := 2300.0
const ENGINE_T := 36000.0            # par motor "de juego": en 1ª da algo más que la adherencia de un eje
const ENGINE_BRAKE := 9000.0
const K_RPM := 58.0                  # rpm de motor por rad/s de rueda con relación 1:1

# ---- Caja de cambios. Índice 0 = R, 1 = N, 2.. = 1ª..6ª
## 8 marchas con saltos de ~1,3: 1ª hasta ~25 km/h; en 8ª, 85 km/h son ~1250 rpm.
const GEARS := [-5.0, 0.0, 3.45, 2.66, 2.04, 1.57, 1.21, 0.93, 0.72, 0.55]
const GEAR_NAMES := ["R", "N", "1", "2", "3", "4", "5", "6", "7", "8"]
const LOW_RANGE := 2.5               # multiplicador de la reductora
const SHIFT_TIME := 0.35
const UP_RPM := 1850.0               # a fondo; con poco gas cambia antes (ECO)
const UP_RPM_ECO := 1400.0
const DOWN_RPM := 1000.0

# ---- Suspensión (longitud de reposo del muelle, px)
const SUSP_MIN := 30.0
const SUSP_MAX := 64.0
const SUSP_DEFAULT := 46.0
const SUSP_RATE := 22.0              # px/s al subir o bajar

var chassis: RigidBody2D
var wheels: Array[RigidBody2D] = []
var springs: Array[DampedSpringJoint2D] = []
var spring_anchors: Array[Vector2] = []
var exhaust: CPUParticles2D
var brake_lights: Array[Polygon2D] = []

var gear := 1                        # empieza en punto muerto (N)
var spin_f := 0.0                    # giro de ruedas filtrado (quita los saltos del contacto)
var auto_gearbox := true
var low_range := false
var awd := false                     # false = 4x2 (solo trasero), true = 4x4
var rpm := 0.0
var engine_load := 0.0               # 0..1, acelerador efectivo (para el sonido)
var shift_timer := 0.0
var braking := false
var handbrake := false               # freno de mano pedido por el jugador
var shift_cooldown := 0.0
var engine_running := false
var cranking := false
var power_factor := 1.0              # lo bajan las averías y la falta de AdBlue
var speed_cap := 0.0                 # px/s; 0 = sin limitador
var retarder := 0                    # 0 = off, 1 = freno de escape, 2-3 = retarder
var diff_lock := false
var brake_temp := 20.0               # °C
var brake_eff := 1.0
var clutch_slip := 0.0
var reversing := false
var brake_wear := 1.0
const AMBIENT_C := 20.0
const RETARDER_T := 30000.0
const TONS_PER_MASS := 2.6

# ---- Sistema de aire (calderines de freno), en bar
const AIR_MAX := 10.0
const AIR_CUT_IN := 8.5              # el compresor vuelve a cargar por debajo de esto
const AIR_WARN := 5.5                # testigo + zumbador
const AIR_SPRING := 4.5              # por debajo, el freno de muelle se echa solo
var air := [4.0, 4.2]                # circuito 1 (delantero) y 2 (trasero)
var compressor_on := true
var spring_brake := false            # freno de muelle aplicado (por freno de mano o por falta de aire)
signal air_purged
var susp_len := SUSP_DEFAULT
var susp_target := SUSP_DEFAULT

signal shifted(gear_name: String)
signal brake_released

func build(pos: Vector2) -> void:
	chassis = RigidBody2D.new()
	chassis.mass = 4.0
	chassis.can_sleep = false
	chassis.position = pos
	chassis.collision_layer = Util.L_VEHICLE
	chassis.collision_mask = Util.L_TERRAIN | Util.L_CRATE
	chassis.center_of_mass_mode = RigidBody2D.CENTER_OF_MASS_MODE_CUSTOM
	chassis.center_of_mass = Vector2(18, 12)
	chassis.physics_material_override = Util.material(0.6)
	add_child(chassis)
	Util.add_box(chassis, Vector2(250, 20), Vector2(4, 2), Color.BLACK, false)     # bastidor
	Util.add_box(chassis, Vector2(140, 90), Vector2(84, -55), Color.BLACK, false)  # cabina + capó
	_draw_body()

	for wx in WHEEL_X:
		var wpos := pos + Vector2(wx, WHEEL_Y)
		var w := TruckArt.make_wheel(WHEEL_R, 0.6)
		w.position = wpos
		w.contact_monitor = true
		w.max_contacts_reported = 2
		add_child(w)
		wheels.append(w)
		# Ranura vertical por la que se desliza el eje (recorrido largo para poder subir/bajar)
		var g := GrooveJoint2D.new()
		g.position = wpos + Vector2(0, -38)
		g.length = 66
		g.initial_offset = 38
		add_child(g)
		g.node_a = chassis.get_path()
		g.node_b = w.get_path()
		# Fuelle neumático: muelle + amortiguador
		var s := DampedSpringJoint2D.new()
		s.position = wpos + Vector2(0, -46)
		s.length = 46
		s.rest_length = susp_len + 6.0
		s.stiffness = 260
		s.damping = 17
		add_child(s)
		s.node_a = chassis.get_path()
		s.node_b = w.get_path()
		springs.append(s)
		spring_anchors.append(chassis.to_local(s.global_position))

func _draw_body() -> void:
	var c := chassis
	var paint := Color(0.78, 0.16, 0.12)
	var paint_dk := paint.darkened(0.3)
	var chrome := Color(0.82, 0.84, 0.88)
	var dark := Color(0.16, 0.16, 0.18)
	var glass := Color(0.55, 0.78, 0.92)
	# Tubo de escape vertical (detrás de la cabina)
	Util.add_poly(c, Util.rect_points(Vector2(7, 132), Vector2(4, -70)), chrome, -1)
	Util.add_poly(c, Util.rect_points(Vector2(11, 6), Vector2(4, -136)), chrome.darkened(0.2), -1)
	# Bastidor y quinta rueda
	Util.add_poly(c, Util.rect_points(Vector2(252, 16), Vector2(4, 2)), dark)
	Util.add_poly(c, Util.rect_points(Vector2(56, 8), Vector2(-86, -10)), Color(0.1, 0.1, 0.1))
	Util.add_poly(c, Util.rect_points(Vector2(10, 8), Vector2(-90, -12)), Color(0.08, 0.08, 0.08), 1)
	# Depósito de combustible entre ejes
	Util.add_poly(c, Util.rect_points(Vector2(58, 22), Vector2(14, 14)), chrome, 1)
	for i in 3:
		Util.add_poly(c, Util.rect_points(Vector2(2, 22), Vector2(-6 + i * 20, 14)), chrome.darkened(0.25), 1)
	# Escalón
	Util.add_poly(c, Util.rect_points(Vector2(20, 5), Vector2(58, 14)), dark, 1)
	# Deflector de techo
	Util.add_poly(c, PackedVector2Array([Vector2(16, -100), Vector2(26, -122), Vector2(72, -124), Vector2(84, -100)]), paint_dk)
	# Cabina (con litera) + capó
	var body := PackedVector2Array([
		Vector2(12, -8), Vector2(12, -100), Vector2(18, -106), Vector2(88, -106), Vector2(104, -62),
		Vector2(146, -56), Vector2(156, -46), Vector2(158, -10), Vector2(12, -10)])
	Util.add_poly(c, body, paint)
	# Franja decorativa
	Util.add_poly(c, PackedVector2Array([Vector2(12, -40), Vector2(156, -40), Vector2(157, -32), Vector2(12, -32)]), Color(0.95, 0.85, 0.2), 1)
	# Ventanas
	Util.add_poly(c, PackedVector2Array([Vector2(62, -98), Vector2(84, -98), Vector2(98, -66), Vector2(62, -66)]), glass, 1)
	Util.add_poly(c, Util.rect_points(Vector2(10, 22), Vector2(26, -78)), glass.darkened(0.2), 1)   # ventanilla litera
	# Contorno de la puerta y manilla
	var door := Line2D.new()
	door.points = PackedVector2Array([Vector2(58, -102), Vector2(58, -14), Vector2(104, -14), Vector2(104, -62)])
	door.width = 2
	door.default_color = paint_dk
	door.z_index = 1
	c.add_child(door)
	Util.add_poly(c, Util.rect_points(Vector2(10, 3), Vector2(92, -56)), chrome, 1)
	# Rejilla, faro, parachoques
	Util.add_poly(c, Util.rect_points(Vector2(6, 38), Vector2(156, -30)), chrome, 1)
	for i in 5:
		Util.add_poly(c, Util.rect_points(Vector2(6, 2), Vector2(156, -45 + i * 7)), dark, 1)
	Util.add_poly(c, Util.rect_points(Vector2(5, 8), Vector2(159, -50)), Color(1.0, 0.95, 0.6), 2)
	Util.add_poly(c, Util.rect_points(Vector2(20, 10), Vector2(152, -6)), chrome, 1)
	# Retrovisor
	Util.add_poly(c, Util.rect_points(Vector2(3, 20), Vector2(110, -82)), dark, 1)
	Util.add_poly(c, Util.rect_points(Vector2(5, 16), Vector2(113, -82)), chrome, 1)
	# Guardabarros (pasos de rueda)
	for wx in WHEEL_X:
		var arch := PackedVector2Array()
		for i in 13:
			arch.append(Vector2(wx, WHEEL_Y - 2) + Vector2.from_angle(PI + PI * i / 12.0) * (WHEEL_R + 8))
		arch.append(Vector2(wx + WHEEL_R + 4, WHEEL_Y - 2))
		arch.append(Vector2(wx - WHEEL_R - 4, WHEEL_Y - 2))
		Util.add_poly(c, arch, Color(0.1, 0.1, 0.1), 1)
	# Faldilla trasera y piloto
	Util.add_poly(c, Util.rect_points(Vector2(4, 30), Vector2(-112, 24)), Color(0.08, 0.08, 0.08), 1)
	brake_lights.append(Util.add_poly(c, Util.rect_points(Vector2(6, 6), Vector2(-124, -2)), Color(0.5, 0.05, 0.05), 2))
	# Humo del escape
	exhaust = CPUParticles2D.new()
	exhaust.position = Vector2(4, -140)
	exhaust.amount = 40
	exhaust.lifetime = 1.4
	exhaust.direction = Vector2(-0.3, -1)
	exhaust.spread = 18
	exhaust.initial_velocity_min = 40
	exhaust.initial_velocity_max = 80
	exhaust.gravity = Vector2(-30, -20)
	exhaust.scale_amount_min = 10
	exhaust.scale_amount_max = 16
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.4))
	curve.add_point(Vector2(1, 1.0))
	exhaust.scale_amount_curve = curve
	var grad := Gradient.new()
	grad.set_color(0, Color(0.25, 0.25, 0.25, 0.55))
	grad.set_color(1, Color(0.6, 0.6, 0.6, 0.0))
	exhaust.color_ramp = grad
	exhaust.local_coords = false
	exhaust.z_index = -2
	c.add_child(exhaust)

func bodies() -> Array[RigidBody2D]:
	var arr: Array[RigidBody2D] = [chassis]
	arr.append_array(wheels)
	return arr

func hitch_global() -> Vector2:
	return chassis.to_global(HITCH_LOCAL)

func speed() -> float:
	return chassis.linear_velocity.dot(Vector2.RIGHT.rotated(chassis.rotation))

func grounded() -> bool:
	for w in wheels:
		if w.get_contact_count() > 0:
			return true
	return false

func gear_name() -> String:
	if auto_gearbox and gear >= 2:
		return "D" + GEAR_NAMES[gear]
	return GEAR_NAMES[gear]

func ratio() -> float:
	return GEARS[gear] * (LOW_RANGE if low_range else 1.0)

func driven_wheels() -> Array[RigidBody2D]:
	if awd:
		return wheels
	var arr: Array[RigidBody2D] = [wheels[0]]
	return arr

func torque_curve(r: float) -> float:
	if r < PEAK_RPM:
		return lerpf(0.6, 1.0, clampf((r - IDLE_RPM) / (PEAK_RPM - IDLE_RPM), 0.0, 1.0))
	if r < PEAK_END_RPM:
		return 1.0
	return lerpf(1.0, 0.72, clampf((r - PEAK_END_RPM) / (RED_RPM - PEAK_END_RPM), 0.0, 1.0))

func wheel_spin() -> float:
	var s := 0.0
	var dw := driven_wheels()
	for w in dw:
		s += w.angular_velocity
	return s / dw.size()

## RPM que tendría el motor en la marcha `g` con las ruedas girando a `spin` rad/s.
func _rpm_for(g: int, spin: float) -> float:
	return absf(spin) * K_RPM * absf(GEARS[g] * (LOW_RANGE if low_range else 1.0))

# ---------------------------------------------------------------- mandos
## Cambio automatizado: selector R / N / D con las mismas teclas Q (arriba) y Z (abajo).
func selector_up() -> String:
	if gear == 0:
		gear = 1
		_after_shift()
		return "Punto muerto (N)"
	if gear == 1:
		gear = 2
		_after_shift()
		return "D: marcha adelante"
	return ""

func selector_down() -> String:
	if gear >= 2:
		if absf(speed()) > 60.0:
			return "Reduce la velocidad para pasar a punto muerto"
		gear = 1
		_after_shift()
		return "Punto muerto (N)"
	if gear == 1:
		if absf(speed()) > 30.0:
			return "Para el camión para meter la marcha atrás"
		gear = 0
		_after_shift()
		return "R: marcha atrás"
	return ""

func set_neutral() -> void:
	if gear != 1:
		gear = 1
		_after_shift()

func shift_up() -> bool:
	if gear >= GEARS.size() - 1:
		return false
	gear += 1
	_after_shift()
	return true

func shift_down() -> bool:
	if gear <= 0:
		return false
	var g := gear - 1
	if g >= 2 and _rpm_for(g, wheel_spin()) > LIMIT_RPM:
		return false          # se pasaría de vueltas
	if g == 0 and absf(speed()) > 40.0:
		return false          # no meter R en marcha
	gear = g
	_after_shift()
	return true

func _after_shift() -> void:
	shift_timer = SHIFT_TIME
	shift_cooldown = 1.0
	shifted.emit(gear_name())

func toggle_range() -> String:
	if absf(speed()) > 60.0:
		return "Para el camión para cambiar la reductora"
	low_range = not low_range
	return "Reductora ACTIVADA (L)" if low_range else "Reductora desactivada (H)"

func toggle_awd() -> String:
	awd = not awd
	return "Tracción 4x4" if awd else "Tracción 4x2 (solo eje trasero)"

func toggle_auto() -> String:
	auto_gearbox = not auto_gearbox
	return "Cambio AUTOMÁTICO" if auto_gearbox else "Cambio MANUAL (Q sube, Z baja)"

## b = 0 sin freno, 1 = frenada máxima. Bloquea la rueda si ya casi no gira.
static func apply_wheel_brake(w: RigidBody2D, b: float, delta: float) -> void:
	if b <= 0.0:
		if w.lock_rotation:
			w.lock_rotation = false
		return
	if absf(w.angular_velocity) < LOCK_SPIN:
		w.angular_velocity = 0.0
		w.lock_rotation = true
	else:
		w.lock_rotation = false
		var inertia := 0.5 * w.mass * 576.0                      # rueda ~ disco de r=24
		var t := minf(BRAKE_T * b, absf(w.angular_velocity) * inertia / delta)   # sin invertir el giro
		w.apply_torque(-signf(w.angular_velocity) * t)

func air_min() -> float:
	return minf(air[0], air[1])

## Compresor, consumo al frenar y freno de muelle.
func _update_air(brake: bool, delta: float) -> void:
	var lo := air_min()
	if compressor_on and lo >= AIR_MAX:
		compressor_on = false
		air_purged.emit()                 # el secador purga: "pssst"
	elif not compressor_on and lo < AIR_CUT_IN:
		compressor_on = true
	var rate := (0.25 + 0.45 * rpm / 1500.0) * delta if (compressor_on and engine_running) else 0.0
	for i in 2:
		var use := 0.0
		if brake and not braking:
			use += 0.35                   # cada pisada gasta aire
		if brake:
			use += 0.04 * delta
		air[i] = clampf(air[i] + rate * (1.0 if i == 0 else 0.93) - use, 0.0, AIR_MAX)
	spring_brake = handbrake or air_min() < AIR_SPRING

func set_suspension_input(dir: float, delta: float) -> void:
	susp_target = clampf(susp_target + dir * SUSP_RATE * delta, SUSP_MIN, SUSP_MAX)

func suspension_pct() -> float:
	return (susp_len - SUSP_MIN) / (SUSP_MAX - SUSP_MIN)

# ---------------------------------------------------------------- física
## input: -1..1 (A/D), brake_key: S.
func drive(input: float, brake_key: bool, has_fuel: bool, delta: float) -> void:
	var v := speed()
	var throttle := 0.0
	var brake := brake_key
	# D/→ = acelerador (también en punto muerto: sube de vueltas). A/← = freno.
	throttle = maxf(input, 0.0)
	if input < 0.0:
		brake = true
	if not has_fuel and engine_running:
		stop_engine()
	if not engine_running:
		throttle = 0.0
	# Limitador de velocidad
	if speed_cap > 0.0 and absf(v) > speed_cap:
		throttle = 0.0
	throttle *= power_factor
	_update_air(brake, delta)
	var brake_power := clampf(minf(air[0], air[1]) / AIR_WARN, 0.25, 1.0) * brake_eff * brake_wear

	shift_timer = maxf(0.0, shift_timer - delta)
	spin_f = lerpf(spin_f, wheel_spin(), clampf(delta * 10.0, 0.0, 1.0))
	var spin := spin_f
	var r := ratio()
	var in_gear := gear != 1 and shift_timer <= 0.0 and engine_running
	# RPM: engranado, las ruedas mandan (el embrague patina por debajo del ralentí)
	var target_rpm: float
	var wheel_rpm := absf(spin) * K_RPM * absf(r)
	if not engine_running:
		target_rpm = 230.0 if cranking else 0.0
	elif in_gear:
		target_rpm = maxf(wheel_rpm, IDLE_RPM + throttle * 350.0)
	elif gear == 1:
		target_rpm = IDLE_RPM + throttle * (LIMIT_RPM - IDLE_RPM)
	else:
		target_rpm = maxf(IDLE_RPM, rpm - 1200.0 * delta * 10.0)   # caída de vueltas al cambiar
	# Inercia del motor: sube y baja de vueltas a un ritmo creíble
	var up_rate := 1400.0 if in_gear else 1800.0
	var down_rate := 1600.0 if in_gear else 900.0
	rpm = clampf(move_toward(rpm, target_rpm, (up_rate if target_rpm > rpm else down_rate) * delta), 0.0, LIMIT_RPM + 40.0)
	var load_target := throttle if (in_gear or gear == 1) else 0.0
	engine_load = lerpf(engine_load, load_target, clampf(delta * 8.0, 0.0, 1.0))
	# Embrague patinando (arrancar en marcha larga o con mucha carga)
	clutch_slip = 0.0
	if in_gear and throttle > 0.3 and wheel_rpm < IDLE_RPM:
		clutch_slip = throttle * (1.0 - wheel_rpm / IDLE_RPM) * pow(absf(1.0 / r), 2.0) * 3.0

	var dw := driven_wheels()
	var total_drive := 0.0
	if brake:
		pass
	elif in_gear:
		var dir := signf(r)
		if throttle > 0.0 and rpm < LIMIT_RPM:
			var t := throttle * torque_curve(rpm) * ENGINE_T * absf(r) * dir
			# Diferencial abierto: si una rueda patina, se pierde par (la otra rueda del eje "no empuja").
			# Con el bloqueo (diff_lock) no hay pérdida.
			if not diff_lock:
				for w in dw:
					var surface := absf(w.angular_velocity) * WHEEL_R
					if surface > absf(v) * 1.3 + 40.0:
						t *= 0.6
						break
			if diff_lock and dw.size() == 2:
				var avg := (dw[0].angular_velocity + dw[1].angular_velocity) * 0.5
				for w in dw:
					w.angular_velocity = avg
			for w in dw:
				w.apply_torque(t / dw.size())
			total_drive = t
		elif throttle == 0.0 and rpm > IDLE_RPM + 50.0:
			# Freno motor (más fuerte en marchas cortas). Retarder pos. 1+ = freno de escape extra.
			var eb := ENGINE_BRAKE * absf(r) * clampf((rpm - IDLE_RPM) / 1000.0, 0.0, 1.5)
			if retarder >= 1:
				eb *= 2.6
			for w in dw:
				w.apply_torque(-signf(w.angular_velocity) * eb / dw.size())
	# Pasado de vueltas por arrastre (cuesta abajo en una marcha corta): el motor retiene
	if in_gear and wheel_rpm > LIMIT_RPM:
		var over := (wheel_rpm - LIMIT_RPM) / 200.0
		for w in dw:
			w.apply_torque(-signf(w.angular_velocity) * ENGINE_BRAKE * absf(r) * (1.0 + over * 4.0) / dw.size())
	# Retarder hidráulico (posiciones 2 y 3): frena el eje trasero sin gastar frenos
	if retarder >= 2 and throttle == 0.0 and absf(v) > 30.0:
		var rt := RETARDER_T * (0.5 if retarder == 2 else 1.0) * clampf(absf(v) / 300.0, 0.0, 1.0)
		wheels[0].apply_torque(-signf(wheels[0].angular_velocity) * rt)
	# Frenos: par de freno real en cada rueda; parado o casi, la rueda queda bloqueada.
	# Freno de servicio = los dos ejes; freno de mano/muelle = eje trasero.
	for i in wheels.size():
		var b := 0.0
		if brake:
			b = brake_power
		if spring_brake and i == 0:
			b = maxf(b, 1.3)
		apply_wheel_brake(wheels[i], b, delta)
	# Calentamiento de frenos (bajadas largas frenando sin retarder => pierden eficacia)
	if brake:
		brake_temp += absf(v) * 0.9 * brake_power * delta
	brake_temp = maxf(AMBIENT_C, brake_temp - (brake_temp - AMBIENT_C) * (0.015 + absf(v) * 0.00003) * delta * 10.0)
	brake_eff = 1.0 - clampf((brake_temp - 300.0) / 300.0, 0.0, 0.6)
	# Reacción del par en el chasis: el morro sube al acelerar fuerte
	chassis.apply_torque(-total_drive * REACTION)
	# Rodadura + aire
	var vel := chassis.linear_velocity
	if vel.length() > 1.0:
		var drag := ROLL_RES * chassis.mass * 980.0 * 2.2 + AERO * vel.length_squared()
		chassis.apply_central_force(-vel.normalized() * minf(drag, vel.length() * chassis.mass * 20.0))
	if throttle != 0.0 and not grounded():
		chassis.apply_torque((1.0 if r >= 0.0 else -1.0) * throttle * AIR_TORQUE)

	# Cambio automático: decide por la velocidad real del camión (no por la rueda que patina)
	shift_cooldown = maxf(0.0, shift_cooldown - delta)
	if auto_gearbox and gear >= 2 and shift_timer <= 0.0 and shift_cooldown <= 0.0:
		var ground := absf(v) / WHEEL_R
		var rpm_now := _rpm_for(gear, ground)
		var up_at := lerpf(UP_RPM_ECO, UP_RPM, clampf((throttle - 0.3) / 0.6, 0.0, 1.0))
		if rpm_now > up_at and throttle > 0.0 and gear < GEARS.size() - 1 and _rpm_for(gear + 1, ground) > DOWN_RPM + 150.0:
			shift_up()
		elif rpm_now < (DOWN_RPM + 250.0 * throttle) and gear > 2 and _rpm_for(gear - 1, ground) < UP_RPM - 100.0:
			gear -= 1
			_after_shift()

	# Suspensión: se mueve poco a poco hacia la altura elegida (necesita aire)
	if air_min() > 3.0:
		susp_len = move_toward(susp_len, susp_target, SUSP_RATE * delta)
	for s in springs:
		s.rest_length = susp_len + 6.0

	if braking and not brake:
		brake_released.emit()
	braking = brake
	reversing = gear == 0
	for bl in brake_lights:
		bl.color = Color(1.0, 0.15, 0.1) if brake else Color(0.5, 0.05, 0.05)
	exhaust.emitting = engine_running
	exhaust.modulate.a = 0.25 + 0.75 * engine_load
	exhaust.speed_scale = 0.7 + 0.8 * engine_load

# ---------------------------------------------------------------- motor: contacto y arranque
func stop_engine() -> void:
	engine_running = false
	cranking = false

## Peso por eje aproximado (toneladas "de juego") a partir de la compresión de los fuelles.
func axle_loads() -> Array:
	var out := []
	for i in springs.size():
		var w := wheels[i]
		var anchor := chassis.to_global(spring_anchors[i])
		var length := anchor.distance_to(w.global_position)
		var f := maxf(0.0, springs[i].stiffness * (springs[i].rest_length - length))
		out.append(f / 980.0 * TONS_PER_MASS)
	return out
