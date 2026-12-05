class_name OptionsMenu
extends CanvasLayer
## Opciones con pestañas: Gráficos, Sonido, Controles y Juego. Se abre desde el menú principal
## y desde la pausa. Pausa el juego mientras está abierto (si no viene del menú principal).

signal changed
signal closed

var from_main_menu := false
var panel: PanelContainer
var key_buttons := {}
var waiting_action := ""

func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not from_main_menu:
		get_tree().paused = true
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	panel = UiKit.panel()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.custom_minimum_size = Vector2(780, 620)
	add_child(panel)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	panel.add_child(root)
	root.add_child(UiKit.title("OPCIONES", 30))

	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tabs.add_theme_font_override("font", HudTheme.FONT_SEMI)
	tabs.add_theme_font_size_override("font_size", 18)
	root.add_child(tabs)
	tabs.add_child(_graphics_tab())
	tabs.add_child(_sound_tab())
	tabs.add_child(_controls_tab())
	tabs.add_child(_game_tab())

	var back := UiKit.button("Volver (Esc)", close, 20, true)
	back.size_flags_horizontal = Control.SIZE_SHRINK_END
	root.add_child(back)

# ---------------------------------------------------------------- pestañas
func _page(name_: String) -> GridContainer:
	var sc := ScrollContainer.new()
	sc.name = name_
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var m := MarginContainer.new()
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 12)
	sc.add_child(m)
	var g := GridContainer.new()
	g.columns = 2
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.add_theme_constant_override("h_separation", 24)
	g.add_theme_constant_override("v_separation", 10)
	m.add_child(g)
	return g

func _tab_root(g: GridContainer) -> Control:
	return g.get_parent().get_parent()

func _graphics_tab() -> Control:
	var g := _page("Gráficos")
	_row(g, "Resolución de ventana", _options(
		Settings.RESOLUTIONS.map(func(r): return "%d × %d" % [r.x, r.y]),
		maxi(0, Settings.RESOLUTIONS.find(Settings.resolution)),
		func(i): Settings.resolution = Settings.RESOLUTIONS[i]))
	_row(g, "Pantalla completa", _check(Settings.fullscreen, func(on): Settings.fullscreen = on))
	_row(g, "Ventana sin bordes", _check(Settings.borderless, func(on): Settings.borderless = on))
	_row(g, "Sincronización vertical (VSync)", _check(Settings.vsync, func(on): Settings.vsync = on))
	_row(g, "Límite de FPS", _options(
		Settings.FPS_OPTIONS.map(func(f): return "Sin límite" if f == 0 else str(f)),
		maxi(0, Settings.FPS_OPTIONS.find(Settings.max_fps)),
		func(i): Settings.max_fps = Settings.FPS_OPTIONS[i]))
	_row(g, "Calidad de efectos", _options(["Baja", "Media", "Alta"], Settings.effects,
		func(i): Settings.effects = i))
	_row(g, "Zoom de la cámara", _slider(0.6, 1.4, 0.05, Settings.zoom, func(v): Settings.zoom = v))
	var note := HudTheme.label("En pantallas 4K el juego escala la interfaz solo: elige la resolución de ventana o pantalla completa.", 14, HudTheme.INK_FAINT)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(320, 0)
	g.add_child(note)
	return _tab_root(g)

func _sound_tab() -> Control:
	var g := _page("Sonido")
	_row(g, "Volumen general", _slider(0, 1, 0.05, Settings.vol_master, func(v): Settings.vol_master = v))
	_row(g, "Motor", _slider(0, 1, 0.05, Settings.vol_engine, func(v): Settings.vol_engine = v))
	_row(g, "Efectos (aire, frenos, caja, claxon)", _slider(0, 1, 0.05, Settings.vol_sfx, func(v): Settings.vol_sfx = v))
	_row(g, "Ambiente (lluvia, viento, rodadura)", _slider(0, 1, 0.05, Settings.vol_ambient, func(v): Settings.vol_ambient = v))
	_row(g, "Música", _slider(0, 1, 0.05, Settings.vol_music, func(v): Settings.vol_music = v))
	_row(g, "Sonido del motor", _options(["Sintetizado (sigue las vueltas)", "Bucles grabados (experimental)"], 1 if Settings.engine_recorded else 0,
		func(i): Settings.engine_recorded = i == 1))
	return _tab_root(g)

func _controls_tab() -> Control:
	var g := _page("Controles")
	_row(g, "Freno de mano", _options(["Mantener pulsado", "Pulsar para poner / quitar"], 1 if Settings.handbrake_toggle else 0,
		func(i): Settings.handbrake_toggle = i == 1))
	_row(g, "Mostrar leyenda de teclas (F1)", _check(Settings.show_legend, func(on): Settings.show_legend = on))
	var kt := HudTheme.label("Haz clic en una tecla y pulsa la nueva", 15, HudTheme.INK_DIM)
	g.add_child(kt)
	g.add_child(UiKit.button("Restaurar teclas", func():
		Settings.reset_keys()
		_refresh_keys()
		_apply(), 16))
	for a in Settings.ACTIONS:
		var l := HudTheme.label(a[1], 16, HudTheme.INK)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g.add_child(l)
		var b := Button.new()
		UiKit.style_button(b, 16)
		b.custom_minimum_size = Vector2(200, 0)
		b.pressed.connect(_start_rebind.bind(a[0]))
		g.add_child(b)
		key_buttons[a[0]] = b
	_refresh_keys()
	return _tab_root(g)

func _game_tab() -> Control:
	var g := _page("Juego")
	_row(g, "Caja de cambios al empezar", _options(["Automática", "Manual"], 0 if Settings.default_auto else 1,
		func(i): Settings.default_auto = i == 0))
	_row(g, "Dificultad", _options(["Relajada (menos daños y consumo)", "Normal", "Realista (más daños y consumo)"], Settings.difficulty,
		func(i): Settings.difficulty = i))
	return _tab_root(g)

# ---------------------------------------------------------------- controles
func _row(g: GridContainer, text: String, ctl: Control) -> void:
	var l := HudTheme.label(text, 17, HudTheme.INK)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.add_child(l)
	g.add_child(ctl)

func _options(items: Array, sel: int, cb: Callable) -> OptionButton:
	var o := OptionButton.new()
	o.add_theme_font_size_override("font_size", 16)
	for it in items:
		o.add_item(str(it))
	o.selected = sel
	o.custom_minimum_size = Vector2(280, 0)
	o.item_selected.connect(func(i):
		cb.call(i)
		_apply())
	return o

func _check(on: bool, cb: Callable) -> CheckButton:
	var c := CheckButton.new()
	c.button_pressed = on
	c.toggled.connect(func(v):
		cb.call(v)
		_apply())
	return c

func _slider(a: float, b: float, step: float, v: float, cb: Callable) -> HSlider:
	var s := HSlider.new()
	s.min_value = a
	s.max_value = b
	s.step = step
	s.value = v
	s.custom_minimum_size = Vector2(280, 24)
	s.value_changed.connect(func(x):
		cb.call(x)
		_apply())
	return s

func _apply() -> void:
	Settings.save()
	Settings.apply_video()
	Settings.apply_audio()
	changed.emit()

func _refresh_keys() -> void:
	for action in key_buttons:
		key_buttons[action].text = "Pulsa una tecla…" if action == waiting_action else Settings.keys_text(action)

func _start_rebind(action: String) -> void:
	waiting_action = action
	_refresh_keys()

func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if waiting_action != "":
		var code: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
		if code == KEY_ESCAPE and waiting_action != "menu":
			waiting_action = ""            # cancelar
		else:
			Settings.rebind(waiting_action, code)
			waiting_action = ""
			changed.emit()
		_refresh_keys()
		get_viewport().set_input_as_handled()
	elif event.is_action("menu") or event.keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()

func close() -> void:
	if not from_main_menu:
		get_tree().paused = false
	closed.emit()
	queue_free()
