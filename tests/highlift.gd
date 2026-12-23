extends RefCounted
const B = preload("res://ballast.gd")
var gauge = preload("res://tests/ember.gd").new()

func check(t):
	var view = t.map.highlift
	var s = t.game.state
	for row in view.bays.size()/6:
		var prev = t.map.rain.lines[row][9]
		for i in 6:
			var n: int = row*6+i
			var u: Dictionary = view.bays[n]
			var rise := B.position(s,n)*B.LEAD/TAU
			for j in 5:
				var length := clampf(rise-B.travel(n,j)*B.LEAD,0.,B.turns(n,j)*B.LEAD)
				var level = u.levels[j]
				assert(level.visible==(length>.001))
				if level.visible: assert(absf(length-level.scale.y)<.00001)
			for side in 2:
				gauge.mesh(prev,u.gears[side],32,32)
				prev = u.gears[side]
				var angle := B.position(s,n)*(side*2-1)
				assert(absf(angle_difference(angle,u.shafts[side].rotation.y))<.00001)
				var y: float = u.trays[side].position.y-u.shafts[side].position.y-1.19
				assert(absf(y+angle*B.LEAD/TAU-side*view.height(n))<.00001)
				assert(y>-.00001 and y<view.height(n)+.00001)

# Check the cast hand tip, not just its transform. The four ports
# span one quarter turn and each hand follows the actual screw.
func check_hands(t):
	var view = t.map.highlift
	var s = t.game.state
	var n := B.bay(s)
	var unit: Dictionary = view.bays[n]
	var face: float = view.height(n)+2.03+view.DIAL
	var points: PackedVector3Array = unit.shafts[0].mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var tip := Vector3.ZERO
	for p in points:
		if p.y<=face: continue
		assert(Vector2(p.x,p.z).length()<view.BEZEL)
		if absf(p.z-view.TIP)<.0001:
			assert(p.y>face+.016)
			tip = Vector3(0.,p.y,p.z)
	assert(tip.z>0.)
	for side in 2:
		var shaft: Node3D = unit.shafts[side]
		var actual := shaft.transform*tip-shaft.position
		var theta := B.position(s,n)*(2*side-1)
		assert(absf(angle_difference(theta,atan2(actual.x,actual.z)))<.0001)
		var y: float = unit.trays[side].position.y-shaft.position.y-1.19
		var from_tray: float = (side*view.height(n)-y)*TAU/B.LEAD
		assert(absf(angle_difference(theta,from_tray))<.0001)

func speed_check(s):
	var sim = s.simulation_copy()
	var start := B.arc(sim)
	var rpm := B.rpm(sim)
	sim.advance(.0001)
	var measured := (B.arc(sim)-start)*60./(.0001*TAU)
	assert(absf(measured-rpm)<.02,str([measured,rpm]))
	var k: int = sim.Honey.gear(sim)
	var before := B.arc(sim)
	assert(sim.Honey.shift(sim,(k+1)%3))
	assert(absf(B.arc(sim)-before)<.00001)
	assert(sim.Honey.shift(sim,k))
	assert(absf(B.arc(sim)-before)<.00001)

func continuity(s):
	var a = s.simulation_copy()
	var b = s.simulation_copy()
	if OS.get_environment("NORTH_SAVE_TEST")=="1":
		assert(s.save_game()==OK)
		b = s.get_script().new()
		b.restore(0.)
		for field in ["done","picks","queue"]: assert(b.fleet.ballast[field]==s.fleet.ballast[field])
		assert(b.fleet.ballast.get("ahead",-1)==s.fleet.ballast.get("ahead",-1))
		assert(b.fleet.ballast.get("bookings",0)==s.fleet.ballast.get("bookings",0))
		assert(b.fleet.ballast.get("trained",0)==s.fleet.ballast.get("trained",0))
		assert(is_equal_approx(b.fleet.ballast.load,s.fleet.ballast.load))
		assert(B.free_water(b)==B.free_water(s))
		if s.fleet.ballast.has("water"): assert(B.current_relief(b)==B.current_relief(s))
		assert(absf(B.arc(b)-B.arc(s))<.00001)
	var idle = s.simulation_copy()
	idle.couplings[4] = 0
	idle.advance_offline(300.)
	assert(is_equal_approx(B.arc(idle),B.arc(s)))
	a.advance_offline(540.)
	for j in 540: b.advance(1.)
	assert(a.fleet.ballast==b.fleet.ballast and not B.active(a))
	assert(absf(a.Honey.travel(a)-b.Honey.travel(b))<.0001)
	assert(is_equal_approx(a.brass,b.brass))
	a.rewind()
	assert(not B.open(a) and not B.count(a))

# Dynamic programming over unused carriers, using only the same loaded
# speed estimates offered to the player.
func order(s,n: int) -> Array:
	var costs := []
	for j in 5:
		var row := []
		for k in 5:
			var v: Vector3 = s.Rain.forecast(s,B.load_for(s,n,j,k)-s.fleet.ballast.load)
			assert(v.z>0.)
			row.append(B.turns(n,j)/v.z)
		costs.append(row)
	var best := {0:[0.,[]]}
	for mask in 31:
		var plan: Array = best[mask][1]
		for k in 5:
			if mask & (1<<k): continue
			var m := mask|(1<<k)
			var score: float = best[mask][0]+costs[plan.size()][k]
			if not best.has(m) or score<best[m][0]: best[m] = [score,plan+[k]]
	return best[31][1]

func best_plan(plans: Dictionary) -> Dictionary:
	var best: Dictionary = {}
	for plan in plans.values():
		if not best or plan.seconds<best.seconds: best = plan
	return best

var sent_ahead := 0
var bookings := 0
var opened := 0
var fills := 0
var water := "--lift-water" in OS.get_cmdline_user_args()

func pour(t):
	var g = t.game
	var s = g.state
	var view = t.map.highlift
	if t.map.junction.inside:
		if fills==1: await t.capture("water-link")
		t.key(KEY_B)
		t.settle()
	assert(view.inside)
	if t.decision>1.:
		t.wait_for_drive(t.decision)
		if not B.can_fill(s) or B.turns(B.bay(s),B.count(s)%5)-B.arc(s)/TAU<.5: return
	var trip := B.count(s)
	var p: Vector2 = view.valve(g)
	assert(Rect2(52,133,680,530).has_point(p),str([trip,p]))
	if not fills:
		t.pull(p,Vector2(40,630))
		assert(not s.fleet.ballast.has("water"))
		await t.capture("reservoir")
	var stores := B.reserves(s)
	t.click(p,true,false)
	t.wait_for_drive(.36)
	var target: Vector2 = view.target(g)
	t.move_to(target)
	if not fills: await t.capture("water-route")
	var a := B.arc(s)
	var old: float = s.fleet.ballast.load
	t.click(target,false,false)
	assert(trip==B.count(s) and B.reserves(s)==stores-1 and not B.fill(s))
	assert(B.arc(s)==a and s.fleet.ballast.load==old)
	fills += 1
	if fills==1:
		var forecast := B.filled_rpm(s)
		var clone = s.simulation_copy()
		for port in B.PORTS:
			var stop: float = clone.Honey.limit(clone)
			clone.shafts[4] = stop-.0001
			clone.Honey.finish(clone)
			assert(clone.fleet.ballast.ports==port)
			clone.shafts[4] = stop
			clone.Honey.finish(clone)
			assert(clone.fleet.ballast.ports==port+1)
			assert(is_equal_approx(clone.fleet.ballast.load,old-(port+1)*B.RELIEF/B.PORTS*s.Rime.ratio(s)))
		assert(is_equal_approx(forecast,clone.Rain.forecast(clone,0.).z*clone.Rime.ratio(clone)))
		var folder := OS.get_environment("BALLAST_FRAMES")
		if folder: await record_fill(t,folder)
		while B.fraction(s)<.45: t.wait_for_drive(.05)
		assert(view.stream.visible and view.water.visible)
		continuity(s)
		await t.capture("ballast")
		check(t)

func delivery_time(s) -> float:
	var end: int = B.count(s)+s.fleet.ballast.queue.size()
	for tick in 1200:
		if B.count(s)==end: return tick*.1
		s.advance(.1)
	assert(false,"Timed out measuring staged delivery")
	return INF

func full_queue(state):
	var s = state.simulation_copy()
	for k in [4,0,1,2,3]: assert(B.assign(s,k))
	assert(not B.toggle_charge(s,4))
	assert(B.toggle_charge(s,0) and B.toggle_charge(s,2))
	assert(not B.toggle_charge(s,1) and B.free_water(s)==0)
	assert(B.toggle_charge(s,0) and B.toggle_charge(s,1))
	for k in [4,0,1,2,3]:
		if k==2:
			var copy = s.simulation_copy()
			var before: float = copy.brass
			copy.brass = 0.
			assert(not B.send_ahead(copy,4))
			copy.brass = before
			assert(B.send_ahead(copy,4) and B.undo(copy))
			assert(not copy.fleet.ballast.has("ahead") and is_equal_approx(copy.brass,before+B.COST))
			assert(not B.send_ahead(copy,4))
		assert(s.fleet.ballast.queue[0]==k)
		assert(s.fleet.ballast.has("water") == (k in [1,2]))
		assert(B.free_water(s)==0)
		var done := B.count(s)
		for tick in 180:
			s.advance(1.)
			if B.count(s)!=done: break
		assert(B.count(s)==done+1)
	assert(B.free_water(s)==2 and not s.fleet.ballast.has("bookings"))

func plan_glass(t):
	var g = t.game
	var s = g.state
	var v = t.map.gallery
	if t.map.junction.inside:
		t.key(KEY_B)
		t.settle()
	assert(t.map.highlift.inside)
	var link: Vector2 = v.lift_link(g).get_center()
	await t.capture("glass-early")
	t.pull(link,link)
	t.settle()
	assert(v.inside and not s.Optics.can_feed(s))
	var o: Dictionary = s.fleet.optics
	var poor = s.simulation_copy()
	poor.brass = 0.
	assert(not s.Optics.stage(poor,6,1))
	var rack: Vector2 = v.RACK.get_center()
	var start: Vector2 = v.point(g,1)
	var initial: float = s.brass
	t.pull(rack,start)
	assert(is_equal_approx(initial-s.brass,s.Optics.COST))
	var single = s.simulation_copy()
	single.advance_offline(600.)
	assert(single.fleet.optics.jobs[1].ready and single.fleet.optics.routed==0)
	assert(not single.Optics.engage_first(single))
	t.pull(start,start)
	assert(not o.has("layout") and is_equal_approx(initial,s.brass))
	var path := [1,0,2]
	var source := rack
	for j in 3:
		t.wait_for_drive(t.decision)
		var dest: Vector2 = v.point(g,path[j])
		t.pull(source,dest)
		source = dest
		assert(o.layout==path.slice(0,j+1))
		assert(not s.Optics.active(s) and s.Optics.phase(s,1)==0.)
		if j==1:
			await t.capture("first-bevel")
			var partial = s.simulation_copy()
			partial.advance_offline(600.)
			assert(partial.fleet.optics.jobs[0].ready and partial.fleet.optics.routed==1)
			assert(s.Optics.transfer(partial,0,2))
	t.wait_for_drive(.1)
	assert(v.stations[1].blank.visible)
	await t.capture("first-route")
	var copy = s.simulation_copy()
	if OS.get_environment("NORTH_SAVE_TEST")=="1":
		assert(s.save_game()==OK)
		copy = s.get_script().new()
		copy.restore(0.)
	assert(copy.fleet.optics.layout==path)
	copy.couplings[4] = 0
	copy.advance_offline(600.)
	assert(copy.fleet.optics.layout==path and not copy.Optics.active(copy))
	var idle = s.simulation_copy()
	idle.advance_offline(600.)
	assert(idle.Optics.count(idle)==1 and idle.fleet.optics.paths[1]==path)
	t.pull(v.LIFT.get_center(),v.LIFT.get_center())
	t.settle()
	assert(t.map.highlift.inside)

# Compare the same views across revisions without timing an entire campaign.
func audit(t):
	assert(DisplayServer.get_name()!="headless" and t.output)
	var s = t.game.state
	for pose in ["first","last","ridges"]:
		if pose=="last":
			for n in B.SIZE-1:
				for k in 5:
					assert(B.assign(s,k))
					s.advance_offline(180.)
			assert(B.count(s)==175)
			assert(B.assign(s,4))
			s.advance(2.)
		elif pose=="ridges":
			s.advance_offline(180.)
			for k in 4:
				assert(B.assign(s,k))
				s.advance_offline(180.)
			assert(B.count(s)==180)
		t.wait_for_drive(0.)
		t.settle()
		# The overview replaces individual storeys with grouped meshes.
		check(t)
		if pose=="ridges":
			t.key(KEY_V)
			t.settle()
			assert(t.map.highlift.batches.size()>0)
		await t.capture(pose)
		var calls := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		var faces := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		print("Highlift geometry | %s | %d calls | %d primitives"%[pose,calls,faces])
	print("PASS: Highlift geometry")

# The chapter can be completed with no gold. Train every carrier using
# ordinary water and prove that a repeat, a reservation and a stall do
# not award progress. Count delivery even during offline simulation.
func check_unassisted(state):
	var s = state.simulation_copy()
	s.fleet.rain.erase("gilded")
	var b: Dictionary = s.fleet.ballast
	for k in 5:
		if B.available(s,k): assert(B.assign(s,k))
	s.advance_offline(300.)
	assert(B.count(s)==65 and B.training(s)==0)
	for pair in [[4,3],[3,2],[1,0]]:
		var before := B.training(s)
		assert(not B.assign(s,pair[0],true))
		assert(B.assign(s,pair[0]) and B.fill(s))
		assert(B.assign(s,pair[1]) and B.toggle_charge(s,pair[1]))
		assert(B.training(s)==before)
		var stall = s.simulation_copy()
		stall.couplings[4] = 0
		stall.advance_offline(300.)
		assert(B.training(stall)==before and B.count(stall)==B.count(s))
		for k in 5:
			if B.available(s,k): assert(B.assign(s,k))
		s.advance_offline(300.)
		assert(B.training(s)=={4:2,3:3,1:5}[pair[0]])
	assert(B.bay(s)==16 and B.direct_loading(s))
	assert(B.capacity(s,16)==2 and B.limit(s,16)==9.)
	assert(B.assign(s,0,true) and b.has("water") and not b.ports)
	assert(B.free_water(s)==1)
	print("PASS: Cistern training without gold")

func check_cistern_routes(s,plans: Dictionary):
	var checked := 0
	var error := 0.
	for k in plans:
		var choice: Dictionary = plans[k]
		assert(choice.has("tank")==B.can_prime(s,k))
		if not choice.has("tank"): continue
		assert(choice.seconds==minf(choice.tank.seconds,choice.tray.seconds))
		for route in [choice.tray,choice.tank]:
			assert(bool(route.water & (1<<k))==(route==choice.tank))
			var copy = s.simulation_copy()
			for pick in route.order:
				assert(B.assign(copy,pick,bool(route.water & (1<<pick))))
			error = maxf(error,absf(delivery_time(copy)-route.seconds))
			checked += 1
	print("Cistern forecast | ",checked," routes | peak error ",error)
	assert(checked>=6 and error<.25)

func check_terraces(s):
	var clone = s.simulation_copy()
	var r: Dictionary = clone.fleet.rain
	for row in range(2,6):
		for slot in 5:
			var station := row*5+slot
			var tower := row*6+slot
			var end := row*6+5
			assert(B.capacity(clone,tower)==4 and B.capacity(clone,end)==4)
			assert(B.limit(clone,tower)==16.)
			# The badge is recorded at launch. The second bloom earns water.
			var mask: int = r.gilded[station]
			r.beds[station] ^= mask & -mask
			assert(B.capacity(clone,tower)==2 and B.capacity(clone,end)==2)
			assert(B.capacity(clone,row*6+(slot+1)%5)==3)
			assert(B.limit(clone,tower)==9. and clone.Rain.extra_fills(clone)==44)
			r.beds[station] ^= mask & -mask
			for j in 5:
				for k in 5:
					var dry: int = B.weight(tower,j)-B.ORE[k]
					if dry>B.RELIEF: assert(B.relief(s,tower,j,k)==mini(16,dry-1))
		for slot in 5:
			var station := row*5+slot
			r.beds[station] ^= r.gilded[station]
			assert(B.capacity(clone,row-1)==int(slot<4))
		assert(B.limit(clone,row-1)==9.)
		for slot in 5:
			var station := row*5+slot
			r.beds[station] ^= r.gilded[station]
			assert(B.capacity(clone,row-1)==1)
	r.erase("gilded")
	assert(not clone.Rain.extra_fills(clone) and B.capacity(clone,35)==2)

var local_fills := 0
var shared_fills := 0
var crossed_delivery := false

func operate(t):
	var g = t.game
	var s = g.state
	var box = t.map.junction
	var original := B.count(s)
	t.wait_for_drive(t.decision)
	if B.count(s)!=original or not box.local_valve(s) or not B.can_fill(s): return
	if B.turns(B.bay(s),original%5)-B.arc(s)/TAU<.5: return
	var source: Vector2 = box.grip(g)
	var stop: Vector2 = box.grip(g,1.)
	var trip := B.count(s)
	var stock := B.free_water(s)
	var live: bool = s.Cross.active(s)
	for pt in [source,stop]:
		assert(Rect2(66,165,660,484).has_point(pt),str([trip,pt]))
	assert(source.distance_to(stop)>78.)
	if not local_fills:
		t.pull(source,source)
		assert(B.free_water(s)==stock and not s.fleet.ballast.has("water"))
		await t.capture("valve")
	if not crossed_delivery and trip%5<4 and s.fleet.ballast.queue.size()>1:
		var future = s.simulation_copy()
		for second in 120:
			future.advance_offline(1.)
			if B.count(future)!=trip: break
		if B.count(future)==trip+1 and B.can_fill(future):
			t.click(source,true,false)
			assert(box.held==box.VALVE)
			var before := B.free_water(future)
			g.state = future
			t.click(stop,false,false)
			g.state = s
			assert(box.held<0 and B.free_water(future)==before and B.can_fill(future))
			crossed_delivery = true
	t.click(source,true,false)
	assert(box.held==box.VALVE)
	t.wait_for_drive(.36)
	t.move_to(stop)
	if not local_fills: await t.capture("valve-pull")
	var arc := B.arc(s)
	var cross: float = s.Cross.fraction(s)
	var load: float = s.fleet.ballast.load
	t.click(stop,false,false)
	assert(B.free_water(s)==stock-1 and not B.can_fill(s))
	assert(s.fleet.ballast.load==load and B.arc(s)==arc and s.Cross.fraction(s)==cross)
	local_fills += 1
	if live: shared_fills += 1
	if local_fills==1:
		for tick in 200:
			t.wait_for_drive(.025)
			assert(B.count(s)==trip)
			assert(is_equal_approx(box.slide.position.z,box.STROKE*B.fraction(s)))
			var ports: int = s.fleet.ballast.ports
			var drop := B.current_relief(s)*ports/B.PORTS
			assert(is_equal_approx(load-drop*s.Rime.ratio(s),s.fleet.ballast.load))
			if ports==2 and not t.get_meta("meter",false):
				t.set_meta("meter",true)
				await t.capture("meter")
				continuity(s)
			if ports==4: break
		assert(s.fleet.ballast.ports==4)
		await t.capture("open-valve")

func play(t):
	var g = t.game
	var s = g.state
	var view = t.map.highlift
	var concurrent: bool = not OS.get_cmdline_user_args().has("--separate") and t.decision!=1.
	var parallel = preload("res://tests/crossdrive.gd").new()
	var use_valve := "--valve" in OS.get_cmdline_user_args()
	var fast: bool = t.decision==1.
	var start: float = t.elapsed
	if fast: t.key(KEY_B)
	else:
		t.key(KEY_Z)
		t.settle()
		t.visit(view.LINK.get_center())
	t.settle()
	assert(view.inside and B.open(s))
	if "--lift-audit" in OS.get_cmdline_user_args():
		await audit(t)
		return
	var reach: float = .05*(s.Rain.TEETH.max()+2.)
	assert(3.2-view.RAIL-view.HALF_FOOT>reach+.04)
	assert(view.SILL>.58+s.North.FACE*.5)
	assert(view.RAIL-.19>.64)
	var b: Dictionary = s.fleet.ballast
	var poor = s.simulation_copy()
	poor.brass = 0.
	assert(not B.assign(poor,0) and not B.assign(s,5))
	check(t)
	await t.capture("highlift")
	if "--plan-water" in OS.get_cmdline_user_args():
		var target := B.balance(s)
		var best := best_plan(B.orders(s,false))
		assert(B.qualifies(Vector2(best.seconds,target.y)))
		assert(not B.qualifies(Vector2(INF,INF)))
		var heavy = s.simulation_copy()
		for k in [4,3,2,1,0]:
			assert(B.assign(heavy,k))
			heavy.advance_offline(120.)
		assert(B.count(heavy)==5 and B.depth(heavy)==2)
		print("Highlift balance | best ",best.seconds," | target ",target.y," | heavy first ",B.orders(s,false)[4].seconds)
	var extra: int = s.Rain.extra_fills(s)
	if "--carry-water" in OS.get_cmdline_user_args():
		if "--gold" in OS.get_cmdline_user_args():
			assert(extra==52)
			check_terraces(s)
		else: assert(extra>0)
	var glass := false
	var incoming := {}
	var checked_booking := false
	var direct := 0
	var delayed := 0
	var checked_routes := false
	var taught := 0
	var train := "--train-crew" in OS.get_cmdline_user_args()
	var optimize: bool = fast and (t.hands_on or "--plan-water" in OS.get_cmdline_user_args())
	for n in B.SIZE:
		var plan := order(s,n) if fast else [4,3,2,1,0]
		var wet := 0
		if optimize and B.capacity(s,n)>0:
			var plans := B.orders(s,false) if not b.queue else {}
			if not b.queue and s.Rain.full_ridge(s,n) and not checked_routes:
				check_cistern_routes(s,plans)
				checked_routes = true
			var best := best_plan(plans) if not b.queue else incoming
			plan = best.order
			wet = best.water
			if train:
				var change := B.training_swap(s,best)
				if change:
					print("Training trade | tower ",n+1," | ",change)
					wet ^= (1<<change.skip)|(1<<change.train)
					taught += 1
		assert(B.count(s)==n*5)
		if fast and n==7 and not b.queue: full_queue(s)
		if n==12 and optimize and extra==52: check_unassisted(s)
		if optimize and n==1:
			assert(B.depth(s)==3 and b.get("rack",false))
			await t.capture("earned")
			if wet:
				t.move_to(view.card(plan[0]).get_center())
				await t.capture("early-charge")
		var sent: int = b.queue.size()
		var dispatched := false
		var defer_send := false
		if sent: assert(sent==1 and b.queue[0]==plan[0])
		for tick in 300:
			if B.count(s)==(n+1)*5: break
			# Space the two actions on a wet transfer over the current rise.
			var index := 3-sent if optimize and n==1 and sent in [1,2] else sent
			var charge: bool = sent<5 and bool(wet & (1<<plan[index]))
			var travel := TAU*B.turns(n,B.count(s)%5)
			var stage_now: bool = not fast or not B.active(s) or (b.queue.size()==1 and B.arc(s)>travel*(.33 if charge else .5))
			if optimize and n==1 and sent>=2:
				stage_now = B.arc(s)>travel*(.68 if sent==2 else .5)
			if sent<5 and b.queue.size()<B.depth(s) and stage_now:
				var k: int = plan[index]
				var pos: Vector2 = view.target(g)
				assert(Rect2(60,134,660,525).has_point(pos),str([n,pos]))
				var from: Vector2 = view.card(k).get_center()
				var balance: float = s.brass
				if n==0 and sent==0:
					t.pull(from,Vector2(38,300))
					assert(not B.active(s))
				if optimize and n==0 and sent==0:
					t.click(from,true,false)
					t.move_to(pos)
					await t.capture("balance")
					t.click(pos,false)
				elif optimize and charge and B.direct_loading(s):
					var tank: Vector2 = view.valve(g)
					assert(tank.distance_to(pos)>70. and Rect2(52,133,680,530).has_point(tank))
					assert(B.can_prime(s,k))
					var water_left := B.free_water(s)
					if not direct:
						var short = s.simulation_copy()
						short.brass = B.COST-1
						assert(not B.assign(short,k,true) and B.free_water(short)==water_left)
						assert(short.fleet.ballast==b and short.brass==B.COST-1)
						t.pull(from,Vector2(41,220))
						assert(B.available(s,k) and s.brass==balance and B.free_water(s)==water_left)
					t.click(from,true,false)
					t.move_to(tank)
					if not direct: await t.capture("cistern-load")
					t.click(tank,false)
					assert(B.free_water(s)==water_left-1)
					if sent:
						assert(B.booked(s,k))
						bookings += 1
						if not direct:
							await t.capture("cistern-staged")
							var copy = s.simulation_copy()
							assert(B.undo(copy) and copy.brass==balance and B.free_water(copy)==water_left)
							continuity(s)
					else:
						assert(b.has("water") and b.ports==0 and not B.booked(s,k))
						fills += 1
					direct += 1
				else: t.pull(from,pos)
				assert(B.active(s) and b.queue.back()==k and not B.assign(s,k),str([n,sent,b]))
				assert(absf(balance-s.brass-B.COST)<.001)
				if n==1 and sent==1:
					var recall: Vector2 = view.card(6).get_center()
					t.pull(recall,recall)
					assert(b.queue.size()==1 and s.brass==balance)
					t.pull(from,pos)
					assert(b.queue.back()==k)
				var reserve: bool = charge if optimize else (n>=6 and B.turns(n,sent)>2.5)
				if fast and reserve and not B.booked(s,k) and B.eligible(s,k) and B.free_water(s)>0:
					if optimize:
						var trip := B.count(s)
						for step in 100:
							if B.arc(s)>=travel*.66 or B.count(s)!=trip: break
							t.wait_for_drive(t.decision)
						assert(B.count(s)==trip and view.waiting[0].visible)
						from = view.pallet(g,b.queue.size()-2)
						assert(view.rack_slot(g,from)==b.queue.size()-1)
					var free := B.free_water(s)
					var amount := B.reserves(s)
					var cost: float = s.brass
					var load: float = b.load
					var arc := B.arc(s)
					assert(B.saving(s,k)>0.)
					if not checked_booking: await t.capture("water-offer")
					if n==12 and extra and free==2: await t.capture("gold-offer")
					t.pull(from,from)
					assert(B.booked(s,k) and B.free_water(s)==free-1 and B.reserves(s)==amount)
					assert(b.load==load and B.arc(s)==arc and s.brass==cost)
					if not B.free_water(s): assert(not B.fill(s))
					if not checked_booking:
						checked_booking = true
						await t.capture("water-booked")
						t.pull(from,from)
						assert(not B.booked(s,k) and B.free_water(s)==free)
						var valve: Vector2 = view.valve(g)
						t.click(valve,true,false)
						t.move_to(from)
						await t.capture("water-reserve")
						t.click(from,false,false)
						assert(B.booked(s,k))
						t.pull(valve,from)
						assert(B.booked(s,k) and B.free_water(s)==free-1)
						var dry = s.simulation_copy()
						assert(B.toggle_charge(dry,k))
						var actual := delivery_time(dry)-delivery_time(s.simulation_copy())
						print("Water estimate %.2f s   measured %.2f s"%[B.saving(s,k),actual])
						assert(absf(actual-B.saving(s,k))<1.)
						var copy = s.simulation_copy()
						assert(B.undo(copy) and B.free_water(copy)==free and not B.booked(copy,k))
						assert(not B.toggle_charge(copy,k) and is_equal_approx(copy.brass,cost+B.COST))
						continuity(s)
					bookings += 1
				sent += 1
				t.wait_for_drive(t.decision)
				if optimize and n==0 and sent==5:
					assert(B.depth(s)==1)
					await t.capture("qualify")
					continuity(s)
				if optimize and n==1 and sent==3:
					assert(b.queue.size()==3 and not B.available(s,plan[3]))
					assert(view.waiting[1].visible)
					await t.capture("shelves")
					var phase := B.arc(s)
					var frames := B.swap_times(s,1,2)
					# A dry swap can be slower yet open room for water.
					var offer := B.unlocked_fill(s,1,2)
					var unlocks := bool(wet & (1<<plan[2])) and not B.eligible(s,plan[2])
					if not unlocks: assert(frames.y<=frames.x)
					var funds: float = s.brass
					t.click(view.pallet(g,0),true,false)
					t.move_to(view.pallet(g,1))
					await t.capture("shelf-swap")
					t.click(view.pallet(g,1),false)
					assert(b.queue==plan.slice(0,3) and s.brass==funds and B.arc(s)==phase)
					if unlocks:
						var shelf: Vector2 = view.pallet(g,1)
						assert(offer.x==plan[2] and is_equal_approx(offer.y,B.saving(s,plan[2])))
						assert(B.eligible(s,plan[2]) and frames.y-offer.y<=frames.x)
						await t.capture("early-offer")
						t.pull(shelf,shelf)
						assert(B.booked(s,plan[2]) and not B.free_water(s))
						bookings += 1
						await t.capture("early-booked")
					continuity(s)
				if n==6 and sent==(2 if fast else 5):
					continuity(s)
					await t.capture("staged")
				continue
			assert(B.active(s))
			# There is no roof dispatch beyond the final tower. Use its
			# last trip to start the next transmission on the shared shaft.
			var handoff := fast and B.count(s)==B.SIZE*5-1
			if (concurrent or handoff) and sent==5 and s.Cross.ready(s) and not s.Cross.active(s):
				if not t.map.junction.inside:
					if s.Cross.count(s)==0:
						t.pull(t.map.junction.LINK.get_center(),t.map.junction.LINK.get_center())
					else: t.key(KEY_F)
					t.settle()
				await parallel.seat(t)
				continue
			if use_valve and t.map.junction.local_valve(s) and B.can_fill(s):
				var remaining := B.turns(n,B.count(s)%5)-B.arc(s)/TAU
				if remaining>=1.25 and B.arc(s)/TAU>=.32:
					await operate(t)
					continue
			var planned: bool = bool(wet & (1<<b.queue[0])) if optimize else (n==5 and not fills or n>5 and B.count(s)%5==0 and B.turns(n,0)>2.5)
			if (water or (fast and planned)) and B.can_fill(s) and (fast or B.count(s)%5>=3) and (not t.map.junction.inside or not s.Cross.ready(s)):
				var remaining := B.turns(n,B.count(s)%5)-B.arc(s)/TAU
				if remaining>.55:
					await pour(t)
					continue
			if fast and n>=(1 if optimize else 7) and n<B.SIZE-1 and not dispatched and not defer_send and B.count(s)%5==4 and B.arc(s)>TAU*.46*B.turns(n,4):
				# Compare the five trips together. Leave this dispatch until
				# arrival if the best carrier is still on the descending tray.
				var options := B.orders(s,true,optimize)
				var proposed := order(s,n+1)
				var first: int = best_plan(options).order[0] if optimize else proposed[0]
				incoming = options[first]
				for alternative in options.values():
					assert(alternative.seconds>=options[first].seconds-.0001)
				if optimize and n==6 and not dispatched and B.can_send(s,first):
					var empty = s.simulation_copy()
					empty.advance_offline(90.)
					full_queue(empty)
				if not B.can_send(s,first):
					assert(b.queue==[first])
					delayed += 1
					defer_send = true
				else:
					var src: Vector2 = view.card(first).get_center()
					t.click(src,true,false)
					t.move_to(view.dispatch(g))
					if optimize and n==1: await t.capture("early-roof")
					if optimize and n==7: await t.capture("next-water")
					if train and B.training_swap(s,incoming,true):
						await t.capture("crew-choice-%d"%(n+2))
					t.wait_for_drive(t.decision)
					assert(B.bay(s)==n)
					t.click(view.dispatch(g),false,false)
					assert(b.ahead==first)
					dispatched = true
					sent_ahead += 1
					continue
			if concurrent and not water and n>=5 and not b.has("ahead") and B.can_send(s,4) and B.position(s,n)>=TAU*lerpf(B.travel(n,3),B.travel(n,5),.5):
				if t.map.junction.inside:
					t.key(KEY_B)
					t.settle()
				t.wait_for_drive(t.decision)
				if n!=B.bay(s): continue
				var src: Vector2 = view.card(4).get_center()
				var funds: float = s.brass
				var angle := B.arc(s)
				var load: float = b.load
				var roof: Vector2 = view.dispatch(g)
				assert(Rect2(62,136,535,487).has_point(roof),str([n,roof]))
				t.click(src,true,false)
				t.move_to(roof)
				if not sent_ahead: await t.capture("dispatch")
				t.click(roof,false,false)
				assert(b.ahead==4 and is_equal_approx(funds-B.COST,s.brass))
				assert(B.arc(s)==angle and b.load==load)
				if not sent_ahead:
					await t.capture("ahead")
					assert(not B.send_ahead(s,b.queue[0]))
					var other: Vector2 = view.card(3).get_center()
					t.pull(other,other)
					assert(b.ahead==3 and is_equal_approx(funds-B.COST,s.brass))
					t.pull(other,other)
					assert(not b.has("ahead") and is_equal_approx(funds,s.brass))
					t.pull(src,src)
					continuity(s)
				dispatched = true
				sent_ahead += 1
				continue
			if concurrent and not water and not glass and s.Optics.preparing(s) and B.position(s,n)>=TAU*lerpf(B.travel(n,3),B.travel(n,5),.45):
				await plan_glass(t)
				glass = true
				continue
			var booked_next: bool = b.queue.size()>1 and B.booked(s,b.queue[1])
			var done := B.count(s)
			var before: float = s.Honey.travel(s)
			var phase := B.position(s,n)
			var gear: float = view.bays[n].gears[0].rotation.y
			t.wait_for_drive(1.)
			if booked_next and done!=B.count(s):
				assert(b.has("water") and not B.booked(s,b.queue[0]))
				if not opened: await t.capture("water-auto")
				opened += 1
			var delta: float = (s.Honey.travel(s)-before)*s.Rime.ratio(s)
			assert(absf(angle_difference(view.bays[n].gears[0].rotation.y,gear-delta))<.0001)
			if B.active(s):
				var carry := B.arc(s) if B.bay(s)!=n else 0.
				assert(absf(B.position(s,n)-phase+carry-delta)<.00001)
			if g.flight and g.flight.is_running(): t.settle()
			if tick==3 and B.active(s):
				speed_check(s)
				check_hands(t)
				if not n: check(t)
			if n==7 and tick==12 and fast and OS.get_environment("LIFT_FILM"):
				await film(t,OS.get_environment("LIFT_FILM"))
			if n in [12,17] and tick==1 and extra:
				continuity(s)
				await t.capture("gold-tower-%d"%(n+1))
			if n==14 and tick==40: await t.capture("climb")
		assert(B.count(s)==(n+1)*5 and sent==5 and not b.has("ahead") and B.active(s)==dispatched)
		if t.map.junction.inside:
			t.key(KEY_B)
			t.settle()
		check(t)
		if n>=11 and n<35:
			if n%6==5: assert(not b.has("trained") and B.training(s)==s.Rain.ridge_gold(s,(n+1)/6))
			if train:
				print("Ridge crew ",n+2," total ",B.training(s)," mask ",b.get("trained",0))
				if n in [11,12,18,30,31]: await t.capture("crew-%d"%(n+2))
				if n==18: continuity(s)
				if n%6==4: assert(B.direct_loading(s))
		if n%6==5: print("Highlift row ",n/6+1," | ",t.elapsed-start," | ",s.brass)
	if optimize:
		print("Highlift water | ",extra," bonus | ",bookings+fills," used | ",sent_ahead," ahead")
		print("Cistern loads ",direct," | delayed ",delayed)
		assert(sent_ahead+delayed==34 and bookings+fills==61+extra)
		if train: assert(taught>0 and direct>26)
		if extra==52: assert(checked_routes and direct>=65 and sent_ahead>=32)
	if fast:
		assert(sent_ahead>=24)
		assert(s.Cross.count(s)>0)
		assert(not B.dry_orders(s,false))
	if water or fast: assert(fills>0)
	assert(not fast or checked_booking)
	assert(bookings==opened and (bookings>=20 if fast else bookings==0),str([bookings,opened]))
	if concurrent and not water:
		assert(sent_ahead>=24,str(sent_ahead))
		assert(glass and s.Optics.active(s) and not s.fleet.optics.has("layout"))
	if use_valve:
		print("Local ballast | ",local_fills," fills | ",shared_fills," during seating")
		assert(local_fills>20 and shared_fills>0 and crossed_delivery)
	print("Sent ahead ",sent_ahead)
	print("Cisterns ",fills,"   Reserved ",bookings)
	assert(not B.assign(s,0) and not B.undo(s))
	await t.capture("summit")
	t.key(KEY_V)
	t.settle()
	await t.capture("ridges")
	t.key(KEY_ESCAPE)
	t.settle()
	print("PASS: Highlift | %.2f seconds | %.2f cumulative"%[t.elapsed-start,t.crown+t.elapsed])

func film(t,folder: String):
	var g = t.game
	var original = g.state
	var elapsed: float = t.elapsed
	var focus: Vector3 = g.focus
	var pose := Vector3(g.yaw,g.pitch,g.zoom)
	DirAccess.make_dir_recursive_absolute(folder)
	g.state = original.simulation_copy()
	g.hud.hide()
	var costs := []
	for i in 180:
		t.wait_for_drive(1./30.)
		var u := smoothstep(0.,179.,i)
		g.yaw = lerpf(-.35,.25,u)
		g.pitch = lerpf(.86,.95,u)
		g.zoom = lerpf(12.6,15.,u)
		g.focus = t.map.highlift.root.global_position+t.map.highlift.center(t.map,7)+Vector3(0.,4.65,0.)
		g.update_camera()
		check(t)
		await RenderingServer.frame_post_draw
		var image: Image = t.root.get_texture().get_image()
		assert(image.save_jpg(folder.path_join("%03d.jpg"%i),.93)==OK)
		costs.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	costs.sort()
	print("Highlift draws | median ",costs[90]," | p95 ",costs[171])
	g.state = original
	g.focus = focus
	g.yaw = pose.x
	g.pitch = pose.y
	g.zoom = pose.z
	t.elapsed = elapsed
	g.hud.show()
	g.update_camera()
	t.wait_for_drive(0.)

func record_fill(t,folder: String):
	DirAccess.make_dir_recursive_absolute(folder)
	var g = t.game
	var saved = g.state
	var elapsed: float = t.elapsed
	var view = t.map.highlift
	g.state = saved.simulation_copy()
	var last := 0.
	for i in 96:
		t.wait_for_drive(1./24.)
		check(t)
		check_hands(t)
		var amount := B.fraction(g.state)
		assert(amount>=last)
		last = amount
		if view.stream.visible:
			var bottom: float = view.stream.position.y-view.stream.scale.y*.5
			assert(absf(bottom-view.water.position.y-view.water.scale.y*.5)<.00001)
			assert(absf(bottom+view.stream.scale.y-view.height(B.bay(g.state))-2.164)<.00001)
		await RenderingServer.frame_post_draw
		var image: Image = t.root.get_texture().get_image()
		assert(image.save_jpg(folder.path_join("%03d.jpg"%i),.96)==OK)
	assert(last==1. and not view.stream.visible)
	g.state = saved
	t.elapsed = elapsed
	t.wait_for_drive(0.)
