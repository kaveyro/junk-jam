extends Shooter
# Counter-Steak: attackers arm an alarm clock at a site, defenders stop them. No second life within a round, marbles buy better things for the next one.
# S.ph: 0 shop, 1 play, 2 end    S.b: [0 carried 1 lies 2 armed, place, seconds left]    S.at: attacking team    S.m: marbles    S.dr: guns on the floor [[key, gun, place], …]
# A kit is a number: main gun (3 bits) | band 8 | flour 16 | flashes 32, 64 | paint 128. So nobody has to send lists around.
const NEED := 4
const HALF := 3                  # after so many rounds the sides change and everybody starts from nothing
const CAP := 50
const MAIN := ["", "corn", "smg", "rifle", "straw"]
const SHOP := [["band", 5], ["corn", 8], ["smg", 9], ["rifle", 17], ["straw", 23], ["vest", 6], ["smoke", 3], ["flash", 2], ["blob", 3], ["pliers", 3]]      # key 1 to 9 and 0
const NAMES := {"vest": ["Bottle cap vest", "Kronkorkenweste"], "pliers": ["Pliers", "Zange"]}
const HINT := {"band": ["strong pistol", "starke Pistole"], "corn": ["for close corners", "für enge Ecken"], "smg": ["quick, on the run", "schnell, im Laufen"], "rifle": ["good at everything", "kann alles"], "straw": ["scope, one shot", "Zielrohr, ein Schuss"],
	"vest": ["takes half of a hit", "hält die Hälfte ab"], "smoke": ["nobody sees through", "da sieht keiner durch"], "flash": ["blinds them", "blendet sie"], "blob": ["goes off with a bang", "platzt mit Wumms"], "pliers": ["unplug twice as fast", "Stecker doppelt so schnell"]}
const WIN := 15
const LOSE := 8
var long := 70.0
var ring := 32.0
var use := {}                    # seat -> seconds of holding E
var until := 0.0
var began := 0.0
var inv := {}                    # seat -> {main, band, smoke, flash, blob, arm, pliers}
var base_ := {}                  # the same before shopping
var cart := {}                   # seat -> {thing: how many}
var purse := {}                  # seat -> marbles before shopping
var had := {}                    # who has pressed something in the shop
var ready_ := {}
var lost := [0, 0]
var run := {}                    # hits in this round
var pts := {}
var _e := {}                     # who held E a step ago
var _key := 0
var _planter := 0
# bots
var plan := 0
var go_at := 0.0
var via := {}
var hold := {}                   # defender -> site, 2 = in between
var heat := [-99.0, -99.0]
var _det := {}

func setup() -> void:
	phased = true; base("circuit", []); again = INF
	if m.w * m.h > 1500: long = 85.0; ring = 35.0
	S.merge({"w": [0, 0], "at": rng.randi() % 2, "watch": true, "u": {}, "b": [0, Vector3.ZERO, 0.0], "ph": 0, "r": 0, "m": {}, "arm": {}, "z": {}, "dr": [], "c": {}, "log": []})
	for i in ids: _poor(i)
	_round()

func kit_at(i: int) -> Dictionary: return kit_of(i)
static var _kits := {}
static func kit_of(c: int) -> Dictionary:
	if not _kits.has(c):
		var g := []; var bag := []
		if c & 7 > 0 and c & 7 < MAIN.size(): g.append(SGuns.no(MAIN[c & 7]))
		g.append(SGuns.no("band" if c & 8 else "cork")); g.append(SGuns.no("pan"))
		if c & 16: bag.append(["smoke", 1])
		if c >> 5 & 3: bag.append(["flash", mini(2, c >> 5 & 3)])
		if c & 128: bag.append(["blob", 1])
		_kits[c] = {"name": ["", ""], "guns": g, "bag": bag, "abcd": .8}
	return _kits[c]

func _poor(i: int) -> void: inv[i] = {"main": 0, "band": 0, "smoke": 0, "flash": 0, "blob": 0, "arm": 0.0, "pliers": 0}; purse[i] = 8
func _wear(i: int) -> void:
	var v: Dictionary = inv[i]; set_kit(i, v.main | v.band << 3 | v.smoke << 4 | v.flash << 5 | v.blob << 7); pl[i].arm = v.arm
	if v.pliers: S.z[i] = 1
	else: S.z.erase(i)

# ================================================================ rounds
func _round() -> void:
	S.r += 1; S.ph = 0; S["stop"] = true; S["mute"] = true; S.sm = []; S.dr = []; balls.clear(); use.clear(); S.u = {}; cart.clear(); had.clear(); ready_.clear(); run.clear(); pts.clear(); S.z = {}; S.c = {}
	if S.r == HALF + 1:
		S.at = 1 - S.at; lost = [0, 0]; fx("say", [["Sides change! Everybody starts from nothing.", "Seitenwechsel! Alle fangen neu an."], UI.GOLD])
		for i in ids: _poor(i); pl[i].on = false
	until = time + (14.0 if S.r in [1, HALF + 1] else 10.0); limit = until
	var n := [0, 0]
	for i in ids:
		n[team[i]] += 1; pl[i].loot = false; var v: Dictionary = inv[i]
		if pl[i].on: v.arm = pl[i].arm; v.smoke = 0; v.flash = 0; v.blob = 0; for b in pl[i].bag: v[b[0]] = maxi(0, b[1])
		else: purse[i] = mini(CAP, purse[i]); var p: int = purse[i]; _poor(i); purse[i] = p
		pl[i].on = false
	for i in ids:
		pl[i]["plus"] = 1.0 + .5 * maxf(0, float(n[1 - team[i]]) / maxf(1, n[team[i]]) - 1); spawn_key[i] = "a" if team[i] == S.at else "b"
		base_[i] = inv[i].duplicate(); cart[i] = {}; S.m[i] = purse[i]; _wear(i); spawn(i, 0.0); pl[i].arm = inv[i].arm
		if Game.is_bot(Game.me.seat(i)): _auto(i)
	S.arm = _arms()
	var a := ids.filter(func(i: int) -> bool: return team[i] == S.at); var c: int = a[rng.randi() % a.size()]
	for i in a: if not Game.is_bot(Game.me.seat(i)) and rng.randf() < .5: c = i
	pl[c].loot = true; S.b = [0, pl[c].p, 0.0]
	_plan()

func rules(dt: float) -> void:
	match S.ph:
		0:
			var men := ids.filter(func(i: int) -> bool: return not Game.is_bot(Game.me.seat(i)))
			if men and men.all(func(i: int) -> bool: return ready_.has(i)): until = minf(until, time + .8); limit = until
			if time >= until:
				for i in men: if not had.has(i): _auto(i)
				S.ph = 1; began = time; S.stop = false; S.mute = false; limit = time + long; go_at = time + rng.randf_range(13, 27) * (1.0 if long > 80 else .6); snd("go")
		1: _play(dt)
		2:
			if time >= until:
				if maxi(S.w[0], S.w[1]) >= NEED or S.r >= NEED * 2 - 1: over = true
				else: _round()
	S.arm = _arms()
func _arms() -> Dictionary:
	var d := {}
	for i in ids: if pl[i].on and pl[i].arm > 0: d[i] = ceilf(pl[i].arm)
	return d

# ================================================================ shop
func wished(id: int, n: int) -> void:          # 1 to 10: a thing, 11: whatever fits, 12: ready, 13: nothing, I save
	if S.ph != 0 or not cart.has(id): return
	had[id] = true
	match n:
		11: cart[id] = {}; _auto(id); fx("shop", [id, 1])
		12: ready_[id] = true
		13: cart[id] = {}; _bill(id); fx("shop", [id, 1])
		_: if n >= 1 and n <= SHOP.size(): fx("shop", [id, int(_put(id, SHOP[n - 1][0]))])

func _cost(id: int) -> int:
	var c := 0
	for x in SHOP: c += x[1] * cart[id].get(x[0], 0)
	return c
func _put(id: int, what: String) -> bool:      # into the cart, or out again
	var c: Dictionary = cart[id]; var o := c.duplicate(); var b: Dictionary = base_[id]
	match what:
		"flash":
			if b.flash >= 2: return false
			c.flash = c.get("flash", 0) + 1; if b.flash + c.flash > 2: c.erase("flash")
		"vest", "band", "smoke", "blob", "pliers":
			if c.has(what): c.erase(what)
			elif what == "vest" and b.arm >= 50 or what != "vest" and b[what] or what == "pliers" and team[id] == S.at: return false
			else: c[what] = 1
		_:
			var on := c.has(what); for g in MAIN: c.erase(g)
			if not on: if MAIN[b.main] == what: return c != o
			if not on: c[what] = 1
	if _cost(id) > purse[id]: cart[id] = o; return false
	_bill(id); return true
func _bill(id: int) -> void:                    # what is in the cart is worn at once
	var c: Dictionary = cart[id]; var v: Dictionary = base_[id].duplicate()
	for k in c:
		if k == "vest": v.arm = 50.0
		elif k == "flash": v.flash += c[k]
		elif k in MAIN: v.main = MAIN.find(k)
		else: v[k] = 1
	inv[id] = v; S.m[id] = purse[id] - _cost(id); S.c[id] = c.duplicate(); _wear(id)
func _auto(id: int) -> void:                    # something sensible for the money
	var o: int = purse[id]; var b: Dictionary = base_[id]; var r := rng.randf(); var mate := Game.is_bot(Game.me.seat(id))
	if b.main == 0 or MAIN[b.main] != "rifle" and MAIN[b.main] != "straw" and o >= 23:
		if o >= 24 and r < .3 and mate: _put(id, "straw")
		elif o >= 17: _put(id, "rifle")
		elif o >= 9: _put(id, "corn" if r < .3 else "smg")
		elif o >= 5 and r < .6 and not b.band: _put(id, "band")
	for w in (["vest", "pliers", "flash", "smoke", "blob", "flash"] if r < .5 else ["vest", "flash", "blob", "smoke", "pliers"]):
		if w == "flash" and b.flash + cart[id].get("flash", 0) >= 2 or w != "flash" and cart[id].has(w) or w == "pliers" and team[id] == S.at: continue
		if w == "flash" and mate and rng.randf() < .5: continue
		_put(id, w)
	_bill(id)

func keys(c: SCtl) -> bool:                     # the shop has the number keys while it is open
	if S.get("ph", 1) != 0: return false
	for i in 9: if _edge(KEY_1 + i): c.ask(i + 1)
	if _edge(KEY_0): c.ask(10)
	if _edge(KEY_Q): c.ask(11)
	if _edge(KEY_SPACE): c.ask(12)
	if _edge(KEY_X): c.ask(13)
	return true

# ================================================================ a round
func _play(dt: float) -> void:
	var b: Array = S.b; S.u = {}
	if b[0] == 0:
		var c := ids.filter(func(i: int) -> bool: return pl[i].loot and pl[i].on)
		if c: b[1] = pl[c[0]].p
		else: b[0] = 1; b[1] = Vector3(b[1].x, m.floor_at(b[1] + Vector3.UP * .1), b[1].z); fx("clk", [0, b[1]])
	elif b[0] == 1:
		for i in alive(S.at): if pl[i].p.distance_to(b[1]) < 1.3: b[0] = 0; pl[i].loot = true; ev(["hl", i, b[1]]); break
	else:
		b[2] -= dt; var f := 1 if b[2] > 12 else 2 if b[2] > 5 else 4
		if int(b[2] * f) != int((b[2] + dt) * f): fx("clk", [1, b[1], 1.0 + (ring - b[2]) * .02])
		if b[2] <= 0: blast(b[1], 8.0, _planter, -1, 160); fx("boom", [b[1] + Vector3.UP, 5.0]); _win(S.at, ["The clock went off!", "Der Wecker hat geklingelt!"]); return
	for i in alive():
		var o: Dictionary = pl[i]; var can := false; var need := 3.0; var e: bool = o.fl & SCtl.USE; var edge: bool = e and not _e.get(i, false); _e[i] = e
		if e and Vector2(o.v.x, o.v.z).length() < 1.2:
			if team[i] == S.at: can = b[0] == 0 and o.loot and at_site(o.p)
			else: can = b[0] == 2 and b[1].distance_to(o.p) < 1.7; need = 2.5 if inv[i].pliers else 5.0
		if can:
			use[i] = use.get(i, 0.0) + dt; S.u[i] = snappedf(use[i] / need, .01)
			if use[i] >= need:
				use.clear()
				if team[i] == S.at:
					_planter = i; o.loot = false; S.b = [2, o.p, ring]; limit = time + ring; fx("say", [["The clock is ticking!", "Der Wecker tickt!"], UI.GOLD]); _earn(i, 3); pts[i] = pts.get(i, 0) + 2
				else: _earn(i, 3); pts[i] = pts.get(i, 0) + 4; _win(team[i], ["Unplugged!", "Stecker gezogen!"])
				return
		else:
			use.erase(i)
			if edge or bots.has(i) and inv[i].main == 0: _grab(i)
	var at := alive(S.at).size(); var de := alive(1 - S.at).size()
	if de == 0: _win(S.at, ["Nobody left to defend", "Keiner mehr da zum Verteidigen"])
	elif at == 0 and b[0] != 2: _win(1 - S.at, ["Attack in pieces", "Angriff zerlegt"])
	elif time >= limit and b[0] != 2: _win(1 - S.at, ["Time is up", "Zeit abgelaufen"])
func at_site(p: Vector3) -> bool: return m.sites.any(func(x: Vector3) -> bool: return x.distance_to(p) < SMap.RING + .3)

func _earn(id: int, n: int) -> void: purse[id] = mini(CAP, S.m[id] + n); S.m[id] = purse[id]
func _now(id: int) -> void:                     # what is left of the things to throw, before the kit changes
	var v: Dictionary = inv[id]; v.smoke = 0; v.flash = 0; v.blob = 0; v.arm = pl[id].arm; for b in pl[id].bag: v[b[0]] = maxi(0, b[1])
func _drop(id: int, at: Vector3) -> void:
	if inv[id].main == 0: return
	_key += 1; S.dr.append([_key, SGuns.no(MAIN[inv[id].main]), Vector3(at.x, m.floor_at(at + Vector3.UP * .1), at.z)]); inv[id].main = 0
	if S.dr.size() > 8: S.dr.pop_front()
func _grab(id: int) -> void:
	for d in S.dr:
		if d[2].distance_to(pl[id].p) < 1.5:
			S.dr.erase(d); _now(id); _drop(id, pl[id].p); inv[id].main = MAIN.find(SGuns.ID[d[1]]); _wear(id); ev(["hl", id, d[2]]); return

func killed(id: int, by: int, _gun: int) -> void:
	_drop(id, pl[id].p); use.erase(id)
	if by != id and team[by] != team[id] and S.ph == 1:
		_earn(by, 2); run[by] = run.get(by, 0) + 1; pts[by] = pts.get(by, 0) + 2; var all := ids.filter(func(i: int) -> bool: return team[i] == team[id]).size(); var nm: String = Game.me.nm(by)
		if run[by] == all and all > 2: fx("say", [["%s cleared them all!" % nm, "%s räumt alle ab!" % nm], UI.GOLD])
		elif run[by] == 3: fx("say", [["Three for %s!" % nm, "Drei für %s!" % nm], UI.GOLD])
	if S.ph != 1: return
	if team[id] != S.at: for k in m.sites.size(): if pl[id].p.distance_to(m.sites[k]) < 14: heat[k] = time
	var l := alive(team[id]).filter(func(i: int) -> bool: return i != id)
	if l.size() == 1 and ids.filter(func(i: int) -> bool: return team[i] == team[id]).size() > 1: fx("last", [l[0]])

func _win(t: int, why: Array) -> void:
	if S.ph == 2: return
	if "rounds" in OS.get_cmdline_user_args(): print("round %s n=%d r=%d %s %s after %.0f s, plan %s, %s" % [m.d.name.replace(" ", "_"), ids.size(), S.r, "ATT" if t == S.at else "DEF", why[0].replace(" ", "_"), time - began, "AB"[plan] + (" ARMED" if S.b[0] == 2 else ""), ids.map(func(i: int) -> String: return MAIN[inv[i].main]).filter(func(x: String) -> bool: return x != "")])
	S.w[t] += 1; S.ph = 2; until = time + 4.6; limit = until; S.mute = true; S["why"] = [t, why]; S.log.append(t); snd("gong"); fx("say", [["Red scores!", "Punkt für Rot!"] if t == 0 else ["Blue scores!", "Punkt für Blau!"], Game.TEAMS[t].lightened(.25)])
	lost[t] = 0; lost[1 - t] += 1
	for i in ids: _earn(i, WIN if team[i] == t else LOSE + 3 * mini(2, lost[1 - t] - 1)); if pl[i].on: _now(i)
	var best := 0; for i in ids: if team[i] == t and pts.get(i, 0) > pts.get(best, 0): best = i
	S["mvp"] = [best, run.get(best, 0)]

func rank() -> Array: return rank_teams(S.w[0], S.w[1])

# ================================================================ words and pictures on the screen
func scores() -> String: return "%d : %d" % S.w if S.has("w") else ""
func _attacks(id: int) -> bool: return team[id] == S.at
func hud_text() -> Array:
	if S.ph == 2:
		var a := [[S.why[1], Game.TEAMS[S.why[0]].lightened(.3)]]
		if S.mvp[0]: var nm: String = Game.me.nm(S.mvp[0]); a.append([["★ %s · hits: %d" % [nm, S.mvp[1]], "★ %s · Treffer: %d" % [nm, S.mvp[1]]], UI.GOLD])
		return a
	var i := pic.who if pic else 0
	if S.ph == 0: return []
	if S.b[0] == 2: return [[["Defend the clock", "Wecker verteidigen"] if _attacks(i) else ["Unplug it: hold E", "Stecker ziehen: E halten"], UI.GOLD]]
	return [[["Attack", "Angriff"] if _attacks(i) else ["Defend", "Verteidigung"], Game.TEAMS[team[i]].lightened(.3)]]
func hud_marks() -> Array:
	var a := []
	for i in m.sites.size(): a.append([m.sites[i], "AB"[i], Color("#ffb52e")])
	if S.b[0] == 2 or S.b[0] == 1 and pic and _attacks(pic.who): a.append([S.b[1], "!", Color("#ff6a4a")])
	return a
func hud_note(id: int) -> Array:
	if S.ph != 1: return []
	if S.u.has(id): return [["Arming…", "Wird scharf …"] if _attacks(id) else ["Unplugging…", "Stecker raus …"], S.u[id]]
	var a := pic.shown(id)
	if a.is_empty() or not a[2] & ON: return []
	if a[2] & LOOT and at_site(a[0]): return [["Hold E to arm the clock", "E halten: Wecker scharf machen"], 0.0]
	for d in S.dr: if d[2].distance_to(a[0]) < 1.5: return [["E: take the %s" % SGuns.g(d[1]).name[0], "E: %s nehmen" % SGuns.g(d[1]).name[1]], 0.0]
	return [["You carry the clock", "Du trägst den Wecker"], 0.0] if a[2] & LOOT else []

var _plus: Array = []            # marbles just earned: [how many, seconds]
var _had := {}
func click_at(c: Vector2, z: Vector2) -> Vector2: return Vector2(c.x, z.y - 170) if S.get("ph", 1) == 0 else c
func hud_draw(h: SHud) -> void:
	lower = 18.0
	var z := h.size; var c := z / 2; var id: int = pic.who
	# who still stands, left red, right blue, and who won which round
	for t in 2:
		var x := c.x + (-1 if t == 0 else 1) * 120.0
		for i in ids:
			if team[i] != t: continue
			var a: Array = pic.shown(i); var on: bool = a and a[2] & ON; var p := Vector2(x, 106)
			h.draw_circle(p, 17, UI.DARK); h.draw_circle(p, 13, Game.TEAMS[t].lightened(.15) if on else Color("#5a4f4a"))
			if not on: for q: Vector2 in [Vector2(1, 1), Vector2(1, -1)]: h.draw_line(p - q * 6, p + q * 6, UI.CREAM, 3)
			elif a[2] & LOOT and _attacks(id): h.draw_circle(p, 6, UI.GOLD)
			x += (-1 if t == 0 else 1) * 40.0
	for k in NEED * 2 - 1: var p := Vector2(c.x + (k - NEED + 1) * 20, 142); h.draw_circle(p, 7, UI.DARK); h.draw_circle(p, 5, Game.TEAMS[S.log[k]].lightened(.15) if k < S.log.size() else Color("#6a5d55"))
	# marbles
	var mo: int = S.m.get(id, 0)
	if _had.has(id) and mo > _had[id] and S.ph > 0: _plus.append([mo - _had[id], 2.2])
	_had = {id: mo}
	var mp := Vector2(392, z.y - 65); marble(h, mp, 15); h.txt(mp + Vector2(24, 12), str(mo), 34, UI.GOLD, 0, 1000)
	for k in _plus.size(): h.txt(mp + Vector2(24, -34 - k * 32 - (2.2 - _plus[k][1]) * 14), "+%d" % _plus[k][0], 28, Color(UI.GOLD, minf(1, _plus[k][1])), 0, 1000)
	if S.z.has(id): h.txt(mp + Vector2(84, 10), L.p(NAMES.pliers), 22, UI.CREAM)
	if S.b[0] == 2 and S.ph == 1: var w := 420.0; h.box(Rect2(c.x - w / 2 - 4, 202, w + 8, 20), UI.DARK, 10); h.box(Rect2(c.x - w / 2, 206, maxf(14, w * clampf(S.b[2] / 35.0, 0, 1)), 12), Color("#ff5a3a") if fmod(time, .5) < .25 or S.b[2] > 10 else UI.GOLD, 6)
	if S.ph == 0: _shop(h, z, c, id)

static func marble(h: SHud, p: Vector2, r: float) -> void: h.draw_circle(p, r + 3, UI.DARK); h.draw_circle(p, r, Color("#35a7b8")); h.draw_arc(p, r * .55, .4, 2.6, 12, Color("#f7c325"), r * .3); h.draw_circle(p + Vector2(-.35, -.4) * r, r * .22, Color(1, 1, 1, .85))

func _shop(h: SHud, z: Vector2, c: Vector2, id: int) -> void:
	var w := 1010.0; var rh := 58.0; var o := Vector2(c.x - w / 2, 226); var mo: int = S.m.get(id, 0); var att := _attacks(id); var me_: Dictionary = S.c.get(id, {}); var kit_: int = pic.shown(id)[5]
	h.box(Rect2(o, Vector2(w, 176 + rh * 5)), Color(UI.DARK, .9), 22)
	h.txt(o + Vector2(30, 52), L.t("You attack: arm the clock at A or B", "Ihr greift an: Wecker bei A oder B scharf machen") if att else L.t("You defend A and B", "Ihr verteidigt A und B"), 33, Game.TEAMS[team[id]].lightened(.3), 0, 1000)
	h.txt(o + Vector2(30, 88), L.t("Round %d. Four rounds win, sides change after three.", "Runde %d. Vier Runden gewinnen, nach drei ist Seitenwechsel.") % S.r, 21, Color(UI.CREAM, .8), 0, 800, 0)
	marble(h, o + Vector2(w - 118, 46), 19); h.txt(o + Vector2(w - 86, 61), str(mo), 44, UI.GOLD, 0, 1000)
	for i in SHOP.size():
		var k: String = SHOP[i][0]; var r := Rect2(o + Vector2(24 + (i % 2 * 0 + i / 5) * (w / 2 - 14), 108 + (i % 5) * rh), Vector2(w / 2 - 34, rh - 8)); var own: bool = me_.has(k)
		var got: bool = k in MAIN and kit_ & 7 == MAIN.find(k) or k == "band" and kit_ & 8 or k == "smoke" and kit_ & 16 or k == "blob" and kit_ & 128 or k == "flash" and (kit_ >> 5 & 3) == 2 or k == "vest" and S.arm.get(id, 0) >= 50 or k == "pliers" and S.z.has(id)
		var no: bool = k == "pliers" and att; var can: bool = own or got or mo >= SHOP[i][1] and not no
		h.box(r, UI.TEAL if own else Color("#4d6b4a") if got else Color("#5b4a40") if can else Color("#3c332f"), 12)
		var f := 1.0 if can else .4; h.box(Rect2(r.position + Vector2(8, 8), Vector2(34, 34)), Color(UI.CREAM, f), 8); h.txt(r.position + Vector2(25, 34), str((i + 1) % 10), 25, UI.DARK, 1, 1000, 0)
		var nm: String = L.p(NAMES[k] if NAMES.has(k) else SGuns.AB[k] if SGuns.AB.has(k) else SGuns.g(SGuns.no(k)).name); if k == "flash" and (kit_ >> 5 & 3): nm += "  ×%d" % (kit_ >> 5 & 3)
		h.txt(r.position + Vector2(54, 24), nm, 23, Color(UI.CREAM, f), 0, 1000, 0); h.txt(r.position + Vector2(54, 44), L.p(HINT[k]), 16, Color(UI.CREAM, f * .7), 0, 700, 0)
		if got and not own: h.txt(r.position + Vector2(r.size.x - 16, 33), L.t("yours", "hast du"), 20, Color(UI.CREAM, .85), 2, 900, 0)
		else: marble(h, r.position + Vector2(r.size.x - 58, 25), 10); h.txt(r.position + Vector2(r.size.x - 40, 34), str(SHOP[i][1]), 26, Color(UI.GOLD, f), 0, 1000, 0)
	h.txt(Vector2(c.x, o.y + 146 + rh * 5), L.t("Q: choose for me     X: put everything back     Space: ready", "Q: such du aus     X: alles zurück     Leertaste: fertig"), 23, UI.CREAM, 1, 900, 0)

func on_fx(n: String, a: Array) -> void:
	super(n, a)
	if not pic: return
	match n:
		"shop": if a[0] == me(): Sfx.play("coin" if a[1] else "empty", 1.3 if a[1] else .8, -6)
		"last": if a[0] == me(): hud_say(["You are the last one!", "Du bist der Letzte!"])
		"clk":
			if a[0]: pic.ear("beep", a[2], a[1], 5); Sfx.play("beep", a[2], -16)
			else: pic.ear("ding", .5, a[1], 2)
func hud_say(t: Array) -> void: pic.hud.big = [L.p(t), 2.2]

# ================================================================ bots
func _plan() -> void:                           # who goes where in this round
	plan = rng.randi() % maxi(1, m.sites.size()); via.clear(); hold.clear(); heat = [-99.0, -99.0]; var rush := rng.randf() < .2; var spots := _spots(plan)
	for i in ids:
		if team[i] == S.at: if not rush and spots: via[i] = spots[rng.randi() % spots.size()]
	var d := ids.filter(func(i: int) -> bool: return team[i] != S.at); d.shuffle(); var k := rng.randi()
	for j in d.size(): hold[d[j]] = 2 if j == 3 and m.sites.size() == 2 and rng.randf() < .5 else (k + j) % maxi(1, m.sites.size())
func _spots(site: int) -> Array:               # places on the way there that are not much longer than the shortest way
	var key := site * 2
	if _det.has(key) or m.sites.is_empty(): return _det.get(key, [])
	var a: Vector3 = m.spawns.a[0][0]; var z: Vector3 = m.sites[site]; var all := []; var direct := m.way(a, z).size()
	if m.zones: for q in m.zones: var r: Rect2i = q[2]; var c := r.get_center(); all.append(m.mid(c.y * m.w + c.x))
	else: for i in 26: all.append(m.mid(rng.randi() % (m.w * m.h)))
	var out := []
	for p: Vector3 in all:
		var i := m.cell(p); if not m.nav.has_point(i): i = m.nav.get_closest_point(Vector2(i % m.w, i / m.w)); p = m.mid(i)
		if p.distance_to(z) < 9 or p.distance_to(a) < 9 or p.distance_to(m.spawns.b[0][0]) < 14 or m.height(i) > .6: continue
		var w1 := m.way(a, p).size(); var w2 := m.way(p, z).size()
		if w1 > 1 and w2 > 1 and w1 + w2 < direct * 1.6: out.append(p)
	_det[key] = out; return out
func _between() -> Vector3: var w := m.way(m.sites[0], m.sites[1]); return m.mid(w[w.size() / 2]) if w else m.sites[0]

func goal(id: int, b: SBot) -> Dictionary:
	var g := _want(id, b)
	if g.get("stay", false) and S.ph == 1 and not b.foe:           # who stands still hears steps and turns to them
		var bd := 15.0
		for i in alive(1 - team[id]): var d: float = pl[i].p.distance_to(pl[id].p); if d < bd and Vector2(pl[i].v.x, pl[i].v.z).length() > 3.4: bd = d; g["look"] = pl[i].p + Vector3.UP * 1.2
	return g
func _want(id: int, b: SBot) -> Dictionary:
	var o: Dictionary = pl[id]; var st: Array = S.b
	if S.ph != 1 or m.sites.is_empty(): return {"p": o.p, "stay": true}
	if inv[id].main == 0 and not b.foe and not o.loot: for d in S.dr: if d[2].distance_to(o.p) < 7: return {"p": d[2]}
	if team[id] == S.at:
		if st[0] == 2: return {"p": _near(st[1], id, 5.0), "stay": true, "look": _watch(st[1], id, "b")}
		if st[0] == 1:
			var l := alive(S.at).filter(func(i: int) -> bool: return bots.has(i)); l.sort_custom(func(x: int, y: int) -> bool: return pl[x].p.distance_to(st[1]) < pl[y].p.distance_to(st[1]))
			if l and l[0] == id: return {"p": st[1], "run": true}
		var left_ := limit - time; var to := plan
		for i in alive(S.at):                # a person with the clock decides where it goes
			if pl[i].loot and not bots.has(i): for k in m.sites.size(): if pl[i].p.distance_to(m.sites[k]) < 15: to = k
		if to != plan: plan = to; via.clear()
		if left_ > long - .4 - (id % 4) * .6: return {"p": o.p, "stay": true}
		if via.has(id):
			var w: Vector3 = via[id]; var rest := via.keys().filter(func(i: int) -> bool: return bots.has(i) and pl[i].on)
			if time > go_at or rest.all(func(i: int) -> bool: return pl[i].p.distance_to(via[i]) < 3.5):
				via.clear()
				for i in hold: if bots.has(i) and hold[i] != plan and rng.randf() < .55: hold[i] = plan      # some of the others smell it
			else: return {"p": w, "calm": true, "stay": o.p.distance_to(w) < 2.5, "look": _watch(w, id, "b")}
		var z: Vector3 = m.sites[plan]
		if o.loot: return {"p": z, "stay": true, "use": not b._vis or left_ < 12, "run": left_ < 22 or o.p.distance_to(z) < 2}
		return {"p": _near(z, id, 4.5), "calm": true, "stay": o.p.distance_to(z) < 7, "look": _watch(z, id, "b")}
	if st[0] == 2:
		var near := alive(1 - S.at).filter(func(i: int) -> bool: return bots.has(i)); near.sort_custom(func(x: int, y: int) -> bool: return pl[x].p.distance_to(st[1]) - inv[x].pliers * 5 < pl[y].p.distance_to(st[1]) - inv[y].pliers * 5)
		var need := 3.5 if inv[id].pliers else 6.0
		if near and near[0] == id: return {"p": st[1], "stay": true, "use": not b._vis or st[2] < need + 1, "run": st[2] < need + 9}
		return {"p": _near(st[1], id, 3.5), "stay": true}
	var hs: int = hold.get(id, 0)
	for k in m.sites.size(): if hs != k and time - heat[k] < 7 and rng.randf() < .16: hold[id] = k      # help where it burns
	if limit - time < long - 16 and b._alarm != Vector3.INF and rng.randf() < .006: hold[id] = rng.randi() % m.sites.size()
	if b.foe and b._vis:                     # he tells the others where they come
		var q: Vector3 = pl[b.foe].p
		for k in m.sites.size(): if q.distance_to(m.sites[k]) < 24 and m.sites.all(func(x: Vector3) -> bool: return q.distance_to(m.sites[k]) <= q.distance_to(x)): heat[k] = time
	var at: Vector3 = _between() if hs == 2 else m.sites[hs]
	return {"p": _near(at, id + S.r * 3, 5.5), "stay": true, "look": _watch(at, id, "a")}

func _near(c: Vector3, id: int, r: float) -> Vector3:          # a place around something, everybody another one
	for k in 8: var a := id * 2.4 + k * .8; var p := c + Vector3(cos(a), 0, sin(a)) * r; var i := m.cell(p); if i >= 0 and m.open(i) and not m.cyi[i] and absf(m.top[i] - c.y) < 1.1 and m.nav.has_point(i) and m.sees(m.mid(i) + Vector3.UP * 1.3, c + Vector3.UP * 1.3): return m.mid(i)
	return c
var _seen_way := {}
func _watch(c: Vector3, id: int, from: String) -> Vector3:      # look down the way the others will come
	var key := "%s%d%d" % [from, m.cell(c), id % 4]
	if not _seen_way.has(key): var l: Array = _spots(plan) if from == "a" else []; var s: Vector3 = l[id % l.size()] if l else m.spawns[from][id % m.spawns[from].size()][0]; _seen_way[key] = m.way(c, s)
	var w: PackedInt64Array = _seen_way[key]; return m.mid(w[mini(w.size() - 1, 6 + (id + int(time / 4)) % 4)]) + Vector3.UP * 1.3 if w else c

# ================================================================ things to look at
var _clock_n: Node3D
var _lie := {}
var _tick := 0.0
func view(dt: float) -> void:
	super(dt)
	if not pic: return
	Sfx.duck(-9.0 if S.ph == 1 else 0.0, dt)                    # steps are worth more than a tune
	for p in _plus.duplicate(): p[1] -= dt; if p[1] <= 0: _plus.erase(p)
	if not _clock_n:
		var b := SBake.new(); var sd := Basis(Vector3.RIGHT, PI / 2); b.cyl(.34, .34, .22, Vector3(0, .42, 0), Color("#ee4b3a"), 0, 22, sd); b.cyl(.29, .29, .24, Vector3(0, .42, 0), Color("#fff4dc"), 0, 22, sd); b.box(Vector3(.04, .2, .26), Vector3(0, .5, 0), Color("#2b1d18")); b.box(Vector3(.14, .04, .26), Vector3(.06, .42, 0), Color("#2b1d18"))
		for x: float in [-.2, .2]: b.ball(.13, Vector3(x, .78, 0), Color("#f2b134"), 7); b.cyl(.03, .05, .2, Vector3(x, .1, 0), Color("#2b1d18"), 0, 8)
		_clock_n = Make.add(self, b.done(), SBake.shader_mat())
	_clock_n.visible = S.b[0] > 0; _clock_n.position = S.b[1]; _clock_n.rotation = Vector3.ZERO
	if S.b[0] == 2: _clock_n.rotation.z = sin(time * 50) * .12 * (1 if fmod(time, .5) < .2 else 0)
	elif S.b[0] == 0:                                           # on the back of the one who carries it
		for i in ids: var a := pic.shown(i); if a and a[2] & LOOT and a[2] & ON and figs[i].visible: _clock_n.visible = true; _clock_n.position = a[0] + Vector3(-sin(a[1].x) * .42, .55, -cos(a[1].x) * .42); _clock_n.rotation.y = a[1].x
	_tick -= dt
	if _tick <= 0 and S.u: _tick = .28; for i in S.u: var a := pic.shown(i); if a: pic.ear("tick", 1.0 + S.u[i], a[0], 2)
	sync(_lie, S.dr, func(d: Array) -> Node3D: var n := Make.add(self, SGuns.model(d[1]), SBake.shader_mat(), d[2] + Vector3.UP * .14); n.rotation = Vector3(0, d[0] * 2.1, PI / 2); n.scale = Vector3.ONE * 1.25; return n)
