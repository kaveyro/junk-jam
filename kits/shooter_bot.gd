class_name SBot
# A bot sees, hesitates, aims a little off, uses cover and has something to do. It presses the same keys as a player (SCtl).
var g: Shooter
var id := 0
var ctl := SCtl.new()
var o: Dictionary
var skill := .5
var foe := 0                     # who it is after
var seen := 0.0                  # how long it has seen him
var lost := 9.0
var last := Vector3.ZERO         # where he was seen last
var blind := 0.0
var way: PackedInt64Array
var wi := 0
var to := Vector3.INF
var hide := Vector3.INF
var hide_t := 0.0
var _think := 0.0
var _strafe := 0.0
var _side := 1.0
var _wob := Vector2.ZERO
var _wv := Vector2.ZERO
var _tv := Vector2.ZERO
var _stuck := 0.0
var _was := Vector3.ZERO
var _look := Vector3.INF
var _burst := 0.0
var _pause := 0.0
var _duck := 0.0
var _free := 0.0
var _goal := {}
var _alarm := Vector3.INF
var _roam := Vector3.INF
var _ab := 0.0
var _vis := false

func start(game: Shooter, i: int) -> void:
	g = game; id = i; o = g.pl[i]; ctl.m = g.m; g._knobs(ctl); skill = g.rng.randf_range(.25, .75); _think = g.rng.randf() * .15
	born(); ctl.p = o.p; ctl.old = o.p; ctl.n = maxi(0, o.sn); ctl.ab = maxi(0, o.an)
func born() -> void:
	ctl.reset(o.p, o.y, g.kit(id)); ctl.life = o.life; ctl.kit_i = o.kit; foe = 0; way.clear(); to = Vector3.INF; hide = Vector3.INF; blind = 0; _alarm = Vector3.INF; _roam = Vector3.INF; lost = 9; _ab = g.rng.randf_range(2, 9)

func step(dt: float) -> Array:
	if not o.on: return ctl.ext(g.time)
	if ctl.life != o.life:
		if ctl.kit_i == o.kit and ctl.p.distance_to(o.p) < 9: ctl.p = o.p; ctl.v = Vector3.ZERO; ctl.life = o.life
		else: born()
	if ctl.kit_i != o.kit: ctl.set_kit(g.kit(id)); ctl.kit_i = o.kit
	blind -= dt; _think -= dt; lost += dt; hide_t -= dt; _ab -= dt; ctl.stopped = g.S.get("stop", false); g.feel(id, ctl)
	if g.S.has("cart"): ctl.bar = g._bar()
	if _think <= 0: _think = .13; _see()
	ctl.jump = false; ctl.want_ab = false
	if ctl.stopped: ctl.fire = false; ctl.move = Vector2.ZERO
	else: _act(dt)
	_turn(dt); ctl.step(dt)
	return ctl.ext(g.time)

func hit_by(by: int) -> void: if not foe and by != id: _alarm = g.pl[by].p + Vector3(g.rng.randf_range(-2, 2), 1.2, g.rng.randf_range(-2, 2)); _look = _alarm; _free = .8

func _see() -> void:
	var e := g.eye(o); var f := SGuns.dir(ctl.yaw, 0); var best := 0; var bv := INF
	if blind <= .3:
		for t in g.ids:
			if not g.pl[t].on or not g.foe(id, t): continue
			var q: Dictionary = g.pl[t]; var d: Vector3 = q.p + Vector3.UP * 1.1 - e; var l := d.length()
			if q.fl & SCtl.SLIDE and l > 5: continue
			if t != foe and l > 3.0 and f.dot(d / l) < .35: if g.time - q.shot < .4 and l < 16 and not foe: _alarm = q.p + Vector3.UP; _free = .6; continue
			if l > 45 or l > 7 and g.S.sm and g.smoky(e, e + d): continue
			if not g.m.sees(e, e + d) and not g.m.sees(e, g.eye(q)): continue
			var v := l - (4.0 if t == foe else 0.0) - (3.0 if q.hp < 40 else 0.0)
			if v < bv: bv = v; best = t
	_vis = best != 0
	if best: if best != foe: foe = best; seen = 0; _side = 1.0 if g.rng.randf() < .5 else -1.0
	if best: last = g.pl[best].p; lost = 0
	elif foe and (lost > 2.6 or not g.pl[foe].on): foe = 0
	_goal = g.goal(id, self)
	if _goal.is_empty() or not _goal.has("p"): _goal.merge({"p": roam()})
	var low: float = o.hp / o.max
	if low < .45 and g.m.heals and not _goal.get("run", false):
		for i in g.m.heals.size(): if g.time >= g.heal_at[i] and g.m.heals[i].distance_to(o.p) < 14: _goal["p"] = g.m.heals[i]; _goal["stay"] = false
	if _vis and hide_t <= 0 and (low < .4 or ctl.load_t > .7) and not _goal.get("run", false) and g.rng.randf() < .35: _cover()
	var want: Vector3 = hide if hide_t > 0 else _goal.p
	if foe and hide_t <= 0 and not _goal.get("run", false) and not _goal.get("stay", false):
		var gun := SGuns.g(ctl.gun()); if gun.get("shot", "") in ["melee", "roll"] or gun.has("fall") and o.p.distance_to(last) > gun.fall[0] * 1.2 or not _vis and not (_goal.get("calm", false) and o.p.distance_to(last) > 9): want = last
	go(want)
	if _ab <= 0 and ctl.bag: _wish()

func _wish() -> void:
	_ab = g.rng.randf_range(1.5, 4); ctl.sel = g.rng.randi() % ctl.bag.size(); if ctl.ab_left == 0: ctl._next()
	var k: String = ctl.bag[ctl.sel][0]; var d := last.distance_to(o.p) if foe else 99.0
	match k:
		"dash": ctl.want_ab = foe != 0 and (d < 9 or o.hp < 45) or g.rng.randf() < .12
		"shield": ctl.want_ab = foe != 0 and _vis
		"heal": ctl.want_ab = g.ids.any(func(t: int) -> bool: return g.pl[t].on and not g.foe(id, t) and g.pl[t].hp < g.pl[t].max * .65 and g.pl[t].p.distance_to(o.p) < 4)
		"flash": ctl.want_ab = foe != 0 and not _vis and d > 5 and d < 18       # around the corner, not into his face
		_: ctl.want_ab = foe != 0 and d > 6 and d < 20 or g.time > 12 and g.rng.randf() < .1
	if ctl.want_ab: _step_ab = true
var _step_ab := false

func _cover() -> void:                    # a spot nearby that he cannot see
	var e := g.eye(g.pl[foe]) if foe else last + Vector3.UP * 1.4; var bd := INF
	for i in 9:
		var a := g.rng.randf() * TAU; var q: Vector3 = o.p + Vector3(cos(a), 0, sin(a)) * g.rng.randf_range(1.5, 6); var c := g.m.cell(q)
		if c < 0 or not g.m.open(c) or g.m.cyi[c] or g.m.top[c] > o.p.y + 1: continue
		q = g.m.mid(c)
		if g.m.sees(e, q + Vector3.UP * .9): continue
		var d := q.distance_to(o.p) + g.rng.randf() * 2; if d < bd: bd = d; hide = q; hide_t = 2.4

func roam() -> Vector3:                   # nothing to do: go where people are
	if _roam != Vector3.INF and _roam.distance_to(o.p) > 2.5: return _roam
	var a := g.ids.filter(func(t: int) -> bool: return g.pl[t].on and g.foe(id, t))
	if a and g.rng.randf() < .65: _roam = g.pl[a[g.rng.randi() % a.size()]].p
	else:
		for i in 12: var c := g.rng.randi() % (g.m.w * g.m.h); if g.m.open(c) and not g.m.cyi[c] and g.m.nav.get_point_connections(c).size() > 2: _roam = g.m.mid(c); break
	return _roam if _roam != Vector3.INF else o.p

func go(p: Vector3) -> void:
	if to != Vector3.INF and to.distance_to(p) < 1.5 and wi < way.size(): return
	to = p; way = g.m.way(o.p, p); wi = 1 if way.size() > 1 else 0

func _act(dt: float) -> void:
	var gun := SGuns.g(ctl.gun()); var e := g.eye(o); var near: float = o.p.distance_to(_goal.p) if _goal else 9.0; ctl.use = false; ctl.low = false; ctl.slow = false; ctl.alt = false; ctl.want_ab = _step_ab; _step_ab = false
	# feet
	var mv := Vector3.ZERO; var stay: bool = _goal.get("stay", false) and near < 1.6 and hide_t <= 0
	if not stay and wi < way.size():
		var q := g.m.mid(way[wi]); var d: Vector3 = q - o.p; d.y = 0
		while d.length() < .55 and wi < way.size() - 1: wi += 1; q = g.m.mid(way[wi]); d = q - o.p; d.y = 0
		if d.length() < .3 and wi == way.size() - 1: wi += 1
		mv = d.normalized()
		var hh := g.m.height(way[mini(wi, way.size() - 1)])
		if hh > o.p.y + SMap.STEP and d.length() < 1.5: ctl.jump = ctl.ground
		_stuck = _stuck + dt if ctl.p.distance_to(_was) < .02 else maxf(0, _stuck - dt * 2)
		if _stuck > .35: ctl.jump = ctl.ground; mv = mv.rotated(Vector3.UP, 1.1 * _side)
		if _stuck > .9: _stuck = 0; _side = -_side; way.clear(); to = Vector3.INF
	elif not stay: to = Vector3.INF
	_was = ctl.p
	if stay and _goal.get("use", false): ctl.use = true
	# hands
	ctl.fire = false; var melee: bool = gun.get("shot", "") == "melee"
	if _vis and foe and g.pl[foe].on and not ctl.use:
		seen += dt; var t: Dictionary = g.pl[foe]; var l := e.distance_to(t.p + Vector3.UP); var aimp: Vector3 = t.p + Vector3.UP * ((.62 if t.fl & SCtl.DUCK else .92) + .3 * skill)
		if gun.get("shot", "") == "ball": aimp += t.v * (l / gun.vel); aimp.y += .5 * gun.grav * pow(l / gun.vel, 2) - (.5 if gun.has("boom") else 0.0)
		else: aimp -= Vector3.ZERO
		_look = aimp; _free = .5
		var off := SGuns.dir(ctl.yaw + ctl.rec.x, ctl.pitch + ctl.rec.y).angle_to(aimp - e); var tol := maxf(.045, .5 / l) if not melee else .7
		_strafe -= dt; if _strafe <= 0: _strafe = g.rng.randf_range(.3, .9); _side = -_side if g.rng.randf() < .7 else _side; _duck = .7 if g.rng.randf() < .18 and l > 8 else 0.0
		_duck -= dt; ctl.low = _duck > 0 and not melee
		var r := Vector3(-cos(ctl.yaw), 0, sin(ctl.yaw))
		if melee: ctl.fire = l < gun.reach + .2 and off < .6
		elif hide_t <= 0:
			_burst -= dt; if _burst < -_pause: _burst = g.rng.randf_range(.35, .9); _pause = g.rng.randf_range(.12, .5) * (1.4 - skill)
			ctl.fire = seen > lerpf(.6, .28, skill) - (.16 if stay else 0.0) + (.35 if gun.has("ads") else 0.0) and off < tol and (_burst > 0 or l < 7) and (ctl.since > gun.c * (1.0 if gun.has("auto") else 1.25))
			ctl.alt = gun.has("ads") and l > 6 or l > 16 and gun.zoom > 1.2
			if gun.has("ads") and l > 6: ctl.fire = ctl.fire and ctl.aim > .95
			if not _goal.get("run", false) and gun.get("shot", "") != "roll":
				var keep := 5.0 if gun.has("fall") else 11.0
				mv = r * _side * (.0 if ctl.fire and gun.mv > .03 and skill > .4 and l > 7 else 1.0) + (mv * .8 if l > keep else Vector3.ZERO)
				if gun.get("shot", "") == "roll": mv = (t.p - o.p).normalized()
	else:
		seen = maxf(0, seen - dt * .7)
		if foe and lost < 2.6: _look = last + Vector3.UP * 1.2
		elif _free > 0: _free -= dt
		elif _goal.has("look") and near < 3.0: _look = _goal.look
		elif mv != Vector3.ZERO: _look = e + mv * 6; var k := mini(wi + 3, way.size() - 1); if k >= 0: _look = Vector3(0, 1.3, 0) + g.m.mid(way[k]) if g.m.mid(way[k]).distance_to(o.p) > 1.5 else _look
		if gun.mag > 0 and ctl.ammo[ctl.slot] < gun.mag * .5 and ctl.since > 1.2: ctl.want_load = true
	if _goal.get("spray", false) and not (_vis and foe): ctl.fire = true; var a := g.time * 2.6 + id; _look = o.p + Vector3(sin(ctl.yaw), 0, cos(ctl.yaw)) * 3 + (mv * 4 if mv != Vector3.ZERO else Vector3.ZERO) + Vector3(sin(a) * 2.5, 0.2, cos(a) * 1.0)
	if ctl.kit.get("slide", false) and ctl.surf > 0 and not ctl.fire and not _vis and mv != Vector3.ZERO and sin(g.time + id * 2.0) > .3: ctl.low = true
	mv.y = 0; if mv.length() > 1: mv = mv.normalized()
	var s := sin(ctl.yaw); var c := cos(ctl.yaw); ctl.move = Vector2(-c * mv.x + s * mv.z, -s * mv.x - c * mv.z)
	if _goal.get("quiet", false) and not foe: ctl.slow = true

func _turn(dt: float) -> void:            # the hand on the mouse: quick, a bit late, never quite still
	if _look == Vector3.INF: return
	var r := g.rng; _wv += (Vector2(r.randf_range(-1, 1), r.randf_range(-1, 1)) * 2.6 - _wob * 9 - _wv * 3.0) * dt * 3.0; _wob += _wv * dt
	var d := _look - g.eye(o); var hard := 1.0 + (1.2 if foe and Vector2(g.pl[foe].v.x, g.pl[foe].v.z).length() > 3 else 0.0) - minf(seen * .4, .5) + (2.0 if blind > 0 else 0.0)
	var err := _wob * lerpf(.17, .07, skill) * hard; var ty := atan2(d.x, d.z) + err.x; var tp := atan2(d.y, Vector2(d.x, d.z).length()) + err.y * .6
	if ctl.since < .15: tp -= ctl.rec.y * (.35 + .5 * skill)
	var k := lerpf(6.5, 11.0, skill); var top := 9.0; var a := clampf(angle_difference(ctl.yaw, ty) * k, -top, top); var b := clampf((tp - ctl.pitch) * k, -top, top)
	_tv = _tv.lerp(Vector2(a, b), 1 - exp(-22 * dt)); ctl.yaw = wrapf(ctl.yaw + _tv.x * dt, -PI, PI); ctl.pitch = clampf(ctl.pitch + _tv.y * dt, -1.4, 1.4)
