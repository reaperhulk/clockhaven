extends RefCounted
const R = preload("res://rainworks.gd")
var share := false
var gauge = preload("res://tests/ember.gd").new()

func check(t):
	var b = t.map.rain
	var s = t.game.state
	var r: Dictionary = s.fleet.rain
	for i in b.lines.size():
		var prev = t.map.dial.units[i].outer
		for k in 10:
			var g = b.lines[i][k]
			gauge.mesh(prev,g,68 if k==0 else 32,32)
			prev = g
			if k%2==0: continue
			var n: int = i*5+k/2
			var unit: Dictionary = b.stations[n]
			if n>=r.kits.size():
				assert(unit.gears.is_empty())
				continue
			var teeth: int = R.TEETH[r.kits[n]]
			assert(absf(angle_difference(g.rotation.y,unit.gears[0].rotation.y))<.00001)
			for j in 2:
				gauge.mesh(unit.gears[0],unit.gears[j+1],teeth,64-teeth)
				var spent := 0.
				for id in range(3*j,3*j+3):
					var grown := bool(r.beds[n] & (1<<id))
					if grown: spent += R.turns(n,id)*TAU
					var visible: bool = grown or (n==r.done and r.pump[j]==id)
					assert(unit.plants[id].visible==visible,str([n,id,r.beds[n],r.pump]))
				if n==r.done: spent += R.lift(s,j)
				assert(absf(angle_difference(unit.pumps[j].rotation.y,-spent))<.0001)

func move(t,dt: float):
	var s = t.game.state
	var r: Dictionary = s.fleet.rain
	var n := R.count(s)
	var unit = t.map.rain.stations[n]
	var before: float = s.Honey.travel(s)
	var spin := []
	var input := []
	for j in 2:
		spin.append(unit.pumps[j].rotation.y)
		input.append(unit.gears[j+1].rotation.y)
	var orders: Array = r.pump.duplicate()
	var water: Array = r.water.duplicate()
	var spent: int = r.get("returns",0) | r.get("sent",0)
	var park: int = r.park
	t.wait_for_drive(dt)
	var arc: float = (s.Honey.travel(s)-before)*R.gain(s,r.kits[n])
	for j in 2:
		assert(absf(angle_difference(unit.gears[j+1].rotation.y,input[j]-arc))<.0001,str([n,j,arc]))
		if r.done==n and orders[j]>=0 and r.pump[j]<0:
			var earned := 0 if spent & (1<<j) else 1
			if R.gold_mask(s,n)&(1<<orders[j]): earned += 1
			var used := int(orders[1-j]<0 and r.pump[1-j]>=0 and r.reuse[1-j])
			assert(r.water[j]==mini(3,water[j]+earned)-used)
			assert(not R.return_flow(s,orders[j]))
		if r.done==n and orders==r.pump and park==r.park:
			var angle: float = spin[j]-arc if R.running(s,j) else spin[j]
			assert(absf(angle_difference(unit.pumps[j].rotation.y,angle))<.0001)
	if t.game.flight and t.game.flight.is_running(): t.settle()

func continuity(s):
	var a = s.simulation_copy()
	var b = s.simulation_copy()
	if OS.get_environment("NORTH_SAVE_TEST")=="1":
		assert(s.save_game()==OK)
		b = s.get_script().new()
		b.restore(0.)
		assert(R.valve(s)==R.valve(b))
		assert(s.fleet.rain.get("primed",0)==b.fleet.rain.get("primed",0))
		assert(s.fleet.rain.get("returns",0)==b.fleet.rain.get("returns",0))
		assert(s.fleet.rain.get("sent",0)==b.fleet.rain.get("sent",0))
		assert(s.fleet.rain.get("assist",0)==b.fleet.rain.get("assist",0))
		assert(s.fleet.rain.get("pair",[])==b.fleet.rain.get("pair",[]))
		assert(s.fleet.rain.get("single",-1)==b.fleet.rain.get("single",-1))
		assert(s.fleet.rain.get("gilded",{})==b.fleet.rain.get("gilded",{}))
		for key in ["done","kits","beds","pump","park","water","reuse"]:
			assert(b.fleet.rain[key]==s.fleet.rain[key])
	var idle = s.simulation_copy()
	var start := [R.lift(s,0),R.lift(s,1)]
	idle.couplings[4] = 0
	idle.advance_offline(360.)
	for j in 2: assert(absf(start[j]-R.lift(idle,j))<.00001)
	a.advance_offline(360.)
	for j in 360: b.advance(1.)
	assert(not R.active(a) and not R.active(b))
	assert(a.fleet.rain.beds==b.fleet.rain.beds and is_equal_approx(a.brass,b.brass))
	assert(absf(a.Honey.travel(a)-b.Honey.travel(b))<.0001)
	assert(R.queue_open(a)==R.queue_open(b))
	if s.fleet.rain.has("pair") and not R.queue_open(s): assert(R.queue_open(a))
	a.rewind()
	assert(not R.open(a) and not R.count(a))

func pin(t,n: int,id: int):
	var b = t.map.rain
	var s = t.game.state
	var p: Vector2 = b.target(t.game,n,id)
	if id in b.pins: return
	var funds: float = s.brass
	var before: Dictionary = s.fleet.rain.duplicate(true)
	t.pull(p,p)
	assert(id in b.pins,str([n,id,b.pins,p]))
	assert(s.brass==funds and before==s.fleet.rain)

# Check the next lift before and after spending the current flower's water.
func runoff_check(b,s,n: int,k: int):
	var copy = s.simulation_copy()
	b.refresh(copy,n,k)
	var assisted: Vector4 = b.comparison(copy,3,k)
	assert(R.next_water(copy,3) and R.return_flow(copy,0))
	assert(not R.next_water(copy,3))
	b.refresh(copy,n,k)
	var dry: Vector4 = b.comparison(copy,3,k)
	assert(dry!=assisted)
	copy.advance_offline(180.)
	assert(R.feed(copy,3))
	var actual: Vector3 = copy.Honey.forecast(copy,copy.Honey.gear(copy))
	assert(Vector3(dry.x,dry.y,dry.z).is_equal_approx(Vector3(actual.x,actual.y,actual.z*R.gain(copy,k))))
	copy.couplings[4] = 0
	assert(not is_finite(R.compare(copy,1,k).w))

func flower(n: int,bank: int,kind: int) -> int:
	for id in range(3*bank,3*bank+3):
		if R.kind(n,id)==kind: return id
	return -1

# Try all 27 opening forecasts, then match the remaining beds in
# opposite load order. Use the fastest qualifying pair completion.
func gold_order(s,n: int) -> Array:
	var best := INF
	var order := []
	for k in 3:
		for a in 3:
			for z in range(3,6):
				var q := R.compare(s,a,k,z)
				if not R.in_range(n,q.z) or q.w>=best: continue
				var lower := [0,1,2]
				var upper := [2,1,0]
				lower.erase(R.kind(n,a))
				upper.erase(R.kind(n,z))
				var picks := [[a,z]]
				for j in 2: picks.append([flower(n,0,lower[j]),flower(n,1,upper[j])])
				best = q.w
				order = [k,picks]
	assert(not order.is_empty(),str([n,R.gold_label(n)]))
	return order

func check_payout(s):
	var gold = s.simulation_copy()
	var plain = s.simulation_copy()
	plain.fleet.rain.erase("gilded")
	for copy in [gold,plain]: copy.advance_offline(240.)
	assert(not R.active(gold) and not R.active(plain))
	assert(absf(gold.brass-plain.brass-R.GOLD_REWARD)<.1)
	assert(gold.fleet.rain.beds==plain.fleet.rain.beds)
	assert(gold.fleet.rain.water==[2,2] and plain.fleet.rain.water==[1,1])

func join(t,n: int,k: int,orders: Array):
	var g = t.game
	var b = t.map.rain
	var s = g.state
	var r: Dictionary = s.fleet.rain
	var ids: Array = orders[k] if orders else [flower(n,0,k),flower(n,1,2-k)]
	var a: Vector2 = b.target(g,n,ids[k%2])
	var z: Vector2 = b.target(g,n,ids[1-k%2])
	var cash: float = s.brass
	var live := R.active(s)
	var before: Array = r.pump.duplicate()
	var angles := [R.lift(s,0),R.lift(s,1)]
	if not n and k==1:
		assert(live and not R.queue_open(s))
		assert(R.lesson(s)==Vector2i(ids[0],ids[1]))
		await t.capture("twins")
		t.pull(a,b.target(g,n,flower(n,0,2)))
		assert(not r.has("pair") and s.brass==cash and not R.queue_open(s))
	if not n and k==2:
		assert(live and R.queue_open(s))
		await t.capture("trained")
	t.click(a,true,false)
	t.move_to(z)
	assert(b.held==b.COMPARE+ids[k%2])
	if n==0 and k==0: await t.capture("join")
	if n==0 and k==1: await t.capture("link")
	if orders and n==10 and k==0: await t.capture("match")
	if orders and n==14 and k==0: await t.capture("full-terrace")
	if n==5 and k==1: await t.capture("lineup")
	t.click(z,false)
	assert(angles==[R.lift(s,0),R.lift(s,1)])
	if live:
		assert(r.get("pair",[])==ids and r.pump==before and s.brass==cash,str([n,ids,r.pump,b.notice]))
		if n in [0,5] and k==1:
			if n==0:
				var poor = s.simulation_copy()
				poor.brass = R.SEED
				R.collect(poor)
				for j in 2: poor.fleet.rain.angles[j] = TAU*R.turns(n,before[j])
				R.finish(poor)
				assert(not R.active(poor) and not poor.fleet.rain.has("pair"))
				assert(poor.brass==R.SEED and not R.queue_open(poor))
				var fallback = s.simulation_copy()
				fallback.fleet.rain.done = 5
				assert(R.queue_open(fallback))
			await t.capture("queued" if n else "learning")
			t.pull(z,z)
			assert(not r.has("pair") and s.brass==cash and (n>0 or not R.queue_open(s)))
			t.pull(z,a)
			assert(r.pair==ids)
			continuity(s)
	else:
		assert(r.pump==ids and is_equal_approx(cash-s.brass,2*R.SEED),str([n,ids,r.pump,b.notice]))
		if orders and not k:
			assert(R.gold_mask(s,n)==((1<<ids[0])|(1<<ids[1])))
			check_payout(s)
			if n==10: continuity(s)

func check_water(t):
	var g = t.game
	var b = t.map.rain
	var original = g.state
	var s = original.simulation_copy()
	g.state = s
	var n := R.count(s)
	var r: Dictionary = s.fleet.rain
	if r.kits.back()!=2: assert(R.fit(s,2))
	var a := flower(n,0,0)
	var z := flower(n,1,0)
	assert(R.connect_beds(s,a,z))
	for tick in 100:
		if R.fraction(s,0)>=.55: break
		s.advance(.5)
	assert(R.can_return(s,a) and R.can_return(s,z))
	assert(R.connect_beds(s,flower(n,0,2),flower(n,1,2)))
	assert(not R.gold_mask(s,n))
	var saved = s.simulation_copy()
	saved.advance_offline(300.)
	assert(R.gold_mask(saved,n)==((1<<r.pair[0])|(1<<r.pair[1])))
	t.wait_for_drive(0.)
	t.click(b.target(g,n,a),true,false)
	t.move_to(b.port(g,n,0))
	await t.capture("forego")
	t.click(b.port(g,n,0),false)
	assert(R.returning(s,0) and not R.blocked(s) and R.blocked(s,1))
	var spent = s.simulation_copy()
	spent.advance_offline(300.)
	assert(not R.gold_mask(spent,n) and saved.fleet.rain.beds==spent.fleet.rain.beds)
	t.wait_for_drive(0.)
	t.click(b.target(g,n,z),true,false)
	t.move_to(b.port(g,n,1))
	await t.capture("risk")
	t.click(b.port(g,n,1),false)
	assert(R.blocked(s))
	var control = s.simulation_copy()
	control.fleet.rain.erase("pair")
	for copy in [s,control]: copy.advance_offline(300.)
	assert(not r.has("pair") and not R.active(s) and r.beds[n]==((1<<a)|(1<<z)))
	assert(is_equal_approx(s.brass,control.brass) and r.water==[0,0])
	g.state = original
	t.wait_for_drive(0.)

func beds(t,start: float):
	var g = t.game
	var b = t.map.rain
	var s = g.state
	var r: Dictionary = s.fleet.rain
	var sent := 0
	var returns := 0
	var handoffs := 0
	var total := 0
	var args := OS.get_cmdline_user_args()
	var gold := "--gold" in args
	var kits := [0,0,0]
	var refits := 0
	for n in R.SIZE:
		var kit := 1 if (n/5+n%5)%3==2 and "--high" not in args else 2
		var center: Vector2 = b.hub(g,n)
		var orders := []
		if gold and n>=R.GOLD_FIRST:
			if n==10: await t.capture("offer")
			var choice := gold_order(s,n)
			orders = choice[1]
			kit = choice[0]
			kits[kit] += 1
			for id in orders[0]:
				pin(t,n,id)
				t.wait_for_drive(t.decision)
			if n in [10,11,12,13]: await t.capture("order%d"%n)
		if n==2:
			t.pull(b.card(2).get_center(),center)
			t.wait_for_drive(t.decision)
			var a: Vector2 = b.target(g,n,flower(n,0,2))
			var z: Vector2 = b.target(g,n,flower(n,1,2))
			var funds: float = s.brass
			t.click(a,true,false)
			t.move_to(z)
			await t.capture("overload")
			t.click(z,false)
			assert(not R.active(s) and s.brass==funds and "stall" in b.notice)
		if not R.fitted(s) or r.kits.back()!=kit: t.pull(b.card(kit).get_center(),center)
		assert(r.kits.back()==kit)
		t.wait_for_drive(t.decision)
		if n==10: await check_water(t)
		if not n:
			await t.capture("ready")
			var poor = s.simulation_copy()
			poor.brass = R.SEED
			assert(not R.connect_beds(poor,0,3) and poor.brass==R.SEED and not R.active(poor))
			assert(not R.connect_beds(s,0,2) and not R.active(s))
		var k := 0
		var review := 1 if "--refit" in args and not orders.is_empty() else -1
		var next_kit := -1
		for tick in 500:
			if n!=r.done: break
			# Plan the next pairing after the first opportunity to redirect water.
			var prepared := R.active(s) and maxf(R.fraction(s,0),R.fraction(s,1))>=.68
			if k==review and k<3 and not r.has("pair") and (prepared or not R.active(s)):
				review += 1
				for id in orders[k]:
					pin(t,n,id)
					move(t,t.decision)
				b.refresh(s,n,kit)
				var best: float = b.comparison(s,orders[k][0],kit,orders[k][1]).w
				for other in 3:
					var eta: float = b.comparison(s,orders[k][0],other,orders[k][1]).w
					if eta+t.decision<best:
						best = eta
						next_kit = other
				if n==10 and k==1: await t.capture("refit")
				continue
			if next_kit>=0 and not R.active(s):
				t.pull(b.card(next_kit).get_center(),center)
				assert(r.kits.back()==next_kit)
				kit = next_kit
				next_kit = -1
				refits += 1
				t.wait_for_drive(t.decision)
			if not R.active(s) or (prepared and next_kit<0 and k<3 and not r.has("pair") and (R.queue_open(s) or (n==0 and k==1))):
				assert(k<3)
				if R.active(s): handoffs += 1
				await join(t,n,k,orders)
				k += 1
				total += 1
				move(t,t.decision)
				continue
			if orders and n==10 and k==2 and r.has("pair") and not t.get_meta("gold_lift",false):
				t.set_meta("gold_lift",true)
				await t.capture("growing")
			if orders and n==14 and k==2 and not r.has("pair") and not t.get_meta("terrace_paid",false):
				t.set_meta("terrace_paid",true)
				await t.capture("terrace-paid")
			if orders and n==10 and k==2 and not r.has("pair") and not t.get_meta("gold_paid",false):
				t.set_meta("gold_paid",true)
				await t.capture("paid")
			var acted := false
			for j in 2:
				var id: int = r.pump[j]
				if id<0: continue
				var p: Vector2 = b.target(g,n,id)
				if n<2: assert(not R.can_share(s,id))
				if R.can_share(s,id) and R.kind(n,id)<2:
					if n==2 and sent==0: await t.capture("ridge")
					t.pull(p,b.port(g,n,1-j))
					assert(R.sent(s,j))
					if n==2 and sent==0: await t.capture("relief")
					sent += 1
					acted = true
				elif R.can_return(s,id) and ("--reuse" not in args or k==3 and not r.has("pair") or R.kind(n,id)==2):
					t.pull(p,b.port(g,n,j))
					assert(R.returning(s,j))
					returns += 1
					acted = true
				if acted: break
			if n==5 and k==2 and not r.has("pair") and R.fraction(s,0)>.3 and R.fraction(s,0)<.44 and not t.get_meta("captured_pair",false):
				t.set_meta("captured_pair",true)
				await t.capture("second")
			move(t,t.decision if acted else 1.)
		assert(n+1==r.done and r.beds[n]==63 and not r.has("pair"))
		if n==2: assert(sent>0)
		check(t)
	if "--refit" in args:
		assert(handoffs+refits<=60 and refits>0)
		print("Forecast refits | ",refits)
	else: assert(handoffs==60)
	assert(total==90 and sent>0 and returns>0)
	print("Gold pairs | ",r.get("gilded",{}).size()," | kits ",kits)
	if gold:
		assert(r.gilded.size()==20 and kits.min()>0)
		for n in range(10,30):
			for id in 6:
				var key := R.kind(n,id)+(5 if R.gold_mask(s,n)&(1<<id) else 0)
				assert(b.stations[n].plants[id].mesh==b.meshes[key])
		t.key(KEY_V)
		t.settle()
		await t.capture("garden")
		t.key(KEY_V)
		t.settle()
	await t.capture("bloom")
	print("PASS: Rainworks | %.2f seconds | %d pairs | %d queued | %d shared | %d returned"%[t.elapsed-start,total,handoffs,sent,returns])

func queue_one(t,n: int,id: int):
	var g = t.game
	var s = g.state
	var r: Dictionary = s.fleet.rain
	var b = t.map.rain
	var p: Vector2 = b.target(g,n,id)
	var to: Vector2 = b.port(g,n,id/3)
	var cash: float = s.brass
	var before := [R.lift(s,0),R.lift(s,1)]
	if n==5 and id==1:
		await t.capture("invite")
		t.pull(p,b.port(g,n,1))
		assert(not r.has("single"))
		var poor = s.simulation_copy()
		poor.brass = 0.
		assert(not R.reserve(poor,id))
		assert(not R.reserve(s,0) and not R.reserve(s,6))
	t.click(p,true,false)
	t.move_to(to)
	if n==5 and id==1: await t.capture("order")
	t.click(to,false)
	assert(r.get("single",-1)==id and not r.has("pair"),str([n,id,b.notice]))
	if n==5 and id==1:
		await t.capture("reserved")
		t.pull(p,p)
		assert(not r.has("single"))
		t.pull(b.target(g,n,2),to)
		assert(r.single==2)
		t.pull(p,to)
		assert(r.single==id)
		var poor = s.simulation_copy()
		poor.brass = 0.
		R.collect(poor)
		poor.fleet.rain.angles[0] = TAU*R.turns(n,0)
		R.finish(poor)
		assert(not R.active(poor) and not poor.fleet.rain.has("single") and poor.brass==0.)
		var parallel = s.simulation_copy()
		assert(R.feed(parallel,3) and parallel.fleet.rain.single==1)
		parallel.advance_offline(360.)
		assert(not R.active(parallel) and parallel.fleet.rain.beds[n]==11)
		assert(not parallel.fleet.rain.has("single"))
		var now = s.simulation_copy()
		assert(R.reserve(now,3) and R.feed(now,3) and not now.fleet.rain.has("single"))
		var both = s.simulation_copy()
		assert(R.connect_beds(both,1,3) and not both.fleet.rain.has("single"))
		assert(R.reserve(both,1) and not both.fleet.rain.has("pair"))
	if n==10 and id==1:
		var jump = s.simulation_copy()
		assert(R.reserve(jump,5))
		var water: Array = jump.fleet.rain.water.duplicate()
		water[0] += 1
		var projected := R.remaining_time(jump,2,1,water)
		var predicted := R.compare(jump,5,2)
		R.collect(jump)
		jump.fleet.rain.angles[0] = TAU*R.turns(n,0)
		R.finish(jump)
		assert(jump.fleet.rain.pump==[-1,5] and jump.fleet.rain.reuse[1])
		R.collect(jump)
		jump.fleet.rain.angles[1] = TAU*R.turns(n,5)
		R.finish(jump)
		assert(is_equal_approx(projected,predicted.w+R.solo_time(jump,2)))
	if (n==5 and id==1) or (n==10 and id==3): continuity(s)
	assert(s.brass==cash and before==[R.lift(s,0),R.lift(s,1)])

func arm_valve(t,n: int,probe: bool):
	var g = t.game
	var b = t.map.rain
	var s = g.state
	var r: Dictionary = s.fleet.rain
	var j := R.donor_bank(s)
	assert(j>=0 and R.demand(s,j)<=R.demand(s,1-j))
	var id: int = r.pump[j]
	var a: Vector2 = b.target(g,n,id)
	var z: Vector2 = b.port(g,n,1-j)
	var water: Array = r.water.duplicate()
	var load := R.load_at(s)
	var phase := [R.lift(s,0),R.lift(s,1)]
	var after := load-R.SHARE_RELIEF*R.demand(s,1-j)
	assert(R.can_route(s,id) and not R.can_share(s,id))
	if probe:
		await t.capture("before-valve")
		t.click(a,true,false)
		t.move_to(z)
		await t.capture("setting-valve")
		t.click(z,false,false)
		assert(R.valve(s)==id and not R.cancel_valve(s,r.pump[1-j]))
		t.pull(a,a)
		assert(R.valve(s)<0 and load==R.load_at(s) and r.water==water)
		t.pull(a,z)
		t.pull(z,z)
		assert(r.park==1-j and R.valve(s)<0 and not R.sent(s,j) and r.water==water)
		t.pull(z,z)
	t.pull(a,z)
	assert(R.valve(s)==id and not R.route(s,id) and not R.route(s,r.pump[1-j]))
	assert(is_equal_approx(R.load_at(s),load) and phase==[R.lift(s,0),R.lift(s,1)])
	if R.automatic(s) and not water[j]:
		var bonus := bool(R.gold_mask(s,n) & (1<<id))
		assert(R.next_water(s,r.pump[1-j])==bonus)
		var released = s.simulation_copy()
		assert(R.cancel_valve(released,id) and R.next_water(released,r.pump[1-j]))
	if probe:
		continuity(s)
		# A braked donor can no longer catch a nearly finished partner.
		var late = s.simulation_copy()
		assert(R.brake(late,j))
		for tick in 600:
			if R.fraction(late,1-j)>.9: break
			late.advance(.25)
		assert(R.brake(late,j) and not R.route(late,id))
		var copy = s.simulation_copy()
		var h: Dictionary = copy.fleet.hive
		var at := R.turns(n,id)*TAU*R.VALVE
		assert(is_equal_approx((h.stop-h.start)*R.gain(copy,r.kits.back())+phase[j],at))
		assert(copy.Honey.shift(copy,(copy.Honey.gear(copy)+1)%3))
		assert(R.valve(copy)==id and is_equal_approx((h.stop-h.start)*R.gain(copy,r.kits.back())+R.lift(copy,j),at))
		copy.couplings[4] = 0
		copy.advance_offline(180.)
		assert(R.valve(copy)==id and not R.sent(copy,j))
		t.wait_for_drive(0.)
		await t.capture("valve")
	for step in 180:
		if R.valve(s)<0: break
		assert(R.fraction(s,j)<R.VALVE and is_equal_approx(R.load_at(s),load))
		move(t,.25)
	assert(R.sent(s,j) and R.assisted(s,1-j) and R.valve(s)<0)
	assert(R.fraction(s,j)>=R.VALVE and is_equal_approx(R.load_at(s),after) and r.water==water)
	if probe: await t.capture("flowing")

func partners(t,start: float):
	var g = t.game
	var b = t.map.rain
	var s = g.state
	var r: Dictionary = s.fleet.rain
	var errors := []
	var first_errors := []
	var valves := "--valves" in OS.get_cmdline_user_args()
	var armed := 0
	var assisted := "--return-valves" in OS.get_cmdline_user_args()
	var returned := 0
	var ahead := 0
	var picked := [0,0,0]
	var poor = s.simulation_copy()
	poor.brass = R.PRICE[0]+2*R.SEED-1
	b.refresh(poor,0,-1)
	assert(b.partner(poor,0)==Vector2i(-1,-1))
	poor.brass += 1
	assert(b.partner(poor,0).y==0)
	for n in R.SIZE:
		for i in 3:
			assert(n==r.done and not R.active(s))
			var from_bank := (i+n)%2
			var first := -1
			var choice_pair := Vector2i(-1,-1)
			b.refresh(s,n,r.kits.back() if R.fitted(s) else -1)
			for kind in 3:
				var id := flower(n,from_bank,(kind+n+i)%3)
				if not b.vacant(s,id): continue
				if id not in b.pins:
					pin(t,n,id)
					t.wait_for_drive(t.decision)
				var choice: Vector2i = b.partner(s,id)
				if choice.y<0: continue
				choice_pair = choice
				first = id
				if not R.gold_available(s) or R.in_range(n,R.compare(s,id,choice_pair.y,choice_pair.x).z): break
			assert(first>=0,str([n,i,r.beds[n]]))
			assert(first in b.pins)
			if not i and n in [0,2,10,13]: await t.capture("partner%d"%n)
			if choice_pair.x not in b.pins:
				pin(t,n,choice_pair.x)
				t.wait_for_drive(t.decision)
			var kit := choice_pair.y
			assert(b.partner(s,choice_pair.x,first).y==kit)
			if not i and n in [0,2,10,13]: await t.capture("both%d"%n)
			if not R.fitted(s) or kit!=r.kits.back():
				t.pull(b.card(kit).get_center(),b.hub(g,n))
				t.wait_for_drive(t.decision)
			assert(kit==r.kits.back())
			picked[kit] += 1
			var q := R.compare(s,first,kit,choice_pair.x)
			var cash: float = s.brass
			t.pull(b.target(g,n,first),b.target(g,n,choice_pair.x))
			assert(R.active(s) and s.brass==cash-2*R.SEED and r.pump.has(first) and r.pump.has(choice_pair.x))
			var began: float = t.elapsed
			if valves and n>=5:
				move(t,t.decision)
				await arm_valve(t,n,not armed)
				armed += 1
			var elapsed: float = t.elapsed-began
			for step in 700:
				if not R.active(s): break
				if valves and assisted and -1 not in r.pump:
					var bank := R.return_bank(s)
					if bank>=0:
						var bed: int = r.pump[bank]
						if returned==0: await t.capture("return-water")
						t.pull(b.target(g,n,bed),b.port(g,n,bank))
						assert(R.returning(s,bank))
						returned += 1
					elif i==1 and n>=10 and b.pins==[-1,-1] and (R.can_return(s,r.pump[0]) or R.can_return(s,r.pump[1])):
						var plan: Vector2i = b.last_pair(s)
						assert(plan.x>=0 and plan.y>=0)
						if n==20: await t.capture("save-water")
						pin(t,n,plan.x)
						move(t,t.decision)
						pin(t,n,plan.y)
						move(t,t.decision)
						if n==20:
							await t.capture("last-pair")
							var copy = s.simulation_copy()
							var price: float = copy.brass
							assert(R.connect_beds(copy,plan.x,plan.y) and copy.brass==price)
							continuity(copy)
							# Isolate the payment from brass earned while turning.
							var stop = copy.simulation_copy()
							R.collect(stop)
							for j in 2: stop.fleet.rain.angles[j] = TAU*R.turns(n,r.pump[j])
							R.finish(stop)
							assert(stop.brass==price-2*R.SEED and stop.fleet.rain.pump==[plan.x,plan.y])
							for tick in 200:
								if not copy.fleet.rain.has("pair"): break
								copy.advance(.5)
							assert(copy.fleet.rain.pump==[plan.x,plan.y] and true in copy.fleet.rain.reuse)
						ahead += 1
				var dt := 1. if R.fraction(s,0)<.8 and R.fraction(s,1)<.8 and -1 not in r.pump else .25
				move(t,dt)
				elapsed += dt
			assert(not R.active(s),str([n,i,kit,q]))
			if valves:
				assert(R.valve(s)<0 and not r.get("assist",0) and not r.get("sent",0))
				continue
			assert(elapsed<55.,str([n,i,first,choice_pair,elapsed,q]))
			errors.append(absf(elapsed-q.w))
			first_errors.append(absf(elapsed-minf(R.turns(n,first),R.turns(n,choice_pair.x))*60./q.z))
		assert(n+1==r.done)
	if valves:
		if assisted:
			print("Planned last pairs | ",ahead)
			assert(returned>=40 and ahead>=15)
		print("Armed valves | ",armed," | returns ",returned," | gold ",r.get("gilded",{}).size())
		assert(armed==75 and r.gilded.size()==20)
		print("PASS: Rainworks partners with valves | %.2f seconds"%[t.elapsed-start])
		return
	errors.sort()
	first_errors.sort()
	print("Pair errors | first p95 %.2f s | both p95 %.2f s | max %.2f s"%[first_errors[85],errors[85],errors.back()])
	print("Partner route | ",picked," | gold ",r.get("gilded",{}).size())
	assert(r.gilded.size()==20 and errors[85]<first_errors[85] and errors.back()<.55)
	print("PASS: Rainworks partners | %.2f seconds"%[t.elapsed-start])

func play(t):
	var g = t.game
	var b = t.map.rain
	var s = g.state
	var fast: bool = t.decision==1.
	var start: float = t.elapsed
	if fast: t.key(KEY_Z)
	else:
		t.key(KEY_Q)
		t.settle()
		t.visit(b.LINK.get_center())
	t.settle()
	assert(b.inside and R.open(s))
	var r: Dictionary = s.fleet.rain
	var poor = s.simulation_copy()
	poor.brass = 0.
	assert(not R.fit(poor,0) and not R.feed(s,0))
	assert(b.lines.size()==6)
	check(t)
	await t.capture("rain")
	if "--partners" in OS.get_cmdline_user_args():
		await partners(t,start)
		return
	if "--prime" in OS.get_cmdline_user_args(): await prime_check(t)
	if "--pairs" in OS.get_cmdline_user_args():
		await beds(t,start)
		return
	share = t.hands_on or "--share" in OS.get_cmdline_user_args()
	var shared := 0
	var reused := 0
	var automatic := 0
	var returned := 0
	var stops := 0
	var plans := [0,0,0]
	var solo := "--solo" in OS.get_cmdline_user_args()
	var solo_errors := []
	var relief := solo and "--returns" in OS.get_cmdline_user_args()
	var reserve := solo and "--reserve" in OS.get_cmdline_user_args()
	var starts := 0
	var compare := "--compare" in OS.get_cmdline_user_args()
	var errors := []
	var chosen: Vector4
	var began := 0.
	for n in R.SIZE:
		assert(n==r.done and not R.fitted(s))
		var center: Vector2 = b.hub(g,n)
		for id in 6: assert(Rect2(55,108,687,551).has_point(b.target(g,n,id)),str([n,id,b.target(g,n,id)]))
		var kit := (1 if (n/5+n%5)%3==2 else 2) if fast else n%3
		if compare:
			assert(not fast and not t.fieldwork)
			# Use the fastest forecast for a lower-bank lotus at each station.
			var lotus := posmod(2-n,3)
			pin(t,n,lotus)
			b.refresh(s,n,-1)
			var best := INF
			for k in 3:
				var q: Vector4 = b.comparison(s,lotus,k)
				if q.w<best:
					best = q.w
					kit = k
			if n==2:
				await t.capture("compare")
				var upper := 3
				while R.kind(n,upper)!=2: upper += 1
				pin(t,n,upper)
				for k in 3:
					var pair: Vector4 = b.comparison(s,lotus,k,upper)
					var copy = s.simulation_copy()
					assert(R.fit(copy,k) and R.feed(copy,lotus) and R.feed(copy,upper))
					var actual: Vector3 = copy.Honey.forecast(copy,copy.Honey.gear(copy))
					assert(Vector3(pair.x,pair.y,pair.z).is_equal_approx(Vector3(actual.x,actual.y,actual.z*R.gain(copy,k))))
					assert(is_finite(pair.w)==(k!=2))
				await t.capture("pair")
				var p: Vector2 = b.target(g,n,upper)
				t.pull(p,p)
				assert(b.pins==[lotus,-1])
				t.click(b.card(kit).get_center(),true,false)
				t.move_to(center+Vector2(125,26))
				await t.capture("pitch")
				t.click(center+Vector2(125,26),false,false)
				assert(not R.fitted(s))
			assert(is_finite(best))
		if solo:
			assert(not fast and not compare and not t.fieldwork)
			var original: Array = r.water.duplicate()
			b.refresh(s,n,-1)
			var options: Array = b.solo_times(s)
			kit = options.find(options.min())
			assert(is_finite(options[kit]) and r.water==original)
			if n==0:
				var off = s.simulation_copy()
				off.couplings[4] = 0
				assert(not is_finite(R.solo_time(off,kit)))
			if n==12: await t.capture("options")
		plans[kit] += 1
		var before: float = s.brass
		if n==0:
			t.pull(b.card((kit+1)%3).get_center(),center)
			assert(R.fitted(s))
		assert(R.price(s,kit)==R.PRICE[kit]-roundi(before-s.brass))
		t.pull(b.card(kit).get_center(),center)
		assert(R.price(s,kit)==0)
		assert(r.kits.back()==kit and absf(s.brass-before+R.PRICE[kit])<.01)
		t.wait_for_drive(t.decision)
		check(t)
		if n==0: await t.capture("fitted")
		if n==2 and fast: await test_stall(t,s)
		var remaining := R.solo_time(s,kit) if solo else 0.
		var station: float = t.elapsed
		var before_solo := remaining
		for tick in 800:
			if r.done!=n: break
			var did := false
			for j in 2:
				if r.pump[j]>=0: continue
				if not fast and R.active(s): continue
				var next := -1
				for k in 3:
					var id := 3*j+k
					if r.beds[n] & (1<<id): continue
					if next<0 or (fast and priority(n,id)<priority(n,next)): next = id
				if next<0: continue
				if compare:
					pin(t,n,next)
					b.refresh(s,n,kit)
					chosen = b.comparison(s,next,kit)
					began = t.elapsed
				var funds: float = s.brass
				b.refresh(s,n,kit)
				var predicted: Vector3 = b.bed_reading(s,next)
				assert(predicted.is_equal_approx(R.preview(s,next)))
				if n==2 and j==1 and r.beds[n]==0:
					t.click(b.port(g,n,j),true,false)
					t.move_to(b.target(g,n,next))
					await t.capture("pressure")
					t.click(b.target(g,n,next),false)
				else: t.pull(b.port(g,n,j),b.target(g,n,next))
				var actual: Vector3 = s.Honey.forecast(s,s.Honey.gear(s))
				if solo:
					remaining -= 60.*R.turns(n,next)/(actual.z*R.gain(s,kit))
					assert(not is_finite(R.solo_time(s,kit)))
				if compare:
					assert(Vector3(chosen.x,chosen.y,chosen.z).is_equal_approx(Vector3(actual.x,actual.y,actual.z*R.gain(s,kit))))
				assert(actual.is_equal_approx(predicted),str([n,j,predicted,actual]))
				assert(r.pump[j]==next and absf(s.brass-funds+R.SEED)<.01,str([n,j,next,b.notice]))
				assert(not R.fit(s,(kit+1)%3) and not R.feed(s,next))
				assert(not R.return_flow(s,next))
				if r.reuse[j]:
					assert(n>=10)
					automatic += 1
					reused += 1
				move(t,.1)
				if n==0 and j==1 and r.beds[n]==0:
					var p: Vector2 = b.port(g,n,0)
					t.pull(p,p)
					assert(r.park==0)
					var arc := R.lift(s,0)
					move(t,2.)
					assert(r.park==0 and R.lift(s,0)==arc)
					continuity(s)
					t.pull(p,p)
					assert(r.park==-1)
				did = true
				break
			if did: continue
			if compare and R.active(s) and b.pins==[-1,-1]:
				var current: int = maxi(r.pump[0],r.pump[1])
				if current<5 and R.fraction(s,current/3)>=.5:
					pin(t,n,current+1)
					if n==10 and current==0: runoff_check(b,s,n,kit)
					if n==21 and current==2: await t.capture("next")
			if fast:
				for j in 2:
					if r.water[j] and r.pump[1-j]>=0 and not r.reuse[1-j]:
						var load := R.load_at(s)
						t.pull(b.port(g,n,j),b.port(g,n,1-j))
						assert(r.reuse[1-j] and R.load_at(s)<load)
						reused += 1
						if reused==1: await t.capture("runoff")
						if reused==3: continuity(s)
			if fast and share:
				for j in 2:
					var id: int = r.pump[j]
					if n<5 or R.fraction(s,j)<.30: assert(not R.can_share(s,id))
					if not R.can_share(s,id): continue
					var last: bool = ((r.beds[n]>>(3*j)) & 7) in [3,5,6]
					if not last and R.kind(n,id)>=R.kind(n,r.pump[1-j]): continue
					if last and R.kind(n,r.pump[1-j])!=2: continue
					if not shared:
						var braked = s.simulation_copy()
						assert(R.brake(braked,1-j) and not R.share(braked,id))
						assert(R.brake(braked,1-j) and R.can_share(braked,id))
					var arc := R.lift(s,j)
					var predicted := R.forecast(s,-R.demand(s,1-j)*R.SHARE_RELIEF)
					var from: Vector2 = b.target(g,n,id)
					var to: Vector2 = b.port(g,n,1-j)
					if shared==0 and OS.get_environment("CROSSFLOW_FILM"):
						await film_crossflow(t,OS.get_environment("CROSSFLOW_FILM"),from,to,1-j)
					t.click(from,true,false)
					t.move_to(from.lerp(to,.75))
					assert(b.held==20+id)
					if shared==0: await t.capture("share")
					t.click(to,false,false)
					assert(R.sent(s,j) and R.assisted(s,1-j) and not R.share(s,id))
					assert(not R.share(s,r.pump[1-j]))
					assert(R.lift(s,j)==arc and not R.return_flow(s,r.pump[j]))
					assert(predicted.is_equal_approx(s.Honey.forecast(s,s.Honey.gear(s))))
					if shared==0:
						continuity(s)
						await t.capture("shared")
					shared += 1
			if fast or t.fieldwork or relief:
				for j in 2:
					var id: int = r.pump[j]
					if not R.can_return(s,id): continue
					if relief:
						if R.reserve_for(s,j)>=0:
							var now := R.forecast(s,0.)
							var after := R.forecast(s,-R.demand(s,j)*R.RETURN_RELIEF)
							var delta := R.return_gain(s,id,now.z,after.z)-R.runoff_cost(s,id)
							if n<10 or delta<.5:
								if n>=10 and delta<-.5 and not t.get_meta("kept",false):
									t.set_meta("kept",true)
									await t.capture("reserve")
								continue
							if not t.get_meta("early_return",false):
								t.set_meta("early_return",true)
								await t.capture("early-return")
						var cost := R.runoff_cost(s,id)
						remaining += cost
						var gain_now := R.return_gain(s,id,R.forecast(s,0.).z,R.forecast(s,-R.demand(s,j)*R.RETURN_RELIEF).z)
						before_solo += cost-gain_now
						if not returned: await t.capture("relieve")
					# Save light-bed runoff for the heavier opposite bank.
					var bank: int = (r.beds[n]>>(3*j)) & 7
					if fast and R.kind(n,id)!=2 and bank not in [3,5,6]: continue
					if t.fieldwork and n>=10 and j==0: continue
					var drop := R.demand(s,j)*R.RETURN_RELIEF
					var before_load := R.load_at(s)
					var preview := R.forecast(s,-drop)
					var arc := R.lift(s,j)
					var from: Vector2 = b.target(g,n,id)
					var to: Vector2 = b.port(g,n,j)
					if not returned:
						t.pull(from,b.port(g,n,1-j))
						assert(not R.returning(s,j) and R.load_at(s)==before_load)
					t.click(from,true,false)
					assert(b.held==20+id,str([n,j,id,b.held,from]))
					t.move_to(from.lerp(to,.57))
					if returned==4: await t.capture("return-preview")
					if returned==10: await t.capture("return-choice")
					t.click(to,false,false)
					assert(R.returning(s,j) and not R.return_flow(s,id))
					assert(is_equal_approx(before_load-drop,R.load_at(s)) and R.lift(s,j)==arc)
					assert(preview.is_equal_approx(s.Honey.forecast(s,s.Honey.gear(s))))
					if returned==4:
						continuity(s)
						await t.capture("return-open")
					returned += 1
			if not R.active(s): break
			if s.Honey.forecast(s,s.Honey.gear(s)).z==0:
				var p: Vector2 = b.port(g,n,0)
				t.pull(p,p)
				assert(r.park==0)
				stops += 1
			if n==8 and tick==9 and fast and OS.get_environment("RAIN_FILM"):
				await film(t,OS.get_environment("RAIN_FILM"))
			if n==12 and tick==24: await t.capture("garden-lift")
			var upcoming := -1
			var expected := Vector4.ZERO
			if reserve and R.queue_open(s):
				var live := maxi(r.pump[0],r.pump[1])
				if live>=0 and live<5 and not r.has("single") and R.fraction(s,live/3)>=.45:
					await queue_one(t,n,live+1)
				upcoming = r.get("single",-1)
				if upcoming>=0: expected = R.compare(s,upcoming,kit)
			move(t,1. if fast else 2.)
			if upcoming>=0 and not r.has("single"):
				assert(r.pump[upcoming/3]==upcoming and R.active(s))
				var actual: Vector3 = s.Honey.forecast(s,s.Honey.gear(s))
				assert(Vector3(expected.x,expected.y,expected.z).is_equal_approx(Vector3(actual.x,actual.y,actual.z*R.gain(s,kit))))
				remaining -= expected.w
				starts += 1
				if r.reuse[upcoming/3]:
					automatic += 1
					reused += 1
				if starts==1: await t.capture("started")
			if compare and not R.active(s):
				errors.append(absf(t.elapsed-began-chosen.w))
		if solo:
			var elapsed: float = t.elapsed-station
			assert(absf(remaining)<.01,str([n,remaining]))
			solo_errors.append(absf(elapsed-before_solo))
		assert(not R.returning(s,0) and not R.returning(s,1))
		assert(not r.get("sent",0) and not r.get("assist",0))
		assert(r.done==n+1 and r.beds[n]==63,str([n,r.pump,r.load,r.beds[n]]))
		check(t)
		if n%5==4: print("Terrace ",n/5+1," | ",t.elapsed-start," | ",s.brass)
	if share and fast:
		# The full route can cross the sharing threshold one tick earlier
		# than the fixed chapter start. All 46 returns must still succeed.
		assert(shared in ([43,44] if t.hands_on else [43]) and returned==46,str([shared,returned]))
	elif relief: assert(returned>90 and t.get_meta("kept",false))
	else: assert(returned>=60 if fast or t.fieldwork else returned==0)
	if compare:
		errors.sort()
		assert(errors.size()==180 and errors.back()<2.25)
		print("Rainworks estimates | ",errors.size()," lifts | median ",errors[90]," | p95 ",errors[171]," | worst ",errors.back())
	if reserve:
		print("Rainworks single handoffs | ",starts)
		assert(starts==125)
	if solo:
		solo_errors.sort()
		print("Solo timing errors | median ",solo_errors[15]," | max ",solo_errors.back())
		assert(solo_errors.size()==30 and solo_errors.back()<13.)
	print("Rainworks shared ",shared)
	print("Rainworks returns ",returned," | automatic runoff ",automatic)
	if fast: assert(automatic>0)
	assert(not R.fit(s,0) and not R.feed(s,0))
	await t.capture("bloom")
	t.key(KEY_V)
	t.settle()
	assert(b.batches.size()>0)
	t.wait_for_drive(.25)
	for batch in b.batches:
		assert(batch.visible and batch.multimesh.visible_instance_count==batch.parts.size())
		if DisplayServer.get_name()=="headless": continue
		for j in batch.live.size():
			assert(batch.multimesh.get_instance_transform(j).is_equal_approx(batch.live[j].global_transform))
	await t.capture("terraces")
	if t.output:
		var calls := RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME
		var faces := RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME
		var wide_calls := RenderingServer.get_rendering_info(calls)
		var wide_faces := RenderingServer.get_rendering_info(faces)
		b.ungroup()
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var individual := RenderingServer.get_rendering_info(calls)
		print("Rainworks overview draws | individual ",individual," | grouped ",wide_calls," | primitives ",wide_faces)
		assert(wide_calls<individual and wide_faces==RenderingServer.get_rendering_info(faces))
		t.wait_for_drive(0.)
	t.key(KEY_ESCAPE)
	t.settle()
	print("PASS: Rainworks | %.2f seconds | %.2f cumulative | %s kits | %d reused | %d brakes"%[t.elapsed-start,t.crown+t.elapsed,plans,reused,stops])

func priority(n: int,id: int) -> int:
	var k := R.kind(n,id)
	if share and n>=5 and id>=3 and (n/5+n%5)%3==2: return [2,0,1][k]
	if id>=3 and (n/5+n%5)%3==2: return [0,2,1][k]
	return k


# Same station order, kits, initial water and bed pairs on both routes.
# Advance the real governor until both pumps stop, sampled at 250 ms.
func inlet_route(start,train: bool) -> float:
	var s = start.simulation_copy()
	var r: Dictionary = s.fleet.rain
	var seconds := 0.
	var reused := 0
	for station in 10:
		if station: assert(R.fit(s,0))
		for bed in 3:
			if not station and not bed and train:
				assert(R.feed(s,0,true) and R.feed(s,3,true))
			else:
				assert(R.connect_beds(s,bed,bed+3),str([station,bed,R.pairing(s,bed,bed+3)]))
				reused += r.reuse.count(true)
			assert(R.automatic(s)==train)
			for tick in 1200:
				if not R.active(s): break
				s.advance(.25)
				seconds += .25
			assert(not R.active(s))
		assert(r.done==station+1)
	assert(R.automatic(s) and reused==(42 if train else 0),str(reused))
	return seconds

func prime_check(t):
	var g = t.game
	var b = t.map.rain
	var original = g.state
	var s = original.simulation_copy()
	g.state = s
	# Reach the first ridge with two real harvests.
	for n in 2:
		assert(R.fit(s,0))
		for id in 6:
			assert(R.feed(s,id))
			s.advance_offline(180.)
	assert(R.count(s)==2 and R.fit(s,2))
	var r: Dictionary = s.fleet.rain
	var lotus := [-1,-1]
	var flax := -1
	for id in 6:
		if R.kind(2,id)==2: lotus[id/3] = id
		if R.kind(2,id)==0 and id<3: flax = id
	assert(not R.feed(s,lotus[1],true))
	assert(R.feed(s,flax))
	s.advance_offline(180.)
	assert(r.water==[1,0] and R.feed(s,lotus[0]))
	t.wait_for_drive(0.)
	t.settle()
	var a: Vector2 = b.reservoir(g,2,0)
	var dest: Vector2 = b.target(g,2,lotus[1])
	var funds: float = s.brass
	var arc := R.lift(s,0)
	await t.capture("stored")
	t.pull(a,b.target(g,2,flax))
	t.pull(a,a)
	assert(s.brass==funds and r.water==[1,0] and r.pump[1]<0)
	s.brass = R.SEED-1
	t.pull(a,dest)
	assert(r.water==[1,0] and r.pump[1]<0)
	s.brass = funds
	b.refresh(s,2,2)
	var cold: Vector3 = b.bed_reading(s,lotus[1])
	var warm: Vector3 = b.bed_reading(s,lotus[1],true)
	assert(cold.z==0. and warm.z>0.,str([cold,warm]))
	t.click(a,true,false)
	assert(b.held==b.RESERVOIR)
	t.move_to(dest)
	await t.capture("prime")
	t.click(dest,false,false)
	assert(s.brass==funds-R.SEED and r.water==[0,0] and r.reuse[1])
	assert(r.pump==lotus and is_equal_approx(R.lift(s,0),arc))
	assert(not R.automatic(s) and r.primed==2)
	assert(warm.is_equal_approx(s.Honey.forecast(s,s.Honey.gear(s))))
	assert(not R.feed(s,lotus[1],true))
	g._process(1.)
	await t.capture("primed")
	continuity(s)
	s.advance_offline(360.)
	assert(not R.active(s) and r.water==[1,1])
	# Reverse the route, using the other reservoir on the remaining iris.
	g._process(0.)
	var iris: int = 3-flax-lotus[0]
	var back: Vector2 = b.reservoir(g,2,1)
	t.pull(back,b.target(g,2,lotus[0]))
	assert(r.water==[1,1] and r.pump==[-1,-1])
	t.pull(back,b.target(g,2,iris))
	assert(r.water==[1,0] and r.reuse[0] and r.pump[0]==iris)
	assert(R.feed(s,4 if lotus[1]==3 else 3))
	g._process(0.)
	assert(R.automatic(s) and r.primed==3)
	assert(r.water==[0,0] and r.reuse==[true,true])
	continuity(s)
	print("Rainworks priming | two lotus lifts | ",cold," → ",warm)
	g.state = original
	t.wait_for_drive(0.)
	t.settle()

func test_stall(t,s):
	var b = t.map.rain
	var copy = s.simulation_copy()
	assert(R.fit(copy,2))
	for j in 2:
		for id in range(3*j,3*j+3):
			if R.kind(2,id)!=2: continue
			b.refresh(copy,2,2)
			var predicted: Vector3 = b.bed_reading(copy,id)
			assert((predicted.z==0.)==(j==1))
			if j==1 and t.output:
				t.game.state = copy
				t.wait_for_drive(0.)
				# Don't count this inspection as a campaign gesture.
				var pointer: Vector2 = t.map.pointer
				assert(b.press(t.game,b.port(t.game,2,j)))
				t.map.pointer = b.target(t.game,2,id)
				await t.capture("stall-warning")
				b.held = -1
				t.map.pointer = pointer
				t.game.state = s
				t.wait_for_drive(0.)
			assert(R.feed(copy,id))
			assert(copy.Honey.forecast(copy,copy.Honey.gear(copy)).is_equal_approx(predicted))
	assert(copy.Honey.forecast(copy,copy.Honey.gear(copy)).z==0.)
	copy.advance_offline(10.)
	assert(R.active(copy))
	assert(R.brake(copy,0))
	copy.advance_offline(360.)
	assert(not R.active(copy) and copy.fleet.rain.park==-1)

# Inspect the live HUD and clutch with a separate copy of the chapter.
func film_crossflow(t,folder: String,source: Vector2,dest: Vector2,receiver: int):
	var g = t.game
	var b = t.map.rain
	var original = g.state
	var pointer: Vector2 = t.map.pointer
	DirAccess.make_dir_recursive_absolute(folder)
	g.state = original.simulation_copy()
	var stopped := 0.
	for i in 180:
		if i==12: b.press(g,source)
		t.map.pointer = source.lerp(dest,smoothstep(12.,48.,i))
		if i==56:
			b.release(g,dest)
			assert(R.assisted(g.state,receiver))
		if i in [100,130]:
			b.press(g,dest)
			b.release(g,dest)
			if i==100: stopped = R.lift(g.state,receiver)
		g._process(1./30.)
		if i>=100 and i<130: assert(is_equal_approx(stopped,R.lift(g.state,receiver)))
		if i>130: assert(R.lift(g.state,receiver)>stopped)
		await RenderingServer.frame_post_draw
		var image: Image = t.root.get_texture().get_image()
		assert(image.save_jpg(folder.path_join("%03d.jpg"%i),.96)==OK)
	g.state = original
	t.map.pointer = pointer
	b.notice = ""
	g._process(0.)

func film(t,folder: String):
	var g = t.game
	var b = t.map.rain
	var original = g.state
	var elapsed: float = t.elapsed
	var focus: Vector3 = g.focus
	var pose := Vector3(g.yaw,g.pitch,g.zoom)
	DirAccess.make_dir_recursive_absolute(folder)
	g.state = original.simulation_copy()
	g.hud.hide()
	var costs := []
	for i in 240:
		move(t,1./30.)
		var u := smoothstep(0.,239.,i)
		g.yaw = lerpf(-.78,.29,u)
		g.pitch = lerpf(.68,1.14,u)
		g.zoom = lerpf(9.5,15.,u)
		g.focus = b.root.global_position+b.axis(t.map,8)+Vector3(-1.6,.8,-1.3)
		g.update_camera()
		await RenderingServer.frame_post_draw
		var image: Image = t.root.get_texture().get_image()
		assert(image.save_jpg(folder.path_join("%03d.jpg"%i),.93)==OK)
		costs.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	costs.sort()
	print("Rainworks draws | median ",costs[120]," | p95 ",costs[228])
	g.state = original
	g.focus = focus
	g.yaw = pose.x
	g.pitch = pose.y
	g.zoom = pose.z
	t.elapsed = elapsed
	g.hud.show()
	g.update_camera()
	t.wait_for_drive(0.)
