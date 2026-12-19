extends "res://tests/industrial_route.gd"
const A = preload("res://aurora.gd")
const D = A.Day
const Trial = D.Noon
var fastest := []
var lightest := []
var shared := []
var physical = preload("res://tests/daybreak.gd").new()

# Independently solve by summing travel from each end at every meeting.
func solve(s,trial: Dictionary,path: Array):
	if path.back()==trial.end:
		if path.size()<3: return
		var effort := A.load_for(s,path)
		for j in range(1,path.size()-1):
			var angle := maxf(physical.travel(s,path,Trial.RUNS[trial.index],0,j),physical.travel(s,path,Trial.RUNS[trial.index],path.size()-1,j))
			assert(angle/TAU>=trial.turns-.000001 and effort>=trial.load-.000001)
			var time := is_equal_approx(angle/TAU,trial.turns)
			var load := is_equal_approx(effort,trial.load)
			if time and load: shared = [path.duplicate(),j]
			if time: fastest = [path.duplicate(),j]
			if load: lightest = [path.duplicate(),j]
		return
	if path.size()>Trial.LIMIT: return
	for k in trial.links[path.back()]:
		if k not in path: solve(s,trial,path+[k])

func tap(p: Vector2):
	pull(p,p)

func run():
	if output: DirAccess.make_dir_recursive_absolute(output)
	game = load("res://main.tscn").instantiate()
	var s = game.chapters.daybreak_start(game.survey,23)
	var d: Dictionary = s.fleet.beacons.aurora
	assert(not Trial.select(s,0))
	for i in D.SIZE:
		assert(D.choose(s,1))
		var plan := D.plan(s)
		assert(D.adjust(s,plan.offset/plan.angle,.01) and D.start(s))
		s.advance_offline(90.)
	assert(D.count(s)==D.SIZE)
	var original: Array = d.routes.duplicate(true)
	var saved: Array = d.day.records.duplicate(true)
	var trade: int = s.fleet.beacons.trade
	set_meta("chapter",[23,s,"daybreak"])
	set_meta("playtest",true)
	s.muted = true
	root.add_child(game)
	game.set_process(false)
	map = game.north
	settle()
	var v = map.sunline.line.parade.watch.chimes.high
	var a = v.aurora
	var split := 0
	var launches := 0
	await capture("noon-entry")
	tap(a.DAY.get_center())
	for i in Trial.RUNS.size():
		assert(d.day.noon.index==i)
		if i==0:
			tap(a.BACK.get_center())
			assert(not d.day.has("noon"))
			tap(a.DAY.get_center())
			tap(a.day.noon.card(2).get_center())
			assert(d.day.noon.index==2)
			tap(a.day.noon.card(0).get_center())
			assert(not Trial.extend(s,24) and not D.start(s))
		fastest = []
		lightest = []
		shared = []
		solve(s,d.day.noon,d.path.duplicate())
		assert(fastest and lightest)
		if not shared: split += 1
		var goals := [shared] if shared else [fastest,lightest]
		for j in goals.size():
			if j: assert(d.day.noon.index==i)
			var path: Array = goals[j][0]
			var m: int = goals[j][1]
			if i==1 and not j:
				await capture("noon-trace")
				key(KEY_F1)
				await capture("noon-help")
				key(KEY_ESCAPE)
			for k in path.slice(1):
				wait_for_drive(decision)
				var point: Vector2 = a.point(v,game,k)
				tap(point)
				assert(d.path.back()==k,str([i,k,d.path,point]))
			assert(d.path==path and Trial.connected(d))
			if not i:
				tap(a.day.noon.REDRAW.get_center())
				assert(d.path.size()==1)
				click(a.point(v,game,path[0]),true,false)
				for k in path.slice(1): move_to(a.point(v,game,k))
				click(a.point(v,game,path.back()),false,false)
				assert(d.path==path)
			wait_for_drive(decision)
			tap(a.point(v,game,path[m]))
			assert(d.day.meet==m)
			var p := D.plan(s)
			var rail: Vector2 = a.day.RAIL.get_center()
			wait_for_drive(decision)
			pull(rail,rail+Vector2.RIGHT*a.day.WIDTH*p.offset/p.angle)
			assert(d.day.aligned)
			if i==1: await capture("noon-plan%d"%j)
			wait_for_drive(decision)
			tap(a.SEND.get_center())
			launches += 1
			assert(s.Beacons.High.active(s) and not D.back(s) and not Trial.select(s,0))
			if i==1 and not j:
				wait_for_drive(.25)
				await capture("noon-live")
				var paused = s.simulation_copy()
				paused.couplings[4] = 0
				var pos := A.position(paused)
				paused.advance_offline(120.)
				assert(is_equal_approx(A.position(paused),pos))
				if OS.get_environment("NORTH_SAVE_TEST")=="1":
					assert(s.save_game()==OK)
					paused.restore(0.)
					paused.advance_offline(90.)
					assert(Trial.earned(paused.fleet.beacons.aurora.day,i)==2)
			for frame in 400:
				if not s.Beacons.High.active(s): break
				wait_for_drive(.15)
			assert(not s.Beacons.High.active(s))
			assert(Trial.earned(d.day,i)==(3 if shared or j else 2))
	assert(split==5 and Trial.total(d.day)==24 and not d.day.has("noon"))
	assert(s.fleet.beacons.trade==trade+24*Trial.PRIZE)
	assert(d.routes==original and d.day.records==saved)
	var duration := elapsed
	await capture("noon-done")
	# Repeating a winning run cannot pay for either medal twice.
	tap(a.DAY.get_center())
	for k in [1,2]: tap(a.point(v,game,k))
	var plan := D.plan(s)
	assert(D.adjust(s,plan.offset/plan.angle,.01) and D.start(s))
	wait_for_drive(90.)
	assert(s.fleet.beacons.trade==trade+24*Trial.PRIZE and d.day.last_noon[1]==0)
	report_captures()
	print("PASS: High Noon | 24 medals | ",split," split crossings | ",launches," launches | ",duration," seconds")
	game.free()
	await process_frame
	quit()
