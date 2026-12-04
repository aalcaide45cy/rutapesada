class_name Settings
extends RefCounted
## Opciones del juego: teclas, resolución, modo del freno de mano y volumen.
## Se guardan en user://ajustes.cfg (en Windows: %APPDATA%\Godot\app_userdata\Ruta Pesada).

const PATH := "user://ajustes.cfg"

## [acción, descripción, teclas por defecto]
const ACTIONS := [
	["ignition", "Contacto / arrancar / parar motor", [KEY_K]],
	["accelerate", "Acelerar", [KEY_D, KEY_RIGHT]],
	["reverse", "Freno (también)", [KEY_A, KEY_LEFT]],
	["brake", "Freno de servicio", [KEY_S, KEY_DOWN]],
	["handbrake", "Freno de mano", [KEY_SPACE]],
	["retarder", "Freno motor / retarder (0-3)", [KEY_V]],
	["shift_up", "Subir marcha · selector N→D", [KEY_Q]],
	["shift_down", "Bajar marcha · selector D→N→R", [KEY_Z]],
	["neutral", "Punto muerto", [KEY_N]],
	["toggle_auto", "Cambio automático / manual", [KEY_M]],
	["toggle_awd", "Tracción 4x4 / 4x2", [KEY_4]],
	["diff_lock", "Bloqueo de diferencial", [KEY_5]],
	["toggle_range", "Reductora (parado)", [KEY_G]],
	["cruise", "Control de crucero", [KEY_C]],
	["cruise_up", "Crucero +5 km/h", [KEY_EQUAL]],
	["cruise_down", "Crucero −5 km/h", [KEY_MINUS]],
	["limiter", "Limitador 90 km/h", [KEY_9]],
	["susp_up", "Subir suspensión (mantener)", [KEY_U]],
	["susp_down", "Bajar suspensión (mantener)", [KEY_J]],
	["susp_preset", "Suspensión baja / normal / alta", [KEY_I]],
	["lights", "Luces: posición → cruce → apagar", [KEY_O]],
	["high_beam", "Luces largas", [KEY_B]],
	["ind_left", "Intermitente izquierdo", [KEY_COMMA]],
	["ind_right", "Intermitente derecho", [KEY_PERIOD]],
	["hazards", "Luces de emergencia", [KEY_X]],
	["beacon", "Rotativo", [KEY_7]],
	["horn", "Claxon (mantener)", [KEY_Y]],
	["air_horn", "Bocina de aire (mantener)", [KEY_P]],
	["wipers", "Limpiaparabrisas", [KEY_W]],
	["hitch", "Enganchar / soltar remolque", [KEY_H]],
	["load", "Cargar cajas", [KEY_L]],
	["dump", "Bascular (mantener)", [KEY_E]],
	["refuel", "Repostar / reparar (gasolinera)", [KEY_F]],
	["flip", "Enderezar camión", [KEY_T]],
	["reset", "Reiniciar", [KEY_R]],
	["legend", "Mostrar / ocultar leyenda", [KEY_F1]],
	["menu", "Menú de opciones", [KEY_ESCAPE]],
]

## Grupos para la leyenda en pantalla
const GROUPS := [
	["MOTOR Y CONDUCCIÓN", ["ignition", "accelerate", "brake", "reverse", "handbrake", "retarder"]],
	["CAMBIO Y TRACCIÓN", ["shift_up", "shift_down", "neutral", "toggle_auto", "toggle_awd", "diff_lock", "toggle_range"]],
	["CRUCERO", ["cruise", "cruise_up", "cruise_down", "limiter"]],
	["SUSPENSIÓN NEUMÁTICA", ["susp_up", "susp_down", "susp_preset"]],
	["LUCES Y ACCESORIOS", ["lights", "high_beam", "ind_left", "ind_right", "hazards", "beacon", "horn", "air_horn", "wipers"]],
	["REMOLQUE Y CARGA", ["hitch", "load", "dump", "refuel"]],
	["OTROS", ["flip", "reset", "legend", "menu"]],
]

const RESOLUTIONS := [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3840, 2160)]

static var resolution := Vector2i(1280, 720)
static var fullscreen := false
static var handbrake_toggle := false     # false = mantener pulsado, true = pulsar para poner/quitar
static var volume := 0.8
static var show_legend := true
static var zoom := 0.95                 # zoom de la cámara (más = camión más grande)
static var _loaded := false

static func label_of(action: String) -> String:
	for a in ACTIONS:
		if a[0] == action:
			return a[1]
	return action

static func keys_text(action: String) -> String:
	var names: PackedStringArray = []
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey:
			var code: int = ev.physical_keycode if ev.physical_keycode != 0 else ev.keycode
			names.append(key_name(code))
	return " / ".join(names) if names.size() > 0 else "—"

static func key_name(code: int) -> String:
	match code:
		KEY_SPACE: return "Espacio"
		KEY_ESCAPE: return "Esc"
		KEY_LEFT: return "←"
		KEY_RIGHT: return "→"
		KEY_UP: return "↑"
		KEY_DOWN: return "↓"
		KEY_SHIFT: return "Mayús"
		KEY_CTRL: return "Ctrl"
		KEY_ENTER: return "Intro"
		KEY_COMMA: return ","
		KEY_PERIOD: return "."
		KEY_MINUS: return "-"
		KEY_EQUAL: return "+"
	return OS.get_keycode_string(code)

static func _set_keys(action: String, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	InputMap.action_erase_events(action)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = int(k)
		InputMap.action_add_event(action, ev)

static func current_keys(action: String) -> Array:
	var out := []
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey:
			out.append(ev.physical_keycode)
	return out

static func reset_keys() -> void:
	for a in ACTIONS:
		_set_keys(a[0], a[2])

## Asigna una tecla nueva a una acción (sustituye a las anteriores).
## Si otra acción usaba esa tecla, se le quita para evitar conflictos.
static func rebind(action: String, code: int) -> void:
	for a in ACTIONS:
		if a[0] != action:
			var ks := current_keys(a[0])
			if code in ks:
				ks.erase(code)
				_set_keys(a[0], ks)
	_set_keys(action, [code])
	save()

static func load_all() -> void:
	reset_keys()
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		for a in ACTIONS:
			if cfg.get_value("version", "teclas", 1) < 2:
				break                      # teclas de una versión antigua: se usan las nuevas por defecto
			var ks = cfg.get_value("teclas", a[0], null)
			if ks is Array and ks.size() > 0:
				_set_keys(a[0], ks)
		resolution = cfg.get_value("video", "resolucion", resolution)
		fullscreen = cfg.get_value("video", "pantalla_completa", fullscreen)
		handbrake_toggle = cfg.get_value("control", "freno_mano_alterna", handbrake_toggle)
		volume = cfg.get_value("audio", "volumen", volume)
		show_legend = cfg.get_value("control", "leyenda", show_legend)
		zoom = cfg.get_value("video", "zoom", zoom)
	if cfg.get_value("video", "auto_resolucion_v2", false) != true:
		_pick_resolution_for_screen()
		save()
	_loaded = true

static func save() -> void:
	var cfg := ConfigFile.new()
	for a in ACTIONS:
		cfg.set_value("teclas", a[0], current_keys(a[0]))
	cfg.set_value("video", "resolucion", resolution)
	cfg.set_value("video", "pantalla_completa", fullscreen)
	cfg.set_value("control", "freno_mano_alterna", handbrake_toggle)
	cfg.set_value("control", "leyenda", show_legend)
	cfg.set_value("audio", "volumen", volume)
	cfg.set_value("version", "teclas", 2)
	cfg.set_value("video", "zoom", zoom)
	cfg.set_value("video", "auto_resolucion_v2", true)
	cfg.save(PATH)

## Primera vez: elige la ventana más grande que quepa en la pantalla (en 4K, 2560×1440;
## si la pantalla es 4K o mayor y no cabe, pantalla completa).
static func _pick_resolution_for_screen() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var scr := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen()).size
	var best := RESOLUTIONS[0]
	for r in RESOLUTIONS:
		if r.x <= scr.x * 0.92 and r.y <= scr.y * 0.92:
			best = r
	resolution = best

static func apply_video() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(resolution)
		var screen := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
		DisplayServer.window_set_position(screen.position + (screen.size - resolution) / 2)
