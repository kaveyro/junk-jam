# All spells and gear. slot 0 = A, 1 = B, 2 = C, 3 = gear that always works. cd = seconds, max = highest level.
enum {FIRE, POOF, LID, SWAP, SKATE, SOCK, HANGER, IRON, DRAIN, SPARK, BALL, PLUNGER, FLASK, SOLES, MITTS, PEA}
const T := [
	{"n": ["Fireball", "Feuerball"], "d": ["More push, reloads faster", "Mehr Wucht, lädt schneller"], "slot": 0, "cost": 3, "cd": 1.25, "col": Color("#ff7a1a")},
	{"n": ["Poof", "Puff"], "d": ["Blink a few steps ahead", "Ein paar Schritte weit teleportieren"], "slot": 1, "cost": 3, "cd": 5.0, "col": Color("#b9a0ff")},
	{"n": ["Pot Lid", "Topfdeckel"], "d": ["Sends spells back for a second", "Wirft eine Sekunde lang Zauber zurück"], "slot": 1, "cost": 4, "cd": 6.0, "col": Color("#c4d3de")},
	{"n": ["Switcheroo", "Platztausch"], "d": ["Swap places with whoever you hit", "Tausche den Platz mit dem, den du triffst"], "slot": 1, "cost": 4, "cd": 6.5, "col": Color("#3fd6ae")},
	{"n": ["Roller Skate", "Rollschuh"], "d": ["Dash and ram people away", "Losrasen und andere wegrammen"], "slot": 1, "cost": 4, "cd": 5.0, "col": Color("#ff5fa2")},
	{"n": ["Homing Sock", "Suchsocke"], "d": ["Smells its way to a victim", "Schnüffelt sich zum nächsten Opfer"], "slot": 2, "cost": 4, "cd": 6.0, "col": Color("#f4ead0")},
	{"n": ["Coat Hanger", "Kleiderbügel"], "d": ["Flies out, comes back, hits twice", "Fliegt hin und zurück, trifft zweimal"], "slot": 2, "cost": 4, "cd": 5.0, "col": Color("#d99a56")},
	{"n": ["Falling Iron", "Bügeleisen"], "d": ["Drops from above, big blast", "Fällt von oben, großer Rums"], "slot": 2, "cost": 5, "cd": 7.0, "col": Color("#6fb0ff")},
	{"n": ["Plughole", "Abfluss"], "d": ["Sucks everyone in for a while", "Saugt eine Weile alle an"], "slot": 2, "cost": 5, "cd": 8.5, "col": Color("#7a5cff")},
	{"n": ["Short Circuit", "Kurzschluss"], "d": ["Lightning jumps from one to the next", "Blitz springt von einem zum nächsten"], "slot": 2, "cost": 5, "cd": 6.0, "col": Color("#ffe94a")},
	{"n": ["Bouncy Ball", "Flummi"], "d": ["Bounces off the rim and off people", "Prallt vom Rand und von Leuten ab"], "slot": 2, "cost": 4, "cd": 5.5, "col": Color("#5fe07a")},
	{"n": ["Plunger", "Pömpel"], "d": ["Sticks and yanks them behind you", "Saugt sich fest und reißt sie zu dir"], "slot": 2, "cost": 4, "cd": 6.0, "col": Color("#ff4a3a")},
	{"n": ["Thermos", "Thermoskanne"], "d": ["+25 health", "+25 Lebenspunkte"], "slot": 3, "cost": 3, "cd": 0.0, "col": Color("#35c8d8")},
	{"n": ["Rubber Soles", "Gummisohlen"], "d": ["You fly less far", "Du fliegst weniger weit"], "slot": 3, "cost": 3, "cd": 0.0, "col": Color("#8a8f98")},
	{"n": ["Oven Mitts", "Topflappen"], "d": ["The hot rings hurt less", "Glühende Ringe tun weniger weh"], "slot": 3, "cost": 3, "cd": 0.0, "col": Color("#ff8a5a")},
	{"n": ["Pea", "Erbse"], "d": ["", ""], "slot": 0, "cost": 0, "cd": 1.8, "col": Color("#7fd04a")}]
const MAX := 3

class Icon extends Control:                    # drawn sign of a spell, 48 x 48
	var k := 0
	func _init(kind: int, s := 48.0) -> void: k = kind; custom_minimum_size = Vector2(s, s); mouse_filter = MOUSE_FILTER_IGNORE
	func li(a: Array, c: Color, w := 4.0) -> void: draw_polyline(PackedVector2Array(a), c, w, true)
	func di(x: float, y: float, r: float, c: Color) -> void: draw_circle(Vector2(x, y), r, c, true, -1, true)
	func po(a: Array, c: Color) -> void: draw_colored_polygon(PackedVector2Array(a), c)
	func _draw() -> void:
		var s := size.x / 48.0; draw_set_transform(Vector2.ZERO, 0, Vector2(s, s)); var c: Color = T[k].col; var d := Color("#2b1d18"); var w := Color("#fff8e8")
		di(24, 24, 24, d); di(24, 24, 21, c.darkened(.45) if c.get_luminance() > .35 else c.darkened(.3))
		match k:
			FIRE: di(24, 28, 10, c); po([Vector2(15, 26), Vector2(20, 14), Vector2(24, 20), Vector2(29, 8), Vector2(33, 26)], c); di(24, 29, 5, Color("#ffe27a"))
			POOF: di(16, 28, 8, w); di(26, 22, 9, w); di(34, 29, 7, w); di(24, 31, 7, w)
			LID: draw_arc(Vector2(24, 30), 14, PI, TAU, 20, w, 5, true); li([Vector2(8, 31), Vector2(40, 31)], w, 5); di(24, 13, 4, w)
			SWAP: li([Vector2(12, 18), Vector2(35, 18)], w); po([Vector2(33, 11), Vector2(41, 18), Vector2(33, 25)], w); li([Vector2(36, 31), Vector2(13, 31)], c); po([Vector2(15, 24), Vector2(7, 31), Vector2(15, 38)], c)
			SKATE: po([Vector2(13, 11), Vector2(23, 11), Vector2(24, 21), Vector2(37, 25), Vector2(37, 31), Vector2(13, 31)], w); di(17, 36, 4, c); di(33, 36, 4, c)
			SOCK: li([Vector2(20, 10), Vector2(20, 28), Vector2(33, 34)], w, 11); li([Vector2(15, 15), Vector2(25, 15)], Color("#ee4b3a"), 4)
			HANGER: li([Vector2(24, 20), Vector2(9, 32), Vector2(39, 32), Vector2(24, 20), Vector2(24, 15)], c); draw_arc(Vector2(24, 12), 4, -PI, PI * .5, 10, c, 3, true)
			IRON: po([Vector2(9, 34), Vector2(39, 34), Vector2(36, 24), Vector2(24, 19), Vector2(14, 25)], c); draw_arc(Vector2(28, 19), 7, PI, TAU, 10, w, 4, true)
			DRAIN: for i in 3: draw_arc(Vector2(24, 24), 6.0 + i * 5, i * 1.3, i * 1.3 + 4.6, 24, c.lightened(.25 + i * .15), 3.5, true)
			SPARK: po([Vector2(28, 7), Vector2(13, 27), Vector2(22, 27), Vector2(19, 41), Vector2(35, 20), Vector2(26, 20)], c)
			BALL: di(30, 17, 8, c); li([Vector2(8, 24), Vector2(16, 38), Vector2(24, 26)], w, 3)
			PLUNGER: li([Vector2(34, 10), Vector2(23, 25)], Color("#d99a56"), 5); po([Vector2(14, 21), Vector2(30, 32), Vector2(22, 40), Vector2(9, 31)], c)
			FLASK: po([Vector2(17, 15), Vector2(31, 15), Vector2(31, 39), Vector2(17, 39)], c); po([Vector2(19, 8), Vector2(29, 8), Vector2(29, 14), Vector2(19, 14)], w); li([Vector2(24, 21), Vector2(24, 33)], w); li([Vector2(19, 27), Vector2(29, 27)], w)
			SOLES: draw_set_transform(Vector2(24, 24) * s, .3, Vector2(.62, 1) * s); di(0, -5, 11, w); di(0, 10, 8, w)
			MITTS: po([Vector2(15, 38), Vector2(15, 17), Vector2(21, 10), Vector2(29, 13), Vector2(30, 24), Vector2(37, 18), Vector2(38, 24), Vector2(30, 34), Vector2(30, 38)], c)
