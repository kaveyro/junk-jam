extends Arena
# Thieves at night. Vacuum robots walk in their sleep; light or noise wakes them up. The picture is in view.gd.
const SNEAK := 64; const CX := 34; const CZ := 19        # flag, size of the map for finding ways (one cell = one metre)
const RUN := 6.6; const SLOW := 3.0; const SEE := 6.4; const WIDE := .5; const HOME := 6.1
const LOOT := [{"v": 1, "w": .5}, {"v": 2, "w": 1.0}, {"v": 3, "w": 1.4}, {"v": 5, "w": 2.2}]          # button, spoon, alarm clock, golden teapot
const STEP8 := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]
enum {NAP, HEAR, HUNT, LOST, FULL}
var pts := {}
var bag := {}                 # seat -> kinds
var items: Array = []         # [n, kind, Vector2, time it cannot be picked up, by whom it was dropped]
var vac: Array = []           # {p Vector2, f, st, t, to Vector2, who, see, way}
var ducks: Array = []         # [n, Vector2, time, from, squeaks]
var duck_cd := {}
var n := 0
var late := false
var caught := 0
var block := PackedByteArray()
var pic: Node3D

static func rooms(sd: int) -> Array:              # [Rect2, kind] - furniture, the same on every computer
	var g := RandomNumberGenerator.new(); g.seed = sd; var r := []; var free_ := g.randi() % 5
	for z in 2: for x in 5:
		if x == (free_ + z * 2) % 5 and x != 2: continue
		var w := g.randf_range(2.6, 3.9); var d := g.randf_range(1.5, 2.4); if g.randf() < .3: w = 2.2; d = 2.9
		r.append([Rect2((x - 2) * 6.1 - w / 2 + g.randf_range(-.4, .4), [-3.9, 1.5][z] - d / 2 + g.randf_range(-.25, .25), w, d), g.randi() % 5])
	return r
static func home(k: int, c: int) -> Vector2: return Vector2((k - (c - 1) / 2.0) * minf(5.4, 30.0 / c), 7.6)
func lay() -> void: area = Rect2(-16, -8.2, 32, 17); walls = rooms(K.sd).map(func(x: Array) -> Rect2: return x[0])

func setup() -> void:
	K = {"sd": rng.randi() % 100000, "ids": ids.duplicate()}; lay(); block.resize(CX * CZ)
	for c in CX * CZ: var p := mid(c); block[c] = int(not area.grow(-.4).has_point(p) or walls.any(func(w: Rect2) -> bool: return w.grow(.62).has_point(p)))
	for k in ids.size(): var i: int = ids[k]; var h := home(k, ids.size()); add_pl(i, Vector3(h.x, 0, h.y - .6), PI); pts[i] = 0; bag[i] = []; duck_cd[i] = 0.0
	for k in 2 + ids.size() / 4: vac.append({"p": mid(open_near(Vector2(-12 + k * 24.0 / (1 + ids.size() / 4), -5.8 + (k % 2) * 4.6))), "f": 0.0, "st": NAP, "t": 0.0, "to": Vector2.ZERO, "who": 0, "see": 0.0, "way": [], "eat": 0}); stroll(vac[-1])
	for k in 5 + ids.size(): new_item(true)
	put()

func put() -> void:
	pack(); for i in ids: if pad(i).down(0) and pl[i].on: S.p[i][2] |= SNEAK
	var a := PackedInt32Array(); for x in items: a.append(x[0] << 3 | x[1]); a.append(xy(x[2]))
	var v := []; for x in vac: v.append([x.p, snappedf(x.f, .01), x.st, roundi(x.see * 100)])
	S["i"] = a; S["v"] = v; S["b"] = bag; S["s"] = pts; S["d"] = ducks.map(func(x: Array) -> Array: return [x[0], x[1], x[2] > 0]); S["l"] = late
static func xy(p: Vector2) -> int: return roundi((p.x + 32) * 256) | roundi((p.y + 32) * 256) << 16
static func un(c: int) -> Vector3: return Vector3((c & 0xffff) / 256.0 - 32, 0, (c >> 16 & 0xffff) / 256.0 - 32)
static func v2(p: Vector3) -> Vector2: return Vector2(p.x, p.z)
static func v3(p: Vector2, y := 0.0) -> Vector3: return Vector3(p.x, y, p.y)

func new_item(first := false) -> void:           # the good things lie at the far wall
	for k in 30:
		var far := rng.randf() < .55; var p := Vector2(rng.randf_range(-15, 15), rng.randf_range(-7.6, -6.2) if far else rng.randf_range(-5.5, 4.4))
		if block[cell(p)] or items.any(func(x: Array) -> bool: return x[2].distance_to(p) < 1.8) or not first and ids.any(func(i: int) -> bool: return v2(pl[i].p).distance_to(p) < 4): continue
		var r := rng.randf(); var kind := (3 if r < (.4 if late else .22) else 2 if r < .65 else 1) if far else (2 if r < .1 else 1 if r < .5 else 0); n += 1; items.append([n, kind, p, 0.0, 0]); return
func weight(i: int) -> float: return bag[i].reduce(func(s: float, x: int) -> float: return s + LOOT[x].w, 0.0)
static func worth(b: Array) -> int: return b.reduce(func(s: int, x: int) -> int: return s + LOOT[x].v, 0) + maxi(0, b.size() - 1)

# ---------------------------------------------------------------- run
func tick(dt: float) -> void:
	if not late and left() < 25: late = true; fx("say", [["Dawn is breaking: more teapots!", "Es wird hell: mehr Teekannen!"], UI.GOLD]); snd("bell"); for k in 2: new_item()
	for i in ids:
		var o: Dictionary = pl[i]; var p := pad(i); var sneak := p.down(0); duck_cd[i] = maxf(0, duck_cd[i] - dt); var w := weight(i); o.carry = not bag[i].is_empty()
		walk(i, p, dt, (SLOW if sneak else RUN) * (1 - minf(.38, w * .065)), 48)
		if p.hit[1]:
			for e in shove(i, 2.0, 12.0, .8, .55): spill(e, i); noise(v2(pl[e].p), 8)
		if p.hit[2] and duck_cd[i] <= 0 and o.stun <= 0: throw_(i)
		o.step = o.get("step", 0.0) + Vector2(o.v.x, o.v.z).length() * dt
		if o.step > 2.3: o.step = 0.0; if not sneak and Vector2(o.v.x, o.v.z).length() > 3.8 and o.p.z < HOME: var r := 4.2 + w * .5; noise(v2(o.p), r); fx("step", [o.p, r])
		for x in items.duplicate():
			if x[3] > 0 and x[4] == i: continue
			if bag[i].size() < 4 and o.stun <= 0 and x[2].distance_to(v2(o.p)) < .95 * kn("size"): items.erase(x); bag[i].append(x[1]); snd("grab", 1 + bag[i].size() * .1); fx("burst", [o.p + Vector3.UP, UI.GOLD, 5])
		if bag[i] and home(ids.find(i), ids.size()).distance_to(v2(o.p)) < 1.7:
			var g := worth(bag[i]); pts[i] += g; for k in bag[i].size(): new_item()
			fx("bank", [i, g, bag[i].size()]); bag[i] = []
	bump()
	for x in items: x[3] = maxf(0, x[3] - dt)
	for d in ducks.duplicate():
		d[2] -= dt
		if d[2] <= 0 and d[4] < 4 and -d[2] > d[4] * .55: d[4] += 1; noise(d[1], 9.5); fx("squeak", [v3(d[1])])
		if d[2] < -3: ducks.erase(d)
	for v in vac: robot(v, dt)
	put()

func throw_(i: int) -> void:
	duck_cd[i] = 8.0; var d := Vector2(sin(pl[i].f), cos(pl[i].f)); var p := v2(pl[i].p); var to := p
	for k in 14: var q := p + d * (k + 1) * .5; if block[cell(q)] and not area.grow(-.8).has_point(q): break; to = q
	if block[cell(to)]: to = mid(open_near(to))
	n += 1; ducks.append([n, to, .5, i, 0]); fx("duck", [n, pl[i].p, v3(to)]); fx("act", [i, "throw"]); snd("throw")

func spill(i: int, by := 0) -> void:             # everything carried falls down around you
	if bag[i].is_empty(): return
	for k in bag[i].size():
		var a := rng.randf() * TAU; var p := v2(pl[i].p) + Vector2.from_angle(a) * rng.randf_range(1.1, 2.0); if block[cell(p)] or p.y > HOME: p = mid(open_near(Vector2(p.x, minf(p.y, HOME - .5))))
		n += 1; items.append([n, bag[i][k], p, .9, i])
	bag[i] = []; snd("clang"); if by: fx("at", [pl[i].p + Vector3.UP, ["Butterfingers!", "Hoppla!"], Game.me.color(i).lightened(.3)])

func noise(p: Vector2, r: float) -> void:
	for v in vac:
		if v.st == HUNT or v.st == FULL or v.p.distance_to(p) > r: continue
		if v.st == NAP: fx("mark", [v3(v.p), "?"]); snd("ooh", 1.3)
		v.st = HEAR; v.to = p; v.t = 0.0; v.way = []; v.again = 0.0

# ---------------------------------------------------------------- the vacuums
func stroll(v: Dictionary) -> void:              # next place in the sleep
	for k in 12: var p := Vector2(rng.randf_range(-15, 15), rng.randf_range(-7.4, 4.8)); if not block[cell(p)] and p.distance_to(v.p) > 6: v.to = p; break
	v.st = NAP; v.way = []; v.again = 0.0
func ray(p: Vector2, d: Vector2, far: float) -> float:          # how far the light gets
	if d.y > .01: far = minf(far, maxf(0, (HOME - p.y) / d.y))
	for w: Rect2 in walls:
		var a := (w.position - p) / Vector2(d.x if absf(d.x) > .0001 else .0001, d.y if absf(d.y) > .0001 else .0001); var b := (w.end - p) / Vector2(d.x if absf(d.x) > .0001 else .0001, d.y if absf(d.y) > .0001 else .0001)
		var t0 := maxf(minf(a.x, b.x), minf(a.y, b.y)); var t1 := minf(maxf(a.x, b.x), maxf(a.y, b.y)); if t1 > maxf(t0, 0) and t0 < far: far = maxf(0, t0)
	return far
func sees(v: Dictionary, i: int) -> bool:
	var q: Vector2 = v2(pl[i].p) - v.p; var l := q.length(); var far := SEE * (1.25 if v.st == HUNT else .62 if pad(i).down(0) else 1.0)
	if l > far or pl[i].p.z > HOME or pl[i].safe > 0 or not pl[i].on: return false
	if l > 1.0 and absf(angle_difference(atan2(q.x, q.y), v.f)) > WIDE + .06: return false
	return ray(v.p, q / maxf(l, .01), l) >= l - .05
func robot(v: Dictionary, dt: float) -> void:
	v.t += dt; var sp := 0.0; var fast := 1.12 if late else 1.0
	if v.st != FULL:
		var got := 0
		for i in ids: if sees(v, i) and (got == 0 or v2(pl[i].p).distance_to(v.p) < v2(pl[got].p).distance_to(v.p)): got = i
		v.see = clampf(v.see + dt * (2.0 if got else -1.2), 0, 1)
		if got and (v.see >= 1 or v.st == HUNT):
			if v.st != HUNT: fx("mark", [v3(v.p), "!"]); snd("honk", 1.2)
			v.st = HUNT; v.who = got; v.to = v2(pl[got].p); v.t = 0.0; v.again = 0.0 if v.way.is_empty() else v.get("again", 0.0)
	match int(v.st):
		NAP: sp = 2.0; if drive(v, sp * fast, dt): stroll(v)
		HEAR:
			if drive(v, 3.5 * fast, dt): v.st = LOST; v.t = 0.0
		HUNT:
			var i: int = v.who; var end := drive(v, 5.9 * fast * kn("speed"), dt)
			if v2(pl[i].p).distance_to(v.p) < 1.35 and pl[i].p.z < HOME + .2 and pl[i].safe <= 0: swallow(v, i)
			elif end or v.t > 1.6: v.st = LOST; v.t = 0.0; v.see = 0.0
		LOST: v.f += sin(v.t * 3.2) * 2.4 * dt; if v.t > 2.2: stroll(v)
		FULL:
			if v.t > 2.4: stroll(v); v.see = 0.0
	for w in vac: if w != v: var q: Vector2 = v.p - w.p; if q.length() < 2.0 and q.length() > .01: v.p += q.normalized() * dt * 2
	for w: Rect2 in walls: v.p = v2(push_out(v3(v.p), w, .8))
	v.p = v.p.clamp(area.position + Vector2(.9, .9), Vector2(area.end.x - .9, HOME - .9))
func drive(v: Dictionary, sp: float, dt: float) -> bool:        # true = arrived
	v.again = v.get("again", 0.0) - dt
	if v.again <= 0: v.again = .35; v.way = path(v.p, v.to)
	var to: Vector2 = v.to if v.way.size() < 2 else mid(v.way[mini(1, v.way.size() - 1)]); var d: Vector2 = to - v.p
	if v.p.distance_to(v.to) < .7: return true
	if v.way.size() > 1 and d.length() < .6: v.way.pop_front()
	var a := atan2(d.x, d.y); v.f = rotate_toward(v.f, a, (2.4 if v.st == NAP else 6.5) * dt)
	v.p += d.normalized() * sp * dt * clampf(1.25 - absf(angle_difference(v.f, a)), .1, 1); return v.way.is_empty() and v.t > 1.0
func swallow(v: Dictionary, i: int) -> void:
	caught += 1; var o: Dictionary = pl[i]; v.st = FULL; v.t = 0.0; v.see = 0.0; var h := home(ids.find(i), ids.size()); fx("slurp", [i, v3(v.p), v3(h), bag[i].size()])
	for k in bag[i].size():
		if k: new_item(); continue
		n += 1; items.append([n, bag[i][0], mid(open_near(v.p + Vector2(0, -1.5))), 1.5, 0])
	bag[i] = []; o.p = v3(h - Vector2(0, .4), 5); o.v = Vector3.ZERO; o.stun = 1.3; o.safe = 1.8

# ---------------------------------------------------------------- finding ways
func cell(p: Vector2) -> int: return clampi(floori(p.x + CX / 2.0), 0, CX - 1) + clampi(floori(p.y + 9), 0, CZ - 1) * CX
func mid(c: int) -> Vector2: return Vector2(c % CX - CX / 2.0 + .5, c / CX - 8.5)
func open_near(p: Vector2) -> int:
	var b := cell(p); var bd := INF
	for c in block.size(): if not block[c]: var d := mid(c).distance_to(p); if d < bd: bd = d; b = c
	return b
func path(a: Vector2, b: Vector2, bad := {}) -> Array:          # cells from a to b, [] if there is no way
	var s := cell(a); var e := cell(b); if block[s]: s = open_near(a)
	if block[e]: e = open_near(b)
	var from := PackedInt32Array(); from.resize(CX * CZ); from.fill(-1); from[e] = e; var q := PackedInt32Array([e]); var h := 0
	while h < q.size():
		var c := q[h]; h += 1
		if c == s: break
		for d: Vector2i in STEP8:
			var x := c + d.x + d.y * CX; if x < 0 or x >= from.size() or from[x] >= 0 or block[x] or bad.has(x) and x != s: continue
			if d.x and d.y and (block[c + d.x] or block[x - d.x]): continue
			from[x] = c; q.append(x)
	if from[s] < 0: return []
	var r := [s]; while r[-1] != e and r.size() < 200: r.append(from[r[-1]])
	return r

func rank() -> Array: return rank_by(func(i: int) -> int: return pts[i])
func chip(id: int) -> String: var b: Array = S.get("b", {}).get(id, []); return "%d" % S.get("s", {}).get(id, 0) + (" +%d" % worth(b) if b else "")
func on_fx(e: String, a: Array) -> void:
	super(e, a)
	if pic: pic.effect(e, a)

# ---------------------------------------------------------------- bots
func danger() -> Dictionary:                     # cells in front of a vacuum
	var d := {}
	for v in vac:
		if v.st == FULL: continue
		for k: float in [1.0, 2.2, 3.4, 4.6, 5.6]:
			for s: float in [-.4, 0.0, .4]: d[cell(v.p + Vector2(sin(v.f + s), cos(v.f + s)) * k)] = 1
		for x in [-1, 0, 1]: for y in [-1, 0, 1]: d[cell(v.p + Vector2(x, y))] = 1
	return d
func bot(i: int, p: Pad, dt: float) -> void:
	var o: Dictionary = pl[i]; var me_ := v2(o.p); p.move = Vector2.ZERO; var h := home(ids.find(i), ids.size()); var hunted := vac.any(func(v: Dictionary) -> bool: return v.st == HUNT and v.who == i); var near_v := 99.0
	for v in vac: near_v = minf(near_v, v.p.distance_to(me_))
	if not o.has("m_want"): remember(i, "want", rng.randi_range(1, 4)); remember(i, "nerve", rng.randf_range(4.2, 7.5))
	o.think = o.get("think", 0.0) - dt
	if o.think <= 0:
		o.think = rng.randf_range(.25, .5); var to := h; var end: bool = left() < 9 + me_.distance_to(h) / 5 and bag[i].size() > 0
		if bag[i].size() < mem(i, "want") and not end and not hunted:
			var bs := -INF
			for x in items:
				var s: float = LOOT[x[1]].v * 3.0 - x[2].distance_to(me_) - x[2].distance_to(h) * .3 + sin(x[0] * 5.0 + i) * 2; for v in vac: s -= maxf(0, 5 - v.p.distance_to(x[2])) * 1.2
				if s > bs: bs = s; to = x[2]
			for e in ids: if e != i and bag[e].size() > 1 and pl[e].p.z < HOME and v2(pl[e].p).distance_to(me_) < 4.5: to = v2(pl[e].p)
		var way := path(me_, to, {} if hunted else danger()); if way.is_empty(): way = path(me_, to)
		o.way = way; o.to = to
	var w: Array = o.get("way", [])
	if w.size() > 2: if mid(w[1]).distance_to(me_) < .75: w.pop_front()
	var goal: Vector2 = mid(w[1]) if w.size() > 2 else o.to; var d := goal - me_; if d.length() > .25: p.move = d.normalized()
	if not hunted and o.p.z < HOME: for v in vac: if v.st != FULL and v.see > .1 and v.p.distance_to(me_) < SEE and sees(v, i): var q: Vector2 = (me_ - v.p).normalized(); var side := Vector2(-q.y, q.x) * signf(q.cross(Vector2(sin(v.f), cos(v.f))) + .01) * -1; if not block[cell(me_ + side * 1.2)]: p.move = side; p.press(0, false); return
	p.press(0, not hunted and near_v < mem(i, "nerve") and o.p.z < HOME)
	if hunted and duck_cd[i] <= 0 and rng.randf() < .03: p.tap(2)
	elif near_v < 7 and near_v > 3.5 and bag[i].size() > 1 and duck_cd[i] <= 0 and rng.randf() < .004: p.tap(2)
	for e in ids: if e != i and bag[e] and pl[e].safe <= 0 and pl[e].p.distance_to(o.p) < 1.8 and rng.randf() < .035: o.f = atan2(pl[e].p.x - o.p.x, pl[e].p.z - o.p.z); p.tap(1)

# ---------------------------------------------------------------- picture
func build() -> void:
	lay(); make_figs(); pic = load("res://modules/heist/view.gd").new(); pic.m = self; add_child(pic); pic.start()
func view(dt: float) -> void: show_figs(dt); pic.show_(dt)
