class_name MapDB
extends RefCounted
## Zonas de trabajo. Cada mapa cambia el relieve, el paisaje (bosque / desierto), los obstáculos
## (montículos que piden suspensión alta, puentes bajos que piden bajarla), el agarre del suelo
## y lo que se paga. Se desbloquean por nivel.
##
## theme: "forest" = Valle (bosque), "desert" = Cañón (desierto), "mixed" = empieza en bosque y
## acaba en desierto (la ruta original).

const MAPS := [
	{
		"id": "valle", "name": "Valle Verde", "level": 1, "theme": "forest",
		"desc": "Lomas suaves entre pinares. Ideal para aprender a cargar, conducir y bascular.",
		"length": 7400.0, "amp": 0.5, "freq": 1.0, "phase": 0.0,
		"mounds": [], "bridges": [], "grip": 1.4, "pay": 1.0, "rain": 0.15,
	},
	{
		"id": "travesia", "name": "Travesía del Cañón", "level": 3, "theme": "mixed",
		"desc": "Del bosque al desierto: un montículo que obliga a subir la suspensión y un puente bajo.",
		"length": 10200.0, "amp": 0.7, "freq": 1.0, "phase": 0.0,
		"mounds": [1060.0], "bridges": [8040.0], "grip": 1.4, "pay": 1.8, "rain": 0.25,
	},
	{
		"id": "canon", "name": "Cañón Rojo", "level": 7, "theme": "desert",
		"desc": "Rampas largas y calor. Dos montículos y un puente bajo: hace falta un camión versátil.",
		"length": 10600.0, "amp": 0.9, "freq": 1.0, "phase": 1.7,
		"mounds": [2600.0, 6900.0], "bridges": [4700.0], "grip": 1.3, "pay": 2.6, "rain": 0.05,
	},
	{
		"id": "cantera", "name": "Cantera del Norte", "level": 11, "theme": "forest",
		"desc": "Pistas de tierra con barro y rampas brutales. Solo para camiones con tracción total.",
		"length": 9200.0, "amp": 1.0, "freq": 1.1, "phase": 3.1,
		"mounds": [1700.0, 4300.0, 6600.0], "bridges": [], "grip": 1.05, "pay": 3.4, "rain": 0.45,
		"awd_only": true,
	},
]

static func get_map(id: String) -> Dictionary:
	for m in MAPS:
		if m.id == id:
			return m
	return MAPS[0]

static func unlocked(m: Dictionary, level: int) -> bool:
	return level >= int(m.level)
