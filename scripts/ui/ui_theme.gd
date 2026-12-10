class_name UITheme
extends RefCounted
## FOOTBALL 27 visual identity: midnight navy, electric lime, cyan accents,
## Segoe UI (system font, no bundled font licence needed).

const BG := Color(0.043, 0.063, 0.125)
const PANEL := Color(0.07, 0.1, 0.2, 0.88)
const PANEL_LIGHT := Color(0.12, 0.16, 0.3, 0.92)
const ACCENT := Color(0.78, 1.0, 0.24)
const ACCENT2 := Color(0.14, 0.88, 1.0)
const TEXT := Color(0.95, 0.96, 1.0)
const TEXT_DIM := Color(0.62, 0.68, 0.8)
const DANGER := Color(1.0, 0.36, 0.42)

static var _theme: Theme


## Fonts are cached per weight: every new SystemFont re-resolves the Windows
## font and starts an empty glyph cache, which made each overlay / toast that
## created labels stall for tens of milliseconds (half-time screen: ~130 ms).
## Returned fonts are shared — do not modify them.
static var _fonts := {}
static var _display: SystemFont


static func font(weight: int = 400, italic := false) -> SystemFont:
	var key := weight * 2 + (1 if italic else 0)
	if _fonts.has(key):
		return _fonts[key]
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Segoe UI", "Bahnschrift", "Arial", "sans-serif"])
	f.font_weight = weight
	f.font_italic = italic
	f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	_fonts[key] = f
	return f


static func display_font() -> SystemFont:
	if _display != null:
		return _display
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Bahnschrift", "Segoe UI Black", "Segoe UI", "Arial Black", "sans-serif"])
	f.font_weight = 800
	_display = f
	return f


static func box(c: Color, radius := 10, border := 0, border_color := Color.TRANSPARENT) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(radius)
	s.set_border_width_all(border)
	s.border_color = border_color
	s.content_margin_left = 18
	s.content_margin_right = 18
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	s.anti_aliasing = true
	return s


static func get_theme() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	t.default_font = font(500)
	t.default_font_size = 22
	t.set_color("font_color", "Label", TEXT)
	# Buttons
	var normal := box(Color(0.09, 0.13, 0.25, 0.85), 8, 0)
	normal.border_width_left = 4
	normal.border_color = Color(1, 1, 1, 0.08)
	var hover := box(Color(0.14, 0.2, 0.36, 0.95), 8, 0)
	hover.border_width_left = 6
	hover.border_color = ACCENT
	var pressed := box(ACCENT.darkened(0.15), 8, 0)
	var disabled := box(Color(0.08, 0.1, 0.16, 0.6), 8)
	var focus := box(Color(0, 0, 0, 0), 8, 2, ACCENT2)
	for cls in ["Button", "OptionButton", "CheckButton"]:
		t.set_stylebox("normal", cls, normal)
		t.set_stylebox("hover", cls, hover)
		t.set_stylebox("pressed", cls, pressed)
		t.set_stylebox("hover_pressed", cls, pressed)
		t.set_stylebox("disabled", cls, disabled)
		t.set_stylebox("focus", cls, focus)
		t.set_color("font_color", cls, TEXT)
		t.set_color("font_hover_color", cls, Color.WHITE)
		t.set_color("font_pressed_color", cls, BG)
		t.set_color("font_hover_pressed_color", cls, BG)
		t.set_color("font_focus_color", cls, Color.WHITE)
		t.set_color("font_disabled_color", cls, TEXT_DIM)
		t.set_font_size("font_size", cls, 22)
	t.set_stylebox("panel", "PanelContainer", box(PANEL, 14))
	t.set_stylebox("panel", "Panel", box(PANEL, 14))
	# Sliders
	var track := box(Color(1, 1, 1, 0.12), 4)
	track.content_margin_top = 3
	track.content_margin_bottom = 3
	var fill := box(ACCENT, 4)
	fill.content_margin_top = 3
	fill.content_margin_bottom = 3
	t.set_stylebox("slider", "HSlider", track)
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill)
	# Popup menus (OptionButton dropdowns)
	t.set_stylebox("panel", "PopupMenu", box(PANEL_LIGHT, 8))
	t.set_color("font_color", "PopupMenu", TEXT)
	t.set_color("font_hover_color", "PopupMenu", BG)
	t.set_stylebox("hover", "PopupMenu", box(ACCENT, 6))
	t.set_font_size("font_size", "PopupMenu", 20)
	# Progress bars
	t.set_stylebox("background", "ProgressBar", box(Color(1, 1, 1, 0.1), 4))
	t.set_stylebox("fill", "ProgressBar", box(ACCENT, 4))
	_theme = t
	return t


static func label(text: String, size := 22, color := TEXT, weight := 500) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if weight != 500:
		l.add_theme_font_override("font", font(weight))
	return l
