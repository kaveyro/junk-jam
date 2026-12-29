extends SceneTree
# Numbers of the small physics:   godot --headless --path . --script tests/phys.gd
const DT := 1.0 / 60
var bad := 0
func ok(n: String, yes: bool, info: Variant) -> void: print("ok   " if yes else "FAIL ", n, "  ", info); bad += int(not yes)
func world(w := 40.0) -> Phys: var ph := Phys.new(); ph.body(Vector2(0, -1), [Phys.box(w, 2)], {"type": 0}); return ph
func energy(ph: Phys) -> float:
	var e := 0.0
	for b in ph.list(): e += (ph.vel[b].length_squared() / 2 + 20 * ph.pos[b].y) / ph.im[b] + (ph.om[b] ** 2 / 2 / ph.ii[b] if ph.ii[b] else 0.0)
	return e
func _init() -> void:
	# stack of 20 boxes, not perfectly placed
	for nap in [true, false]:
		var ph := world(); ph.nap = nap; var a := []
		for i in 20: a.append(ph.body(Vector2(.03 * sin(i * 5.0), .5 + i * 1.02), [Phys.box(1, 1)]))
		var t0 := Time.get_ticks_usec(); for i in 1200: ph.step(DT)
		ok("stack 20 nap=%s" % nap, ph.pos[a[19]].y > 19.2 and absf(ph.pos[a[19]].x) < .8, [ph.pos[a[19]], "asleep", a.filter(func(b: int) -> bool: return ph.up[b] == 0).size(), "ms", (Time.get_ticks_usec() - t0) / 1200000.0])
	# heavy on light
	var p2 := world(); for i in 5: p2.body(Vector2(0, .5 + i), [Phys.box(1, 1)], {"dens": .3})
	var hv := p2.body(Vector2(0, 5.8), [Phys.box(1.6, 1.6)], {"dens": 3.0}); for i in 600: p2.step(DT)
	ok("heavy on light", p2.pos[hv].y > 5.5, p2.pos[hv])
	# pyramid + time
	var p3 := world(); p3.nap = false; var last := 0
	for r in 8: for c in 8 - r: last = p3.body(Vector2((c - (7 - r) / 2.0) * 1.05, .5 + r), [Phys.box(1, 1)])
	for i in 100: p3.step(DT)
	var t1 := Time.get_ticks_usec(); for i in 300: p3.step(DT)
	ok("pyramid 36", p3.pos[last].y > 7.3, [p3.pos[last], "contacts", p3.ca.size(), "ms/step", (Time.get_ticks_usec() - t1) / 300000.0])
	# energy of a closed heap must not grow
	var p4 := world(16); p4.nap = false; for x: float in [-8.5, 8.5]: p4.body(Vector2(x, 10), [Phys.box(1, 30)], {"type": 0})
	for i in 40: p4.body(Vector2(-6 + i % 7 * 2, 2 + i / 7 * 2.2), [[Phys.box(1.4, .7), Phys.ball(.5), Phys.poly(PackedVector2Array([Vector2(-.6, -.5), Vector2(.6, -.5), Vector2(0, .7)])), Phys.pill(Vector2(-.5, 0), Vector2(.5, 0), .3)][i % 4]], {"re": .3, "ang": i})
	var e0 := energy(p4); var worst := 0.0; var lost := 0; t1 = Time.get_ticks_usec()
	for i in 900:
		p4.step(DT); var e := energy(p4); worst = maxf(worst, (e - e0) / absf(e0)); e0 = minf(e0, e) if e < e0 else e0
	for b in p4.list(): if p4.pos[b].y < -.2 or absf(p4.pos[b].x) > 8.2: lost += 1
	ok("heap of 40", worst < .02 and lost == 0, ["growth", worst, "lost", lost, "contacts", p4.ca.size(), "ms/step", (Time.get_ticks_usec() - t1) / 900000.0])
	# no tunnelling
	var out := 0
	for i in 40: var q := world(); q.body(Vector2(0, 3), [Phys.box(3, .3)], {"type": 0}); var b := q.body(Vector2(0, 14), [Phys.ball(.25) if i % 2 else Phys.box(.5, .5)], {"vel": Vector2(0, -20 - i), "ang": i}); for k in 50: q.step(DT); if q.pos[b].y < 3 and absf(q.pos[b].x) < 1.4: out += 1; break
	ok("no tunnelling up to 60 u/s", out == 0, out)
	# chain and ragdoll arm keep together; rope length
	var p5 := world(); var top := p5.body(Vector2(0, 14), [Phys.box(1, .4)], {"type": 0}); var ball := p5.body(Vector2(8, 14), [Phys.ball(1)], {"dens": 4.0}); p5.rope(top, ball, Vector2(0, 14), Vector2(8, 14), 8); var far := 0.0
	for i in 900: p5.step(DT); far = maxf(far, p5.pos[ball].distance_to(Vector2(0, 14)))
	ok("wrecking ball rope", far < 8.6, ["longest", far])
	var p6 := world(); p6.nap = false; var prev := 0; var gap := 0.0; var jo := []
	for i in 8: var b := p6.body(Vector2(i * .8, 8), [Phys.pill(Vector2(-.3, 0), Vector2(.3, 0), .15)], {"grp": 1}); jo.append(p6.hinge(prev, b, Vector2(i * .8 - .4, 8), -1.0, 1.0)); prev = b
	for i in 600:
		p6.step(DT); for j: int in jo: gap = maxf(gap, (p6.at(p6.pin_a[j], p6.pin_la[j]) - p6.at(p6.pin_b[j], p6.pin_lb[j])).length())
	ok("hinges", gap < .12, ["gap", gap])
	# slope: friction holds and lets go
	for f: float in [.1, .9]:
		var q := Phys.new(); q.body(Vector2.ZERO, [Phys.box(30, 1)], {"type": 0, "ang": .45, "fr": f}); var b := q.body(Vector2(0, 1.12).rotated(.45), [Phys.box(1, 1)], {"ang": .45, "fr": f}); for i in 30: q.step(DT)
		var s := q.pos[b]; for i in 120: q.step(DT)
		ok("slope friction %s" % f, (q.pos[b].distance_to(s) < .1) == (f > .5), q.pos[b].distance_to(s))
	# bounce
	var p7 := world(); var bb := p7.body(Vector2(0, 5), [Phys.ball(.5)], {"re": .8}); var hi := 0.0; var down := false
	for i in 200: p7.step(DT); down = down or p7.pos[bb].y < .6; if down: hi = maxf(hi, p7.pos[bb].y)
	ok("bounce .8", hi > 2.8 and hi < 4.2, hi)
	# compound: centre of mass and origin
	var p8 := world(); var co := p8.body(Vector2(0, 1), [Phys.box(2, .4), Phys.box(.4, 1.2, Vector2(.8, .8))]); for i in 200: p8.step(DT)
	ok("compound rests", absf(p8.origin(co).y - .2) < .03 and absf(p8.ang[co]) < .02 and p8.up[co] == 0, [p8.origin(co), p8.ang[co]])
	print("PHYS ", "OK" if bad == 0 else "%d FAILED" % bad); quit()
