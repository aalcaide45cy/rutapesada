class_name FrontEnd
extends Control
## Pantalla de carga → título → menú principal (Continuar, Nueva partida, Cargar, Opciones,
## Créditos, Salir). Es la escena inicial del juego.

const PRELOAD := [
	"res://art/sky.jpg", "res://art/mtn.png", "res://art/hills.png", "res://art/forest.png",
	"res://art/dsky.jpg", "res://art/soil.jpg", "res://art/road.png", "res://art/wheel.png",
	"res://art/tframe.png", "res://art/bed.png", "res://art/crate.png",
	"res://audio/engine/idle.ogg", "res://audio/engine/on_lo.ogg", "res://audio/engine/on_mid.ogg",
	"res://audio/engine/on_hi.ogg", "res://audio/engine/off_lo.ogg", "res://audio/engine/off_mid.ogg",
	"res://audio/engine/off_hi.ogg",
]
const SHOWCASE := ["halcon_c620", "nordhal_g440", "castor_o420", "atlas_titan780", "kroner_s460", "iberus_k590"]

var state := "loading"
var _pending: Array = []
var _total := 0
var _bar: ProgressBar
var _bar_label: Label
var _layer: Control           # contenido que cambia (carga / título / menú / ranuras)
var _truck_sprite: TextureRect
var _truck_i := 0
var _t := 0.0
var _min_time := 1.2          # la pantalla de carga se ve al menos un instante

static var skip_intro := false   # al volver de la partida se salta la carga y el título

func _ready() -> void:
	Settings.load_all()
	Settings.apply_video()
	Settings.apply_audio()
	UiKit.full_rect(self)
	theme = _menu_theme()
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.035, 0.04)
	UiKit.full_rect(bg)
	add_child(bg)
	_layer = Control.new()
	UiKit.full_rect(_layer)
	add_child(_layer)
	if skip_intro:
		_show_menu()
		return
	_show_loading()
	for p in PRELOAD:
		if ResourceLoader.exists(p):
			ResourceLoader.load_threaded_request(p)
			_pending.append(p)
	_total = maxi(1, _pending.size())

func _menu_theme() -> Theme:
	var t := Theme.new()
	t.default_font = HudTheme.FONT
	t.default_font_size = 18
	return t

func _clear() -> void:
	for c in _layer.get_children():
		c.queue_free()
	_truck_sprite = null

# ---------------------------------------------------------------- carga
func _show_loading() -> void:
	_clear()
	var vb := VBoxContainer.new()
	vb.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	vb.grow_horizontal = Control.GROW_DIRECTION_BOTH
	vb.grow_vertical = Control.GROW_DIRECTION_BOTH
	vb.custom_minimum_size = Vector2(560, 0)
	vb.add_theme_constant_override("separation", 14)
	_layer.add_child(vb)
	var t := UiKit.title("RUTA PESADA", 64)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t)
	var sub := HudTheme.label("Cargando…", 18, HudTheme.INK_DIM)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(sub)
	_bar_label = sub
	_bar = ProgressBar.new()
	_bar.custom_minimum_size = Vector2(560, 14)
	_bar.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = HudTheme.ACCENT
	fill.set_corner_radius_all(7)
	var back := StyleBoxFlat.new()
	back.bg_color = Color(1, 1, 1, 0.08)
	back.set_corner_radius_all(7)
	_bar.add_theme_stylebox_override("fill", fill)
	_bar.add_theme_stylebox_override("background", back)
	vb.add_child(_bar)
	var tip := HudTheme.label(_random_tip(), 15, HudTheme.INK_FAINT)
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.custom_minimum_size = Vector2(560, 0)
	vb.add_child(tip)

func _random_tip() -> String:
	var tips := [
		"Consejo: sube la suspensión (U) antes de un montículo y bájala (J) bajo los puentes.",
		"Consejo: en rampas fuertes, para y mete la reductora (G).",
		"Consejo: el retarder (V) ahorra frenos en las bajadas largas.",
		"Consejo: los encargos frágiles penalizan el doble por cada caja perdida.",
		"Consejo: mejora los neumáticos para la Cantera: allí el barro no perdona.",
		"Consejo: cada camión tiene su caja de cambios: los de gran tonelaje llevan 16 marchas.",
	]
	return tips[randi() % tips.size()]

func _process(delta: float) -> void:
	_t += delta
	if state == "loading":
		var done := 0.0
		for p in _pending:
			var prog := []
			var st := ResourceLoader.load_threaded_get_status(p, prog)
			if st == ResourceLoader.THREAD_LOAD_LOADED or st == ResourceLoader.THREAD_LOAD_FAILED or st == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				done += 1.0
			elif prog.size() > 0:
				done += float(prog[0])
		var frac := done / _total
		_bar.value = lerpf(_bar.value, frac * 100.0, clampf(delta * 8.0, 0.0, 1.0))
		if frac >= 0.999 and _t >= _min_time:
			for p in _pending:
				ResourceLoader.load_threaded_get(p)     # quedan en caché
			# Las escenas con scripts se cargan en el hilo principal (cargar scripts en hilos falla)
			load("res://hub.tscn")
			load("res://main.tscn")
			_show_title()
	elif _truck_sprite:
		# Desfile de camiones en el título y el menú
		_truck_sprite.position.x += delta * 60.0
		if _truck_sprite.position.x > size.x + 40.0:
			_next_truck()

# ---------------------------------------------------------------- título
func _show_title() -> void:
	state = "title"
	_clear()
	UiKit.scenic_background(_layer)
	_add_parade()
	var vb := VBoxContainer.new()
	vb.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	vb.grow_horizontal = Control.GROW_DIRECTION_BOTH
	vb.offset_top = 90
	vb.add_theme_constant_override("separation", 6)
	_layer.add_child(vb)
	var t := UiKit.title("RUTA PESADA", 92)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t)
	var s := HudTheme.label("Simulador de transporte pesado", 24, HudTheme.ACCENT, HudTheme.FONT_SEMI)
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(s)
	var press := HudTheme.label("Pulsa cualquier tecla", 22, HudTheme.INK)
	press.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	press.grow_horizontal = Control.GROW_DIRECTION_BOTH
	press.offset_top = -110
	press.offset_bottom = -80
	press.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_layer.add_child(press)
	var tw := press.create_tween().set_loops()
	tw.tween_property(press, "modulate:a", 0.25, 0.8)
	tw.tween_property(press, "modulate:a", 1.0, 0.8)

func _add_parade() -> void:
	_truck_sprite = TextureRect.new()
	_truck_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_truck_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	_truck_sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_truck_sprite)
	_truck_i = randi() % SHOWCASE.size()
	_next_truck()

func _next_truck() -> void:
	var spec := TruckDB.get_spec(SHOWCASE[_truck_i % SHOWCASE.size()])
	_truck_i += 1
	var tex := TruckDB.preview(spec)
	_truck_sprite.texture = tex
	var h := 150.0
	var w := h * tex.get_width() / tex.get_height()
	_truck_sprite.size = Vector2(w, h)
	_truck_sprite.position = Vector2(-w - 20.0, size.y - h - 40.0)

func _unhandled_input(event: InputEvent) -> void:
	if state == "title" and (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton) and event.is_pressed():
		get_viewport().set_input_as_handled()
		_show_menu()
	elif state in ["slots", "credits"] and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_show_menu()

# ---------------------------------------------------------------- menú principal
func _show_menu() -> void:
	state = "menu"
	_clear()
	UiKit.scenic_background(_layer)
	_add_parade()
	var t := UiKit.title("RUTA PESADA", 64)
	t.position = Vector2(60, 50)
	_layer.add_child(t)
	var vb := VBoxContainer.new()
	vb.position = Vector2(60, 170)
	vb.custom_minimum_size = Vector2(340, 0)
	vb.add_theme_constant_override("separation", 10)
	_layer.add_child(vb)
	var latest := Game.latest_slot()
	if latest >= 0:
		var info := Game.slot_info(latest)
		var b := UiKit.button("Continuar  ·  %s" % info.get("company", ""), func(): _load_and_go(latest), 24, true)
		vb.add_child(b)
		b.grab_focus.call_deferred()
	var nb := UiKit.button("Nueva partida", func(): _show_slots("new"), 24, latest < 0)
	vb.add_child(nb)
	if latest < 0:
		nb.grab_focus.call_deferred()
	var lb := UiKit.button("Cargar partida", func(): _show_slots("load"))
	lb.disabled = latest < 0
	vb.add_child(lb)
	vb.add_child(UiKit.button("Opciones", _open_options))
	vb.add_child(UiKit.button("Créditos", _show_credits))
	vb.add_child(UiKit.button("Salir", func(): get_tree().quit()))
	var ver := HudTheme.label("v0.5 · Godot %s" % Engine.get_version_info().string, 13, HudTheme.INK_FAINT)
	ver.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	ver.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	ver.grow_vertical = Control.GROW_DIRECTION_BEGIN
	ver.offset_right = -14
	ver.offset_bottom = -10
	_layer.add_child(ver)

func _open_options() -> void:
	var m := OptionsMenu.new()
	m.from_main_menu = true
	add_child(m)

func _load_and_go(n: int) -> void:
	if Game.load_slot(n):
		get_tree().change_scene_to_file("res://hub.tscn")

# ---------------------------------------------------------------- ranuras
func _show_slots(mode: String) -> void:
	state = "slots"
	_clear()
	UiKit.scenic_background(_layer)
	var p := UiKit.panel()
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	p.custom_minimum_size = Vector2(820, 0)
	_layer.add_child(p)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	p.add_child(vb)
	vb.add_child(UiKit.title("NUEVA PARTIDA" if mode == "new" else "CARGAR PARTIDA", 30))
	for n in Game.SLOTS:
		vb.add_child(_slot_card(n, mode))
	var back := UiKit.button("Volver", _show_menu, 20)
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	vb.add_child(back)

func _slot_card(n: int, mode: String) -> Control:
	var info := Game.slot_info(n)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", HudTheme.panel(10, 14.0, HudTheme.ACCENT if not info.is_empty() else Color.TRANSPARENT))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 14)
	card.add_child(hb)
	var txt := VBoxContainer.new()
	txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(txt)
	if info.is_empty():
		txt.add_child(HudTheme.label("Ranura %d · vacía" % (n + 1), 20, HudTheme.INK_DIM, HudTheme.FONT_SEMI))
	else:
		var lvl := 1
		while lvl < 30 and int(info.get("xp", 0)) >= Game.xp_for_level(lvl + 1):
			lvl += 1
		txt.add_child(HudTheme.label("Ranura %d · %s" % [n + 1, info.get("company", "")], 20, HudTheme.INK, HudTheme.FONT_SEMI))
		var saved := Time.get_datetime_string_from_unix_time(int(info.get("saved_at", 0)) + _tz_offset(), true)
		txt.add_child(HudTheme.label("Nivel %d · %s · %d camiones · %d encargos · %s jugado · %s" % [
			lvl, UiKit.money_text(int(info.get("money", 0))), info.get("owned", {}).size(),
			int(info.get("jobs_done", 0)), UiKit.time_text(float(info.get("play_time", 0))), saved], 15, HudTheme.INK_DIM))
	if mode == "load":
		var b := UiKit.button("Cargar", func(): _load_and_go(n), 18, true)
		b.disabled = info.is_empty()
		hb.add_child(b)
	else:
		var name_edit := LineEdit.new()
		name_edit.placeholder_text = "Nombre de tu empresa"
		name_edit.custom_minimum_size = Vector2(220, 0)
		name_edit.max_length = 28
		hb.add_child(name_edit)
		var b := UiKit.button("Empezar" if info.is_empty() else "Sobrescribir", func():
			Game.new_game(n, name_edit.text)
			get_tree().change_scene_to_file("res://hub.tscn"), 18, info.is_empty())
		hb.add_child(b)
	if not info.is_empty():
		var del := UiKit.button("Borrar", func(): _confirm_delete(n, mode), 16)
		hb.add_child(del)
	return card

func _tz_offset() -> int:
	return int(Time.get_time_zone_from_system().get("bias", 0)) * 60

func _confirm_delete(n: int, mode: String) -> void:
	var d := ConfirmationDialog.new()
	d.title = "Borrar partida"
	d.dialog_text = "¿Borrar la ranura %d? No se puede deshacer." % (n + 1)
	d.ok_button_text = "Borrar"
	d.cancel_button_text = "Cancelar"
	add_child(d)
	d.confirmed.connect(func():
		Game.delete_slot(n)
		_show_slots(mode))
	d.popup_centered()

# ---------------------------------------------------------------- créditos
func _show_credits() -> void:
	state = "credits"
	_clear()
	UiKit.scenic_background(_layer, true)
	var p := UiKit.panel()
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	p.custom_minimum_size = Vector2(700, 0)
	_layer.add_child(p)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	p.add_child(vb)
	vb.add_child(UiKit.title("CRÉDITOS", 30))
	var txt := RichTextLabel.new()
	txt.bbcode_enabled = true
	txt.fit_content = true
	txt.custom_minimum_size = Vector2(640, 0)
	txt.add_theme_font_override("normal_font", HudTheme.FONT)
	txt.add_theme_font_override("bold_font", HudTheme.FONT_BOLD)
	txt.add_theme_font_size_override("normal_font_size", 18)
	txt.add_theme_font_size_override("bold_font_size", 18)
	txt.text = "[b]Ruta Pesada[/b] — juego original.\n\n[b]Diseño y dirección:[/b] Alfonso Alcaide Cornejo\n[b]Programación:[/b] Claude (Anthropic)\n[b]Arte de camiones, paisajes y sonido de motor:[/b] generado con Higgsfield\n[b]Motor:[/b] Godot Engine (licencia MIT)\n[b]Tipografía:[/b] Barlow Semi Condensed (SIL Open Font License 1.1)\n\nTodas las marcas y modelos de camión son ficticios."
	vb.add_child(txt)
	var back := UiKit.button("Volver", _show_menu, 20)
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	vb.add_child(back)
	back.grab_focus.call_deferred()
