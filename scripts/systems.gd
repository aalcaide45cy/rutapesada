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
const FUEL_GAME_MULT := 2.5
const ADBLUE_MAX := 40.0
const LIMITER_KMH := 90.0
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
var fuel_rate := 0.0                  # L/s
var fuel_max := FUEL_MAX               # depósito del camión (lo pone main.gd según la ficha)
var fuel_mult := 1.0                   # consumo relativo del camión y la dificultad
var damage_mult := 1.0                 # resistencia del camión, mejoras de chasis y dificultad
var limiter_kmh := LIMITER_KMH
var consumption_l100 := 0.0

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

func cruise_adjust(step: float) -> void:
	if cruise_on:
		cruise_kmh = clampf(cruise_kmh + step, 30.0, 110.0)
		message.emit("Crucero a %d km/h" % int(cruise_kmh))

func toggle_limiter() -> void:
	limiter_on = not limiter_on
	message.emit("Limitador de 90 km/h " + ("activado" if limiter_on else "desactivado"))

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
		target_c = 84.0 + truck.engine_load * truck.rpm / 2400.0 * 30.0 + (6.0 if truck.retarder >= 2 and absf(v) > 30.0 else 0.0)
		target_c -= clampf(kmh / 90.0, 0.0, 1.0) * 6.0 * (1.0 - truck.engine_load)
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

	# Combustible y AdBlue
	fuel_rate = (0.0012 + 0.011 * truck.engine_load * truck.rpm / 1800.0 + 0.0015 * truck.rpm / 1800.0) if running else 0.0
	# El consumo mostrado es realista; el depósito baja algo más rápido (x FUEL_GAME_MULT) para que haya que repostar
	fuel = maxf(0.0, fuel - fuel_rate * FUEL_GAME_MULT * fuel_mult * delta)
	adblue = maxf(0.0, adblue - fuel_rate * FUEL_GAME_MULT * fuel_mult * 0.05 * delta)
	consumption_l100 = lerpf(consumption_l100, (fuel_rate / maxf(kmh / 3600.0, 0.001) * 100.0) if kmh > 3.0 else 0.0, clampf(delta * 2.0, 0.0, 1.0))
	consumption_l100 = minf(consumption_l100, 199.0)

	odo_km += kmh * delta / 3600.0

	# Tacógrafo: lo lleva RouteRules (comprimido, con áreas de descanso y multas)

	# Aceite y caja de cambios: siguen al motor con retraso
	var oil_target := (coolant + 8.0 + truck.engine_load * 18.0) if running else coolant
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

	# Limitador y crucero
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

func AMBIENTE() -> float:
	return env.ambient_c() if env else 20.0
