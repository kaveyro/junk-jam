class_name Filter
# Decides which cartridges fit the people in the lobby, and says why one does not.
static var cat := {}             # id -> module.json; "off": true hides a game without deleting it

static func load_all() -> void:
	cat.clear()
	for n in DirAccess.get_directories_at("res://modules"):
		if not FileAccess.file_exists("res://modules/%s/module.json" % n): continue
		var x: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://modules/%s/module.json" % n))
		if x is Dictionary and not x.get("off", false): x["id"] = n; cat[n] = x

static func check(m: Dictionary, seats: Array) -> Array:      # [] = fits, otherwise the reason in both languages
	var n := seats.size()
	if n < m.seats[0]: return ["needs at least %d players" % m.seats[0], "braucht mindestens %d Spieler" % m.seats[0]]
	if n > m.seats[1]: return ["for up to %d players" % m.seats[1], "für höchstens %d Spieler" % m.seats[1]]
	var per := {}
	for s in seats: if not Game.is_bot(s): per[s.peer] = per.get(s.peer, 0) + 1
	for s in seats:
		if Game.is_bot(s): continue
		if m.need == "mouse":
			if per[s.peer] > 1: return ["everyone needs their own screen", "jeder braucht einen eigenen Bildschirm"]
			if s.kind != "kbm": return ["%s has no mouse and keyboard" % s.name, "%s hat keine Maus mit Tastatur" % s.name]
		elif m.need == "secret" and s.kind != "phone":       # typing or drawing where nobody else can see it
			if per[s.peer] > 1: return ["%s needs a phone or an own screen" % s.name, "%s braucht ein Handy oder einen eigenen Bildschirm" % s.name]
			if s.kind == "pad": return ["%s cannot type on a gamepad" % s.name, "%s kann mit dem Controller nicht schreiben" % s.name]
	return []

static func fits(seats: Array, f := {}) -> Array:
	var a := []
	for id in cat:
		var m: Dictionary = cat[id]
		if f.get("off", []).has(id) or f.get("noone", []).has(m.genre): continue
		if check(m, seats).is_empty(): a.append(id)
	return a
