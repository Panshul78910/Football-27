class_name PauseMenu
extends CanvasLayer
## Pauses the tree; Resume / Restart drill / Settings / Main menu.

signal restart_requested

var restart_label := "RESTART DRILL"
## Set before adding to the tree to offer substitutions (matches only).
var subs: Substitutions = null
var subs_team := 0
var _subs_panel: SubsPanel = null

var _root: Control
var _menu: VBoxContainer
var _settings: SettingsPanel
var _bindings: KeyBindingsPanel
var _resume: Button


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UITheme.get_theme()
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.08, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	_menu = VBoxContainer.new()
	_menu.add_theme_constant_override("separation", 12)
	center.add_child(_menu)
	var t := UITheme.label("PAUSED", 64, UITheme.ACCENT, 900)
	t.add_theme_font_override("font", UITheme.display_font())
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_menu.add_child(t)
	_resume = _button("RESUME", close)
	_button(restart_label, func() -> void:
		close()
		restart_requested.emit())
	if subs != null:
		_button("SUBSTITUTIONS", open_subs)
	_button("SETTINGS", _open_settings)
	_button("CONTROLS", func() -> void:
		_menu.visible = false
		_bindings.visible = true
		_bindings.focus_first())
	_button("MAIN MENU", func() -> void: SceneRouter.goto_menu())
	_settings = SettingsPanel.new()
	_settings.visible = false
	_settings.closed.connect(func() -> void:
		_settings.visible = false
		_menu.visible = true
		_resume.grab_focus())
	center.add_child(_settings)
	_bindings = KeyBindingsPanel.new()
	_bindings.visible = false
	_bindings.closed.connect(func() -> void:
		_bindings.visible = false
		_menu.visible = true
		_resume.grab_focus())
	center.add_child(_bindings)
	if subs != null:
		_subs_panel = SubsPanel.new()
		_subs_panel.subs = subs
		_subs_panel.team = subs_team
		_subs_panel.visible = false
		_subs_panel.closed.connect(func() -> void:
			_subs_panel.visible = false
			_menu.visible = true
			_resume.grab_focus())
		center.add_child(_subs_panel)
	visible = false


func _button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(380, 60)
	b.pressed.connect(func() -> void:
		AudioBank.play("ui_click", -6.0)
		cb.call())
	b.mouse_entered.connect(func() -> void: AudioBank.play("ui_hover", -14.0))
	_menu.add_child(b)
	return b


func _open_settings() -> void:
	_menu.visible = false
	_settings.visible = true
	_settings.focus_first()


func open_subs() -> void:
	if _subs_panel == null:
		return
	_menu.visible = false
	_subs_panel.visible = true
	_subs_panel.refresh()
	_subs_panel.focus_first()


func open() -> void:
	visible = true
	_menu.visible = true
	_settings.visible = false
	_bindings.visible = false
	if _subs_panel != null:
		_subs_panel.visible = false
	get_tree().paused = true
	_resume.grab_focus()


func close() -> void:
	visible = false
	get_tree().paused = false


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("pause"):
		if _bindings.visible:
			if not _bindings.is_listening():
				_bindings.closed.emit()
		elif _settings.visible:
			_settings.closed.emit()
		elif _subs_panel != null and _subs_panel.visible:
			_subs_panel.closed.emit()
		else:
			close()
		get_viewport().set_input_as_handled()
