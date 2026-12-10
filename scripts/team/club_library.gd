class_name ClubLibrary
extends RefCounted
## Original, fictional clubs (names, colours and squads are generated — no real
## clubs, players or kits). [name, short name, kit colour, squad seed, quality]

const CLUBS := [
	["FC Meridian", "MER", Color(0.82, 0.1, 0.16), 27, 78.0],
	["Harbourside Rovers", "HAR", Color(0.12, 0.36, 0.86), 1977, 74.0],
	["Northgate Athletic", "NOR", Color(0.1, 0.55, 0.3), 4410, 72.0],
	["Ironvale United", "IRV", Color(0.95, 0.55, 0.1), 812, 70.0],
	["Port Solenne", "POS", Color(0.48, 0.2, 0.7), 3303, 76.0],
	["Lakemoor City", "LAK", Color(0.45, 0.75, 0.95), 5150, 73.0],
]


static func count() -> int:
	return CLUBS.size()


static func club_name(i: int) -> String:
	return CLUBS[clampi(i, 0, CLUBS.size() - 1)][0]


static func make(i: int) -> TeamData:
	var c: Array = CLUBS[clampi(i, 0, CLUBS.size() - 1)]
	return TeamData.generate(c[0], c[1], c[2], c[3], c[4])


## Away side switches to a white change kit when the colours would clash.
static func resolve_clash(home: TeamData, away: TeamData) -> void:
	var a := home.primary_color
	var b := away.primary_color
	var diff := Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()
	if diff < 0.45:
		away.primary_color = Color(0.94, 0.94, 0.96)
		away.socks_color = Color(0.94, 0.94, 0.96)
		away.shorts_color = b.darkened(0.3)
		away.keeper_color = Color.from_hsv(fposmod(home.keeper_color.h + 0.5, 1.0), 0.8, 0.8)
