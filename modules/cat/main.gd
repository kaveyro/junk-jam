extends Arena
# One against all: the cat (a new one every round) slaps from above, everybody else steals snacks. All rules here, the picture is in view.gd.
const BIG := 2.1              # a slap reaches this far
const WARN := .34              # the shadow turns dark this long before the paw lands: just enough to run out of it
const SWEEP := 8.0; const SWEEPT := .42; const SWEEPR := 1.35
const HOLES := [Vector3(-13.1, 0, 1.2), Vector3(13.1, 0, 1.2), Vector3(0, 0, 8.1)]
const WORTH := [1, 1, 2, 3]    # button, biscuit, cheese, golden cheese
enum {REST, HOVER, RAISE, DOWN, LIFTS, AIMS, WIPE}
var pts := {}
var turn: Array = []           # order of the cats
var paw: Array = []            # {p: Vector2, st, t, d: Vector2}
var cur := Vector2.ZERO
var act := 0                   # paw that follows the hand
var wipe := 0.0                # cool-down of the swipe
var goods: Array = []          # [number, kind, position]
var load_ := {}                # seat -> kind carried
var flat := {}                 # seat -> seconds left as a pancake
var cup := {}                  # seat -> seconds left under the cup
var cupcd := {}
var num := 0
var stole := {}                # for tests: what mice and cats got
var caught := {}
var pic: Node3D

func secs() -> float: return clampf(112.0 / ids.size(), 14, 28)
func cat() -> int: return K.cat
func bite() -> int: return 4 if ids.size() <= 3 else 3 if ids.size() <= 5 else 2       # what a caught mouse is worth

func setup() -> void:
	phased = true; area = Rect2(-13, -7.2, 26, 15); walls = [Rect2(-6.9, -2.6, 2.2, 2.2), Rect2(4.9, 1.6, 2.2, 2.2)]
	turn = ids.duplicate(); for k in turn.size(): var j := rng.randi_range(k, turn.size() - 1); var x: int = turn[k]; turn[k] = turn[j]; turn[j] = x
	for i in ids: pts[i] = 0; stole[i] = 0; caught[i] = 0
	K = {"r": 0, "of": ids.size(), "cat": turn[0], "ph": "ready"}; new_round()
func new_round() -> void:
	K.cat = turn[K.r]; pl.clear(); goods.clear(); load_.clear(); flat.clear(); cup.clear(); cupcd.clear(); cur = Vector2(0, -1); act = 0; wipe = 2.0
	paw = [{"p": Vector2(-5, -6), "st": REST, "t": 0.0, "d": Vector2.RIGHT}, {"p": Vector2(5, -6), "st": REST, "t": 0.0, "d": Vector2.RIGHT}]
	var k := 0
	for i in ids:
		if i == K.cat: add_pl(i, Vector3(0, 0, -30)); pl[i].on = false; continue
		var h: Vector3 = HOLES[k % 3]; var side := Vector3(0, 0, (k / 3 - .5) * 1.6) if k % 3 < 2 else Vector3((k / 3 - .5) * 1.6, 0, 0); add_pl(i, h * Vector3(.9, 1, .86) + side, atan2(-h.x, -h.z)); cupcd[i] = 0.0; k += 1
	for q in 5 + ids.size(): snack()
	K.ph = "ready"; limit = time + 2.6; put(); if is_inside_tree(): touch(); fx("newcat", [K.cat])

func snack() -> void:
	for q in 30:
		var p := Vector3(rng.randf_range(-10.5, 10.5), 0, rng.randf_range(-5.8, 4.6))
		if walls.any(func(w: Rect2) -> bool: return w.grow(.9).has_point(Vector2(p.x, p.z))) or goods.any(func(g: Array) -> bool: return (g[2] as Vector3).distance_to(p) < 2.0) or HOLES.any(func(h: Vector3) -> bool: return h.distance_to(p) < 3.6): continue
		var r := rng.randf(); num += 1; goods.append([num, 0 if r < .38 else 1 if r < .66 else 2 if r < .93 or goods.any(func(g: Array) -> bool: return g[1] == 3) else 3, p]); return

func tick(dt: float) -> void:
	if K.ph == "ready":
		for i in alive(): pl[i].v = Vector3.ZERO
		cat_hand(dt, false)
		if time >= limit: K.ph = "run"; limit = time + secs(); touch(); snd("go", 1.1)
	elif K.ph == "run":
		cat_hand(dt, true); for i in alive(): mouse(i, pad(i), dt)
		bump(); if goods.size() < 5 + ids.size() and rng.randf() < dt * (.7 + ids.size() * .12): snack()
		if time >= limit: K.ph = "end"; limit = time + 1.5; touch(); snd("whistle"); fx("nap", [])
	elif time >= limit:
		if K.r + 1 >= K.of: over = true
		else: K.r += 1; new_round()
	put()

# ---------------------------------------------------------------- the small ones
func mouse(i: int, p: Pad, dt: float) -> void:
	var o: Dictionary = pl[i]; cupcd[i] = maxf(0, cupcd[i] - dt)
	if flat.has(i):
		flat[i] -= dt; o.v = Vector3.ZERO; o.p.y = 0
		if flat[i] <= 0: flat.erase(i); o.safe = 1.5; o.v.y = 8; o.air = true; snd("pop", 1.2); fx("act", [i, "jump"])
		return
	if cup.has(i):
		cup[i] -= dt; o.v = o.v.move_toward(Vector3.ZERO, dt * 40 * kn("fric")); o.p += o.v * dt
		if cup[i] <= 0 or p.hit[1] or p.hit[0]: cup.erase(i); cupcd[i] = 4.0; snd("pop", 1.5)
		return
	var kind: int = load_.get(i, -1); walk(i, p, dt, 7.0 if kind < 0 else 5.9 - .45 * kind, 55)
	if o.stun > 0: return
	if p.hit[0]: dash(i, 13, 1.3)
	if p.hit[1] and not o.air:
		if cupcd[i] <= 0: cup[i] = 2.4; snd("glass", 1.3)
		else: snd("empty", 1.5)
	if kind < 0:
		for g in goods: if (g[2] as Vector3).distance_to(o.p) < 1.0 + rad() * .4: goods.erase(g); load_[i] = g[1]; o.carry = true; snd("grab", 1.2 - g[1] * .1); break
	else:
		for h: Vector3 in HOLES:
			if h.distance_to(o.p) > 1.75: continue
			load_.erase(i); o.carry = false; pts[i] += WORTH[kind]; stole[i] += WORTH[kind]; fx("in", [i, h, kind]); fx("at", [o.p, "+%d" % WORTH[kind], Game.me.color(i).lightened(.25)]); snd("coin", 1.0 + kind * .1); break

func squash(i: int, dir: Vector3, hard: bool) -> void:
	var o: Dictionary = pl[i]
	if o.safe > 0 or flat.has(i) or o.p.y > 1.6: return
	if cup.has(i):
		cup.erase(i); cupcd[i] = 7.0; o.safe = .9; fx("clonk", [o.p]); snd("clang"); if dir: o.v = dir * 14
		return
	if load_.has(i): num += 1; goods.append([num, load_[i], (o.p + Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * 1.3).clamp(Vector3(-11.5, 0, -6.5), Vector3(11.5, 0, 6.5))]); load_.erase(i); o.carry = false
	var c := cat(); pts[c] += bite(); caught[c] += 1; fx("at", [o.p, "+%d" % bite(), Game.me.color(c).lightened(.25)])
	if hard: flat[i] = 1.7; o.p.y = 0; o.v = Vector3.ZERO; fx("splat", [i, o.p])
	else: push(i, dir * 15 + Vector3.UP * 7, .8); o.safe = 1.6; snd("hit")

# ---------------------------------------------------------------- the big one
func shelter(p: Vector2, r: float) -> Vector2:                   # the holes are under the cupboard, no paw gets there
	for h: Vector3 in HOLES: var q := Vector2(h.x, h.z); if p.distance_to(q) < r + 1.5: p = q + (p - q).normalized() * (r + 1.5) if p != q else p
	return p
func cat_hand(dt: float, on: bool) -> void:
	var p := pad(K.cat); wipe = maxf(0, wipe - dt); cur = (cur + Vector2(p.move.x, p.move.y) * 14.5 * sqrt(kn("speed")) * dt).clamp(Vector2(-12, -6.4), Vector2(12, 7.0)); cur = shelter(cur, BIG)
	for k in 2:
		var w: Dictionary = paw[k]; w.t += dt
		match w.st:
			REST: w.p = (w.p as Vector2).lerp(Vector2(-7 if k == 0 else 7, -6.8), 1 - exp(-5 * dt))
			HOVER: w.p = (w.p as Vector2).lerp(cur, 1 - exp(-22 * dt))
			RAISE:
				if w.t >= WARN / sqrt(kn("speed")): w.st = DOWN; w.t = 0; slam(w.p)
			DOWN: if w.t > .16: w.st = LIFTS; w.t = 0
			LIFTS: if w.t > .2: w.st = REST; w.t = 0
			AIMS:
				if p.move.length() > .3: w.d = p.move.normalized()
				if w.t > .5 / sqrt(kn("speed")): w.st = WIPE; w.t = 0; w.a = w.p; snd("whoosh", .6); fx("shake", [.25])
			WIPE:
				w.p = (w.a + w.d * SWEEP * ease(clampf(w.t / SWEEPT, 0, 1), .7)).clamp(Vector2(-12, -6.5), Vector2(12, 7)); var at := Vector3(w.p.x, 0, w.p.y)
				for i in alive(): if (pl[i].p as Vector3).distance_to(at) < SWEEPR + rad(): squash(i, Vector3(w.d.x, 0, w.d.y), false)
				for g in goods: if (g[2] as Vector3).distance_to(at) < SWEEPR: g[2] = (g[2] + Vector3(w.d.x, 0, w.d.y) * SWEEP / SWEEPT * dt).clamp(Vector3(-11.5, 0, -6.5), Vector3(11.5, 0, 6.5))
				if w.t >= SWEEPT: w.st = LIFTS; w.t = 0
	var a: Dictionary = paw[act]; var b: Dictionary = paw[1 - act]
	if not a.st in [REST, HOVER] and b.st == REST and b.t > .05 and a.st != AIMS and a.st != WIPE: act = 1 - act; a = paw[act]
	if a.st == REST and (on or time > limit - 1.4): a.st = HOVER; a.t = 0
	if on and a.st == HOVER and a.t > .1:
		if p.hit[1] and wipe <= 0:
			a.st = AIMS; a.t = 0; a.p = cur; wipe = 5.0; if p.move.length() < .3: a.d = Vector2(-signf(cur.x + .01), 0)
		elif p.hit[0]: a.st = RAISE; a.t = 0; a.p = cur; snd("tick", .7)
func slam(q: Vector2) -> void:
	var at := Vector3(q.x, 0, q.y); fx("slam", [at]); fx("shake", [.42]); snd("kick", .55)
	for i in alive():
		var d: Vector3 = pl[i].p - at; d.y = 0
		if d.length() < BIG + rad() * .35: squash(i, Vector3.ZERO, true)
		elif d.length() < BIG + 1.5 and pl[i].stun <= 0 and not cup.has(i): pl[i].v += d.normalized() * 5 + Vector3.UP * 3; pl[i].air = true       # the floor shakes

func put() -> void:
	S = {"w": paw.map(func(w: Dictionary) -> Array: return [w.p, w.st, w.t, w.d]), "g": goods, "s": pts, "l": load_, "f": flat.keys(), "u": cup.keys(), "q": cur, "b": wipe, "a": act}; pack()
func rank() -> Array: return rank_by(func(i: int) -> int: return pts[i])
func chip(id: int) -> String: return "%d" % S.s[id] if S.has("s") else ""

# ---------------------------------------------------------------- bots
var mind := {}
func bot(id: int, p: Pad, dt: float) -> void:
	p.press(0, false); p.press(1, false); p.move = Vector2.ZERO
	if not mind.has(id): mind[id] = {"w": 0.0, "t": 0, "e": Vector2.ZERO, "n": 0.0}
	var m: Dictionary = mind[id]; m.w -= dt; m.n -= dt
	if id == K.cat: bot_cat(p, m); return
	if K.ph != "run" or not pl[id].on or flat.has(id) or cup.has(id): return
	var o: Dictionary = pl[id]; var me := Vector2(o.p.x, o.p.z); var to: Vector3 = o.p
	if load_.has(id):
		var bd := INF; for h: Vector3 in HOLES: if h.distance_to(o.p) < bd: bd = h.distance_to(o.p); to = h
	else:
		var bd := INF
		for g in goods: var l: float = (g[2] as Vector3).distance_to(o.p) - WORTH[g[1]] * 1.6 + fposmod(g[0] * 7.3 + id * 3.1, 4.0) - minf(4, (g[2] as Vector3).distance_to(Vector3(cur.x, 0, cur.y))) * .6; if l < bd: bd = l; to = g[2]
	go(id, p, to, .15)
	for w: Rect2 in walls:                                         # round the corner instead of against it
		var c := w.get_center(); var d := c - me; if d.length() < 2.6 and d.normalized().dot(p.move) > .5: p.move = (p.move + d.orthogonal().normalized() * (1.3 if d.orthogonal().dot(p.move) > 0 else -1.3)).normalized()
	for w: Dictionary in paw:                                      # danger from above; sometimes noticed too late
		if not w.st in [RAISE, AIMS, WIPE] or m.n > 0: continue
		var d: Vector2 = me - w.p; var far := BIG + 1.0
		if w.st != RAISE: var u: float = clampf(d.dot(w.d), 0, SWEEP); d -= w.d * u; if d.length() < .1: d = w.d.orthogonal()
		if d.length() < far:
			if w.t < .06 and rng.randf() < .11: m.n = .5; continue
			p.move = d.normalized() if d.length() > .2 else Vector2.RIGHT.rotated(id)
			if rng.randf() < .05: p.tap(0)
			elif cupcd[id] <= 0 and rng.randf() < .035: p.tap(1)
	if m.w <= 0 and rng.randf() < .01: m.w = 1.0; p.tap(0)
func bot_cat(p: Pad, m: Dictionary) -> void:
	var a := alive().filter(func(i: int) -> bool: return not flat.has(i) and pl[i].safe <= .3 and HOLES.all(func(h: Vector3) -> bool: return h.distance_to(pl[i].p) > 2.6)); if a.is_empty(): p.move = -cur * .05; return
	if m.w <= 0 or not m.t in a:
		m.w = rng.randf_range(1.0, 2.2); var bd := INF; m.e = Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * .7
		for i in a: var l: float = Vector2(pl[i].p.x, pl[i].p.z).distance_to(cur) - (4.0 if load_.has(i) else 0.0) + rng.randf() * 4; if l < bd: bd = l; m.t = i
	var o: Dictionary = pl[m.t]; var q: Vector3 = o.p + o.v * .38; var d: Vector2 = Vector2(q.x, q.z) + m.e - cur; p.move = (d * .5).limit_length(1)
	if d.length() < 1.0 and rng.randf() < .14:
		if wipe <= 0 and rng.randf() < .3: p.tap(1); p.move = Vector2(o.v.x, o.v.z).normalized()
		else: p.tap(0); m.w = minf(m.w, .3)

# ---------------------------------------------------------------- picture
func build() -> void: pic = load("res://modules/cat/view.gd").new(); pic.m = self; add_child(pic); pic.start()
func view(dt: float) -> void: show_figs(dt); pic.show_all(dt)
func on_key(_n: String) -> void: if pic: pic.keyed()
func on_fx(n: String, a: Array) -> void: super(n, a); if pic: pic.effect(n, a)
