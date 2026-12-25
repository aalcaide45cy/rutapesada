extends Node2D
## Ruta Pesada — prototipo de camión 2D con remolque basculante.
## Todo el nivel se construye desde código para que sea fácil de modificar.

const PX_PER_M := 40.0
const GROUND_Y := 600.0
var WORLD_X := Vector2(-2100, 10200)
const SPAWN_X := -1250.0                 # el camión sale de la base y AVANZA hasta el pórtico de carga
var LOAD_ZONE := Vector2(-460, 160)       # zona de carga (x min, x max)
var FUEL_ZONE := Vector2(480, 820)        # surtidor
var PAD_ZONE := Vector2(8250, 8950)       # zona de descarga (depende de la longitud del mapa)
const PAY_PER_CRATE := 40
const CRATES_PER_LOAD := 6
const FUEL_PRICE := 0.3                   # $ por litro de gasóleo
const ADBLUE_PRICE := 0.6                 # $ por litro de AdBlue

static var money := 100                   # modo libre (sin partida): se conserva al reiniciar (R)

# ---- Partida: encargo, camión y mapa (de Game); sin partida = modo libre con el camión original
var job := {}
var spec := {}
static var map := {}
var loaded_once := false
var job_closed := false
# ---- Neumáticos y firme
var tyre := "carretera"
var tyre_lvl := 0
var chains_owned := false
var chains_on := false
var surface := "asfalto"
var job_time := 0.0
var pause_menu: CanvasLayer
var rules: RouteRules                     # límites, radares, gasolineras, descansos y tacógrafo
var route_bar: RouteBar
var hud_root: Control
var ap_refuel := false                    # el autopiloto mantiene la tecla del surtidor
var ap_steep_t := 0.0
var ap_air_ok := false                   # el autopiloto ya esperó a que cargasen los calderines
var ap_stop_x := -1.0                     # el autopiloto va a parar en esta área (repostar / descansar)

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
var legend_tab: Button
var legend_label: RichTextLabel
var legend_label2: RichTextLabel
var audio: EngineAudio
var handbrake := true                     # el camión empieza aparcado
var menu: OptionsMenu
var msg: Label
var guide: RichTextLabel           # "qué hacer ahora" con la tecla, siempre visible arriba
var guide_panel: PanelContainer
var msg_time := 0.0
var start_x := 0.0
var stuck_time := 0.0
var _dump_warned := false
var runaway := false                      # bajando y embalándose sin retarder (aviso)
var _runaway_t := 0.0
var _runaway_msg := 0.0
var auto_park := false                    # freno de estacionamiento echado solo al apagar el motor
var trip_pc: TripComputer                 # ordenador de a bordo (Tab)
var _adj_hold := -1.0
var trailer_kind := "volquete"            # remolque del encargo (según la carga)
var cargo_art := -1                       # dibujo de los bultos (-1 = caja de madera)
var _unload_t := 0.0                      # descarga en el muelle (remolques que no basculan)
var cargo_cond := 100.0                   # estado de la carga (100 = intacta); baja con golpes, baches y frenazos
var cargo_sens := 0.0                     # cuánto sufre esta mercancía (0 = a granel, no se estropea)
var _cargo_warn := 100.0                  # último estado avisado por mensaje
var _shock_max := 0.0                     # pruebas: mayor sacudida de la carga en el viaje
var tyre_wear := 0.0                      # desgaste del juego montado al salir (0..100) + lo de este viaje
var _wear_trip := 0.0
var traffic: Traffic                      # camiones del carril contrario (decorado vivo)
var _zoom_f := 1.0                        # zoom de la cámara filtrado (se abre con la velocidad)
var _shake := 0.0                         # sacudida de la cámara por golpes
var _dust: Array[CPUParticles2D] = []     # polvo / agua / nieve que levantan las ruedas
var _cash_shown := -1.0                   # dinero que enseña el HUD (cuenta hacia el real)                     # tiempo con + / − mantenido (-1 = suelto)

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
	Settings.apply_audio()
	_setup_job()
	Music.play_context("drive")
	_build_background()
	_build_terrain()
	_build_zones()
	# Sale de la nave de la izquierda y tiene que avanzar hasta el pórtico de carga (antes salía ya
	# debajo y parecía que había que retroceder). En la pista de pruebas (--plano) sale donde siempre.
	var spawn := Vector2(320 if flat_test else SPAWN_X, GROUND_Y - 66)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--start-x="):     # pruebas: empezar en otro punto de la ruta (ya cargado)
			var sx := float(a.substr(10))
			spawn = Vector2(sx, height_at(sx) - 110)
	var resume: Dictionary = job.get("resume", {}) if job.get("resume", {}) is Dictionary else {}
	if not resume.is_empty():
		var rx := float(resume.get("x", spawn.x))
		spawn = Vector2(rx, height_at(rx) - 110)
	_spawn_vehicle(spawn)
	env = WorldEnv.new()
	add_child(env)
	env.setup(cam)
	env.rain_chance = clampf(float(map.get("rain", 0.25)) * 1.4, 0.0, 0.9)
	if map.get("snow", false):
		env.set_snow()
	_setup_tyres(args)
	sys = TruckSystems.new()
	add_child(sys)
	sys.setup(truck, env)
	sys.message.connect(show_msg)
	obstacles = RoadObstacles.new()
	add_child(obstacles)
	if flat_test:
		obstacles.build(self, [], [])      # pista de pruebas sin obstáculos
	else:
		obstacles.build(self, MapDB.mounds(map), MapDB.bridges(map))
	lights = TruckLights.new()
	lights.build(truck.chassis, trailer.frame, _light_pos)
	if not spec.is_empty():
		var st := TruckDB.effective_stats(spec, _upgrades())
		sys.fuel_max = TruckSystems.FUEL_MAX * st.tank_l / 600.0
		# Consumo: la física da los litros; la ficha (L/100) solo matiza lo tragón que es cada motor
		sys.fuel_mult = lerpf(1.0, float(spec.cons_l100) / 36.0, 0.35) * Settings.fuel_scale()
		sys.hp = float(st.hp)
		sys.torque_nm = float(st.torque)
		sys.damage_mult = float(st.damage_mult) * Settings.damage_scale()
		sys.limiter_max = minf(TruckSystems.LIMITER_KMH, float(st.vmax))
		var owned: Dictionary = Game.data.get("owned", {}).get(spec.id, {})
		sys.odo_km = 1200.0 + float(owned.get("km", 0.0))
		# Depósitos y averías siguen como se dejaron en el encargo anterior (si acabó seco, empieza seco)
		sys.fuel = sys.fuel_max * clampf(float(owned.get("fuel", 1.0)), 0.0, 1.0)
		sys.adblue = TruckSystems.ADBLUE_MAX * clampf(float(owned.get("adblue", 1.0)), 0.0, 1.0)
		var dm = owned.get("dmg", null)
		if dm is Dictionary:
			sys.dmg_engine = float(dm.get("engine", 0.0))
			sys.dmg_clutch = float(dm.get("clutch", 0.0))
			sys.dmg_brakes = float(dm.get("brakes", 0.0))
			sys.dmg_diff = float(dm.get("diff", 0.0))
			sys.dmg_chassis = float(dm.get("chassis", 0.0))
		else:   # partidas antiguas: solo había un total
			sys.dmg_chassis = minf(100.0, float(owned.get("damage", 0.0)) * 2.0)
	else:
		sys.damage_mult = Settings.damage_scale()
		sys.fuel_mult = Settings.fuel_scale()
	# Limitador: lo que dejó puesto el jugador (velocidad y modo automático se guardan en los ajustes)
	sys.limiter_kmh = clampf(Settings.limiter_kmh, TruckSystems.LIMITER_MIN, sys.limiter_max)
	sys.limiter_on = Settings.limiter_on
	sys.limiter_auto = Settings.limiter_auto and Settings.limiter_on
	truck.auto_gearbox = Settings.default_auto
	_build_hud()
	sys.blink_tick.connect(audio.click)
	rules = RouteRules.new()
	add_child(rules)
	rules.setup(self, hud_root)
	rules.build_world(self)
	if not flat_test and Settings.effects > 0:
		traffic = Traffic.new()
		traffic.main = self
		traffic.density = {"asfalto": 1.0, "tierra": 0.5, "arena": 0.4, "nieve": 0.5, "barro": 0.3}.get(map.get("surface", "tierra"), 0.5)
		add_child(traffic)
	route_bar.rules = rules
	sys.fuel_time_k = rules.fuel_time_k()
	sys.grade_at = func(gx: float) -> float: return (height_at(gx - 400.0) - height_at(gx + 400.0)) / 800.0
	sys.road_limit = rules.limit
	trip_pc.main = self
	if not resume.is_empty():
		_apply_resume.call_deferred(resume)
	var km := MapDB.route_km(map)
	if job.is_empty():
		show_msg("%s · %.1f km hasta DESCARGA. Sigue las indicaciones de AHORA" % [map.get("name", ""), km])
	else:
		show_msg("%s, %s t · %.1f km hasta DESCARGA. Sigue AHORA" % [job.cargo, str(job.weight_t), km])
	if "--sin-teclas" in args:     # capturas: sin la leyenda de teclas (no se guarda en los ajustes)
		legend_panel.visible = false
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
	for a in args:     # capturas: abrir el ordenador en una página (--ordenador=1..4) y limitador automático
		if a.begins_with("--ordenador="):
			trip_pc.page = int(a.substr(12))
	if "--lim-auto" in args:
		sys.limiter_auto = true
		sys.limiter_on = true
	if "--features" in args:
		add_child(load("res://tests/features_test.gd").new())
	if "--galibo" in args:
		add_child(load("res://tests/galibo_test.gd").new())
	if "--resume-test" in args:
		add_child(load("res://tests/resume_test.gd").new())
	if "--flow" in args:
		add_child(load("res://tests/flow_test.gd").new())
	if "--audio-demo" in args:
		add_child(load("res://tests/audio_demo.gd").new())
	if "--eco-test" in args:
		add_child(load("res://tests/eco_test.gd").new())
	if "--assist-test" in args:
		add_child(load("res://tests/assist_test.gd").new())
	if "--restart-test" in args:
		add_child(load("res://tests/restart_test.gd").new())
	if "--phys" in args:
		add_child(load("res://tests/physics_test.gd").new())
	if "--menu" in args:
		_open_menu.call_deferred()

# ---------------------------------------------------------------- input
func _unhandled_input(event: InputEvent) -> void:
	var is_key: bool = event is InputEventKey and event.pressed and not event.echo
	var is_pad: bool = event is InputEventJoypadButton and event.pressed
	if not (is_key or is_pad):
		return
	if event.is_action("hitch"):
		toggle_hitch()
	elif event.is_action("load"):
		load_cargo()
	elif event.is_action("refuel"):
		refuel()
	elif event.is_action("repair"):
		rules.repair()
	elif event.is_action("assist"):
		rules.call_assist()
	elif event.is_action("reset"):
		get_tree().reload_current_scene()      # en partida, el encargo sigue (vuelve a empezar)
	elif event.is_action("flip"):
		right_vehicle()
	elif event.is_action("handbrake") and Settings.handbrake_toggle:
		_set_handbrake(not handbrake)
		_fuel_hint()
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
		var was_running := truck.engine_running
		sys.ignition()
		if was_running and not truck.engine_running:
			_engine_off_park()
	elif event.is_action("retarder"):
		sys.cycle_retarder()
	elif event.is_action("diff_lock"):
		sys.toggle_diff()
	elif event.is_action("chains"):
		_toggle_chains()
	elif event.is_action("cruise"):
		sys.toggle_cruise()
	elif event.is_action("cruise_up"):
		sys.cruise_adjust(1)             # un toque: 1 km/h (manteniendo: de 5 en 5, en _adjust_repeat)
		_adj_hold = 0.0
	elif event.is_action("cruise_down"):
		sys.cruise_adjust(-1)
		_adj_hold = 0.0
	elif event.is_action("limiter"):
		sys.toggle_limiter()
		_save_limiter()
	elif event.is_action("limiter_road"):
		sys.limiter_to_road()
		_save_limiter()
	elif event.is_action("limiter_auto"):
		sys.toggle_limiter_auto()
		_save_limiter()
	elif event.is_action("trip_computer"):
		if dash.compact:               # las páginas del ordenador salen en el cuadro completo
			Settings.compact_dash = false
			Settings.save()
			_apply_dash_mode()
		trip_pc.next_page()
	elif event.is_action("dash_mode"):
		Settings.compact_dash = not Settings.compact_dash
		Settings.save()
		_apply_dash_mode()
	elif event.is_action("susp_preset"):
		sys.cycle_suspension_preset()
	elif event.is_action("lights"):
		sys.toggle_lights()
	elif event.is_action("high_beam"):
		sys.toggle_high_beam()
	elif event.is_action("music_next"):
		Music.next_track()
		show_msg("Música: %s" % Music.now_playing() if Music.has_music() else "No hay música en audio/music/")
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
		_toggle_legend()
	elif event.is_action("menu"):
		_open_pause()

func _set_handbrake(on: bool) -> void:
	if handbrake and not on:
		if truck.air_min() < Truck.AIR_SPRING:
			if Settings.handbrake_toggle:
				show_msg("Sin presión de aire: espera a que carguen los calderines")
		elif audio:
			audio.air_hiss()
	handbrake = on

## Al apagar el motor parado se echa solo el freno de estacionamiento (como en los camiones actuales).
## En modo "mantener" queda echado hasta que arranques y aceleres.
func _engine_off_park() -> void:
	if absf(truck.speed()) > 3.0 * TruckSystems.PX_PER_KMH:
		return
	auto_park = true
	if Settings.handbrake_toggle:
		handbrake = true
	_fuel_hint()

## Cerca de un surtidor, cada vez que tocas el freno de mano o el motor, el aviso dice qué falta para repostar.
func _fuel_hint() -> void:
	var x := truck.chassis.global_position.x
	if rules == null or rules.fuel_stop_at(x).is_empty() or absf(truck.speed()) > 8.0:
		return
	if sys.fuel >= sys.fuel_max - 0.01 and sys.adblue >= TruckSystems.ADBLUE_MAX - 0.01:
		return
	if truck.engine_running:
		show_msg("Gasolinera: apaga el motor (%s) y mantén %s para repostar" % [Settings.keys_text("ignition"), Settings.keys_text("refuel")])
	else:
		show_msg("Mantén %s para repostar%s" % [Settings.keys_text("refuel"), _after_fuel_text(false)])

## "luego arranca y quita el freno de mano", según el modo del freno de mano.
func _after_fuel_text(bb: bool) -> String:
	var k := func(a: String) -> String: return _k(a) if bb else Settings.keys_text(a)
	if Settings.handbrake_toggle:
		return ". Luego arranca (%s) y quita el freno de mano (%s)" % [k.call("ignition"), k.call("handbrake")]
	return ". Luego arranca (%s) y acelera: el freno se suelta solo" % k.call("ignition")

func _save_limiter() -> void:
	Settings.limiter_on = sys.limiter_on
	Settings.limiter_auto = sys.limiter_auto
	Settings.limiter_kmh = sys.limiter_kmh
	Settings.save()

## + / − mantenidos: tras medio segundo, saltos de 5 en 5 (uno cada 0,3 s).
func _adjust_repeat(delta: float) -> void:
	var dir := 0
	if Input.is_action_pressed("cruise_up"):
		dir = 1
	elif Input.is_action_pressed("cruise_down"):
		dir = -1
	if _adj_hold < 0.0:
		return
	if dir == 0:
		_adj_hold = -1.0
		if not sys.cruise_on:
			_save_limiter()
		return
	_adj_hold += delta
	if _adj_hold >= 0.45:
		_adj_hold = 0.15
		sys.cruise_adjust(dir, true)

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
	if flat_test:
		return GROUND_Y
	return GROUND_Y - MapDB.rise(map, x)

func _build_terrain() -> void:
	var pts := PackedVector2Array()
	var x := WORLD_X.x
	while x <= WORLD_X.y:
		pts.append(Vector2(x, height_at(x)))
		x += MapDB.STEP
	var top := pts.duplicate()
	pts.append(Vector2(WORLD_X.y, 2200))
	pts.append(Vector2(WORLD_X.x, 2200))

	var ground := StaticBody2D.new()
	ground.collision_layer = Util.L_TERRAIN
	ground.collision_mask = 0
	ground.physics_material_override = Util.material(1.4)
	add_child(ground)
	# Colisión de la calzada como una cadena de segmentos sin cortes. (Antes iba en trozos de polígono
	# y en cada costura había un borde interior: a velocidad las ruedas chocaban contra él, la suspensión
	# se hundía de golpe y la rueda podía quedarse metida en el suelo.)
	var col := CollisionPolygon2D.new()
	col.build_mode = CollisionPolygon2D.BuildMode.BUILD_SEGMENTS
	col.polygon = pts
	ground.add_child(col)
	WorldArt.dress_terrain(ground, pts, top)
	# Muros en los extremos
	Util.add_box(ground, Vector2(60, 1600), Vector2(WORLD_X.x + 30, GROUND_Y - 600), Color(0.3, 0.25, 0.2))
	Util.add_box(ground, Vector2(60, 1600), Vector2(WORLD_X.y - 30, GROUND_Y - 600), Color(0.3, 0.25, 0.2))
	# Hitos de distancia cada 100 m (en las mismas unidades que el cuentakilómetros) hasta la descarga
	var km_px := TruckSystems.PX_PER_KMH * 3600.0
	var m := 0
	x = 0.0
	while x < PAD_ZONE.x - 200.0:
		var gy := height_at(x)
		WorldArt.marker(self, Vector2(x, gy))
		var left := (PAD_ZONE.x - x) / km_px
		_label("%.1f km\n→ %.1f" % [m / 1000.0, left], Vector2(x - 20, gy - 112), 15, Color(1, 1, 1), -2)
		x += 0.1 * km_px
		m += 100
	# Granja, casas, postes, señales y, fuera de todo eso, árboles, arbustos y rocas
	var used := WorldArt.decorate_route(self, height_at, LOAD_ZONE, FUEL_ZONE, PAD_ZONE, WORLD_X)
	used.append_array([Vector2(LOAD_ZONE.x - 480, FUEL_ZONE.y + 140), Vector2(PAD_ZONE.x - 300, PAD_ZONE.y + 160)])
	WorldArt.scatter_props(self, height_at, WORLD_X.x + 60, WORLD_X.y - 80, used)

func _build_background() -> void:
	WorldArt.build_background(self)

func _build_zones() -> void:
	# Zona de carga: pórtico con tolva (la boca queda en el centro de la zona)
	var lz := LOAD_ZONE
	WorldArt.loading_station(self, (lz.x + lz.y) * 0.5, GROUND_Y)
	_sign_label("ZONA DE CARGA  [L]", Vector2((lz.x + lz.y) * 0.5, GROUND_Y - 560))
	# Gasolinera
	var fx := (FUEL_ZONE.x + FUEL_ZONE.y) * 0.5
	WorldArt.fuel_station(self, fx, GROUND_Y)
	_sign_label("GASOLINA  [F]", Vector2(fx, GROUND_Y - 305))
	# Zona de descarga
	var pz := PAD_ZONE
	WorldArt.dump_site(self, (pz.x + pz.y) * 0.5, height_at(pz.x))
	_sign_label("DESCARGA  [mantén E]", Vector2((pz.x + pz.y) * 0.5, GROUND_Y - 300))
	# Marcas en el suelo: el remolque (su caja) tiene que quedar dentro del recuadro
	ZoneMark.make(self, lz.x, lz.y, "REMOLQUE AQUÍ · CARGA", height_at, _bed_check.bind(true))
	ZoneMark.make(self, pz.x, pz.y, "REMOLQUE AQUÍ · DESCARGA", height_at, _bed_check.bind(false))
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

## Bajada en la que el camión se embala (sin gas, cuesta abajo, ganando velocidad o pasando del límite)
## con el retarder flojo: aviso para que lo ponga, con su tecla.
func _check_runaway(delta: float, throttle: float, brake: bool) -> void:
	_runaway_msg = maxf(0.0, _runaway_msg - delta)
	var v := truck.speed()
	var kmh := v / TruckSystems.PX_PER_KMH
	var grade: float = sys.grade_at.call(truck.chassis.global_position.x) if sys.grade_at.is_valid() else 0.0
	var down := grade < -0.035 and kmh > 25.0
	var fast := truck.accel_f > 6.0 or kmh > float(rules.limit) + 2.0
	if down and fast and throttle <= 0.05 and truck.retarder < 3 and not sys.cruise_on:
		_runaway_t += delta
	else:
		_runaway_t = maxf(0.0, _runaway_t - delta * 2.0)
	runaway = _runaway_t > 1.2
	if runaway and _runaway_msg <= 0.0:
		_runaway_msg = 12.0
		show_msg("Bajada: el camión se lanza. Sube el retarder con %s (posición %d → %d) para no gastar frenos" % [_k("retarder"), truck.retarder, mini(3, truck.retarder + 1)])

## Puente de gálibo: ¿pasa con la suspensión de ahora? (cabina según su dibujo y remolque)
func _bridge_tip(dist: float) -> String:
	var clear := RoadObstacles.BRIDGE_CLEAR
	var cab := TruckDB.cab_height(spec, truck.susp_len) if not spec.is_empty() else truck.susp_len + 115.0
	var tall := maxf(cab, 138.0 + trailer.ride_lift)
	var gal := RoadObstacles.clear_text()
	if tall < clear - 2.0:
		return "  ·  puente a %s (gálibo %s): pasas sin tocar" % [_metres_text(dist), gal]
	var cab_low := TruckDB.cab_height(spec, truck.susp_min) if not spec.is_empty() else truck.susp_min + 115.0
	if cab_low < clear - 2.0:
		return "  ·  [color=#ffd24a]puente a %s (gálibo %s): no cabes así, baja la suspensión (mantén %s)[/color]" % [_metres_text(dist), gal, _k("susp_down")]
	return "  ·  [color=#ff6b5a]puente a %s (gálibo %s): tu camión no cabe ni con la suspensión baja[/color]" % [_metres_text(dist), gal]

## Marca del suelo de carga/descarga: 0 fuera, 1 dentro moviéndose, 2 parado dentro.
func _bed_check(loading: bool) -> int:
	if not is_instance_valid(trailer) or not is_instance_valid(truck):
		return 0
	if not _in_zone(trailer.bed_center_global().x, LOAD_ZONE if loading else PAD_ZONE):
		return 0
	return 2 if absf(truck.speed()) < 3.0 * TruckSystems.PX_PER_KMH else 1

## Rótulo blanco con contorno, centrado en `center`.
func _sign_label(text: String, center: Vector2) -> Label:
	var l := _label(text, center, 28, Color(1, 0.97, 0.88), -2)
	l.add_theme_color_override("font_outline_color", Color(0.1, 0.08, 0.05))
	l.add_theme_constant_override("outline_size", 8)
	l.position.x -= l.get_minimum_size().x * 0.5
	return l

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
	if not spec.is_empty():
		truck.configure(spec, _upgrades())
		# Que el remolque quede donde siempre (bajo el pórtico de carga) aunque cambie la tractora
		truck_pos.x += Truck.HITCH_LOCAL.x - truck.hitch_local.x
	truck.build(truck_pos)
	trailer = Trailer.new()
	add_child(trailer)
	trailer.kind = trailer_kind
	trailer.build(truck_pos + truck.hitch_local - Trailer.HITCH_LOCAL)
	if not spec.is_empty():
		_light_pos = VehicleArt.skin_truck_spec(truck, spec)
	else:
		VehicleArt.skin_truck(truck)
	VehicleArt.skin_trailer(trailer)
	if not "--noattach" in OS.get_cmdline_user_args(): _attach()
	start_x = truck.chassis.global_position.x
	cam = Camera2D.new()
	_zoom_f = Settings.zoom * 1.22
	cam.zoom = Vector2(_zoom_f, _zoom_f)
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 4.0
	cam.limit_left = int(WORLD_X.x)
	cam.limit_right = int(WORLD_X.y)
	cam.position = truck_pos
	add_child(cam)
	cam.make_current()

var _light_pos := {}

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
	if not _in_zone(trailer.bed_center_global().x, LOAD_ZONE) and not "--start-x" in str(OS.get_cmdline_user_args()):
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
	if job_closed:
		show_msg("Encargo terminado: vuelve a la base (Esc)")
		return
	if not job.is_empty() and loaded_once:
		show_msg("Este encargo ya está cargado")
		return
	var mass := 0.6
	if not job.is_empty():
		mass = clampf(float(job.crate_t) / Truck.TONS_PER_MASS, 0.3, 2.2)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--carga="):  # pruebas: toneladas totales de carga
			mass = clampf(float(a.substr(8)) / CRATES_PER_LOAD / Truck.TONS_PER_MASS, 0.3, 2.2)
	_fill_bed(CRATES_PER_LOAD, mass)
	loaded_once = true
	if job.is_empty():
		show_msg("¡Cargadas %d cajas! Llévalas a la zona de DESCARGA" % CRATES_PER_LOAD)
	else:
		show_msg("Cargado: %s, %s t. Llévalo a la zona de DESCARGA" % [job.cargo, str(job.weight_t)])

func _fill_bed(n: int, mass: float) -> void:
	var cols := [55.0, 125.0, 195.0]
	var rows := [-28.0, -62.0]
	var k := 0
	for row in rows:
		for cx in cols:
			if k < n:
				_spawn_crate(trailer.bed.to_global(Vector2(cx, row)), trailer.bed.global_rotation, mass)
			k += 1

## Foto del encargo en curso para guardarlo a medias (Game.save_to_slot la mete en el encargo pendiente).
func job_snapshot() -> Dictionary:
	if job.is_empty() or job_closed or not is_instance_valid(truck):
		return {}
	var in_bed := crates_in_bed()
	var mass := clampf(float(job.crate_t) / Truck.TONS_PER_MASS, 0.3, 2.2)
	for c in crates:
		if is_instance_valid(c) and trailer.bed_area.overlaps_body(c):
			mass = (c as RigidBody2D).mass
			break
	return {
		"x": truck.chassis.global_position.x, "start_x": start_x, "job_time": job_time,
		"loaded": loaded_once, "in_bed": in_bed, "crate_mass": mass, "delivered": delivered,
		"lost": maxi(lost, int(job.crates) - delivered - in_bed) if loaded_once else lost,
		"hitched": is_instance_valid(hitch_joint), "state": truck_state(),
		"odo_km": sys.odo_km, "clock": env.clock_min, "susp": truck.susp_target,
		"auto": truck.auto_gearbox, "lights": sys.lights_mode,
		"trip": {"km": sys.trip_km, "s": sys.trip_s, "move": sys.trip_move_s, "idle": sys.trip_idle_s,
			"fuel": sys.trip_fuel_l, "tank": sys.trip_tank_l, "adblue": sys.trip_adblue_l, "vmax": sys.trip_vmax,
			"cut": sys.trip_cut_s, "green": sys.trip_green_s, "over": sys.trip_over_s, "hard": sys.trip_hard_brakes},
		"rules": rules.snapshot(), "cargo": cargo_cond, "wear": _wear_trip,
	}

## Retoma un encargo guardado a medias: mismo punto, carga, depósitos, averías, multas y plazo.
func _apply_resume(r: Dictionary) -> void:
	start_x = float(r.get("start_x", start_x))
	job_time = float(r.get("job_time", 0.0))
	delivered = int(r.get("delivered", 0))
	lost = int(r.get("lost", 0))
	loaded_once = bool(r.get("loaded", false))
	if loaded_once and int(r.get("in_bed", 0)) > 0:
		_fill_bed(int(r.in_bed), float(r.get("crate_mass", 0.6)))
	if not bool(r.get("hitched", true)) and is_instance_valid(hitch_joint):
		hitch_joint.queue_free()
		hitch_joint = null
		trailer.set_legs(true)
	var st: Dictionary = r.get("state", {})
	sys.fuel = sys.fuel_max * clampf(float(st.get("fuel", 1.0)), 0.0, 1.0)
	sys.adblue = TruckSystems.ADBLUE_MAX * clampf(float(st.get("adblue", 1.0)), 0.0, 1.0)
	var dm: Dictionary = st.get("dmg", {})
	sys.dmg_engine = float(dm.get("engine", sys.dmg_engine))
	sys.dmg_clutch = float(dm.get("clutch", sys.dmg_clutch))
	sys.dmg_brakes = float(dm.get("brakes", sys.dmg_brakes))
	sys.dmg_diff = float(dm.get("diff", sys.dmg_diff))
	sys.dmg_chassis = float(dm.get("chassis", sys.dmg_chassis))
	sys.odo_km = float(r.get("odo_km", sys.odo_km))
	env.clock_min = float(r.get("clock", env.clock_min))
	truck.susp_target = float(r.get("susp", truck.susp_target))
	truck.auto_gearbox = bool(r.get("auto", truck.auto_gearbox))
	sys.lights_mode = int(r.get("lights", 0))
	var t: Dictionary = r.get("trip", {})
	sys.trip_km = float(t.get("km", 0.0)); sys.trip_s = float(t.get("s", 0.0))
	sys.trip_move_s = float(t.get("move", 0.0)); sys.trip_idle_s = float(t.get("idle", 0.0))
	sys.trip_fuel_l = float(t.get("fuel", 0.0)); sys.trip_tank_l = float(t.get("tank", 0.0))
	sys.trip_adblue_l = float(t.get("adblue", 0.0)); sys.trip_vmax = float(t.get("vmax", 0.0))
	sys.trip_cut_s = float(t.get("cut", 0.0)); sys.trip_green_s = float(t.get("green", 0.0))
	sys.trip_over_s = float(t.get("over", 0.0)); sys.trip_hard_brakes = int(t.get("hard", 0))
	rules.restore(r.get("rules", {}))
	cargo_cond = float(r.get("cargo", 100.0))
	_cargo_warn = cargo_cond
	_wear_trip = float(r.get("wear", 0.0))
	_set_handbrake(true)
	# Ya retomado: si ahora se reinicia (R), el encargo vuelve a empezar desde el pórtico
	job.erase("resume")
	Game.current_job.erase("resume")
	show_msg("Partida retomada donde la dejaste. Da el contacto (%s) y arranca" % _k("ignition"))

func _spawn_crate(pos: Vector2, rot: float, mass := 0.6) -> void:
	var c := RigidBody2D.new()
	c.mass = mass
	c.can_sleep = false
	c.position = pos
	c.rotation = rot
	c.collision_layer = Util.L_CRATE
	c.collision_mask = Util.L_TERRAIN | Util.L_VEHICLE | Util.L_CRATE
	# El líquido de la cisterna no se agarra al suelo: al frenar se va hacia delante y empuja al camión
	c.physics_material_override = Util.material(0.04 if trailer_kind == "cisterna" else 0.5)
	c.set_meta("idle", 0.0)
	c.set_meta("pv", Vector2.ZERO)
	c.set_meta("age", 0.0)
	Util.add_box(c, Vector2(32, 32), Vector2.ZERO, Color.WHITE, false)
	VehicleArt.skin_crate(c, 32.0, cargo_art)
	if trailer_kind == "cisterna":
		c.visible = false                 # líquido: va dentro de la cisterna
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
		_cargo_shock(c, delta)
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

## Sacudidas de la carga: un cambio brusco de velocidad de un bulto (bache, frenazo que lo lanza contra
## la pared, caída) le quita estado según lo delicada que sea la mercancía. Solo cuenta mientras va a bordo.
const SHOCK_FREE := 55.0          # px/s de golpe en un fotograma que la carga aguanta sin sufrir
func _cargo_shock(c: RigidBody2D, delta: float) -> void:
	var v := c.linear_velocity
	var dv := (v - (c.get_meta("pv") as Vector2)).length()
	c.set_meta("pv", v)
	c.set_meta("age", float(c.get_meta("age")) + delta)
	if float(c.get_meta("age")) < 1.5 or not trailer.bed_area.overlaps_body(c) or _unload_t > 0.0:
		return                      # recién cargada (cae del pórtico) o ya descargando
	_shock_max = maxf(_shock_max, dv)
	if cargo_sens <= 0.0 or dv <= SHOCK_FREE:
		return
	cargo_cond = maxf(0.0, cargo_cond - (dv - SHOCK_FREE) * 0.02 * cargo_sens / CRATES_PER_LOAD * 6.0)
	_shake = maxf(_shake, 0.25)
	if cargo_cond <= _cargo_warn - 5.0:
		_cargo_warn = cargo_cond
		show_msg("La carga sufre: estado %d %%. Frena antes y pasa los baches despacio" % int(cargo_cond))

func _remove_crate(c: RigidBody2D, ok: bool) -> void:
	crates.erase(c)
	c.collision_layer = 0
	c.collision_mask = Util.L_TERRAIN
	if ok:
		delivered += 1
		audio.chime()
		if job.is_empty():
			money += PAY_PER_CRATE
			show_msg("+$%d  Caja entregada" % PAY_PER_CRATE)
		else:
			show_msg("Caja entregada (%d de %d)" % [delivered, int(job.crates)])
		c.modulate = Color(0.6, 1.0, 0.6)
	else:
		lost += 1
		show_msg("Caja perdida")
		c.modulate = Color(1.0, 0.5, 0.5)
	var tw := create_tween()
	tw.tween_property(c, "modulate:a", 0.0, 0.8)
	tw.tween_callback(c.queue_free)

## Al pulsar la tecla del surtidor: el repostaje en sí va mientras se mantiene (RouteRules).
func refuel() -> void:
	var x := truck.chassis.global_position.x
	if rules.fuel_stop_at(x).is_empty():
		var nf := rules.next_fuel(x)
		show_msg(("Aquí no hay surtidor. Próxima gasolinera a %s" % _metres_text(float(nf.x) - x)) if not nf.is_empty() else "Aquí no hay surtidor")
	elif absf(truck.speed()) > 8.0:
		show_msg("Para el camión junto al surtidor")
	elif truck.engine_running:
		show_msg("Apaga el motor (%s) para repostar: con el motor en marcha no se puede" % Settings.keys_text("ignition"))
	elif not handbrake:
		show_msg("Pon el freno de mano (%s) para repostar" % Settings.keys_text("handbrake"))

## Conducción asistida: al acelerar con el motor parado da el contacto y arranca; enciende las
## luces al anochecer y los limpiaparabrisas cuando llueve (y los quita después).
var _assist_t := 0.0
var _auto_lights := false
var _auto_wipers := false
func _assist(delta: float, throttle: float) -> void:
	_assist_t = maxf(0.0, _assist_t - delta)
	if throttle > 0.0 and not truck.engine_running and not truck.cranking and _assist_t <= 0.0 \
			and sys.fuel > 0.0 and not rules.pumping and not is_instance_valid(pause_menu):
		_assist_t = 0.5
		sys.ignition()
		if sys.contact and not truck.cranking:
			sys.preheat = 1.0              # asistida: sin esperar al precalentamiento
			sys.ignition()
	# Con el motor en marcha y aire suficiente, acelerar en punto muerto mete la D (caja automática)
	if throttle > 0.0 and truck.engine_running and truck.auto_gearbox and truck.gear == 1 \
			and truck.air_min() >= Truck.AIR_SPRING + 0.3 and _assist_t <= 0.0:
		_assist_t = 0.5
		truck.selector_up()
	if not (sys.contact or truck.engine_running):
		return
	var dark := env.is_dark()
	if dark and sys.lights_mode < 2:
		sys.lights_mode = 2
		_auto_lights = true
	elif not dark and _auto_lights:
		_auto_lights = false
		sys.lights_mode = 0
		sys.high_beam = false
	if env.rain > 0.15 and sys.wipers == 0:
		sys.wipers = 2 if env.rain > 0.6 else 1
		_auto_wipers = true
	elif env.rain < 0.05 and _auto_wipers:
		_auto_wipers = false
		sys.wipers = 0

# ---------------------------------------------------------------- loop
func _physics_process(delta: float) -> void:
	sim_time += delta
	var throttle := Input.get_axis("reverse", "accelerate")
	var brake := Input.is_action_pressed("brake")
	var dump := Input.is_action_pressed("dump")
	if autopilot:
		var r := _autopilot(delta)
		throttle = r[0]; brake = r[1]; dump = r[2]
	if Settings.assist and not autopilot:
		_assist(delta, throttle)
	if auto_park and truck.engine_running and throttle > 0.0:
		auto_park = false                  # arrancar y acelerar suelta el freno de estacionamiento automático
		if Settings.handbrake_toggle and handbrake and not autopilot:
			show_msg("Quita el freno de mano (%s) para moverte" % Settings.keys_text("handbrake"))
	if not Settings.handbrake_toggle and not autopilot:
		_set_handbrake(Input.is_action_pressed("handbrake") or auto_park)
	elif Settings.handbrake_toggle and not handbrake:
		auto_park = false
	_adjust_repeat(delta)
	var lx := truck.chassis.global_position.x
	sys.road_limit = rules.limit
	sys.road_limit_ahead = 90 if flat_test else MapDB.limit_at(map, lx + maxf(800.0, absf(truck.speed()) * 6.0))
	_check_runaway(delta, throttle, brake)
	truck.handbrake = handbrake
	truck.set_suspension_input(Input.get_axis("susp_down", "susp_up"), delta)
	sys.horn = Input.is_action_pressed("horn") and (sys.contact or truck.engine_running)
	sys.air_horn = Input.is_action_pressed("air_horn") and truck.air[1] > 1.0
	throttle = sys.update(delta, throttle, brake)
	rules.update(delta)
	if chains_on:
		var cap := Tyres.CHAINS_KMH * TruckSystems.PX_PER_KMH
		truck.speed_cap = cap if truck.speed_cap <= 0.0 else minf(truck.speed_cap, cap)
	truck.train_mass = _train_mass()
	truck.brake_wheels = truck.wheels.size() + (trailer.wheels.size() if is_instance_valid(hitch_joint) else 0)
	truck.drive(throttle, brake, sys.fuel > 0.0, delta)
	_update_coupling(delta)
	# Agarre de cada rueda según el firme que pisa, el neumático montado, las cadenas y el agua
	surface = MapDB.surface_at(map, truck.chassis.global_position.x)
	for w in truck.wheels:
		var sf := MapDB.surface_at(map, w.global_position.x)
		w.physics_material_override.friction = Tyres.friction(sf, tyre, tyre_lvl, chains_on, env.wetness) * Tyres.wear_grip(tyre_wear + _wear_trip)
	_wear_trip += absf(truck.speed()) * delta / TruckSystems.PX_PER_KMH / 3600.0 * Tyres.wear_rate(surface)
	for w in trailer.wheels:
		var sf2 := MapDB.surface_at(map, w.global_position.x)
		w.physics_material_override.friction = Tyres.friction(sf2, "mixto", 0, false, env.wetness)
	truck.roll_res = Tyres.roll(surface, tyre)
	# Remolque: frena con el camión; si está suelto, su freno de emergencia queda echado
	if is_instance_valid(hitch_joint):
		var tb := truck.brake_press
		var tt := truck.brake_wheel_t
		if truck.spring_brake:
			tb = 1.0
			tt = maxf(tt, Truck.BRAKE_T)
		trailer.apply_brake(tb, delta, tt)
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
		audio.volume = 1.0
		audio.warning = (sys.contact or truck.engine_running) and (truck.air_min() < Truck.AIR_WARN or sys.oil_bar < 0.9 and truck.engine_running)
	lights.update(sys, truck, is_instance_valid(hitch_joint), env.is_dark(), sim_time)
	if wfx:
		truck.wiper_pos = wfx.wiper_pos()
	if truck.engine_running and truck.air_min() < Truck.AIR_SPRING and absf(throttle) > 0.0 and int(sim_time * 2.0) % 6 == 0:
		show_msg("Cargando calderines… el freno de muelle se suelta a %.1f bar" % Truck.AIR_SPRING)
	# Atascado en una rampa con el embrague patinando: avisar de la reductora
	if truck.throttle_pedal > 0.8 and truck.speed() < 12.0 and truck.gear == 2 and not truck.low_range and truck.engine_running:
		stuck_time += delta
		if stuck_time > 2.5:
			stuck_time = -4.0
			show_msg("Demasiada pendiente para 1ª: para y mete la reductora (%s)" % Settings.keys_text("toggle_range"))
			if autopilot:
				truck.toggle_range()
	else:
		stuck_time = maxf(0.0, stuck_time - delta)
	obstacles.update(delta)
	# La caja basculante se mueve con la hidráulica de la tractora (toma de fuerza): solo con el
	# remolque enganchado y el motor en marcha. Suelto o con el motor parado se queda como está.
	var can_dump := is_instance_valid(hitch_joint) and truck.engine_running
	if dump and not can_dump and not _dump_warned:
		_dump_warned = true
		show_msg("Para bascular, engancha el remolque (%s) y arranca el motor: la hidráulica va con la toma de fuerza" % Settings.keys_text("hitch"))
	if not dump:
		_dump_warned = false
	if trailer.tips():
		trailer.set_dump(dump and can_dump)
	else:
		_dock_unload(delta, dump)
	trailer.hydraulics_on = can_dump
	trailer.set_ride_lift(truck.susp_len - Truck.SUSP_DEFAULT, delta)
	_update_crates(delta)
	_update_job(delta)
	if test_log and "--ejes" in OS.get_cmdline_user_args() and Engine.get_physics_frames() % 30 == 0:
		var ax: Array = truck.axle_loads()
		var ln: PackedStringArray = []
		for i in truck.springs.size():
			ln.append("%.1f" % truck.chassis.to_global(truck.spring_anchors[i]).distance_to(truck.wheels[i].global_position))
		print("EJES t=%.1f x=%.0f v=%.0f kmh=%.0f ax=%.1f/%.1f len=%s susp=%.1f tgt=%.1f rot=%.1f tr=%.1f" % [sim_time, truck.chassis.global_position.x, truck.speed(), truck.speed() / TruckSystems.PX_PER_KMH, ax[0], ax[1], ",".join(ln), truck.susp_len, truck.susp_target, rad_to_deg(truck.chassis.rotation), rad_to_deg(trailer.frame.rotation)])
	if test_log and Engine.get_physics_frames() % 60 == 0:
		print("air=%.1f gear=%s rpm=%d susp=%.0f t=%.1f x=%.0f y=%.0f rot=%.0f v=%.0f bedtilt=%.1f crates=%d inbed=%d deliv=%d lost=%d state=%s low=%s cl=%.2f thr=%.2f pf=%.2f dmg=%d hold=%.1f sb=%s spin=%.1f/%.1f/%.1f st=%.2f ld=%.2f bo=%.2f c=%d/%d" % [truck.air_min(), truck.gear_name(), truck.rpm, truck.susp_len, sim_time, truck.chassis.global_position.x, truck.chassis.global_position.y, rad_to_deg(truck.chassis.rotation), truck.speed(), trailer.bed_tilt_deg(), crates.size(), crates_in_bed(), delivered, lost, ap_state, truck.low_range, truck.clutch, truck.throttle_pedal, truck.power_factor, int(sys.damage_total()), truck.hill_hold, truck.spring_brake, truck.wheels[0].angular_velocity, truck.wheels[1].angular_velocity, truck.spin_f, truck.shift_timer, truck.load_signal, truck.boost, truck.wheels[0].get_contact_count(), truck.wheels[1].get_contact_count()])

## Plataforma, caja y cisterna: parado en la zona de descarga y manteniendo la tecla, el muelle
## saca un bulto cada poco (la cisterna se bombea por compartimentos).
func _dock_unload(delta: float, want: bool) -> void:
	var stopped := absf(truck.speed()) < 12.0
	if not want or crates_in_bed() == 0:
		_unload_t = 0.0
		return
	if not _in_zone(trailer.bed_center_global().x, PAD_ZONE) or not stopped:
		if not _dump_warned:
			_dump_warned = true
			show_msg("Para con el remolque dentro de la zona de DESCARGA para descargar")
		return
	_unload_t += delta
	if _unload_t >= 0.7:
		_unload_t = 0.0
		for c: RigidBody2D in crates:
			if is_instance_valid(c) and trailer.bed_area.overlaps_body(c):
				_remove_crate(c, true)
				c.freeze = true            # lo saca el muelle: sube y se desvanece, no cae por el suelo
				create_tween().tween_property(c, "position:y", c.position.y - 46.0, 0.8)
				break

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
					get_viewport().get_texture().get_image().save_png(OS.get_cache_dir().path_join("shot_%s.png") % t)
	# Cámara algo por debajo del camión: así el camión queda en la parte libre de la pantalla, sobre el cuadro
	# Zoom: cerca del camión al maniobrar y más abierto al coger velocidad (se ve venir la carretera)
	var kmh_cam := absf(truck.speed()) / TruckSystems.PX_PER_KMH
	var zoom_goal := Settings.zoom * lerpf(1.22, 0.92, smoothstep(8.0, 70.0, kmh_cam))
	_zoom_f = lerpf(_zoom_f, zoom_goal, clampf(delta * 0.9, 0.0, 1.0))
	cam.zoom = Vector2(_zoom_f, _zoom_f)
	# Sacudida por baches y golpes en los bajos
	if Settings.effects > 0:
		_shake = maxf(_shake * exp(-delta * 7.0), maxf(truck.bump * 0.8, obstacles.scrape * 0.5))
		cam.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake * 7.0 if _shake > 0.02 else Vector2.ZERO
	_update_dust()
	var target := truck.chassis.global_position + Vector2(truck.chassis.linear_velocity.x * 0.35, -40.0 + (dash.cur_h() - 127.0) / cam.zoom.y)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cam="):         # pruebas: mirar otro punto de la ruta (capturas)
			var cp := a.substr(6).split(",")
			var cx := float(cp[0])
			target = Vector2(cx, height_at(cx) - (float(cp[1]) if cp.size() > 1 else 140.0))
	cam.global_position = target
	var dist := (truck.chassis.global_position.x - start_x) / PX_PER_M
	var on := is_instance_valid(hitch_joint)
	dash.hitched = on
	dash.trailer_load = trailer.axle_load()
	dash.speed_limit = rules.limit
	var n := crates_in_bed()
	var cash := float(_cash())
	_cash_shown = cash if _cash_shown < 0.0 else move_toward(_cash_shown, cash, maxf(40.0, absf(cash - _cash_shown) * 3.0) * delta)
	hud_vals["money"].text = UiKit.money_text(int(round(_cash_shown)))
	if job.is_empty():
		hud_vals["job"].text = ("Lleva %d cajas a DESCARGA" % n) if n > 0 else "Carga cajas en el pórtico de CARGA"
	else:
		var tl := float(job.time_limit)
		var tt := ""
		var jc := HudTheme.INK
		if tl > 0.0:
			var left := tl - job_time
			if left >= 0.0:
				tt = "  ·  plazo %s" % UiKit.time_text(left)
				if left < 120.0:
					jc = HudTheme.WARN
			else:   # misma cuenta que Game.finish_job: 0,4 % del pago por segundo, como mucho la mitad
				var lp := int(minf(float(job.reward) * 0.5, float(job.reward) * 0.004 * -left))
				tt = "  ·  RETRASO %s (−%s)" % [UiKit.time_text(-left), UiKit.money_text(lp)]
				jc = HudTheme.BAD
		hud_vals["job"].add_theme_color_override("font_color", jc)
		hud_vals["job"].text = ("%s %s t → DESCARGA%s" % [job.cargo, str(job.weight_t), tt]) if loaded_once else ("%s: carga en el pórtico de CARGA%s" % [job.cargo, tt])
	hud_vals["dist"].text = "%.2f km" % (dist * PX_PER_M / TruckSystems.PX_PER_KMH / 3600.0)
	if guide:
		guide.text = _guide_text()
		# Con la leyenda desplegada, la guía y los avisos se centran en el hueco que queda a su izquierda
		var w := get_viewport().get_visible_rect().size.x
		var free_w := w
		if legend_panel.visible:
			free_w = w - legend_panel.size.x - 28.0
		var h := get_viewport().get_visible_rect().size.y
		for p in [guide_panel, msg_panel]:
			p.reset_size()                 # que el recuadro se ajuste al texto (crece y encoge)
			var cx := minf(w * 0.5, free_w * 0.5)
			p.position.x = maxf(8.0, cx - p.size.x * 0.5)
			p.position.y = h - (dash.cur_h() + (14.0 if p == guide_panel else 66.0)) - p.size.y
	hud_vals["load"].text = "%d cajas" % n
	hud_vals["deliv"].text = str(delivered)
	# Estado de la carga (y las cajas perdidas, si las hay)
	var lost_txt := ("  ·  %d perdida%s" % [lost, "" if lost == 1 else "s"]) if lost > 0 else ""
	hud_vals["lost"].text = ("a granel" if cargo_sens <= 0.0 else "%d %%" % int(cargo_cond)) + lost_txt
	hud_vals["lost"].add_theme_color_override("font_color", HudTheme.BAD if lost > 0 or cargo_cond < 75.0 else (HudTheme.WARN if cargo_cond < 90.0 else HudTheme.INK))
	hud_vals["trailer"].text = "enganchado" if on else "SUELTO"
	hud_vals["trailer"].add_theme_color_override("font_color", HudTheme.INK if on else HudTheme.WARN)
	hud_vals["tilt"].text = "%d°" % int(absf(trailer.bed_tilt_deg()))
	hud_vals["surf"].text = Tyres.SURFACES[surface].name
	hud_vals["tyre"].text = Tyres.TYPES[tyre].name.get_slice(" ", 0) + (" + cadenas" if chains_on else "")
	var k: float = float(Tyres.TYPES[tyre].k.get(surface, 1.0)) * (Tyres.CHAINS_K.get(surface, 1.0) if chains_on else 1.0)
	hud_vals["tyre"].add_theme_color_override("font_color", HudTheme.BAD if k < 0.5 else (HudTheme.WARN if k < 0.75 else HudTheme.INK))
	if msg_time > 0.0:
		msg_time -= delta
		msg_panel.modulate.a = clampf(msg_time * 2.0, 0.0, 1.0)

## Tecla de una acción como "chapa" para la guía.
func _k(action: String) -> String:
	return "[color=#ffb347][b][%s][/b][/color]" % Settings.keys_text(action)

func _metres_text(px: float) -> String:
	var m := absf(px) / (PX_PER_M / TruckSystems.SPEED_SCALE)
	return ("%.1f km" % (m / 1000.0)) if m >= 1000.0 else ("%d m" % int(snappedf(m, 10.0)))

## Siguiente paso para el jugador, según el estado del camión, el remolque y la carga.
func _guide_text() -> String:
	var head := "[color=#ff9420][b]AHORA:[/b][/color] "
	var v := absf(truck.speed())
	var x := truck.chassis.global_position.x
	var bed_x := trailer.bed_center_global().x
	var hitched := is_instance_valid(hitch_joint)
	var in_bed := crates_in_bed()
	var tilt := absf(trailer.bed_tilt_deg())
	var carrying := in_bed > 0
	var all_done := job_closed or (not job.is_empty() and loaded_once and in_bed == 0 and tilt < 5.0 and delivered + lost >= int(job.crates))
	if all_done:
		return head + "encargo terminado. Pulsa %s y vuelve a la base para cobrar" % _k("menu")
	var at_pump := not rules.fuel_stop_at(x).is_empty() and v < 20.0
	if rules.assist_t >= 0.0:
		return head + "asistencia en carretera de camino: llega en %d s (espera parado)" % int(ceil(rules.assist_t))
	if sys.fuel <= 0.0 and not at_pump:
		return head + "sin gasóleo. Pulsa %s para llamar a la asistencia en carretera (te echan 1/4 de depósito)" % _k("assist")
	# Gasolinera: va antes que el motor y el freno de mano, que forman parte de repostar
	# (Pasando despacio con el motor en marcha no se insiste: solo si paras o ya lo has apagado.)
	if at_pump and (v < 8.0 * TruckSystems.PX_PER_KMH or not truck.engine_running):
		var need_fuel := sys.fuel < sys.fuel_max - 0.01 or sys.adblue < TruckSystems.ADBLUE_MAX - 0.01
		var rep_txt := ("  ·  %s repara (%s)" % [_k("repair"), UiKit.money_text(sys.repair_cost())]) if sys.damage_total() > 5.0 else ""
		if rules.pumping:
			return head + "repostando… (%d %%) suelta %s cuando quieras parar" % [RouteRules._pct(sys.fuel, sys.fuel_max), _k("refuel")]
		if need_fuel and (sys.fuel < sys.fuel_max * 0.95 or sys.adblue < TruckSystems.ADBLUE_MAX * 0.95 or not truck.engine_running):
			if truck.engine_running or truck.cranking:
				return head + "gasolinera: para junto al surtidor y apaga el motor con %s (el freno de mano se echa solo); luego mantén %s para repostar" % [_k("ignition"), _k("refuel")]
			if not handbrake:
				return head + "pon el freno de mano (%s) y mantén %s para repostar%s" % [_k("handbrake"), _k("refuel"), rep_txt]
			return head + "mantén %s para repostar%s%s" % [_k("refuel"), rep_txt, _after_fuel_text(true)]
		if sys.damage_total() > 5.0 and v < 3.0:
			return head + "depósitos llenos. Pulsa %s para reparar el camión (%s)" % [_k("repair"), UiKit.money_text(sys.repair_cost())]
	# Descanso del tacógrafo (también con el motor apagado)
	if rules.resting:
		return head + "descansando… pausa %d de 45 min (no te muevas; con el freno de mano puesto)" % int(sys.break_min)
	if not truck.engine_running:
		if truck.cranking:
			return head + "arrancando…"
		if Settings.assist:
			return head + "mantén %s para arrancar el motor y avanzar" % _k("accelerate")
		if not sys.contact:
			return head + "pulsa %s para dar el contacto (y otra vez para arrancar el motor)" % _k("ignition")
		return head + "pulsa %s otra vez para arrancar el motor" % _k("ignition")
	if not hitched:
		var d := truck.hitch_global().distance_to(trailer.hitch_global())
		if coupling:
			return head + "enganchando el remolque…"
		if d < 70.0:
			return head + "pulsa %s para enganchar el remolque" % _k("hitch")
		return head + "recula hasta el remolque con %s (marcha atrás) y pulsa %s para engancharlo" % [_k("reverse"), _k("hitch")]
	if truck.air_min() < Truck.AIR_SPRING:
		return head + "espera a que carguen los calderines (%.1f de %.1f bar). Acelerando un poco en punto muerto cargan antes" % [truck.air_min(), Truck.AIR_SPRING]
	if Settings.handbrake_toggle and handbrake:
		return head + "quita el freno de mano con %s para poder moverte" % _k("handbrake")
	var moving_needed := tilt <= 5.0 and not (_in_zone(bed_x, LOAD_ZONE) and not carrying and (job.is_empty() or not loaded_once)) and not (_in_zone(bed_x, PAD_ZONE) and carrying)
	if moving_needed and truck.gear_name() == "N" and v < 20.0:
		if truck.auto_gearbox:
			return head + "mete la marcha: %s pasa a D (adelante) y %s a R (atrás); luego acelera con %s" % [_k("shift_up"), _k("shift_down"), _k("accelerate")]
		return head + "mete 1ª con %s y acelera con %s" % [_k("shift_up"), _k("accelerate")]
	# Descargando o con la caja levantada
	if tilt > 5.0:
		if carrying:
			return head + "sigue manteniendo %s hasta que caigan todas las cajas" % _k("dump")
		return head + "caja vacía: suéltala (%s) para que baje antes de circular" % _k("dump")
	var at_stop := not rules.stop_at(x).is_empty() or _in_zone(x, LOAD_ZONE)
	if at_stop and v < 20.0 and sys.drive_min > RouteRules.TACHO_WARN_MIN - 60.0:
		return head + "aprovecha para descansar: para, pon el freno de mano (%s) y espera unos segundos" % _k("handbrake")
	if not carrying and (job.is_empty() or not loaded_once):
		if _in_zone(bed_x, LOAD_ZONE):
			if v > 40.0:
				return head + "para el camión bajo el pórtico de CARGA (%s)" % _k("brake")
			if v > 3.0:
				return head + "remolque bajo el pórtico: frena (%s) y pulsa %s para cargar" % [_k("brake"), _k("load")]
			return head + "pulsa %s para cargar el remolque" % _k("load")
		var dl := bed_x - (LOAD_ZONE.x + LOAD_ZONE.y) * 0.5
		if bed_x < LOAD_ZONE.x:
			return head + "avanza con %s hasta el pórtico de CARGA →  a %s (para con el remolque debajo)" % [_k("accelerate"), _metres_text(LOAD_ZONE.x - bed_x + 60.0)]
		return head + "vuelve al pórtico de CARGA: está a %s hacia la izquierda" % _metres_text(dl)
	if not carrying and job.is_empty():
		var dl2 := bed_x - (LOAD_ZONE.x + LOAD_ZONE.y) * 0.5
		return head + "remolque vacío: vuelve a CARGA (%s a la izquierda) para otra tanda" % _metres_text(dl2)
	# Con carga: hacia la descarga, avisando de los obstáculos
	if _in_zone(bed_x, PAD_ZONE):
		if v > 25.0:
			return head + "para con el remolque dentro de la zona de DESCARGA (%s)" % _k("brake")
		if not trailer.tips():
			return head + "mantén %s para descargar en el muelle (%d por sacar)" % [_k("dump"), in_bed]
		return head + "mantén %s para bascular y descargar en la zona" % _k("dump")
	if bed_x > PAD_ZONE.y:
		return head + "te has pasado la DESCARGA: recula %s con %s" % [_metres_text(bed_x - PAD_ZONE.y), _k("reverse")]
	var tip := ""
	for mx in obstacles.mounds:
		var dm: float = mx - x
		if dm > -300.0 and dm < 2400.0:
			tip = "  ·  [color=#ffd24a]montículo a %s: sube la suspensión (mantén %s)[/color]" % [_metres_text(maxf(0.0, dm)), _k("susp_up")] if truck.susp_len < truck.susp_max - 4.0 else "  ·  montículo: pasa despacio"
	for bx in obstacles.bridges:
		var db: float = bx - x
		if db > -200.0 and db < 2600.0:
			tip = _bridge_tip(maxf(0.0, db))
	var nw := rules.next_works(x)
	if tip == "" and not nw.is_empty() and float(nw.d) < 2000.0:
		tip = "  ·  " + ["semáforo de obras en verde a %s", "[color=#ffd24a]semáforo en ámbar a %s: frena[/color]", "[color=#ff6b5a]semáforo en ROJO a %s: para antes de la línea[/color]"][int(nw.state)] % _metres_text(float(nw.d))
	if tip == "" and truck.low_range and truck.gear >= 6 and absf(rad_to_deg(truck.chassis.rotation)) < 3.0:
		tip = "  ·  reductora puesta: en llano, para y quítala (%s) para ir más rápido" % _k("toggle_range")
	if tip == "" and sys.drive_min > RouteRules.TACHO_WARN_MIN:
		var nr := rules.next_rest(x)
		tip = "  ·  [color=#ff6b5a]tacógrafo: tienes que descansar%s[/color]" % ((" (área a %s, o para con el motor apagado)" % _metres_text(float(nr.x) - x)) if not nr.is_empty() else ": para, apaga el motor y pon el freno de mano")
	if tip == "" and runaway:
		tip = "  ·  [color=#ffd24a]bajada: pulsa %s para subir el retarder (ahora %s)[/color]" % [_k("retarder"), ["apagado", "freno motor", "posición 2", "posición 3"][truck.retarder]]
	if tip == "" and rules.over_time > 1.0:
		tip = "  ·  [color=#ff6b5a]vas a %d en un tramo de %d: frena[/color]" % [int(v / TruckSystems.PX_PER_KMH), rules.limit]
	if tip == "" and sys.fuel < sys.fuel_max * 0.25:
		var nf := rules.next_fuel(x)
		tip = "  ·  [color=#ff6b5a]gasóleo bajo%s[/color]" % ((": gasolinera a %s" % _metres_text(float(nf.x) - x)) if not nf.is_empty() else "")
		if sys.range_km() * MapDB.KM_PX < (float(nf.x) - x if not nf.is_empty() else 1.0e9):
			tip = "  ·  [color=#ff6b5a]no llegas a la gasolinera: para y pulsa %s (asistencia)[/color]" % _k("assist")
	if tip == "" and (sys.dmg_engine > 60.0 or sys.dmg_clutch > 75.0 or sys.dmg_diff > 80.0 or sys.dmg_brakes > 70.0):
		tip = "  ·  [color=#ff6b5a]avería grave: repara en la gasolinera o para y pulsa %s (asistencia)[/color]" % _k("assist")
	return head + "lleva la carga a DESCARGA →  faltan %s%s" % [_metres_text(PAD_ZONE.x - bed_x), tip]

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
	hud_root = root
	root.name = "HudRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)

	# Tarjeta del encargo (arriba a la izquierda)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", HudTheme.panel(10, 14.0, HudTheme.ACCENT))
	card.position = Vector2(14, 14)
	card.custom_minimum_size = Vector2(280, 0)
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
	# En la tarjeta solo lo que cambia la conducción: carga, firme y neumático. El resto de datos
	# (recorrido, entregadas, basculante…) se siguen calculando pero van en el ordenador de a bordo.
	var hidden := Control.new()
	hidden.visible = false
	root.add_child(hidden)
	for k in [["dist", "Recorrido"], ["load", "Carga"], ["deliv", "Entregadas"], ["lost", "Estado"], ["trailer", "Remolque"], ["tilt", "Basculante"], ["surf", "Firme"], ["tyre", "Neumáticos"]]:
		hud_vals[k[0]] = HudTheme.label("", 14, HudTheme.INK, HudTheme.FONT_SEMI)
		if k[0] in ["load", "lost", "surf", "tyre"]:
			grid.add_child(HudTheme.label(k[1], 13, HudTheme.INK_DIM))
			grid.add_child(hud_vals[k[0]])
		else:
			hidden.add_child(hud_vals[k[0]])
	var help := HudTheme.label("", 12, HudTheme.INK_FAINT)
	help.name = "Help"
	vb.add_child(help)
	hud_help = help

	# Línea de la ruta (arriba, entre la tarjeta del encargo y la leyenda)
	route_bar = RouteBar.new()
	route_bar.main = self
	route_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	route_bar.offset_left = 336
	route_bar.offset_right = -124
	route_bar.offset_top = 12
	route_bar.offset_bottom = 12 + RouteBar.H
	root.add_child(route_bar)

	# Guía: qué hay que hacer ahora mismo y con qué tecla (sobre el cuadro de instrumentos)
	guide_panel = PanelContainer.new()
	guide_panel.add_theme_stylebox_override("panel", HudTheme.panel(10, 16.0, HudTheme.ACCENT))
	guide_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	guide_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	guide_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	guide_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	guide_panel.offset_bottom = -(Dashboard.H_COMPACT + 14.0)
	guide_panel.offset_top = guide_panel.offset_bottom
	root.add_child(guide_panel)
	guide = RichTextLabel.new()
	guide.bbcode_enabled = true
	guide.fit_content = true
	guide.scroll_active = false
	guide.autowrap_mode = TextServer.AUTOWRAP_OFF
	guide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	guide.add_theme_font_override("normal_font", HudTheme.FONT_SEMI)
	guide.add_theme_font_override("bold_font", HudTheme.FONT_BOLD)
	guide.add_theme_font_size_override("normal_font_size", 17)
	guide.add_theme_font_size_override("bold_font_size", 17)
	guide_panel.add_child(guide)

	# Avisos (sobre el cuadro de instrumentos)
	msg_panel = PanelContainer.new()
	msg_panel.add_theme_stylebox_override("panel", HudTheme.panel(18, 18.0))
	msg_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	msg_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	msg_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	msg_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	msg_panel.offset_bottom = -(Dashboard.H_COMPACT + 66.0)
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
	dash.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	dash.offset_left = 6
	dash.offset_right = -6
	dash.offset_bottom = -6.0
	root.add_child(dash)
	_apply_dash_mode()

	# Ordenador de a bordo (Tab): sus páginas salen en la pantalla central del cuadro
	trip_pc = TripComputer.new()
	add_child(trip_pc)
	dash.trip_pc = trip_pc

	var wlayer := CanvasLayer.new()
	wlayer.layer = 2
	add_child(wlayer)
	wfx = WindshieldFx.new()
	wfx.env = env
	wfx.sys = sys
	wfx.truck = truck
	wlayer.add_child(wfx)

	# Leyenda de teclas (arriba a la derecha)
	legend_panel = PanelContainer.new()
	legend_panel.add_theme_stylebox_override("panel", HudTheme.panel(10, 12.0))
	legend_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	legend_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	legend_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	legend_panel.offset_right = -14
	legend_panel.offset_top = 80
	root.add_child(legend_panel)
	# Pestaña para plegar / desplegar la leyenda (también con F1); se recuerda entre partidas
	legend_tab = UiKit.button("", _toggle_legend, 14)
	legend_tab.focus_mode = Control.FOCUS_NONE
	legend_tab.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	legend_tab.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	legend_tab.offset_right = -14
	legend_tab.offset_top = 14
	legend_tab.offset_bottom = 46
	root.add_child(legend_tab)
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

## Cuadro compacto o completo (F3): cambia el alto del cuadro; la guía y la cámara lo siguen.
func _apply_dash_mode() -> void:
	dash.compact = Settings.compact_dash
	dash.custom_minimum_size = Vector2(Dashboard.W, dash.cur_h())
	dash.offset_top = -dash.cur_h() - 6.0
	dash.queue_redraw()

## Polvo, arena, nieve o agua que levantan las ruedas motrices y las del remolque.
func _update_dust() -> void:
	if Settings.effects <= 0:
		return
	var src: Array[RigidBody2D] = [truck.wheels[0]]
	if trailer.wheels.size() > 0:
		src.append(trailer.wheels[0])
	if _dust.is_empty():
		for i in src.size():
			var d := CPUParticles2D.new()
			d.texture = VehicleArt.smoke_texture()
			d.amount = 26 if Settings.effects >= 2 else 12
			d.lifetime = 0.9
			d.local_coords = false
			d.direction = Vector2(-1, -0.55)
			d.spread = 22.0
			d.gravity = Vector2(0, 60)
			d.initial_velocity_min = 40.0
			d.initial_velocity_max = 110.0
			d.scale_amount_min = 0.25
			d.scale_amount_max = 0.6
			var cu := Curve.new()
			cu.add_point(Vector2(0, 0.5))
			cu.add_point(Vector2(1, 1.6))
			d.scale_amount_curve = cu
			var g := Gradient.new()
			g.set_color(0, Color(1, 1, 1, 0.55))
			g.set_color(1, Color(1, 1, 1, 0.0))
			d.color_ramp = g
			d.z_index = 3
			d.emitting = false
			add_child(d)
			_dust.append(d)
	var v := truck.speed()
	var kmh := absf(v) / TruckSystems.PX_PER_KMH
	var wet: float = env.rain if env else 0.0
	var loose := surface != "asfalto"
	# En asfalto seco solo se levanta humo al patinar o al clavar frenos; mojado, agua pulverizada
	var spin := absf(truck.wheel_spin()) * Truck.WHEEL_R
	var slip := clampf((absf(spin - absf(v)) - 40.0) / 200.0, 0.0, 1.0)
	var amt := clampf(kmh / 45.0, 0.0, 1.0) * (1.0 if loose else wet) + slip
	var col: Color = Tyres.SURFACES.get(surface, Tyres.SURFACES.asfalto).color
	if not loose:
		col = Color(0.85, 0.9, 0.95) if wet > 0.1 and slip < 0.3 else Color(0.8, 0.8, 0.8)
	for i in _dust.size():
		var w: RigidBody2D = src[i]
		var d := _dust[i]
		var on_ground := w.global_position.y + Truck.WHEEL_R + 8.0 > height_at(w.global_position.x)
		d.global_position = w.global_position + Vector2(-8.0 * signf(v), Truck.WHEEL_R - 3.0)
		d.direction = Vector2(-signf(v) if absf(v) > 5.0 else -1.0, -0.55)
		d.modulate = Color(col.lightened(0.12), clampf(amt, 0.0, 1.0) * (0.75 if i == 0 else 0.55))
		d.emitting = on_ground and amt > 0.08 and (i == 0 or slip < 0.5)

func _refresh_legend() -> void:
	if not legend_label:
		return
	legend_panel.visible = Settings.show_legend
	if legend_tab:
		legend_tab.text = ("▾ Teclas (%s)" if Settings.show_legend else "▸ Teclas (%s)") % Settings.keys_text("legend")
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

func _toggle_legend() -> void:
	Settings.show_legend = not Settings.show_legend
	Settings.save()
	_refresh_legend()

# ---------------------------------------------------------------- autopilot (demo / tests)
func _autopilot(delta: float) -> Array:
	ap_timer += delta
	if test_log and sim_time > 300.0 + float(map.get("length", 10200.0)) / 60.0:
		print("AUTOPILOT ATASCADO t=%.1f x=%.0f motor=%.0f embrague=%.0f frenos=%.0f dif=%.0f" % [sim_time, truck.chassis.global_position.x, sys.dmg_engine, sys.dmg_clutch, sys.dmg_brakes, sys.dmg_diff])
		get_tree().quit()
	match ap_state:
		"load":
			# Avanza desde la nave hasta tener el remolque bajo el pórtico, para y carga
			if not loaded_once and "--cargado" in OS.get_cmdline_user_args():  # pruebas: capturas con carga desde el primer segundo
				load_cargo()
			if not ap_air_ok:
				ap_air_ok = truck.air_min() > Truck.AIR_SPRING + 0.3 and ap_timer > 1.0
				return [0.0, true, false]
			var bx := trailer.bed_center_global().x
			var target := (LOAD_ZONE.x + LOAD_ZONE.y) * 0.5
			if bx < target - 40.0 and not "--start-x" in str(OS.get_cmdline_user_args()):
				var vv := truck.speed()
				var want := clampf((target - bx) * 0.25, 25.0, 160.0)
				if vv > want + 10.0:
					return [0.0, true, false]
				return [1.0 if vv < want else 0.0, false, false]
			if absf(truck.speed()) > 8.0:
				return [0.0, true, false]
			load_cargo()
			ap_state = "drive"; ap_timer = 0.0
		"drive":
			var hinge_x := trailer.bed.global_position.x
			if hinge_x > PAD_ZONE.x + 200.0:
				ap_state = "stop"; ap_timer = 0.0
			else:
				var v := truck.speed()
				# Como haría un conductor: 4x4 en barro, nieve o arena; bloqueo en el barro a poca velocidad
				var at_mound := false
				for mx1 in obstacles.mounds:
					if truck.chassis.global_position.x > mx1 - 1100.0 and trailer.frame.global_position.x < mx1 + 400.0:
						at_mound = true
				# …y también en las rampas fuertes con firme suelto (como haría un conductor con carga)
				var steep := rad_to_deg(truck.chassis.rotation) < -4.0 and surface != "asfalto"
				if steep:
					ap_steep_t = 4.0
				ap_steep_t = maxf(0.0, ap_steep_t - delta)
				truck.awd = truck.awd_capable and (surface in ["barro", "nieve", "arena"] or at_mound or ap_steep_t > 0.0)
				# …y el bloqueo en barro, o en cualquier firme suelto en cuanto una rueda patina
				var slipping := false
				for w in truck.wheels:
					if absf(w.angular_velocity) * Truck.WHEEL_R > absf(v) * 1.3 + 40.0:
						slipping = true
				truck.diff_lock = absf(v) < 28.0 * TruckSystems.PX_PER_KMH and (surface == "barro" or (slipping and surface != "asfalto"))
				# Reductora: se quita en cuanto el terreno vuelve a ser llano (si no, va a paso de hombre)
				var near_mound := false
				for mx0 in obstacles.mounds:
					if truck.chassis.global_position.x > mx0 - 1100.0 and trailer.frame.global_position.x < mx0 + 400.0:
						near_mound = true
				if truck.low_range and not near_mound and absf(v) < 55.0 and truck.gear >= 4 and rad_to_deg(truck.chassis.rotation) > -3.0:
					truck.toggle_range()
				if not "--nosusp" in OS.get_cmdline_user_args():
					truck.susp_target = obstacles.suggested_susp(truck.chassis.global_position.x + 160.0, trailer.frame.global_position.x - 140.0)
				var tx := truck.chassis.global_position.x
				# Paradas: repostar con menos de medio depósito y descansar antes de que se acabe el tacógrafo
				if ap_stop_x < 0.0:
					var nf := rules.next_fuel(tx)
					var nr := rules.next_rest(tx)
					if sys.fuel < sys.fuel_max * 0.5 and not nf.is_empty() and float(nf.x) - tx > 900.0:
						ap_stop_x = float(nf.x)
					elif sys.drive_min > 20.0 and not nr.is_empty() and float(nr.x) - tx > 900.0:
						# ¿Llego a la siguiente parada (o a la descarga) sin pasarme del tacógrafo? Si no, descanso en esta.
						var nr2 := rules.next_rest(float(nr.x) + 100.0)
						var far: float = float(nr2.x) if not nr2.is_empty() else PAD_ZONE.x
						var avg := maxf(60.0, (tx - start_x) / maxf(1.0, sim_time))
						var need := (far - tx) / avg * rules.drive_rate
						if sys.drive_min + need > TruckSystems.DRIVE_LIMIT_MIN - 20.0:
							ap_stop_x = float(nr.x)
				var vmax := 480.0 if hinge_x < PAD_ZONE.x - 2600.0 else 200.0
				# Límite de velocidad (mirando 3 s por delante para frenar antes del cambio de tramo)
				var lim := mini(rules.limit, MapDB.limit_at(map, tx + absf(v) * 3.0))
				if not "--ignora-limites" in OS.get_cmdline_user_args():
					vmax = minf(vmax, (lim - 2) * TruckSystems.PX_PER_KMH)
				if ap_stop_x > 0.0:
					var ds := ap_stop_x - tx
					vmax = minf(vmax, maxf(30.0, ds * 0.22))
					if ds < 40.0:
						ap_state = "service"; ap_timer = 0.0
				vmax = minf(vmax, obstacles.approach_limit(truck.chassis.global_position.x + 160.0))
				vmax = minf(vmax, rules.works_speed(tx))
				# Montículo: como un conductor, llegar despacio y en marcha corta (con par), no lanzado en 8ª
				for mx in obstacles.mounds:
					if tx > mx - 1100.0 and trailer.frame.global_position.x < mx + 300.0:
						vmax = minf(vmax, 50.0)
				var sl := truck.susp_speed_limit()
				if sl > 0.0:
					vmax = minf(vmax, sl * TruckSystems.PX_PER_KMH - 10.0)
				if v > vmax + 12.0:
					return [0.0, true, false]
				return [1.0 if v < vmax else 0.0, false, false]
		"service":
			if absf(truck.speed()) > 4.0 and not handbrake:
				return [0.0, true, false]
			handbrake = true
			var full := sys.fuel >= sys.fuel_max - 0.01 and sys.adblue >= TruckSystems.ADBLUE_MAX - 0.01
			var on_pump := not rules.fuel_stop_at(truck.chassis.global_position.x).is_empty()
			var want_fuel := on_pump and not full and _cash() > 2      # sin dinero se va con lo que lleve
			var rest_needed := sys.drive_min > 0.0 and (sys.drive_min > RouteRules.TACHO_WARN_MIN - 90.0 or _ap_tacho_short(truck.chassis.global_position.x))
			var staying := want_fuel or (rest_needed and rules.can_rest_at(truck.chassis.global_position.x))
			# Para repostar, motor apagado (como manda la gasolinera)
			if want_fuel and truck.engine_running and ap_timer > 0.5:
				sys.ignition()
				_engine_off_park()
			ap_refuel = want_fuel and not truck.engine_running
			if ap_timer > 1.0 and not staying:
				if not truck.engine_running:
					# Arrancar otra vez: contacto, y al apagarse el precalentamiento, arranque
					if not sys.contact:
						sys.ignition()
					elif not truck.cranking and sys.preheat >= 1.0:
						sys.ignition()
					return [0.0, true, false]
				if test_log:
					print("AUTOPILOT PARADA x=%.0f gasoil=%.0f/%.0f tacografo=%.0f multas=%d" % [truck.chassis.global_position.x, sys.fuel, sys.fuel_max, sys.drive_min, rules.fines_total])
				handbrake = false
				auto_park = false
				ap_stop_x = -1.0
				ap_state = "drive"; ap_timer = 0.0
			return [0.0, true, false]
		"stop":
			if absf(truck.speed()) < 10.0 and ap_timer > 0.5:
				ap_state = "dump"; ap_timer = 0.0
			return [0.0, true, false]
		"dump":
			if ap_timer > 4.5 and (trailer.tips() or crates_in_bed() == 0 or ap_timer > 20.0):
				ap_state = "lower"; ap_timer = 0.0
			return [0.0, true, true]
		"lower":
			if ap_timer > 3.0:
				ap_state = "done"
				if test_log:
					print("AUTOPILOT FIN t=%.1f entregadas=%d perdidas=%d bajos=%.0f%% motor=%.0f embrague=%.0f frenos=%.0f dif=%.0f gasoil=%.0f/%.0f multas=%d (%d) repostado=%.0fL tacografo=%.0f carga=%.0f%% golpe_max=%.0f desgaste=%.2f" % [sim_time, delivered, lost, sys.dmg_chassis, sys.dmg_engine, sys.dmg_clutch, sys.dmg_brakes, sys.dmg_diff, sys.fuel, sys.fuel_max, rules.fines_total, rules.fines.size(), rules.fuel_litres, sys.drive_min, cargo_cond, _shock_max, _wear_trip])
					for f in rules.fines:
						print("  MULTA ", f.amount, " ", f.reason)
					get_tree().quit()
			return [0.0, true, false]
	return [0.0, true, false]

## Autopiloto: ¿se acabaría el tacógrafo antes de la parada siguiente (o de la descarga)? Entonces
## descansa ya en esta (las paradas para repostar, ahora más frecuentes, también sirven).
func _ap_tacho_short(tx: float) -> bool:
	var nr := rules.next_rest(tx + 100.0)
	var far: float = float(nr.x) if not nr.is_empty() else PAD_ZONE.x
	var avg := maxf(60.0, (tx - start_x) / maxf(1.0, sim_time))
	return sys.drive_min + (far - tx) / avg * rules.drive_rate > TruckSystems.DRIVE_LIMIT_MIN - 20.0

# ---------------------------------------------------------------- partida
func _setup_job() -> void:
	job = Game.current_job if Game.has_game() else {}
	if not job.is_empty():
		spec = Game.active_spec()
		map = MapDB.for_job(job)
	elif "--map" in str(OS.get_cmdline_user_args()):
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--map="):
				map = MapDB.get_map(a.substr(6))
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--dist="):         # pruebas: corta / media / larga
				map = MapDB.scaled(map, float(MapDB.DIST[a.substr(7)][0]))
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--truck="):
				spec = TruckDB.get_spec(a.substr(8))
	else:
		map = MapDB.get_map("travesia")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--truck=") and spec.is_empty():
			spec = TruckDB.get_spec(a.substr(8))
	if not job.is_empty():
		var ci := JobBoard.cargo_info(str(job.get("cargo", "")))
		trailer_kind = ci.trailer
		cargo_art = int(ci.art)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--carga-tipo="):   # pruebas: nombre de la carga (elige remolque y dibujo)
			var ci2 := JobBoard.cargo_info(a.substr(13))
			trailer_kind = ci2.trailer
			cargo_art = int(ci2.art)
	cargo_sens = JobBoard.cargo_sens(str(job.get("cargo", "")), trailer_kind, bool(job.get("fragile", false)))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--carga-tipo="):
			cargo_sens = JobBoard.cargo_sens(a.substr(13), trailer_kind, false)
	var length: float = map.get("length", 10200.0)
	# Ruta procedimental: cada encargo trae su semilla (la misma semilla = la misma ruta)
	var seed_v := int(job.get("seed", MapDB.seed_for(map)))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			seed_v = int(a.substr(7))
	MapDB.build_layout(map, seed_v)
	WorldArt.route_seed = seed_v
	WorldArt.obstacle_xs = [] if flat_test else MapDB.mounds(map) + MapDB.bridges(map)
	WORLD_X = Vector2(-2100.0, length)
	PAD_ZONE = Vector2(length - 1950.0, length - 1250.0)
	WorldArt.set_theme(map.get("theme", "mixed"), map.get("surface", "tierra"))
	match map.get("theme", "mixed"):
		"forest", "snow", "mud":
			WorldArt.DESERT_A = 1.0e6
			WorldArt.DESERT_B = 1.0e6 + 700.0
		"desert":
			WorldArt.DESERT_A = -1.0e6
			WorldArt.DESERT_B = -1.0e6 + 700.0
		_:
			WorldArt.DESERT_A = snappedf(length * 0.45, 100.0)
			WorldArt.DESERT_B = WorldArt.DESERT_A + 700.0

## Neumáticos del camión: de la partida, o en pruebas el recomendado del mapa (o --tyre=, --cadenas).
func _setup_tyres(args: PackedStringArray) -> void:
	if Game.has_game() and not job.is_empty():
		var ts := Game.active_tyres()
		tyre = ts.fit
		chains_owned = ts.chains
		tyre_wear = Game.tyre_wear(Game.data.active)
	else:
		tyre = map.get("tyre_rec", "carretera")
		chains_owned = true
		for a in args:
			if a.begins_with("--tyre="):
				tyre = a.substr(7)
	tyre_lvl = int(_upgrades().get("neumaticos", 0))
	chains_on = "--cadenas" in args
	if map.get("surface", "") == "nieve" and not Game.has_game() and tyre != "invierno" and "--sin-cadenas" not in args:
		chains_on = true

func _toggle_chains() -> void:
	if not chains_owned:
		show_msg("Este camión no tiene cadenas (se compran en el Taller)")
		return
	if absf(truck.speed()) > 3.0:
		show_msg("Para el camión para poner o quitar las cadenas")
		return
	chains_on = not chains_on
	show_msg(("Cadenas puestas: máx. %d km/h" % int(Tyres.CHAINS_KMH)) if chains_on else "Cadenas quitadas")

func _upgrades() -> Dictionary:
	return Game.active_upgrades() if Game.has_game() else {}

func _cash() -> int:
	return Game.money() if Game.has_game() else money

func _pay(v: int) -> void:
	if Game.has_game():
		Game.add_money(-v)
	else:
		money -= v

func _update_job(delta: float) -> void:
	if job.is_empty() or job_closed:
		return
	job_time += delta
	# Terminado: se cargó y ya no queda ninguna caja (entregadas o perdidas)
	if loaded_once and crates.is_empty():
		_close_job(false)

func _job_damage() -> float:
	var before := float(Game.data.get("owned", {}).get(spec.id, {}).get("damage", 0.0))
	return maxf(0.0, minf(100.0, sys.damage_total() * 0.5) - before)

## Estado del camión que se guarda entre encargos: depósitos (fracción) y averías por sistema.
func truck_state() -> Dictionary:
	return {"fuel": sys.fuel / maxf(1.0, sys.fuel_max), "adblue": sys.adblue / TruckSystems.ADBLUE_MAX,
		"dmg": {"engine": sys.dmg_engine, "clutch": sys.dmg_clutch, "brakes": sys.dmg_brakes,
			"diff": sys.dmg_diff, "chassis": sys.dmg_chassis}}

func _close_job(abandoned: bool) -> void:
	if job_closed:
		return
	job_closed = true
	var res := {
		"delivered": delivered, "lost": lost, "total": int(job.crates), "seconds": job_time,
		"damage": _job_damage(), "km": (truck.chassis.global_position.x - start_x) / PX_PER_M / 1000.0 * 10.0,
		"abandoned": abandoned, "trip": rules.trip_summary(), "state": truck_state(),
		"cargo": cargo_cond, "tyre_wear": _wear_trip,
		"route_km": (truck.chassis.global_position.x - start_x) / TruckSystems.PX_PER_KMH / 3600.0,
	}
	var out := Game.finish_job(res)
	if abandoned:
		_go_hub()
		return
	show_msg("Encargo completado: %s. Volviendo a la base…" % UiKit.money_text(int(out.get("net", 0))))
	var tw := create_tween()
	tw.tween_interval(3.0)
	tw.tween_callback(_go_hub)

func _go_hub() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://hub.tscn")

func _open_pause() -> void:
	if is_instance_valid(pause_menu) or is_instance_valid(menu):
		return
	pause_menu = PauseMenu.new()
	pause_menu.main = self
	add_child(pause_menu)
