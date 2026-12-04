class_name ObstacleArt
extends Node
## Viste con sprites los obstáculos de suspensión (scripts/obstacles.gd): montículos,
## puente bajo, sus señales y las chispas. Solo añade hijos visuales: no toca colisiones.
## Se cuelga de main desde WorldArt y espera a que main.obstacles esté construido.

const ART := "res://art/"
const FILTER := CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

# bridge.png (640x873): barandilla + tablero hasta la fila 171; pilares debajo
const BR_DECK_BOTTOM := 171.0
const BR_PILLAR_L := Rect2i(0, 171, 53, 702)
const BR_PILLAR_R := Rect2i(587, 171, 53, 702)
# osigns.png (1024x847): rombo amarillo y disco de prohibición, en poste
const SG_DIAMOND := Rect2i(0, 0, 490, 847)
const SG_DIAMOND_C := Vector2(244, 237)      # centro de la placa
const SG_DIAMOND_W := 487.0
const SG_DIAMOND_POST := Rect2i(219, 600, 44, 247)
const SG_ROUND := Rect2i(576, 0, 448, 847)
const SG_ROUND_C := Vector2(223, 244)
const SG_ROUND_W := 446.0
const SG_ROUND_POST := Rect2i(780, 600, 44, 247)

var main: Node

func _process(_delta: float) -> void:
	var obs = main.get("obstacles") if main else null
	if obs == null or obs.get_child_count() == 0:
		return
	skin(obs)
	queue_free()

static func tex(n: String) -> Texture2D:
	return load(ART + n)

static func _sprite(parent: Node, t: Texture2D, z: int, region := Rect2i()) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = t
	s.centered = false
	s.texture_filter = FILTER
	s.z_index = z
	if region.size != Vector2i.ZERO:
		s.region_enabled = true
		s.region_rect = Rect2(region)
	parent.add_child(s)
	return s

static func _hide_polys(n: Node) -> void:
	for c in n.get_children():
		if c is Polygon2D or c is Line2D:
			c.visible = false

static func skin(obs: Node) -> void:
	var sparks = obs.get("sparks")
	if sparks is CPUParticles2D:
		sparks.texture = tex("spark.png")
		sparks.particle_flag_align_y = true
		sparks.scale_amount_min = 0.35
		sparks.scale_amount_max = 0.7
	for c in obs.get_children():
		if c.is_in_group("obstacle"):
			_skin_mound(c)
		elif c.is_in_group("bridge"):
			_skin_bridge(c)
		elif c is Node2D and not (c is CollisionObject2D) and not (c is CPUParticles2D):
			_skin_sign(c)

## Montículo: el perfil de la colisión da ancho, alto y suelo.
static func _skin_mound(body: Node) -> void:
	var pts := PackedVector2Array()
	for c in body.get_children():
		if c is CollisionPolygon2D:
			pts = c.polygon
	if pts.size() < 4:
		return
	var top := pts.slice(0, pts.size() - 2)
	var x0 := top[0].x
	var x1 := top[top.size() - 1].x
	var peak := INF
	for p in top:
		peak = minf(peak, p.y)
	var base := maxf(top[0].y, top[top.size() - 1].y) + 8.0
	_hide_polys(body)
	var t := tex("mound.png")
	var s := _sprite(body, t, 1)
	var w := (x1 - x0) * 1.06
	s.scale = Vector2(w / t.get_width(), (base - peak + 6.0) / t.get_height())
	s.position = Vector2((x0 + x1) * 0.5 - w * 0.5, peak - 6.0)

## Puente: el tablero (delante del camión) encaja con la colisión "Deck";
## los pilares van detrás de la carretera y bajan hasta el suelo.
static func _skin_bridge(body: Node) -> void:
	var deck := body.get_node_or_null("Deck") as CollisionShape2D
	if deck == null or not (deck.shape is RectangleShape2D):
		return
	var size: Vector2 = deck.shape.size
	var bottom := deck.position.y + size.y * 0.5
	var cx := deck.position.x
	var clear := 154.0      # RoadObstacles.BRIDGE_CLEAR
	_hide_polys(body)
	var t := tex("bridge.png")
	var w := size.x + 12.0
	var kx := w / t.get_width()
	var deck_s := _sprite(body, t, 3, Rect2i(0, 0, t.get_width(), int(BR_DECK_BOTTOM)))
	deck_s.scale = Vector2(kx, (size.y + 14.0) / BR_DECK_BOTTOM)
	deck_s.position = Vector2(cx - w * 0.5, bottom - size.y - 14.0)
	var py := (clear + 34.0) / BR_PILLAR_L.size.y
	var px := 0.6
	for d in [[BR_PILLAR_L, cx - w * 0.5], [BR_PILLAR_R, cx + w * 0.5 - BR_PILLAR_R.size.x * px]]:
		var reg: Rect2i = d[0]
		var ps := _sprite(body, t, -2, reg)
		ps.scale = Vector2(px, py)
		ps.position = Vector2(d[1], bottom - 2.0)
	# El rótulo de gálibo, centrado en el canto del tablero
	for c in body.get_children():
		if c is Label:
			c.add_theme_color_override("font_color", Color(0.12, 0.12, 0.12))
			c.position.y = bottom - size.y + 4.0

## Señal en poste: la placa se coloca donde estaba el texto y el poste llega al suelo.
static func _skin_sign(n: Node2D) -> void:
	var label: Label = null
	var round := false
	for c in n.get_children():
		if c is Label:
			label = c
		elif c is Polygon2D and c.polygon.size() > 8:
			round = true
	if label == null:
		return
	var center := label.position + label.size * 0.5
	var foot_y := center.y + 150.0
	_hide_polys(n)
	var t := tex("osigns.png")
	var reg := SG_ROUND if round else SG_DIAMOND
	var fc := SG_ROUND_C if round else SG_DIAMOND_C
	var k := (84.0 if round else 94.0) / (SG_ROUND_W if round else SG_DIAMOND_W)
	var post := SG_ROUND_POST if round else SG_DIAMOND_POST
	# Poste alargado hasta el suelo (detrás) y placa con su tramo de poste (delante)
	var top := center.y + (post.position.y - fc.y) * k
	var ps := _sprite(n, t, 0, post)
	ps.scale = Vector2(k, (foot_y + 4.0 - top) / post.size.y)
	ps.position = Vector2(center.x - (fc.x - (post.position.x - reg.position.x)) * k, top)
	var face := _sprite(n, t, 0, Rect2i(reg.position.x, reg.position.y, reg.size.x, post.position.y + 10))
	face.scale = Vector2(k, k)
	face.position = center - fc * k
	n.move_child(ps, 0)
	n.move_child(face, 1)
	label.z_index = 1
