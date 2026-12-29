extends Node
# Pictures of the characters:  bash tests/shots.sh gallery=bodies,patterns,hats,eyes,mouths,limbs,backs,cheer,broken,random,moods   ->  shots/g_*.jpg
var r: Node
func go(run: Node, a: Dictionary) -> void:
	r = run
	if a.gallery is String and a.gallery == "mini": await dressing(); return
	if a.gallery is String and a.gallery == "cost": await cost(); return
	if a.gallery is String and a.gallery == "keys": await keys(); return
	for k: String in ((a.gallery if a.gallery is String else "bodies,patterns,hats,eyes") as String).split(","):
		seed(int(a.get("seed", "3"))); await show_(k)
func dressing() -> void:                      # dressing with gamepad / phone in the lobby
	seed(4); r.fill(5); var g: Game = r.g
	for i in 3: g.seats[i].kind = ["pad", "phone", "pad"][i]; g.seats[i].dev = ["pad:8", "phone:x", "pad:9"][i]
	g._enter(); await r.wait(30); for i in 3: g.pad(g.seats[i].id).tap(2)
	await r.wait(10); g.pad(g.seats[1].id).move = Vector2(0, 1); await r.wait(4); g.pad(g.seats[1].id).move = Vector2.ZERO; g.pad(g.seats[2].id).tap(0); g.pad(g.seats[4].id).move = Vector2(-1, -.2)
	await r.get_tree().create_timer(1.6).timeout; await r.snap("g_mini"); g.pad(g.seats[4].id).move = Vector2.ZERO
	for i in 3: g.pad(g.seats[i].id).tap(2)
	await r.wait(5); if not g.hud.stage._mini.is_empty(): push_error("SCRIPT mini panels stay open")
func cost() -> void:                      # time of the script per figure and draw calls
	for n in [8, 42]:
		var w := Node3D.new(); r.g.add_child(w); r.g.hud.visible = false; Make.world(w, Color.GRAY, Color.GRAY); var c := Camera3D.new(); w.add_child(c); c.look_at_from_position(Vector3(0, 12, 14), Vector3.ZERO); c.current = true; var a := []
		if r.g.hud.stage: r.g.hud.stage.queue_free(); r.g.hud.stage = null
		var t0 := Time.get_ticks_usec()
		for i in n: var f := Fig.make(i, Look.random() if n == 8 else 0, Game.COLORS[i % 8], "x" if n == 8 else ""); f.position = Vector3(i % 8 * 2 - 7, 0, i / 8 * 2 - 4); f.vel = Vector3(4, 0, 0); w.add_child(f); a.append(f)
		var t1 := Time.get_ticks_usec(); for k in 100: for f in a: f._process(.016)
		var t2 := Time.get_ticks_usec(); await r.wait(5); print("ERROR-free: n=%d build %.1f ms, script %.0f us per figure and frame, %d draw calls, %d k triangles" % [n, (t1 - t0) / 1000.0, (t2 - t1) / 100.0 / n, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000]); w.queue_free(); await r.wait(2)
func keys() -> void:                      # the dialog without a mouse: random, category, choice, close
	r.fill(3); var g: Game = r.g; g.seats[0].kind = "kbm"; g._enter(); Builder.open(g.hud, g.seats[0].id); await r.wait(5); var log := []
	for x in ["accept", "right", "up", "up", "accept", "right", "right", "accept", "down", "accept", "left", "left", "left"]:
		for on in [true, false]: var e := InputEventAction.new(); e.action = "ui_" + x; e.pressed = on; Input.parse_input_event(e); await r.wait(2)
		var f := r.get_viewport().gui_get_focus_owner(); var bs := g.hud.dialog.find_children("*", "HBoxContainer", true, false).filter(func(q: Node) -> bool: return q is Builder)
		if bs.is_empty(): log.append(x + ">closed"); break
		var b: Builder = bs[0]; log.append("%s>%s:%s" % [x, b.cat, str(b.opts.find(f)) if f in b.opts else f.text if f is Button else "?"])
	print("ERROR-free: ", " ".join(log), " look ", g.seats[0].look, " saved ", Cfg.d.look == g.seats[0].look)
func show_(k: String) -> void:
	var w := Node3D.new(); r.g.add_child(w); r.g.hud.visible = false
	if r.g.hud.stage: r.g.hud.stage.queue_free(); r.g.hud.stage = null
	Make.world(w, Color("#8a7a68"), Color("#d8c6a6"), false, Color("#fff1d6"), Vector3(-50, -30, 0), 0); Make.box(w, Vector3(60, .2, 60), Color("#c9b48f"), Vector3(0, -.1, 0), .02, .9)
	var L := []; var base := {"body": 1, "c1": 7, "c2": 0}
	match k:
		"bodies": for i in 32: L.append([{"body": i, "c1": Look.PAIRS[i % 20][0], "c2": Look.PAIRS[i % 20][1], "mouth": i % 4}, ""])
		"patterns": for i in 26: L.append([{"body": [30, 20][i / 13], "pattern": i % 13, "c1": 7, "c2": [0, 1, 4][i % 3], "mouth": 1}, ""])
		"hats": for i in 21: L.append([{"body": [0, 27, 4][i % 3], "hat": i, "c1": Look.PAIRS[i % 20][0], "c2": Look.PAIRS[i % 20][1]}, ""])
		"eyes": for i in 16: L.append([{"body": [0, 19, 12][i % 3], "eyes": i, "c1": 7}, ""])
		"mouths": for i in 12: L.append([{"body": [0, 27, 15][i % 3], "mouth": i}, ""])
		"limbs": for i in 9: L.append([{"body": 12, "hands": i % 8, "feet": i, "c1": Look.PAIRS[i][0], "c2": 2, "mouth": 1}, ""])
		"backs": for i in 14: L.append([{"body": [0, 3, 12][i % 3], "back": i, "c1": Look.PAIRS[i][0], "c2": Look.PAIRS[i][1]}, ""])
		"cheer": for i in 20: L.append([{"body": 6 + i % 10, "cheer": i % 10, "hands": 1, "feet": 1, "hat": i % 21}, "cheer"])
		"moods": for x in ["", "sad", "carry", "stun", "sit", "aim", "wave", "scared", "sleep", "walk", "air", "trip"]: base.body = 3 + L.size(); base.hands = 1; base.feet = 1; L.append([Look.clean(base), x])
		_: for i in 16: L.append([Look.random(), k])
	var cols := ceili(sqrt(L.size() * 2.0)); var rows := ceili(L.size() / float(cols)); var figs := []
	for i in L.size():
		var f := Fig.make(i, L[i][0], Game.COLORS[(i * 3 + i / 8) % 8], ""); f.position = Vector3((i % cols - (cols - 1) / 2.0) * 1.95, (rows - 1 - i / cols) * 2.45, -(rows - 1 - i / cols) * .6); f.rotation.y = PI * .82 if k == "backs" else (i % 3 - 1) * .3; w.add_child(f); figs.append(f)
		if L[i][1] == "walk": f.vel = Vector3(0, 0, 7); f.rotation.y = .9; f.vel = f.vel.rotated(Vector3.UP, .9)
		elif L[i][1] == "air": f.air = true
		elif not L[i][1] in ["broken", "trip", "random", "crowd"]: f.mood = L[i][1]
	var cam := Camera3D.new(); w.add_child(cam); cam.fov = 26; var h := rows * 2.45; cam.look_at_from_position(Vector3(0, h * .5 + 3.2, maxf(h, cols * 1.95 / 1.78) * 2.2), Vector3(0, h * .5 - .2, 0)); cam.current = true
	await r.wait(50)
	if k == "broken": for f in figs: f.shatter()
	if k == "moods": figs[11].act("trip")
	if k == "broken": await r.wait(14); await r.snap("g_broken0"); await r.get_tree().create_timer(1.9).timeout
	else: await r.wait(32)
	await r.snap("g_" + k); w.queue_free(); await r.wait(3)
