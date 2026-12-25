class_name JobBoard
extends RefCounted
## Tablón de encargos: cada mapa ofrece varios encargos con carga, peso, plazo, paga y requisitos
## de camión. Los requisitos salen del mapa (montículos → suspensión alta, puentes → suspensión
## baja, barro → tracción total) y de la carga (peso máximo del camión).

const PER_MAP := 5
## Tarifas: el pago crece con el peso, la distancia y la dificultad de la zona (suavizada con PAY_EXP
## para que las zonas duras no paguen cuatro veces más) y REWARD_K lo ajusta todo a los precios de los camiones.
const REWARD_K := 0.3
const PAY_EXP := 0.7

## [nombre, t por bulto (mín, máx), frágil, con plazo, multiplicador de paga, remolque, dibujo del bulto]
## Remolques: "volquete" (bascula), "plataforma" y "caja" (se descargan en el muelle) y "cisterna" (se bombea).
const CARGO := [
	["Grava", Vector2(2.0, 3.6), false, false, 1.0, "volquete", 0],
	["Arena de obra", Vector2(1.6, 2.8), false, false, 0.95, "volquete", 1],
	["Palés de ladrillo", Vector2(1.4, 2.4), false, false, 1.0, "plataforma", 2],
	["Bobinas de acero", Vector2(3.0, 5.0), false, false, 1.25, "plataforma", 3],
	["Maquinaria", Vector2(3.5, 5.0), false, false, 1.35, "plataforma", 4],
	["Electrodomésticos", Vector2(0.8, 1.4), true, false, 1.4, "caja", 5],
	["Cristal y vidrio", Vector2(0.9, 1.6), true, false, 1.6, "caja", 6],
	["Fruta fresca", Vector2(1.0, 1.8), false, true, 1.3, "caja", 7],
	["Medicinas", Vector2(0.6, 1.0), true, true, 1.8, "caja", 8],
	["Piensos", Vector2(1.2, 2.2), false, false, 0.9, "volquete", 9],
	["Leche", Vector2(2.2, 3.4), false, true, 1.25, "cisterna", -1],
	["Gasóleo", Vector2(2.4, 3.8), true, false, 1.5, "cisterna", -1],
]
const TRAILERS := {"volquete": "Volquete", "plataforma": "Plataforma", "caja": "Caja cerrada", "cisterna": "Cisterna"}

## Remolque y dibujo de una carga por su nombre (vale también para encargos guardados de antes).
static func cargo_info(cargo_name: String) -> Dictionary:
	for c in CARGO:
		if c[0] == cargo_name:
			return {"trailer": c[5], "art": c[6]}
	return {"trailer": "volquete", "art": -1}

## Cuánto sufre una mercancía con los golpes (0 = a granel: grava, arena y pienso no se estropean).
static func cargo_sens(cargo_name: String, trailer: String, fragile: bool) -> float:
	if trailer == "volquete":
		return 0.0
	for c in CARGO:
		if c[0] == cargo_name:
			fragile = fragile or bool(c[2])
	if trailer == "cisterna":
		return 0.5 if fragile else 0.25      # el líquido golpea las paredes a menudo: cuenta menos cada golpe
	return 1.0 if fragile else 0.35

const CRATES := 6

static func refresh_all(data: Dictionary) -> void:
	var board: Dictionary = data.get("board", {})
	for m in MapDB.MAPS:
		var list: Array = board.get(m.id, [])
		while list.size() < PER_MAP:
			list.append(make_job(m, int(data.get("jobs_done", 0)) + list.size()))
		for j in list:   # encargos de antes del reequilibrio de pagos: se pasan a la tarifa nueva
			if int(j.get("eco", 1)) < 2:
				j.reward = int(snappedf(float(j.reward) * REWARD_K * pow(float(MapDB.get_map(j.map).pay), PAY_EXP - 1.0), 50.0))
				j.eco = 2
		for j in list:   # partidas de antes: los plazos se calculaban a 35 km/h en todas las zonas
			if float(j.get("time_limit", 0)) > 0.0:
				j.time_limit = maxf(float(j.time_limit), deadline(MapDB.for_job(j)))
		board[m.id] = list
	data.board = board

static func deadline(m: Dictionary) -> float:
	return snappedf(float(m.length) / (float(m.get("ref_kmh", 30)) * TruckSystems.PX_PER_KMH) * 1.5 + 240.0, 10.0)

static func complete(data: Dictionary, job: Dictionary) -> void:
	var list: Array = data.get("board", {}).get(job.get("map", ""), [])
	for i in list.size():
		if list[i].get("uid", "") == job.get("uid", ""):
			list.remove_at(i)
			break
	refresh_all(data)

static func make_job(m: Dictionary, seed_n: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var c: Array = CARGO[rng.randi() % CARGO.size()]
	# Distancia: sobre todo rutas cortas y medias; de vez en cuando una larga, mejor pagada
	var dr := rng.randf()
	var dist := "corta" if dr < 0.45 else ("media" if dr < 0.8 else "larga")
	var full := m
	m = MapDB.scaled(full, float(MapDB.DIST[dist][0]))
	var per_t := snappedf(rng.randf_range(c[1].x, c[1].y), 0.1)
	# En los mapas difíciles las cargas tienden a ser más pesadas
	per_t = snappedf(per_t * lerpf(0.75, 1.25, clampf((float(m.pay) - 1.0) / 2.4, 0.0, 1.0)), 0.1)
	var weight := snappedf(per_t * CRATES, 0.5)
	var req := {
		"min_load_t": weight,
		"high_susp": not m.mounds.is_empty(),
		"low_susp": not m.bridges.is_empty(),
		"awd": m.get("awd_only", false) or (weight > 24.0 and rng.randf() < 0.4),
		"min_hp_t": float(m.get("min_hp_t", 7.0)),
		"tyres": m.get("tyres_req", []).duplicate(),
	}
	# Las rutas son largas (8-11 km): la paga va con la distancia
	var reward := (900.0 + weight * 110.0) * pow(float(m.pay), PAY_EXP) * REWARD_K * float(c[4]) * (1.0 + MapDB.route_km(m) * 0.45)
	reward *= rng.randf_range(0.9, 1.15)
	var limit := 0.0
	if c[3] or rng.randf() < 0.2:
		# Plazo: lo que tarda un buen conductor en ESA zona (ref_kmh = media real con paradas, medida con
		# el piloto automático y 22 t, con lluvia: Valle 42, Travesía y Cañón 18, Sierra 17, Marismas 13, Cantera 12) × 1,5 + 4 min
		limit = deadline(m)
		reward *= 1.15
	return {
		"uid": "%s-%d-%d" % [m.id, seed_n, rng.randi() % 100000],
		"seed": rng.randi() & 0x7fffffff,              # ruta procedimental propia de este encargo
		"map": m.id,
		"dist": dist,
		"len_k": float(MapDB.DIST[dist][0]),
		"km": snappedf(MapDB.route_km(m), 0.1),
		"cargo": c[0],
		"crate_t": per_t,
		"crates": CRATES,
		"weight_t": weight,
		"fragile": c[2],
		"time_limit": limit,
		"reward": int(snappedf(reward, 50.0)),
		"eco": 2,
		"req": req,
	}

## Toneladas brutas del conjunto (camión + remolque + carga) y CV por tonelada.
static func hp_per_t(job: Dictionary, st: Dictionary) -> float:
	return float(st.hp) / (float(st.mass_t) + MapDB.TRAILER_T + float(job.weight_t))

## Lista de requisitos que el camión NO cumple (vacía = puede hacerlo).
## tyres = estado de neumáticos del camión (Game.tyre_state); vacío = sin comprobar.
static func failed_reqs(job: Dictionary, spec: Dictionary, upgrades: Dictionary, tyres: Dictionary = {}) -> PackedStringArray:
	var st := TruckDB.effective_stats(spec, upgrades)
	var out: PackedStringArray = []
	var r: Dictionary = job.req
	if float(st.max_load_t) < float(r.min_load_t):
		out.append("Carga máx. %d t (necesita %s t)" % [int(st.max_load_t), str(r.min_load_t)])
	if r.high_susp and not TruckDB.can_go_high(st):
		out.append("Suspensión alta (montículos)")
	if r.low_susp and not TruckDB.fits_bridge(spec, st):
		out.append("Cabina demasiado alta para el puente (gálibo %s)" % RoadObstacles.clear_text())
	if r.awd and not TruckDB.is_awd(spec):
		out.append("Tracción total")
	var need := float(r.get("min_hp_t", 0.0))
	if need > 0.0 and hp_per_t(job, st) < need:
		out.append("Potencia: %.1f CV/t con %s t brutas (mín. %d)" % [hp_per_t(job, st), str(snappedf(float(st.mass_t) + MapDB.TRAILER_T + float(job.weight_t), 0.5)), int(need)])
	var treq: Array = r.get("tyres", [])
	if not treq.is_empty() and not tyres.is_empty():
		var ok := false
		for t in treq:
			if (t == "cadenas" and tyres.chains) or t == tyres.fit:
				ok = true
		if not ok:
			out.append("Neumáticos: " + " o ".join(PackedStringArray(treq.map(func(t): return "cadenas" if t == "cadenas" else Tyres.TYPES[t].name.to_lower()))) + " (taller)")
	return out

static func req_text(job: Dictionary) -> String:
	var r: Dictionary = job.req
	var parts: PackedStringArray = ["≥ %s t de carga" % str(r.min_load_t)]
	if r.high_susp:
		parts.append("suspensión alta")
	if r.low_susp:
		parts.append("gálibo %s" % RoadObstacles.clear_text())
	if r.awd:
		parts.append("tracción total")
	var treq: Array = r.get("tyres", [])
	if not treq.is_empty():
		parts.append(" o ".join(PackedStringArray(treq.map(func(t): return "cadenas" if t == "cadenas" else "neum. " + Tyres.TYPES[t].name.to_lower()))))
	if float(r.get("min_hp_t", 0.0)) > 0.0:
		parts.append("≥ %d CV/t" % int(r.min_hp_t))
	return " · ".join(parts)
