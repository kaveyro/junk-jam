extends SceneTree
# A shooter map from above and from some places in it:   godot --path . -s tests/top.gd -- <map> [x,y,yaw ...]   (through tests/abseits.ps1)   ->  shots/top_*.jpg
func _init() -> void: go.call_deferred()
func go() -> void:
	var a := OS.get_cmdline_user_args(); var m := SMap.make(SMap.load_file("res://maps/%s.json" % a[0])); var to := Node3D.new(); root.add_child(to); SLook.scene(to, m); var c := Camera3D.new(); to.add_child(c); c.current = true; c.far = 300
	var k := 0
	for v in ["top"] + Array(a.slice(1)):
		if v == "top": c.position = Vector3(0, 62, 24); c.fov = 48; c.look_at(Vector3(0, 0, 2))
		else: var q: PackedStringArray = v.split(","); c.fov = 74; c.position = Vector3(m.ox + float(q[0]) + .5, m.floor_at(Vector3(m.ox + float(q[0]) + .5, 2.2, m.oz + float(q[1]) + .5)) + 1.5, m.oz + float(q[1]) + .5); c.rotation = Vector3(-.04, float(q[2]) * TAU / 8 + PI, 0)
		for i in 6: await process_frame
		await RenderingServer.frame_post_draw; root.get_texture().get_image().save_jpg("res://shots/top_%d.jpg" % k, .86); k += 1
	quit()
