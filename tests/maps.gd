extends SceneTree
# What is wrong with the built-in maps, and how far is it?   godot --headless --path . -s tests/maps.gd [-- name]
func _init() -> void:
	var want := OS.get_cmdline_user_args()
	for f in SMap.list("res://maps"):
		if want and not f.trim_suffix(".json") in want: continue
		var d := SMap.load_file("res://maps/" + f); var m := SMap.make(d); m.build_nav(); var p := m.problems(); var ok := m.modes()
		var len_ := func(a: Vector3, b: Vector3) -> String:
			var w := m.way(a, b); var l := 0.0; for i in range(1, w.size()): l += m.mid(w[i]).distance_to(m.mid(w[i - 1]))
			return "%.0f m" % l
		print(f, " ", m.w, "x", m.h, " ", d.name, "  for ", d.get("for", []), "  can ", ok, "" if d.get("for", []).all(func(x: String) -> bool: return x in ok) else "   MISSING")
		for x in p: if x[3] in d.get("for", []) or x[3] == "": print("   PROBLEM ", x[0], " cell ", x[2] % m.w, ",", x[2] / m.w)
		for i in m.sites.size(): if m.spawns.a and m.spawns.b: print("   site ", "AB"[i], ": red ", len_.call(m.spawns.a[0][0], m.sites[i]), "  blue ", len_.call(m.spawns.b[0][0], m.sites[i]), "  other site ", len_.call(m.sites[i], m.sites[1 - i]) if m.sites.size() > 1 else "")
		var seen := m.reach(m.cell(m.spawns.a[0][0] if m.spawns.a else m.spawns.f[0][0])); var no := []
		for i in m.w * m.h: if m.d.rows[i / m.w][i % m.w] in [".", ","] and m.open(i) and not m.cyi[i] and not seen[i]: no.append("%d,%d" % [i % m.w, i / m.w])
		if no: print("   floor nobody reaches: ", no.slice(0, 12))
	quit()
