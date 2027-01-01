class_name Course extends Arena
# Kit for obstacle courses: shuffled sections with checkpoints, up and down, a camera that follows the pack.
# The track runs towards -z. Obstacles are functions of time, so every computer sees the same; only the seesaws have a state (S.w).
# piece: [kind, z start, length, seed, height at the start, height at the end]      d = how far into the piece, 0 … length
const W := 6.0
const KINDS := {"bars": [16.0, 0.0], "hammers": [16.0, 0.0], "gaps": [18.0, 0.0], "doors": [15.0, 0.0], "balls": [20.0, 3.4], "spin": [14.0, 0.0], "bridge": [16.0, 0.0], "belts": [16.0, 0.0], "pistons": [17.0, 0.0],
	"see": [18.6, 0.0], "gates": [14.0, 0.0], "tramp": [18.0, 0.0], "soap": [26.0, -7.0], "piano": [15.0, 3.6],
	"wind": [18.0, 0.0], "logs": [18.0, 0.0], "plates": [18.4, 0.0], "flip": [15.0, 0.0], "stack": [17.0, 6.0]}
const THEMES := [[Color("#3e8fb0"), Color("#f3cf9c"), [Color("#d9a441"), Color("#cf6f3c"), Color("#4d9e93"), Color("#c9607c")], Color("#e6d3a8")],          # toy chest
	[Color("#5b5fa8"), Color("#e9b9c4"), [Color("#6f8fd0"), Color("#d9794f"), Color("#8a6cc0"), Color("#3f9f8c")], Color("#d9d3ea")],                     # laundry
	[Color("#b8563e"), Color("#f5d79a"), [Color("#5c9e57"), Color("#dba23a"), Color("#c14f44"), Color("#3d86a8")], Color("#ecd2b0")]]                     # kitchen
const RUN := 7.4; const JUMP := 11.5; const BOUNCE := 14.5
enum {DIVE = 64, TUMBLE = 128, GRAB = 256}
var many := 6                   # sections
var extra: Array = []           # seats without a player that only fill up the field: negative numbers
var hold_ := {}                 # their buttons
var pc: Array = []
var goal := 0.0
var done := []
var best := {}
var tilt := []                  # seesaws: [angle, speed] in the order of the pieces, three each
var ob := []
var camz := 6.0
var camy := 0.0
var camx := 0.0
var tv := 0.0                   # smooth time for the picture
var feet_ := {}
var roll_ := {}                 # seat -> how far the figure is tipped over

func all() -> Array: return ids + extra
func alive() -> Array: return all().filter(func(i: int) -> bool: return pl.has(i) and pl[i].on)
func pad(id: int) -> Pad: return hold_.get_or_add(id, Pad.new()) if id < 0 else super(id)
static func col(id: int) -> Color: return Game.me.color(id) if id > 0 else Color.from_hsv(fposmod(-id * .381, 1.0), .42, .86)
static func nam(id: int) -> String: return Game.me.nm(id) if id > 0 else "No. %d" % (17 + -id * 37 % 83)
func setup() -> void:
	var kinds := KINDS.keys()
	if kn("fric") < .5: for k: String in ["balls", "bridge", "logs", "plates"]: kinds.erase(k)          # no fun at all on ice
	if kn("grav") < .6: kinds.erase("wind")
	for i in range(kinds.size() - 1, 0, -1): var j := rng.randi() % (i + 1); var x: String = kinds[i]; kinds[i] = kinds[j]; kinds[j] = x
	track(kinds.slice(0, many)); line_up()
func line_up() -> void:
	var a := all(); var n := mini(a.size(), 8)
	for k in a.size(): add_pl(a[k], Vector3((k % n - (n - 1) / 2.0) * 1.35, 0, k / n * 1.5), PI); best[a[k]] = 0.0
	S = {"d": done, "w": tilt.map(func(v: Array) -> float: return v[0])}; pack()
func track(kinds: Array) -> void:
	var z := -6.0; var y := 0.0; var a := []; tilt.clear()
	for k in kinds.size():
		var q: Array = KINDS[kinds[k]]; a.append([kinds[k], z, q[0], rng.randi() % 1000, y, y + q[1]]); z -= q[0] + 4; y += q[1]
		if kinds[k] == "see": for n in 3: tilt.append([0.0, 0.0])
	K = {"p": a, "g": z, "y": y, "t": rng.randi() % THEMES.size()}; pc = a; goal = z; fence = false
func piece(z: float) -> Array:
	for q in pc: if z <= q[1] and z > q[1] - q[2]: return q
	return []
func ground(z: float) -> float:                                # height of the track, holes ignored
	var y := 0.0
	for q in pc:
		if z > q[1]: return y
		if z > q[1] - q[2]: return lerpf(q[4], q[5], (q[1] - z) / q[2])
		y = q[5]
	return y
func floor_at(p: Vector3) -> float:
	if absf(p.x) > W + .2 or p.z > 5: return -INF
	var q := piece(p.z)
	if q.is_empty(): return ground(p.z)
	var d: float = q[1] - p.z; var y: float = lerpf(q[4], q[5], d / q[2])
	match q[0]:
		"gaps": if fmod(d, 6.0) > 2.9 and fmod(d, 6.0) < 5.4 and absf(p.x - gapx(q, int(d / 6.0))) > 1.4: return -INF
		"bridge": if absf(p.x - sin(d * .45 + q[3]) * 3.2) > 1.6: return -INF
		"spin": if d > 2 and d < q[2] - 2 and Vector2(p.x, d - q[2] / 2).length() > 4.95: return -INF
		"see": var k := int(d / 6.2); return -INF if fmod(d, 6.2) > 5.2 else y - tan(tilt_of(q, k)) * p.x
		"tramp": if d > 1.6 and d < 16.4: return y - .1 if range(3).any(func(k: int) -> bool: return pads(q, k).any(func(x: float) -> bool: return Vector2(p.x - x, d - 4 - k * 5).length() < 1.75)) else -INF
		"wind": if d > 2.5 and d < 15.5: return -INF
		"logs": if d > 2 and d < 16: var e := absf(absf(p.x) - 2.9); return y - 2.5 + sqrt(6.25 - e * e) if e < 2.1 else -INF
		"plates": if d > 2 and d < 16.4: return y if absf(p.x - plate_x(q, clampi(int((d - 2) / 3.6), 0, 3), time)) < 2.3 and fmod(d - 2, 3.6) < 3.25 else -INF
		"stack": return q[4] + 1.5 * clampi(int((d - 1) / 3.5) + 1 if d > 1 else 0, 0, 4)
		"piano": return key_y(q, clampi(int(d / 3.0), 0, 4), clampi(floori((p.x + 6) / 3), 0, 3), time) if d > 0 else y
	return y
func tilt_of(q: Array, k: int) -> float:
	var n := 0
	for p in pc:
		if p[1] == q[1]: break
		if p[0] == "see": n += 3
	var w: Array = S.get("w", []); return w[n + k] if w.size() > n + k else 0.0
static func gapx(q: Array, i: int) -> float: return [-3.5, 0.0, 3.5][(q[3] + i * 7) % 3] if i % 2 else 99.0
static func pads(q: Array, k: int) -> Array: return [[-3.4, 1.4], [0.0], [-1.4, 3.4], [-4.0, 0.0, 4.0]][(q[3] + k) % 4]
static func key_y(q: Array, r: int, c: int, t: float) -> float: return q[4] + (r + 1) * .72 + .62 * sin(t * 1.25 + r * 1.9 + c * 2.3 + q[3]) if r < 4 else q[5]
static func plate_x(q: Array, k: int, t: float) -> float: return sin(t * (.8 + k * .13) + k * 2.1 + q[3]) * 3.4
static func roll(q: Array, x: float) -> float: return (2.5 if (x > 0) == (q[3] % 2 == 0) else -2.5)       # both logs turn, one left, one right
static func gust(q: Array, t: float) -> float: return sin(t * .9 + q[3]) * 6
static func knob_(q: Array, k: int) -> Vector2: return Vector2(sin(k * 2.3 + q[3]) * 4.0, 4.6 + k * 3.1)
static func pop_(q: Array, k: int, t: float) -> float: var u := fposmod(t * .55 + k * .37 + q[3] * .1, 1.0); return u if u < .3 else 1.0       # paddle: 0 … .3 while it snaps up
static func drawer(q: Array, r: int, c: int, t: float) -> float: return 2.3 * smoothstep(.62, .95, sin(t * 1.3 + r * 1.9 + c * 2.4 + q[3]))       # how far it is pulled out
static func bar_a(q: Array, i: int, t: float) -> float: return t * (1.7 + i * .35) * (1 if (i + q[3]) % 2 else -1) + i
static func ham_x(q: Array, i: int, t: float) -> float: return sin(t * 1.6 + i * 1.3 + q[3]) * 1.15
static func ball_z(q: Array, i: int, t: float) -> float: return fposmod(t * 7.5 + i * 5.3 + q[3], q[2])
static func ball_x(q: Array, i: int) -> float: return sin(i * 2.4 + q[3]) * 3.8
static func belt(q: Array, d: float) -> Vector3: var i := int(d / 4.0); return [Vector3(4.6, 0, 0), Vector3(0, 0, 4.4), Vector3(-4.6, 0, 0), Vector3(0, 0, -3.5)][(i + q[3]) % 4]
static func crate_x(q: Array, k: int, j: int, t: float) -> float: return (fposmod(t * 4.6 + j * 8.0 + k * 3.0, 16.0) - 8.0) * signf(belt(q, k * 4 + 1.0).x)
static func pist(q: Array, i: int, t: float) -> float: return 1.0 + 8.2 * smoothstep(.15, .85, .5 + .5 * sin(t * 1.9 + i * 2.1 + q[3]))       # how far it sticks out
static func open(q: Array, r: int, i: int) -> bool: return (q[3] / (r + 1) + r * 3) % 4 == i or (q[3] / (r + 2) + r) % 4 == i
static func gate_y(q: Array, r: int, i: int, t: float) -> float: return 2.9 * smoothstep(-.25, .5, sin(t * 1.5 + i * 2.09 + r * 1.3 + q[3]))     # how far it is lifted
static func duck(q: Array, k: int, t: float) -> Vector2: return Vector2(sin(t * (.7 + k % 3 * .25) + k * 2.6 + q[3]) * 4.4, 5.0 + k * 3.6)

func tick(dt: float) -> void:
	var run := alive().filter(func(i: int) -> bool: return not i in done); var z := run.map(func(i: int) -> float: return best[i]); z.sort(); var mid: float = z[z.size() / 2] if z else goal
	seesaws(dt)
	for i in extra: if pl[i].on and not i in done: bot(i, pad(i), dt); pad(i).latch()
	for i in all():
		var o: Dictionary = pl[i]
		if i in done: o.v = Vector3.ZERO; continue
		if o.on: step(i, o, dt, clampf((o.p.z - z[0] - 5) * .008, 0, .22)); after(i, o, mid, run.size())
	bump(); S.d = done; pack()
	if done.size() >= maxi(1, ids.size() - 1): over = true
func step(i: int, o: Dictionary, dt: float, help := 0.0) -> void:
		var p := pad(i); hands(i, o, p, dt)
		var was: bool = o.air; var old: Vector3 = o.p; var q := piece(o.p.z); var soap: bool = q and q[0] == "soap"
		if o.get("dive", false) or o.get("tum", false): o.stun = maxf(o.stun, .12)          # no control until the floor comes
		walk(i, p, dt, RUN * (1 + help) * o.get("slow", 1.0), 11 if soap else 48 if kn("fric") > .5 else 110, JUMP)          # the last ones are a little quicker
		if o.air and o.stun <= 0 and kn("fric") < 1: var h := Vector3(o.v.x, 0, o.v.z).move_toward(Vector3(p.move.x, 0, p.move.y) * RUN * kn("speed"), 14 * dt); o.v.x = h.x; o.v.z = h.z      # ice is on the floor, not in the air
		var fl := floor_at(o.p)
		if fl > o.p.y + .3 and fl > old.y + .3:                       # a step is a wall
			o.p.z = old.z
			if floor_at(o.p) > old.y + .3: o.p.x = old.x
			if o.stun <= 0 and p.move.length() > .3 and o.v.y < 5 and fl - o.p.y < 1.25: o.v.y = 6.2; o.air = true; if not was or o.get("cl", 0.0) < time: o["cl"] = time + .5; fx("act", [i, "hop"])      # grabs the edge and scrambles up
			fl = floor_at(o.p)
			if o.p.y <= fl: o.p.y = fl; o.v.y = maxf(0, o.v.y); o.air = false
		elif not was and o.air and o.v.y <= 0 and o.p.y - fl < .4: o.p.y = fl; o.v.y = 0; o.air = false       # stay on the ground downhill
		if p.hit[1] and not o.get("dive", false) and dash(i, 9.5 if o.air else 8.0, .9): o.v.y = maxf(o.v.y * .4, 0) + 5.5; o.air = true; o.stun = .2; o["dive"] = true; fx("act", [i, "jump"])
		if was and not o.air:
			if o.get("tum", false):
				if o.get("bo", 0) < 1 and o.v.length() > 5: o["bo"] = 1; o.v.y = 4.5; o.v.x *= .45; o.v.z *= .45; o.air = true
				else: o["tum"] = false; o["bo"] = 0; o.stun = .36; o.safe = maxf(o.safe, 1.2); snd("hit", .7)
			elif o.get("dive", false): o["dive"] = false; o.stun = .3; o["flat"] = time + .3; fx("burst", [o.p, CREAM, 5])
		if soap and not o.air and o.v.z > -13: o.v.z -= 24 * dt
		if piece(o.p.z): obstacles(i, o, piece(o.p.z))
func after(i: int, o: Dictionary, mid: float, running: int) -> void:
		var low := ground(o.p.z) - 7
		if o.p.y < low or (o.p.z > mid + 34 and running > 1):
			if o.p.y >= low: fx("at", [Vector3(o.p.x, o.p.y, mid), ["Taxi!", "Taxi!"], col(i)]); snd("boost"); best[i] = minf(best[i], mid + 12)
			else: snd("splash"); fx("burst", [o.p + Vector3.UP * 3, col(i), 12])
			var b := back(best[i]); o.p = Vector3(clampf(o.p.x, -2, 2), ground(b) + 4, b); o.v = Vector3.ZERO; o.stun = 0.0; o.safe = 1.0; o["tum"] = false; o["dive"] = false
		if not o.air: best[i] = minf(best[i], o.p.z)
		if home(o): finish(i, o)
func home(o: Dictionary) -> bool: return o.p.z < goal
func hands(i: int, o: Dictionary, p: Pad, dt: float) -> void:       # hold on to somebody: both get slower, after a moment the hands slip
	o["slow"] = 1.0 if o.get("held", 0.0) < time else .42; o["gr"] = false
	if not p.down(2) or o.stun > 0: o["gt"] = 0.0; return
	o["gr"] = true; var f := Vector3(sin(o.f), 0, cos(o.f))
	if o.get("gc", 0.0) > time: return
	for j in alive():
		if j == i or j in done or pl[j].safe > 0: continue
		var v: Vector3 = pl[j].p - o.p
		if absf(v.y) < 1.2 and Vector2(v.x, v.z).length() < 1.7 * kn("size") and v.normalized().dot(f) > .3:
			if o.get("gt", 0.0) == 0: snd("pop", .7); fx("act", [j, "hurt"])
			pl[j]["held"] = time + .1; o["slow"] = .55; o["gt"] = o.get("gt", 0.0) + dt; pl[j].v += (o.p - pl[j].p).normalized() * 9 * dt
			if o.gt > 1.1: o["gt"] = 0.0; o["gc"] = time + 1.6; pl[j].v += f * 6; snd("whoosh")
			return
func pack() -> void:
	super()
	for i in S.p: var o: Dictionary = pl[i]; S.p[i][2] |= DIVE * int(o.get("dive", false) or o.get("flat", 0.0) > time) | TUMBLE * int(o.get("tum", false)) | GRAB * int(o.get("gr", false))
func finish(i: int, o: Dictionary) -> void:
	done.append(i); snd("right"); snd("win" if done.size() == 1 else "ding"); fx("say", ["%d. %s" % [done.size(), nam(i)], col(i)]); fx("fin", [i, done.size()]); o.f = 0.0; o.air = false
	o.p = Vector3([0.0, -2.2, 2.2, -4.3, 4.3, -5.4, 5.4, 0.0, 1.2, -1.2, 2.6, -2.6][mini(done.size(), 12) - 1], K.y + [1.8, 1.2, .8, 0.0, 0.0, 0.0, 0.0, 0.0][mini(done.size(), 8) - 1], goal - 6.5 + (2.0 if done.size() > 5 else 0.0))
func back(z: float) -> float:
	var b := 0.0
	for q in pc: if z < q[1] + 2: b = q[1] + 2
	return b
func seesaws(dt: float) -> void:
	var n := 0
	for q in pc:
		if q[0] != "see": continue
		for k in 3:
			var load_ := 0.0
			for i in all(): var o: Dictionary = pl[i]; if o.on and not o.air and int((q[1] - o.p.z) / 6.2) == k and piece(o.p.z) == q: load_ += o.p.x; o.v.x += sin(tilt[n][0]) * 16 * dt
			var t: Array = tilt[n]; t[1] += (-load_ * .30 - t[0] * 1.3 - t[1] * 1.6) * dt; t[0] = clampf(t[0] + t[1] * dt, -.5, .5); n += 1
			if absf(t[0]) >= .5: t[1] = 0.0
	S["w"] = tilt.map(func(v: Array) -> float: return v[0])

func kick(i: int, v: Vector3) -> void: if pl[i].safe <= 0: push(i, v if kn("fric") > .5 else v * Vector3(.6, 1, .35), .6); pl[i].safe = .5; snd("hit"); pl[i]["tum"] = true; pl[i]["bo"] = 0; pl[i]["dive"] = false
func danger(q: Array, p: Vector2, y: float, t: float, r: float) -> Vector3:      # p = x and d, y above the track: the push somebody gets there at that time, or zero
	match q[0]:
		"bars":
			for k in 3:
				var rel := p - Vector2(0, 3 + k * 5); if rel.length() > 5.6: continue
				var ax := Vector2.from_angle(bar_a(q, k, t)); if y < .95 and rel.distance_to(ax * clampf(rel.dot(ax), -4.6, 4.6)) < r + .25: var u := ax.orthogonal() * signf(rel.dot(ax.orthogonal())); return Vector3(u.x * 11, 8, -u.y * 11)
		"hammers": for k in 4: if absf(p.y - 2 - k * 4) < .8 + r * .5 and y < 2.2 and absf(p.x - sin(ham_x(q, k, t)) * 5.2) < 1.1 + r: return Vector3(signf(cos(t * 1.6 + k * 1.3 + q[3])) * 15, 8, 3)
		"balls": for k in 4: var dx := p.x - ball_x(q, k); if y < 2 and Vector2(dx, p.y - q[2] + ball_z(q, k, t)).length() < 1.2 + r: return Vector3(signf(dx) * 7, 6, 4.5)
		"pistons": for k in 4: var side := 1.0 if (k + q[3]) % 2 else -1.0; var w := pist(q, k, t) / 2; if y < 1.6 and absf(p.y - 2.6 - k * 4) < .75 + r * .8 and absf(p.x - side * (W - w)) < w + r * .8: return Vector3(-side * 9.5, 6, 1)
		"belts": for k in 4: if belt(q, k * 4 + 1.0).x and absf(p.y - k * 4 - 2) < .8 + r and y < 1.3: for j in 2: if absf(p.x - crate_x(q, k, j, t)) < .8 + r: return Vector3(signf(p.x - crate_x(q, k, j, t)) * 9, 6, 2)
		"soap": for k in 6: var u := p - duck(q, k, t); if y < 1.5 and u.length() < .95 + r: u = u.normalized() * 11; return Vector3(u.x, 6, -u.y * .6)
		"wind": for k in 4: var u := p - knob_(q, k); if y < 3.4 and u.length() < .95 + r: u = u.normalized() * 10; return Vector3(u.x, 4, -u.y)
		"stack":
			var s := int((p.y - 1) / 3.5); if p.y > 1 and s < 4: for c in 4: var e := drawer(q, s, c, t); if e > .4 and absf(p.x + 4.5 - c * 3) < 1.3 + r * .7 and p.y > 1 + (s + 1) * 3.5 - e - r and y + lerpf(q[4], q[5], clampf(p.y / q[2], 0, 1)) - q[4] < 1.5 * (s + 1) + 1.2: return Vector3(0, 5, 6.5)
	return Vector3.ZERO
func obstacles(i: int, o: Dictionary, q: Array) -> void:
	var d: float = q[1] - o.p.z; var r := rad(); var v := danger(q, Vector2(o.p.x, d), o.p.y - ground(o.p.z), time, r)
	if v: kick(i, v); return
	match q[0]:
		"doors", "gates":
			var g: bool = q[0] == "gates"; var x := clampi(floori((o.p.x + 6) / (4.0 if g else 3.0)), 0, 2 if g else 3)
			for k in 3:
				var dz: float = d - 3 - k * 4.5
				if absf(dz) >= r + .2 or o.p.y > ground(o.p.z) + 2.6 or (gate_y(q, k, x, time) > 1.5 if g else open(q, k, x)): continue
				o.p.z = q[1] - 3 - k * 4.5 + (r + .2) * (1 if dz < 0 else -1)
				if o.v.z < -5 and dz < 0: fx("act", [i, "hurt"]); snd("hit"); o.stun = .35
				if dz < 0: o.v.z = maxf(0, o.v.z)
		"belts": if not o.air: o.p += belt(q, d) / 60.0
		"spin": if not o.air and d > 2 and d < q[2] - 2: var c2 := Vector2(o.p.x, d - q[2] / 2).rotated(1.5 / 60.0 * (1 if q[3] % 2 else -1)); o.p.x = c2.x; o.p.z = q[1] - q[2] / 2 - c2.y
		"wind":
			if d > 2.3 and d < 15.7 and o.p.y < q[4] + 3.6:
				var up: float = clampf((q[4] + 2.2 + sin(time * 2 + i) * .4 - o.p.y) * 5, -3, 7); o.v.y = move_toward(o.v.y, up, 75 / 60.0); o.air = true; o.v.x += gust(q, time) / 60.0
		"logs": if not o.air and d > 2 and d < 16: o.p.x += roll(q, o.p.x) / 60.0
		"plates": if not o.air and d > 2 and d < 16.4: var k := clampi(int((d - 2) / 3.6), 0, 3); o.p.x += plate_x(q, k, time) - plate_x(q, k, time - 1 / 60.0)
		"flip":
			for k in 6:
				var c := Vector2(-4 + k % 3 * 4, 4.2 + k / 3 * 6.2)
				if not o.air and o.safe <= 0 and pop_(q, k, time) < .12 and absf(o.p.x - c.x) < 1.7 and absf(d - c.y) < 1.6:
					var good: bool = (k + q[3]) % 2 == 0; o.v = Vector3(o.v.x * .3, 12, -13 if good else 11); o.air = true; o.stun = 0.0; o.safe = .5; snd("boost" if good else "hit", 1.1); fx("act", [i, "jump" if good else "hurt"]); if not good: o["tum"] = true; o["bo"] = 0
		"tramp": if not o.air and d > 1.6 and d < 16.4: o.v.y = BOUNCE; o.air = true; o.stun = 0.0; fx("act", [i, "jump"]); fx("tramp", [o.p]); snd("jump", 1.3)
func rank() -> Array: var a := ids.filter(func(i: int) -> bool: return not i in done); a.sort_custom(func(x: int, y: int) -> bool: return best[x] < best[y]); return (done + a).map(func(i: int) -> Array: return [i])
func chip(id: int) -> String: return "" if not S.has("d") else "%d." % (S.d.find(id) + 1) if id in S.d else "%d%%" % clampi(roundi(S.p[id][0].z / K.g * 100), 0, 99)

# ---------------------------------------------------------------- bots: try a few ideas in their head and take the first one that does not hurt
func bot(id: int, p: Pad, _dt: float) -> void:
	var o: Dictionary = pl[id]; if id in done: return
	if o.p.z < mem(id, "z", 1e9) - .4: remember(id, "z", o.p.z); remember(id, "t", time)
	if o.p.z > mem(id, "z", 0.0) + 6: remember(id, "z", o.p.z)
	var ice := clampf(1.2 - kn("fric"), 0, 1); var stuck: float = time - mem(id, "t", 0.0); var q := piece(o.p.z - .8)
	if id < 0 and time > 3 and rng.randf() < .0022: p.tap(1)          # the crowd is clumsy
	if q.is_empty(): var c := sin(id * 3.1) * 2.5; p.move = Vector2(clampf((c - o.p.x) * .4, -.5, .5), -1).limit_length(1); return
	var d: float = q[1] - o.p.z; var x := clampf(o.p.x, -4.2, 4.2); var hold := false; var slow := 1.0
	match q[0]:
		"gaps":
			for k in 3:
				if d >= 6 * k + 5.4 or d <= 6 * k - 1.5: continue
				if k % 2: x = gapx(q, k); hold = absf(x - o.p.x) + absf(o.v.x) * ice * .3 > .9 and d > 6 * k + (1.9 if ice < .5 else .2)
				elif d > 6 * k + 2.2 and not o.air: p.tap(0)
				break
		"bridge": x = sin((d + 1.0) * .45 + q[3]) * 3.2; slow = .8
		"spin": x = 0
		"wind":
			for k in 4: var u := knob_(q, k); if u.y > d - .9 and u.y < d + 2.6: x = u.x + (2.3 if o.p.x > u.x and u.x < 2.8 or u.x < -2.8 else -2.3); break
			x = clampf(x, -3.6, 3.6)
		"logs": x = (2.9 if o.p.x > 0 else -2.9) - roll(q, o.p.x) * .25; p.move = Vector2(clampf((x - o.p.x) * 1.6 - roll(q, o.p.x) * .13 if d > 1.5 else (x - o.p.x) * 1.5, -1, 1), -1 if d > 1.9 or absf(x - o.p.x) < .8 else -.2).limit_length(1); return
		"plates":
			var k := clampi(int(floor((d - 2) / 3.6)) + 1, 0, 4); var on_: bool = k > 0 and not o.air
			if k < 4:
				x = clampf(plate_x(q, k, time + .15), -5, 5); hold = absf(x - o.p.x) > 1.5 and fposmod(d - 2, 3.6) > (2.5 if k else 1.2)
				if on_: var me_x := plate_x(q, k - 1, time); x = clampf(x, me_x - 1.8, me_x + 1.8)
			else: x = o.p.x
		"flip": for k in 6: if (k + q[3]) % 2 and absf(4.2 + k / 3 * 6.2 - d - 1.5) < 2.4 and absf(-4 + k % 3 * 4 - o.p.x) < 1.9 and id % 3: x = o.p.x + (2.5 if o.p.x < -3 or o.p.x > -4 + k % 3 * 4 and o.p.x < 3 else -2.5)
		"stack":
			var r := int((d + 2.5) / 3.5); var lip := 1 + r * 3.5 - d
			if r < 4 and d > 1 or d <= 1:
				var s := int((d - 1) / 3.5); var c := clampi(roundi((o.p.x + 4.5) / 3), 0, 3)
				if d > 1 and s < 4 and drawer(q, s, c, time + .35) > .3: hold = fmod(d - 1, 3.5) > .7; x = -4.5 + (c + (1 if c < 1 or c < 3 and id % 2 else -1)) * 3
			if lip < 1.0 and lip > -.2 and not o.air and not hold: p.tap(0)
		"see":
			var k := int((d + .8) / 6.2); if k < 3: x = clampf(tilt_of(q, k) * 7 + sin(id * 2.0), -3.5, 3.5)
			if fmod(d, 6.2) > 4.6 and not o.air: p.tap(0)
		"doors": for k in 3: if d < 3 + k * 4.5: x = nearest_door(q, k, o.p.x); hold = absf(x - o.p.x) > 1.1 and d > 1.6 + k * 4.5; break
		"gates":
			for k in 3:
				if d > 3 + k * 4.5: continue
				var bd := INF; var tt: float = clampf((3 + k * 4.5 - d) / RUN, .05, .6)
				for i in 3: var c := -4.0 + i * 4; var w := absf(c - o.p.x) + (0.0 if gate_y(q, k, i, time + tt) > 1.7 else 6.0); if w < bd: bd = w; x = c + sin(id) * .8
				hold = d > 1.7 + k * 4.5 and (absf(x - o.p.x) > 1.5 or bd >= 6); break
		"piano":
			var r := int((d + .9) / 3.0)
			if r < 4:
				var bd := INF; var h: float = o.p.y - q[4]
				for c in 4: var u: float = key_y(q, r, c, time + .2) - q[4]; var w := absf(-4.5 + c * 3 - o.p.x) * .3 + maxf(0, u - h - 1.5) * 5; if w < bd: bd = w; x = -4.5 + c * 3 + sin(id * 5.0) * .7
				hold = absf(x - o.p.x) > 1.4 and fmod(d, 3.0) > 1.6
			if fmod(d, 3.0) > 2.0 and not o.air and not hold: p.tap(0)
		"tramp":
			var k := clampi(int(ceil((d - 4 + (1.0 if o.air else .3)) / 5.0)), 0, 3); var to := Vector2(0, 18.0)
			if k < 3: var bd := INF; for c: float in pads(q, k): if absf(c - o.p.x) < bd: bd = absf(c - o.p.x); to = Vector2(c, 4 + k * 5)
			if not o.air:
				p.move = Vector2(clampf(to.x - o.p.x, -1, 1), 0 if absf(to.x - o.p.x) > 1.0 and d > .3 else -1); if d > 1.0 or o.v.z < -5.5 and d > .7: p.tap(0)
			else: var h := maxf(.0, o.p.y - q[4]); var g := 30.0 * kn("grav"); var T := maxf(.12, (o.v.y + sqrt(maxf(0, o.v.y * o.v.y + 2 * g * h))) / g); p.move = (Vector2(to.x - o.p.x, d - to.y) / T / (RUN * kn("speed"))).limit_length(1)
			return
	if q[0] in ["bars", "hammers", "balls", "pistons", "belts", "soap", "wind"] and stuck < 5:
		if time > mem(id, "n", 0.0): remember(id, "n", time + rng.randf_range(.1, .2)); remember(id, "i", plan(id, q, d) if rng.randf() < .9 else 0)
		match mem(id, "i", 0):
			1: x = o.p.x - 3.0
			2: x = o.p.x + 3.0
			3: if not o.air: p.tap(0); remember(id, "i", 0)
			4: hold = true
		x = clampf(x, -5.0, 5.0)
	if stuck > 5: hold = false; x += sin(time * 3 + id) * 2 if q[0] != "bridge" else 0.0; if rng.randf() < .04: p.tap(0)
	if stuck > 7: remember(id, "t", time - 2)
	p.move = Vector2(clampf((x - o.p.x) * 1.1 - o.v.x * ice * .3, -1, 1), (clampf(-o.v.z * .2, 0, 1) * ice if hold else -1.0)).limit_length(1) * slow
	if not hold and absf(x - o.p.x) > 1.6 and q[0] in ["bridge", "see"]: p.move = Vector2(clampf((x - o.p.x) - o.v.x * ice * .35, -1, 1), -.25 if ice < .5 else clampf(-o.v.z * .3, 0, 1))
	if rng.randf() < .0015 and q[0] in ["bars", "belts", "doors"]: p.tap(1)
func plan(id: int, q: Array, d: float) -> int:                 # 0 run, 1 left, 2 right, 3 jump, 4 wait
	var o: Dictionary = pl[id]; var r := rad() + .12; var order := [0, 1, 2, 3, 4] if rng.randf() < .5 else [0, 2, 1, 3, 4]
	if q[0] == "bars": order = [0, 3, 1, 2, 4]
	for w: int in order:
		if w == 3 and o.air or w == 1 and o.p.x < -4.4 or w == 2 and o.p.x > 4.4: continue
		var ok := true
		for s in 7:
			var t := (s + 1) * .1; var v := Vector2([0.0, -6.2, 6.2, 0.0, 0.0][w], [7.0, 4.5, 4.5, 7.0, 0.0][w]) * kn("speed"); var y: float = o.p.y - ground(o.p.z) if w != 3 else JUMP * t - 15 * kn("grav") * t * t
			if q[0] == "soap": v.y = 12
			if q[0] == "wind": v.x = clampf(o.v.x + v.x * t * 2, -6, 6); y = o.p.y - q[4]
			if danger(q, Vector2(clampf(o.p.x + v.x * t, -5, 5), d + v.y * t), y, time + t, r): ok = false; break
		if ok: return w
	if q[0] in ["balls", "wind"]: return 1 if (o.p.x > 0) != (rng.randf() < .2) else 2
	return 0 if rng.randf() < .3 else 4
func nearest_door(q: Array, r: int, x: float) -> float:
	var b := 0.0; var bd := INF
	for i in 4: if open(q, r, i) and absf(-4.5 + i * 3 - x) < bd: bd = absf(-4.5 + i * 3 - x); b = -4.5 + i * 3
	return b

# ---------------------------------------------------------------- picture
static var _tx := {}
# Bakes everything that never moves inside root into one or two meshes (colours go into the vertices). Figures, patterns, glass and labels stay.
static var _low := {}
static func _coarse(m: Mesh, sc: float) -> Array:
	var r := 0.0; var o: PrimitiveMesh = null
	if m is SphereMesh: r = m.radius * sc
	elif m is CylinderMesh: r = maxf(m.top_radius, m.bottom_radius) * sc
	elif m is CapsuleMesh: r = m.radius * sc
	elif m is TorusMesh: r = m.outer_radius * sc
	else: return m.surface_get_arrays(0) if m.get_surface_count() == 1 else []
	var n := 10 if r < .22 else 14 if r < .6 else 20; var key := [m, n]
	if _low.has(key): return _low[key]
	o = m.duplicate()
	if m is TorusMesh: o.rings = n + 4; o.ring_segments = 8
	else: o.radial_segments = mini(n, m.radial_segments); if not m is CylinderMesh: o.rings = 4 if m is CapsuleMesh else n / 2
	_low[key] = o.get_mesh_arrays(); return _low[key]
static func puffs(p: CPUParticles3D, r: float) -> void: var m := SphereMesh.new(); m.radius = r; m.height = r * 2; m.radial_segments = 8; m.rings = 4; p.mesh = m; p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF          # cheap round particles
static func merge(root: Node3D, shadow := true) -> void:
	var g := {}
	for x: Node in root.find_children("*", "MeshInstance3D", true, false):
		var n := x as MeshInstance3D; var m := n.material_override as StandardMaterial3D
		if n.mesh == null or m == null or m.albedo_texture or m.transparency or m.cull_mode == BaseMaterial3D.CULL_DISABLED: continue
		var t := n.transform; var u: Node = n.get_parent(); var ok := n.visible
		while u != root and ok:
			ok = not u is Fig and (not u is Node3D or (u as Node3D).visible); if u is Node3D: t = (u as Node3D).transform * t
			u = u.get_parent()
		if not ok: continue
		var a := _coarse(n.mesh, t.basis.get_scale().abs()[t.basis.get_scale().abs().max_axis_index()]); if a.is_empty(): continue
		var k := 2 if m.metallic > .2 else 0 if m.roughness < .4 else 1
		if not g.has(k): g[k] = [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedInt32Array()]
		var b: Array = g[k]; var i0: int = b[0].size(); var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var ns: PackedVector3Array = a[Mesh.ARRAY_NORMAL]; var nb := t.basis.inverse().transposed(); var c := m.albedo_color
		if m.emission_enabled: c = c.lightened(.15)
		b[0].append_array(t * vs); var nn := PackedVector3Array(); nn.resize(ns.size()); for q in ns.size(): nn[q] = (nb * ns[q]).normalized()
		b[1].append_array(nn); var cc := PackedColorArray(); cc.resize(vs.size()); cc.fill(c); b[2].append_array(cc)
		var ix := PackedInt32Array()
		if a[Mesh.ARRAY_INDEX] == null: ix.resize(vs.size()); for q in ix.size(): ix[q] = q
		else: ix = a[Mesh.ARRAY_INDEX].duplicate()
		if t.basis.determinant() < 0: for q in range(0, ix.size(), 3): var w := ix[q]; ix[q] = ix[q + 1]; ix[q + 1] = w
		for q in ix.size(): ix[q] += i0
		b[3].append_array(ix); n.mesh = null
	for k: int in g:
		var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = g[k][0]; arr[Mesh.ARRAY_NORMAL] = g[k][1]; arr[Mesh.ARRAY_COLOR] = g[k][2]; arr[Mesh.ARRAY_INDEX] = g[k][3]
		var me := ArrayMesh.new(); me.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		if not _low.has(k): var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.vertex_color_is_srgb = true; m.roughness = [.3, .65, .25][k]; m.metallic = .45 if k == 2 else 0.0; m.rim_enabled = true; m.rim = .3; _low[k] = m
		var mi := Make.add(root, me, _low[k]); if not shadow: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
static func pattern(kind: String, a: Color, b: Color, s := .25, local := false, rough := .7) -> StandardMaterial3D:       # a drawn pattern on everything: stripes, checks, dots, planks, tape
	var key := "%s|%s|%s|%s|%s" % [kind, a.to_html(), b.to_html(), s, local]
	if _tx.has(key): return _tx[key]
	var im := Image.create(64, 64, false, Image.FORMAT_RGB8)
	for y in 64: for x in 64:
		var u := false
		match kind:
			"stripes": u = y % 32 < 16
			"tape": u = (x + y) % 32 < 16
			"check": u = (x / 32 + y / 32) % 2 == 0
			"dots": u = Vector2(x % 32 - 16, (y + (x / 32) * 16) % 32 - 16).length() < 6.5
			"planks": u = y % 32 < 2 or (x + (y / 32) * 32) % 64 < 1
			"chev": u = (y + absi(x - 32)) % 64 < 12
		im.set_pixel(x, y, a if u else b)
	im.generate_mipmaps(); var m := StandardMaterial3D.new(); m.albedo_texture = ImageTexture.create_from_image(im); m.uv1_triplanar = true; m.uv1_world_triplanar = not local; m.uv1_scale = Vector3.ONE * s; m.roughness = rough; m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_tx[key] = m; return m
const RED := Color("#d23f2e"); const CREAM := Color("#eadfc6")
func put(kind: String, n: Node3D, q: Array, k: int) -> Node3D:
	if n.get_parent() == null: add_child(n)
	ob.append([kind, n, q, k]); return n
func at(q: Array, x: float, d: float, h := 0.0) -> Vector3: return Vector3(x, lerpf(q[4], q[5], clampf(d / q[2], 0, 1)) + h, q[1] - d)
func deck(a: float, b: float, y0: float, y1: float, m: Material, trim := CREAM) -> void:       # a piece of track from z a to z b
	var l := Vector2(a - b, y1 - y0).length(); var n := Node3D.new(); n.position = Vector3(0, (y0 + y1) / 2, (a + b) / 2); n.rotation.x = atan2(y1 - y0, a - b); add_child(n)
	Make.add(n, Make.round_box(Vector3(W * 2, .9, l), .15), m, Vector3(0, -.45, 0)); for x: float in [-W, W]: Make.add(n, Make.round_box(Vector3(.34, .5, l + .02), .12), Make.mat(trim, .5), Vector3(x, -.2, 0))
func build() -> void:
	pc = K.p; goal = K.g; var th: Array = THEMES[K.t]; Make.world(self, th[0], th[1], false); camera(Vector3(0, 13, 15), Vector3(0, .4, -3), 46)
	var rest := pattern("check", th[3], (th[3] as Color).darkened(.13), .25); deck(5, -6, 0, 0, rest); var i := 0; var bar := pattern("tape", RED, CREAM, .55, true, .4)
	for q in pc:
		var z: float = q[1]; var c: Color = th[2][i % 4]; var y: float = q[4]; var m := pattern(["stripes", "dots", "planks", "check"][(i + K.t) % 4], c.lightened(.09), c, .22); i += 1
		match q[0]:
			"gaps":
				for k in 3:
					deck(z - k * 6, z - k * 6 - 2.9, y, y, m); deck(z - k * 6 - 5.4, z - k * 6 - 6, y, y, m, RED)
					Make.box(self, Vector3(W * 2, .05, .22), RED, Vector3(0, y, z - k * 6 - 2.75), .02)
					if k % 2: Make.add(self, Make.round_box(Vector3(2.9, .6, 2.6), .1), pattern("planks", Color("#6b432b"), Color("#a8713f"), .4), Vector3(gapx(q, k), y - .3, z - k * 6 - 4.15))
			"bridge": for k in int(q[2]): Make.box(self, Vector3(3.2, .45, .92), Color("#a8713f") if k % 2 else Color("#96612f"), Vector3(sin((k + .5) * .45 + q[3]) * 3.2, y - .225, z - k - .5), .1); if k % 3 == 0: for s: float in [-1.75, 1.75]: Make.add(self, Make.pill(.13, 1.0), Make.mat(RED), Vector3(sin((k + .5) * .45 + q[3]) * 3.2 + s, y + .1, z - k - .5))
			"spin":
				deck(z, z - 2, y, y, m); deck(z - q[2] + 2, z - q[2], y, y, m); var n := put("spin", Make.add(self, Make.tube(4.95, 4.7, .8, 48), Make.mat(c.darkened(.25), .3), Vector3(0, y - .4, z - q[2] / 2)), q, 0)
				Make.add(n, Make.tube(4.6, 4.6, .82, 48), Make.mat(Color("#2b2430"), .25)); for k in 5: Make.add(n, Make.ring(1.2 + k * .72, 1.24 + k * .72), Make.mat(Color("#4a4152"), .3), Vector3(0, .4, 0), Vector3(1, .2, 1))
				Make.add(n, Make.tube(1.05, 1.05, .84, 32), Make.mat(c, .4)); Make.box(n, Vector3(.5, .02, 1.4), CREAM, Vector3(.4, .42, 0), .01); Make.box(n, Vector3(.35, .03, 3.2), CREAM, Vector3(0, .41, 3.0), .01)
			"see": for k in 3: var n := Node3D.new(); n.position = Vector3(0, y, z - k * 6.2 - 2.6); put("see", n, q, k); Make.add(n, Make.round_box(Vector3(W * 2 + .4, .4, 5.2), .15), pattern("stripes", [c, th[2][(i + k) % 4]][k % 2].lightened(.1), [c, th[2][(i + k) % 4]][k % 2], .2, true), Vector3(0, -.2, 0)); Make.add(self, Make.tube(.1, 1.3, 1.6, 4), Make.mat(CREAM), Vector3(0, y - 1.2, z - k * 6.2 - 2.6), Vector3(1, 1, 2.4)); for s: float in [-W, W]: Make.box(n, Vector3(.5, .5, 5.3), RED, Vector3(s, -.15, 0), .15)
			"tramp":
				deck(z, z - 1.6, y, y, m); deck(z - 16.4, z - 18, y, y, m); Make.box(self, Vector3(W * 2, .05, .22), RED, Vector3(0, y, z - 1.45), .02)
				for k in 3: for x: float in pads(q, k): var n := Node3D.new(); n.position = Vector3(x, y - .1, z - 4 - k * 5); put("tramp", n, q, k); Make.add(n, Make.tube(1.7, 1.45, .9, 32), Make.mat(th[2][k]), Vector3(0, -.5, 0)); Make.add(n, Make.ring(1.45, 1.8), Make.mat(CREAM), Vector3(0, -.02, 0)); Make.add(n, Make.tube(1.5, 1.5, .1, 32), pattern("tape", c.lightened(.25), CREAM, .4, true), Vector3(0, -.02, 0)); Make.add(n, Make.tube(.22, .3, 14), Make.mat(CREAM.darkened(.2)), Vector3(0, -8, 0))
			"piano": 
				for r in 4: for k in 4: put("key", Make.add(self, Make.round_box(Vector3(2.92, 5, 2.92), .12), Make.mat(CREAM if (r + k) % 2 else c, .3), Vector3(-4.5 + k * 3, 0, z - r * 3 - 1.5)), q, r * 4 + k)
				deck(z - 12, z - 15, q[5], q[5], m)
			"soap":
				var so := Make.mat(Color("#7fc4d6"), .06); deck(z, z - q[2], y, q[5], so, Color("#e3a2b4")); var g := RandomNumberGenerator.new(); g.seed = q[3]
				var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = Make.ball(.5); mm.instance_count = 90
				for k in 90: var d: float = g.randf() * q[2]; var e: bool = k % 3 > 0; mm.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3(1, .7, 1) * g.randf_range(.3, 1.6 if e else .5)), at(q, signf(g.randf() - .5) * g.randf_range(5.6, 6.5) if e else g.randf_range(-5, 5), d, .02)))
				var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = Make.mat(Color("#dfeef2"), .2); add_child(mi)
				for k in 6: var n := Node3D.new(); put("duck", n, q, k); var ye := Make.mat(Color("#e3b02c")); Make.add(n, Make.ball(.95), ye, Vector3(0, .7, 0), Vector3(1, .8, 1.15)); Make.add(n, Make.ball(.6), ye, Vector3(0, 1.75, .35)); Make.add(n, Make.ball(.26), Make.mat(Color("#d9662a")), Vector3(0, 1.65, .98), Vector3(1.3, .5, 1)); for s: float in [-.24, .24]: Make.add(n, Make.ball(.1), Make.mat(Color("#1b1210"), .1), Vector3(s, 1.92, .86))
			"wind":
				deck(z, z - 2.5, y, y, m, RED); deck(z - 15.5, z - 18, y, y, m)
				for k in 6: var p := Vector3(-4 + k % 3 * 4, y - 4, z - 5.8 - k / 3 * 6.4); Make.add(self, Make.ring(1.75, 2.1), Make.mat(CREAM, .4), p); Make.add(self, Make.tube(1.95, 1.5, 1.4, 24), Make.mat(Color("#5d6a78"), .4), p + Vector3.DOWN * .9); var n := put("wind", Node3D.new(), q, k); n.position = p; for b in 4: Make.add(n, Make.round_box(Vector3(.55, .08, 1.7), .04), Make.mat([RED, UI.TEAL][k % 2], .3), Vector3.ZERO.rotated(Vector3.UP, b * PI / 2) + Vector3(0, 0, .85).rotated(Vector3.UP, b * PI / 2), Vector3.ONE, Vector3(.25, b * PI / 2, 0)); Make.add(n, Make.ball(.3), Make.mat(UI.GOLD, .3))
				for k in 4: var u := knob_(q, k); Make.add(self, Make.ball(.95), pattern("stripes", th[2][k % 4], CREAM, .4, true, .35), Vector3(u.x, y + 1.9, z - u.y)); Make.add(self, Make.tube(.06, .06, 9), Make.mat(CREAM), Vector3(u.x, y - 3, z - u.y))
				for k in 18: put("gust", Make.add(self, Make.pill(.03, .9), Make.mat(Color(1, 1, 1), .5, .4), Vector3(-5.5 + k % 6 * 2.2, 0, z - 3.3 - k * .66)), q, k)
			"logs":
				deck(z, z - 2, y, y, m); deck(z - 16, z - 18, y, y, m)
				for s: float in [-2.9, 2.9]: var n := put("log", Node3D.new(), q, 0); n.position = Vector3(s, y - 2.5, z - 9); Make.add(n, Make.tube(2.5, 2.5, 13.9, 40), pattern("planks", Color("#8a5a35"), Color("#c08a4f"), .35, true), Vector3.ZERO, Vector3.ONE, Vector3(PI / 2, 0, 0)); for e: float in [-6.6, 0.0, 6.6]: Make.add(n, Make.tube(2.53, 2.53, .5, 40), Make.mat([RED, UI.TEAL][int(s > 0)], .35), Vector3(0, 0, e), Vector3.ONE, Vector3(PI / 2, 0, 0)); for a in 4: for w in 3: Make.add(n, Make.ball(.2), Make.mat(CREAM), Vector3(0, 2.42, -3.5 + w * 3.5).rotated(Vector3.BACK, a * PI / 2 + w))
			"plates":
				deck(z, z - 2, y, y, m, RED); deck(z - 16.4, z - 18.4, y, y, m)
				for k in 4: var n := put("plate", Node3D.new(), q, k); n.position = Vector3(0, y, z - 2 - k * 3.6 - 1.62); Make.add(n, Make.round_box(Vector3(4.6, .5, 3.25), .15), pattern("check", th[2][k % 4].lightened(.1), th[2][k % 4], .4, true), Vector3(0, -.25, 0)); Make.add(n, Make.round_box(Vector3(4.75, .22, 3.4), .1), Make.mat(CREAM), Vector3(0, -.4, 0)); Make.add(self, Make.pill(.14, 13), Make.mat(Color("#5d6a78"), .3, 0, .5), Vector3(0, y - .75, z - 2 - k * 3.6 - 1.62), Vector3.ONE, Vector3(0, 0, PI / 2)); for e: float in [-1.6, 1.6]: Make.add(n, Make.ball(.24), Make.mat(UI.GOLD, .3), Vector3(e, -.68, 0))
			"stack":
				deck(z, z - 1, y, y, m)
				for r in 4:
					var h := y + (r + 1) * 1.5; var zz := z - 1 - r * 3.5; var e: float = 3.5 if r < 3 else 5.5; Make.add(self, Make.round_box(Vector3(W * 2, 1.5 + 4, e), .12), Make.mat((th[2][(r + i) % 4] as Color).darkened(.1), .5), Vector3(0, h - 2.75, zz - e / 2)); Make.add(self, Make.round_box(Vector3(W * 2 + .2, .16, e), .07), m, Vector3(0, h - .06, zz - e / 2)); Make.box(self, Vector3(W * 2 + .1, .2, .3), CREAM, Vector3(0, h - .06, zz - .1), .08)
				for r in 4: for k in 4: if r < 3: var n := put("drawer", Make.add(self, Make.round_box(Vector3(2.7, 1.15, 2.6), .08), pattern("planks", Color("#8a5a35"), Color("#b98450"), .5, true), Vector3(-4.5 + k * 3, y + (r + 1) * 1.5 + .72, 0)), q, (r + 0) * 4 + k); Make.add(n, Make.ball(.2), Make.mat(UI.GOLD, .25), Vector3(0, 0, 1.4))
			_: deck(z, z - q[2], y, q[5], m)
		match q[0]:
			"bars": for k in 3: var n := Node3D.new(); n.position = Vector3(0, y + .5, z - 3 - k * 5); put("bar", n, q, k); Make.add(n, Make.pill(.3, 9.4), bar, Vector3.ZERO, Vector3.ONE, Vector3(0, 0, PI / 2)); Make.add(n, Make.tube(.55, .7, 1.2), Make.mat(UI.GOLD, .3)); Make.add(n, Make.ball(.4), Make.mat(RED, .2), Vector3(0, .7, 0)); Make.add(self, Make.ring(4.55, 4.7), Make.mat(c.darkened(.35)), Vector3(0, y, z - 3 - k * 5), Vector3(1, .1, 1))
			"hammers":
				for k in 4: 
					var n := Node3D.new(); n.position = Vector3(0, y + 6.4, z - 2 - k * 4); put("ham", n, q, k); Make.add(n, Make.pill(.14, 5.6), Make.mat(Color("#8a5a35")), Vector3(0, -2.6, 0)); Make.add(n, Make.tube(1.0, 1.0, 1.5), Make.mat([RED, UI.TEAL][k % 2], .3), Vector3(0, -5.3, 0), Vector3.ONE, Vector3(0, 0, PI / 2)); for s: float in [-.85, .85]: Make.add(n, Make.tube(1.08, 1.08, .3), Make.mat(UI.GOLD, .3), Vector3(s, -5.3, 0), Vector3.ONE, Vector3(0, 0, PI / 2))
					put("frame", Make.add(self, Make.pill(.16, W * 2 + 2), Make.mat(Color("#8a5a35")), Vector3(0, y + 6.4, z - 2 - k * 4), Vector3.ONE, Vector3(0, 0, PI / 2)), q, k); for s: float in [-W - .7, W + .7]: put("frame", Make.add(self, Make.tube(.16, .2, 7.4), Make.mat(Color("#8a5a35")), Vector3(s, y + 2.8, z - 2 - k * 4)), q, k)
			"doors": for k in 3: for x in 4: var n := put("door", Make.add(self, Make.round_box(Vector3(2.8, 2.7, .34), .12), Make.mat(th[2][(k + i) % 4], .4), Vector3(-4.5 + x * 3, y + 1.35, z - 3 - k * 4.5)), q, k * 10 + x); Make.box(n, Vector3(2.0, .85, .1), CREAM, Vector3(0, .6, .15), .05); Make.box(n, Vector3(2.0, .85, .1), CREAM, Vector3(0, -.55, .15), .05); Make.add(n, Make.ball(.16), Make.mat(UI.GOLD, .2), Vector3(1.15, 0, .28))
			"gates":
				for k in 3:
					for x in 3: var n := put("gate", Make.add(self, Make.round_box(Vector3(3.7, 2.5, .3), .1), pattern("tape", UI.GOLD, Color("#3a2a24"), .5, true, .4), Vector3(-4 + x * 4, y + 1.25, z - 3 - k * 4.5)), q, k * 10 + x); Make.box(n, Vector3(3.8, .3, .42), RED, Vector3(0, -1.2, 0), .1)
					for x in 4: Make.add(self, Make.tube(.17, .17, 5.2), Make.mat(CREAM), Vector3(-6 + x * 4, y + 2.6, z - 3 - k * 4.5))
			"flip":
				for k in 6: var good: bool = (k + q[3]) % 2 == 0; var n := put("flip", Node3D.new(), q, k); n.position = Vector3(-4 + k % 3 * 4, y + .06, z - 4.2 - k / 3 * 6.2 + (1.5 if good else -1.5)); var s := -1.5 if good else 1.5; Make.add(n, Make.round_box(Vector3(3.3, .2, 3.1), .08), pattern("tape", Color("#4fae4a") if good else RED, CREAM, .5, true, .4), Vector3(0, .04, s)); var l := Make.label(n, "›", Vector3(0, .2, s), 420, CREAM, false); l.outline_size = 0; l.rotation = Vector3(-PI / 2, PI / 2 if good else -PI / 2, 0)
			"belts":
				for k in 4:
					var bv := belt(q, k * 4 + 1.0); var n := Node3D.new(); n.position = Vector3(0, y + .02, z - k * 4 - 2); put("belt", n, q, k); Make.box(self, Vector3(W * 2 - .5, .06, 3.8), Color("#3a3540"), Vector3(0, y, z - k * 4 - 2), .03)
					for j in 7: Make.label(n, "›", Vector3.ZERO, 260, UI.GOLD if bv.x else Color("#8fc7a2") if bv.z < 0 else RED.lightened(.2), false)
					for l: Label3D in n.get_children(): l.outline_size = 0; l.rotation = Vector3(-PI / 2, atan2(-bv.z, bv.x), 0)
					if bv.x: for j in 2: var b := put("crate", Make.add(self, Make.round_box(Vector3(1.7, 1.3, 1.7), .1), pattern("planks", Color("#8a5a35"), Color("#bf8c55"), .55, true), Vector3(0, y + .65, z - k * 4 - 2)), q, k * 10 + j); Make.box(b, Vector3(.4, 1.34, 1.74), RED, Vector3.ZERO, .05)
			"pistons": for k in 4: var n := put("pist", Make.add(self, Make.round_box(Vector3(10, 1.5, 1.5), .2), Make.mat([UI.ORANGE, UI.TEAL][k % 2], .3), Vector3(0, y + .8, z - 2.6 - k * 4)), q, k); Make.box(self, Vector3(1.0, 2.4, 2.2), Color("#4c4a52"), Vector3((1.0 if (k + q[3]) % 2 else -1.0) * (W + .8), y + .8, z - 2.6 - k * 4), .2); for s: float in [-5.0, 5.0]: Make.add(n, Make.round_box(Vector3(.5, 1.7, 1.7), .15), bar, Vector3(s, 0, 0))
			"balls": for k in 4: var n := put("ball", Make.add(self, Make.ball(1.25), pattern("stripes", [RED, Color("#2f6fc0"), Color("#d9a520"), Color("#3a9a50")][k], CREAM, .36, true, .35)), q, k); n.rotation.y = k
		deck(z - q[2], z - q[2] - 4, q[5], q[5], rest)
		for x: float in [-W - .1, W + .1]: Make.add(self, Make.tube(.09, .09, 3.0), Make.mat(CREAM), Vector3(x, q[5] + 1.5, z - q[2] - 2)); put("flag", Make.box(self, Vector3(1.1, .75, .06), th[2][i % 4], Vector3(x + signf(x) * .55, q[5] + 2.6, z - q[2] - 2), .03), q, 0)
	finish_line(th); scenery(th); make_figs()
	for f in ids: feet_[f] = -1
func finish_line(th: Array) -> void:
	var y: float = K.y; deck(goal + .1, goal - 10, y, y, pattern("check", Color("#ded6c4"), Color("#3a2f2c"), .5))
	for k in 3: Make.box(self, Vector3(2.1, [1.8, 1.2, .8][k], 2.0), [UI.GOLD, Color("#b9b4aa"), Color("#b5703c")][k], Vector3([0.0, -2.2, 2.2][k], y + [.9, .6, .4][k], goal - 6.5), .12); Make.label(self, str(k + 1), Vector3([0.0, -2.2, 2.2][k], y + [1.1, .6, .4][k], goal - 5.46), 90, UI.DARK, false)
	for x: float in [-6.4, 6.4]: Make.add(self, Make.tube(.4, .5, 5.6), pattern("tape", RED, CREAM, .5, true), Vector3(x, y + 2.8, goal)); Make.add(self, Make.ball(.6), Make.mat(UI.GOLD, .2), Vector3(x, y + 5.9, goal)); Make.add(self, Make.tube(.55, .3, 1.5), Make.mat(th[2][0]), Vector3(x, y + .8, goal - 4), Vector3.ONE, Vector3(-.3, 0, -signf(x) * -.5))
	Make.box(self, Vector3(13.4, 1.7, .5), RED, Vector3(0, y + 5, goal), .2); Make.label(self, L.t("FINISH", "ZIEL"), Vector3(0, y + 5.1, goal + .3), 130, UI.CREAM, false); for k in 12: Make.add(self, Make.ball(.13), Make.mat(Color("#ffe9a8"), .3, 1.4), Vector3(-6.05 + k * 1.1, y + 4.25, goal + .27))
func scenery(th: Array) -> void:                               # towers of junk left and right, legs under the track
	var g := RandomNumberGenerator.new(); g.seed = K.p[0][3] + 1; var kinds: Array = [Junk.TOYS, Junk.LAUNDRY, Junk.KITCHEN][K.t]; var j := Junk.new(); var z := 4.0; var n := 0
	while z > goal - 14:
		for s: float in [-1.0, 1.0]:
			var y := ground(z) - g.randf_range(1.0, 5.5); var x := s * g.randf_range(9.5, 13.5); var h := y + 15.0; var c: Color = th[2][g.randi() % 4]
			j.base = Transform3D(Basis(Vector3.UP, g.randf_range(-.4, .4)), Vector3(x, y - h / 2, z)); j.box(Vector3(4.2, h, 4.2), c.darkened(.12), Vector3.ZERO, Vector3.ZERO, .2); j.box(Vector3(4.5, .5, 4.5), c.lightened(.12), Vector3(0, h / 2 - .1, 0), Vector3.ZERO, .15); j.box(Vector3(4.24, .7, 4.24), CREAM, Vector3(0, h / 2 - 1.6, 0), Vector3.ZERO, .1)
			j.thing(kinds[g.randi() % kinds.size()], Vector3(x, y + .1, z), g.randf() * TAU, g.randf_range(1.0, 1.45), g.randi() % 7)
		for s: float in [-4.6, 4.6]: var y2 := ground(z) - .8; j.base = Transform3D(Basis(), Vector3(s, (y2 - 15) / 2, z)); j.tube(.35, .5, y2 + 15, Color("#7a5236"), Vector3.ZERO, Vector3.ZERO, 10); j.base = Transform3D()
		z -= g.randf_range(6.0, 8.0); n += 1
		if n % 5 == 0: j.bake(self, .7); j = Junk.new()
	j.bake(self, .7)
func on_fx(n: String, a: Array) -> void:
	super(n, a)
	if n == "tramp": for o in ob: if o[0] == "tramp" and Vector2(o[1].position.x - a[0].x, o[1].position.z - a[0].z).length() < 2: o[1].scale.y = .3
	if n == "fin":
		for x: float in [-6.0, 6.0]: for k in 3: FX.burst(self, Vector3(x, K.y + 2.0 + k, goal - 4), [Game.me.color(a[0]), UI.GOLD, CREAM][k], 16, 9 + k * 2)
func make_figs() -> void:
	super()
	for i: int in S.p: if i < 0: var f := Fig.make(i, -i, col(i)); f.scale = Vector3.ONE * kn("size") * DRAWN; add_child(f); figs[i] = f; f.position = S.p[i][0]; f.rotation.y = S.p[i][1]
func show_figs(dt: float) -> void:
	super(dt)
	for i in S.p:                                              # flat in the dive, head over heels when hit
		if not figs.has(i): continue
		var f: Fig = figs[i]; var fl: int = S.p[i][2]; var a: float = roll_.get(i, 0.0)
		if fl & TUMBLE: a += dt * 11
		else: a = lerp_angle(a, 1.45 if fl & DIVE else 1.5 if fl & STUN and not fl & AIR and absf(a) > .5 else 0.0, 1 - exp(-(16 if fl & DIVE else 9) * dt))
		roll_[i] = a; f.rotation.x = a; var c := .75 * f.scale.y; f.position += Vector3(0, c - c * cos(a) + absf(sin(a)) * .1, 0) + Vector3(sin(f.rotation.y), 0, cos(f.rotation.y)) * -sin(a) * c * .6 if absf(a) > .02 else Vector3.ZERO
		if fl & GRAB and f.mood == "": f.mood = "aim"
func view(dt: float) -> void:
	tv = time if absf(tv + dt - time) > .2 or Game.me.flow.phase != "play" else lerpf(tv + dt, time, .15)
	show_figs(dt); var own := Game.me.own_screen(); var a := ids.filter(func(i: int) -> bool: return not i in S.d and S.p.has(i) and S.p[i][2] & ALIVE).map(func(i: int) -> float: return S.p[i][0].z); var z := goal; var near := [own] if ids.has(own) and not own in S.d and S.p.has(own) and S.p[own][2] & ALIVE else []
	for i in S.d: if figs.has(i): figs[i].mood = "cheer"
	if a: a.sort(); z = S.p[own][0].z if own in near else (a[0] + a[a.size() / 2]) / 2
	var spread: float = clampf((a[-1] - a[0]) * .2, 0, 6) if a and not ids.has(own) else 0.0; camz = lerpf(camz, z, 1 - exp(-3.5 * dt)); camy = lerpf(camy, ground(camz - 3), 1 - exp(-3 * dt)); _home.origin = Vector3(0, camy + 11 + spread, camz + 12.5 + spread)
	if near: var me_: Vector3 = S.p[own][0]; camx = lerpf(camx, clampf(me_.x * .45, -2.4, 2.4), 1 - exp(-4 * dt)); cam.fov = 58; _home = Transform3D(Basis(Vector3.RIGHT, -.38), Vector3(camx, camy + 6.7, camz + 9.6))       # a screen of its own: close behind, like in the show
	elif ids.has(own): cam.fov = 46; _home.basis = Basis(Vector3.RIGHT, -atan2(12.6, 18.0))
	for o in ob:
		var n: Node3D = o[1]; var q: Array = o[2]; var k: int = o[3]; n.visible = n.position.z < camz + (22 if not near else 4 if o[0] in ["ham", "frame"] else 9) and n.position.z > camz - 75
		if not n.visible and o[0] not in ["ball", "duck"]: continue
		match o[0]:
			"bar": n.rotation.y = bar_a(q, k, tv)
			"ham": n.rotation.z = ham_x(q, k, tv)
			"ball": var bd: float = q[2] - ball_z(q, k, tv); n.position = at(q, ball_x(q, k), bd, 1.25); n.rotation.x = tv * 6
			"duck": var u := duck(q, k, tv); var side := duck(q, k, tv + .1).x - u.x; n.position = at(q, u.x, u.y, .05); n.rotation = Vector3(.05, lerp_angle(n.rotation.y, .9 * signf(side), .1), sin(tv * 5 + k) * .1)
			"see": n.rotation.z = lerp_angle(n.rotation.z, -tilt_of(q, k), 1 - exp(-16 * dt))
			"key": n.position.y = key_y(q, k / 4, k % 4, tv) - 2.5
			"gate": n.position.y = q[4] + 1.25 + gate_y(q, k / 10, k % 10, tv)
			"tramp": n.scale.y = lerpf(n.scale.y, 1.0, 1 - exp(-9 * dt))
			"crate": n.position.x = crate_x(q, k / 10, k % 10, tv); n.visible = absf(n.position.x) < W + 1
			"flag": n.rotation.y = sin(tv * 4 + n.position.z) * .35
			"belt": for j in 7: var bv := belt(q, k * 4 + 1.0); var u := fposmod(tv * bv.length() + j * 1.7, 11.9 if bv.x else 3.4); var c: Node3D = n.get_child(j); c.position = Vector3((u - 6) * signf(bv.x), .02, 0) if bv.x else Vector3(-5 + j * 1.66, .02, (u - 1.7) * signf(bv.z))
			"pist": n.position.x = (1.0 if (k + q[3]) % 2 else -1.0) * (W + 5 - pist(q, k, tv))
			"spin": n.rotation.y = -tv * 1.5 * (1 if q[3] % 2 else -1)
			"wind": n.rotation.y = tv * 14 * (1 if k % 2 else -1)
			"gust": n.position = Vector3(fposmod(n.position.x + gust(q, tv) * dt * .7 + 6, 12) - 6, q[4] - 3 + fposmod(tv * 7 + k * 1.37, 7), n.position.z)
			"log": n.rotation.z = -tv * roll(q, n.position.x) / 2.5
			"plate": n.position.x = plate_x(q, k, tv)
			"flip": var u := pop_(q, k, tv); n.rotation.x = (1 if (k + q[3]) % 2 else -1) * .75 * (1 - absf(u / .15 - 1) if u < .3 else 0.0)
			"drawer": n.position.z = q[1] - 1 - (k / 4 + 1) * 3.5 + drawer(q, k / 4, k % 4, tv) - 1.25
			"door": if open(q, k / 10, k % 10) and n.rotation.x == 0 and S.p.values().any(func(v: Array) -> bool: return absf(v[0].x - n.position.x) < 1.5 and v[0].z - n.position.z < 1.0 and v[0].z - n.position.z > -1.5): n.create_tween().tween_property(n, "rotation:x", -PI / 2, .25); n.create_tween().tween_property(n, "position:y", q[4] + .16, .25); n.rotation.x = -.01; Sfx.play("pop")
