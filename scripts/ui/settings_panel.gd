class_name SettingsPanel
extends PanelContainer
## Functional settings screen: every control writes to GameSettings, applies
## immediately and persists to user://settings.cfg.

signal closed

var _first: Control


func _ready() -> void:
	theme = UITheme.get_theme()
	add_theme_stylebox_override("panel", UITheme.box(UITheme.PANEL, 16, 1, Color(1, 1, 1, 0.08)))
	custom_minimum_size = Vector2(720, 0)
	var gs := get_node("/root/GameSettings")
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	add_child(v)
	var title := UITheme.label("SETTINGS", 40, UITheme.TEXT, 900)
	title.add_theme_font_override("font", UITheme.display_font())
	v.add_child(title)
	var bar := ColorRect.new()
	bar.color = UITheme.ACCENT
	bar.custom_minimum_size = Vector2(80, 4)
	v.add_child(bar)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 28)
	grid.add_theme_constant_override("v_separation", 10)
	v.add_child(grid)

	_first = _option(grid, "Display mode", ["Windowed", "Fullscreen"], 1 if gs.fullscreen else 0,
		func(i: int) -> void: gs.fullscreen = i == 1)
	_check(grid, "V-Sync", gs.vsync, func(b: bool) -> void: gs.vsync = b)
	_option(grid, "Graphics quality", gs.QUALITY_NAMES, gs.quality, func(i: int) -> void: gs.quality = i)
	_option(grid, "Player models (next match)", ["Simple", "Detailed"], gs.player_models, func(i: int) -> void: gs.player_models = i)
	_option(grid, "Camera", gs.CAMERA_NAMES, gs.camera_mode, func(i: int) -> void: gs.camera_mode = i)
	_option(grid, "Camera distance", gs.ZOOM_NAMES, gs.camera_zoom, func(i: int) -> void: gs.camera_zoom = i)
	_option(grid, "Difficulty", gs.DIFFICULTY_NAMES, gs.difficulty, func(i: int) -> void: gs.difficulty = i)
	var lengths := []
	for m in gs.MATCH_LENGTHS:
		lengths.append("%d minutes" % m)
	_option(grid, "Match length", lengths, gs.match_length, func(i: int) -> void: gs.match_length = i)
	_check(grid, "Auto-switch to receiver", gs.auto_switch, func(b: bool) -> void: gs.auto_switch = b)
	_slider(grid, "Master volume", gs.master_volume, func(x: float) -> void: gs.master_volume = x)
	_slider(grid, "Crowd volume", gs.crowd_volume, func(x: float) -> void:
		gs.crowd_volume = x
		AudioBank.refresh_crowd_volume())
	_check(grid, "Show controls panel", gs.show_help, func(b: bool) -> void: gs.show_help = b)

	var note := UITheme.label("Changes apply instantly and are saved automatically.", 16, UITheme.TEXT_DIM)
	v.add_child(note)
	var back := Button.new()
	back.text = "BACK"
	back.custom_minimum_size = Vector2(220, 52)
	back.pressed.connect(func() -> void:
		AudioBank.play("ui_click", -6.0)
		closed.emit())
	v.add_child(back)


func focus_first() -> void:
	if _first != null:
		_first.grab_focus()


func _row_label(grid: GridContainer, text: String) -> void:
	var l := UITheme.label(text, 22, UITheme.TEXT_DIM, 600)
	l.custom_minimum_size = Vector2(260, 0)
	grid.add_child(l)


func _commit() -> void:
	var gs := get_node("/root/GameSettings")
	gs.apply()
	gs.save_settings()
	AudioBank.play("ui_click", -8.0)


func _option(grid: GridContainer, text: String, items: Array, selected: int, setter: Callable) -> OptionButton:
	_row_label(grid, text)
	var ob := OptionButton.new()
	for it in items:
		ob.add_item(str(it))
	ob.select(selected)
	ob.custom_minimum_size = Vector2(360, 46)
	ob.item_selected.connect(func(i: int) -> void:
		setter.call(i)
		_commit())
	grid.add_child(ob)
	return ob


func _check(grid: GridContainer, text: String, value: bool, setter: Callable) -> void:
	_row_label(grid, text)
	var cb := CheckButton.new()
	cb.button_pressed = value
	cb.text = "On" if value else "Off"
	cb.toggled.connect(func(b: bool) -> void:
		cb.text = "On" if b else "Off"
		setter.call(b)
		_commit())
	grid.add_child(cb)


func _slider(grid: GridContainer, text: String, value: float, setter: Callable) -> void:
	_row_label(grid, text)
	var h := HBoxContainer.new()
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.value = value
	s.custom_minimum_size = Vector2(290, 32)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var pct := UITheme.label("%d%%" % int(round(value * 100.0)), 20, UITheme.TEXT)
	pct.custom_minimum_size = Vector2(60, 0)
	s.value_changed.connect(func(x: float) -> void:
		pct.text = "%d%%" % int(round(x * 100.0))
		setter.call(x)
		_commit())
	h.add_child(s)
	h.add_child(pct)
	grid.add_child(h)
