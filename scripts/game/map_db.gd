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
		"length": 7400.0, "amp": 0.5, "freq": 0.4, "phase": 0.0,
		"mounds": [], "bridges": [], "pay": 1.0, "rain": 0.15,
		"surface": "asfalto", "min_hp_t": 7.0, "tyre_rec": "carretera", "tyres_req": [],
	},
	{
		"id": "travesia", "name": "Travesía del Cañón", "level": 3, "theme": "mixed",
		"desc": "Pista de tierra del bosque al desierto: un montículo que obliga a subir la suspensión y un puente bajo.",
		"length": 10200.0, "amp": 0.7, "freq": 0.45, "phase": 0.0,
		"mounds": [1060.0], "bridges": [8040.0], "pay": 1.8, "rain": 0.25,
		"surface": "tierra", "surface_b": "arena", "min_hp_t": 8.0, "tyre_rec": "mixto", "tyres_req": [],
	},
	{
		"id": "canon", "name": "Cañón Rojo", "level": 6, "theme": "desert",
		"desc": "Arena suelta, rampas largas y calor. Dos montículos y un puente bajo: hace falta un camión versátil.",
		"length": 10600.0, "amp": 0.9, "freq": 0.45, "phase": 1.7,
		"mounds": [2600.0, 6900.0], "bridges": [4700.0], "pay": 2.6, "rain": 0.05,
		"surface": "arena", "min_hp_t": 9.0, "tyre_rec": "todoterreno", "tyres_req": [],
	},
	{
		"id": "sierra", "name": "Puerto de Sierra Blanca", "level": 8, "theme": "snow",
		"desc": "Puerto de montaña nevado y helado. Obligatorio llevar neumáticos de invierno o cadenas; con tracción total se sube mucho mejor.",
		"length": 9800.0, "amp": 0.65, "freq": 0.5, "phase": 0.6,
		"mounds": [], "bridges": [5400.0], "pay": 3.0, "rain": 0.0, "snow": true,
		"surface": "nieve", "min_hp_t": 10.0, "tyre_rec": "invierno", "tyres_req": ["invierno", "cadenas"],
	},
	{
		"id": "cantera", "name": "Cantera del Norte", "level": 11, "theme": "forest",
		"desc": "Pistas de grava con rampas brutales y tres montículos. Solo para camiones con tracción total.",
		"length": 9200.0, "amp": 1.0, "freq": 0.45, "phase": 3.1,
		"mounds": [1700.0, 4300.0, 6600.0], "bridges": [], "pay": 3.4, "rain": 0.45,
		"surface": "tierra", "min_hp_t": 11.0, "tyre_rec": "todoterreno", "tyres_req": [], "awd_only": true,
	},
	{
		"id": "ribera", "name": "Marismas del Lodo", "level": 14, "theme": "mud",
		"desc": "Barro profundo junto al río: el camión se hunde y patina. Tracción total y neumáticos de tacos obligatorios.",
		"length": 8800.0, "amp": 0.6, "freq": 0.45, "phase": 2.2,
		"mounds": [2700.0, 6000.0], "bridges": [], "pay": 3.9, "rain": 0.6,
		"surface": "barro", "min_hp_t": 11.0, "tyre_rec": "todoterreno", "tyres_req": ["todoterreno"], "awd_only": true,
	},
]

## Masa aproximada del remolque basculante vacío (t), para la relación potencia/peso.
const TRAILER_T := 7.0

## Relieve: altura (px, hacia arriba) sobre la llanura en x. Una gran subida tipo puerto, con
## ondulaciones encima. Bajo puentes y montículos la calzada es llana, con rampas de enlace suaves.
const OBST_BLEND := 1100.0
const OBST_FLAT := 300.0
static var _grades := {}

static func _raw_rise(m: Dictionary, x: float) -> float:
	var length: float = m.get("length", 10200.0)
	var amp: float = m.get("amp", 1.0)
	var fq: float = m.get("freq", 1.0)
	var ph: float = m.get("phase", 0.0)
	var a := 1300.0
	var b := length - 2300.0
	if x <= a or x >= b:
		return 0.0
	var t := clampf(minf(x - a, b - x) / 700.0, 0.0, 1.0)
	t = t * t * (3.0 - 2.0 * t)
	var h := sin((x - a) * 0.0021 * fq + ph) * 120.0 - sin(ph) * 120.0 + sin((x - a) * 0.0061 * fq + 1.3 + ph) * 22.0 + sin(x * 0.017) * 2.5
	return h * t * amp

static func rise(m: Dictionary, x: float) -> float:
	var y := _raw_rise(m, x)
	for bx in m.get("bridges", []) + m.get("mounds", []):
		var d := absf(x - float(bx))
		if d < OBST_BLEND:
			var w := clampf((OBST_BLEND - d) / (OBST_BLEND - OBST_FLAT), 0.0, 1.0)
			w = w * w * (3.0 - 2.0 * w)
			y = lerpf(y, _raw_rise(m, float(bx)), w)
	return y

## Pendiente máxima de subida (%) medida sobre 5 m, como la de una señal de tráfico.
static func max_grade(m: Dictionary) -> int:
	if not _grades.has(m.id):
		var best := 0.0
		var x := 0.0
		while x < float(m.get("length", 10200.0)):
			best = maxf(best, (rise(m, x + 200.0) - rise(m, x)) / 200.0)
			x += 25.0
		_grades[m.id] = int(round(best * 100.0))
	return _grades[m.id]

## Firme en una x del mapa (los mapas mixtos cambian de firme al pasar al desierto).
static func surface_at(m: Dictionary, x: float) -> String:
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
