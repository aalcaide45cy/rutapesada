class_name WorldArt
extends RefCounted
## Decorado del mundo con sprites (arte generado con Higgsfield, original):
## cielo, montañas y colinas en parallax, terreno texturizado, estaciones, árboles y postes.
## Solo visual: no crea colisiones.

const ART := "res://art/"
const FILTER := CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

# Regiones dentro de las hojas de sprites (px de textura): x0, y0, x1, y1 (y1 = base)
const PINES := [Rect2i(8, 114, 267, 623), Rect2i(288, 5, 254, 733), Rect2i(564, 328, 231, 410), Rect2i(788, 88, 314, 650), Rect2i(1106, 110, 232, 628)]
const TREES := [Rect2i(11, 205, 217, 310), Rect2i(238, 224, 160, 290)]
const BUSHES := [Rect2i(395, 400, 137, 114), Rect2i(543, 422, 107, 91), Rect2i(663, 449, 82, 64)]
const ROCKS := [Rect2i(758, 412, 151, 102), Rect2i(921, 446, 102, 68)]
const FENCE := Rect2i(1037, 378, 220, 137)
const POST := Rect2i(1275, 377, 47, 138)
const CLOUDS := [Rect2i(26, 302, 112, 71), Rect2i(157, 269, 223, 117), Rect2i(395, 200, 260, 192), Rect2i(673, 269, 219, 114), Rect2i(1113, 254, 217, 129)]
# signs.png
const SIGN_STEEP := Rect2i(15, 136, 279, 526)
const SIGN_CURVE := Rect2i(313, 136, 280, 527)
const SIGN_CHEVRON := Rect2i(616, 213, 297, 450)
const SIGN_FUEL := Rect2i(954, 144, 218, 519)
const SIGN_DELINEATOR := Rect2i(1235, 185, 64, 478)
# junk.png
const HAY := Rect2i(9, 344, 382, 128)
const PALLETS := Rect2i(398, 362, 155, 109)
const BARRIERS := Rect2i(558, 368, 342, 103)
const TYRES := Rect2i(904, 354, 168, 118)
const DRUM := Rect2i(1079, 331, 155, 141)
const BARREL := Rect2i(1246, 344, 89, 128)
# ---- Desierto (segundo paisaje, a partir de DESERT_A con fundido hasta DESERT_B)
static var DESERT_A := 4300.0
static var DESERT_B := 5000.0
static var route_seed := 74123        # semilla de la ruta (decorado procedimental)
static var obstacle_xs: Array = []     # centros de montículos y puentes (sin edificios encima)
# cacti.png
const CACTI_TALL := [Rect2i(13, 4, 212, 618), Rect2i(302, 160, 120, 461), Rect2i(450, 312, 179, 309)]
const CACTI_LOW := [Rect2i(662, 481, 140, 140), Rect2i(846, 400, 224, 221), Rect2i(1111, 277, 221, 344)]
# dprops.png
const D_TREES := [Rect2i(20, 2, 192, 321), Rect2i(225, 10, 205, 312)]
const D_ROCKS := [Rect2i(378, 175, 180, 147), Rect2i(591, 245, 137, 77)]
const D_BUSHES := [Rect2i(741, 197, 161, 125), Rect2i(928, 220, 110, 102)]
const D_FENCE := Rect2i(1066, 178, 259, 145)
# drocks.png: arco, chimenea de hadas, risco, bolos
const ROCK_ARCH := Rect2i(9, 127, 350, 326)
const ROCK_HOODOO := Rect2i(392, 1, 139, 451)
const ROCK_OUTCROP := Rect2i(560, 111, 410, 341)
const ROCK_BOULDERS := Rect2i(1006, 143, 322, 310)
# dsigns.png
const DSIGN_COW := Rect2i(1, 0, 278, 581)
const DSIGN_ROCKFALL := Rect2i(287, 1, 276, 580)
const DSIGN_GRADE := Rect2i(574, 1, 276, 581)
const DSIGN_RANCH := Rect2i(861, 2, 483, 579)

## 0 en el bosque, 1 en el desierto.
static func desert_k(x: float) -> float:
	return smoothstep(DESERT_A, DESERT_B, x)

# pole.png (192x674): aisladores en lo alto
const POLE_INSULATORS := [Vector2(21, 10), Vector2(96, 4), Vector2(172, 10)]

## Paisaje del mapa: sustituye texturas del "bosque" por las de nieve, barro o asfalto
## (p. ej. {"road.png": "themes/snow_road.webp"}). Lo rellena main.gd según el mapa.
static var OVERRIDES := {}
const ROAD_SURFACE := {
	"road.png": 0.375, "themes/asphalt_road.webp": 0.375, "themes/snow_road.webp": 0.345, "themes/mud_road.webp": 0.37,
}
## Tinte de árboles, arbustos y piedras sueltas, y proporción de pinos (en nieve hay menos y
## más pálidos; el bosque nevado ya está en el fondo).
static var PROP_TINT := Color.WHITE
static var PINE_CHANCE := 0.55

static func tex(name: String) -> Texture2D:
	return load(ART + OVERRIDES.get(name, name))

static func set_theme(theme: String, road: String) -> void:
	OVERRIDES = {}
	PROP_TINT = Color.WHITE
	PINE_CHANCE = 0.55
	match theme:
		"snow":
			for k in ["road.png:snow_road.webp", "soil.jpg:snow_soil.jpg", "hills.png:snow_hills.webp",
					"forest.png:snow_forest.webp", "far.png:snow_far.webp", "sky.jpg:snow_sky.jpg"]:
				OVERRIDES[k.get_slice(":", 0)] = "themes/" + k.get_slice(":", 1)
			PROP_TINT = Color(0.82, 0.88, 0.98)
			PINE_CHANCE = 0.3
		"mud":
			for k in ["road.png:mud_road.webp", "soil.jpg:mud_soil.jpg", "forest.png:mud_forest.webp"]:
				OVERRIDES[k.get_slice(":", 0)] = "themes/" + k.get_slice(":", 1)
			OVERRIDES["sky.jpg"] = "sky_rain.jpg"
			PROP_TINT = Color(0.78, 0.8, 0.72)
			PINE_CHANCE = 0.2
	if road == "asfalto" and theme in ["forest", "mixed"]:
		OVERRIDES["road.png"] = "themes/asphalt_road.webp"

static func sprite(parent: Node, texture: Texture2D, z: int, region := Rect2i()) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = texture
	s.centered = false
	s.z_index = z
	s.texture_filter = FILTER
	if region.size != Vector2i.ZERO:
		s.region_enabled = true
		s.region_rect = Rect2(region)
	parent.add_child(s)
	return s

## Coloca un sprite de una hoja apoyado por su base en `foot` con altura `height`.
static func prop(parent: Node, sheet: Texture2D, region: Rect2i, foot: Vector2, height: float, z: int, flip := false, tint := Color.WHITE) -> Sprite2D:
	var s := sprite(parent, sheet, z, region)
	var k := height / region.size.y
	s.scale = Vector2(k, k)
	s.flip_h = flip
	s.position = foot - Vector2(region.size.x * k * 0.5, height)
	s.modulate = tint
	return s

# ---------------------------------------------------------------- fondo
static func build_background(main: Node2D) -> void:
	# Cielo fijo en pantalla (detrás de todo)
	var sky_layer := CanvasLayer.new()
	sky_layer.layer = -100
	sky_layer.follow_viewport_enabled = false
	main.add_child(sky_layer)
	var day := _sky_rect(sky_layer, tex("sky.jpg"))
	var dsky := _sky_rect(sky_layer, tex("dsky.jpg"))
	var storm := _sky_rect(sky_layer, tex("sky_rain.jpg"))
	var night := _sky_rect(sky_layer, tex("sky_night.jpg"))
	var tint := SkyTint.new()
	tint.day = day
	tint.dsky = dsky
	tint.storm = storm
	tint.night = night
	tint.main = main
	sky_layer.add_child(tint)
	# Arte de los obstáculos de suspensión (se aplica cuando main.obstacles existe)
	var oa := ObstacleArt.new()
	oa.main = main
	main.add_child(oa)
	# Montañas lejanas y colinas con bosque (se repiten en horizontal)
	tint.clouds = _clouds(main)
	tint.forest = [
		_parallax(main, tex("mtn.png"), 1.079, Vector2(0.12, 0.35), 110.0, -20),
		_parallax(main, tex("far.png"), 0.55, Vector2(0.22, 0.45), 240.0, -19),
		_parallax(main, tex("hills.png"), 0.93, Vector2(0.35, 0.6), 300.0, -18),
		_parallax(main, tex("forest.png"), 0.62, Vector2(0.55, 0.75), 395.0, -16),
	]
	# Desierto: mesetas, cañón y lomas con matorral (se funden según avanza la cámara)
	tint.desert = [
		_parallax(main, tex("dmesa.png"), 1.0, Vector2(0.12, 0.35), 150.0, -20),
		_parallax(main, tex("dcliff.png"), 0.9, Vector2(0.35, 0.6), 300.0, -18),
		_parallax(main, tex("ddune.png"), 0.8, Vector2(0.55, 0.75), 470.0, -16),
	]
	for d in tint.desert:
		d.modulate.a = 0.0

## Nubes sueltas que se desplazan despacio (detrás de las montañas).
static func _clouds(main: Node2D) -> Node2D:
	var t := tex("clouds.png")
	var p := Parallax2D.new()
	p.scroll_scale = Vector2(0.06, 0.2)
	p.autoscroll = Vector2(-9, 0)
	p.repeat_size = Vector2(4200, 0)
	p.repeat_times = 2
	p.z_index = -21
	main.add_child(p)
	var rng := RandomNumberGenerator.new()
	rng.seed = 991
	var x := -2100.0
	while x < 2000.0:
		var reg: Rect2i = CLOUDS[rng.randi() % CLOUDS.size()]
		var w := rng.randf_range(260.0, 520.0)
		var s := sprite(p, t, 0, reg)
		s.scale = Vector2.ONE * (w / reg.size.x)
		s.position = Vector2(x, rng.randf_range(-120.0, 160.0))
		s.modulate = Color(1, 1, 1, rng.randf_range(0.75, 0.95))
		x += w + rng.randf_range(250.0, 650.0)
	return p

static func _sky_rect(layer: CanvasLayer, t: Texture2D) -> TextureRect:
	var r := TextureRect.new()
	r.texture = t
	r.texture_filter = Control.TEXTURE_FILTER_LINEAR
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	layer.add_child(r)
	return r

## El cielo pintado está en su propia capa (no le llega el CanvasModulate del día/noche):
## lo tiñe con el color de cielo que pone WorldEnv y funde con el cielo estrellado de noche.
class SkyTint extends Node:
	const DAY := Color(0.56, 0.76, 0.93)
	var day: TextureRect
	var dsky: TextureRect
	var forest: Array = []
	var desert: Array = []
	var storm: TextureRect
	var night: TextureRect
	var main: Node
	var clouds: Node2D
	func _process(_delta: float) -> void:
		var c := RenderingServer.get_default_clear_color()
		var lum := clampf((c.r + c.g + c.b) / (DAY.r + DAY.g + DAY.b), 0.0, 1.0)
		var tint := Color(clampf(c.r / DAY.r, 0.0, 1.3), clampf(c.g / DAY.g, 0.0, 1.3), clampf(c.b / DAY.b, 0.0, 1.3))
		var day_a := smoothstep(0.15, 0.6, lum)
		day.modulate = Color(tint, day_a)
		# Paisaje: bosque -> desierto según la posición de la cámara
		var b := 0.0
		var cam := get_viewport().get_camera_2d()
		if cam:
			b = WorldArt.desert_k(cam.get_screen_center_position().x)
		dsky.modulate = Color(tint, day_a * b)
		for n in desert:
			n.modulate.a = smoothstep(0.0, 0.6, b)
			n.visible = b > 0.001
		for n in forest:
			n.modulate.a = 1.0 - smoothstep(0.5, 1.0, b)
			n.visible = b < 0.999
		# Cielo de tormenta encima del de día cuando llueve (WorldEnv.rain 0..1)
		var rain := 0.0
		var env = main.get("env") if main else null
		if env:
			rain = env.rain
		storm.modulate = Color(Color.WHITE.lerp(tint, 0.5), clampf(rain * 1.2, 0.0, 1.0) * day_a)
		night.modulate = Color(1, 1, 1, 1.0 - day_a)
		if clouds:
			clouds.modulate.a = (1.0 - clampf(rain * 1.5, 0.0, 1.0)) * day_a

static func _parallax(main: Node2D, t: Texture2D, k: float, scroll: Vector2, top_y: float, z: int) -> Parallax2D:
	var p := Parallax2D.new()
	p.scroll_scale = scroll
	p.repeat_times = 3
	p.z_index = z
	main.add_child(p)
	# Las capas se diseñaron a 2150 px de ancho: otras resoluciones se escalan a ese tamaño
	k *= 2150.0 / t.get_width()
	p.repeat_size = Vector2(t.get_width() * k, 0)
	var s := sprite(p, t, 0)
	s.scale = Vector2(k, k)
	s.position = Vector2(-t.get_width() * k * 0.5, top_y)
	# Relleno por debajo para que nunca se vea el borde inferior
	var fill := ColorRect.new()
	var img := t.get_image()
	fill.color = img.get_pixel(img.get_width() / 2, img.get_height() - 2)
	fill.position = s.position + Vector2(0, t.get_height() * k - 4)
	fill.size = Vector2(t.get_width() * k, 1600)
	p.add_child(fill)
	return p

# ---------------------------------------------------------------- terreno
## pts = polígono de relleno del suelo, top = línea de superficie.
static func dress_terrain(ground: Node2D, pts: PackedVector2Array, top: PackedVector2Array) -> void:
	# Relleno por franjas verticales (un polígono cóncavo de miles de puntos tarda en triangularse)
	var soil := Polygon2D.new()
	var sv := PackedVector2Array()
	var sp: Array = []
	for p in top:
		var j := sv.size()
		sv.append(p)
		sv.append(Vector2(p.x, 2200.0))
		if j >= 2:
			sp.append(PackedInt32Array([j - 2, j, j + 1, j - 1]))
	soil.polygon = sv
	soil.polygons = sp
	soil.texture = tex("soil.jpg")
	soil.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	soil.texture_filter = FILTER
	soil.texture_scale = Vector2(1.4, 1.4)
	soil.color = Color(0.85, 0.82, 0.8)
	ground.add_child(soil)
	# Suelo de roca roja del desierto, encima, fundido por columnas
	var dsoil := Polygon2D.new()
	var dv := PackedVector2Array()
	var dc := PackedColorArray()
	var polys: Array = []
	for p in top:
		if p.x < DESERT_A - 30.0:
			continue
		var c := Color(0.9, 0.86, 0.84, desert_k(p.x))
		var i := dv.size()
		dv.append(p)
		dv.append(Vector2(p.x, 2200.0))
		dc.append(c)
		dc.append(c)
		if i >= 2:
			polys.append(PackedInt32Array([i - 2, i, i + 1, i - 1]))
	dsoil.polygon = dv
	dsoil.polygons = polys
	dsoil.vertex_colors = dc
	dsoil.texture = tex("dsoil.jpg")
	dsoil.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	dsoil.texture_filter = FILTER
	dsoil.texture_scale = Vector2(1.6, 1.6)
	ground.add_child(dsoil)
	# Franja de camino que sigue la superficie: tierra con hierba en el bosque y
	# pista de tierra roja en el desierto, fundidas en la transición.
	var forest_pts := PackedVector2Array()
	var desert_pts := PackedVector2Array()
	for p in top:
		if p.x <= DESERT_B:
			forest_pts.append(p)
		if p.x >= DESERT_A:
			desert_pts.append(p)
	# Línea de apoyo de las ruedas en cada textura (fracción de su altura). Va un poco por debajo del
	# borde superior del firme: en vista lateral la rueda pisa la calzada, no el borde de la hierba.
	var road_tex: String = OVERRIDES.get("road.png", "road.png")
	_road(ground, forest_pts, tex("road.png"), 112.0, ROAD_SURFACE.get(road_tex, 0.37), true)
	_road(ground, desert_pts, tex("droad.png"), 104.0, 0.215, false)

static func _road(ground: Node2D, pts: PackedVector2Array, t: Texture2D, width: float, surface: float, fade_out: bool) -> void:
	var road := Line2D.new()
	road.points = pts
	road.width = width
	road.texture = t
	road.texture_mode = Line2D.LINE_TEXTURE_TILE
	road.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	road.texture_filter = FILTER
	road.joint_mode = Line2D.LINE_JOINT_ROUND
	road.position.y = (0.5 - surface) * width
	# Fundido en el tramo de transición (el degradado va a lo largo de la línea)
	var length := 0.0
	for i in range(1, pts.size()):
		length += pts[i].distance_to(pts[i - 1])
	var blend := (DESERT_B - DESERT_A) * 1.05 / maxf(length, 1.0)
	var g := Gradient.new()
	if fade_out:
		g.set_offset(0, 1.0 - blend)
		g.set_color(0, Color.WHITE)
		g.set_offset(1, 1.0)
		g.set_color(1, Color(1, 1, 1, 0))
	else:
		g.set_offset(0, 0.0)
		g.set_color(0, Color(1, 1, 1, 0))
		g.set_offset(1, blend)
		g.set_color(1, Color.WHITE)
	road.gradient = g
	ground.add_child(road)

## Árboles, arbustos y rocas a lo largo del recorrido. `height_at` = Callable(x) -> y.
static func scatter_props(main: Node2D, height_at: Callable, from_x: float, to_x: float, avoid: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = route_seed
	var pines := tex("pines.png")
	var props := tex("props.png")
	var x := from_x
	while x < to_x:
		x += rng.randf_range(140.0, 420.0)
		var blocked := false
		for r in avoid:
			if x > r.x and x < r.y:
				blocked = true
		if blocked:
			continue
		var gy: float = height_at.call(x)
		var roll := rng.randf()
		if rng.randf() < desert_k(x):
			_desert_prop(main, rng, x, gy, height_at, roll)
			continue
		if roll < PINE_CHANCE:
			var reg: Rect2i = PINES[rng.randi() % PINES.size()]
			var h := rng.randf_range(260.0, 430.0) * reg.size.y / 733.0 + 120.0
			prop(main, pines, reg, Vector2(x, gy + 6), h, -8, rng.randf() < 0.5, Color(0.86, 0.9, 0.88) * PROP_TINT)
		elif roll < PINE_CHANCE + 0.15:
			var reg2: Rect2i = TREES[rng.randi() % TREES.size()]
			prop(main, props, reg2, Vector2(x, gy + 6), rng.randf_range(200.0, 280.0), -8, rng.randf() < 0.5, Color(0.9, 0.92, 0.9) * PROP_TINT)
		# Arbustos y piedras en primer término del arcén (detrás del camión)
		if rng.randf() < 0.6:
			var bx := x + rng.randf_range(-90.0, 90.0)
			var list: Array = BUSHES if rng.randf() < 0.65 else ROCKS
			var reg3: Rect2i = list[rng.randi() % list.size()]
			prop(main, props, reg3, Vector2(bx, height_at.call(bx) + 5), reg3.size.y * rng.randf_range(0.35, 0.55), -4, rng.randf() < 0.5, PROP_TINT)

## Cactus, árboles secos, rocas rojas, salvia y rodadoras.
static func _desert_prop(main: Node2D, rng: RandomNumberGenerator, x: float, gy: float, height_at: Callable, roll: float) -> void:
	var cacti := tex("cacti.png")
	var dprops := tex("dprops.png")
	var tint := Color(0.92, 0.9, 0.88)
	if roll < 0.4:
		var reg: Rect2i = CACTI_TALL[rng.randi() % CACTI_TALL.size()]
		prop(main, cacti, reg, Vector2(x, gy + 6), reg.size.y / 618.0 * rng.randf_range(200.0, 290.0), -8, rng.randf() < 0.5, tint)
	elif roll < 0.6:
		var reg2: Rect2i = D_TREES[rng.randi() % D_TREES.size()]
		prop(main, dprops, reg2, Vector2(x, gy + 6), rng.randf_range(170.0, 240.0), -8, rng.randf() < 0.5, tint)
	elif roll < 0.72:
		var reg3: Rect2i = D_ROCKS[rng.randi() % D_ROCKS.size()]
		prop(main, dprops, reg3, Vector2(x, gy + 8), reg3.size.y * rng.randf_range(0.5, 0.7), -8, rng.randf() < 0.5, tint)
	# Matojos y cactus bajos en el arcén
	if rng.randf() < 0.65:
		var bx := x + rng.randf_range(-90.0, 90.0)
		var r := rng.randf()
		var sheet := dprops
		var reg4: Rect2i
		var h: float
		if r < 0.45:
			reg4 = D_BUSHES[0]
			h = rng.randf_range(38.0, 58.0)
		elif r < 0.6:
			reg4 = D_BUSHES[1]
			h = rng.randf_range(26.0, 36.0)
		elif r < 0.8:
			sheet = cacti
			reg4 = CACTI_LOW[rng.randi() % CACTI_LOW.size()]
			h = reg4.size.y * rng.randf_range(0.2, 0.3)
		else:
			reg4 = D_ROCKS[1]
			h = rng.randf_range(22.0, 34.0)
		prop(main, sheet, reg4, Vector2(bx, height_at.call(bx) + 5), h, -4, rng.randf() < 0.5)

static func marker(main: Node2D, foot: Vector2) -> void:
	prop(main, tex("props.png"), POST, foot + Vector2(0, 4), 70.0, -2)

# ---------------------------------------------------------------- estaciones
## Pórtico de carga: la boca de la tolva queda encima de `chute_x`.
static func loading_station(main: Node2D, chute_x: float, ground_y: float) -> void:
	var t := tex("loadst.png")
	var k := 0.85
	var s := sprite(main, t, -3)
	s.scale = Vector2(k, k)
	s.position = Vector2(chute_x - 846.0 * k, ground_y - 702.0 * k)

## Gasolinera: el surtidor queda en `pump_x`.
static func fuel_station(main: Node2D, pump_x: float, ground_y: float) -> void:
	var t := tex("fuelst.png")
	var k := 0.64
	var s := sprite(main, t, -3)
	s.scale = Vector2(k, k)
	s.position = Vector2(pump_x - 615.0 * k, ground_y - 437.0 * k)

## Zona de descarga (acopio de áridos): explanada libre en el centro, caseta a la
## izquierda y pala cargadora a la derecha, centrada en `center_x`.
static func dump_site(main: Node2D, center_x: float, ground_y: float) -> void:
	var t := tex("dumpst.png")
	var k := 0.9
	var s := sprite(main, t, -3)
	s.scale = Vector2(k, k)
	s.position = Vector2(center_x - t.get_width() * k * 0.5, ground_y - 250.0 * k)

# ---------------------------------------------------------------- recorrido
## Busca dentro de [a, b] el punto más llano (para apoyar edificios).
static func _flattest(height_at: Callable, a: float, b: float, span: float) -> float:
	var best := a
	var best_d := INF
	var x := a
	while x <= b:
		var d := absf(height_at.call(x - span * 0.5) - height_at.call(x + span * 0.5))
		if d < best_d:
			best_d = d
			best = x
		x += 20.0
	return best

## Apoya un sprite de edificio por su punto más bajo del terreno (nunca flota).
static func building(main: Node2D, t: Texture2D, center_x: float, height: float, height_at: Callable, z := -6) -> Rect2:
	var k := height / t.get_height()
	var w := t.get_width() * k
	var foot := -INF
	var x := center_x - w * 0.4
	while x <= center_x + w * 0.4:
		foot = maxf(foot, height_at.call(x))
		x += 10.0
	var s := sprite(main, t, z)
	s.scale = Vector2(k, k)
	s.position = Vector2(center_x - w * 0.5, foot - height + 8.0)
	return Rect2(s.position, Vector2(w, height))

## Granero, casas, postes de la luz con cables, señales y trastos junto a las estaciones.
## Devuelve los tramos [x0, x1] ocupados por edificios, para no poner árboles encima.
static func decorate_route(main: Node2D, height_at: Callable, load_zone: Vector2, fuel_zone: Vector2, pad_zone: Vector2, world_x: Vector2) -> Array:
	var used: Array = []
	var junk := tex("junk.png")
	var signs := tex("signs.png")
	# Granja justo después de la gasolinera y casas en los rellanos de las colinas
	var r := building(main, tex("barn.png" if desert_k(fuel_zone.y + 420.0) < 0.5 else "adobe.png"), fuel_zone.y + 420.0, 300.0 if desert_k(fuel_zone.y + 420.0) < 0.5 else 200.0, height_at)
	used.append(Vector2(r.position.x - 40, r.end.x + 40))
	prop(main, junk, HAY, Vector2(r.end.x + 70, height_at.call(r.end.x + 70) + 4), 48.0, -5)
	# A lo largo de la ruta (procedimental, con la semilla de la ruta): casas, granjas, molinos,
	# cabañas y formaciones de roca en los rellanos, lejos de los obstáculos.
	var rng := RandomNumberGenerator.new()
	rng.seed = route_seed + 911
	for ox in obstacle_xs:
		used.append(Vector2(ox - 700.0, ox + 700.0))
	var rocks := tex("drocks.png")
	var rtint := Color(0.88, 0.85, 0.83)
	var bx := fuel_zone.y + 1400.0
	while bx < pad_zone.x - 1500.0:
		bx += rng.randf_range(2200.0, 5200.0)
		var hx := _flattest(height_at, bx, bx + 1200.0, 480.0)
		var clash := false
		for u in used:
			if hx + 260.0 > u.x and hx - 260.0 < u.y:
				clash = true
		if clash or hx > pad_zone.x - 900.0:
			continue
		var desert := desert_k(hx) > 0.5
		var roll := rng.randf()
		if desert and roll < 0.35:
			var choice: Array = [[ROCK_HOODOO, 330.0], [ROCK_BOULDERS, 190.0], [ROCK_OUTCROP, 250.0], [ROCK_ARCH, 300.0]][rng.randi() % 4]
			var rreg: Rect2i = choice[0]
			var rs := prop(main, rocks, rreg, Vector2(hx, height_at.call(hx) + 14), choice[1], -9, rng.randf() < 0.5, rtint)
			used.append(Vector2(rs.position.x - 20, rs.position.x + rreg.size.x * absf(rs.scale.x) + 20))
			continue
		var t_name: String
		var bh: float
		if desert:
			t_name = ["adobe.png", "adobe.png", "windmill.png", "shack.png"][rng.randi() % 4]
			bh = {"adobe.png": 200.0, "windmill.png": 240.0, "shack.png": 220.0}[t_name]
		else:
			t_name = ["house.png", "house.png", "barn.png", "windmill.png", "shack.png"][rng.randi() % 5]
			bh = {"house.png": 230.0, "barn.png": 300.0, "windmill.png": 240.0, "shack.png": 220.0}[t_name]
		r = building(main, tex(t_name), hx, bh, height_at)
		used.append(Vector2(r.position.x - 40, r.end.x + 40))
		if t_name == "barn.png":
			prop(main, junk, HAY, Vector2(r.end.x + 70, height_at.call(r.end.x + 70) + 4), 48.0, -5)
	r = building(main, tex("shack.png"), pad_zone.y + 600.0, 220.0, height_at)
	used.append(Vector2(r.position.x - 40, r.end.x + 40))
	var dprops := tex("dprops.png")
	prop(main, dprops, D_FENCE, Vector2(r.end.x + 90, height_at.call(r.end.x + 90) + 6), 52.0, -5)
	if DESERT_A > world_x.x and DESERT_A < world_x.y:
		var ra := prop(main, rocks, ROCK_ARCH, Vector2(DESERT_A + 380.0, height_at.call(DESERT_A + 380.0) + 14), 300.0, -9, false, rtint)
		used.append(Vector2(ra.position.x - 20, ra.position.x + ROCK_ARCH.size.x * ra.scale.x + 20))
	# Cartel de rancho a la entrada del desierto
	var dsigns := tex("dsigns.png")
	var rx2 := DESERT_A + 760.0
	if rx2 < world_x.x or rx2 > world_x.y:
		rx2 = load_zone.y + 900.0 if desert_k(load_zone.y) > 0.5 else -99999.0
	var ranch := prop(main, dsigns, DSIGN_RANCH, Vector2(rx2, height_at.call(rx2) + 6), 150.0, -2)
	var lab := Label.new()
	lab.text = "CAÑÓN ROJO"
	lab.add_theme_font_size_override("font_size", 64)
	lab.add_theme_color_override("font_color", Color(0.24, 0.13, 0.06))
	lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lab.position = Vector2(80, 158)
	lab.size = Vector2(320, 140)
	ranch.add_child(lab)
	used.append(Vector2(rx2 - 80, rx2 + 80))
	if rx2 < -9999.0:
		ranch.visible = false

	# Postes de la luz con cables combados
	var pole := tex("pole.png")
	var pk := 250.0 / pole.get_height()
	var prev: Array = []
	var x := fuel_zone.y + 150.0
	while x < world_x.y - 300.0:
		var in_zone: bool = x > pad_zone.x - 200.0 and x < pad_zone.y + 200.0
		if in_zone:
			prev = []
			x += 560.0
			continue
		var foot := Vector2(x, height_at.call(x) - 10.0)
		var ps := sprite(main, pole, -7)
		ps.scale = Vector2(pk, pk)
		ps.position = foot - Vector2(pole.get_width() * pk * 0.5, pole.get_height() * pk)
		var tops: Array = []
		for ins in POLE_INSULATORS:
			tops.append(ps.position + ins * pk)
		if prev.size() == tops.size():
			for i in tops.size():
				_wire(main, prev[i], tops[i], 16.0 + i * 2.0)
		prev = tops
		x += 560.0

	# Señales de tráfico: "pendiente peligrosa" antes de cada subida fuerte y otras sueltas
	var sign_h := 115.0
	prop(main, signs, SIGN_FUEL, Vector2(fuel_zone.x - 120.0, height_at.call(fuel_zone.x - 120.0) + 6), sign_h * SIGN_FUEL.size.y / 526.0, -2)
	var last_steep := -1.0e9
	var last_misc := 0.0
	var sx := fuel_zone.y + 500.0
	while sx < pad_zone.x - 800.0:
		var near_obst := false
		for ox in obstacle_xs:
			if absf(sx - ox) < 900.0:
				near_obst = true
		if not near_obst:
			var climb: float = (height_at.call(sx) - height_at.call(sx + 700.0)) / 700.0
			var dsr := desert_k(sx) > 0.5
			if climb > 0.06 and sx - last_steep > 3500.0:
				if dsr:
					prop(main, dsigns, DSIGN_GRADE, Vector2(sx, height_at.call(sx) + 6), sign_h * 581.0 / 526.0, -2)
				else:
					prop(main, signs, SIGN_STEEP, Vector2(sx, height_at.call(sx) + 6), sign_h * SIGN_STEEP.size.y / 526.0, -2)
				last_steep = sx
				last_misc = sx
			elif sx - last_misc > rng.randf_range(5000.0, 9000.0):
				if dsr:
					var dreg: Rect2i = [DSIGN_COW, DSIGN_ROCKFALL][rng.randi() % 2]
					prop(main, dsigns, dreg, Vector2(sx, height_at.call(sx) + 6), sign_h * 581.0 / 526.0, -2)
				else:
					var reg: Rect2i = [SIGN_CURVE, SIGN_CHEVRON][rng.randi() % 2]
					prop(main, signs, reg, Vector2(sx, height_at.call(sx) + 6), sign_h * reg.size.y / 526.0, -2)
				last_misc = sx
		sx += 200.0
	var dx := 1500.0
	while dx < pad_zone.x - 400.0:
		prop(main, signs, SIGN_DELINEATOR, Vector2(dx, height_at.call(dx) + 6), 58.0, -2)
		dx += 900.0

	# Trastos junto a las estaciones
	var gy: float = height_at.call(load_zone.x - 170.0)
	prop(main, junk, PALLETS, Vector2(load_zone.x - 170.0, gy + 4), 46.0, -2)
	prop(main, junk, DRUM, Vector2(load_zone.x - 230.0, gy + 4), 52.0, -2)
	prop(main, junk, BARREL, Vector2(load_zone.y + 40.0, height_at.call(load_zone.y + 40.0) + 4), 38.0, -2)
	prop(main, junk, TYRES, Vector2(fuel_zone.x - 40.0, height_at.call(fuel_zone.x - 40.0) + 4), 44.0, -2)
	prop(main, junk, BARRIERS, Vector2(pad_zone.x - 120.0, height_at.call(pad_zone.x - 120.0) + 4), 40.0, -2)
	prop(main, junk, BARRIERS, Vector2(pad_zone.y + 140.0, height_at.call(pad_zone.y + 140.0) + 4), 40.0, -2, true)
	return used

static func _wire(main: Node2D, a: Vector2, b: Vector2, sag: float) -> void:
	var l := Line2D.new()
	var pts := PackedVector2Array()
	for i in 13:
		var t := i / 12.0
		pts.append(a.lerp(b, t) + Vector2(0, sag * 4.0 * t * (1.0 - t)))
	l.points = pts
	l.width = 1.6
	l.default_color = Color(0.1, 0.1, 0.1, 0.85)
	l.antialiased = true
	l.z_index = -7
	main.add_child(l)
