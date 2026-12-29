extends Course
var fz := 14.0
var out_ := {}               # seat -> time it was swallowed
var wall: Node3D
func setup() -> void: many = 7; super(); S["f"] = fz
func tick(dt: float) -> void:
	super(dt); var last := -INF
	for i in ids: if pl[i].on and not i in done: last = maxf(last, pl[i].p.z)
	fz -= dt * (0.0 if time < 2.5 else lerpf(2.6, 5.4, clampf(time / 45, 0, 1)) + maxf(0, fz - last - 9.5) * .8 * float(last > -INF)) * kn("speed")          # never far behind the last one
	for i in ids: if pl[i].on and not i in done and pl[i].p.z > fz: pl[i].on = false; out_[i] = time; fx("boom", [pl[i].p + Vector3.UP, 2.0]); fx("say", [[Game.me.nm(i) + " is dust!", Game.me.nm(i) + " ist Staub!"], Game.me.color(i)])
	S["f"] = fz
	if alive().filter(func(i: int) -> bool: return not i in done).is_empty(): over = true
	if alive().size() <= 1 and ids.size() > 2 and done.is_empty(): over = true
func rank() -> Array:
	var a := ids.filter(func(i: int) -> bool: return not i in done); a.sort_custom(func(x: int, y: int) -> bool: return best[x] - (1000 if pl[x].on else 0) < best[y] - (1000 if pl[y].on else 0)); return (done + a).map(func(i: int) -> Array: return [i])
func back(z: float) -> float: return minf(super(z), fz - 2.5)
func build() -> void:
	super(); wall = Node3D.new(); add_child(wall); var r := RandomNumberGenerator.new(); r.seed = 3
	for k in 26: var s := r.randf_range(1.1, 2.2); var b := Make.add(wall, Make.ball(s), Make.mat([Color("#8d8391"), Color("#a89cab"), Color("#77707d")][k % 3], 1.0), Vector3(-8 + (k % 9) * 2, s * .8 + k / 9 * 1.9, r.randf_range(-.4, 1.6))); for e: float in [-.35, .35]: Make.add(b, Make.ball(.26 * s), Make.mat(Color.WHITE), Vector3(e * s, .3 * s, -.85 * s)); Make.add(b, Make.ball(.13 * s), Make.mat(Color("#111111")), Vector3(e * s, .3 * s, -1.05 * s))
func view(dt: float) -> void: super(dt); wall.position = wall.position.lerp(Vector3(0, ground(S.f) - .3, S.f), 1 - exp(-10 * dt)); for k in wall.get_child_count(): wall.get_child(k).position.y += sin(time * 7 + k * 2) * dt * 2.2
