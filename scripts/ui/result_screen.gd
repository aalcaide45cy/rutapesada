class_name ResultScreen
extends ColorRect
## Resultado del encargo: valoración de 0 a 3 estrellas, el balance en grande (contando),
## el desglose en dos columnas (lo cobrado y lo gastado) y la experiencia ganada.

var r: Dictionary = {}
var _net_label: Label
var _shown := 0.0
var _target := 0.0
var _t := 0.0
var _stars: Array = []

class Star extends Control:
	var on := false
	var k := 0.0                     # animación de aparición (0..1)
	func _init() -> void:
		custom_minimum_size = Vector2(64, 60)
	func _draw() -> void:
		var c := size * 0.5
		var pts := PackedVector2Array()
		for i in 10:
			var rad := (26.0 if i % 2 == 0 else 11.0) * (1.0 if not on else lerpf(1.6, 1.0, k))
			pts.append(c + Vector2.from_angle(-PI / 2.0 + TAU * i / 10.0) * rad)
		draw_colored_polygon(pts, Color(1.0, 0.76, 0.12, k) if on else Color(1, 1, 1, 0.1))
		if on:
			draw_polyline(pts + PackedVector2Array([pts[0]]), Color(1.0, 0.9, 0.5, k), 1.5, true)

func _ready() -> void:
	color = Color(0, 0, 0, 0.72)
	UiKit.full_rect(self)
	var job: Dictionary = r.get("job", {})
	var abandoned: bool = r.get("abandoned", false)
	var p := UiKit.panel(16, 24.0)
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	p.custom_minimum_size = Vector2(860, 0)
	add_child(p)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	p.add_child(vb)
	# Cabecera: título y estrellas
	var head := HBoxContainer.new()
	vb.add_child(head)
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(tv)
	tv.add_child(UiKit.title("ENCARGO ABANDONADO" if abandoned else "ENCARGO COMPLETADO", 30))
	var sub := "%s · %s t" % [job.get("cargo", ""), str(job.get("weight_t", ""))]
	if not abandoned:
		sub += "   ·   %d de %d entregadas en %s" % [int(r.get("delivered", 0)), int(r.get("total", 0)), UiKit.time_text(float(r.get("seconds", 0)))]
	tv.add_child(HudTheme.label(sub, 17, HudTheme.INK_DIM))
	var sh := HBoxContainer.new()
	head.add_child(sh)
	for i in 3:
		var s := Star.new()
		s.on = i < int(r.get("stars", 0))
		sh.add_child(s)
		_stars.append(s)
	# Balance en grande
	var trip: Dictionary = r.get("trip", {})
	var spent := int(trip.get("fines_total", 0)) + int(trip.get("fuel_cost", 0)) + int(trip.get("assist_cost", 0))
	_target = float(int(r.get("net", 0)) - spent)
	var bal := HBoxContainer.new()
	bal.alignment = BoxContainer.ALIGNMENT_CENTER
	bal.add_theme_constant_override("separation", 14)
	vb.add_child(bal)
	bal.add_child(HudTheme.label("BALANCE DEL VIAJE", 15, HudTheme.INK_DIM, HudTheme.FONT_SEMI))
	_net_label = HudTheme.label("", 54, HudTheme.GOOD if _target >= 0.0 else HudTheme.BAD, HudTheme.FONT_BOLD)
	bal.add_child(_net_label)
	# Desglose: cobrado a la izquierda, gastado a la derecha
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 28)
	vb.add_child(cols)
	var left := _column(cols, "COBRADO")
	var right := _column(cols, "GASTOS Y DAÑOS")
	_row(left, "Pago del encargo", UiKit.money_text(int(r.get("pay", 0)) - int(r.get("bonus", 0)) - int(r.get("streak_bonus", 0))), HudTheme.INK)
	if int(r.get("bonus", 0)) > 0:
		_row(left, "Entrega a tiempo (+15 %)", "+" + UiKit.money_text(int(r.bonus)), HudTheme.GOOD)
	if int(r.get("streak_bonus", 0)) > 0:
		_row(left, "Racha de %d entregas de 3 estrellas" % int(r.get("streak", 0)), "+" + UiKit.money_text(int(r.streak_bonus)), HudTheme.GOOD)
	if int(r.get("penalty", 0)) > 0:
		_row(left, "Penalizaciones", "−" + UiKit.money_text(int(r.penalty)), HudTheme.BAD)
	for n in r.get("notes", []):
		if not str(n).begins_with("Entrega a tiempo"):      # ya sale arriba como línea propia
			_note(left, n)
	_row(left, "Experiencia", "+%d XP" % int(r.get("xp", 0)), HudTheme.INFO)
	var fl: Array = trip.get("fines", [])
	if fl.is_empty():
		_row(right, "Multas", "ninguna", HudTheme.GOOD)
	for f in fl:
		_row(right, str(f.reason), "−" + UiKit.money_text(int(f.amount)), HudTheme.BAD)
	if float(trip.get("fuel_l", 0.0)) + float(trip.get("adblue_l", 0.0)) > 0.5:
		_row(right, "Repostado: %d L + %d L AdBlue" % [int(trip.fuel_l), int(trip.adblue_l)], "−" + UiKit.money_text(int(trip.fuel_cost)), HudTheme.WARN)
	if int(trip.get("assist_calls", 0)) > 0:
		_row(right, "Asistencia en carretera", "−" + UiKit.money_text(int(trip.assist_cost)), HudTheme.BAD)
	if int(r.get("costs", 0)) > 0:
		_row(right, "Seguro y mantenimiento", "−" + UiKit.money_text(int(r.costs)), HudTheme.WARN)
	if r.has("cargo") and JobBoard.cargo_sens(str(r.get("job", {}).get("cargo", "")), str(JobBoard.cargo_info(str(r.get("job", {}).get("cargo", ""))).trailer), false) > 0.0:
		var cc := float(r.cargo)
		_row(right, "Estado de la carga", "%d %%" % int(cc), HudTheme.GOOD if cc >= 99.5 else (HudTheme.WARN if cc >= 90.0 else HudTheme.BAD))
	var dmg := float(r.get("damage", 0.0))
	_row(right, "Daños del viaje", "%d %%" % int(dmg), HudTheme.GOOD if dmg < 1.0 else (HudTheme.WARN if dmg < 8.0 else HudTheme.BAD))
	if float(trip.get("trip_km", 0.0)) > 0.1:
		_row(right, "Recorrido", "%.1f km a %d km/h" % [float(trip.trip_km), int(trip.get("avg_kmh", 0.0))], HudTheme.INK)
		_row(right, "Consumo medio", "%.1f L/100" % float(trip.get("l100", 0.0)), HudTheme.INK)
	var stt: Dictionary = r.get("state", {})
	if not stt.is_empty():
		_row(right, "Depósito · AdBlue", "%d %% · %d %%" % [int(round(float(stt.fuel) * 100.0)), int(round(float(stt.adblue) * 100.0))], HudTheme.INK)
	if not abandoned:
		for w in r.get("star_notes", []):
			_note(left, w)
	if r.get("leveled", false):
		var lv := HudTheme.label("¡Subes a nivel %d! Mira si hay camiones y zonas nuevas." % Game.level(), 19, HudTheme.INFO, HudTheme.FONT_BOLD)
		lv.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(lv)
	var ok := UiKit.button("Continuar", queue_free, 22, true)
	ok.size_flags_horizontal = Control.SIZE_SHRINK_END
	vb.add_child(ok)
	ok.grab_focus.call_deferred()

func _column(parent: Control, title: String) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.custom_minimum_size = Vector2(380, 0)
	v.add_theme_constant_override("separation", 3)
	parent.add_child(v)
	v.add_child(HudTheme.label(title, 13, HudTheme.ACCENT, HudTheme.FONT_BOLD))
	var sep := HSeparator.new()
	var sb := StyleBoxLine.new()
	sb.color = Color(1, 1, 1, 0.12)
	sep.add_theme_stylebox_override("separator", sb)
	v.add_child(sep)
	return v

func _row(v: VBoxContainer, label: String, value: String, col: Color) -> void:
	var h := HBoxContainer.new()
	v.add_child(h)
	var l := HudTheme.label(label, 17, HudTheme.INK_DIM)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.clip_text = true
	h.add_child(l)
	h.add_child(HudTheme.label(value, 18, col, HudTheme.FONT_SEMI))

func _note(v: VBoxContainer, text: String) -> void:
	var l := HudTheme.label("· " + text, 14, HudTheme.INK_FAINT)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(360, 0)
	v.add_child(l)

func _process(delta: float) -> void:
	_t += delta
	_shown = move_toward(_shown, _target, maxf(200.0, absf(_target) * 1.2) * delta)
	_net_label.text = UiKit.money_text(int(round(_shown)))
	for i in _stars.size():
		var s: Star = _stars[i]
		s.k = clampf((_t - 0.3 - i * 0.35) / 0.3, 0.0, 1.0) if s.on else 1.0
		s.queue_redraw()
