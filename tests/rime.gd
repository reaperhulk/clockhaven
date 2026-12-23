extends RefCounted
const E = preload("res://ember.gd")
const R = preload("res://rime.gd")
var gauge = preload("res://tests/delta.gd").new()

func motion(t,dt: float):
	var s = t.game.state
	var b = t.map.ridge
	var prev = t.map.sunpress.gears.back()
	var start: float = s.Honey.travel(s)
	var initial := R.angles(s)
	var angle: float = b.line.back().rotation.y
	var completed := R.count(s)
	var mode: int = s.fleet.rime.mode
	t.wait_for_drive(dt)
	var delta: float = (s.Honey.travel(s)-start)*R.ratio(s)
	var phase := R.angles(s)
	assert(absf(phase[0]-initial[0]-delta)<.00001)
	assert(absf(angle_difference(angle+delta,b.line.back().rotation.y))<.0001)
	if completed==R.count(s):
		var locked := 1+mode
		assert(absf(initial[locked]-phase[locked])<.00001)
		assert(absf(phase[3-locked]-initial[3-locked]-R.RATIO[mode]*delta)<.00001)
	for j in 5:
		gauge.mesh(prev,b.line[j],112 if not j else 32,32)
		prev = b.line[j]
	for k in 3:
		var theta := k*TAU/3
		var wheel = b.planets[k]
		assert(wheel.position.distance_to(Vector3.BACK.rotated(Vector3.UP,theta)*2.1)<.0001)
		var expected: float = t.map.city.mesh_phase(theta,phase[0]-phase[2],24,18)
		assert(absf(angle_difference(expected,wheel.rotation.y))<.0001)
		var contact: float = 60.*(theta+phase[2]-phase[1])-18.*(theta-wheel.rotation.y)
		assert(absf(angle_difference(contact,PI))<.0001)

func check_save(s):
	var a = s.simulation_copy()
	if OS.get_environment("NORTH_SAVE_TEST")=="1":
		assert(s.save_game()==OK)
		a = s.get_script().new()
		a.restore(0.)
		# ConfigFile rounds floating point angles and hoist lengths.
		var saved: Dictionary = a.fleet.rime
		var live: Dictionary = s.fleet.rime
		assert(R.trained(a)==R.trained(s) and R.automatic(a)==R.automatic(s))
		assert(saved.get("warmups",0)==live.get("warmups",0))
		for field in ["order","tiers","mode","pins"]: assert(saved[field]==live[field])
		assert(saved.jobs.size()==live.jobs.size())
		for j in live.jobs.size():
			for field in live.jobs[j]:
				if field in ["weight","hoist"]:
					assert(absf(saved.jobs[j][field]-live.jobs[j][field])<.000001)
				else:
					assert(saved.jobs[j][field]==live.jobs[j][field])
		for k in 3: assert(absf(R.angles(s)[k]-R.angles(a)[k])<.000001)
		assert(absf(R.progress(s)-R.progress(a))<.000001)
	var u := R.progress(a)
	a.couplings[4] = 0
	a.advance_offline(300.)
	assert(is_equal_approx(R.progress(a),u))
	a = s.simulation_copy()
	var b = s.simulation_copy()
	a.advance_offline(600.)
	for i in 600: b.advance(1.)
	assert(a.fleet.rime.order==b.fleet.rime.order and not R.active(a))
	assert(absf(a.Honey.travel(a)-b.Honey.travel(b))<.0001 and is_equal_approx(a.brass,b.brass))
	a.rewind()
	assert(not R.open(a) and not R.count(a))

func choose(s,fast: bool) -> Vector2i:
	var best := INF
	var choice := Vector2i(-1,-1)
	for i in 12:
		if not R.ready(s,i): continue
		for k in 2:
			var job := R.route(s,i,k)
			var score: float = job.tier*1000.+(R.forecast(s,job).z if fast else posmod(i-8,12)+100*k)
			if score<best:
				best = score
				choice = Vector2i(i,k)
	return choice

func clearances(b):
	for i in 12:
		var p: Vector3 = b.place(i)
		for j in i:
			assert(p.distance_to(b.place(j))>3.5)
		for shaft in b.line:
			assert(p.distance_to(shaft.position)>1.75+1.71)
	# Clear the tallest lantern while carrying the deepest module.
	for j in 5: assert(5.77-(b.HEIGHT[j+1]-b.HEIGHT[j])>b.HEIGHT[-1])

var predictions := 0
var secured := {}

func routes(t,b,s,i: int):
	var funds: float = s.brass
	var state: Dictionary = s.fleet.rime.duplicate(true)
	var p: Vector2 = b.point(t.game,i)
	t.pull(p,p)
	b.finish_request()
	b.compare(t.game,0.)
	b.finish_request()
	assert(b.quotes.size()==2 and b.site==i and state==s.fleet.rime and s.brass==funds)
	for k in 2:
		var trial = s.simulation_copy()
		assert(R.submit(trial,i,k))
		var estimate = b.quotes[k]
		var dt: float = estimate.seconds
		if not is_finite(dt):
			trial.advance_offline(900.)
			assert(R.active(trial))
			continue
		assert(estimate.drive.y>0.)
		if not state.jobs:
			assert(estimate.drive.is_equal_approx(trial.Honey.forecast(trial,trial.Honey.gear(trial))))
			var stopped = s.simulation_copy()
			stopped.couplings[4] = 0
			assert(is_inf(stopped.crane_forecast(i,k).seconds))
		trial.advance_offline(dt-.04)
		assert(R.active(trial) and trial.fleet.rime.jobs.size()==1)
		trial.advance(.08)
		assert(not R.active(trial))
		predictions += 1

func check_relay(s):
	# Start before the catch. A single offline step and small live steps
	# should seat the brace and apply heat at the same shaft angle.
	var a = s.simulation_copy()
	var b = s.simulation_copy()
	var r: Dictionary = a.fleet.rime
	var first := R.count(a)
	var before := R.load_at(a)
	var elapsed := 0.
	for j in 300:
		if r.jobs[0].brace>=0: break
		assert(not r.jobs[0].has("light"))
		a.advance(.05)
		elapsed += .05
	assert(R.count(a)==first and R.progress(a)>=R.TENSION-1.e-8 and R.progress(a)<.16)
	assert(r.jobs[0].has("light") and is_equal_approx(R.load_at(a),before*.68*.60))
	b.advance_offline(elapsed)
	assert(b.fleet.rime.jobs==r.jobs and is_equal_approx(R.progress(a),R.progress(b)))
	assert(is_equal_approx(a.Honey.travel(a),b.Honey.travel(b)))
	check_save(s)

func validate_paths(s):
	var trial = s.simulation_copy()
	var r: Dictionary = trial.fleet.rime
	for target in 12:
		r.tiers = s.fleet.rime.tiers.duplicate()
		r.jobs = s.fleet.rime.jobs.duplicate(true)
		var path := R.lantern_path(trial,target)
		for site in path:
			assert(R.ready(trial,site),str([target,path,site,r.tiers,r.jobs]))
			r.jobs.append({"site":site})
		assert(R.projected(trial,target)==5)

func follow(t,b,s) -> Vector2i:
	var g = t.game
	if b.path.is_empty():
		var target := 0
		var order := [8,9,10,11,0,1,2,3,4,5,6,7]
		if "--east" in OS.get_cmdline_user_args(): order = [9,8,7,6,5,4,3,2,1,0,11,10]
		for i in order:
			if R.projected(s,i)<5:
				target = i
				break
		var p: Vector2 = b.point(g,target)
		var brass: float = s.brass
		t.pull(p,p)
		if b.destination!=target: t.pull(p,p)
		assert(b.destination==target and s.brass==brass)
	assert(b.site==b.path.front() and R.ready(s,b.site))
	b.finish_request()
	b.compare(g,0.)
	b.finish_request()
	assert(b.quotes.size()==2)
	predictions += 2
	return Vector2i(b.site,int(b.quotes[1].seconds<b.quotes[0].seconds))

var foundry = preload("res://tests/ember.gd").new()

func swap_test(t,s,forge):
	var g = t.game
	var f: Dictionary = s.fleet.ember
	var old := f.duplicate(true)
	var cash: float = s.brass
	var from: Vector2 = forge.target(g,0)
	var dst: Vector2 = forge.target(g,4)
	var peak := E.envelope(s,f.parts)
	t.pull(from,forge.target(g,1))
	assert(old==f)
	t.pull(from,Vector2(45,170))
	assert(old==f and s.brass==cash)
	t.click(from,true,false)
	assert(forge.held==forge.SWAP)
	t.move_to(dst)
	await t.capture("exchange")
	assert(f==old)
	t.click(dst,false,false)
	assert(f.parts==[2,3,0,4,1] and s.brass==cash)
	var after := E.envelope(s,f.parts)
	assert(after.x<peak.x and after.y>peak.y)
	foundry.motion(t,.25)
	foundry.check(t)
	assert(not forge.shops[0].tower.visible)
	var locked = s.simulation_copy()
	locked.couplings[4] = 0
	var at := R.angles(locked)
	locked.advance_offline(300.)
	assert(at==R.angles(locked) and E.preparing(locked) and not E.active(locked))
	foundry.check_save(s)
	var trial = s.simulation_copy()
	var orders := []
	foundry.paths(0,[],orders)
	assert(orders.size()==48)
	for order in orders:
		trial.fleet.ember.parts = order
		for a in 5:
			for b in a:
				var result: Array = order.duplicate()
				result[a] = order[b]
				result[b] = order[a]
				assert((result in orders)==(E.exchange(trial,a,b)==result))
	# Repeat across later streets, locking the active first socket.
	trial.fleet.rime.order.resize(60)
	var tested := 480
	var prefix: Array = orders[0].duplicate()
	for street in range(1,12):
		orders = []
		foundry.paths(street,[],orders)
		trial.fleet.ember.done = street*5
		for order in orders:
			trial.fleet.ember.parts = prefix+order
			for a in 5:
				for b in a:
					var result: Array = order.duplicate()
					result[a] = order[b]
					result[b] = order[a]
					var actual := E.exchange(trial,street*5+a,street*5+b)
					assert((not actual.is_empty())==(b>0 and result in orders))
					if actual: assert(actual==prefix+result)
					tested += 1
		prefix.append_array(orders[0])
	print("PASS: Gear exchanges ",tested,"   •   ",peak," to ",after)

var drops := []
var delivery_times := []
var turns_saved := 0.

func deliver(t,s,forge):
	var g = t.game
	var id := -1
	for j in 5:
		if E.saving(s,j)>E.saving(s,id): id = j
	assert(id>=0 and E.deliveries(s)>0)
	var src: Vector2 = forge.lantern(g)
	var dst: Vector2 = forge.mouth(g,id)
	var f: Dictionary = s.fleet.ember
	var before := f.duplicate(true)
	var angle := R.angles(s)
	var cash: float = s.brass
	var gain := E.saving(s,id)
	var cost := E.envelope(s,f.parts)
	if not drops:
		t.pull(src,Vector2(41,161))
		assert(before==f and not E.deliver(s,5))
		var late = s.simulation_copy()
		while not E.active(late): late.advance(.2)
		var stop: float = late.fleet.hive.stop
		assert(not E.deliver(late,0) and E.deliver(late,1))
		assert(late.fleet.hive.stop==stop and E.deliveries(late)==2)
		await t.capture("lantern-delivery")
	t.click(src,true,false)
	assert(forge.held==forge.DELIVERY)
	t.move_to(dst)
	if not drops: await t.capture("pick-mould")
	assert(before==f)
	t.click(dst,false)
	assert(E.jacket(s,id) and not E.deliver(s,id) and E.saving(s,id)==0.)
	assert(s.brass==cash and R.angles(s)==angle)
	var after := E.envelope(s,f.parts)
	assert(is_equal_approx(cost.x-after.x,gain) and cost.y==after.y)
	drops.append(R.count(s))
	delivery_times.append(t.elapsed)
	turns_saved += gain
	assert(forge.heat[id].visible)
	if drops.size()==1:
		var orders := []
		foundry.paths(0,[],orders)
		var trial = s.simulation_copy()
		var exchanges := 0
		for order in orders:
			trial.fleet.ember.parts = order
			for j in 5:
				if not E.swap_pairs(trial,id,j): continue
				assert(E.jacket(trial,id) and not E.jacket(trial,j) and not E.deliveries(trial))
				assert(E.swap_pairs(trial,id,j) and trial.fleet.ember.parts==order)
				exchanges += 1
		print("Heated gear exchanges ",exchanges)
		assert(orders.size()==48 and exchanges>0)
		var refund = s.simulation_copy()
		while refund.fleet.ember.parts.size()>id: assert(E.refund(refund))
		while refund.fleet.ember.parts.size()<5: assert(E.fit(refund,f.parts[refund.fleet.ember.parts.size()]))
		assert(not E.jacket(refund,id) and not E.deliveries(refund))
		foundry.check_save(s)
		await t.capture("charging")
	if drops.size()==3:
		assert(not E.deliveries(s))
		var times := []
		for heated in [false,true]:
			var test = s.simulation_copy()
			if not heated: test.fleet.ember.erase("jackets")
			var quote = test.FurnaceQuote.new()
			test._integrate(1800.,test.WATCH_EMBER,quote)
			assert(E.count(test)==5 and not test.fleet.ember.has("spent"))
			times.append(quote.seconds)
		print("Last lift plus street | cold ",times[0]," | hot ",times[1])
		assert(times[0]>times[1] and is_finite(times[0]))
		foundry.check_save(s)
		await t.capture("hot-street")

func stage(t,b,s):
	var g = t.game
	var forge = t.map.foundry
	if not forge.inside:
		assert(not E.open(s) and E.visitable(s))
		await t.capture("early-access")
		t.visit(b.PREPARE.get_center())
		assert(forge.inside and E.preparing(s))
	var f: Dictionary = s.fleet.ember
	var id: int = f.parts.size()
	foundry.check(t)
	assert(not E.active(s) and E.progress(s)==0. and not E.ready(s))
	if id==5:
		if "--delivery" in OS.get_cmdline_user_args() and E.deliveries(s): await deliver(t,s,forge)
		return
	var k: int = [1,3,0,4,2][id]
	var cash: float = s.brass
	var load := R.load_at(s)
	var angle := R.angles(s)
	var cycle := R.progress(s)
	var h: Dictionary = s.fleet.hive
	var stop: float = h.stop
	var src: Vector2 = forge.card(k).get_center()
	var dst: Vector2 = forge.target(g,id)
	forge.finish_request()
	forge.compare(s,0.)
	forge.finish_request()
	if id==0:
		assert(not E.fit(s,4))
		var q = forge.quotes[k]
		assert(is_finite(q.seconds) and q.drive.y>0.)
		var trial = s.simulation_copy()
		assert(E.fit(trial,k))
		trial.advance_offline(q.seconds-.08)
		assert(E.active(trial) and E.count(trial)==0)
		trial.advance(.16)
		assert(E.count(trial)==1)
		await t.capture("first-street")
	if id==2:
		t.click(src,true,false)
		t.move_to(dst)
		await t.capture("early-preview")
		t.click(dst,false,false)
	else: t.pull(src,dst)
	if id==0:
		t.pull(forge.UNDO.get_center(),forge.UNDO.get_center())
		assert(s.brass==cash and not E.booked(s))
		t.pull(src,dst)
		var trial = s.simulation_copy()
		assert(R.refund(trial) and not E.preparing(trial))
		assert(E.visitable(trial) and not E.fit(trial,3))
		trial.advance_offline(600.)
		assert(not E.active(trial) and E.count(trial)==0)
		assert(E.refund(trial) and not E.booked(trial))
	assert(f.parts.size()==id+1 and is_equal_approx(s.brass,cash-E.COST))
	assert(h.stop==stop and R.progress(s)==cycle and R.angles(s)==angle and R.load_at(s)==load)
	assert(not E.active(s))
	foundry.motion(t,.25)
	foundry.check(t)
	if id==4:
		assert(not E.fits(s) and not E.fit(s,0))
		foundry.check_save(s)
		await t.capture("staged")
		await swap_test(t,s,forge)
		delivery_times.append(t.elapsed)

var transfers := []
var compared := 0

func tune(t,b,s,n: int):
	var g = t.game
	var r: Dictionary = s.fleet.rime
	var src := 2 if n==31 else 1
	var dst := 3-src
	var start: Vector2 = b.card(src).get_center()
	var end: Vector2 = b.card(dst).get_center()
	var old := r.duplicate(true)
	var cash: float = s.brass
	var angle := R.angles(s)
	var u := R.progress(s)
	if not transfers:
		t.pull(start,Vector2(764,368))
		assert(r==old)
		assert(not R.move_pin(s,0,2) and r==old)
		var room = s.simulation_copy()
		assert(R.refund(room) and R.move_pin(room,0,2))
		assert(R.capacity(room)==room.fleet.rime.jobs.size() and R.spare(room)==0)
		assert(not R.move_pin(room,0,2) and R.move_pin(room,2,0))
	t.click(start,true,false)
	t.move_to(end)
	b.finish_request()
	b.compare(g,0.)
	b.finish_request()
	assert(b.quotes.size()==3 and b.key[0]==30+src)
	for k in 3:
		var a = s.simulation_copy()
		var q = b.quotes[k]
		if k!=src and not R.move_pin(a,src,k):
			assert(not q)
			continue
		assert(q and q.drive.y>0. and is_finite(q.seconds))
		a.advance_offline(q.seconds-.04)
		assert(R.active(a) and a.fleet.rime.jobs.size()==1)
		a.advance(.08)
		assert(not R.active(a))
		compared += 1
	var gain: float = b.quotes[src].seconds-b.quotes[dst].seconds
	print("Refit ",n," | ",src," to ",dst," | saves ",gain)
	await t.capture("refit%d"%n)
	assert(old==r and R.angles(s)==angle and R.progress(s)==u)
	t.click(end,false)
	assert(r.pins[src]==old.pins[src]-1 and r.pins[dst]==old.pins[dst]+1 and s.brass==cash)
	assert(r.jobs[0]==old.jobs[0] and R.progress(s)==u and R.angles(s)==angle)
	var back = s.simulation_copy()
	for j in 12:
		assert(R.move_pin(back,dst,src) and back.fleet.rime==old)
		assert(R.move_pin(back,src,dst) and back.fleet.rime==r)
	transfers.append(n)
	if transfers.size()==1: check_save(s)

func play(t):
	var start: float = t.elapsed
	var g = t.game
	var s = g.state
	var b = t.map.ridge
	var fast: bool = t.decision==1.
	if fast and "--rime" not in OS.get_cmdline_user_args(): t.key(KEY_N)
	else:
		t.key(KEY_H)
		t.settle()
		t.visit(b.LINK.get_center())
	t.settle()
	assert(b.inside)
	clearances(b)
	var r: Dictionary = s.fleet.rime
	await t.capture("rime")
	var stage_early := "--stage" in OS.get_cmdline_user_args()
	var guided := "--lanterns" in OS.get_cmdline_user_args()
	if guided:
		var remote: Vector2 = b.point(g,2)
		t.pull(remote,remote)
		assert(b.destination==2 and b.path.size()>9 and b.site in [8,9])
		b.finish_request()
		b.compare(g,0.)
		b.finish_request()
		await t.capture("remote")
		t.pull(remote,remote)
		assert(b.destination==-1 and b.site==-1 and not r.jobs)
	assert(not R.submit(s,0,0))
	var poor = s.simulation_copy()
	poor.brass = 0.
	assert(not R.submit(poor,8,1))
	var auto := "--auto-brace" in OS.get_cmdline_user_args()
	if auto: assert(not R.toggle(s))
	var pins := 0
	var braces := 0
	var heated := 0
	var relayed := {}
	var verified := false
	var modes := [0,0]
	var grouped := "--dispatch" in OS.get_cmdline_user_args()
	var batches := 0
	var grouped_lifts := 0
	var checked := false
	var refunded := false
	for tick in 15000:
		var n := R.count(s)
		if n==60: break
		if R.spare(s)>0:
			var k: int = ([1,2,0] if fast else [0,2,1])[pins%3]
			t.wait_for_drive(t.decision)
			if transfers and r.pins[k]==3: k = r.pins.find(r.pins.min())
			t.pull(b.card(k).get_center(),b.card(k).get_center())
			assert(R.spare(s)==0)
			pins += 1
		if auto and braces==5 and not R.automatic(s):
			assert(R.trained(s)==5 and g.survey.goal(s,19,-1)==R.advice(s))
			var button: Vector2 = b.RIG.get_center()
			t.pull(button,b.card(0).get_center())
			assert(not R.automatic(s))
			await t.capture("rig-unlock")
			t.pull(button,button)
			assert(R.automatic(s))
		if fast and R.active(s) and R.progress(s)>=.12:
			if R.automatic(s):
				assert(r.jobs[0].brace>=0)
				if n>5: secured[n] = true
			for i in 12:
				if not R.support(s,i): continue
				var load_before := R.load_at(s)
				t.pull(b.point(g,i),b.point(g,r.jobs[0].site))
				assert(is_equal_approx(R.load_at(s),load_before*.68))
				braces += 1
				break
		if guided and not verified and R.relay(s) and R.active(s) and R.progress(s)<R.TENSION and R.neighbour(s)>=0:
			for lamp in 12:
				if R.reaches(s,lamp):
					check_relay(s)
					verified = true
					break
		if guided and R.active(s) and R.relay(s) and r.jobs[0].has("light"):
			if not relayed:
				check_save(s)
				await t.capture("relay")
			relayed[n] = true
		if auto and (guided or n+r.jobs.size()==R.TOTAL) and R.can_light(s):
			var source := -1
			for i in 13:
				if R.reaches(s,i): source = i
				else: assert(not R.light(s,i,n))
			var u := R.progress(s)
			var load := R.load_at(s)
			assert(source>=0 and not R.light(s,source,n-1))
			if guided: assert(b.point(g,source).distance_to(b.point(g,r.jobs[0].site))>62)
			if not heated: await t.capture("light-ready")
			t.pull(b.point(g,source),b.point(g,r.jobs[0].site))
			assert(is_equal_approx(R.progress(s),u) and is_equal_approx(R.load_at(s),load*.6))
			assert(not R.can_light(s))
			if not heated:
				check_save(s)
				await t.capture("lit-winch")
			heated += 1
		if stage_early and E.preparing(s): await stage(t,b,s)
		var booked: int = R.count(s)+r.jobs.size()
		if "--refit" in OS.get_cmdline_user_args() and n in [18,27,31] and n not in transfers and r.jobs.size()>=2 and R.progress(s)>.35:
			await tune(t,b,s,n)
		if grouped and R.dispatch_ready(s) and booked>=16 and booked<60:
			if R.capacity(s)-r.jobs.size()<mini(2,60-booked):
				motion(t,1.)
				continue
			t.wait_for_drive(t.decision)
			var target: int = b.destination
			if not b.path:
				for pier in 12:
					if R.projected(s,pier)<5:
						target = pier
						break
			var origin: Vector2 = b.point(g,target)
			var mode := 0 if batches==1 else 1
			var handle: Vector2 = b.lever(g,mode)
			var plan := R.dispatch(s,target,5)
			var cash: float = s.brass
			var state: Dictionary = r.duplicate(true)
			assert(plan and plan.turns[1]<=plan.turns[0] and plan.peak[0]<=plan.peak[1])
			if not batches:
				t.pull(origin,Vector2(42,150))
				assert(r==state and cash==s.brass)
				var broke = s.simulation_copy()
				broke.brass = plan.price-1
				assert(not R.book_dispatch(broke,target,mode,plan) and broke.fleet.rime==state and broke.brass==plan.price-1)
				var changed = s.simulation_copy()
				assert(R.submit(changed,plan.sites[0],mode))
				var original: Dictionary = changed.fleet.rime.duplicate(true)
				var balance: float = changed.brass
				assert(not R.book_dispatch(changed,target,mode,plan))
				assert(changed.fleet.rime==original and changed.brass==balance)
				var later = s.simulation_copy()
				later.advance_offline(300.)
				assert(R.count(later)==booked and R.book_dispatch(later,target,mode,plan))
				assert(later.fleet.rime.jobs.size()==plan.sites.size())
			t.click(origin,true,false)
			t.move_to(handle)
			assert(b.offer==plan and state==r and cash==s.brass)
			b.finish_request()
			b.compare(g,0.)
			b.finish_request()
			assert(b.quotes.size()==2 and b.key.back()==plan)
			for k in 2:
				var trial = s.simulation_copy()
				var q = b.quotes[k]
				assert(R.book_dispatch(trial,target,k,plan) and q.drive.y>0. and is_finite(q.seconds))
				trial.advance_offline(q.seconds-.04)
				assert(R.active(trial) and trial.fleet.rime.jobs.size()==1)
				trial.advance(.08)
				assert(not R.active(trial))
			if batches in [0,1,8]: await t.capture("dispatch%d"%batches)
			t.click(handle,false)
			assert(R.count(s)+r.jobs.size()==booked+plan.sites.size() and is_equal_approx(s.brass,cash-plan.price))
			for j in plan.sites.size():
				var job: Dictionary = r.jobs[state.jobs.size()+j]
				assert(job.site==plan.sites[j] and job.mode==plan.orders[mode][j])
				modes[job.mode] += 1
			if not batches:
				check_save(s)
				if state.jobs:
					for j in plan.sites.size(): t.pull(b.BRAKE.get_center(),b.BRAKE.get_center())
					assert(state==r and absf(s.brass-cash)<.01)
					t.pull(origin,handle)
					assert(absf(s.brass+plan.price-cash)<.01)
			batches += 1
			grouped_lifts += plan.sites.size()
			motion(t,.3)
			continue
		if booked<60 and r.jobs.size()<(R.capacity(s) if fast else 1):
			t.wait_for_drive(t.decision)
			if guided: validate_paths(s)
			var pair := follow(t,b,s) if guided else choose(s,fast)
			var i := pair.x
			var k := pair.y
			assert(i>=0 and b.hit(g,b.point(g,i))==i)
			var price := R.cost(i,R.projected(s,i))
			var before: float = s.brass
			if guided:
				if booked in [0,5,9,34]: await t.capture("plan%d"%booked)
			elif auto:
				await routes(t,b,s,i)
				if booked in [0,12,32]:
					await t.capture("routes%d"%booked)
			elif booked==0:
				t.pull(b.point(g,i),b.point(g,i))
				assert(b.site==i)
				await t.capture("compare")
			t.pull(b.lever(g,k),b.point(g,i))
			assert(R.count(s)+r.jobs.size()==booked+1,str([n,booked,pair,b.status,s.brass]))
			assert(absf(s.brass+price-before)<.01)
			if not refunded and r.jobs.size()==2:
				t.pull(b.BRAKE.get_center(),b.BRAKE.get_center())
				assert(absf(s.brass-before)<.01 and r.jobs.size()==1)
				if guided: assert(b.site==i)
				refunded = true
				continue
			modes[k] += 1
			if booked==1:
				var a = s.simulation_copy()
				var phase := R.angles(a)
				R.shift(a,1-a.fleet.rime.mode)
				assert(phase==R.angles(a))
			if booked==15:
				motion(t,.5)
				check_save(s)
				checked = true
				t.key(KEY_V)
				t.settle()
				await t.capture("crane")
				t.key(KEY_V)
				t.settle()
			if booked==34 and OS.get_environment("RIME_FILM"):
				await film(t,OS.get_environment("RIME_FILM"))
			if booked in [23,43,58]:
				for j in 12:
					assert(Rect2(25,112,730,566).has_point(b.point(g,j)))
					assert(b.hit(g,b.point(g,j))==j)
				await t.capture("ridge%d"%booked)
			motion(t,.3)
		else: motion(t,1.)
	assert(checked and pins==9 and R.count(s)==60 and not R.active(s))
	assert(not fast or ((braces>45 or auto) and modes.min()>0 and refunded))
	if auto:
		print("Rime rigging | ",predictions," predictions | ",secured.size()," automatic braces | ",braces," manual")
		assert(braces==5 and secured.size()==54 and (predictions>=100 or grouped) and not R.toggle(s))
		if guided:
			print("Automatic heat ",relayed.size())
			assert(verified and heated>=3 and relayed.size()>20)
		else: assert(heated>=4)
		print("PASS: Rime lanterns ",heated)
	for i in 12: assert(r.tiers[i]==5 and not R.ready(s,i))
	var duration: float = t.elapsed-start
	if grouped:
		print("Dispatch | ",batches," gestures for ",grouped_lifts," lifts | ",duration)
		if "--refit" in OS.get_cmdline_user_args():
			assert(transfers==[18,27,31] and compared==9)
			assert(t.gaps.all(func(entry): return entry[0]<23.))
			assert(absf(duration-650.7)<5.)
			print("PASS: Pin transfers ",transfers," forecasts ",compared)
		else: assert(absf(duration-656.7)<5.)
		assert(grouped_lifts==44 and batches==27)
		print("PASS: Lantern dispatch ",2*batches," forecasts")
	elif guided:
		assert(duration>620. and duration<685.)
		print("PASS: Lantern route ",duration)
	elif auto: assert(absf(duration-674.30)<5.)
	elif fast: assert(duration>640. and duration<760.)
	else: assert(duration>1100. and duration<1350.)
	if stage_early:
		assert(E.active(s) and E.count(s)==0 and E.progress(s)<.2 and s.fleet.ember.parts.size()==5)
		foundry.check(t)
		assert(not E.swap_pairs(s,0,4) and t.map.foundry.shops[0].tower.visible)
		var charge := E.load_at(s)
		var u := E.progress(s)
		var phase: float = t.map.foundry.shops[0].phase
		t.pull(t.map.foundry.target(g,1),t.map.foundry.target(g,2))
		assert(s.fleet.ember.parts==[2,0,3,4,1])
		assert(E.progress(s)==u and E.load_at(s)==charge and t.map.foundry.shops[0].phase==phase)
		foundry.check(t)
		await t.capture("handoff")
		if "--delivery" in OS.get_cmdline_user_args():
			print("Lantern drops ",drops," saved ",turns_saved," turns")
			assert(drops==[57,58,59] and turns_saved>1.)
			delivery_times.append(t.elapsed)
			var gap := 0.
			for i in range(1,delivery_times.size()):
				gap = maxf(gap,delivery_times[i]-delivery_times[i-1])
			print("Handoff | ",delivery_times," | max gap ",gap)
			assert(delivery_times.size()==5 and gap<21.)
			print("PASS: Heat deliveries")
		print("PASS: First street staged ",E.progress(s))
		t.key(KEY_N)
		t.settle()
	await t.capture("lanterns")
	if guided:
		t.key(KEY_V)
		t.settle()
		await t.capture("ember-link")
		t.visit(t.map.RIDGE_LINK.get_center())
		assert(t.map.foundry.inside)
	t.key(KEY_ESCAPE)
	t.settle()
	print("PASS: Rimeworks | %.2f seconds | %.2f cumulative | %s modes | %d braces"%[t.elapsed-start,t.crown+t.elapsed,modes,braces])

func film(t,folder: String):
	var g = t.game
	var b = t.map.ridge
	var original = g.state
	var elapsed: float = t.elapsed
	var focus: Vector3 = g.focus
	var pose := Vector3(g.yaw,g.pitch,g.zoom)
	DirAccess.make_dir_recursive_absolute(folder)
	g.state = original.simulation_copy()
	g.hud.hide()
	var costs := []
	for i in 240:
		motion(t,.10)
		var u := smoothstep(0.,239.,i)
		g.yaw = lerpf(-.77,.25,u)
		g.pitch = lerpf(.52,1.13,u)
		g.zoom = lerpf(21.,25.,u)
		g.focus = b.root.global_position+Vector3(0.,2.5,0.)
		g.update_camera()
		await RenderingServer.frame_post_draw
		var image: Image = t.root.get_texture().get_image()
		assert(image.save_jpg(folder.path_join("%03d.jpg"%i),.96)==OK)
		costs.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	costs.sort()
	print("Rimeworks draws | median ",costs[120]," | p95 ",costs[228])
	g.state = original
	g.focus = focus
	g.yaw = pose.x
	g.pitch = pose.y
	g.zoom = pose.z
	t.elapsed = elapsed
	g.hud.show()
	g.update_camera()
	t.wait_for_drive(0.)
