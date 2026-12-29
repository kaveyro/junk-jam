extends Arena
# A lane, two towers, two music boxes. Heroes gain levels from everything that falls near them. The dust bunny in the corner marches with whoever tames it.
# hero: hp, reach, damage, attack pause, ability pause
const HERO := {"brawler": [185, 2.7, 17, .45, 5], "archer": [105, 7.5, 12, .5, 4.5], "wizard": [100, 6.3, 13, .6, 5], "medic": [130, 5.3, 10, .5, 6.5]}
const NAMES := [["Brawler: spins", "Raufbold: Wirbel"], ["Archer: piercing shot", "Schützin: Durchschuss"], ["Wizard: meteor", "Zauberer: Meteor"], ["Medic: heals", "Sani: heilt"]]
const MOB := [[44.0, 5.0, 2.4, 1.0], [150.0, 11.0, 1.9, 3.5], [520.0, 20.0, 1.8, 2.5]]      # soldier, cannon cart, dust bunny: hp, damage, speed, factor against buildings
const NEED := [0, 6, 16, 30, 48, 70, 96, 126]          # experience per level
const WX := 17.0
const DEN := Vector3(0, 0, 5.1)
const BUSH := [Rect2(-10, -6.6, 6, 3), Rect2(4, -6.6, 6, 3), Rect2(-11, 4.4, 5, 3.4), Rect2(6, 4.4, 5, 3.4)]
var kind := {}
var hp := {}
var xp := {}
var lv := {}
var mn: Array = []            # [n, team, pos, hp, wait, kind]
var bld: Array = []           # [team, pos, hp, max, wait]  tower, core
var sh: Array = []            # shots [n, pos, target ref, dmg, team, kind, dir, range left, hit list, by]
var met: Array = []           # [n, pos, t, team, by]
var mon := {"hp": 0.0, "max": 1.0, "t": 32.0, "w": 0.0, "slam": -1.0}
var n := 0
var wave := 1.5
var wn := 0
var ks := {}
var pick := 7.0
var winner := -1
var mm := []                  # picture: [team][kind] -> MultiMesh
var mob := {}
var snode := {}
var tnode := {}
var bars := {}
var bn := []
var hats := {}
var den: Node3D
func setup() -> void:
	area = Rect2(-WX - 2.4, -7.0, WX * 2 + 4.8, 15.6); var k := [0, 0]
	for i in ids: var t: int = team[i]; add_pl(i, home(t) + Vector3(0, 0, (k[t] - 1.5) * 1.8), -PI / 2 if t else PI / 2); pl[i].merge({"ab": 0.0, "at": 0.0, "ds": 0.0, "fast": 0.0}); k[t] += 1; ks[i] = 0; xp[i] = 0.0; lv[i] = 0; kind[i] = HERO.keys()[(k[t] * 2 + t) % 4]; hp[i] = 100.0; ask(i, {"t": "choice", "q": ["Who are you?", "Wer bist du?"], "o": NAMES, "botspeed": .3})
	for t in 2: var s := -1.0 if t == 0 else 1.0; bld.append([t, Vector3(s * 8, 0, 0), 800.0, 800.0, 0.0]); bld.append([t, Vector3(s * 16, 0, 0), 1000.0, 1000.0, 0.0])
	K = {"k": kind}; put()
func home(t: int) -> Vector3: return Vector3(-18.6 if t == 0 else 18.6, 0, 0)
func on_answer(id: int, v: Variant) -> void: kind[id] = HERO.keys()[v]; hp[id] = float(HERO[kind[id]][0]); touch()
func full(i: int) -> float: return HERO[kind[i]][0] * (1 + .13 * lv[i])
func dmg_of(i: int) -> float: return HERO[kind[i]][2] * (1 + .15 * lv[i])
func put() -> void:
	var a := PackedInt32Array(); var h := {}; var r := {}
	for m in mn: a.append(m[0] & 0x3fff | m[1] << 14 | m[5] << 15); a.append(int((m[2].x + 32) * 100) | int((m[2].z + 16) * 100) << 13 | int(clampf(m[3] / MOB[m[5]][0], 0, 1) * 31) << 25)
	for i in ids: h[i] = hp[i] / full(i); r[i] = pl[i].get("ab", 0.0) <= 0
	S = {"m": a, "b": bld.map(func(b: Array) -> float: return b[2] / b[3]), "s": sh.map(func(s: Array) -> Array: return [s[0], s[1], s[5], s[4]]), "x": met.map(func(m: Array) -> Array: return [m[0], m[1], m[2]]), "h": h, "r": r, "l": lv, "c": ks, "z": [mon.hp / mon.max, mon.slam]}; pack()
static func hidden(p: Vector3) -> bool: return BUSH.any(func(r: Rect2) -> bool: return r.has_point(Vector2(p.x, p.z)))
func foes(t: int, mons := true) -> Array:           # everything team t may hit: [what, key, pos]
	var a := []
	for m in mn: if m[1] != t: a.append(["m", m, m[2]])
	for i in ids: if team[i] != t and pl[i].on and pl[i].safe <= 0: a.append(["h", i, pl[i].p])
	for k in 4: if bld[k][0] != t and bld[k][2] > 0 and (k % 2 == 0 or bld[k - 1][2] <= 0): a.append(["b", bld[k], bld[k][1]])
	if mons and mon.hp > 0: a.append(["z", mon, DEN])
	return a
func aim_at(t: int, p: Vector3, r: float, dir := Vector3.ZERO, mons := true) -> Array:
	var b := []; var bs := INF
	for f in foes(t, mons):
		var d: Vector3 = f[2] - p; d.y = 0; var l := d.length() - (1.2 if f[0] in ["b", "z"] else 0.0)
		if l > r or f[0] == "h" and l > 3 and hidden(f[2]): continue
		var s := l - (d.normalized().dot(dir) * 5 if dir else 0.0) - (1.5 if f[0] == "h" and dir else 0.0); if s < bs: bs = s; b = f
	return b
func gain(t: int, p: Vector3, v: float) -> void:       # everybody of the team who is near learns something, the weaker team a little more
	var near_ := ids.filter(func(i: int) -> bool: return team[i] == t and pl[i].on and pl[i].p.distance_to(p) < 9.5); if near_.is_empty(): return
	v *= 1.3 if worth(t) < worth(1 - t) else 1.0
	for i in near_:
		xp[i] += v / pow(near_.size(), .6)
		while lv[i] < NEED.size() - 1 and xp[i] >= NEED[lv[i] + 1]: lv[i] += 1; hp[i] = minf(full(i), hp[i] + full(i) * .35); fx("at", [pl[i].p + Vector3.UP * .6, ["Level %d!" % (lv[i] + 1), "Stufe %d!" % (lv[i] + 1)], UI.GOLD]); fx("wave", [pl[i].p, 2.4, UI.GOLD]); snd("right", 1.0 + lv[i] * .06)
func hurt(f: Array, dmg: float, t: int, by := 0) -> void:
	match f[0]:
		"m":
			f[1][3] -= dmg
			if f[1][3] <= 0 and mn.has(f[1]): mn.erase(f[1]); gain(t, f[1][2], [1.0, 2.5, 5.0][f[1][5]]); fx("burst", [f[1][2] + Vector3.UP * .5, Game.TEAMS[f[1][1]], 6]); snd("pop")
		"b":
			if f[1][2] <= 0: return
			f[1][2] -= dmg * (.35 + pow(time / 75, 1.5)) * (.4 if by else 1.0)               # the longer it takes, the softer the buildings
			if f[1][2] <= 0:
				var tower: bool = absf(f[1][1].x) < 12; fx("boom", [f[1][1] + Vector3.UP, 5.0]); fx("shake", [1.0]); fx("say", [["Tower down!", "Turm kaputt!"] if tower else ["Smash!", "Zerlegt!"], Game.TEAMS[t]]); gain(t, f[1][1], 9)
				if not tower: winner = t; over = true
		"h":
			var i: int = f[1]; hp[i] -= dmg; pl[i]["hit"] = time; fx("act", [i, "hurt"])
			if hp[i] <= 0 and pl[i].on:
				pl[i].on = false; pl[i].cd = 4.0 + time * .02; fx("boom", [pl[i].p + Vector3.UP, 2.4]); gain(t, pl[i].p, 5 + lv[i])
				if by: ks[by] += 1; fx("at", [pl[by].p + Vector3.UP, "✹ +1", UI.GOLD]); snd("coin")
		"z":
			if mon.hp <= 0: return
			mon.hp -= dmg
			if mon.hp <= 0: mon.t = 38.0; n += 1; mn.append([n, t, DEN + Vector3(0, 0, -1), MOB[2][0], 0.0, 2]); gain(t, DEN, 9); fx("boom", [DEN + Vector3.UP, 3.5]); fx("say", [["The dust bunny joins in!", "Die Riesenwollmaus macht mit!"], Game.TEAMS[t]]); snd("win")
func shoot(p: Vector3, f: Array, dmg: float, t: int, k: String, by := 0) -> void: n += 1; sh.append([n, p + Vector3.UP, f, dmg, t, k, Vector3.ZERO, 0.0, [], by])
func tick(dt: float) -> void:
	if pick > 0:
		pick -= dt
		if ids.all(func(i: int) -> bool: return not asked(i)): pick = minf(pick, .8)
		if pick <= 0:
			Game.me.unask(); touch()
			for i in ids: hp[i] = full(i)
		put(); return
	wave -= dt
	if wave <= 0:
		wave = 8.5; wn += 1
		for t in 2: for k in 4 + int(wn % 3 == 0) + int(time > 100) * 2: var kd := 1 if k == 4 or k == 5 and time > 100 else 0; n += 1; mn.append([n, t, home(t) + Vector3((1.0 if t == 0 else -1.0) * (4 - k * .6), 0, (k % 2 - .5) * 2), MOB[kd][0], 0.0, kd])
		if wn % 3 == 0: snd("whistle", .8)
		if time > 160:                                  # finale: a dust bunny for each side with every wave
			for t in 2: n += 1; mn.append([n, t, home(t) + Vector3(5.0 if t == 0 else -5.0, 0, 0), MOB[2][0] * .7, 0.0, 2])
			if not has_meta("fin"): set_meta("fin", 1); fx("say", [["Dust bunnies for everyone!", "Wollmäuse für alle!"], UI.ORANGE]); snd("gong")
	monster(dt)
	for i in ids: hero(i, dt)
	for m in mn.duplicate():
		if m[3] <= 0: continue
		var s := 1.0 if m[1] == 0 else -1.0; var c: Array = MOB[m[5]]; m[4] -= dt; var f := aim_at(m[1], m[2], 2.4 if m[5] != 1 else 3.6, Vector3.ZERO, false)
		if f:
			if m[4] <= 0:
				m[4] = .8; hurt(f, c[1] * (c[3] if f[0] == "b" else 1.0), m[1])
				if m[5] == 2:
					fx("wave", [m[2], 2.6, Color("#b9b2ac")]); for g in foes(m[1], false): if g[2] != f[2] and g[2].distance_to(m[2]) < 2.6: hurt(g, c[1] * .6, m[1])
				elif m[5] == 1: fx("burst", [f[2] + Vector3.UP, UI.GOLD, 5]); snd("kick", .7)
		else: m[2] += Vector3(s * c[2] * kn("speed"), 0, clampf(-m[2].z, -.9, .9)) * dt
		for q in mn: if q[0] != m[0]: var e: Vector3 = m[2] - q[2]; if e.length() < .9 and e.length() > .01: m[2] += e.normalized() * dt * 1.7
	for b in bld:
		if b[2] <= 0 or absf(b[1].x) > 12: continue
		b[4] -= dt
		if b[4] <= 0: var f := aim_at(b[0], b[1], 6.2, Vector3.ZERO, false); if f: b[4] = .9; shoot(b[1] + Vector3.UP * 2.6, f, 26, b[0], "tower"); snd("kick", 1.5)
	fly(dt); bump(.5); put()
func monster(dt: float) -> void:
	if mon.hp <= 0:
		mon.t -= dt
		if mon.t <= 0: mon.max = 340.0 + time * 2.5; mon.hp = mon.max; mon.w = 2.0; mon.slam = -1.0; fx("say", [["A dust bunny! Tame it!", "Eine Riesenwollmaus! Zähmt sie!"], UI.CREAM]); fx("wave", [DEN, 4.0, UI.CREAM]); snd("gong", .8)
		return
	mon.w -= dt
	if mon.slam >= 0:
		mon.slam -= dt
		if mon.slam < 0:
			fx("wave", [DEN, 3.6, UI.ORANGE]); fx("shake", [.4]); snd("boom", 1.3)
			for i in alive(): if pl[i].p.distance_to(DEN) < 3.6 and pl[i].safe <= 0: push(i, (pl[i].p - DEN).normalized() * 9 + Vector3.UP * 5, .4); hurt(["h", i, pl[i].p], 24, 2)
	elif mon.w <= 0 and alive().any(func(i: int) -> bool: return pl[i].p.distance_to(DEN) < 4): mon.w = 3.2; mon.slam = .8
	else: mon.hp = minf(mon.max, mon.hp + dt * (12 if mon.w < -4 else 0))
func hero(i: int, dt: float) -> void:
	var o: Dictionary = pl[i]; var h: Array = HERO[kind[i]]; var p := pad(i); var t: int = team[i]; for k: String in ["ab", "at", "ds", "fast"]: o[k] = maxf(0, o.get(k, 0.0) - dt)
	if not o.on:
		o.cd -= dt; if o.cd <= 0: o.on = true; o.p = home(t); o.v = Vector3.ZERO; hp[i] = full(i); o.safe = 1.5; fx("wave", [o.p, 2.0, Game.TEAMS[t]])
		return
	walk(i, p, dt, 5.6 + .5 * maxi(0, ids.size() - 2 * ids.filter(func(x: int) -> bool: return team[x] == t).size()) + (1.6 if o.fast > 0 else 0.0)); var d := Vector3(sin(o.f), 0, cos(o.f))
	hp[i] = minf(full(i), hp[i] + dt * (50.0 if o.p.distance_to(home(t)) < 4 else 3.0 if time - o.get("hit", -9.0) > 4 else 0.0))
	if p.hit[2] and o.ds <= 0: o.ds = 3.5; dash(i, 17, .2)
	if p.down(0) and o.at <= 0 and o.stun <= 0:
		var f := aim_at(t, o.p, h[1], d)
		if f:
			o.at = h[3]; o.f = atan2(f[2].x - o.p.x, f[2].z - o.p.z); fx("act", [i, "punch"])
			if kind[i] == "brawler": hurt(f, dmg_of(i), t, i); snd("hit"); fx("burst", [f[2] + Vector3.UP, UI.GOLD, 5])
			else: shoot(o.p + d * .6, f, dmg_of(i), t, kind[i], i); snd("tick", 1.5)
	if p.hit[1] and o.ab <= 0 and o.stun <= 0: o.ab = h[4]; ability(i, d)
func ability(i: int, d: Vector3) -> void:
	var o: Dictionary = pl[i]; var t: int = team[i]; var x: float = 1 + .15 * lv[i]
	match kind[i]:
		"brawler":
			fx("spin", [i]); fx("wave", [o.p, 3.7, UI.ORANGE]); snd("whoosh", .7); fx("shake", [.3])
			for f in foes(t): if f[2].distance_to(o.p) < 3.7: hurt(f, 40 * x, t, i); if f[0] == "h": push(f[1], (f[2] - o.p).normalized() * 12 + Vector3.UP * 5, .6)
		"archer": n += 1; sh.append([n, o.p + Vector3.UP + d, [], 48.0 * x, t, "pierce", d * 24, 16.0, [], i]); snd("laser"); fx("wave", [o.p, 1.4, Color("#7fe0ff")])
		"wizard": var f := aim_at(t, o.p, 9, d); n += 1; met.append([n, Vector3(f[2].x, 0, f[2].z) if f else o.p + d * 6, .8, t, i]); snd("whoosh", .6)
		"medic":
			fx("wave", [o.p, 5.0, Color("#5fe07a")]); snd("right")
			for e in ids: if team[e] == t and pl[e].on and pl[e].p.distance_to(o.p) < 5: hp[e] = minf(full(e), hp[e] + 45 * x); pl[e]["fast"] = 2.5; fx("at", [pl[e].p, "♥", Color("#7ff09a")])
			for f in foes(t): if f[0] != "b" and f[2].distance_to(o.p) < 5: hurt(f, 16 * x, t, i)
func fly(dt: float) -> void:
	for s in sh.duplicate():
		if s[5] == "pierce":
			s[1] += s[6] * dt; s[7] -= 24 * dt
			for f in foes(s[4]):
				var key: Variant = f[1] if f[0] == "h" else f[2] if f[0] in ["b", "z"] else "m%d" % f[1][0]
				if not key in s[8] and Vector2(f[2].x - s[1].x, f[2].z - s[1].z).length() < (1.1 if f[0] != "z" else 2.0): s[8].append(key); hurt(f, s[3], s[4], s[9]); fx("burst", [f[2] + Vector3.UP, Color("#7fe0ff"), 6])
			if s[7] <= 0: sh.erase(s)
			continue
		var f: Array = s[2]; var to: Vector3 = (f[1][2] if f[0] == "m" else pl[f[1]].p if f[0] == "h" else DEN if f[0] == "z" else f[1][1]) + Vector3.UP * .8; s[1] = s[1].move_toward(to, 17 * dt)
		if s[1].distance_to(to) < .3: sh.erase(s); if f[0] != "h" or pl[f[1]].on: hurt(f, s[3], s[4], s[9])
	for m in met.duplicate():
		m[2] -= dt
		if m[2] > 0: continue
		met.erase(m); fx("boom", [m[1] + Vector3.UP * .4, 3.2]); fx("wave", [m[1], 3.6, Color("#ff7a2a")])
		for f in foes(m[3]): if f[2].distance_to(m[1]) < 3.2: hurt(f, 60 * (1 + .15 * lv[m[4]]), m[3], m[4])
func worth(t: int) -> float: return maxf(0, bld[t * 2][2]) + maxf(0, bld[t * 2 + 1][2]) + (1e5 if winner == t else 0.0)
func rank() -> Array: return rank_teams(worth(0), worth(1))
func chip(id: int) -> String: return "" if not S.has("h") else "✕" if S.p[id][2] & ALIVE == 0 else "★%d ✹%d" % [S.l[id] + 1, S.c[id]]

# --- bots ---
func bot(id: int, p: Pad, _dt: float) -> void:
	var o: Dictionary = pl[id]; var t: int = team[id]; var s := 1.0 if t == 0 else -1.0
	if not o.on or pick > 0: return
	var h: Array = HERO[kind[id]]; var u: float = hp[id] / full(id); p.press(0, false)
	if u < .24 + .05 * (id % 3): remember(id, "back", true)
	if u > .9: remember(id, "back", false)
	if mem(id, "back", false):
		go(id, p, home(t)); if o.ds <= 0 and time - o.get("hit", -9.0) < .5 and rng.randf() < .1: p.tap(2)
		if kind[id] == "medic" and o.ab <= 0: p.tap(1)
		return
	var front := -s * 11.0
	for m in mn: if m[1] == t: front = maxf(front * s, m[2].x * s) * s
	var prey := 0; var ps := 7.5                       # a hero worth hunting: near, hurt, not below a tower
	for e in ids:
		if team[e] == t or not pl[e].on or pl[e].safe > 0: continue
		var d: float = pl[e].p.distance_to(o.p) + hp[e] / full(e) * 4 - (2.0 if hp[e] < hp[id] else 0.0); var tb: Array = bld[(1 - t) * 2]
		if tb[2] > 0 and pl[e].p.distance_to(tb[1]) < 6.5 and hp[e] / full(e) > .25: continue
		if d < ps: ps = d; prey = e
	var to := Vector3(front - s * h[1] * .3, 0, sin(time * .8 + id * 2) * 2.6)
	if prey: to = pl[prey].p - (pl[prey].p - o.p).normalized() * h[1] * .7
	elif mon.hp > 0 and u > .5 and (ids.find(id) / 2 + int(time / 30)) % 2 == 0: to = DEN + Vector3(sin(id * 2.0), 0, -1.0).normalized() * (h[1] * .5 + 1.4); if mon.slam >= 0 and mon.slam < .55 and rng.randf() < .8: to = DEN + (o.p - DEN).normalized() * 5
	for m in met: if m[3] != t and m[1].distance_to(o.p) < 3.4 and id % 3: to = o.p + (o.p - m[1]).normalized() * 3
	go(id, p, to, .5); var f := aim_at(t, o.p, h[1] * .95, Vector3(sin(o.f), 0, cos(o.f))); p.press(0, not f.is_empty())
	if prey and o.ds <= 0 and pl[prey].p.distance_to(o.p) > h[1] and hp[prey] < full(prey) * .4 and rng.randf() < .05: p.tap(2)
	if o.ab <= 0 and f and rng.randf() < (.12 if f[0] == "h" else .02) and (kind[id] != "medic" or ids.any(func(e: int) -> bool: return team[e] == t and pl[e].on and hp[e] < full(e) * .7 and pl[e].p.distance_to(o.p) < 5)) and (kind[id] != "brawler" or f[2].distance_to(o.p) < 3.4): p.tap(1)

# --- picture ---
func build() -> void:
	area = Rect2(-WX - 2.4, -7.0, WX * 2 + 4.8, 15.6); Make.world(self, Color("#4a8f86"), Color("#ead9b0"), knob.has("dark")); camera(Vector3(0, 21.5, 17.6), Vector3(0, 0, .75), 44); board(Vector3(area.size.x, 1, 14), Color("#7fae68"), Color("#7a4a2c")); Make.box(self, Vector3(area.size.x, 1, 3), Color("#7fae68"), Vector3(0, -.5, 7.3), .12, .7); Make.box(self, Vector3(area.size.x + 1.2, 1.3, 2), Color("#7a4a2c"), Vector3(0, -.75, 8.4), .35); decor(Junk.TOYS, Color("#a87a4e"), area, -1.3, 7)
	var j := Junk.new(); var g := RandomNumberGenerator.new(); g.seed = 5
	j.box(Vector3(37, .05, 4.4), Color("#d8c08c"), Vector3.ZERO, Vector3.ZERO, .01); for k in 46: j.box(Vector3(g.randf_range(.3, .8), .08, g.randf_range(.25, .5)), Color("#c4a873"), Vector3(g.randf_range(-18, 18), .02, g.randf_range(-2, 2)), Vector3(0, g.randf() * 3, 0), .03)
	j.tube(3.3, 3.5, .1, Color("#94866f"), DEN + Vector3.UP * .02, Vector3.ZERO, 30); for k in 9: j.ball(.3, Color("#b5aca2"), DEN + Vector3(cos(k * .7) * 3.3, .15, sin(k * .7) * 1.6 if sin(k * .7) > 0 else sin(k * .7) * 3.3))
	for r: Rect2 in BUSH: for k in 20: var q := Vector3(g.randf_range(r.position.x, r.end.x), 0, g.randf_range(r.position.y, r.end.y)); j.tube(.02, .38, g.randf_range(.8, 1.4), Color("#4f8a4a").lightened(g.randf() * .15), q + Vector3.UP * .5, Vector3(g.randf_range(-.3, .3), 0, g.randf_range(-.3, .3)), 6)
	for t in 2: j.tube(2.4, 2.5, .1, Game.TEAMS[t].lerp(Color("#d8c08c"), .4), Vector3(-18.0 if t == 0 else 18.0, .03, 0), Vector3.ZERO, 28)
	j.bake(self, .8)
	for k in 4:
		var t := k / 2; var c: Color = Game.TEAMS[t]; var b := Node3D.new(); b.position = Vector3([-8.0, -16.0, 8.0, 16.0][k], 0, 0); add_child(b); bn.append(b); var q := Junk.new()
		if k % 2 == 0:
			for y in 3: q.box(Vector3(1.9 - y * .2, .95, 1.9 - y * .2), [Color("#e6d5b0"), c, Color("#e6d5b0")][y], Vector3(0, .48 + y * .93, 0), Vector3(0, y * .25, 0), .1)
			for a in 4: q.box(Vector3(.5, .5, .5), c.darkened(.2), Vector3([-.55, .55][a % 2], 3.0, [-.55, .55][a / 2]), Vector3.ZERO, .08)
			q.ball(.45, UI.GOLD, Vector3(0, 3.2, 0))
		else:
			q.box(Vector3(2.8, 1.5, 2.8), c, Vector3(0, .75, 0), Vector3.ZERO, .2); q.box(Vector3(3.0, .2, 3.0), UI.GOLD, Vector3(0, 1.55, 0), Vector3.ZERO, .08); q.tube(.08, .08, .9, UI.GOLD, Vector3(0, .8, 1.7), Vector3(PI / 2, 0, 0)); q.ball(.22, UI.GOLD, Vector3(.4, .8, 2.1)); q.box(Vector3(.5, .1, .1), UI.GOLD, Vector3(.2, .8, 2.1), Vector3.ZERO, .04)
			var d := Node3D.new(); d.name = "spin"; d.position.y = 1.7; b.add_child(d); var u := Junk.new(); u.tube(.1, .75, .9, Color("#e88fb4"), Vector3(0, .6, 0)); u.tube(.18, .12, .5, Color("#e88fb4"), Vector3(0, 1.15, 0)); u.ball(.3, Color("#e9c8a4"), Vector3(0, 1.6, 0)); u.ball(.16, Color("#5c3420"), Vector3(0, 1.93, 0)); for a: float in [-1.0, 1.0]: u.box(Vector3(.12, .9, .12), Color("#e9c8a4"), Vector3(a * .3, 1.75, 0), Vector3(0, 0, -a * .5), .05)
			u.bake(d)
		var qn := q.bake(b); qn.name = "q"; bars[-k - 1] = hpbar(b, 4.2 if k % 2 == 0 else 4.4, c, 2.4)
	for t in 2:
		var l := []
		for k in 3: var m := MultiMesh.new(); m.transform_format = MultiMesh.TRANSFORM_3D; var a := soldier(t, k); m.mesh = a.mesh; m.instance_count = 60; m.visible_instance_count = 0; var u := MultiMeshInstance3D.new(); u.multimesh = m; u.material_override = a.material_override; u.custom_aabb = AABB(Vector3(-22, -1, -9), Vector3(44, 6, 18)); add_child(u); a.queue_free(); l.append(m)
		mm.append(l)
	den = Node3D.new(); den.position = DEN; add_child(den); var z := Junk.new(); bunny(z, Color("#9a938d"), 1.35); z.bake(den, .95); bars[-9] = hpbar(den, 4.0, Color("#b9b2ac"), 2.6); den.visible = false
	make_figs()
	for i in ids: bars[i] = hpbar(figs[i], 2.75, Game.TEAMS[team[i]], 1.6); figs[i].tag.position.y = 3.15; var r := Make.add(bars[i], Make.ball(.16), Make.mat(UI.GOLD, .3, 1.5), Vector3(1.0, 0, 0)); r.name = "r"
func bunny(j: Junk, c: Color, s: float) -> void:
	j.base = Transform3D(Basis.from_scale(Vector3.ONE * s), Vector3.ZERO); var g := RandomNumberGenerator.new(); g.seed = 2; j.ball(1.0, c, Vector3(0, .95, 0), Vector3(1.05, .95, 1.1))
	for k in 26: var d := Vector3(g.randfn(), g.randfn() * .8, g.randfn()).normalized(); j.box(Vector3(.09, .5, .09), c.lightened(g.randf() * .2), Vector3(0, .95, 0) + d * 1.05, Vector3(g.randf() * 3, g.randf() * 3, 0), .03)
	for e: float in [-1.0, 1.0]: j.ball(.31, c.lightened(.1), Vector3(e * .4, 2.0, -.1), Vector3(.7, 1.9, .5)); j.ball(.2, Color.WHITE, Vector3(e * .33, 1.25, .9)); j.ball(.1, Color("#8a1f1a"), Vector3(e * .3, 1.25, 1.08)); j.box(Vector3(.4, .09, .1), Color("#4a433f"), Vector3(e * .33, 1.5, .98), Vector3(0, 0, e * .4), .03); j.box(Vector3(.17, .26, .08), Color.WHITE, Vector3(e * .1, .72, 1.07), Vector3.ZERO, .03)
func soldier(t: int, k: int) -> MeshInstance3D:
	var c: Color = Game.TEAMS[t]; var j := Junk.new(); var skin := Color("#e9c8a4")
	match k:
		0: j.base = Transform3D(Basis.from_scale(Vector3.ONE * 1.15), Vector3.ZERO); j.tube(.26, .32, .6, c, Vector3(0, .5, 0)); j.tube(.35, .35, .1, Color("#3a2a24"), Vector3(0, .1, 0)); j.ball(.23, skin, Vector3(0, .98, 0)); j.tube(.21, .23, .4, Color("#2b1d18"), Vector3(0, 1.28, 0)); j.box(Vector3(.06, 1.1, .06), Color("#a9b0b6"), Vector3(.36, .75, .1), Vector3.ZERO, .02); j.box(Vector3(.12, .5, .02), Color.WHITE, Vector3(0, .55, .31), Vector3(0, 0, .6), .01)
		1:
			j.box(Vector3(1.0, .4, 1.3), c, Vector3(0, .5, 0), Vector3.ZERO, .1); j.tube(.28, .34, 1.3, Color("#4c4a52"), Vector3(0, .95, .45), Vector3(PI / 2 - .2, 0, 0)); j.tube(.2, .2, .04, Color.BLACK, Vector3(0, 1.09, 1.1), Vector3(PI / 2 - .2, 0, 0))
			for x: float in [-.6, .6]: j.tube(.45, .45, .16, Color("#c98d53"), Vector3(x, .45, 0), Vector3(0, 0, PI / 2)); j.tube(.15, .15, .2, UI.GOLD, Vector3(x, .45, 0), Vector3(0, 0, PI / 2))
		2: bunny(j, Color("#9a938d").lerp(c, .45), 1.1); j.box(Vector3(1.9, .3, .3), c, Vector3(0, .55, .85), Vector3.ZERO, .1)
	return j.bake(self)
func hat(i: int) -> void:
	if hats.has(i): hats[i].queue_free()
	var j := Junk.new(); j.base = Transform3D(Basis(), Vector3(0, 1.72, 0))
	match K.k[i]:
		"brawler": j.tube(.36, .46, .3, Color("#a9b0b6"), Vector3(0, .05, 0)); for x: float in [-.5, .5]: j.tube(.02, .13, .5, Color("#efe6d2"), Vector3(x, .22, 0), Vector3(0, 0, -x * 1.2))
		"archer": j.tube(.05, .46, .5, Color("#3f8a58"), Vector3(0, .12, 0), Vector3(-.3, 0, 0)); j.box(Vector3(.06, .55, .14), Color("#d9503a"), Vector3(.25, .35, -.1), Vector3(-.4, 0, -.4), .02); j.part(Make.ring(.62, .7), Color("#c98d53"), Vector3(.7, -.9, .2), Vector3(1, 1, 1), Vector3(0, 0, PI / 2))
		"wizard": j.tube(.02, .42, 1.1, Color("#6a4bb0"), Vector3(0, .45, 0), Vector3(-.12, 0, 0)); j.tube(.7, .7, .07, Color("#6a4bb0"), Vector3(0, -.06, 0)); j.ball(.12, UI.GOLD, Vector3(0, 1.0, -.08)); j.tube(.44, .46, .12, UI.GOLD, Vector3(0, .02, 0))
		"medic": j.tube(.4, .36, .3, Color("#f2efe6"), Vector3(0, .05, 0)); j.box(Vector3(.3, .1, .06), Color("#4fbf6a"), Vector3(0, .07, .38), Vector3.ZERO, .02); j.box(Vector3(.1, .3, .06), Color("#4fbf6a"), Vector3(0, .07, .38), Vector3.ZERO, .02)
	hats[i] = j.bake(figs[i].body); hats[i].set_meta("k", K.k[i])
func hpbar(to: Node3D, y: float, c: Color, w: float) -> Node3D: var b := Node3D.new(); b.position.y = y; to.add_child(b); Make.box(b, Vector3(w + .12, .26, .08), UI.DARK, Vector3.ZERO, .03); var f := Make.add(b, Make.round_box(Vector3(w, .17, .1), .03), Make.mat(c.lightened(.2), .4, .6), Vector3(0, 0, .02)); f.name = "f"; b.set_meta("w", w); return b
func setbar(b: Node3D, v: float) -> void: b.global_rotation = Vector3(-.9, 0, 0); var f: Node3D = b.get_node("f"); f.scale.x = clampf(v, .01, 1); f.position.x = -(1 - clampf(v, 0, 1)) * b.get_meta("w") / 2
func view(dt: float) -> void:
	show_figs(dt); var k := 1 - exp(-14 * dt); var cnt := [[0, 0, 0], [0, 0, 0]]; var seen := {}; var A: PackedInt32Array = S.m
	for e in A.size() / 2:
		var a := A[e * 2]; var b := A[e * 2 + 1]; var id := a & 0x3fff; var t := a >> 14 & 1; var kd := a >> 15 & 3; var q := Vector3((b & 0x1fff) / 100.0 - 32, 0, (b >> 13 & 0xfff) / 100.0 - 16); var h := (b >> 25 & 31) / 31.0; seen[id] = 1
		mob[id] = mob[id].lerp(q, k) if mob.has(id) else q; if cnt[t][kd] >= 60: continue
		mm[t][kd].set_instance_transform(cnt[t][kd], Transform3D(Basis(Vector3.UP, PI / 2 if t == 0 else -PI / 2) * Basis(Vector3.BACK, sin(time * 9 + id) * .07) * Basis.from_scale(Vector3.ONE * (.78 + .22 * h)), mob[id] + Vector3.UP * absf(sin(time * 8 + id)) * .12)); cnt[t][kd] += 1
	for id in mob.keys(): if not seen.has(id): mob.erase(id)
	for t in 2: for i in 3: mm[t][i].visible_instance_count = cnt[t][i]
	sync(snode, S.s, shot)
	for s in S.s: var q: Node3D = snode[s[0]]; var d: Vector3 = s[1] - q.position; q.position = q.position.lerp(s[1], .6); if d.length() > .05: q.rotation.y = atan2(d.x, d.z)
	sync(tnode, S.x, func(m: Array) -> Node3D: var o := Node3D.new(); o.position = m[1]; add_child(o); Make.add(o, Make.ring(2.9, 3.2), Make.mat(Color("#ff5a3a"), .3, 1.6), Vector3.UP * .08, Vector3(1, .3, 1)); var r := Make.add(o, Make.ball(.9), Make.mat(Color("#ff8a3a"), .3, 1.8)); r.name = "m"; return o)
	for m in S.x: tnode[m[0]].get_node("m").position = Vector3(m[2] * 6, .5 + m[2] * 16, -m[2] * 4)
	for i in 4:
		var h: float = S.b[i]; var b: Node3D = bn[i]; setbar(bars[-i - 1], h); bars[-i - 1].visible = h > 0; var q: Node3D = b.get_node("q")
		if h <= 0: q.scale = q.scale.lerp(Vector3(1.1, .16, 1.1), k); q.rotation = Vector3(.1, .4, .08)
		elif h < .35: q.rotation.z = sin(time * 20) * .02
		if b.has_node("spin"): b.get_node("spin").rotation.y += dt * (1.6 if h > .35 else 6.0); b.get_node("spin").visible = h > 0
	den.visible = S.z[0] > 0; if den.visible: setbar(bars[-9], S.z[0]); den.scale = den.scale.lerp(Vector3(1.0, .7, 1.0) * 1.1 if S.z[1] >= 0 else Vector3.ONE * (1 + .03 * sin(time * 4)), k * .6)
	else: den.scale = Vector3.ONE * .1
	for i in ids:
		if not hats.has(i) or hats[i].get_meta("k") != K.k[i]: hat(i)
		var f: Fig = figs[i]; f.scale = f.scale.lerp(Vector3.ONE * (1.05 + S.l[i] * .06), k); setbar(bars[i], S.h[i]); bars[i].get_node("r").visible = S.r[i]; f.tag.text = "%s ★%d" % [Game.me.nm(i), S.l[i] + 1]
func shot(s: Array) -> Node3D:
	var c: Color = {"archer": Color("#efe0b2"), "wizard": Color("#a884f0"), "medic": Color("#7fe08f"), "tower": Color("#ffb14a"), "pierce": Color("#6fd4f4")}[s[2]]; var q := Make.add(self, Make.ball({"tower": .34, "pierce": .45}.get(s[2], .22)), Make.mat(c, .3, 1.6), s[1])
	if s[2] == "pierce": q.scale = Vector3(1, .7, 3.2)
	return q
func on_fx(f: String, a: Array) -> void:
	super(f, a)
	if f == "spin" and hats.has(a[0]): var h: Node3D = hats[a[0]]; h.rotation.y = 0; h.create_tween().tween_property(h, "rotation:y", TAU * 2, .5); FX.ring(self, figs[a[0]].position, 2.6, UI.GOLD, .25); FX.burst(self, figs[a[0]].position + Vector3.UP, UI.ORANGE, 18, 9)
