class_name PauseMenu
extends CanvasLayer
## Pausa durante la conducción: continuar, opciones, reiniciar, abandonar el encargo y salir.

var main: Node
var _box: VBoxContainer

func _ready() -> void:
	layer = 25
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var p := UiKit.panel()
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	p.custom_minimum_size = Vector2(420, 0)
	add_child(p)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 10)
	p.add_child(_box)
	_box.add_child(UiKit.title("PAUSA", 32))
	var job: Dictionary = main.job if main else {}
	if not job.is_empty():
		var info := HudTheme.label("%s · %s t · %s" % [job.cargo, str(job.weight_t), UiKit.money_text(int(job.reward))], 16, HudTheme.INK_DIM)
		_box.add_child(info)
	var cont := UiKit.button("Continuar", close, 20, true)
	_box.add_child(cont)
	cont.grab_focus.call_deferred()
	_box.add_child(UiKit.button("Opciones", func():
		var m := OptionsMenu.new()
		m.from_main_menu = true          # la pausa ya para el juego
		m.changed.connect(func(): if main: main._refresh_legend())
		add_child(m), 20))
	if Game.has_game():
		_box.add_child(UiKit.button("Guardar partida", func(): _slots("save"), 20))
	if Game.latest_slot() >= 0:
		_box.add_child(UiKit.button("Cargar partida", func(): _slots("load"), 20))
	if Cheats.ENABLED and main:
		_box.add_child(UiKit.button("Trucos", _cheats, 20))
	_box.add_child(UiKit.button("Reiniciar encargo (R)", func():
		get_tree().paused = false
		get_tree().reload_current_scene(), 20))
	if Game.has_game():
		if not job.is_empty():
			_box.add_child(UiKit.button("Abandonar encargo (−25 %)", func():
				get_tree().paused = false
				main._close_job(true), 20))
		else:
			_box.add_child(UiKit.button("Volver a la base", func():
				Game.save()
				get_tree().paused = false
				get_tree().change_scene_to_file("res://hub.tscn"), 20))
	_box.add_child(UiKit.button("Salir al menú principal", func():
		if Game.has_game():
			Game.current_job = {}
			Game.save()
		get_tree().paused = false
		FrontEnd.skip_intro = true
		get_tree().change_scene_to_file("res://front.tscn"), 20))

## Trucos en plena conducción (solo si Cheats.ENABLED).
func _cheats() -> void:
	if is_instance_valid(_slot_panel):
		_slot_panel.queue_free()
	var p := UiKit.panel()
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	p.custom_minimum_size = Vector2(460, 0)
	add_child(p)
	_slot_panel = p
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	p.add_child(vb)
	vb.add_child(UiKit.title("TRUCOS", 28))
	var acts := [
		["Llenar depósitos", func(): Cheats.live_fill(main)],
		["Reparar el camión", func(): Cheats.live_repair(main)],
		["Tacógrafo a cero", func(): Cheats.live_tacho(main)],
	]
	if Game.has_game():
		acts.append(["+10.000 $", func(): Cheats.money(10000)])
		acts.append(["+1 nivel", func(): Cheats.add_levels(1)])
	for a in acts:
		var cb: Callable = a[1]
		var label: String = a[0]
		vb.add_child(UiKit.button(label, func():
			cb.call()
			main.show_msg("Truco: " + label), 18))
	var back := UiKit.button("Volver", func(): p.queue_free(), 18)
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	vb.add_child(back)

## Lista de ranuras para guardar o cargar sin salir de la partida.
var _slot_panel: Control
func _slots(mode: String) -> void:
	if is_instance_valid(_slot_panel):
		_slot_panel.queue_free()
	var p := UiKit.panel()
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	p.custom_minimum_size = Vector2(620, 0)
	add_child(p)
	_slot_panel = p
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	p.add_child(vb)
	vb.add_child(UiKit.title("GUARDAR PARTIDA" if mode == "save" else "CARGAR PARTIDA", 28))
	if mode == "save" and not Game.current_job.is_empty():
		var n := HudTheme.label("El encargo en curso se guarda tal cual: al cargar, el camión sigue en este mismo punto, con su carga, depósitos, multas y plazo.", 15, HudTheme.INK_DIM)
		n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		n.custom_minimum_size = Vector2(580, 0)
		vb.add_child(n)
	for i in Game.SLOTS:
		var info := Game.slot_info(i)
		var text := "Ranura %d · vacía" % (i + 1)
		if not info.is_empty():
			var saved := Time.get_datetime_string_from_unix_time(int(info.get("saved_at", 0)), true)
			text = "Ranura %d · %s · %s · %s" % [i + 1, info.get("company", ""), UiKit.money_text(int(info.get("money", 0))), saved]
			if i == Game.slot:
				text += "  (actual)"
		var b := UiKit.button(text, _slot_action.bind(mode, i), 17)
		b.disabled = mode == "load" and info.is_empty()
		vb.add_child(b)
	var back := UiKit.button("Volver", func(): p.queue_free(), 18)
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	vb.add_child(back)

func _slot_action(mode: String, i: int) -> void:
	if mode == "save":
		Game.save_to_slot(i, main.job_snapshot() if main else {})
		if main:
			main.show_msg("Partida guardada en la ranura %d" % (i + 1))
		_slot_panel.queue_free()
		return
	if not Game.load_slot(i):
		return
	get_tree().paused = false
	var pj := Game.pending_job()
	if not pj.is_empty():
		Game.start_job(pj)
		get_tree().change_scene_to_file("res://main.tscn")
	else:
		get_tree().change_scene_to_file("res://hub.tscn")

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		for c in get_children():
			if c is OptionsMenu:
				return
		if is_instance_valid(_slot_panel):
			_slot_panel.queue_free()
			get_viewport().set_input_as_handled()
			return
		close()
		get_viewport().set_input_as_handled()

func close() -> void:
	get_tree().paused = false
	queue_free()
