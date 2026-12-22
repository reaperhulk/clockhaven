extends RefCounted
const F = preload("res://twinfalls.gd")

func continuity(s):
	var idle = s.simulation_copy()
	idle.couplings[4] = 0
	idle.advance_offline(200.)
	assert(F.progress(s)==F.progress(idle))
	var a = s.simulation_copy()
	var b = s.simulation_copy()
	if OS.get_environment("NORTH_SAVE_TEST")=="1":
		assert(s.save_game()==OK)
		a.restore(0.)
		# ConfigFile stores the unwrapped start angle in decimal. Check
		# the live shaft before comparing every discrete pump setting.
		var loaded: Dictionary = a.fleet.falls.duplicate()
		var drift := absf(loaded.start-s.fleet.falls.start)
		print("Twinfalls save | start drift %.12f rad"%drift)
		assert(drift<1e-8 and F.active(a) and F.active(s))
		assert(absf(F.limit(a)-F.limit(s))<1e-8 and absf(F.progress(a)-F.progress(s))<1e-9)
		assert(s.East.surplus(a)==s.East.surplus(s))
		loaded.start = s.fleet.falls.start
		assert(loaded==s.fleet.falls)
	a.advance_offline(210.)
	for i in 420: b.advance(.5)
	assert(not F.active(a) and F.count(a)==2)
	assert(a.fleet.falls==b.fleet.falls and is_equal_approx(a.brass,b.brass))

func verify(v,s,n := -1):
	if n<0: n = F.site(s)
	var bank: Dictionary = v.falls.sites[n]
	for k in 2:
		var pump: Dictionary = bank.pumps[k]
		var source: Vector3 = v.falls.origin(v.east,n,k)
		var lift = pump.lift if pump.lift else v.falls.sites[n-7].pumps[1].lift
		var input = pump.pair[0]
		var out = pump.pair[1]
		assert(lift.global_position.distance_to(v.root.to_global(source+Vector3.UP*1.17))<.0002)
		var phase: float = v.feed.back().rotation.y
		if pump.odd: phase = PI-PI/34.-phase
		assert(absf(angle_difference(phase,lift.rotation.y))<.0001)
		var diff: Vector3 = pump.idler.position-Vector3.UP*1.17
		assert(absf(diff.length()-3.4)<.0001 and absf(diff.x)<.00001)
		var beta := PI if k==0 else 0.
		assert(absf(angle_difference((beta-lift.rotation.y)*34+(beta+PI-pump.idler.rotation.y)*34,PI))<.0003)
		assert(absf(angle_difference(pump.idler.rotation.y,input.rotation.y))<.00001)
		assert(absf(input.position.distance_to(out.position)-3.)<.00001)
		var bar: Node3D = pump.link[1]
		var slide: Node3D = pump.link[2]
		assert((bar.transform*(Vector3.BACK*2.1)).distance_to(slide.position)<.0001)
		assert(absf(slide.position.x)<.0001)
		assert(absf(angle_difference(out.rotation.y,pump.link[0].rotation.y))<.0001)
		var teeth: int = F.TEETH[pump.setting]
		assert(absf(angle_difference((beta-input.rotation.y)*teeth+(beta+PI-out.rotation.y)*(60-teeth),PI))<.0003)

func motion(t,v,s):
	verify(v,s)
	var before: float = s.Honey.travel(s)
	var bank: Dictionary = v.falls.sites[F.site(s)]
	var angles := []
	for p in bank.pumps: angles.append(p.pair[1].rotation.y)
	t.wait_for_drive(.11)
	verify(v,s)
	for k in 2:
		var p: Dictionary = bank.pumps[k]
		var angle := absf(angle_difference(p.pair[1].rotation.y,angles[k]))
		var expected: float = (s.Honey.travel(s)-before)*s.Rime.ratio(s)*F.RATIOS[p.setting]
		assert(absf(angle-expected)<.00025,str([F.count(s),angle,expected]))

func solution(s,i: int,fast: bool) -> Array:
	var best := []
	for turns in [2,4,6,8]:
		for a in F.available(i):
			for b in F.available(i):
				if F.matches(s,i,[a,b],turns):
					best = [a,b,turns]
					if fast: return best
	return best

# Follow a 2× and a ½× output through entire revolutions and angle wraps.
func inspect(t,v,s,folder: String):
	var g = t.game
	var f = v.falls
	var pumps: Array = f.sites[0].pumps
	var travel: float = s.Honey.travel(s)
	var rates := [0.,0.]
	var zoom: float = g.zoom
	var yaw: float = g.yaw
	if folder:
		DirAccess.make_dir_recursive_absolute(folder)
		g.hud.hide()
	for i in (192 if folder else 48):
		var before := []
		for pump in pumps: before.append(pump.pair[1].rotation.y)
		t.wait_for_drive(1./24. if folder else 1./6.)
		verify(v,s)
		for k in 2:
			rates[k] += absf(angle_difference(pumps[k].pair[1].rotation.y,before[k]))
			var expected: float = (s.Honey.travel(s)-travel)*s.Rime.ratio(s)*F.RATIOS[pumps[k].setting]
			assert(absf(rates[k]-expected)<.0002)
		if folder:
			g.yaw = PI*.5-.15+i*.24/191.
			g.zoom = 14.7
			g.update_camera(v.root.to_global(f.center(v.east,0)+Vector3.UP*1.7),.81)
			await RenderingServer.frame_post_draw
			var image: Image = t.root.get_texture().get_image()
			assert(image.save_jpg(folder.path_join("%03d.jpg"%i),.96)==OK)
	if folder:
		g.hud.show()
		g.yaw = yaw
		g.zoom = zoom
		g.update_camera()

func check_recall(s,plan: Array):
	var seconds := F.seconds(s,plan,plan[2])
	var trial = s.simulation_copy()
	assert(F.send(trial,plan[2],true))
	if trial.fleet.falls.queue:
		trial.shafts[4] = F.limit(trial)
		F.finish(trial)
	assert(trial.fleet.falls.live==plan)
	var rpm: float = trial.Honey.forecast(trial,trial.Honey.gear(trial)).z*trial.Rime.ratio(trial)
	assert(is_equal_approx(seconds*rpm,60.*plan[2]))
	trial.couplings[4] = 0
	assert(is_inf(F.seconds(trial,plan,plan[2])))

var bypasses := 0
var checked_order := false

func unload(t,v,s):
	if t.decision!=1. or not F.can_bypass(s): return
	var n := F.count(s)
	var f = v.falls
	var side := int(F.saving(s,1)>F.saving(s,0))
	var from: Vector2 = f.freight(t.game,side)
	var to: Vector2 = f.outlet(t.game,side)
	assert(from.distance_to(to)>65)
	var prior := F.reward(s)
	if not bypasses:
		assert(not F.bypass(s,n-1,side))
		t.pull(from,f.outlet(t.game,1-side))
		assert(F.can_bypass(s))
		await t.capture("falls-bypass")
	t.click(from,true,false)
	assert(v.held==39)
	t.move_to(to)
	t.wait_for_drive(.55)
	if not bypasses: await t.capture("falls-release")
	var old := F.load_at(s)
	var before := F.progress(s)
	var saved := F.saving(s,side)
	t.click(to,false,false)
	assert(not F.bypass(s,n,1-side) and F.reward(s)==prior)
	assert(is_equal_approx(old-saved,F.load_at(s)) and is_equal_approx(before,F.progress(s)))
	verify(v,s)
	assert(is_equal_approx(s.fleet.falls.bypass_at,before))
	# Compare the same live stroke with the hoist released first.
	if not checked_order and s.fleet.falls.primed.get(F.site(s),-1)==F.BOTH:
		var trial = s.simulation_copy()
		trial.fleet.falls.primed[F.site(s)] = 1-side
		trial.fleet.east.reward += F.LINK_COST
		var expected := F.load_at(trial)-F.relief(trial,1-side)
		assert(F.link(trial,F.site(s),1-side))
		assert(is_equal_approx(expected,F.load_at(s)) and is_equal_approx(expected,F.load_at(trial)))
		checked_order = true
	if not bypasses:
		var held: float = f.hoists[side].cargo.position.y
		var moving: float = f.hoists[1-side].cargo.position.y
		t.wait_for_drive(.5)
		assert(f.hoists[side].cargo.position.y==held and f.hoists[1-side].cargo.position.y>moving)
		await t.capture("falls-lifted")
		var a = s.simulation_copy()
		var b = s.simulation_copy()
		if OS.get_environment("NORTH_SAVE_TEST")=="1":
			assert(s.save_game()==OK)
			a.restore(0.)
		assert(a.fleet.falls==s.fleet.falls)
		var job: Array = a.fleet.falls.live
		var next: Array = a.fleet.falls.queue
		a.advance_offline(180.)
		for i in 360: b.advance(.5)
		assert(a.fleet.falls==b.fleet.falls and is_equal_approx(a.brass,b.brass))
		assert(not a.fleet.falls.has("bypass") and not a.fleet.falls.has("bypass_at"))
		assert(F.reward(a)==prior+5+job[2]*2-F.BYPASS_COST+(5+next[2]*2 if next else 0))
	bypasses += 1

func link_pumps(t,v,s,side: int,first: bool):
	var f = v.falls
	var g = t.game
	t.wait_for_drive(t.decision)
	var n := F.site(s)
	var from: Vector2 = f.outlet(g,side)
	var dest: Vector2 = f.outlet(g,1-side)
	var relief := F.relief(s,side)
	var prior := F.load_at(s)
	var before: int = s.East.surplus(s)
	if first:
		var trial = s.simulation_copy()
		assert(not F.link(trial,n+1,side) and not F.link(trial,n,1-side))
		trial.fleet.east.reward += F.LINK_COST-before-1
		assert(not F.link(trial,n,side))
		trial.fleet.east.reward += 1
		assert(F.link(trial,n,side) and trial.East.surplus(trial)==0)
		t.pull(from,from)
		assert(s.East.surplus(s)==before and F.link_source(s)==side)
		await t.capture("line-ready")
	var progress := F.progress(s)
	var queue: Array = s.fleet.falls.queue.duplicate()
	t.click(from,true,false)
	assert(v.held==37 and f.link_source==side)
	t.move_to(dest)
	if first: await t.capture("line-drag")
	t.click(dest,false,false)
	assert(F.link_source(s)==-1 and s.East.surplus(s)==before-F.LINK_COST)
	assert(is_equal_approx(prior-F.load_at(s),relief))
	assert(not F.link(s,n,side))
	assert(F.progress(s)==progress and s.fleet.falls.queue==queue)
	if first:
		f.sync(v,t.map,s)
		for pump in f.sites[n].pumps: assert(pump.valve.visible)
		await t.capture("line-on")
		var a = s.simulation_copy()
		var b = s.simulation_copy()
		if OS.get_environment("NORTH_SAVE_TEST")=="1":
			assert(s.save_game()==OK)
			a.restore(0.)
		assert(a.fleet.falls==s.fleet.falls and a.East.surplus(a)==before-F.LINK_COST)
		a.advance_offline(180.)
		for i in 360: b.advance(.5)
		assert(a.fleet.falls==b.fleet.falls and is_equal_approx(a.brass,b.brass))


func trace_pressure(t,v,s,k: int,first: bool):
	var f = v.falls
	var g = t.game
	var p := f.head(g) as Vector2
	var a := f.outlet(g,k) as Vector2
	var b := f.outlet(g,1-k) as Vector2
	var before := F.reward(s)
	var cash: int = s.East.surplus(s)
	var load := F.load_at(s)
	var relief := F.prime_relief(s,0)+F.prime_relief(s,1)
	var prior := F.progress(s)
	var queue: Array = s.fleet.falls.queue.duplicate()
	if first:
		var trial = s.simulation_copy()
		trial.fleet.east.reward -= cash-F.LINK_COST+1
		assert(not F.prime(trial,k,true) and F.can_prime(trial))
		assert(F.reward(trial)==before and trial.East.surplus(trial)==F.LINK_COST-1)
		trial.fleet.east.reward += 1
		assert(F.prime(trial,k,true) and not F.prime(trial,k,true))
		assert(trial.East.surplus(trial)==0)
		await t.capture("pressure")
		t.click(p,true,false)
		t.move_to(a)
		t.move_to(b)
		t.click(Vector2.ZERO,false,false)
		assert(F.can_prime(s) and F.reward(s)==before and s.East.surplus(s)==cash)
	t.click(p,true,false)
	assert(v.held==37 and f.first_crank==-1)
	t.move_to(a)
	assert(f.first_crank==k)
	if first: await t.capture("single")
	t.move_to(b)
	assert(F.can_prime(s) and s.East.surplus(s)==cash)
	if first: await t.capture("double")
	t.click(b,false,false)
	assert(s.fleet.falls.primed[F.site(s)]==F.BOTH)
	assert(s.East.surplus(s)==cash-F.LINK_COST and F.reward(s)==before-F.PRIME_COST)
	assert(is_equal_approx(load-F.load_at(s),relief) and F.progress(s)==prior and s.fleet.falls.queue==queue)
	if first:
		f.sync(v,t.map,s)
		for pump in f.sites[F.site(s)].pumps: assert(pump.valve.visible)
		await t.capture("twin")

func play(t):
	var g = t.game
	var s = g.state
	var v = t.map.sunline
	var f = v.falls
	var start: float = t.elapsed
	var fast: bool = t.decision==1. or t.fieldwork
	t.key(KEY_ENTER)
	t.settle()
	assert(v.inside and v.close==-5 and F.open(s))
	await t.capture("falls-open")
	assert(not F.send(s,4))
	var linking := "--link" in OS.get_cmdline_user_args()
	var budget: int = s.East.surplus(s)
	var linked := 0
	var checked_empty := false
	var multiples := 0
	var recalls := 0
	var choices := 0
	var garden := false
	for i in F.SIZE:
		assert(F.index(s)==i)
		var plan := solution(s,i,fast)
		assert(plan,str(i))
		var goal := F.target(s,i)
		assert(F.preview_turns(i,goal,plan)==plan[2])
		for k in 2:
			var one := [-1,-1]
			one[k] = plan[k]
			assert(F.preview_turns(i,goal,one)==plan[2])
		if solution(s,i,not fast)!=plan: multiples += 1
		var saved := F.presets(s)
		if i<F.COURSES: assert(saved.is_empty())
		for turns in saved:
			assert(F.matches(s,i,saved[turns],turns))
			assert(s.fleet.falls.log.any(func(job):return job.slice(0,2)==saved[turns]))
		if t.decision==1. and saved.has(plan[2]):
			t.wait_for_drive(t.decision)
			var before: float = s.brass
			if not recalls or i%5==0: check_recall(s,plan)
			if not recalls:
				var poor = s.simulation_copy()
				poor.brass = 0.
				assert(not F.send(poor,plan[2],true))
				t.pull(f.SLIDER,Vector2.ZERO)
				assert(s.brass==before and F.draft(s)==[-1,-1])
				await t.capture("falls-recall")
				var live: Array = s.fleet.falls.live.duplicate()
				var progress := F.progress(s)
				var pos := f.socket(g,0) as Vector2
				t.click(f.tray(0),true,false)
				t.move_to(pos)
				await t.capture("preview")
				assert(F.presets(s)==saved and F.draft(s)==[-1,-1])
				t.click(Vector2.ZERO,false,false)
				assert(F.presets(s)==saved)
				t.click(f.tray(plan[0]),true,false)
				t.move_to(pos)
				await t.capture("match")
				t.click(Vector2.ZERO,false,false)
				t.pull(f.tray(0),pos)
				assert(F.draft(s)==[0,-1] and not F.presets(s))
				t.pull(pos,Vector2.ZERO)
				assert(F.draft(s)==[0,-1])
				t.click(pos,true,false)
				assert(v.held==29)
				await t.capture("remove")
				t.click(pos,false,false)
				assert(F.presets(s)==saved and F.draft(s)==[-1,-1])
				assert(s.fleet.falls.live==live and F.progress(s)==progress and before==s.brass)
			t.click(f.SLIDER,true,false)
			assert(v.held==38)
			t.move_to(f.stop(plan[2]))
			if saved.size()>1:
				if not choices: await t.capture("falls-choice")
				choices += 1
			if not garden and i%5==4 and saved.size()>1:
				garden = true
				var other: int = saved.keys().max()
				assert(other>plan[2] and F.flow(saved[other])<F.flow(plan))
				t.move_to(f.stop(other))
				await t.capture("falls-trade")
				assert(s.brass==before and F.index(s)==i)
				t.move_to(f.stop(plan[2]))
				await t.capture("falls-garden")
			t.click(f.stop(plan[2]),false,false)
			assert(s.brass==before-F.PRICE and F.draft(s)==[-1,-1])
			recalls += 1
		else:
			for k in 2:
				if i==0 and k==0 and "--plan-streets" in OS.get_cmdline_user_args() and "--hoists" in OS.get_cmdline_user_args():
					assert(F.draft(s)==[plan[0],-1])
					continue
				t.wait_for_drive(t.decision)
				t.pull(f.tray(plan[k]),f.socket(g,k))
				assert(F.draft(s)[k]==plan[k],str([i,k,plan,F.draft(s),v.held,f.socket(g,k)]))
				assert(not F.presets(s))
			t.wait_for_drive(t.decision)
			if i==0: await t.capture("falls-fit")
			t.pull(f.SLIDER,f.stop(plan[2]))
		assert(F.index(s)==i+1 and not F.send(s,plan[2]),str([i,s.fleet.falls,f.note]))
		assert((s.fleet.falls.queue if s.fleet.falls.queue else s.fleet.falls.live)==plan)
		if i==1: continuity(s)
		if fast and F.can_prime(s):
			var live: Array = s.fleet.falls.live
			var side := int(F.RATIOS[live[1]]>F.RATIOS[live[0]])
			var load_before := F.load_at(s)
			if linking and linked>0 and s.East.surplus(s)>=F.LINK_COST:
				await trace_pressure(t,v,s,side,linked==1)
				linked += 1
			elif not checked_empty and s.East.surplus(s)<F.LINK_COST:
				checked_empty = true
				var before := F.reward(s)
				var a: Vector2 = f.outlet(g,side)
				var b: Vector2 = f.outlet(g,1-side)
				t.click(f.head(g),true,false)
				t.move_to(a)
				t.move_to(b)
				await t.capture("short")
				t.click(b,false,false)
				assert(F.can_prime(s) and F.reward(s)==before)
				t.click(f.head(g),true,false)
				t.move_to(a)
				t.move_to(b)
				t.move_to(a)
				t.click(a,false,false)
				assert(F.reward(s)==before-F.PRIME_COST and s.fleet.falls.primed[F.site(s)]==side)
			else:
				t.pull(f.head(g),f.outlet(g,side))
			assert(not F.can_prime(s) and F.load_at(s)<load_before)
			if linking and F.link_source(s)>=0:
				await link_pumps(t,v,s,side,linked==0)
				linked += 1
		for step in 200:
			if not s.fleet.falls.queue: break
			if F.can_bypass(s): await unload(t,v,s)
			t.wait_for_drive(.5)
		if g.flight and g.flight.is_running(): t.settle()
		assert(F.count(s)==i and F.active(s))
		t.wait_for_drive(.05)
		motion(t,v,s)
		assert(not F.can_bypass(s) and not F.bypass(s,i,0))
		assert(f.hoists.all(func(lift): return lift.mount.visible==(plan[2]>=6)))
		if i==3:
			t.key(KEY_F1)
			await t.capture("falls-help")
			t.check_controls("Twinfalls   [Enter]")
			t.key(KEY_F1)
			await inspect(t,v,s,OS.get_environment("FALLS_FRAMES"))
		if i in [3,44,91]: await t.capture("falls-%d"%i)
		if i%20==19: print("Basins ",i+1," at ",t.elapsed-start)
	for step in 200:
		if not F.active(s): break
		if F.can_bypass(s): await unload(t,v,s)
		t.wait_for_drive(.5)
	assert(F.count(s)==F.SIZE and not F.fit(s,0,1) and not F.send(s,4))
	if linking:
		assert(checked_order and linked>0 and linked==mini(budget/F.LINK_COST,F.LOCKS-F.LOCKS/F.ROW))
	assert(s.East.surplus(s)==budget-linked*F.LINK_COST)
	print("Links ",linked," | trade left ",s.East.surplus(s))
	print("Bypasses ",bypasses," | Recall ",recalls," | choices ",choices)
	assert(multiples>=27)
	if t.decision==1.:
		assert(bypasses>=50 and recalls>=100 and choices>=27 and garden)
		assert(t.gaps.all(func(gap): return gap[0]<33.) and t.elapsed-t.released<33.)
	else: assert(bypasses==0)

	var earned: int = -6*s.fleet.falls.primed.size()-F.BYPASS_COST*bypasses
	for i in F.SIZE:
		var job: Array = s.fleet.falls.log[i]
		earned += 5+2*job[2]
		assert(F.matches(s,i,job,job[2]))
		if i%5==4:
			var amount := F.target(s,i)
			assert(is_equal_approx(s.Canopy.flow(s,i/5),float(amount.x+amount.y)/job[2]))
	assert(F.reward(s)==earned)
	await t.capture("falls-restored")
	t.key(KEY_V)
	t.settle()
	await t.capture("falls-survey")
	if t.output:
		print("Twinfalls survey | ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)," draws | ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)," primitives")
	t.key(KEY_V)
	t.settle()
	assert(f.sites.all(func(bank): return not bank.wide))
	t.key(KEY_ESCAPE)
	t.settle()
	print("PASS: Twinfalls | %.2f seconds | %.2f cumulative | %d trade | %d alternatives"%[t.elapsed-start,t.crown+t.elapsed,F.reward(s),multiples])
