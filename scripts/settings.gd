class_name Settings
extends RefCounted
## Opciones del juego: teclas, gráficos, sonido (por buses) y ajustes de juego.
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
	["chains", "Cadenas para nieve (parado)", [KEY_8]],
	["cruise", "Control de crucero", [KEY_C]],
	["cruise_up", "Crucero / limitador + (toque 1, mantener 5)", [KEY_EQUAL]],
	["cruise_down", "Crucero / limitador − (toque 1, mantener 5)", [KEY_MINUS]],
	["limiter", "Limitador sí / no", [KEY_9]],
	["limiter_road", "Limitador al límite de la vía", [KEY_0]],
	["limiter_auto", "Limitador automático (sigue la vía)", [KEY_6]],
	["trip_computer", "Ordenador de a bordo (páginas del cuadro)", [KEY_TAB]],
	["susp_up", "Subir suspensión (mantener)", [KEY_U]],
	["susp_down", "Bajar suspensión (mantener)", [KEY_J]],
	["susp_preset", "Suspensión baja / normal / alta", [KEY_I]],
	["lights", "Luces: posición → cruce → apagar", [KEY_O]],
	["high_beam", "Luces largas", [KEY_B]],
	["hazards", "Luces de emergencia", [KEY_X]],
	["beacon", "Rotativo", [KEY_7]],
	["horn", "Claxon (mantener)", [KEY_Y]],
	["air_horn", "Bocina de aire (mantener)", [KEY_P]],
	["wipers", "Limpiaparabrisas", [KEY_W]],
	["hitch", "Enganchar / soltar remolque", [KEY_H]],
	["load", "Cargar cajas", [KEY_L]],
	["dump", "Bascular (mantener)", [KEY_E]],
	["refuel", "Repostar (mantener, en la gasolinera)", [KEY_F]],
	["repair", "Reparar (en la gasolinera)", [KEY_1]],
	["assist", "Llamar a la asistencia en carretera", [KEY_2]],
	["flip", "Enderezar camión", [KEY_T]],
	["reset", "Reiniciar", [KEY_R]],
	["legend", "Mostrar / ocultar leyenda", [KEY_F1]],
	["dash_mode", "Cuadro compacto / completo", [KEY_F3]],
	["music_next", "Música: siguiente tema", [KEY_F2]],
	["menu", "Menú de opciones", [KEY_ESCAPE]],
]

## Grupos para la leyenda en pantalla
const GROUPS := [
	["MOTOR Y CONDUCCIÓN", ["ignition", "accelerate", "brake", "reverse", "handbrake", "retarder"]],
	["CAMBIO Y TRACCIÓN", ["shift_up", "shift_down", "neutral", "toggle_auto", "toggle_awd", "diff_lock", "toggle_range", "chains"]],
	["CRUCERO Y LIMITADOR", ["cruise", "cruise_up", "cruise_down", "limiter", "limiter_road", "limiter_auto"]],
	["SUSPENSIÓN NEUMÁTICA", ["susp_up", "susp_down", "susp_preset"]],
	["LUCES Y ACCESORIOS", ["lights", "high_beam", "hazards", "beacon", "horn", "air_horn", "wipers"]],
	["REMOLQUE Y CARGA", ["hitch", "load", "dump", "refuel", "repair", "assist"]],
	["OTROS", ["trip_computer", "flip", "reset", "legend", "dash_mode", "music_next", "menu"]],
]

const RESOLUTIONS := [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3840, 2160)]

static var resolution := Vector2i(1280, 720)
static var fullscreen := false
static var handbrake_toggle := false     # false = mantener pulsado, true = pulsar para poner/quitar
static var volume := 0.8
static var show_legend := false     # la leyenda de teclas empieza plegada (F1)
static var compact_dash := true      # cuadro compacto (F3 despliega el completo)
static var zoom := 0.95                 # zoom de la cámara (más = camión más grande)
# Gráficos
static var vsync := true
static var max_fps := 0                  # 0 = sin límite
static var effects := 2                  # 0 bajo, 1 medio, 2 alto (partículas, luces, lluvia)
static var borderless := false
# Sonido (0..1 por bus)
static var vol_master := 0.9
static var vol_engine := 0.85
static var vol_sfx := 0.8
static var vol_ambient := 0.7
static var vol_music := 0.5
# Juego
static var assist := true                # conducción asistida: arranque, luces y limpias automáticos
static var default_auto := true          # caja automática al empezar
static var difficulty := 1               # 0 relajado, 1 normal, 2 realista (consumo y daños)
# Limitador y ordenador de a bordo (se recuerdan entre partidas)
static var limiter_on := true
static var limiter_auto := false
static var limiter_kmh := 90.0
static var computer_page := 0            # página del ordenador en el cuadro (0 = resumen)

const BUS_ENGINE := "Motor"
const BUS_SFX := "Efectos"
const BUS_AMBIENT := "Ambiente"
const BUS_MUSIC := "Musica"
const FPS_OPTIONS := [0, 30, 60, 120, 144, 240]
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
		KEY_TAB: return "Tab"
	return OS.get_keycode_string(code)

## Mando (fijo, además del teclado): gatillos para acelerar y frenar, y lo esencial en los botones.
const PAD_BUTTONS := {
	"handbrake": JOY_BUTTON_A, "dump": JOY_BUTTON_B, "hitch": JOY_BUTTON_X, "load": JOY_BUTTON_Y,
	"shift_up": JOY_BUTTON_RIGHT_SHOULDER, "shift_down": JOY_BUTTON_LEFT_SHOULDER,
	"menu": JOY_BUTTON_START, "ignition": JOY_BUTTON_BACK,
	"susp_up": JOY_BUTTON_DPAD_UP, "susp_down": JOY_BUTTON_DPAD_DOWN,
	"retarder": JOY_BUTTON_DPAD_LEFT, "lights": JOY_BUTTON_DPAD_RIGHT,
	"refuel": JOY_BUTTON_RIGHT_STICK, "horn": JOY_BUTTON_LEFT_STICK,
}
const PAD_AXES := {"accelerate": JOY_AXIS_TRIGGER_RIGHT, "brake": JOY_AXIS_TRIGGER_LEFT}

static func _set_keys(action: String, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.2)
	InputMap.action_erase_events(action)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = int(k)
		InputMap.action_add_event(action, ev)
	if PAD_BUTTONS.has(action):
		var jb := InputEventJoypadButton.new()
		jb.button_index = PAD_BUTTONS[action]
		InputMap.action_add_event(action, jb)
	if PAD_AXES.has(action):
		var jm := InputEventJoypadMotion.new()
		jm.axis = PAD_AXES[action]
		jm.axis_value = 1.0
		InputMap.action_add_event(action, jm)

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
			var ks = cfg.get_value("teclas", a[0]) if cfg.has_section_key("teclas", a[0]) else null
			if ks is Array and ks.size() > 0:
				_set_keys(a[0], ks)
		resolution = cfg.get_value("video", "resolucion", resolution)
		fullscreen = cfg.get_value("video", "pantalla_completa", fullscreen)
		handbrake_toggle = cfg.get_value("control", "freno_mano_alterna", handbrake_toggle)
		volume = cfg.get_value("audio", "volumen", volume)
		# Ajustes de antes de la pantalla limpia: la leyenda vuelve a empezar plegada (una sola vez)
		if cfg.get_value("version", "hud", 1) >= 2:
			show_legend = cfg.get_value("control", "leyenda", show_legend)
			compact_dash = cfg.get_value("control", "cuadro_compacto", compact_dash)
		zoom = cfg.get_value("video", "zoom", zoom)
		vsync = cfg.get_value("video", "vsync", vsync)
		max_fps = cfg.get_value("video", "max_fps", max_fps)
		effects = cfg.get_value("video", "efectos", effects)
		borderless = cfg.get_value("video", "sin_bordes", borderless)
		vol_master = cfg.get_value("audio", "general", vol_master)
		vol_engine = cfg.get_value("audio", "motor", volume)
		vol_sfx = cfg.get_value("audio", "efectos", vol_sfx)
		vol_ambient = cfg.get_value("audio", "ambiente", vol_ambient)
		vol_music = cfg.get_value("audio", "musica", vol_music)
		default_auto = cfg.get_value("juego", "caja_auto", default_auto)
		assist = cfg.get_value("juego", "asistida", assist)
		difficulty = cfg.get_value("juego", "dificultad", difficulty)
		limiter_on = cfg.get_value("juego", "limitador", limiter_on)
		limiter_auto = cfg.get_value("juego", "limitador_auto", limiter_auto)
		limiter_kmh = cfg.get_value("juego", "limitador_kmh", limiter_kmh)
		computer_page = cfg.get_value("juego", "ordenador", computer_page)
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
	cfg.set_value("control", "cuadro_compacto", compact_dash)
	cfg.set_value("version", "hud", 2)
	cfg.set_value("audio", "volumen", volume)
	cfg.set_value("version", "teclas", 2)
	cfg.set_value("video", "zoom", zoom)
	cfg.set_value("video", "auto_resolucion_v2", true)
	cfg.set_value("video", "vsync", vsync)
	cfg.set_value("video", "max_fps", max_fps)
	cfg.set_value("video", "efectos", effects)
	cfg.set_value("video", "sin_bordes", borderless)
	cfg.set_value("audio", "general", vol_master)
	cfg.set_value("audio", "motor", vol_engine)
	cfg.set_value("audio", "efectos", vol_sfx)
	cfg.set_value("audio", "ambiente", vol_ambient)
	cfg.set_value("audio", "musica", vol_music)
	cfg.set_value("juego", "caja_auto", default_auto)
	cfg.set_value("juego", "asistida", assist)
	cfg.set_value("juego", "dificultad", difficulty)
	cfg.set_value("juego", "limitador", limiter_on)
	cfg.set_value("juego", "limitador_auto", limiter_auto)
	cfg.set_value("juego", "limitador_kmh", limiter_kmh)
	cfg.set_value("juego", "ordenador", computer_page)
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
	Engine.max_fps = max_fps
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, borderless and not fullscreen)
	if fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(resolution)
		var screen := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
		DisplayServer.window_set_position(screen.position + (screen.size - resolution) / 2)

## Crea los buses de sonido (si no existen) y aplica los volúmenes.
static func apply_audio() -> void:
	for b in [BUS_ENGINE, BUS_SFX, BUS_AMBIENT, BUS_MUSIC]:
		if AudioServer.get_bus_index(b) < 0:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, b)
			AudioServer.set_bus_send(i, "Master")
	_bus_vol("Master", vol_master)
	_bus_vol(BUS_ENGINE, vol_engine)
	_bus_vol(BUS_SFX, vol_sfx)
	_bus_vol(BUS_AMBIENT, vol_ambient)
	_bus_vol(BUS_MUSIC, vol_music)

static func _bus_vol(bus: String, v: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i >= 0:
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.0001)))
		AudioServer.set_bus_mute(i, v <= 0.001)

## Daños y consumo según la dificultad.
static func damage_scale() -> float:
	return [0.5, 1.0, 1.5][clampi(difficulty, 0, 2)]

static func fuel_scale() -> float:
	return [0.6, 1.0, 1.25][clampi(difficulty, 0, 2)]
