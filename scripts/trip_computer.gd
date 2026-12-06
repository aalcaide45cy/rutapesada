class_name TripComputer
extends PanelContainer
## Ordenador de a bordo (tecla Tab): como la pantalla central de un camión, por páginas.
##  1 VIAJE      distancia, tiempos, velocidades, consumo medio, autonomía y llegada
##  2 CONSUMO    instantáneo, medio, depósito, AdBlue, gasto y conducción eficiente
##  3 VEHÍCULO   motor, aceite, turbo, caja, frenos, aire, batería, pesos y averías
##  4 RUTA       límite, limitador, crucero, radares, tacógrafo, paradas, multas, firme y clima
## Cada pulsación pasa a la página siguiente; tras la última se cierra. La página se recuerda.

const PAGES := ["VIAJE", "CONSUMO", "VEHÍCULO", "RUTA Y NORMAS"]
const W := 300.0

var main: Node
var page := 0                          # 0 = cerrado, 1..4
var _label: RichTextLabel
var _t := 0.0

func _ready() -> void:
	add_theme_stylebox_override("panel", HudTheme.panel(12, 14.0, HudTheme.INFO))
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(W, 0)
	_label = RichTextLabel.new()
	_label.bbcode_enabled = true
	_label.fit_content = true
	_label.scroll_active = false
	_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_override("normal_font", HudTheme.FONT)
	_label.add_theme_font_override("bold_font", HudTheme.FONT_BOLD)
	_label.add_theme_font_size_override("normal_font_size", 12)
	_label.add_theme_font_size_override("bold_font_size", 12)
	_label.add_theme_constant_override("table_h_separation", 14)
	add_child(_label)
	page = clampi(Settings.computer_page, 0, PAGES.size())
	visible = page > 0

func next_page() -> void:
	page = (page + 1) % (PAGES.size() + 1)
	visible = page > 0
	Settings.computer_page = page
	Settings.save()
	_t = 1.0
	if main and page == 0:
		main.show_msg("Ordenador de a bordo cerrado (%s para abrirlo)" % Settings.keys_text("trip_computer"))

func _process(delta: float) -> void:
	if page == 0 or main == null or main.sys == null:
		return
	_t += delta
	if _t < 0.2:                       # 5 veces por segundo, como una pantalla de verdad
		return
	_t = 0.0
	_label.text = _render()
	reset_size()
	# Debajo de la tarjeta del encargo; si está el panel del surtidor, debajo de él
	var y := 192.0
	var pp: Control = main.rules.pump_panel if main.rules else null
	if pp and pp.visible:
		y = pp.position.y + pp.size.y + 8.0
	position = Vector2(14.0, y)

# ---------------------------------------------------------------- páginas
func _render() -> String:
	var rows: Array = []
	match page:
		1: rows = _trip()
		2: rows = _fuel()
		3: rows = _vehicle()
		4: rows = _route()
	var head := "[color=#59adff][b]ORDENADOR DE A BORDO[/b][/color]   [color=#9da4ad]%d/%d · %s[/color]" % [page, PAGES.size(), PAGES[page - 1]]
	# Dos columnas de datos (cuatro celdas por fila) para que el panel sea bajo y no tape la guía
	var t := head + "\n[table=4]"
	var cells: Array = []
	for r in rows:
		if r.size() == 1:                  # subtítulo: fila propia
			if cells.size() % 4 != 0:
				cells.append_array(["", ""])
			cells.append_array(["[color=#ff9420][b]%s[/b][/color]" % r[0], "", "", ""])
		else:
			var col: String = r[2] if r.size() > 2 else "#eef0f2"
			cells.append_array(["[color=#9da4ad]%s[/color]" % r[0], "[color=%s][b]%s[/b][/color]" % [col, r[1]]])
	if cells.size() % 4 != 0:
		cells.append_array(["", ""])
	for i in cells.size():
		var pad := "    " if i % 4 == 1 else ""   # separación entre las dos columnas
		t += "[cell]%s%s[/cell]" % [cells[i], pad]
	t += "[/table]\n[color=#626870]%s: página siguiente / cerrar[/color]" % Settings.keys_text("trip_computer")
	return t

static func _hms(sec: float) -> String:
	var s := int(sec)
	return "%d:%02d:%02d" % [s / 3600, (s / 60) % 60, s % 60] if s >= 3600 else "%d:%02d" % [s / 60, s % 60]

static func _c(ok: bool, warn := false) -> String:
	return "#eef0f2" if ok else ("#ffad1f" if warn else "#ff4533")

func _trip() -> Array:
	var sys: TruckSystems = main.sys
	var x: float = main.truck.chassis.global_position.x
	var kmh: float = absf(main.truck.speed()) / TruckSystems.PX_PER_KMH
	var avg := sys.trip_km / (sys.trip_move_s / 3600.0) if sys.trip_move_s > 5.0 else 0.0
	var dest_x: float = main.PAD_ZONE.x if main.loaded_once else (main.LOAD_ZONE.x + main.LOAD_ZONE.y) * 0.5
	var left_km := maxf(0.0, dest_x - x) / MapDB.KM_PX
	var eta := "--"
	if left_km > 0.01:
		var v := maxf(maxf(avg, kmh), 20.0)
		eta = _hms(left_km / v * 3600.0)
	var rng := sys.range_km()
	var rows: Array = [
		["Distancia del viaje", "%.2f km" % sys.trip_km],
		["Tiempo de marcha", _hms(sys.trip_s)],
		["Velocidad media", "%d km/h" % int(round(avg))],
		["Velocidad máxima", "%d km/h" % int(round(sys.trip_vmax))],
		["Consumo medio", ("%.1f L/100 km" % sys.trip_l100()) if sys.trip_km > 0.05 else "--"],
		["Autonomía", "%.1f km" % rng, _c(rng > left_km + 0.5, rng > 1.5)],
		["%s" % ("Hasta DESCARGA" if main.loaded_once else "Hasta CARGA"), "%.2f km" % left_km],
		["Llegada estimada", eta],
		["Cuentakilómetros", "%s km" % _thousands(int(sys.odo_km))],
	]
	if not main.job.is_empty() and float(main.job.get("time_limit", 0)) > 0.0:
		var rest: float = float(main.job.time_limit) - main.job_time
		rows.append(["Plazo del encargo", _hms(maxf(0.0, rest)), _c(rest > 60.0, rest > 0.0)])
	return rows

func _fuel() -> Array:
	var sys: TruckSystems = main.sys
	var kmh: float = absf(main.truck.speed()) / TruckSystems.PX_PER_KMH
	var inst := "--"
	if main.truck.engine_running:
		inst = "0,0 L/100 (retención)" if sys.fuel_cut else (("%.1f L/100 km" % sys.consumption_l100) if kmh > 3.0 else "parado")
	var eco := sys.trip_green_s / sys.trip_move_s * 100.0 if sys.trip_move_s > 5.0 else 0.0
	var cut := sys.trip_cut_s / sys.trip_move_s * 100.0 if sys.trip_move_s > 5.0 else 0.0
	var fpct := RouteRules._pct(sys.fuel, sys.fuel_max)
	var apct := RouteRules._pct(sys.adblue, TruckSystems.ADBLUE_MAX)
	var a_rng := sys.adblue / maxf(0.001, sys.tank_l_per_km() * TruckSystems.ADBLUE_RATIO)
	return [
		["Consumo instantáneo", inst],
		["Caudal", "%.1f L/h" % sys.fuel_lph],
		["Consumo medio", ("%.1f L/100 km" % sys.trip_l100()) if sys.trip_km > 0.05 else "--"],
		["Depósito", "%d / %d L  (%d %%)" % [int(round(sys.fuel)), int(round(sys.fuel_max)), fpct], _c(fpct > 25, fpct > 12)],
		["AdBlue", "%d / %d L  (%d %%)" % [int(round(sys.adblue)), int(TruckSystems.ADBLUE_MAX), apct], _c(apct > 15, apct > 5)],
		["Autonomía gasóleo · AdBlue", "%.1f · %.0f km" % [sys.range_km(), a_rng]],
		["Gastado en el viaje", "%.0f L gasóleo · %.1f L AdBlue" % [sys.trip_tank_l, sys.trip_adblue_l]],
		["Repostado en ruta", "%.0f L · %s" % [main.rules.fuel_litres, UiKit.money_text(int(round(main.rules.fuel_cost)))]],
		["CONDUCCIÓN EFICIENTE"],
		["Zona verde (1000-1500 rpm)", "%d %%" % int(eco), _c(eco > 55.0, eco > 30.0)],
		["Inercia sin inyectar", "%d %%" % int(cut)],
		["Ralentí parado", _hms(sys.trip_idle_s), _c(sys.trip_idle_s < 300.0, true)],
		["Frenazos fuertes", str(sys.trip_hard_brakes), _c(sys.trip_hard_brakes < 3, sys.trip_hard_brakes < 8)],
	]

func _vehicle() -> Array:
	var sys: TruckSystems = main.sys
	var tr: Truck = main.truck
	var on: bool = sys.contact or tr.engine_running
	var ax: Array = tr.axle_loads()
	var gross: float = tr.train_mass * Truck.TONS_PER_MASS
	var rows: Array = [
		["Motor", ("%d rpm · carga %d %%" % [int(tr.rpm), int(sys.power_kw / maxf(1.0, sys.hp * 0.7355) * 100.0)]) if tr.engine_running else ("contacto" if sys.contact else "apagado")],
		["Potencia entregada", ("%d kW (%d CV) de %d CV" % [int(sys.power_kw), int(sys.power_kw / 0.7355), int(sys.hp)]) if tr.engine_running else "--"],
		["Refrigerante", "%d °C" % int(sys.coolant), _c(sys.coolant < 103.0, sys.coolant < 110.0)],
		["Aceite", "%.1f bar · %d °C" % [sys.oil_bar, int(sys.oil_c)] if on else "--", _c(not tr.engine_running or sys.oil_bar > 1.0, false)],
		["Turbo", "%.1f bar" % (tr.boost * Dashboard.TURBO_FULL_BAR) if tr.engine_running else "--"],
		["Caja de cambios", "%s · %d °C%s" % [tr.gear_name(), int(sys.gearbox_c), " · reductora" if tr.low_range else ""], _c(sys.gearbox_c < 115.0, true)],
		["Frenos", "%d °C · eficacia %d %%" % [int(tr.brake_temp), int(tr.brake_eff * 100.0)], _c(tr.brake_temp < 300.0, tr.brake_temp < 450.0)],
		["Aire (circuitos 1 · 2)", "%.1f · %.1f bar" % [tr.air[0], tr.air[1]], _c(tr.air_min() > Truck.AIR_WARN, false)],
		["Retarder", ["desconectado", "freno motor", "posición 2", "posición 3"][tr.retarder]],
		["Batería", "%.1f V · %d %%" % [sys.volts, int(sys.battery_soc * 100.0)], _c(sys.battery_soc > 0.3, sys.battery_soc > 0.15)],
		["Peso del conjunto", "%.1f t" % gross],
		["Ejes tractora (del · tras)", "%.1f · %.1f t" % [ax[1], ax[0]], _c(float(ax[0]) <= 13.0, false)],
		["Suspensión", "%d %%" % int(tr.suspension_pct() * 100.0)],
		["Tracción", "%s%s" % ["4x4" if tr.awd else "4x2", " · diferencial bloqueado" if tr.diff_lock else ""]],
		["Averías", _worst(sys), _c(sys.damage_total() < 5.0, sys.damage_total() < 40.0)],
	]
	return rows

func _route() -> Array:
	var sys: TruckSystems = main.sys
	var rules: RouteRules = main.rules
	var x: float = main.truck.chassis.global_position.x
	var lim_txt := "desactivado"
	if sys.limiter_on:
		lim_txt = "%d km/h%s" % [int(sys.limiter_kmh), " · AUTOMÁTICO" if sys.limiter_auto else " · fijo"]
	var nxt := "--"
	if not main.flat_test:
		for z in MapDB.limits(main.map):
			if float(z[0]) > x and int(z[2]) != rules.limit:
				nxt = "%d km/h a %s" % [int(z[2]), main._metres_text(float(z[0]) - x)]
				break
	var radar := "ninguno a la vista"
	for r in rules.radars:
		if not r.hidden and float(r.x) > x:
			radar = "%d km/h a %s" % [int(r.kmh), main._metres_text(float(r.x) - x)]
			break
	var nf := rules.next_fuel(x)
	var nr := rules.next_rest(x)
	var left := rules.tacho_left_min()
	return [
		["Límite de la vía", "%d km/h" % rules.limit],
		["Próximo límite", nxt],
		["Radar señalizado", radar],
		["Limitador", lim_txt, "#59adff" if sys.limiter_auto else "#eef0f2"],
		["Crucero", ("%d km/h" % int(sys.cruise_kmh)) if sys.cruise_on else "apagado"],
		["Tacógrafo: conducción", "%s / 4:30" % RouteRules._hm(sys.drive_min), _c(left > 45.0, left > 0.0)],
		["Tacógrafo: te quedan", RouteRules._hm(maxf(0.0, left))],
		["Próxima gasolinera", main._metres_text(float(nf.x) - x) if not nf.is_empty() else "no hay más"],
		["Próxima parada", ("%s a %s" % ["Gasolinera" if nr.kind == "fuel" else "Área de descanso", main._metres_text(float(nr.x) - x)]) if not nr.is_empty() else "no hay más"],
		["Multas del viaje", ("%d · %s" % [rules.fines.size(), UiKit.money_text(rules.fines_total)]) if rules.fines_total > 0 else "ninguna", _c(rules.fines_total == 0, true)],
		["Tiempo sobre el límite", _hms(sys.trip_over_s), _c(sys.trip_over_s < 10.0, true)],
		["Firme · neumáticos", "%s · %s" % [Tyres.SURFACES[main.surface].name, Tyres.TYPES[main.tyre].name.get_slice(" ", 0)]],
		["Hora · exterior", "%s · %d °C%s" % [main.env.time_text(), int(main.env.ambient_c()), " · lluvia" if main.env.rain > 0.2 else ""]],
	]

static func _worst(sys: TruckSystems) -> String:
	var parts := [["motor", sys.dmg_engine], ["embrague", sys.dmg_clutch], ["frenos", sys.dmg_brakes], ["diferencial", sys.dmg_diff], ["bajos", sys.dmg_chassis]]
	var best: Array = parts[0]
	for p in parts:
		if float(p[1]) > float(best[1]):
			best = p
	if float(best[1]) < 1.0:
		return "ninguna"
	return "%s %d %%" % [best[0], int(best[1])] + ("  (+ otras)" if sys.damage_total() > float(best[1]) + 1.0 else "")

static func _thousands(n: int) -> String:
	var s := str(n)
	var out := ""
	while s.length() > 3:
		out = "." + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return s + out
