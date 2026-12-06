class_name Truck
extends Node2D
## Tractora: chasis rígido + 2 ejes con suspensión neumática autonivelante
## (GrooveJoint2D + DampedSpringJoint2D) y una cadena cinemática simulada:
## diésel de 6 cilindros con turbo (retardo de soplado), embrague automatizado,
## caja automatizada de 12 marchas + R con saltos de marcha, reductora y 4x4/4x2.
##
## Unidades: 40 px = 1 m, gravedad 980 px/s². Las fuerzas están ajustadas para que en llano
## el camión salga y acelere como uno real (sale en 3ª-6ª, ~0,1 g) y que aun así suba
## las rampas de la ruta usando marchas cortas y la reductora.

const HITCH_LOCAL := Vector2(-90, -2)    # pivote sobre la quinta rueda
const WHEEL_X := [-80.0, 100.0]      # [0] = eje trasero (siempre motriz), [1] = delantero
const WHEEL_Y := 38.0
const WHEEL_R := 24.0
const AIR_TORQUE := 20000.0
const BRAKE_T := 24000.0             # par de freno de estacionamiento por rueda (remolque suelto)
const LOCK_SPIN := 1.2               # rad/s: por debajo, el freno bloquea la rueda del todo
## Frenada de servicio. Un camión real frena a fondo a ~0,5-0,6 g con ABS (y mucho menos con
## frenadas normales: 0,1-0,3 g). La gravedad del juego es 2,5 g reales, así que el agarre de las
## ruedas permitiría frenar a 3 g: por eso el par de freno se calcula con la masa del conjunto
## y el ABS suelta la rueda antes de que se bloquee.
const DECEL_MAX := 230.0             # px/s² a fondo (≈ 5,7 m/s², 0,58 g reales)
const ABS_SLIP := 0.12               # deslizamiento a partir del cual el ABS suelta presión
const PEDAL_FIRST := 0.18            # presión al tocar el freno (frenada suave, ~0,1 g)
const PEDAL_RATE := 0.75             # /s: la presión sube mientras se mantiene el pedal
const AIR_LAG := 4.0                 # /s: retardo del circuito neumático
const ROLL_RES := 0.006              # resistencia a la rodadura en asfalto (fracción del peso)
const AERO := 0.00011 * TruckSystems.SPEED_SCALE * TruckSystems.SPEED_SCALE   # resistencia del aire (· v²)
const DRIVE_REACTION := 0.55         # parte del par motriz que levanta el morro (anti-squat del eje)
const BRAKE_REACTION := 0.85         # parte del par de freno que hunde el morro (anti-dive)
const G := 980.0

# ---- Motor (diésel 13 L, 6 cilindros en línea, turbo)
const IDLE_RPM := 600.0
const PEAK_RPM := 1000.0             # par máximo de 1000 a 1400 rpm
const PEAK_END_RPM := 1400.0
const RED_RPM := 1900.0              # empieza a cortar el regulador
const LIMIT_RPM := 2200.0            # corte total (regulador)
const ENGINE_T := 15000.0            # par de juego (≈ 2600 N·m reales)
const ENGINE_BRAKE := 3000.0
const K_RPM := 58.0 * TruckSystems.SPEED_SCALE   # rpm de motor por rad/s de rueda (con la escala de velocidad)
const ENGINE_INERTIA := 40.0 * TruckSystems.SPEED_SCALE * TruckSystems.SPEED_SCALE   # volante + cigüeñal, reflejado con la escala
const WHEEL_INERTIA := 173.0         # rueda: disco de r=24 y masa 0,6
const NA_SHARE := 0.45               # par disponible sin presión de turbo
const LAUNCH_RPM := 950.0            # vueltas a las que patina el embrague al salir

# ---- Caja de cambios. Índice 0 = R, 1 = N, 2.. = 1ª..12ª
## 12 marchas con saltos de ~1,27 (como una caja automatizada de camión).
## 1ª llega a ~9 km/h; en 12ª, 85 km/h son ~1200 rpm.
const GEARS := [-7.2, 0.0, 7.9, 6.2, 4.87, 3.82, 3.0, 2.35, 1.85, 1.45, 1.14, 0.894, 0.70, 0.55]
const GEAR_NAMES := ["R", "N", "1", "2", "3", "4", "5", "6", "7", "8", "9", "10", "11", "12"]
const LOW_RANGE := 2.5               # multiplicador de la reductora
const SHIFT_TIME := 0.42             # corte de par durante el cambio (embrague + sincronizado)
const UP_RPM := 1750.0               # a fondo; con poco gas cambia antes
const UP_RPM_ECO := 1250.0
const DOWN_RPM := 900.0
const LAUNCH_ACCEL := 75.0           # px/s² que busca la caja al elegir la marcha de salida

# ---- Suspensión (longitud del fuelle, px)
const SUSP_MIN := 40.0
const SUSP_MAX := 64.0
const SUSP_DEFAULT := 46.0
const SUSP_RATE := 22.0              # px/s al subir o bajar
const SUSP_STATIC := 11.0            # flecha estática: frecuencia propia ~1,5 Hz con cualquier carga
const SUSP_ZETA := 0.32              # amortiguación (fracción de la crítica)
const BUMP_STOP := 22.0              # px de fuelle por debajo de los cuales actúa el tope de goma
const LEVEL_TAU := 2.2               # s: lo que tarda la válvula niveladora en corregir
## Fuera de la altura de marcha no se puede ir rápido (como el ECAS real: si te pasas, vuelve a la altura normal)
const SUSP_HIGH_FROM := 54.0         # px: por encima, "suspensión alta"
const SUSP_LOW_FROM := 43.0          # px: por debajo, "suspensión baja"
## Bajada máxima: −6 px (≈15 cm, como un ECAS real). Más abajo las ruedas se metían en la carrocería.
const SUSP_LOW_MIN := 40.0
const SUSP_HIGH_KMH := 45.0
const SUSP_LOW_KMH := 50.0

var chassis: RigidBody2D

# ---- Ficha del camión (la pone configure() antes de build(); por defecto, el camión original)
var spec_id := ""
var gears: Array = GEARS.duplicate()
var gear_names: Array = GEAR_NAMES.duplicate()
var engine_t := ENGINE_T
var susp_min := SUSP_MIN
var susp_max := SUSP_MAX
var wheel_x: Array = WHEEL_X.duplicate()
var hitch_local := HITCH_LOCAL
var awd_capable := true
var chassis_mass := 4.0
var roll_res := ROLL_RES           # la pone main.gd según el firme y el neumático
var visual_rear_x: float = WHEEL_X[0]
const MIN_PHYS_WB := 165.0
var tyre_friction := 1.4
var brake_mult := 1.0
var shift_time := SHIFT_TIME
var retarder_mult := 1.0
var brake_wheels := 4                # ruedas con freno del conjunto (tractora + remolque enganchado)
var brake_wheel_t := 0.0             # par de freno por rueda a plena presión (lo calcula drive())
var brake_press := 0.0               # presión real en los cilindros de freno (0..1), también para el remolque
var abs_active := false
var wiper_pos := 0.0                 # 0..1, posición de la escobilla (la pone main.gd)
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
var engine_load := 0.0               # 0..1, par que entrega el motor (consumo, temperatura, humo)
var load_signal := 0.0               # -1..1: + tirando, − reteniendo (para el sonido)
var boost := 0.0                     # 0..1 presión de turbo
var throttle_pedal := 0.0            # acelerador real (el pie no va de 0 a 1 de golpe)
var brake_pedal := 0.0
var clutch := 1.0                    # 0 = abierto, 1 = cerrado
var shift_timer := 0.0
var braking := false
var handbrake := false               # freno de mano pedido por el jugador
var shift_cooldown := 0.0
var engine_running := false
var cranking := false
var power_factor := 1.0              # lo bajan las averías y la falta de AdBlue
var speed_cap := 0.0                 # px/s; 0 = sin limitador
var retarder := 0                    # 0 = off, 1 = freno de escape, 2-3 = retarder
var exhaust_brake_on := false
var diff_lock := false
var brake_temp := 20.0               # °C
var brake_eff := 1.0
var clutch_slip := 0.0
var reversing := false
var brake_wear := 1.0
var train_mass := 10.0               # masa total (la pone main.gd) para elegir marchas
var accel_f := 0.0                   # aceleración longitudinal filtrada (px/s²)
var bump := 0.0                      # golpe de suspensión (para el sonido)
var _bag_force: Array[float] = []    # fuerza filtrada de cada fuelle (válvula niveladora)
var _prev_len: Array[float] = []
var _len_f: Array[float] = []       # altura de cada fuelle filtrada (lo que "ve" la válvula niveladora)
var _tgt_f := SUSP_DEFAULT           # altura pedida, filtrada igual
var _prev_v := 0.0
var _was_running := false
var _flare := 0.0
var hill_hold := 0.0
const AMBIENT_C := 20.0
const RETARDER_T := 14000.0
const TONS_PER_MASS := 2.35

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
signal susp_limited(text: String)

## Aplica la ficha de un camión (TruckDB) con sus mejoras. Llamar antes de build().
func configure(spec: Dictionary, upgrades: Dictionary = {}) -> void:
	spec_id = spec.id
	var st := TruckDB.effective_stats(spec, upgrades)
	engine_t = ENGINE_T * pow(st.torque / 2600.0, 0.5)   # comprimido: los pequeños siguen siendo jugables
	gears = TruckDB.gear_set(st.gears)
	gear_names = ["R", "N"]
	for i in gears.size() - 2:
		gear_names.append(str(i + 1))
	susp_min = maxf(st.susp_min, SUSP_LOW_MIN)
	susp_max = st.susp_max
	susp_len = clampf(SUSP_DEFAULT, susp_min, susp_max)
	susp_target = susp_len
	awd_capable = not (spec.drive in ["4x2", "6x4", "8x4"])
	awd = false
	chassis_mass = clampf(spec.mass_t / TONS_PER_MASS * 0.6 + 1.6, 3.4, 6.4)
	tyre_friction = st.grip
	brake_mult = st.brake
	shift_time = st.shift_time
	retarder_mult = st.retarder
	# Batalla visual (pasos de rueda del dibujo) y física: los camiones cortos usan una batalla
	# física mínima para no volcar en las rampas; las ruedas dibujadas siguen en sus pasos.
	var wb: float = TruckDB.wheelbase(spec)
	var pwb := maxf(wb, MIN_PHYS_WB)
	visual_rear_x = 10.0 - wb * 0.5
	wheel_x = [10.0 - pwb * 0.5, 10.0 + pwb * 0.5]
	# Quinta rueda: en los dibujos de la flota el plato está un poco por delante del eje trasero y más
	# bajo que en el camión de polígonos; el pivote va donde se ve el plato (si no, el cuello del
	# remolque quedaba flotando por detrás y por encima).
	hitch_local = Vector2(visual_rear_x + 12.0, 1.0)

func build(pos: Vector2) -> void:
	chassis = RigidBody2D.new()
	chassis.mass = chassis_mass
	chassis.can_sleep = false
	chassis.position = pos
	chassis.collision_layer = Util.L_VEHICLE
	chassis.collision_mask = Util.L_TERRAIN | Util.L_CRATE | Util.L_BELLY
	chassis.center_of_mass_mode = RigidBody2D.CENTER_OF_MASS_MODE_CUSTOM
	var mid: float = (wheel_x[0] + wheel_x[1]) * 0.5
	var wb: float = wheel_x[1] - wheel_x[0]
	chassis.center_of_mass = Vector2(mid + 8.0, 12)
	chassis.physics_material_override = Util.material(0.6)
	add_child(chassis)
	Util.add_box(chassis, Vector2(wb + 70.0, 20), Vector2(mid - 6.0, 2), Color.BLACK, false)     # bastidor
	cab_shape = Util.add_box(chassis, Vector2(minf(140.0, wb * 0.8), 90), Vector2(wheel_x[1] - 16.0, -55), Color.BLACK, false)  # cabina + capó
	_draw_body()

	for wx in wheel_x:
		var wpos := pos + Vector2(wx, WHEEL_Y)
		var w := TruckArt.make_wheel(WHEEL_R, 0.6)
		w.physics_material_override = Util.material(tyre_friction)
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
		_bag_force.append(s.stiffness * 8.0)

## La colisión de la cabina llega justo hasta el techo dibujado (y local del chasis).
func fit_cab_top(roof_y: float) -> void:
	if cab_shape == null or not (cab_shape.shape is RectangleShape2D):
		return
	var bottom: float = cab_shape.position.y + (cab_shape.shape as RectangleShape2D).size.y * 0.5
	var r := RectangleShape2D.new()
	r.size = Vector2((cab_shape.shape as RectangleShape2D).size.x, maxf(40.0, bottom - roof_y))
	cab_shape.shape = r
	cab_shape.position.y = bottom - r.size.y * 0.5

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
	for wx in wheel_x:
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
	return chassis.to_global(hitch_local)

func speed() -> float:
	return chassis.linear_velocity.dot(Vector2.RIGHT.rotated(chassis.rotation))

func grounded() -> bool:
	for w in wheels:
		if w.get_contact_count() > 0:
			return true
	return false

func gear_name() -> String:
	if auto_gearbox and gear >= 2:
		return "D" + gear_names[gear]
	return gear_names[gear]

func ratio() -> float:
	return gears[gear] * (LOW_RANGE if low_range else 1.0)

func gear_ratio(g: int) -> float:
	return gears[g] * (LOW_RANGE if low_range else 1.0)

func driven_wheels() -> Array[RigidBody2D]:
	if awd:
		return wheels
	var arr: Array[RigidBody2D] = [wheels[0]]
	return arr

## Curva de par (0..1) de un diésel turbo: meseta ancha y caída suave hasta el regulador.
func torque_curve(r: float) -> float:
	if r < PEAK_RPM:
		return lerpf(0.62, 1.0, clampf((r - IDLE_RPM) / (PEAK_RPM - IDLE_RPM), 0.0, 1.0))
	if r < PEAK_END_RPM:
		return 1.0
	if r < RED_RPM:
		return lerpf(1.0, 0.78, (r - PEAK_END_RPM) / (RED_RPM - PEAK_END_RPM))
	return lerpf(0.78, 0.0, clampf((r - RED_RPM) / (LIMIT_RPM - RED_RPM), 0.0, 1.0))   # regulador

func wheel_spin() -> float:
	var s := 0.0
	var dw := driven_wheels()
	for w in dw:
		s += w.angular_velocity
	return s / dw.size()

## RPM que tendría el motor en la marcha `g` con las ruedas girando a `spin` rad/s.
func _rpm_for(g: int, spin: float) -> float:
	return absf(spin) * K_RPM * absf(gear_ratio(g))

## Fuerza de tracción (px·masa/s²) que daría la marcha `g` a `r` rpm a fondo con turbo.
func _force_for(g: int, r: float) -> float:
	return engine_t * torque_curve(r) * power_factor * absf(gear_ratio(g)) / WHEEL_R

## Fuerza que hace falta para mantener la velocidad: pendiente + rodadura + aire.
func _force_needed(v: float) -> float:
	var slope := -sin(chassis.rotation) * signf(v if absf(v) > 1.0 else 1.0)
	return train_mass * G * (slope + roll_res) + AERO * v * v

## Marcha de salida: siempre 1ª (como haría un conductor; la caja sube rápido si va ligero).
func start_gear() -> int:
	return 2

## (Antiguo) la marcha más larga que aún daría una aceleración decente: ya no se usa para salir.
func _longest_start_gear() -> int:
	var need := _force_needed(0.0) + train_mass * LAUNCH_ACCEL
	var best := 2
	for g in range(2, gears.size()):
		# El embrague tiene que quedar pegado antes de ~9 km/h (no quemarlo)
		var v_lock := LAUNCH_RPM / (K_RPM * absf(gear_ratio(g))) * WHEEL_R
		if v_lock <= 100.0 and _force_for(g, 1100.0) * (NA_SHARE + 0.35) >= need:
			best = g
		else:
			break
	return best

# ---------------------------------------------------------------- mandos
## Cambio automatizado: selector R / N / D con las mismas teclas Q (arriba) y Z (abajo).
func selector_up() -> String:
	if gear == 0:
		gear = 1
		_after_shift()
		return "Punto muerto (N)"
	if gear == 1:
		gear = start_gear()
		_after_shift()
		return "D: marcha adelante (sale en %sª)" % gear_names[gear]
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
	if gear >= gears.size() - 1:
		return false
	if gear == 1:
		gear = start_gear()
	else:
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

func _shift_to(g: int) -> void:
	if g < gear:
		_up_block = 2.5                   # tras reducir, no vuelve a subir enseguida (no "caza" marchas)
		if _esc_t > 0.0:
			_esc_block = 12.0             # la subida por el corte no salió bien: dejarla un rato
	var up := g > gear
	gear = g
	_after_shift()
	if up:
		shift_cooldown = 0.4              # al subir, la siguiente puede venir antes (en 1ª-4ª las vueltas suben muy rápido)

func _after_shift() -> void:
	shift_timer = shift_time
	shift_cooldown = 0.75
	shifted.emit(gear_name())

func toggle_range() -> String:
	if absf(speed()) > 60.0:
		return "Para el camión para cambiar la reductora"
	low_range = not low_range
	return "Reductora ACTIVADA (L)" if low_range else "Reductora desactivada (H)"

func toggle_awd() -> String:
	if not awd_capable:
		awd = false
		return "Este camión no tiene tracción total"
	awd = not awd
	return "Tracción 4x4" if awd else "Tracción 4x2 (solo eje trasero)"

func toggle_auto() -> String:
	auto_gearbox = not auto_gearbox
	return "Cambio AUTOMÁTICO" if auto_gearbox else "Cambio MANUAL (Q sube, Z baja)"

## Freno de una rueda. t_full = par a plena presión, b = presión 0..1 (más de 1 = freno de muelle),
## v_ground = velocidad del vehículo sobre el suelo. Con el vehículo prácticamente parado la rueda
## queda bloqueada (aparcado); en marcha, el ABS suelta la presión si la rueda empieza a deslizar.
## Devuelve el par aplicado (la reacción va al chasis: el morro se hunde).
static func apply_wheel_brake(w: RigidBody2D, b: float, delta: float, t_full := BRAKE_T, v_ground := 0.0, abs_on := true) -> float:
	if b <= 0.0:
		if w.lock_rotation:
			w.lock_rotation = false
		return 0.0
	if absf(w.angular_velocity) < LOCK_SPIN and absf(v_ground) < 12.0:
		w.angular_velocity = 0.0
		w.lock_rotation = true
		return 0.0
	w.lock_rotation = false
	var t := t_full * b
	var surf := absf(w.angular_velocity) * WHEEL_R
	if abs_on and absf(v_ground) > 30.0 and surf < absf(v_ground) * (1.0 - ABS_SLIP):
		t *= 0.2                          # ABS: suelta y deja que la rueda recupere giro
	var inertia := w.inertia if w.inertia > 0.0 else 0.5 * w.mass * 576.0
	t = minf(t, absf(w.angular_velocity) * inertia / delta)   # sin invertir el giro
	var applied := -signf(w.angular_velocity) * t
	w.apply_torque(applied)
	return applied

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
	# Compresor movido por el motor: el caudal va con las vueltas (al ralentí carga muy despacio,
	# a 1200-1500 rpm unas 3-4 veces más rápido) y cae al acercarse a la presión de corte.
	# Ralentí: de 4 a 8,5 bar en ~70 s; a 1500 rpm, en ~20 s.
	var rate := 0.0
	if compressor_on and engine_running:
		var flow := 0.055 * pow(maxf(rpm, 0.0) / IDLE_RPM, 1.35)
		rate = flow * (1.0 - 0.4 * air_min() / AIR_MAX) * delta
	for i in 2:
		var use := 0.0
		if brake and not braking:
			use += 0.35                   # cada pisada gasta aire
		if brake:
			use += 0.003 * delta          # pedal pisado: solo pequeñas fugas (el aire se gasta al pisar)
		air[i] = clampf(air[i] + rate * (1.0 if i == 0 else 0.93) - use, 0.0, AIR_MAX)
	spring_brake = handbrake or air_min() < AIR_SPRING

func set_suspension_input(dir: float, delta: float) -> void:
	susp_target = clampf(susp_target + dir * SUSP_RATE * delta, susp_min, susp_max)

## Velocidad máxima (km/h) permitida por la altura actual de la suspensión; 0 = sin límite.
func susp_speed_limit() -> float:
	if susp_len > SUSP_HIGH_FROM or susp_target > SUSP_HIGH_FROM:
		return SUSP_HIGH_KMH
	if susp_len < SUSP_LOW_FROM or susp_target < SUSP_LOW_FROM:
		return SUSP_LOW_KMH
	return 0.0

## Si vas más rápido de lo que permite la altura pedida, la suspensión vuelve sola a la altura de marcha.
func _susp_speed_guard(v: float) -> void:
	var kmh := absf(v) / TruckSystems.PX_PER_KMH
	if susp_target > SUSP_HIGH_FROM and kmh > SUSP_HIGH_KMH + 4.0:
		susp_target = SUSP_HIGH_FROM - 0.5
		susp_limited.emit("Suspensión alta solo hasta %d km/h: vuelve a la altura de marcha" % int(SUSP_HIGH_KMH))
	elif susp_target < SUSP_LOW_FROM and kmh > SUSP_LOW_KMH + 4.0:
		susp_target = SUSP_LOW_FROM + 0.5
		susp_limited.emit("Suspensión baja solo hasta %d km/h: vuelve a la altura de marcha" % int(SUSP_LOW_KMH))

func suspension_pct() -> float:
	return (susp_len - susp_min) / (susp_max - susp_min)

# ---------------------------------------------------------------- física
## input: -1..1 (A/D), brake_key: S.
func drive(input: float, brake_key: bool, has_fuel: bool, delta: float) -> void:
	var v := speed()
	var brake := brake_key or input < 0.0
	if not has_fuel and engine_running:
		stop_engine()
	# Pedales: el pie tarda un poco en pisar y soltar (salidas y frenadas progresivas)
	var throttle_in := maxf(input, 0.0) if engine_running else 0.0
	var cap := speed_cap
	var sl := susp_speed_limit() * TruckSystems.PX_PER_KMH
	if sl > 0.0:
		cap = sl if cap <= 0.0 else minf(cap, sl)
	if cap > 0.0 and absf(v) > cap:
		throttle_in = minf(throttle_in, clampf((cap + 15.0 - absf(v)) / 15.0, 0.0, 1.0))
	throttle_pedal = move_toward(throttle_pedal, throttle_in, (2.5 if throttle_in > throttle_pedal else 5.0) * delta)
	# Freno: al pisar entra suave y la presión sube mientras se mantiene (con teclado no hay
	# término medio: así un toque frena poco y mantener pulsado llega a la frenada a fondo)
	if brake:
		brake_pedal = minf(1.0, maxf(brake_pedal, PEDAL_FIRST) + PEDAL_RATE * delta)
	else:
		brake_pedal = move_toward(brake_pedal, 0.0, 5.0 * delta)
	var throttle := throttle_pedal * power_factor
	_update_air(brake, delta)
	var brake_power := clampf(air_min() / AIR_WARN, 0.25, 1.0) * brake_eff * brake_wear * brake_pedal
	brake_press = move_toward(brake_press, brake_power, AIR_LAG * delta)
	# Con la escala de velocidad, la deceleración "que se ve" en km/h es SPEED_SCALE veces la física:
	# se divide para que el velocímetro baje como en un camión real (~0,55 g a fondo). En bajada se
	# añade la parte de la gravedad del juego (2,5 g) que un freno real no tendría que vencer.
	var downhill := maxf(0.0, sin(chassis.rotation) * signf(v)) if absf(v) > 1.0 else 0.0
	var decel := DECEL_MAX / TruckSystems.SPEED_SCALE + G * downhill * 0.6
	brake_wheel_t = train_mass * decel * WHEEL_R / maxf(1.0, float(brake_wheels)) * brake_mult

	# Arranque: el motor se embala un momento antes de quedarse al ralentí
	if engine_running and not _was_running:
		_flare = 1.0
		rpm = maxf(rpm, 300.0)
	_was_running = engine_running
	_flare = maxf(0.0, _flare - delta * 0.9)

	shift_timer = maxf(0.0, shift_timer - delta)
	spin_f = lerpf(spin_f, wheel_spin(), clampf(delta * 12.0, 0.0, 1.0))
	var r := ratio()
	var shifting := shift_timer > 0.0 and gear != 1
	# Vueltas de rueda en el sentido de la marcha (si rueda hacia atrás con marcha adelante, cuenta como parado)
	var wheel_rpm := maxf(0.0, spin_f * K_RPM * r) if gear != 1 else absf(spin_f) * K_RPM * absf(r)
	var engaged := gear != 1 and not shifting and engine_running

	# Turbo: la presión sube con carga y vueltas, con retardo (más lento a pocas vueltas)
	# Sin carga (en vacío, acelerando en punto muerto) el turbo apenas sopla: la presión la da la carga
	var boost_target := throttle * clampf((rpm - 750.0) / 550.0, 0.0, 1.0) * (1.0 if engaged else 0.2)
	var spool := lerpf(0.5, 1.6, clampf((rpm - 800.0) / 900.0, 0.0, 1.0))
	boost = move_toward(boost, boost_target, (spool if boost_target > boost else 1.1) * delta)
	var torque_avail := (NA_SHARE + (1.0 - NA_SHARE) * boost)

	# Embrague automatizado: patina hasta que las ruedas alcanzan las vueltas de salida
	var target_rpm: float
	var drive_t := 0.0                       # par motor entregado (0..1 de ENGINE_T)
	clutch_slip = 0.0
	if not engine_running:
		target_rpm = 200.0 if cranking else 0.0
		clutch = 0.0
	elif gear == 1:
		clutch = 0.0
		target_rpm = IDLE_RPM + _flare * 380.0 + throttle * (LIMIT_RPM - IDLE_RPM)
	elif shifting:
		clutch = 0.0
		# Sincronizado: el motor baja (o da un golpe de gas al reducir) hasta las vueltas de la nueva marcha
		target_rpm = clampf(wheel_rpm, IDLE_RPM, LIMIT_RPM)
	else:
		var launch := LAUNCH_RPM + throttle * 250.0
		if wheel_rpm < launch and throttle > 0.02:
			clutch = clampf(wheel_rpm / launch, 0.0, 1.0)
			target_rpm = maxf(launch, wheel_rpm)
			clutch_slip = throttle * (1.0 - clutch) * absf(r) / 6.0
			drive_t = throttle * torque_curve(rpm) * torque_avail
		elif wheel_rpm < IDLE_RPM * 0.92:
			clutch = 0.0                     # parado sin gas: embrague abierto, motor al ralentí
			target_rpm = IDLE_RPM
		else:
			clutch = 1.0
			target_rpm = wheel_rpm
			# El regulador mantiene el ralentí: aporta un poco de gasóleo si las vueltas caen
			var idle_hold := clampf((IDLE_RPM + 60.0 - wheel_rpm) / 150.0, 0.0, 0.2)
			drive_t = maxf(throttle, idle_hold) * torque_curve(rpm) * torque_avail
	# Inercia del motor
	var rate: float
	if clutch >= 1.0:
		rate = 6000.0                        # unido a las ruedas
	elif target_rpm > rpm:
		rate = 900.0 + 1700.0 * maxf(throttle, 0.4 if shifting else 0.0)
	else:
		rate = 1100.0 if (retarder >= 1 or shifting) else 650.0
	if not engine_running:
		rate = 500.0 if not cranking else 600.0
	rpm = clampf(move_toward(rpm, target_rpm, rate * delta), 0.0, LIMIT_RPM + 40.0)

	var dw := driven_wheels()
	# Inercia del motor vista desde las ruedas (× relación²): en marchas cortas las ruedas
	# "arrastran" el volante motor y no se embalan; con el embrague abierto, ruedas libres.
	for w in wheels:
		var extra := 0.0
		if clutch > 0.0 and dw.has(w):
			extra = ENGINE_INERTIA * r * r * clutch / dw.size()
		w.inertia = WHEEL_INERTIA + extra
	var total_drive := 0.0
	exhaust_brake_on = false
	var eb_sig := 0.0
	if engaged:
		var dir := signf(r)
		if drive_t > 0.0:
			var t := drive_t * engine_t * absf(r) * dir
			# Diferencial abierto: si una rueda patina, se pierde par. Con el bloqueo no.
			if not diff_lock:
				for w in dw:
					if absf(w.angular_velocity) * WHEEL_R > absf(v) * 1.3 + 40.0:
						t *= 0.6
						break
			if diff_lock and dw.size() == 2:
				var avg := (dw[0].angular_velocity + dw[1].angular_velocity) * 0.5
				for w in dw:
					w.angular_velocity = avg
			for w in dw:
				w.apply_torque(t / dw.size())
			total_drive = t
		elif clutch >= 1.0 and rpm > IDLE_RPM + 40.0:
			# Freno motor (más fuerte en marchas cortas). Retarder pos. 1+ = freno de escape.
			var frac := clampf((rpm - IDLE_RPM) / 1000.0, 0.0, 1.4)
			var eb := ENGINE_BRAKE * absf(r) * frac
			eb_sig = 0.35 * frac
			if retarder >= 1:
				eb *= 2.6
				exhaust_brake_on = true
				eb_sig = minf(1.0, 0.6 + 0.4 * frac)
			for w in dw:
				_resist(w, eb / dw.size(), delta)
	# Pasado de vueltas por arrastre (cuesta abajo en una marcha corta): el motor retiene
	if engaged and wheel_rpm > LIMIT_RPM:
		var over := (wheel_rpm - LIMIT_RPM) / 200.0
		for w in dw:
			_resist(w, ENGINE_BRAKE * absf(r) * (1.0 + minf(over, 3.0) * 4.0) / dw.size(), delta)
	# Retarder hidráulico (posiciones 2 y 3): frena el eje trasero sin gastar frenos
	if retarder >= 2 and throttle == 0.0 and absf(v) > 30.0:
		var rt := RETARDER_T * retarder_mult * (0.5 if retarder == 2 else 1.0) * clampf(absf(v) / 300.0, 0.0, 1.0)
		_resist(wheels[0], rt, delta)
	# Frenos: par real en cada rueda; parado o casi, la rueda queda bloqueada.
	# Freno de servicio = los dos ejes; freno de mano/muelle = eje trasero.
	# Ayuda de arranque en pendiente: al soltar el freno parado y con marcha, lo mantiene
	# hasta que el embrague empieza a tirar (o 2 s), así no se va hacia atrás.
	if brake:
		hill_hold = 2.0 if (gear != 1 and absf(v) < 15.0) else 0.0
	elif hill_hold > 0.0:
		hill_hold -= delta
		# Se suelta en cuanto el motor tira lo bastante para no irse hacia atrás (como el
		# asistente de arranque en pendiente real). Antes esperaba a que el embrague patinara
		# más de un 35 %, pero con la rueda retenida no podía: se quedaba frenado 2 s.
		var pull := drive_t * engine_t * absf(r) / WHEEL_R
		var slope_f := train_mass * G * maxf(0.0, -sin(chassis.rotation) * signf(r))
		if (drive_t > 0.12 and pull > slope_f * 1.1) or gear == 1 or throttle_pedal <= 0.0 and hill_hold < 1.0:
			hill_hold = 0.0
	var hold := 0.8 if (hill_hold > 0.0 and not brake) else 0.0
	var brake_t := 0.0
	abs_active = false
	for i in wheels.size():
		var b := maxf(brake_press, hold)
		var tf := brake_wheel_t
		if spring_brake and i == 0:
			b = maxf(b, 1.0)
			tf = maxf(tf, BRAKE_T)            # el freno de muelle retiene con su propio par
		if b > 0.0 and absf(v) > 30.0 and absf(wheels[i].angular_velocity) * WHEEL_R < absf(v) * (1.0 - ABS_SLIP):
			abs_active = true
		brake_t += apply_wheel_brake(wheels[i], b, delta, tf, v)
	# Calentamiento de frenos (bajadas largas frenando sin retarder => pierden eficacia)
	brake_temp += absf(v) * 0.9 * brake_press * delta
	brake_temp = maxf(AMBIENT_C, brake_temp - (brake_temp - AMBIENT_C) * (0.015 + absf(v) * 0.00003) * delta * 10.0)
	brake_eff = 1.0 - clampf((brake_temp - 300.0) / 300.0, 0.0, 0.6)
	# Transferencia de carga: la reacción del par motriz levanta el morro y la del freno lo hunde
	# (Limitada al par de 1ª sin reductora: con la reductora el morro se levantaba tanto que rozaba los puentes.)
	var react_cap := engine_t * absf(gears[2])
	chassis.apply_torque(-clampf(total_drive, -react_cap, react_cap) * DRIVE_REACTION - brake_t * BRAKE_REACTION)
	# Rodadura + aire
	var vel := chassis.linear_velocity
	if vel.length() > 1.0:
		var drag := roll_res * train_mass * G + AERO * vel.length_squared()
		chassis.apply_central_force(-vel.normalized() * minf(drag, vel.length() * chassis.mass * 20.0))
	if throttle > 0.0 and not grounded():
		chassis.apply_torque((1.0 if r >= 0.0 else -1.0) * throttle * AIR_TORQUE)

	# Señales para el sonido, el consumo y el humo
	var load_target := drive_t if engine_running else 0.0
	engine_load = lerpf(engine_load, load_target, clampf(delta * 8.0, 0.0, 1.0))
	var sig := drive_t - eb_sig
	if gear == 1 or clutch <= 0.0:
		sig = throttle * (0.8 if rpm < target_rpm - 60.0 else 0.35)   # acelerón en vacío
	if not engine_running:
		sig = 0.0
	load_signal = lerpf(load_signal, sig, clampf(delta * 10.0, 0.0, 1.0))
	accel_f = lerpf(accel_f, (v - _prev_v) / delta, clampf(delta * 3.0, 0.0, 1.0))
	_prev_v = v

	_auto_shift(v, throttle, delta)
	_susp_speed_guard(v)
	_update_suspension(delta)

	if braking and not brake:
		brake_released.emit()
	braking = brake
	reversing = gear == 0
	for bl in brake_lights:
		bl.color = Color(1.0, 0.15, 0.1) if brake else Color(0.5, 0.05, 0.05)
	exhaust.emitting = engine_running
	var puff := clampf(engine_load * (1.3 - boost * 0.6), 0.0, 1.0)     # humo negro al pisar antes de que sople el turbo
	exhaust.modulate.a = 0.2 + 0.8 * puff
	exhaust.speed_scale = 0.6 + 0.9 * engine_load

## Cambio automatizado: decide por la velocidad real (no por la rueda que patina),
## salta marchas cuando va ligero y reduce antes si la cuesta puede con él.
var _up_block := 0.0
var _redline_t := 0.0                 # tiempo seguido con el motor en el regulador
var _esc_t := 0.0                     # ventana tras una subida por el corte
var _esc_block := 0.0
var cab_shape: CollisionShape2D

func _auto_shift(v: float, throttle: float, delta: float) -> void:
	shift_cooldown = maxf(0.0, shift_cooldown - delta)
	_up_block = maxf(0.0, _up_block - delta)
	_esc_block = maxf(0.0, _esc_block - delta)
	_esc_t = maxf(0.0, _esc_t - delta)
	if not auto_gearbox or gear < 2 or shift_timer > 0.0:
		return
	var ground := maxf(0.0, v) / WHEEL_R
	# Parado (o yéndose hacia atrás): preselecciona la marcha de salida según carga y pendiente
	if v < -8.0 and gear > start_gear():
		_shift_to(start_gear())
		return
	if absf(v) < 8.0 and throttle < 0.05:
		var sg := start_gear()
		if sg != gear and shift_cooldown <= 0.0:
			gear = sg
			shift_cooldown = 0.6
		return
	if shift_cooldown > 0.0:
		return
	# Saliendo con el embrague patinando: solo baja si de verdad no puede arrancar (rampa)
	if clutch < 1.0:
		var sg := start_gear()
		if gear > sg and absf(v) < 60.0:
			_shift_to(sg)
		elif throttle > 0.5 and accel_f < 12.0 and absf(v) < 40.0 and gear > 2:
			_shift_to(maxi(2, gear - 2))
		elif v >= 60.0 and gear > 2:
			# En marcha, el embrague patina porque las vueltas se han caído (cuesta): reducir
			var g := gear - 1
			while g > 2 and _rpm_for(g, ground) < 1400.0:
				g -= 1
			if _rpm_for(g, ground) < LIMIT_RPM - 250.0:
				_shift_to(g)
		return
	var rpm_now := _rpm_for(gear, ground)
	# Motor clavado en el regulador (a fondo, cuesta suave o ruedas patinando): un conductor sube ya.
	# Solo si la marcha siguiente empuja al menos lo mismo (en el corte el par cae), así no caza marchas.
	# Con la reductora (obstáculos, rampas brutales) o casi parado no: ahí el conductor va en corta a propósito
	if throttle > 0.05 and rpm > RED_RPM and gear < gears.size() - 1 and not low_range and v > 60.0 and _esc_block <= 0.0:
		_redline_t += delta
	else:
		_redline_t = 0.0
	if _redline_t > 0.4:
		# Lo que quedará tras el corte de par del cambio: en una rampa fuerte no compensa (se iría para atrás)
		# Fuerza que pide la cuesta, medida (lo que empuja ahora menos lo que acelera): más fiable que la
		# inclinación del chasis, que cabecea
		var turbo_k := NA_SHARE + (1.0 - NA_SHARE) * boost
		var need0 := maxf(0.0, _force_for(gear, rpm) * throttle * turbo_k - train_mass * accel_f)
		var v_aft := maxf(0.0, v) - maxf(0.0, need0 / train_mass) * shift_time
		var r_next := _rpm_for(gear + 1, maxf(0.0, v_aft) / WHEEL_R)
		var pulls := _force_for(gear + 1, r_next) * turbo_k > need0 * 1.2 + train_mass * 8.0
		var slipping := absf(wheel_spin()) > ground * 1.15 + 0.5
		if r_next > DOWN_RPM + 200.0 and pulls and (slipping or _force_for(gear + 1, r_next) >= _force_for(gear, rpm) * 0.95):
			_redline_t = 0.0
			_up_block = 0.0
			_esc_t = 3.0                  # si en 3 s tiene que volver a reducir, no insistir en un rato
			_shift_to(gear + 1)
			return
	var need := _force_needed(v)
	var up_at := lerpf(UP_RPM_ECO, UP_RPM, clampf((throttle - 0.3) / 0.6, 0.0, 1.0))
	# Un conductor no sube de marcha despacio si el camión está perdiendo velocidad (cuesta, montículo)
	var losing := v < 140.0 and accel_f < -4.0
	if throttle > 0.05 and rpm_now > up_at and gear < gears.size() - 1 and _up_block <= 0.0 and not losing:
		# La marcha más larga (hasta 3 saltos) que deja vueltas y fuerza suficientes
		var best := -1
		# Velocidad que quedará al terminar el cambio (sin tracción durante SHIFT_TIME): en rampa fuerte
		# no compensa subir de marcha porque se pararía a mitad del cambio.
		var v_after := maxf(0.0, v) - maxf(0.0, need / train_mass) * shift_time
		var ground_after := maxf(0.0, v_after) / WHEEL_R
		for g in range(gear + 1, mini(gear + 4, gears.size())):
			var rg := _rpm_for(g, ground_after)
			var min_rpm := lerpf(1000.0, 1250.0, throttle)
			if rg >= min_rpm and _force_for(g, rg) * (NA_SHARE + (1.0 - NA_SHARE) * boost) > need * 1.15 + train_mass * 8.0:
				best = g
		if best == -1 and _rpm_for(gear + 1, ground_after) > DOWN_RPM + 120.0 and need < _force_for(gear + 1, _rpm_for(gear + 1, ground_after)) * 0.7:
			best = gear + 1
		if best != -1:
			_shift_to(best)
			return
	if gear > 2:
		var down_at := DOWN_RPM + 300.0 * throttle
		# En cuesta, si no puede con ella y pierde vueltas, reduce antes (y salta si hace falta)
		var struggling := throttle > 0.6 and accel_f < -15.0 and rpm_now < 1250.0
		if rpm_now < down_at or struggling:
			var g := gear - 1
			while g > 2 and _rpm_for(g - 1, ground) < 1450.0 and (rpm_now < 800.0 or (struggling and _rpm_for(g, ground) < 1150.0)):
				g -= 1
			if _rpm_for(g, ground) < LIMIT_RPM - 250.0:
				_shift_to(g)

## Par que se opone al giro de la rueda, sin invertirlo nunca en un paso (estable a cualquier relación).
func _resist(w: RigidBody2D, t: float, delta: float) -> void:
	var lim := absf(w.angular_velocity) * w.inertia / delta
	w.apply_torque(-signf(w.angular_velocity) * minf(t, lim))

## Suspensión neumática: la válvula niveladora mete o saca aire para que el chasis quede a la
## altura elegida con cualquier carga; la rigidez crece con la presión (frecuencia constante).
func _update_suspension(delta: float) -> void:
	if air_min() > 3.0:
		susp_len = move_toward(susp_len, susp_target, SUSP_RATE * delta)
	bump = maxf(0.0, bump - delta * 6.0)
	if _len_f.size() != springs.size():
		_len_f.resize(springs.size())
		for i in springs.size():
			_len_f[i] = susp_len
		_tgt_f = susp_len
	_tgt_f = lerpf(_tgt_f, susp_len, clampf(delta / 1.0, 0.0, 1.0))
	for i in springs.size():
		var s := springs[i]
		var length := chassis.to_global(spring_anchors[i]).distance_to(wheels[i].global_position)
		# Válvula niveladora: corrige la ALTURA media (filtrada ~1 s, con zona muerta), no la fuerza
		# instantánea. Antes seguía a la fuerza y, en baches a velocidad, el fuelle se "inflaba" solo
		# hasta el tope: la suspensión se hundía de golpe y los ejes marcaban 48 t.
		_len_f[i] = lerpf(_len_f[i], length, clampf(delta / 1.0, 0.0, 1.0))
		# La altura pedida también se filtra igual: al subir o bajar la suspensión cambia la longitud libre
		# del muelle (la carga no), y comparar con la altura sin filtrar inflaba los fuelles de golpe (ejes a 40 t).
		var err := (_tgt_f - _len_f[i]) / SUSP_STATIC          # > 0: más hundido de lo pedido
		# Tope de goma: si el fuelle se comprime casi del todo, el tope empuja (el chasis no toca el suelo)
		if length < BUMP_STOP:
			var dir := (wheels[i].global_position - chassis.to_global(spring_anchors[i])).normalized()
			var fb := (BUMP_STOP - length) * _bag_force[i] * 0.9
			chassis.apply_force(-dir * fb, chassis.to_global(spring_anchors[i]) - chassis.global_position)
			wheels[i].apply_central_force(dir * fb)
		# Con el fuelle hundido contra el tope o la rueda en el aire no se corrige (la válvula no "ve" la carga)
		# (tampoco se desinfla con la rueda colgando: al pasar un montículo o un bache la rueda queda en el
		# aire unos segundos y, al volver a apoyar, el fuelle desinflado dejaba el chasis tirado en la cresta)
		# Hundido (err > 0) se infla aunque la rueda bote un instante; para desinflar hace falta la rueda apoyada.
		var touching := wheels[i].get_contact_count() > 0
		# Mientras sube o baja la altura (y un momento después) la válvula no corrige: solo cambia la altura
		var changing := absf(susp_len - _tgt_f) > 0.6
		var can_fix := not changing and length > BUMP_STOP + 4.0 and (err > 0.0 or touching or air_min() < 3.0)
		if absf(err) > 0.04 and can_fix:
			var corr := clampf(err, -0.4, 0.7) * delta / LEVEL_TAU
			if air_min() < 3.0:
				corr = minf(corr, 0.0)                 # sin aire no puede inflar los fuelles
			_bag_force[i] = clampf(_bag_force[i] * (1.0 + corr), 300.0, 20000.0)
		var k := _bag_force[i] / SUSP_STATIC
		var m := _bag_force[i] / G
		s.stiffness = k
		s.damping = 2.0 * SUSP_ZETA * sqrt(k * m)
		s.rest_length = susp_len + SUSP_STATIC
		# Velocidad de compresión: los golpes secos se oyen
		if _prev_len.size() == springs.size():
			var vel := (length - _prev_len[i]) / delta
			bump = maxf(bump, clampf((absf(vel) - 60.0) / 300.0, 0.0, 1.0))
			_prev_len[i] = length
		else:
			_prev_len.resize(springs.size())
			_prev_len[i] = length

# ---------------------------------------------------------------- motor: contacto y arranque
func stop_engine() -> void:
	engine_running = false
	cranking = false

## Peso por eje aproximado (toneladas "de juego") a partir de la compresión de los fuelles.
func axle_loads() -> Array:
	var out := []
	for i in springs.size():
		out.append(_bag_force[i] / G * TONS_PER_MASS if i < _bag_force.size() else 0.0)
	return out
