class_name TruckLights
extends RefCounted
## Luces del camión y del remolque. Las posiciones están en coordenadas locales de cada cuerpo,
## agrupadas aquí arriba para ajustarlas fácilmente si cambia el dibujo del camión.
## Las del remolque solo se encienden si está enganchado (conexión eléctrica).

const TRUCK := {
	"head": Vector2(140, 1),
	"front_ind": Vector2(133, 11),
	"markers": [Vector2(49, -57), Vector2(56, -58), Vector2(62, -57)],
	"rear_ind": Vector2(-104, 27),
	"reverse": Vector2(-110, 20),
	"beacon": Vector2(-7, -84),
}
const TRAILER := {
	# Sobre el piloto dibujado en tframe.png (trasera del chasis) y el paragolpes
	"rear_red": Vector2(-121, 2),
	"rear_ind": Vector2(-121, -5),
	"reverse": Vector2(-114, 11),
	"markers": [Vector2(-72, -3), Vector2(-13, -3), Vector2(47, -3), Vector2(100, -3)],
}
const AMBER := Color(1.0, 0.62, 0.1)
const RED := Color(1.0, 0.12, 0.08)
const WHITE := Color(1.0, 0.97, 0.88)

var lamps := {}        # nombre -> Array[Polygon2D]
var glows := {}        # nombre -> Array[PointLight2D]
var beam: PointLight2D
var beam_far: PointLight2D
var beacon_light: PointLight2D
var _tex: GradientTexture2D

func _radial() -> GradientTexture2D:
	if _tex:
		return _tex
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	_tex = GradientTexture2D.new()
	_tex.gradient = g
	_tex.fill = GradientTexture2D.FILL_RADIAL
	_tex.fill_from = Vector2(0.5, 0.5)
	_tex.fill_to = Vector2(1.0, 0.5)
	_tex.width = 128
	_tex.height = 128
	return _tex

func _lamp(body: Node2D, key: String, pos: Vector2, size: Vector2, glow_col: Color, glow_scale := 0.6) -> void:
	var p := Util.add_poly(body, Util.rect_points(size, pos), _off_color(key, glow_col), 4)
	if not lamps.has(key):
		lamps[key] = []
		glows[key] = []
	lamps[key].append(p)
	var l := PointLight2D.new()
	l.texture = _radial()
	l.texture_scale = glow_scale
	l.color = glow_col
	l.energy = 0.0
	l.position = pos
	body.add_child(l)
	glows[key].append(l)

var TRUCK_POS := TRUCK
## Camiones de la flota: el dibujo ya trae sus pilotos, así que apagadas las lámparas no se ven
## (solo se encienden encima). Si no, quedan cuadros marrones flotando sobre la cabina.
var hide_off := false

func _off_color(key: String, c: Color) -> Color:
	return Color(c, 0.0) if hide_off and not key.begins_with("t_") else c.darkened(0.6)

func build(chassis: RigidBody2D, trailer_frame: RigidBody2D, truck_pos: Dictionary = {}) -> void:
	if not truck_pos.is_empty():
		TRUCK_POS = truck_pos
		hide_off = true
	_lamp(chassis, "head", TRUCK_POS.head, Vector2(6, 9), WHITE, 0.5)
	_lamp(chassis, "front_ind", TRUCK_POS.front_ind, Vector2(5, 6), AMBER, 0.45)
	for m in TRUCK_POS.markers:
		_lamp(chassis, "marker_cab", m, Vector2(6, 4), AMBER, 0.25)
	_lamp(chassis, "rear_ind", TRUCK_POS.rear_ind, Vector2(6, 5), AMBER, 0.45)
	_lamp(chassis, "reverse", TRUCK_POS.reverse, Vector2(6, 5), WHITE, 0.6)
	_lamp(chassis, "beacon", TRUCK_POS.beacon, Vector2(12, 8), AMBER, 0.2)
	_lamp(trailer_frame, "t_rear_red", TRAILER.rear_red, Vector2(6, 7), RED, 0.5)
	_lamp(trailer_frame, "t_rear_ind", TRAILER.rear_ind, Vector2(6, 5), AMBER, 0.45)
	_lamp(trailer_frame, "t_reverse", TRAILER.reverse, Vector2(6, 5), WHITE, 0.6)
	for m in TRAILER.markers:
		_lamp(trailer_frame, "t_marker", m, Vector2(5, 4), AMBER, 0.22)
	# Haz de los faros (cruce y largas)
	beam = PointLight2D.new()
	beam.texture = _radial()
	beam.position = TRUCK_POS.head + Vector2(230, 40)
	beam.scale = Vector2(3.6, 1.1)
	beam.color = Color(1.0, 0.96, 0.85)
	beam.energy = 0.0
	chassis.add_child(beam)
	beam_far = PointLight2D.new()
	beam_far.texture = _radial()
	beam_far.position = TRUCK_POS.head + Vector2(520, 10)
	beam_far.scale = Vector2(6.5, 1.6)
	beam_far.color = Color(0.95, 0.97, 1.0)
	beam_far.energy = 0.0
	chassis.add_child(beam_far)
	beacon_light = PointLight2D.new()
	beacon_light.texture = _radial()
	beacon_light.position = TRUCK_POS.beacon
	beacon_light.texture_scale = 2.6
	beacon_light.color = AMBER
	beacon_light.energy = 0.0
	chassis.add_child(beacon_light)

func _lamp_set(key: String, on: bool, energy := 1.0) -> void:
	if not lamps.has(key):
		return
	for p in lamps[key]:
		p.color = glows[key][0].color if on else _off_color(key, glows[key][0].color)
	for l in glows[key]:
		l.energy = energy if on else 0.0

## dark = es de noche (las luces iluminan más).
func update(sys: TruckSystems, truck: Truck, hitched: bool, dark: bool, t: float) -> void:
	var pos_on := sys.lights_mode >= 1
	var dipped := sys.lights_mode == 2
	var glow := 1.2 if dark else 0.5
	_lamp_set("head", dipped or pos_on, glow * (1.4 if dipped else 0.4))
	_lamp_set("marker_cab", pos_on, glow)
	var left := sys.blink_on and (sys.indicator == -1 or sys.hazards)
	var right := sys.blink_on and (sys.indicator == 1 or sys.hazards)
	# En vista lateral se ve un solo lado: el intermitente encendido es el izquierdo o el derecho,
	# aquí ambos lados comparten piloto visible.
	var ind := left or right
	_lamp_set("front_ind", ind, glow * 1.2)
	_lamp_set("rear_ind", ind, glow * 1.2)
	_lamp_set("reverse", truck.reversing and truck.engine_running, glow * 1.3)
	var b_on := sys.beacon and fmod(t, 0.7) < 0.35
	_lamp_set("beacon", b_on, 1.0)
	beacon_light.energy = (1.3 if dark else 0.6) if b_on else 0.0
	beam.energy = (1.1 if dark else 0.15) if dipped else 0.0
	beam_far.energy = (1.0 if dark else 0.1) if (dipped and sys.high_beam) else 0.0
	# Remolque (solo con la conexión eléctrica del enganche)
	var tail_on := hitched and (pos_on or truck.braking)
	_lamp_set("t_rear_red", tail_on, glow * (1.5 if truck.braking else 0.6))
	_lamp_set("t_rear_ind", hitched and ind, glow * 1.2)
	_lamp_set("t_reverse", hitched and truck.reversing and truck.engine_running, glow * 1.3)
	_lamp_set("t_marker", hitched and pos_on, glow)
