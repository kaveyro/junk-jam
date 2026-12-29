extends Module
# Artillery from the side without waiting: aim (6 s) -> everything flies -> a short calm -> aim ... The cocoa rises from volley four on.
# The ground is in soil.gd (bites in S.o), the picture in view.gd.
const Soil := preload("res://modules/mudfight/soil.gd")
enum {ON = 1, AIR = 2, STUN = 4, CHARGE = 8, GHOST = 16, FLOAT = 32}
const AIM := 6.2; const WALK := 4.6; const STEPS := 3.6; const FALL := 24.0; const SHOT_G := 15.0; const V0 := 6.5; const V1 := 25.0
const PIE := 0; const CORN := 1; const MEAT := 2; const CORK := 3; const JELLY := 4; const PUFF := 5; const ANVIL := 6; const WEDDING := 7; const PEA := 8; const KERNEL := 9
const ARMS := [
	{"n": ["Cream pie", "Sahnetorte"], "r": 1.75, "d": 32, "k": 11.0, "g": 1.0, "v": 1.0, "s": .42},
	{"n": ["Popcorn bag", "Popcorntüte"], "r": 1.0, "d": 14, "k": 7.0, "g": 1.0, "v": 1.0, "s": .4},
	{"n": ["Meatball", "Frikadelle"], "r": 2.0, "d": 40, "k": 13.0, "g": 1.15, "v": 1.0, "s": .45},
	{"n": ["Corkscrew", "Korkenzieher"], "r": 1.5, "d": 36, "k": 11.0, "g": 1.0, "v": 1.05, "s": .35},
	{"n": ["Hoppy jelly", "Hüpfgötterspeise"], "r": 1.1, "d": 16, "k": 9.0, "g": 1.0, "v": .95, "s": .45},
	{"n": ["Whipped cream", "Sprühsahne"], "r": 1.6, "d": 6, "k": 9.0, "g": .9, "v": 1.0, "s": .42},
	{"n": ["Anvil", "Amboss"], "r": 2.5, "d": 50, "k": 14.0, "g": 1.75, "v": .95, "s": .5},
	{"n": ["Wedding cake", "Hochzeitstorte"], "r": 3.3, "d": 62, "k": 17.0, "g": 1.1, "v": 1.0, "s": .65},
	{"n": ["Pea", "Erbse"], "r": 1.0, "d": 14, "k": 8.0, "g": 1.0, "v": 1.0, "s": .28},
	{"n": ["Popcorn", "Popcorn"], "r": .85, "d": 12, "k": 6.0, "g": 1.0, "v": 1.0, "s": .24}]
var pl := {}
var hand := {}                # seat -> three weapons of this volley
var hp := {}
var dealt := {}
var gone := {}                # seat -> volley in which it went out
var shots: Array = []         # {n, k, p, v, by, t, b bounces, dr drilling, roll, hit}
var ops := PackedInt32Array()
var soil := Soil.new()        # host: the rules' ground.  view.gd keeps its own
var ph := "aim"
var t := AIM
var ml := -5.0                # height of the cocoa
var ml_to := -5.0
var wind := 0.0
var gift: Array = []          # [x, y] on its way down or lying there
var n := 0
var hits := 0
var figs := {}
var pic: Node3D

static func half(c: int) -> float: return 14.0 if c <= 3 else 16.5 if c <= 5 else 19.0
func size() -> float: return 1.5 * lerpf(1, kn("size"), .8)

func setup() -> void:
	phased = true; K = {"m": rng.randi() % 3, "sd": rng.randi() % 100000, "W": half(ids.size()), "w": 0.0, "v": 1, "h": hand}
	soil.start(K.W, K.sd, K.m); var spot := ids.duplicate()
	for k in range(spot.size() - 1, 0, -1): var j := rng.randi() % (k + 1); var x: int = spot[k]; spot[k] = spot[j]; spot[j] = x
	for k in spot.size():
		var i: int = spot[k]; var x: float = (k - (spot.size() - 1) / 2.0) * K.W * 1.55 / maxi(1, spot.size() - 1) + rng.randf_range(-.6, .6); var up := 4.2 if k % 2 else Soil.HIGH; var y := soil.top(x, up)
		pl[i] = {"p": Vector2(x, y), "v": Vector2.ZERO, "f": -signf(x) if absf(x) > .5 else 1.0, "a": .8, "pw": .5, "ch": false, "cd": 1.0, "w": 0, "bud": STEPS, "g": true, "on": true, "stun": 0.0, "fl": false, "turn": 0.0}
		hp[i] = 100; dealt[i] = 0
	deal(); t = AIM + 2.0; limit = t; put()

func deal() -> void:
	for i in ids:
		var bag := [CORN, MEAT, CORK, JELLY, PUFF, ANVIL]; var a: int = bag[rng.randi() % bag.size()]; bag.erase(a); var keep: bool = hand.has(i) and hand[i][2] == WEDDING and pl[i].get("cake", false)
		hand[i] = [PIE, a, WEDDING if keep else bag[rng.randi() % bag.size()]]

func put() -> void:
	var d := {}; var q := PackedInt32Array()
	for i in ids:
		var o: Dictionary = pl[i]
		d[i] = [o.p, roundi((o.a + 2) * 100) | (1024 if o.f < 0 else 0), roundi(o.pw * 100), hp[i], int(o.on) * ON | int(not o.g) * AIR | int(o.stun > 0) * STUN | int(o.ch) * CHARGE | int(not o.on) * GHOST | int(o.fl) * FLOAT, o.w, roundi(o.bud * 10)]
	for s in shots: q.append(s.n | s.k << 20); q.append(clampi(roundi((s.p.x + 48) * 512), 0, 65535) | clampi(roundi((s.p.y + 16) * 1024), 0, 65535) << 16)
	S = {"p": d, "s": q, "o": ops, "t": t, "h": ph, "m": ml, "g": gift}

# ---------------------------------------------------------------- run
func tick(dt: float) -> void:
	t -= dt; ml = move_toward(ml, ml_to, dt * .8)
	for i in ids: body(i, dt)
	fall_gift(dt)
	match ph:
		"aim":
			for i in ids: aim(i, pad(i), dt)
			if t <= 0: fire()
		"fly":
			fly(dt)
			if t < 5.5 and shots.is_empty() and ids.all(func(i: int) -> bool: return pl[i].g or not pl[i].on) or t <= 0: ph = "calm"; t = .9; shots.clear()
		"calm": if t <= 0: next()
	put()

func next() -> void:
	var a := ids.filter(func(i: int) -> bool: return pl[i].on)
	if a.size() <= 1 or K.v >= 13: over = true; ph = "end"; return
	K.v += 1; ph = "aim"; t = AIM; limit = time + t; deal(); gift = [] if gift and gift[1] < ml else gift
	if K.v >= 2: wind = roundf(rng.randf_range(-1, 1) * minf(7, 2.0 + K.v)); K.w = wind
	if K.v >= 4:
		ml_to = minf(9, ml_to + .55 + .16 * (K.v - 3)); snd("bubble", .7)
		if K.v == 4: fx("say", [["The cocoa is rising!", "Der Kakao steigt!"], UI.ORANGE])
	if gift.is_empty() and rng.randf() < .6: gift = [snappedf(rng.randf_range(-.7, .7) * K.W, .1), 13.0]; snd("whistle", 1.3)
	for i in ids: pl[i].bud = STEPS; pl[i].ch = false; pl[i].w = 0; pl[i].erase("goal"); pad(i).latch()
	touch(); snd("ding", .9)

func fall_gift(dt: float) -> void:
	if gift.is_empty(): return
	if soil.at(gift[0], gift[1] - .1) > 0: gift[1] -= dt * 3.4
	if gift[1] < ml - .4: gift = []; fx("plop", [Vector2.ZERO]); return
	for i in ids:
		if pl[i].on and (pl[i].p + Vector2(0, .8)).distance_to(Vector2(gift[0], gift[1] + .5)) < 1.35:
			hp[i] = mini(100, hp[i] + 25); hand[i][2] = WEDDING; pl[i].cake = true; fx("burst", [Vector3(gift[0], gift[1] + .6, 0), UI.GOLD, 20]); fx("at", [Vector3(gift[0], gift[1] + 1.2, 1), ["Wedding cake! +25 ♥", "Hochzeitstorte! +25 ♥"], UI.GOLD]); snd("magic"); gift = []; touch(); return

func aim(i: int, p: Pad, dt: float) -> void:
	var o: Dictionary = pl[i]; o.cd = maxf(0, o.cd - dt)
	if not o.on: o.p.x = clampf(o.p.x + p.move.x * 11 * dt, -K.W, K.W); o.p.y = lerpf(o.p.y, 8.8, 1 - exp(-4 * dt)); return
	if p.hit[1]: o.w = (o.w + 1) % 3; snd("tick", 1.2)
	if p.aim.length() > .35: o.f = -1.0 if p.aim.x < 0 else 1.0; o.a = clampf(atan2(-p.aim.y, absf(p.aim.x)), -.6, 1.5)
	elif absf(p.move.y) > .25 and absf(p.move.y) > absf(p.move.x) * .7: o.a = clampf(o.a - signf(p.move.y) * (absf(p.move.y) - .15) * dt * 1.5, -.6, 1.5)
	if p.down(0) and o.cd <= 0:
		if not o.ch: o.ch = true; o.ct = 0.0; o.pw = 0.0
		o.ct += dt; o.pw = pingpong(o.ct / 1.25, 1.0)
	elif o.ch: o.ch = false; o.cd = .12; snd("ding", .8 + o.pw * .7)
	if o.stun > 0 or o.ch or not o.g: return
	var x := p.move.x if absf(p.move.x) > .5 and absf(p.move.x) > absf(p.move.y) else 0.0
	o.turn = o.turn + dt if x else 0.0
	if x: o.f = signf(x)
	if x and o.turn > .13 and o.bud > 0: o.bud -= WALK * dt * kn("speed"); o.go = signf(x) * WALK * kn("speed")
	if p.hit[2] and o.bud > .3: o.bud -= .7; o.v = Vector2(signf(x) * 4.2 if x else 0.0, 9.6 * sqrt(kn("grav"))); o.g = false; fx("act", [i, "jump"]); snd("jump")

func body(i: int, dt: float) -> void:
	var o: Dictionary = pl[i]
	if not o.on: return
	var go: float = o.get("go", 0.0); o.go = 0.0; o.stun = maxf(0, o.stun - dt); var s := size(); var W: float = K.W
	if o.g:
		var x: float = clampf(o.p.x + go * dt, -W, W)
		if go and soil.at(x + signf(go) * .3, o.p.y + .85 * s) < 0: x = o.p.x
		var y: float = o.p.y + .75; var end: float = o.p.y - .55
		while y > end and soil.at(x, y) >= 0: y -= .1
		if y <= end: o.g = false; o.v = Vector2(go, 0)
		else:
			for k in 5: y += .025; if soil.at(x, y) >= 0: break
			o.p = Vector2(x, y); o.v = Vector2(go, 0)
	else:
		o.v.y -= FALL * kn("grav") * dt
		if o.fl: o.v = Vector2(sin(time * 2.4 + i) * 1.2, -3.6)
		var q: Vector2 = o.p + o.v * dt; q.x = clampf(q.x, -W - 1, W + 1)
		if soil.at(q.x + signf(o.v.x) * .35, q.y + .8 * s) < 0: q.x = o.p.x; o.v.x *= -.35
		if o.v.y > 0 and soil.at(q.x, q.y + 1.5 * s) < 0: o.v.y = 0; q.y = o.p.y
		if o.v.y <= 0 and soil.at(q.x, q.y) < 0:
			var y := q.y; for k in 40: y += .06; if soil.at(q.x, y) >= 0: break
			q.y = y; o.g = true; var hard: float = -o.v.y - 17; fx("act", [i, "land"])
			if hard > 0: hurt(i, int(3 + hard * 2.2), 0); snd("hit", .7)
			elif o.fl: snd("pop")
			o.fl = false; o.v = Vector2.ZERO
		o.p = q
	if soil.at(o.p.x, o.p.y + .7 * s) < 0 and ph != "end":                 # buried in cream: dig yourself out upwards
		o.p.y += 5 * dt; o.v = Vector2.ZERO
	if o.p.y < ml - .5: splash(i)

func splash(i: int) -> void:
	var o: Dictionary = pl[i]; fx("plop", [Vector2(o.p.x, ml), Game.me.color(i)]); hp[i] -= 35
	if hp[i] > 0:
		var best: Array = []                                   # an umbrella brings you back to a dry place
		for k in 14:
			var x := rng.randf_range(-.85, .85) * soil.W; var y := soil.top(x)
			if y > maxf(ml, ml_to) + .4: best = [x, y]; break
		if best: o.p = Vector2(best[0], minf(13, best[1] + 7)); o.v = Vector2.ZERO; o.g = false; o.fl = true; o.stun = .3; fx("at", [Vector3(o.p.x, ml + 1, 2), "−35", Color("#ff8a6a")]); return
	hp[i] = 0; out(i)

func hurt(i: int, d: int, by: int) -> void:
	if not pl[i].on or ph == "end": return
	hp[i] = maxi(0, hp[i] - d); if by and by != i: dealt[by] += d
	fx("ouch", [i, d]); fx("act", [i, "hurt"])
	if hp[i] <= 0: out(i, by)

func out(i: int, by := 0) -> void:
	var o: Dictionary = pl[i]; o.on = false; gone[i] = K.v; o.g = true; o.fl = false; o.ch = false; fx("boom", [Vector3(o.p.x, maxf(ml, o.p.y) + .8, 0), 1.6]); fx("burst", [Vector3(o.p.x, maxf(ml, o.p.y) + 1, 0), Game.me.color(i), 24]); snd("fall")
	fx("at", [Vector3(o.p.x, maxf(ml, o.p.y) + 1.6, 1), ["Out!", "Raus!"], Game.me.color(i).lightened(.2)])
	if by and by != i: dealt[by] += 25

# ---------------------------------------------------------------- shots
func way(i: int) -> Vector2: return Vector2(cos(pl[i].a) * pl[i].f, sin(pl[i].a))
static func speed_(k: int, p: float) -> float: return lerpf(V0, V1, p) * ARMS[k].v
func muzzle(i: int, d: Vector2) -> Vector2: return pl[i].p + Vector2(0, .8 * size()) + d * 1.25 * size()
func pull(k: int) -> Vector2: return Vector2(wind * .55, -SHOT_G * ARMS[k].g * lerpf(1, kn("grav"), .7))

func fire() -> void:
	ph = "fly"; t = 9.0; limit = time + 9; hits = 0
	for i in ids:
		var o: Dictionary = pl[i]; o.ch = false
		if not o.on: shoot(i, PEA, o.p + Vector2(0, -.4), Vector2(0, -2)); continue
		var k: int = hand[i][o.w]; var d := way(i); if k == WEDDING: o.cake = false
		shoot(i, k, muzzle(i, d), d * speed_(k, o.pw)); fx("act", [i, "throw"]); fx("puff", [muzzle(i, d), d])
		if o.g: o.v = -d * 2
	snd("throw", .8); snd("boost", 1.2); fx("shake", [.3]); touch()

func shoot(i: int, k: int, p: Vector2, v: Vector2) -> void: n += 1; shots.append({"n": n, "k": k, "p": p, "v": v, "by": i, "t": 0.0, "b": 0, "dr": 0.0, "roll": 0.0, "hit": {}})

func fly(dt: float) -> void:
	for s in shots.duplicate():
		s.t += dt; var a: Dictionary = ARMS[s.k]; var r: float = a.s
		if s.dr > 0:                                             # corkscrew inside the ground
			s.dr -= dt; s.p += s.v * dt; s.hole = s.get("hole", 0.0) + dt
			if s.hole > .07: s.hole = 0.0; bite(s.p, .72); fx("crumb", [s.p])
			if s.dr <= 0 or soil.at(s.p.x, s.p.y) > .9 or struck(s): pop(s)
			continue
		s.v += pull(s.k) * dt; var steps := ceili(s.v.length() * dt / .22); var dead := false
		if s.k == CORN and (s.t > .55 and s.v.y < 2.5 or s.t > 1.3):
			for j in 6: shoot(s.by, KERNEL, s.p, s.v * .75 + Vector2.from_angle(j * TAU / 6 + .3) * 3.6 + Vector2(0, 2))
			shots.erase(s); snd("pop"); fx("puff", [s.p, Vector2.ZERO]); continue
		for j in steps:
			s.p += s.v * dt / steps
			if s.t > .16 and struck(s): pop(s); dead = true; break
			if soil.at(s.p.x, s.p.y) < r * .4:
				if land(s, dt): dead = true
				break
		if dead: continue
		if s.roll > 0: s.roll -= dt; if s.roll <= 0: pop(s); continue
		if s.p.y < ml - .2: fx("plop", [Vector2(s.p.x, ml)]); shots.erase(s); continue
		if absf(s.p.x) > K.W + 9 or s.t > 8.5: shots.erase(s)
	for a in shots.size():                                      # two shots that meet in the air
		if a >= shots.size(): break
		for b in range(a + 1, shots.size()):
			var x: Dictionary = shots[a]; var y: Dictionary = shots[b]
			if x.by != y.by and x.t > .12 and x.dr <= 0 and y.dr <= 0 and x.p.distance_to(y.p) < (ARMS[x.k].s + ARMS[y.k].s) * 1.15: fx("at", [Vector3(x.p.x, x.p.y, 1), ["Mid-air crash!", "Luftunfall!"], UI.CREAM]); pop(x); pop(y); break

func struck(s: Dictionary) -> bool:
	for i in ids:
		if pl[i].on and (i != s.by or s.t > .7) and near_body(i, s.p) < ARMS[s.k].s + .42 * size(): return true
	return false
func near_body(i: int, p: Vector2) -> float: var o: Vector2 = pl[i].p; var s := size(); return p.distance_to(Vector2(o.x, clampf(p.y, o.y + .45 * s, o.y + 1.15 * s)))

func land(s: Dictionary, dt: float) -> bool:                    # true = the shot is gone
	var nn := soil.normal(s.p); var into: float = s.v.dot(nn)
	match int(s.k):
		CORK: s.dr = .62; s.v = s.v.normalized() * 9.5; snd("squeak", .7); return false
		MEAT:
			if s.roll <= 0: s.roll = 2.3; snd("wood", .8)
			var g := 0
			while soil.at(s.p.x, s.p.y) < .18 and g < 12: s.p += nn * .05; g += 1
			if into < 0: s.v -= nn * into * (1.45 if into < -5 else 1.0)
			s.v *= exp(-.5 * dt); return false
		JELLY:
			s.b += 1
			if s.b >= 4: pop(s, 1.5); return true
			blast(s.p, 1.0, ARMS[JELLY].d, 8, s.by); var g := 0
			while soil.at(s.p.x, s.p.y) < .3 and g < 20: s.p += nn * .1; g += 1
			s.v = s.v - nn * into * 1.8; s.v.y = maxf(s.v.y, 7.5); snd("boing", 1 + s.b * .12); return false
	pop(s); return true

func pop(s: Dictionary, big := 1.0) -> void:
	shots.erase(s); var a: Dictionary = ARMS[s.k]
	if s.k == PUFF: blast(s.p, a.r, a.d, a.k, s.by, true); return
	blast(s.p, a.r * big, a.d, a.k, s.by)

func bite(p: Vector2, r: float, add := false) -> void: if ops.size() < 260: ops.append(Soil.code(p, r, add)); soil.follow(ops)
func blast(p: Vector2, r: float, d: int, kb: float, by: int, add := false) -> void:
	bite(p, r, add); fx("cream" if add else "bang", [p, r]); hits += 1
	for i in ids:
		if not pl[i].on: continue
		var l := near_body(i, p); if l > r + .55: continue
		var k := 1 - clampf((l - .35) / (r + .2), 0, 1); var o: Dictionary = pl[i]; var u: Vector2 = (o.p + Vector2(0, .9) - p).normalized()
		o.v = o.v * .4 + (u + Vector2(0, .55)).normalized() * kb * (.45 + .55 * k); o.g = false; o.fl = false; o.stun = .5; hurt(i, maxi(1, roundi(d * (.35 + .65 * k))), by)
	if gift and Vector2(gift[0], gift[1] + .5).distance_to(p) < r + .3: gift = []; fx("burst", [Vector3(p.x, p.y, 1), UI.GOLD, 14])

func rank() -> Array: return rank_by(func(i: int) -> int: return 100000 + hp[i] * 1000 + mini(dealt[i], 999) if pl[i].on else gone[i] * 1000 + mini(dealt[i], 999))
func chip(id: int) -> String: var a: Array = S.get("p", {}).get(id, []); return "" if a.is_empty() else "✕" if a[3] <= 0 else "%d ♥" % a[3]
func on_fx(e: String, a: Array) -> void: if pic: pic.effect(e, a)

# ---------------------------------------------------------------- bots: try curves in the head, turn the stick towards the best one
func dream(i: int, k: int, d: Vector2, pw: float, to: Vector2) -> float:        # how close does this shot come
	var p := muzzle(i, d); var v := d * speed_(k, pw); var g := pull(k); var best := INF
	for s in 70:
		v += g * .05; p += v * .05; var l := p.distance_to(to); if l < best: best = l
		if s > 2 and soil.at(p.x, p.y) < 0:
			var me_ := p.distance_to(pl[i].p + Vector2(0, .8)); return minf(best + 1, l) + (9.0 if me_ < ARMS[k].r + 1.2 else 0.0)
		if p.y < ml: break
	return best + 1.5
func bot(i: int, p: Pad, _dt: float) -> void:
	p.move = Vector2.ZERO
	if ph != "aim": p.press(0, false); return
	var o: Dictionary = pl[i]
	if not o.on:
		var e := victim(i); if e: var x: float = pl[e].p.x + sin(i * 7.0 + K.v) * 1.6 - o.p.x; p.move.x = clampf(x, -1, 1) if absf(x) > .3 else 0.0
		return
	if not o.has("goal"):
		o.goal = [INF, o.a, o.pw, o.f]; o.vic = victim(i); o.late = rng.randf_range(2.4, 3.4); var e := pow(.86, K.v); o.ea = rng.randfn(0, .11) * e; o.ep = rng.randfn(0, .055) * e; o.tap = rng.randi() % 3; o.walk = [0.0, 0.0, 0.0, 1.0, -1.0][rng.randi() % 5]
		if soil.at(o.p.x - 1.2, o.p.y + .9) < 0 and soil.at(o.p.x + 1.2, o.p.y + .9) < 0: o.walk = signf(-o.p.x)
		if gift and absf(gift[0] - o.p.x) < 5: o.walk = signf(gift[0] - o.p.x)
	if t > AIM - .4: return
	if o.tap > 0: if rng.randf() < .06: p.tap(1); o.tap -= 1
	if t > o.late and o.walk and o.bud > .8:
		if soil.top(o.p.x + o.walk * 1.4, o.p.y + 1.2) > maxf(ml + 1, o.p.y - 3) and absf(o.p.x + o.walk) < K.W * .84:
			p.move.x = o.walk; if soil.at(o.p.x + o.walk * .7, o.p.y + .9) < 0 and rng.randf() < .1: p.tap(2)
		else: o.walk = 0.0
		return
	if o.vic == 0 or not pl[o.vic].on: return
	var g: Array = o.goal; var to: Vector2 = pl[o.vic].p + Vector2(0, .7); var k: int = hand[i][o.w]
	if t > 1.9:
		var a: float = g[1] + rng.randfn(0, .12) if g[0] < 6 and rng.randf() < .65 else rng.randf_range(.15, 1.45); var w: float = clampf(g[2] + rng.randfn(0, .07), .05, 1) if g[0] < 6 and rng.randf() < .65 else rng.randf_range(.15, 1); var f: float = signf(to.x - o.p.x) if to.x != o.p.x else 1.0
		var s := dream(i, k, Vector2(cos(a) * f, sin(a)), w, to); if s < g[0]: o.goal = [s, a, w, f]
	if o.f != g[3]: p.move.x = g[3]; return
	var da: float = clampf(g[1] + o.ea, -.5, 1.48) - o.a
	if absf(da) > .03: p.move.y = -signf(da) * clampf(absf(da) * 4, .35, 1)
	if t < o.late and not o.get("shot", 0) == K.v:
		p.press(0, true); if o.ch and (o.pw >= clampf(g[2] + o.ep, .05, .97) or t < .1): p.press(0, false); o.shot = K.v
func victim(i: int) -> int:
	var b := 0; var bs := INF
	for e in ids: if e != i and pl[e].on: var s: float = absf(pl[e].p.x - pl[i].p.x) * .5 + hp[e] * .05 + rng.randf() * 14; if s < bs: bs = s; b = e
	return b

# ---------------------------------------------------------------- picture
func mouse_aim(id: int) -> Vector2:
	if not cam or not figs.has(id): return Vector2.ZERO
	var m := get_viewport().get_mouse_position(); var o := cam.project_ray_origin(m); var d := cam.project_ray_normal(m)
	if absf(d.z) < .01: return Vector2.ZERO
	var q: Vector3 = o - d * (o.z / d.z) - figs[id].position - Vector3(0, .8 * size(), 0); return Vector2(q.x, -q.y).normalized() if Vector2(q.x, q.y).length() > .5 else Vector2.ZERO
func build() -> void:
	for i in ids: var f := Fig.of(i); f.scale = Vector3.ONE * size(); f.set_dark(knob.has("dark")); add_child(f); figs[i] = f
	pic = load("res://modules/mudfight/view.gd").new(); pic.m = self; add_child(pic); pic.start()
func view(dt: float) -> void: pic.show_(dt)
func on_key(_n: String) -> void: if pic: pic.key()
