extends Module
# Build an obstacle course together, then run it: x to the right, y up. Phases (K.ph): pick -> place -> ready -> run -> score.
# Things that move on their own (boot, lift, toast) are worked out from the clock, so they cost nothing on the line. Objects are in things.gd, the picture in view.gd.
const D := preload("res://modules/traps/things.gd")
# --- feel: full speed after six ticks, a jump is 3.1 high and 6 wide, let go early for a small hop, walls can be jumped off
const RUN := 7.4; const GROUND := 78.0; const AIR := 46.0; const GRAV := 36.0; const JUMP := 15.0; const FALL := 19.0
const COYOTE := .1; const BUFFER := .13
const LOW := -6.6                              # below that you are gone
const X := 13; const Y0 := -4; const Y1 := 8   # cells that can be built on
enum {ON = 1, GROUND_ = 2, OUT = 4, DONE = 8, WALL = 16}
var pl := {}
var hand := {}                 # seat -> {p, v, k, r, st, ok}: st 0 empty, 1 carries, 2 done
var bots := {}
var pts := {}
var kos := {}                  # how often own things got somebody
var fins := {}
var way_ := {}                 # how far everybody came, breaks ties
var got := {}                  # this round: seat -> [finish, first, traps, solo]
var order: Array = []          # finished, in this order
var snap := {}                 # mousetraps that have gone off
var crumb := {}                # biscuit -> when somebody stepped on it
var pt := 0.0
var num := 0
var hurry := false
var log_ := []                 # for tests: [round, in the goal, seconds, objects, reasons]
var why_ := {}
# --- the course, worked out from K on every computer
var sol := {}                  # column -> [[x0, x1, y0, y1, kind, number, owner], ...]
var haz := {}                  # column -> [[kind, middle, number, owner, turn, reach], ...]
var wind: Array = []           # [Rect2, direction, owner]
var used := {}
var _g := 1.0; var _s := 1.0; var _f := 1.0; var _r := .34; var _h := 1.2
var pic: Node3D
var figs := {}

func rounds() -> int: return 5 if ids.size() <= 4 else 4
func base() -> Array: return D.MAPS[K.m]
func start_at(k: int) -> Vector2: return Vector2(-12.3 + (k * 2.9 / maxi(1, ids.size() - 1)), base()[0][2])

func setup() -> void:
	phased = true; feel(); K = {"m": rng.randi() % D.MAPS.size(), "r": 1, "of": rounds(), "ph": "pick", "obj": [], "box": [], "got": {}, "pts": pts, "gain": {}, "all": false}
	for i in ids: pts[i] = 0; kos[i] = 0; fins[i] = 0
	course(); for k in 2: attic([D.PLANK, D.PINS, D.BOOKS, D.SAW][rng.randi() % 4])
	new_round()
func feel() -> void: _g = kn("grav"); _s = kn("speed"); _f = kn("fric"); _r = .34 * kn("size"); _h = 1.2 * kn("size")

func phase(s: String, secs: float) -> void: K.ph = s; pt = 0; limit = time + secs; if is_inside_tree(): touch()
func new_round() -> void:
	K.box = []; K.got = {}; K.gain = {}; snap.clear(); crumb.clear(); order.clear(); hurry = false; bots.clear()
	var bag := []
	for k: int in D.T: if k != D.CRACKER: for q in D.T[k].q: bag.append(k)
	for q in ids.size() + 2: K.box.append(bag.pop_at(rng.randi() % bag.size()))
	if K.box.all(func(k: int) -> bool: return not k in [D.PLANK, D.BOOKS, D.JAM, D.SOAP, D.LIFT, D.BISCUIT]): K.box[0] = D.PLANK
	if K.r >= 3: K.box[rng.randi() % K.box.size()] = D.CRACKER
	for k in ids.size():
		var i: int = ids[k]; hand[i] = {"p": Vector2((k - (ids.size() - 1) / 2.0) * 2.4, -2.6), "v": Vector2.ZERO, "k": -1, "r": 0, "st": 0, "ok": true}
		pl[i] = {"p": start_at(k), "v": Vector2.ZERO, "f": 1.0, "g": true, "gk": -1, "gn": -1, "coy": 0.0, "jb": 0.0, "hop": false, "wt": 0.0, "wd": 0.0, "lock": 0.0, "kick": 0.0, "by": 0, "byt": -9.0, "st": ON, "ev": 0, "far": -99.0}
	if way.is_empty(): plan_start()
	phase("pick", 9.0); put()

static func slot(k: int, n: int) -> Vector2:                    # where the things lie in the box
	var c := ceili(n / 2.0) if n > 5 else n; var row := k / c; var here := c if row == 0 else n - c
	return Vector2((k % c - (here - 1) / 2.0) * 3.5, (4.4 if row == 0 else 1.3) if n > 5 else 2.9)

# ---------------------------------------------------------------- course
func course() -> void:
	sol.clear(); haz.clear(); wind.clear(); used.clear()
	for b: Array in base():
		solid(b[0], b[1], -30, b[2], -1, -1, 0)
		for x in range(b[0], b[1]): for y in range(Y0, b[2]): used[Vector2i(x, y)] = 1
	for o: Array in K.obj:
		var s := D.size(o[1], o[4]); var m := D.mid(o); var x: float = o[2]; var y: float = o[3]
		for q in s.x: for w in s.y: used[Vector2i(o[2] + q, o[3] + w)] = 1
		match o[1]:
			D.PLANK:
				if o[4] % 2: solid(m.x - .25, m.x + .25, y, y + 3, o[1], o[0], o[5])
				else: solid(x, x + 3, y + .5, y + 1, o[1], o[0], o[5])
			D.BOOKS: solid(x, x + 2, y, y + 2, o[1], o[0], o[5])
			D.SPRING: solid(x + .02, x + .98, y, y + .82, o[1], o[0], o[5])
			D.JAM, D.SOAP, D.LIFT, D.BISCUIT: solid(x, x + s.x, y + .5, y + 1, o[1], o[0], o[5])
			D.FAN:
				solid(x + .04, x + .96, y + .02, y + .98, o[1], o[0], o[5]); var d: Vector2 = D.DIRS[o[4]]; var a := m + d * .5; var b := m + d * 6.0; var side := Vector2(absf(d.y), absf(d.x)) * .85
				wind.append([Rect2(a.min(b) - side, (a.max(b) + side) - (a.min(b) - side)), d, o[5]])
			D.TOASTER: solid(x + .04, x + .96, y + .02, y + .98, o[1], o[0], o[5])
			D.TRAP: solid(x + .02, x + .98, y, y + .2, o[1], o[0], o[5])
	for o: Array in K.obj:
		var m := D.mid(o)
		match o[1]:
			D.SAW: danger(m.x - 1, m.x + 1, [o[1], m, o[0], o[5], 0, .86])
			D.PINS: danger(m.x - 1, m.x + 1, [o[1], m, o[0], o[5], 0, .42])
			D.TRAP: danger(m.x - 1, m.x + 1, [o[1], m, o[0], o[5], 0, .4])
			D.BOOT: danger(m.x - 3.6, m.x + 3.6, [o[1], m, o[0], o[5], 0, .55])
			D.TOASTER: var far := reach(m, -1.0 if o[4] % 2 else 1.0); danger(minf(m.x, m.x + far), maxf(m.x, m.x + far), [o[1], m, o[0], o[5], o[4], far])
func solid(x0: float, x1: float, y0: float, y1: float, k: int, n: int, own: int) -> void:
	var a := [x0, x1, y0, y1, k, n, own]; for c in range(floori(x0 - .8), floori(x1 + .8) + 1): sol.get_or_add(c, []).append(a)
func danger(x0: float, x1: float, a: Array) -> void: for c in range(floori(x0 - .9), floori(x1 + .9) + 1): haz.get_or_add(c, []).append(a)
func reach(m: Vector2, d: float) -> float:                       # how far a slice of toast flies
	for k in range(1, 40):
		var x := m.x + d * (.5 + k * .5); if absf(x) > 9: return x - m.x                  # start and finish are safe
		for s: Array in sol.get(floori(x), []): if s[4] != D.LIFT and x > s[0] and x < s[1] and m.y > s[2] - .1 and m.y < s[3] + .1: return x - m.x
	return d * 20

func fits(k: int, cx: int, cy: int, r: int) -> bool:
	var s := D.size(k, r); var b := base(); if cx < -X or cx + s.x > X or cy < Y0 or cy + s.y > Y1: return false
	for q in s.x: for w in s.y:
		var c := Vector2i(cx + q, cy + w); if used.has(c) and (k != D.CRACKER or c.y < 0 and c.x < -9): return false
		if c.x < -8 and c.y >= b[0][2] - 1 and c.y < b[0][2] + 4 or c.x >= 8 and c.y >= b[-1][2] - 1 and c.y < b[-1][2] + 4: return false       # start and finish stay free
	return true
func cell(k: int, p: Vector2, r: int) -> Vector2i: var s := D.size(k, r); return Vector2i(roundi(p.x - s.x / 2.0), roundi(p.y - s.y / 2.0))
func add_obj(k: int, c: Vector2i, r: int, own: int) -> void: num += 1; K.obj.append([num, k, c.x, c.y, r, own]); course(); fx("placed", [num, own])
func attic(k: int) -> void:                                      # the attic joins in when there are few players
	for q in 60:
		var r: int = rng.randi() % int(D.T[k].r); var c := Vector2i(rng.randi_range(-8, 6), rng.randi_range(-2, 5))
		if fits(k, c.x, c.y, r): num += 1; K.obj.append([num, k, c.x, c.y, r, 0]); course(); return

# ---------------------------------------------------------------- run of the game
func tick(dt: float) -> void:
	pt += dt
	match K.ph:
		"pick": pick(dt)
		"place": place(dt)
		"ready":
			if plan_on: plan_tick(26)
			for i in ids: move(i, pad(i), dt, true)
			if not plan_on and pt > 2.0 or pt > 10:
				phase("run", 24.0); snd("go", 1.2); fx("say", [["Run!", "Lauft!"], UI.GOLD])
		"run": run(dt)
		"score":
			if time >= limit:
				if K.r >= K.of: over = true
				else: K.r += 1; new_round(); if K.r == K.of: fx("say", [["Last round: double points!", "Letzte Runde: doppelte Punkte!"], UI.GOLD])
	put()

func hands(dt: float) -> void:
	for i in ids:
		var h: Dictionary = hand[i]; if h.st == 2: continue
		h.v = (h.v as Vector2).lerp(Vector2(pad(i).move.x, -pad(i).move.y) * 12.5, 1 - exp(-14 * dt)); h.p = (h.p + h.v * dt).clamp(Vector2(-12.7, -3.9), Vector2(12.7, 7.9))

func pick(dt: float) -> void:
	hands(dt); if plan_on: plan_tick(6)
	for i in ids:
		var h: Dictionary = hand[i]
		if h.st == 0 and pad(i).hit[0]:
			var b := -1; var bd := 1.75
			for k in K.box.size(): if not K.got.has(k): var l: float = slot(k, K.box.size()).distance_to(h.p); if l < bd: bd = l; b = k
			if b >= 0: grab(i, b)
			else: snd("empty", 1.5)
	if time >= limit: for i in ids: if hand[i].st == 0: for k in K.box.size(): if not K.got.has(k): grab(i, k); break
	if ids.all(func(i: int) -> bool: return hand[i].st > 0) and (pt > 1.0):
		if not ending: ending = true; limit = minf(limit, time + .7)
		if time >= limit: ending = false; start_place()
var ending := false
func grab(i: int, k: int) -> void: K.got[k] = i; hand[i].k = K.box[k]; hand[i].st = 1; snd("grab", 1.0 + rng.randf() * .3); fx("at3", [slot(k, K.box.size()), D.T[K.box[k]].n, Game.me.color(i).lightened(.2)]); touch()

func start_place() -> void:
	for q in maxi(0, 4 - ids.size()): attic([D.PINS, D.SAW, D.PLANK, D.BOOT, D.TOASTER, D.SPRING, D.TRAP, D.BISCUIT, D.FAN][rng.randi() % 9])
	for k in ids.size(): var h: Dictionary = hand[ids[k]]; h.st = 1; h.p = Vector2(lerpf(-6, 6, (k + .5) / ids.size()), 3.5 if k % 2 else 5.5); h.v = Vector2.ZERO
	old_num = num; phase("place", 15.0)
func place(dt: float) -> void:
	hands(dt)
	for i in ids:
		var h: Dictionary = hand[i]; if h.st == 2: continue
		if pad(i).hit[1] and D.T[h.k].r > 1: h.r = (h.r + 1) % int(D.T[h.k].r); snd("tick", 1.4)
		var c := cell(h.k, h.p, h.r); h.ok = fits(h.k, c.x, c.y, h.r)
		if pad(i).hit[0]:
			if h.ok: h.st = 2; add_obj(h.k, c, h.r, i); snd("wood", .9 + rng.randf() * .3); touch()
			else: snd("wrong", 1.2)
	if time >= limit:
		for i in ids:
			var h: Dictionary = hand[i]; if h.st == 2: continue
			h.st = 2
			for q in 80:                                         # time is up: drop it at the nearest free place
				var c := cell(h.k, h.p + Vector2.from_angle(q * 2.4) * q * .09, h.r); if fits(h.k, c.x, c.y, h.r): add_obj(h.k, c, h.r, i); break
	if ids.all(func(i: int) -> bool: return hand[i].st == 2):
		if not ending: ending = true; limit = minf(limit, time + .6)
		if time >= limit:
			ending = false; tries = 0
			for o: Array in K.obj.duplicate():
				if o[1] != D.CRACKER: continue
				var m := D.mid(o); fx("boom", [Vector3(m.x, m.y, .5), 2.6])
				K.obj = K.obj.filter(func(q: Array) -> bool: return q != o and (q[1] == D.CRACKER or near_obj(q, m) > 1.45))
			course(); plan_start(); phase("ready", 24.0)
static func near_obj(o: Array, m: Vector2) -> float: var s := D.size(o[1], o[4]); var a := Vector2(o[2], o[3]); return m.distance_to(m.clamp(a, a + Vector2(s)))

func run(dt: float) -> void:
	for n: int in crumb.keys(): if time - crumb[n] > CR_ALL: crumb.erase(n)
	for i in ids: move(i, pad(i), dt, false)
	var rest := ids.filter(func(i: int) -> bool: return pl[i].st & ON)
	if order and rest and not hurry and limit > time + 9: hurry = true; limit = time + 9
	if rest.is_empty() or time >= limit:
		for i in rest: pl[i].st = OUT; fx("late", [i])
		score()
const CR_ALL := D.CRUMB + D.BACK

func move(i: int, p: Pad, dt: float, wait: bool) -> void:
	var o: Dictionary = pl[i]; if not o.st & ON: return
	var hit := phys(o, 0.0 if wait else p.move.x, p.down(0) and not wait, p.hit[0] and not wait, dt, time, 0)
	if o.ev:                                                       # what happened in this step, for ears and eyes
		if o.ev & 1: fx("act", [i, "jump"]); snd("jump", 1.1)
		if o.ev & 2: fx("spring", [o.gn, i]); snd("boing")
		if o.ev & 4: fx("act", [i, "hurt"]); snd("kick", .8); fx("shake", [.2])
		if o.ev & 8: fx("act", [i, "land"])
		if o.ev & 16: snd("crack", 1.3)
	o.far = maxf(o.far, o.p.x)
	if hit: out(i, hit)
	elif o.g and o.p.x > 10.2 and o.p.y >= base()[-1][2] - .1:
		o.st = DONE; order.append(i); fins[i] += 1; snd("yay"); snd("ding", 1.0 + order.size() * .1); fx("burst", [Vector3(o.p.x, o.p.y + 1, 0), Game.me.color(i), 16]); fx("at", [Vector3(o.p.x, o.p.y + .6, 1), ["1st!", "1.!"] if order.size() == 1 else ["In!", "Drin!"], Game.me.color(i).lightened(.3)])

func out(i: int, why: int) -> void:                                 # why: number of the object, or -1 for a fall
	var o: Dictionary = pl[i]; o.st = OUT; var by := 0; var at := Vector3(o.p.x, maxf(o.p.y, -4.8) + .6, .6); var k := -1
	if why > 0:
		for q: Array in K.obj: if q[0] == why: by = q[5]; k = q[1]
		if k == D.TRAP: snap[why] = 1
	elif time - o.byt < 2.6: by = o.by
	why_[k] = why_.get(k, 0) + 1; fx("ko", [i, k, o.p, o.v]); fx("shake", [.35])
	if by and by != i: kos[by] += 1; got_(by)[2] += 1; snd("coin"); fx("at", [at, [Game.me.nm(by) + " +1", Game.me.nm(by) + " +1"], Game.me.color(by).lightened(.25)])
func got_(i: int) -> Array: return K.gain.get_or_add(i, [0, 0, 0, 0])

func score() -> void:
	var easy := order.size() == ids.size(); var mul := 2 if K.r == K.of else 1
	log_.append([K.m, K.r, order.size(), roundi(pt), K.obj.size(), why_, tries, open]); why_ = {}
	if easy: K.gain = {}
	for i in ids: got_(i)
	if not easy:
		for i in order: got_(i)[0] = 3
		if order: got_(order[0])[1] = 1
		if order.size() == 1 and ids.size() > 2: got_(order[0])[3] = 1
		if not order:                                               # nobody in: whoever came furthest gets a little
			var b: int = ids[0]; for i in ids: if pl[i].far > pl[b].far: b = i
			got_(b)[1] = 1
	for i in ids: way_[i] = way_.get(i, 0.0) + pl[i].far; for q in 4: K.gain[i][q] *= mul
	for i in ids: pts[i] += K.gain[i][0] + K.gain[i][1] + K.gain[i][2] + K.gain[i][3]
	K.easy = easy; K.none = order.is_empty(); snd("aww" if easy or not order else "win"); phase("score", 5.0)

func put() -> void:
	S = {"p": {}, "h": {}, "s": snap.keys(), "c": crumb}
	if K.ph in ["pick", "place"]: for i in ids: var h: Dictionary = hand[i]; S.h[i] = [h.p, h.k, h.r, h.st, int(h.ok)]
	for i in ids: var o: Dictionary = pl[i]; S.p[i] = [o.p, o.v, o.st | (GROUND_ if o.g else 0) | (WALL if o.wt > .05 and not o.g and o.v.y < 0 else 0), int(o.f)]

# ---------------------------------------------------------------- one body, one step. how: 0 real, 1 a bot looks ahead, 2 route planning (nothing moves)
func phys(o: Dictionary, mx: float, down: bool, hit: bool, dt: float, t: float, how: int) -> int:
	var p: Vector2 = o.p; var v: Vector2 = o.v; var ev := 0; var gk: int = o.gk
	o.coy -= dt; o.jb -= dt; o.lock -= dt; o.wt -= dt; o.kick -= dt
	if hit: o.jb = BUFFER
	if absf(mx) > .25: o.f = signf(mx)
	if o.g and gk == D.LIFT and how < 2: p.y += D.lift(o.gn, t) - D.lift(o.gn, t - dt)
	# jump
	if o.jb > 0:
		if o.g or o.coy > 0: v.y = JUMP * lerpf(1, sqrt(_g), .6) * (.72 if gk == D.JAM else 1.0); o.g = false; o.coy = 0; o.jb = 0; o.hop = true; ev |= 1
		elif o.wt > 0: v = Vector2(-o.wd * 8.4 * sqrt(_s), JUMP * .95 * lerpf(1, sqrt(_g), .6)); o.lock = .17; o.wt = 0; o.jb = 0; o.hop = true; o.f = -o.wd; ev |= 1
	if o.hop and not down and v.y > 5: v.y *= .55; o.hop = false
	if v.y <= 5: o.hop = false
	# speed
	var want := mx * RUN * _s; var acc := AIR * lerpf(1, _f, .4); var up := 0.0
	if o.g: acc = GROUND * _f
	if o.g and gk == D.JAM: want *= .42
	if o.g and gk == D.SOAP: acc = 9.0; want *= 1.25
	if o.lock > 0: acc = 7.0
	for w: Array in wind:
		if absf(p.x) > 9 or not (w[0] as Rect2).has_point(p + Vector2(0, _h * .5)): continue
		var d: Vector2 = w[1]; want += d.x * 5.6; up += d.y; if w[2]: o.by = w[2]; o.byt = t
		if o.g and d.x != 0: acc = maxf(acc, 30)
	v.x = move_toward(v.x, want, acc * dt)
	if up > 0: v.y = minf(v.y + 62 * dt, maxf(v.y, 8.5)); if o.g: o.g = false; p.y += .02
	v.y = maxf(v.y - (GRAV * _g + maxf(0, -up) * 25) * dt, -FALL * lerpf(1, _g, .4))
	if o.wt > .05 and v.y < -3.2 and absf(mx) > .3 and signf(mx) == o.wd: v.y = -3.2
	# sideways
	var c: Array = sol.get(floori(p.x), []); p.x = clampf(p.x + v.x * dt, -X + _r, X - _r)
	for s: Array in c:
		if p.x + _r <= s[0] or p.x - _r >= s[1]: continue
		var y0: float = s[2]; var y1: float = s[3]; var k: int = s[4]
		if k == D.LIFT: if how == 2: continue
		if k == D.LIFT: var l := D.lift(s[5], t); y0 += l; y1 += l
		if p.y >= y1 - .14 or p.y + _h <= y0 + .02 or k == D.BISCUIT and gone(s[5], t, how): continue
		var left: float = p.x + _r - s[0]; var right: float = s[1] - p.x + _r
		if minf(left, right) > .6: continue                         # inside: leave it to the vertical step
		if left < right: p.x = s[0] - _r; o.wd = 1.0
		else: p.x = s[1] + _r; o.wd = -1.0
		if v.x * o.wd > 0: v.x = 0.0
		if not o.g: o.wt = .1
	# up and down
	var was: bool = o.g; var fast := v.y; p.y += v.y * dt; o.g = false
	for s: Array in c:
		if p.x + _r * .8 <= s[0] or p.x - _r * .8 >= s[1]: continue
		var y0: float = s[2]; var y1: float = s[3]; var k: int = s[4]
		if k == D.LIFT: if how == 2: continue
		if k == D.LIFT: var l := D.lift(s[5], t); y0 += l; y1 += l
		if p.y > y1 + .001 or p.y + _h <= y0 or k == D.BISCUIT and gone(s[5], t, how): continue
		if y1 - p.y < p.y + _h - y0:
			if v.y > 0 and k != D.LIFT: continue
			p.y = y1
			if k == D.SPRING: v.y = 21.5 * lerpf(1, sqrt(_g), .6); o.hop = false; o.gn = s[5]; o.by = s[6]; o.byt = t; ev |= 2; continue
			v.y = 0; o.g = true; o.gk = k; o.gn = s[5]; o.coy = COYOTE
			if k in [D.SOAP, D.JAM, D.BISCUIT] and s[6]: o.by = s[6]; o.byt = t
			if k == D.BISCUIT and how == 0 and not crumb.has(s[5]): crumb[s[5]] = t; ev |= 16
			elif k == D.LIFT: p.y = y1
		else: p.y = y0 - _h; v.y = minf(v.y, 0)
	if o.g and not was and fast < -7: ev |= 8
	# danger
	var ko := 0; var m := p + Vector2(0, _h * .5); var bx := Vector2(_r * .8, _h * .42)
	for a: Array in haz.get(floori(p.x), []):
		var q: Vector2 = a[1]
		match a[0]:
			D.SAW, D.PINS: if q.distance_to(q.clamp(m - bx, m + bx)) < a[5]: ko = a[2]
			D.TRAP: if absf(p.x - q.x) < _r + .22 and p.y < q.y and p.y > q.y - .55 and (how == 2 or not snap.has(a[2])): ko = a[2]
			D.BOOT:
				if how == 2 or o.kick > 0 or absf(p.x) > 9: continue
				var b := D.boot(q, a[2], t)
				if b.distance_to(b.clamp(m - bx, m + bx)) < a[5]:
					var d := (b - D.boot(q, a[2], t - .02)) / .02; var sx := signf(d.x) if absf(d.x) > .5 else signf(p.x - b.x); v = Vector2(sx * (8 + absf(d.x) * .9), 9.5); o.kick = .6; o.lock = .5; o.g = false; o.hop = false; o.by = a[3]; o.byt = t; ev |= 4
			D.TOASTER:
				if how == 2: continue
				var w := D.toast(a[2], t); var far: float = a[5]; if w < .4 or w > absf(far): continue
				var b := q + Vector2(w * signf(far), 0); if b.distance_to(b.clamp(m - bx, m + bx)) < .3: ko = a[2]
	o.p = p; o.v = v; o.ev = ev
	return -1 if p.y < LOW else ko
func gone(n: int, t: float, how: int) -> bool: return how < 2 and crumb.has(n) and t - crumb[n] > D.CRUMB and t - crumb[n] < CR_ALL

# ---------------------------------------------------------------- the attic checks the course: every place one can stand on, every jump from there
const ACTS := [[1, 9, 0], [-1, 9, 0], [1, 99, 30], [1, 99, 11], [1, 99, 4], [-1, 99, 30], [-1, 99, 11], [1, 16, 30], [1, 24, 30], [-1, 16, 30], [1, 10, 14], [-1, 24, 30], [0, 0, 30], [1, 30, 0], [-1, 30, 0], [1, 99, 30, 5], [1, 99, 30, 10], [-1, 99, 30, 6], [1, 22, 30, 5], [-1, 40, 30, 10], [1, 40, 30, 14]]      # direction, ticks to steer, ticks to hold jump, run-up
var nodes := {}                # place -> [body, best cost, action, next place]
var todo: Array = []
var edges: Array = []          # [from, action, to, cost, highest point]
var plan_on := false
var way: Array = []            # points of the best route, bots build around it
var goal := Vector2i(999, 0)
var tries := 0
var old_num := 0
var pi := 0
static func key(p: Vector2) -> Vector2i: return Vector2i(roundi(p.x * 1.25), roundi(p.y * 2))
func plan_start() -> void:
	nodes.clear(); todo.clear(); edges.clear(); plan_on = true; pi = 0; var b: Dictionary = pl[ids[0]].duplicate(); b.p = Vector2(-10.5, base()[0][2]); b.v = Vector2.ZERO; b.g = true; b.gk = -1
	nodes[key(b.p)] = [b, INF, -1, key(b.p)]; todo.append([key(b.p), 0])
func plan_tick(n: int) -> void:
	for q in n:
		if pi >= todo.size() or edges.size() > 2600: plan_end(); return
		var a: Array = todo[pi]; var r := try_act(nodes[a[0]][0], a[1], 0.0, 2)
		if r and r[0] != a[0]:
			edges.append([a[0], a[1], r[0], r[1], r[2]])
			if r[0] != goal and not nodes.has(r[0]): nodes[r[0]] = [r[3], INF, -1, goal]; todo.append([r[0], 0])
		a[1] += 1; if a[1] >= ACTS.size(): pi += 1
func try_act(from: Dictionary, a: int, t: float, how: int) -> Array:      # [place it ends on, ticks, highest point, body] or nothing
	var o := from.duplicate(); var c: Array = ACTS[a]; var top: Vector2 = o.p; var air := false; var r: int = c[3] if c.size() > 3 else 0
	for k in 130:
		if phys(o, c[0] if k < c[1] and not (air and o.g) else 0.0, k >= r and k < r + c[2], k == r and c[2] > 0, 1 / 60.0, t + k / 60.0, how): return []
		if o.p.y > top.y: top = o.p
		if not o.g: air = true
		if not o.g or k < 4 + r or k < c[1] and not air or absf(o.v.x) > 1.2 and k < 125: continue
		if o.p.x > 9 and o.p.y >= base()[-1][2] - .1: return [goal, k, top, o]
		return [key(o.p), k, top, o]
	return []
func plan_end() -> void:
	plan_on = false; var more := true; var cost := {goal: 0.0}
	while more:
		more = false
		for e: Array in edges:
			if not cost.has(e[2]): continue
			var c: float = cost[e[2]] + e[3] + 9; if c < cost.get(e[0], INF) - .01: cost[e[0]] = c; nodes[e[0]][1] = c; nodes[e[0]][2] = e[1]; nodes[e[0]][3] = e[2]; more = true
	var at: Vector2i = todo[0][0]; var ok: bool = nodes[at][1] < INF; var old_way := way; way = []
	if not ok and K.ph == "pick" and K.obj: K.obj = []; course(); touch(); plan_start(); return
	if not ok and K.ph == "ready" and tries < 8:                   # nobody could ever get through: something has to go
		tries += 1; var fresh: Array = K.obj.filter(func(o: Array) -> bool: return o[0] > old_num)          # without the new things it worked last time
		if fresh.is_empty(): fresh = K.obj.duplicate()
		fresh.sort_custom(func(a: Array, b: Array) -> bool: return in_way(a, old_way) < in_way(b, old_way))
		for b: Array in fresh.slice(0, 1 if tries < 3 else ceili(fresh.size() / 2.0)): K.obj.erase(b); fx("mouse", [D.mid(b), b[1]])
		if fresh:
			course(); snd("squeak"); touch(); plan_start(); return
	for q in 40:
		way.append(nodes[at][0].p); if at == goal or nodes[at][2] < 0: break
		for e: Array in edges: if e[0] == at and e[1] == nodes[at][2]: way.append(e[4]); break
		at = nodes[at][3]; if at == goal: break
	open = ok; cost_of = cost
func in_way(o: Array, w: Array) -> float:
	var bd := 3.0 if o[1] in [D.LIFT, D.SPRING, D.TOASTER, D.BOOT] else 0.0; var best := INF
	for q: Vector2 in w: best = minf(best, near_obj(o, q + Vector2(0, .6)))
	return best + bd
var open := true
var cost_of := {}

# ---------------------------------------------------------------- bots
func bot(i: int, p: Pad, dt: float) -> void:
	if not bots.has(i): bots[i] = {"w": rng.randf_range(.5, 1.8), "to": null, "a": -1, "k": 0, "sick": 0.0, "id": -1, "blind": false}
	var b: Dictionary = bots[i]; b.w -= dt; p.press(0, false); p.move = Vector2.ZERO
	match K.ph:
		"pick":
			var h: Dictionary = hand[i]; if h.st > 0 or b.w > 0: return
			if b.id < 0 or K.got.has(b.id): var fr := range(K.box.size()).filter(func(k: int) -> bool: return not K.got.has(k)); b.id = fr[rng.randi() % fr.size()]; b.w = rng.randf_range(.1, .4)
			steer(p, slot(b.id, K.box.size()) + Vector2(sin(i * 3.0), cos(i * 5.0)) * .4, h, b)
		"place":
			var h: Dictionary = hand[i]; if h.st == 2: return
			if b.to == null: b.to = spot(h); b.w = rng.randf_range(.3, 1.5)
			if b.w > 0: return
			if b.to is Array and h.r != b.to[1]: p.tap(1); b.w = .22; return
			var c: Vector2i = b.to[0]; if not fits(h.k, c.x, c.y, b.to[1]): b.to = spot(h); return
			steer(p, Vector2(c) + Vector2(D.size(h.k, b.to[1])) / 2.0, h, b, .2)
		"run": runner(i, p, b, dt)
func steer(p: Pad, to: Vector2, h: Dictionary, b: Dictionary, near := .5) -> void:
	var d: Vector2 = to - h.p; if d.length() > near: p.move = Vector2(d.x, -d.y).normalized() * clampf(d.length() * .45, .12, 1)
	elif h.v.length() < 2: p.tap(0); b.w = .35
func spot(h: Dictionary) -> Array:                                  # somewhere on the route, where it hurts
	var w: Array = way if way.size() > 2 else [Vector2(-6, 2), Vector2(0, 2), Vector2(6, 3)]
	for q in 70:
		var a: Vector2 = w[rng.randi_range(1, w.size() - 1)]; var r: int = rng.randi() % int(D.T[h.k].r)
		match h.k:
			D.SAW: a += Vector2(rng.randf_range(-1, 1), rng.randf_range(-1.6, 1.8))
			D.PINS, D.TRAP: a += Vector2(rng.randf_range(-1.5, 1.5), .5)
			D.BOOT: a += Vector2(rng.randf_range(-1.5, 1.5), 3.6)
			D.TOASTER: a += Vector2((-5.0 if r == 0 else 5.0) + rng.randf_range(-2, 2), .5)
			D.FAN: a += Vector2(-D.DIRS[r].x * 2.5, -D.DIRS[r].y * 2.5)
			D.CRACKER: if K.obj: a = D.mid(K.obj[rng.randi() % K.obj.size()])
			_: a += Vector2(rng.randf_range(-2, 2), rng.randf_range(-2.5, .5))
		if q > 25: a += Vector2(rng.randf_range(-3, 3), rng.randf_range(-3, 3))
		var c := cell(h.k, a, r); if fits(h.k, c.x, c.y, r): return [c, r]
	return [cell(h.k, h.p, h.r), h.r]

func runner(i: int, p: Pad, b: Dictionary, dt: float) -> void:
	var o: Dictionary = pl[i]; if not o.st & ON: return
	if b.a >= 0:                                                    # in the middle of a jump: play it back
		var c: Array = ACTS[b.a]; var r: int = c[3] if c.size() > 3 else 0
		if not o.g: b.air = true
		if b.k > 4 + r and o.g and (b.air or b.k >= c[1]) or o.lock > .3: b.a = -1; b.w = rng.randf_range(.06, .26); b.blind = rng.randf() < .05; return
		p.move.x = c[0] if b.k < c[1] + b.off else 0.0; p.press(0, b.k >= r and b.k < r + c[2]); b.k += 1; return
	if not o.g:                                                     # thrown off course: steer back to something solid
		var best := Vector2(99, 99); for n: Vector2i in nodes: var q: Vector2 = nodes[n][0].p; if q.y < o.p.y + .3 and q.distance_to(o.p) < best.distance_to(o.p): best = q
		p.move.x = clampf((best.x - o.p.x) * 1.5, -1, 1); if o.wt > 0 and rng.randf() < .2: p.tap(0)
		return
	if o.p.x > 9 and o.p.y >= base()[-1][2] - .1: p.move.x = 1; return
	if b.w > 0: return
	var here := key(o.p); var my: float = cost_of.get(here, INF); b.sick += dt
	if my == INF or not nodes.has(here):
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(2, 0), Vector2i(-2, 0), Vector2i(3, 0), Vector2i(-3, 0)]:
			if cost_of.has(here + d) and nodes.has(here + d): here += d; my = cost_of[here] + 12; break
	var a: int = nodes[here][2] if nodes.has(here) and nodes[here][2] >= 0 and rng.randf() < .7 else rng.randi() % ACTS.size()
	var r := try_act(o, a, time + 1 / 60.0, 1)
	var good: bool = r and (r[0] == goal or cost_of.get(r[0], INF) < my - 1)
	var plan: bool = nodes.has(here) and nodes[here][2] == a
	if good or b.sick > 3.5 and r and plan or b.sick > 6 or b.blind and plan:
		b.a = a; b.k = 0; b.air = false; b.sick = 0.0; b.off = rng.randi_range(-7, 5) if rng.randf() < .06 else 0; runner(i, p, b, dt)
	else: b.w = .03

func rank() -> Array: return rank_by(func(i: int) -> float: return pts[i] + kos[i] * .01 + fins[i] * .02 + way_.get(i, 0.0) * .00001)
func chip(i: int) -> String: return str(K.pts.get(i, 0)) if K.has("pts") else ""

func build() -> void: feel(); course(); pic = load("res://modules/traps/view.gd").new(); pic.m = self; add_child(pic); pic.start()
func view(dt: float) -> void: pic.show_all(dt)
func on_key(_n: String) -> void: if pic: feel(); course(); pic.keyed()
func on_fx(n: String, a: Array) -> void: if pic: pic.effect(n, a)
