extends Node
# Test runner:  godot --headless --path . -- test contract [module] [n=2,3,5,8]     every cartridge with bots
#               godot ... -- test shots mod=crumble n=6 at=5,12 name=x [cross=ice]  pictures
var a := {}
var g: Game
func _ready() -> void:
	g = Game.me; g.manual = true; process_mode = Node.PROCESS_MODE_ALWAYS
	for x in OS.get_cmdline_user_args(): var k := x.split("="); a[k[0]] = k[1] if k.size() > 1 else true
	await get_tree().process_frame
	if a.has("de"): L.de = true
	if a.has("syntax"): syntax("res://")
	elif a.has("gallery"): await load("res://tests/gallery.gd").new().go(self, a)
	elif a.has("fuzz"): load("res://tests/fuzz.gd").new().go(self, a)
	elif a.has("board"): await load("res://tests/board.gd").new().go(self, a)
	elif a.has("editor"): await load("res://tests/editor.gd").new().go(self, a)
	elif a.has("feel"): load("res://tests/feel.gd").new().go(self, a)
	elif a.has("brawl"): load("res://tests/brawl.gd").new().go(self, a)
	elif a.has("course"): load("res://tests/course.gd").new().go(self, a)
	elif a.has("contract"): await contract()
	elif a.has("watch"): watch()
	elif a.has("shots"): await shots()
	elif a.has("phase"): await phase()
	elif a.has("net"): await load("res://tests/net.gd").new().go(self, a); return
	get_tree().quit()
func fill(n: int) -> void: g.seats.clear(); for i in n: g.add_bot()
func contract() -> void:
	var bad := 0
	for id: String in Filter.cat:
		if a.has("mod") and not id in a.mod.split(","): continue
		var m: Dictionary = Filter.cat[id]; var cr: Array = [""] + m.get("cross", []); var j := 0; var line := id.rpad(10)
		for n: int in Array((a.get("n", "2,3,5,8") as String).split(",")).map(func(x: String) -> int: return int(x)):
			if n < m.seats[0] or n > m.seats[1]: continue
			for rep in (maxi(1, ceili(cr.size() / 4.0)) if not a.has("quick") else 1):
				fill(n); seed(n * 100 + rep + int(a.get("seed", "0"))); var c: String = cr[j % cr.size()]; j += 1; var t0 := Time.get_ticks_msec()
				g.start_single(id, c if c else "none"); var k := 0; var biggest := 0
				while g.mod and g.flow.phase in ["intro", "play"] and k < 60 * (m.secs + 60):
					g.step(1.0 / 60); k += 1
					if k % 40 == 0 and g.mod: biggest = maxi(biggest, var_to_bytes(g.mod.S).size())
				if g.flow.phase != "result": print("FAIL %s n=%d %s never ends" % [id, n, c]); bad += 1; g.to_lobby(); continue
				var all := []; for grp in g.flow.rank: all.append_array(grp)
				all.sort(); var ids := g.seat_ids(); ids.sort()
				if all != ids: print("FAIL %s n=%d ranks %s instead of %s" % [id, n, all, ids]); bad += 1
				line += "  %d%s:%ds,%dgrp,%dB,%.1fx" % [n, "+" + c if c else "", k / 60, g.flow.rank.size(), biggest, k / 60.0 / maxf(.001, (Time.get_ticks_msec() - t0) / 1000.0)]
				for i in 90: g.step(1.0 / 60)
				if g.flow.phase != "lobby": g.to_lobby()
		if a.has("mem"): await wait(3); line += "   mem %.1f MB objects %d nodes %d orphans %d res %d" % [Performance.get_monitor(Performance.MEMORY_STATIC) / 1e6, Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)]
		print(line)
	print("CONTRACT ", "OK" if bad == 0 else "%d FAILED" % bad)
func snap(n: String) -> void:
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("res://shots"); get_viewport().get_texture().get_image().save_jpg("res://shots/%s.jpg" % n, .86)
func shots() -> void:
	for id: String in a.mod.split(","):
		fill(int(a.get("n", "4"))); seed(int(a.get("seed", "5")))
		if a.has("nohud"): g.hud.screen.visible = false; g.hud.dialog.visible = false; g.hud.pops.visible = false
		g.start_single(id, a.get("cross", "none")); if a.has("intro"): await wait(40); await snap(id + "_intro")
		var k := 0; var at: Array = Array((a.get("at", "6,20") as String).split(",")).map(func(x: String) -> float: return float(x))
		while at and k < 60 * 200 and g.flow.phase != "lobby":
			g.step(1.0 / 60); k += 1
			var close: bool = g.mod != null and g.flow.phase == "play" and g.mod.time > at[0] - 1.5
			Module.skip_fx = not close
			if close: await get_tree().process_frame
			if close and g.mod.time >= at[0]: await snap("%s_%d%s" % [id, at[0], a.get("name", "")]); at.pop_front()
			if at and at[0] >= 900 and g.flow.phase == "result": await wait(80); await snap(id + "_result"); at.pop_front()
		Module.skip_fx = false; if g.flow.phase != "lobby": g.to_lobby()
func wait(n: int) -> void: for i in n: await get_tree().process_frame
func phase() -> void:
	fill(int(a.get("n", "5")))
	if a.phase == "lobby": g._enter(); await wait(60); await snap("lobby")
	elif a.phase == "setup": g._enter(); g.hud._setup(a.get("tab", "mix")); await wait(60); await snap("setup_" + a.get("tab", "mix"))
	elif a.phase == "builder": g._enter(); Builder.open(g.hud, 1); await wait(20); var bb: Builder = g.hud.dialog.find_children("*", "HBoxContainer", true, false).filter(func(x: Node) -> bool: return x is Builder)[0]; bb._show(a.get("cat", "body")); await wait(60); await snap("builder_" + a.get("cat", "body"))
	elif a.phase == "flags":               # own flags: one drawn, the others with the ready-made pictures
		var pic := [[1, 9, 100, 500, 200, 200, 300, 500], [5, 20, 400, 500, 400, 200, 600, 200, 600, 500], [4, 30, 700, 100, 700, 110], [3, 9, 100, 100, 700, 60]]
		for s in g.seats: s.look.back = Look.FLAG
		g.seats[0].look["art"] = Paint.pack(pic)
		print("round trip ", Paint.unpack(Paint.pack(pic)) == Paint.clean(pic)); g._enter(); await wait(70); await snap("flags"); Builder.open(g.hud, 1); await wait(20); var bb: Builder = g.hud.dialog.find_children("*", "HBoxContainer", true, false).filter(func(x: Node) -> bool: return x is Builder)[0]; bb._show("back"); await wait(60); await snap("flags2")
	elif a.phase == "flagphone":           # the same with a phone: C dresses up, B paints
		var s: Dictionary = g.seats[0]; s.kind = "phone"; s.dev = "phone:77"; g._phone_seat[77] = s.id; g.manual = false; g._enter(); await wait(20); s.look.back = Look.FLAG; s.look.erase("art")
		g.phone_says(77, {"m": [0.0, 0.0], "h": 0.0, "c": [0.0, 0.0, 1.0]}); await wait(10); g.phone_says(77, {"m": [0.0, 0.0], "h": 0.0, "c": [0.0, 1.0, 1.0]}); await wait(10)
		print("form ", g.mine.get(s.id)); if g.mine.has(s.id): g.phone_says(77, {"u": float(g.mine[s.id].uid), "a": [[1.0, 9.0, 100.0, 100.0, 300.0, 300.0]]})
		await wait(10); print("art ", Paint.unpack(g.seat(s.id).look.get("art", "")), "  form gone ", not g.mine.has(s.id))
	elif a.phase == "phones": g._enter(); g.hud._phones(); await wait(60); await snap("phones")
	elif a.phase == "online": g._enter(); g.net.host(); g.hud._online(); await wait(60); await snap("online")
	elif a.phase == "settings": g._enter(); g.hud._settings(); await wait(60); await snap("settings")
	elif a.phase == "final": for s in g.seats: g.coins[s.id] = randi() % 60; 
	if a.phase == "final": g._go({"phase": "final", "carts": {}}); await wait(90); await snap("final")
func syntax(d: String) -> void:            # loads every script once, parse errors show up in the log
	for f in DirAccess.get_files_at(d): if f.ends_with(".gd"): var s: GDScript = load(d.path_join(f)); if s == null or not s.can_instantiate(): print("BROKEN ", d.path_join(f))
	for x in DirAccess.get_directories_at(d): if not x.begins_with(".") and not x in ["web", "build", "shots"]: syntax(d.path_join(x))
func watch() -> void:                     # prints values of a cartridge over time: watch mod=soccer n=4 get=goals,owner_
	fill(int(a.get("n", "4"))); seed(int(a.get("seed", "5"))); g.start_single(a.mod, a.get("cross", "none")); var k := 0
	while g.mod and g.flow.phase in ["intro", "play"] and k < 60 * 300:
		g.step(1.0 / 60); k += 1
		if g.mod and k % int(a.get("every", "300")) == 0: print(k / 60, "s ", Array(a.get("get", "K").split(",")).map(func(x: String) -> Variant: return g.mod.get(x)))
	print("rank ", g.flow.get("rank"))
