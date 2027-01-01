extends SceneTree
# Do bullets stop where something is drawn? Thousands of lines against the drawn map.   godot --headless --path . -s tests/hits.gd
func _init() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 5
	for f in SMap.list("res://maps"):
		var m := SMap.make(SMap.load_file("res://maps/" + f)); var a := SLook.mesh(m, false).surface_get_arrays(0); var tri := PackedVector3Array(); for i in a[Mesh.ARRAY_INDEX]: tri.append(a[Mesh.ARRAY_VERTEX][i])
		var see := TriangleMesh.new(); see.create_from_faces(tri); var n := 0; var early := 0; var late := 0; var worst := {}; var us := 0
		while n < 4000:
			var c := rng.randi() % (m.w * m.h)
			if m.top[c] > 2.1 or m.cyi[c] or m.d.rows[c / m.w][c % m.w] in [" ", "#"]: continue
			var o := m.mid(c) + Vector3(rng.randf_range(-.3, .3), 1.45 if rng.randf() < .7 else .92, rng.randf_range(-.3, .3)); var d := Vector3.FORWARD.rotated(Vector3.RIGHT, rng.randfn(0, .1)).rotated(Vector3.UP, rng.randf() * TAU)
			if m.inside(o - Vector3.UP * .5, .6): continue
			var q := see.intersect_ray(o, d); var v: float = q.position.distance_to(o) if q else 60.0; var t0 := Time.get_ticks_usec(); var r := m.ray(o, d, 60.0); us += Time.get_ticks_usec() - t0; n += 1
			if absf(r - v) > .16:
				var at := o + d * minf(r, v); var k := "?"; var x := clampi(floori(at.x + d.x * .05 - m.ox), 0, m.w - 1); var y := clampi(floori(at.z + d.z * .05 - m.oz), 0, m.h - 1); k = m.d.rows[y][x]
				for p in m.d.obj: if SMap.PROPS.has(p[0]): var s := SMap.size_of(p); if Rect2(p[1] - .3, p[2] - .3, s.x + .6, s.y + .6).has_point(Vector2(at.x - m.ox, at.z - m.oz)): k = p[0]
				if r < v: early += 1
				else: late += 1
				worst[k] = worst.get(k, 0) + 1
		print("%-24s %4.1f %% stop too early, %4.1f %% too late   %s   %.1f us a ray" % [f, early / 40.0, late / 40.0, worst, us / 4000.0])
	quit()
