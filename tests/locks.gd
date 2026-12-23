extends RefCounted
const L = preload("res://locks.gd")
var train := preload("res://tests/silk.gd").new()

func check(t):
	var b = t.map.ice
	var y = b.yard
	var s = t.game.state
	var mask: int = s.fleet.ice.get("valves",0)
	if L.active(s) and s.fleet.ice.raising.has("cam"): mask |= 1<<s.fleet.ice.raising.cam
	for i in y.collars.size():
		var cap: MeshInstance3D = y.collars[i]
		assert(cap.visible==bool(mask&(1<<i)))
		if cap.visible:
			assert(cap.global_transform==b.works[i].joint.global_transform)
			assert(cap.get_aabb().position.y>.26 and cap.get_aabb().size.x<1.)
	for k in 3:
		var lit: bool = L.primed(s)==k or (L.active(s) and s.fleet.ice.raising.gate==k and s.fleet.ice.raising.has("primed"))
		assert(y.fanlights[k].visible==lit)
		train.mesh(b.wheels[27+k],y.gears[k],32,32)
		if k: train.mesh(y.gears[k-1],y.gears[k],32,32)
		assert(is_equal_approx(y.gates[k].position.y,1.84+.62*(L.levels(s)[k]+L.progress(s,k))))

func continuity(s):
	var a = s.simulation_copy()
	var b = s.simulation_copy()
	var g: int = s.fleet.ice.raising.gate
	var start := L.progress(s,g)
	a.couplings[4] = 0
	a.advance_offline(90.)
	assert(is_equal_approx(start,L.progress(a,g)))
	a = s.simulation_copy()
	if OS.get_environment("NORTH_SAVE_TEST")=="1":
		assert(s.save_game()==OK)
		a = s.get_script().new()
		a.restore(0.)
		assert(is_equal_approx(start,L.progress(a,g)))
		assert(a.fleet.ice.raising.get("cam_queue",[])==s.fleet.ice.raising.get("cam_queue",[]))
	a.advance_offline(240.)
	for j in 960: b.advance(.25)
	assert(not L.active(a) and L.levels(a)==L.levels(b))
	assert(a.fleet.ice.get("valves",0)==b.fleet.ice.get("valves",0))
	assert(is_equal_approx(a.brass,b.brass) and is_equal_approx(a.shafts[4],b.shafts[4]))
	a.rewind()
	assert(not L.open(a) and not L.count(a))

func cam_check(t,route: Array):
	var s = t.game.state
	var b = t.map.ice
	var f: Dictionary = s.fleet.ice
	var h: Dictionary = s.fleet.hive
	var start: Vector2 = b.point(t.game,route[0])
	var site: int = route[1]
	var dest: Vector2 = b.point(t.game,site)
	var stop: float = h.stop
	var shaft: float = h.travel
	assert(L.socket(s)==site)
	# Skip the first socket entirely. A straight drag may cross it.
	t.click(start,true,false)
	t.click(b.point(t.game,route[2]),false,false)
	assert(not f.raising.has("cam") and f.raising.trip==stop)
	t.click(start,true,false)
	t.move_to(dest)
	assert(b.held==13 and b.yard.on_socket(b,t.game,t.map.pointer))
	assert(not b.yard.on_socket(b,t.game,start))
	await t.capture("cam-aim")
	t.click(dest,false,false)
	assert(f.raising.cam==site and L.socket(s)==-1 and not L.set_cam(s,site))
	assert(h.travel==shaft and h.stop==stop and f.raising.trip<stop)
	var trip: float = f.raising.trip
	check(t)
	await t.capture("cam-set")
	continuity(s)
	var copy = s.simulation_copy()
	var gear: int = s.Honey.gear(s)
	assert(copy.Honey.shift(copy,(gear+1)%3))
	assert(copy.fleet.ice.raising.trip==trip)
	copy.advance_offline(240.)
	assert(copy.fleet.ice.valves&(1<<site))
	t.pull(dest,dest)
	assert(L.socket(s)==site and f.raising.trip==stop and h.stop==stop)
	assert(not f.get("valves",0) and not L.recall(s,site))
	# A late drop cannot move a shaft stop behind the current angle.
	var late = s.simulation_copy()
	late.shafts[4] += (trip-shaft)*2./s.Honey.ratio(gear)
	assert(L.valve(late)==site and L.set_cam(late,site))
	assert(late.fleet.ice.raising.hits==1 and late.fleet.ice.raising.trip>late.Honey.travel(late))
	assert(not L.set_cam(late,site))
	# A previously trained valve must trip before the new cam.
	var sequence = s.simulation_copy()
	sequence.fleet.ice.valves = 1<<site
	L.plan_trip(sequence)
	assert(L.set_cam(sequence,route[2]) and sequence.fleet.ice.raising.trip==trip)
	sequence.advance_offline(240.)
	var mask := 0
	for i in route.slice(1): mask |= 1<<i
	assert(sequence.fleet.ice.valves==mask)
	# Passive seating earns the same collars, only at the lift stop.
	var idle = s.simulation_copy()
	var start_shaft: float = idle.shafts[4]
	idle.couplings[4] = 0
	idle.advance_offline(200.)
	assert(not idle.fleet.ice.get("valves",0) and idle.shafts[4]==start_shaft)
	idle.couplings[4] = s.couplings[4]
	idle.advance_offline(240.)
	assert(idle.fleet.ice.valves==mask and L.levels(idle)==L.levels(sequence))

var forecasts := []
var picks := [0,0]
var shown := [false,false]
var guided := "--lock-guide" in OS.get_cmdline_user_args()

func verify_times(s,times: Vector3):
	var j := L.pressure(s)
	var path: Array = s.fleet.ice.raising.path
	for i in 3:
		var copy = s.simulation_copy()
		if i!=2: assert(L.divert(copy,path[j],path[j+2*i-1]))
		assert(is_finite(times[i]) and times[i]>.01)
		copy.advance_offline(times[i]-.01)
		assert(L.count(copy)==L.count(s))
		copy.advance_offline(.02)
		assert(L.count(copy)==L.count(s)+1)

func pressure(t,k: int):
	var b = t.map.ice
	var s = t.game.state
	var f: Dictionary = s.fleet.ice
	var h: Dictionary = s.fleet.hive
	var j := L.pressure(s)
	var gate: int = f.raising.gate
	var route: Array = f.raising.path
	var step := 1 if k%2 else -1
	if guided:
		var started := Time.get_ticks_usec()
		b.yard.compare(s)
		forecasts.append(Time.get_ticks_usec()-started)
		b.yard.finish_request()
		if b.yard.estimates==Vector3.ZERO:
			b.yard.compare(s)
			b.yard.finish_request()
		var times: Vector3 = b.yard.estimates
		verify_times(s,times)
		step = -1 if times.x<times.y else 1
		var index := int(step>0)
		if not shown[index] and absf(times.x-times.y)>.1:
			shown[index] = true
			await t.capture("prefer-"+("load" if step<0 else "turns"))
		picks[index] += 1
	var origin: Vector2 = b.point(t.game,route[j])
	var target: Vector2 = b.point(t.game,route[j+step])
	assert(not L.divert(s,route[j],route[j]))
	if guided and not k:
		var parked = s.simulation_copy()
		parked.couplings[4] = 0
		var yard = b.yard.get_script().new()
		yard.compare(s)
		yard.compare(parked)
		yard.finish_request()
		assert(yard.estimates==Vector3.ZERO or yard.estimates==Vector3.INF)
		yard.compare(parked)
		yard.finish_request()
		assert(yard.estimates==Vector3.INF)
		assert(L.submit(parked,0,L.solve(0,0,[],L.LIMIT[0])))
		parked.couplings[4] = s.couplings[4]
		yard.compare(parked)
		yard.finish_request()
		verify_times(parked,yard.estimates)
	if k==0:
		await t.capture("locks-charged")
		t.pull(origin,origin)
		assert(L.pressure(s)==j)
	t.click(origin,true,false)
	assert(b.held==14)
	t.move_to(target)
	assert(b.yard.aimed(b,t.game,j)==step)
	if k in [0,1]: await t.capture("locks-pressure%d"%k)
	var before := L.progress(s,gate)
	var pump: float = s.Honey.work(s)
	var shaft: float = s.Honey.travel(s)
	var remaining: float = h.stop-shaft
	t.click(target,false,false)
	assert(L.pressure(s)<0 and not L.divert(s,route[j],route[j+step]))
	assert(b.yard.boost_lift==L.count(s) and b.yard.boost_result.begins_with("Load" if step<0 else "Turns"))
	assert(is_equal_approx(before,L.progress(s,gate)) and is_equal_approx(shaft,s.Honey.travel(s)))
	assert(is_equal_approx(pump*(.75 if step<0 else 1.),s.Honey.work(s)))
	assert(is_equal_approx(remaining*(.85 if step>0 else 1.),h.stop-shaft))
	assert(f.raising.trip>shaft)
	if k in [0,1]:
		continuity(s)
		await t.capture("locks-assisted%d"%k)

var quotes := 0
var sequences := 0

func check_saving(s,site: int):
	var quote := L.sweep_saving(s,1)
	var actual := (stroke_end(s,[])-stroke_end(s,[site]))/TAU
	assert(quote>0. and absf(quote-actual)<.00001,str([site,quote,actual]))
	var earlier: bool = s.fleet.ice.raising.trip<s.fleet.hive.stop
	quotes += 1
	if earlier: sequences += 1

# Park a West draft while the first East lift moves. Operate the real cam,
# then check both ways back into the same route, including its next hint.
func switch_check(t,route: Array):
	var s = t.game.state
	var b = t.map.ice
	var y = b.yard
	var gate: Vector2 = y.button(0).get_center()
	var other := L.solve(0,0,[],L.LIMIT[0]).slice(0,3)
	t.pull(gate,gate)
	for i in other:
		var p: Vector2 = b.point(t.game,i)
		t.pull(p,p)
	t.pull(Vector2(1090,428),Vector2(1090,428))
	var hint: int = y.hint
	assert(y.planning and y.draft==other and hint>=0)
	await t.capture("locks-draft")
	t.pull(y.LIVE.get_center(),y.LIVE.get_center())
	assert(not y.planning and y.draft==other)
	await cam_check(t,route)
	t.pull(y.RESUME.get_center(),y.RESUME.get_center())
	assert(y.planning and y.draft==other and y.hint==hint)
	var active: Vector2 = y.button(2).get_center()
	t.pull(active,active)
	assert(not y.planning)
	t.pull(gate,gate)
	assert(y.planning and y.draft==other)
	var next: Vector2 = b.point(t.game,hint)
	t.pull(next,next)
	assert(y.draft==other+[hint])
	await t.capture("locks-resumed")
	t.pull(active,active)
	assert(not y.planning)

var sweeps := 0
var linked := 0

func stroke_end(s,line: Array) -> float:
	var trial = s.simulation_copy()
	if line: assert(L.program(trial,line))
	for i in 14:
		if trial.fleet.ice.raising.trip==trial.fleet.hive.stop: return trial.fleet.hive.stop
		trial.shafts[4] = trial.Honey.limit(trial)
		trial.Honey.finish(trial)
	assert(false)
	return INF

var predictions := 0

func check_sweep(s,path: Array):
	var dry := stroke_end(s,[])
	for n in range(1,path.size()+1):
		var actual := (dry-stroke_end(s,path.slice(0,n)))/TAU
		var quote := L.sweep_saving(s,n)
		assert(quote>0. and absf(quote-actual)<.00001,str([path,n,actual,quote]))
		predictions += 1

func slow_drag(t,path: Array):
	var g = t.game
	var original = g.state
	var s = original.simulation_copy()
	g.state = s
	var b = t.map.ice
	var h: Dictionary = s.fleet.hive
	var job: Dictionary = s.fleet.ice.raising
	t.click(b.point(g,job.path[0]),true,false)
	for i in path.slice(0,3): t.move_to(b.point(g,i))
	assert(b.yard.run==path.slice(0,3))
	# Hold through the first window and release while the second is live.
	s.shafts[4] += (h.stop-h.start)*1.35/(job.path.size()-1)/s.Honey.ratio(h.gear)
	b.yard.sync(b,t.map,s)
	assert(L.valve(s)==path[1] and b.yard.run==path.slice(1,3))
	check_sweep(s,path.slice(1))
	await t.capture("lock-late")
	t.click(b.point(g,path[2]),false,false)
	assert(job.hits==1 and job.cam==path[2] and s.fleet.ice.valves==1<<path[1])
	g.state = original
	b.yard.sync(b,t.map,original)
	g.save()

func sweep(t):
	var b = t.map.ice
	var game = t.game
	var s = game.state
	var f: Dictionary = s.fleet.ice
	var h: Dictionary = s.fleet.hive
	var path := L.outlets(s)
	var source: Vector2 = b.point(game,f.raising.path[0])
	check_sweep(s,path)
	if not sweeps:
		await t.capture("lock-offer")
		await slow_drag(t,path)
		assert(path.size()>=3 and not L.program(s,[path[0],path[2]]))
		t.click(source,true,false)
		for i in [0,1,0]: t.move_to(b.point(game,path[i]))
		assert(b.yard.run==[path[0]])
		t.click(source,false,false)
		assert(L.outlets(s)==path and not f.raising.has("cam"))
		var early = s.simulation_copy()
		var job: Dictionary = early.fleet.ice.raising
		var before: float = h.stop
		assert(L.program(early,path) and L.recall(early,path[0]))
		assert(not job.has("cam_queue") and job.trip==before)
		assert(L.program(early,path))
		assert(early.Honey.shift(early,(early.Honey.gear(early)+1)%3))
		early.shafts[4] = early.Honey.limit(early)
		early.Honey.finish(early)
		assert(job.cam==path[1] and job.hits==1 and L.recall(early,path[1]))
		assert(not job.has("linked") and is_equal_approx(job.saved,(before-early.fleet.hive.stop)/TAU))
		assert(L.outlets(early)==path.slice(1) and not L.program(early,path))
		assert(early.fleet.ice.valves==1<<path[0])
	t.click(source,true,false)
	assert(b.held==13)
	for k in path.size():
		t.wait_for_drive(.32)
		t.move_to(b.point(game,path[k]))
		assert(b.yard.run==path.slice(0,k+1))
		if sweeps==0 and k==1: await t.capture("lock-trace")
	if not sweeps: await t.capture("lock-release")
	var at: float = s.Honey.travel(s)
	var before := L.progress(s,f.raising.gate)
	var mask: int = f.get("valves",0)
	var immediate: bool = L.valve(s)==path[0]
	t.click(b.point(game,path.back()),false,false)
	assert(at==s.Honey.travel(s) and is_equal_approx(before,L.progress(s,f.raising.gate)))
	if immediate: mask |= 1<<path[0]
	assert(f.get("valves",0)==mask)
	if path.size()>int(immediate): assert(f.raising.cam==path[int(immediate)])
	assert(f.raising.get("cam_queue",[])==path.slice(1+int(immediate)))
	if not sweeps:
		await t.capture("lock-armed")
		continuity(s)
	sweeps += 1
	linked += path.size()

var sent := 0

func transfer(t,gate: int):
	var s = t.game.state
	var b = t.map.ice
	var job: Dictionary = s.fleet.ice.raising
	var bank := L.pressure(s)
	var source: int = job.path[bank]
	var start: Vector2 = b.point(t.game,source)
	var end: Vector2 = b.point(t.game,27+gate)
	assert(L.can_prime(s,gate) and not L.prime(s,source,job.gate))
	assert(not L.prime(s,-1,gate))
	var pump: float = s.Honey.work(s)
	var angle: float = s.Honey.travel(s)
	var stop: float = s.fleet.hive.stop
	if not sent:
		await t.capture("prime-offer")
		t.pull(start,Vector2(76,578))
		assert(L.pressure(s)==bank and L.primed(s)<0)
	t.click(start,true,false)
	assert(b.held==14)
	t.move_to(end)
	if not sent: await t.capture("prime-aim")
	t.click(end,false,false)
	assert(L.primed(s)==gate and not L.prime(s,source,gate))
	assert(s.Honey.work(s)==pump and s.Honey.travel(s)==angle and s.fleet.hive.stop==stop)
	assert(L.pressure(s)<0 and not L.divert(s,source,job.path[bank-1]))
	if not sent:
		b.yard.sync(b,t.map,s)
		check(t)
		await t.capture("prime-set")
		t.key(KEY_V)
		t.settle()
		await t.capture("prime-gate")
		t.key(KEY_V)
		t.settle()
		var copy = s.simulation_copy()
		var route := L.solve(gate,L.levels(s)[gate],[],L.LIMIT[L.levels(s)[gate]])
		# An intervening gate must not drain a different gate's reserve.
		var other = s.simulation_copy()
		var middle: int = 3-gate-job.gate
		assert(L.submit(other,middle,L.solve(middle,L.levels(other)[middle],[],L.LIMIT[L.levels(other)[middle]])))
		other.advance_offline(300.)
		assert(not L.active(other) and L.primed(other)==gate)
		assert(L.submit(other,gate,route) and L.primed(other)<0 and other.fleet.ice.raising.primed)
		assert(L.submit(copy,gate,route))
		if OS.get_environment("NORTH_SAVE_TEST")=="1":
			assert(copy.save_game()==OK)
			copy = s.get_script().new()
			copy.restore(0.)
			assert(copy.fleet.ice.waiting.gate==gate and L.primed(copy)==gate)
			t.game.save()
		for i in 300:
			if L.count(copy)>L.count(s): break
			copy.advance_offline(.5)
		assert(copy.fleet.ice.raising.primed and copy.fleet.ice.raising.assist==L.LOAD_FACTOR and L.primed(copy)<0)
		copy.advance_offline(300.)
		assert(L.count(copy)==L.count(s)+2 and not L.active(copy))
	sent += 1

var compared := 0
var peak_plan := 0

func check_plans(s,g: int,thread := false) -> Array:
	var start := Time.get_ticks_usec()
	var choices := L.plans(s,g,[])
	peak_plan = maxi(peak_plan,Time.get_ticks_usec()-start)
	var previous := 0.
	for item in choices:
		assert(item.turns>=previous)
		previous = item.turns
		var trial = s.simulation_copy()
		assert(L.submit(trial,g,item.path,thread))
		for k in 14:
			if not trial.fleet.ice.has("waiting"): break
			trial.shafts[4] = trial.Honey.limit(trial)
			trial.Honey.finish(trial)
		assert(trial.fleet.ice.raising.gate==g)
		assert(is_equal_approx(item.load,trial.Honey.work(trial)))
		if thread and item.fresh:
			assert(trial.fleet.ice.raising.has("cam"))
			assert(1+trial.fleet.ice.raising.get("cam_queue",[]).size()==item.fresh)
		else: assert(item.fresh==L.outlets(trial).size())
		var end := stroke_end(trial,[])
		var turns: float = (end-trial.Honey.travel(trial))/TAU
		assert(absf((item.linked if thread else item.turns)-turns)<.00001,str([turns,item]))
		compared += 1
	return choices

func play(t):
	var b = t.map.ice
	var y = b.yard
	var game = t.game
	var s = game.state
	var f: Dictionary = s.fleet.ice
	var fast: bool = t.decision==1.
	var hits := 0
	var boosts := 0
	var travelling := 0
	var hold := "--lock-hold" in OS.get_cmdline_user_args()
	var prime := "--lock-prime" in OS.get_cmdline_user_args()
	var thread := "--lock-thread" in OS.get_cmdline_user_args()
	var plans := thread or "--lock-plans" in OS.get_cmdline_user_args()
	var rotate := prime or "--lock-rotate" in OS.get_cmdline_user_args()
	var chain := not fast and (rotate or hold or guided or "--lock-chain" in OS.get_cmdline_user_args())
	var cams := chain or (not fast and "--lock-cams" in OS.get_cmdline_user_args())
	var start: float = t.elapsed
	t.key(KEY_J)
	t.settle()
	t.wait_for_drive(1.8)
	assert(b.inside and L.open(s) and not L.submit(s,1,[1,28]))
	await t.capture("locks")
	t.key(KEY_F1)
	await t.capture("locks-help")
	t.check_controls("North Locks")
	t.key(KEY_ESCAPE)
	for j in 18:
		var g: int = [1,0,2][j%3] if fast else 2-j/6
		if rotate:
			g = (j+2)%3
			if j==1: t.pull(Vector2(900,428),Vector2(900,428))
		var charged := L.primed(s)==g
		var n: int = L.levels(s)[g]
		var target: Vector2 = y.button(g).get_center()
		t.wait_for_drive(t.decision)
		t.pull(target,target)
		assert(y.selected==g and y.options==[L.SOURCE[g]],str([j,g,y.selected,y.options]))
		var route := []
		for length in range(6,L.LIMIT[n]+1):
			route = L.solve(g,n,[],length)
			if route: break
		assert(route)
		if chain and j in [0,6]: await t.capture("lock-gate%d"%g)
		if not j:
			t.pull(Vector2(1090,428),Vector2(1090,428))
			assert(y.hint==route[0])
			t.pull(b.point(game,route[0]),b.point(game,route[0]))
			t.pull(Vector2(900,428),Vector2(900,428))
			assert(y.draft.is_empty() and not y.plan)
		if plans:
			var choices := check_plans(s,g,thread)
			var show := Vector2(1090,428)
			t.pull(show,show)
			assert(y.plan.path==choices[0].path)
			route = y.plan.path
			if thread: linked += y.plan.fresh
			if j==5:
				await t.capture("pipe-short")
				for k in range(1,choices.size()+1):
					t.pull(show,show)
					assert(y.plan.path==choices[k%choices.size()].path)
					if k==choices.size()-1: await t.capture("pipe-other")
		for k in route.size():
			# On the first pipe, send the final straight run as one
			# release event. The intervening outlet still belongs to it.
			if thread and not j and k==route.size()-2:
				t.wait_for_drive(2.4)
				t.click(b.point(game,route.back()),false,false)
				break
			if plans: assert(y.hint==route[k])
			var p: Vector2 = b.point(game,route[k])
			assert(route[k] in y.options,str([j,k,y.options]))
			t.wait_for_drive(.45 if fast else 1.2)
			if fast or thread:
				if not k: t.click(p,true,false)
				else: t.move_to(p)
				if j==0 and k==1:
					t.move_to(b.point(game,route[0]))
					assert(y.draft==[route[0]])
					t.move_to(p)
				if k==route.size()-1: t.click(p,false,false)
			else: t.pull(p,p)
			if plans and j==5 and k==5: await t.capture("pipe-follow")
			if j==11 and k==4: await t.capture("pipeline")
			if charged and sent==1 and k==2: await t.capture("prime-plan")
		assert(L.active(s) and not y.draft and not L.submit(s,g,route))
		if plans and not thread: assert(not f.raising.has("cam"))
		if thread:
			assert(L.socket(s)<0)
			if j==0: await t.capture("pipe-cam")
		if plans and j in [0,6,12]:
			if j!=12: check_plans(s,g-1,thread)
			else: continuity(s)
		if charged:
			assert(f.raising.primed and L.primed(s)<0)
			assert(is_equal_approx(s.Honey.work(s),L.torque(s,g,route)*L.LOAD_FACTOR))
			if sent==1: await t.capture("prime-active")
		check(t)
		if not j and not thread:
			if cams: await switch_check(t,route)
			else: await cam_check(t,route)
		if fast and j in [1,7]:
			assert(f.has("waiting"))
			continuity(s)
			await t.capture("lockqueue")
		for k in 300:
			if not L.active(s) or (fast and not f.has("waiting") and j<17): break
			if not hold and (fast or cams or thread) and L.pressure(s)>0:
				if f.raising.has("cam"):
					assert((chain or thread) and f.raising.linked)
					if not travelling: await t.capture("lock-travel")
					travelling += 1
				if j<2: assert(not L.can_prime(s,j%3))
				if prime and j<17 and L.can_prime(s,j%3) and f.raising.hits+3>=f.raising.path.size()-1:
					await transfer(t,j%3)
				else: await pressure(t,boosts)
				boosts += 1
			if chain and L.socket(s)>=0:
				await sweep(t)
			elif cams and L.socket(s)>=0:
				var socket := L.socket(s)
				check_saving(s,socket)
				var source: Vector2 = b.point(game,f.raising.path[0])
				t.click(source,true,false)
				assert(b.held==13)
				t.wait_for_drive(.55)
				var dest: Vector2 = b.point(game,socket)
				t.move_to(dest)
				t.click(dest,false,false)
				if f.get("raising",{}).get("cam",-1)==socket or f.get("valves",0)&(1<<socket): hits += 1
			var valve := L.valve(s)
			if fast and valve>=0 and not (f.get("valves",0)&(1<<valve)):
				var gate: int = f.raising.gate
				var before := L.progress(s,gate)
				var load: float = s.Honey.torque(s)
				var p: Vector2 = b.point(game,valve)
				t.pull(p,p)
				assert(is_equal_approx(before,L.progress(s,gate)) and s.Honey.torque(s)<load)
				assert(not L.relieve(s,valve))
				hits += 1
			t.wait_for_drive(1.0)
			check(t)
		if cams and not j:
			assert(not y.planning and y.draft.size()==4 and y.options)
			await t.capture("locks-return")
		print("Lift ",j+1," | ",L.levels(s)," | ",snappedf(t.elapsed-start,.01))
		if j==11:
			t.key(KEY_V)
			t.settle()
			await t.capture("raising")
			t.key(KEY_V)
			t.settle()
	print("New valve inputs ",linked if chain or thread else hits," | automatic valves ",String.num_int64(f.valves,2).count("1")," | pressure ",boosts," | time ",t.elapsed-start)
	if chain:
		print("Lock forecasts | ",predictions," checked")
		assert(predictions>26)
		print("Lock sweeps ",sweeps," | travelling pressure ",travelling," | linked ",linked," | trained ",String.num_int64(f.valves,2).count("1"))
		assert(linked==26 and String.num_int64(f.valves,2).count("1")==26)
		if not rotate: assert(sweeps==10)
		if rotate:
			print("Gate transfers ",sent)
			assert(L.primed(s)<0 and sweeps==8 and boosts==(42 if prime else 41))
			assert(sent==(15 if prime else 0))
			assert(absf(t.elapsed-start-(739.32 if prime else 806.32))<5.)
			for gap in t.gaps: assert(gap[0]<20.)
		elif hold:
			assert(not boosts and absf(t.elapsed-start-952.32)<5.)
		elif guided:
			assert(travelling==8 and boosts==39 and absf(t.elapsed-start-860.32)<5.)
			assert(picks==[23,16])
			forecasts.sort()
			print("Pressure guide | ",picks," | p95 ",forecasts[int(forecasts.size()*.95)]," us | peak ",forecasts.back()," us")
		else: assert(travelling==8 and boosts==39 and absf(t.elapsed-start-866.32)<5.)
		if not hold and not rotate:
			for gap in t.gaps: assert(gap[0]<40.)
	elif cams:
		print("Lock cam savings | ",quotes," checked | ",sequences," after earlier trips")
		assert(quotes>=26 and sequences>0)
		assert(hits==26 and boosts==33 and absf(t.elapsed-start-891.3)<10.)
		for gap in t.gaps: assert(gap[0]<60.)
	else:
		assert(hits==(26 if fast else 0))
		if fast:
			assert(boosts==35 and absf(t.elapsed-start-530.5)<18.)
			for gap in t.gaps: assert(gap[0]<25.)
		elif plans:
			print("Pipe previews | ",compared," | peak ",peak_plan," us")
			assert(compared==58 and (boosts==37 if thread else boosts==0))
			if thread: assert(linked==26)
			assert(absf(t.elapsed-start-(869. if thread else 1045.))<5.)
			for gap in t.gaps: assert(gap[0]<(40. if thread else 90.))
		else:
			assert(absf(t.elapsed-start-1050.)<18. and boosts==0)
			for gap in t.gaps: assert(gap[0]<90.)
	assert(L.count(s)==18 and not L.active(s))
	assert(game.survey.goal(s,13,-1)[0]=="Open Gale Reach")
	t.key(KEY_V)
	t.settle()
	await t.capture("pass")
	t.pull(Vector2(505,321),Vector2(505,321))
	t.settle()
	assert(y.wide and b.side)
	await t.capture("valley-wide")
	t.key(KEY_ESCAPE)
	t.settle()
	print("PASS: North Locks | %.2f seconds | %.2f cumulative"%[t.elapsed-start,t.crown+t.elapsed])
