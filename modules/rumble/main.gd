extends Module
# Platform fighter seen from the side: x to the right, y up. Percent instead of health, knocked out of the picture = one life less.
# Moves, junk and arenas are in moves.gd, the picture in view.gd.
const D := preload("res://modules/rumble/moves.gd")
# --- feel. Run speed is there after 5 ticks, turning is even quicker. A jump is 2.9 m (a shelf is 3.3 with the second jump to spare) and
# takes 0.75 s, because gravity is high; falling with the stick down is 1.6 times as fast. In the air you steer half as hard as on the ground.
const RUN := 9.4; const GROUND := 115.0; const AIR := 58.0; const GRAV := 42.0; const JUMP := 15.6; const JUMP2 := 14.6; const FALL := 19.0; const FAST := 31.0
const COYOTE := .1            # still a ground jump shortly after the edge
const BUFFER := .13           # a button pressed too early counts for eight ticks
const SQUAT := .05            # knees bend for three ticks: up + A in that time is a ground attack, not a jump
const HX := 8.0; const TOP := 18.0; const LOW := -9.5       # picture ends this far beside / above / below the arena
enum {ON = 1, GROUND_ = 2, STUN = 4, INV = 8, DODGE = 16, FREEZE = 32, CLING = 64, HOLD = 128, GHOST = 256, TUMBLE = 512}
var pl := {}
var life := {}
var ko := {}
var gone := {}                # seat -> when it ran out of lives
var figs := {}
var items: Array = []         # {n, k weapon | 10 egg 11 roll 12 slipper, p, v, use, st 0 falling 1 lying 2 flying, own, t}
var n := 0
var spawn := 4.0
var sudden := false
var log_ := []                # [by, percent, where] of every loss, for tests/run.gd watch get=log_
var gim := 0.0                # toaster: time to the next pop.  turntable: speed of the belt
var pic: Node3D
var _plats: Array = []

func setup() -> void:
	K = {"m": rng.randi() % D.MAPS.size(), "w": 1.0 + maxf(0, ids.size() - 4) * .035, "life": 3 if ids.size() <= 4 else 2}; gim = 9.0 if K.m == 0 else 0.0
	for k in ids.size():
		var i: int = ids[k]; life[i] = K.life; ko[i] = 0; var x: float = (k - (ids.size() - 1) / 2.0) * minf(3.2, 17.0 / ids.size()) * K.w; if K.m == 1: x += signf(x if x else 1.0) * 1.6
		put(i, Vector2(x, 0.0)); pl[i].f = -signf(x) if x else 1.0; pl[i].inv = 0.0
	move_plats(); snapshot()

func put(i: int, p: Vector2) -> void:
	pl[i] = {"p": p, "v": Vector2.ZERO, "f": 1.0, "dmg": 0.0, "on": true, "g": false, "gp": -1, "air": 1, "coy": 0.0, "jb": 0.0, "sq": 0.0, "aj": false, "up": false, "hop": false, "drop": 0.0, "wall": 0.0, "wj": 3, "rec": true,
		"dg": 0.0, "dcd": 0.0, "adg": true, "ddir": Vector2.ZERO, "inv": 1.9, "stun": 0.0, "frz": 0.0, "mv": -1, "mt": 0.0, "ms": 0, "ch": 0.0, "hold": false, "hit": [], "got": false, "buf": -1, "bt": 0.0, "bd": Vector2.ZERO, "wp": 0, "use": 0, "by": 0, "byt": -9.0, "wait": 0.0, "gx": 0.0, "gcd": 0.0, "tum": false}

# ---------------------------------------------------------------- arena
func plat(k: int, t: float) -> Vector3:              # x, top, half width at a time; the same on every computer
	var q: Array = D.MAPS[K.m][k]; var a := sin(TAU * t / q[6]); return Vector3((q[0] + q[4] * a) * K.w, q[1] + q[5] * a, q[2] * (K.w if q[3] > 0 else sqrt(K.w)))
func move_plats() -> void:
	_plats.clear(); var c: int = D.MAPS[K.m].size()
	for k in c: var a := plat(k, time); var b := plat(k, time - 1 / 60.0); _plats.append([a.x, a.y, a.z, D.MAPS[K.m][k][3], Vector2(a.x - b.x, a.y - b.y) * 60])
func wide() -> float: return (10.8 if K.m == 1 else 9.6 if K.m == 0 else 8.8 + 2.5) * K.w + HX
func rad() -> float: return .5 * kn("size")
func tall() -> float: return 1.7 * kn("size")

func tick(dt: float) -> void:
	move_plats(); gimmick(dt)
	if not sudden and time > limit - 22 and time - dt <= limit - 22: fx("say", [["Sudden death in 3…", "Sudden Death in 3 …"], UI.ORANGE]); snd("whistle")
	if not sudden and time > limit - 19:
		sudden = true; fx("say", [["Sudden death!", "Sudden Death!"], Color("#ff5a3a")]); fx("shake", [.8]); snd("gong", .7)
		for i in ids: if pl[i].on: pl[i].dmg = maxf(pl[i].dmg, 130)
	for i in ids:
		var o: Dictionary = pl[i]; var p := pad(i)
		if not o.on: absent(i, o, p, dt); continue
		if p.hit[0] or p.hit[1] or p.hit[2]: o.buf = 0 if p.hit[0] else 1 if p.hit[1] else 2; o.bt = BUFFER; o.bd = p.move
		if o.frz > 0: o.frz -= dt; continue                        # hit stop: both stand still for a blink, the rest of the world goes on
		live(i, o, p, dt)
	push_apart(dt); junk(dt); snapshot()
	var a := ids.filter(func(i: int) -> bool: return life[i] > 0)
	if a.size() <= 1: over = true

func gimmick(dt: float) -> void:
	if K.m == 0:                                      # the toaster throws everybody up who stands on it
		gim -= dt
		if gim < 1.4 and gim + dt >= 1.4: snd("tick", .8)
		if gim <= 0:
			gim = 11.0; snd("boost", 1.3); fx("toast", [])
			for i in ids: var o: Dictionary = pl[i]; if o.on and absf(o.p.x) < 1.7 and o.p.y > -.1 and o.p.y < 1.2: o.v.y = 25; o.g = false; o.air = 1; o.rec = true; o.hop = false; fx("act", [i, "jump"])
	elif K.m == 2: gim = 3.6 * clampf(sin(time * TAU / 18) * 5, -1, 1)          # the record changes its direction every nine seconds

# ---------------------------------------------------------------- one body, one tick
func live(i: int, o: Dictionary, p: Pad, dt: float) -> void:
	var sp := kn("speed"); var gr := kn("grav"); var ice := kn("fric"); var mv := p.move
	for k: String in ["inv", "dcd", "coy", "jb", "drop", "wall", "bt", "gcd"]: o[k] = maxf(0, o[k] - dt)
	if o.bt <= 0: o.buf = -1
	var stunned: bool = o.stun > 0; o.stun = maxf(0, o.stun - dt)
	if stunned and o.stun <= 0 and o.g: o.tum = false
	# --- jump: stick up is the button, so it has to come back before it counts again
	if mv.y > -.35: o.up = false
	elif mv.y < -.6 and not o.up: o.up = true; o.jb = BUFFER
	if o.dg > 0: dodge_on(i, o, dt)
	elif not stunned:
		if o.sq > 0:
			o.sq -= dt
			if o.buf in [0, 1]: o.sq = 0; o.jb = 0
			elif o.sq <= 0 and not o.aj: leap(i, o, JUMP); o.coy = 0
			elif o.sq <= 0 and o.air > 0: o.air -= 1; o.drop = 0; leap(i, o, JUMP2); fx("puff", [o.p])
		elif o.jb > 0 and (o.mv < 0 or o.got and o.mt > phase_end(i, 1)):
			if o.g or o.coy > 0: o.jb = 0; o.sq = SQUAT; o.aj = false; stop_move(o)
			elif o.wall > 0 and o.wj > 0: o.jb = 0; o.wj -= 1; o.v = Vector2(-o.f * 9.5, 15); o.f = -o.f; o.rec = true; o.wall = 0; snd("jump", 1.1); fx("act", [i, "jump"]); stop_move(o)
			elif o.air > 0: o.jb = 0; o.sq = SQUAT; o.aj = true             # waits as well, so up + B in the air does not waste the second jump
		if o.hop and o.v.y > 5 and mv.y > -.35 and o.mv < 0: o.v.y *= .55; o.hop = false          # let go early = small hop
		if o.v.y <= 5: o.hop = false
		if o.buf >= 0 and o.sq <= 0: press(i, o, p)
	if o.mv >= 0: attack(i, o, p, dt)
	# --- speed
	if o.dg <= 0:
		var busy: bool = o.mv >= 0
		if stunned:
			o.v.x *= exp(-(4.0 if o.g else 1.0) * dt); o.v.y -= GRAV * .72 * gr * dt                          # launched: long flat curves
		else:
			var want: float = mv.x * RUN * sp * (0.0 if o.g and busy else .75 if busy else 1.0) if absf(mv.x) > .2 else 0.0; var acc: float = (GROUND * ice if o.g else AIR * lerpf(1, ice, .5))
			if o.g and busy: acc = 42 * ice
			elif not o.g and absf(o.v.x) > RUN * sp and signf(want) == signf(o.v.x): acc = 6                    # keep what a launch or a wall jump gave
			elif not o.g and absf(o.v.x) > RUN * sp: acc *= .55
			elif not o.g and want == 0: acc *= .45
			o.v.x = move_toward(o.v.x, want, acc * dt)
			var g := GRAV * gr; var end := FALL * lerpf(1, gr, .3)
			if mv.y > .6 and o.v.y < 3 and not o.g and not busy: g *= 1.6; end = FAST
			if o.wp == D.BROLLY and mv.y < -.4 and o.v.y < 0 and not busy: end = 4.5                          # the umbrella is a parachute
			if o.wall > 0 and o.v.y < 0 and not busy: end = 3.5
			if o.mv == D.DIVE: g = 0
			o.v.y = maxf(o.v.y - g * dt, -maxf(end, 24 if o.mv == D.DIVE else 0)) if o.v.y > -end or o.mv == D.DIVE else move_toward(o.v.y, -end, 60 * dt)
			if absf(mv.x) > .3 and not busy and o.sq <= 0: o.f = signf(mv.x)
	step(i, o, p, dt, stunned)
	if o.p.y < LOW or absf(o.p.x) > wide() or o.p.y > TOP and o.v.y > 0 and o.tum or o.p.y > TOP + 6: fall(i, o)

func leap(i: int, o: Dictionary, v: float) -> void:
	o.v.y = v * sqrt(lerpf(kn("grav"), 1, .35)); o.g = false; o.hop = true; o.gp = -1; o.v.x += pad(i).move.x * 1.5; fx("act", [i, "jump"]); snd("jump", .95 if v == JUMP else 1.2)

func step(i: int, o: Dictionary, p: Pad, dt: float, stunned: bool) -> void:
	var was: bool = o.g; var old: Vector2 = o.p
	if o.g and o.gp >= 0: o.p += _plats[o.gp][4] * dt; if K.m == 2 and o.gp == 0: o.p.x += gim * dt
	old = o.p; o.p += o.v * dt; o.g = false; var r := rad() * .7; var fall_: bool = o.v.y <= .01
	for k in _plats.size():
		var q: Array = _plats[k]; var dx: float = o.p.x - q[0]; var solid: bool = q[3] > 0; var lift: float = maxf(0, q[4].y * dt)
		if fall_ and absf(dx) < q[2] + r * .6 and old.y >= q[1] - .06 - lift and o.p.y <= q[1] + (.05 if was else 0.0):
			if not solid and (o.drop > 0 or not stunned and p.move.y > .7 and o.mv != D.DIVE):
				if was: o.drop = .16
				continue
			o.p.y = q[1]
			if stunned and o.v.y < -11: o.v.y *= -.55; o.v.x *= .8; fx("dust", [o.p]); snd("kick", .8)            # bounces when launched into the floor
			else:
				if not was and o.v.y < -8: fx("act", [i, "land"]); if o.v.y < -14: fx("dust", [o.p])
				o.v.y = 0; o.g = true; o.gp = k; o.air = 1; o.wj = 3; o.rec = true; o.adg = true; o.coy = COYOTE; o.tum = false
				if o.mv == D.DIVE and o.mt < phase_end(i, 1): quake(i, o)
		elif solid and absf(dx) < q[2] + r and o.p.y < q[1] - .04 and o.p.y + tall() * .6 > q[1] - q[3]:
			if old.y + tall() * .6 <= q[1] - q[3] + .05 and o.v.y > 0: o.v.y = 0; o.p.y = q[1] - q[3] - tall() * .6; continue
			var s := signf(dx) if dx else 1.0; o.p.x = q[0] + s * (q[2] + r)
			if stunned and absf(o.v.x) > 9: o.v.x *= -.6; snd("kick", .7); fx("dust", [o.p + Vector2(0, .8)]); continue
			if o.v.x * s < 0: o.v.x = 0
			if stunned or o.dg > 0: continue
			var toward := p.move.x * s < -.25
			if toward or p.move.y < -.5: o.wall = .1; if o.mv < 0: o.f = -s
			if q[1] - o.p.y < 1.25 * maxf(1, kn("size")) and (toward or p.move.y < -.5) and o.v.y > -9 and o.drop <= 0:          # fingers on the edge: pulls itself up
				o.p = Vector2(q[0] + s * (q[2] - .15), q[1]); o.v = Vector2(-s * 4, 0); o.g = true; o.gp = k; o.air = 1; o.wj = 3; o.rec = true; o.adg = true; o.inv = maxf(o.inv, .18); snd("step"); fx("act", [i, "land"])
	if was and not o.g and o.v.y <= 0: o.coy = COYOTE
	if o.g and o.p.x and K.m == 1 and D.MAPS[1][o.gp][3] == 0 and o.gp > 2: o.air = 2             # washing lines give an extra jump

# ---------------------------------------------------------------- buttons
func press(i: int, o: Dictionary, p: Pad) -> void:
	var b: int = o.buf; var dir: Vector2 = o.bd if o.bd.length() > p.move.length() else p.move; var side := absf(dir.x) > .35; var up := dir.y < -.5 and absf(dir.y) >= absf(dir.x) * .8; var down := dir.y > .5 and absf(dir.y) >= absf(dir.x) * .8
	if b == 2:
		if o.mv >= 0 and not (o.got and o.mt > phase_end(i, 1)): return
		if dir.length() < .35 and o.wp: throw_(i, o); o.buf = -1; return
		if o.dcd > 0 or not o.g and not o.adg: return
		o.buf = -1; o.dg = .3; o.dcd = .85; o.inv = maxf(o.inv, .26); o.ddir = Vector2(dir.x, -dir.y).normalized() if dir.length() > .35 else Vector2.ZERO; stop_move(o)
		if o.g: o.ddir = Vector2(signf(o.ddir.x) if absf(o.ddir.x) > .3 else 0.0, 0)
		else: o.adg = false
		snd("whoosh", 1.3); fx("dodge", [i]); return
	if o.mv >= 0:                                      # next punch of the combo
		if b != 0 or not o.mv in [D.JAB1, D.JAB2] or o.mt < phase_end(i, 0) + .03 or up or down: return
		o.buf = -1; if side: o.f = signf(dir.x)
		start(i, o, o.mv + 1); return
	var m := -1
	if b == 0:
		if o.g: m = D.UP if up else D.DOWN if down else D.SIDE if side else D.JAB1
		else: m = D.UP if up else D.STOMP if down else D.SIDE if side else D.SPIN
	elif o.g: m = D.HUP if up else D.HDOWN if down else D.HSIDE
	else:
		m = D.HUP if up else D.DIVE if down else D.HSIDE
		if m == D.HUP and not o.rec: m = D.UP
	if side: o.f = signf(dir.x)
	o.buf = -1; start(i, o, m)

func start(_i: int, o: Dictionary, m: int) -> void: o.mv = m; o.mt = 0.0; o.ms = (o.ms + 1) % 100; o.hit = []; o.got = false; o.ch = 0.0; o.hold = m in [D.HSIDE, D.HDOWN] or m == D.HUP and o.g; if m == D.HUP and not o.g: o.rec = false
func stop_move(o: Dictionary) -> void: o.mv = -1; o.ch = 0.0; o.hold = false
func tm(i: int) -> float: var o: Dictionary = pl[i]; return D.W[o.wp].w[3] / sqrt(kn("speed"))
func phase_end(i: int, k: int) -> float: var a: Array = D.M[pl[i].mv].t; return (a[0] + (a[1] if k > 0 else 0.0)) * tm(i)      # end of wind-up (0) or of the active part (1)

func attack(i: int, o: Dictionary, p: Pad, dt: float) -> void:
	var m: Dictionary = D.M[o.mv]; var w0: float = m.t[0] * tm(i)
	if o.stun > 0: stop_move(o); return
	if o.hold and o.mt < w0 and o.mt + dt >= w0 * .7:                       # heavy hits wait while the button is down
		if p.down(1) and o.ch < 1: o.ch = minf(1, o.ch + dt * 1.35); return
		o.hold = false
	var before: float = o.mt; o.mt += dt; var a1 := phase_end(i, 0); var a2 := phase_end(i, 1)
	if before < a1 and o.mt >= a1:
		var v: Array = m.v; o.v.x += o.f * v[0] * (1.7 if o.mv == D.HSIDE and o.wp == D.BROLLY else 1.0) * (1.0 if o.g else .6)
		if v[1]: o.v.y = v[1] * (sqrt(lerpf(kn("grav"), 1, .35)) if v[1] > 0 else 1.0) * (.8 if o.g and o.mv == D.HUP else 1.0); o.g = false
		snd("whoosh", 1.25 if o.mv < D.HSIDE else .85); special(i, o)
	if o.mt >= a1 and o.mt < a2: strike(i, o, m)
	var whole: float = a2 + m.t[2] * tm(i) * (.6 if o.got else 1.0)               # a hit shortens the recovery, so things can be chained
	if o.mt >= whole: stop_move(o)
	elif o.mv in [D.STOMP, D.SPIN] and o.g and o.mt > a1: stop_move(o)

func special(i: int, o: Dictionary) -> void:            # the signature of the junk in your hand
	if o.mv != D.HSIDE: return
	match int(o.wp):
		D.PIN: spit(i, 11, Vector2(o.f * 11, 0), .75 + o.ch * .3); wear(i, o)
		D.CHICKEN: for k in 3: spit(i, 10, Vector2(o.f * (14 + k * 2), 3 + k * 2.6), 1.6)
func spit(i: int, k: int, v: Vector2, t: float) -> void: n += 1; items.append({"n": n, "k": k, "p": pl[i].p + Vector2(pl[i].f * .8, .2 if k == 11 else 1.0), "v": v, "use": 1, "st": 2, "own": i, "t": t, "hit": [i], "c": pl[i].ch})

func strike(i: int, o: Dictionary, m: Dictionary) -> void:
	var w: Array = D.W[o.wp].w; var z := kn("size"); var far: float = w[0] * (1.75 if o.mv == D.HSIDE and o.wp == D.PLUNGER else 1.0); var b: Array = m.b
	var c: Vector2 = o.p + Vector2(o.f * b[0] * far, b[1]) * z; var h := Vector2(b[2] * lerpf(1, far, .7), b[3]) * z
	for e in ids:
		var q: Dictionary = pl[e]
		if e == i or not q.on or e in o.hit: continue
		var d: Vector2 = q.p + Vector2(0, tall() / 2) - c
		if absf(d.x) > h.x + rad() * .8 or absf(d.y) > h.y + tall() * .45: continue
		o.hit.append(e)
		if q.inv > 0: continue
		var ang := deg_to_rad(m.k[2]); var s: float = o.f if not o.mv in [D.HDOWN, D.SPIN, D.DIVE] else (signf(q.p.x - o.p.x) if absf(q.p.x - o.p.x) > .05 else o.f); var dir := Vector2(cos(ang) * s, sin(ang))
		if o.wp == D.PLUNGER and o.mv in [D.SIDE, D.HSIDE]: dir.x *= -1; q.p.x = lerpf(q.p.x, o.p.x + o.f, .4)         # stuck! and over the shoulder
		if o.mv == D.STOMP and q.g: dir = Vector2(s * .5, .9).normalized()                                            # spikes only work in the air
		var big: float = 1 + o.ch * .38; hurt(e, i, m.d * w[1] * (1 + o.ch * .45), (m.k[0] + m.k[1] * (q.dmg + m.d * w[1]) / 100.0) * w[2] * big, dir, o.mv >= D.HSIDE)
		o.frz = q.frz; o.got = true; if o.mv != D.HSIDE or o.wp != D.PIN: wear(i, o)
		if o.wp == D.PAN: snd("ding", .55)
		elif o.wp == D.CHICKEN: snd("jump", 2.4)
		if o.mv == D.STOMP: o.v.y = 11; o.air = maxi(o.air, 1)                                                         # bounce off a head
	for x in items:                                        # whatever flies can be batted back
		if x.st == 2 and x.own != i and (x.p - c).abs().x < h.x + .3 and (x.p - c).abs().y < h.y + .3: x.own = i; x.hit = [i]; x.v = Vector2(o.f * maxf(18, x.v.length() * 1.2), 3); x.t = 1.5; snd("ding", 1.3); fx("spark", [x.p, 9.0])

func quake(i: int, o: Dictionary) -> void:              # belly flop: whoever stands next to it is thrown up
	o.mt = phase_end(i, 1); o.frz = .05; fx("quake", [o.p]); fx("shake", [.4]); snd("kick", .5)
	for e in ids: var q: Dictionary = pl[e]; if e != i and q.on and q.g and q.inv <= 0 and not e in o.hit and absf(q.p.x - o.p.x) < 2.7 * kn("size") and absf(q.p.y - o.p.y) < .8: hurt(e, i, 9, 9 + q.dmg * .085, Vector2(signf(q.p.x - o.p.x) * .55, 1).normalized(), true)

func hurt(e: int, by: int, d: float, kb: float, dir: Vector2, heavy: bool) -> void:
	var q: Dictionary = pl[e]; var st := pad(e).move; q.dmg = minf(999, q.dmg + d); if sudden: kb *= 1.2
	dir = dir.rotated(clampf(dir.cross(Vector2(st.x, -st.y)), -1, 1) * .2)                     # hold the stick to bend your flight by up to eleven degrees
	stop_move(q); q.dg = 0; q.sq = 0; q.hold = false; q.v = dir * kb; q.g = false; q.gp = -1; q.stun = .11 + kb * .0135; q.tum = kb > 13; q.frz = clampf(.035 + kb * .0045, .04, .19); q.wall = 0; q.air = maxi(q.air, 1); q.rec = true; q.adg = true
	if by and by != e: q.by = by; q.byt = time
	if q.f == signf(dir.x) and dir.x: q.f = -q.f
	if q.wp and kb > 17: drop(e, q)
	fx("hit", [e, by, snappedf(kb, .1), dir]); snd("hit" if not heavy else "crack", clampf(1.5 - kb * .022, .7, 1.5))

func wear(i: int, o: Dictionary) -> void:               # junk does not last
	if o.wp == 0: return
	o.use -= 1; if o.use <= 0: fx("snap", [o.p + Vector2(o.f, 1), o.wp]); snd("crack"); o.wp = 0
	if i: pass
func drop(_e: int, o: Dictionary) -> void: n += 1; items.append({"n": n, "k": o.wp, "p": o.p + Vector2(0, 1), "v": Vector2(rng.randf_range(-4, 4), 9), "use": o.use, "st": 0, "own": 0, "t": 9.0, "hit": []}); o.wp = 0
func throw_(i: int, o: Dictionary) -> void:
	n += 1; items.append({"n": n, "k": o.wp, "p": o.p + Vector2(o.f * .7, 1.1), "v": Vector2(o.f * 23 + o.v.x * .3, 2.5), "use": o.use - 3, "st": 2, "own": i, "t": 1.6, "hit": [i]}); o.wp = 0; fx("act", [i, "throw"]); snd("whoosh", .8)

func dodge_on(_i: int, o: Dictionary, dt: float) -> void:
	o.dg -= dt; var u: float = o.dg / .3; o.v = o.ddir * (17.0 if o.g else 15.0) * sqrt(kn("speed")) * smoothstep(-.2, .7, u)
	if o.dg <= 0: o.v *= .5; o.dg = 0

# ---------------------------------------------------------------- junk on the field
func junk(dt: float) -> void:
	spawn -= dt; var lying := items.filter(func(x: Dictionary) -> bool: return x.st < 2).size()
	if spawn <= 0 and not sudden:
		spawn = rng.randf_range(4.5, 7.0) / (1 + ids.size() * .08)
		if lying < 2 + ids.size() / 3: n += 1; var k := rng.randi_range(1, 5); var q: Array = _plats[rng.randi() % _plats.size()]; items.append({"n": n, "k": k, "p": Vector2(q[0] + rng.randf_range(-.7, .7) * q[2], 13), "v": Vector2.ZERO, "use": D.W[k].w[4], "st": 0, "own": 0, "t": 14.0, "hit": []}); snd("pop", .7)
	for x: Dictionary in items.duplicate():
		x.t -= dt; var old: Vector2 = x.p
		if x.st == 0: x.v.x = move_toward(x.v.x, 0, 6 * dt); x.v.y = maxf(x.v.y - 30 * dt, -5.5)
		elif x.st == 2: x.v.y -= {10: 22.0, 11: 0.0, 12: 34.0}.get(x.k, 16.0) * kn("grav") * dt
		if x.st != 1: x.p += x.v * dt
		var on_ := -1
		if x.v.y <= 0: for k in _plats.size(): var q: Array = _plats[k]; if absf(x.p.x - q[0]) < q[2] and old.y >= q[1] - .12 - maxf(0, q[4].y * dt) and x.p.y <= q[1] + (.1 if x.st == 1 or x.k == 11 else 0.0): on_ = k
		if x.st == 1 and on_ < 0: x.st = 0
		elif on_ >= 0:
			if x.k == 11: x.p.y = _plats[on_][1] + .1
			elif x.k >= 10 and x.st == 2: x.t = 0
			else:
				if x.st == 2 and x.use <= 0: x.t = 0
				x.st = 1; x.own = 0; x.p = Vector2(x.p.x + _plats[on_][4].x * dt + (gim * dt if K.m == 2 and on_ == 0 else 0.0), _plats[on_][1]); x.v = Vector2.ZERO
		elif x.k == 11: x.t = 0
		for e in ids:
			var q: Dictionary = pl[e]; if not q.on or x.t <= 0: continue
			var d: Vector2 = x.p - q.p - Vector2(0, tall() / 2)
			if x.st < 2:
				if q.wp == 0 and q.stun <= 0 and absf(d.x) < .75 + rad() and absf(d.y) < tall() * .75 and x.t < 13.5: q.wp = x.k; q.use = x.use; x.t = 0; snd("reload", 1.3); fx("pick", [e, x.k])
			elif not e in x.hit and absf(d.x) < rad() + .4 and absf(d.y) < tall() / 2 + .3:
				x.hit.append(e); if q.inv > 0: continue
				if q.wp == D.PAN and q.mv >= 0: continue
				var s := signf(x.v.x) if x.v.x else 1.0
				match int(x.k):
					10: hurt(e, x.own, 3.5, 5 + q.dmg * .03, Vector2(s, .5).normalized(), false); x.t = 0; fx("snap", [x.p, 10])
					11: hurt(e, x.own, 8 * (1 + x.c * .4), (8.5 + q.dmg * .09) * (1 + x.c * .3), Vector2(s * .6, 1).normalized(), true)
					12: hurt(e, x.own, 6, 6.5 + q.dmg * .04, Vector2(signf(-d.x) * .5 if absf(d.x) > .1 else .3, .8).normalized(), false); x.t = 0; fx("snap", [x.p, 12])
					_: hurt(e, x.own, 9, 9 + q.dmg * .09, Vector2(s, .75).normalized(), true); x.v = Vector2(-s * 4, 8); x.st = 0; x.own = 0; if x.use <= 0: x.t = 0; fx("snap", [x.p, x.k])
		if x.t <= 0 or x.p.y < LOW or absf(x.p.x) > wide() + 2: items.erase(x)

# ---------------------------------------------------------------- out, back, and what the others do meanwhile
func fall(i: int, o: Dictionary) -> void:
	life[i] -= 1; o.on = false; o.wait = 1.25; o.wp = 0; var by: int = o.by if o.by and time - o.byt < 7 else 0; var side := Vector2(signf(o.p.x), 0) if absf(o.p.x) > wide() else Vector2(0, -1 if o.p.y < 0 else 1)
	if by: ko[by] += 1
	log_.append([by, roundi(o.dmg), Vector2i(o.p), roundi(time)])
	fx("out", [i, by, o.p, side, life[i]]); fx("shake", [.95]); snd("boom", 1.1)
	if life[i] <= 0:
		gone[i] = time; o.gx = clampf(o.p.x, -8, 8); o.gcd = 1.5
		if ids.size() > 2: fx("say", [[Game.me.nm(i) + " is out!", Game.me.nm(i) + " ist raus!"], Game.me.color(i).lightened(.1)])
	if by and life[by] <= 0 and not sudden and pl[by].on == false: life[by] = 1; pl[by].wait = .4; gone.erase(by); fx("say", [[Game.me.nm(by) + " is back!", Game.me.nm(by) + " ist zurück!"], Game.me.color(by).lightened(.1)]); snd("right")

func absent(i: int, o: Dictionary, p: Pad, dt: float) -> void:
	o.wait -= dt
	if life[i] > 0:
		if o.wait <= 0: var q: Array = _plats[0 if K.m != 1 else rng.randi() % 2]; put(i, Vector2(q[0] + rng.randf_range(-.6, .6) * q[2], 9.5)); o = pl[i]; o.v.y = -4; snd("pop", 1.4)
		return
	# out of lives: rides a dust cloud over the field and drops slippers. A knock-out with one brings the thrower back.
	o.gcd = maxf(0, o.gcd - dt); o.gx = clampf(o.gx + p.move.x * 9 * dt, -wide() + 7, wide() - 7); o.p = Vector2(o.gx, 10.6 + sin(time * 2 + i) * .3); o.v = Vector2(p.move.x * 9, 0); if absf(p.move.x) > .2: o.f = signf(p.move.x)
	if p.hit[0] and o.gcd <= 0: o.gcd = 2.6; n += 1; items.append({"n": n, "k": 12, "p": o.p, "v": Vector2(p.move.x * 5, -4), "use": 1, "st": 2, "own": i, "t": 3.0, "hit": [i]}); fx("act", [i, "throw"]); snd("pop", 1.2)

func push_apart(dt: float) -> void:
	for x in ids.size(): for y in range(x + 1, ids.size()):
		var u: Dictionary = pl[ids[x]]; var w: Dictionary = pl[ids[y]]; if not (u.on and w.on and u.g and w.g) or u.dg > 0 or w.dg > 0: continue
		var d: Vector2 = w.p - u.p; if absf(d.y) < 1.0 and absf(d.x) < rad() * 1.5: var s := signf(d.x) if d.x else 1.0; u.p.x -= s * dt * 3.5; w.p.x += s * dt * 3.5

func snapshot() -> void:
	var d := {}
	for i in ids:
		var o: Dictionary = pl[i]; var fl := int(o.on) | int(o.g) << 1 | int(o.stun > 0) << 2 | int(o.inv > .3) << 3 | int(o.dg > 0) << 4 | int(o.frz > 0) << 5 | int(o.wall > 0 and not o.g and o.v.y < 1) << 6 | int(o.hold and o.ch > .02) << 7 | int(not o.on and life[i] <= 0) << 8 | int(o.tum) << 9
		d[i] = [o.p, o.v, PackedInt32Array([fl, roundi(o.dmg), life[i], o.wp, o.mv, o.ms, int(o.mt * 1000), int(o.ch * 100), int(o.f), o.use])]
	S = {"p": d, "i": items.map(func(x: Dictionary) -> Array: return [x.n, x.k, x.p, x.v, x.st + (4 if x.st == 1 and x.t < 3 else 0)]), "g": gim, "x": int(sudden)}
func rank() -> Array: return rank_by(func(i: int) -> float: return 1e6 + life[i] * 1e4 + ko[i] * 100 - pl[i].dmg * .1 if life[i] > 0 else roundf(gone.get(i, 0.0) * 5) * 100 + ko[i])
func chip(id: int) -> String: return "" if not S.has("p") else "✕" if S.p[id][2][2] <= 0 else "%d%%  %s" % [S.p[id][2][1], "♥".repeat(S.p[id][2][2])]

# ---------------------------------------------------------------- bots
func ground(x: float, y := 99.0) -> bool: return _plats.any(func(q: Array) -> bool: return absf(x - q[0]) < q[2] - .2 and q[1] <= y + .3)
func bot(id: int, p: Pad, dt: float) -> void:
	var o: Dictionary = pl[id]; p.move = Vector2.ZERO; var skill := .5 + .4 * absf(sin(id * 2.9 + 1))
	if not o.on:
		if life[id] <= 0: var e := foe(id); if e: var dx: float = pl[e].p.x - o.p.x; p.move.x = clampf(dx, -1, 1); if absf(dx) < 1.2 and rng.randf() < .06: p.tap(0)
		return
	if o.stun > 0: p.move = Vector2(-signf(o.p.x), -.5) if rng.randf() < skill else Vector2.ZERO; p.press(1, false); return
	var pal := []; for q in _plats: if q[3] > 0: pal.append(q)
	if not ground(o.p.x) and not o.g or o.p.y < -.3:             # off the edge: get back, first with jumps, then with the rescue hit
		p.press(1, false); var b: Array = pal[0]; for q in pal: if absf(q[0] - o.p.x) - q[2] < absf(b[0] - o.p.x) - b[2]: b = q
		var gap: float = maxf(0, absf(o.p.x - b[0]) - b[2]); p.move.x = signf(b[0] - o.p.x); var under: float = b[1] - o.p.y
		if under > .6 and absf(o.p.x - b[0]) < b[2] + .7 and b[3] < 3 and o.wall <= 0: p.move.x = signf(o.p.x - b[0])          # below the floor: round the corner first
		var tm_: float = o.get("m_r", 0.0) - dt; o["m_r"] = tm_
		if tm_ > 0: p.move.y = -1 if o.get("m_u", false) else 0.0; return
		o["m_u"] = false
		if o.wall > 0 and o.wj > 0 and under > 1.2: p.move.y = -1; o["m_r"] = .1; o["m_u"] = true; return
		if o.v.y < 2 and (under > -1.5 or gap > 3):
			if o.air > 0:
				if under > -.5 or gap > 4: p.move.y = -1; o["m_r"] = .12; o["m_u"] = true
			elif o.rec:
				if under > .4 or gap > 3: p.move.y = -1; p.tap(1); o["m_r"] = .1; o["m_u"] = true
			elif o.adg and o.dcd <= 0 and under > -.5: p.move.y = -.8; p.tap(2)
		return
	if p.down(1):                                                 # charging: let go when somebody is there or it gets boring
		o["m_c"] = o.get("m_c", .4) - dt; var e := foe(id); var near_: bool = e != 0 and absf(pl[e].p.x - o.p.x) < 2.3 and absf(pl[e].p.y - o.p.y) < 1.5
		if o.m_c <= 0 or near_ and rng.randf() < .2: p.press(1, false)
		return
	var keep: float = o.get("m_k", 0.0) - dt; o["m_k"] = keep
	if keep > 0: p.move = o.get("m_d", Vector2.ZERO); if not ground(o.p.x + signf(p.move.x) * .9) and o.g: p.move.x = 0
	if keep > 0: return
	var e := foe(id); var goal := Vector2.ZERO
	if e: goal = pl[e].p + pl[e].v * .12
	if o.wp == 0: for x in items: if x.st < 2 and x.p.y < 9 and x.p.distance_to(o.p) < minf(7, goal.distance_to(o.p) + 1.5): goal = x.p; e = 0
	var t: Vector2 = goal - o.p; var ax := absf(t.x)
	if e and pl[e].mv >= D.HSIDE and ax < 3 and absf(t.y) < 2 and o.dcd <= 0 and rng.randf() < .07 * skill: p.move.x = -signf(t.x) if ground(o.p.x - signf(t.x) * 4) else signf(t.x); p.tap(2); hold_(o, p.move, .1); return
	var reach: float = 1.5 * D.W[o.wp].w[0] + .3
	if e and o.mv < 0 and pl[e].inv <= 0 and rng.randf() < .10 + .16 * skill:
		var safe_: bool = ground(o.p.x + signf(t.x) * 1.8)
		if absf(t.y) < 1.1 and ax < reach + .5:
			var c := rng.randf()
			if ax < 1.4 and c < .4: p.tap(0); o.f = signf(t.x) if t.x else o.f; return
			if c < .72: p.move.x = signf(t.x); p.tap(0); hold_(o, p.move if safe_ else Vector2.ZERO, .06); return
			if c < .82: p.move.y = .9; p.tap(0); hold_(o, p.move, .05); return
			p.move.x = signf(t.x) * .6; o["m_c"] = rng.randf_range(.1, .55) + pl[e].dmg * .001; p.press(1, true); return
		if t.y > .8 and t.y < 3.6 and ax < 1.5: p.move.y = -1; p.tap(0 if rng.randf() < .65 or not o.g else 1); hold_(o, p.move, .06); return
		if t.y < -.8 and t.y > -5 and ax < 1.0 and not o.g and ground(o.p.x): p.move.y = 1; p.tap(0 if rng.randf() < .6 else 1); hold_(o, p.move, .06); return
		if o.wp and ax > 4 and ax < 11 and absf(t.y) < 1.0 and rng.randf() < .03: o.f = signf(t.x); p.move = Vector2.ZERO; p.tap(2); return
	# walk there, never over an edge by accident
	if ax > .9: p.move.x = signf(t.x) * (1.0 if ax > 2 else .8)
	elif e and o.g and rng.randf() < .03: p.move.x = -signf(t.x) if t.x else 1.0; hold_(o, p.move, .15)
	if o.g and not ground(o.p.x + p.move.x * 1.1):
		if ground(o.p.x + p.move.x * 5.0, o.p.y + 1) and ax > 3: p.move.y = -1; hold_(o, p.move, .3)
		else: p.move.x = 0
	elif not o.g and not ground(o.p.x + signf(p.move.x) * 1.4 + o.v.x * .2) and o.v.y < 0 and not (K.m == 1 and absf(o.p.x) < 6): p.move.x = -signf(o.p.x)
	if t.y > 1.7 and ax < 5 and o.g and rng.randf() < .12: p.move.y = -1; hold_(o, p.move, .2)
	elif t.y > 1.2 and not o.g and o.v.y < 1 and o.air > 0 and rng.randf() < .12: p.move.y = -1; hold_(o, p.move, .12)
	elif t.y < -1.5 and o.g and o.gp >= 0 and _plats[o.gp][3] == 0 and rng.randf() < .12 and ground(o.p.x, o.p.y - 1): p.move.y = 1; hold_(o, p.move, .1)
	elif o.g and rng.randf() < .006: p.move.y = -1; hold_(o, p.move, .1)
func hold_(o: Dictionary, d: Vector2, t: float) -> void: o["m_d"] = d; o["m_k"] = t
func foe(id: int) -> int:                 # near, hurt, and not everybody on the same one
	var b := 0; var bs := INF; for e in ids: if e != id and pl[e].on: var s: float = pl[e].p.distance_to(pl[id].p if pl[id].on else Vector2(pl[id].gx, 2)) - pl[e].dmg * .015 + (4.0 if pl[e].inv > 0 else 0.0) + fmod(e * 7.3 + id * 3.1, 3.0) * (2.2 if ids.size() > 4 else 1.0); if s < bs: bs = s; b = e
	return b

# ---------------------------------------------------------------- picture
func build() -> void: pic = preload("res://modules/rumble/view.gd").new(); pic.m = self; add_child(pic); pic.start()
func view(dt: float) -> void: pic.show_all(dt)
func on_fx(f: String, a: Array) -> void: if pic: pic.effect(f, a)
