class_name TeamData
extends Resource
## Squad + identity for a (fictional, original) club.

@export var team_name := "Team"
@export var short_name := "TEM"
@export var primary_color := Color(0.9, 0.1, 0.15)
@export var secondary_color := Color(1, 1, 1)
@export var shorts_color := Color(1, 1, 1)
@export var socks_color := Color(0.9, 0.1, 0.15)
@export var keeper_color := Color(0.1, 0.8, 0.3)
@export var formation_id := "4-3-3"
@export var player_names: PackedStringArray = []
@export var numbers: PackedInt32Array = []
@export var attributes: Array[PlayerAttributes] = []

const _FIRST := ["Arin", "Teo", "Malik", "Joren", "Ravi", "Luca", "Emre", "Kofi", "Niall", "Santi",
	"Idris", "Mateo", "Yuki", "Bram", "Dario", "Ilan", "Kian", "Oskar", "Rafe", "Tomas", "Zeki", "Ade"]
const _LAST_A := ["Vel", "Mor", "Kas", "Bren", "Dal", "Tor", "Fen", "Ash", "Rov", "Sel", "Var", "Quin", "Hal", "Ore"]
const _LAST_B := ["ano", "ström", "ez", "ani", "dell", "ova", "son", "ari", "ito", "ek", "ford", "umi", "ens", "ard"]


## Deterministically generates an original fictional squad.
static func generate(team_name_in: String, short: String, primary: Color, seed_value: int, quality: float) -> TeamData:
	var t := TeamData.new()
	t.team_name = team_name_in
	t.short_name = short
	t.primary_color = primary
	t.socks_color = primary
	t.secondary_color = Color.WHITE
	t.shorts_color = primary.darkened(0.55) if primary.get_luminance() > 0.5 else Color(0.96, 0.96, 0.98)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	t.keeper_color = Color.from_hsv(fposmod(primary.h + 0.33, 1.0), 0.8, 0.85)
	var nums := [1, 3, 4, 5, 2, 6, 8, 10, 11, 9, 7]
	for i in 11:
		var nm: String = "%s %s%s" % [_FIRST[rng.randi() % _FIRST.size()], _LAST_A[rng.randi() % _LAST_A.size()], _LAST_B[rng.randi() % _LAST_B.size()]]
		t.player_names.append(nm)
		t.numbers.append(nums[i])
		if i == 0:
			t.attributes.append(PlayerAttributes.make_keeper(rng, quality))
		else:
			t.attributes.append(PlayerAttributes.make_outfield(rng, quality))
	return t
