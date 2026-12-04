class_name HudTheme
extends RefCounted
## Tipografías y colores comunes del HUD (cuadro de instrumentos, paneles y avisos).
## Barlow Semi Condensed tiene licencia SIL OFL 1.1 (ver fonts/): se pueden vender con el juego.

const FONT := preload("res://fonts/BarlowSemiCondensed-Medium.ttf")
const FONT_SEMI := preload("res://fonts/BarlowSemiCondensed-SemiBold.ttf")
const FONT_BOLD := preload("res://fonts/BarlowSemiCondensed-Bold.ttf")

const INK := Color(0.93, 0.94, 0.95)              # texto principal
const INK_DIM := Color(0.62, 0.65, 0.69)          # rótulos
const INK_FAINT := Color(0.38, 0.4, 0.44)
const ACCENT := Color(1.0, 0.58, 0.12)            # naranja (agujas, acentos)
const PANEL := Color(0.055, 0.06, 0.068, 0.86)
const PANEL_EDGE := Color(1, 1, 1, 0.09)
const GOOD := Color(0.36, 0.86, 0.5)
const WARN := Color(1.0, 0.68, 0.12)
const BAD := Color(1.0, 0.27, 0.2)
const INFO := Color(0.35, 0.68, 1.0)

## Panel translúcido de esquinas redondeadas (tarjeta de encargo, leyenda, avisos).
static func panel(radius := 10, pad := 12.0, accent := Color.TRANSPARENT) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = PANEL
	sb.set_corner_radius_all(radius)
	sb.border_color = PANEL_EDGE
	sb.set_border_width_all(1)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad * 0.7
	sb.content_margin_bottom = pad * 0.7
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0, 2)
	sb.anti_aliasing = true
	if accent.a > 0.0:
		sb.border_color = accent
		sb.border_width_left = 3
	return sb

static func label(text := "", size := 16, color := INK, font: Font = FONT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l
