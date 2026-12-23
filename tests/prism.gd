extends RefCounted
const P = preload("res://prism.gd")
const Contact = preload("res://tests/delta.gd")

# Intersect static triangles with the tooth plane. Include the projected
# edges of any face entering the thickness of the rim, excluding the shaft.
func clearance(b):
	var wheels := []
	for train in b.lines:
		for wheel in train:
			wheels.append([wheel.position,2.51 if wheel==train.back() else 1.71])
	var groups: Array = b.piers.get_children()
	groups.append(b.rocks)
	var checked := 0
	for part in groups:
		var a: Array = part.mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var index: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for j in range(0,index.size(),3):
			var p := vertices[index[j]]
			var q := vertices[index[j+1]]
			var r := vertices[index[j+2]]
			if minf(p.y,minf(q.y,r.y))>.076 or maxf(p.y,maxf(q.y,r.y))<-.076: continue
			p.y = 0.
			q.y = 0.
			r.y = 0.
			for wheel in wheels:
				var c: Vector3 = wheel[0]
				if maxf(c.distance_to(p),maxf(c.distance_to(q),c.distance_to(r)))<.24: continue
				for edge in [[p,q],[q,r],[r,p]]:
					var closest := Geometry3D.get_closest_point_to_segment(c,edge[0],edge[1])
					assert(closest.distance_to(c)>wheel[1],str([c,closest,wheel[1]]))
				checked += 1
	assert(checked>1000)
	print("Prism stationary face checks ",checked)

func motion(t,dt := .25):
	var s = t.game.state
	var b = t.map.fjord
	var old := []
	for train in b.lines: old.append(train.back().rotation.y)
	var start: float = s.Honey.travel(s)
	t.wait_for_drive(dt)
	var delta: float = s.Honey.travel(s)-start
	var gauge := Contact.new()
	for k in 3:
		var prev = t.map.coast.edges[P.PORT[k]].drive
		for j in b.LENGTH[k]:
			var wheel = b.lines[k][j]
			gauge.mesh(prev,wheel,32,48 if j==b.LENGTH[k]-1 else 32)
			prev = wheel
		assert(absf(angle_difference(old[k]+delta*P.ratio(s,k),prev.rotation.y))<.00008)
		assert(prev.global_position.distance_to(b.root.global_position+b.bed(t.map,k))<.0001)

func variations(s):
	var copy = s.simulation_copy()
	copy.brass = 1.e9
	var cost := P.price(copy,0)
	assert(P.place(copy,0,2) and copy.brass==1.e9-cost)
	assert(not P.polish(copy,2,0,1) and not P.can_finish(copy,2))
	assert(P.turns(copy,2,0)>P.turns(copy,0,0))
	assert(not P.place(copy,1,2))
	copy.advance(2.)
	var u := P.progress(copy,0)
	assert(u>0. and u<1.)
	var paid: float = copy.brass
	assert(P.lift(copy,0) and P.place(copy,0,0))
	assert(absf(P.progress(copy,0)-u)<.00001)
	assert(copy.fleet.prism.cut.size()==1 and copy.brass==paid)
	copy.couplings[4] = 0
	copy.advance_offline(90.)
	assert(absf(P.progress(copy,0)-u)<.00001)

func continuity(s):
	var probe = s.simulation_copy()
	var original := []
	for i in P.size(probe): original.append(P.progress(probe,i))
	var work := P.load_at(probe)
	assert(P.spec(probe,1))
	for i in P.size(probe): assert(is_equal_approx(original[i],P.progress(probe,i)))
	assert(P.load_at(probe)<work and not P.spare(probe))
	assert(P.spec(probe,0) and is_equal_approx(P.load_at(probe),work))
	var a = s.simulation_copy()
	var b = s.simulation_copy()
	if OS.get_environment("NORTH_SAVE_TEST")=="1":
		assert(s.save_game()==OK)
		a = s.get_script().new()
		a.restore(0.)
		assert(P.cooled(a)==P.cooled(s) and P.automatic(a)==P.automatic(s))
		assert(a.fleet.prism.beds==s.fleet.prism.beds and a.fleet.prism.pins==s.fleet.prism.pins)
	a.advance_offline(900.)
	for i in 900: b.advance(1.)
	assert(not P.active(a) and not P.active(b))
	assert(P.count(a)==P.count(b) and a.fleet.prism.cut==b.fleet.prism.cut)
	assert(absf(a.Honey.travel(a)-b.Honey.travel(b))<.0001 and is_equal_approx(a.brass,b.brass))
	a.rewind()
	assert(not P.open(a) and not P.count(a))

var last := 0.
var gaps := []
var passes := [0,0]
var sampled_pass := false

func sweep(t,k: int,mode: int):
	var g = t.game
	var s = g.state
	var b = t.map.fjord
	var i: int = s.fleet.prism.beds[k][0]
	var p: Vector2 = b.point(g,k)
	var start := p+Vector2.DOWN*38.
	if not sampled_pass:
		# A straight chord through the hub must never count as a sweep.
		t.pull(start,p-Vector2.DOWN*38.)
		assert(P.can_finish(s,k))
		b.until = 0
		await t.capture("grind")
	t.click(start,true,false)
	assert(b.held==80+k)
	if not sampled_pass: await t.capture("cut-choice")
	var cursor := start
	for j in 12:
		cursor = p+Vector2.DOWN.rotated((j+1)*mode*.19)*38.
		t.move_to(cursor)
		if j==6 and not sampled_pass: await t.capture("sweep")
	var u := P.progress(s,i)
	var forecast := P.preview(s,k,i,mode)
	var installed := P.preview(s,k,i,mode,true)
	var load_before := P.dry_load(s,k,i)
	var turns := P.turns(s,k,i)
	t.click(cursor,false,false)
	assert(P.finish_mode(s,i)==mode and not P.polish(s,k,i,-mode))
	assert(is_equal_approx(u,P.progress(s,i)))
	var actual: Vector3 = s.Honey.forecast(s,s.Honey.gear(s))
	assert(absf(installed.x-actual.x)<.0001 and absf(installed.y-actual.y)<.0001)
	if actual.z>0.: assert(absf(60.*P.turns(s,k,i)*(1.-u)/(actual.z*P.ratio(s,k))-installed.z)<.001)
	else: assert(is_inf(installed.z))
	var v: Vector3 = s.Delta.output(s,P.load_at(s))
	assert(absf(v.x-forecast.x)<.0001 and absf(v.y-forecast.y)<.0001)
	assert(absf(60.*P.turns(s,k,i)*(1.-u)/(v.z*P.ratio(s,k))-forecast.z)<.001)
	assert(is_equal_approx(P.dry_load(s,k,i),load_before*(1.22 if mode>0 else .62)))
	assert(is_equal_approx(P.turns(s,k,i),turns*(.62 if mode>0 else 1.)))
	if not sampled_pass:
		var a = s.simulation_copy()
		if OS.get_environment("NORTH_SAVE_TEST")=="1":
			assert(s.save_game()==OK)
			a = s.get_script().new()
			a.restore(0.)
			assert(P.finish_mode(a,i)==mode and absf(P.progress(a,i)-u)<.000001)
		assert(P.lift(a,i) and P.place(a,i,k) and P.finish_mode(a,i)==mode)
		assert(is_equal_approx(u,P.progress(a,i)))
		a.couplings[4] = 0
		a.advance_offline(90.)
		assert(is_equal_approx(u,P.progress(a,i)))
		sampled_pass = true
	passes[int(mode>0)] += 1
	record(t)

func record(t):
	gaps.append(t.elapsed-last)
	last = t.elapsed

var quotes := 0
var faster := 0
var timings := PackedInt64Array()

# Run real motor steps on either side of every proposed handoff. This
# also checks the predictions for beds that the route does not choose.
func check_choices(t,i: int):
	var g = t.game
	var s = g.state
	var b = t.map.fjord
	var f: Dictionary = s.fleet.prism
	var before := f.duplicate(true)
	var angle: float = s.Honey.travel(s)
	var funds: float = s.brass
	var p: Vector2 = b.card(i).get_center()
	var start := Time.get_ticks_usec()
	t.click(p,true,false)
	timings.append(Time.get_ticks_usec()-start)
	b.finish_request()
	b.compare(s,0.)
	b.finish_request()
	assert(b.times.size()==3 and f==before and s.brass==funds and s.Honey.travel(s)==angle)
	var same := P.kind(s,i)
	for k in 3:
		var trial = s.simulation_copy()
		var time: float = b.times[k]
		if not P.place(trial,i,k):
			assert(f.beds[k].size()==P.capacity(s) and is_inf(time))
			continue
		assert(b.drives[k].is_equal_approx(trial.Honey.forecast(trial,trial.Honey.gear(trial))))
		if not is_finite(time):
			trial.advance_offline(600.)
			assert(P.active(trial))
			continue
		quotes += 1
		trial.advance_offline(time-.05)
		assert(P.active(trial),str([P.count(s),i,k,time,"early"]))
		trial.advance(.10)
		assert(not P.active(trial),str([P.count(s),i,k,time,"late"]))
		if k!=same and time+1.<b.times[same]:
			if not faster:
				t.move_to(b.point(g,k))
				await t.capture("faster-bed")
				print("Alternate bed ",P.GLASS[k]," vs ",P.GLASS[same]," | ",time," vs ",b.times[same])
			faster += 1

func old_lens(s):
	# A pre-upgrade save may have outstanding travel calculated at 1.55x.
	var a = s.simulation_copy()
	a.fleet.prism.erase("cross_grind")
	a.brass = 1.e9
	for i in P.size(a):
		assert(P.place(a,i,i%3))
	a.advance(1.)
	var start := P.progress(a,0)
	assert(start>0. and P.powered_bed(a)==-1)
	if OS.get_environment("NORTH_SAVE_TEST")=="1":
		assert(a.save_game()==OK)
		a = s.get_script().new()
		a.restore(0.)
		assert(P.powered_bed(a)==-1 and is_equal_approx(start,P.progress(a,0)))
		assert(s.save_game()==OK)
	a.advance_offline(1800.)
	assert(P.count(a)==5 and P.powered_bed(a)==1)

func crowded(s):
	# Banked brass lets a returning player fill the third slot immediately.
	var a = s.simulation_copy()
	a.brass = 1.e9
	assert(P.place(a,1,2) and P.place(a,3,2))
	assert(P.cool(a,2) and not P.automatic(a))
	var match_time: float = a.prism_forecast(5,2).seconds
	var parallel: float = a.prism_forecast(5,0).seconds
	print("Crowded Iris | matched ",match_time," | parallel ",parallel)
	assert(parallel+5.<match_time)
	var paid: float = a.brass
	assert(P.place(a,3,0,true) and P.location(a,3)==0)
	assert(P.place(a,3,2,true) and a.brass==paid)
	assert(P.place(a,5,0))
	a.advance_offline(parallel-.05)
	assert(P.active(a))
	a.advance(.1)
	assert(not P.active(a))

func transfer(t,i: int,k: int):
	var g = t.game
	var s = g.state
	var b = t.map.fjord
	var f: Dictionary = s.fleet.prism
	var p: Vector2 = b.card(i).get_center()
	var dest: Vector2 = b.point(g,(k+1)%3)
	var u := P.progress(s,i)
	var brass: float = s.brass
	var shaft: float = s.Honey.travel(s)
	t.click(p,true,false)
	t.move_to(dest)
	b.finish_request()
	b.compare(s,0.)
	b.finish_request()
	await t.capture("transfer")
	t.click(dest,false,false)
	assert(P.location(s,i)==(k+1)%3 and is_equal_approx(u,P.progress(s,i)))
	assert(s.brass==brass and s.Honey.travel(s)==shaft)
	t.pull(p,b.point(g,k))
	assert(P.location(s,i)==k and is_equal_approx(u,P.progress(s,i)))
	assert(s.brass==brass and s.Honey.travel(s)==shaft)
	var disconnected = s.simulation_copy()
	disconnected.couplings[4] = 0
	assert(is_inf(disconnected.prism_forecast(i,k).seconds))
	var snapshot := f.duplicate(true)
	t.pull(p,Vector2(65,180))
	assert(f==snapshot)

func wire(t):
	var g = t.game
	var s = g.state
	var b = t.map.fjord
	var f: Dictionary = s.fleet.prism
	assert(P.linking(s) and not f.has("links"))
	await t.capture("links-earned")
	for k in 3:
		var start: Vector2 = b.lamp_point(g,k)
		var end: Vector2 = b.tag_point(g,k)
		t.wait_for_drive(t.decision)
		t.click(start,true,false)
		assert(b.held==60+k)
		t.move_to(end)
		assert(P.linked(s,k)==-1)
		if k==0: await t.capture("link-aim")
		t.click(end,false,false)
		assert(P.linked(s,k)==k and not P.available(s,k))
		if k==0:
			t.pull(end,start)
			assert(P.linked(s,k)==k)
			t.pull(end,end)
			assert(P.available(s,k))
			t.pull(start,end)
			assert(P.linked(s,k)==k)
		record(t)
	await t.capture("linked")
	var a = s.simulation_copy()
	a.brass = 1.e9
	assert(P.place(a,0,0) and P.place(a,1,0))
	a.advance(.1)
	if OS.get_environment("NORTH_SAVE_TEST")=="1":
		assert(a.save_game()==OK)
		a = s.get_script().new()
		a.restore(0.)
		assert(P.linked(a,0)==0 and s.save_game()==OK)
	var halted = a.simulation_copy()
	halted.couplings[4] = 0
	halted.advance_offline(600.)
	assert(P.treatment(halted,0)<0 and P.progress(halted,0)<.2)
	var full = a.simulation_copy()
	full.advance_offline(600.)
	assert(P.treatment(full,0)==0 and P.treatment(full,1)==-1)
	assert(not P.charged(full,0) and P.link(full,1,0) and P.linked(full,0)<0)
	assert(not P.charged(full,0))
	var first := P.turns(a,0,0)
	var h: Dictionary = a.fleet.hive
	var before: float = h.stop
	assert(is_equal_approx(before-h.start,TAU*first*(.2-a.fleet.prism.cut[0])/P.ratio(a,0)))
	for step in 1500:
		if P.treatment(a,0)>=0 or P.progress(a,0)>=.21: break
		a.advance(.1)
		if P.progress(a,0)<.2: assert(P.treatment(a,0)<0)
	assert(P.treatment(a,0)==0 and P.progress(a,0)<.21)
	assert(is_equal_approx(h.start,before) and is_equal_approx(P.turns(a,0,0),first*.38))
	a.advance(600.)
	assert(a.fleet.prism.cut==full.fleet.prism.cut)
	var mixed = s.simulation_copy()
	mixed.brass = 1.e9
	assert(P.place(mixed,0,1))
	var load := P.dry_load(mixed,1,0)
	mixed.advance_offline(600.)
	assert(P.treatment(mixed,0)==1 and is_equal_approx(P.dry_load(mixed,1,0),load*.3))
	var late = s.simulation_copy()
	late.brass = 1.e9
	assert(P.link(late,0,-1) and P.place(late,0,0))
	for step in 100:
		if P.progress(late,0)>.25: break
		late.advance(1.)
	var u := P.progress(late,0)
	assert(u>.2 and u<1. and P.treatment(late,0)<0)
	assert(P.link(late,0,3) and P.treatment(late,0)==3)
	assert(is_equal_approx(u,P.progress(late,0)))
	assert(P.place(late,0,1,true) and P.treatment(late,0)==3 and P.charged(late,1))

func play(t):
	var s = t.game.state
	var g = t.game
	var b = t.map.fjord
	var start: float = t.elapsed
	var fast: bool = t.decision==1.
	var check := fast and "prism" in OS.get_cmdline_user_args()
	var route := check and "--route" in OS.get_cmdline_user_args()
	var links := check and "--links" in OS.get_cmdline_user_args()
	var routed := [0,0,0]
	var matched := 0
	var auto_cool := check and "--auto-cool" in OS.get_cmdline_user_args()
	var hands_off := "--skip-finishing" in OS.get_cmdline_user_args()
	assert(P.open(s))
	if fast: t.key(KEY_L)
	else:
		t.key(KEY_D)
		t.settle()
		t.visit(b.LINK.get_center())
	t.settle()
	assert(b.inside)
	clearance(b)
	var f: Dictionary = s.fleet.prism
	for k in 3: assert(Rect2(65,166,670,400).has_point(b.point(g,k)))
	t.key(KEY_F1)
	await t.capture("prism-help")
	t.check_controls("Prism Fjord   [L]")
	t.key(KEY_ESCAPE)
	await t.capture("fjord")
	variations(s)
	var poor = s.simulation_copy()
	poor.brass = 0
	assert(not P.place(poor,0,0) and not P.active(poor))
	last = t.elapsed
	var pulses := 0
	var automatic := 0
	var flashed := false
	var fitted := 0
	var cooled := 0
	var sampled := false
	for n in P.TOTAL:
		if auto_cool and n<3:
			assert(P.cooled(s)==n and not P.toggle(s))
		if auto_cool and n==3:
			assert(P.cooled(s)==3 and g.survey.goal(s,17,-1)==P.advice(s))
			await t.capture("auto-cool-earned")
			var button: Vector2 = b.COOL.get_center()
			t.pull(button,b.pin(0).get_center())
			assert(not P.automatic(s))
			t.pull(button,button)
			assert(P.automatic(s))
			record(t)
		if check and n==1:
			var waiting = s.simulation_copy()
			waiting.brass = 0
			assert(P.advice(waiting)[0].contains("4M"))
			waiting.brass = P.price(s,0)
			assert(P.advice(waiting)[0].begins_with("Fit Beryl"))
			await t.capture("first-light")
		if P.spare(s):
			# Prioritize speed until pressure requires a lighter cut.
			var k: int = [1,0,1,0,0][n/2-1] if fast else int(f.pins[0]>=3)
			if t.hands_on: k = [0,1,0,1,0][n/2-1]
			var plan := P.pin_plan(s,k)
			var pin: Vector2 = b.pin(k).get_center()
			if check and n==2:
				t.click(pin,true,false)
				await t.capture("pin-plan")
				t.click(Vector2(780,446),false,false)
				assert(P.spare(s)==1 and f.pins==[0,0])
			t.pull(pin,pin)
			assert(f.pins==plan and not P.spare(s))
			record(t)
		if links and n==6: await wire(t)
		if links and n>6:
			for k in 3: assert(P.linked(s,k)==k and P.charged(s,k))
		if check and n==4:
			assert(not P.link(s,0,0))
			old_lens(s)
		if check and n==8: crowded(s)
		if check:
			var powered := P.powered_bed(s)
			assert(powered==((n-1)%3 if n>=4 else -1))
			if powered>=0:
				var legacy = s.simulation_copy()
				legacy.fleet.prism.erase("cross_grind")
				assert(P.powered_bed(legacy)==-1)
				for j in P.size(s):
					var same := P.kind(s,j)
					var factor := 1. if same==powered else .75
					assert(is_equal_approx(P.turns(s,powered,j),factor*P.turns(s,same,j)))
					assert(is_equal_approx(P.dry_load(s,powered,j),P.dry_load(legacy,powered,j)*(1. if same==powered else 1.35)))
					if same!=powered:
						assert(is_equal_approx(P.turns(legacy,powered,j),1.55*P.turns(legacy,same,j)))
		var linked_hits := 0
		for tick in 2000:
			if f.lit>n: break
			var assigned := false
			for i in P.size(s):
				if P.location(s,i)>=0 or P.progress(s,i)==1.: continue
				var k := P.kind(s,i)
				if not fast and P.active(s): break
				if f.beds[k].size()>=P.capacity(s): continue
				if s.brass<P.price(s,i): continue
				t.wait_for_drive(t.decision)
				var p: Vector2 = b.card(i).get_center()
				var dest: Vector2 = b.point(g,k)
				var funds: float = s.brass
				if check: await check_choices(t,i)
				else: t.click(p,true,false)
				if route:
					for j in 3:
						if b.times[j]+1.<b.times[k]: k = j
					if k!=P.kind(s,i):
						assert(k==P.powered_bed(s))
						routed[k] += 1
						dest = b.point(g,k)
					elif n>=4:
						matched += 1
				t.move_to(dest)
				if i==0 and n in [0,4]: await t.capture("prism-drag%d"%n)
				t.click(dest,false,false)
				assert(P.location(s,i)==k and absf(funds-s.brass-P.price(s,i))<.001)
				fitted += 1
				record(t)
				assert(not P.place(s,i,k))
				if n==0:
					t.wait_for_drive(2.)
					var u := P.progress(s,i)
					assert(u>0.)
					if check: await transfer(t,i,k)
					funds = s.brass
					t.pull(dest,p)
					assert(P.location(s,i)<0 and is_equal_approx(u,P.progress(s,i)))
					t.pull(p,dest)
					assert(is_equal_approx(u,P.progress(s,i)) and absf(funds-s.brass)<.001)
				assigned = true
				break
			if fast and P.active(s):
				var best := -1
				var peak := 0.
				for k in 3:
					if not f.beds[k]: continue
					var effort := P.load_of(s,k,f.beds[k][0])/(.53 if f.water==k else 1.)
					if effort>peak:
						peak = effort
						best = k
				if auto_cool and n>=3:
					assert(P.automatic(s) and f.water==best)
				if f.water!=best:
					var before := P.load_at(s)
					var p: Vector2 = b.point(g,best)
					t.pull(p,p)
					assert(f.water==best and P.load_at(s)<=before+.0001)
					cooled += 1
					record(t)
			if fast and n>0 and not assigned:
				for k in 3:
					if not P.ready(s,k): continue
					var piece: int = f.beds[k][0]
					if links and not P.pulse(s): break
					if check and f.get("light",{}).size()==n:
						assert(not P.pulse(s))
						break
					if check:
						var beam := P.pulse(s)
						assert(beam and P.available(s,beam.lamp) and P.ready(s,beam.bed))
						var trial = s.simulation_copy()
						var id: int = f.beds[beam.bed][0]
						var before := P.turns(s,beam.bed,id)
						assert(P.focus(trial,beam.lamp,beam.bed))
						var gain := P.load_at(s)-P.load_at(trial)
						if beam.quick: gain = (before-P.turns(trial,beam.bed,id))*(1.-P.progress(s,id))
						assert(gain>0. and is_equal_approx(gain,beam.saving))
						if n==2 and not f.has("light"):
							var plan := P.pin_plan(s,0)
							var before_pins: Array = f.pins.duplicate()
							var pin: Vector2 = b.pin(0).get_center()
							t.click(pin,true,false)
							await t.capture("transfer-preview")
							assert(f.pins==before_pins and plan!=before_pins)
							t.click(b.pin(1).get_center(),false,false)
							assert(f.pins==before_pins)
						if n in [1,2] and not f.has("light"):
							assert(g.survey.goal(s,17,-1)==[beam.action,beam.effect])
							await t.capture("pulse%d"%n)
					var lamp := -1
					for j in n:
						if not P.available(s,j): continue
						lamp = j
						if j%3==P.kind(s,piece): break
					if lamp<0: break
					var u := P.progress(s,piece)
					var load := P.load_at(s)
					var turns := P.turns(s,k,piece)
					t.click(b.lamp_point(g,lamp),true,false)
					assert(b.held==60+lamp,str([lamp,b.held,b.lamp_point(g,lamp)]))
					t.move_to(b.point(g,k))
					if n==5 and not f.has("light"): await t.capture("beam")
					t.click(b.point(g,k),false,false)
					assert(P.treatment(s,piece)==lamp and not P.focus(s,lamp,k))
					assert(is_equal_approx(u,P.progress(s,piece)))
					if lamp%3==P.kind(s,piece): assert(P.turns(s,k,piece)<turns)
					else: assert(P.load_at(s)<load)
					if n==5 and not sampled:
						continuity(s)
						sampled = true
					pulses += 1
					record(t)
					break
			if not assigned and not hands_off:
				for k in 3:
					if not P.can_finish(s,k): continue
					var i: int = f.beds[k][0]
					var rpm: float = s.Honey.forecast(s,s.Honey.gear(s)).z*P.ratio(s,k)
					var left := 60.*P.turns(s,k,i)*(1.-P.progress(s,i))/maxf(.01,rpm)
					if left<(5. if t.hands_on else 10.): continue
					var mode := 1
					if t.hands_on:
						# Allow up to 40% more time on one facet to reduce shared load.
						var busy: int = f.beds.filter(func(bed): return not bed.is_empty()).size()
						var deep := P.preview(s,k,i,1,true)
						var light := P.preview(s,k,i,-1,true)
						if light.z<=deep.z*(1.4 if busy>1 else 1.): mode = -1
					elif fast and P.load_of(s,k,i)>P.load_at(s)*.35 and f.beds.filter(func(bed): return not bed.is_empty()).size()>1: mode = -1
					t.wait_for_drive(.8)
					if P.can_finish(s,k) and f.beds[k][0]==i: await sweep(t,k,mode)
					break
			if links and n>=6 and f.lit==n:
				linked_hits = f.get("light",{}).values().filter(func(j):return j<3).size()
			t.wait_for_drive(.45 if assigned else 2.)
			if links and n>=6 and f.lit==n and not flashed and b.flashes:
				for k in b.flashes:
					if b.flashes[k].lamp!=P.linked(s,k): continue
					flashed = true
					t.wait_for_drive(.22)
					await t.capture("auto-pulse")
					break
			if tick==6 and n in [0,2,5,10]:
				if n==10 and OS.get_environment("PRISM_FILM"): await film(t,OS.get_environment("PRISM_FILM"))
				if n==5 and not fast:
					continuity(s)
					sampled = true
				await t.capture("prism%d"%n)
				t.key(KEY_V)
				t.settle()
				await t.capture("facet%d"%n)
				t.key(KEY_V)
				t.settle()
			if tick%20==0: motion(t)
		automatic += linked_hits
		assert(f.lit==n+1,str([n,f,s.brass,s.Honey.forecast(s,s.Honey.gear(s))]))
		record(t)
		print("Prism ",n+1," | ",snappedf(t.elapsed-start,.1)," | ",f.pins)
	assert(sampled and not P.active(s) and fitted==57)
	gaps.sort()
	if check:
		timings.sort()
		print("Prism forecasts ",quotes," | faster alternatives ",faster," | p95 us ",timings[int(timings.size()*.95)])
		assert(quotes>=114)
		if auto_cool:
			assert(P.automatic(s) and cooled<=6 and not P.toggle(s))
			print("PASS: Prism automatic coolant")
	print("Finishing passes ",passes)
	print("Prism timing | pulses ",pulses," | p95 gap ",gaps[int(gaps.size()*.95)]," | max gap ",gaps.back()," | over60 ",gaps.filter(func(x):return x>60).size())
	assert(not P.place(s,0,0))
	if links:
		assert(not f.has("links"))
		assert(flashed and automatic>=15 and pulses<38 and gaps.back()<35. and t.elapsed-start<1520.)
		print("PASS: linked lights | ",pulses," manual | ",automatic," links")
	elif route and auto_cool and not hands_off:
		assert(routed.min()>0 and matched>=12 and routed[0]+routed[1]+routed[2]+matched==47)
		assert(absf(t.elapsed-start-1482.75)<5.)
		print("PASS: Prism powered beds ",routed," | matching ",matched)
	if check and not route and not hands_off and not t.hands_on:
		assert(absf(t.elapsed-start-(1535.90 if auto_cool else 1539.90))<12.)
	if t.crown>0:
		# An unattended Conservatory reaches the fjord with extra brass
		# already banked, so fewer facets wait for their purchase price.
		var unattended := fast and "--unattended-garden" in OS.get_cmdline_user_args()
		var expected := 1428.40 if t.hands_on else 1491.95 if fast else 2487.55
		if hands_off:
			expected = 1557.90 if fast else 2928.95
			if unattended: expected = 1521.40
			assert(passes==[0,0])
		else:
			if unattended: expected = 1496.90
			assert(passes[1]>5 and sampled_pass and gaps.back()<35.)
			if fast: assert(passes[0]>0)
		if fast: assert(pulses>=45)
		assert(absf(t.elapsed-start-expected)<12.)
	await t.capture("prism12")
	t.key(KEY_ESCAPE)
	t.settle()
	print("PASS: Prism Fjord | %.2f seconds | %.2f cumulative | %d facets | %d coolant changes"%[t.elapsed-start,t.crown+t.elapsed,fitted,cooled])

# Exercise an isolated copy so recording never changes campaign timing.
func film(t,folder: String):
	var b = t.map.fjord
	var g = t.game
	var original = g.state
	var elapsed: float = t.elapsed
	var focus: Vector3 = g.focus
	var old := Vector3(g.yaw,g.pitch,g.zoom)
	DirAccess.make_dir_recursive_absolute(folder)
	g.state = original.simulation_copy()
	g.hud.hide()
	var stats := []
	var first: int = original.fleet.prism.water
	if first<0: first = b.focus
	var slot: int = original.couplings[4]
	for i in 180:
		if i==50: t.key(KEY_2 if slot==1 else KEY_1)
		if i==106: t.key(KEY_1 if slot==1 else KEY_2)
		motion(t,1./30.)
		var u := smoothstep(0.,179.,i)
		g.yaw = lerpf(-.64,.1,u)
		g.pitch = lerpf(.49,.87,u)
		g.zoom = lerpf(15.,43.,u)
		g.focus = b.root.global_position+b.bed(t.map,first).lerp(Vector3(0,0,-21),u)+Vector3.UP
		g.update_camera()
		await RenderingServer.frame_post_draw
		var image: Image = t.root.get_texture().get_image()
		assert(image.save_jpg(folder.path_join("%03d.jpg"%i),.96)==OK)
		stats.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	stats.sort()
	print("Prism flyover calls | median ",stats[90]," | p95 ",stats[171])
	g.state = original
	t.elapsed = elapsed
	g.focus = focus
	g.yaw = old.x
	g.pitch = old.y
	g.zoom = old.z
	g.hud.show()
	g.update_camera()
	t.wait_for_drive(0.)
