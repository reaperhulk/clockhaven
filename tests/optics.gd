extends RefCounted
const O = preload("res://optics.gd")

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
		assert(o.jobs.has(1))
		t.pull(p,p)
		angle = O.phase(s,1)
		t.wait_for_drive(t.decision)
		assert(o.jobs[1].brake and O.phase(s,1)==angle)
		t.pull(p,p)
		assert(not o.jobs[1].brake)
	var threshold := 1.2 if "--selective" in OS.get_cmdline_user_args() else 1.
	var pads := 0
	var automate := fast and not ("--manual" in OS.get_cmdline_user_args() or "--all-pads" in OS.get_cmdline_user_args() or "--single-pad" in OS.get_cmdline_user_args())
	var captured := false
	var multi := false
	var tripped := false
	for tick in 12000:
		if o.done==60: break
		if t.game.flight and t.game.flight.is_running(): t.settle()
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
			if job.brake and s.Rain.forecast(s,O.torque(s,i,job.step)).z>0:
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
		assert(O.active(s) or moved)
		check_motion(t,t.decision if moved else 2.)
		if pads==1 and moved and not captured:
			await t.capture("pad-after")
			captured = true
	print("Polishing pads ",pads," manual, ",o.get("trips",0)," automatic")
	if automate: assert(pads and o.get("trips",0)>0)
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
