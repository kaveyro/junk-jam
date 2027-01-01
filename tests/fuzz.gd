extends RefCounted
# A guest and a phone that send rubbish: nothing may break, every game has to reach its end.   godot --headless --path . -- test fuzz mod=soccer,trivia
var r := RandomNumberGenerator.new()
func junk(deep := 0) -> Variant:
	match r.randi() % (15 if deep < 3 else 11):
		0: return null
		1: return r.randi() - 2000000000
		2: return r.randf_range(-2, 2)
		3: return NAN if r.randf() < .3 else INF
		4: return Vector2(r.randf_range(-1, 1), r.randf_range(-1, 1))
		5: return Vector2(NAN, 1)
		6: return ""
		7: return "x".repeat(r.randi() % 3000)
		8: return r.randi() % 5
		9: return true
		10: return Vector3(1, INF, 2)
		11: var a := []; for i in r.randi() % 8: a.append(junk(deep + 1)); return a
		12: var d := {}; for i in r.randi() % 5: d[junk(3)] = junk(deep + 1); return d
		13: return PackedVector2Array([Vector2.ONE, Vector2(NAN, 2)])
	return [[r.randi() % 9, PackedVector2Array([Vector2.ONE])]]
func go(t: Node, a: Dictionary) -> void:
	var g := Game.me; var bad := 0
	var t0 := Time.get_ticks_msec()
	for i in 200:                          # flags
		var b := PackedByteArray()
		for j in r.randi() % 900: b.append(r.randi() % 256)
		var x := Marshalls.raw_to_base64(b); Paint._tex.clear(); Paint.texture(x if i % 3 else x.left(r.randi() % 40) + "!ä", 3)
	print("flags ", (Time.get_ticks_msec() - t0) / 200.0, " ms each")
	for id: String in Filter.cat:
		if a.has("mod") and not id in a.mod.split(","): continue
		var m: Dictionary = Filter.cat[id]; r.seed = hash(id); t.fill(maxi(3, m.seats[0]))
		var s: Dictionary = g.seats[0]; s.kind = "kbm"; s.dev = "kbm"; s.peer = 2; var p: Dictionary = g.seats[1]; p.kind = "phone"; p.dev = "phone:77"; g._phone_seat[77] = p.id; seed(4)
		g.start_single(id, "none"); var k := 0
		while g.mod and g.flow.phase in ["intro", "play"] and k < 60 * (m.secs + 90):
			g.step(1.0 / 60); k += 1
			if k % 5: continue
			match r.randi() % 8:
				0, 1: g._net_msg(2, ["pad", {s.id: [Vector2.from_angle(r.randf() * TAU), Vector2.from_angle(r.randf() * TAU), r.randi() % 32, r.randi() % 250, r.randi() % 250, r.randi() % 250, r.randi() % 250, r.randi() % 250, junk() if r.randf() < .5 else [junk(), junk(), junk()]]}])
				2: g._net_msg(2, ["pad", {s.id: junk(), 99: junk(), "x": 3}])
				3: if g.forms.has(s.id): g._net_msg(2, ["ans", s.id, g.forms[s.id].uid, junk()])
				4: g._net_msg(2, [["ans", "pad", "look", "color", "drop", "walk", "k", "seats", "flow", "name"].pick_random(), junk(), junk(), junk()])
				5: g.phone_says(77, {"m": [r.randf_range(-1, 1), r.randf_range(-1, 1)], "h": float(r.randi() % 32), "c": [float(r.randi() % 250), 3.0, float(r.randi() % 250), float(r.randi() % 250), 7.0].slice(0, [3, 5, 4][r.randi() % 3])})
				6: g.phone_says(77, {"m": junk(), "h": junk(), "c": junk(), "u": junk(), "a": junk()})
				7: if g.mine.has(p.id): g.phone_says(77, {"u": float(g.mine[p.id].uid), "a": junk()})
		var fine: bool = g.flow.phase == "result"; print(("ok   " if fine else "FAIL ") + id, "" if fine else " stuck in " + str(g.flow.phase)); if not fine: bad += 1
		g.to_lobby()
	print("FUZZ ", "OK" if bad == 0 else "%d FAILED" % bad)
