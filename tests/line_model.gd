extends SceneTree
const L = preload("res://crown_line.gd")

static func choice(s,seal: bool) -> int:
	var m := L.stage(s)
	if m==2: return L.target(L.site(s))-L.power(s)+1
	if not seal:
		for k in [2,1,0]:
			if L.legal(s,k): return k
	var e := L.seal(L.site(s))
	return (e if m==1 else mini(e,0))-L.power(s)+1

# Enumerate all legal combinations, including ones neither campaign
# strategy picks. Every missed seal must be at most two moves away.
func combinations():
	var checked := 0
	for n in L.SIZE:
		for plinth in range(-1,2):
			var match_pair := -1
			for k in 3:
				if plinth+k-1==L.seal(n) and absi(L.target(n)-L.seal(n))<=1: match_pair = k
			assert(L.seal_pair(n,plinth)==match_pair)
		for code in 27:
			var parts := [code/9,(code/3)%3,code%3]
			var e := L.gallery(parts)
			if absi(e)>1 or e+parts[2]-1!=L.target(n): continue
			checked += 1
			var todo := [parts]
			for step in 2:
				var next := []
				for row in todo:
					if L.gallery(row)==L.seal(n): next.append(row)
					for a in 3:
						for b in 3:
							var trial := L.transfer(row,a,b)
							if trial.is_empty(): continue
							assert(L.gallery(trial)+trial[2]-1==L.target(n))
							assert(L.transfer(trial,b,a)==row)
							next.append(trial)
				todo = next
			assert(todo.any(func(row):return L.gallery(row)==L.seal(n)))
	print("Checked ",checked," legal gear trains")

func forecast(s,k: int):
	var estimate := L.preview(s,k)
	var turns := L.lift_turns(L.next_site(s),L.next_stage(s))
	var trial = s.simulation_copy()
	if L.active(trial):
		assert(L.prepare(trial,k))
		var count_before := L.count(trial)
		for j in 140:
			if L.count(trial)>count_before: break
			trial.advance(.5)
		assert(L.count(trial)==count_before+1)
	else: assert(L.fit(trial,k))
	assert(is_equal_approx(estimate.x,L.load_at(trial)))
	assert(turns==L.turns(trial))
	var drive: Vector3 = trial.Honey.forecast(trial,trial.Honey.gear(trial))
	assert(is_equal_approx(estimate.z,drive.x) and is_equal_approx(estimate.w,drive.y),str([estimate,drive]))
	trial.advance(4.)
	assert(L.active(trial))
	var speed: float = trial.Honey.rpm(trial)*trial.Rime.ratio(trial)*L.ratio(trial,k)
	assert(absf(estimate.y-speed)<.1,str([L.count(s),k,estimate.y,speed]))
	if L.count(s)==0 and not L.active(s):
		var seconds := 4.
		while L.active(trial) and seconds<60.:
			trial.advance(.1)
			seconds += .1
		var prediction := 60.*turns/estimate.y
		print("First lift ",k," predicted ",prediction," measured ",seconds)
		assert(absf(seconds-prediction)<.5)

# Shift with a reservation in place, then stop, save, reload and cross
# the clutch boundary both offline and in half-second steps.
func check_drum(s):
	var id := L.count(s)
	assert(not L.widen(s))
	for tick in 120:
		if L.progress(s)>=.31: break
		s.advance(.25)
	var stopped = s.simulation_copy()
	stopped.couplings[4] = 0
	assert(not L.widen(stopped))
	var next := -1
	for k in 3:
		if L.legal(s,k):
			next = k
			break
	assert(L.prepare(s,next))
	var before := L.progress(s)
	var rotation := L.revolutions(s)
	var eta := L.drum_preview(s,true)
	var stroke := L.stroke(s)
	var funds: float = s.brass
	assert(L.widen(s) and L.queued(s) and not L.widen(s))
	assert(is_equal_approx(eta.y,L.load_at(s)) and L.stroke(s)<stroke)
	assert(is_equal_approx(L.progress(s),before) and is_equal_approx(rotation,L.revolutions(s)))
	assert(s.brass==funds and s.save_game()==OK)
	var loaded = preload("res://kingdom.gd").new()
	loaded.restore(0.)
	assert(L.wide(loaded) and L.queued(loaded) and is_equal_approx(L.progress(loaded),before))
	assert(is_equal_approx(L.limit(s),L.limit(loaded)))
	var slot: int = loaded.couplings[4]
	loaded.couplings[4] = 0
	loaded.advance_offline(90.)
	assert(is_equal_approx(before,L.progress(loaded)))
	loaded.couplings[4] = slot
	var stepped = loaded.simulation_copy()
	var time := 0.
	for tick in 300:
		stepped.advance(.5)
		if L.count(stepped)==id or time: continue
		time = .5*(tick+1)
		assert(not L.wide(stepped) and L.available(stepped)==(id%3==2))
		assert(stepped.fleet.line.k==next)
	assert(time and absf(time-eta.z)<1.,str([id,time,eta]))
	loaded.advance_offline(150.)
	assert(L.count(loaded)==id+2 and loaded.fleet.line==stepped.fleet.line)
	assert(is_equal_approx(loaded.brass,stepped.brass))
	print("Drum trip ",id," predicted ",eta.z," measured ",time)

func check_bells(s,n: int):
	var fast := -1
	var loaded := -1
	var speeds := Vector2.ZERO
	for k in 3:
		var j := L.seal_pair(n,k-1)
		if j<0: continue
		var empty := L.projection(s,n,0,k-1).y
		if empty>speeds.x: fast = k; speeds.x = empty
		var full := L.projection(s,n,0,k-1,1.,true)
		var gears := [k,j,L.target(n)-L.seal(n)+1]
		var trial = s.simulation_copy()
		var ok := L.hoist_load(n,k)<=L.HOIST_LIMIT
		assert(L.plan_ahead(trial,n,gears,true)==ok)
		if not ok:
			assert(trial.fleet.line==s.fleet.line and trial.brass==s.brass)
			continue
		if full.y>speeds.y: loaded = k; speeds.y = full.y
		assert(L.bell(trial,n) and L.unbook(trial))
		assert(trial.fleet.line==s.fleet.line and trial.brass==s.brass)
		assert(L.plan_ahead(trial,n,gears,true) and L.cancel(trial) and not L.bell(trial,n))
		if n not in [6,7,8,41]: continue
		trial = s.simulation_copy()
		assert(L.plan_ahead(trial,n,gears,true))
		for step in 600:
			if L.site(trial)==n: break
			trial.advance(.25)
		assert(L.site(trial)==n and L.stage(trial)==0 and not L.available(trial))
		assert(is_equal_approx(L.load_at(trial),full.x))
		var reward := L.reward(trial)
		assert(reward==126*n)
		trial.advance(5.)
		assert(not L.widen(trial))
		var phase := L.progress(trial)
		assert(trial.save_game()==OK)
		var saved = preload("res://kingdom.gd").new()
		saved.restore(0.)
		var slot: int = saved.couplings[4]
		saved.couplings[4] = 0
		saved.advance_offline(300.)
		assert(is_equal_approx(phase,L.progress(saved)) and L.reward(saved)==reward)
		saved.couplings[4] = slot
		for step in 600:
			if L.stage(saved)!=0: break
			saved.advance(.25)
		assert(L.available(saved) and L.reward(saved)==reward+22+L.bell_pay(n))
		saved.advance_offline(400.)
		assert(L.reward(saved)==reward+126+L.bell_pay(n) and L.bell(saved,n))
	assert(fast>=0 and loaded>=0 and loaded<fast,str([n,fast,loaded]))
	print("Bell order ",n+1," driver ",L.TEETH[fast]," -> ",L.TEETH[loaded])

func check_ahead(s):
	var donor := L.workbench(s)
	var n := L.site(s)+1
	if n==L.SIZE:
		assert(donor==-1)
		return
	assert(donor>=0)
	check_bells(s,n)
	var gears := L.installed(s,donor)
	var trial = s.simulation_copy()
	var funds: float = trial.brass
	var before := L.limit(trial)
	var load := L.load_at(trial)
	assert(not L.plan_ahead(trial,n+1,gears))
	assert(not L.plan_ahead(trial,n,[1,1,1]))
	assert(not L.plan_ahead(trial,n,[0,1,3]))
	assert(L.plan_ahead(trial,n,gears) and L.booked(trial))
	assert(not L.plan_ahead(trial,n,gears) and L.workbench(trial)==-1)
	assert(L.limit(trial)==before and L.load_at(trial)==load)
	assert(L.unbook(trial) and not L.unbook(trial))
	assert(trial.brass==funds and trial.fleet.line==s.fleet.line)
	if n==6:
		gears = L.transfer(gears,1,0)
		assert(gears==[1,0,1])
		var idle = s.simulation_copy()
		idle.advance_offline(240.)
		for design in [L.installed(s,donor),gears]:
			var clock = idle.simulation_copy()
			var estimate := L.plan_times(s,design,n)[0].x
			assert(L.plan_ahead(clock,n,design) and L.reserved(clock)==2)
			var elapsed := 0.
			while L.stage(clock)==0 and elapsed<60.:
				clock.advance(.1)
				elapsed += .1
			print("Plinth ",design," forecast ",estimate," actual ",elapsed)
			assert(absf(elapsed-estimate)<.5)
	assert(L.plan_ahead(trial,n,gears))
	if n==6:
		assert(trial.save_game()==OK)
		trial = preload("res://kingdom.gd").new()
		trial.restore(0.)
		assert(L.booked(trial))
		var slot: int = trial.couplings[4]
		trial.couplings[4] = 0
		trial.advance_offline(400.)
		assert(L.count(trial)==15 and L.reserved(trial)==5)
		trial.couplings[4] = slot
	trial.advance_offline(400.)
	assert(L.installed(trial,n)==gears and L.installed(trial,donor)==L.installed(s,donor))
	assert(L.count(trial)==3*(n+1) and L.stars(trial)==n+1 and not L.active(trial))

func check_plans(s):
	var copies := 0
	for n in L.SIZE:
		var source := L.pattern(s)
		if n<5:
			assert(source==-1 and not L.copy_train(s))
			for j in 3:
				assert(L.fit(s,choice(s,true)))
				if n==4 and j==2:
					check_reservation(s)
				s.advance(80.)
		else:
			assert(source>=0 and not L.missed(s,source))
			var funds: float = s.brass
			s.brass = 3*L.COST-1
			assert(not L.copy_train(s) and not L.active(s) and s.brass==3*L.COST-1)
			s.brass = funds
			var times := L.plan_times(s,L.installed(s,source))
			var estimate := times[0].x+times[1].x+times[2].x
			assert(is_finite(estimate))
			assert(L.copy_train(s) and not L.copy_train(s) and L.reserved(s)==2)
			assert(s.brass==funds-3*L.COST and L.count(s)==3*n)
			check_ahead(s)
			if n==5:
				for lift in 3:
					var test = s.simulation_copy()
					var t := 0.
					while L.active(test) and t<240.:
						if L.stage(test)==lift and L.available(test) and L.progress(test)>=L.PICKUP:
							assert(L.widen(test))
						test.advance(.25)
						t += .25
					print("Wide ",lift," projected saving ",times[lift].y," measured ",estimate-t)
					assert(absf(estimate-times[lift].y-t)<1.)
				var partial = s.simulation_copy()
				assert(L.cancel(partial) and partial.brass==funds-L.COST)
				partial.advance(120.)
				assert(L.count(partial)==16 and not L.queued(partial))
			if n==5:
				var elapsed := 0.
				while L.active(s) and elapsed<240.:
					s.advance(.25)
					elapsed += .25
				print("Plan predicted ",estimate," measured ",elapsed)
				assert(absf(elapsed-estimate)<1.)
			else: s.advance_offline(240.)
			assert(L.installed(s,n)==L.installed(s,source))
			copies += 1
		assert(L.stars(s)==n+1 and L.reward(s)==126*(n+1))
	assert(copies==37 and L.pattern(s)==-1 and not L.copy_train(s))
	print("Crown plans | ",copies," copies | ",L.stars(s)," seals")

	check_late_orders(s)

func check_late_orders(s):
	assert(not s.fleet.line.has("bells") and L.next_order(s)==5)
	assert(not L.retrofit(s,4,L.installed(s,4)))
	var drums := Vector2i(0,1)
	assert(s.Skybridge.launch(s,drums))
	assert(not L.retrofit(s,5,L.installed(s,5)))
	s.advance_offline(240.)
	var original := L.reward(s)
	var paid := 0
	for n in range(5,42):
		var first := 1 if L.seal(n)>0 else 0
		var order := [first,L.seal_pair(n,first-1),L.target(n)-L.seal(n)+1]
		var funds: float = s.brass
		assert(L.next_order(s)==n)
		assert(not L.retrofit(s,n,[1,1,1]))
		assert(L.retrofit(s,n,order))
		assert(s.brass==funds and L.busy(s) and L.maintenance(s)==n)
		assert(not L.retrofit(s,n,order) and not s.Skybridge.launch(s,drums))
		assert(is_equal_approx(L.load_at(s),L.hoist_load(n,first)*s.Rime.ratio(s)))
		if n==5:
			s.advance(4.)
			var p := L.maintenance_progress(s)
			assert(p>0. and p<1. and s.save_game()==OK)
			s = preload("res://kingdom.gd").new()
			s.restore(0.)
			var slot: int = s.couplings[4]
			s.couplings[4] = 0
			s.advance_offline(200.)
			assert(is_equal_approx(p,L.maintenance_progress(s)) and L.reward(s)==original)
			s.couplings[4] = slot
		s.advance_offline(240.)
		paid += L.bell_pay(n)
		assert(not L.busy(s) and L.reward(s)==original+paid and L.stars(s)==42)
		assert(not L.retrofit(s,n,order) and L.count(s)==126)
	assert(L.next_order(s)==-1 and L.reward(s)==7868 and s.Skybridge.count(s)==1)
	assert(s.Skybridge.launch(s,drums))
	print("Crown maintenance | 37 recovered | ",paid," trade")

func check_reservation(s):
	var trial = s.simulation_copy()
	var funds: float = trial.brass
	assert(L.pattern(trial)==2 and L.copy_train(trial) and L.reserved(trial)==3)
	assert(L.cancel(trial) and trial.brass==funds and not L.cancel(trial))
	assert(L.copy_train(trial) and trial.save_game()==OK)
	var loaded = preload("res://kingdom.gd").new()
	loaded.restore(0.)
	assert(L.reserved(loaded)==3)
	var slot: int = loaded.couplings[4]
	loaded.couplings[4] = 0
	loaded.advance_offline(240.)
	assert(L.count(loaded)==14 and L.reserved(loaded)==3)
	loaded.couplings[4] = slot
	loaded.advance_offline(240.)
	assert(L.count(loaded)==18 and L.stars(loaded)==6 and not L.queued(loaded))
	assert(not loaded.fleet.line.has("plan"))

func check_loan(s):
	assert(L.site(s)==6 and L.stage(s)==1 and L.lender(s)==5)
	assert(L.loan(s) and not L.widen(s,true))
	while L.progress(s)<L.PICKUP: s.advance(.25)
	var paused = s.simulation_copy()
	paused.couplings[4] = 0
	assert(not L.widen(paused,true) and not L.queued(paused))
	# A late seal cannot reclaim a sleeve already fitted locally.
	var repair = s.simulation_copy()
	var parts := L.installed(repair,5)
	assert(parts==[0,1,1])
	repair.fleet.line.parts[16] = 2
	repair.fleet.line.parts[17] = 0
	repair.fleet.line.stars -= 1
	assert(L.stars(repair)==5 and L.lender(repair)<0)
	assert(not L.widen(repair,true) and not L.queued(repair))
	var early = repair.simulation_copy()
	assert(L.refit(early,5,parts) and L.loan(early))
	assert(L.widen(repair) and L.refit(repair,5,parts))
	assert(not L.loan(repair) and repair.fleet.line.sleeve==1)
	var before := L.progress(s)
	var own = s.simulation_copy()
	assert(L.widen(own) and not L.queued(own) and L.loan(own))
	assert(L.widen(s,true) and L.queued(s) and L.loan(s))
	assert(s.save_game()==OK)
	var saved = preload("res://kingdom.gd").new()
	saved.restore(0.)
	assert(L.loan(saved) and L.queued(saved) and L.wide(saved))
	var slot = saved.couplings[4]
	saved.couplings[4] = 0
	saved.advance_offline(180.)
	assert(is_equal_approx(before,L.progress(saved)))
	saved.couplings[4] = slot
	for tick in 300:
		if L.stage(s)==2: break
		s.advance(.25)
	assert(L.stage(s)==2 and not L.wide(s) and L.available(s))
	saved.advance_offline(180.)
	s.advance_offline(180.)
	assert(L.count(saved)==21 and saved.fleet.line==s.fleet.line)

func _initialize():
	combinations()
	var menu = preload("res://chapters.gd").new()
	var survey = preload("res://survey.gd").new()
	assert(not L.fit(menu.load_start(survey,17),1))
	for seal in [true,false]:
		var s = menu.load_start(survey,18)
		var total := 0.
		var worst := 0.
		for i in 126:
			var k := choice(s,seal)
			if i<6 or i in [14,15,65,125]:
				forecast(s,k)
				if i==0 and seal: forecast(s,1)
				var stopped = s.simulation_copy()
				stopped.couplings[4] = 0
				assert(L.preview(stopped,k).y==0.)
			assert(L.fit(s,k),str([i,k,s.brass]))
			assert(not L.fit(s,k) and not s.Wire.send(s,1,8))
			if i<6 or i in [14,15,65]:
				for pair in 3:
					if L.legal(s,pair): forecast(s,pair)
			if i in [9,10,11,14] and not seal: check_drum(s.simulation_copy())
			if i==3 and not seal: check_live_save(s.simulation_copy())
			if i==13 and seal: assert(not L.loan(s))
			if i==19 and seal: check_loan(s.simulation_copy())
			if seal and i%3==2: check_neighbour(s,i)
			var start := total
			if i==1 and seal:
				s.advance(.5)
				total += .5
				assert(s.save_game()==OK)
				var other = preload("res://kingdom.gd").new()
				other.restore(0.)
				var phase := L.progress(other)
				var funds: float = other.brass
				assert(L.prepare(other,2) and not L.prepare(other,2))
				assert(L.cancel(other) and other.brass==funds and not L.cancel(other))
				assert(L.prepare(other,2))
				assert(other.save_game()==OK)
				other = preload("res://kingdom.gd").new()
				other.restore(0.)
				assert(L.queued(other))
				assert(phase>0 and is_equal_approx(phase,L.progress(s)))
				var slot = other.couplings[4]
				other.couplings[4] = 0
				other.advance_offline(70.)
				assert(is_equal_approx(phase,L.progress(other)))
				other.couplings[4] = slot
				other.advance_offline(200.)
				assert(L.count(other)==3 and L.stars(other)==1)
			for j in 300:
				if not L.active(s): break
				s.advance(.5)
				total += .5
			assert(L.count(s)==i+1,str([i,k,L.load_at(s),s.Honey.rpm(s)]))
			worst = maxf(worst,total-start)
			if i%3==2:
				var sum := 0
				for j in 3: sum += s.fleet.line.parts[i-j]-1
				assert(sum==L.target(i/3))
		assert(not L.fit(s,1))
		if seal: assert(L.stars(s)==42)
		print("Crown Line | ",L.stars(s)," seals | ",total," s | longest ",worst)
		if not seal: recover(s)
	check_plans(menu.load_start(survey,18))
	print("PASS: line model")
	quit()

func check_live_save(s):
	s.advance(2.)
	assert(L.prepare(s,1))
	var before := L.installed(s,0)
	var phase := L.progress(s)
	var limit := L.limit(s)
	var load := L.load_at(s)
	var funds: float = s.brass
	assert(not L.refit(s,1,[1,2,1]))
	assert(L.refit(s,0,[1,0,2]))
	assert(s.save_game()==OK)
	var loaded = preload("res://kingdom.gd").new()
	loaded.restore(0.)
	assert(L.queued(loaded) and loaded.fleet.line.next==1)
	assert(loaded.fleet.line.keyways[0]==before and L.installed(loaded,0)==[1,0,2])
	assert(L.stars(loaded)==1 and not L.refit(loaded,0,[1,0,2]))
	assert(is_equal_approx(phase,L.progress(loaded)) and is_equal_approx(limit,L.limit(loaded)))
	assert(L.load_at(loaded)==load and is_equal_approx(funds,loaded.brass))
	loaded.advance_offline(120.)
	assert(L.count(loaded)==5 and L.stars(loaded)==1 and not L.active(loaded))

func recover(s):
	var missing := L.SIZE-L.stars(s)
	assert(not L.refit(s,-1,[1,1,1]) and not L.refit(s,42,[1,1,1]))
	var funds: float = s.brass
	var trade := L.reward(s)
	for n in L.SIZE:
		var parts := L.installed(s,n)
		assert(not L.refit(s,n,parts))
		if not L.missed(s,n): continue
		var steps := 0
		while L.gallery(parts)!=L.seal(n):
			var slow := L.gallery(parts)>L.seal(n)
			var j := 0 if (parts[0]>0 if slow else parts[0]<2) else 1
			parts = L.transfer(parts,j if slow else 2,2 if slow else j)
			steps += 1
			assert(parts and steps<=2)
		var broken := parts.duplicate()
		broken[2] = (broken[2]+1)%3
		assert(not L.refit(s,n,broken))
		assert(L.refit(s,n,parts) and not L.refit(s,n,parts))
		assert(L.installed(s,n)==parts)
	assert(L.stars(s)==42 and L.reward(s)==trade+60*missing and s.brass==funds)
	assert(s.save_game()==OK)
	var again = preload("res://kingdom.gd").new()
	again.restore(0.)
	assert(L.stars(again)==42 and again.fleet.line.parts==s.fleet.line.parts)
	assert(again.fleet.line.keyways==s.fleet.line.keyways and again.fleet.line.keyways.size()==missing)
	print("Recovered ",missing," gallery seals")

func check_neighbour(s,i: int):
	var n := i/3+1
	var adjacent := n<L.SIZE and n not in L.STREETS
	assert(L.adjoining(s)==adjacent)
	assert(L.crossing(s)==(n in L.STREETS))
	if n==L.SIZE:
		assert(L.last_beacon(s))
		var b = s.Skybridge
		var trial = s.simulation_copy()
		var drums := Vector2i(1,2)
		assert(not b.stage_first(trial,Vector2i(1,3)))
		assert(b.stage_first(trial,drums) and not b.launch(trial,drums))
		assert(trial.save_game()==OK)
		var restored = preload("res://kingdom.gd").new()
		restored.restore(0.)
		assert(b.first_drums(restored)==drums and not b.open(restored))
		restored.advance_offline(180.)
		assert(b.first_drums(restored)==drums and b.launch(restored,drums))
		assert(b.first_drums(restored)==Vector2i(-1,-1) and not b.stage_first(restored,drums))
		for k in 3: assert(not L.prepare(s,k))
		return
	assert(L.next_site(s)==n and L.next_stage(s)==0 and L.next_power(s)==0)
	var cost: float = s.brass
	var old := L.load_at(s)
	for k in 3:
		assert(L.prepare(s,k) and not L.prepare(s,k))
		assert(L.load_at(s)==old and s.brass==cost-L.COST)
		assert(L.cancel(s) and s.brass==cost)
	if i not in [2,14]: return
	var trial = s.simulation_copy()
	trial.advance(1.)
	assert(L.prepare(trial,0) and trial.save_game()==OK)
	var saved = preload("res://kingdom.gd").new()
	saved.restore(0.)
	assert(L.queued(saved) and saved.fleet.line.next==0)
	var slot = saved.couplings[4]
	saved.couplings[4] = 0
	var progress := L.progress(saved)
	saved.advance_offline(120.)
	assert(is_equal_approx(progress,L.progress(saved)) and L.queued(saved))
	saved.couplings[4] = slot
	var stepped = saved.simulation_copy()
	saved.advance_offline(150.)
	for j in 300: stepped.advance(.5)
	assert(L.count(saved)==i+2 and not L.active(saved) and L.stars(saved)==n)
	assert(saved.fleet.line.parts[i+1]==0 and saved.fleet.line==stepped.fleet.line)
	assert(is_equal_approx(saved.brass,stepped.brass))
