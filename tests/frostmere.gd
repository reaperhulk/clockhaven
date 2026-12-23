extends RefCounted
const F = preload("res://thaw.gd")
var train := preload("res://tests/silk.gd").new()
var pairs := []

func mesh(t):
	var b = t.map.ice
	var last = t.map.atlas.fixed.back()
	for g in b.chain:
		train.mesh(last,g,32,32)
		last = g
	train.mesh(last,b.wheels[F.GATE],32,32)
	if not pairs:
		for i in F.SIZE:
			for j in i:
				if F.adjacent(i,j): pairs.append([i,j])
	for pair in pairs: train.mesh(b.wheels[pair[0]],b.wheels[pair[1]],32,32)

func advance(t,dt: float):
	var b = t.map.ice
	var s = t.game.state
	var before := []
	var cold := []
	for i in F.SIZE:
		var w: Dictionary = b.works[i]
		before.append(w.joint.rotation.y-b.wheels[i].rotation.y)
		cold.append(w.joint.rotation.y)
	var order: Array = s.fleet.ice.order.duplicate()
	t.wait_for_drive(dt)
	mesh(t)
	for i in F.SIZE:
		var w: Dictionary = b.works[i]
		if i in order:
			assert(absf(angle_difference(before[i],w.joint.rotation.y-b.wheels[i].rotation.y))<.00002)
			assert(not w.ice.visible)
		elif i not in s.fleet.ice.order:
			assert(w.joint.rotation.y==cold[i] and w.ice.visible)

func continuity(s):
	var a = s.simulation_copy()
	var b = s.simulation_copy()
	var angle: float = s.Honey.travel(s)
	var u := F.fraction(s)
	a.couplings[4] = 0
	a.advance_offline(600.)
	assert(a.Honey.travel(a)==angle and F.fraction(a)==u)
	a = s.simulation_copy()
	if OS.get_environment("NORTH_SAVE_TEST")=="1":
		assert(s.save_game()==OK)
		a = s.get_script().new()
		a.restore(0.)
		assert(absf(F.fraction(a)-u)<.00001 and a.fleet.ice.cut==b.fleet.ice.cut)
		for key in ["source","next_source","queue","path","primed","steam","valve","sent","learned"]:
			assert(a.fleet.ice.get(key)==b.fleet.ice.get(key))
	a.advance_offline(250.)
	for step in 1000: b.advance(.25)
	assert(not F.active(a) and a.fleet.ice.order==b.fleet.ice.order)
	assert(is_equal_approx(a.shafts[4],b.shafts[4]) and is_equal_approx(a.brass,b.brass))
	assert(absf(a.Honey.travel(a)-b.Honey.travel(b))<.00001)
	a.rewind()
	assert(not F.count(a) and not F.open(a))

func choose(s,fast: bool) -> Array:
	var path := []
	for k in 1+s.fleet.ice.links:
		var best := -1
		var cost := INF
		for j in F.SIZE:
			if not F.valid(s,path+[j]): continue
			if not fast: return [j]
			var value: float = F.thickness(j)+[0.,2.,3.][F.TYPES[j]]
			if value<cost:
				cost = value
				best = j
		if best<0: break
		path.append(best)
	return path

func tap(t,k: int):
	t.wait_for_drive(t.decision)
	var p: Vector2 = t.map.ice.button(k).get_center()
	t.pull(p,p)

var supplied := [0,0,0]
var queued := 0
var automatic := 0

func feed_route(t):
	var b = t.map.ice
	var game = t.game
	var s = game.state
	var f: Dictionary = s.fleet.ice
	advance(t,t.decision)
	var start := -1
	var donor := -1
	var best := INF
	for j in F.SIZE:
		if not F.valid(s,[j]): continue
		if start<0: start = j
		for i in f.order:
			if not F.feeds(s,i,j): continue
			var value: float = 10*supplied[F.TYPES[i]]+F.thickness(j)
			if value<best:
				best = value
				donor = i
				start = j
	assert(start>=0)
	var route := [start]
	for j in F.SIZE:
		if F.valid(s,[start,j],donor):
			route.append(j)
			break
	var p: Vector2 = b.point(game,start)
	if donor>=0:
		var src: Vector2 = b.point(game,donor)
		assert(F.available(s,donor) and not F.launch(s,route,start))
		if not supplied.max():
			var before: Array = f.path.duplicate()
			t.click(src,true,false)
			t.move_to(p)
			assert(b.path==[start])
			t.move_to(src)
			assert(b.path.is_empty())
			t.click(src,false,false)
			assert(f.path==before and not f.queue)
		t.click(src,true,false)
		assert(b.held==8 and b.source==donor)
		supplied[F.TYPES[donor]] += 1
	else: t.click(p,true,false)
	for i in route:
		p = b.point(game,i)
		t.move_to(p)
		advance(t,.4)
	assert(b.path==route)
	if not F.count(s): await t.capture("gate")
	if donor>=0 and supplied[F.TYPES[donor]]==1:
		await t.capture("supply-"+str(F.TYPES[donor]))
	var predicted := F.budget(s,route,donor)
	var plain := F.budget(s,route,-1)
	match F.kind(donor):
		0: assert(is_equal_approx(predicted.x,.86*plain.x) and predicted.y==plain.y)
		1: assert(is_equal_approx(predicted.y,.82*plain.y) and predicted.x==plain.x)
		2: assert(predicted.x<plain.x and predicted.y==plain.y)
	var active := F.active(s)
	var at: float = s.Honey.travel(s)
	t.click(p,false,false)
	assert(is_equal_approx(s.Honey.travel(s),at))
	if active:
		assert(f.queue==route and f.next_source==donor)
		queued += 1
	else: assert(f.path==route and f.source==donor)
	var check = s.simulation_copy()
	var h: Dictionary = check.fleet.hive
	var tick: float = h.start
	if active:
		for step in 1000:
			if check.fleet.ice.path==route: break
			assert(F.active(check))
			check.advance(.25)
		assert(check.fleet.ice.path==route)
		tick = h.start
	var peak := 0.
	for k in 1200:
		if not F.active(check): break
		peak = maxf(peak,F.torque(check))
		check.advance(.25)
	assert(not F.active(check))
	assert(absf((h.stop-tick)/TAU-predicted.x)<.0001,str([route,h.stop,tick,predicted]))
	assert(is_equal_approx(peak,predicted.y))

var valve := "--steam-valve" in OS.get_cmdline_user_args()
var recovery := valve or "--steam-recovery" in OS.get_cmdline_user_args()
var recovered := []
var routed := []

# Measure just the selected site's turns, excluding idle shaft travel.
func measured(s,target: int) -> float:
	var run = s.simulation_copy()
	var f: Dictionary = run.fleet.ice
	var h: Dictionary = run.fleet.hive
	var lane: Array = f.path.slice(f.index)+f.queue
	run.advance_offline(360.)
	assert(not F.active(run))
	if target in lane:
		var previous: int = lane[lane.find(target)-1]
		return (f.axes[target]-f.axes[previous])/TAU
	assert(F.launch(run,[target]))
	var start: float = h.start
	run.advance_offline(180.)
	return (f.axes[target]-start)/TAU

func recover(t):
	var game = t.game
	var s = game.state
	var f: Dictionary = s.fleet.ice
	var b = t.map.ice
	var origin := F.current(s)
	var target := -1
	for i in F.SIZE:
		if not F.can_prime(s,origin,i): continue
		if target<0 or F.thickness(i)>F.thickness(target): target = i
		if i in f.queue:
			target = i
			break
	if target<0: return
	var src: Vector2 = b.point(game,origin)
	var gain := F.saving(s,target)
	assert(gain>=0. and not f.has("sent"))
	var baseline := measured(s,target)
	var dst: Vector2 = b.point(game,target)
	var before := F.turns(s,target,0)
	var job: Array = f.queue.duplicate()
	if not recovered:
		assert(not F.prime(s,origin,-1) and not F.prime(s,origin,origin))
		t.pull(src,Vector2(766,289))
		assert(F.can_prime(s,origin,target))
		continuity(s)
		await t.capture("steam-offer")
	t.click(src,true,false)
	assert(b.held==16)
	advance(t,.4)
	t.move_to(dst)
	if F.current(s)!=origin:
		t.click(dst,false,false)
		assert(target not in f.get("primed",{}))
		return
	if not recovered: await t.capture("steam-pull")
	if origin==17: await t.capture("compare-steam")
	if f.queue and target==f.queue.front(): await t.capture("steam-queue")
	var stop: float = s.fleet.hive.stop
	var at: float = s.Honey.travel(s)
	t.click(dst,false,false)
	assert(not F.prime(s,origin,target) and not f.get("steam",false))
	assert(absf(baseline-measured(s,target)-gain)<.0001)
	assert(f.valve==(valve and not recovered.is_empty()))
	assert(f.queue==job and stop==s.fleet.hive.stop and s.Honey.travel(s)==at)
	assert(is_equal_approx(F.turns(s,target,0),.75*before))
	assert(F.warmth(f,target,at)==0. and is_equal_approx(F.warmth(f,target,stop),.25))
	if not recovered:
		continuity(s)
		var parked = s.simulation_copy()
		parked.couplings[4] = 0
		parked.advance_offline(60.)
		assert(F.warmth(parked.fleet.ice,target,parked.Honey.travel(parked))==0.)
		var idle = s.simulation_copy()
		idle.advance_offline(250.)
		assert(not F.active(idle) and target in idle.fleet.ice.primed)
		assert(not F.prime(idle,origin,target))
	if job==[target]:
		# Cancelling Q1 changes only the route. The bearing keeps its heat.
		var source: int = f.next_source
		t.pull(dst,dst)
		assert(not f.queue and target in f.primed)
		t.pull(b.point(game,source),dst)
		assert(f.queue==job and f.next_source==source and target in f.primed)
		continuity(s)
	recovered.append(target)
	print("Steam | %.1f | %d → %d | queue %s | %.2f turns"%[t.elapsed,origin,target,job,gain])
	advance(t,.25)
	if recovered.size()==1:
		var u: float = b.works[target].amount
		assert(u>0. and u<F.PREHEAT)
		await t.capture("steam-sent")
		if valve:
			advance(t,t.decision)
			var button: Vector2 = b.VALVE.get_center()
			t.pull(button,button)
			assert(f.valve)
			t.pull(button,button)
			assert(not f.valve)
			t.pull(button,button)
			assert(f.valve)
			continuity(s)

func restore(t):
	var s = t.game.state
	var f: Dictionary = s.fleet.ice
	var saved := false
	var ready := false
	var prior := ""
	var log_heat := "--heat-log" in OS.get_cmdline_user_args()
	for frame in 3000:
		if log_heat:
			var label := "site %d | source %d | split %s | queue %s"%[F.current(s),f.get("source",-1),f.get("cut",false),f.queue]
			if prior!=label:
				print("Heat | %.1f | %s | last input %.1f | route %s"%[t.elapsed,label,t.released,f.path])
				prior = label
		if F.count(s)==F.SIZE: break
		if not F.active(s):
			await feed_route(t)
			continue
		var id := F.current(s)
		if F.kind(f.source)==2:
			if not saved:
				var restored = s.simulation_copy()
				var at: float = restored.Honey.travel(restored)
				if OS.get_environment("NORTH_SAVE_TEST")=="1":
					assert(s.save_game()==OK)
					restored.restore(0.)
					assert(restored.fleet.ice.source==f.source)
				var stopped = restored.simulation_copy()
				stopped.couplings[4] = 0
				stopped.advance_offline(120.)
				assert(stopped.Honey.travel(stopped)==at and not stopped.fleet.ice.cut)
				var early = restored.simulation_copy()
				for step in 500:
					if F.can_cut(early): break
					early.advance(.1)
				F.auto_split(early)
				assert(F.split(early,id) and is_inf(F.seam(early)) and not early.fleet.ice.get("steam",false))
				var live = restored.simulation_copy()
				for step in 1200: live.advance(.25)
				restored.advance_offline(300.)
				assert(live.fleet.ice.order==restored.fleet.ice.order)
				assert(live.fleet.ice.cuts==restored.fleet.ice.cuts)
				assert(is_equal_approx(live.shafts[4],restored.shafts[4]))
				assert(restored.fleet.ice.cuts>f.cuts)
				saved = true
				await t.capture("bath")
			if not f.cut:
				advance(t,.5)
				if F.can_cut(s) and automatic==0 and not t.has_meta("bath_window"):
					t.set_meta("bath_window",true)
					await t.capture("early-split")
				if f.cut:
					assert(is_equal_approx(f.base,F.threshold(f.built[2])))
					automatic += 1
					if f.has("sent"):
						assert(f.valve and not f.has("steam") and f.sent in f.primed)
						routed.append(f.sent)
						print("Valve | %.1f | %d → %d"%[t.elapsed,id,f.sent])
						if routed.size()==1:
							continuity(s)
							await t.capture("valve")
				continue
		elif F.can_cut(s):
			advance(t,t.decision)
			if F.current(s)==id and F.can_cut(s):
				var b = t.map.ice
				t.pull(b.point(t.game,id),b.fracture(t.game,id))
				assert(f.cut)
			continue
		if f.cut and not f.queue and F.count(s)+f.path.size()-f.index<F.SIZE and (not ready or F.kind(f.source)==2):
			await feed_route(t)
			if f.queue and not ready:
				continuity(s)
				ready = true
		if recovery and f.get("steam",false) and t.elapsed-t.released>=t.decision:
			await recover(t)
		advance(t,.5)
	assert(not F.toggle_valve(s))
	print("Sources ",supplied," queued ",queued," automatic ",automatic)
	assert(ready and saved and supplied==[6,4,5] and automatic==9 and queued==6)
	assert(F.count(s)==F.SIZE and f.cuts==30 and f.runs==16)
	assert(t.gaps.all(func(gap): return gap[0]<60.))

func play(t):
	var b = t.map.ice
	var game = t.game
	var s = game.state
	var links := recovery or "--heat" in OS.get_cmdline_user_args()
	var fast: bool = t.decision==1.
	var start: float = t.elapsed
	if fast:
		t.key(KEY_J)
		t.settle()
		t.wait_for_drive(1.8)
	else:
		t.visit(t.map.lathe.MAP.get_center())
		t.visit(t.map.garden.LINK.get_center())
		t.visit(t.map.hive.LINK.get_center())
		t.visit(t.map.arcade.LINK.get_center())
		t.visit(t.map.atlas.LINK.get_center())
		t.visit(b.LINK.get_center())
	assert(b.inside and F.open(s) and not F.toggle_valve(s))
	assert(not F.launch(s,[]) and not F.launch(s,[2]) and not F.launch(s,[1,1]) and not F.launch(s,[1,5]))
	for i in F.SIZE:
		var target: Vector2 = b.fracture(game,i)
		assert(Rect2(34,124,714,540).has_point(target),str([i,target]))
		for j in F.SIZE:
			if i!=j: assert(target.distance_to(b.point(game,j))>52,str([i,j,target]))
	await t.capture("frost")
	t.key(KEY_F1)
	await t.capture("frost-help")
	t.key(KEY_ESCAPE)
	var f: Dictionary = s.fleet.ice
	if links:
		t.move_to(b.button(3).get_center())
		await t.capture("key-preview")
		await restore(t)
	elif fast:
		tap(t,1)
		assert(f.links==2 and F.spare(s)==0 and not F.key(s,1,1))
	else:
		tap(t,0)
		assert(f.links==0)
	var checked := false
	var staged := false
	var first := true
	var midway := false
	for turn in F.SIZE:
		if F.count(s)==F.SIZE: break
		if fast and F.count(s)>=9 and f.links==2:
			tap(t,0)
			tap(t,3)
			assert(f.lining==2 and f.links==1)
		t.wait_for_drive(t.decision)
		var order := choose(s,fast)
		assert(order)
		var p: Vector2 = b.point(game,order[0])
		t.click(p,true,false)
		for i in order:
			p = b.point(game,i)
			t.move_to(p)
			advance(t,.4)
		assert(b.path==order,str([b.path,order]))
		if first and fast:
			t.move_to(b.point(game,order[-2]))
			assert(b.path==order.slice(0,-1))
			t.move_to(p)
			await t.capture("heat-route")
		first = false
		var at: float = s.Honey.travel(s)
		t.click(p,false,false)
		assert(F.active(s) and f.path==order and absf(s.Honey.travel(s)-at)<.00001)
		assert(not F.key(s,0,-1) and not F.split(s,order[0]))
		for j in 600:
			if not F.active(s): break
			if (fast or t.fieldwork) and F.can_cut(s):
				var id := F.current(s)
				advance(t,t.decision)
				if id!=F.current(s) or not F.can_cut(s): continue
				var u := F.fraction(s)
				var load := F.torque(s)
				var src: Vector2 = b.point(game,id)
				var dst: Vector2 = b.fracture(game,id)
				t.click(src,true,false)
				t.move_to(src.lerp(dst,.5))
				if f.cuts==14: await t.capture("seam")
				t.click(dst,false,false)
				assert(is_equal_approx(u,F.fraction(s)) and F.torque(s)<load and not F.split(s,id))
				if fast and not staged and F.count(s)>=4:
					var route := choose(s,true)
					var q: Vector2 = b.point(game,route[0])
					t.pull(q,q)
					assert(f.queue==[route[0]])
					t.pull(q,q)
					assert(f.queue.is_empty())
					t.click(q,true,false)
					for cell in route:
						q = b.point(game,cell)
						t.move_to(q)
						advance(t,.4)
					t.click(q,false,false)
					assert(f.queue==route and not F.launch(s,route))
					staged = true
					await t.capture("next-route")
				if fast and not checked and F.count(s)>=4:
					continuity(s)
					checked = true
			advance(t,.5)
		assert(not F.active(s))
		print("Frostmere ",F.count(s)," | ",snappedf(t.elapsed-start,.01))
		if F.count(s)>=14 and not midway:
			midway = true
			t.key(KEY_V)
			t.settle()
			await t.capture("thaw")
			t.key(KEY_V)
			t.settle()
	assert(F.count(s)==F.SIZE and not F.launch(s,[1]) and not F.key(s,1,-1))
	if fast: assert(staged and checked and f.cuts==30)
	var finish: float = t.elapsed
	if t.fieldwork: assert(f.cuts>0)
	if recovery:
		print("Recovered ",recovered)
		assert(not f.has("primed") and not f.has("steam"))
		print("Valve targets ",routed)
		assert(F.single(F.GATE,{})==-1 and F.single(F.GATE,F.blocked(f))==-1)
		if valve:
			assert(recovered==[13,23,19,25,26] and routed==[22,18] and f.valve)
			assert(absf(finish-start-704.55)<5.)
			assert(t.gaps.all(func(gap): return gap[0]<50.))
		else:
			assert(recovered==[13,23,22,19,25,26] and not routed and not f.valve)
			assert(absf(finish-start-712.2)<5.)
			assert(t.gaps.all(func(gap): return gap[0]<30.))
	elif links: assert(absf(finish-start-748.8)<5.)
	else: assert(absf(finish-start-(694.8 if fast else (813.4 if t.fieldwork else 1219.3)))<15.)
	var low: float = s.North.trade(s)
	var index: float = s.Honey.travel(s)
	tap(t,6)
	assert(not s.Honey.shifting(s) and s.North.trade(s)>low)
	assert(s.Honey.travel(s)>index)
	advance(t,.32)
	tap(t,7)
	assert(s.Honey.shifting(s) and s.Honey.gear(s)==0)
	var old: float = s.Honey.travel(s)
	advance(t,.28)
	assert(s.Honey.travel(s)>old)
	t.key(KEY_V)
	t.settle()
	await t.capture("valley")
	if t.output: print("Frostmere | %d draw calls | %d primitives"%[RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	t.key(KEY_ESCAPE)
	t.settle()
	print("PASS: Frostmere | %.2f seconds | %.2f cumulative | %d routes | %d cuts | %d contacts"%[finish-start,t.crown+finish,f.runs,f.cuts,pairs.size()+4])
