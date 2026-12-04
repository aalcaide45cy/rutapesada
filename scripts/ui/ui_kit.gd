class_name UiKit
extends RefCounted
## Piezas comunes de los menús (botones, paneles, fondos) con el mismo estilo que el HUD.

static func style_button(b: Button, size := 22, primary := false) -> void:
	b.add_theme_font_override("font", HudTheme.FONT_SEMI)
	b.add_theme_font_size_override("font_size", size)
	b.focus_mode = Control.FOCUS_ALL
	var states := {
		"normal": Color(0.08, 0.085, 0.1, 0.88) if not primary else Color(0.85, 0.45, 0.08, 0.95),
		"hover": Color(0.16, 0.17, 0.2, 0.95) if not primary else Color(1.0, 0.58, 0.12, 1.0),
		"pressed": Color(0.22, 0.12, 0.03, 1.0),
		"focus": Color(0.16, 0.17, 0.2, 0.95) if not primary else Color(1.0, 0.58, 0.12, 1.0),
		"disabled": Color(0.07, 0.07, 0.08, 0.6),
	}
	for st in states:
		var sb := StyleBoxFlat.new()
		sb.bg_color = states[st]
		sb.set_corner_radius_all(8)
		sb.content_margin_left = 18
		sb.content_margin_right = 18
		sb.content_margin_top = 8
		sb.content_margin_bottom = 8
		sb.border_color = HudTheme.ACCENT if st in ["hover", "focus"] else Color(1, 1, 1, 0.08)
		sb.set_border_width_all(2 if st in ["hover", "focus"] else 1)
		sb.anti_aliasing = true
		b.add_theme_stylebox_override(st, sb)
	b.add_theme_color_override("font_color", HudTheme.INK)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", HudTheme.INK_FAINT)

static func button(text: String, cb: Callable, size := 22, primary := false) -> Button:
	var b := Button.new()
	b.text = text
	style_button(b, size, primary)
	if cb.is_valid():
		b.pressed.connect(cb)
	return b

static func title(text: String, size := 34) -> Label:
	var l := HudTheme.label(text, size, HudTheme.INK, HudTheme.FONT_BOLD)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	l.add_theme_constant_override("outline_size", 6)
	return l

static func panel(radius := 14, pad := 18.0) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := HudTheme.panel(radius, pad)
	sb.bg_color = Color(0.05, 0.055, 0.065, 0.93)
	p.add_theme_stylebox_override("panel", sb)
	return p

static func full_rect(c: Control) -> Control:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return c

## Fondo de menú: cielo, montañas, colinas y bosque del arte del juego, con un leve movimiento.
static func scenic_background(parent: Control, desert := false) -> Control:
	var root := Control.new()
	full_rect(root)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(root)
	var layers := ["dsky.jpg", "dmesa.png", "ddune.png"] if desert else ["sky.jpg", "mtn.png", "hills.png", "forest.png"]
	for i in layers.size():
		var path: String = "res://art/" + layers[i]
		if not ResourceLoader.exists(path):
			continue
		var tr := TextureRect.new()
		tr.texture = load(path)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED if i == 0 else TextureRect.STRETCH_SCALE
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if i == 0:
			full_rect(tr)
		else:
			tr.anchor_left = -0.1
			tr.anchor_right = 1.1
			tr.anchor_top = 0.38 + 0.12 * i
			tr.anchor_bottom = 1.0
			tr.set_meta("drift", 4.0 + 6.0 * i)
		root.add_child(tr)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.25)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	full_rect(shade)
	root.add_child(shade)
	return root

static func money_text(v: int) -> String:
	var s := str(absi(v))
	var out := ""
	while s.length() > 3:
		out = "." + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if v < 0 else "") + s + out + " $"

static func time_text(sec: float) -> String:
	var s := int(sec)
	if s >= 3600:
		return "%d h %02d min" % [s / 3600, (s % 3600) / 60]
	return "%d:%02d" % [s / 60, s % 60]
