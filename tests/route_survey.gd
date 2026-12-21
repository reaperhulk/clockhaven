extends "res://tests/bridge_input.gd"
const R = preload("res://route_survey.gd")

func key(g,k: int):
	var event := InputEventKey.new()
	event.keycode = k
	event.pressed = true
	g._input(event)

func check_goals(g):
	var a = g.survey
	assert(a.WORK.size()==a.PLACE.size() and a.ROUTE_WORK.size()==R.TITLES.size())
	for i in range(16):
		var s = g.chapters.load_start(a,i)
		var can: Array = a.access(s)
		var site: int = a.recommended(s,can)
		var goal: Array = a.goal(s,site,R.current(s))
		assert(can[site] and goal.size()==2 and goal[0] and goal[1])
		print("Goal | ",a.PLACE[site]," | ",goal)
	# After the first three pairs the newest workshop needs a tower
	# that does not yet exist. The route must lead back to the hoist.
	var lift = g.chapters.load_start(a,7)
	assert(a.goal(lift,25,-1)[1].contains("30 deliveries"))
	for n in 6:
		for k in [4,3,2,1,0]:
			assert(lift.Ballast.assign(lift,k))
			lift.advance_offline(180.)
	# Start the lift first. Once freight is queued, use the same
	# running shaft for Crossdrive. Fitting first is also legal.
	assert(a.recommended(lift,a.access(lift))==25 and lift.Cross.ready(lift))
	var loaded = lift.simulation_copy()
	for k in 5: assert(loaded.Ballast.assign(loaded,k))
	assert(a.recommended(loaded,a.access(loaded))==26)
	assert(a.goal(loaded,26,-1)[0].contains("bearing"))
	for k in 3:
		assert(lift.Cross.fit(lift,1))
		lift.advance_offline(180.)
	assert(lift.Cross.count(lift)==3)
	assert(a.goal(lift,25,-1)[1].contains("tower 8"))
	assert(a.access(lift)[26] and a.recommended(lift,a.access(lift))==25)
	print("PASS: Highlift handoff and chapter goals")

func run():
	var g = load("res://main.tscn").instantiate()
	var a = g.survey
	if FileAccess.file_exists(g.state.SAVE):
		printerr("Use a fresh XDG_DATA_HOME")
		quit(1)
		return
	check_goals(g)
	for i in range(16,24):
		var sample = g.chapters.load_start(a,i)
		var n: int = [1,2,3,3,4,5,6,7][i-16]
		assert(R.current(sample)==n,str([i,R.current(sample)]))
		assert(R.unlocked(sample).count(true)==n+1)
	var s = g.chapters.unison_start(a,23)
	set_meta("chapter",[23,s])
	set_meta("playtest",true)
	root.add_child(g)
	g.set_process(false)
	frame(g)
	var v = g.north.sunline
	var line = v.line
	var d = line.bridge
	assert(R.current(s)==9)
	for i in 15:
		key(g,KEY_9)
		assert(a.opened and a.page==R.PAGE)
		var p := R.box(i).get_center()
		if i==0:
			gesture(g,p,R.box(1).get_center())
			assert(a.opened)
			a.pointer = Vector2.ZERO
			frame(g)
			await shot("survey-all-routes")
		press(g,p)
		frame(g)
		assert(not a.opened)
		match i:
			0: assert(v.close==-10 and not v.wire.post.opened)
			1: assert(v.close==-10 and v.wire.post.opened and not v.wire.post.bells.opened)
			2: assert(v.close==-10 and v.wire.post.bells.opened)
			3: assert(v.close==-13 and not d.inside and not line.wide)
			4: assert(d.inside and not d.freight.inside)
			5: assert(d.freight.inside and not d.freight.banner.inside)
			6: assert(d.freight.banner.inside and not d.freight.banner.song.inside)
			7: assert(d.freight.banner.song.inside and d.freight.banner.song.revise==-1)
			12: assert(d.freight.banner.song.inside and d.freight.banner.song.revise==2)
			8,9,13,14:
				assert(line.parade.inside and line.wide and line.scores)
				assert(line.parade.watch.inside==(i==9))
				if i>=13: assert(line.parade.canon==(i==14))
			10: assert(v.close==-11)
			11: assert(v.close==-13 and line.wide and not line.scores)
	press(g,line.parade.PLAY.get_center())
	assert(s.Parade.trial(s) and R.current(s)==14)
	key(g,KEY_9)
	key(g,KEY_4)
	assert(a.opened and a.note.contains("Canon"))
	key(g,KEY_ENTER)
	frame(g)
	assert(line.parade.inside and s.Parade.trial(s) and line.parade.canon)
	press(g,line.parade.PLAY.get_center())
	assert(not s.Parade.active(s))
	s.fleet.procession.canon_records = [.05,.04,.22,-1.,-1.,-1.,-1.,-1.,-1.,-1.,-1.]
	assert(R.medals(s,true,true)==2 and R.medals(s,true)==0)
	key(g,KEY_9)
	key(g,KEY_5)
	frame(g)
	assert(line.parade.canon and line.parade.trio==2)
	key(g,KEY_9)
	key(g,KEY_ENTER)
	frame(g)
	var w = line.parade.watch
	assert(w.inside)
	gesture(g,w.point(line,v,g,0,false),w.point(line,v,g,0,true))
	frame(g)
	assert(s.Beacons.active(s) and g.zoom<15.)
	key(g,KEY_9)
	press(g,R.box(1).get_center())
	frame(g)
	assert(v.close==-10)
	for step in 100:
		if s.Beacons.progress(s)>=.4: break
		g._process(.25)
	assert(s.Beacons.progress(s)>=.4)
	var lift: float = s.Beacons.progress(s)
	assert(s.save_game()==OK)
	s = preload("res://kingdom.gd").new()
	s.restore(0.)
	assert(is_equal_approx(s.Beacons.progress(s),lift))
	g.state = s
	key(g,KEY_9)
	a.pointer = Vector2.ZERO
	frame(g)
	await shot("survey-lift")
	key(g,KEY_5)
	assert(a.opened and a.note.contains("Firewatch"))
	key(g,KEY_ENTER)
	frame(g)
	assert(w.inside and line.parade.inside and g.zoom<15.)
	gesture(g,w.tray(2).get_center(),w.socket(g,0))
	assert(s.fleet.beacons.jack.lens==2)
	s.advance_offline(90.)
	frame(g)
	frame(g)
	assert(R.progress(s)[9]==1 and g.zoom>40.)
	s.muted = false
	var i: int = s.Beacons.next(s,0)
	gesture(g,w.point(line,v,g,i,false),w.point(line,v,g,i,true))
	frame(g)
	var tower: Dictionary = w.towers[i]
	var old := -1.
	var rings := 0
	var closed := false
	var half := false
	for step in 180:
		var u: float = s.Beacons.progress(s)
		var slot: int = g.voice
		assert(u>old)
		old = u
		if not s.Beacons.ready(s):
			assert(tower.bands.size()==5)
			for k in 5:
				var y: float = tower.bands[k].position.y
				assert(y>=.749 and y<1.731)
				if k: assert(y>=tower.bands[k-1].position.y)
			if not closed and u>=.15:
				closed = true
				frame(g)
				await shot("firewatch-closed")
			if not half and u>=.26:
				half = true
				frame(g)
				await shot("firewatch-opening")
				var gear: int = s.couplings[4]
				var band: float = tower.bands[0].position.y
				s.couplings[4] = 0
				g._process(.5)
				assert(tower.bands[0].position.y==band and g.voice==slot)
				s.couplings[4] = gear
		else:
			assert(tower.bands.is_empty())
			if u>.39: break
		g._process(.125)
		if g.voice!=slot and g.sounds[slot].stream==g.STARTER_NOTES[4]:
			assert(s.Beacons.ready(s))
			rings += 1
	assert(closed and half and rings==1,str([old,rings]))
	frame(g)
	await shot("firewatch-ready")
	gesture(g,w.tray(1).get_center(),w.socket(g,i))
	assert(s.fleet.beacons.jack.lens==1)
	s.advance_offline(90.)
	frame(g)
	frame(g)
	key(g,KEY_9)
	press(g,a.TABS[0].get_center())
	frame(g)
	assert(a.page==7)
	await shot("survey-kingdom")
	key(g,KEY_R)
	assert(a.page==R.PAGE)
	key(g,KEY_2)
	frame(g)
	assert(line.wide and not line.scores)
	print("PASS: route survey | 10 routes | 5 challenges")
	g.free()
	await process_frame
	await create_timer(.4).timeout
	quit()
