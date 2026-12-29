extends Module
# Eleven tiny household jobs in a row, faster and faster. Everybody works in an own booth. Rules only need x, y, z per seat; what the job looks like is in view.gd.
const JOBS := {
	"fly": [["SWAT THE FLY!", "KLATSCH DIE FLIEGE!"], 5.0], "plug": [["PLUG IT IN!", "STECKER REIN!"], 4.6], "toast": [["CATCH THE TOAST!", "FANG DEN TOAST!"], 3.2], "dont": [["DO NOT PRESS!", "NICHT DRÜCKEN!"], 3.2],
	"vase": [["KEEP THE VASE UP!", "HALT DIE VASE!"], 4.2], "pump": [["PUMP IT UP!", "AUFPUMPEN!"], 4.0], "tape": [["PULL LEFT, PULL RIGHT!", "LINKS, RECHTS, ZIEHEN!"], 4.0], "tea": [["HOLD TO POUR, STOP AT THE LINE!", "HALTEN ZUM GIESSEN, STOPP AM STRICH!"], 4.6],
	"sock": [["FIND THE OTHER SOCK!  ◀ ▲ ▶", "WO IST DIE ZWEITE SOCKE?  ◀ ▲ ▶"], 3.8], "jack": [["PRESS WHEN IT JUMPS OUT!", "DRÜCK, WENN ER RAUSSPRINGT!"], 5.0], "crank": [["CRANK! SPIN THE STICK!", "KURBELN! STICK KREISEN!"], 4.4]}
const COUNT := 15; const GAP := 1.25; const DONE := .95
var pts := {}
var st := {}                   # seat -> Vector3, meaning depends on the job
var ok := {}                   # seat -> 0 busy, 1 done, 2 failed
var ang := {}
var cd := {}
var first := 0
var bag := []
var t := 0.0
var figs := {}
var pic: Node3D

# --- what is random in a job, the same for everybody and on every computer
static func val(r: int, k: int) -> float: return absf(fmod(sin(r * 12.9898 + k * 78.233) * 43758.5453, 1.0))
static func fly_at(r: int, tt: float) -> Vector2: return Vector2(sin(tt * 1.9 + val(r, 1) * 6) * .62 + sin(tt * 4.3 + val(r, 2) * 6) * .22, sin(tt * 1.5 + val(r, 3) * 6) * .38 + sin(tt * 3.7 + val(r, 4) * 6) * .16)
static func socket(r: int, tt: float) -> float: return sin(tt * 1.6 + val(r, 1) * 6) * .4
static func toast_x(r: int) -> float: return (val(r, 1) * 2 - 1) * .8
static func jump_t(r: int, d: float) -> float: return d * (.3 + .42 * val(r, 1))

func setup() -> void:
	phased = true; K = {"ids": ids.duplicate(), "n": 0, "j": "", "d": 0.0, "r": 0, "ph": "gap"}
	for i in ids: pts[i] = 0; ok[i] = 0; st[i] = Vector3.ZERO; cd[i] = 0.0; ang[i] = 9.0
	next()
func next() -> void:
	if bag.is_empty():
		bag = JOBS.keys(); for i in range(bag.size() - 1, 0, -1): var j := rng.randi() % (i + 1); var x: String = bag[i]; bag[i] = bag[j]; bag[j] = x
	K.j = bag.pop_back(); K.n += 1; K.r = rng.randi() % 10000; K.d = JOBS[K.j][1] * maxf(.55, 1.08 - K.n * .036) / kn("speed"); K.ph = "gap"; t = 0; first = 0; limit = time + GAP + K.d
	for i in ids: ok[i] = 0; st[i] = Vector3.ZERO; cd[i] = 0.0; ang[i] = 9.0; if K.j == "vase": st[i].x = .14 if val(K.r, 1) > .5 else -.14
	if K.j == "plug": for i in ids: st[i] = Vector3(-.7, -.3, 0)
	if is_inside_tree(): touch(); snd("whistle" if K.n == COUNT else "page", 1 + K.n * .03)
	if K.n == COUNT and is_inside_tree(): fx("say", [["Last one: triple!", "Die letzte: dreifach!"], UI.GOLD])
	put()
func put() -> void: S = {"t": t, "x": st, "o": ok, "s": pts}
func win(i: int, yes: bool) -> void:
	if ok[i]: return
	ok[i] = 1 if yes else 2; fx("res", [i, yes])
	if yes and first == 0 and not K.j in ["dont", "vase", "toast"] and ids.size() > 1: first = i; pts[i] += 1; fx("first", [i])
func tick(dt: float) -> void:
	t += dt
	match K.ph:
		"gap":
			if t >= GAP: K.ph = "job"; t = 0; for i in ids: pad(i).latch()
			if K.ph == "job": touch(); snd("go", 1.4)
		"job":
			for i in ids: if ok[i] == 0: work(i, pad(i), dt)
			if t >= K.d or ids.all(func(i: int) -> bool: return ok[i] > 0):
				for i in ids:
					if ok[i] == 0: win(i, K.j in ["dont", "vase"])
					if ok[i] == 1: pts[i] += 3 if K.n == COUNT else 1
				K.ph = "done"; t = 0; limit = time + DONE; touch()
		"done": if t >= DONE:
			if K.n >= COUNT: over = true
			else: next()
	put()
func work(i: int, p: Pad, dt: float) -> void:
	var s: Vector3 = st[i]; var r: int = K.r; cd[i] = maxf(0, cd[i] - dt); var q: float = JOBS[K.j][1] / K.d
	match K.j:
		"fly":
			s.x = clampf(s.x + p.move.x * 2.1 * dt, -1, 1); s.y = clampf(s.y - p.move.y * 1.8 * dt, -.7, .7)
			if p.hit[0] and cd[i] <= 0: cd[i] = .32; snd("whoosh", 1.4); if Vector2(s.x, s.y).distance_to(fly_at(r, t * q)) < .27: win(i, true); snd("splat")
			s.z = cd[i]
		"plug":
			s.x = clampf(s.x + p.move.x * 1.7 * dt, -1, .56); s.y = clampf(s.y - p.move.y * 1.5 * dt, -.7, .7); s.z = maxf(0, s.z - dt)
			if s.x > .42:
				if absf(s.y - socket(r, t)) < .125: win(i, true); snd("zap", 1.5); s = Vector3(.56, socket(r, t), 0)
				else: s.x = .1; s.z = .25; snd("clang", 1.6)
		"toast":
			s.x = clampf(s.x + p.move.x * 2.5 * dt, -1, 1); if t >= K.d * .8: win(i, absf(s.x - toast_x(r)) < .27)
		"dont": if p.hit[0]: s.z = 1; win(i, false); snd("boom", 1.4)
		"vase":
			s.y += (s.x * 5.0 + p.move.x * 8.0 + sin(t * 3 + val(r, 2) * 6) * 1.6) * dt; s.y *= exp(-.6 * dt); s.x += s.y * dt; if absf(s.x) > .95: win(i, false); snd("glass")
		"pump": s.z = maxf(0, s.z - dt * 6); if p.hit[0]: s.x += 1.0 / 11; s.z = 1; snd("bubble", .9 + s.x * .5); if s.x > .99: win(i, true)
		"tape":
			s.z = lerpf(s.z, p.move.x, 1 - exp(-20 * dt)); var g := signf(p.move.x) if absf(p.move.x) > .6 else 0.0
			if g and g != s.y: s.y = g; s.x += 1.0 / 8; snd("slip", 1 + s.x * .5); if s.x > .99: win(i, true)
		"tea":
			if p.down(0):
				s.x += dt * .42 * q; s.z = 1; if s.x > 1: win(i, false); snd("splash")
			elif s.x > .04: s.z = 0; win(i, s.x > .68 and s.x < .88)
		"sock":
			if p.move.length() > .7 and t > .15: var g := 1 if p.move.y < -.6 else 0 if p.move.x < -.5 else 2 if p.move.x > .5 else -1; if g >= 0: s.x = g + 1; win(i, g == int(val(r, 1) * 3))
		"jack": if p.hit[0]: s.x = 1; win(i, t >= jump_t(r, K.d))
		"crank":
			var a := p.move.angle() if p.move.length() > .5 else 9.0
			if a < 8 and ang[i] < 8: var g := angle_difference(ang[i], a); s.y += g; s.x += absf(g) / TAU / 3.5; if s.x > .99: win(i, true)
			ang[i] = a
	st[i] = s
func rank() -> Array: return rank_by(func(i: int) -> int: return pts[i])
func chip(id: int) -> String: return str(S.get("s", {}).get(id, 0))

func bot(i: int, p: Pad, _dt: float) -> void:
	p.move = Vector2.ZERO; if K.j != "tea": p.press(0, false)
	if K.ph != "job" or ok[i]: p.press(0, false); return
	var h := val(K.n * 17 + i, 5); var good := h < .8; var s: Vector3 = st[i]; var r: int = K.r; var wake := .25 + .5 * val(i * 7 + K.n, 6); if t < wake: return
	match K.j:
		"fly", "plug":
			var to := fly_at(r, (t + .08) * JOBS[K.j][1] / K.d) if K.j == "fly" else Vector2(s.x + (1.0 if absf(s.y - socket(r, t)) < (.09 if good else .3) else 0.0), socket(r, t))
			var d := to - Vector2(s.x, s.y); p.move = Vector2(d.x, -d.y) * 7; p.move = p.move.limit_length(1.0 if good else .6); if K.j == "fly" and d.length() < (.17 if good else .4) and rng.randf() < .15: p.tap(0)
		"toast": var d := toast_x(r) + (0.0 if good else .4) - s.x; p.move.x = clampf(d * 5, -1, 1)
		"dont": if not good and h > .88 and rng.randf() < .03: p.tap(0)
		"vase": p.move.x = clampf(-(s.x * 2.4 + s.y * (.9 if good else .1)), -1, 1)
		"pump": if rng.randf() < (.1 if good else .05): p.tap(0)
		"tape": p.move.x = 1.0 if fmod(t, .36 if good else .7) < (.18 if good else .35) else -1.0
		"tea": p.press(0, s.x < .74 + (h - .4) * .16 if good else s.x < .98)
		"jack": if t > jump_t(r, K.d) + .12 + h * .4 or not good and t > jump_t(r, K.d) - .3: p.tap(0)
		"crank": p.move = Vector2.from_angle(t * (9.5 if good else 5.0))
	if K.j == "sock" and t > wake + .5: p.move = [Vector2.LEFT, Vector2.UP, Vector2.RIGHT][int(val(r, 1) * 3) if good else (int(val(r, 1) * 3) + 1) % 3]
func build() -> void: pic = load("res://modules/queue/view.gd").new(); pic.m = self; add_child(pic); pic.start()
func view(dt: float) -> void: pic.show_(dt)
func on_fx(e: String, a: Array) -> void: if pic: pic.effect(e, a)
