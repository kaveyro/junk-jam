extends Cars
var pts := {}
var r := 13.0
var plate: Node3D
var jelly: Node3D
var wob := 0.0
const PUD := 1.7                    # the pudding in the middle throws everybody back
func setup() -> void:
	r = 15.0 + ids.size() * .8; fence = false; circle_spawn(r * .55); S = {"r": r, "s": pts}; pack()
	for i in ids: pts[i] = 0
func floor_at(p: Vector3) -> float: return 0.0 if Vector2(p.x, p.z).length() < r + .3 else -INF
func tick(dt: float) -> void:
	if time > 14: r = maxf(8.0 + ids.size() * .45, r - dt * .11 * kn("speed"))
	for i in ids:
		var o: Dictionary = pl[i]
		if o.on:
			drive(i, pad(i), dt, 11, 27, 3.0)
			var rim: Vector3 = o.p * Vector3(1, 0, 1); var far := rim.length()
			if far > r - 2.0 and far < r + .2 and not o.air and time - o.get("byt", -9.0) > 1.1:      # the raised rim holds everybody who was not pushed
				rim /= far; var go_ := o.v.dot(rim) as float
				if go_ > 0: o.v -= rim * go_ * minf(1, dt * lerpf(3, 16, (far - r + 2.0) / 2.0))
			var q: Vector3 = o.p * Vector3(1, 0, 1); if q.length() < PUD + .9 and o.p.y < 2.2: q = q.normalized() if q.length() > .05 else Vector3.RIGHT; o.p = Vector3(q.x * (PUD + .9), o.p.y, q.z * (PUD + .9)); o.v = q * maxf(11, o.v.length() * 1.1) + Vector3.UP * 4; o.stun = .25; fx("jelly", []); snd("boost", 1.6)
			if o.p.y < -8:
				o.on = false; o.cd = 1.4; pts[i] -= 1; snd("splash"); fx("burst", [o.p, Game.me.color(i), 26]); fx("shake", [.35]); fx("at", [Vector3(o.p.x, 0, o.p.z).limit_length(r), "-1", Game.me.color(i).lightened(.3)])
				if o.has("by") and time - o.byt < 4: pts[o.by] += 2; snd("coin"); fx("at", [pl[o.by].p, "+2", UI.GOLD])
		else:
			o.cd -= dt; if o.cd <= 0: var a := rng.randf() * TAU; o.on = true; o.p = Vector3(cos(a), 0, sin(a)) * r * .5 + Vector3.UP * 5; o.v = Vector3.ZERO; o.safe = 1.0; o.f = a; o.erase("by")
	crash(1.75 + time * .008); S.r = r; S.s = pts; pack()
func rank() -> Array: return rank_by(func(i: int) -> int: return pts[i])
func chip(id: int) -> String: return str(S.get("s", {}).get(id, 0))
func bot(id: int, p: Pad, _dt: float) -> void:
	var o: Dictionary = pl[id]; var e := near(id)
	var out: float = o.v.dot(o.p.normalized()); p.press(0, false)
	if o.p.length() > r - 1.3 - maxf(0, out) * .22: p.move = Vector2(-o.p.x, -o.p.z).normalized().rotated(.5 if id % 2 else -.5); return
	if not e: return
	var t: Vector3 = pl[e].p + pl[e].v * .25; var d: float = t.distance_to(o.p)
	if t.length() < o.p.length() - .5 and d > 2.5 and d < 7: t = t * .3                                  # get inside first, then push outwards
	if Geometry2D.get_closest_point_to_segment(Vector2.ZERO, Vector2(o.p.x, o.p.z), Vector2(t.x, t.z)).length() < PUD + .6: t += Vector3(-o.p.z, 0, o.p.x).normalized() * 4 * (1 if id % 2 else -1)
	go(id, p, t, 0); p.press(0, d < 6.5 and o.get("fuel", 1.0) > .25 and pl[e].p.length() > o.p.length() - .5)
func build() -> void:
	var z: float = S.r / 13.0; Make.world(self, Color("#d8683a"), Color("#fce0a8"), knob.has("dark")); camera(Vector3(0, 27, 18.5) * z, Vector3(0, -1, -.1), 42); plate = Node3D.new(); add_child(plate); var rim := Make.mat(Color("#e8452e"), .3, .5)
	Make.add(plate, Make.tube(1, .96, .6, 64), rim, Vector3(0, -.3, 0)); Make.add(plate, Make.tube(.95, .95, .605, 64), Make.mat(Color("#dfcda4"), .3), Vector3(0, -.299, 0)); Make.add(plate, Make.tube(.78, .78, .61, 64), Make.mat(Color("#2b8f88"), .3), Vector3(0, -.297, 0)); Make.add(plate, Make.tube(.6, .6, .62, 64), Make.mat(Color("#dfcda4"), .3), Vector3(0, -.294, 0))
	var u := Junk.new(); u.tube(1.5, 3.2, 9, Color("#c9b48c"), Vector3(0, -5.2, 0)); u.bake(self, .4); jelly = Node3D.new(); add_child(jelly); var j := Junk.new(); j.tube(1.1, PUD, 1.5, Color("#e2607f"), Vector3(0, .75, 0), Vector3.ZERO, 18); j.tube(1.0, 1.25, .3, Color("#f7e6c8"), Vector3(0, 1.55, 0), Vector3.ZERO, 18); j.ball(.38, Color("#c8202e"), Vector3(0, 1.95, 0)); j.bake(jelly, .15)
	decor(Junk.KITCHEN, Color("#8f4a32"), Rect2(-S.r * 1.5, -S.r * 1.2, S.r * 3.0, S.r * 2.4), -9.5, 3, 1.6 * z); make_cars()
func view(dt: float) -> void: show_cars(dt); plate.scale = Vector3(S.r, 1, S.r); wob = maxf(0, wob - dt * 1.6); var w := sin(time * 28) * wob * .22; jelly.scale = Vector3(1 + w, 1 - w, 1 + w)
func on_fx(n: String, a: Array) -> void: super(n, a); if n == "jelly": wob = 1.0
