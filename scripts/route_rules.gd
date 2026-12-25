class_name RouteRules
extends Node
## Normas de la ruta: límites de velocidad con radares (multas), áreas de servicio (repostar
## poco a poco manteniendo la tecla, reparar y descansar) y el tacógrafo comprimido, que se
## guarda en la partida y sigue contando en el encargo siguiente.

## Tacógrafo comprimido: 4 h 30 de conducción son entre 7 y 17 min reales según la zona ("tacho_s" del
## mapa: así cada ruta pide 1 o 2 paradas); la pausa de 45 min ≈ 12 s parado con el freno de mano en un
## área de descanso o una gasolinera (o en cualquier sitio con el motor apagado).
const TACHO_REST_RATE := 45.0 / 12.0
const TACHO_WARN_MIN := 225.0           # a partir de 3 h 45 se avisa de que hay que parar
const TACHO_FINE_EVERY := 30.0          # otra multa por cada 30 min más sin parar
## Fuera de la ruta (en la base, en los menús o con el juego cerrado) este tiempo cuenta como pausa completa.
const HUB_REST_SECS := 40.0
const PUMP_TIME := 9.0                  # segundos para llenar un depósito vacío
const FUEL_HALF := 200.0                # zona del surtidor (a cada lado del surtidor)
const REST_HALF := 360.0                # zona de aparcamiento del área de descanso
const RADAR_TOL := 3                    # margen del radar (km/h)
## El depósito baja con el mismo tiempo comprimido que el tacógrafo, a la mitad: con el depósito
## lleno se hace más o menos una ruta cargado y hay que repostar en ruta 1 o 2 veces.
const FUEL_TIME_SHARE := 0.5
# Asistencia en carretera: llega al rato, echa gasóleo hasta 1/4 y hace un apaño (repara el 25 % de lo roto)
const ASSIST_WAIT := 15.0               # segundos reales hasta que llega la furgoneta
const ASSIST_FEE := 180.0               # salida (× pago de la zona)
const ASSIST_FUEL_K := 1.3              # el gasóleo de la asistencia es más caro que en la gasolinera
const ASSIST_FIX := 0.25                # parte de cada avería que arregla el apaño
const ASSIST_REPAIR_K := 2.0            # el apaño cuesta el doble que en la gasolinera

static var free_tacho := {"drive": 0.0, "at": 0.0}   # sin partida (modo libre): se conserva al reiniciar

var main: Node
var map: Dictionary
var stops: Array = []                   # {x, kind: fuel|rest, price, base}
var radars: Array = []
var works: Array = []                   # obras con semáforo: {x, phase, sign}
const LIGHT_PERIOD := 18.0              # 9 s verde, 2 s ámbar, 7 s rojo
const WORKS_LEN := 620.0
var pay_k := 1.0
var drive_rate := 270.0 / 600.0         # minutos de tacógrafo por segundo conduciendo (según la zona)
var limit := 80                         # límite del tramo actual
var over_time := 0.0                    # segundos seguidos por encima del límite
var fines: Array = []                   # [{amount, reason}]
var fines_total := 0
var fuel_litres := 0.0                  # repostado en este viaje
var fuel_cost := 0.0
var adblue_litres := 0.0
var pump_litres := 0.0                  # surtidor: lo que marca esta vez
var pump_adblue := 0.0
var pump_cost := 0.0
var pumping := false
var resting := false
var _owed := 0.0                        # céntimos acumulados aún sin cobrar
var _prev_x := -1.0e9
var _tacho_fines := 0
var _warned := 0
var _pump_idle := 0.0
var assist_t := -1.0                    # cuenta atrás hasta que llega la asistencia (-1 = no se ha llamado)
var assist_calls := 0
var assist_cost := 0
var _flash: ColorRect
var pump_panel: PanelContainer
var pump_label: RichTextLabel

func setup(m: Node, hud_root: Control) -> void:
	main = m
	map = main.map
	pay_k = float(map.get("pay", 1.0))
	drive_rate = TruckSystems.DRIVE_LIMIT_MIN / float(map.get("tacho_s", 600.0))
	# Rutas cortas y medias: el tacógrafo corre en proporción a la distancia (si no, en las zonas lentas
	# se agotaría antes de llegar a la primera área de servicio, o en rutas que no tienen ninguna)
	var full_len := float(MapDB.get_map(map.get("id", "")).get("length", map.get("length", 1.0)))
	drive_rate *= clampf(float(map.get("length", full_len)) / maxf(1.0, full_len), 0.25, 1.0)
	stops = [{"x": (main.FUEL_ZONE.x + main.FUEL_ZONE.y) * 0.5, "kind": "fuel", "price": MapDB.FUEL_PRICE, "base": true}]
	if not main.flat_test:
		stops += MapDB.stops(map)
		radars = MapDB.radars(map)
		works = MapDB.works(map).duplicate(true)
	if "--radar-test" in OS.get_cmdline_user_args():     # pruebas: un radar de 10 km/h al salir
		radars = [{"x": 2600.0, "kmh": 10, "hidden": false}]
	_load_tacho()
	# Destello del radar
	_flash = ColorRect.new()
	_flash.color = Color(1, 1, 1, 0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud_root.add_child(_flash)
	# Surtidor: litros y dinero en vivo
	pump_panel = PanelContainer.new()
	pump_panel.add_theme_stylebox_override("panel", HudTheme.panel(12, 14.0, HudTheme.GOOD))
	pump_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pump_panel.visible = false
	hud_root.add_child(pump_panel)
	pump_label = RichTextLabel.new()
	pump_label.bbcode_enabled = true
	pump_label.fit_content = true
	pump_label.scroll_active = false
	pump_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	pump_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pump_label.add_theme_font_override("normal_font", HudTheme.FONT_SEMI)
	pump_label.add_theme_font_override("bold_font", HudTheme.FONT_BOLD)
	pump_label.add_theme_font_override("mono_font", HudTheme.FONT_BOLD)
	pump_label.add_theme_font_size_override("normal_font_size", 15)
	pump_label.add_theme_font_size_override("bold_font_size", 15)
	pump_label.add_theme_font_size_override("mono_font_size", 20)
	pump_panel.add_child(pump_label)

# ---------------------------------------------------------------- mundo
## Señales de límite, radares, gasolineras y áreas de descanso a lo largo de la ruta.
func build_world(parent: Node2D) -> void:
	if main.flat_test:
		return
	var h: Callable = main.height_at
	var end_x: float = main.PAD_ZONE.x
	var prev := -1
	for z in MapDB.limits(map):
		var v: int = z[2]
		if v != prev and z[0] < end_x:
			var sx: float = maxf(float(z[0]), 200.0) + 60.0
			RoadSign.make(parent, "limit", Vector2(sx, h.call(sx) + 6), v)
		prev = v
	for r in radars:
		var rx: float = r.x
		RoadSign.make(parent, "radar", Vector2(rx, h.call(rx) + 6))
		if not r.hidden:
			var wx := rx - 1200.0
			RoadSign.make(parent, "radar_warn", Vector2(wx, h.call(wx) + 6))
	for w in works:
		var wx: float = w.x
		RoadSign.make(parent, "works_warn", Vector2(wx - 1600.0, h.call(wx - 1600.0) + 6), 0, "OBRAS 80 m")
		w["sign"] = RoadSign.make(parent, "works_light", Vector2(wx, h.call(wx) + 4))
		var site := RoadSign.make(parent, "works_site", Vector2(wx + 90.0, h.call(wx + 90.0) - 13.0), int(WORKS_LEN / 150.0))
		site.rotation = atan2(h.call(wx + 90.0 + WORKS_LEN) - h.call(wx + 90.0), WORKS_LEN)
	for st in stops:
		var sx0: float = st.x
		var half := FUEL_HALF if st.kind == "fuel" else REST_HALF
		ZoneMark.make(parent, sx0 - half, sx0 + half, "CAMIÓN AQUÍ · SURTIDOR" if st.kind == "fuel" else "APARCA AQUÍ · DESCANSO", h,
			_stop_check.bind(sx0, half))
		if st.get("base", false):
			continue
		var x: float = st.x
		var ahead := x - 3000.0
		var name := "Gasolinera" if st.kind == "fuel" else "Área de descanso"
		RoadSign.make(parent, "services", Vector2(ahead, h.call(ahead) + 6), 0, "%s a %d m" % [name, int(3000.0 / 20.0)], "fuel" if st.kind == "fuel" else "rest")
		if st.kind == "fuel":
			WorldArt.fuel_station(parent, x, h.call(x))
			main._sign_label("GASOLINERA  [mantén %s]" % Settings.keys_text("refuel"), Vector2(x, h.call(x) - 305))
		else:
			RoadSign.make(parent, "services", Vector2(x - REST_HALF, h.call(x - REST_HALF) + 6), 0, "Aparca y descansa", "rest")
			RoadSign.make(parent, "rest_area", Vector2(x + 80.0, h.call(x + 80.0) + 4))
			main._sign_label("ÁREA DE DESCANSO", Vector2(x, h.call(x) - 260))

## Marca del suelo de una parada: 0 fuera, 1 dentro moviéndose, 2 parado dentro.
func _stop_check(cx: float, half: float) -> int:
	if not is_instance_valid(main.truck):
		return 0
	if absf(main.truck.chassis.global_position.x - cx) >= half:
		return 0
	return 2 if absf(main.truck.speed()) < 3.0 * TruckSystems.PX_PER_KMH else 1

# ---------------------------------------------------------------- consultas
func stop_at(x: float) -> Dictionary:
	for st in stops:
		var half := FUEL_HALF if st.kind == "fuel" else REST_HALF
		if absf(x - float(st.x)) < half:
			return st
	return {}

func fuel_stop_at(x: float) -> Dictionary:
	var st := stop_at(x)
	return st if st.get("kind", "") == "fuel" else {}

## Parado aquí, ¿cuenta como pausa? (áreas de descanso, gasolineras y el pórtico de carga)
func can_rest_at(x: float) -> bool:
	return not stop_at(x).is_empty() or main._in_zone(x, main.LOAD_ZONE)

## Siguiente parada donde se puede descansar, por delante de x (o {}).
func next_rest(x: float) -> Dictionary:
	for st in stops:
		if float(st.x) > x + 50.0 and not st.get("base", false):
			return st
	return {}

func next_fuel(x: float) -> Dictionary:
	for st in stops:
		if float(st.x) > x + 50.0 and st.kind == "fuel" and not st.get("base", false):
			return st
	return {}

## Segundos de viaje "real" por cada segundo de juego, para el depósito.
func fuel_time_k() -> float:
	return drive_rate * 60.0 * FUEL_TIME_SHARE

func tacho_left_min() -> float:
	return TruckSystems.DRIVE_LIMIT_MIN - main.sys.drive_min

# ---------------------------------------------------------------- simulación
func update(delta: float) -> void:
	var sys: TruckSystems = main.sys
	var truck: Truck = main.truck
	var x: float = truck.chassis.global_position.x
	var kmh := absf(truck.speed()) / TruckSystems.PX_PER_KMH
	limit = MapDB.limit_at(map, x) if not main.flat_test else 90
	# Exceso de velocidad (aviso en la guía) y radares
	if kmh > limit + RADAR_TOL:
		over_time += delta
	else:
		over_time = 0.0
	if not main.job_closed:
		for r in radars:
			var rx: float = r.x
			if _prev_x < rx and x >= rx and kmh > float(r.kmh) + RADAR_TOL:
				_radar_fine(kmh, int(r.kmh), r.hidden)
	# Obras: saltarse el semáforo en rojo se multa (cuenta el morro del camión)
	for w in works:
		var st_l := light_state(w)
		if is_instance_valid(w.get("sign")):
			w.sign.set_light(st_l)
		var line: float = float(w.x) - 130.0
		if _prev_x < line and x >= line and st_l == 2 and not main.job_closed:
			_fine(_round_fine(200.0 * pay_k), "Semáforo de obras en rojo")
			_flash.color = Color(1, 0.2, 0.1, 0.5)
	_prev_x = x
	# Tacógrafo
	var running := truck.engine_running
	resting = false
	if running and kmh > 2.0:
		sys.drive_min += delta * drive_rate
		sys.day_drive_min += delta * drive_rate
		sys.break_min = 0.0
	elif kmh < 1.0 and main.handbrake and (can_rest_at(x) or not running):
		resting = sys.drive_min > 0.0
		if resting:
			sys.break_min += delta * TACHO_REST_RATE
			if sys.break_min >= TruckSystems.BREAK_MIN:
				sys.drive_min = 0.0
				sys.break_min = 0.0
				_tacho_fines = 0
				_warned = 0
				main.show_msg("Pausa de 45 min hecha: tacógrafo a cero. ¡Buen viaje!")
	elif kmh >= 1.0:
		sys.break_min = 0.0
	var dm := sys.drive_min
	if dm > TACHO_WARN_MIN and _warned == 0:
		_warned = 1
		main.show_msg("Tacógrafo: te quedan 45 min de conducción. Para en la próxima área de descanso o te multarán")
	elif dm > TruckSystems.DRIVE_LIMIT_MIN - 15.0 and _warned == 1:
		_warned = 2
		main.show_msg("¡Tacógrafo: 15 min! Si no haces la pausa, multa de %s. Para y pon el freno de mano" % UiKit.money_text(_round_fine(150.0 * pay_k)))
		_flash.color = Color(1.0, 0.55, 0.1, 0.35)
	var over_n := int(floor((dm - TruckSystems.DRIVE_LIMIT_MIN) / TACHO_FINE_EVERY)) + 1 if dm > TruckSystems.DRIVE_LIMIT_MIN else 0
	if over_n > _tacho_fines and not main.job_closed:
		_tacho_fines = over_n
		var amount := _round_fine(150.0 * pay_k * over_n)
		_fine(amount, "Tacógrafo: %s sin la pausa de 45 min" % _hm(dm))
	_save_tacho()
	# Surtidor
	var want: bool = Input.is_action_pressed("refuel") or main.ap_refuel
	var st := fuel_stop_at(x)
	pumping = false
	if want and not st.is_empty():
		_pump(delta, st)
	elif not want:
		_pump_idle += delta
	_update_panel(st, x)
	_update_assist(delta, kmh)
	if _flash.color.a > 0.0:
		_flash.color.a = maxf(0.0, _flash.color.a - delta * 2.5)

func _pump(delta: float, st: Dictionary) -> void:
	var sys: TruckSystems = main.sys
	if absf(main.truck.speed()) > 8.0:
		return
	# Para repostar: motor apagado (por seguridad, como en cualquier gasolinera) y freno de mano
	if main.truck.engine_running or main.truck.cranking:
		if _pump_idle > 0.5:
			main.show_msg("Apaga el motor (%s) para repostar" % Settings.keys_text("ignition"))
		_pump_idle = 0.0
		return
	if not main.handbrake:
		if _pump_idle > 0.5:
			main.show_msg("Pon el freno de mano (%s) para repostar" % Settings.keys_text("handbrake"))
		_pump_idle = 0.0
		return
	if _pump_idle > 2.0:
		pump_litres = 0.0              # nueva visita al surtidor: el contador vuelve a cero
		pump_adblue = 0.0
		pump_cost = 0.0
	_pump_idle = 0.0
	var price: float = st.get("price", MapDB.FUEL_PRICE)
	var cash: int = main._cash()
	var room_f := sys.fuel_max - sys.fuel
	var room_a := TruckSystems.ADBLUE_MAX - sys.adblue
	if room_f < 0.001 and room_a < 0.001:
		sys.fuel = sys.fuel_max            # lleno de verdad: 100 %
		sys.adblue = TruckSystems.ADBLUE_MAX
		return
	var l := 0.0
	var cost := 0.0
	if room_f >= 0.001:
		l = minf(room_f, sys.fuel_max / PUMP_TIME * delta)
		cost = l * price
		if cost > cash - _owed + 0.001:
			main.show_msg("No tienes dinero para más gasóleo")
			return
		sys.fuel = minf(sys.fuel_max, sys.fuel + l)
		if sys.fuel_max - sys.fuel < 0.001:
			sys.fuel = sys.fuel_max
		pump_litres += l
		fuel_litres += l
	else:
		l = minf(room_a, TruckSystems.ADBLUE_MAX / 4.0 * delta)
		cost = l * price * 0.55
		if cost > cash - _owed + 0.001:
			main.show_msg("No tienes dinero para más AdBlue")
			return
		sys.adblue = minf(TruckSystems.ADBLUE_MAX, sys.adblue + l)
		if TruckSystems.ADBLUE_MAX - sys.adblue < 0.001:
			sys.adblue = TruckSystems.ADBLUE_MAX
		pump_adblue += l
		adblue_litres += l
	pumping = true
	pump_cost += cost
	fuel_cost += cost
	_owed += cost
	if _owed >= 1.0:
		var whole := int(floor(_owed))
		main._pay(whole)
		_owed -= whole

func repair() -> void:
	var sys: TruckSystems = main.sys
	if fuel_stop_at(main.truck.chassis.global_position.x).is_empty():
		main.show_msg("Las reparaciones se hacen en las gasolineras")
		return
	if sys.damage_total() < 0.5:
		main.show_msg("El camión no tiene averías")
		return
	var c := sys.repair_cost()
	if main._cash() < c:
		main.show_msg("Reparar cuesta %s y no te llega" % UiKit.money_text(c))
		return
	main._pay(c)
	sys.repair_all()
	main.show_msg("Camión reparado: %s" % UiKit.money_text(c))

# ---------------------------------------------------------------- asistencia en carretera
## Lo que haría la asistencia ahora mismo: litros de gasóleo y AdBlue, puntos de avería que arregla y precio.
func assist_quote() -> Dictionary:
	var sys: TruckSystems = main.sys
	var fuel_l := maxf(0.0, sys.fuel_max * 0.25 - sys.fuel)
	var ad_l := maxf(0.0, TruckSystems.ADBLUE_MAX * 0.25 - sys.adblue)
	var fix := sys.damage_total() * ASSIST_FIX if sys.damage_total() >= 4.0 else 0.0
	var cost := ASSIST_FEE * pay_k + (fuel_l + ad_l * 0.55) * MapDB.FUEL_PRICE * ASSIST_FUEL_K + fix * 3.0 * ASSIST_REPAIR_K
	return {"fuel_l": fuel_l, "adblue_l": ad_l, "fix": fix, "cost": int(ceil(cost)),
		"useful": fuel_l > 0.5 or ad_l > 0.5 or fix > 0.0}

func call_assist() -> void:
	var sys: TruckSystems = main.sys
	if assist_t >= 0.0:
		main.show_msg("La asistencia ya viene de camino: llega en %d s" % int(ceil(assist_t)))
		return
	if absf(main.truck.speed()) > 3.0 * TruckSystems.PX_PER_KMH:
		main.show_msg("Para el camión en el arcén para llamar a la asistencia en carretera")
		return
	var q := assist_quote()
	if not q.useful:
		if sys.fuel >= sys.fuel_max * 0.25:
			main.show_msg("No hace falta la asistencia: tienes más de 1/4 de depósito y el camión no tiene averías")
		else:
			main.show_msg("No hace falta la asistencia")
		return
	assist_t = ASSIST_WAIT
	var what: PackedStringArray = []
	if q.fuel_l > 0.5 or q.adblue_l > 0.5:
		what.append("gasóleo hasta 1/4")
	if q.fix > 0.0:
		what.append("apaño de averías (25 %)")
	main.show_msg("Asistencia en carretera avisada (%s, unos %s). Llega en %d s: espera parado" % [" + ".join(what), UiKit.money_text(int(q.cost)), int(ASSIST_WAIT)])

func _update_assist(delta: float, kmh: float) -> void:
	if assist_t < 0.0:
		return
	if kmh > 5.0:
		assist_t = -1.0
		main.show_msg("Te has ido: asistencia en carretera cancelada")
		return
	assist_t -= delta
	if assist_t > 0.0:
		return
	assist_t = -1.0
	var sys: TruckSystems = main.sys
	var q := assist_quote()
	sys.fuel = maxf(sys.fuel, sys.fuel_max * 0.25)
	sys.adblue = maxf(sys.adblue, TruckSystems.ADBLUE_MAX * 0.25)
	if q.fix > 0.0:
		var keep := 1.0 - ASSIST_FIX
		sys.dmg_engine *= keep
		sys.dmg_clutch *= keep
		sys.dmg_brakes *= keep
		sys.dmg_diff *= keep
		sys.dmg_chassis *= keep
	main._pay(int(q.cost))          # aunque no llegue el saldo: se queda en números rojos
	assist_calls += 1
	assist_cost += int(q.cost)
	var parts: PackedStringArray = []
	if q.fuel_l > 0.5:
		parts.append("%d L de gasóleo" % int(round(q.fuel_l)))
	if q.adblue_l > 0.5:
		parts.append("%d L de AdBlue" % int(round(q.adblue_l)))
	if q.fix > 0.0:
		parts.append("apaño provisional (la reparación completa, en el taller o la gasolinera)")
	main.show_msg("Asistencia: %s · %s" % [", ".join(parts), UiKit.money_text(int(q.cost))])
	if main.test_log:
		print("ASISTENCIA %d %s" % [int(q.cost), ", ".join(parts)])

func _update_panel(st: Dictionary, x: float) -> void:
	var show := not st.is_empty() and absf(main.truck.speed()) < 60.0
	pump_panel.visible = show
	if not show:
		return
	var sys: TruckSystems = main.sys
	var price: float = st.get("price", MapDB.FUEL_PRICE)
	var lines: PackedStringArray = []
	lines.append("[color=#5fe08a][b]SURTIDOR[/b][/color]   gasóleo %.2f $/L · AdBlue %.2f $/L" % [price, price * 0.55])
	lines.append("[code]%6.1f L   %s[/code]" % [pump_litres + pump_adblue, UiKit.money_text(int(round(pump_cost)))])
	lines.append("Depósito %d / %d L (%d %%)   ·   AdBlue %d / %d L (%d %%)" % [int(round(sys.fuel)), int(round(sys.fuel_max)), _pct(sys.fuel, sys.fuel_max), int(round(sys.adblue)), int(TruckSystems.ADBLUE_MAX), _pct(sys.adblue, TruckSystems.ADBLUE_MAX)])
	lines.append("Saldo: [b]%s[/b]" % UiKit.money_text(main._cash()))
	var full := sys.fuel >= sys.fuel_max - 0.01 and sys.adblue >= TruckSystems.ADBLUE_MAX - 0.01
	var keys := ""
	if full:
		keys = "Depósitos llenos" + main._after_fuel_text(true)
	elif main.truck.engine_running:
		keys = "Apaga el motor (%s) y mantén %s para repostar" % [main._k("ignition"), main._k("refuel")]
	elif not main.handbrake:
		keys = "Pon el freno de mano (%s) y mantén %s para repostar" % [main._k("handbrake"), main._k("refuel")]
	else:
		keys = "Mantén %s para repostar" % main._k("refuel")
	if sys.damage_total() > 0.5:
		keys += "  ·  %s reparar (%s)" % [main._k("repair"), UiKit.money_text(sys.repair_cost())]
	lines.append(keys)
	pump_label.text = "\n".join(lines)
	pump_panel.reset_size()
	# Debajo de la tarjeta del encargo (arriba a la izquierda), lejos de la leyenda y de la guía
	pump_panel.position = Vector2(14.0, 192.0)

## Porcentaje que nunca enseña 100 sin estar lleno ni 99 estando lleno.
static func _pct(v: float, vmax: float) -> int:
	if v >= vmax - 0.01:
		return 100
	return mini(99, int(floor(v / vmax * 100.0)))

# ---------------------------------------------------------------- obras
## 0 verde, 1 ámbar, 2 rojo.
func light_state(w: Dictionary) -> int:
	var t := fmod(float(main.sim_time) + float(w.phase), LIGHT_PERIOD)
	return 0 if t < 9.0 else (1 if t < 11.0 else 2)

## Obra siguiente por delante del camión ({} si no hay ninguna cerca): {d = px hasta la línea, state}.
func next_works(x: float) -> Dictionary:
	for w in works:
		var d: float = float(w.x) - 130.0 - x
		if d > 0.0 and d < 2600.0:
			return {"d": d, "state": light_state(w)}
	return {}

## Piloto automático: velocidad máxima para parar en la línea si el semáforo no está en verde.
func works_speed(x: float) -> float:
	var nw := next_works(x)
	if nw.is_empty() or int(nw.state) == 0 or float(nw.d) > 900.0:
		return 1.0e6
	return 0.0 if float(nw.d) < 70.0 else maxf(25.0, float(nw.d) * 0.3)

# ---------------------------------------------------------------- multas
func _round_fine(v: float) -> int:
	return int(snappedf(v, 10.0))

func _radar_fine(kmh: float, lim: int, hidden: bool) -> void:
	var ex := kmh - lim
	var base := 100.0 if ex <= 10.0 else (250.0 if ex <= 20.0 else (450.0 if ex <= 30.0 else 700.0))
	var amount := _round_fine(base * pay_k)
	_fine(amount, "%s: %d km/h en tramo de %d" % ["Control móvil" if hidden else "Radar", int(kmh), lim])
	_flash.color = Color(1, 1, 1, 0.75)

func _fine(amount: int, reason: String) -> void:
	fines.append({"amount": amount, "reason": reason})
	fines_total += amount
	main._pay(amount)
	main.show_msg("MULTA de %s · %s" % [UiKit.money_text(amount), reason])
	if main.test_log:
		print("MULTA %d %s" % [amount, reason])

static func _hm(minutes: float) -> String:
	return "%d:%02d" % [int(minutes) / 60, int(minutes) % 60]

# ---------------------------------------------------------------- tacógrafo guardado
func _store() -> Dictionary:
	if Game.has_game():
		if not (Game.data.get("tacho") is Dictionary):
			Game.data["tacho"] = {"drive": 0.0, "at": 0.0}
		return Game.data.tacho
	return free_tacho

func _load_tacho() -> void:
	var t := _store()
	var sys: TruckSystems = main.sys
	sys.drive_min = float(t.get("drive", 0.0))
	sys.day_drive_min = sys.drive_min
	var at := float(t.get("at", 0.0))
	var away := Time.get_unix_time_from_system() - at
	if at > 0.0 and away >= HUB_REST_SECS and sys.drive_min > 0.0:
		sys.drive_min = 0.0
		main.show_msg.call_deferred("Has descansado entre encargos: tacógrafo a cero")
	_tacho_fines = int(floor((sys.drive_min - TruckSystems.DRIVE_LIMIT_MIN) / TACHO_FINE_EVERY)) + 1 if sys.drive_min > TruckSystems.DRIVE_LIMIT_MIN else 0
	_warned = (2 if sys.drive_min > TruckSystems.DRIVE_LIMIT_MIN - 15.0 else 1) if sys.drive_min > TACHO_WARN_MIN else 0

func _save_tacho() -> void:
	var t := _store()
	t["drive"] = main.sys.drive_min
	t["at"] = Time.get_unix_time_from_system()

## Para guardar a mitad de encargo.
func snapshot() -> Dictionary:
	return {"fines": fines.duplicate(true), "fines_total": fines_total, "fuel_l": fuel_litres, "fuel_cost": fuel_cost,
		"adblue_l": adblue_litres, "assist_calls": assist_calls, "assist_cost": assist_cost, "tacho_fines": _tacho_fines}

func restore(d: Dictionary) -> void:
	if d.is_empty():
		return
	fines = d.get("fines", []).duplicate(true)
	fines_total = int(d.get("fines_total", 0))
	fuel_litres = float(d.get("fuel_l", 0.0))
	fuel_cost = float(d.get("fuel_cost", 0.0))
	adblue_litres = float(d.get("adblue_l", 0.0))
	assist_calls = int(d.get("assist_calls", 0))
	assist_cost = int(d.get("assist_cost", 0))
	_tacho_fines = maxi(_tacho_fines, int(d.get("tacho_fines", 0))) if main.sys.drive_min > TruckSystems.DRIVE_LIMIT_MIN else 0
	_prev_x = main.truck.chassis.global_position.x

## Resumen de gastos del viaje (para el resultado del encargo).
func trip_summary() -> Dictionary:
	if _owed > 0.0:
		main._pay(int(ceil(_owed)))
		_owed = 0.0
	var sys: TruckSystems = main.sys
	return {"fines": fines.duplicate(), "fines_total": fines_total, "fuel_l": fuel_litres,
		"adblue_l": adblue_litres, "fuel_cost": int(round(fuel_cost)),
		"assist_calls": assist_calls, "assist_cost": assist_cost,
		"l100": sys.trip_l100(), "tank_l": sys.trip_tank_l, "trip_km": sys.trip_km,
		"avg_kmh": sys.trip_km / (sys.trip_move_s / 3600.0) if sys.trip_move_s > 5.0 else 0.0}
