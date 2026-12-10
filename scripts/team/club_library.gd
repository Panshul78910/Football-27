class_name ClubLibrary
extends RefCounted
## Original, fictional clubs (names, colours and squads are generated — no real
## clubs, players or kits). [name, short name, kit colour, squad seed, quality,
## secondary colour, home pattern, away colour, away pattern, boots, boot accent]

const CLUBS := [
	["FC Meridian", "MER", Color(0.82, 0.1, 0.16), 27, 78.0, Color(0.98, 0.98, 1.0), 4, Color(0.1, 0.11, 0.16), 0, Color(0.95, 0.95, 0.97), Color(0.82, 0.1, 0.16)],
	["Harbourside Rovers", "HAR", Color(0.12, 0.36, 0.86), 1977, 74.0, Color(0.98, 0.98, 1.0), 2, Color(0.98, 0.85, 0.2), 5, Color(0.05, 0.05, 0.07), Color(0.2, 0.75, 0.95)],
	["Northgate Athletic", "NOR", Color(0.1, 0.55, 0.3), 4410, 72.0, Color(0.05, 0.25, 0.14), 1, Color(0.96, 0.96, 0.96), 6, Color(0.1, 0.1, 0.12), Color(0.95, 0.8, 0.2)],
	["Ironvale United", "IRV", Color(0.95, 0.55, 0.1), 812, 70.0, Color(0.08, 0.08, 0.1), 3, Color(0.15, 0.17, 0.22), 2, Color(0.08, 0.08, 0.1), Color(0.95, 0.55, 0.1)],
	["Port Solenne", "POS", Color(0.48, 0.2, 0.7), 3303, 76.0, Color(0.85, 0.75, 0.35), 5, Color(0.92, 0.92, 0.88), 4, Color(0.92, 0.92, 0.95), Color(0.48, 0.2, 0.7)],
	["Lakemoor City", "LAK", Color(0.45, 0.75, 0.95), 5150, 73.0, Color(0.98, 0.98, 1.0), 6, Color(0.12, 0.13, 0.3), 1, Color(0.97, 0.45, 0.3), Color(0.98, 0.98, 1.0)],
]


static func count() -> int:
	return CLUBS.size()


static func club_name(i: int) -> String:
	return CLUBS[clampi(i, 0, CLUBS.size() - 1)][0]


static func make(i: int) -> TeamData:
	var c: Array = CLUBS[clampi(i, 0, CLUBS.size() - 1)]
	var t := TeamData.generate(c[0], c[1], c[2], c[3], c[4])
	t.secondary_color = c[5]
	t.trim_color = c[5]
	t.pattern = c[6]
	t.away_primary = c[7]
	t.away_secondary = c[2]
	t.away_shorts = c[7]
	t.away_pattern = c[8]
	t.boot_color = c[9]
	t.boot_accent = c[10]
	return t


## Away side switches to a white change kit when the colours would clash.
static func resolve_clash(home: TeamData, away: TeamData) -> void:
	var a := home.primary_color
	var b := away.primary_color
	var diff := Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()
	if diff < 0.45:
		# Switch to the change kit (keeps primary_color for HUD identity checks below).
		away.wear_away = true
		var c := away.away_primary
		if Vector3(a.r - c.r, a.g - c.g, a.b - c.b).length() < 0.45:
			away.away_primary = Color(0.94, 0.94, 0.96)
			away.away_shorts = b.darkened(0.3)
		away.primary_color = away.away_primary
		away.socks_color = away.away_primary
		away.shorts_color = away.away_shorts
	if Vector3(home.keeper_color.r - away.keeper_color.r, home.keeper_color.g - away.keeper_color.g, home.keeper_color.b - away.keeper_color.b).length() < 0.4:
		away.keeper_color = Color.from_hsv(fposmod(home.keeper_color.h + 0.5, 1.0), 0.8, 0.8)
