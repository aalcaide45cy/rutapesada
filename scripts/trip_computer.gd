class_name TripComputer
extends Node
## Ordenador de a bordo: sus páginas se ven en la pantalla central del cuadro (Dashboard._display).
## Tab pasa de página: RESUMEN (marcha grande y 4 datos) → VIAJE → CONSUMO → CONDUCCIÓN → MOTOR →
## CHASIS → RUTA → otra vez RESUMEN. La página se recuerda en los ajustes.

const PAGES := ["RESUMEN", "VIAJE", "CONSUMO", "CONDUCCIÓN", "MOTOR", "CHASIS", "RUTA"]
const OK := Color(0.93, 0.94, 0.95)
const WARN := Color(1.0, 0.68, 0.12)
const BAD := Color(1.0, 0.27, 0.2)
const BLUE := Color(0.35, 0.68, 1.0)

var main: Node
var page := 0

func _ready() -> void:
	page = clampi(Settings.computer_page, 0, PAGES.size() - 1)

func next_page() -> void:
	page = (page + 1) % PAGES.size()
	Settings.computer_page = page
	Settings.save()

## Filas de la página actual: [rótulo, valor, color]. Textos cortos: la pantalla es estrecha.
func rows() -> Array:
	if main == null or main.sys == null or main.rules == null:
		return []
	match page:
		1: return _trip()
		2: return _fuel()
		3: return _driving()
		4: return _engine()
		5: return _chassis()
		6: return _route()
	return []

static func _hms(sec: float) -> String:
	var s := int(sec)
	return "%d:%02d:%02d" % [s / 3600, (s / 60) % 60, s % 60] if s >= 3600 else "%d:%02d" % [s / 60, s % 60]

static func _c(ok: bool, warn := false) -> Color:
	return OK if ok else (WARN if warn else BAD)

func _km(px: float) -> String:
	return main._metres_text(px)

func _trip() -> Array:
	var sys: TruckSystems = main.sys
	var x: float = main.truck.chassis.global_position.x
	var kmh: float = absf(main.truck.speed()) / TruckSystems.PX_PER_KMH
	var avg := sys.trip_km / (sys.trip_move_s / 3600.0) if sys.trip_move_s > 5.0 else 0.0
	var dest_x: float = main.PAD_ZONE.x if main.loaded_once else (main.LOAD_ZONE.x + main.LOAD_ZONE.y) * 0.5
	var left_km := maxf(0.0, dest_x - x) / MapDB.KM_PX
	var eta := "--"
	if left_km > 0.01:
		eta = _hms(left_km / maxf(maxf(avg, kmh), 20.0) * 3600.0)
	var out := [
		["Distancia", "%.2f km" % sys.trip_km, OK],
		["Tiempo", _hms(sys.trip_s), OK],
		["Vel. media", "%d km/h" % int(round(avg)), OK],
		["Vel. máxima", "%d km/h" % int(round(sys.trip_vmax)), OK],
		["A " + ("descarga" if main.loaded_once else "carga"), "%.2f km" % left_km, OK],
		["Llegada en", eta, OK],
	]
	if not main.job.is_empty() and float(main.job.get("time_limit", 0)) > 0.0:
		var rest: float = float(main.job.time_limit) - main.job_time
		out.append(["Plazo", _hms(maxf(0.0, rest)), _c(rest > 60.0, rest > 0.0)])
	else:
		out.append(["Cuentakm.", "%d km" % int(sys.odo_km), OK])
	return out

func _fuel() -> Array:
	var sys: TruckSystems = main.sys
	var kmh: float = absf(main.truck.speed()) / TruckSystems.PX_PER_KMH
	var inst := "--"
	if main.truck.engine_running:
		inst = "0,0 L/100" if sys.fuel_cut else (("%.1f L/100" % sys.consumption_l100) if kmh > 3.0 else "parado")
	var fpct := RouteRules._pct(sys.fuel, sys.fuel_max)
	var apct := RouteRules._pct(sys.adblue, TruckSystems.ADBLUE_MAX)
	var rng := sys.range_km()
	return [
		["Instantáneo", inst, OK],
		["Medio", ("%.1f L/100" % sys.trip_l100()) if sys.trip_km > 0.05 else "--", OK],
		["Caudal", "%.1f L/h" % sys.fuel_lph, OK],
		["Gasóleo", "%d L · %d %%" % [int(round(sys.fuel)), fpct], _c(fpct > 25, fpct > 12)],
		["Autonomía", "%.1f km" % rng, _c(rng > 2.0, rng > 1.0)],
		["AdBlue", "%d L · %d %%" % [int(round(sys.adblue)), apct], _c(apct > 15, apct > 5)],
		["Gastado", "%.0f L" % sys.trip_tank_l, OK],
	]

func _driving() -> Array:
	var sys: TruckSystems = main.sys
	var rules: RouteRules = main.rules
	var eco := sys.trip_green_s / sys.trip_move_s * 100.0 if sys.trip_move_s > 5.0 else 0.0
	var cut := sys.trip_cut_s / sys.trip_move_s * 100.0 if sys.trip_move_s > 5.0 else 0.0
	var left := rules.tacho_left_min()
	return [
		["Zona verde", "%d %%" % int(eco), _c(eco > 55.0, eco > 30.0)],
		["Inercia", "%d %%" % int(cut), OK],
		["Ralentí", _hms(sys.trip_idle_s), _c(sys.trip_idle_s < 300.0, true)],
		["Frenazos", str(sys.trip_hard_brakes), _c(sys.trip_hard_brakes < 3, sys.trip_hard_brakes < 8)],
		["Sobre límite", _hms(sys.trip_over_s), _c(sys.trip_over_s < 10.0, true)],
		["Multas", UiKit.money_text(rules.fines_total) if rules.fines_total > 0 else "ninguna", _c(rules.fines_total == 0, true)],
		["Tacógrafo", "quedan %s" % RouteRules._hm(maxf(0.0, left)), _c(left > 45.0, left > 0.0)],
	]

func _engine() -> Array:
	var sys: TruckSystems = main.sys
	var tr: Truck = main.truck
	var on: bool = tr.engine_running
	var pmax := maxf(1.0, sys.hp * 0.7355)
	return [
		["Potencia", ("%d CV" % int(sys.power_kw / 0.7355)) if on else "--", OK],
		["Carga", ("%d %%" % int(sys.power_kw / pmax * 100.0)) if on else "--", OK],
		["Refrigerante", "%d °C" % int(sys.coolant), _c(sys.coolant < 103.0, sys.coolant < 110.0)],
		["Aceite", ("%.1f bar · %d°" % [sys.oil_bar, int(sys.oil_c)]) if (on or sys.contact) else "--", _c(not on or sys.oil_bar > 1.0)],
		["Turbo", ("%.1f bar" % (tr.boost * Dashboard.TURBO_FULL_BAR)) if on else "--", OK],
		["Caja", "%d °C" % int(sys.gearbox_c), _c(sys.gearbox_c < 115.0, true)],
		["Batería", "%.1f V · %d %%" % [sys.volts, int(sys.battery_soc * 100.0)], _c(sys.battery_soc > 0.3, sys.battery_soc > 0.15)],
	]

func _chassis() -> Array:
	var sys: TruckSystems = main.sys
	var tr: Truck = main.truck
	var ax: Array = tr.axle_loads()
	return [
		["Frenos", "%d °C" % int(tr.brake_temp), _c(tr.brake_temp < 300.0, tr.brake_temp < 450.0)],
		["Aire", "%.1f · %.1f bar" % [tr.air[0], tr.air[1]], _c(tr.air_min() > Truck.AIR_WARN)],
		["Peso total", "%.1f t" % (tr.train_mass * Truck.TONS_PER_MASS), OK],
		["Ejes", "%.1f · %.1f t" % [ax[1], ax[0]], _c(float(ax[0]) <= 13.0)],
		["Suspensión", "%d %%" % int(tr.suspension_pct() * 100.0), OK],
		["Tracción", ("4x4" if tr.awd else "4x2") + (" · bloq." if tr.diff_lock else ""), OK],
		["Averías", _worst(sys), _c(sys.damage_total() < 5.0, sys.damage_total() < 40.0)],
	]

func _route() -> Array:
	var sys: TruckSystems = main.sys
	var rules: RouteRules = main.rules
	var x: float = main.truck.chassis.global_position.x
	var nxt := "--"
	if not main.flat_test:
		for z in MapDB.limits(main.map):
			if float(z[0]) > x and int(z[2]) != rules.limit:
				nxt = "%d a %s" % [int(z[2]), _km(float(z[0]) - x)]
				break
	var radar := "--"
	for r in rules.radars:
		if not r.hidden and float(r.x) > x:
			radar = "%d a %s" % [int(r.kmh), _km(float(r.x) - x)]
			break
	var lim := "no"
	if sys.limiter_on:
		lim = "%d%s" % [int(sys.limiter_kmh), " AUTO" if sys.limiter_auto else " km/h"]
	var nf := rules.next_fuel(x)
	var rest_txt := "--"
	for st in rules.stops:
		if float(st.x) > x + 50.0 and st.kind == "rest" and not st.get("base", false):
			rest_txt = _km(float(st.x) - x)
			break
	return [
		["Límite vía", "%d km/h" % rules.limit, OK],
		["Próx. límite", nxt, OK],
		["Radar", radar, OK],
		["Limitador", lim, BLUE if sys.limiter_auto else OK],
		["Crucero", ("%d km/h" % int(sys.cruise_kmh)) if sys.cruise_on else "no", OK],
		["Gasolinera", _km(float(nf.x) - x) if not nf.is_empty() else "--", OK],
		["Área descanso", rest_txt, OK],
	]

static func _worst(sys: TruckSystems) -> String:
	var parts := [["motor", sys.dmg_engine], ["embrague", sys.dmg_clutch], ["frenos", sys.dmg_brakes], ["difer.", sys.dmg_diff], ["bajos", sys.dmg_chassis]]
	var best: Array = parts[0]
	for p in parts:
		if float(p[1]) > float(best[1]):
			best = p
	if float(best[1]) < 1.0:
		return "ninguna"
	return "%s %d %%" % [best[0], int(best[1])]
