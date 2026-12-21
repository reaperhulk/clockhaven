extends RefCounted
const O = preload("res://optics.gd")

func check_queue(s):
	# One blank alone gives a controlled comparison between the
	# projected handoff and the load when the new tool takes over.
	var single = s.simulation_copy()
	assert(O.feed(single,4))
	var o: Dictionary = single.fleet.optics
	var forecast := O.handoff(single,4,2)
	assert(O.queue_cut(single,4,0) and O.queue_cut(single,4,2))
	assert(o.jobs[4].route==[4,2])
	var saved = single.simulation_copy()
	saved.couplings[4] = 0
	saved.advance_offline(600.)
	assert(saved.fleet.optics.jobs[4].route==[4,2] and O.fraction(saved,4)==0.)
	var blocked = single.simulation_copy()
	assert(O.feed(blocked,2) and O.brake(blocked,2))
	assert(not O.queue_cut(blocked,2,5))
	blocked.advance_offline(600.)
	assert(blocked.fleet.optics.jobs[4].ready and blocked.fleet.optics.jobs[2].brake)
	assert(O.transfer(blocked,4,3))
	for tick in 1200:
		single.advance(.1)
		if o.jobs.has(2): break
	assert(o.jobs[2].path==[4,2] and o.jobs[2].step==1)
	assert(forecast.is_equal_approx(single.Rain.forecast(single,0.)))
	assert(O.queue_cut(single,2,4))
	single.advance_offline(600.)
	assert(o.done==2 and o.paths[4]==[4,2,4] and not o.jobs)

func continuity(s):
	var b = s.simulation_copy()
	if OS.get_environment("NORTH_SAVE_TEST")=="1":
		assert(s.save_game()==OK)
		b = s.get_script().new()
		b.restore(0.)
	assert(absf(O.phase(s,1)-O.phase(b,1))<.00001)
	assert(b.fleet.optics.jobs[1].id==0)
	b.couplings[4] = 0
	b.advance_offline(600.)
	assert(absf(O.phase(s,1)-O.phase(b,1))<.00001)
	# Force overdrive with the governor disengaged. A stalled clutch
	# must retain the exact angle through time and recovery.
	var stuck = s.simulation_copy()
	stuck.governor = false
	stuck.couplings[4] = 2
	stuck.Honey.shift(stuck,2)
	assert(stuck.Honey.forecast(stuck,2).z==0.)
	var input: float = stuck.Honey.travel(stuck)
	stuck.advance_offline(1.)
	var stopped := O.phase(stuck,1)
	var coast: float = (stuck.Honey.travel(stuck)-input)*O.gain(stuck,1)
	assert(stuck.speed==0. and absf(stopped-O.phase(s,1)-coast)<.00001)
	stuck.advance_offline(30.)
	assert(O.phase(stuck,1)==stopped)
	stuck.couplings[4] = 1
	assert(stuck.Honey.shift(stuck,0))
	assert(absf(O.phase(stuck,1)-stopped)<.00001)
	stuck.advance_offline(120.)
	assert(stuck.fleet.optics.jobs[1].ready)
	var pair = s.simulation_copy()
	pair.advance_offline(600.)
	assert(O.transfer(pair,1,0))
	pair.advance_offline(600.)
	assert(O.transfer(pair,0,2))
	pair.advance_offline(600.)
	check_queue(pair)
	assert(O.count(pair)==1 and O.toggle(pair))
	assert(O.feed(pair,1) and O.feed(pair,4))
	pair.advance_offline(600.)
	var jobs: Dictionary = pair.fleet.optics.jobs
	assert(jobs[1].ready and jobs[4].ready and not O.active(pair))
	assert(O.transfer(pair,4,0) and not O.transfer(pair,1,0))
	pair.advance_offline(600.)
	assert(O.transfer(pair,0,4))
	pair.advance_offline(600.)
	assert(O.count(pair)==2 and jobs[1].id==1)
	# A replay that reaches an occupied spindle must wait. Redirect
	# it and teach that starting spindle a new route on completion.
	assert(O.transfer(pair,1,0))
	pair.advance_offline(600.)
	assert(O.transfer(pair,0,2))
	pair.advance_offline(600.)
	assert(O.toggle(pair))
	assert(O.feed(pair,0) and O.brake(pair,0) and O.feed(pair,1))
	pair.advance_offline(600.)
	assert(jobs[0].brake and jobs[1].ready)
	assert(O.transfer(pair,1,3))
	pair.advance_offline(600.)
	assert(O.transfer(pair,3,2))
	pair.advance_offline(600.)
	assert(pair.fleet.optics.paths[1]==[1,3,2])
	pair.rewind()
	assert(O.count(pair)==0)

func pad_check(s,i: int):
	var a = s.simulation_copy()
	var n := 6*O.row(a)+i
	var angle := O.phase(a,n)
	var fraction := O.fraction(a,i)
	var load := O.load_at(a)
	a.advance(.15)
	var travel := O.phase(a,n)-angle
	assert(travel>0 and is_equal_approx(O.fraction(a,i),fraction+2.*travel/O.travel(O.row(a),2)))
	var b = a.simulation_copy()
	if OS.get_environment("NORTH_SAVE_TEST")=="1":
		assert(a.save_game()==OK)
		b.restore(0.)
	assert(O.faces(b.fleet.optics.jobs[i])==2 and is_equal_approx(O.fraction(a,i),O.fraction(b,i)))
	var stopped = b.simulation_copy()
	assert(O.brake(stopped,i))
	stopped.advance_offline(25.)
	assert(is_equal_approx(O.phase(stopped,n),O.phase(b,n)))
	assert(O.pad(stopped,i) and O.brake(stopped,i))
	assert(is_equal_approx(O.load_at(stopped),load-O.torque(stopped,i,2)))
	assert(is_equal_approx(O.fraction(stopped,i),O.fraction(b,i)))
	for j in 160: a.advance(.1)
	b.advance_offline(16.)
	assert(O.count(a)==1 and O.count(b)==1)
	assert(is_equal_approx(O.phase(a,n),O.phase(b,n)) and is_equal_approx(a.brass,b.brass))
	assert(is_equal_approx(O.phase(b,n)-angle,(1.-fraction)*O.travel(0,2)*.5))

	assert(not O.pads_learned(s) and O.pads_learned(a))
	assert(O.cycle_pads(a))
	var source: int = a.fleet.optics.paths.keys()[0]
	assert(O.feed(a,source))
	for j in 1000:
		if a.fleet.optics.jobs.has(i) and a.fleet.optics.jobs[i].step==2: break
		a.advance(.1)
	assert(O.fraction(a,i)<.2)
	b = a.simulation_copy()
	if OS.get_environment("NORTH_SAVE_TEST")=="1":
		assert(a.save_game()==OK)
		b.restore(0.)
	assert(b.fleet.optics.policy==1 and O.pads_learned(b))
	var before := O.phase(a,n)
	var remaining := (.2-O.fraction(a,i))*O.travel(0,2)
	for j in 200:
		if a.fleet.optics.get("trips",0): break
		a.advance(.05)
	assert(a.fleet.optics.trips==1 and O.faces(a.fleet.optics.jobs[i])==2)
	var delta := O.phase(a,n)-before
	assert(delta>=remaining and is_equal_approx(O.fraction(a,i),.2+2.*(delta-remaining)/O.travel(0,2)))
	var override = a.simulation_copy()
	assert(O.pad(override,i))
	assert(O.cycle_pads(override) and O.cycle_pads(override) and override.fleet.optics.policy==0)
	assert(O.cycle_pads(override) and O.faces(override.fleet.optics.jobs[i])==1)
	override.advance_offline(60.)
	assert(override.fleet.optics.trips==1 and O.count(override)==2)
	b.advance_offline(60.)
	for j in 300:
		if O.count(a)==2: break
		a.advance(.1)
	assert(O.count(a)==2 and O.count(b)==2 and b.fleet.optics.trips==1)
	assert(is_equal_approx(O.phase(b,n),O.phase(a,n)))
	assert(is_equal_approx(O.phase(b,n)-before,remaining+.4*O.travel(0,2)))

func choose(s,step: int,fast: bool) -> int:
	var o: Dictionary = s.fleet.optics
	var best := -1
	var value := 0.
	var spinning := 0.
	for i in o.jobs:
		if O.running(o.jobs[i]): spinning += O.gain(s,i)
	for i in 6:
		if o.jobs.has(i): continue
		var rpm: float = s.Rain.forecast(s,O.torque(s,i,step)).z
		var score := rpm*(spinning+O.gain(s,i))
		if not fast: score = rpm/(1.+absf(i-(step+O.count(s))%6))
		if score>value:
			value = score
			best = i
	return best

# Sample the rendered output at both ends of each time step. A clutch
# can release midway, but cannot outrun its gear or move backwards.
func check_motion(t,dt: float):
	var s = t.game.state
	var v = t.map.gallery
	var base := O.row(s)*6
	var before := []
	var inputs := []
	for i in 6:
		before.append(O.phase(s,base+i))
		inputs.append(t.map.junction.boxes[base+i].angles[2])
	t.wait_for_drive(dt)
	for i in 6:
		var n := base+i
		var output := O.phase(s,n)
		var motion: float = output-before[i]
		var shaft: float = t.map.junction.boxes[n].angles[2]-inputs[i]
		assert(motion>=-.00001 and motion<=shaft+.00002)
		assert(absf(angle_difference(output,v.stations[n].rotor.rotation.y))<.00002)
		var unit: Dictionary = v.stations[n]
		var jobs: Dictionary = s.fleet.optics.jobs
		var braked: bool = n/6==O.row(s) and jobs.has(i) and jobs[i].brake
		assert(unit.shoes.visible==braked)
		if unit.pad.visible:
			var job: Dictionary = s.fleet.optics.jobs[i]
			assert(job.step==2 and unit.reach==1.)
			var gap: float = unit.pad.position.y-unit.home.y-unit.blank.position.y-.5995*unit.blank.scale.y
			assert(gap>=-.00001 and absf(unit.pad.position.y-unit.home.y+unit.pad.scale.y-1.77)<.00001)
			if O.faces(job)==2: assert(absf(gap)<.00001)
		for k in 2:
			var id := 2*n+k
			if id>=s.fleet.optics.done+s.fleet.optics.jobs.size(): continue
			var ready := true
			for job in s.fleet.optics.jobs.values():
				if job.id==id:
					ready = false
					break
			if ready: assert(unit.panes[k].visible and is_equal_approx(unit.panes[k].scale.x,1.))

func plan_next(t):
	var s = t.game.state
	var v = t.map.gallery
	var o: Dictionary = s.fleet.optics
	var r := O.row(s)+1
	var rack: Vector2 = v.RACK.get_center()
	t.pull(rack,rack)
	t.settle()
	assert(v.row==r and O.can_stage_next(s))
	var funds: float = s.brass
	var path := []
	var source := rack
	for step in 3:
		var best := -1
		var speed := 0.
		for i in 6:
			if path and i==path.back(): continue
			var forecast: Vector3 = s.Rain.forecast(s,O.torque_at(s,r,i,step)-O.load_at(s))
			var rpm := forecast.z*O.gain_at(s,r,i)
			if rpm>speed:
				speed = rpm
				best = i
		assert(best>=0)
		var dest: Vector2 = v.point(t.game,best)
		if step==0 and r==1:
			t.pull(source,dest)
			t.pull(dest,dest)
			assert(not o.has("layout") and is_equal_approx(funds,s.brass))
		var load := O.load_at(s)
		t.pull(source,dest)
		assert(is_equal_approx(load,O.load_at(s)))
		if not step: assert(is_equal_approx(funds-O.COST,s.brass))
		path.append(best)
		assert(o.layout==path and not O.engage_first(s))
		source = dest
		var n: int = 6*r+path[0]
		var phase := O.phase(s,n)
		check_motion(t,t.decision)
		assert(O.row(s)<r and O.phase(s,n)==phase and v.stations[n].blank.visible)
		if r==1 and not step: await t.capture("queued-blank")
	if r==1:
		var copy = s.simulation_copy()
		if OS.get_environment("NORTH_SAVE_TEST")=="1":
			assert(s.save_game()==OK)
			copy.restore(0.)
		assert(copy.fleet.optics.layout==path)
		var offline = copy.simulation_copy()
		for i in 6:
			if not offline.fleet.optics.jobs.has(i): continue
			var job: Dictionary = offline.fleet.optics.jobs[i]
			if job.brake: assert(O.brake(offline,i))
		for tick in 20:
			if O.row(offline)==r: break
			offline.advance_offline(5.)
			if O.row(offline)==r: break
			for i in 6:
				if not offline.fleet.optics.jobs.has(i) or not offline.fleet.optics.jobs[i].ready: continue
				var dest := choose(offline,offline.fleet.optics.jobs[i].step+1,true)
				if dest>=0: assert(O.transfer(offline,i,dest))
		assert(O.row(offline)==r and not offline.fleet.optics.has("layout"))
		offline.advance_offline(120.)
		assert(O.count(offline)==13 and offline.fleet.optics.paths[path[0]]==path)
		# A press from the old gallery cannot undo or edit a new layout.
		var stale = v.get_script().new()
		stale.inside = true
		stale.stage = r-1
		stale.held = 26
		stale.release({"state":offline},Vector2.ZERO)
		assert(not offline.fleet.optics.has("layout") and not O.active(offline))
		copy.couplings[4] = 0
		copy.advance_offline(60.)
		assert(copy.fleet.optics.layout==path and O.count(copy)==O.count(s))
	await t.capture("queued-gallery%d"%(r+1))
	var back: Vector2 = v.LIFT.get_center()
	t.pull(back,back)
	t.settle()
	assert(v.row==r-1 and o.layout==path)
	check_motion(t,t.decision)
	return path

# When the rack is full, use a quiet interval to route an unfinished
# cut. Prefer the lens nearest release, then the best combined speed.
func route_cut(t,first: bool) -> bool:
	var s = t.game.state
	var v = t.map.gallery
	var o: Dictionary = s.fleet.optics
	var i := -1
	var soonest := INF
	# Let an imminent transfer settle before choosing its neighbour.
	if o.stop-s.Honey.travel(s)<s.Honey.rpm(s)*TAU*6./60.: return false
	var assigned := []
	for k in 6:
		if not O.can_queue(s,k): continue
		var job: Dictionary = o.jobs[k]
		if job.route.size()>job.step+1:
			assigned.append(job.route[job.step+1])
			continue
		var left := (O.travel(v.row,job.step)*(1.-O.fraction(s,k)))/O.gain(s,k)
		if left<soonest:
			soonest = left
			i = k
	if i<0: return false
	var spinning := 0.
	for k in o.jobs:
		if k!=i and O.running(o.jobs[k]): spinning += O.gain(s,k)
	var dest := -1
	var best := 0.
	for k in 6:
		if o.jobs.has(k) or k in assigned: continue
		var rate := O.handoff(s,i,k).z*(spinning+O.gain(s,k))
		if rate>best:
			dest = k
			best = rate
	if dest<0: return false
	var a: Vector2 = v.point(t.game,i)
	var b: Vector2 = v.point(t.game,dest)
	var phase := O.phase(s,v.row*6+i)
	var load := O.load_at(s)
	var paid: float = s.brass
	t.click(a,true,false)
	t.move_to(b)
	if first: await t.capture("queue-cut")
	t.click(b,false,false)
	assert(O.planned(o.jobs[i],dest))
	assert(O.phase(s,v.row*6+i)==phase and O.load_at(s)==load and s.brass==paid)
	if first:
		print("First queued cut ",t.elapsed," | spindle ",i+1," → ",dest+1)
		var copy = s.simulation_copy()
		if OS.get_environment("NORTH_SAVE_TEST")=="1":
			assert(s.save_game()==OK)
			copy = s.get_script().new()
			copy.restore(0.)
		assert(O.planned(copy.fleet.optics.jobs[i],dest))
		assert(O.queue_cut(copy,i,dest) and not copy.fleet.optics.jobs[i].route)
		assert(not O.queue_cut(copy,i,i))
		assert(O.toggle(copy) and not O.queue_cut(copy,i,dest))
		await t.capture("queued-cut")
		t.click(a,true,false)
		t.move_to(b)
		await t.capture("cancel-cut")
		t.click(b,false,false)
		assert(not o.jobs[i].route)
		t.pull(a,b)
		assert(O.planned(o.jobs[i],dest))
	return true

func pause_grinder(t,i: int,first: bool):
	var g = t.game
	var v = t.map.gallery
	var s = g.state
	var o: Dictionary = s.fleet.optics
	var n: int = v.row*6+i
	var angle := O.phase(s,n)
	var work := O.fraction(s,i)
	var load := O.load_at(s)
	var p: Vector2 = v.point(g,i)
	var dot: Vector2 = v.pad_point(g,i)
	if first:
		assert(v.pause_hint(s)==i and v.hint_seconds>3.)
		var cached: int = v.hint_until
		assert(v.pause_hint(s,cached-1)==i and v.hint_until==cached)
		await t.capture("grinder-suggested")
		t.pull(dot-Vector2(12,0),dot)
		assert(O.can_rest(s,i))
	t.click(p,true,false)
	t.move_to(dot)
	if first: await t.capture("grinder-preview")
	t.click(dot,false,false)
	assert(o.rest==i and o.jobs[i].brake and not O.rest(s,i))
	assert(O.phase(s,n)==angle and O.fraction(s,i)==work)
	assert(is_equal_approx(load-O.torque(s,i,0),O.load_at(s)))
	if not first: return
	v.sync(t.map,s)
	var shoes = v.stations[n].shoes
	assert(shoes.visible and v.pause_hint(s)==-1 and O.suggested_pause(s)==-1)
	var bounds: AABB = shoes.get_aabb()
	assert(is_equal_approx(bounds.position.y,.529+.069/2.))
	for vertex in shoes.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		assert(absf(vertex.x)>1.25)
		if vertex.y<.6: assert(Vector2(vertex.x,vertex.z).length()<1.381*cos(PI/48))
	await t.capture("grinder-paused")
	var a = s.simulation_copy()
	var b = s.simulation_copy()
	if OS.get_environment("NORTH_SAVE_TEST")=="1":
		assert(s.save_game()==OK)
		a.restore(0.)
	assert(a.fleet.optics.rest==i and is_equal_approx(O.phase(a,n),angle))
	var cut = a.simulation_copy()
	cut.couplings[4] = 0
	cut.advance_offline(120.)
	assert(cut.fleet.optics.rest==i and is_equal_approx(O.phase(cut,n),angle))
	assert(O.brake(cut,i) and not cut.fleet.optics.has("rest"))
	var stopped = s.simulation_copy()
	for k in o.jobs:
		if O.running(o.jobs[k]): assert(O.brake(stopped,k))
	assert(not stopped.fleet.optics.has("rest") and O.running(stopped.fleet.optics.jobs[i]))
	var secs := 0.
	while b.fleet.optics.has("rest") and secs<120.:
		assert(is_equal_approx(O.phase(b,n),angle) and is_equal_approx(O.fraction(b,i),work))
		b.advance(.1)
		secs += .1
	assert(not b.fleet.optics.has("rest") and O.running(b.fleet.optics.jobs[i]))
	a.advance_offline(secs)
	assert(not a.fleet.optics.has("rest") and is_equal_approx(O.phase(a,n),O.phase(b,n)))
	assert(is_equal_approx(O.load_at(a),O.load_at(b)))
	assert(is_equal_approx(a.brass,b.brass))

func play(t):
	var s = t.game.state
	var start: float = t.elapsed
	var v = t.map.gallery
	var fast: bool = t.decision==1.
	if fast: t.key(KEY_S)
	else:
		t.key(KEY_F)
		t.settle()
		t.visit(v.LINK.get_center())
	t.settle()
	assert(v.inside and O.open(s))
	var o: Dictionary = s.fleet.optics
	if o.jobs or o.done:
		assert(o.done<=1)
		for tick in 600:
			if o.done: break
			assert(O.active(s))
			check_motion(t,.5)
		assert(o.done==1 and o.paths[1]==[1,0,2] and o.routed==2)
	else:
		var p: Vector2 = v.point(t.game,1)
		var funds: float = s.brass
		t.pull(v.RACK.get_center(),p)
		assert(is_equal_approx(s.brass,funds-O.COST) and not O.feed(s,0))
		t.wait_for_drive(.5)
		var prev: float = t.map.junction.boxes[1].angles[2]
		var angle := O.phase(s,1)
		t.wait_for_drive(1.)
		var delta: float = t.map.junction.boxes[1].angles[2]-prev
		assert(delta>0. and absf(delta-O.phase(s,1)+angle)<.00002)
		assert(absf(angle_difference(v.stations[1].rotor.rotation.y,O.phase(s,1)))<.00001)
		continuity(s)
		t.pull(p,v.point(t.game,0))
		assert(o.jobs.has(1) and o.jobs[1].route==[1,0])
		t.pull(p,v.point(t.game,0))
		assert(not o.jobs[1].route)
		t.pull(p,p)
		angle = O.phase(s,1)
		t.wait_for_drive(t.decision)
		assert(o.jobs[1].brake and O.phase(s,1)==angle)
		t.pull(p,p)
		assert(not o.jobs[1].brake)
	var threshold := 1.2 if "--selective" in OS.get_cmdline_user_args() else 1.
	var pads := 0
	var automate := fast and not ("--manual" in OS.get_cmdline_user_args() or "--all-pads" in OS.get_cmdline_user_args() or "--single-pad" in OS.get_cmdline_user_args())
	var early := automate and "--no-queue" not in OS.get_cmdline_user_args()
	var queued := 0
	var captured := false
	var multi := false
	var timed := "--rest" in OS.get_cmdline_user_args()
	var rests := 0
	var plans := []
	var checked := 0
	var tripped := false
	for tick in 12000:
		if o.done==60: break
		if t.game.flight and t.game.flight.is_running(): t.settle()
		if checked<plans.size() and O.row(s)>checked:
			var path: Array = plans[checked]
			assert(not o.has("layout") and o.jobs.size()==1 and o.jobs[path[0]].route==path)
			checked += 1
		var plan_now: bool = o.jobs.size()<=2 or (o.jobs.size()==3 and t.elapsed-t.released>=12.)
		if automate and plan_now and "--no-plan" not in OS.get_cmdline_user_args() and O.can_stage_next(s) and not o.has("layout"):
			plans.append(await plan_next(t))
			continue
		if automate and O.pads_learned(s) and not o.get("policy",0):
			var button: Vector2 = v.PADS.get_center()
			t.pull(button,button)
			assert(o.policy==1)
			if threshold>1.:
				t.pull(button,button)
				assert(o.policy==2)
			await t.capture("pad-policy")
			check_motion(t,t.decision)
			continue
		if not tripped and o.get("trips",0):
			assert(s.Honey.rpm(s)>0.)
			await t.capture("pad-trip")
			tripped = true
		if not multi and o.jobs.size()==3:
			multi = true
			await t.capture("spindles")
		if "--trace-pads" in OS.get_cmdline_user_args():
			var trace := []
			for id in o.jobs:
				trace.append([id,o.jobs[id].step,snappedf(O.fraction(s,id),.01),O.faces(o.jobs[id])])
			print("Lenses | seconds %.2f | finished %d | rpm %.2f | spindle, step, fraction, pads "%[t.elapsed-start,o.done,s.Honey.rpm(s)],trace)
		if v.stalled(s):
			if s.Honey.gear(s)!=0: t.pull(v.RECOVER.get_center(),v.RECOVER.get_center())
			else:
				for i in o.jobs:
					if O.running(o.jobs[i]):
						t.pull(v.point(t.game,i),v.point(t.game,i))
						break
			t.wait_for_drive(t.decision)
			continue
		var moved := false
		for i in 6:
			if not o.jobs.has(i): continue
			var job: Dictionary = o.jobs[i]
			if job.brake and i!=o.get("rest",-1) and s.Rain.forecast(s,O.torque(s,i,job.step)).z>0:
				t.pull(v.point(t.game,i),v.point(t.game,i))
				moved = true
			elif job.ready:
				var dest := choose(s,job.step+1,fast)
				if dest<0: continue
				t.pull(v.point(t.game,i),v.point(t.game,dest))
				moved = true
			if moved: break
		if not moved and fast and not o.get("policy",0) and "--single-pad" not in OS.get_cmdline_user_args():
			for i in 6:
				if not O.pad_ready(s,i) or O.faces(o.jobs[i])==2 or not O.running(o.jobs[i]): continue
				var forecast := O.pad_forecast(s,i)
				if forecast.z*2.<=s.Honey.rpm(s): continue
				if "--all-pads" not in OS.get_cmdline_user_args() and O.throughput(s,i)<=O.throughput(s)*threshold: continue
				var f := O.fraction(s,i)
				var phase := O.phase(s,v.row*6+i)
				var load := O.load_at(s)
				if not pads:
					await t.capture("pad-before")
					t.key(KEY_F1)
					await t.capture("pad-help")
					t.check_controls("Polishing pads")
					t.key(KEY_F1)
					var edge: Vector2 = v.pad_point(t.game,i)-Vector2(12,0)
					t.pull(edge,edge)
					assert(not o.jobs[i].brake and O.faces(o.jobs[i])==1)
					t.pull(v.point(t.game,i),v.point(t.game,i)+Vector2(34,0))
					assert(not o.jobs[i].brake and O.faces(o.jobs[i])==1)
				t.click(v.point(t.game,i),true,false)
				t.move_to(v.pad_point(t.game,i))
				if not pads: await t.capture("pad-forecast")
				t.click(v.pad_point(t.game,i),false)
				assert(O.faces(o.jobs[i])==2 and is_equal_approx(O.load_at(s),load+O.torque(s,i,2)))
				assert(is_equal_approx(f,O.fraction(s,i)) and is_equal_approx(phase,O.phase(s,v.row*6+i)))
				if not pads and o.done==0: pad_check(s,i)
				pads += 1
				moved = true
				break
		if not moved and O.can_feed(s) and (fast or o.jobs.size()<2):
			var dest := choose(s,0,fast)
			if dest>=0:
				t.pull(v.RACK.get_center(),v.point(t.game,dest))
				moved = true
		if not moved and early and o.done and t.elapsed-t.released>=10. and not O.can_feed(s):
			moved = await route_cut(t,queued==0)
			if moved: queued += 1
		if not moved and timed and t.elapsed-t.released>=5.:
			var best := -1
			var soonest := O.next_cut(s)-3.
			for k in 6:
				if not O.can_rest(s,k): continue
				var test := O.next_cut(s,k)
				if test<soonest and O.throughput(s,-1,k)>O.throughput(s):
					soonest = test
					best = k
			assert(O.suggested_pause(s)==best)
			if best>=0:
				await pause_grinder(t,best,rests==0)
				moved = true
				rests += 1
		assert(O.active(s) or moved)
		check_motion(t,t.decision if moved else 2.)
		if pads==1 and moved and not captured:
			await t.capture("pad-after")
			captured = true
	if early: assert(queued>0)
	if timed:
		assert(rests>0 and not o.has("rest"))
		assert(t.gaps.all(func(gap): return gap[0]<31.) and t.elapsed-t.released<31.)
	print("Timed brakes ",rests)
	print("Queued cuts ",queued)
	print("Polishing pads ",pads," manual, ",o.get("trips",0)," automatic")
	if automate: assert(pads and o.get("trips",0)>0)
	if automate and "--no-plan" not in OS.get_cmdline_user_args():
		assert(checked==4)
		print("Planned gallery routes ",plans)
	assert(o.done==60 and o.routed>0 and not O.can_feed(s))
	for station in v.stations:
		assert(not station.blank.visible and station.panes[0].visible and station.panes[1].visible)
	await t.capture("lenses")
	t.key(KEY_V)
	t.settle()
	assert(v.wide and v.batches)
	for batch in v.batches+t.map.junction.batches:
		assert(batch.visible and batch.multimesh.visible_instance_count==batch.parts.size())
	await t.capture("luminarium")
	if t.output:
		var calls := RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME
		var faces := RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME
		var grouped := RenderingServer.get_rendering_info(calls)
		var triangles := RenderingServer.get_rendering_info(faces)
		v.ungroup()
		t.map.highlift.ungroup()
		t.map.junction.ungroup()
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var separate := RenderingServer.get_rendering_info(calls)
		print("Gallery draws | individual ",separate," | grouped ",grouped," | primitives ",triangles," / ",RenderingServer.get_rendering_info(faces))
		assert(grouped<separate and triangles==RenderingServer.get_rendering_info(faces))
	t.key(KEY_ESCAPE)
	t.settle()
	print("PASS: Luminarium | %.2f seconds | %.2f cumulative | %d automatic transfers"%[t.elapsed-start,t.crown+t.elapsed,o.routed])
