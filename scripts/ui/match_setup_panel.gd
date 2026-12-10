class_name MatchSetupPanel
extends PanelContainer
## Exhibition match setup: clubs, format (11v11 / 5-a-side), formations,
## match length, and play or watch (AI vs AI). KICK OFF starts the match.

signal closed

var _home: OptionButton
var _away: OptionButton
var _format: OptionButton
var _formation: OptionButton
var _away_formation: OptionButton
var _length: OptionButton
var _mode: OptionButton
const FORMATIONS := ["4-3-3", "4-4-2"]


func _ready() -> void:
	theme = UITheme.get_theme()
	add_theme_stylebox_override("panel", UITheme.box(UITheme.PANEL, 16, 1, Color(1, 1, 1, 0.08)))
	custom_minimum_size = Vector2(760, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	add_child(v)
	var title := UITheme.label("EXHIBITION MATCH", 40, UITheme.TEXT, 900)
	title.add_theme_font_override("font", UITheme.display_font())
	v.add_child(title)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 28)
	grid.add_theme_constant_override("v_separation", 10)
	v.add_child(grid)
	var clubs := []
	for i in ClubLibrary.count():
		clubs.append(ClubLibrary.club_name(i))
	_home = _option(grid, "Your team", clubs, 0)
	_away = _option(grid, "Opponent", clubs, 1)
	_format = _option(grid, "Format", ["11 v 11", "5-a-side"], 0)
	_formation = _option(grid, "Your formation", FORMATIONS, 0)
	_away_formation = _option(grid, "Opponent formation", FORMATIONS, 1)
	var lengths := []
	for m in GameSettings.MATCH_LENGTHS:
		lengths.append("%d minutes" % m)
	_length = _option(grid, "Match length", lengths, GameSettings.match_length)
	_mode = _option(grid, "Mode", ["Play (control your team)", "Watch (AI vs AI)"], 0)
	_format.item_selected.connect(func(i: int) -> void:
		_formation.disabled = i == 1
		_away_formation.disabled = i == 1)
	var note := UITheme.label("Laws: offside, fouls, cards, penalties, throw-ins, corners, goal kicks.\nDifficulty (Settings) sets the opponent goalkeeper.", 16, UITheme.TEXT_DIM)
	v.add_child(note)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	v.add_child(h)
	var go := Button.new()
	go.text = "KICK OFF"
	go.custom_minimum_size = Vector2(260, 56)
	go.pressed.connect(_start)
	h.add_child(go)
	var back := Button.new()
	back.text = "BACK"
	back.custom_minimum_size = Vector2(220, 56)
	back.pressed.connect(func() -> void:
		AudioBank.play("ui_click", -6.0)
		closed.emit())
	h.add_child(back)


func focus_first() -> void:
	_home.grab_focus()


func _option(grid: GridContainer, text: String, items: Array, selected: int) -> OptionButton:
	var l := UITheme.label(text, 22, UITheme.TEXT_DIM, 600)
	l.custom_minimum_size = Vector2(260, 0)
	grid.add_child(l)
	var ob := OptionButton.new()
	for it in items:
		ob.add_item(str(it))
	ob.select(selected)
	ob.custom_minimum_size = Vector2(400, 46)
	grid.add_child(ob)
	return ob


func _start() -> void:
	AudioBank.play("ui_click", -4.0)
	GameSettings.match_length = _length.selected
	GameSettings.save_settings()
	var away := _away.selected
	if away == _home.selected:
		away = (away + 1) % ClubLibrary.count()
	SceneRouter.goto_match({
		"home": _home.selected,
		"away": away,
		"format": "5v5" if _format.selected == 1 else "11v11",
		"formation": FORMATIONS[_formation.selected],
		"away_formation": FORMATIONS[_away_formation.selected],
		"half_seconds": GameSettings.half_real_seconds(),
		"human_team": 0 if _mode.selected == 0 else -1,
	})
