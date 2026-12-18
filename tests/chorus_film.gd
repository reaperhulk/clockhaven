extends RefCounted
## Optional deterministic capture of a free performance. Record game
## audio events with frame times so slow renderers never stretch a note.
static func shoot(t,folder: String):
	var g = t.game
	var original = g.state
	var elapsed: float = t.elapsed
	g.state = original.simulation_copy()
	g.state.muted = false
	var a = t.map.hours.chorus
	var hits: Array = a.hits.duplicate()
	var focus: int = t.map.hours.focus
	DirAccess.make_dir_recursive_absolute(folder)
	var notes := FileAccess.open(folder.path_join("notes.csv"),FileAccess.WRITE)
	notes.store_csv_line(["frame","clock","pitch","gain"])
	assert(g.state.Chorus.play(g.state))
	for j in 288:
		if j%96==0:
			t.map.view_hours(g,j/96)
			if g.flight and g.flight.is_running(): g.flight.custom_step(1.)
			g.update_camera()
		t.wait_for_drive(1./24.)
		for i in 3:
			if hits[i]!=a.hits[i]:
				assert(hits[i]+1==a.hits[i])
				notes.store_csv_line([str(j),str(i),str(a.voices[i].pitch_scale),str(a.voices[i].volume_db)])
				hits[i] += 1
		await RenderingServer.frame_post_draw
		var shot: Image = t.root.get_texture().get_image()
		assert(shot.save_jpg(folder.path_join("%03d.jpg"%j),.96)==OK)
	g.state = original
	t.elapsed = elapsed
	t.map.view_hours(g,focus)
	t.settle()
