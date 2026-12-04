class_name OptionsMenu
extends CanvasLayer
## Menú de opciones (Esc): resolución, pantalla completa, modo del freno de mano,
## volumen, leyenda y teclas personalizables. Pausa el juego mientras está abierto.

signal changed
signal closed

var panel: PanelContainer
var key_buttons := {}
var waiting_action := ""
var res_opt: OptionButton

func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	panel = PanelContainer.new()
	panel.custom_minimum_size = Vector2(700, 660)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -350
	panel.offset_right = 350
	panel.offset_top = -330
	panel.offset_bottom = 330
	var psb := HudTheme.panel(14, 4.0)
	psb.bg_color = Color(0.06, 0.065, 0.075, 0.97)
	panel.add_theme_stylebox_override("panel", psb)
	add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	panel.add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	margin.add_child(root)

	var title := Label.new()
	title.text = "OPCIONES"
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_font_override("font", HudTheme.FONT_BOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(title)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 20)
	root.add_child(grid)
	# Resolución
	grid.add_child(_lbl("Resolución"))
	res_opt = OptionButton.new()
	for r in Settings.RESOLUTIONS:
		res_opt.add_item("%d × %d" % [r.x, r.y])
	res_opt.selected = maxi(0, Settings.RESOLUTIONS.find(Settings.resolution))
	res_opt.item_selected.connect(func(i):
		Settings.resolution = Settings.RESOLUTIONS[i]
		_apply())
	grid.add_child(res_opt)
	grid.add_child(_lbl("Pantalla completa"))
	var fs := CheckBox.new()
	fs.button_pressed = Settings.fullscreen
	fs.toggled.connect(func(on):
		Settings.fullscreen = on
		_apply())
	grid.add_child(fs)
	grid.add_child(_lbl("Zoom (tamaño del camión)"))
	var zm := HSlider.new()
	zm.min_value = 0.6
	zm.max_value = 1.4
	zm.step = 0.05
	zm.value = Settings.zoom
	zm.custom_minimum_size = Vector2(260, 24)
	zm.value_changed.connect(func(v):
		Settings.zoom = v
		_apply())
	grid.add_child(zm)
	# Freno de mano
	grid.add_child(_lbl("Freno de mano"))
	var hb := OptionButton.new()
	hb.add_item("Mantener pulsado (suelto = se quita)")
	hb.add_item("Pulsar para poner / pulsar para quitar")
	hb.selected = 1 if Settings.handbrake_toggle else 0
	hb.item_selected.connect(func(i):
		Settings.handbrake_toggle = i == 1
		_apply())
	grid.add_child(hb)
	# Volumen
	grid.add_child(_lbl("Volumen del motor"))
	var vol := HSlider.new()
	vol.min_value = 0.0
	vol.max_value = 1.0
	vol.step = 0.05
	vol.value = Settings.volume
	vol.custom_minimum_size = Vector2(260, 24)
	vol.value_changed.connect(func(v):
		Settings.volume = v
		_apply())
	grid.add_child(vol)
	grid.add_child(_lbl("Mostrar leyenda de teclas"))
	var leg := CheckBox.new()
	leg.button_pressed = Settings.show_legend
	leg.toggled.connect(func(on):
		Settings.show_legend = on
		_apply())
	grid.add_child(leg)

	var kt := Label.new()
	kt.text = "TECLAS  (haz clic en una tecla y pulsa la nueva)"
	kt.add_theme_font_size_override("font_size", 18)
	root.add_child(kt)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 330)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(scroll)
	var kg := GridContainer.new()
	kg.columns = 2
	kg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kg.add_theme_constant_override("h_separation", 20)
	scroll.add_child(kg)
	for a in Settings.ACTIONS:
		var l := _lbl(a[1])
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		kg.add_child(l)
		var b := Button.new()
		b.custom_minimum_size = Vector2(200, 0)
		b.pressed.connect(_start_rebind.bind(a[0]))
		kg.add_child(b)
		key_buttons[a[0]] = b
	_refresh_keys()

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 20)
	root.add_child(row)
	var rst := Button.new()
	rst.text = "Restaurar teclas"
	rst.pressed.connect(func():
		Settings.reset_keys()
		_refresh_keys()
		_apply())
	row.add_child(rst)
	var back := Button.new()
	back.text = "Volver al juego (Esc)"
	back.pressed.connect(close)
	row.add_child(back)

func _lbl(t: String) -> Label:
	var l := Label.new()
	l.text = t
	return l

func _apply() -> void:
	Settings.save()
	Settings.apply_video()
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
	elif event.is_action("menu"):
		close()
		get_viewport().set_input_as_handled()

func close() -> void:
	get_tree().paused = false
	closed.emit()
	queue_free()
