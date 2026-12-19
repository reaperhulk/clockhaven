extends "res://tests/chapter_playtest.gd"

const D = preload("res://duet.gd")
const C = preload("res://charter.gd")

func finish_capture(g):
	if DisplayServer.get_name()=="headless":
		# --fixed-fps accelerates SceneTree timers, but the dummy audio driver
		# drains queued samples on a wall clock. Keep pumping the main thread.
		for player in g.sounds: player.stop()
		g.free()
		var until := Time.get_ticks_msec()+400
		while Time.get_ticks_msec()<until:
			OS.delay_msec(5)
			await process_frame
	quit()

func perform(s,id: int,k: int):
	var hits := D.profile(s,id/28,id%28)
	assert(D.send(s,id/28,id%28,hits.find(hits.max() if k else hits.min()),k))
	assert(D.couple(s))
	for j in 150:
		if not D.active(s): break
		s.advance(1.)
	assert(not D.active(s) and D.mode(s,id)==k)

func settle(g):
	if g.flight: g.flight.custom_step(3.)
	g._process(.05)
	g.hud.queue_redraw()

func press(g,p: Vector2):
	gesture(g,p,p)

func run():
	var g = load("res://main.tscn").instantiate()
	var s = g.chapters.load_start(g.survey,14)
	if FileAccess.file_exists(s.SAVE):
		printerr("Use a fresh XDG_DATA_HOME")
		quit(1)
		return
	var paths := D.links(s)
	var plan := C.minimum(paths)
	plan.sort()
	assert(C.solved(paths,plan) and plan.size()>=14)
	assert(not C.solved(paths,plan.slice(1)) and not C.solved(paths,plan+[plan[0]]))
	assert(not C.sign_plan(s,plan))
	# A graph of four triplets and four four-pump chains has
	# no perfect pairing. Check the fallback for unpaired pumps.
	var sparse := []
	for row in 4:
		for j in [0,1,3,4,5]: sparse.append(D.key(row*7+j,row*7+j+1))
	assert(C.minimum(sparse).size()==16 and C.solved(sparse,C.minimum(sparse)))
	for id in paths: perform(s,id,D.CHORD)
	var folder := OS.get_environment("CLOCKHAVEN_CHAPTERS")
	if folder:
		var cfg := ConfigFile.new()
		for field in s.SAVE_KEYS:
			if field!="muted": cfg.set_value("town",field,s.get(field))
		cfg.set_value("town","time",0)
		assert(cfg.save(folder.path_join("charter.cfg"))==OK)
	var medals := D.badges(s)
	var first: int = plan[0]
	var last: int = plan[-1]
	var copied = s.simulation_copy()
	assert(C.sign_plan(copied,plan))
	assert(D.badges(copied)==medals and D.reward(copied)==32*paths.size())
	perform(s,last,D.BALANCE)
	perform(s,last,D.CHORD)
	assert(D.badges(s)==medals+1)
	set_meta("chapter",[14,s])
	set_meta("playtest",true)
	root.add_child(g)
	g.set_process(false)
	settle(g)
	var v = g.north.sunline
	var d = v.duet
	press(g,d.PLAN.get_center())
	assert(d.planning)
	press(g,d.FIND.get_center())
	assert(not C.signed_plan(s))
	for i in plan.size():
		var id: int = plan[i]
		var x: Vector2 = v.canopy.point(g,id/28)
		var y: Vector2 = v.canopy.point(g,id%28)
		if i%2: gesture(g,x,y)
		else: press(g,x.lerp(y,.5))
		assert(d.draft.size()==i+1,str([i,id,d.draft]))
		if i==6: await shot("charter-draft")
	assert(not C.signed_plan(s) and D.reward(s)==32*paths.size())
	await shot("charter-ready")
	press(g,d.FIND.get_center())
	assert(C.signed_plan(s)==plan and not C.crowned(s))
	assert(D.mode(s,last)==D.BALANCE and D.badges(s)==medals+1)
	assert(D.reward(s)==32*(paths.size()-1))
	press(g,d.REVISE.get_center())
	assert(d.revising)
	gesture(g,v.canopy.point(g,last/28),v.canopy.point(g,last%28))
	assert(last not in d.draft and last in C.signed_plan(s))
	press(g,d.REVISE.get_center())
	assert(not d.revising and d.draft==plan)
	assert(s.save_game()==OK)
	var saved = preload("res://kingdom.gd").new()
	saved.restore(0.)
	assert(C.signed_plan(saved)==plan)
	var elapsed := 0.
	for i in plan.size()-1:
		if i==1:
			var key: int = plan[i]
			press(g,v.canopy.point(g,key/28).lerp(v.canopy.point(g,key%28),.5))
		else: press(g,d.FIND.get_center())
		settle(g)
		assert(v.close==-12 and D.key(d.a,d.b)==plan[i])
		var values := D.profile(s,d.a,d.b)
		var shift := values.find(values.min())
		if shift>4: shift -= 8
		var p: Vector2 = d.STRIP.get_center()
		gesture(g,p,p+Vector2.RIGHT*shift*d.STEP)
		if i==0: await shot("charter-play")
		press(g,d.stop(D.BALANCE))
		assert(D.active(s) and not C.sign_plan(s,plan))
		elapsed += 3.
		for j in 150:
			if not D.active(s): break
			g._process(1.)
			elapsed += 1.
		assert(not D.active(s) and D.mode(s,plan[i])==D.BALANCE)
		press(g,d.BACK.get_center())
		settle(g)
		assert(v.close==-11 and d.planning)
		if i==0: await shot("charter-signed")
	assert(C.crowned(s))
	assert(D.reward(s)==32*paths.size() and D.badges(s)==medals+plan.size())
	for n in 28: assert(D.relief(s,n)<1.)
	await shot("charter-won")
	press(g,d.PLAN.get_center())
	gesture(g,v.canopy.point(g,first/28),v.canopy.point(g,first%28))
	settle(g)
	for drum in v.score.drums.values(): assert(drum.has("crown"))
	await shot("charter-towers")
	var relief := D.relief(s,first/28)
	perform(s,first,D.CHORD)
	assert(D.relief(s,first/28)==relief and D.reward(s)==32*paths.size())
	assert(s.save_game()==OK)
	saved.restore(0.)
	assert(C.crowned(saved) and saved.fleet.duet==s.fleet.duet)
	print("PASS: Crown Charter | ",plan.size()," Balance | ",paths.size()-plan.size()," Chord | ",elapsed," seconds")
	quit()
