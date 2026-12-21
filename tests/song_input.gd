extends "res://tests/bridge_input.gd"
const S = preload("res://songlines.gd")
const Music = preload("res://tests/song_model.gd")

func draw_path(g,v,d,f,n: int,notes: Array):
	var first: Vector2
	for j in 7:
		var k := S.column(n,j)
		var p: Vector2 = f.point(d,v.line,v,g,k,notes[k])
		if j==0:
			first = p
			var down := InputEventMouseButton.new()
			down.button_index = MOUSE_BUTTON_LEFT
			down.pressed = true
			down.position = first
			g._input(down)
		else:
			var motion := InputEventMouseMotion.new()
			motion.position = p
			motion.button_mask = MOUSE_BUTTON_MASK_LEFT
			g._input(motion)
	assert(f.notes()==notes,str([n,f.notes(),notes,f.note]))
	if n==0:
		frame(g)
		await shot("song-quote")
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.position = f.hub(d,v.line,v,g)
	g._input(up)

func overview(g,v,f):
	var line = v.line
	var s = g.state
	press(g,f.REGISTER.get_center())
	frame(g)
	frame(g)
	assert(line.wide and line.scores and not f.inside)
	await shot("song-map")
	if output:
		var calls := Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		var primitives := Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		print("Song map | ",calls," calls | ",primitives," primitives")
		assert(calls<810 and primitives<800000)
	press(g,line.LAYER.get_center())
	frame(g)
	assert(line.wide and not line.scores)
	press(g,line.LAYER.get_center())
	frame(g)
	assert(line.scores)
	for i in S.B.LINKS:
		var n := i*3+2
		for k in 7:
			var p: Vector2 = line.score_point(v,g,i,k,s.fleet.songlines.parts[n].notes[k])
			assert(Rect2(45,110,1190,575).has_point(p) and line.street_at(v,g,p)==i,str([i,k,p]))
		var point: Vector2 = line.score_point(v,g,i,3,1)
		press(g,point)
		frame(g)
		assert(f.inside and f.revise==n and f.notes()==S.part(s,n))
		var event := InputEventKey.new()
		event.keycode = KEY_V
		event.pressed = true
		g._input(event)
		frame(g)
		frame(g)
		assert(line.wide and line.scores)
	press(g,line.VIEW.get_center())
	frame(g)
	assert(f.inside and f.revise==-1 and not line.wide)
	print("PASS: 33 mapped choruses and 231 note hit targets")

func run():
	var g = load("res://main.tscn").instantiate()
	var s = g.chapters.load_start(g.survey,23)
	set_meta("chapter",[23,s])
	set_meta("playtest",true)
	s.muted = false
	root.add_child(g)
	g.set_process(false)
	var v = g.north.sunline
	var d = v.line.bridge
	var f = d.freight.banner.song
	frame(g)
	assert(f.inside)
	await shot("song-start")
	var slip := 0.
	for n in S.SIZE:
		if not S.active(s):
			if n==0:
				press(g,f.point(d,v.line,v,g,0,0))
				press(g,f.point(d,v.line,v,g,1,3))
				assert(f.draft==[0])
				gesture(g,f.point(d,v.line,v,g,0,0),f.point(d,v.line,v,g,6,3))
				assert(f.draft.size()==7 and S.valid(f.notes()) and f.draft.back()==3)
				press(g,f.REGISTER.get_center())
				assert(f.bass and g.sounds[6].pitch_scale==.5)
				frame(g)
				await shot("song-bass")
			await draw_path(g,v,d,f,n,Music.solve(s,n))
			frame(g)
		assert(S.active(s) and S.count(s)==n)
		if n==0:
			assert(S.low(s,0) and not f.bass)
			press(g,f.REGISTER.get_center())
			assert(not f.bass)
		if S.can_queue(s):
			await draw_path(g,v,d,f,n+1,Music.solve(s,n+1))
			assert(not s.fleet.songlines.queue.is_empty())
			if n==0:
				press(g,f.CANCEL.get_center())
				assert(S.can_queue(s))
				await draw_path(g,v,d,f,1,Music.solve(s,1))
		for j in 160:
			if S.count(s)>n: break
			if n<3:
				g._process(.2)
				if S.count(s)==n:
					var b: Dictionary = d.links[0]
					var p: Vector3 = d.reader.root.position-b.node.position
					slip = maxf(slip,absf(p.x-S.x(s)))
					assert(f.heard==S.strikes(s))
					if j==32: await shot("song-"+str(n))
					if n==2:
						for k in S.ACCENTS:
							if S.ready(s,k):
								if k==3: await shot("song-bells")
								press(g,f.bell(d,v.line,v,g,k))
								assert(not S.accent(s,k))
								assert(g.sounds[9].stream==f.NOTES[0])
								assert(g.sounds[6].pitch_scale==.5 and g.sounds[7].pitch_scale==1.)
			else: s.advance(1.)
		frame(g)
		frame(g)
		assert(S.count(s)==n+1)
		if n==2:
			assert(S.M.bits(s.fleet.songlines.parts[2].accents)==3)
			await shot("song-next")
	assert(slip<.00002,str(slip))
	await shot("song-done")
	for i in [32,14,1]:
		var voice: int = i*3+2
		press(g,f.street(i).get_center())
		frame(g)
		assert(f.index(s)==i and f.notes()==S.part(s,voice) and f.available(s))
		if i==1:
			var before := S.reward(s)
			await shot("song-revise")
			press(g,f.hub(d,v.line,v,g))
			assert(S.current(s)==voice and not S.can_queue(s))
			for j in 180:
				g._process(.2)
				if not S.active(s): break
				var offset: Vector3 = d.reader.root.position-d.links[i].node.position
				assert(absf(offset.x-S.x(s))<.00002)
				for k in S.ACCENTS:
					if S.ready(s,k): press(g,f.bell(d,v.line,v,g,k))
			frame(g)
			assert(S.reward(s)==before+36 and f.editing==voice and S.count(s)==S.SIZE)
			await shot("song-best")
		press(g,f.BACK.get_center())
		frame(g)
		assert(f.inside and f.revise==-1)
	await shot("song-archive")
	await overview(g,v,f)
	press(g,f.BACK.get_center())
	frame(g)
	assert(not f.inside)
	press(g,f.ENTRY.get_center())
	frame(g)
	assert(f.inside)
	print("PASS: song input | slip ",slip)
	g.free()
	await process_frame
	await create_timer(.4).timeout
	quit()
