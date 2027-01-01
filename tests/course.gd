extends RefCounted
# How long do bots need for each kind of section, how often do they fall?   godot --headless --path . -- test course [n=6] [cross=ice] [only=wind,logs]
func go(t: Node, a: Dictionary) -> void:
	var g: Game = t.g
	for kind: String in Course.KINDS:
		if a.has("only") and not kind in a.only.split(","): continue
		var times := []; var falls := 0; var hits := 0; var lost := 0
		for rep in 4:
			t.fill(int(a.get("n", "6"))); seed(rep); g.start_single("flood", a.get("cross", "none")); var m: Course = g.mod; m.rng.seed = rep * 7 + 1; m.many = 1; m.done = []; m.tilt.clear(); m.track([kind, kind]); m.line_up(); m.S["f"] = 14.0; m.set("fz", 1e9); g._start_play(); var was := {}; var at := {}
			for k in 60 * 60:
				g.step(1.0 / 60)
				if g.mod != m or m.over: break
				for i in m.ids:
					var o: Dictionary = m.pl[i]
					if was.has(i) and o.p.z > was[i][0] + 3 and o.safe > .9: falls += 1
					if was.has(i) and o.get("tum", false) and not was[i][1]: hits += 1
					was[i] = [o.p.z, o.get("tum", false)]
					if i in m.done and not at.has(i): at[i] = m.time
			times.append_array(at.values()); lost += m.ids.size() - at.size()
			g.to_lobby()
		times.sort(); print("%-8s %4.1f s median, %4.1f slowest, %2d not there, falls %3d, knocked over %3d" % [kind, times[times.size() / 2] / 2 if times else 0.0, times[-1] / 2 if times else 0.0, lost, falls, hits])
