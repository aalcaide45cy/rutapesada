class_name RoadObstacles
extends Node2D
## Tramos que obligan a usar la suspensión neumática:
##  - Montículos: joroba suave de tierra (la pisan las ruedas) con un lomo de rocas en el centro que solo
##    alcanza los bajos. Con la suspensión normal o baja el chasis/remolque roza y se queda enganchado
##    (chispas, ruido y daños). Hay que subirla (alta: máx. 25 km/h).
##  - Puente bajo (gálibo 3,9 m): con la suspensión normal la cabina (4 m) golpea el puente.
##    Hay que bajarla (baja: máx. 50 km/h).
## Los daños se acumulan en sys.dmg_chassis y se reparan en la gasolinera.
## Dibujo con polígonos sencillos; el hilo de arte puede vestirlos (grupos "obstacle" y "bridge").

const MOUND_H := 34.0          # joroba suave que pisan las ruedas (0,85 m, pendiente máx. ~9°)
const MOUND_W := 720.0
const RIDGE_W := 170.0         # lomo central de roca: solo lo tocan los bajos (chasis y remolque),
var ridge_h := 36.0            # no las ruedas. Con la suspensión normal o baja roza; con la alta pasa.
var ridges: Array[StaticBody2D] = []
var _ridge_off := false        # true: suspensión alta, los bajos no tocan el lomo
const BRIDGE_CLEAR := 152.0    # px libres bajo el tablero (3,80 m). El remolque mide 138 (156 con la suspensión alta);
                               # las cabinas, según el dibujo, 100-164: las más altas bajan la suspensión (mín. 40) y la más alta no cabe
const BRIDGE_W := 150.0

var main: Node
var truck: Truck
var trailer: Trailer
var sys: TruckSystems
var mounds: Array[float] = []          # x del centro
var bridges: Array[float] = []
var sparks: CPUParticles2D
var scrape := 0.0                      # 0..1 intensidad del roce (para el sonido)
var _hit_cool := 0.0
var _msg_cool := 0.0
var _was_touching_bridge := false

func build(m: Node, mound_xs: Array, bridge_xs: Array) -> void:
	main = m
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ridge="):
			ridge_h = float(a.substr(8))
	truck = m.truck
	trailer = m.trailer
	sys = m.sys
	for x in mound_xs:
		_build_mound(x)
	for x in bridge_xs:
		_build_bridge(x)
	truck.chassis.max_contacts_reported = 8
	trailer.frame.max_contacts_reported = 6
	trailer.bed.max_contacts_reported = 6
	sparks = CPUParticles2D.new()
	sparks.amount = 60
	sparks.lifetime = 0.45
	sparks.emitting = false
	sparks.local_coords = false
	sparks.direction = Vector2(-1, -0.6)
	sparks.spread = 40
	sparks.initial_velocity_min = 140
	sparks.initial_velocity_max = 380
	sparks.gravity = Vector2(0, 900)
	sparks.scale_amount_min = 1.5
	sparks.scale_amount_max = 3.0
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.95, 0.6))
	g.set_color(1, Color(1.0, 0.35, 0.05, 0.0))
	sparks.color_ramp = g
	sparks.z_index = 8
	add_child(sparks)
	truck.susp_limited.connect(func(t): main.show_msg(t))

func _ground(x: float) -> float:
	return main.height_at(x)

func _build_mound(cx: float) -> void:
	mounds.append(cx)
	var body := StaticBody2D.new()
	body.add_to_group("obstacle")
	body.collision_layer = Util.L_TERRAIN
	body.collision_mask = 0
	body.physics_material_override = Util.material(0.9)
	add_child(body)
	var pts := PackedVector2Array()
	var n := 24
	for i in n + 1:
		var t := float(i) / n
		var x := cx - MOUND_W * 0.5 + MOUND_W * t
		var h := MOUND_H * pow(sin(PI * t), 1.4)
		pts.append(Vector2(x, _ground(x) - h + 2.0))
	pts.append(Vector2(cx + MOUND_W * 0.5, _ground(cx + MOUND_W * 0.5) + 30.0))
	pts.append(Vector2(cx - MOUND_W * 0.5, _ground(cx - MOUND_W * 0.5) + 30.0))
	var col := CollisionPolygon2D.new()
	col.polygon = pts
	body.add_child(col)
	Util.add_poly(body, pts, Color(0.45, 0.36, 0.26), 1)
	# Piedras encima
	var rng := RandomNumberGenerator.new()
	rng.seed = int(cx)
	for k in 7:
		var x := cx + rng.randf_range(-MOUND_W * 0.32, MOUND_W * 0.32)
		var t := (x - cx) / MOUND_W + 0.5
		var y := _ground(x) - MOUND_H * pow(sin(PI * t), 1.4) + 6.0
		Util.add_poly(body, Util.circle_points(rng.randf_range(7, 13), 7, Vector2(x, y)), Color(0.5, 0.48, 0.45).darkened(rng.randf() * 0.3), 1)
	_build_ridge(cx)
	_sign(cx - 620.0, "SUBE LA\nSUSPENSIÓN", Color(1.0, 0.78, 0.1))

## Lomo central del montículo: capa propia (Util.L_BELLY) que solo miran el chasis y el remolque.
func _build_ridge(cx: float) -> void:
	var body := StaticBody2D.new()
	body.add_to_group("ridge")
	ridges.append(body)
	body.collision_layer = Util.L_BELLY
	body.collision_mask = 0
	body.physics_material_override = Util.material(0.5)
	add_child(body)
	var pts := PackedVector2Array()
	var n := 12
	for i in n + 1:
		var t := float(i) / n
		var x := cx - RIDGE_W * 0.5 + RIDGE_W * t
		var tm := (x - cx) / MOUND_W + 0.5
		var h := MOUND_H * pow(sin(PI * tm), 1.4) + ridge_h * pow(sin(PI * t), 0.8)
		pts.append(Vector2(x, _ground(x) - h))
	pts.append(Vector2(cx + RIDGE_W * 0.5, _ground(cx) + 10.0))
	pts.append(Vector2(cx - RIDGE_W * 0.5, _ground(cx) + 10.0))
	var col := CollisionPolygon2D.new()
	col.polygon = pts
	body.add_child(col)
	# Dibujo: un montón de rocas que sigue el perfil (sin el polígono plano, que parecía un bloque)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(cx) + 7
	var rock := Color(0.47, 0.44, 0.40)
	var n_r := 14
	for k in n_r:
		var t := (float(k) + 0.5) / n_r
		var x := cx - RIDGE_W * 0.5 + RIDGE_W * t + rng.randf_range(-6, 6)
		var tm := (x - cx) / MOUND_W + 0.5
		var top := MOUND_H * pow(sin(PI * tm), 1.4) + ridge_h * pow(sin(PI * clampf(t, 0.0, 1.0)), 0.8)
		var r := clampf((top - MOUND_H * 0.5) * 0.6, 10.0, 28.0) * rng.randf_range(0.9, 1.15)
		var c := Vector2(x, _ground(x) - top + r * 0.95)
		var blob := PackedVector2Array()
		var m := 7
		for j in m:
			var ang := TAU * j / m + rng.randf_range(-0.2, 0.2)
			blob.append(c + Vector2(cos(ang), sin(ang) * 0.85) * r * rng.randf_range(0.8, 1.1))
		var shade := rock.darkened(rng.randf() * 0.3).lerp(Color(0.45, 0.36, 0.26), rng.randf() * 0.3)
		Util.add_poly(body, blob, shade, 1 + (k % 2))
		Util.add_poly(body, Util.circle_points(r * 0.3, 5, c + Vector2(-r * 0.3, -r * 0.35)), shade.lightened(0.18), 2 + (k % 2))

static func clear_text() -> String:
	return ("%.2f m" % (BRIDGE_CLEAR / 40.0)).replace(".", ",")

func _build_bridge(cx: float) -> void:
	bridges.append(cx)
	var gy := _ground(cx)
	var body := StaticBody2D.new()
	body.add_to_group("bridge")
	body.collision_layer = Util.L_TERRAIN
	body.collision_mask = 0
	add_child(body)
	var deck_h := 46.0
	var deck := Util.add_box(body, Vector2(BRIDGE_W, deck_h), Vector2(cx, gy - BRIDGE_CLEAR - deck_h * 0.5), Color(0.55, 0.55, 0.57), false)
	deck.name = "Deck"
	# Colisión real del tablero con los cantos inferiores achaflanados: si la cabina lo toca, el canto la
	# empuja hacia abajo (comprime la suspensión y roza) en vez de clavarla y levantarle el morro.
	deck.disabled = true
	var top_y := gy - BRIDGE_CLEAR - deck_h
	var bot_y := gy - BRIDGE_CLEAR
	var hw := BRIDGE_W * 0.5
	var dcol := CollisionPolygon2D.new()
	dcol.polygon = PackedVector2Array([Vector2(cx - hw, top_y), Vector2(cx + hw, top_y), Vector2(cx + hw, bot_y - 12.0),
		Vector2(cx + hw - 16.0, bot_y), Vector2(cx - hw + 16.0, bot_y), Vector2(cx - hw, bot_y - 12.0)])
	body.add_child(dcol)
	body.physics_material_override = Util.material(0.15)
	# Tablero, pretil y pilares (los pilares quedan detrás de la carretera, sin colisión)
	var concrete := Color(0.62, 0.61, 0.6)
	Util.add_poly(body, Util.rect_points(Vector2(BRIDGE_W, deck_h), Vector2(cx, gy - BRIDGE_CLEAR - deck_h * 0.5)), concrete, 3)
	Util.add_poly(body, Util.rect_points(Vector2(BRIDGE_W, 6), Vector2(cx, gy - BRIDGE_CLEAR - 3.0)), concrete.darkened(0.3), 3)
	Util.add_poly(body, Util.rect_points(Vector2(BRIDGE_W + 10, 10), Vector2(cx, gy - BRIDGE_CLEAR - deck_h - 5.0)), concrete.darkened(0.15), 3)
	for sx in [-1.0, 1.0]:
		Util.add_poly(body, Util.rect_points(Vector2(26, BRIDGE_CLEAR + 30), Vector2(cx + sx * (BRIDGE_W * 0.5 - 13.0), gy - BRIDGE_CLEAR * 0.5 + 15.0)), concrete.darkened(0.25), -4)
	# Franjas de gálibo (amarillo y negro) en el canto
	for i in 8:
		var x := cx - BRIDGE_W * 0.5 + 9.0 + i * (BRIDGE_W - 18.0) / 7.0
		Util.add_poly(body, PackedVector2Array([Vector2(x - 6, gy - BRIDGE_CLEAR - 4), Vector2(x + 4, gy - BRIDGE_CLEAR - 4),
			Vector2(x + 10, gy - BRIDGE_CLEAR - 14), Vector2(x, gy - BRIDGE_CLEAR - 14)]), Color(0.1, 0.1, 0.1) if i % 2 else Color(1.0, 0.8, 0.1), 4)
	var lbl := Label.new()
	lbl.text = clear_text()
	lbl.add_theme_font_override("font", HudTheme.FONT_BOLD)
	lbl.add_theme_font_size_override("font_size", 20)
	lbl.add_theme_color_override("font_color", Color(0.1, 0.1, 0.1))
	lbl.position = Vector2(cx - 24, gy - BRIDGE_CLEAR - deck_h + 8)
	lbl.z_index = 5
	body.add_child(lbl)
	_sign(cx - 560.0, "GÁLIBO\n%s" % clear_text(), Color(1.0, 1.0, 1.0), true)

## Señal de aviso en un poste.
func _sign(x: float, text: String, col: Color, round := false) -> void:
	var gy := _ground(x)
	var n := Node2D.new()
	n.z_index = -2
	add_child(n)
	Util.add_poly(n, Util.rect_points(Vector2(6, 120), Vector2(x, gy - 60)), Color(0.6, 0.6, 0.62))
	var c := Vector2(x, gy - 150)
	if round:
		Util.add_poly(n, Util.circle_points(42, 32, c), Color(0.85, 0.1, 0.1))
		Util.add_poly(n, Util.circle_points(34, 32, c), col)
	else:
		Util.add_poly(n, PackedVector2Array([c + Vector2(0, -46), c + Vector2(46, 0), c + Vector2(0, 46), c + Vector2(-46, 0)]), Color(0.1, 0.1, 0.1))
		Util.add_poly(n, PackedVector2Array([c + Vector2(0, -40), c + Vector2(40, 0), c + Vector2(0, 40), c + Vector2(-40, 0)]), col)
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", HudTheme.FONT_BOLD)
	l.add_theme_font_size_override("font_size", 11)
	l.add_theme_color_override("font_color", Color(0.08, 0.08, 0.08))
	l.size = Vector2(90, 30)
	l.position = c - Vector2(45, 15)
	n.add_child(l)

## Altura de suspensión recomendada en la posición x (para el piloto automático).
func suggested_susp(front_x: float, rear_x: float) -> float:
	for mx in mounds:
		if front_x > mx - 650.0 and rear_x < mx + MOUND_W:
			return truck.susp_max - 2.0
	for bx in bridges:
		if front_x > bx - 1100.0 and rear_x < bx + BRIDGE_W:
			return truck.susp_min
	return Truck.SUSP_DEFAULT

## Como un conductor: acercarse despacio a un puente bajo mientras la suspensión aún no ha bajado.
func approach_limit(front_x: float) -> float:
	for bx in bridges:
		if front_x > bx - 1100.0 and front_x < bx + BRIDGE_W and truck.susp_len > truck.susp_min + 1.0:
			return 120.0
	return 1.0e9

## Lomo: con la suspensión alta los bajos pasan por encima (la geometría de cada camión y remolque
## varía y así el resultado es el mismo para todos). Solo se vuelve a activar lejos de los montículos.
func _update_ridges() -> void:
	if ridges.is_empty():
		return
	var high := truck.susp_len >= truck.susp_max - 5.0
	if high == _ridge_off:
		return
	if not high:
		var x0 := trailer.frame.global_position.x - 500.0
		var x1 := truck.chassis.global_position.x + 500.0
		for mx in mounds:
			if mx > x0 - MOUND_W * 0.5 and mx < x1 + MOUND_W * 0.5:
				return
	_ridge_off = high
	for r in ridges:
		for b in [truck.chassis, trailer.frame, trailer.bed]:
			if high:
				b.add_collision_exception_with(r)
			else:
				b.remove_collision_exception_with(r)

func update(delta: float) -> void:
	_update_ridges()
	_hit_cool = maxf(0.0, _hit_cool - delta)
	_msg_cool = maxf(0.0, _msg_cool - delta)
	var v := absf(truck.speed())
	var best := 0.0
	var at := Vector2.ZERO
	var touching_bridge := false
	for body in [truck.chassis, trailer.frame, trailer.bed]:
		var st := PhysicsServer2D.body_get_direct_state(body.get_rid())
		if st == null:
			continue
		for i in st.get_contact_count():
			var other := st.get_contact_collider_object(i)
			if other == null or not (other is Node):
				continue
			if (other as Node).is_in_group("bridge"):
				touching_bridge = true
				if not _was_touching_bridge and OS.get_cmdline_user_args().has("--log"):
					print("PUENTE toca ", body.name, " susp=", truck.susp_len, " v=", v, " x=", body.global_position.x)
				at = st.get_contact_local_position(i)
			elif (other as Node).is_in_group("obstacle") or (other as Node).is_in_group("ridge") or (other is StaticBody2D and body == truck.chassis):
				# Bajos rozando (montículo, o el chasis contra el terreno)
				if "--roces" in OS.get_cmdline_user_args() and Engine.get_physics_frames() % 30 == 0:
					print("ROCE ", "chasis" if body == truck.chassis else ("bastidor" if body == trailer.frame else "caja"), " con ", (other as Node).name, " en ", st.get_contact_local_position(i))
				var k := clampf(v / 120.0, 0.0, 1.0)
				if k > best:
					best = k
					at = st.get_contact_local_position(i)
	# Roce: chispas, ruido y daño según la velocidad
	scrape = lerpf(scrape, best, clampf(delta * 12.0, 0.0, 1.0))
	sparks.emitting = best > 0.08
	if best > 0.08:
		sparks.global_position = at
		sparks.direction = Vector2(-signf(truck.speed()) if absf(truck.speed()) > 1.0 else -1.0, -0.6)
		sys.dmg_chassis = minf(100.0, sys.dmg_chassis + best * 9.0 * delta * sys.damage_mult)
		if _msg_cool <= 0.0:
			_msg_cool = 4.0
			main.show_msg("¡Rozan los bajos! Sube la suspensión (%s) para pasar" % Settings.keys_text("susp_up"))
	# Golpe contra el puente
	if touching_bridge and not _was_touching_bridge and _hit_cool <= 0.0:
		_hit_cool = 1.5
		var dmg := clampf(v / 6.0, 3.0, 35.0)
		sys.dmg_chassis = minf(100.0, sys.dmg_chassis + dmg * sys.damage_mult)
		sparks.global_position = at
		sparks.restart()
		sparks.emitting = true
		if main.audio:
			main.audio.gear_clunk()
			main.audio.air_hiss(0.4)
		main.show_msg("¡Golpe contra el puente! Gálibo %s: baja la suspensión (%s)" % [clear_text(), Settings.keys_text("susp_down")])
	_was_touching_bridge = touching_bridge
