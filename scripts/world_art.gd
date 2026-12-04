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
# pole.png (192x674): aisladores en lo alto
const POLE_INSULATORS := [Vector2(21, 10), Vector2(96, 4), Vector2(172, 10)]

static func tex(name: String) -> Texture2D:
	return load(ART + name)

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
	var storm := _sky_rect(sky_layer, tex("sky_rain.jpg"))
	var night := _sky_rect(sky_layer, tex("sky_night.jpg"))
	var tint := SkyTint.new()
	tint.day = day
	tint.storm = storm
	tint.night = night
	tint.main = main
	sky_layer.add_child(tint)
	# Montañas lejanas y colinas con bosque (se repiten en horizontal)
	tint.clouds = _clouds(main)
	_parallax(main, tex("mtn.png"), 1.079, Vector2(0.12, 0.35), 110.0, -20)
	_parallax(main, tex("far.png"), 0.55, Vector2(0.22, 0.45), 240.0, -19)
	_parallax(main, tex("hills.png"), 0.93, Vector2(0.35, 0.6), 300.0, -18)
	_parallax(main, tex("forest.png"), 0.62, Vector2(0.55, 0.75), 395.0, -16)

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
		# Cielo de tormenta encima del de día cuando llueve (WorldEnv.rain 0..1)
		var rain := 0.0
		var env = main.get("env") if main else null
		if env:
			rain = env.rain
		storm.modulate = Color(Color.WHITE.lerp(tint, 0.5), clampf(rain * 1.2, 0.0, 1.0) * day_a)
		night.modulate = Color(1, 1, 1, 1.0 - day_a)
		if clouds:
			clouds.modulate.a = (1.0 - clampf(rain * 1.5, 0.0, 1.0)) * day_a

static func _parallax(main: Node2D, t: Texture2D, k: float, scroll: Vector2, top_y: float, z: int) -> void:
	var p := Parallax2D.new()
	p.scroll_scale = scroll
	p.repeat_size = Vector2(t.get_width() * k, 0)
	p.repeat_times = 3
	p.z_index = z
	main.add_child(p)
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

# ---------------------------------------------------------------- terreno
## pts = polígono de relleno del suelo, top = línea de superficie.
static func dress_terrain(ground: Node2D, pts: PackedVector2Array, top: PackedVector2Array) -> void:
	var soil := Polygon2D.new()
	soil.polygon = pts
	soil.texture = tex("soil.jpg")
	soil.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	soil.texture_filter = FILTER
	soil.texture_scale = Vector2(1.4, 1.4)
	soil.color = Color(0.85, 0.82, 0.8)
	ground.add_child(soil)
	# Franja de camino de tierra + hierba que sigue la superficie
	var t := tex("road.png")
	var road := Line2D.new()
	road.points = top
	road.width = 112.0
	road.texture = t
	road.texture_mode = Line2D.LINE_TEXTURE_TILE
	road.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	road.texture_filter = FILTER
	road.joint_mode = Line2D.LINE_JOINT_ROUND
	# En la textura la superficie del camino está al 30% de la altura (encima, hierba)
	road.position.y = (0.5 - 0.30) * road.width
	ground.add_child(road)

## Árboles, arbustos y rocas a lo largo del recorrido. `height_at` = Callable(x) -> y.
static func scatter_props(main: Node2D, height_at: Callable, from_x: float, to_x: float, avoid: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 74123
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
		if roll < 0.55:
			var reg: Rect2i = PINES[rng.randi() % PINES.size()]
			var h := rng.randf_range(260.0, 430.0) * reg.size.y / 733.0 + 120.0
			prop(main, pines, reg, Vector2(x, gy + 6), h, -8, rng.randf() < 0.5, Color(0.86, 0.9, 0.88))
		elif roll < 0.7:
			var reg2: Rect2i = TREES[rng.randi() % TREES.size()]
			prop(main, props, reg2, Vector2(x, gy + 6), rng.randf_range(200.0, 280.0), -8, rng.randf() < 0.5, Color(0.9, 0.92, 0.9))
		# Arbustos y piedras en primer término del arcén (detrás del camión)
		if rng.randf() < 0.6:
			var bx := x + rng.randf_range(-90.0, 90.0)
			var list: Array = BUSHES if rng.randf() < 0.65 else ROCKS
			var reg3: Rect2i = list[rng.randi() % list.size()]
			prop(main, props, reg3, Vector2(bx, height_at.call(bx) + 5), reg3.size.y * rng.randf_range(0.35, 0.55), -4, rng.randf() < 0.5)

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
	var r := building(main, tex("barn.png"), fuel_zone.y + 420.0, 300.0, height_at)
	used.append(Vector2(r.position.x - 40, r.end.x + 40))
	prop(main, junk, HAY, Vector2(r.end.x + 70, height_at.call(r.end.x + 70) + 4), 48.0, -5)
	for range_x in [Vector2(2600, 4200), Vector2(5200, 7000)]:
		var hx := _flattest(height_at, range_x.x, range_x.y, 480.0)
		r = building(main, tex("house.png"), hx, 230.0, height_at)
		used.append(Vector2(r.position.x - 40, r.end.x + 40))
	r = building(main, tex("house.png"), pad_zone.y + 600.0, 230.0, height_at)
	used.append(Vector2(r.position.x - 40, r.end.x + 40))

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

	# Señales de tráfico
	var sign_h := 115.0
	for d in [[1250.0, SIGN_STEEP], [3350.0, SIGN_CURVE], [4900.0, SIGN_STEEP], [6400.0, SIGN_CHEVRON], [fuel_zone.x - 120.0, SIGN_FUEL]]:
		var sx: float = d[0]
		var reg: Rect2i = d[1]
		prop(main, signs, reg, Vector2(sx, height_at.call(sx) + 6), sign_h * reg.size.y / 526.0, -2)
	var dx := 1500.0
	while dx < 7800.0:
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
