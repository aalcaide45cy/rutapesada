class_name TruckSystems
extends Node
## Sistemas de simulador: contacto y arranque con precalentamiento, temperatura del motor,
## presión de aceite, batería, combustible y AdBlue, tacógrafo, crucero y limitador,
## averías por maltrato, luces, claxon, limpiaparabrisas y bloqueo de diferencial.

signal message(text: String)
signal blink_tick                     # clic del intermitente
signal engine_started
signal engine_stopped

const FUEL_MAX := 200.0
const ADBLUE_MAX := 40.0
const ADBLUE_RATIO := 0.05            # AdBlue ≈ 5 % del gasóleo (como en un Euro 6)
const LIMITER_KMH := 90.0
const LIMITER_MIN := 30.0
## Consumo: 200 g/kWh de gasóleo (0,84 kg/L) → litros por kWh entregado; ralentí ≈ 2,2 L/h.
const L_PER_KWH := 0.238
const IDLE_LPH := 2.2
## Las aceleraciones del juego son más vivas que las de un camión real de 40 t (que tarda casi un
## minuto en llegar a 80): solo cuenta una parte de la inercia para que el consumo sea el de verdad.
const ACC_SHARE := 0.25
## Escala de velocidad: el mundo se ve "pequeño" (40 px = 1 m) y a la velocidad física real parecía
## que se iba mucho más rápido. El velocímetro, el crucero, el limitador y las marchas cuentan el doble
## (SPEED_SCALE): a 60 km/h en pantalla el camión recorre lo que antes eran 30.
const SPEED_SCALE := 2.0
const PX_PER_KMH := 40.0 / 3.6 / SPEED_SCALE
const DRIVE_LIMIT_MIN := 270.0        # 4 h 30 min de conducción continua
const BREAK_MIN := 45.0               # pausa obligatoria

var truck: Truck
var env: WorldEnv

# ---- Motor y arranque
var contact := false
var preheat := 0.0                    # 0..1 (bujías de precalentamiento)
var crank_timer := 0.0
var crank_needed := 0.0
var coolant := 20.0                   # °C
var oil_bar := 0.0
var battery_soc := 0.85               # carga de la batería 0..1
var volts := 0.0

# ---- Depósitos
var fuel := 160.0
var adblue := 30.0
var fuel_rate := 0.0                  # L/s instantáneos (consumo real que marca el ordenador)
var fuel_lph := 0.0                   # L/h instantáneos
var fuel_cut := false                 # en retención sin acelerar: inyección cortada (0 L/h)
var fuel_max := FUEL_MAX               # depósito del camión (lo pone main.gd según la ficha)
var fuel_mult := 1.0                   # consumo relativo del camión y la dificultad
## La ruta está comprimida (como el tacógrafo): cada segundo de juego son varios segundos de viaje
## real, así que el depósito baja fuel_time_k veces lo que marca el consumo instantáneo.
var fuel_time_k := 10.0
var damage_mult := 1.0                 # resistencia del camión, mejoras de chasis y dificultad
var hp := 460.0                        # potencia (CV) y par (N·m) reales de la ficha, para el consumo
var torque_nm := 2300.0
var consumption_l100 := 0.0
var power_kw := 0.0                    # potencia que entrega el motor según el modelo de consumo
var grade_at: Callable                 # pendiente media de la carretera en x (la pone main; sin baches)
var _v_prev := 0.0
var _acc_f := 0.0
var _grade_f := 0.0

# ---- Ordenador de a bordo: datos del viaje (se ponen a cero en cada encargo)
var trip_km := 0.0                    # km recorridos (los del cuentakilómetros)
var trip_s := 0.0                     # tiempo con el motor en marcha
var trip_move_s := 0.0                # tiempo en movimiento
var trip_idle_s := 0.0                # al ralentí parado
var trip_fuel_l := 0.0                # consumo real acumulado (para la media en L/100)
var trip_tank_l := 0.0                # lo que ha bajado el depósito
var trip_adblue_l := 0.0
var trip_vmax := 0.0
var trip_cut_s := 0.0                 # rodando con la inyección cortada (retención)
var trip_green_s := 0.0               # en la zona verde de vueltas (1000-1500 rpm)
var trip_over_s := 0.0                # por encima del límite de la vía
var trip_hard_brakes := 0
var _hard_brake := false

var odo_km := 284516.0                # cuentakilómetros (el camión no es nuevo)

# ---- Tacógrafo (minutos de juego)
var drive_min := 0.0
var break_min := 0.0
var day_drive_min := 0.0
var oil_c := 20.0                    # temperatura del aceite (°C)
var gearbox_c := 20.0                 # temperatura de la caja de cambios (°C)

# ---- Crucero / limitador
var cruise_on := false
var cruise_kmh := 0.0
var limiter_on := true
## Limitador ajustable: velocidad fijada a mano, o modo automático que la ajusta al límite de la vía
## (como el limitador inteligente de los coches y camiones modernos, que lee las señales).
var limiter_kmh := LIMITER_KMH        # velocidad a la que limita ahora
var limiter_max := LIMITER_KMH        # tope: velocidad máxima del camión (ficha) y 90 legales
var limiter_auto := false
var road_limit := 0                   # límite de la vía donde está el camión (lo pone main)
var road_limit_ahead := 0             # el más bajo de lo que hay justo por delante (lectura de señales)

# ---- Averías (0..100 %)
var dmg_engine := 0.0
var dmg_clutch := 0.0
var dmg_brakes := 0.0
var dmg_diff := 0.0
var dmg_chassis := 0.0                # bajos y carrocería (roces, golpes con puentes)

# ---- Luces y accesorios
var lights_mode := 0                  # 0 apagadas, 1 posición/gálibo, 2 cruce
var high_beam := false
var indicator := 0                    # -1 izquierda, 0 nada, 1 derecha
var hazards := false
var beacon := false
var horn := false
var air_horn := false
var wipers := 0                       # 0 parado, 1 intermitente, 2 rápido
var blink_on := false
var _blink_t := 0.0

func setup(t: Truck, e: WorldEnv) -> void:
	truck = t
	env = e

# ---------------------------------------------------------------- mandos
func ignition() -> void:
	if truck.engine_running:
		truck.stop_engine()
		contact = false
		engine_stopped.emit()
		message.emit("Motor parado. Contacto quitado")
		return
	if not contact:
		contact = true
		preheat = 1.0 if coolant > 50.0 else 0.0
		message.emit("Contacto. Precalentando… pulsa %s otra vez para arrancar" % Settings.keys_text("ignition"))
		return
	if truck.cranking:
		return
	if fuel <= 0.0:
		message.emit("Sin combustible")
		return
	if battery_soc < 0.15:
		message.emit("Batería descargada: no arranca")
		return
	truck.cranking = true
	crank_timer = 0.0
	crank_needed = 0.9 if preheat >= 1.0 else 2.6
	if preheat < 1.0:
		message.emit("Arrancando en frío… (mejor esperar a que se apague el testigo de precalentamiento)")

func toggle_lights() -> void:
	lights_mode = (lights_mode + 1) % 3
	if lights_mode < 2:
		high_beam = false
	message.emit(["Luces apagadas", "Luces de posición y gálibo", "Luces de cruce"][lights_mode])

func toggle_high_beam() -> void:
	if lights_mode < 2:
		message.emit("Enciende primero las luces de cruce")
		return
	high_beam = not high_beam

func set_indicator(dir: int) -> void:
	indicator = 0 if indicator == dir else dir

func toggle_cruise() -> void:
	if cruise_on:
		cruise_on = false
		message.emit("Crucero desactivado")
		return
	var kmh := absf(truck.speed()) / PX_PER_KMH
	if kmh < 30.0 or truck.gear < 2:
		message.emit("El crucero funciona a partir de 30 km/h")
		return
	cruise_on = true
	cruise_kmh = roundf(kmh)
	message.emit("Crucero a %d km/h" % int(cruise_kmh))

## + / −: con el crucero puesto ajustan el crucero; si no, el limitador (como los mandos del volante).
## Un toque cambia 1 km/h; manteniendo la tecla salta de 5 en 5 (coarse).
func cruise_adjust(dir: int, coarse := false) -> void:
	if cruise_on:
		cruise_kmh = clampf(_step_kmh(cruise_kmh, dir, coarse), 30.0, minf(110.0, limiter_max))
		message.emit("Crucero a %d km/h" % int(cruise_kmh))
		return
	var was_auto := limiter_auto
	limiter_auto = false
	limiter_on = true
	limiter_kmh = clampf(_step_kmh(limiter_kmh, dir, coarse), LIMITER_MIN, limiter_max)
	message.emit("Limitador a %d km/h%s" % [int(limiter_kmh), " (modo automático quitado)" if was_auto else ""])

static func _step_kmh(v: float, dir: int, coarse: bool) -> float:
	v = roundf(v)
	if not coarse:
		return v + dir
	if dir > 0:
		return (floorf(v / 5.0) + 1.0) * 5.0
	return (ceilf(v / 5.0) - 1.0) * 5.0

func toggle_limiter() -> void:
	limiter_on = not limiter_on
	if not limiter_on:
		limiter_auto = false
	message.emit(("Limitador activado: %d km/h%s" % [int(limiter_kmh), " (automático)" if limiter_auto else ""]) if limiter_on else "Limitador desactivado")

## Fija el limitador al límite de la vía actual (una vez; luego se queda fijo).
func limiter_to_road() -> void:
	if road_limit <= 0:
		message.emit("No hay límite de velocidad señalizado aquí")
		return
	limiter_auto = false
	limiter_on = true
	limiter_kmh = clampf(float(road_limit), LIMITER_MIN, limiter_max)
	message.emit("Limitador fijado al límite de la vía: %d km/h" % int(limiter_kmh))

## Modo automático: el limitador sigue solo el límite de cada tramo (y se adelanta a las señales).
func toggle_limiter_auto() -> void:
	limiter_auto = not limiter_auto
	if limiter_auto:
		limiter_on = true
		_follow_road()
		message.emit("Limitador automático: sigue el límite de la vía (ahora %d km/h)" % int(limiter_kmh))
	else:
		message.emit("Limitador automático desactivado: se queda a %d km/h" % int(limiter_kmh))

func _follow_road() -> void:
	var lim := road_limit
	if road_limit_ahead > 0:
		lim = mini(lim, road_limit_ahead) if lim > 0 else road_limit_ahead
	if lim > 0:
		limiter_kmh = clampf(float(lim), LIMITER_MIN, limiter_max)

func reset_trip() -> void:
	trip_km = 0.0; trip_s = 0.0; trip_move_s = 0.0; trip_idle_s = 0.0
	trip_fuel_l = 0.0; trip_tank_l = 0.0; trip_adblue_l = 0.0; trip_vmax = 0.0
	trip_cut_s = 0.0; trip_green_s = 0.0; trip_over_s = 0.0; trip_hard_brakes = 0
	message.emit("Ordenador de a bordo: datos del viaje a cero")

func trip_l100() -> float:
	return trip_fuel_l / trip_km * 100.0 if trip_km > 0.05 else 0.0

## Lo que baja el depósito por km del cuentakilómetros (para la autonomía).
func tank_l_per_km() -> float:
	if trip_km > 0.3 and trip_tank_l > 0.2:
		return trip_tank_l / trip_km
	return 34.0 / 100.0 * fuel_time_k * fuel_mult      # aún sin datos: un consumo típico de 34 L/100

func range_km() -> float:
	return fuel / maxf(0.01, tank_l_per_km())

func cycle_retarder() -> void:
	truck.retarder = (truck.retarder + 1) % 4
	message.emit(["Retarder desconectado", "Freno motor (escape)", "Retarder posición 2", "Retarder posición 3"][truck.retarder])

func toggle_diff() -> void:
	truck.diff_lock = not truck.diff_lock
	message.emit("Bloqueo de diferencial " + ("ACTIVADO (no pases de 30 km/h)" if truck.diff_lock else "desactivado"))

func cycle_suspension_preset() -> void:
	var presets := [truck.susp_min + 2.0, clampf(Truck.SUSP_DEFAULT, truck.susp_min, truck.susp_max), truck.susp_max - 2.0]
	var names := ["baja (carga en muelle)", "normal", "alta (pistas)"]
	var idx := 0
	var best := 1e9
	for i in presets.size():
		var d := absf(truck.susp_target - presets[i])
		if d < best:
			best = d
			idx = i
	idx = (idx + 1) % presets.size()
	truck.susp_target = presets[idx]
	message.emit("Suspensión " + names[idx])

func cycle_wipers() -> void:
	wipers = (wipers + 1) % 3
	message.emit(["Limpiaparabrisas parado", "Limpiaparabrisas intermitente", "Limpiaparabrisas rápido"][wipers])

func damage_total() -> float:
	return dmg_engine + dmg_clutch + dmg_brakes + dmg_diff + dmg_chassis

func repair_cost() -> int:
	return int(ceil(damage_total() * 3.0))

func repair_all() -> void:
	dmg_engine = 0.0
	dmg_clutch = 0.0
	dmg_brakes = 0.0
	dmg_diff = 0.0
	dmg_chassis = 0.0

# ---------------------------------------------------------------- simulación
## Devuelve el acelerador final (el crucero puede acelerar por ti).
func update(delta: float, throttle_in: float, brake_in: bool) -> float:
	var minutes := delta * WorldEnv.MIN_PER_SEC
	var v := truck.speed()
	var kmh := absf(v) / PX_PER_KMH
	var running := truck.engine_running

	# Contacto, precalentamiento y motor de arranque
	if contact and not running:
		preheat = minf(1.0, preheat + delta / 2.5)
	if truck.cranking:
		crank_timer += delta
		battery_soc = maxf(0.0, battery_soc - 0.012 * delta)
		if crank_timer >= crank_needed:
			truck.cranking = false
			if battery_soc < 0.1:
				message.emit("La batería no tiene fuerza")
			else:
				truck.engine_running = true
				engine_started.emit()
				message.emit("Motor en marcha")

	# Temperatura del motor (termostato a ~85 °C; sube con carga, retarder y cuestas)
	var target_c := AMBIENTE()
	if running:
		# Como uno real: el termostato y el ventilador lo dejan en 85-95 °C; cargado subiendo un puerto
		# roza los 100. Solo pasa de 105 (zona roja) si se lleva pasado de vueltas o con el motor averiado.
		target_c = 86.0 + truck.engine_load * clampf(truck.rpm / 1800.0, 0.3, 1.2) * 10.0 + (4.0 if truck.retarder >= 2 and absf(v) > 30.0 else 0.0)
		target_c += maxf(0.0, truck.rpm - 1900.0) / 300.0 * 12.0 * truck.engine_load
		target_c += (1.0 - clampf(kmh / 25.0, 0.0, 1.0)) * truck.engine_load * 3.0   # poco aire en la rejilla
		target_c -= clampf(kmh / 90.0, 0.0, 1.0) * 4.0 * (1.0 - truck.engine_load)
		target_c += dmg_engine * 0.15
	var rate := 0.6 if running else 0.08
	coolant = move_toward(coolant, target_c, rate * delta * (1.0 + absf(target_c - coolant) * 0.03))

	# Presión de aceite
	if running:
		oil_bar = 1.2 + 3.4 * clampf((truck.rpm - 600.0) / 1900.0, 0.0, 1.0)
		oil_bar -= maxf(0.0, coolant - 100.0) * 0.06 + dmg_engine * 0.015
		oil_bar -= maxf(0.0, dmg_chassis - 60.0) * 0.04     # cárter tocado: pierde aceite
		oil_bar = maxf(0.2, oil_bar)
	else:
		oil_bar = move_toward(oil_bar, 0.0, 3.0 * delta)

	# Batería (sistema de 24 V)
	var light_draw := 0.0
	if lights_mode > 0: light_draw += 0.002
	if lights_mode == 2: light_draw += 0.003
	if beacon: light_draw += 0.002
	if running:
		battery_soc = minf(1.0, battery_soc + 0.006 * delta)
		volts = lerpf(volts, 28.2, clampf(delta * 3.0, 0.0, 1.0))
	else:
		if contact or lights_mode > 0 or hazards:
			battery_soc = maxf(0.0, battery_soc - (0.0008 + light_draw) * delta)
		var v_target := (21.5 + battery_soc * 3.4 - (3.5 if truck.cranking else 0.0)) if (contact or truck.cranking) else 0.0
		volts = lerpf(volts, v_target, clampf(delta * 6.0, 0.0, 1.0))

	# Combustible y AdBlue (consumo instantáneo realista; el depósito baja con el tiempo comprimido de la ruta)
	_fuel_model(delta, kmh, running)
	var drain := fuel_rate * fuel_time_k * delta
	fuel = maxf(0.0, fuel - drain)
	adblue = maxf(0.0, adblue - drain * ADBLUE_RATIO)
	var inst := (fuel_lph / kmh * 100.0) if kmh > 3.0 else 0.0
	consumption_l100 = minf(lerpf(consumption_l100, inst, clampf(delta * 2.0, 0.0, 1.0)), 199.0)

	odo_km += kmh * delta / 3600.0
	_trip(delta, kmh, running, drain, brake_in)

	# Tacógrafo: lo lleva RouteRules (comprimido, con áreas de descanso y multas)

	# Aceite y caja de cambios: siguen al motor con retraso
	var oil_target := (coolant + 4.0 + truck.engine_load * 12.0) if running else coolant   # 90-115 °C
	oil_c = move_toward(oil_c, oil_target, delta * (0.25 + absf(oil_target - oil_c) * 0.01))
	var gb_target := AMBIENTE() + (35.0 + truck.engine_load * 30.0 + truck.clutch_slip * 40.0) * clampf(kmh / 20.0 + 0.3, 0.0, 1.0) if running else AMBIENTE()
	gearbox_c = move_toward(gearbox_c, gb_target, delta * 0.18)

	# Averías por maltrato
	if coolant > 112.0:
		dmg_engine = minf(100.0, dmg_engine + delta * damage_mult * 1.5)
	if running and oil_bar < 0.8:
		dmg_engine = minf(100.0, dmg_engine + delta * damage_mult * 2.0)
	dmg_clutch = minf(100.0, dmg_clutch + truck.clutch_slip * delta * damage_mult * 0.6)
	if truck.brake_temp > 450.0:
		dmg_brakes = minf(100.0, dmg_brakes + delta * damage_mult * 2.0)
	if truck.diff_lock and kmh > 35.0:
		dmg_diff = minf(100.0, dmg_diff + delta * damage_mult * 2.5)

	# Potencia disponible
	var pf := 1.0 - dmg_engine * 0.006
	if dmg_clutch > 80.0:
		pf *= 0.55                     # el embrague quemado patina
	if adblue <= 0.0:
		pf *= 0.6                      # modo degradado sin AdBlue
	if dmg_diff > 90.0:
		pf *= 0.7
	truck.power_factor = clampf(pf, 0.2, 1.0)
	truck.brake_wear = 1.0 - dmg_brakes * 0.005

	# Limitador (fijo o automático) y crucero
	if limiter_auto and limiter_on:
		_follow_road()
	truck.speed_cap = limiter_kmh * PX_PER_KMH if limiter_on else 0.0
	var throttle := throttle_in
	if cruise_on:
		if brake_in or throttle_in < 0.0 or not running:
			cruise_on = false
			message.emit("Crucero desactivado")
		elif throttle_in == 0.0:
			throttle = clampf((cruise_kmh - kmh) * 0.15, 0.0, 1.0)

	# Bocinas: la de aire gasta aire
	if air_horn:
		truck.air[1] = maxf(0.0, truck.air[1] - 0.4 * delta)

	# Intermitentes
	if indicator != 0 or hazards:
		_blink_t += delta
		var on := fmod(_blink_t, 0.8) < 0.4
		if on != blink_on:
			blink_on = on
			blink_tick.emit()
	else:
		_blink_t = 0.0
		blink_on = false
	# El intermitente se cancela solo después de un rato
	return throttle

## Consumo con la física de un camión real (no la del juego, que va comprimida): potencia para vencer
## rodadura, pendiente, aire e inercia con la masa real del conjunto, más un poco de lo que pide el
## pedal; con eso, 200 g/kWh. Al ralentí ≈ 2,2 L/h y en retención sin acelerar, 0 (corte de inyección).
func _fuel_model(delta: float, kmh: float, running: bool) -> void:
	var sv := truck.speed() / PX_PER_KMH / 3.6             # m/s "de velocímetro", con signo
	var dt := maxf(delta, 0.001)
	_acc_f = lerpf(_acc_f, (sv - _v_prev) / dt, clampf(delta * 1.5, 0.0, 1.0))
	_v_prev = sv
	# Pendiente de la carretera (no el cabeceo del chasis, que con los baches y la suspensión baila)
	var g := -sin(truck.chassis.rotation)
	if grade_at.is_valid():
		g = grade_at.call(truck.chassis.global_position.x)
	var up := g * (1.0 if sv >= 0.0 else -1.0)
	_grade_f = lerpf(_grade_f, clampf(up, -0.3, 0.3), clampf(delta * 2.0, 0.0, 1.0))
	if not running:
		fuel_lph = 0.0
		fuel_rate = 0.0
		fuel_cut = false
		power_kw = 0.0
		return
	var v := absf(sv)
	var m := truck.train_mass * Truck.TONS_PER_MASS * 1000.0
	var acc := _acc_f * (1.0 if sv >= 0.0 else -1.0)
	var force := m * 9.81 * (0.0065 * truck.roll_res / maxf(0.001, Truck.ROLL_RES) + _grade_f) + 0.5 * 1.2 * 6.0 * v * v + m * acc * ACC_SHARE
	var p_max := hp * 0.7355 * truck.power_factor
	var p_phys := maxf(0.0, force * v / 0.92) / 1000.0
	var p_pedal := truck.engine_load * torque_nm * truck.rpm * TAU / 60.0 / 1000.0
	var engaged := truck.gear != 1 and truck.clutch >= 1.0
	var p_kw := clampf(lerpf(p_phys, p_pedal, 0.08), 0.0, p_max) if engaged else p_pedal * 0.15
	fuel_cut = engaged and truck.throttle_pedal < 0.03 and truck.rpm > 900.0 and kmh > 8.0
	power_kw = 0.0 if fuel_cut else lerpf(power_kw, p_kw, clampf(delta * 4.0, 0.0, 1.0))
	fuel_lph = 0.0 if fuel_cut else (IDLE_LPH * maxf(truck.rpm, 500.0) / 600.0 + p_kw * L_PER_KWH) * fuel_mult
	fuel_rate = fuel_lph / 3600.0

func _trip(delta: float, kmh: float, running: bool, drain: float, brake_in: bool) -> void:
	trip_km += kmh * delta / 3600.0
	trip_tank_l += drain
	trip_adblue_l += drain * ADBLUE_RATIO
	trip_fuel_l += fuel_rate * delta
	trip_vmax = maxf(trip_vmax, kmh)
	if running:
		trip_s += delta
		if kmh > 1.0:
			trip_move_s += delta
		else:
			trip_idle_s += delta
		if fuel_cut:
			trip_cut_s += delta
		if kmh > 1.0 and truck.rpm >= 1000.0 and truck.rpm <= 1500.0:
			trip_green_s += delta
	if road_limit > 0 and kmh > road_limit + 3:
		trip_over_s += delta
	var hard := brake_in and truck.brake_pedal > 0.85 and kmh > 40.0
	if hard and not _hard_brake:
		trip_hard_brakes += 1
	_hard_brake = hard

func AMBIENTE() -> float:
	return env.ambient_c() if env else 20.0
