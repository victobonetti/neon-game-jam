extends SceneTree
const Arena := preload("res://src/tracks/torcido_arena.gd")
func _initialize() -> void:
	RenderQuality.locked = true
	var t0 := Time.get_ticks_msec()
	var track := TorcidoTrack.new()
	var w := Node3D.new(); root.add_child(w)
	var arena := Arena.new(); w.add_child(arena)
	for st: Callable in arena.build_steps(track):
		var a := Time.get_ticks_usec(); st.call(); var d := (Time.get_ticks_usec()-a)/1000.0
		if d > 40: print(st.get_method(), " ", d)
	Arena.make_environment(w)
	print("build ", Time.get_ticks_msec()-t0)
	var cam := Camera3D.new(); w.add_child(cam); cam.far = 1500; cam.fov = 82; cam.make_current()
	var S := OS.get_environment("S")
	var shots := [["ext", null]]
	for s in [20.0, 100.0, 190.0, 240.0, 330.0, 480.0, 600.0, 680.0, 800.0]: shots.append([str(int(s)), s])
	for q in shots:
		if q[1] == null:
			cam.look_at_from_position(Vector3(-75, 118, 60), Vector3(12, 66, -30), Vector3.UP)
		else:
			var up := track.up_at(q[1])
			cam.look_at_from_position(track.to_world(q[1], 2.0) + up*2.6, track.to_world(q[1]+22.0, 0.0) + up*1.8, up)
		for i in 3: await process_frame
		root.get_texture().get_image().save_png(S+"/a_"+q[0]+".png")
	print("tris ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), " calls ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	quit()
