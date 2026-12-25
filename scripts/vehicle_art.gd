class_name VehicleArt
extends Node
## "Piel" de sprites para el camión y el remolque.
## No toca la física: oculta los Polygon2D de truck.gd / trailer.gd / truck_art.gd y
## cuelga Sprite2D de los mismos RigidBody2D, alineando los pasos de rueda con los ejes.

const ART := "res://art/"
const FILTER := CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

# Orden de dibujo (z absoluto)
const Z_WHEEL := 1
const Z_CAB := 2
const Z_TRAILER_FRAME := 3
const Z_BED_BACK := 4
const Z_CRATE := 5
const Z_BED_FRONT := 6

## Datos medidos sobre cada textura de tractora (px de la textura de 1024 de ancho):
## centro X del paso de rueda trasero y delantero, Y de la parte alta del paso trasero,
## boca del tubo de escape y piloto trasero.
const CABS := {
	"red": {"tex": "cab_red.png", "rear": 137.65, "front": 835.7, "apex": 459.0, "stack": Vector2(527, 14), "tail": Vector2(12, 438)},
	"blue": {"tex": "cab_blue.png", "rear": 143.5, "front": 842.9, "apex": 467.2, "stack": Vector2(517, 14), "tail": Vector2(10, 450)},
}
const CAB_APEX_Y := 25.0          # Y local del chasis donde queda lo alto del paso de rueda

# Chasis de remolque (tframe.png, 1024x248): pasos de rueda y parte alta del paso
const TF_ARCH := [167.6, 335.2]
const TF_APEX := 151.6
## Las ruedas del remolque quedan con el centro en y≈29,5 (radio 22): lo alto del paso de rueda va justo
## encima de la rueda. (Con 25 las ruedas quedaban metidas en el chasis y las patas llegaban al suelo.)
const TF_APEX_Y := 6.5

static var cab_skin := "red"

static func tex(name: String) -> Texture2D:
	return load(ART + name)

static func sprite(parent: Node, texture: Texture2D, z: int) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = texture
	s.centered = false
	s.z_index = z
	s.z_as_relative = false
	s.texture_filter = FILTER
	parent.add_child(s)
	return s

## Oculta el dibujo de polígonos. Respeta las luces (Polygon2D con z_index >= 4,
## de truck_lights.gd) y cualquier nodo que no sea Polygon2D/Line2D.
static func hide_shapes(node: Node, keep: Array = []) -> void:
	for c in node.get_children():
		if (c is Polygon2D or c is Line2D) and not keep.has(c) and c.z_index < 4:
			c.visible = false

## Bocanada de humo suave (círculo difuminado) para las partículas del escape.
static func smoke_texture() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.9))
	g.set_color(1, Color(1, 1, 1, 0.0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.5, 0.0)
	t.width = 64
	t.height = 64
	return t

static func skin_wheel(w: RigidBody2D) -> void:
	hide_shapes(w)
	var r := 24.0
	for c in w.get_children():
		if c is CollisionShape2D and c.shape is CircleShape2D:
			r = c.shape.radius
	var s := sprite(w, tex("wheel.png"), Z_WHEEL)
	s.centered = true
	s.scale = Vector2.ONE * (2.0 * r / s.texture.get_width())

# ---------------------------------------------------------------- camión
static func skin_truck(truck: Truck, skin := "") -> void:
	if skin == "":
		skin = cab_skin
	var d: Dictionary = CABS[skin]
	var c := truck.chassis
	hide_shapes(c)
	var s := sprite(c, tex(d.tex), Z_CAB)
	var k: float = (Truck.WHEEL_X[1] - Truck.WHEEL_X[0]) / (d.front - d.rear)
	s.scale = Vector2(k, k)
	s.position = Vector2(Truck.WHEEL_X[0] - d.rear * k, CAB_APEX_Y - d.apex * k)
	var to_local := func(p: Vector2) -> Vector2: return s.position + p * k
	# Humo saliendo de la boca del escape dibujado
	truck.exhaust.position = to_local.call(d.stack)
	truck.exhaust.texture = smoke_texture()
	truck.exhaust.scale_amount_min = 0.35
	truck.exhaust.scale_amount_max = 0.6
	# Piloto de freno: un brillo sobre el piloto del sprite (truck.gd sigue cambiando su color)
	for bl in truck.brake_lights:
		bl.polygon = Util.circle_points(4.5, 12, to_local.call(d.tail))
		bl.z_index = Z_CAB + 1
		bl.z_as_relative = false
	for w in truck.wheels:
		skin_wheel(w)
	var helper := VehicleArt.new()
	helper.name = "VehicleArtHelper"
	helper.set_meta("truck", truck)
	truck.add_child(helper)

## Camión de la flota (TruckDB): sprite sin ruedas, una rueda dibujada por paso de rueda.
## Las ruedas físicas son dos (centro del grupo trasero y del delantero); las dibujadas siguen
## su giro y su recorrido de suspensión. Devuelve las posiciones de las luces en local del chasis.
static func skin_truck_spec(truck: Truck, spec: Dictionary) -> Dictionary:
	var a: Dictionary = spec.art
	var k := TruckDB.scale_of(spec)
	var c := truck.chassis
	hide_shapes(c)
	var s := sprite(c, TruckDB.texture(spec), Z_CAB)
	s.scale = Vector2(k, k)
	s.position = Vector2(truck.visual_rear_x - a.rear * k, TruckDB.ARCH_CY_GAME - a.cy * k)
	var to_local := func(p: Vector2) -> Vector2: return s.position + p * k
	# Humo: boca de la chimenea; si no tiene (escape bajo), sale por debajo detrás de la cabina
	var st = a.get("stack")
	truck.exhaust.position = to_local.call(Vector2(st[0], st[1])) if st != null else to_local.call(Vector2(a.front - a.r * 2.6, a.cy - a.r * 0.6))
	if st == null:
		truck.exhaust.direction = Vector2(-1, 0.2)
	truck.exhaust.texture = smoke_texture()
	truck.exhaust.scale_amount_min = 0.35
	truck.exhaust.scale_amount_max = 0.6
	# Piloto trasero: en la trasera del bastidor, a la altura del paso de rueda (no flotando en el aire)
	var tail: Vector2 = to_local.call(Vector2(a.xl + 8, a.cy - a.r * 0.55))
	for bl in truck.brake_lights:
		bl.polygon = Util.circle_points(4.5, 12, tail)
		bl.z_index = Z_CAB + 1
		bl.z_as_relative = false
	# Ruedas: ocultar las físicas y dibujar una por paso de rueda
	var wtex := tex("wheel.png")
	var visual: Array = []
	for w in truck.wheels:
		hide_shapes(w)
	var nfront := 2 if spec.axles == 4 else 1
	for i in a.arches.size():
		var ws := sprite(c, wtex, Z_WHEEL)
		ws.centered = true
		ws.scale = Vector2.ONE * (2.0 * TruckDB.ARCH_R_GAME * TruckDB.WHEEL_FILL / wtex.get_width())
		var lx: float = to_local.call(Vector2(a.arches[i], 0)).x
		ws.position = Vector2(lx, Truck.WHEEL_Y + Truck.WHEEL_R - TruckDB.ARCH_R_GAME * TruckDB.WHEEL_FILL)
		var phys: int = 1 if i >= a.arches.size() - nfront else 0
		visual.append([ws, lx, phys, 0.0])
	var helper := VehicleArt.new()
	helper.name = "VehicleArtHelper"
	helper.set_meta("truck", truck)
	helper.set_meta("wheels", visual)
	truck.add_child(helper)
	# Limpiaparabrisas dibujado en el canto del parabrisas (se mueve a la vez que los de la pantalla)
	var ws_geo := _windshield_edge(spec)
	if not ws_geo.is_empty():
		var wl := Line2D.new()
		wl.width = 2.2
		wl.default_color = Color(0.05, 0.05, 0.06, 0.95)
		wl.begin_cap_mode = Line2D.LINE_CAP_ROUND
		wl.end_cap_mode = Line2D.LINE_CAP_ROUND
		wl.z_index = Z_CAB + 1
		wl.z_as_relative = false
		var base: Vector2 = to_local.call(ws_geo.base)
		var top: Vector2 = to_local.call(ws_geo.top)
		wl.points = PackedVector2Array([base, base])
		c.add_child(wl)
		helper.set_meta("wiper", [wl, base, top])
	var head: Vector2 = to_local.call(Vector2(a.head[0] - 6, a.head[1]))
	var roof: Vector2 = to_local.call(Vector2(a.roof[0], a.roof[1] + 6))
	truck.fit_cab_top(to_local.call(Vector2(a.roof[0], a.roof[1])).y)
	# Gálibos y rotativo sobre el techo real de la cabina (perfil de la imagen), no en el punto más alto
	# del dibujo, que a veces es la chimenea
	var cab := _cab_geo(spec)
	var markers: Array = []
	var beacon: Vector2 = roof + Vector2(-a.r * k, -2)
	if not cab.is_empty():
		var cw: float = cab.x1 - cab.x0
		for f in [0.05, 0.11, 0.17]:
			var mx: float = cab.x1 - cw * f
			markers.append(to_local.call(Vector2(mx, _top_at(spec, int(mx)) + 3.0)))
		var bx: float = cab.x0 + cw * 0.42
		beacon = to_local.call(Vector2(bx, _top_at(spec, int(bx)))) + Vector2(0, -2.5)
	else:
		markers = [roof + Vector2(-8, 0), roof, roof + Vector2(8, 0)]
	return {
		"head": head,
		"front_ind": head + Vector2(-5, 7),
		"markers": markers,
		"rear_ind": tail + Vector2(1, -5),
		"tail": tail,
		"reverse": tail + Vector2(1, 5),
		"beacon": beacon,
	}

## Primera fila opaca de la columna x de la textura del camión.
static var _img_cache := {}
static func _img(spec: Dictionary) -> Image:
	if _img_cache.has(spec.id):
		return _img_cache[spec.id]
	var img: Image = TruckDB.texture(spec).get_image()
	if img != null and img.is_compressed():
		img.decompress()
	_img_cache[spec.id] = img
	return img

static func _top_at(spec: Dictionary, x: int) -> float:
	var img := _img(spec)
	if img == null:
		return 0.0
	x = clampi(x, 0, img.get_width() - 1)
	for y in img.get_height():
		if img.get_pixel(x, y).a > 0.5:
			return float(y)
	return float(img.get_height())

## Cabina en la textura: el tramo alto y ancho más largo (la chimenea es estrecha) → {x0, x1, roof}.
static var _cab_cache := {}
static func _cab_geo(spec: Dictionary) -> Dictionary:
	if _cab_cache.has(spec.id):
		return _cab_cache[spec.id]
	var img := _img(spec)
	if img == null:
		return {}
	var a: Dictionary = spec.art
	var tall_y: float = float(a.cy) - float(a.r) * 2.3     # por encima de esto solo llega la cabina (y la chimenea)
	var best := [0, 0]
	var run_start := -1
	var w := img.get_width()
	for x in range(0, w + 1, 2):
		var tall := x < w and _top_at(spec, x) < tall_y
		if tall and run_start < 0:
			run_start = x
		elif not tall and run_start >= 0:
			if x - run_start > best[1] - best[0]:
				best = [run_start, x - 2]
			run_start = -1
	var r := {}
	if best[1] - best[0] > float(a.r):
		r = {"x0": float(best[0]), "x1": float(best[1])}
	_cab_cache[spec.id] = r
	return r

## Canto delantero del parabrisas en la textura (px de la textura): busca el perfil delantero de la
## cabina entre el techo y los faros. En los de morro largo, el parabrisas empieza donde acaba el capó
## (el perfil da un salto hacia atrás); en los de cabina avanzada, a media altura de la cabina.
static var _ws_cache := {}
static func _windshield_edge(spec: Dictionary) -> Dictionary:
	if _ws_cache.has(spec.id):
		return _ws_cache[spec.id]
	var img: Image = TruckDB.texture(spec).get_image()
	if img == null:
		return {}
	if img.is_compressed():
		img.decompress()
	var a: Dictionary = spec.art
	var y0 := int(a.roof[1]) + 4
	var y1 := int(a.head[1])
	if y1 - y0 < 20:
		return {}
	var xr := {}
	for y in range(y0, y1 + 1):
		var x := img.get_width() - 1
		while x > 0 and img.get_pixel(x, y).a < 0.5:
			x -= 1
		xr[y] = x
	var w := float(img.get_width())
	var base_y := -1
	# Desde los faros hacia arriba: el primer salto grande hacia atrás es lo alto del capó
	for y in range(y1 - 2, y0 + 8, -1):
		if float(xr[y + 2]) - float(xr[y - 2]) > w * 0.05:
			base_y = y - 3
			break
	if base_y < 0:
		base_y = int(lerpf(y0, y1, 0.6))
	var top_y := int(lerpf(y0, base_y, 0.25))
	var r := {"base": Vector2(xr[base_y] - 3, base_y), "top": Vector2(xr[top_y] - 3, top_y)}
	_ws_cache[spec.id] = r
	return r

# ---------------------------------------------------------------- remolque
static func skin_trailer(trailer: Trailer) -> void:
	var f := trailer.frame
	hide_shapes(f)
	var fs := sprite(f, tex("tframe.png"), Z_TRAILER_FRAME)
	var wx := [-82.0, -32.0]
	var k: float = (wx[1] - wx[0]) / (TF_ARCH[1] - TF_ARCH[0])
	fs.scale = Vector2(k, k)
	fs.position = Vector2(wx[0] - TF_ARCH[0] * k, TF_APEX_Y - TF_APEX * k)
	for w in trailer.wheels:
		skin_wheel(w)

	# Caja basculante: fondo oscurecido (pared interior) detrás de la carga y,
	# delante, la franja baja del costado + los dos testeros, para que las cajas se vean dentro.
	var b := trailer.bed
	hide_shapes(b)
	if trailer.kind != "volquete":
		_skin_body(trailer)
		return
	var bt := tex("bed.png")
	var bk: float = Trailer.BED_LEN / bt.get_width()
	var h: float = bt.get_height()
	var origin := Vector2(0, -h * bk)
	var back := sprite(b, bt, Z_BED_BACK)
	back.scale = Vector2(bk, bk)
	back.position = origin
	back.modulate = Color(0.55, 0.5, 0.45)
	var rail_y := h * 0.6
	var rail := sprite(b, bt, Z_BED_FRONT)
	rail.region_enabled = true
	rail.region_rect = Rect2(0, rail_y, bt.get_width(), h - rail_y)
	rail.scale = Vector2(bk, bk)
	rail.position = origin + Vector2(0, rail_y * bk)
	var front_wall := sprite(b, bt, Z_BED_FRONT)
	front_wall.region_enabled = true
	front_wall.region_rect = Rect2(900, 0, bt.get_width() - 900, rail_y)
	front_wall.scale = Vector2(bk, bk)
	front_wall.position = origin + Vector2(900 * bk, 0)
	var gate := sprite(b, bt, Z_BED_FRONT)
	gate.region_enabled = true
	gate.region_rect = Rect2(0, 0, 58, rail_y)
	gate.scale = Vector2(bk, bk)
	gate.position = origin
	var helper := VehicleArt.new()
	helper.name = "VehicleArtHelper"
	helper.set_meta("trailer", trailer)
	helper.set_meta("gate", gate)
	trailer.add_child(helper)

## Carrocerías que no basculan: plataforma con estacas, caja abierta por el costado y cisterna.
## [textura, alto en px de juego, fracción inferior que se dibuja por delante de la carga]
const BODIES := {
	"plataforma": ["body_flat.png", 0.0, 0.2],
	"caja": ["body_box.png", 0.0, 0.1],
	"cisterna": ["body_tank.png", 0.0, 1.0],
}
static func _skin_body(trailer: Trailer) -> void:
	var b := trailer.bed
	var d: Array = BODIES[trailer.kind]
	var bt := tex(d[0])
	var bk: float = (Trailer.BED_LEN + 6.0) / bt.get_width()
	var h: float = bt.get_height()
	var origin := Vector2(-3.0, -h * bk + 2.0)
	var front_frac: float = d[2]
	if front_frac < 1.0:
		var back := sprite(b, bt, Z_BED_BACK)
		back.scale = Vector2(bk, bk)
		back.position = origin
	var y0 := h * (1.0 - front_frac)
	var front := sprite(b, bt, Z_BED_FRONT)
	front.region_enabled = true
	front.region_rect = Rect2(0, y0, bt.get_width(), h - y0)
	front.scale = Vector2(bk, bk)
	front.position = origin + Vector2(0, y0 * bk)

# ---------------------------------------------------------------- carga
## Bultos de carga: hoja de 5 dibujos por fila (cargo_a.png = 0-4, cargo_b.png = 5-9); -1 = caja de madera.
static func skin_crate(c: RigidBody2D, size := 32.0, art := -1) -> void:
	hide_shapes(c)
	if art >= 0:
		var sheet := tex("cargo_a.png" if art < 5 else "cargo_b.png")
		var cw := sheet.get_width() / 5.0
		var sp := sprite(c, sheet, Z_CRATE)
		sp.centered = true
		sp.region_enabled = true
		sp.region_rect = Rect2(cw * (art % 5), 0, cw, sheet.get_height())
		var k := (size + 3.0) / maxf(cw, sheet.get_height())
		sp.scale = Vector2(k, k)
		return
	var s := sprite(c, tex("crate.png"), Z_CRATE)
	s.centered = true
	s.scale = Vector2(size / s.texture.get_width(), size / s.texture.get_height())
	# Variación sutil de tono para que no sean todas iguales
	s.modulate = Color(1, 1, 1).lerp(Color(0.85, 0.78, 0.7), randf())

# ---------------------------------------------------------------- por frame
func _process(delta: float) -> void:
	if has_meta("truck"):
		var t: Truck = get_meta("truck")
		for bl in t.brake_lights:
			bl.visible = bl.color.r > 0.9
		if has_meta("wiper"):
			var wd: Array = get_meta("wiper")
			var base: Vector2 = wd[1]
			var top: Vector2 = wd[2]
			var p := t.wiper_pos
			# Parada queda tumbada sobre la base; al barrer sube por el cristal (vista de canto)
			var tip := base + (top - base) * 0.62 * p + Vector2(-4.0, 0.0) * (1.0 - p)
			wd[0].points = PackedVector2Array([base, tip])
		if has_meta("wheels"):
			for v in get_meta("wheels"):
				var w: RigidBody2D = t.wheels[v[2]]
				var lp := t.chassis.to_local(w.global_position)
				v[0].position = Vector2(v[1], lp.y + Truck.WHEEL_R - TruckDB.ARCH_R_GAME * TruckDB.WHEEL_FILL)   # apoyada en el suelo
				# La rueda dibujada es más pequeña que la física: gira más deprisa para no "patinar"
				# (giro = distancia recorrida / radio dibujado)
				v[3] += (w.angular_velocity - t.chassis.angular_velocity) * delta * Truck.WHEEL_R / (TruckDB.ARCH_R_GAME * TruckDB.WHEEL_FILL)
				v[0].rotation = wrapf(v[3], -PI, PI)
	if has_meta("trailer"):
		var tr: Trailer = get_meta("trailer")
		var gate: Sprite2D = get_meta("gate")
		gate.visible = tr.tailgate_vis.visible
