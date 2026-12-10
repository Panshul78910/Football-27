class_name HUD
extends CanvasLayer
## In-game overlay: drill card + stats, timer, big announcements, controlled
## player card with stamina, kick power meter, radar and a controls panel.

var _title: Label
var _subtitle: Label
var _stats: Label
var _timer: Label
var _announce: Label
var _announce_sub: Label
var _announce_tw: Tween
var _player_name: Label
var _player_num: Label
var _stamina: ProgressBar
var _power_box: Control
var _power: ProgressBar
var _power_label: Label
var _help: PanelContainer
var _toast: Label
var _toast_tw: Tween
var minimap: Minimap
var _card: PanelContainer
var _player_card: PanelContainer
var _help_label: Label
var _score_box: PanelContainer
var _score_home: Label
var _score_away: Label
var _score_value: Label
var _clock: Label
var _home_bar: ColorRect
var _away_bar: ColorRect
var _phase_label: Label
var _cut: ColorRect
var _match_mode := false




func _ready() -> void:
	layer = 10
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UITheme.get_theme()
	add_child(root)

	# Drill card (top-left)
	var card := PanelContainer.new()
	_card = card
	card.position = Vector2(32, 28)
	card.add_theme_stylebox_override("panel", UITheme.box(UITheme.PANEL, 12))
	root.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	card.add_child(v)
	var stripe := ColorRect.new()
	stripe.color = UITheme.ACCENT
	stripe.custom_minimum_size = Vector2(60, 4)
	v.add_child(stripe)
	_title = UITheme.label("TRAINING", 28, UITheme.TEXT, 800)
	_title.add_theme_font_override("font", UITheme.display_font())
	v.add_child(_title)
	_subtitle = UITheme.label("", 17, UITheme.TEXT_DIM)
	v.add_child(_subtitle)
	_stats = UITheme.label("", 20, UITheme.TEXT)
	v.add_child(_stats)

	# Timer (top-centre)
	_timer = UITheme.label("", 44, UITheme.ACCENT, 800)
	_timer.add_theme_font_override("font", UITheme.display_font())
	_timer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	place(_timer, Control.PRESET_CENTER_TOP, Vector2(-120, 24), Vector2(240, 60))
	_timer.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	_timer.add_theme_constant_override("outline_size", 8)
	root.add_child(_timer)

	# Announcement (centre)
	var ann := VBoxContainer.new()
	place(ann, Control.PRESET_CENTER, Vector2(-500, -200), Vector2(1000, 200))
	ann.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(ann)
	_announce = UITheme.label("", 120, UITheme.ACCENT, 900)
	_announce.add_theme_font_override("font", UITheme.display_font())
	_announce.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_announce.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.08, 0.85))
	_announce.add_theme_constant_override("outline_size", 18)
	ann.add_child(_announce)
	_announce_sub = UITheme.label("", 30, UITheme.TEXT, 600)
	_announce_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_announce_sub.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	_announce_sub.add_theme_constant_override("outline_size", 8)
	ann.add_child(_announce_sub)
	ann.modulate.a = 0.0
	_announce.set_meta("box", ann)

	# Toast (small feedback, lower centre)
	_toast = UITheme.label("", 26, UITheme.TEXT, 700)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	place(_toast, Control.PRESET_CENTER_BOTTOM, Vector2(-300, -230), Vector2(600, 40))
	_toast.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	_toast.add_theme_constant_override("outline_size", 8)
	_toast.modulate.a = 0.0
	root.add_child(_toast)

	# Player card (bottom-left)
	var pc := PanelContainer.new()
	_player_card = pc
	place(pc, Control.PRESET_BOTTOM_LEFT, Vector2(32, -132), Vector2(340, 104))
	pc.custom_minimum_size = Vector2(340, 0)
	pc.add_theme_stylebox_override("panel", UITheme.box(UITheme.PANEL, 12))
	root.add_child(pc)
	var ph := HBoxContainer.new()
	ph.add_theme_constant_override("separation", 14)
	pc.add_child(ph)
	_player_num = UITheme.label("9", 48, UITheme.ACCENT, 900)
	_player_num.add_theme_font_override("font", UITheme.display_font())
	ph.add_child(_player_num)
	var pv := VBoxContainer.new()
	pv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ph.add_child(pv)
	_player_name = UITheme.label("Player", 22, UITheme.TEXT, 700)
	pv.add_child(_player_name)
	pv.add_child(UITheme.label("STAMINA", 13, UITheme.TEXT_DIM, 700))
	_stamina = ProgressBar.new()
	_stamina.custom_minimum_size = Vector2(200, 10)
	_stamina.show_percentage = false
	_stamina.max_value = 1.0
	pv.add_child(_stamina)

	# Power meter (bottom-centre)
	_power_box = VBoxContainer.new()
	place(_power_box, Control.PRESET_CENTER_BOTTOM, Vector2(-210, -150), Vector2(420, 60))
	root.add_child(_power_box)
	_power_label = UITheme.label("SHOT", 20, UITheme.ACCENT, 800)
	_power_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_power_box.add_child(_power_label)
	_power = ProgressBar.new()
	_power.custom_minimum_size = Vector2(420, 18)
	_power.max_value = 1.0
	_power.show_percentage = false
	_power_box.add_child(_power)
	_power_box.visible = false

	# Radar (bottom-right)
	minimap = Minimap.new()
	minimap.custom_minimum_size = Vector2(315, 204)
	minimap.size = Vector2(315, 204)
	place(minimap, Control.PRESET_BOTTOM_RIGHT, Vector2(-347, -236), Vector2(315, 204))
	minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(minimap)

	# Controls help (right)
	_help = PanelContainer.new()
	place(_help, Control.PRESET_TOP_RIGHT, Vector2(-560, 28), Vector2(530, 0))
	_help.add_theme_stylebox_override("panel", UITheme.box(Color(0.05, 0.07, 0.15, 0.78), 12))
	root.add_child(_help)
	var hv := VBoxContainer.new()
	_help.add_child(hv)
	hv.add_child(UITheme.label("CONTROLS", 16, UITheme.ACCENT, 800))
	_help_label = UITheme.label(_help_text(false), 15, UITheme.TEXT, 500)
	_help_label.add_theme_font_override("font", _mono())
	hv.add_child(_help_label)
	var gs := get_node_or_null("/root/GameSettings")
	_help.visible = gs == null or gs.show_help
	if gs != null:
		gs.changed.connect(func() -> void: refresh_help(_match_mode))

	# Black flash used to hide set-piece repositioning.
	_cut = ColorRect.new()
	_cut.color = Color(0.02, 0.03, 0.06, 0.0)
	_cut.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cut.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_cut)

	# Match scoreboard (top-left, hidden in training)
	_score_box = PanelContainer.new()
	_score_box.position = Vector2(32, 28)
	_score_box.add_theme_stylebox_override("panel", UITheme.box(UITheme.PANEL, 10))
	_score_box.visible = false
	root.add_child(_score_box)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 0)
	_score_box.add_child(sv)
	var sh := HBoxContainer.new()
	sh.add_theme_constant_override("separation", 12)
	sv.add_child(sh)
	_home_bar = ColorRect.new()
	_home_bar.custom_minimum_size = Vector2(8, 40)
	sh.add_child(_home_bar)
	_score_home = UITheme.label("HOM", 30, UITheme.TEXT, 800)
	_score_home.add_theme_font_override("font", UITheme.display_font())
	sh.add_child(_score_home)
	_score_value = UITheme.label("0 - 0", 34, UITheme.ACCENT, 900)
	_score_value.add_theme_font_override("font", UITheme.display_font())
	sh.add_child(_score_value)
	_score_away = UITheme.label("AWY", 30, UITheme.TEXT, 800)
	_score_away.add_theme_font_override("font", UITheme.display_font())
	sh.add_child(_score_away)
	_away_bar = ColorRect.new()
	_away_bar.custom_minimum_size = Vector2(8, 40)
	sh.add_child(_away_bar)
	_clock = UITheme.label("00:00", 28, UITheme.TEXT, 700)
	_clock.add_theme_font_override("font", _mono())
	_clock.custom_minimum_size = Vector2(110, 0)
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	sh.add_child(_clock)
	_phase_label = UITheme.label("", 16, UITheme.ACCENT2, 700)
	sv.add_child(_phase_label)


## Anchors `c` to `preset` and offsets it by `offset` (relative to the anchor).
static func place(c: Control, preset: int, offset: Vector2, sz: Vector2) -> void:
	c.set_anchors_preset(preset)
	c.offset_left = offset.x
	c.offset_top = offset.y
	if sz != Vector2.ZERO:
		c.offset_right = offset.x + sz.x
		c.offset_bottom = offset.y + sz.y


func _help_text(match_mode: bool) -> String:
	var gs := get_node_or_null("/root/GameSettings")
	return gs.help_lines(match_mode) if gs != null else ""


func refresh_help(match_mode: bool) -> void:
	_match_mode = match_mode
	_help_label.text = _help_text(match_mode)


## Match mode: scoreboard instead of the drill card.
func setup_match(home: String, away: String, home_color: Color, away_color: Color) -> void:
	_card.visible = false
	_score_box.visible = true
	_score_home.text = home
	_score_away.text = away
	_home_bar.color = home_color
	_away_bar.color = away_color
	refresh_help(true)


## Instant black, then fade back in (a broadcast-style cut).
func cut_flash() -> void:
	_cut.color.a = 1.0
	var tw := create_tween()
	tw.tween_interval(0.08)
	tw.tween_property(_cut, "color:a", 0.0, 0.35)


func set_score(home: int, away: int, clock: String, phase_text: String) -> void:
	_score_value.text = "%d - %d" % [home, away]
	_clock.text = clock
	_phase_label.text = phase_text


static func _mono() -> SystemFont:
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Cascadia Mono", "Consolas", "monospace"])
	return f


func toggle_help() -> void:
	_help.visible = not _help.visible
	var gs := get_node_or_null("/root/GameSettings")
	if gs != null:
		gs.show_help = _help.visible
		gs.save_settings()


func set_title(title: String, subtitle: String) -> void:
	_title.text = title.to_upper()
	_subtitle.text = subtitle


func set_stats(text: String) -> void:
	_stats.text = text


func set_timer(seconds: float) -> void:
	if seconds < 0.0:
		_timer.text = ""
		return
	var s := int(ceil(seconds))
	_timer.text = "%d:%02d" % [s / 60, s % 60]
	_timer.add_theme_color_override("font_color", UITheme.DANGER if seconds < 10.0 else UITheme.ACCENT)


func set_player(p: FootballPlayer) -> void:
	_player_card.visible = p != null
	if p == null:
		return
	_player_name.text = p.display_name
	_player_num.text = str(p.shirt_number)
	_stamina.value = p.stamina
	var fill := UITheme.box(UITheme.ACCENT if p.stamina > 0.35 else UITheme.DANGER, 4)
	_stamina.add_theme_stylebox_override("fill", fill)


func set_charge(kind: int, value: float, visible_now: bool) -> void:
	_power_box.visible = visible_now
	if visible_now:
		_power.value = value
		_power_label.text = KickRequest.kind_name(kind).to_upper()
		var c := UITheme.ACCENT if value < 0.88 else UITheme.DANGER
		_power.add_theme_stylebox_override("fill", UITheme.box(c, 4))


func announce(text: String, sub: String = "", color: Color = UITheme.ACCENT, duration := 2.0) -> void:
	var box: Control = _announce.get_meta("box")
	_announce.text = text
	_announce.add_theme_color_override("font_color", color)
	_announce_sub.text = sub
	if _announce_tw != null:
		_announce_tw.kill()
	box.modulate.a = 0.0
	box.scale = Vector2(1.25, 1.25)
	box.pivot_offset = box.size * 0.5
	_announce_tw = create_tween()
	_announce_tw.set_parallel(true)
	_announce_tw.tween_property(box, "modulate:a", 1.0, 0.18)
	_announce_tw.tween_property(box, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_announce_tw.chain().tween_interval(duration)
	_announce_tw.chain().tween_property(box, "modulate:a", 0.0, 0.4)


func toast(text: String, color: Color = UITheme.TEXT) -> void:
	_toast.text = text
	_toast.add_theme_color_override("font_color", color)
	if _toast_tw != null:
		_toast_tw.kill()
	_toast.modulate.a = 1.0
	_toast_tw = create_tween()
	_toast_tw.tween_interval(1.1)
	_toast_tw.tween_property(_toast, "modulate:a", 0.0, 0.4)
