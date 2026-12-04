extends Node2D
## Ruta Pesada — prototipo de camión 2D con remolque basculante.
## Todo el nivel se construye desde código para que sea fácil de modificar.

const PX_PER_M := 40.0
const GROUND_Y := 600.0
const WORLD_X := Vector2(-900, 10200)
const LOAD_ZONE := Vector2(-460, 160)     # zona de carga (x min, x max)
const FUEL_ZONE := Vector2(480, 820)      # surtidor
const PAD_ZONE := Vector2(8250, 8950)     # zona de descarga
const PAY_PER_CRATE := 40
const CRATES_PER_LOAD := 6
const FUEL_PRICE := 0.3                   # $ por litro de gasóleo
const ADBLUE_PRICE := 0.6                 # $ por litro de AdBlue

static var money := 100                   # se conserva al reiniciar (R)

var truck: Truck
var trailer: Trailer
var hitch_joint: PinJoint2D
var coupling := false
var pad_area: Area2D
var crates: Array[RigidBody2D] = []
var sys: TruckSystems
var env: WorldEnv
var lights: TruckLights
var wfx: WindshieldFx
var obstacles: RoadObstacles
var delivered := 0
var lost := 0
var cam: Camera2D
var hud_vals := {}
var hud_help: Label
var msg_panel: PanelContainer
var dash: Dashboard
var legend_panel: PanelContainer
var legend_label: RichTextLabel
var legend_label2: RichTextLabel
var audio: EngineAudio
var handbrake := true                     # el camión empieza aparcado
var menu: OptionsMenu
var msg: Label
var msg_time := 0.0
var start_x := 0.0
var stuck_time := 0.0

# Modos para pruebas / grabación
var autopilot := false
var test_log := false
var ap_state := "load"
var ap_timer := 0.0
var sim_time := 0.0

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	autopilot = "--autopilot" in args
	flat_test = "--plano" in args
	test_log = "--log" in args
	Settings.load_all()
	Settings.apply_video()
	_build_background()
	_build_terrain()
	_build_zones()
	_spawn_vehicle(Vector2(320, GROUND_Y - 66))
	env = WorldEnv.new()
	add_child(env)
	env.setup(cam)
	sys = TruckSystems.new()
	add_child(sys)
	sys.setup(truck, env)
	sys.message.connect(show_msg)
	obstacles = RoadObstacles.new()
	add_child(obstacles)
	if flat_test:
		obstacles.build(self, [], [])      # pista de pruebas sin obstáculos
	else:
		obstacles.build(self, [1060.0], [8040.0])
	lights = TruckLights.new()
	lights.build(truck.chassis, trailer.frame)
	_build_hud()
	sys.blink_tick.connect(audio.click)
	show_msg("Pulsa %s para dar contacto y otra vez para arrancar. Luego %s para meter D" % [Settings.keys_text("ignition"), Settings.keys_text("shift_up")])
	if "--luces" in args:
		sys.lights_mode = 2
		sys.high_beam = true
		sys.beacon = true
		sys.wipers = 1
	if autopilot:
		sys.contact = true
		truck.engine_running = true
		truck.gear = truck.start_gear()
		handbrake = false
	for a in args:   # opciones de prueba: --susp=64 --awd --low
		if a.begins_with("--susp="):
			truck.susp_target = float(a.substr(7))
	if "--awd" in args:
		truck.awd = true
	if "--low" in args:
		truck.low_range = true
	if "--flow" in args:
		add_child(load("res://tests/flow_test.gd").new())
	if "--audio-demo" in args:
		add_child(load("res://tests/audio_demo.gd").new())
	if "--phys" in args:
		add_child(load("res://tests/physics_test.gd").new())
	if "--menu" in args:
		_open_menu.call_deferred()

# ---------------------------------------------------------------- input
func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if event.is_action("hitch"):
		toggle_hitch()
	elif event.is_action("load"):
		load_cargo()
	elif event.is_action("refuel"):
		refuel()
	elif event.is_action("reset"):
		get_tree().reload_current_scene()
	elif event.is_action("flip"):
		right_vehicle()
	elif event.is_action("handbrake") and Settings.handbrake_toggle:
		_set_handbrake(not handbrake)
	elif event.is_action("shift_up"):
		if truck.auto_gearbox:
			var m := truck.selector_up()
			if m != "":
				show_msg(m)
		elif not truck.shift_up():
			show_msg("Ya vas en la marcha más larga")
	elif event.is_action("shift_down"):
		if truck.auto_gearbox:
			var m := truck.selector_down()
			if m != "":
				show_msg(m)
		elif not truck.shift_down():
			show_msg("¡No entra! Se pasaría de vueltas (o vas demasiado rápido para la R)")
	elif event.is_action("neutral"):
		truck.set_neutral()
		show_msg("Punto muerto (N)")
	elif event.is_action("ignition"):
		sys.ignition()
	elif event.is_action("retarder"):
		sys.cycle_retarder()
	elif event.is_action("diff_lock"):
		sys.toggle_diff()
	elif event.is_action("cruise"):
		sys.toggle_cruise()
	elif event.is_action("cruise_up"):
		sys.cruise_adjust(5.0)
	elif event.is_action("cruise_down"):
		sys.cruise_adjust(-5.0)
	elif event.is_action("limiter"):
		sys.toggle_limiter()
	elif event.is_action("susp_preset"):
		sys.cycle_suspension_preset()
	elif event.is_action("lights"):
		sys.toggle_lights()
	elif event.is_action("high_beam"):
		sys.toggle_high_beam()
	elif event.is_action("ind_left"):
		sys.set_indicator(-1)
	elif event.is_action("ind_right"):
		sys.set_indicator(1)
	elif event.is_action("hazards"):
		sys.hazards = not sys.hazards
	elif event.is_action("beacon"):
		sys.beacon = not sys.beacon
	elif event.is_action("wipers"):
		sys.cycle_wipers()
	elif event.is_action("toggle_auto"):
		show_msg(truck.toggle_auto())
	elif event.is_action("toggle_awd"):
		show_msg(truck.toggle_awd())
	elif event.is_action("toggle_range"):
		show_msg(truck.toggle_range())
	elif event.is_action("legend"):
		Settings.show_legend = not Settings.show_legend
		Settings.save()
		_refresh_legend()
	elif event.is_action("menu"):
		_open_menu()

func _set_handbrake(on: bool) -> void:
	if handbrake and not on:
		if truck.air_min() < Truck.AIR_SPRING:
			if Settings.handbrake_toggle:
				show_msg("Sin presión de aire: espera a que carguen los calderines")
		elif audio:
			audio.air_hiss()
	handbrake = on

func _open_menu() -> void:
	if is_instance_valid(menu):
		return
	menu = OptionsMenu.new()
	add_child(menu)
	menu.changed.connect(_refresh_legend)
	menu.closed.connect(_refresh_legend)
	get_tree().paused = true

# ---------------------------------------------------------------- world
static var flat_test := false             # --plano: carretera llana para pruebas de física

func height_at(x: float) -> float:
	var y := GROUND_Y
	if flat_test:
		return y
	var a := 1300.0
	var b := 7900.0
	if x > a and x < b:
		var t := clampf(minf(x - a, b - x) / 700.0, 0.0, 1.0)
		t = t * t * (3.0 - 2.0 * t)
		var h := sin((x - a) * 0.0021) * 120.0 + sin((x - a) * 0.0061 + 1.3) * 45.0 + sin(x * 0.017) * 9.0
		y -= h * t
	return y

func _build_terrain() -> void:
	var pts := PackedVector2Array()
	var x := WORLD_X.x
	while x <= WORLD_X.y:
		pts.append(Vector2(x, height_at(x)))
		x += 25.0
	var top := pts.duplicate()
	pts.append(Vector2(WORLD_X.y, 2200))
	pts.append(Vector2(WORLD_X.x, 2200))

	var ground := StaticBody2D.new()
	ground.collision_layer = Util.L_TERRAIN
	ground.collision_mask = 0
	ground.physics_material_override = Util.material(1.4)
	add_child(ground)
	var col := CollisionPolygon2D.new()
	col.polygon = pts
	ground.add_child(col)
	Util.add_poly(ground, pts, Color(0.42, 0.33, 0.22))
	var grass := Line2D.new()
	grass.points = top
	grass.width = 16
	grass.default_color = Color(0.36, 0.62, 0.27)
	grass.position.y = 6
	ground.add_child(grass)
	var road := Line2D.new()
	road.points = top
	road.width = 6
	road.default_color = Color(0.3, 0.3, 0.32)
	road.position.y = 2
	ground.add_child(road)
	# Muros en los extremos
	Util.add_box(ground, Vector2(60, 1600), Vector2(WORLD_X.x + 30, GROUND_Y - 600), Color(0.3, 0.25, 0.2))
	Util.add_box(ground, Vector2(60, 1600), Vector2(WORLD_X.y - 30, GROUND_Y - 600), Color(0.3, 0.25, 0.2))
	# Postes con distancia cada 20 m
	var m := 0
	x = 0.0
	while x < WORLD_X.y - 200:
		var gy := height_at(x)
		Util.add_poly(self, Util.rect_points(Vector2(6, 70), Vector2(x, gy - 35)), Color(0.85, 0.85, 0.85), -2)
		_label(str(m) + " m", Vector2(x - 20, gy - 95), 16, Color(1, 1, 1), -2)
		x += 20.0 * PX_PER_M
		m += 20

func _build_background() -> void:
	var far := Parallax2D.new()
	far.scroll_scale = Vector2(0.25, 0.6)
	far.z_index = -20
	add_child(far)
	var pts := PackedVector2Array()
	for i in 121:
		var x := -1200.0 + i * 50.0
		pts.append(Vector2(x, 380 + sin(x * 0.004) * 70 + sin(x * 0.011) * 25))
	pts.append(Vector2(4800, 1400))
	pts.append(Vector2(-1200, 1400))
	Util.add_poly(far, pts, Color(0.48, 0.62, 0.72))
	var mid := Parallax2D.new()
	mid.scroll_scale = Vector2(0.5, 0.8)
	mid.z_index = -15
	add_child(mid)
	pts = PackedVector2Array()
	for i in 141:
		var x := -1200.0 + i * 50.0
		pts.append(Vector2(x, 470 + sin(x * 0.006 + 2.0) * 50))
	pts.append(Vector2(5800, 1400))
	pts.append(Vector2(-1200, 1400))
	Util.add_poly(mid, pts, Color(0.42, 0.58, 0.45))
	for i in 12:
		var c := Vector2(-800 + i * 520, 120 + (i % 3) * 50)
		Util.add_poly(far, Util.circle_points(34, 16, c), Color(1, 1, 1, 0.9))
		Util.add_poly(far, Util.circle_points(26, 16, c + Vector2(38, 8)), Color(1, 1, 1, 0.9))
		Util.add_poly(far, Util.circle_points(22, 16, c + Vector2(-34, 10)), Color(1, 1, 1, 0.9))

func _build_zones() -> void:
	# Zona de carga: pórtico
	var lz := LOAD_ZONE
	Util.add_poly(self, Util.rect_points(Vector2(lz.y - lz.x, 8), Vector2((lz.x + lz.y) * 0.5, GROUND_Y + 2)), Color(0.2, 0.5, 0.9), 1)
	for px in [lz.x, lz.y]:
		Util.add_poly(self, Util.rect_points(Vector2(14, 250), Vector2(px, GROUND_Y - 125)), Color(0.25, 0.4, 0.7), -3)
	Util.add_poly(self, Util.rect_points(Vector2(lz.y - lz.x + 30, 20), Vector2((lz.x + lz.y) * 0.5, GROUND_Y - 250)), Color(0.25, 0.4, 0.7), -3)
	_label("ZONA DE CARGA  [L]", Vector2(lz.x + 140, GROUND_Y - 290), 26, Color(0.1, 0.2, 0.5), -3)
	# Surtidor
	var fx := (FUEL_ZONE.x + FUEL_ZONE.y) * 0.5
	Util.add_poly(self, Util.rect_points(Vector2(40, 90), Vector2(fx, GROUND_Y - 45)), Color(0.8, 0.15, 0.15), -3)
	Util.add_poly(self, Util.rect_points(Vector2(26, 20), Vector2(fx, GROUND_Y - 70)), Color(0.95, 0.95, 0.9), -3)
	_label("GASOLINA [F]", Vector2(fx - 60, GROUND_Y - 130), 22, Color(0.6, 0.05, 0.05), -3)
	# Zona de descarga
	var pz := PAD_ZONE
	Util.add_poly(self, Util.rect_points(Vector2(pz.y - pz.x, 10), Vector2((pz.x + pz.y) * 0.5, height_at(pz.x) + 3)), Color(0.95, 0.75, 0.1), 1)
	for i in 8:
		var sx := pz.x + i * (pz.y - pz.x) / 8.0
		Util.add_poly(self, PackedVector2Array([Vector2(sx, GROUND_Y - 2), Vector2(sx + 30, GROUND_Y - 2), Vector2(sx + 50, GROUND_Y + 8), Vector2(sx + 20, GROUND_Y + 8)]), Color(0.15, 0.15, 0.15), 2)
	Util.add_poly(self, Util.rect_points(Vector2(10, 200), Vector2(pz.x - 40, GROUND_Y - 100)), Color(0.5, 0.4, 0.1), -3)
	_label("DESCARGA  [mantén E]", Vector2(pz.x + 120, GROUND_Y - 200), 26, Color(0.45, 0.3, 0.0), -3)
	pad_area = Area2D.new()
	pad_area.collision_layer = 0
	pad_area.collision_mask = Util.L_CRATE
	add_child(pad_area)
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(pz.y - pz.x, 160)
	cs.shape = r
	cs.position = Vector2((pz.x + pz.y) * 0.5, GROUND_Y - 70)
	pad_area.add_child(cs)

func _label(text: String, pos: Vector2, size: int, color: Color, z := 0) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.z_index = z
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	add_child(l)
	return l

# ---------------------------------------------------------------- vehicle
func _spawn_vehicle(truck_pos: Vector2) -> void:
	truck = Truck.new()
	add_child(truck)
	truck.build(truck_pos)
	trailer = Trailer.new()
	add_child(trailer)
	trailer.build(truck_pos + Truck.HITCH_LOCAL - Trailer.HITCH_LOCAL)
	if not "--noattach" in OS.get_cmdline_user_args(): _attach()
	start_x = truck.chassis.global_position.x
	cam = Camera2D.new()
	cam.zoom = Vector2(Settings.zoom, Settings.zoom)
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 4.0
	cam.limit_left = int(WORLD_X.x)
	cam.limit_right = int(WORLD_X.y)
	cam.position = truck_pos
	add_child(cam)
	cam.make_current()

func _attach() -> void:
	hitch_joint = PinJoint2D.new()
	hitch_joint.position = (truck.hitch_global() + trailer.hitch_global()) * 0.5
	hitch_joint.softness = 0.0
	add_child(hitch_joint)
	hitch_joint.node_a = truck.chassis.get_path()
	hitch_joint.node_b = trailer.frame.get_path()

func toggle_hitch() -> void:
	if is_instance_valid(hitch_joint):
		if absf(truck.speed()) > 30.0:
			show_msg("Para el camión para desenganchar")
			return
		hitch_joint.queue_free()
		hitch_joint = null
		trailer.set_legs(true)
		show_msg("Remolque desenganchado: patas de apoyo bajadas")
	elif truck.hitch_global().distance_to(trailer.hitch_global()) < 70.0:
		coupling = true
		show_msg("Enganchando…")
	else:
		show_msg("Acércate marcha atrás al remolque (sube o baja la suspensión para igualar la altura)")

## Acopla el remolque poco a poco hasta que los dos enganches coinciden (quinta rueda).
func _update_coupling(delta: float) -> void:
	if is_instance_valid(hitch_joint):
		coupling = false
		return
	var d := truck.hitch_global() - trailer.hitch_global()
	# Al recular despacio contra el remolque, la quinta rueda engancha sola
	if not coupling and d.length() < 26.0 and truck.reversing and absf(truck.speed()) < 320.0:
		coupling = true
	if not coupling:
		return
	if d.length() < 3.0:
		coupling = false
		_attach()
		trailer.set_legs(false)
		show_msg("Remolque enganchado")
		if audio:
			audio.gear_clunk()
		return
	if d.length() > 90.0:
		coupling = false
		show_msg("Enganche fallido: acércate más")
		return
	var f := d * 900.0 - (trailer.frame.linear_velocity - truck.chassis.linear_velocity) * 60.0
	trailer.frame.apply_force(f, trailer.hitch_global() - trailer.frame.global_position)
	truck.chassis.apply_force(-f * 0.3, truck.hitch_global() - truck.chassis.global_position)

func right_vehicle() -> void:
	var list := truck.bodies()
	if is_instance_valid(hitch_joint):
		list.append_array(trailer.bodies())
	var pivot := truck.chassis.global_position
	var rot := -truck.chassis.global_rotation
	for b in list:
		var p := pivot + (b.global_position - pivot).rotated(rot) + Vector2(0, -120)
		PhysicsServer2D.body_set_state(b.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM, Transform2D(b.global_rotation + rot, p))
		b.linear_velocity = Vector2.ZERO
		b.angular_velocity = 0.0
	show_msg("Camión enderezado")

# ---------------------------------------------------------------- cargo
func _in_zone(x: float, zone: Vector2) -> bool:
	return x >= zone.x and x <= zone.y

func crates_in_bed() -> int:
	var n := 0
	for c in crates:
		if is_instance_valid(c) and trailer.bed_area.overlaps_body(c):
			n += 1
	return n

func load_cargo() -> void:
	if not _in_zone(trailer.bed_center_global().x, LOAD_ZONE):
		show_msg("Coloca el remolque bajo el pórtico de CARGA")
		return
	if absf(truck.speed()) > 40.0:
		show_msg("Detén el camión para cargar")
		return
	if absf(trailer.bed_tilt_deg()) > 5.0:
		show_msg("Baja la caja basculante primero")
		return
	if crates_in_bed() > 0:
		show_msg("El remolque ya tiene carga")
		return
	var cols := [55.0, 125.0, 195.0]
	var rows := [-28.0, -62.0]
	for row in rows:
		for cx in cols:
			_spawn_crate(trailer.bed.to_global(Vector2(cx, row)), trailer.bed.global_rotation)
	show_msg("¡Cargadas %d cajas! Llévalas a la zona de DESCARGA" % CRATES_PER_LOAD)

func _spawn_crate(pos: Vector2, rot: float) -> void:
	var c := RigidBody2D.new()
	c.mass = 0.6
	c.can_sleep = false
	c.position = pos
	c.rotation = rot
	c.collision_layer = Util.L_CRATE
	c.collision_mask = Util.L_TERRAIN | Util.L_VEHICLE | Util.L_CRATE
	c.physics_material_override = Util.material(0.5)
	c.set_meta("idle", 0.0)
	var col := Color(0.62, 0.42, 0.22).lerp(Color(0.75, 0.55, 0.3), randf())
	Util.add_box(c, Vector2(32, 32), Vector2.ZERO, col)
	Util.add_poly(c, PackedVector2Array([Vector2(-14, -12), Vector2(-12, -14), Vector2(14, 12), Vector2(12, 14)]), col.darkened(0.35))
	Util.add_poly(c, PackedVector2Array([Vector2(12, -14), Vector2(14, -12), Vector2(-12, 14), Vector2(-14, 12)]), col.darkened(0.35))
	add_child(c)
	crates.append(c)

func _update_crates(delta: float) -> void:
	for c: RigidBody2D in crates.duplicate():
		if not is_instance_valid(c):
			crates.erase(c)
			continue
		if c.global_position.y > 2000.0:
			_remove_crate(c, false)
			continue
		if trailer.bed_area.overlaps_body(c):
			c.set_meta("idle", 0.0)
			continue
		var slow: bool = c.linear_velocity.length() < 25.0
		if slow and pad_area.overlaps_body(c):
			_remove_crate(c, true)
		elif slow:
			c.set_meta("idle", c.get_meta("idle") + delta)
			if c.get_meta("idle") > 2.5:
				_remove_crate(c, false)
		else:
			c.set_meta("idle", 0.0)

func _remove_crate(c: RigidBody2D, ok: bool) -> void:
	crates.erase(c)
	c.collision_layer = 0
	c.collision_mask = Util.L_TERRAIN
	if ok:
		delivered += 1
		money += PAY_PER_CRATE
		show_msg("+$%d  Caja entregada" % PAY_PER_CRATE)
		c.modulate = Color(0.6, 1.0, 0.6)
	else:
		lost += 1
		show_msg("Caja perdida")
		c.modulate = Color(1.0, 0.5, 0.5)
	var tw := create_tween()
	tw.tween_property(c, "modulate:a", 0.0, 0.8)
	tw.tween_callback(c.queue_free)

func refuel() -> void:
	if not _in_zone(truck.chassis.global_position.x, FUEL_ZONE):
		show_msg("Ve a la gasolinera para repostar o reparar")
		return
	if absf(truck.speed()) > 20.0:
		show_msg("Para el camión")
		return
	var parts: PackedStringArray = []
	var liters := minf(TruckSystems.FUEL_MAX - sys.fuel, money / FUEL_PRICE)
	if liters > 0.5:
		sys.fuel += liters
		money -= int(ceil(liters * FUEL_PRICE))
		parts.append("%d L de gasóleo" % int(liters))
	var ab := minf(TruckSystems.ADBLUE_MAX - sys.adblue, money / ADBLUE_PRICE)
	if ab > 0.5:
		sys.adblue += ab
		money -= int(ceil(ab * ADBLUE_PRICE))
		parts.append("%d L de AdBlue" % int(ab))
	if sys.damage_total() > 0.5:
		if money >= sys.repair_cost():
			money -= sys.repair_cost()
			sys.repair_all()
			parts.append("reparación")
		else:
			parts.append("sin dinero para reparar ($%d)" % sys.repair_cost())
	show_msg(("Gasolinera: " + ", ".join(parts)) if parts.size() > 0 else "Todo lleno y sin averías")

# ---------------------------------------------------------------- loop
func _physics_process(delta: float) -> void:
	sim_time += delta
	var throttle := Input.get_axis("reverse", "accelerate")
	var brake := Input.is_action_pressed("brake")
	var dump := Input.is_action_pressed("dump")
	if autopilot:
		var r := _autopilot(delta)
		throttle = r[0]; brake = r[1]; dump = r[2]
	if not Settings.handbrake_toggle and not autopilot:
		_set_handbrake(Input.is_action_pressed("handbrake"))
	truck.handbrake = handbrake
	truck.set_suspension_input(Input.get_axis("susp_down", "susp_up"), delta)
	sys.horn = Input.is_action_pressed("horn") and (sys.contact or truck.engine_running)
	sys.air_horn = Input.is_action_pressed("air_horn") and truck.air[1] > 1.0
	throttle = sys.update(delta, throttle, brake)
	truck.train_mass = _train_mass()
	truck.drive(throttle, brake, sys.fuel > 0.0, delta)
	_update_coupling(delta)
	# Asfalto mojado: menos agarre
	var grip := lerpf(1.4, 0.95, env.wetness)
	for w in truck.wheels + trailer.wheels:
		w.physics_material_override.friction = grip
	# Remolque: frena con el camión; si está suelto, su freno de emergencia queda echado
	if is_instance_valid(hitch_joint):
		trailer.apply_brake(clampf(truck.air_min() / Truck.AIR_WARN, 0.25, 1.0) if truck.braking else (1.0 if truck.spring_brake else 0.0), delta)
	else:
		trailer.apply_brake(1.0, delta)
	if audio:
		audio.rpm = truck.rpm
		audio.engine_load = truck.engine_load
		audio.load_signal = truck.load_signal
		audio.boost = truck.boost
		audio.exhaust_brake = truck.exhaust_brake_on
		audio.retarder_on = truck.retarder >= 2
		audio.speed_kmh = absf(truck.speed()) / TruckSystems.PX_PER_KMH
		audio.gear_ratio = truck.ratio() if truck.clutch >= 1.0 else 0.0
		audio.bump = truck.bump
		audio.scrape = obstacles.scrape
		audio.compressor = truck.compressor_on
		audio.running = truck.engine_running
		audio.cranking = truck.cranking
		audio.horn = sys.horn
		audio.air_horn = sys.air_horn
		audio.rain = env.rain
		audio.volume = Settings.volume
		audio.warning = (sys.contact or truck.engine_running) and (truck.air_min() < Truck.AIR_WARN or sys.oil_bar < 0.9 and truck.engine_running)
	lights.update(sys, truck, is_instance_valid(hitch_joint), env.is_dark(), sim_time)
	if truck.engine_running and truck.air_min() < Truck.AIR_SPRING and absf(throttle) > 0.0 and int(sim_time * 2.0) % 6 == 0:
		show_msg("Cargando calderines… el freno de muelle se suelta a %.1f bar" % Truck.AIR_SPRING)
	# Atascado en una rampa con el embrague patinando: avisar de la reductora
	if truck.clutch < 1.0 and truck.throttle_pedal > 0.8 and truck.speed() < 12.0 and truck.gear == 2 and not truck.low_range:
		stuck_time += delta
		if stuck_time > 2.5:
			stuck_time = -4.0
			show_msg("Demasiada pendiente para 1ª: para y mete la reductora (%s)" % Settings.keys_text("toggle_range"))
			if autopilot:
				truck.toggle_range()
	else:
		stuck_time = maxf(0.0, stuck_time - delta)
	obstacles.update(delta)
	trailer.set_dump(dump)
	trailer.set_ride_lift(truck.susp_len - Truck.SUSP_DEFAULT, delta)
	_update_crates(delta)
	if test_log and Engine.get_physics_frames() % 60 == 0:
		print("air=%.1f gear=%s rpm=%d susp=%.0f t=%.1f x=%.0f y=%.0f rot=%.0f v=%.0f bedtilt=%.1f crates=%d inbed=%d deliv=%d lost=%d state=%s low=%s cl=%.2f thr=%.2f pf=%.2f dmg=%d hold=%.1f sb=%s spin=%.1f/%.1f/%.1f st=%.2f ld=%.2f bo=%.2f c=%d/%d" % [truck.air_min(), truck.gear_name(), truck.rpm, truck.susp_len, sim_time, truck.chassis.global_position.x, truck.chassis.global_position.y, rad_to_deg(truck.chassis.rotation), truck.speed(), trailer.bed_tilt_deg(), crates.size(), crates_in_bed(), delivered, lost, ap_state, truck.low_range, truck.clutch, truck.throttle_pedal, truck.power_factor, int(sys.damage_total()), truck.hill_hold, truck.spring_brake, truck.wheels[0].angular_velocity, truck.wheels[1].angular_velocity, truck.spin_f, truck.shift_timer, truck.load_signal, truck.boost, truck.wheels[0].get_contact_count(), truck.wheels[1].get_contact_count()])

## Masa del conjunto (tractora + remolque enganchado + carga) para que la caja elija marchas.
func _train_mass() -> float:
	var mass := 0.0
	for b in truck.bodies():
		mass += b.mass
	if is_instance_valid(hitch_joint):
		for b in trailer.bodies():
			mass += b.mass
		for c in crates:
			if is_instance_valid(c) and trailer.bed_area.overlaps_body(c):
				mass += c.mass
	return mass

func _process(delta: float) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			for t in a.substr(7).split(","):
				if absf(sim_time - float(t)) < delta * 0.6 + 0.001 and not has_meta("shot" + t.replace(".", "_")):
					set_meta("shot" + t.replace(".", "_"), true)
					get_viewport().get_texture().get_image().save_png("/tmp/claude-0/shot_%s.png" % t)
	# Cámara algo por debajo del camión: así el camión queda en la parte libre de la pantalla, sobre el cuadro
	var target := truck.chassis.global_position + Vector2(truck.chassis.linear_velocity.x * 0.35, -40.0 + 95.0 / cam.zoom.y)
	cam.global_position = target
	var dist := (truck.chassis.global_position.x - start_x) / PX_PER_M
	var on := is_instance_valid(hitch_joint)
	dash.hitched = on
	dash.trailer_load = trailer.axle_load()
	var n := crates_in_bed()
	hud_vals["money"].text = "$%d" % money
	hud_vals["job"].text = ("Lleva %d cajas a DESCARGA" % n) if n > 0 else "Carga cajas en el pórtico de CARGA"
	hud_vals["dist"].text = "%d m" % int(dist)
	hud_vals["load"].text = "%d cajas" % n
	hud_vals["deliv"].text = str(delivered)
	hud_vals["lost"].text = str(lost)
	hud_vals["lost"].add_theme_color_override("font_color", HudTheme.BAD if lost > 0 else HudTheme.INK)
	hud_vals["trailer"].text = "enganchado" if on else "SUELTO"
	hud_vals["trailer"].add_theme_color_override("font_color", HudTheme.INK if on else HudTheme.WARN)
	hud_vals["tilt"].text = "%d°" % int(absf(trailer.bed_tilt_deg()))
	if msg_time > 0.0:
		msg_time -= delta
		msg_panel.modulate.a = clampf(msg_time * 2.0, 0.0, 1.0)

func show_msg(t: String) -> void:
	if msg:
		msg.text = t
		msg_time = 3.5

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 3
	add_child(layer)
	# Raíz a pantalla completa: todo va anclado a esquinas/bordes, así encaja en 16:9, 16:10 o ultrapanorámico
	var root := Control.new()
	root.name = "HudRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)

	# Tarjeta del encargo (arriba a la izquierda)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", HudTheme.panel(10, 14.0, HudTheme.ACCENT))
	card.position = Vector2(14, 14)
	card.custom_minimum_size = Vector2(300, 0)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	card.add_child(vb)
	var head := HBoxContainer.new()
	vb.add_child(head)
	var title := HudTheme.label("ENCARGO", 12, HudTheme.ACCENT, HudTheme.FONT_BOLD)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	hud_vals["money"] = HudTheme.label("$0", 22, HudTheme.INK, HudTheme.FONT_BOLD)
	head.add_child(hud_vals["money"])
	hud_vals["job"] = HudTheme.label("", 15, HudTheme.INK, HudTheme.FONT_SEMI)
	vb.add_child(hud_vals["job"])
	var sep := HSeparator.new()
	var sep_sb := StyleBoxLine.new()
	sep_sb.color = Color(1, 1, 1, 0.1)
	sep.add_theme_stylebox_override("separator", sep_sb)
	vb.add_child(sep)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 0)
	vb.add_child(grid)
	for k in [["dist", "Recorrido"], ["load", "Carga"], ["deliv", "Entregadas"], ["lost", "Perdidas"], ["trailer", "Remolque"], ["tilt", "Basculante"]]:
		grid.add_child(HudTheme.label(k[1], 13, HudTheme.INK_DIM))
		hud_vals[k[0]] = HudTheme.label("", 14, HudTheme.INK, HudTheme.FONT_SEMI)
		grid.add_child(hud_vals[k[0]])
	var help := HudTheme.label("", 12, HudTheme.INK_FAINT)
	help.name = "Help"
	vb.add_child(help)
	hud_help = help

	# Avisos (sobre el cuadro de instrumentos)
	msg_panel = PanelContainer.new()
	msg_panel.add_theme_stylebox_override("panel", HudTheme.panel(18, 18.0))
	msg_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	msg_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	msg_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	msg_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	msg_panel.offset_bottom = -(Dashboard.H + 22.0)
	msg_panel.modulate.a = 0.0
	root.add_child(msg_panel)
	msg = HudTheme.label("", 19, HudTheme.INK, HudTheme.FONT_SEMI)
	msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg_panel.add_child(msg)

	# Cuadro de instrumentos (abajo, centrado)
	dash = Dashboard.new()
	dash.truck = truck
	dash.sys = sys
	dash.env = env
	dash.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	dash.offset_left = -Dashboard.W * 0.5
	dash.offset_right = Dashboard.W * 0.5
	dash.offset_top = -Dashboard.H - 6.0
	dash.offset_bottom = -6.0
	root.add_child(dash)

	var wlayer := CanvasLayer.new()
	wlayer.layer = 2
	add_child(wlayer)
	wfx = WindshieldFx.new()
	wfx.env = env
	wfx.sys = sys
	wlayer.add_child(wfx)

	# Leyenda de teclas (arriba a la derecha)
	legend_panel = PanelContainer.new()
	legend_panel.add_theme_stylebox_override("panel", HudTheme.panel(10, 12.0))
	legend_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	legend_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	legend_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	legend_panel.offset_right = -14
	legend_panel.offset_top = 14
	root.add_child(legend_panel)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 18)
	legend_panel.add_child(cols)
	legend_label = RichTextLabel.new()
	legend_label2 = RichTextLabel.new()
	for l in [legend_label, legend_label2]:
		l.bbcode_enabled = true
		l.fit_content = true
		l.scroll_active = false
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		l.custom_minimum_size = Vector2(212, 0)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.add_theme_font_override("normal_font", HudTheme.FONT)
		l.add_theme_font_override("bold_font", HudTheme.FONT_BOLD)
		l.add_theme_font_size_override("normal_font_size", 12)
		l.add_theme_font_size_override("bold_font_size", 11)
		l.add_theme_constant_override("line_separation", -1)
		l.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		cols.add_child(l)
	_refresh_legend()
	audio = EngineAudio.new()
	add_child(audio)
	truck.shifted.connect(func(_g): audio.gear_shift())
	truck.air_purged.connect(func(): audio.air_hiss(0.5))
	truck.brake_released.connect(audio.air_hiss)

func _refresh_legend() -> void:
	if cam:
		cam.zoom = Vector2(Settings.zoom, Settings.zoom)
	if not legend_label:
		return
	legend_panel.visible = Settings.show_legend
	var cols_txt := ["", ""]
	for gi in Settings.GROUPS.size():
		var g = Settings.GROUPS[gi]
		var lines: PackedStringArray = ["[color=#ff9420][b]%s[/b][/color]" % String(g[0]).to_upper()]
		for action in g[1]:
			var extra := ""
			if action == "handbrake":
				extra = " (pulsar)" if Settings.handbrake_toggle else " (mantener)"
			lines.append("[color=#ffffff][b]%s[/b][/color]  [color=#b8bcc4]%s%s[/color]" % [Settings.keys_text(action), Settings.label_of(action), extra])
		var c := 0 if gi < 3 else 1
		cols_txt[c] += ("\n" if cols_txt[c] != "" else "") + "\n".join(lines) + "\n"
	legend_label.text = cols_txt[0].strip_edges(false, true)
	legend_label2.text = cols_txt[1].strip_edges(false, true)
	if hud_help:
		hud_help.text = "%s teclas  ·  %s opciones" % [Settings.keys_text("legend"), Settings.keys_text("menu")]

# ---------------------------------------------------------------- autopilot (demo / tests)
func _autopilot(delta: float) -> Array:
	ap_timer += delta
	match ap_state:
		"load":
			if ap_timer > 1.0 and truck.air_min() > Truck.AIR_SPRING + 0.3:
				load_cargo()
				ap_state = "drive"; ap_timer = 0.0
		"drive":
			var hinge_x := trailer.bed.global_position.x
			if hinge_x > PAD_ZONE.x + 200.0:
				ap_state = "stop"; ap_timer = 0.0
			else:
				var v := truck.speed()
				if not "--nosusp" in OS.get_cmdline_user_args():
					truck.susp_target = obstacles.suggested_susp(truck.chassis.global_position.x + 160.0, trailer.frame.global_position.x - 140.0)
				var vmax := 520.0 if hinge_x < PAD_ZONE.x - 900.0 else 220.0
				var sl := truck.susp_speed_limit()
				if sl > 0.0:
					vmax = minf(vmax, sl * PX_PER_M / 3.6 - 20.0)
				if v > vmax + 60.0:
					return [0.0, true, false]
				return [1.0 if v < vmax else 0.0, false, false]
		"stop":
			if absf(truck.speed()) < 10.0 and ap_timer > 0.5:
				ap_state = "dump"; ap_timer = 0.0
			return [0.0, true, false]
		"dump":
			if ap_timer > 4.5:
				ap_state = "lower"; ap_timer = 0.0
			return [0.0, true, true]
		"lower":
			if ap_timer > 3.0:
				ap_state = "done"
				if test_log:
					print("AUTOPILOT FIN t=%.1f entregadas=%d perdidas=%d bajos=%.0f%%" % [sim_time, delivered, lost, sys.dmg_chassis])
					get_tree().quit()
			return [0.0, true, false]
	return [0.0, true, false]
