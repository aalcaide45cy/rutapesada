class_name TruckLights
extends RefCounted
## Luces del camión y del remolque. Cada lámpara es un cristal pequeño (con su color apagado o
## encendido) y un halo corto y apretado; nada de bolas de luz. Los faros proyectan un haz en cono
## que baja hasta la carretera y deja una mancha de luz en el asfalto; las largas, un haz más largo
## y alto. El rotativo destella girando sobre el techo. Las posiciones salen del dibujo de cada
## camión (VehicleArt.skin_truck_spec); las del remolque, del dibujo de su chasis.
## Las del remolque solo se encienden si está enganchado (conexión eléctrica).

const TRUCK := {
	"head": Vector2(140, 1),
	"front_ind": Vector2(135, 8),
	"markers": [Vector2(49, -57), Vector2(56, -58), Vector2(62, -57)],
	"rear_ind": Vector2(-123, -7),
	"tail": Vector2(-124, -2),
	"reverse": Vector2(-123, 3),
	"beacon": Vector2(-7, -84),
}
const TRAILER := {
	# Sobre el piloto dibujado en tframe.png (trasera del chasis) y el paragolpes
	"rear_red": Vector2(-121, 2),
	"rear_ind": Vector2(-121, -5),
	"reverse": Vector2(-114, 11),
	"markers": [Vector2(-72, -3), Vector2(-13, -3), Vector2(47, -3), Vector2(100, -3)],
}
const AMBER := Color(1.0, 0.6, 0.08)
const RED := Color(1.0, 0.1, 0.06)
const WHITE := Color(1.0, 0.96, 0.86)
const BEAM_COL := Color(1.0, 0.94, 0.8)

## Los brillos (halos, haces, manchas) son sprites aditivos en una capa propia que sigue a la cámara:
## así no los oscurece la luz de la noche (CanvasModulate) y no dependen del límite de luces 2D del
## renderizador de compatibilidad (con más de ~15 luces por objeto, las últimas no se pintaban).
var lamps := {}        # nombre -> Array[Polygon2D] (cristales)
var glows := {}        # nombre -> Array[Sprite2D] (halos cortos)
var beam: Sprite2D               # cruce: cono hacia el suelo
var beam_far: Sprite2D           # largas
var pool: Sprite2D               # mancha de luz en la carretera
var flare: Sprite2D              # destello horizontal del faro
var beacon_light: Sprite2D       # brillo del rotativo sobre el techo
var beacon_flare: Sprite2D
var tail_glow: Sprite2D          # reflejo rojo de los pilotos traseros en el suelo
var fx_layer: CanvasLayer
var _add_mat: CanvasItemMaterial
var TRUCK_POS := TRUCK
var hide_off := false            # camiones con dibujo: el cristal apagado no se pinta (ya está en el dibujo)

static var _tex_cache := {}

# ---------------------------------------------------------------- texturas
## Halo apretado: casi todo el brillo en el centro, se apaga enseguida.
static func _halo_tex() -> Texture2D:
	if _tex_cache.has("halo"):
		return _tex_cache.halo
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.12, 0.35, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.75), Color(1, 1, 1, 0.18), Color(1, 1, 1, 0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 64
	t.height = 64
	_tex_cache.halo = t
	return t

## Cono de faro: nace en el borde izquierdo (centro vertical) y se abre hacia la derecha.
## spread = semiapertura al final (fracción de la altura), con borde suave y caída con la distancia.
static func _cone_tex(key: String, spread: float, falloff: float) -> Texture2D:
	if _tex_cache.has(key):
		return _tex_cache[key]
	var w := 256
	var h := 96
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for x in w:
		var u := float(x) / float(w - 1)
		var half := lerpf(0.035, spread, sqrt(u))
		var along := pow(1.0 - u, falloff) * smoothstep(0.0, 0.06, u)
		for y in h:
			var v := absf((float(y) + 0.5) / float(h) - 0.5) * 2.0
			var across := 1.0 - smoothstep(half * 0.55, half, v)
			# El centro del haz brilla un poco más (se ve el "chorro" de luz)
			var core := 1.0 + 0.6 * (1.0 - smoothstep(0.0, half * 0.5, v))
			var a := clampf(along * across * core * 0.62, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	var t := ImageTexture.create_from_image(img)
	_tex_cache[key] = t
	return t

## Mancha alargada en el suelo (elipse muy aplastada, borde suave).
static func _pool_tex() -> Texture2D:
	if _tex_cache.has("pool"):
		return _tex_cache.pool
	var w := 256
	var h := 48
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for x in w:
		for y in h:
			var dx := (float(x) / float(w - 1) - 0.42) / 0.58
			var dy := ((float(y) + 0.5) / float(h) - 0.5) * 2.0
			var d := sqrt(dx * dx + dy * dy)
			img.set_pixel(x, y, Color(1, 1, 1, clampf(1.0 - smoothstep(0.25, 1.0, d), 0.0, 1.0) * 0.8))
	var t := ImageTexture.create_from_image(img)
	_tex_cache.pool = t
	return t

## Destello alargado (faro y rotativo).
static func _streak_tex() -> Texture2D:
	if _tex_cache.has("streak"):
		return _tex_cache.streak
	var w := 128
	var h := 16
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for x in w:
		for y in h:
			var dx := absf(float(x) / float(w - 1) - 0.5) * 2.0
			var dy := absf((float(y) + 0.5) / float(h) - 0.5) * 2.0
			var a := pow(1.0 - dx, 2.2) * (1.0 - smoothstep(0.0, 1.0, dy))
			img.set_pixel(x, y, Color(1, 1, 1, a))
	var t := ImageTexture.create_from_image(img)
	_tex_cache.streak = t
	return t

# ---------------------------------------------------------------- montaje
func _light(body: Node2D, tex: Texture2D, pos: Vector2, col: Color, scale := 1.0, rot := 0.0) -> Sprite2D:
	if fx_layer == null:
		fx_layer = CanvasLayer.new()
		fx_layer.layer = 1                     # encima del mundo, debajo del parabrisas y del cuadro
		fx_layer.follow_viewport_enabled = true
		body.get_parent().add_child(fx_layer)
		_add_mat = CanvasItemMaterial.new()
		_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	var sp := Sprite2D.new()
	sp.texture = tex
	sp.material = _add_mat
	sp.scale = Vector2(scale, scale)
	sp.self_modulate = Color(col, 0.0)
	sp.visible = false
	fx_layer.add_child(sp)
	var rt := RemoteTransform2D.new()
	rt.position = pos
	rt.rotation = rot
	rt.update_scale = false
	body.add_child(rt)
	rt.remote_path = rt.get_path_to(sp)
	return sp

## Intensidad de un brillo (0 = apagado).
static func _e(sp: Sprite2D, v: float) -> void:
	sp.self_modulate.a = clampf(v, 0.0, 1.0)
	sp.visible = v > 0.01

## Cristal: rectángulo redondeado pequeño + halo corto. radius = tamaño del halo (px).
func _lamp(body: Node2D, key: String, pos: Vector2, size: Vector2, col: Color, radius := 9.0) -> void:
	var p := Polygon2D.new()
	p.polygon = _rounded(size, pos)
	p.color = _off_color(key, col)
	p.z_index = 4
	body.add_child(p)
	if not lamps.has(key):
		lamps[key] = []
		glows[key] = []
	lamps[key].append(p)
	glows[key].append(_light(body, _halo_tex(), pos, col, radius / 32.0))

static func _rounded(size: Vector2, c: Vector2) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var r := minf(size.x, size.y) * 0.35
	var hx := size.x * 0.5 - r
	var hy := size.y * 0.5 - r
	for q in 4:
		var cx := hx if q == 0 or q == 3 else -hx
		var cy := hy if q < 2 else -hy
		for i in 4:
			var ang := (q * 90.0 + i * 30.0) * PI / 180.0
			pts.append(c + Vector2(cx + cos(ang) * r, cy + sin(ang) * r))
	return pts

func _off_color(key: String, c: Color) -> Color:
	return Color(c, 0.0) if hide_off and not key.begins_with("t_") else c.darkened(0.65)

func build(chassis: RigidBody2D, trailer_frame: RigidBody2D, truck_pos: Dictionary = {}) -> void:
	if not truck_pos.is_empty():
		TRUCK_POS = TRUCK.duplicate()
		TRUCK_POS.merge(truck_pos, true)
		hide_off = true
	var P := TRUCK_POS
	_lamp(chassis, "head", P.head, Vector2(4, 7), WHITE, 9.0)
	_lamp(chassis, "front_ind", P.front_ind, Vector2(3, 4), AMBER, 7.0)
	for m in P.markers:
		_lamp(chassis, "marker_cab", m, Vector2(4, 3), AMBER, 4.5)
	_lamp(chassis, "tail", P.get("tail", P.rear_ind), Vector2(4, 5), RED, 7.0)
	_lamp(chassis, "rear_ind", P.rear_ind, Vector2(4, 3), AMBER, 6.0)
	_lamp(chassis, "reverse", P.reverse, Vector2(4, 3), WHITE, 7.0)
	_lamp(chassis, "beacon", P.beacon, Vector2(8, 5), AMBER, 5.0)
	_lamp(trailer_frame, "t_rear_red", TRAILER.rear_red, Vector2(5, 6), RED, 8.0)
	_lamp(trailer_frame, "t_rear_ind", TRAILER.rear_ind, Vector2(5, 4), AMBER, 6.0)
	_lamp(trailer_frame, "t_reverse", TRAILER.reverse, Vector2(5, 4), WHITE, 7.0)
	for m in TRAILER.markers:
		_lamp(trailer_frame, "t_marker", m, Vector2(4, 3), AMBER, 4.0)
	# Haz de cruce: cono que sale del faro y baja hasta la calzada (el suelo está ~60 px por debajo)
	beam = _light(chassis, _cone_tex("dip", 0.42, 1.3), P.head, BEAM_COL, 1.0, deg_to_rad(8.0))
	beam.offset = Vector2(128, 0)         # el vértice del cono queda en el faro
	beam.scale = Vector2(1.9, 1.15)
	# Largas: más largo, más estrecho y casi horizontal
	beam_far = _light(chassis, _cone_tex("far", 0.3, 1.0), P.head, Color(0.95, 0.97, 1.0), 1.0, deg_to_rad(2.5))
	beam_far.offset = Vector2(128, 0)
	beam_far.scale = Vector2(3.6, 1.2)
	# Mancha en el asfalto delante del camión
	var ground_y := 60.0                 # la calzada queda ~62 px por debajo del origen del chasis
	pool = _light(chassis, _pool_tex(), Vector2(P.head.x + 300.0, ground_y), BEAM_COL, 1.0)
	pool.scale = Vector2(1.5, 0.6)
	flare = _light(chassis, _streak_tex(), P.head + Vector2(2, 0), WHITE, 1.0)
	flare.scale = Vector2(0.55, 0.7)
	beacon_light = _light(chassis, _halo_tex(), P.beacon, AMBER, 2.2)
	beacon_flare = _light(chassis, _streak_tex(), P.beacon, AMBER, 1.0)
	beacon_flare.scale = Vector2(0.9, 0.6)
	tail_glow = _light(trailer_frame, _pool_tex(), TRAILER.rear_red + Vector2(-62, 46), RED, 1.0)
	tail_glow.scale = Vector2(-0.45, 0.3)

func _lamp_set(key: String, on: bool, energy := 1.0) -> void:
	if not lamps.has(key):
		return
	var col: Color = Color(glows[key][0].self_modulate, 1.0)
	for p in lamps[key]:
		p.color = col.lightened(0.35) if on else _off_color(key, col)
	for l in glows[key]:
		_e(l, energy if on else 0.0)

## dark = es de noche (las luces iluminan más).
func update(sys: TruckSystems, truck: Truck, hitched: bool, dark: bool, t: float) -> void:
	var pos_on := sys.lights_mode >= 1
	var dipped := sys.lights_mode == 2
	var high := dipped and sys.high_beam
	var k := 0.55 if dark else 0.3
	_lamp_set("head", pos_on, k * (1.6 if dipped else 0.55))
	_lamp_set("marker_cab", pos_on, k * 1.1)
	var ind := sys.blink_on and (sys.indicator != 0 or sys.hazards)
	_lamp_set("front_ind", ind, k * 1.5)
	_lamp_set("rear_ind", ind, k * 1.5)
	var rev := truck.reversing and truck.engine_running
	_lamp_set("reverse", rev, k * 1.4)
	_lamp_set("tail", pos_on or truck.braking, k * (1.8 if truck.braking else 0.8))
	for bl in truck.brake_lights:
		bl.visible = false            # el piloto de la tractora lo lleva la lámpara "tail"
	# Rotativo: destello corto cada vuelta (0,6 s) y el reflejo barre a un lado y a otro
	var ph := fmod(t / 0.6, 1.0)
	var flash := pow(maxf(0.0, cos(ph * TAU)), 6.0) if sys.beacon else 0.0
	_lamp_set("beacon", sys.beacon, 0.4 + 1.4 * flash)
	_e(beacon_light, flash * (0.8 if dark else 0.45))
	_e(beacon_flare, flash * (0.9 if dark else 0.6))
	beacon_flare.scale.x = 0.9 * (0.3 + 0.7 * absf(sin(ph * TAU)))
	# Faros
	_e(beam, (0.42 if dark else 0.06) if dipped else 0.0)
	_e(beam_far, (0.34 if dark else 0.04) if high else 0.0)
	_e(pool, ((0.5 if dark else 0.05) * (1.25 if high else 1.0)) if dipped else 0.0)
	pool.scale = Vector2(2.1 if high else 1.5, 0.6)
	_e(flare, ((0.7 if dark else 0.3) * (1.3 if high else 1.0)) if dipped else 0.0)
	# Remolque (solo con la conexión eléctrica del enganche)
	var tail_on := hitched and (pos_on or truck.braking)
	_lamp_set("t_rear_red", tail_on, k * (2.0 if truck.braking else 0.9))
	_e(tail_glow, ((0.5 if truck.braking else 0.22) * (1.0 if dark else 0.0)) if tail_on else 0.0)
	_lamp_set("t_rear_ind", hitched and ind, k * 1.5)
	_lamp_set("t_reverse", hitched and rev, k * 1.4)
	_lamp_set("t_marker", hitched and pos_on, k * 1.0)
