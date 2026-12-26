extends RefCounted
const S = preload("res://silk.gd")
const N = preload("res://north.gd")

# Clip scenery to the height of the new involute train. Only the
# wheel at the entrance should touch the existing train.
func clearance(game,m,source=null,radii := {}):
	var cut = preload("res://tests/glass.gd").new()
	var hub = source if source else game.north.sites[6].hub
	for wheel in m.fixed:
		var base: Vector3 = wheel.global_position
		var radius: float = radii.get(wheel,1.7)
		var extent := radius+.02
		var box := AABB(base-Vector3(extent,.13,extent),Vector3(2*extent,.31,2*extent))
		for part in game.find_children("*","MeshInstance3D",true,false):
			if not part.is_visible_in_tree() or not part.mesh: continue
			if hub.is_ancestor_of(part) or m.root.is_ancestor_of(part): continue
			var pose: Transform3D = part.global_transform
			if not box.intersects(pose*part.get_aabb()): continue
			pose.origin -= base
			var vs: PackedVector3Array = pose*part.mesh.get_faces()
			for k in range(0,vs.size(),3):
				var poly: Array = cut.cut([vs[k],vs[k+1],vs[k+2]],-.13,1.)
				poly = cut.cut(poly,.18,-1.)
				for j in poly.size():
					var a: Vector3 = poly[j-1]*Vector3(1,0,1)
					var b: Vector3 = poly[j]*Vector3(1,0,1)
					var depth := Geometry3D.get_closest_point_to_segment(Vector3.ZERO,a,b).length()
					assert(depth>radius,str([base,part.get_path(),depth,a,b]))

func mesh(a,b,driver: int,driven: int):
	var d: Vector3 = b.global_position-a.global_position
	assert(absf(d.length()-.05*(driver+driven))<.00002 and absf(d.y)<.00002)
	var beta := atan2(d.x,d.z)
	var phase: float = (beta-a.rotation.y)*driver+(beta+PI-b.rotation.y)*driven
	assert(absf(angle_difference(phase,PI))<.0002)

func check(t):
	var s = t.game.state
	var m = t.map.mill
	var head = t.map.sites[6].hub
	for g in m.fixed:
		mesh(head,g,32,32)
		head = g
	var job := S.current(s)
	if not job: return
	var travel: float = (s.shafts[4]-job.start)*N.direction_at(6)
	var rates := S.speed(job.parts)
	for i in 3:
		var teeth: int = S.TEETH[job.parts[i]-1]
		mesh(m.gears[2*i],m.gears[2*i+1],teeth,48-teeth)
		var gear = m.takeoffs[3*i]
		for j in [1,2]:
			var pin = m.takeoffs[3*i+j]
			mesh(gear,pin,16 if j==1 else 22,22 if j==1 else 16)
			gear = pin
		# The end of the feed faces into the moving surface, even
		# on a reversed spindle. Its height follows the live edge.
		var offset: Vector3 = m.guides[i].position-m.rolls[i].position
		var top: float = m.silks[i][1].position.y+.178*m.silks[i][1].scale.y
		assert(absf(offset.y+.025-top)<.0002)
		var tip: AABB = m.strands[i].get_aabb()
		var end := offset.x+(tip.position.x if offset.x>0 else tip.end.x)
		assert(absf(end)<.0001 and is_equal_approx(offset.z,.927))
		assert(offset.x*N.direction_at(6)*(-1 if i%2==0 else 1)<0.)
		for j in i:
			assert(absf(m.guides[i].position.x-m.guides[j].position.x)>.366)
		assert(m.weights[i].visible==(job.get("keeper",-1)==i))
		var expected: float = rates[i]*travel*(-1 if i%2==0 else 1)
		assert(absf(angle_difference(expected,m.rolls[i].rotation.y))<.0001)

func choices(s,n: int) -> Array:
	var options := []
	for first in [1,2,3]:
		for second in [1,2,3]:
			for third in [1,2,3]:
				var parts := [first,second,third]
				var rates := S.speed(parts)
				if S.fault(n,rates): continue
				var load := S.load_for(n,rates)
				var rpm := maxf(N.forecast(s,1,load).y,N.forecast(s,2,load).y)
				if rpm>0: options.append([60*S.turns(n,rates)/rpm,parts])
	options.sort_custom(func(a,b):return a[0]<b[0])
	return options

var laces := 0
var weights := 0
var flags := OS.get_cmdline_user_args()
var combined := "--silk-pull" in flags
var manual := combined or "--silk-lace" in flags
var pulls := 0
var draw := "--silk-draw" in flags
var guided := "--silk-guide" in flags
var cards := "--silk-cards" in flags
var threading := guided or cards or "--silk-thread" in flags
var queue := (threading and not guided) or "--silk-queue" in flags
var compare := queue or "--silk-gears" in flags

var early := "--silk-early" in flags
var catches := 0
var changes := 0

func thread_early(t):
	var g = t.game
	var s = g.state
	var m = t.map.mill
	var n := S.count(s)
	var job := S.current(s)
	var load: float = job.load
	var catch_at: float = job.start+TAU/S.speed(job.parts).max()
	assert(S.can_thread(s) and not S.can_lace(s))
	assert(not S.thread_running(s,n+1))
	m.pattern = n
	var start: Vector2 = m.eye(g,0)
	var end: Vector2 = m.eye(g,2)
	if n==0:
		t.click(start,true,false)
		t.move_to(end)
		t.click(Vector2.ZERO,false,false)
		assert(not job.has("anchor") and not job.laced and job.load==load)
	if "--silk-slow" in flags: t.wait_for_drive(t.decision)
	if n==7: await t.capture("early")
	t.click(start,true,false)
	assert(m.holding==5 and m.threaded==1)
	t.move_to(m.eye(g,1))
	if n==7: await t.capture("ready")
	if n==1:
		# Let the wrap finish with the pointer down. Releasing should
		# lace immediately, never schedule a catch behind the shaft.
		for step in 120:
			if S.can_lace(s): break
			t.wait_for_drive(.2)
		assert(S.can_lace(s))
	else:
		t.wait_for_drive(.45)
	t.move_to(end)
	assert(m.threaded==3)
	t.click(end,false,false)
	assert(not S.thread_running(s,n) and not S.can_thread(s))
	m.sync(t.map,s)
	for strand in m.strands: assert(strand.visible)
	if n==1 or s.shafts[4]>=catch_at:
		assert(job.laced and not job.has("anchor") and is_equal_approx(job.load,load*.4))
	else:
		assert(job.anchor==catch_at and job.load==load and not job.laced)
		if n==7: await t.capture("set")
		var copy = s.simulation_copy()
		if n==7 and OS.get_environment("NORTH_SAVE_TEST")=="1":
			assert(s.save_game()==OK)
			copy.silk.clear()
			copy.restore(0.)
			assert(S.current(copy).anchor==catch_at)
		var elapsed := 0.
		var speeds := S.speed(job.parts)
		var spindle := speeds.find(speeds.max())
		var origin: Vector2 = m.wrap_arc(g,spindle,(s.shafts[4]-job.start)/(catch_at-job.start))[0]
		while s.shafts[4]<catch_at-1e-8 and elapsed<40.:
			assert(job.load==load and not job.laced)
			var wrap: float = (s.shafts[4]-job.start)/(catch_at-job.start)
			var arc: PackedVector2Array = m.wrap_arc(g,spindle,wrap)
			assert(arc[0].distance_to(origin)<.01)
			assert(arc[-1].distance_to(g.screen_point(m.rolls[spindle].to_global(Vector3(0,2.75,1.075))))<.01)
			if n==7 and wrap>.65 and wrap<.71: await t.capture("rim")
			t.wait_for_drive(.2)
			elapsed += .2
		copy.advance_offline(elapsed)
		assert(job.laced and not job.has("anchor") and is_equal_approx(job.load,load*.4))
		assert(S.current(copy).laced and is_equal_approx(copy.shafts[4],s.shafts[4]))
		if n==7: await t.capture("catch")
		catches += 1
	laces += 1
	check(t)
	var offer := S.upshift_offer(s)
	if offer and not S.can_balance(s):
		t.wait_for_drive(t.decision)
		if S.count(s)!=n or S.can_balance(s) or not S.upshift_offer(s): return
		var angles: Array = m.rolls.map(func(reel): return reel.rotation.y)
		var before: float = s.silk_seconds()
		t.pull(m.keeper(s),m.clutch(g))
		m.sync(t.map,s)
		assert(job.shifted and s.silk_seconds()<before)
		for i in 3: assert(absf(angle_difference(angles[i],m.rolls[i].rotation.y))<.0001)
		check(t)
		changes += 1

func help_weave(t):
	var m = t.map.mill
	var s = t.game.state
	if (t.decision==1. or "--silk-weight" in flags) and S.can_balance(s):
		var index := S.count(s)
		if t.decision>1.:
			t.wait_for_drive(t.decision)
			if S.count(s)!=index: return
		var job := S.current(s)
		var rates := S.speed(job.parts)
		var reel := rates.find(rates.max())
		var before: float = job.load
		var point: Vector2 = m.keeper(s)
		var to: Vector2 = m.spool(t.game,reel)
		if not weights:
			t.pull(point,Vector2.ZERO)
			assert(job.load==before and not S.balance(s,index-1,reel))
			await t.capture("keeper")
		t.click(point,true,false)
		assert(m.holding==7)
		t.move_to(to)
		t.wait_for_drive(.65)
		if index==10: await t.capture("keeper-drag")
		t.click(to,false,false)
		m.sync(t.map,s)
		assert(m.weights[reel].visible)
		if index==10 and "--check-threads" in flags: await t.capture("balanced")
		assert(job.keeper==reel and not S.balance(s,index,reel))
		assert(is_equal_approx(before-job.load,.2*S.DRAG[index]*rates.max()))
		if index==6:
			var off = s.simulation_copy()
			assert(off.silk==s.silk and not S.can_balance(off))
			var copy = s.simulation_copy()
			off.advance_offline(60.)
			for tick in 240: copy.advance(.25)
			assert(S.count(off)==S.count(copy) and is_equal_approx(copy.shafts[4],off.shafts[4]))
		weights += 1
		if index==11: await t.capture("aurora-weave")
		return
	if (t.decision>1. and not threading and not manual) or not S.can_lace(s): return
	var n := S.count(s)
	if guided or manual:
		if n==7: await t.capture("guide")
		t.wait_for_drive(t.decision)
		if n!=S.count(s): return
		var live := S.current(s)
		var left := S.time_left(s,live,live.load)
		var rpm := N.forecast(s,s.couplings[4],live.load).y
		assert(is_equal_approx(left*rpm/60.,(live.finish-s.shafts[4])/TAU))
		assert(S.time_left(s,live,.4*live.load)<left)
	m.pattern = n
	if not laces:
		t.pull(m.eye(t.game,0),m.eye(t.game,0))
		assert(not s.silk[n].laced)
		if "--check-threads" in flags:
			var tension: float = s.silk[n].load
			t.click(m.eye(t.game,0),true,false)
			t.move_to(m.eye(t.game,2))
			assert(m.threaded==3)
			t.click(Vector2.ZERO,false,false)
			m.sync(t.map,s)
			assert(not s.silk[n].laced and s.silk[n].load==tension)
			for strand in m.strands: assert(not strand.visible)
	var anchor: Vector2 = m.eye(t.game,0)
	t.click(anchor,true,false)
	assert(m.holding==5 and m.threaded==1)
	for j in [1,2]:
		t.wait_for_drive(.35)
		if S.count(s)!=n:
			t.click(Vector2.ZERO,false,false)
			return
		assert(m.eye(t.game,0).distance_to(anchor)<.01)
		t.move_to(m.eye(t.game,j))
		assert(m.threaded==j+1 and not s.silk[n].laced)
		m.sync(t.map,s)
		for i in 3:
			assert(m.strands[i].visible==((i if n%2==0 else 2-i)<=j))
		if j==1 and laces==0: await t.capture("first-lace")
		if j==1 and laces==7: await t.capture("thread")
	var old: float = s.silk[n].load
	if combined and m.lace_choice:
		if n==7: await t.capture("choose7")
		var to: Vector2 = m.clutch(t.game)
		t.move_to(to)
		t.wait_for_drive(.35)
		m.sync(t.map,s)
		if n in [0,7]: await t.capture("pull%d"%n)
		var choice := S.lace_offer(s,n)
		assert(choice and not s.silk[n].laced and s.silk[n].load==old)
		var price: float = s.brass
		var shaft: float = s.shafts[4]
		var angles: Array = m.rolls.map(func(r):return r.rotation.y)
		var light = s.simulation_copy()
		assert(S.lace(light,n))
		check_finish(light,n,choice.now)
		t.click(to,false,false)
		m.sync(t.map,s)
		var job := S.current(s)
		assert(job.laced and job.shifted and job.parts[0]==choice.pair)
		assert(job.load==choice.load and s.brass==price and shaft==s.shafts[4])
		for i in 3: assert(absf(angle_difference(angles[i],m.rolls[i].rotation.y))<.0001)
		check_finish(s.simulation_copy(),n,choice.after)
		check(t)
		pulls += 1
	else:
		t.click(m.eye(t.game,2),false,false)
		assert(s.silk[n].laced and is_equal_approx(s.silk[n].load,.4*old) and not S.lace(s,n))
		m.sync(t.map,s)
	for strand in m.strands: assert(strand.visible)
	if not laces and "--check-threads" in flags: await t.capture("threaded")
	laces += 1

func check_finish(s,n: int,eta: float):
	s.advance_offline(eta-.01)
	assert(S.count(s)==n)
	s.advance_offline(.02)
	assert(S.count(s)==n+1)

func draw_order(t,n: int):
	var m = t.map.mill
	var s = t.game.state
	var price: float = s.brass
	var parts: Array = s.shuttle.duplicate()
	if n==0:
		t.pull(m.clutch(t.game),m.spool(t.game,2))
		assert(not s.silk and s.shuttle==parts)
		t.click(m.clutch(t.game),true,false)
		t.move_to(m.center(t.game,0))
		t.move_to(m.eye(t.game,0))
		t.click(Vector2.ZERO,false,false)
		assert(not s.silk and s.shuttle==parts and s.brass==price)
	t.click(m.clutch(t.game),true,false)
	assert(m.holding==4 and not m.seated)
	t.move_to(m.center(t.game,0))
	assert(m.seated and m.threaded==0)
	if n==0: await t.capture("through")
	t.move_to(m.eye(t.game,0))
	t.move_to(m.eye(t.game,2))
	assert(m.threaded==3 and s.silk.size()==n)
	if n==1: await t.capture("return")
	t.click(m.eye(t.game,2),false,false)
	var job: Dictionary = s.silk[n]
	var rates := S.speed(parts)
	assert(not job.laced and is_equal_approx(job.load,S.load_for(n,rates)))
	assert(is_equal_approx((job.anchor-job.start)*rates.max(),TAU))
	if not n:
		var probe = s.simulation_copy()
		var live: Dictionary = probe.silk[0]
		probe.shafts[4] = live.anchor-.001
		S.take_up(probe)
		assert(not live.laced)
		probe.shafts[4] = live.anchor
		S.take_up(probe)
		S.take_up(probe)
		assert(live.laced and is_equal_approx(live.load,job.load*.4))

func play(t):
	var game = t.game
	var s = game.state
	var m = t.map.mill
	var first: float = t.elapsed
	var prepared: bool = not s.shuttle.has(0)
	assert(S.open(s) and not t.map.detail)
	await t.capture("east")
	t.visit(m.mark(game).get_center())
	assert(m.inside)
	clearance(game,m)
	await t.capture("mill")
	t.key(KEY_F1)
	assert(game.controls_open)
	await t.capture("mill-help")
	t.check_controls("East silk mill")
	t.key(KEY_ESCAPE)
	if guided and not draw: await shift_cases(t)
	var parallel := 0
	var fast: bool = t.decision==1.
	for n in 12:
		for tick in 3000:
			if S.editable(s) and (fast or (queue and S.count(s)>0) or S.current(s).is_empty()): break
			t.wait_for_drive(.2)
			check(t)
			await help_weave(t)
		assert(S.editable(s),str([n,s.shafts[4],s.speed,s.couplings[4]]))
		for first_pair in [1,2,3]:
			var candidate := S.card(n,first_pair)
			var rates := S.speed(candidate)
			assert(candidate[0]==first_pair and not rates.has(0.))
			assert(S.fault(n,rates).is_empty()==(rates.max()<=2.))
		if guided and not n:
			var idle = s.simulation_copy()
			idle.couplings[4] = 0
			assert(S.comparison(idle,n).best==[0,0])
		var table := S.comparison(s,n)
		var options := choices(s,n)
		assert(options.size()>0)
		var parts: Array = options.front()[1]
		var fastest := INF
		for option in options:
			assert(S.card(n,option[1][0])==option[1])
			var rates := S.speed(option[1])
			var laced := S.threaded_time(s,n,rates,S.load_for(n,rates),option[0])
			assert(laced>0 and laced<option[0])
			assert(table.rows[option[1][0]].seconds==[option[0],laced])
			if (fast or guided) and laced<fastest:
				fastest = laced
				parts = option[1]
			assert(is_equal_approx(option[0],S.estimate(s,n,rates,S.load_for(n,rates))))
		assert(is_equal_approx(table.rows[table.best[0]].seconds[0],options.front()[0]))
		if guided:
			assert(is_equal_approx(table.rows[table.best[1]].seconds[1],fastest))
			parts = S.card(n,table.best[1])
		elif not fast and not compare:
			for option in options:
				if S.load_for(n,S.speed(option[1]))<S.load_for(n,S.speed(parts)): parts = option[1]
		var fitted: bool = n==0 and s.shuttle==parts
		if n==0 and not prepared:
			t.pull(m.tray(1).get_center(),Vector2(20,130))
			assert(s.shuttle==[0,0,0])
			t.pull(m.clutch(game),m.center(game,0))
			assert(s.silk.is_empty())
		for j in (0 if fitted else 3):
			t.wait_for_drive(t.decision)
			if cards and n and j==1:
				var start: Vector2 = m.center(game,0)
				var end: Vector2 = m.center(game,2)
				if n==1:
					t.pull(start,m.center(game,1))
					assert(s.shuttle==[parts[0],0,0])
				t.click(start,true,false)
				assert(m.holding==6)
				if n%2:
					t.move_to(m.center(game,1))
					assert(m.threaded==2)
					if n==7: await t.capture("card")
				t.wait_for_drive(.6)
				t.move_to(end)
				t.click(end,false,false)
				assert(s.shuttle==parts)
				break
			var a: Vector2 = m.tray(parts[j]).get_center()
			var b: Vector2 = m.center(game,j)
			assert(m.slot_at(game,b)==j)
			t.click(a,true,false)
			t.move_to(b)
			t.wait_for_drive(.4)
			if n==0 and j==2: await t.capture("pairing")
			t.click(b,false,false)
			assert(s.shuttle[j]==parts[j])
		t.wait_for_drive(t.decision)
		if n in [0,7,9,11]: await t.capture("drive%d"%n)
		var price: float = s.brass
		if draw: await draw_order(t,n)
		else: t.pull(m.clutch(game),m.center(game,0))
		assert(s.silk.size()==n+1,str([n,parts,s.shuttle,s.brass]))
		assert(is_equal_approx(s.brass,price-S.price(n)))
		if s.silk.size()-S.count(s)==2:
			assert(not S.set_pair(s,0,1) and s.silk[n].start==s.silk[n-1].finish)
			parallel += 1
		t.wait_for_drive(.3)
		if early: await thread_early(t)
		if guided and n==7: await t.capture("wrapping")
		if draw and n==0: await t.capture("anchoring")
		print(S.TITLES[n]," ",parts," | ",s.silk[n].load," Nm | ",snappedf(t.crown+t.elapsed,.1))
		check(t)
		if n==5:
			await t.capture("brocade")
			var off = s.simulation_copy()
			if OS.get_environment("NORTH_SAVE_TEST")=="1":
				assert(s.save_game()==OK)
				off.silk.clear()
				off.restore(0.)
				assert(off.silk.size()==6)
				if draw: assert(is_equal_approx(off.silk[5].anchor,s.silk[5].anchor))
			var copy = s.simulation_copy()
			var idle = s.simulation_copy()
			idle.couplings[4] = 0
			idle.advance_offline(300.)
			assert(idle.shafts[4]==s.shafts[4] and S.count(idle)==S.count(s))
			off.advance_offline(300.)
			for tick in 600: copy.advance(.5)
			assert(S.count(off)==6 and S.count(copy)==6)
			if draw: assert(off.silk[5].laced and copy.silk[5].laced)
			assert(is_equal_approx(copy.shafts[4],off.shafts[4]) and is_equal_approx(copy.brass,off.brass))
	for tick in 4000:
		if S.count(s)==12: break
		t.wait_for_drive(.2)
		check(t)
		await help_weave(t)
	assert(S.count(s)==12 and not S.engage(s))
	assert(parallel>=6 if fast or queue else parallel==0)
	if draw:
		for i in 12:
			var job: Dictionary = s.silk[i]
			assert(job.laced and not job.has("anchor"))
			var rates := S.speed(job.parts)
			var saved: float = .2*S.DRAG[i]*rates.max() if job.has("keeper") else 0.
			assert(is_equal_approx(job.load,.4*S.load_for(i,rates)-saved))
		laces = 12
		if "--silk-weight" in flags:
			assert(weights==6 and t.elapsed-t.released<50.)
			assert(t.gaps.all(func(gap): return gap[0]<50.))
	assert(laces>=7 if fast or threading or draw or manual or early else laces==0)
	if manual:
		print("Pulls ",pulls)
		if combined:
			assert(pulls==10 and absf(t.elapsed-first-547.7)<6.)
			assert(t.gaps.all(func(gap):return gap[0]<42.) and t.elapsed-t.released<42.)
		else:
			assert(pulls==0 and absf(t.elapsed-first-694.2)<6.)
		assert(laces==12 and weights==0 and parallel==0)
	if early:
		print("Early thread catches ",catches," | shifts ",changes)
		assert(laces==12 and changes==10 and catches==(4 if "--silk-slow" in flags else 11))
		if "--silk-weight" in flags:
			assert(weights==6 and t.elapsed-first<535.)
			assert(t.gaps.all(func(gap): return gap[0]<30.) and t.elapsed-t.released<30.)
			print("PASS: first-wrap threading")
	print("Threaded ",laces," | Weights ",weights)
	if guided and not draw:
		assert(laces==12 and weights==0 and parallel==0)
		assert(t.gaps.all(func(gap):return gap[0]<45.) and t.elapsed-t.released<45.)
		assert(absf(t.elapsed-first-539.6)<6.)
	if fast:
		assert(weights==6 and absf(t.elapsed-first-(299.7 if prepared else 303.9))<6.)
		assert(t.gaps.all(func(gap):return gap[0]<31.))
		assert(t.elapsed-t.released<31.)
	await t.capture("silk")
	var reset = s.simulation_copy()
	reset.rewind()
	assert(reset.silk.is_empty() and reset.shuttle==[0,0,0])
	t.key(KEY_ESCAPE)
	t.settle()
	print("PASS: silk mill | %d handoffs | %.2f seconds | %.2f cumulative"%[parallel,t.elapsed-first,t.crown+t.elapsed])

func queued_pull(t):
	var game = t.game
	var m = t.map.mill
	var original = game.state
	var s = original.simulation_copy()
	game.state = s
	for n in 2:
		s.shuttle.assign(S.card(n,n+1))
		assert(S.engage(s,n==1))
	for tick in 300:
		if S.can_lace(s): break
		s.advance(.1)
	m.sync(t.map,s)
	var job := S.current(s)
	var next: Dictionary = s.silk[1]
	var span := Vector2(next.anchor-next.start,next.finish-next.start)
	var saved: Array = s.silk.duplicate(true)
	assert(not S.lace_and_shift(s,0,2) and s.silk==saved)
	m.pattern = 0
	for attempt in 2:
		t.click(m.eye(game,0),true,false)
		t.move_to(m.eye(game,2))
		t.move_to(m.clutch(game))
		assert(m.lace_choice.get("pair",0)==3 and s.silk==saved,str([attempt,m.holding,m.pattern,m.threaded,S.lace_offer(s,0),s.silk]))
		if not attempt:
			t.click(Vector2.ZERO,false,false)
			assert(s.silk==saved)
		else:
			var trial = s.simulation_copy()
			assert(S.lace_and_shift(trial,0,3))
			var queued: Dictionary = trial.silk[1]
			assert(queued.start==trial.silk[0].finish and queued.start<job.finish)
			assert(span.is_equal_approx(Vector2(queued.anchor-queued.start,queued.finish-queued.start)))
			s.advance_offline(s.silk_seconds()+.01)
			m.sync(t.map,s)
			t.click(m.clutch(game),false,false)
			assert(S.count(s)==1 and not m.holding and not job.laced and next==saved[1])
	game.state = original
	m.sync(t.map,original)

func shift_cases(t):
	queued_pull(t)
	var game = t.game
	var m = t.map.mill
	var original = game.state
	var s = original.simulation_copy()
	game.state = s
	for n in 2:
		s.shuttle.assign(S.card(n,n+1))
		assert(S.engage(s,true))
	assert(not S.upshift_offer(s))
	var heavy = original.simulation_copy()
	heavy.governor = false
	heavy.couplings[4] = 2
	heavy.shuttle.assign(S.card(0,3))
	assert(S.engage(heavy))
	for tick in 60: heavy.advance(.05)
	var tip := S.drive_tip(heavy)
	assert(tip and tip.after.x>tip.before.x and tip.after.y>tip.before.y,str(tip))
	game.state = heavy
	m.sync(t.map,heavy)
	await t.capture("more-torque")
	t.key(KEY_1 if tip.shift==N.Shift.REDUCTION else KEY_X)
	assert(N.forecast(heavy,heavy.couplings[4]).is_equal_approx(tip.after))
	assert(not S.drive_tip(heavy))
	heavy.shift(true)
	# Under heavier tension the governor keeps Reduction on both drives.
	heavy.silk[0].load = 32.
	heavy.governor = true
	N.govern(heavy)
	var auto_tip := S.drive_tip(heavy)
	assert(auto_tip and auto_tip.shift==N.Shift.TORQUE,str([auto_tip,N.forecast(heavy,1),N.forecast(heavy,1,-1.,true),N.forecast(heavy,2,-1.,true)]))
	heavy.shift(false)
	N.govern(heavy)
	assert(N.forecast(heavy,heavy.couplings[4]).is_equal_approx(auto_tip.after))
	game.state = s
	for tick in 300:
		if S.current(s).laced: break
		s.advance(.1)
	m.sync(t.map,s)
	var job := S.current(s)
	var offer := S.upshift_offer(s)
	assert(offer and offer.pair==3,str([job,offer]))
	var from: Vector2 = m.keeper(s)
	var to: Vector2 = m.clutch(game)
	await t.capture("shift")
	t.pull(from,Vector2.ZERO)
	assert(job.parts[0]==1)
	t.click(from,true,false)
	assert(m.holding==9)
	t.move_to(to)
	s.advance(.6)
	m.sync(t.map,s)
	await t.capture("shift-drag")
	check(t)
	var next: Dictionary = s.silk[1]
	var angles: Array = m.rolls.map(func(r):return r.rotation.y)
	var before := Vector2(next.anchor-next.start,next.finish-next.start)
	var speed: float = s.speed
	var brass: float = s.brass
	var travel: float = s.shafts[4]-job.start
	var copy = s.simulation_copy()
	assert(not S.upshift(s,1,3) and not S.upshift(s,0,2))
	t.click(to,false,false)
	m.sync(t.map,s)
	check(t)
	assert(job.parts[0]==3 and not S.upshift_offer(s))
	assert(s.speed==speed and s.brass==brass and s.shafts==copy.shafts)
	assert(is_equal_approx(4*(s.shafts[4]-job.start),travel))
	assert(next.start==job.finish and before.is_equal_approx(Vector2(next.anchor-next.start,next.finish-next.start)))
	for i in 3: assert(absf(angle_difference(angles[i],m.rolls[i].rotation.y))<.0001)
	await t.capture("shifted")
	var off = s.simulation_copy()
	if OS.get_environment("NORTH_SAVE_TEST")=="1":
		assert(s.save_game()==OK)
		off.silk.clear()
		off.restore(0.)
		assert(off.silk[0].shifted and is_equal_approx(off.silk[1].anchor,next.anchor))
	var times := []
	for trial in [copy,s]:
		for tick in 1200:
			if S.count(trial)>0:
				times.append(tick*.05)
				break
			trial.advance(.05)
	assert(times.size()==2 and times[1]<times[0])
	print("Plain silk remaining | original %.2f s | shifted %.2f s"%times)
	off.advance_offline(60.)
	for tick in roundi((60.-times[1])/.05): s.advance(.05)
	assert(next.laced and S.count(off)==2 and S.count(s)==2)
	assert(is_equal_approx(off.shafts[4],s.shafts[4]))
	game.state = original
	m.sync(t.map,original)
