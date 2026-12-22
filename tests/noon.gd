extends "res://tests/industrial_route.gd"
const A = preload("res://aurora.gd")
const D = A.Day
const Trial = D.Noon
var continuations := {}
var awards := {}
var rejected := false
var fork_checked := false
var checked := 0
var blocked := 0
var paired_checked := 0
var fastest := []
var lightest := []
var shared := []
var physical = preload("res://tests/daybreak.gd").new()

# Independently solve by summing travel from each end at every meeting.
func solve(s,trial: Dictionary,path: Array):
	if path.back()==trial.end:
		if path.size()<3: return
		for i in range(1,path.size()):
			var prefix := path.slice(0,i)
			if not continuations.has(prefix): continuations[prefix] = []
			if path[i] not in continuations[prefix]: continuations[prefix].append(path[i])
		var effort := A.load_for(s,path)
		for j in range(1,path.size()-1):
			var angle := maxf(physical.travel(s,path,Trial.RUNS[trial.index],0,j),physical.travel(s,path,Trial.RUNS[trial.index],path.size()-1,j))
			assert(angle/TAU>=trial.turns-.000001 and effort>=trial.load-.000001)
			var time := is_equal_approx(angle/TAU,trial.turns)
			var load := is_equal_approx(effort,trial.load)
			if time or load:
				for n in range(1,path.size()+1):
					var key := path.slice(0,n)
					awards[key] = awards.get(key,0)|(7 if time and load else 2 if time else 1)
			if time and load: shared = [path.duplicate(),j]
			if time: fastest = [path.duplicate(),j]
			if load: lightest = [path.duplicate(),j]
		return
	if path.size()>Trial.LIMIT: return
	for k in trial.links[path.back()]:
		if k not in path: solve(s,trial,path+[k])

# Compare the highlighted neighbors with all complete simple routes,
# independently of the board's reverse search and remaining-pipe count.
func check_exits(t: Dictionary):
	for prefix in continuations:
		assert(Trial.prospects(A.EDGES,t,prefix)==awards.get(prefix,0))
		var available := Trial.exits(A.EDGES,t,prefix)
		var valid: Array = continuations[prefix]
		assert(available.size()==valid.size())
		for k in t.links[prefix.back()]:
			assert((k in available)==(k in valid))
			if k not in prefix and k not in valid: blocked += 1
		checked += 1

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
	await jubilee(s,d,v,a)
	var challenge_start := elapsed
	assert(d.routes==original and d.day.records==saved and s.fleet.beacons.trade==trade)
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
		continuations.clear()
		awards.clear()
		solve(s,d.day.noon,d.path.duplicate())
		check_exits(d.day.noon)
		if not i:
			assert(not Trial.recover(s))
			for prefix in continuations:
				if prefix.size()<3 or awards.has(prefix) or not awards.has(prefix.slice(0,-1)): continue
				for clock in prefix.slice(1): tap(a.point(v,game,clock))
				assert(d.path==prefix and Trial.lost(A.EDGES,d))
				await capture("noon-fork")
				tap(a.day.noon.RECOVER.get_center())
				assert(d.path==prefix.slice(0,-1) and not Trial.lost(A.EDGES,d))
				tap(a.day.noon.REDRAW.get_center())
				fork_checked = true
				break
		# Try a connected but unfinishable branch through the real input
		# path. The last valid clock must remain available for undo.
		if not rejected:
			for prefix in continuations:
				if prefix.size()<2 or prefix.size()>=Trial.LIMIT: continue
				for k in d.day.noon.links[prefix.back()]:
					if k in prefix or k in continuations[prefix]: continue
					for point in prefix.slice(1): tap(a.point(v,game,point))
					assert(d.path==prefix)
					tap(a.point(v,game,k))
					assert(d.path==prefix and a.day.noon.note.begins_with("No way"))
					await capture("noon-blocked")
					tap(a.point(v,game,prefix.front()))
					assert(d.path==[prefix.front()] and not a.day.noon.note)
					rejected = true
					break
				if rejected: break
		assert(fastest and lightest)
		if not shared: split += 1
		var goals := [shared] if shared else [fastest,lightest]
		for j in goals.size():
			if j: assert(d.day.noon.index==i)
			var path: Array = goals[j][0]
			var m: int = goals[j][1]
			if i==1 and not j:
				game.hud.mouse = a.point(v,game,path[1])
				await capture("noon-trace")
				key(KEY_F1)
				await capture("noon-help")
				check_controls("High Noon")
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
	assert(rejected and blocked>0)
	print("High Noon | ",checked," route prefixes | ",blocked," blocked continuations")
	assert(fork_checked and split==5 and Trial.total(d.day)==24 and not d.day.has("noon"))
	assert(s.fleet.beacons.trade==trade+24*Trial.PRIZE)
	assert(d.routes==original and d.day.records==saved)
	var duration := elapsed-challenge_start
	await capture("noon-done")
	# Repeating a winning run cannot pay for either medal twice.
	tap(a.DAY.get_center())
	for k in [1,2]: tap(a.point(v,game,k))
	var plan := D.plan(s)
	assert(D.adjust(s,plan.offset/plan.angle,.01) and D.start(s))
	wait_for_drive(90.)
	assert(s.fleet.beacons.trade==trade+24*Trial.PRIZE and d.day.last_noon[1]==0)
	await watch(s,d,v,a)
	assert(d.routes==original and d.day.records==saved)
	report_captures()
	print("PASS: High Noon | 24 medals | ",split," split crossings | ",launches," launches | ",duration," seconds")
	game.free()
	await process_frame
	quit()

# Enumerate actual route pairs independently of the runtime bit masks.
# For each path, keep the meeting with the fewest combined drive turns.
func routes(s,trial: Dictionary,path: Array,options: Array):
	if path.back()==trial.end:
		if path.size()<3: return
		var edges := []
		for i in path.size()-1:
			edges.append(25*mini(path[i],path[i+1])+maxi(path[i],path[i+1]))
		var candidate := {"path":path,"edges":edges,"turns":INF,"load":A.load_for(s,path)}
		for j in range(1,path.size()-1):
			var run: int = Trial.RUNS[trial.index]
			var turns := maxf(physical.travel(s,path,run,0,j),physical.travel(s,path,run,path.size()-1,j))/TAU
			if turns<candidate.turns:
				candidate.turns = turns
				candidate.meet = j
		options.append(candidate)
		return
	if path.size()>Trial.LIMIT: return
	for k in trial.links[path.back()]:
		if k not in path: routes(s,trial,path+[k],options)

func solve_pair(s,d: Dictionary) -> Array:
	var t: Dictionary = d.day.noon
	var options := []
	routes(s,t,d.path.duplicate(),options)
	var expected := {}
	var quick := []
	var light := []
	var both := []
	for i in options.size():
		var a: Dictionary = options[i]
		for j in i:
			var b: Dictionary = options[j]
			if a.edges.any(func(e): return e in b.edges): continue
			var peak := maxf(a.load,b.load)
			var duration: float = a.turns+b.turns
			assert(peak>=t.load-.000001 and duration>=t.turns-.000001)
			var speed := is_equal_approx(duration,t.turns)
			var low := is_equal_approx(peak,t.load)
			for option in [a,b]:
				for n in range(1,option.path.size()+1):
					var key: Array = option.path.slice(0,n)
					expected[key] = expected.get(key,0)|(7 if speed and low else 2 if speed else 1 if low else 0)
			if speed: quick = [a,b]
			if low: light = [a,b]
			if speed and low: both = [a,b]
	for prefix in expected:
		assert(Trial.prospects(A.EDGES,t,prefix)==expected[prefix])
	paired_checked += expected.size()
	assert(quick and light)
	return [both] if both else [quick,light]

func test_restart(s,d,a,v):
	var options := []
	var t: Dictionary = d.day.noon
	routes(s,t,d.path.duplicate(),options)
	for route in options:
		if not t.viable.has(Trial.pipes(A.EDGES,route.path)): continue
		if Trial.prospects(A.EDGES,t,route.path): continue
		for clock in route.path.slice(1): tap(a.point(v,game,clock))
		assert(d.path==route.path)
		tap(a.point(v,game,route.path[route.meet]))
		var p := D.plan(s)
		var rail: Vector2 = a.day.RAIL.get_center()
		pull(rail,rail+Vector2.RIGHT*a.day.WIDTH*p.offset/p.angle)
		tap(a.SEND.get_center())
		for frame in 300:
			if not s.Beacons.High.active(s): break
			wait_for_drive(.2)
		assert(t.has("first_path") and Trial.lost(A.EDGES,d))
		await capture("watch-retry")
		tap(a.day.noon.RECOVER.get_center())
		assert(Trial.first(d.day.noon) and d.path.size()==1 and not Trial.lost(A.EDGES,d))
		return
	assert(false,"No losing route found")

func check_watch(s):
	var copy = s.simulation_copy()
	var city: Dictionary = copy.fleet.beacons.aurora
	var trade: int = copy.fleet.beacons.trade
	assert(Trial.select(copy,0,true))
	# This path would leave no disjoint partner. Stop before reaching B.
	for k in [1,5,9,10,11,7]: assert(Trial.extend(copy,k))
	assert(not Trial.extend(copy,6) and city.path.back()==7 and not D.start(copy))
	assert(Trial.extend(copy,0))
	for steps in [[4,5,6,2],[1,2]]:
		for k in steps: assert(Trial.extend(copy,k))
		assert(D.choose(copy,1))
		var plan := D.plan(copy)
		assert(D.adjust(copy,plan.offset/plan.angle,.01) and D.start(copy))
		copy.advance_offline(90.)
	assert(copy.fleet.beacons.trade==trade and city.day.last_noon[1]==0)
	var sparse := {"routes":[[0,1,2]],"path":[0,4,5,6,2]}
	Trial.install(sparse)
	sparse.path.reverse()
	Trial.install(sparse)
	assert(sparse.spares.size()==4 and Trial.network(sparse)[0]==[1])

func watch(s,d: Dictionary,v,a):
	var trade: int = s.fleet.beacons.trade
	var started := elapsed
	var runs := 0
	assert(D.inside(s) and d.day.at==D.SIZE)
	await capture("watch-entry")
	tap(a.day.WATCH.get_center())
	assert(Trial.first(d.day.noon))
	await test_restart(s,d,a,v)
	started = elapsed
	for i in Trial.RUNS.size():
		assert(d.day.noon.index==i)
		var choices := solve_pair(s,d)
		for j in choices.size():
			for leg in 2:
				assert(Trial.first(d.day.noon)==(leg==0))
				var route: Dictionary = choices[j][leg]
				if leg:
					var first: Array = choices[j][0].path
					assert(d.day.noon.first_path==first)
					assert(not Trial.extend(s,first[1]))
					for k in first.size()-1:
						assert(first[k] not in d.day.noon.links[first[k+1]])
					if i==1 and j==0:
						await capture("watch-reserved")
						key(KEY_F1)
						await capture("watch-help")
						check_controls("Double Watch")
						key(KEY_ESCAPE)
						if OS.get_environment("NORTH_SAVE_TEST")=="1":
							assert(s.save_game()==OK)
							var saved = s.get_script().new()
							saved.restore(0.)
							assert(saved.fleet.beacons.aurora.day.noon.first_path==first)
				for k in route.path.slice(1):
					wait_for_drive(decision)
					tap(a.point(v,game,k))
					assert(d.path.back()==k,str([i,leg,k,d.path]))
				wait_for_drive(decision)
				tap(a.point(v,game,route.path[route.meet]))
				assert(d.day.meet==route.meet)
				var p := D.plan(s)
				var rail: Vector2 = a.day.RAIL.get_center()
				wait_for_drive(decision)
				pull(rail,rail+Vector2.RIGHT*a.day.WIDTH*p.offset/p.angle)
				assert(d.day.aligned)
				if i==1 and leg==1 and j==0: await capture("watch-plan")
				var prior: int = s.fleet.beacons.trade
				wait_for_drive(decision)
				tap(a.SEND.get_center())
				assert(s.Beacons.High.active(s) and not Trial.select(s,0,true))
				assert(is_equal_approx(s.fleet.beacons.proof.load,route.load))
				runs += 1
				if i==1 and leg==1 and j==0:
					var copy = s.simulation_copy()
					copy.advance_offline(90.)
					wait_for_drive(.1)
					await capture("watch-live")
					assert(Trial.earned(copy.fleet.beacons.aurora.day,i,true)>0)
				for step in 400:
					if not s.Beacons.High.active(s): break
					wait_for_drive(.15)
				assert(not s.Beacons.High.active(s))
				if leg==0: assert(prior==s.fleet.beacons.trade)
				else: assert(Trial.earned(d.day,i,true)==(2 if not j and choices.size()==2 else 3))
	assert(Trial.total(d.day,true)==24 and Trial.total(d.day)==24)
	assert(s.fleet.beacons.trade==trade+24*Trial.PRIZE)
	assert(not d.day.has("noon"))
	check_watch(s)
	print("PASS: Medal gauge | ",checked," single and ",paired_checked," paired prefixes")
	await capture("watch-done")
	print("PASS: Double Watch | 24 medals | ",runs," launches | ",elapsed-started," seconds")

func jubilee(s,d,v,a):
	var stage = a.day
	var button: Vector2 = stage.PLAY.get_center()
	tap(button)
	assert(D.playing(s) and not Trial.select(s,0))
	key(KEY_F1)
	await capture("jubilee-help")
	check_controls("Jubilee")
	key(KEY_ESCAPE)
	wait_for_drive(.1)
	assert(not D.celebrate(s) and not D.request(s,0))
	tap(stage.STOP.get_center())
	assert(not D.playing(s) and not d.day.has("program") and d.day.at==D.SIZE)
	tap(button)
	wait_for_drive(.1)
	var before := A.position(s)
	tap(a.point(v,game,A.ORDER[20]))
	assert(d.day.jubilee.order[1]==18 and A.position(s)==before)
	assert(not D.request(s,-1) and not D.request(s,D.SIZE))
	var order: Array = d.day.jubilee.order.duplicate()
	var offline = s.simulation_copy()
	if OS.get_environment("NORTH_SAVE_TEST")=="1":
		assert(s.save_game()==OK)
		offline.restore(0.)
		assert(D.playing(offline) and is_equal_approx(A.position(offline),before))
	var speed: int = offline.couplings[4]
	offline.couplings[4] = 0
	offline.advance_offline(180.)
	assert(D.playing(offline) and is_equal_approx(A.position(offline),before))
	offline.couplings[4] = speed
	offline.advance_offline(600.)
	assert(not D.playing(offline) and offline.fleet.beacons.aurora.day.program==order)
	var seen := []
	var started := elapsed
	for frame in 3600:
		if not D.playing(s): break
		var i: int = d.day.at
		if i not in seen:
			assert(i==order[seen.size()] and d.path==d.routes[i+1])
			assert(is_equal_approx(A.load_for(s,d.path),s.fleet.beacons.proof.load))
			assert(v.groups[a.CONDUIT].visible_instance_count==d.path.size()-1)
			if seen: assert(v.groups[a.HALO].visible_instance_count==seen.size())
			seen.append(i)
		for side in 2:
			if DisplayServer.get_name()=="headless": continue
			var pos := A.position(s,side==1)
			var leg := mini(floori(pos),d.path.size()-2)
			var k: int = d.path[-1-leg if side else leg]
			var next: int = d.path[-2-leg if side else leg+1]
			var expected: Vector3 = a.pads[k].lerp(a.pads[next],pos-leg)
			var spark: Transform3D = v.groups[a.FLAME if side else a.SPARK].get_instance_transform(0)
			assert(spark.origin.distance_to(expected)<.001)
		if i in [18,20,22] and s.Beacons.High.progress(s)>.55 and s.Beacons.High.progress(s)<.75:
			if not has_meta(str("sample",i)):
				set_meta(str("sample",i),true)
				await capture("jubilee-"+str(i))
		wait_for_drive(.1)
	assert(seen==order and not D.playing(s) and d.day.program==order)
	assert(d.day==offline.fleet.beacons.aurora.day)
	await capture("jubilee-complete")
	tap(button)
	assert(D.playing(s) and d.day.jubilee.order==order)
	assert(D.request(s,5))
	tap(stage.STOP.get_center())
	assert(d.day.program==order and not D.playing(s))
	print("PASS: Jubilee | 23 movements | %.1f seconds"%(elapsed-started))
