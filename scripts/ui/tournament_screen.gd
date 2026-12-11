class_name TournamentScreen
extends Control
## Tournament hub. Without a tournament: choose competition, team and format.
## With one: league table, this round's fixtures and the user's next match
## (PLAY → pre-match flow with the teams fixed, or SIMULATE with the quick
## result model). Every competition is played as a league; knock-out rounds
## are not implemented and are labelled as such.

signal closed
signal play_fixture(index: int)

var db: FootballDB
var bot := false               # automated runs never write the save file
var _body: VBoxContainer
var _comp_ids: Array = []
var _comp_sel: UISelector
var _team_sel: UISelector
var _fmt_sel: UISelector
var _team_ids: Array = []
var _first: Control


func _ready() -> void:
	theme = UITheme.get_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	db = FootballDB.shared()
	var bg := ColorRect.new()
	bg.color = Color(UITheme.BG, 0.93)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	for s in ["left", "right"]:
		m.add_theme_constant_override("margin_" + s, 96)
	m.add_theme_constant_override("margin_top", 52)
	m.add_theme_constant_override("margin_bottom", 40)
	add_child(m)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 22)
	m.add_child(_body)
	if SceneRouter.tournament == null and not bot:
		SceneRouter.tournament = Tournament.load_saved()
	# Visual-inspection hook (bot runs only, never saved): --tournament-demo=ROUNDS
	if bot and DebugCapture.args.has("tournament-demo"):
		var t := Tournament.create(db, "abn_pd", "c_mer", false, 27)
		for i in int(str(DebugCapture.args["tournament-demo"])):
			var u := t.next_user_fixture()
			if u >= 0 and int(t.fixtures[u]["round"]) == t.current_round():
				t.record(u, 2, 1)
			t.sim_other_fixtures(db, t.current_round())
		SceneRouter.tournament = t
	_rebuild()


func focus_first() -> void:
	if _first != null:
		_first.grab_focus()


func back() -> void:
	closed.emit()


func _t() -> Tournament:
	return SceneRouter.tournament


func _save() -> void:
	if not bot and _t() != null:
		_t().save()


func _rebuild() -> void:
	for c in _body.get_children():
		c.queue_free()
	_first = null
	if _t() == null:
		_build_setup()
	else:
		_build_hub()
	focus_first()
	UITheme.reveal(_body, Vector2(0, 20), 0.25)


# ------------------------------------------------------------------ setup
func _build_setup() -> void:
	_body.add_child(UITheme.screen_title("Tournament", "New competition"))
	_comp_ids.clear()
	var names := []
	var subs := []
	for cid in db.competitions:
		var c: Dictionary = db.competitions[cid]
		if (c.get("teams", []) as Array).size() < 2:
			continue
		_comp_ids.append(cid)
		names.append(str(c.get("name", cid)))
		subs.append("%d teams · %s · %s" % [(c["teams"] as Array).size(), str(c.get("kind", "league")).capitalize(), str(c.get("season", ""))])
	var grid := VBoxContainer.new()
	grid.add_theme_constant_override("separation", 14)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_child(grid)
	grid.add_child(UITheme.caption("Competition", 17))
	_comp_sel = UISelector.make(names, 0, 760, subs)
	_comp_sel.changed.connect(func(_i: int) -> void: _fill_teams())
	grid.add_child(_comp_sel)
	grid.add_child(UITheme.caption("Your team", 17))
	_team_sel = UISelector.make(["-"], 0, 760, ["-"])
	grid.add_child(_team_sel)
	grid.add_child(UITheme.caption("Format", 17))
	_fmt_sel = UISelector.make(["Single round-robin", "Home and away"], 0, 760, ["Everyone plays everyone once", "Everyone plays everyone twice"])
	grid.add_child(_fmt_sel)
	var note := UITheme.label("Every competition is played as a league table. Knock-out rounds and penalty shoot-outs are in development.\nYour matches are played in the match engine; other fixtures are decided by a rating-based result model.", 18, UITheme.TEXT_DIM)
	note.custom_minimum_size = Vector2(760, 0)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	grid.add_child(note)
	_fill_teams()
	_first = _comp_sel
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 20)
	_body.add_child(foot)
	foot.add_child(UITheme.button("BACK", back, 200))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(sp)
	foot.add_child(UITheme.button("START TOURNAMENT", _start, 380, true))


func _fill_teams() -> void:
	var c: Dictionary = db.competitions[_comp_ids[_comp_sel.index]]
	_team_ids = (c.get("teams", []) as Array).filter(func(x: Variant) -> bool: return db.teams.has(str(x)))
	var names := []
	var subs := []
	for id in _team_ids:
		names.append(str(db.team(str(id))["name"]))
		subs.append("Rated %d" % db.team_rating(str(id)))
	_team_sel.subs = subs
	_team_sel.set_options(names, 0)


func _start() -> void:
	var seed := int(Time.get_unix_time_from_system()) % 100000 if not bot else 27
	SceneRouter.tournament = Tournament.create(db, str(_comp_ids[_comp_sel.index]), str(_team_ids[_team_sel.index]), _fmt_sel.index == 1, seed)
	_save()
	_rebuild()


# ------------------------------------------------------------------ hub
func _build_hub() -> void:
	var t := _t()
	var head := HBoxContainer.new()
	_body.add_child(head)
	var title := UITheme.screen_title(t.name, "Tournament · %s" % t.season if t.season != "" else "Tournament")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var status := UITheme.display("FINISHED" if t.is_finished() else "ROUND %d / %d" % [t.current_round(), t.rounds()], 40, UITheme.ACCENT, 700)
	status.size_flags_vertical = Control.SIZE_SHRINK_END
	head.add_child(status)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 40)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_child(row)
	row.add_child(_table_panel(t))
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 16)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(right)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 20)
	_body.add_child(foot)
	foot.add_child(UITheme.button("BACK", back, 200))
	foot.add_child(UITheme.button("ABANDON", _abandon, 220))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(sp)
	if t.is_finished():
		right.add_child(_champion_card(t))
		var nb := UITheme.button("NEW TOURNAMENT", _abandon, 380, true)
		foot.add_child(nb)
		_first = nb
	else:
		var fi := t.next_user_fixture()
		if fi >= 0:
			right.add_child(_next_match_card(t, fi))
			var sim := UITheme.button("SIMULATE", func() -> void: _simulate(fi), 240)
			foot.add_child(sim)
			var play := UITheme.button("PLAY MATCH", func() -> void: play_fixture.emit(fi), 320, true)
			foot.add_child(play)
			_first = play
		else:
			var adv := UITheme.button("SIMULATE ROUND", func() -> void:
				t.sim_other_fixtures(db, t.current_round())
				_save()
				_rebuild(), 380, true)
			foot.add_child(adv)
			_first = adv
		right.add_child(_round_panel(t, t.current_round()))
	var last := t.current_round() - 1
	if last >= 1:
		right.add_child(_round_panel(t, last))


func _table_panel(t: Tournament) -> Control:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(900, 0)
	p.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	p.add_child(v)
	v.add_child(_table_row(["#", "TEAM", "P", "W", "D", "L", "GD", "PTS"], true, false, Color.TRANSPARENT))
	var rows := t.table(db)
	for i in rows.size():
		var r: Dictionary = rows[i]
		var tid := str(r["team"])
		var col := Color.from_string(str(db.kits.get(tid, {}).get("home", {}).get("primary", "#ffffff")), Color.WHITE)
		v.add_child(_table_row([str(i + 1), str(db.team(tid)["name"]), str(r["p"]), str(r["w"]), str(r["d"]), str(r["l"]),
			("%+d" % r["gd"]) if r["gd"] != 0 else "0", str(r["pts"])], false, tid == t.user_team, col))
	return p


func _table_row(cells: Array, header: bool, mine: bool, chip: Color) -> Control:
	var bg := PanelContainer.new()
	var st := UITheme.box(Color(UITheme.ACCENT, 0.16) if mine else (Color(1, 1, 1, 0.03) if not header else Color.TRANSPARENT), 3)
	st.content_margin_left = 12
	st.content_margin_right = 12
	st.content_margin_top = 5
	st.content_margin_bottom = 5
	bg.add_theme_stylebox_override("panel", st)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	bg.add_child(h)
	var widths := [40, 0, 54, 54, 54, 54, 70, 70]
	for i in cells.size():
		if i == 1 and not header:
			h.add_child(UITheme.color_chip(UITheme.team_tint(chip), 5, 26))
		var l := UITheme.caption(str(cells[i]), 15) if header else UITheme.display(str(cells[i]), 24, UITheme.ACCENT if (mine and i == 1) else UITheme.TEXT, 700 if i in [1, 7] else 500)
		if widths[i] == 0:
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			l.clip_text = true
		else:
			l.custom_minimum_size = Vector2(widths[i], 0)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		h.add_child(l)
	return bg


func _next_match_card(t: Tournament, fi: int) -> Control:
	var f: Dictionary = t.fixtures[fi]
	var p := PanelContainer.new()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	v.add_child(UITheme.caption("Your next match · Round %d" % f["round"], 17, UITheme.ACCENT))
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 24)
	v.add_child(h)
	for s in 2:
		var tid := str(f["home"] if s == 0 else f["away"])
		var cv := VBoxContainer.new()
		cv.custom_minimum_size = Vector2(280, 0)
		var cr := TeamCrest.make(db.kits.get(tid, {}).get("crest", {}), 110)
		cr.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		cv.add_child(cr)
		var nm := UITheme.display(str(db.team(tid)["name"]).to_upper(), 28, UITheme.ACCENT if tid == t.user_team else UITheme.TEXT, 700)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cv.add_child(nm)
		var rt := UITheme.caption("%s · Rated %d" % ["Home" if s == 0 else "Away", db.team_rating(tid)], 15)
		rt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cv.add_child(rt)
		h.add_child(cv)
		if s == 0:
			var vs := UITheme.display("VS", 56, UITheme.ACCENT, 800)
			vs.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(vs)
	return p


func _round_panel(t: Tournament, rnd: int) -> Control:
	var p := PanelContainer.new()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	p.add_child(v)
	v.add_child(UITheme.caption(("Round %d" % rnd) + (" · results" if rnd < t.current_round() else " · fixtures"), 16, UITheme.ACCENT))
	for f in t.fixtures:
		if int(f["round"]) != rnd:
			continue
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		var hn := UITheme.display(str(db.team(str(f["home"]))["name"]), 22, UITheme.ACCENT if f["home"] == t.user_team else UITheme.TEXT, 600)
		hn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hn.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		h.add_child(hn)
		var sc := UITheme.display(("%d - %d" % [f["hg"], f["ag"]]) if f["played"] else "v", 24, UITheme.TEXT if f["played"] else UITheme.TEXT_DIM, 800)
		sc.custom_minimum_size = Vector2(90, 0)
		sc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		h.add_child(sc)
		var an := UITheme.display(str(db.team(str(f["away"]))["name"]), 22, UITheme.ACCENT if f["away"] == t.user_team else UITheme.TEXT, 600)
		an.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(an)
		var tag := UITheme.caption("SIM" if f["played"] and f["sim"] else ("PLAYED" if f["played"] else ""), 13)
		tag.custom_minimum_size = Vector2(70, 0)
		h.add_child(tag)
		v.add_child(h)
	return p


func _champion_card(t: Tournament) -> Control:
	var champ := t.champion(db)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UITheme.box(Color(UITheme.ACCENT, 0.12), 6, 2, UITheme.ACCENT))
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 8)
	p.add_child(v)
	var cap := UITheme.caption("Champions", 18, UITheme.ACCENT)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(cap)
	var cr := TeamCrest.make(db.kits.get(champ, {}).get("crest", {}), 140)
	cr.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(cr)
	var nm := UITheme.display(str(db.team(champ).get("name", champ)).to_upper(), 48, UITheme.TEXT, 800)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(nm)
	var mine := champ == t.user_team
	var pos := 0
	var rows := t.table(db)
	for i in rows.size():
		if rows[i]["team"] == t.user_team:
			pos = i + 1
	var l := UITheme.label("You won the title!" if mine else "Your team finished %s." % _ordinal(pos), 22, UITheme.ACCENT if mine else UITheme.TEXT_DIM, 700)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	return p


static func _ordinal(n: int) -> String:
	var suf := "th"
	if n % 100 < 11 or n % 100 > 13:
		suf = ["th", "st", "nd", "rd", "th", "th", "th", "th", "th", "th"][n % 10]
	return "%d%s" % [n, suf]


func _simulate(fi: int) -> void:
	var t := _t()
	var f: Dictionary = t.fixtures[fi]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([t.seed_value, fi, "user"])
	var res := Tournament.quick_sim(db, str(f["home"]), str(f["away"]), rng)
	t.record(fi, res[0], res[1], true)
	t.sim_other_fixtures(db, int(f["round"]))
	_save()
	_rebuild()


func _abandon() -> void:
	SceneRouter.tournament = null
	if not bot:
		Tournament.delete_saved()
	_rebuild()
