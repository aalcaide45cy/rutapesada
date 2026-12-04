class_name JobBoard
extends RefCounted
## Tablón de encargos: cada mapa ofrece varios encargos con carga, peso, plazo, paga y requisitos
## de camión. Los requisitos salen del mapa (montículos → suspensión alta, puentes → suspensión
## baja, barro → tracción total) y de la carga (peso máximo del camión).

const PER_MAP := 5

## [nombre, t por caja (mín, máx), frágil, con plazo, multiplicador de paga]
const CARGO := [
	["Grava", Vector2(2.0, 3.6), false, false, 1.0],
	["Arena de obra", Vector2(1.6, 2.8), false, false, 0.95],
	["Palés de ladrillo", Vector2(1.4, 2.4), false, false, 1.0],
	["Bobinas de acero", Vector2(3.0, 5.0), false, false, 1.25],
	["Maquinaria", Vector2(3.5, 5.0), false, false, 1.35],
	["Electrodomésticos", Vector2(0.8, 1.4), true, false, 1.4],
	["Cristal y vidrio", Vector2(0.9, 1.6), true, false, 1.6],
	["Fruta fresca", Vector2(1.0, 1.8), false, true, 1.3],
	["Medicinas", Vector2(0.6, 1.0), true, true, 1.8],
	["Piensos", Vector2(1.2, 2.2), false, false, 0.9],
]
const CRATES := 6

static func refresh_all(data: Dictionary) -> void:
	var board: Dictionary = data.get("board", {})
	for m in MapDB.MAPS:
		var list: Array = board.get(m.id, [])
		while list.size() < PER_MAP:
			list.append(make_job(m, int(data.get("jobs_done", 0)) + list.size()))
		board[m.id] = list
	data.board = board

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
	var per_t := snappedf(rng.randf_range(c[1].x, c[1].y), 0.1)
	# En los mapas difíciles las cargas tienden a ser más pesadas
	per_t = snappedf(per_t * lerpf(0.75, 1.25, clampf((float(m.pay) - 1.0) / 2.4, 0.0, 1.0)), 0.1)
	var weight := snappedf(per_t * CRATES, 0.5)
	var req := {
		"min_load_t": weight,
		"high_susp": not m.mounds.is_empty(),
		"low_susp": not m.bridges.is_empty(),
		"awd": m.get("awd_only", false) or (weight > 24.0 and rng.randf() < 0.4),
		"min_hp": 0,
	}
	if weight > 20.0:
		req.min_hp = int(snappedf(300.0 + weight * 9.0, 10.0))
	var reward := (900.0 + weight * 110.0) * float(m.pay) * float(c[4])
	reward *= rng.randf_range(0.9, 1.15)
	var limit := 0.0
	if c[3] or rng.randf() < 0.2:
		# Plazo: tiempo "razonable" para la longitud del mapa (a ~35 km/h de media) + margen
		limit = snappedf(float(m.length) / (35.0 * 40.0 / 3.6) * 1.6 + 90.0, 10.0)
		reward *= 1.15
	return {
		"uid": "%s-%d-%d" % [m.id, seed_n, rng.randi() % 100000],
		"map": m.id,
		"cargo": c[0],
		"crate_t": per_t,
		"crates": CRATES,
		"weight_t": weight,
		"fragile": c[2],
		"time_limit": limit,
		"reward": int(snappedf(reward, 50.0)),
		"req": req,
	}

## Lista de requisitos que el camión NO cumple (vacía = puede hacerlo).
static func failed_reqs(job: Dictionary, spec: Dictionary, upgrades: Dictionary) -> PackedStringArray:
	var st := TruckDB.effective_stats(spec, upgrades)
	var out: PackedStringArray = []
	var r: Dictionary = job.req
	if float(st.max_load_t) < float(r.min_load_t):
		out.append("Carga máx. %d t (necesita %s t)" % [int(st.max_load_t), str(r.min_load_t)])
	if r.high_susp and not TruckDB.can_go_high(st):
		out.append("Suspensión alta (montículos)")
	if r.low_susp and not TruckDB.can_go_low(st):
		out.append("Suspensión baja (puente bajo)")
	if r.awd and not TruckDB.is_awd(spec):
		out.append("Tracción total")
	if int(r.min_hp) > 0 and int(st.hp) < int(r.min_hp):
		out.append("Potencia %d CV (necesita %d)" % [int(st.hp), int(r.min_hp)])
	return out

static func req_text(job: Dictionary) -> String:
	var r: Dictionary = job.req
	var parts: PackedStringArray = ["≥ %s t de carga" % str(r.min_load_t)]
	if r.high_susp:
		parts.append("suspensión alta")
	if r.low_susp:
		parts.append("suspensión baja")
	if r.awd:
		parts.append("tracción total")
	if int(r.min_hp) > 0:
		parts.append("≥ %d CV" % int(r.min_hp))
	return " · ".join(parts)
