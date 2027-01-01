class_name Shooter extends Module
# Kit for first-person games on grid maps (SMap). Everybody walks and aims on the own computer (SCtl) and tells the host where he is and when he shot;
# the host checks that, turns the others back to what the shooter saw, and decides who was hit. Bots use the same SCtl, driven by SBot.
enum {ON = 256, SAFE = 512, LOOT = 1024, LID = 2048}
const HIST := 48
var m: SMap
var mode := "ladder"
var figs := {}
# --- host only
var pl := {}
var bots := {}                   # seat -> SBot
var balls: Array = []            # what flies
var again := 4.0                 # seconds until a new life, INF = none in this round
var heal_at: Array = []
var spawn_key := {}              # seat -> a, b or f
var _ev: Array = []
var lower := 0.0                 # moves the lines under the score down, if a game draws something there
var _step := 0

# ================================================================ rules every shooter shares (host)
func base(md: String, kits: Array) -> void:
	mode = md; K = {"map": choose_map(md, ids.size()), "kits": kits}; m = SMap.make(K.map); m.build_nav()
	S = {"p": {}, "sm": [], "hl": 0}; heal_at.resize(m.heals.size()); heal_at.fill(0.0)
	for id in ids:
		pl[id] = {"p": Vector3.ZERO, "v": Vector3.ZERO, "y": 0.0, "q": 0.0, "fl": 0, "slot": 0, "hp": 100.0, "max": 100.0, "on": false, "life": 0, "kit": 0, "sn": -1, "an": -1, "tok": 0.0, "bud": 1.0, "hist": [], "k": 0, "d": 0, "dmg": 0.0, "back": 0.0, "safe": 0.0, "lid": 0.0, "used": 0, "shot": -9.0, "ab_t": -99.0, "loot": false, "by": {}, "bag": [], "sel": 0, "wish": 0, "arm": 0.0}
		spawn_key[id] = ("ab"[team[id]] if team else "f")

static var _played := []                                    # names of the maps of this evening, so that they take turns
static func choose_map(md: String, n := 0) -> Dictionary:           # the host's own maps that are switched on join the built-in ones
	var forced: Variant = Game.me.opt.get("map", null) if Game.me else null
	if forced is Dictionary and forced and md in SMap.make(forced).modes(): return forced
	var a := []
	for x: Dictionary in SMap.list("res://maps").values(): if md in x.get("for", []): a.append(x)
	if Game.me and not Game.testing:
		var f := mine_on(); var own := SMap.list(SMap.DIR)
		for k in own: if k in f and md in SMap.make(own[k]).modes(): a.append(own[k])
	for x in OS.get_cmdline_user_args(): if x.begins_with("map="): var one := SMap.load_file("res://maps/%s.json" % x.substr(4)); if one: return one
	if a.is_empty(): return SMap.empty()
	if Game.testing: return a.pick_random()
	var fresh := a.filter(func(x: Dictionary) -> bool: return not md + x.name in _played)
	if fresh.is_empty(): fresh = a; _played = _played.filter(func(k: String) -> bool: return not k.begins_with(md))
	var one: Dictionary = fresh.pick_random()
	if n >= 4: for x in fresh: if x.w * x.h > one.w * one.h: one = x              # many people: the big one first
	_played.append(md + one.name); return one
static func mine_on() -> Array:                             # names of the own maps that take part
	var x: Variant = JSON.parse_string(FileAccess.get_file_as_string(SMap.DIR + "_on.json")) if FileAccess.file_exists(SMap.DIR + "_on.json") else []
	return x.filter(func(k: Variant) -> bool: return k is String) if x is Array else []

func alive(t := -1) -> Array: return ids.filter(func(i: int) -> bool: return pl[i].on and (t < 0 or team[i] == t))
func foe(a: int, b: int) -> bool: return a != b and (team.is_empty() or team.get(a, 0) != team.get(b, 1))
func kit_at(i: int) -> Dictionary: return K.kits[i]         # a game may work kits out from the number instead
func kit(id: int) -> Dictionary: return kit_at(pl[id].kit)
func eye(o: Dictionary) -> Vector3: return o.p + Vector3.UP * lerpf(1.45, .92, o.get("dk", 1.0 if o.fl & SCtl.DUCK else 0.0))
func ev(a: Array) -> void: _ev.append(a)
func set_kit(id: int, k: int) -> void: pl[id].kit = k; pl[id].slot = 0; pl[id].used = 0; pl[id].bag = SCtl.bag_of(kit(id))

func spawn(id: int, safe := 1.5) -> void:                   # the place that is furthest from trouble
	var o: Dictionary = pl[id]; var best: Array = []; var bv := -INF; var key: String = spawn_key[id]; var a: Array = m.spawns[key]
	if a.is_empty() or key == "f" and a.size() < 6: a = m.spawns.f + m.spawns.a + m.spawns.b
	for s in a:
		var v := rng.randf() * 3.0
		for i in ids:
			if i == id or not pl[i].on: continue
			var d: float = s[0].distance_to(pl[i].p)
			if d < 1.3: v -= 100
			if foe(i, id): v += minf(d, 22) * .5 - (12.0 if d < 30 and m.sees(s[0] + Vector3.UP * 1.4, eye(pl[i])) else 0.0)
		if v > bv: bv = v; best = s
	o.p = best[0]; o.y = best[1]; o.q = 0.0; o.v = Vector3.ZERO; o.fl = 0; o.on = true; o.life += 1; o.hp = kit(id).get("hp", 100) * o.get("plus", 1.0); o.max = o.hp; o.safe = safe; o.lid = 0.0; o.slot = 0; o.used = 0; o.bud = 1.0; o.by = {}; o.hist.clear(); o.bag = SCtl.bag_of(kit(id))
	if bots.has(id): bots[id].born()

func bot(id: int, p: Pad, dt: float) -> void:
	if not bots.has(id): var b := SBot.new(); b.start(self, id); bots[id] = b
	p.ext = bots[id].step(dt)

func tick(dt: float) -> void:
	_step += 1
	for id: int in ids:
		var o: Dictionary = pl[id]; o.safe -= dt; o.lid -= dt; o.bud = minf(o.bud + 7.8 * kn("speed") * dt * (1.7 if kit(id).get("slide", false) else 1.1), 7.0); o.tok = minf(o.tok + dt, .5)
		if o.on: _take(id, o, pad(id).ext, dt)
		elif time >= o.back and again < INF: spawn(id)
		o.hist.append(Vector4(o.p.x, o.p.y, o.p.z, 1.0 if o.fl & SCtl.DUCK else 0.0))
		if o.hist.size() > HIST: o.hist.pop_front()
	_fly(dt)
	for i in m.heals.size():
		if time >= heal_at[i]:
			for id in ids: if pl[id].on and pl[id].hp < pl[id].max and pl[id].p.distance_to(m.heals[i]) < 1.0: pl[id].hp = minf(pl[id].max, pl[id].hp + 50); heal_at[i] = time + 16; ev(["hl", id, m.heals[i]]); break
	for x in S.sm.duplicate(): if time > x[1]: S.sm.erase(x)
	rules(dt)
	pack()
	if _ev: var e := _ev; _ev = []; fx("ev", e)

func rules(_dt: float) -> void: pass                        # the game itself
func killed(_id: int, _by: int, _gun: int) -> void: pass
func used(_id: int, _ability: String) -> void: pass         # smoke, flash, dash, lid and soup are done here already
func wished(_id: int, _n: int) -> void: pass                # somebody asked for number n with SCtl.ask (a shop)
func rolled(_id: int, _yaw: float) -> void: pass            # paint roller
func splat(_pos: Vector3, _nrm: Vector3, _by: int, _r: float) -> void: pass
func goal(_id: int, _b: SBot) -> Dictionary: return {}      # {p: where to, stay: hold the place, use: press E, look: point to watch, run: do not stop to fight, calm: do not chase anybody far}

func pack() -> void:
	var d := {}
	for id: int in ids:
		var o: Dictionary = pl[id]; var h := 0
		for i in heal_at.size(): h |= int(time >= heal_at[i]) << i
		d[id] = [o.p, Vector2(o.y, o.q), (o.fl & 255) | (ON if o.on else 0) | (SAFE if o.safe > 0 else 0) | (LOOT if o.loot else 0) | (LID if o.lid > 0 else 0), int(kit(id).guns[o.slot]), ceili(maxf(0, o.hp)), o.kit, o.life]
		S["hl"] = h
	S["p"] = d; S["sc"] = ids.map(func(i: int) -> int: return pl[i].k * 1000 + mini(999, pl[i].d))

func _take(id: int, o: Dictionary, x: Array, dt: float) -> void:            # never trust what a computer says about itself
	if x.size() != 11 or not (x[0] is int and x[1] is Vector3 and x[2] is Vector2 and x[3] is int and x[4] is float and x[5] is int and x[6] is int and x[7] is Vector3 and x[8] is Vector3 and x[9] is Vector3 and x[10] is int): return
	if x[0] != o.life or not (x[1].is_finite() and x[2].is_finite() and is_finite(x[4]) and x[7].is_finite() and x[8].is_finite() and x[9].is_finite()): return
	var q: Vector3 = x[1]; var h := Vector2(q.x - o.p.x, q.z - o.p.z).length()
	if q != o.p:
		var ok: bool = h <= o.bud + .1 and q.y > -.2 and q.y < 9
		if ok and not bots.has(id): ok = not m.inside(q) and q.y - m.floor_at(Vector3(q.x, q.y + .1, q.z)) < 4.6 / maxf(.3, kn("grav")) and (h < .6 or m.clear(o.p + Vector3.UP * 1.1, q + Vector3.UP * 1.1) or m.clear(o.p + Vector3.UP * 2.0, q + Vector3.UP * 2.0))
		if ok: o.v = o.v.lerp((q - o.p) / dt, .25); o.p = q; o.bud -= h
		else: o.life += 1; o.bud = 1.0; return       # back to where the host last believed him, a new life number puts the player there
	else: o.v *= .75
	o.y = wrapf(x[2].x, -PI, PI); o.q = clampf(x[2].y, -1.56, 1.56); o.fl = x[3] & 255; var dk: float = o.get("dk", 0.0); var low: bool = (o.fl & SCtl.DUCK) != 0; if (dk > .5) != low: dk = .5 + (.01 if low else -.01)      # the eye sinks as smoothly as on the own screen
	o["dk"] = move_toward(dk, 1.0 if low else 0.0, dt * 7); o.sel = (x[3] >> 8) & 15
	var ask_: int = (x[3] >> 12) & 2047
	if ask_ != o.wish: o.wish = ask_; if ask_ & 31: wished(id, ask_ & 31)
	var guns: Array = kit(id).guns
	if x[5] >= 0 and x[5] < guns.size() and x[5] != o.slot: o.slot = x[5]; o.used = 0
	if o.sn < 0 or x[6] < o.sn or x[6] > o.sn + 40: o.sn = x[6]
	for k in range(maxi(x[6] - 2, o.sn + 1), x[6] + 1):
		var g := SGuns.g(guns[o.slot]); var s: Vector3 = x[9 - (x[6] - k)]
		if time - o.shot >= g.rel * .8: o.used = 0
		if o.tok < g.c * .85 - .02 and o.tok < .3 or g.mag > 0 and o.used >= g.mag: continue
		o.tok -= minf(g.c, .3); o.used += 1; o.shot = time; o.safe = 0.0; _shoot(id, o, guns[o.slot], g, wrapf(s.x, -PI, PI), clampf(s.y, -1.56, 1.56), clampf(s.z, time - .5, time), k)
		if not o.on: break
	o.sn = x[6]
	if o.an < 0 or x[10] < o.an or x[10] > o.an + 20: o.an = x[10]
	if x[10] > o.an: o.an = x[10]; _ability(id, o)

func at_time(o: Dictionary, t: float) -> Vector4:           # where the shooter saw him
	var n: int = o.hist.size(); var f := n - 1 - (time - t) * 60.0
	if n == 0: return Vector4(o.p.x, o.p.y, o.p.z, 0)
	if f >= n - 1: return o.hist[n - 1]
	if f <= 0: return o.hist[0]
	return (o.hist[int(f)] as Vector4).lerp(o.hist[int(f) + 1], f - int(f))

static func ray_fig(o: Vector3, d: Vector3, f: Vector4, maxt: float) -> Vector2:       # (distance, 1 = head), x < 0 = missed
	var px := o.x - f.x; var pz := o.z - f.z; var a := d.x * d.x + d.z * d.z; var b := px * d.x + pz * d.z; var c2 := px * px + pz * pz
	if a > 1e-6 and c2 - b * b / a > .2 or b > 0 and c2 > .3: return Vector2(-1, 0)
	var k := lerpf(1.0, .7, f.w); var res := Vector2(-1, 0); var oc := o - Vector3(f.x, f.y + 1.34 * k, f.z); var bb := oc.dot(d); var q := bb * bb - oc.length_squared() + .4 * .4
	if q > 0 and -bb - sqrt(q) > 0: res = Vector2(-bb - sqrt(q), 1)
	if a > 1e-6:
		var qq := b * b - a * (c2 - .4 * .4)
		if qq > 0:
			var t := (-b - sqrt(qq)) / a
			if t > 0:
				var y := o.y + d.y * t - f.y
				if y > 0 and y < 1.12 * k and (res.x < 0 or t < res.x): res = Vector2(t, 0)
	return res if res.x < maxt else Vector2(-1, 0)

func _shoot(id: int, o: Dictionary, gi: int, g: Dictionary, yaw: float, pitch: float, vt: float, n: int) -> void:
	if S.get("mute", false): return
	ev(["s", id, gi, snappedf(yaw, .0005), snappedf(pitch, .0005), n]); var from := eye(o); var shot: String = g.get("shot", ""); var count: int = g.get("n", 1)
	match shot:
		"":
			var sum := {}
			for i in count:
				var d := SGuns.dir(yaw, pitch)
				if count > 1: var e := SGuns.pellet(id, n, i, g.ps); d = SGuns.dir(yaw + e.x, pitch + e.y)
				var far := m.ray(from, d, 90.0); var who := 0; var head := false
				if S.has("cart"): var c := _bar(); var tc := m._cyl(c, from, d, far); if tc > 0: far = tc
				for t in ids:
					if not pl[t].on or not foe(id, t): continue
					var r := ray_fig(from, d, at_time(pl[t], vt), far)
					if r.x > 0: far = r.x; who = t; head = r.y > 0
				if who:
					var dmg: float = g.d * (g.get("head", 1.6) if head else 1.0)
					if g.has("fall"): dmg *= lerpf(1.0, g.fall[2], clampf((far - g.fall[0]) / (g.fall[1] - g.fall[0]), 0, 1))
					var e: Array = sum.get(who, [0.0, false]); sum[who] = [e[0] + dmg, e[1] or head]
			for t in sum: hurt(t, id, sum[t][0], gi, sum[t][1])
		"melee":
			var best := 0; var bd := 9.0; var d := SGuns.dir(yaw, pitch)
			for t in ids:
				if not pl[t].on or not foe(id, t): continue
				var f := at_time(pl[t], vt); var c := Vector3(f.x, f.y + .95, f.z) - from; var l := c.length()
				if l < g.reach + .35 and c.dot(d) / l > .62 and l < bd and m.sees(from, from + c): best = t; bd = l
			if best: hurt(best, id, g.d, gi, false)
		"roll": rolled(id, yaw)
		"ball":
			for i in count:
				var e := SGuns.pellet(id, n, i, g.get("ps", 0.0)); var d := SGuns.dir(yaw + e.x, pitch + e.y)
				balls.append({"by": id, "gi": gi, "k": SGuns.ID[gi], "p": from + d * .3, "v": d * g.vel, "gr": g.grav, "hop": g.get("hop", 0), "t": 0.0, "key": id * 100000 + n % 20000 * 5 + i})

func _bar() -> Vector4: var c: Vector3 = S.cart; return Vector4(c.x, c.z, .95, c.y + 1.15)

# one step of something that flies; the same on every computer. Returns true when it ends, b.p is the place, b.nr the surface
static func fly(map: SMap, b: Dictionary, dt: float) -> bool:
	b.t += dt; b.v.y -= b.gr * dt; var s: Vector3 = b.v * dt; var l := s.length()
	if b.t > 6 or l < .0001: b["nr"] = Vector3.UP; return true
	var t := map.ray(b.p, s / l, l + .08)
	if t >= l + .08: b.p += s; return false
	b.p += s / l * maxf(0, t - .08); b["nr"] = map.rn
	if b.hop > 0 or b.get("walls", false) and map.rn.y < .5:
		if map.rn.y > .5 or not b.get("walls", false): b.hop -= 1
		b.v = b.v.bounce(map.rn) * .62; return false
	return true

func _fly(dt: float) -> void:
	for b in balls.duplicate():
		var from: Vector3 = b.p; var end := fly(m, b, dt); var hit := 0; var ab: bool = b.gi < 0
		if not ab:
			for t in ids:
				if not pl[t].on or not foe(b.by, t): continue
				var c: Vector3 = Geometry3D.get_closest_points_between_segments(from, b.p, pl[t].p + Vector3.UP * .3, pl[t].p + Vector3.UP * (.95 if pl[t].fl & SCtl.DUCK else 1.4))[0]
				if c.distance_to(Vector3(pl[t].p.x, clampf(c.y, pl[t].p.y + .3, pl[t].p.y + 1.4), pl[t].p.z)) < .56: hit = t; b.p = c; end = true; b["nr"] = Vector3.UP; break
		if not end: continue
		balls.erase(b); ev(["x", b.key, b.p])
		if ab: _burst(b); continue
		var g := SGuns.g(b.gi)
		if g.has("boom"): blast(b.p, g.boom, b.by, b.gi, g.d, hit)
		elif hit: hurt(hit, b.by, g.d, b.gi, false)
		if g.has("paint"): splat(b.p, b.nr, b.by, g.paint)

func blast(at: Vector3, r: float, by: int, gi: int, dmg: float, direct := 0) -> void:
	ev(["bo", at, r, gi, by])
	for t in ids:
		if not pl[t].on or not (foe(by, t) or t == by): continue
		var c: Vector3 = pl[t].p + Vector3.UP * .8 - at; var l := c.length()
		if l > r + .3 or not (l < .8 or m.sees(at + Vector3.UP * .15, at + c)): continue
		ev(["k", t, (c / maxf(l, .1) + Vector3.UP * .5) * 7.0 * (1.2 - l / (r + .3))]); if bots.has(t): bots[t].ctl.v += _ev[-1][2]
		pl[t].bud = 7.0
		if t != by: hurt(t, by, dmg if t == direct else dmg * (1.0 - .65 * l / r), gi, false)

func _ability(id: int, o: Dictionary) -> void:
	if o.sel >= o.bag.size() or o.bag[o.sel][1] == 0: return
	var k: String = o.bag[o.sel][0]; var cd: float = kit(id).get("abcd", .5)
	if time - o.ab_t < cd * .8 - .1 or S.get("mute", false): return
	o.ab_t = time; o.safe = 0.0; o.bag[o.sel][1] -= 1
	match k:
		"dash": o.bud = 9.0; ev(["ds", id])
		"shield": o.lid = 4.0; ev(["ld", id])
		"heal": S.sm.append([o.p, time + 6.0, 1 + team.get(id, 0)]); ev(["so", id])
		_:
			var t: Array = SGuns.THROW[k]; var d := SGuns.dir(o.y, minf(1.4, o.q + .12)); var b := {"by": id, "gi": -1, "k": k, "p": eye(o) + d * .4, "v": d * t[0], "gr": t[1], "hop": 1 if k == "flash" else 0, "walls": k != "blob", "t": 0.0, "key": id * 100000 + 99000 + o.an % 900}
			balls.append(b); ev(["t", id, k, b.p, b.v, b.key])
	used(id, k)

func _burst(b: Dictionary) -> void:
	match b.k:
		"smoke": S.sm.append([b.p, time + 13.0, 0]); ev(["pf", b.p])
		"flash":
			ev(["fl", b.p, b.by])
			for t in bots: if pl[t].on and foe(b.by, t): bots[t].blind = maxf(bots[t].blind, dazzle(b.p, eye(pl[t]), SGuns.dir(pl[t].y, pl[t].q)))
		"blob": splat(b.p, b.nr, b.by, 2.5); blast(b.p, 2.2, b.by, -1, 45)

func dazzle(at: Vector3, e: Vector3, look: Vector3) -> float:        # seconds of white
	var d := at + Vector3.UP * .3 - e; var l := d.length()
	return 0.0 if l > 26 or not m.sees(e, at + Vector3.UP * .3) else clampf(2.3 - l * .06, 0, 2.2) * smoothstep(-.35, .55, look.dot(d / l))

func smoky(a: Vector3, b: Vector3) -> bool:                 # does flour hang between two points?
	for s in S.sm: if s[2] == 0 and Geometry3D.get_closest_point_to_segment(s[0] + Vector3.UP * 1.2, a, b).distance_to(s[0] + Vector3.UP * 1.2) < 2.3: return true
	return false

func hurt(id: int, by: int, dmg: float, gi: int, head: bool) -> void:
	var o: Dictionary = pl[id]
	if not o.on or o.safe > 0 or over: return
	if o.lid > 0 and by != id:
		var d: Vector3 = pl[by].p - o.p; if Vector3(sin(o.y), 0, cos(o.y)).dot(d.normalized()) > .35: dmg *= .12; ev(["cl", id])
	if o.arm > 0 and by != id: var a := minf(o.arm, dmg * .5); o.arm -= a; dmg -= a          # a vest takes half of it
	dmg = minf(maxf(1, roundf(dmg)), ceilf(o.hp)); o.hp -= dmg; pl[by].dmg += dmg; o.by[by] = time
	ev(["h", id, by, int(dmg), head]); if bots.has(id): bots[id].hit_by(by)
	if o.hp <= 0: die(id, by, gi, head)

func die(id: int, by: int, gi: int, head := false) -> void:
	var o: Dictionary = pl[id]; o.on = false; o.hp = 0; o.d += 1; o.back = time + again; o.fl = 0
	if by != id: pl[by].k += 1
	ev(["d", id, by, gi, head]); killed(id, by, gi); o.loot = false

func chip(id: int) -> String: var i := ids.find(id); return str(S.sc[i] / 1000) if S.has("sc") and i < S.sc.size() else ""

# ================================================================ this computer: input
var ctls := {}                   # seat -> SCtl, only for people at this computer
var _keys := {}
var _eat := false                # the click that caught the mouse is no shot
var _wheel := 0
var _tab := false
var _held := false               # had the mouse a moment ago
static func web() -> bool: return OS.has_feature("web")
func me() -> int: return Game.me.own_screen()
func caught() -> bool: return Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
func want_mouse() -> bool: return not Game.testing and Game.me.flow.phase == "play" and me() in ids and not Game.me.hud.menu_open() and not Game.me.hud.typing()

func _input(e: InputEvent) -> void:
	if Game.testing or not want_mouse(): return
	if e is InputEventMouseMotion and caught():
		var c: SCtl = ctls.get(me())
		if c: var k: float = .0021 * Cfg.d.sens / lerpf(1.0, SGuns.g(c.gun()).zoom, c.aim) if c.kit else .002; c.yaw = wrapf(c.yaw - e.screen_relative.x * k, -PI, PI); c.pitch = clampf(c.pitch - e.screen_relative.y * k, -1.5, 1.5)
	elif e is InputEventMouseButton and e.pressed:
		if not caught():
			if e.button_index == MOUSE_BUTTON_LEFT and not Game.me.hud.mouse_over_ui(): Input.mouse_mode = Input.MOUSE_MODE_CAPTURED; _eat = true; get_viewport().set_input_as_handled()
		elif e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]: _wheel = 1

func _notification(w: int) -> void:
	if w in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT] and not Game.testing and is_inside_tree() and caught(): Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif w == NOTIFICATION_EXIT_TREE and not Game.testing and caught(): Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _mouse() -> void:                                      # catches and frees the mouse; a browser only allows it after a click
	if Game.testing: return
	var w := want_mouse()
	if not w and caught(): Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif w and not caught() and not web() and not _held and get_window().has_focus(): Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_held = w and (caught() or _held)

func _edge(k: int) -> bool: var d := Devices.k(k); var o: bool = _keys.get(k, false); _keys[k] = d; return d and not o

func local_input(id: int, p: Pad) -> Array:
	if not S.get("p", {}).has(id) or not m: return []
	var e: Array = S.p[id]
	if not ctls.has(id): ctls[id] = SCtl.new(); ctls[id].m = m; _knobs(ctls[id])
	var c: SCtl = ctls[id]
	if e[6] != c.life:
		if c.life >= 0 and c.kit_i == e[5] and e[2] & ON and _was_on: c.p = e[0]; c.old = e[0]; c.v = Vector3.ZERO      # the host put me back
		else: c.reset(e[0], e[1].x, kit_at(e[5]))
		c.life = e[6]; c.kit_i = e[5]
	elif e[5] != c.kit_i: c.set_kit(kit_at(e[5])); c.kit_i = e[5]
	_was_on = e[2] & ON != 0
	var go := want_mouse() and _was_on; var hot := go and caught()
	if _eat and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT): _eat = false
	c.move = p.move if go and not Game.me.mine.has(id) else Vector2.ZERO; c.jump = go and Devices.k(KEY_SPACE); c.low = go and (Devices.k(KEY_CTRL) and not web() or Devices.k(KEY_C)); c.slow = go and Devices.k(KEY_SHIFT); c.use = go and (Devices.k(KEY_E) or Devices.k(KEY_F))
	c.fire = hot and not _eat and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT); c.alt = hot and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	if want_mouse() and not _was_on and Game.me.mine.has(id):             # choosing while in pieces
		for i in 3: if _edge(KEY_1 + i): Game.me.answer(id, i)
	if go:
		if _edge(KEY_R): c.want_load = true
		var form: bool = Game.me.mine.has(id); var taken := keys(c)
		if not taken:
			if _edge(KEY_Q): c.want_ab = true
			if _edge(KEY_G): c.want_next = true
		if not taken: for i in 3:
			if _edge(KEY_1 + i):
				if form: Game.me.answer(id, i)
				else: c.pick(i)
		if _wheel and c.kit: c.pick((c.slot + 1) % c.kit.guns.size())
	_wheel = 0; _tab = go and Devices.k(KEY_TAB); c.stopped = S.get("stop", false); feel(id, c)
	if S.has("cart"): c.bar = _bar()
	if _was_on:
		c.step(1.0 / 60); if pic: pic.own(id, c)
	return c.ext(pic.now if pic else time)
var _was_on := false
func keys(_c: SCtl) -> bool: return false                   # a game may take the number keys for itself
func _knobs(c: SCtl) -> void: c.grav = kn("grav"); c.fric = kn("fric"); c.speed = kn("speed")
func feel(_id: int, _c: SCtl) -> void: pass                 # a game may change how the ground feels (paint)

# ================================================================ every computer: picture
var pic: SPic
func build() -> void:
	if not m: m = SMap.make(K.map)
	if DisplayServer.get_name() == "headless": return
	pic = SPic.new(); pic.start(self)
func view(dt: float) -> void: _mouse(); if pic: pic.view(dt)
func shake_view(dt: float) -> void: _shake = maxf(0, _shake - dt * 1.8)
func on_fx(n: String, a: Array) -> void: if n == "ev" and pic: for e in a: pic.event(e)
func hud_text() -> Array: return []                         # [[text, colour], …] big lines under the clock
func hud_marks() -> Array: return []                        # [[position, text, colour], …] shown on screen and on the small map
func hud_note(_id: int) -> Array: return []                 # [text, progress 0..1] in the middle, e.g. planting
func hud_draw(_h: SHud) -> void: pass
func click_at(c: Vector2, _z: Vector2) -> Vector2: return c                 # where "click to aim" is written
func scores() -> String: return ""                          # team score "2 : 1"
