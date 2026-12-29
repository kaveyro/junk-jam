extends Shooter
# Short Circuit: attackers arm an alarm clock at a site, defenders stop them. No second life within a round.
# S.ph: 0 choose, 1 play, 2 end    S.b: [0 carried 1 lies 2 armed, place, seconds left]    S.at: attacking team
const LONG := 70.0
const RING := 32.0
const NEED := 3
var picks := {}
var use := {}                    # seat -> seconds of holding E
var last_kit := {}
var until := 0.0
var plan := 0
var hold := {}                   # defender -> site

func setup() -> void:
	phased = true
	base("circuit", [{"name": ["Rifle + flour", "Gewehr + Mehl"], "guns": [SGuns.no("rifle"), SGuns.no("cork")], "ab": "smoke", "abn": 1}, {"name": ["Pea Zip + flash", "Flitzer + Blitz"], "guns": [SGuns.no("smg"), SGuns.no("cork")], "ab": "flash", "abn": 2, "abcd": 1.0}, {"name": ["Long straw + dash", "Strohhalm + Sprint"], "guns": [SGuns.no("straw"), SGuns.no("cork")], "ab": "dash", "abn": 2, "abcd": 1.5}])
	again = INF; S.merge({"w": [0, 0], "at": rng.randi() % 2, "watch": true, "u": {}, "b": [0, Vector3.ZERO, 0.0], "ph": 0, "r": 0}); _round()

func _round() -> void:
	S.r += 1; S.ph = 0; S["stop"] = true; S["mute"] = true; S.sm = []; balls.clear(); use.clear(); S.u = {}; until = time + 6.0; limit = until; plan = rng.randi() % maxi(1, m.sites.size())
	var n := [0, 0]; for i in ids: n[team[i]] += 1; pl[i].on = false; pl[i].loot = false
	for i in ids:
		pl[i]["plus"] = 1.0 + .5 * maxf(0, float(n[1 - team[i]]) / maxf(1, n[team[i]]) - 1); spawn_key[i] = "a" if team[i] == S.at else "b"; set_kit(i, last_kit.get(i, 0)); spawn(i, 0.0)
		ask(i, {"t": "choice", "q": ["You attack: arm the clock at a ring", "Ihr greift an: Wecker an einem Ring scharf machen"] if team[i] == S.at else ["You defend: guard the rings", "Ihr verteidigt: Ringe bewachen"], "o": K.kits.map(func(k: Dictionary) -> Array: return k.name), "botspeed": .5})
	var a := ids.filter(func(i: int) -> bool: return team[i] == S.at); var c: int = a[rng.randi() % a.size()]
	for i in a: if not Game.is_bot(Game.me.seat(i)) and rng.randf() < .5: c = i
	pl[c].loot = true; S.b = [0, pl[c].p, 0.0]; var k := rng.randi()
	hold.clear(); for i in alive(1 - S.at): hold[i] = k % maxi(1, m.sites.size()); k += 1

func on_answer(id: int, v: Variant) -> void:
	if S.ph == 0: last_kit[id] = int(v); set_kit(id, int(v)); pl[id].slot = 0
func bot_answer(_id: int, _f: Dictionary) -> Variant: return [0, 0, 0, 1, 1, 1, 2][rng.randi() % 5]

func rules(dt: float) -> void:
	match S.ph:
		0: if time >= until: S.ph = 1; S.stop = false; S.mute = false; Game.me.unask(); limit = time + LONG; snd("go"); 
		1: _play(dt)
		2:
			if time >= until:
				if maxi(S.w[0], S.w[1]) >= NEED or S.r >= NEED * 2 - 1: over = true
				else: _round()

func _play(dt: float) -> void:
	var b: Array = S.b; S.u = {}
	if b[0] == 0:
		var c := ids.filter(func(i: int) -> bool: return pl[i].loot and pl[i].on)
		if c: b[1] = pl[c[0]].p
		else: b[0] = 1; b[1] = Vector3(b[1].x, m.floor_at(b[1] + Vector3.UP * .1), b[1].z)
	elif b[0] == 1:
		for i in alive(S.at): if pl[i].p.distance_to(b[1]) < 1.3: b[0] = 0; pl[i].loot = true; ev(["hl", i, b[1]]); break
	else:
		b[2] -= dt
		if int(b[2] * (1 if b[2] > 12 else 2 if b[2] > 5 else 4)) != int((b[2] + dt) * (1 if b[2] > 12 else 2 if b[2] > 5 else 4)): snd("beep", 1.0 + (RING - b[2]) * .02)
		if b[2] <= 0: blast(b[1], 7.0, _planter, -1, 140); _win(S.at, ["The clock went off!", "Der Wecker hat geklingelt!"]); return
	for i in alive():
		var o: Dictionary = pl[i]; var can := false; var need := 3.0
		if o.fl & SCtl.USE and Vector2(o.v.x, o.v.z).length() < 1.2:
			if team[i] == S.at: can = b[0] == 0 and o.loot and m.sites.any(func(x: Vector3) -> bool: return x.distance_to(o.p) < 2.3)
			else: can = b[0] == 2 and b[1].distance_to(o.p) < 1.7; need = 5.0
		if can:
			use[i] = use.get(i, 0.0) + dt; S.u[i] = snappedf(use[i] / need, .01)
			if use[i] >= need:
				use.clear()
				if team[i] == S.at: _planter = i; o.loot = false; S.b = [2, o.p, RING]; limit = time + RING; fx("say", [["The clock is ticking!", "Der Wecker tickt!"], UI.GOLD]); pl[i].k += 1
				else: pl[i].k += 1; _win(team[i], ["Unplugged!", "Stecker gezogen!"])
				return
		else: use.erase(i)
	var at := alive(S.at).size(); var de := alive(1 - S.at).size()
	if de == 0: _win(S.at, ["Nobody left to defend", "Keiner mehr da zum Verteidigen"])
	elif at == 0 and b[0] != 2: _win(1 - S.at, ["Attack in pieces", "Angriff zerlegt"])
	elif time >= limit and b[0] != 2: _win(1 - S.at, ["Time is up", "Zeit abgelaufen"])
var _planter := 0

func _win(t: int, why: Array) -> void:
	if S.ph == 2: return
	S.w[t] += 1; S.ph = 2; until = time + 4.2; S.mute = true; S["why"] = [t, why]; S.at = 1 - S.at; S["swap"] = true; snd("gong"); fx("say", [["Red scores!", "Punkt für Rot!"] if t == 0 else ["Blue scores!", "Punkt für Blau!"], Game.TEAMS[t].lightened(.25)])

func rank() -> Array: return rank_teams(S.w[0], S.w[1])
func scores() -> String: return "%d : %d" % S.w if S.has("w") else ""
func _attacks(id: int) -> bool: return team[id] == (S.at if S.ph != 2 else 1 - S.at)
func hud_text() -> Array:
	if S.ph == 2: return [[S.why[1], Game.TEAMS[S.why[0]].lightened(.3)]]
	var i := pic.who if pic else 0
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
	if a and a[2] & LOOT: return [["Hold E to arm the clock", "E halten: Wecker scharf machen"], 0.0] if m.sites.any(func(x: Vector3) -> bool: return x.distance_to(a[0]) < 2.3) else [["You carry the clock", "Du trägst den Wecker"], 0.0]
	return []

func goal(id: int, b: SBot) -> Dictionary:
	var o: Dictionary = pl[id]; var st: Array = S.b
	if S.ph != 1 or m.sites.is_empty(): return {"p": o.p, "stay": true}
	if team[id] == S.at:
		if st[0] == 2: return {"p": _near(st[1], id, 3.5), "stay": true, "look": st[1] + Vector3.UP}
		if st[0] == 1 and alive(S.at)[0] == id: return {"p": st[1], "run": true}
		var left_ := limit - time
		if left_ > LONG - 4.0 - id % 3: return {"p": o.p, "stay": true} if left_ > LONG - 1.0 - (id % 3) * .7 else {"p": m.sites[plan]}
		if o.loot: return {"p": m.sites[plan], "stay": true, "use": not b._vis or left_ < 12, "run": left_ < 20 or o.p.distance_to(m.sites[plan]) < 2}
		return {"p": _near(m.sites[plan], id, 4.0), "stay": o.p.distance_to(m.sites[plan]) < 6}
	if st[0] == 2:
		var near := alive(1 - S.at); near.sort_custom(func(x: int, y: int) -> bool: return pl[x].p.distance_to(st[1]) < pl[y].p.distance_to(st[1]))
		if near and near[0] == id: return {"p": st[1], "stay": true, "use": not b._vis or st[2] < 7, "run": st[2] < 14}
		return {"p": _near(st[1], id, 3.0), "stay": true}
	var hs: int = hold.get(id, 0)
	if limit - time < LONG - 14 and b._alarm != Vector3.INF and rng.randf() < .01: hold[id] = rng.randi() % m.sites.size()
	return {"p": _near(m.sites[hs], id, 4.5), "stay": true, "look": _watch(m.sites[hs], id)}

func _near(c: Vector3, id: int, r: float) -> Vector3:          # a place around something, everybody another one
	for k in 8: var a := id * 2.4 + k * .8; var p := c + Vector3(cos(a), 0, sin(a)) * r; var i := m.cell(p); if i >= 0 and m.open(i) and not m.cyi[i] and absf(m.top[i] - c.y) < 1.1 and m.sees(m.mid(i) + Vector3.UP * 1.3, c + Vector3.UP * 1.3): return m.mid(i)
	return c
func _watch(c: Vector3, id: int) -> Vector3:                    # look down the way the others will come
	var w := m.way(c, m.spawns.a[id % m.spawns.a.size()][0]); return m.mid(w[mini(w.size() - 1, 6 + (id + int(time / 4)) % 4)]) + Vector3.UP * 1.3 if w else c

var _clock_n: Node3D
func view(dt: float) -> void:
	super(dt)
	if not pic: return
	if not _clock_n:
		var b := SBake.new(); var sd := Basis(Vector3.RIGHT, PI / 2); b.cyl(.34, .34, .22, Vector3(0, .42, 0), Color("#ee4b3a"), 0, 22, sd); b.cyl(.29, .29, .24, Vector3(0, .42, 0), Color("#fff4dc"), 0, 22, sd); b.box(Vector3(.04, .2, .26), Vector3(0, .5, 0), Color("#2b1d18")); b.box(Vector3(.14, .04, .26), Vector3(.06, .42, 0), Color("#2b1d18"))
		for x: float in [-.2, .2]: b.ball(.13, Vector3(x, .78, 0), Color("#f2b134"), 7); b.cyl(.03, .05, .2, Vector3(x, .1, 0), Color("#2b1d18"), 0, 8)
		_clock_n = Make.add(self, b.done(), SBake.shader_mat())
	_clock_n.visible = S.b[0] > 0; _clock_n.position = S.b[1]; if S.b[0] == 2: _clock_n.rotation.z = sin(time * 50) * .12 * (1 if fmod(time, .5) < .2 else 0)
