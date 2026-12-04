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

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		for c in get_children():
			if c is OptionsMenu:
				return
		close()
		get_viewport().set_input_as_handled()

func close() -> void:
	get_tree().paused = false
	queue_free()
