class_name Tournament
extends RefCounted
## Round-robin tournament on a database competition: fixtures (circle
## method), league table, the user's matches are played in the match engine,
## every other fixture is decided by `quick_sim` (documented below).
## Saved to user://tournament.json. Knock-out formats are not implemented
## (they need penalty shoot-outs), so every competition is played as a league.

const PATH := "user://tournament.json"
const POINTS_WIN := 3
const POINTS_DRAW := 1

var comp_id := ""
var name := ""
var season := ""
var teams: Array = []          # team ids
var user_team := ""
var double_round := false
var seed_value := 0
## {round, home, away, hg, ag, played, user, sim}
var fixtures: Array = []


static func create(db: FootballDB, competition: String, user: String, double := false, seed := 27) -> Tournament:
	var t := Tournament.new()
	var c: Dictionary = db.competitions.get(competition, {})
	t.comp_id = competition
	t.name = str(c.get("name", competition))
	t.season = str(c.get("season", ""))
	for id in c.get("teams", []):
		if db.teams.has(str(id)):
			t.teams.append(str(id))
	t.user_team = user if user in t.teams else (t.teams[0] if not t.teams.is_empty() else "")
	t.double_round = double
	t.seed_value = seed
	t._build_fixtures()
	return t


## Circle method: every team plays every other once per cycle, one match per round.
func _build_fixtures() -> void:
	fixtures.clear()
	var ids := teams.duplicate()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for i in range(ids.size() - 1, 0, -1):   # seeded shuffle for the draw
		var j := rng.randi_range(0, i)
		var tmp: Variant = ids[i]
		ids[i] = ids[j]
		ids[j] = tmp
	if ids.size() % 2 == 1:
		ids.append("")   # bye
	var n := ids.size()
	var rounds := n - 1
	var arr := ids.duplicate()
	for r in rounds:
		for k in n / 2:
			var a: String = arr[k]
			var b: String = arr[n - 1 - k]
			if a == "" or b == "":
				continue
			var home_first := (r + k) % 2 == 0
			_add(r + 1, a if home_first else b, b if home_first else a)
		arr.insert(1, arr.pop_back())   # rotate all but the first
	if double_round:
		var first := fixtures.duplicate(true)
		for f in first:
			_add(int(f["round"]) + rounds, str(f["away"]), str(f["home"]))


func _add(rnd: int, h: String, a: String) -> void:
	fixtures.append({"round": rnd, "home": h, "away": a, "hg": 0, "ag": 0, "played": false,
		"user": h == user_team or a == user_team, "sim": false})


func rounds() -> int:
	var m := 0
	for f in fixtures:
		m = maxi(m, int(f["round"]))
	return m


func current_round() -> int:
	for f in fixtures:
		if not f["played"]:
			return int(f["round"])
	return rounds() + 1


func is_finished() -> bool:
	return current_round() > rounds()


## Index of the user's next unplayed fixture, or -1.
func next_user_fixture() -> int:
	for i in fixtures.size():
		var f: Dictionary = fixtures[i]
		if f["user"] and not f["played"]:
			return i
	return -1


func record(index: int, hg: int, ag: int, simulated := false) -> void:
	var f: Dictionary = fixtures[index]
	f["hg"] = hg
	f["ag"] = ag
	f["played"] = true
	f["sim"] = simulated


## Plays every unplayed non-user fixture up to and including `up_to_round`.
func sim_other_fixtures(db: FootballDB, up_to_round: int) -> void:
	for i in fixtures.size():
		var f: Dictionary = fixtures[i]
		if f["played"] or f["user"] or int(f["round"]) > up_to_round:
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([seed_value, i, f["home"], f["away"]])
		var res := quick_sim(db, str(f["home"]), str(f["away"]), rng)
		record(i, res[0], res[1], true)


## Quick result model for computer fixtures (documented in DEVELOPMENT_PROGRESS /
## TECHNICAL_ARCHITECTURE): each side's expected goals
##   λ = 1.3 × exp((R_self − R_other) / 14) × (1.1 home | 0.9 away)
## with R = starting-XI average overall; goals ~ Poisson(λ), capped at 7.
static func quick_sim(db: FootballDB, home: String, away: String, rng: RandomNumberGenerator) -> Array:
	var rh := float(db.team_rating(home))
	var ra := float(db.team_rating(away))
	var lh := 1.3 * exp((rh - ra) / 14.0) * 1.1
	var la := 1.3 * exp((ra - rh) / 14.0) * 0.9
	return [mini(_poisson(lh, rng), 7), mini(_poisson(la, rng), 7)]


static func _poisson(lam: float, rng: RandomNumberGenerator) -> int:
	var l := exp(-lam)
	var k := 0
	var p := 1.0
	while true:
		p *= rng.randf()
		if p <= l:
			return k
		k += 1
	return k


## Sorted table rows: {team, p, w, d, l, gf, ga, gd, pts}. Ties: points,
## goal difference, goals scored, then name.
func table(db: FootballDB) -> Array:
	var rows := {}
	for id in teams:
		rows[id] = {"team": id, "p": 0, "w": 0, "d": 0, "l": 0, "gf": 0, "ga": 0, "gd": 0, "pts": 0}
	for f in fixtures:
		if not f["played"]:
			continue
		var h: Dictionary = rows[f["home"]]
		var a: Dictionary = rows[f["away"]]
		var hg: int = f["hg"]
		var ag: int = f["ag"]
		for pair in [[h, hg, ag], [a, ag, hg]]:
			var r: Dictionary = pair[0]
			r["p"] += 1
			r["gf"] += pair[1]
			r["ga"] += pair[2]
			r["gd"] = r["gf"] - r["ga"]
			if pair[1] > pair[2]:
				r["w"] += 1
				r["pts"] += POINTS_WIN
			elif pair[1] == pair[2]:
				r["d"] += 1
				r["pts"] += POINTS_DRAW
			else:
				r["l"] += 1
	var out := rows.values()
	out.sort_custom(func(x: Dictionary, y: Dictionary) -> bool:
		if x["pts"] != y["pts"]:
			return x["pts"] > y["pts"]
		if x["gd"] != y["gd"]:
			return x["gd"] > y["gd"]
		if x["gf"] != y["gf"]:
			return x["gf"] > y["gf"]
		return str(db.team(str(x["team"])).get("name", "")) < str(db.team(str(y["team"])).get("name", "")))
	return out


func champion(db: FootballDB) -> String:
	if not is_finished():
		return ""
	var t := table(db)
	return str(t[0]["team"]) if not t.is_empty() else ""


func to_dict() -> Dictionary:
	return {"comp_id": comp_id, "name": name, "season": season, "teams": teams, "user_team": user_team,
		"double_round": double_round, "seed": seed_value, "fixtures": fixtures, "version": 1}


static func from_dict(d: Dictionary) -> Tournament:
	var t := Tournament.new()
	t.comp_id = str(d.get("comp_id", ""))
	t.name = str(d.get("name", ""))
	t.season = str(d.get("season", ""))
	t.teams = (d.get("teams", []) as Array).map(func(x: Variant) -> String: return str(x))
	t.user_team = str(d.get("user_team", ""))
	t.double_round = bool(d.get("double_round", false))
	t.seed_value = int(d.get("seed", 0))
	for f in d.get("fixtures", []):
		var fx: Dictionary = f
		t.fixtures.append({"round": int(fx["round"]), "home": str(fx["home"]), "away": str(fx["away"]),
			"hg": int(fx["hg"]), "ag": int(fx["ag"]), "played": bool(fx["played"]), "user": bool(fx["user"]), "sim": bool(fx.get("sim", false))})
	return t


func save(path := PATH) -> Error:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(to_dict(), "\t"))
	f.close()
	return OK


static func load_saved(path := PATH) -> Tournament:
	if not FileAccess.file_exists(path):
		return null
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not d is Dictionary:
		return null
	var t := from_dict(d)
	return t if not t.teams.is_empty() else null


static func delete_saved(path := PATH) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
