class_name Tyres
extends RefCounted
## Firmes y neumáticos. El agarre de cada rueda sale de:
##   firme (asfalto, tierra, arena, nieve, barro) × neumático montado × compuesto (mejora del taller)
##   × agua (lluvia: el asfalto pierde más que la tierra)
## y la resistencia a la rodadura del firme × la del neumático (en barro y arena se hunde).
## Las cadenas solo se montan parado: en nieve dan mucho agarre, limitan a 40 km/h y en asfalto
## agarran menos y se rompen.

const SURFACES := {
	"asfalto": {"name": "Asfalto", "grip": 1.40, "roll": 0.006, "wet": 0.68, "color": Color(0.55, 0.57, 0.6)},
	"tierra": {"name": "Tierra y grava", "grip": 1.15, "roll": 0.012, "wet": 0.80, "color": Color(0.62, 0.5, 0.36)},
	"arena": {"name": "Arena", "grip": 1.00, "roll": 0.020, "wet": 0.95, "color": Color(0.86, 0.66, 0.42)},
	"nieve": {"name": "Nieve y hielo", "grip": 0.64, "roll": 0.016, "wet": 1.0, "color": Color(0.9, 0.94, 1.0)},
	"barro": {"name": "Barro", "grip": 0.72, "roll": 0.040, "wet": 0.85, "color": Color(0.42, 0.32, 0.22)},
}

## k = agarre relativo en cada firme; roll = multiplicador de rodadura en cada firme (una banda
## lisa se hunde y se embota en barro y arena; los tacos ruedan peor en asfalto); price = por eje.
const TYPES := {
	"carretera": {"name": "Carretera", "desc": "Banda lisa: el mejor en asfalto, muy malo en nieve y barro.",
		"k": {"asfalto": 1.0, "tierra": 0.80, "arena": 0.70, "nieve": 0.42, "barro": 0.40},
		"roll": {"asfalto": 1.0, "tierra": 1.05, "arena": 1.35, "nieve": 1.1, "barro": 1.6}, "price": 450},
	"mixto": {"name": "Mixto (M+S)", "desc": "Para obra y pistas: casi tan bueno en asfalto y mucho mejor en tierra.",
		"k": {"asfalto": 0.95, "tierra": 0.95, "arena": 0.85, "nieve": 0.62, "barro": 0.70},
		"roll": {"asfalto": 1.08, "tierra": 1.0, "arena": 1.15, "nieve": 1.0, "barro": 1.25}, "price": 550},
	"todoterreno": {"name": "Todoterreno (tacos)", "desc": "Tacos profundos: imbatible en barro y arena; en asfalto agarra menos y gasta más.",
		"k": {"asfalto": 0.85, "tierra": 1.0, "arena": 1.0, "nieve": 0.70, "barro": 1.0},
		"roll": {"asfalto": 1.25, "tierra": 1.0, "arena": 0.95, "nieve": 1.0, "barro": 0.9}, "price": 750},
	"invierno": {"name": "Invierno", "desc": "Goma blanda con láminas: el único que agarra de verdad en nieve sin cadenas.",
		"k": {"asfalto": 0.90, "tierra": 0.88, "arena": 0.75, "nieve": 1.0, "barro": 0.68},
		"roll": {"asfalto": 1.1, "tierra": 1.05, "arena": 1.2, "nieve": 0.95, "barro": 1.3}, "price": 650},
}
const ORDER := ["carretera", "mixto", "todoterreno", "invierno"]
const CHAINS_K := {"asfalto": 0.82, "tierra": 1.0, "arena": 0.9, "nieve": 1.38, "barro": 1.12}
const CHAINS_KMH := 40.0
const CHAINS_PRICE_AXLE := 300

## Neumático que trae cada camión de fábrica según su clase.
static func default_for(spec: Dictionary) -> String:
	match spec.get("cls", ""):
		"obra": return "todoterreno"
		"especial": return "mixto"
		_: return "carretera"

static func price(spec: Dictionary, type: String) -> int:
	return int(TYPES[type].price) * int(spec.axles)

static func chains_price(spec: Dictionary) -> int:
	var driven := 1
	match spec.drive:
		"6x4", "6x6", "8x4": driven = 2
		"8x8": driven = 3
	return CHAINS_PRICE_AXLE * driven

## Coeficiente de rozamiento de la rueda (unidades de física de Godot).
static func friction(surface: String, type: String, compound_lvl: int, chains: bool, wetness: float) -> float:
	var s: Dictionary = SURFACES.get(surface, SURFACES.asfalto)
	var k: float = TYPES.get(type, TYPES.carretera).k.get(surface, 1.0)
	if chains:
		k = maxf(k * 0.9, 1.0) * CHAINS_K.get(surface, 1.0) if surface == "nieve" else k * CHAINS_K.get(surface, 1.0)
	var wet := lerpf(1.0, float(s.wet), clampf(wetness, 0.0, 1.0))
	return float(s.grip) * k * (1.0 + 0.04 * compound_lvl) * wet

static func roll(surface: String, type: String) -> float:
	return float(SURFACES.get(surface, SURFACES.asfalto).roll) * float(TYPES.get(type, TYPES.carretera).roll.get(surface, 1.0))

## Agarre relativo (0..1+) para enseñarlo en barras: 1.0 = carretera en asfalto seco.
static func rating(surface: String, type: String) -> float:
	return friction(surface, type, 0, false, 0.0) / 1.4

## Desgaste: % del juego de neumáticos que se gasta por km según el firme (duran unos 120 km de asfalto).
const WEAR_KM := {"asfalto": 0.8, "tierra": 1.0, "arena": 1.1, "nieve": 0.7, "barro": 1.3}

static func wear_rate(surface: String) -> float:
	return float(WEAR_KM.get(surface, 1.0))

## Agarre que queda con el neumático gastado: igual hasta el 50 %, y de ahí baja hasta −20 % al 100 %.
static func wear_grip(wear: float) -> float:
	return 1.0 - 0.2 * clampf((wear - 50.0) / 50.0, 0.0, 1.0)
