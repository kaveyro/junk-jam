extends Node
# Map editor and shooter kit with a "person" at the keyboard:   godot --headless --path . -- test net … is not needed;  run with  -- test editor [pic]
var g: Game
var bad := 0
func want(ok: bool, t: String) -> void: if not ok: bad += 1; print("FAIL ", t)
func go(r: Node, a: Dictionary) -> void:
	if a.has("perf"): g = Game.me; r.add_child(self); await perf(r, a); return
	g = Game.me; r.add_child(self); g._enter(); g.hud._editor(); await r.wait(4); var e: Control = g.hud.screen.get_child(0)
	if a.has("pic"):
		e.map = SMap.clean(SMap.list("res://maps")[a.get("map", "dachboden") + ".json"]); e.sym = 0; e._after(); e._palette(); e.tool_ = "teapot"; e._palette(); e.grid.over = Vector2i(18, 8); await r.wait(70); await r.snap("editor_1")
		e._maps(); await r.wait(20); await r.snap("editor_2"); e._share(); await r.wait(20); await r.snap("editor_3"); e._close(); e.map = SMap.empty(24, 18); e._after(); await r.wait(50); await r.snap("editor_4"); return
	# painting
	e.map = SMap.empty(24, 20); e.past.clear(); e.sym = 1; e.tool_ = "#"; e.brush = 1; var m0: Dictionary = e.map.duplicate(true)
	e.press(Vector2i(5, 5), false, true); e.drag(Vector2i(9, 5)); e.grid.over = Vector2i(9, 5); e.press(Vector2i(9, 5), false, false)
	want(e.map.rows[5].substr(5, 5) == "#####" and e.map.rows[14].substr(14, 5) == "#####", "line and its twin"); e.undo(); want(e.map == m0, "undo"); e.redo(); want(e.map != m0, "redo")
	e.tool_ = "a"; for q in [Vector2i(2, 2), Vector2i(2, 4), Vector2i(4, 2), Vector2i(4, 4)]: e.press(q, false, true); e.press(q, false, false)
	e._check(); want(e.sm.spawns.b.size() == 4, "twin starts"); want("ladder" in e.sm.modes() and "paintball" in e.sm.modes(), "modes %s" % [e.sm.modes()])
	e.tool_ = "teapot"; e.press(Vector2i(10, 8), false, true); e.press(Vector2i(10, 8), false, false); want(e.map.obj.any(func(o: Array) -> bool: return o[0] == "teapot"), "prop")
	seed(7)
	for i in 700:                       # a monkey at the mouse: whatever comes out must be a clean map
		e.tool_ = (SMap.TILES.keys() + SMap.PROPS.keys() + SMap.MARKS.keys() + ["track"]).pick_random(); e.brush = randi() % 4; e.sym = randi() % 3; e.rot = randi() % 8; var c := Vector2i(randi() % 24, randi() % 20); var d := Vector2i(randi() % 24, randi() % 20); e.grid.over = d
		var right := randf() < .3; e.press(c, right, true); e.drag(d); e.press(d, right, false); if randf() < .2: e.undo()
		if randf() < .1: e.redo()
		if i % 50 == 0: e._check(); want(SMap.clean(e.map).get("rows") == e.map.rows and SMap.clean(e.map).obj == e.map.obj and SMap.clean(e.map).path == e.map.path, "monkey map is not clean")
	want(SMap.from_code(SMap.to_code(SMap.clean(e.map))) == SMap.clean(e.map), "code of the monkey map")
	# test game with a person whose computer sends nonsense, cheats, and plays honestly
	g.seats.clear(); g.add_seat("kbm", "kbm", "Human"); for i in 3: g.add_bot()
	g.start_single("ladder", "none"); while g.flow.phase != "play": g.step(1.0 / 60)
	var id: int = g.seats[0].id; var o: Dictionary = g.mod.pl[id]; var junk := [[], [1], [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11], ["a", "b", {}, [], null, 1, 1, 1, 1, 1, 1]]
	for i in 400:
		var x := [o.life, Vector3(randf_range(-90, 90), 1, 3), Vector2(NAN if i % 3 else 2.0, 1e30), randi(), 1e18, randi() % 90 - 40, randi() % 60, Vector3(INF, 0, 0) if i % 2 else Vector3(1e20, -1e20, 1e20), Vector3.ZERO, Vector3.ONE, randi() % 30]
		g.pad(id).ext = junk[i / 4 % 4] if i % 2 else x; g.step(1.0 / 60)
		want(o.p.is_finite() and is_finite(o.y) and is_finite(o.q) and not g.mod.m.inside(o.p), "nonsense got through %s" % o.p)
	var c := SCtl.new(); c.m = g.mod.m; var fixes := 0; var walked := 0.0; var shots := 0
	for i in 60 * 40:
		if not g.mod or g.flow.phase != "play": break
		if o.life != c.life:
			if c.life >= 0 and o.on and o.p.distance_to(c.p) < 6 and o.hp > 0 and g.mod.time > 9: fixes += int(o.hp < o.max or true)
			c.reset(o.p, o.y, g.mod.kit(id)); c.life = o.life; c.kit_i = o.kit
		if i % 40 == 0: c.move = Vector2.from_angle(randf() * TAU); c.jump = randf() < .3; c.low = randf() < .2
		c.yaw += .03; c.fire = i % 90 < 45; if o.on: var w := c.p; c.step(1.0 / 60); walked += w.distance_to(c.p)
		for q in c.out: shots += int(q[0] == "shot")
		if i % 2: g.pad(id).ext = c.ext(g.mod.time - .08)
		g.step(1.0 / 60)
	print("walked %.0f m, %d shots, %d corrections without dying, hits %d falls %d" % [walked, shots, fixes, o.k, o.d]); want(walked > 40 and shots > 10, "did not play"); want(fixes <= 8, "honest player corrected too often")
	if g.flow.phase != "lobby": g.to_lobby()
	# the way from the editor into a test game and back
	g.hud._editor(); e = g.hud.screen.get_child(g.hud.screen.get_child_count() - 1); e.map = SMap.clean(SMap.list("res://maps")["schuppen.json"]); e.map.name = "Mine"; e.play("paintball"); await r.wait(3)
	for i in 60 * 60:
		if g.flow.phase == "play": break
		g.step(1.0 / 60)
	want(g.mod != null and g.mod.K.map.name == "Mine", "own map in the test game"); g.to_lobby(); await r.wait(3)
	e = g.hud.screen.get_child(g.hud.screen.get_child_count() - 1); want(e.get("map") is Dictionary and e.map.get("name") == "Mine" and not g.opt.has("map"), "back in the editor")
	print("EDITOR ", "OK" if bad == 0 else "%d FAILED" % bad)

func perf(r: Node, a: Dictionary) -> void:         # what a shooter costs: -- test editor perf mod=escort,circuit n=8  (through tests/abseits.ps1)
	var vp := g.get_viewport().get_viewport_rid(); RenderingServer.viewport_set_measure_render_time(vp, true)
	for id: String in a.mod.split(","):
		r.fill(int(a.get("n", "8"))); seed(3); g.start_single(id, "none"); Module.skip_fx = true
		while not (g.flow.phase == "play" and g.mod.time > 9): g.step(1.0 / 60)
		Module.skip_fx = false; var c := {"step": [], "view": [], "hud": [], "cpu": [], "gpu": [], "draws": [], "prims": []}
		for i in 900:
			if not g.mod or g.flow.phase != "play": break
			var t := Time.get_ticks_usec(); g.step(1.0 / 60); c.step.append((Time.get_ticks_usec() - t) / 1000.0)
			if not g.mod: break
			t = Time.get_ticks_usec(); g.mod.view(1.0 / 60); c.view.append((Time.get_ticks_usec() - t) / 1000.0); await get_tree().process_frame
			if i > 20: c.cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(vp)); c.gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(vp)); c.draws.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)); c.prims.append(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000); if g.mod and g.mod.get("pic"): c.hud.append(g.mod.pic.hud.cost)
		var l := "PERF " + id.rpad(10)
		for k in c: c[k].sort(); if c[k]: l += " %s %.2f/%.2f/%.1f" % [k, c[k][c[k].size() / 2], c[k][c[k].size() * 95 / 100], c[k][-1]]
		print(l); if g.flow.phase != "lobby": g.to_lobby()
