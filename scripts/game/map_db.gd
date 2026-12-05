class_name MapDB
extends RefCounted
## Zonas de trabajo. Cada mapa cambia el relieve, el paisaje (bosque / desierto), los obstáculos
## (montículos que piden suspensión alta, puentes bajos que piden bajarla), el firme (asfalto, tierra, arena, nieve, barro), los requisitos (tracción, neumáticos, potencia
## por tonelada) y lo que se paga. Se desbloquean por nivel.
##
## theme: "forest" = Valle (bosque), "desert" = Cañón (desierto), "mixed" = empieza en bosque y
## acaba en desierto (la ruta original), "snow" = puerto nevado, "mud" = marismas.

const MAPS := [
	{
		"id": "valle", "name": "Valle Verde", "level": 1, "theme": "forest",
		"desc": "Carretera asfaltada entre pinares y lomas suaves. Ideal para aprender a cargar, conducir y bascular.",
		"length": 148000.0, "grade": 7, "hills": 0.6, "rough": 0.5,
		"style": {"llano": 3, "lomas": 4, "subida": 1, "bajada": 1},
		"mounds": [], "bridges": [], "pay": 1.0, "rain": 0.15,
		"surface": "asfalto", "min_hp_t": 7.0, "tyre_rec": "carretera", "tyres_req": [],
	},
	{
		"id": "travesia", "name": "Travesía del Cañón", "level": 3, "theme": "mixed",
		"desc": "Larga pista de tierra del bosque al desierto, con montículos que obligan a subir la suspensión y puentes bajos.",
		"length": 204000.0, "grade": 10, "hills": 0.8, "rough": 1.0,
		"style": {"llano": 2, "lomas": 3, "subida": 2, "bajada": 2, "rampa": 1},
		"mounds": [1060.0], "bridges": [8040.0], "obst_every": 26000.0, "pay": 1.8, "rain": 0.25,
		"surface": "tierra", "surface_b": "arena", "min_hp_t": 8.0, "tyre_rec": "mixto", "tyres_req": [],
	},
	{
		"id": "canon", "name": "Cañón Rojo", "level": 6, "theme": "desert",
		"desc": "Arena suelta, mesetas escalonadas y calor. Montículos y puentes bajos: hace falta un camión versátil.",
		"length": 212000.0, "grade": 14, "hills": 1.0, "rough": 0.8,
		"style": {"llano": 1, "meseta": 4, "lomas": 2, "subida": 1, "bajada": 2},
		"mounds": [2600.0, 6900.0], "bridges": [4700.0], "obst_every": 22000.0, "pay": 2.6, "rain": 0.05,
		"surface": "arena", "min_hp_t": 9.0, "tyre_rec": "todoterreno", "tyres_req": [],
	},
	{
		"id": "sierra", "name": "Puerto de Sierra Blanca", "level": 8, "theme": "snow",
		"desc": "Puerto de montaña nevado y helado. Obligatorio llevar neumáticos de invierno o cadenas; con tracción total se sube mucho mejor.",
		"length": 196000.0, "grade": 12, "hills": 0.7, "rough": 0.6,
		"style": {"puerto": 4, "llano": 1, "lomas": 1, "bajada": 2},
		"mounds": [], "bridges": [5400.0], "obst_every": 30000.0, "pay": 3.0, "rain": 0.0, "snow": true,
		"surface": "nieve", "min_hp_t": 10.0, "tyre_rec": "invierno", "tyres_req": ["invierno", "cadenas"],
	},
	{
		"id": "cantera", "name": "Cantera del Norte", "level": 11, "theme": "forest",
		"desc": "Pistas de grava rotas, con rampas cortas brutales y muchos montículos. Solo para camiones con tracción total.",
		"length": 184000.0, "grade": 18, "hills": 1.0, "rough": 1.6,
		"style": {"rampa": 4, "lomas": 2, "llano": 1, "subida": 1, "bajada": 1},
		"mounds": [1700.0, 4300.0, 6600.0], "bridges": [], "obst_every": 16000.0, "pay": 3.4, "rain": 0.45,
		"surface": "tierra", "min_hp_t": 11.0, "tyre_rec": "todoterreno", "tyres_req": [], "awd_only": true,
	},
	{
		"id": "ribera", "name": "Marismas del Lodo", "level": 14, "theme": "mud",
		"desc": "Barro profundo junto al río: el camión se hunde y patina. Tracción total y neumáticos de tacos obligatorios.",
		"length": 176000.0, "grade": 8, "hills": 0.5, "rough": 1.4,
		"style": {"charcas": 4, "llano": 2, "lomas": 1, "subida": 1, "bajada": 1},
		"mounds": [2700.0, 6000.0], "bridges": [], "obst_every": 20000.0, "pay": 3.9, "rain": 0.6,
		"surface": "barro", "min_hp_t": 11.0, "tyre_rec": "todoterreno", "tyres_req": ["todoterreno"], "awd_only": true,
	},
]

## Masa aproximada del remolque basculante vacío (t), para la relación potencia/peso.
const TRAILER_T := 7.0

## Relieve PROCEDIMENTAL: cada encargo genera su propia ruta a partir de una semilla y del estilo del
## mapa (tramos llanos, lomas, subidas, mesetas, puertos, rampas, charcas), respetando su rampa máxima.
## Encima se añaden baches pequeños (que no cuentan para la rampa). Bajo puentes y montículos la
## calzada es llana. `rise(m, x)` = altura (px, hacia arriba) sobre la llanura en x.
const STEP := 20.0
const X0 := -1000.0
const START_FLAT := 1300.0       # zona de carga y gasolinera
const END_FLAT := 2400.0         # zona de descarga (desde el final)
const OBST_HALF := 900.0         # tramo llano a cada lado del centro (cabe el conjunto entero antes del obstáculo)
const H_MIN := -140.0
const H_MAX := 760.0
static var layout := {}

static func seed_for(m: Dictionary) -> int:
	return hash(m.id) & 0x7fffffff

## Prepara la ruta del mapa con una semilla (la misma semilla da siempre la misma ruta).
static func build_layout(m: Dictionary, seed_v: int) -> Dictionary:
	var key := "%s:%d" % [m.id, seed_v]
	if layout.get("key", "") == key:
		return layout
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var length: float = m.length
	var n := int((length + 200.0 - X0) / STEP) + 1
	var grade := float(m.get("grade", 12)) / 100.0
	var hills: float = m.get("hills", 0.7)
	var h := PackedFloat32Array()
	h.resize(n)
	var end_a := length - END_FLAT
	# 1) Tramos
	var x := START_FLAT
	var cur := 0.0
	var style: Dictionary = m.get("style", {"llano": 1, "lomas": 1})
	var total_w := 0.0
	for k in style:
		total_w += float(style[k])
	while x < end_a:
		var pick := rng.randf() * total_w
		var kind := "llano"
		for k in style:
			pick -= float(style[k])
			if pick <= 0.0:
				kind = k
				break
		var seg := _segment(kind, rng, grade, hills)
		var seg_len: float = seg[0]
		var dh: float = seg[1]
		if cur + dh > H_MAX or cur + dh < H_MIN:
			dh = -dh
		dh = clampf(cur + dh, H_MIN, H_MAX) - cur
		var wav: float = seg[2]
		var amp: float = seg[3]
		var flat_top: float = seg[4]
		var i0 := int((x - X0) / STEP)
		var i1 := mini(n - 1, int((x + seg_len - X0) / STEP))
		for i in range(i0, i1 + 1):
			var t := float(i - i0) / maxf(1.0, float(i1 - i0))
			var tt := clampf(t / maxf(0.05, 1.0 - flat_top), 0.0, 1.0)
			var y := cur + dh * tt * tt * (3.0 - 2.0 * tt)
			if amp != 0.0:
				y += sin(t * seg_len / wav * TAU) * amp * sin(PI * t)
			h[i] = y
		cur += dh
		x += seg_len
	# 2) Obstáculos (llanos fijos) repartidos por la ruta
	var mounds: Array = []
	var bridges: Array = []
	var every: float = m.get("obst_every", 0.0)
	var kinds: Array = []
	if not m.get("mounds", []).is_empty():
		kinds.append("m")
	if not m.get("bridges", []).is_empty():
		kinds.append("b")
	if every > 0.0 and not kinds.is_empty():
		var ox := 3800.0 + rng.randf_range(0.0, every * 0.4)
		var turn := rng.randi() % kinds.size()
		while ox < end_a - 2600.0:
			if kinds[turn % kinds.size()] == "m":
				mounds.append(snappedf(ox, STEP))
			else:
				bridges.append(snappedf(ox, STEP))
			turn += 1 if rng.randf() < 0.75 else 0
			ox += every * rng.randf_range(0.6, 1.4)
	var fixed := PackedByteArray()
	fixed.resize(n)
	var fv := PackedFloat32Array()
	fv.resize(n)
	for i in n:
		var xi := X0 + i * STEP
		if xi <= START_FLAT - 300.0 or xi >= end_a - 1200.0:      # llegada a la descarga en llano
			fixed[i] = 1
			fv[i] = 0.0
	for ox in mounds + bridges:
		var level := clampf(h[int((ox - X0) / STEP)], H_MIN, H_MAX)
		for i in range(int((ox - OBST_HALF - X0) / STEP), int((ox + OBST_HALF - X0) / STEP) + 1):
			fixed[i] = 1
			fv[i] = level
	# 3) Rampa máxima: envolvente desde los tramos fijos y límite de pendiente entre muestras
	var d := grade * 0.9 * STEP
	var hi := PackedFloat32Array()
	var lo := PackedFloat32Array()
	hi.resize(n)
	lo.resize(n)
	var ch := 1.0e9
	var cl := -1.0e9
	for i in n:
		ch += d
		cl -= d
		if fixed[i]:
			ch = fv[i]
			cl = fv[i]
		hi[i] = ch
		lo[i] = cl
	ch = 1.0e9
	cl = -1.0e9
	for i in range(n - 1, -1, -1):
		ch += d
		cl -= d
		if fixed[i]:
			ch = fv[i]
			cl = fv[i]
		hi[i] = minf(hi[i], ch)
		lo[i] = maxf(lo[i], cl)
		h[i] = clampf(h[i], lo[i], hi[i])
	for i in range(1, n):
		h[i] = clampf(h[i], h[i - 1] - d, h[i - 1] + d)
	for i in range(n - 2, -1, -1):
		h[i] = clampf(h[i], h[i + 1] - d, h[i + 1] + d)
	# Suavizado (media móvil: nunca aumenta la pendiente)
	for _p in 3:
		var sm := h.duplicate()
		for i in range(2, n - 2):
			sm[i] = (h[i - 2] + h[i - 1] + h[i] + h[i + 1] + h[i + 2]) * 0.2
		h = sm
	# 4) Baches: hoyos, lomos y tramos de "tabla de lavar" (no en zonas fijas)
	var bump := PackedFloat32Array()
	bump.resize(n)
	var rough: float = m.get("rough", 1.0)
	var bx := START_FLAT + rng.randf_range(200.0, 600.0)
	while bx < end_a - 200.0 and rough > 0.0:
		var i := int((bx - X0) / STEP)
		var kind_r := rng.randf()
		var w := 0.0
		if not fixed[i]:
			if kind_r < 0.45:                       # hoyo
				w = rng.randf_range(60.0, 140.0)
				_add_bump(bump, bx, w, -rng.randf_range(2.5, 4.5 + rough))
			elif kind_r < 0.8:                      # lomo suave
				w = rng.randf_range(90.0, 220.0)
				_add_bump(bump, bx, w, rng.randf_range(2.0, 3.5 + rough))
			else:                                   # tabla de lavar
				w = rng.randf_range(400.0, 1100.0)
				var a := rng.randf_range(1.0, 1.5 + rough * 0.6)
				var k := 0.0
				while k < w:
					if not fixed[mini(n - 1, int((bx + k - X0) / STEP))]:
						_add_bump(bump, bx + k, 80.0, a)
					k += 90.0
		bx += w + rng.randf_range(250.0, 1100.0) / rough
	layout = {"key": key, "id": m.id, "seed": seed_v, "h": h, "bump": bump,
		"mounds": mounds, "bridges": bridges, "length": length}
	return layout

## [longitud, desnivel, longitud de onda de las lomas, amplitud de las lomas, fracción final llana]
static func _segment(kind: String, rng: RandomNumberGenerator, grade: float, hills: float) -> Array:
	match kind:
		"lomas":
			return [rng.randf_range(3000.0, 8000.0), rng.randf_range(-60.0, 60.0), rng.randf_range(900.0, 2200.0), rng.randf_range(30.0, 110.0) * hills, 0.0]
		"subida":
			var l := rng.randf_range(2000.0, 6000.0)
			return [l, l * grade * rng.randf_range(0.25, 0.55), 1400.0, rng.randf_range(0.0, 25.0) * hills, 0.0]
		"bajada":
			var l2 := rng.randf_range(2000.0, 6000.0)
			return [l2, -l2 * grade * rng.randf_range(0.25, 0.55), 1400.0, rng.randf_range(0.0, 25.0) * hills, 0.0]
		"rampa":
			var l3 := rng.randf_range(500.0, 1300.0)
			var up := 1.0 if rng.randf() < 0.55 else -1.0
			return [l3 + rng.randf_range(600.0, 1600.0), up * l3 * grade * rng.randf_range(0.55, 0.8), 1000.0, 0.0, 0.55]
		"meseta":
			var l4 := rng.randf_range(500.0, 1100.0)
			var up2 := 1.0 if rng.randf() < 0.5 else -1.0
			return [l4 + rng.randf_range(2000.0, 4500.0), up2 * l4 * grade * rng.randf_range(0.5, 0.75), 1000.0, 0.0, 0.7]
		"puerto":
			var l5 := rng.randf_range(8000.0, 15000.0)
			return [l5, l5 * grade * rng.randf_range(0.3, 0.45), rng.randf_range(1500.0, 2600.0), rng.randf_range(20.0, 45.0) * hills, 0.0]
		"charcas":
			return [rng.randf_range(2500.0, 6000.0), rng.randf_range(-20.0, 20.0), rng.randf_range(500.0, 900.0), -rng.randf_range(12.0, 26.0), 0.0]
	return [rng.randf_range(1500.0, 5000.0), rng.randf_range(-30.0, 30.0), 1000.0, 0.0, 0.0]

static func _add_bump(arr: PackedFloat32Array, cx: float, w: float, a: float) -> void:
	var i0 := int((cx - w * 0.5 - X0) / STEP)
	var i1 := int((cx + w * 0.5 - X0) / STEP)
	for i in range(maxi(0, i0), mini(arr.size() - 1, i1) + 1):
		var t := ((X0 + i * STEP) - (cx - w * 0.5)) / w
		arr[i] += a * (0.5 - 0.5 * cos(t * TAU))

static func _lay(m: Dictionary) -> Dictionary:
	if layout.get("id", "") != m.id:
		build_layout(m, seed_for(m))
	return layout

static func rise(m: Dictionary, x: float) -> float:
	var lay := _lay(m)
	var h: PackedFloat32Array = lay.h
	var b: PackedFloat32Array = lay.bump
	var f := (x - X0) / STEP
	var i := clampi(int(floor(f)), 0, h.size() - 2)
	var t := clampf(f - i, 0.0, 1.0)
	return lerpf(h[i] + b[i], h[i + 1] + b[i + 1], t)

## Rampa máxima de la zona (%), garantizada por el generador.
static func max_grade(m: Dictionary) -> int:
	return int(m.get("grade", 12))

static func mounds(m: Dictionary) -> Array:
	return _lay(m).mounds

static func bridges(m: Dictionary) -> Array:
	return _lay(m).bridges

## Kilómetros del recorrido tal como los marca el cuentakilómetros del camión.
static func route_km(m: Dictionary) -> float:
	return float(m.length) / TruckSystems.PX_PER_KMH / 3600.0

## Firme en una x del mapa (los mapas mixtos cambian de firme al pasar al desierto).
static func surface_at(m: Dictionary, x: float) -> String:
	# Los montículos son de tierra y piedras compactadas (también en el barro, la nieve o la arena)
	if layout.get("id", "") == m.id:
		for mx in layout.mounds:
			if absf(x - float(mx)) < 260.0:
				return "tierra"
	if m.has("surface_b") and WorldArt.desert_k(x) > 0.5:
		return m.surface_b
	return m.get("surface", "asfalto")

## Texto de requisitos del mapa para el tablón.
static func req_text(m: Dictionary) -> String:
	var parts: PackedStringArray = []
	var surf: String = Tyres.SURFACES[m.surface].name
	if m.has("surface_b"):
		surf += " y " + Tyres.SURFACES[m.surface_b].name.to_lower()
	parts.append("Firme: " + surf)
	if not m.tyres_req.is_empty():
		var names: PackedStringArray = []
		for t in m.tyres_req:
			names.append("cadenas" if t == "cadenas" else "neumáticos " + Tyres.TYPES[t].name.to_lower())
		parts.append("Obligatorio: " + " o ".join(names))
	else:
		parts.append("Neumático recomendado: " + Tyres.TYPES[m.tyre_rec].name.to_lower())
	if m.get("awd_only", false):
		parts.append("Tracción total obligatoria")
	elif m.surface == "nieve":
		parts.append("Tracción total recomendada")
	parts.append("Rampa máxima del %d %%" % max_grade(m))
	parts.append("Potencia mínima %d CV por tonelada" % int(m.min_hp_t))
	return " · ".join(parts)

static func get_map(id: String) -> Dictionary:
	for m in MAPS:
		if m.id == id:
			return m
	return MAPS[0]

static func unlocked(m: Dictionary, level: int) -> bool:
	return level >= int(m.level)
