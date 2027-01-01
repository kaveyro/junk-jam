extends Module
# Platform fighter seen from the side: x to the right, y up. Percent instead of health, knocked out of the picture = one life less.
# Moves, junk and arenas are in moves.gd, the picture in view.gd.
const D := preload("res://modules/rumble/moves.gd")
# Five buttons: 0 jump, 1 light hit, 2 heavy hit, 3 dodge and dash, 4 pick up and throw. Up on the stick only aims.
# --- feel. Run speed is there after 6 ticks. One jump from the ground, two in the air, every one of them starts at once. Falling fast is a press downwards.
# A dash is a dodge with a direction on the ground; a jump out of it goes far. A dodge on the spot in the air allows a hit from the ground (gravity cancel).
const RUN := 9.6; const GROUND := 100.0; const AIR := 64.0; const GRAV := 39.0; const JUMP := 15.2; const JUMP2 := 14.4; const FALL := 17.5; const FAST := 30.0
const DASH := 16.5; const JUMPS := 2
const COYOTE := .1            # still a ground jump shortly after the edge
const BUFFER := .13           # a button pressed too early counts for eight ticks
const HX := 8.0; const TOP := 18.0; const LOW := -9.5       # picture ends this far beside / above / below the arena
enum {ON = 1, GROUND_ = 2, STUN = 4, INV = 8, DODGE = 16, FREEZE = 32, CLING = 64, HOLD = 128, GHOST = 256, TUMBLE = 512, DASHES = 1024, FASTER = 2048}
var pl := {}
var life := {}
var ko := {}
var gone := {}                # seat -> when it ran out of lives
var figs := {}
var items: Array = []         # {n, k weapon or thing (moves.gd), p, v, st 0 falling 1 lying 2 flying 3 armed, own, t}
var n := 0
var spawn := 1.2
var sudden := false
var log_ := []                # [by, percent, where] of every loss, for tests/run.gd watch get=log_
var gim := 0.0                # toaster: time to the next pop.  turntable: speed of the belt
var pic: Node3D
var _plats: Array = []

func setup() -> void:
	K = {"m": rng.randi() % D.MAPS.size(), "w": 1.0 + maxf(0, ids.size() - 4) * .035, "life": 3, "b": {}}
	for x in OS.get_cmdline_user_args(): if x.begins_with("arena="): K.m = int(x.substr(6))
	gim = 9.0 if K.m == 0 else 0.0; var at := spots(ids.size())
	for i: int in ids: K.b[i] = int(Look.clean(Game.me.seat(i).get("look", {})).body)
	for k in ids.size(): var i: int = ids[k]; life[i] = K.life; ko[i] = 0; put(i, at[k]); pl[i].f = -signf(at[k].x) if at[k].x else 1.0; pl[i].inv = 0.0
	move_plats(); snapshot()

func spots(c: int) -> Array:          # spread over the firm ground
	var g: Array = D.MAPS[K.m].filter(func(q: Array) -> bool: return q[3] > 0); var all := 0.0; for q: Array in g: all += q[2] * 2 - 1.6
	var a := []
	for k in c:
		var u := all * (k + .5) / c
		for q: Array in g:
			if u <= q[2] * 2 - 1.6: a.append(Vector2((q[0] - q[2] + .8 + u) * K.w, q[1])); break
			u -= q[2] * 2 - 1.6
	while a.size() < c: a.append(Vector2(0, 5))
	return a
func stat(i: int, k: int) -> float: return D.stat(K.b.get(i, 0))[k] - 5.5         # strength, skill, toughness, speed
func put(i: int, p: Vector2) -> void:
	pl[i] = {"p": p, "v": Vector2.ZERO, "f": 1.0, "dmg": 0.0, "on": true, "g": false, "gp": -1, "air": JUMPS, "coy": 0.0, "jb": 0.0, "fast": false, "dwn": false, "dn": 0.0, "dsh": 0.0, "gc": false, "drop": 0.0, "wall": 0.0, "wj": 3, "rec": true,
		"dg": 0.0, "dcd": 0.0, "adg": true, "ddir": Vector2.ZERO, "inv": 1.9, "stun": 0.0, "frz": 0.0, "mv": -1, "mt": 0.0, "ms": 0, "ch": 0.0, "hold": false, "hit": [], "got": false, "n": 0, "dgm": .3, "buf": 0, "bt": 0.0, "bd": Vector2.ZERO, "wp": 0, "gad": 0, "last": 1, "by": 0, "byt": -9.0, "wait": 0.0, "gx": 0.0, "gcd": 0.0, "tum": false}

# ---------------------------------------------------------------- arena
func plat(k: int, t: float) -> Vector3:              # x, top, half width at a time; the same on every computer
	var q: Array = D.MAPS[K.m][k]; var a := sin(TAU * t / q[6]); return Vector3((q[0] + q[4] * a) * K.w, q[1] + q[5] * a, q[2] * (K.w if q[3] > 0 else sqrt(K.w)))
func move_plats() -> void:
	_plats.clear(); var c: int = D.MAPS[K.m].size()
	for k in c: var a := plat(k, time); var b := plat(k, time - 1 / 60.0); _plats.append([a.x, a.y, a.z, D.MAPS[K.m][k][3], Vector2(a.x - b.x, a.y - b.y) * 60])
func wide() -> float: return ([9.6, 10.8, 11.3, 11.0, 10.6][K.m] as float) * K.w + HX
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
		if p.hit[0]: o.jb = BUFFER
		for b: int in [4, 1, 2, 3]: if p.hit[b]: o.buf = b; o.bt = BUFFER; o.bd = p.move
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
			for i in ids: var o: Dictionary = pl[i]; if o.on and absf(o.p.x) < 1.7 and o.p.y > -.1 and o.p.y < 1.2: o.v.y = 25; o.g = false; o.air = JUMPS; o.rec = true; o.fast = false; fx("act", [i, "jump"])
	elif K.m == 2: gim = 3.6 * clampf(sin(time * TAU / 18) * 5, -1, 1)          # the record changes its direction every nine seconds

# ---------------------------------------------------------------- one body, one tick
func live(i: int, o: Dictionary, p: Pad, dt: float) -> void:
	var sp := kn("speed"); var gr := kn("grav"); var ice := kn("fric"); var mv := p.move; var run := RUN * sp * (1 + stat(i, 3) * .03)
	for k: String in ["inv", "dcd", "coy", "jb", "drop", "wall", "bt", "gcd", "dsh"]: o[k] = maxf(0, o[k] - dt)
	if o.bt <= 0: o.buf = 0
	var stunned: bool = o.stun > 0; o.stun = maxf(0, o.stun - dt); var low := mv.y > .6
	if stunned and o.stun <= 0 and o.g: o.tum = false
	if low and not o.dwn and not o.g and not stunned: o.fast = true; o.v.y = minf(o.v.y, -17.0)              # one press down is enough, and it counts at once
	if o.g or o.v.y > 4 or stunned: o.fast = false
	o.dwn = low; o.dn = o.dn + dt if low else 0.0
	if o.dg > 0:
		dodge_on(i, o, dt)
		if o.ddir == Vector2.ZERO and not o.g and o.dg < o.dgm - .07 and o.buf in [1, 2]: o.dg = 0; o.gc = true; press(i, o, p)          # gravity cancel
	elif not stunned:
		if o.jb > 0 and (o.mv < 0 or o.got and o.mt > phase_end(i, 1)):
			if o.g or o.coy > 0:
				o.jb = 0; o.coy = 0; stop_move(o)
				if o.dsh > 0: o.v.x = signf(o.v.x) * DASH * sp                        # dash jump
				leap(i, o, JUMP)
			elif o.wall > 0 and o.wj > 0: o.jb = 0; o.wj -= 1; o.v = Vector2(-o.f * 10, 15.2); o.f = -o.f; o.rec = true; o.air = maxi(o.air, 1); o.wall = 0; snd("jump", 1.1); fx("act", [i, "jump"]); fx("puff", [o.p]); stop_move(o)
			elif o.air > 0:
				o.jb = 0; o.air -= 1; o.drop = 0; stop_move(o)
				if absf(mv.x) > .3 and mv.x * o.v.x < 0: o.v.x = mv.x * run * .8          # the jump in the air turns you round at once
				leap(i, o, JUMP2); fx("puff", [o.p])
		if o.buf > 0: press(i, o, p)
	if o.mv >= 0: attack(i, o, p, dt)
	# --- speed
	if o.dg <= 0:
		var busy: bool = o.mv >= 0
		if stunned:
			o.v.x *= exp(-(4.0 if o.g else 1.0) * dt); o.v.y -= GRAV * .78 * gr * dt                          # launched: long flat curves
		elif o.gc and busy: o.v.y = move_toward(o.v.y, 0, 90 * dt); o.v.x = move_toward(o.v.x, 0, 42 * dt)
		else:
			var want: float = mv.x * run * (0.0 if o.g and busy else .8 if busy else 1.0) if absf(mv.x) > .2 else 0.0; var acc: float = (GROUND * ice if o.g else AIR * lerpf(1, ice, .5))
			if o.dsh > 0 and o.g and not busy: want = signf(o.v.x) * DASH * sp
			elif o.g and busy: acc = 42 * ice
			elif not o.g and absf(o.v.x) > run and signf(want) == signf(o.v.x): acc = 7                    # keep what a dash, a launch or a wall jump gave
			elif not o.g and absf(o.v.x) > run: acc *= .55
			elif not o.g and want == 0: acc *= .45
			o.v.x = move_toward(o.v.x, want, acc * dt)
			var g := GRAV * gr; var end := FALL * lerpf(1, gr, .3)
			if o.fast and not o.g: g *= 2.2; end = FAST
			if o.wp == D.BROLLY and mv.y < -.4 and o.v.y < 0 and not busy: end = 4.5                          # the umbrella is a parachute
			if o.wall > 0 and o.v.y < 0 and not busy and not o.fast: end = 3.0
			if o.mv == D.GP: g = 0
			o.v.y = maxf(o.v.y - g * dt, -maxf(end, 24 if o.mv == D.GP else 0)) if o.v.y > -end or o.mv == D.GP else move_toward(o.v.y, -end, 60 * dt)
			if absf(mv.x) > .3 and not busy and o.dsh <= 0: o.f = signf(mv.x)
	step(i, o, p, dt, stunned)
	if o.p.y < LOW or absf(o.p.x) > wide() or o.p.y > TOP and o.v.y > 0 and o.tum or o.p.y > TOP + 6: fall(i, o)

func leap(i: int, o: Dictionary, v: float) -> void:
	o.v.y = v * sqrt(lerpf(kn("grav"), 1, .35)); o.g = false; o.fast = false; o.gp = -1; fx("act", [i, "jump"]); snd("jump", .95 if v == JUMP else 1.2)

func step(i: int, o: Dictionary, p: Pad, dt: float, stunned: bool) -> void:
	var was: bool = o.g; var old: Vector2 = o.p
	if o.g and o.gp >= 0: o.p += _plats[o.gp][4] * dt; if K.m == 2 and o.gp == 0: o.p.x += gim * dt
	old = o.p; o.p += o.v * dt; o.g = false; var r := rad() * .7; var fall_: bool = o.v.y <= .01
	for k in _plats.size():
		var q: Array = _plats[k]; var dx: float = o.p.x - q[0]; var solid: bool = q[3] > 0; var lift: float = maxf(0, q[4].y * dt)
		if fall_ and absf(dx) < q[2] + r * .6 and old.y >= q[1] - .06 - lift and o.p.y <= q[1] + (.05 if was else 0.0):
			if not solid and (o.drop > 0 or not stunned and p.move.y > .7 and o.mv < 0 and o.buf == 0 and (not was or o.dn > .07)):
				if was: o.drop = .16
				continue
			o.p.y = q[1]
			if stunned and o.v.y < -11: o.v.y *= -.55; o.v.x *= .8; fx("dust", [o.p]); snd("kick", .8)            # bounces when launched into the floor
			else:
				if not was and o.v.y < -8: fx("act", [i, "land"]); if o.v.y < -14: fx("dust", [o.p])
				o.v.y = 0; o.g = true; o.gp = k; o.air = JUMPS; o.wj = 3; o.rec = true; o.adg = true; o.coy = COYOTE; o.tum = false
				if o.mv == D.GP and o.mt < phase_end(i, 1): quake(i, o)
		elif solid and absf(dx) < q[2] + r and o.p.y < q[1] - .04 and o.p.y + tall() * .6 > q[1] - q[3]:
			if old.y + tall() * .6 <= q[1] - q[3] + .05 and o.v.y > 0: o.v.y = 0; o.p.y = q[1] - q[3] - tall() * .6; continue
			var s := signf(dx) if dx else 1.0; o.p.x = q[0] + s * (q[2] + r)
			if stunned and absf(o.v.x) > 9: o.v.x *= -.6; snd("kick", .7); fx("dust", [o.p + Vector2(0, .8)]); continue
			if o.v.x * s < 0: o.v.x = 0
			if stunned or o.dg > 0: continue
			var toward := p.move.x * s < -.25
			if toward: o.wall = .1; if o.mv < 0: o.f = -s
			if q[1] - o.p.y < .4 and toward and o.v.y > -4 and o.drop <= 0:          # so close: the last step is for free
				o.p = Vector2(q[0] + s * (q[2] - .15), q[1]); o.v = Vector2(-s * 4, 0); o.g = true; o.gp = k; o.air = JUMPS; o.wj = 3; o.rec = true; o.adg = true; snd("step"); fx("act", [i, "land"])
	if was and not o.g and o.v.y <= 0: o.coy = COYOTE
	if o.g and o.p.x and K.m == 1 and D.MAPS[1][o.gp][3] == 0 and o.gp > 2: o.air = JUMPS + 1             # washing lines give an extra jump

# ---------------------------------------------------------------- buttons
func near(o: Dictionary, things: bool) -> Dictionary:       # what could be picked up here
	var b := {}; var bd := 99.0
	for x in items: if x.st < 2 and x.t < 13.6 and (x.k > D.DROP or not things): var d: Vector2 = (x.p - o.p - Vector2(0, tall() / 2)).abs(); if d.x < 1.1 + rad() and d.y < tall() * .95 and d.x + d.y < bd: bd = d.x + d.y; b = x
	return b
func grab(i: int, o: Dictionary, x: Dictionary) -> void:
	x.t = 0; items.erase(x); snd("reload", 1.3)
	if x.k > D.DROP: o.gad = x.k
	else: o.last = 1 - o.last; o.wp = D.pair(K.b[i])[o.last]                # whatever lies there turns into one of your own two weapons
	fx("pick", [i, o.gad if x.k > D.DROP else o.wp])
func press(i: int, o: Dictionary, p: Pad) -> void:
	var b: int = o.buf; var dir: Vector2 = o.bd if o.bd.length() > p.move.length() else p.move; var side := absf(dir.x) > .35; var down := dir.y > .5 and absf(dir.y) >= absf(dir.x) * .8; var up := dir.y < -.5 and absf(dir.y) >= absf(dir.x) * .8
	var free: bool = o.mv < 0 or o.got and o.mt > phase_end(i, 1)            # after a hit the recovery can be cut short
	if b == 4 or b == 1 and (o.wp == 0 or o.gad):
		var x := near(o, o.wp > 0)
		if free and x and not o.gad: o.buf = 0; grab(i, o, x); return
		if free and (o.gad or b == 4 and o.wp): throw_(i, o, dir); o.buf = 0; return
		if b == 4: return
	if b == 3:
		if not free: return
		if o.g and side and not down:                                      # dash
			if o.dsh > .04 or o.dcd > .3: return
			stop_move(o); o.buf = 0; o.dsh = .2; o.dcd = .3; o.f = signf(dir.x) if o.f == signf(dir.x) or true else o.f; o.v.x = signf(dir.x) * DASH * kn("speed"); snd("whoosh", 1.5); fx("dash", [i, signf(dir.x)]); return
		if o.dcd > 0 and not o.got or not o.g and not o.adg and not o.got: return
		stop_move(o); o.buf = 0; o.ddir = Vector2(dir.x, -dir.y).normalized() if dir.length() > .35 and not o.g else Vector2.ZERO; var spot: bool = o.ddir == Vector2.ZERO
		o.dgm = .4 if spot else .3; o.dg = o.dgm; o.dcd = .95; o.inv = maxf(o.inv, .34 if spot else .25); o.fast = false
		if not o.g: o.adg = false
		snd("whoosh", 1.3); fx("dodge", [i]); return
	if o.mv >= 0:                                      # next punch of the combo
		if b == 1 and D.mv(o.wp, o.mv).has("c") and o.mt >= phase_end(i, 0) + .03 and not down and not (side and o.got and false):
			o.buf = 0; if side: o.f = signf(dir.x)
			start(i, o, o.mv + 1); return
		if not free or o.mv >= D.REC: return                    # light hits that landed flow into the next move
	var m := -1; var floor_: bool = o.g or o.gc
	if b == 1: m = (D.DL if down else D.SL if side and not up else D.NL) if floor_ else (D.DA if down else D.SA if side and not up else D.NA)
	elif floor_: m = D.DS if down else D.SS if side and not up else D.NS
	else:
		m = D.GP if down else D.REC
		if m == D.REC and not o.rec: m = D.NA
	if side: o.f = signf(dir.x)
	o.buf = 0; var gc: bool = o.gc; start(i, o, m); o.gc = gc

func start(i: int, o: Dictionary, m: int) -> void: o.mv = m; o.mt = 0.0; o.ms = (o.ms + 1) % 100; o.hit = []; o.got = false; o.ch = 0.0; o.gc = false; o.hold = m >= D.NS; o.n = int(D.mv(o.wp, m).get("n", 1)) + int(m >= D.NS and D.style(K.b[i]) == 1); if m == D.REC: o.rec = false; o.fast = false
func stop_move(o: Dictionary) -> void: o.mv = -1; o.ch = 0.0; o.hold = false; o.gc = false; o.got = false
func tm(i: int) -> float: var o: Dictionary = pl[i]; return D.W[o.wp].w[3] * (1 - stat(i, 1) * .025) / sqrt(kn("speed"))
func tm_of(i: int, w: int) -> float: return D.W[w].w[3] * (1 - stat(i, 1) * .025) / sqrt(kn("speed"))
func phase_end(i: int, k: int) -> float: var a: Array = D.mv(pl[i].wp, pl[i].mv).t; return (a[0] + (a[1] if k > 0 else 0.0)) * tm(i)      # end of wind-up (0) or of the active part (1)

func attack(i: int, o: Dictionary, p: Pad, dt: float) -> void:
	var m: Dictionary = D.mv(o.wp, o.mv); var w0: float = m.t[0] * tm(i); var st := D.style(K.b[i]) if o.mv >= D.NS else 0
	if o.stun > 0: stop_move(o); return
	if o.hold and o.mt < w0 and o.mt + dt >= w0 * .7:                       # big hits wait while the button is down
		if p.down(2) and o.ch < 1: o.ch = minf(1, o.ch + dt * 1.5); return
		o.hold = false
	var before: float = o.mt; o.mt += dt; var a1 := phase_end(i, 0); var a2 := phase_end(i, 1)
	if before < a1 and o.mt >= a1:
		var v: Array = m.v; o.v.x += o.f * v[0] * (1.0 if o.g else .6) + (o.f * 6.0 if st == 2 else 0.0)
		if v[1]: o.v.y = v[1] * (sqrt(lerpf(kn("grav"), 1, .35)) if v[1] > 0 else 1.0); o.g = false
		if m.has("dash"): o.v.x = o.f * v[0]
		snd("whoosh", 1.25 if o.mv < D.REC else .85); special(i, o, m)
	if o.mt >= a1 and o.mt < a2: strike(i, o, m)
	if o.mt >= a2 and o.n > 1: o.n -= 1; o.mt = a1; o.hit = []; o.v.x += o.f * 4; snd("whoosh", 1.1); fx("again", [i])
	var whole: float = a2 + m.t[2] * tm(i) * (.7 if o.got else 1.0)               # a hit shortens the recovery, so things can be chained
	if o.mt >= whole: stop_move(o)
	elif o.mv in [D.NA, D.SA, D.DA] and o.g and o.mt > a1: stop_move(o)

func special(i: int, o: Dictionary, m: Dictionary) -> void:            # something flies off
	match int(m.get("s", 0)):
		D.WAVE: spit(i, D.WAVE, Vector2(o.f * 11, 0), .75 + o.ch * .3)
		D.EGG: for k in 3: spit(i, D.EGG, Vector2(o.f * (14 + k * 2), 3 + k * 2.6), 1.6)
		D.GUST:
			if o.mv == D.SS:
				for k: int in [-1, 0, 1]: spit(i, D.GUST, Vector2(o.f * 24, k * 4.5), .42)
			else: spit(i, D.GUST, Vector2(o.f * 25, 0), .36)
func spit(i: int, k: int, v: Vector2, t: float) -> void: n += 1; items.append({"n": n, "k": k, "p": pl[i].p + Vector2(pl[i].f * .8, .2 if k == D.WAVE else 1.0), "v": v, "st": 2, "own": i, "t": t, "hit": [i], "c": pl[i].ch})

func strike(i: int, o: Dictionary, m: Dictionary) -> void:
	var w: Array = D.W[o.wp].w; var z := kn("size"); var own: bool = o.wp == 0 or not (D.O.get(o.wp, {}) as Dictionary).has(o.mv); var far: float = w[0] if own else 1.0; var b: Array = m.b; var heavy: bool = o.mv >= D.REC
	var c: Vector2 = o.p + Vector2(o.f * b[0] * far, b[1]) * z; var h := Vector2(b[2] * lerpf(1, far, .7), b[3]) * z
	var dm: float = m.d * (w[1] if own else 1.0) * (1 + o.ch * .45) * (.62 if o.mv >= D.NS and D.style(K.b[i]) == 1 else 1.0); var push_: float = (w[2] if own else 1.0) * (1 + stat(i, 0) * .03) * (1 + o.ch * .38)
	for e in ids:
		var q: Dictionary = pl[e]
		if e == i or not q.on or e in o.hit: continue
		var d: Vector2 = q.p + Vector2(0, tall() / 2) - c
		if absf(d.x) > h.x + rad() * .8 or absf(d.y) > h.y + tall() * .45: continue
		o.hit.append(e)
		if q.inv > 0: continue
		var ang := deg_to_rad(m.k[2]); var s: float = o.f if not (o.mv in [D.DS, D.NA, D.GP] or m.has("spin")) else (signf(q.p.x - o.p.x) if absf(q.p.x - o.p.x) > .05 else o.f); var dir := Vector2(cos(ang) * s, sin(ang)); var kb: float = (m.k[0] + m.k[1] * (q.dmg + dm) / 100.0) * push_
		if m.has("pull"): dir.x *= -1; q.p.x = lerpf(q.p.x, o.p.x + o.f, .4)         # stuck! and over the shoulder
		if m.k[2] < 0 and q.g: dir = Vector2(s * .5, .9).normalized()                                               # spikes only work in the air
		if o.n > 1: kb = minf(kb, 5); dir = Vector2(o.f * .9, .45)                                                   # the first of two only holds them
		hurt(e, i, dm, kb, dir, heavy)
		o.frz = q.frz; o.got = true; o.dcd = 0; o.adg = true
		if o.wp == D.PAN: snd("ding", .55)
		elif o.wp == D.CHICKEN: snd("jump", 2.4)
		if o.mv == D.DA and not m.has("dash"): o.v.y = 11; o.air = maxi(o.air, 1)                                                         # bounce off a head
	for x in items:                                        # whatever flies can be batted back
		if x.st == 2 and x.own != i and (x.p - c).abs().x < h.x + .3 and (x.p - c).abs().y < h.y + .3: x.own = i; x.hit = [i]; x.v = Vector2(o.f * maxf(18, x.v.length() * 1.2), 3); x.t = 1.5; snd("ding", 1.3); fx("spark", [x.p, 9.0])
	if m.has("quake") and o.g and not 0 in o.hit: o.hit.append(0); fx("quake", [o.p]); fx("shake", [.35])

func quake(i: int, o: Dictionary) -> void:              # belly flop: whoever stands next to it is thrown up
	o.mt = phase_end(i, 1); o.frz = .05; fx("quake", [o.p]); fx("shake", [.4]); snd("kick", .5)
	for e in ids: var q: Dictionary = pl[e]; if e != i and q.on and q.g and q.inv <= 0 and not e in o.hit and absf(q.p.x - o.p.x) < 2.7 * kn("size") and absf(q.p.y - o.p.y) < .8: hurt(e, i, 9, 9 + q.dmg * .085, Vector2(signf(q.p.x - o.p.x) * .55, 1).normalized(), true)

func hurt(e: int, by: int, d: float, kb: float, dir: Vector2, heavy: bool) -> void:
	var q: Dictionary = pl[e]; var st := pad(e).move; q.dmg = minf(999, q.dmg + d); if sudden: kb *= 1.2
	dir = dir.rotated(clampf(dir.cross(Vector2(st.x, -st.y)), -1, 1) * .2)                     # hold the stick to bend your flight by up to eleven degrees
	stop_move(q); q.dg = 0; q.hold = false; kb *= 1 - stat(e, 2) * .03; q.v = dir * kb; q.g = false; q.gp = -1; q.stun = .13 + kb * .0135; q.fast = false; q.dsh = 0; q.tum = kb > 13; q.frz = clampf(.035 + kb * .0045, .04, .19); q.wall = 0; q.air = maxi(q.air, 1); q.rec = true; q.adg = true
	if by and by != e: q.by = by; q.byt = time
	if q.f == signf(dir.x) and dir.x: q.f = -q.f
	if q.wp and kb > 17: drop(e, q)
	fx("hit", [e, by, snappedf(kb, .1), dir]); snd("hit" if not heavy else "crack", clampf(1.5 - kb * .022, .7, 1.5))

func drop(_e: int, o: Dictionary) -> void: n += 1; items.append({"n": n, "k": o.wp, "p": o.p + Vector2(0, 1), "v": Vector2(rng.randf_range(-4, 4), 9), "st": 0, "own": 0, "t": 9.0, "hit": []}); o.wp = 0
func throw_(i: int, o: Dictionary, dir: Vector2) -> void:          # the thing first, then the weapon; in any direction
	var d := Vector2(dir.x, -dir.y).normalized() if dir.length() > .35 else Vector2(o.f, .12); if absf(d.x) > .3: o.f = signf(d.x)
	if o.gad: n += 1; items.append({"n": n, "k": o.gad, "p": o.p + Vector2(o.f * .6, 1.1), "v": d * 17 + Vector2(o.v.x * .3, 3.5), "st": 2, "own": i, "t": {D.BOMB: 2.2, D.MINE: 16.0, D.BURR: 4.5}[o.gad], "hit": [i]}); o.gad = 0
	else: n += 1; items.append({"n": n, "k": o.wp, "p": o.p + Vector2(o.f * .7, 1.1), "v": d * 24 + Vector2(o.v.x * .3, 1.5), "st": 2, "own": i, "t": 1.6, "hit": [i]}); o.wp = 0
	fx("act", [i, "throw"]); snd("whoosh", .8)

func dodge_on(_i: int, o: Dictionary, dt: float) -> void:
	o.dg -= dt; var u: float = o.dg / o.dgm; o.v = o.ddir * 16.5 * sqrt(kn("speed")) * smoothstep(-.2, .7, u)
	if o.ddir == Vector2.ZERO and not o.g: o.v.y = -.6
	if o.dg <= 0: o.v *= .5; o.dg = 0

# ---------------------------------------------------------------- junk on the field
func junk(dt: float) -> void:
	spawn -= dt; var lying := items.filter(func(x: Dictionary) -> bool: return x.st < 2).size()
	if spawn <= 0 and not sudden:
		spawn = rng.randf_range(2.0, 3.8) / (1 + ids.size() * .08)
		if lying < 2 + ids.size() / 2:
			var bare: bool = ids.any(func(i: int) -> bool: return pl[i].on and pl[i].wp == 0); var k: int = D.DROP if bare and rng.randf() < .78 else rng.randi_range(D.BOMB, D.BURR); var q: Array = _plats[rng.randi() % _plats.size()]
			n += 1; items.append({"n": n, "k": k, "p": Vector2(q[0] + rng.randf_range(-.7, .7) * q[2], 13), "v": Vector2.ZERO, "st": 0, "own": 0, "t": 14.0, "hit": []}); snd("pop", .7)
	for x: Dictionary in items.duplicate():
		x.t -= dt; var old: Vector2 = x.p
		if x.st == 0: x.v.x = move_toward(x.v.x, 0, 6 * dt); x.v.y = maxf(x.v.y - 30 * dt, -5.5)
		elif x.st == 2: x.v.y -= {D.EGG: 22.0, D.WAVE: 0.0, D.SLIPPER: 34.0, D.GUST: 0.0, D.BOMB: 26.0, D.MINE: 30.0, D.BURR: 24.0}.get(x.k, 14.0) * kn("grav") * dt
		if x.st in [0, 2]: x.p += x.v * dt
		var on_ := -1
		if x.v.y <= 0: for k in _plats.size(): var q: Array = _plats[k]; if absf(x.p.x - q[0]) < q[2] and old.y >= q[1] - .12 - maxf(0, q[4].y * dt) and x.p.y <= q[1] + (.1 if x.st in [1, 3] or x.k == D.WAVE else 0.0): on_ = k
		if x.st in [1, 3] and on_ < 0: x.st = 0 if x.st == 1 else 2
		elif on_ >= 0:
			var floor_: float = _plats[on_][1]
			if x.k == D.WAVE: x.p.y = floor_ + .1
			elif x.k in [D.EGG, D.SLIPPER, D.GUST]: x.t = 0
			elif x.k == D.BURR and x.st == 2: x.p.y = floor_ + .02; x.v = Vector2(x.v.x * .92, maxf(7, -x.v.y * .82)); x.hit = []; snd("kick", 1.5)
			elif x.k == D.BOMB and x.st == 2: x.p.y = floor_ + .02; x.v = Vector2(x.v.x * .5, -x.v.y * .35)
			else:
				if x.st == 2: x.st = 3 if x.k == D.MINE else 1; x["arm"] = .6; if x.k == D.MINE: snd("reload", .7)
				elif x.st == 0: x.st = 1
				if x.st == 1: x.own = 0
				x.p = Vector2(x.p.x + _plats[on_][4].x * dt + (gim * dt if K.m == 2 and on_ == 0 else 0.0), floor_); x.v = Vector2.ZERO
		elif x.k == D.WAVE: x.t = 0
		if x.st == 3: x.arm -= dt
		for e in ids:
			var q: Dictionary = pl[e]; if not q.on or x.t <= 0 or x.st < 2: continue
			var d: Vector2 = x.p - q.p - Vector2(0, tall() / 2)
			if x.st == 3:
				if x.arm <= 0 and q.inv <= 0 and absf(d.x) < .9 and absf(d.y) < tall() * .7: blast(x, 2.0, 14.0, 11.0); x.t = 0
			elif not e in x.hit and absf(d.x) < rad() + .4 and absf(d.y) < tall() / 2 + .3:
				x.hit.append(e); if q.inv > 0: continue
				if q.wp == D.PAN and q.mv >= 0: x.own = e; x.hit = [e]; x.v *= -1.2; x.t = maxf(x.t, .6); snd("ding", .8); continue
				var s := signf(x.v.x) if x.v.x else 1.0; var up: float = (1 + stat(x.own, 0) * .03) if x.own else 1.0
				match int(x.k):
					D.EGG: hurt(e, x.own, 3.5, 5 + q.dmg * .03, Vector2(s, .5).normalized(), false); x.t = 0; fx("snap", [x.p, 10])
					D.WAVE: hurt(e, x.own, 8 * (1 + x.c * .4), (8.5 + q.dmg * .09) * (1 + x.c * .3) * up, Vector2(s * .6, 1).normalized(), true)
					D.SLIPPER: hurt(e, x.own, 6, 6.5 + q.dmg * .04, Vector2(signf(-d.x) * .5 if absf(d.x) > .1 else .3, .8).normalized(), false); x.t = 0; fx("snap", [x.p, 12])
					D.GUST: hurt(e, x.own, 4 * (1 + x.c * .5), (6.0 + q.dmg * .055) * up, Vector2(s, .35).normalized(), false); x.t = 0
					D.BOMB: blast(x, 2.7, 17.0, 13.0); x.t = 0
					D.MINE: pass
					D.BURR: hurt(e, x.own, 9, 9 + q.dmg * .09, Vector2(s, .7).normalized(), false); x.v = Vector2(-x.v.x * .4, 9)
					_:
						hurt(e, x.own, 6, 7.5 + q.dmg * .035, Vector2(s, .75).normalized(), false); if q.wp: drop(e, q)         # a throw that hits disarms
						x.v = Vector2(-s * 4, 8); x.st = 0; x.own = 0; x.t = 8.0
		if x.k == D.BOMB and x.t <= 0 and x.st == 2 and x.own >= 0 and not x.has("done"): blast(x, 2.7, 17.0, 13.0)
		if x.t <= 0 or x.p.y < LOW or absf(x.p.x) > wide() + 2: items.erase(x)
func blast(x: Dictionary, r: float, d: float, kb: float) -> void:
	x["done"] = true; fx("boom", [Vector3(x.p.x, x.p.y + .6, 0), r])
	for e in ids: var q: Dictionary = pl[e]; var v: Vector2 = q.p + Vector2(0, .8) - x.p; if q.on and q.inv <= 0 and v.length() < r + .4: hurt(e, x.own, d, kb + q.dmg * .135, Vector2(v.x * .8, absf(v.y) + 1.0).normalized(), true)

# ---------------------------------------------------------------- out, back, and what the others do meanwhile
func fall(i: int, o: Dictionary) -> void:
	life[i] -= 1; o.on = false; o.wait = 1.25; o.wp = 0; o.gad = 0; var by: int = o.by if o.by and time - o.byt < 7 else 0; var side := Vector2(signf(o.p.x), 0) if absf(o.p.x) > wide() else Vector2(0, -1 if o.p.y < 0 else 1)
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
		if o.wait <= 0: var q: Array = _plats[0 if not K.m in [1, 4] else rng.randi() % 2]; put(i, Vector2(q[0] + rng.randf_range(-.6, .6) * q[2], 9.5)); o = pl[i]; o.v.y = -4; snd("pop", 1.4)
		return
	# out of lives: rides a dust cloud over the field and drops slippers. A knock-out with one brings the thrower back.
	o.gcd = maxf(0, o.gcd - dt); o.gx = clampf(o.gx + p.move.x * 9 * dt, -wide() + 7, wide() - 7); o.p = Vector2(o.gx, 10.6 + sin(time * 2 + i) * .3); o.v = Vector2(p.move.x * 9, 0); if absf(p.move.x) > .2: o.f = signf(p.move.x)
	if (p.hit[0] or p.hit[1] or p.hit[2] or p.hit[4]) and o.gcd <= 0: o.gcd = 2.6; n += 1; items.append({"n": n, "k": D.SLIPPER, "p": o.p, "v": Vector2(p.move.x * 5, -4), "st": 2, "own": i, "t": 3.0, "hit": [i]}); fx("act", [i, "throw"]); snd("pop", 1.2)

func push_apart(dt: float) -> void:
	for x in ids.size(): for y in range(x + 1, ids.size()):
		var u: Dictionary = pl[ids[x]]; var w: Dictionary = pl[ids[y]]; if not (u.on and w.on and u.g and w.g) or u.dg > 0 or w.dg > 0: continue
		var d: Vector2 = w.p - u.p; if absf(d.y) < 1.0 and absf(d.x) < rad() * 1.5: var s := signf(d.x) if d.x else 1.0; u.p.x -= s * dt * 3.5; w.p.x += s * dt * 3.5

func snapshot() -> void:
	var d := {}
	for i in ids:
		var o: Dictionary = pl[i]; var fl := int(o.on) | int(o.g) << 1 | int(o.stun > 0) << 2 | int(o.inv > .3) << 3 | int(o.dg > 0) << 4 | int(o.frz > 0) << 5 | int(o.wall > 0 and not o.g and o.v.y < 1) << 6 | int(o.hold and o.ch > .02) << 7 | int(not o.on and life[i] <= 0) << 8 | int(o.tum) << 9 | int(o.dsh > 0 and o.g) << 10 | int(o.fast) << 11
		d[i] = [o.p, o.v, PackedInt32Array([fl, roundi(o.dmg), life[i], o.wp, o.mv, o.ms, int(o.mt * 1000), int(o.ch * 100), int(o.f), o.gad, o.n])]
	S = {"p": d, "i": items.map(func(x: Dictionary) -> Array: return [x.n, x.k, x.p, x.v, x.st + (4 if x.st == 1 and x.t < 3 else 0)]), "g": gim, "x": int(sudden)}
func rank() -> Array: return rank_by(func(i: int) -> float: return 1e6 + life[i] * 1e4 + ko[i] * 100 - pl[i].dmg * .1 if life[i] > 0 else roundf(gone.get(i, 0.0) * 5) * 100 + ko[i])
func chip(id: int) -> String: return "" if not S.has("p") else "✕" if S.p[id][2][2] <= 0 else "♥".repeat(S.p[id][2][2])

# ---------------------------------------------------------------- bots
func ground(x: float, y := 99.0) -> bool: return _plats.any(func(q: Array) -> bool: return absf(x - q[0]) < q[2] - .2 and q[1] <= y + .3)
func bot(id: int, p: Pad, dt: float) -> void:
	var o: Dictionary = pl[id]; p.move = Vector2.ZERO; var skill := .5 + .4 * absf(sin(id * 2.9 + 1))
	if not o.on:
		if life[id] <= 0: var e := foe(id); if e: var dx: float = pl[e].p.x - o.p.x; p.move.x = clampf(dx, -1, 1); if absf(dx) < 1.2 and rng.randf() < .06: p.tap(0)
		return
	if o.stun > 0: p.move = Vector2(-signf(o.p.x), -.5) if rng.randf() < skill else Vector2.ZERO; p.press(2, false); return
	var pal := []; for q in _plats: if q[3] > 0: pal.append(q)
	if not ground(o.p.x) and not o.g or o.p.y < pal[0][1] - .3 and not ground(o.p.x, o.p.y):             # off the edge: get back, first with jumps, then with the recovery
		p.press(2, false); var b: Array = pal[0]; for q in pal: if absf(q[0] - o.p.x) - q[2] < absf(b[0] - o.p.x) - b[2]: b = q
		var gap: float = maxf(0, absf(o.p.x - b[0]) - b[2]); p.move.x = signf(b[0] - o.p.x); var under: float = b[1] - o.p.y
		if under > .6 and absf(o.p.x - b[0]) < b[2] and under > b[3]: p.move.x = signf(o.p.x - b[0])          # below the floor: round the corner first
		var w: float = o.get("m_r", 0.0) - dt; o["m_r"] = w
		if w > 0: return
		if o.wall > 0 and o.wj > 0 and under > .5: p.tap(0); o["m_r"] = .22; return
		if o.v.y < 2 and (under > -1.5 or gap > 3):
			if o.air > 0:
				if under > -.5 or gap > 4: p.tap(0); o["m_r"] = .2
			elif o.rec:
				if under > .4 or gap > 3: p.move.y = -.8; p.tap(2); o["m_r"] = .35
			elif o.adg and o.dcd <= 0 and under > -.5: p.move.y = -.8; p.tap(3); o["m_r"] = .3
		return
	if p.down(2):                                                 # charging: let go when somebody is there or it gets boring
		o["m_c"] = o.get("m_c", .4) - dt; var e := foe(id); var near_: bool = e != 0 and absf(pl[e].p.x - o.p.x) < 2.3 and absf(pl[e].p.y - o.p.y) < 1.5
		if o.m_c <= 0 or near_ and rng.randf() < .2: p.press(2, false)
		return
	var keep: float = o.get("m_k", 0.0) - dt; o["m_k"] = keep
	if keep > 0: p.move = o.get("m_d", Vector2.ZERO); if not ground(o.p.x + signf(p.move.x) * .9) and o.g: p.move.x = 0
	if keep > 0: return
	var e := foe(id); var goal := Vector2.ZERO
	if e: goal = pl[e].p + pl[e].v * .12
	if o.wp == 0 or o.gad == 0 and rng.randf() < .3:
		for x in items: if x.st < 2 and x.p.y < 9 and (o.wp == 0 or x.k > D.DROP) and x.p.distance_to(o.p) < minf(9 if o.wp == 0 else 3, goal.distance_to(o.p) + 2.5): goal = x.p; e = 0
		if e == 0 and near(o, o.wp > 0) and rng.randf() < .3: p.tap(4); return
	var t: Vector2 = goal - o.p; var ax := absf(t.x)
	for x in items: if x.st == 3 and x.own != id and x.p.distance_to(o.p) < 2.2 and o.g and signf(x.p.x - o.p.x) == signf(t.x) and rng.randf() < skill * .3: p.move.x = signf(t.x); p.tap(0); hold_(o, p.move, .35); return
	if e and pl[e].mv >= D.REC and ax < 3 and absf(t.y) < 2 and o.dcd <= 0 and rng.randf() < .08 * skill: p.move.x = 0.0 if rng.randf() < .5 else -signf(t.x) if ground(o.p.x - signf(t.x) * 4) else signf(t.x); p.tap(3); hold_(o, p.move, .1); return
	var reach: float = 1.5 * D.W[o.wp].w[0] + .3
	if e and o.gad and ax < 9 and absf(t.y) < 3 and rng.randf() < .05: p.move = Vector2(t.x, -t.y).normalized(); p.tap(4); return
	if e and (o.mv < 0 or o.got) and pl[e].inv <= 0 and rng.randf() < (.08 + .15 * skill) * (2.0 if o.got else 1.0):
		var safe_: bool = ground(o.p.x + signf(t.x) * 1.8); var ripe: bool = pl[e].dmg > 70 + rng.randf() * 60
		if absf(t.y) < 1.1 and ax < reach + .5:
			var c := rng.randf()
			if c < (.5 if ripe else .22) and o.g: p.move = Vector2(signf(t.x) * .6, 0) if rng.randf() < .7 else Vector2(0, .8) if rng.randf() < .5 else Vector2.ZERO; o["m_c"] = rng.randf_range(.0, .35); o.f = signf(t.x) if t.x else o.f; p.press(2, true); return
			if ax < 1.4 and c < .5: p.tap(1); o.f = signf(t.x) if t.x else o.f; return
			if c < .74: p.move.x = signf(t.x); p.tap(1); hold_(o, p.move if safe_ else Vector2.ZERO, .06); return
			p.move.y = .9; p.tap(1); hold_(o, p.move, .04); return
		if t.y > .8 and t.y < 3.6 and ax < 1.6: p.move.y = -1; p.tap(1 if rng.randf() < .65 else 2); hold_(o, p.move, .06); return
		if t.y < -.8 and t.y > -5 and ax < 1.0 and not o.g and ground(o.p.x): p.move.y = 1; p.tap(1 if rng.randf() < .7 else 2); hold_(o, p.move, .06); return
		if o.wp == D.DRYER and ax < 8 and absf(t.y) < .9 and rng.randf() < .3: p.move.x = signf(t.x); p.tap(1); return
		if o.wp and ax > 4 and ax < 11 and absf(t.y) < 1.0 and rng.randf() < .012: p.move = Vector2(signf(t.x), 0); p.tap(4); return
	# walk there, never over an edge by accident
	if ax > .9: p.move.x = signf(t.x) * (1.0 if ax > 2 else .8)
	elif e and o.g and rng.randf() < .03: p.move.x = -signf(t.x) if t.x else 1.0; hold_(o, p.move, .15)
	if o.g and not ground(o.p.x + p.move.x * 1.1):
		if ground(o.p.x + p.move.x * 5.0) and ax > 3: p.tap(0); hold_(o, p.move, .35)
		else: p.move.x = 0
	elif not o.g and not ground(o.p.x + signf(p.move.x) * 1.4 + o.v.x * .2) and o.v.y < 0 and not (K.m in [1, 4] and absf(o.p.x) < 6): p.move.x = -signf(o.p.x)
	elif o.g and ax > 5 and o.dcd <= 0 and rng.randf() < .05 and ground(o.p.x + p.move.x * 4): p.tap(3)
	if t.y > 1.7 and ax < 5 and o.g and rng.randf() < .06: p.tap(0)
	elif t.y > 1.2 and not o.g and o.v.y < 1 and o.air > 0 and rng.randf() < .05: p.tap(0)
	elif t.y < -1.5 and o.g and o.gp >= 0 and _plats[o.gp][3] == 0 and rng.randf() < .12 and ground(o.p.x, o.p.y - 1): p.move.y = 1; hold_(o, p.move, .16)
	elif o.g and rng.randf() < .006: p.tap(0)
func hold_(o: Dictionary, d: Vector2, t: float) -> void: o["m_d"] = d; o["m_k"] = t
func foe(id: int) -> int:                 # near, hurt, and not everybody on the same one
	var b := 0; var bs := INF; for e in ids: if e != id and pl[e].on: var s: float = pl[e].p.distance_to(pl[id].p if pl[id].on else Vector2(pl[id].gx, 2)) - pl[e].dmg * .015 + (4.0 if pl[e].inv > 0 else 0.0) + fmod(e * 7.3 + id * 3.1, 3.0) * (2.2 if ids.size() > 4 else 1.0); if s < bs: bs = s; b = e
	return b

# ---------------------------------------------------------------- picture
func build() -> void: pic = preload("res://modules/rumble/view.gd").new(); pic.m = self; add_child(pic); pic.start()
func view(dt: float) -> void: pic.show_all(dt)
func on_fx(f: String, a: Array) -> void: if pic: pic.effect(f, a)
