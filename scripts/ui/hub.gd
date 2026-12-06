extends Control
## La base de la empresa: tablón de encargos por zona, concesionario (50 camiones), taller de
## mejoras y reparaciones, y garaje con la flota. Desde aquí se sale a conducir.

var _top_money: Label
var _top_level: Label
var _xp_bar: ProgressBar
var _content: Control
var _tab := "jobs"
var _tab_buttons := {}
var _sel_map := "valle"
var _sel_truck := ""
var _dealer_class := "ligera"
var _toast: Label
var _toast_t := 0.0

func _ready() -> void:
	Music.play_context("menu")
	if not Game.has_game():
		# Lanzado directamente (pruebas): partida temporal en la ranura 0 si existe
		if not Game.load_slot(maxi(0, Game.latest_slot())):
			Game.new_game(0, "")
	Settings.apply_audio()
	UiKit.full_rect(self)
	var th := Theme.new()
	th.default_font = HudTheme.FONT
	th.default_font_size = 17
	theme = th
	UiKit.scenic_background(self)
	var dark := ColorRect.new()
	dark.color = Color(0.02, 0.025, 0.03, 0.55)
	UiKit.full_rect(dark)
	dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dark)
	_build_top()
	_content = Control.new()
	_content.anchor_right = 1.0
	_content.anchor_bottom = 1.0
	_content.offset_left = 20
	_content.offset_top = 128
	_content.offset_right = -20
	_content.offset_bottom = -20
	add_child(_content)
	_toast = HudTheme.label("", 20, HudTheme.INK, HudTheme.FONT_SEMI)
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast.offset_top = -60
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.add_theme_color_override("font_outline_color", Color.BLACK)
	_toast.add_theme_constant_override("outline_size", 6)
	add_child(_toast)
	Game.changed.connect(_refresh_top)
	_sel_truck = Game.data.active
	var last_map: String = Game.data.get("last_map", "valle")
	_sel_map = last_map
	_show_tab("jobs")
	_refresh_top()
	if not Game.last_result.is_empty():
		_show_result(Game.last_result)
		Game.last_result = {}
	elif not Game.data.get("tutorial_done", false):
		_welcome()

func _process(delta: float) -> void:
	if _toast_t > 0.0:
		_toast_t -= delta
		_toast.modulate.a = clampf(_toast_t, 0.0, 1.0)

func toast(t: String, ok := true) -> void:
	_toast.text = t
	_toast.add_theme_color_override("font_color", HudTheme.GOOD if ok else HudTheme.BAD)
	_toast_t = 3.0

# ---------------------------------------------------------------- barra superior
func _build_top() -> void:
	var bar := PanelContainer.new()
	var sb := HudTheme.panel(0, 14.0)
	sb.bg_color = Color(0.04, 0.045, 0.05, 0.92)
	bar.add_theme_stylebox_override("panel", sb)
	bar.anchor_right = 1.0
	bar.offset_bottom = 112
	add_child(bar)
	var vb := VBoxContainer.new()
	bar.add_child(vb)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 16)
	vb.add_child(hb)
	var name_l := UiKit.title(str(Game.data.get("company", "")).to_upper(), 28)
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(name_l)
	var lv := VBoxContainer.new()
	hb.add_child(lv)
	_top_level = HudTheme.label("", 16, HudTheme.INK, HudTheme.FONT_SEMI)
	lv.add_child(_top_level)
	_xp_bar = ProgressBar.new()
	_xp_bar.custom_minimum_size = Vector2(220, 8)
	_xp_bar.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = HudTheme.INFO
	fill.set_corner_radius_all(4)
	var back := StyleBoxFlat.new()
	back.bg_color = Color(1, 1, 1, 0.1)
	back.set_corner_radius_all(4)
	_xp_bar.add_theme_stylebox_override("fill", fill)
	_xp_bar.add_theme_stylebox_override("background", back)
	lv.add_child(_xp_bar)
	_top_money = HudTheme.label("", 30, HudTheme.GOOD, HudTheme.FONT_BOLD)
	hb.add_child(_top_money)
	hb.add_child(UiKit.button("Opciones", func():
		var m := OptionsMenu.new()
		m.from_main_menu = true
		add_child(m), 16))
	hb.add_child(UiKit.button("Guardar y salir", func():
		Game.save()
		FrontEnd.skip_intro = true
		get_tree().change_scene_to_file("res://front.tscn"), 16))
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	vb.add_child(tabs)
	var tab_list := [["jobs", "Encargos"], ["dealer", "Concesionario"], ["garage", "Garaje"], ["shop", "Taller"]]
	if Cheats.ENABLED:
		tab_list.append(["cheats", "Trucos"])
	for t in tab_list:
		var b := UiKit.button(t[1], _show_tab.bind(t[0]), 18)
		b.toggle_mode = true
		tabs.add_child(b)
		_tab_buttons[t[0]] = b

func _refresh_top() -> void:
	if not is_instance_valid(_top_money):
		return
	_top_money.text = UiKit.money_text(Game.money())
	var l := Game.level()
	var a := Game.xp_for_level(l)
	var b := Game.xp_for_level(l + 1)
	_top_level.text = "Nivel %d  ·  %d / %d XP" % [l, int(Game.data.xp), b]
	_xp_bar.value = 100.0 * (float(Game.data.xp) - a) / maxf(1.0, b - a)

func _show_tab(t: String) -> void:
	_tab = t
	for k in _tab_buttons:
		_tab_buttons[k].button_pressed = k == t
	for c in _content.get_children():
		c.queue_free()
	match t:
		"jobs": _build_jobs()
		"dealer": _build_dealer()
		"garage": _build_garage()
		"shop": _build_shop()
		"cheats": _build_cheats()

# ---------------------------------------------------------------- trucos (solo para probar)
func _build_cheats() -> void:
	var p := UiKit.panel(12, 16.0)
	UiKit.full_rect(p)
	_content.add_child(p)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	p.add_child(vb)
	vb.add_child(UiKit.title("TRUCOS", 26))
	var note := HudTheme.label("Para probar el juego. Se quitan antes de publicar (Cheats.ENABLED = false en scripts/cheats.gd).", 15, HudTheme.INK_DIM)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(note)
	var rows := [
		["DINERO", [["+10.000 $", func(): Cheats.money(10000)], ["+100.000 $", func(): Cheats.money(100000)], ["+1.000.000 $", func(): Cheats.money(1000000)]]],
		["NIVEL Y EXPERIENCIA", [["+1.000 XP", func(): Cheats.add_xp(1000)], ["+1 nivel", func(): Cheats.add_levels(1)], ["+5 niveles", func(): Cheats.add_levels(5)]]],
		["DESBLOQUEAR", [["Todas las zonas y camiones (nivel %d)" % Cheats.MAX_LEVEL, func(): Cheats.unlock_all()], ["Todos los camiones gratis al garaje", func(): toast("%d camiones añadidos al garaje" % Cheats.all_trucks(), true)]]],
		["CAMIÓN ACTIVO", [["Llenar depósitos y reparar", func(): Cheats.fill_and_repair()]]],
	]
	for r in rows:
		vb.add_child(HudTheme.label(r[0], 14, HudTheme.ACCENT, HudTheme.FONT_BOLD))
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		vb.add_child(hb)
		for b in r[1]:
			var cb: Callable = b[1]
			hb.add_child(UiKit.button(b[0], func():
				cb.call()
				_refresh_top()
				toast("Hecho: " + str(b[0]), true), 17))

# ---------------------------------------------------------------- encargos
func _build_jobs() -> void:
	var hb := HBoxContainer.new()
	UiKit.full_rect(hb)
	hb.add_theme_constant_override("separation", 16)
	_content.add_child(hb)
	# Zonas
	var maps := VBoxContainer.new()
	maps.custom_minimum_size = Vector2(330, 0)
	maps.add_theme_constant_override("separation", 8)
	hb.add_child(maps)
	maps.add_child(HudTheme.label("ZONAS", 14, HudTheme.ACCENT, HudTheme.FONT_BOLD))
	var lvl := Game.level()
	for m in MapDB.MAPS:
		var open := MapDB.unlocked(m, lvl)
		var b := Button.new()
		UiKit.style_button(b, 16, m.id == _sel_map)
		b.text = ("%s" % m.name) if open else ("🔒 %s · nivel %d" % [m.name, int(m.level)])
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.disabled = not open
		b.pressed.connect(func():
			_sel_map = m.id
			_show_tab("jobs"))
		maps.add_child(b)
	var m := MapDB.get_map(_sel_map)
	if not MapDB.unlocked(m, lvl):
		m = MapDB.MAPS[0]
		_sel_map = m.id
	var desc := HudTheme.label(m.desc, 14, HudTheme.INK_DIM)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size = Vector2(320, 0)
	maps.add_child(desc)
	var facts: PackedStringArray = ["Recorrido de unos %.0f km (cada encargo genera una ruta distinta)" % MapDB.route_km(m)]
	if not m.mounds.is_empty():
		facts.append("con montículos")
	if not m.bridges.is_empty():
		facts.append("con puentes bajos")
	facts.append("límite general %d km/h, con radares" % int(m.get("vlim", 80)))
	facts.append("gasolineras y áreas de descanso en ruta")
	facts.append("paga ×%.1f" % float(m.pay))
	var fl := HudTheme.label(" · ".join(facts), 13, HudTheme.INK_FAINT)
	fl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fl.custom_minimum_size = Vector2(320, 0)
	maps.add_child(fl)
	# Requisitos de la zona (firme, neumáticos, tracción y potencia por tonelada)
	var rq := HudTheme.label("• " + MapDB.req_text(m).replace(" · ", "\n• "), 13, HudTheme.WARN)
	rq.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rq.custom_minimum_size = Vector2(320, 0)
	maps.add_child(rq)
	# Tacógrafo: lo conducido se arrastra al encargo siguiente; el tiempo en la base cuenta como pausa
	var tch = Game.data.get("tacho", {})
	if tch is Dictionary and float(tch.get("drive", 0.0)) > 1.0:
		var away := Time.get_unix_time_from_system() - float(tch.get("at", 0.0))
		var tl := HudTheme.label("", 13, HudTheme.INFO)
		if away >= RouteRules.HUB_REST_SECS:
			tl.text = "Tacógrafo: ya has descansado, empezarás de cero."
		else:
			tl.text = "Tacógrafo: llevas %s conducidas. Si esperas en la base unos %d s más antes de salir, contará como la pausa de 45 min." % [RouteRules._hm(float(tch.drive)), int(ceil(RouteRules.HUB_REST_SECS - away))]
		tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tl.custom_minimum_size = Vector2(320, 0)
		maps.add_child(tl)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	maps.add_child(spacer)
	maps.add_child(_active_truck_card())
	# Encargos de la zona
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 8)
	hb.add_child(right)
	right.add_child(HudTheme.label("TABLÓN DE ENCARGOS · %s" % m.name.to_upper(), 14, HudTheme.ACCENT, HudTheme.FONT_BOLD))
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(sc)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	sc.add_child(list)
	var spec := Game.active_spec()
	var up := Game.active_upgrades()
	for job in Game.data.board.get(m.id, []):
		list.add_child(_job_card(job, spec, up))

func _active_truck_card() -> Control:
	var spec := Game.active_spec()
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", HudTheme.panel(10, 12.0, HudTheme.INFO))
	var vb := VBoxContainer.new()
	p.add_child(vb)
	vb.add_child(HudTheme.label("CAMIÓN ACTIVO", 12, HudTheme.INFO, HudTheme.FONT_BOLD))
	var img := TextureRect.new()
	img.texture = TruckDB.preview(spec)
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	img.custom_minimum_size = Vector2(300, 72)
	vb.add_child(img)
	var st := TruckDB.effective_stats(spec, Game.active_upgrades())
	vb.add_child(HudTheme.label(spec.name, 18, HudTheme.INK, HudTheme.FONT_SEMI))
	vb.add_child(HudTheme.label("%d CV · %s · %d t de carga · suspensión %d–%d" % [st.hp, spec.drive, st.max_load_t, int(st.susp_min), int(st.susp_max)], 13, HudTheme.INK_DIM))
	var ts := Game.active_tyres()
	vb.add_child(HudTheme.label("Neumáticos: %s%s" % [Tyres.TYPES[ts.fit].name, " · con cadenas" if ts.chains else ""], 13, HudTheme.INK_DIM))
	var ow: Dictionary = Game.data.owned.get(spec.id, {})
	var fp := int(round(float(ow.get("fuel", 1.0)) * 100.0))
	var ap := int(round(float(ow.get("adblue", 1.0)) * 100.0))
	vb.add_child(HudTheme.label("Depósito %d %% · AdBlue %d %%%s" % [fp, ap, "  (llama a la asistencia con %s si no llegas a la gasolinera)" % Settings.keys_text("assist") if fp < 15 else ""], 13, HudTheme.WARN if fp < 25 else HudTheme.INK_DIM))
	var dmg := float(ow.get("damage", 0.0))
	if dmg > 1.0:
		vb.add_child(HudTheme.label("Daños: %d %% (repara en el Taller)" % int(dmg), 14, HudTheme.WARN))
	vb.add_child(UiKit.button("Cambiar de camión", _show_tab.bind("garage"), 15))
	return p

func _job_card(job: Dictionary, spec: Dictionary, up: Dictionary) -> Control:
	var fails := JobBoard.failed_reqs(job, spec, up, Game.active_tyres())
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", HudTheme.panel(10, 14.0, HudTheme.GOOD if fails.is_empty() else HudTheme.BAD))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 16)
	card.add_child(hb)
	var txt := VBoxContainer.new()
	txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(txt)
	var tags: PackedStringArray = []
	if job.fragile:
		tags.append("FRÁGIL")
	if float(job.time_limit) > 0.0:
		tags.append("PLAZO %s" % UiKit.time_text(float(job.time_limit)))
	txt.add_child(HudTheme.label("%s · %s t%s" % [job.cargo, str(job.weight_t), ("   [" + " · ".join(tags) + "]") if tags.size() > 0 else ""], 20, HudTheme.INK, HudTheme.FONT_SEMI))
	txt.add_child(HudTheme.label("Requisitos: " + JobBoard.req_text(job), 15, HudTheme.INK_DIM))
	if not fails.is_empty():
		var f := HudTheme.label("Tu camión no cumple: " + ", ".join(fails), 15, HudTheme.BAD)
		f.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		txt.add_child(f)
	var right := VBoxContainer.new()
	hb.add_child(right)
	var pay := HudTheme.label(UiKit.money_text(int(job.reward)), 24, HudTheme.GOOD, HudTheme.FONT_BOLD)
	pay.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.add_child(pay)
	var b := UiKit.button("Aceptar", func(): _accept(job), 18, fails.is_empty())
	b.disabled = not fails.is_empty()
	right.add_child(b)
	return card

func _accept(job: Dictionary) -> void:
	var dmg := float(Game.data.owned.get(Game.data.active, {}).get("damage", 0.0))
	if dmg >= 80.0:
		toast("El camión está demasiado dañado: repáralo en el Taller", false)
		return
	Game.data.last_map = job.map
	Game.start_job(job)
	Game.save()
	get_tree().change_scene_to_file("res://main.tscn")

# ---------------------------------------------------------------- concesionario
func _build_dealer() -> void:
	var vb := VBoxContainer.new()
	UiKit.full_rect(vb)
	vb.add_theme_constant_override("separation", 10)
	_content.add_child(vb)
	var filt := HBoxContainer.new()
	filt.add_theme_constant_override("separation", 8)
	vb.add_child(filt)
	for c in TruckDB.CLASSES:
		var b := UiKit.button(TruckDB.CLASSES[c], func():
			_dealer_class = c
			_show_tab("dealer"), 16, c == _dealer_class)
		filt.add_child(b)
	var hb := HBoxContainer.new()
	hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hb.add_theme_constant_override("separation", 16)
	vb.add_child(hb)
	var sc := ScrollContainer.new()
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	hb.add_child(sc)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	sc.add_child(grid)
	var first := ""
	for t in TruckDB.TRUCKS:
		if t.cls != _dealer_class:
			continue
		if first == "":
			first = t.id
		grid.add_child(_truck_tile(t))
	if TruckDB.get_spec(_sel_truck).cls != _dealer_class:
		_sel_truck = first
	hb.add_child(_truck_detail(TruckDB.get_spec(_sel_truck), "dealer"))

func _truck_tile(t: Dictionary) -> Control:
	var b := Button.new()
	UiKit.style_button(b, 15, t.id == _sel_truck)
	b.custom_minimum_size = Vector2(250, 150)
	b.pressed.connect(func():
		_sel_truck = t.id
		_show_tab(_tab))
	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiKit.full_rect(vb)
	vb.offset_left = 8
	vb.offset_right = -8
	vb.offset_top = 6
	vb.offset_bottom = -6
	b.add_child(vb)
	var img := TextureRect.new()
	img.texture = TruckDB.preview(t)
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	img.size_flags_vertical = Control.SIZE_EXPAND_FILL
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(img)
	var owned := Game.owns(t.id)
	var locked := Game.level() < int(t.level)
	if locked:
		img.modulate = Color(0.45, 0.45, 0.5)
	vb.add_child(HudTheme.label(t.name, 16, HudTheme.INK, HudTheme.FONT_SEMI))
	var sub := "EN TU FLOTA" if owned else ("Nivel %d" % int(t.level) if locked else UiKit.money_text(int(t.price)))
	vb.add_child(HudTheme.label(sub, 14, HudTheme.GOOD if owned else (HudTheme.BAD if locked else HudTheme.INK_DIM)))
	return b

func _stat_bar(vb: VBoxContainer, name_: String, val: String, frac: float) -> void:
	var hb := HBoxContainer.new()
	vb.add_child(hb)
	var l := HudTheme.label(name_, 14, HudTheme.INK_DIM)
	l.custom_minimum_size = Vector2(120, 0)
	hb.add_child(l)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(140, 8)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.value = clampf(frac, 0.02, 1.0) * 100.0
	var fill := StyleBoxFlat.new()
	fill.bg_color = HudTheme.ACCENT
	fill.set_corner_radius_all(4)
	var back := StyleBoxFlat.new()
	back.bg_color = Color(1, 1, 1, 0.08)
	back.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("fill", fill)
	bar.add_theme_stylebox_override("background", back)
	hb.add_child(bar)
	var v := HudTheme.label(val, 14, HudTheme.INK, HudTheme.FONT_SEMI)
	v.custom_minimum_size = Vector2(110, 0)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hb.add_child(v)

func _truck_detail(t: Dictionary, mode: String) -> Control:
	var p := UiKit.panel(12, 16.0)
	p.custom_minimum_size = Vector2(430, 0)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	p.add_child(vb)
	var img := TextureRect.new()
	img.texture = TruckDB.preview(t)
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	img.custom_minimum_size = Vector2(400, 190)
	vb.add_child(img)
	vb.add_child(UiKit.title(t.name, 26))
	vb.add_child(HudTheme.label("%s · %s · %d ejes" % [t.cls_name, t.drive, int(t.axles)], 15, HudTheme.ACCENT, HudTheme.FONT_SEMI))
	var up: Dictionary = Game.data.owned.get(t.id, {}).get("up", {})
	var st := TruckDB.effective_stats(t, up)
	_stat_bar(vb, "Potencia", "%d CV" % st.hp, st.hp / 820.0)
	_stat_bar(vb, "Par", "%d N·m" % st.torque, st.torque / 3800.0)
	_stat_bar(vb, "Carga máxima", "%d t" % st.max_load_t, st.max_load_t / 80.0)
	_stat_bar(vb, "Caja", "%d marchas" % st.gears, st.gears / 16.0)
	_stat_bar(vb, "Suspensión", "%d–%d" % [int(st.susp_min), int(st.susp_max)], (st.susp_max - 40.0) / 26.0)
	_stat_bar(vb, "Depósito", "%d L" % st.tank_l, st.tank_l / 1400.0)
	_stat_bar(vb, "Consumo", "%.0f L/100" % st.cons_l100, st.cons_l100 / 80.0)
	_stat_bar(vb, "Resistencia", "%d" % st.durability, st.durability / 100.0)
	_stat_bar(vb, "Peso en vacío", "%.1f t" % st.mass_t, st.mass_t / 17.0)
	_stat_bar(vb, "Velocidad máx.", "%d km/h" % st.vmax, st.vmax / 90.0)
	var tags: PackedStringArray = []
	tags.append("tracción total" if TruckDB.is_awd(t) else "sin tracción total")
	tags.append("suspensión alta ✓" if TruckDB.can_go_high(st) else "no sube a suspensión alta")
	var tfit: String = Game.tyre_state(t.id).fit if Game.owns(t.id) else Tyres.default_for(t)
	tags.append("neum. " + Tyres.TYPES[tfit].name.to_lower())
	vb.add_child(HudTheme.label(" · ".join(tags), 14, HudTheme.INK_DIM))
	if mode == "dealer":
		if Game.owns(t.id):
			vb.add_child(HudTheme.label("Ya está en tu flota", 18, HudTheme.GOOD, HudTheme.FONT_SEMI))
		else:
			var b := UiKit.button("Comprar por %s" % UiKit.money_text(int(t.price)), func():
				var err := Game.buy_truck(t.id)
				if err == "":
					toast("¡%s comprado! Ya es tu camión activo" % t.name)
					_show_tab("dealer")
				else:
					toast(err, false), 18, true)
			b.disabled = Game.level() < int(t.level) or Game.money() < int(t.price)
			vb.add_child(b)
			if Game.level() < int(t.level):
				vb.add_child(HudTheme.label("Necesitas nivel %d" % int(t.level), 15, HudTheme.BAD))
	return p

# ---------------------------------------------------------------- garaje
func _build_garage() -> void:
	var hb := HBoxContainer.new()
	UiKit.full_rect(hb)
	hb.add_theme_constant_override("separation", 16)
	_content.add_child(hb)
	var sc := ScrollContainer.new()
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(sc)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	sc.add_child(grid)
	if not Game.owns(_sel_truck):
		_sel_truck = Game.data.active
	for id in Game.data.owned:
		grid.add_child(_truck_tile(TruckDB.get_spec(id)))
	var right := VBoxContainer.new()
	hb.add_child(right)
	var spec := TruckDB.get_spec(_sel_truck)
	right.add_child(_truck_detail(spec, "garage"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	right.add_child(row)
	if Game.data.active == spec.id:
		row.add_child(HudTheme.label("Camión activo", 18, HudTheme.INFO, HudTheme.FONT_SEMI))
	else:
		row.add_child(UiKit.button("Usar este camión", func():
			Game.set_active(spec.id)
			toast("%s es ahora tu camión activo" % spec.name)
			_show_tab("garage"), 17, true))
	var sell := UiKit.button("Vender (%s)" % UiKit.money_text(Game.sell_value(spec.id)), func(): _confirm_sell(spec), 15)
	sell.disabled = Game.data.owned.size() <= 1
	row.add_child(sell)

func _confirm_sell(spec: Dictionary) -> void:
	var d := ConfirmationDialog.new()
	d.title = "Vender camión"
	d.dialog_text = "¿Vender %s por %s?" % [spec.name, UiKit.money_text(Game.sell_value(spec.id))]
	d.ok_button_text = "Vender"
	d.cancel_button_text = "Cancelar"
	add_child(d)
	d.confirmed.connect(func():
		var err := Game.sell_truck(spec.id)
		toast("Vendido" if err == "" else err, err == "")
		_sel_truck = Game.data.active
		_show_tab("garage"))
	d.popup_centered()

# ---------------------------------------------------------------- taller
func _build_shop() -> void:
	var hb := HBoxContainer.new()
	UiKit.full_rect(hb)
	hb.add_theme_constant_override("separation", 16)
	_content.add_child(hb)
	var id: String = Game.data.active
	var spec := TruckDB.get_spec(id)
	hb.add_child(_truck_detail(spec, "shop"))
	var p := UiKit.panel(12, 16.0)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(p)
	var shop_sc := ScrollContainer.new()
	shop_sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	p.add_child(shop_sc)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 10)
	shop_sc.add_child(vb)
	vb.add_child(UiKit.title("TALLER · %s" % spec.name, 24))
	var dmg := float(Game.data.owned[id].get("damage", 0.0))
	var rep := HBoxContainer.new()
	vb.add_child(rep)
	var rl := HudTheme.label("Estado: %d %% de daños" % int(dmg), 18, HudTheme.WARN if dmg > 1.0 else HudTheme.GOOD, HudTheme.FONT_SEMI)
	rl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rep.add_child(rl)
	var rb := UiKit.button("Reparar (%s)" % UiKit.money_text(Game.repair_cost(id)), func():
		var err := Game.repair(id)
		toast("Reparado" if err == "" else err, err == "")
		_show_tab("shop"), 16, dmg > 1.0)
	rb.disabled = dmg <= 1.0
	rep.add_child(rb)
	for u in TruckDB.UPGRADES:
		var lvl := Game.upgrade_level(id, u[0])
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		vb.add_child(row)
		var txt := VBoxContainer.new()
		txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(txt)
		txt.add_child(HudTheme.label("%s  %s" % [u[1], "●".repeat(lvl) + "○".repeat(3 - lvl)], 18, HudTheme.INK, HudTheme.FONT_SEMI))
		txt.add_child(HudTheme.label(u[2], 14, HudTheme.INK_DIM))
		if lvl >= 3:
			row.add_child(HudTheme.label("MÁXIMO", 16, HudTheme.GOOD, HudTheme.FONT_BOLD))
		else:
			var cost := TruckDB.upgrade_cost(spec, u[0], lvl + 1)
			var b := UiKit.button("Nivel %d · %s" % [lvl + 1, UiKit.money_text(cost)], func():
				var err := Game.buy_upgrade(id, u[0])
				toast("Mejora instalada" if err == "" else err, err == "")
				_show_tab("shop"), 16)
			b.disabled = Game.money() < cost
			row.add_child(b)
	_tyre_section(vb, id, spec)

## Juegos de neumáticos (uno por tipo; montar uno comprado es gratis) y cadenas.
func _tyre_section(vb: VBoxContainer, id: String, spec: Dictionary) -> void:
	vb.add_child(HSeparator.new())
	vb.add_child(UiKit.title("NEUMÁTICOS", 20))
	var abbr := {"asfalto": "Asfalto", "tierra": "Tierra", "arena": "Arena", "nieve": "Nieve", "barro": "Barro"}
	var head := "Agarre en cada firme (100 = carretera en asfalto seco)"
	vb.add_child(HudTheme.label(head, 13, HudTheme.INK_FAINT))
	var ts := Game.tyre_state(id)
	for type in Tyres.ORDER:
		var info: Dictionary = Tyres.TYPES[type]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		vb.add_child(row)
		var txt := VBoxContainer.new()
		txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(txt)
		txt.add_child(HudTheme.label(info.name + ("  · MONTADO" if ts.fit == type else ""), 17, HudTheme.GOOD if ts.fit == type else HudTheme.INK, HudTheme.FONT_SEMI))
		txt.add_child(HudTheme.label(info.desc, 13, HudTheme.INK_DIM))
		var parts: PackedStringArray = []
		for sf in Tyres.SURFACES:
			parts.append("%s %d" % [abbr[sf], roundi(Tyres.rating(sf, type) * 100.0)])
		txt.add_child(HudTheme.label(" · ".join(parts), 13, HudTheme.INK_FAINT))
		if ts.fit == type:
			row.add_child(HudTheme.label("EN USO", 15, HudTheme.GOOD, HudTheme.FONT_BOLD))
		elif type in ts.have:
			row.add_child(UiKit.button("Montar (gratis)", func():
				Game.buy_tyre(id, type)
				toast("Neumáticos %s montados" % info.name.to_lower(), true)
				_show_tab("shop"), 15))
		else:
			var cost := Tyres.price(spec, type)
			var b := UiKit.button("Comprar · %s" % UiKit.money_text(cost), func():
				var err := Game.buy_tyre(id, type)
				toast("Neumáticos %s montados" % info.name.to_lower() if err == "" else err, err == "")
				_show_tab("shop"), 15)
			b.disabled = Game.money() < cost
			row.add_child(b)
	var crow := HBoxContainer.new()
	crow.add_theme_constant_override("separation", 12)
	vb.add_child(crow)
	var ctxt := VBoxContainer.new()
	ctxt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	crow.add_child(ctxt)
	ctxt.add_child(HudTheme.label("Cadenas para nieve", 17, HudTheme.INK, HudTheme.FONT_SEMI))
	ctxt.add_child(HudTheme.label("Se ponen y quitan parado (tecla %s). En nieve agarran muchísimo; máx. %d km/h y en asfalto agarran menos." % [Settings.keys_text("chains"), int(Tyres.CHAINS_KMH)], 13, HudTheme.INK_DIM))
	if ts.chains:
		crow.add_child(HudTheme.label("EN EL CAMIÓN", 15, HudTheme.GOOD, HudTheme.FONT_BOLD))
	else:
		var cc := Tyres.chains_price(spec)
		var cb := UiKit.button("Comprar · %s" % UiKit.money_text(cc), func():
			var err := Game.buy_chains(id)
			toast("Cadenas compradas" if err == "" else err, err == "")
			_show_tab("shop"), 15)
		cb.disabled = Game.money() < cc
		crow.add_child(cb)

# ---------------------------------------------------------------- mensajes
func _popup(title_: String, body: String, buttons: Array = []) -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	UiKit.full_rect(dim)
	add_child(dim)
	var p := UiKit.panel()
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	p.custom_minimum_size = Vector2(620, 0)
	dim.add_child(p)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	p.add_child(vb)
	vb.add_child(UiKit.title(title_, 30))
	var rt := RichTextLabel.new()
	rt.bbcode_enabled = true
	rt.fit_content = true
	rt.custom_minimum_size = Vector2(580, 0)
	rt.add_theme_font_override("normal_font", HudTheme.FONT)
	rt.add_theme_font_override("bold_font", HudTheme.FONT_BOLD)
	rt.add_theme_font_size_override("normal_font_size", 18)
	rt.add_theme_font_size_override("bold_font_size", 18)
	rt.text = body
	vb.add_child(rt)
	var ok := UiKit.button("Continuar", func(): dim.queue_free(), 20, true)
	ok.size_flags_horizontal = Control.SIZE_SHRINK_END
	vb.add_child(ok)
	ok.grab_focus.call_deferred()

func _welcome() -> void:
	_popup("BIENVENIDO A %s" % str(Game.data.company).to_upper(),
		"Empiezas con [b]%s[/b] y %s.\n\n1. Elige un encargo en el [b]tablón[/b] de Valle Verde.\n2. Carga bajo el pórtico (L), llévalo a la zona de descarga y bascula (mantén E).\n3. Con lo que ganes, compra camiones en el [b]Concesionario[/b] y mejóralos en el [b]Taller[/b].\n\nAlgunos encargos piden suspensión alta, tracción total o más carga: no todos los camiones sirven para todo." % [Game.active_spec().name, UiKit.money_text(Game.money())])

func _show_result(r: Dictionary) -> void:
	var job: Dictionary = r.get("job", {})
	var lines: PackedStringArray = []
	if r.get("abandoned", false):
		lines.append("Encargo de [b]%s[/b] abandonado." % job.get("cargo", ""))
	else:
		lines.append("[b]%s[/b] · %d de %d cajas entregadas en %s" % [job.get("cargo", ""), int(r.get("delivered", 0)), int(r.get("total", 0)), UiKit.time_text(float(r.get("seconds", 0)))])
	lines.append("Pago: %s" % UiKit.money_text(int(r.get("pay", 0))))
	if int(r.get("penalty", 0)) > 0:
		lines.append("Penalizaciones: −%s" % UiKit.money_text(int(r.penalty)))
	for n in r.get("notes", []):
		lines.append("· " + n)
	lines.append("[b]Total del encargo: %s[/b]   ·   +%d XP" % [UiKit.money_text(int(r.get("net", 0))), int(r.get("xp", 0))])
	# Gastos pagados en ruta (ya descontados al momento)
	var trip: Dictionary = r.get("trip", {})
	if not trip.is_empty():
		var spent := int(trip.get("fines_total", 0)) + int(trip.get("fuel_cost", 0)) + int(trip.get("assist_cost", 0))
		if float(trip.get("fuel_l", 0.0)) + float(trip.get("adblue_l", 0.0)) > 0.5:
			lines.append("Repostado en ruta: %d L de gasóleo y %d L de AdBlue (−%s)" % [int(trip.fuel_l), int(trip.adblue_l), UiKit.money_text(int(trip.fuel_cost))])
		if int(trip.get("assist_calls", 0)) > 0:
			lines.append("Asistencia en carretera: %d aviso(s) (−%s)" % [int(trip.assist_calls), UiKit.money_text(int(trip.assist_cost))])
		if float(trip.get("trip_km", 0.0)) > 0.1:
			lines.append("Ordenador de a bordo: %.1f km · media %d km/h · consumo medio %.1f L/100 · %d L del depósito" % [float(trip.trip_km), int(trip.get("avg_kmh", 0.0)), float(trip.get("l100", 0.0)), int(trip.get("tank_l", 0.0))])
		var fl: Array = trip.get("fines", [])
		if fl.is_empty():
			lines.append("Sin multas. ¡Conducción ejemplar!")
		else:
			lines.append("Multas: −%s" % UiKit.money_text(int(trip.fines_total)))
			for f in fl:
				lines.append("   · %s: −%s" % [f.reason, UiKit.money_text(int(f.amount))])
		if spent > 0:
			lines.append("[b]Balance del viaje: %s[/b]" % UiKit.money_text(int(r.get("net", 0)) - spent))
	if float(r.get("damage", 0.0)) > 0.5:
		lines.append("Daños del viaje: %d %%" % int(r.damage))
	var stt: Dictionary = r.get("state", {})
	if not stt.is_empty():
		lines.append("El camión queda con el depósito al %d %% y el AdBlue al %d %% (así empezará el próximo encargo)" % [int(round(float(stt.fuel) * 100.0)), int(round(float(stt.adblue) * 100.0))])
	if r.get("leveled", false):
		lines.append("\n[b]¡Subes a nivel %d![/b] Puede que haya camiones y zonas nuevas." % Game.level())
	_popup("RESULTADO DEL ENCARGO", "\n".join(lines))
