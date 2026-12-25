extends Node
## Estado de la partida (autoload "Game"): dinero, experiencia, flota, mejoras, mapas y encargos.
## Guarda en user://partidas/ranura_N.json (3 ranuras). Autoguardado al terminar un encargo,
## al comprar o mejorar y al salir al menú.

const SLOTS := 3
const DIR := "user://partidas/"
const START_MONEY := 22000
const START_TRUCK := "bravia_c280"
const RUN_COST_KM := 0.004       # seguro + mantenimiento: fracción del precio del camión por km
const CARGO_PAY_K := 0.6         # parte del pago que se pierde con la carga destrozada (frágil)
const CARGO_PAY_K_SOFT := 0.3    # ídem con carga normal

signal changed

var slot := -1
var data := {}
var current_job := {}          # encargo en curso (lo lee main.gd)
var last_result := {}          # resultado del último encargo (lo enseña la base)
var _play_started := 0.0

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tour"):
			add_child(load("res://tests/ui_tour.gd").new())
			break

func has_game() -> bool:
	return slot >= 0 and not data.is_empty()

# ---------------------------------------------------------------- ranuras
func slot_path(n: int) -> String:
	return DIR + "ranura_%d.json" % n

func slot_info(n: int) -> Dictionary:
	if not FileAccess.file_exists(slot_path(n)):
		return {}
	var f := FileAccess.open(slot_path(n), FileAccess.READ)
	if f == null:
		return {}
	var d = JSON.parse_string(f.get_as_text())
	return d if d is Dictionary else {}

## La ranura guardada más reciente (para "Continuar"), o -1.
func latest_slot() -> int:
	var best := -1
	var best_t := -1.0
	for n in SLOTS:
		var d := slot_info(n)
		if not d.is_empty() and float(d.get("saved_at", 0)) > best_t:
			best_t = float(d.get("saved_at", 0))
			best = n
	return best

func new_game(n: int, company: String) -> void:
	slot = n
	data = {
		"version": 2,
		"company": company if company.strip_edges() != "" else "Transportes %d" % (n + 1),
		"money": START_MONEY,
		"xp": 0,
		"owned": {START_TRUCK: _new_truck_entry()},
		"active": START_TRUCK,
		"jobs_done": 0,
		"earned": 0,
		"km": 0.0,
		"play_time": 0.0,
		"created": Time.get_unix_time_from_system(),
		"saved_at": 0.0,
		"board": {},
		"tutorial_done": false,
	}
	current_job = {}
	_play_started = Time.get_ticks_msec() / 1000.0
	JobBoard.refresh_all(data)
	save()

func load_slot(n: int) -> bool:
	var d := slot_info(n)
	if d.is_empty():
		return false
	slot = n
	data = d
	# Partidas antiguas o editadas a mano: rellenar lo que falte
	for k in ["owned", "board"]:
		if not data.has(k) or not (data[k] is Dictionary):
			data[k] = {}
	if data.owned.is_empty():
		data.owned[START_TRUCK] = _new_truck_entry()
	if not data.owned.has(data.get("active", "")):
		data.active = data.owned.keys()[0]
	_migrate()
	current_job = {}
	_play_started = Time.get_ticks_msec() / 1000.0
	JobBoard.refresh_all(data)
	changed.emit()
	return true

## Partidas de antes del reequilibrio (versión 1): se conserva el nivel alcanzado, con la experiencia
## pasada a la curva nueva (misma fracción de avance hacia el nivel siguiente).
func _migrate() -> void:
	if int(data.get("version", 1)) >= 2:
		return
	var xp := int(data.get("xp", 0))
	var l := 1
	while l < 30 and xp >= _old_xp_for_level(l + 1):
		l += 1
	var span := float(_old_xp_for_level(l + 1) - _old_xp_for_level(l))
	var f := clampf(float(xp - _old_xp_for_level(l)) / maxf(1.0, span), 0.0, 0.99)
	data.xp = xp_for_level(l) + int(f * float(xp_for_level(l + 1) - xp_for_level(l)))
	data.version = 2

static func _old_xp_for_level(lv: int) -> int:
	var l := lv - 1
	return int(600 * l + 150 * l * l)

func save() -> void:
	if slot < 0 or data.is_empty():
		return
	var now := Time.get_ticks_msec() / 1000.0
	data.play_time = float(data.get("play_time", 0.0)) + (now - _play_started)
	_play_started = now
	data.saved_at = Time.get_unix_time_from_system()
	var f := FileAccess.open(slot_path(slot), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data, "\t"))
	changed.emit()

## Guardar desde la pausa en la ranura elegida. Si hay un encargo en curso se guarda también, con la
## foto de main.job_snapshot(): al cargar se sigue donde se dejó (posición, carga, depósitos, multas, plazo).
func save_to_slot(n: int, snap: Dictionary = {}) -> void:
	slot = n
	data.pending_job = current_job.duplicate(true) if not current_job.is_empty() else {}
	if not data.pending_job.is_empty():
		data.pending_job.erase("resume")
		if not snap.is_empty():
			data.pending_job["resume"] = snap     # al cargar se sigue en el mismo punto
	save()

## Encargo que estaba en curso al guardar (vacío si no había).
func pending_job() -> Dictionary:
	var j = data.get("pending_job", {})
	return j if j is Dictionary else {}

func delete_slot(n: int) -> void:
	if FileAccess.file_exists(slot_path(n)):
		DirAccess.remove_absolute(slot_path(n))
	if slot == n:
		slot = -1
		data = {}

# ---------------------------------------------------------------- progresión
## Experiencia total necesaria para llegar a un nivel (nivel 1 = 0).
static func xp_for_level(level: int) -> int:
	var l := level - 1
	return int(500 * l + 470 * l * l)

func level() -> int:
	var xp := int(data.get("xp", 0))
	var l := 1
	while l < 30 and xp >= xp_for_level(l + 1):
		l += 1
	return l

func money() -> int:
	return int(data.get("money", 0))

func add_money(v: int) -> void:
	data.money = money() + v
	changed.emit()

## Suma experiencia; devuelve true si se ha subido de nivel.
func add_xp(v: int) -> bool:
	var before := level()
	data.xp = int(data.get("xp", 0)) + v
	changed.emit()
	return level() > before

# ---------------------------------------------------------------- flota
func _new_truck_entry() -> Dictionary:
	return {"up": {}, "km": 0.0, "damage": 0.0, "bought": Time.get_unix_time_from_system()}

func owns(id: String) -> bool:
	return data.get("owned", {}).has(id)

func active_spec() -> Dictionary:
	return TruckDB.get_spec(data.get("active", START_TRUCK))

func active_upgrades() -> Dictionary:
	return data.owned.get(data.active, {}).get("up", {})

func buy_truck(id: String) -> String:
	var spec := TruckDB.get_spec(id)
	if owns(id):
		return "Ya tienes este camión"
	if level() < int(spec.level):
		return "Necesitas nivel %d" % int(spec.level)
	if money() < int(spec.price):
		return "No tienes dinero suficiente"
	data.money = money() - int(spec.price)
	data.owned[id] = _new_truck_entry()
	data.active = id
	save()
	return ""

## Vende un camión por el 60 % de su precio más la mitad de lo invertido en mejoras.
func sell_value(id: String) -> int:
	var spec := TruckDB.get_spec(id)
	var v := float(spec.price) * 0.6
	var up: Dictionary = data.owned.get(id, {}).get("up", {})
	for u in up:
		for l in range(1, int(up[u]) + 1):
			v += TruckDB.upgrade_cost(spec, u, l) * 0.5
	return int(v)

func sell_truck(id: String) -> String:
	if not owns(id):
		return "No es tuyo"
	if data.owned.size() <= 1:
		return "No puedes quedarte sin camiones"
	data.money = money() + sell_value(id)
	data.owned.erase(id)
	if data.active == id:
		data.active = data.owned.keys()[0]
	save()
	return ""

func set_active(id: String) -> void:
	if owns(id):
		data.active = id
		save()

func upgrade_level(id: String, u: String) -> int:
	return int(data.owned.get(id, {}).get("up", {}).get(u, 0))

func buy_upgrade(id: String, u: String) -> String:
	var lvl := upgrade_level(id, u) + 1
	if lvl > 3:
		return "Ya está al máximo"
	var cost := TruckDB.upgrade_cost(TruckDB.get_spec(id), u, lvl)
	if money() < cost:
		return "No tienes dinero suficiente"
	data.money = money() - cost
	data.owned[id].up[u] = lvl
	save()
	return ""

# ---------------------------------------------------------------- neumáticos
## {"have": [tipos comprados], "fit": tipo montado, "chains": tiene cadenas}
func tyre_state(id: String) -> Dictionary:
	var t: Dictionary = data.get("owned", {}).get(id, {})
	if t.is_empty():
		var d := Tyres.default_for(TruckDB.get_spec(id))
		return {"have": [d], "fit": d, "chains": false}
	if not t.has("tyres"):
		var d := Tyres.default_for(TruckDB.get_spec(id))
		t.tyres = {"have": [d], "fit": d, "chains": false}
	return t.tyres

## Desgaste (0..100 %) del juego de neumáticos montado en un camión.
func tyre_wear(id: String) -> float:
	return float(tyre_state(id).get("wear", {}).get(tyre_state(id).fit, 0.0))

func _add_tyre_wear(id: String, v: float) -> void:
	var ts := tyre_state(id)
	if not ts.has("wear") or not (ts.wear is Dictionary):
		ts.wear = {}
	ts.wear[ts.fit] = clampf(float(ts.wear.get(ts.fit, 0.0)) + v, 0.0, 100.0)

## Cambiar el juego montado por uno nuevo: se paga en proporción a lo gastado que esté.
func tyre_renew_cost(id: String) -> int:
	return int(round(Tyres.price(TruckDB.get_spec(id), tyre_state(id).fit) * tyre_wear(id) / 100.0 / 10.0) * 10.0)

func renew_tyres(id: String) -> String:
	var c := tyre_renew_cost(id)
	if c <= 0:
		return "Los neumáticos están nuevos"
	if money() < c:
		return "No tienes dinero suficiente"
	data.money = money() - c
	tyre_state(id).wear[tyre_state(id).fit] = 0.0
	save()
	return ""

## Seguro y mantenimiento de un viaje: van con el valor del camión y los kilómetros hechos.
static func running_cost(spec: Dictionary, km: float) -> int:
	return int(round(float(spec.price) * RUN_COST_KM * maxf(0.0, km) / 10.0) * 10.0)

func active_tyres() -> Dictionary:
	return tyre_state(data.get("active", START_TRUCK))

func buy_tyre(id: String, type: String) -> String:
	var ts := tyre_state(id)
	if type in ts.have:
		ts.fit = type
		save()
		return ""
	var cost := Tyres.price(TruckDB.get_spec(id), type)
	if money() < cost:
		return "No tienes dinero suficiente"
	data.money = money() - cost
	ts.have.append(type)
	ts.fit = type
	save()
	return ""

func buy_chains(id: String) -> String:
	var ts := tyre_state(id)
	if ts.chains:
		return "Ya tiene cadenas"
	var cost := Tyres.chains_price(TruckDB.get_spec(id))
	if money() < cost:
		return "No tienes dinero suficiente"
	data.money = money() - cost
	ts.chains = true
	save()
	return ""

# ---------------------------------------------------------------- encargos
func start_job(job: Dictionary) -> void:
	current_job = job.duplicate(true)
	current_job["started_ms"] = Time.get_ticks_msec()

## Cierra el encargo en curso y paga. `res` lo rellena main.gd:
## delivered, lost, total, seconds, damage (0..100 añadido en el viaje), km, abandoned.
func finish_job(res: Dictionary) -> Dictionary:
	var job := current_job
	data.pending_job = {}
	var out := res.duplicate()
	out.job = job
	if job.is_empty():
		return out
	var total: int = maxi(1, int(res.get("total", 1)))
	var frac := float(res.get("delivered", 0)) / total
	var pay := 0
	var penalty := 0
	var notes: PackedStringArray = []
	if res.get("abandoned", false):
		penalty = int(job.reward * 0.25)
		notes.append("Encargo abandonado: penalización del 25 %")
	else:
		pay = int(job.reward * frac)
		var lost := int(res.get("lost", 0))
		if lost > 0:
			var per := float(job.reward) / total * (1.0 if job.get("fragile", false) else 0.5)
			penalty += int(per * lost)
			notes.append("%d caja(s) perdida(s)%s" % [lost, " (carga frágil)" if job.get("fragile", false) else ""])
		var limit := float(job.get("time_limit", 0))
		if limit > 0.0 and float(res.get("seconds", 0)) > limit:
			var late := float(res.get("seconds", 0)) - limit
			var lp := int(minf(job.reward * 0.5, job.reward * 0.004 * late))
			penalty += lp
			notes.append("Entrega fuera de plazo (%s de %s, retraso %s): −%s del pago" % [UiKit.time_text(float(res.get("seconds", 0))), UiKit.time_text(limit), UiKit.time_text(late), UiKit.money_text(lp)])
		elif limit > 0.0 and frac >= 0.99:
			var bonus := int(job.reward * 0.15)
			pay += bonus
			out.bonus = bonus
			notes.append("Entrega a tiempo (%s de %s): +15 %% (+%s)" % [UiKit.time_text(float(res.get("seconds", 0))), UiKit.time_text(limit), UiKit.money_text(bonus)])
		# Estado de la carga al llegar (100 = intacta): la mercancía golpeada vale menos
		var cond := clampf(float(res.get("cargo", 100.0)), 0.0, 100.0)
		out.cargo = cond
		if cond < 99.5 and pay > 0:
			var ck := CARGO_PAY_K if job.get("fragile", false) else CARGO_PAY_K_SOFT
			var cp := int(float(job.reward) * frac * (1.0 - cond / 100.0) * ck)
			if cp > 0:
				penalty += cp
				notes.append("Carga dañada (llegó al %d %%%s): −%s" % [int(cond), ", frágil" if job.get("fragile", false) else "", UiKit.money_text(cp)])
	# Valoración de 0 a 3 estrellas: carga entera, sin multas, y sin daños ni retraso
	var stars := 0
	var star_notes: PackedStringArray = []
	if not res.get("abandoned", false):
		var trip_r: Dictionary = res.get("trip", {})
		var late_r := float(job.get("time_limit", 0)) > 0.0 and float(res.get("seconds", 0)) > float(job.get("time_limit", 0))
		stars = 3
		if frac < 0.999:
			stars -= 1
			star_notes.append("Una estrella menos: no llegó toda la carga")
		elif float(res.get("cargo", 100.0)) < 90.0:
			stars -= 1
			star_notes.append("Una estrella menos: la carga llegó dañada")
		if int(trip_r.get("fines_total", 0)) > 0:
			stars -= 1
			star_notes.append("Una estrella menos: multas en ruta")
		if float(res.get("damage", 0.0)) >= 8.0 or late_r:
			stars -= 1
			star_notes.append("Una estrella menos: " + ("entrega fuera de plazo" if late_r else "camión dañado"))
		# Racha de entregas perfectas: +5 % por cada una seguida, hasta +15 %
		var streak := int(data.get("streak", 0)) + 1 if stars == 3 else 0
		data.streak = streak
		if streak >= 2:
			var sbonus := int(job.reward * 0.05 * mini(streak - 1, 3))
			pay += sbonus
			out.streak_bonus = sbonus
			out.streak = streak
		data.stars = int(data.get("stars", 0)) + stars
	else:
		data.streak = 0
	out.stars = stars
	out.star_notes = star_notes
	# Gastos fijos del viaje: seguro y mantenimiento (también si se abandona: el camión ha rodado)
	var costs := running_cost(TruckDB.get_spec(data.get("active", START_TRUCK)), float(res.get("route_km", float(res.get("km", 0.0)) * 0.19)))
	out.costs = costs
	var net := pay - penalty - costs
	data.money = money() + net
	data.earned = int(data.get("earned", 0)) + maxi(0, net)
	if not res.get("abandoned", false) and frac > 0.0:
		data.jobs_done = int(data.get("jobs_done", 0)) + 1
		data.tutorial_done = true
	var xp := int(maxf(0.0, pay) / 5.0) if not res.get("abandoned", false) else 0
	out.leveled = add_xp(xp)
	out.xp = xp
	out.pay = pay
	out.penalty = penalty
	out.net = net
	out.notes = notes
	data.km = float(data.get("km", 0.0)) + float(res.get("km", 0.0))
	var t: Dictionary = data.owned.get(data.active, {})
	if not t.is_empty():
		t.km = float(t.get("km", 0.0)) + float(res.get("km", 0.0))
		_add_tyre_wear(data.active, float(res.get("tyre_wear", 0.0)))
		t.damage = clampf(float(t.get("damage", 0.0)) + float(res.get("damage", 0.0)), 0.0, 100.0)
		var stt: Dictionary = res.get("state", {})
		if not stt.is_empty():
			t.fuel = float(stt.get("fuel", 1.0))
			t.adblue = float(stt.get("adblue", 1.0))
			t.dmg = stt.get("dmg", {})
			var tot := 0.0
			for k in t.dmg:
				tot += float(t.dmg[k])
			t.damage = clampf(tot * 0.5, 0.0, 100.0)     # lo que cobra el taller de la base
		# Consumo medio histórico del camión (ordenador de a bordo y concesionario)
		var trip: Dictionary = res.get("trip", {})
		var tkm := float(trip.get("trip_km", 0.0))
		if tkm > 0.1:
			t.cons_km = float(t.get("cons_km", 0.0)) + tkm
			t.cons_l = float(t.get("cons_l", 0.0)) + float(trip.get("l100", 0.0)) * tkm / 100.0
	# El encargo hecho sale del tablón y entra otro
	JobBoard.complete(data, job)
	current_job = {}
	last_result = out
	save()
	return out

func repair_cost(id: String) -> int:
	var t: Dictionary = data.owned.get(id, {})
	return int(float(t.get("damage", 0.0)) * float(TruckDB.get_spec(id).price) * 0.002)

func repair(id: String) -> String:
	var c := repair_cost(id)
	if c <= 0:
		return "No necesita reparación"
	if money() < c:
		return "No tienes dinero suficiente"
	data.money = money() - c
	data.owned[id].damage = 0.0
	data.owned[id].erase("dmg")
	save()
	return ""
