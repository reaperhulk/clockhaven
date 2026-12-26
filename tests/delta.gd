extends RefCounted
const D = preload("res://delta.gd")

# Check every possible choice at a fork, not just the played route.
func clearance(b):
	var pairs := 0
	var pump = b.Pump
	assert(pump.PIN<pump.BORE*cos(PI/12))
	assert(pump.CLOSED>pump.GUIDE-pump.DEPTH*.5)
	assert(pump.OPEN<pump.GUIDE+pump.DEPTH*.5)
	assert(pump.CLOSED+pump.KNOB-.029>pump.GUIDE+pump.DEPTH*.5)
	for i in 37:
		for j in D.SIZE:
			if not D.adjacent(i,j): continue
			for k in 3:
				var x: Vector3 = b.pivot(i,j,k)
				for a in 37:
					if a==i or a==j: continue
					assert(x.distance_to(b.site(a))>3.6)
					if not D.adjacent(i,a): continue
					for q in 3:
						var y: Vector3 = b.pivot(i,a,q)
						var sum: int = D.TEETH[k]+D.TEETH[q]
						assert(x.distance_to(y)>.05*maxi(sum,128-sum)+.20,str([i,j,a,k,q]))
						pairs += 1
	print("Saltglass fork envelopes ",pairs)
	for teeth in D.TEETH:
		# At both dead centres the rod is still inside the bore, and
		# the crosshead stays outside it. The pin clears both end bars.
		var r: float = b.Pump.radius(teeth)
		assert(1.11-r>.625 and 1.11+r<1.53 and r+.104<.625)
		assert(r+.05<.26 and is_equal_approx(r*32./(64-teeth),.18))
		# Check the entire swept envelope against the station rotor.
		assert(1.6+1.38<(96.-teeth)*.05)

func mesh(a,b,driver: int,driven: int):
	var d: Vector3 = b.global_position-a.global_position
	assert(absf(d.length()-.05*(driver+driven))<.00008 and absf(d.y)<.00002,str(d))
	var beta := atan2(d.x,d.z)
	var phase: float = (beta-a.global_rotation.y)*driver+(beta+PI-b.global_rotation.y)*driven
	assert(absf(angle_difference(phase,PI))<.001,str([phase,driver,driven]))

func check(t):
	var b = t.map.coast
	var prev = t.map.organ.banks[3]
	for wheel in b.line:
		mesh(prev,wheel,32,32)
		prev = wheel
	var s = t.game.state
	var d: Dictionary = s.fleet.delta
	for k in 2:
		var flowing: bool = D.active(s) and k<d.queue.front().help.size()
		assert(b.markers[k].visible==flowing)
		assert(b.markers[k+2].visible==(flowing and D.doubled(s)))
		if b.markers[k+2].visible:
			assert(absf(b.markers[k+2].position.distance_to(b.markers[k].position)-.92)<.00002)
		if flowing:
			var job: Dictionary = d.queue.front()
			var pipe = b.edges[job.site].pipes[k]
			var local: Vector3 = pipe.transform.affine_inverse()*b.markers[k].transform.origin
			assert(absf(local.x)<.0001 and absf(local.y)<.0001 and absf(local.z)<.921)
	for i in D.SIZE:
		var expected := 1. if d.links.has(i) else 0.
		if d.queue and i==d.queue.front().site: expected = smoothstep(0.,1.,D.progress(s))
		assert(is_equal_approx(b.drained[i],expected))
		assert(b.sites[i].visible!=b.edges.has(i))
	for i in b.edges:
		var job: Dictionary = d.links.get(i,{})
		if not job: job = d.queue.front()
		var e: Dictionary = b.edges[i]
		var lines: Array = [job.pipe] if job.has("pipe") and not job.help else job.help
		assert(e.pipes.size()==lines.size())
		assert(e.has("rod")==bool(job.help.size()))
		if e.has("rod"):
			var pin: Vector3 = e.crank.to_global(Vector3(0.,1.065,b.Pump.radius(e.teeth)))
			var local: Vector3 = e.rod.to_local(pin)
			assert(absf(local.z)<.00005 and absf(local.x)+.05<.26 and absf(local.y-1.065)<.00005)
			var closed: bool = not d.links.has(i) and D.doubled(s)
			var position := 1.268 if closed else 1.395
			if b.held==56 and b.focus==i and b.inspecting(s):
				var travel: float = t.map.pointer.y-t.map.start.y
				var dy: float = b.handle(t.game,1.268).y-b.handle(t.game).y
				position = clampf(position-.127*travel/dy,1.268,1.395)
			assert(is_equal_approx(e.valve.position.y,position))
		for k in e.pipes.size():
			var slide: Vector3 = e.pipes[k].transform.affine_inverse()*e.gates[k].position
			var expected := .31 if job.get("outlet",-1)==lines[k] else 0.
			assert(slide.distance_to(Vector3(expected,0,-1.16))<.00001)
			var inlet: Vector3 = b.site(lines[k])
			assert(e.pipes[k].position.is_equal_approx((inlet+b.site(i))*.5))
		var parent = prev if job.parent==D.GATE else b.edges[job.parent].drive
		mesh(parent,e.lower,32,e.teeth)
		mesh(e.upper,e.output,64-e.teeth,32)
		assert(e.hub.rotation.y==e.output.global_rotation.y or absf(angle_difference(e.hub.rotation.y,e.output.global_rotation.y))<.00001)

func motion(t,step := .22):
	var s = t.game.state
	var b = t.map.coast
	var start: float = s.Honey.travel(s)
	var old := {}
	for i in b.edges: old[i] = b.edges[i].hub.rotation.y
	t.wait_for_drive(step)
	var delta: float = s.Honey.travel(s)-start
	for i in old:
		var expected: float = delta*D.ratio(D.rank_at(s,i))
		var actual: float = b.edges[i].hub.rotation.y-old[i]
		assert(absf(angle_difference(expected,actual))<.00005,str([i,expected,actual]))
	check(t)

func continuity(s):
	var a = s.simulation_copy()
	var b = s.simulation_copy()
	var start := D.progress(s)
	a.couplings[4] = 0
	a.advance_offline(180.)
	assert(absf(start-D.progress(a))<.000001)
	a = s.simulation_copy()
	if OS.get_environment("NORTH_SAVE_TEST")=="1":
		assert(s.save_game()==OK)
		a = s.get_script().new()
		a.restore(0.)
		assert(D.automatic(a)==D.automatic(s) and D.gates(s)==D.gates(a))
		for field in ["links","order","queue","levels","loans"]: assert(a.fleet.delta[field]==s.fleet.delta[field])
		assert(absf(a.fleet.delta.drag-s.fleet.delta.drag)<1e-10 and absf(start-D.progress(a))<.000001)
	var stop: int = D.count(s)+s.fleet.delta.queue.size()
	a.advance_offline(620.)
	for j in 1240: b.advance(.5)
	assert(not D.active(a) and D.count(a)==stop)
	assert(a.fleet.delta.order==b.fleet.delta.order and a.fleet.delta.links==b.fleet.delta.links)
	assert(absf(a.Honey.travel(a)-b.Honey.travel(b))<.00001)
	assert(is_equal_approx(a.brass,b.brass))
	a.rewind()
	assert(not D.open(a) and not D.count(a))

func overload(s):
	# With the two governors disengaged, reproduce overload in
	# overdrive, then open the bypass without advancing the shaft.
	var stuck = s.simulation_copy()
	stuck.governor = false
	stuck.fleet.hive.shift = false
	stuck.couplings[4] = 2
	stuck.Honey.shift(stuck,0)
	assert(D.engage(stuck,1,true))
	assert(stuck.Honey.forecast(stuck,0).z==0.)
	stuck.advance_offline(2.)
	var frozen := D.progress(stuck)
	stuck.advance_offline(20.)
	assert(frozen==D.progress(stuck))
	assert(D.engage(stuck,1,false))
	assert(absf(frozen-D.progress(stuck))<.000001)
	assert(stuck.Honey.forecast(stuck,0).z>0.)
	stuck.advance_offline(10.)
	assert(D.progress(stuck)>frozen or D.count(stuck)>1)

func inspect(t):
	# Use the actual view switch but freeze time for the repeat-shift
	# test. The campaign settle helper advances the motor by 10 ms.
	t.key(KEY_V)
	t.game.flight.custom_step(3.)
	t.game.update_camera()
	t.wait_for_drive(0.)

func draw_cost(t,label: String):
	if not t.output: return
	print("Delta ",label," | calls ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)," | primitives ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))

func engage(t,keep: bool):
	var g = t.game
	var s = g.state
	var b = t.map.coast
	var job: Dictionary = s.fleet.delta.queue.front()
	var p: Vector2 = b.point(g,job.site)
	var dest: Vector2 = b.lever(g,job)
	assert(p.distance_to(dest)>34. and b.point(g,job.parent).distance_to(dest)>34.)
	assert(not D.engage(s,job.parent,true))
	var tap: bool = keep and ("delta" in OS.get_cmdline_user_args() or t.hands_on)
	if tap and job.site==0:
		t.pull(dest,dest+Vector2.RIGHT*30.)
		assert(not D.doubled(s))
	t.click(dest if tap else p,true,false)
	if tap: assert(b.held==b.VALVE)
	if keep: t.wait_for_drive(.75)
	var current: Vector3 = s.Honey.forecast(s,s.Honey.gear(s))
	var quote := D.preview(s)
	var u := D.progress(s)
	var rotation: float = s.Honey.travel(s)
	var stop: float = s.fleet.hive.stop
	var load := D.load_at(s)
	t.move_to(dest)
	if job.site==0: await t.capture("pump-preview")
	t.click(dest,false,false)
	assert(D.doubled(s) and not D.engage(s,job.site,true))
	assert(absf(D.progress(s)-u)<.000001 and s.Honey.travel(s)==rotation)
	assert(is_equal_approx(2.*load,D.load_at(s)))
	assert(is_equal_approx(s.fleet.hive.stop,lerpf(rotation,stop,.5)))
	assert(quote.is_equal_approx(s.Honey.forecast(s,s.Honey.gear(s))))
	if job.site==0:
		continuity(s)
		t.wait_for_drive(0.)
		await t.capture("pump-on")
		inspect(t)
		assert(b.inspecting(s) and b.fittings.visible)
		await t.capture("piston")
		draw_cost(t,"piston")
		var handle: Vector2 = b.handle(g)
		assert(Rect2(75,190,1130,420).has_point(handle))
		t.pull(handle,handle+Vector2.DOWN*32.)
		assert(D.doubled(s))
		t.pull(handle,handle+Vector2.UP*36.)
		assert(not D.doubled(s))
		t.wait_for_drive(0.)
		t.click(handle,true,false)
		assert(b.held==56)
		t.move_to(handle+Vector2.DOWN*34.)
		t.wait_for_drive(0.)
		check(t)
		await t.capture("piston-push")
		t.click(handle+Vector2.DOWN*34.,false,false)
		assert(D.doubled(s) and absf(D.progress(s)-u)<.000001)
		inspect(t)
		assert(not b.fittings.visible)
		if tap:
			t.pull(dest,dest)
			assert(not D.doubled(s))
			t.pull(p,dest)
			assert(D.doubled(s))
	if not keep or 2.*quote.z<=current.z:
		t.pull(p,dest)
		assert(not D.doubled(s) and absf(s.fleet.hive.stop-stop)<.000001)
		assert(absf(D.progress(s)-u)<.000001 and s.Honey.travel(s)==rotation)
		assert(is_equal_approx(load,D.load_at(s)))

func check_gates(s):
	var late = s.simulation_copy()
	assert(D.toggle_gates(late) and not D.gates(late))
	for step in 1000:
		if D.progress(late)>=.6: break
		late.advance(.25)
	var job: Dictionary = late.fleet.delta.queue.front()
	assert(job.help.is_empty() and D.progress(late)>=.6)
	var angle: float = late.Honey.travel(late)
	assert(D.toggle_gates(late) and job.outlet==job.parent)
	assert(D.toggle_gates(late) and job.help==[job.parent] and D.gate_stop(late)==INF)
	assert(late.Honey.travel(late)==angle)
	# An unbuilt parent can feed a queued station once it finishes.
	var branch = s.simulation_copy()
	var child: int = job.site+3
	assert(D.submit(branch,job.site,child,1))
	continuity(branch)
	branch.advance_offline(600.)
	assert(branch.fleet.delta.links[child].outlet==job.site)

# Complete the real queue on a copy, including inherited shaft speeds
# and crew loans. Compare the offer to the actual first pump stroke.
func offers(s,b,a: int,i: int) -> int:
	var d: Dictionary = s.fleet.delta
	var snapshot := d.duplicate(true)
	var quotes := 0
	for k in 3:
		var rank := D.rank_at(s,a)+k-1
		if rank not in range(3): continue
		var q := D.prospect(s,i,rank)
		var copy = s.simulation_copy()
		assert(D.submit(copy,a,i,k))
		for pending in d.queue: D.finish(copy)
		assert(D.level(copy,rank)==q.before and is_equal_approx(D.load_at(copy),q.load))
		var h: Dictionary = copy.fleet.hive
		var turns: float = (h.stop-h.start)*D.ratio(rank)/TAU
		assert(is_equal_approx(q.turns,turns))
		copy.governor = true
		var speed: float = copy.Honey.forecast(copy,copy.Honey.best_gear(copy)).z*D.ratio(rank)
		assert(is_equal_approx(q.rpm,speed),str([i,rank,q,speed]))
		if speed>0.: assert(is_equal_approx(q.seconds,turns*60/speed))
		else: assert(q.seconds==INF)
		D.finish(copy)
		assert(D.level(copy,rank)==q.after)
		if q.after>q.before: assert(q.step==3 and b.reward(rank,q).begins_with("3/3"))
		if q.before==3: assert(b.reward(rank,q)=="Fully staffed")
		quotes += 1
	assert(d==snapshot and quotes in [2,3])
	return quotes

# Keep the passive replay's site order and neutral gear. The only
# extra moves come from the board and Goals, after time to read them.
func follow(t):
	var g = t.game
	var s = g.state
	var b = t.map.coast
	var d: Dictionary = s.fleet.delta
	var start: float = t.elapsed
	var moves := {}
	var caught := 0
	var late := 0
	var crews := "--guilds" in OS.get_cmdline_user_args()
	var routing := crews or "--delta-route" in OS.get_cmdline_user_args()
	if routing:
		var poor = s.simulation_copy()
		poor.brass = 0
		assert(not g.survey.delta_link(poor))
		var start_brass: float = s.brass
		for guild in 3:
			var p: Vector2 = b.card(guild).get_center()
			t.pull(p,p)
			var link: Dictionary = g.survey.delta_link(s)
			assert(link.rank==guild and link.pair==guild and link.src==D.GATE)
			assert(not D.crew_sites(s,guild,{}))
			if guild==0: await t.capture("sluice")
			t.pull(p,p)
			assert(g.survey.delta_guild==-1)
		assert(not d.queue and s.brass==start_brass)
	for tick in 5000:
		if D.count(s)==D.SIZE: break
		var cue := D.cue(s)
		if cue:
			assert(g.survey.goal(s,16,-1)==[cue.action,cue.effect])
			t.wait_for_drive(t.decision)
			var fresh := D.cue(s)
			if not fresh or fresh.kind!=cue.kind or fresh.get("src",-1)!=cue.get("src",-1):
				late += 1
				print("Late ",cue.kind," at ",D.count(s)," after ",snappedf(D.progress(s),.01)," now ",fresh.get("kind","idle"))
				continue
			var points: PackedVector2Array = b.cue_points(g,fresh)
			var kind: String = fresh.kind
			if not moves.has(kind): await t.capture("guide-"+kind)
			if not moves and kind in ["Pipe","Divert"]:
				var queue: Array = d.queue.duplicate(true)
				t.pull(points[0],Vector2(730,112))
				assert(d.queue==queue and D.cue(s)==fresh)
			var owner: Dictionary = d.queue[0] if d.queue else {}
			if kind=="Pump" and moves.get(kind,0)==0:
				var stalled = s.simulation_copy()
				stalled.governor = false
				stalled.fleet.hive.shift = false
				stalled.couplings[4] = 0
				assert(D.cue(stalled).get("kind","")!="Pump")
			t.click(points[0],true,false)
			if points[0]!=points[1]:
				for step in 6:
					t.move_to(points[0].lerp(points[1],(step+1)/6.))
					t.wait_for_drive(.1)
			if not moves.has(kind) and kind=="Divert": await t.capture("guide-drag")
			if not moves.has(kind) and kind=="Pipe": await t.capture("pipe-drag")
			if kind=="Cast" and owner.has("grip") and D.salvage(s)>0:
				caught += 1
				var cancelled = s.simulation_copy()
				var balance: float = cancelled.brass
				var amount := D.salvage(cancelled)
				var funded := D.unfunded(cancelled)==0.
				assert(D.release_screen(cancelled,fresh.src,-1))
				if funded:
					assert(cancelled.brass==balance and D.doubled(cancelled))
					assert(cancelled.fleet.delta.queue[0].passed)
				else:
					assert(cancelled.brass==balance+amount and not D.salvage(cancelled))
				assert(not D.release_screen(cancelled,fresh.src,-1))
				var lost = s.simulation_copy()
				lost.advance_offline(300.)
				var finished: Dictionary = lost.fleet.delta.links[fresh.src]
				if funded: assert(finished.passed and not finished.has("recovered"))
				else: assert(finished.recovered==amount)
				assert(not lost.fleet.delta.links[fresh.dst].has("cast"))
			var recast := D.recast_site(s)
			var prior: float = s.brass
			if kind=="Cast" and recast>=0:
				var trial = s.simulation_copy()
				assert(not D.route_screen(trial,fresh.dst,fresh.src))
				var unattended = s.simulation_copy()
				unattended.advance_offline(300.)
				assert(unattended.fleet.delta.links[fresh.src].recovered==owner.recovered)
				assert(not unattended.fleet.delta.links[fresh.dst].has("cast"))
				assert(not unattended.fleet.delta.links[fresh.src].has("recast"))
				trial.brass = owner.recovered-1
				assert(not D.route_screen(trial,fresh.src,fresh.dst))
				trial = s.simulation_copy()
				assert(D.refund(trial) and D.recast_site(trial)<0)
				await t.capture("reinvest")
			t.click(points[1],false,false)
			if kind=="Cast" and recast>=0:
				assert(owner.reinvested==D.price(owner.site)/5 and s.brass==prior-owner.reinvested)
				assert(not D.route_screen(s,owner.site,recast) and not D.auxiliary(s))
				moves.Reinvest = moves.get("Reinvest",0)+1
			moves[kind] = moves.get(kind,0)+1
			match kind:
				"Pipe": assert(owner.pipe==fresh.dst)
				"Pump": assert(D.doubled(s) or owner.has("primed"))
				"Drain": assert(owner.outlet==fresh.dst)
				"Recover":
					if owner.has("reserve"):
						var frozen = s.simulation_copy()
						assert(D.latch(frozen,fresh.src,fresh.dst) and D.screen_stop(frozen)==INF)
						assert(D.latch(frozen,fresh.src,fresh.dst))
						frozen.advance_offline(300.)
						assert(frozen.fleet.delta.links[fresh.src].recovered==D.price(fresh.src)/5)
						if not moves.has("Latch"): await t.capture("latched")
						moves.Latch = moves.get("Latch",0)+1
					else: assert(owner.recovered==D.price(fresh.src)/5)
				"Divert": assert(fresh.src in owner.help)
				"Cast": assert(owner.get("mould",-1)==fresh.dst or owner.get("spent",-1)==fresh.dst)
				"Gate","Crew":
					var manual = s.simulation_copy()
					if kind=="Gate": assert(D.toggle_gates(manual) and not D.gates(manual))
					else: assert(D.toggle(manual) and not D.automatic(manual))
					assert(D.cue(manual).get("kind","")!=kind)
			assert(D.cue(s).get("kind","")!=kind or D.cue(s).get("src",-1)!=fresh.get("src",-1),str([fresh,D.progress(s)]))
			continue
		if routing:
			var link: Dictionary = g.survey.delta_link(s)
			if link:
				assert(g.survey.goal(s,16,-1)==g.survey.link_advice(s,link))
				assert(D.possible(s,link.src,link.dst))
				var q := D.prospect(s,link.dst,link.rank)
				assert(link.step==q.step and link.level==q.before and q.rpm>0.)
				var idx: int = D.count(s)+d.queue.size()
				if idx in [0,2,9,25,35]: await t.capture("route%d"%idx)
				t.wait_for_drive(t.decision)
				var dest: Vector2 = b.point(g,link.dst)
				if crews and D.level(s,link.rank)>0:
					var home: Vector2 = b.card(link.rank).get_center()
					var choices := D.crew_sites(s,link.rank,b.crew_cache)
					assert(choices.has(link.dst))
					var budget: float = s.brass
					var order: Array = d.queue.duplicate(true)
					if not moves.has("Fit"):
						assert(t.map.organ.played==[15,15,15])
						var poor = s.simulation_copy()
						poor.brass = 0
						assert(not D.crew_sites(poor,link.rank,b.crew_cache))
						var full = s.simulation_copy()
						assert(D.submit(full,link.src,link.dst,link.pair))
						assert(full.fleet.delta.queue.size()==D.capacity(full))
						assert(not D.crew_sites(full,link.rank,b.crew_cache))
						assert(D.refund(full) and full.brass==s.brass)
						assert(D.crew_sites(s,link.rank,b.crew_cache)==choices)
						t.pull(home,b.point(g,D.GATE))
						assert(s.brass==budget and d.queue==order)
					if idx==10:
						await loan_cases(t)
						var loan = s.simulation_copy()
						assert(D.count(loan)>=9 and D.level(loan,link.rank)==1)
						var other: int = (link.rank+1)%3
						assert(D.lend(loan,link.rank,other))
						assert(not D.crew_sites(loan,link.rank,b.crew_cache))
						assert(D.lend(loan,other,link.rank))
						assert(D.crew_sites(loan,link.rank,b.crew_cache)==choices)
					t.click(home,true,false)
					t.move_to(dest)
					assert(s.brass==budget and d.queue==order)
					if idx in [9,12,25,35]: await t.capture("crew%d"%idx)
					t.click(dest,false,false)
					assert(s.brass==budget-D.price(link.dst))
					assert(d.queue.back().parent==choices[link.dst].src and d.queue.back().pair==choices[link.dst].pair)
					moves.Fit = moves.get("Fit",0)+1
				else:
					t.pull(b.point(g,link.src),dest)
					assert(b.target==link.dst,str([link,b.target]))
					if idx in [0,2,9,25,35]: await t.capture("pair%d"%idx)
					t.wait_for_drive(t.decision)
					t.pull(b.card(link.pair).get_center(),dest)
				assert(d.queue.back().site==link.dst and d.queue.back().rank==link.rank)
				moves.Link = moves.get("Link",0)+1
				t.wait_for_drive(.7)
			else: t.wait_for_drive(.5)
			continue
		var help := D.cast_guide(s)
		var book: bool = help and help[0].begins_with("Queue")
		if not D.active(s) or book:
			var i: int = D.count(s)+d.queue.size()
			if i==5 or i==6: i = 11-i
			if i<D.SIZE and s.brass>=D.price(i):
				var parent := -1
				for a in D.SIZE+1:
					if D.possible(s,a,i):
						parent = a
						break
				assert(parent>=0)
				t.wait_for_drive(t.decision)
				var dest: Vector2 = b.point(g,i)
				t.pull(b.point(g,parent),dest)
				assert(b.target==i)
				t.pull(b.card(1).get_center(),dest)
				assert(d.queue.back().site==i)
				if book: moves.Queue = moves.get("Queue",0)+1
				t.wait_for_drive(.7)
				continue
		t.wait_for_drive(.5)
	print("Followed ",moves," | expired ",late," | seconds ",t.elapsed-start)
	assert(D.count(s)==D.SIZE)
	assert(D.gates(s) and D.automatic(s) and moves.Pipe==3)
	if routing:
		print("Guild route ",d.levels," | ",d.order)
		await t.capture("restored")
		assert(moves.Link==D.SIZE and moves.Latch>=1 and moves.Cast>=11)
		if crews:
			assert(moves.Fit==27 and t.elapsed-start<1240.)
			assert(t.map.organ.played==[17,17,17])
			print("PASS: guild fittings | ",moves.Fit," by crew")
		else: assert(moves.Reinvest==1)
		assert(d.levels.min()>=9 and late==0)
		assert(t.elapsed-start<1300. and t.gaps.all(func(gap):return gap[0]<36.))
		assert(d.links.values().filter(func(job):return job.has("cast")).size()==moves.Cast)
		t.key(KEY_V)
		t.settle()
		await t.capture("panorama")
		var exit: Vector2 = t.map.RIDGE_LINK.get_center()
		t.pull(exit,Vector2(850,215))
		assert(b.inside and b.wide)
		t.pull(exit,exit)
		assert(t.map.fjord.inside)
		t.key(KEY_ESCAPE)
		t.settle()
		print("PASS: Saltglass | routed")
		return
	assert(moves.Gate==1 and moves.Crew==1 and moves.Cast>=6 and moves.Queue>=24)
	assert(d.links.values().filter(func(job):return job.has("cast")).size()==moves.Cast)
	print("Castings across screen fill ",caught)
	assert(caught>0 and late==0 and moves.Reinvest==3 and absf(t.elapsed-start-1303.4)<12.)
	for gap in t.gaps: assert(gap[0]<50.)
	assert(t.elapsed-t.released<50.)
	t.key(KEY_ESCAPE)
	t.settle()
	print("PASS: Saltglass | guided")

func prepare_pipe(t):
	var s = t.game.state
	var b = t.map.coast
	var job: Dictionary = s.fleet.delta.queue[0]
	var n := D.count(s)
	var from: Vector2 = b.point(t.game,job.site)
	var to: Vector2 = b.point(t.game,job.parent)
	if n==0:
		assert(D.cue(s).kind=="Pipe")
		await t.capture("pipe-offer")
		t.pull(from,Vector2(730,112))
		assert(not job.has("pipe") and not D.lay_pipe(s,job.site,job.site))
	t.wait_for_drive(t.decision)
	var before := D.load_at(s)
	var u := D.progress(s)
	assert(u<.55)
	t.pull(from,to)
	assert(job.pipe==job.parent and D.progress(s)==u)
	assert(not D.lay_pipe(s,job.site,job.parent))
	if u<.15: assert(D.load_at(s)==before and not job.help)
	else: assert(D.load_at(s)<before and job.help==[job.parent])
	t.wait_for_drive(0.)
	check(t)
	if n==1:
		assert(u<.15)
		var rate: float = s.Honey.forecast(s,s.Honey.gear(s)).z
		var eta := D.flow_time(s,rate)
		assert(eta<D.time_left(s) and is_inf(D.flow_time(s,0.)))
		var forecast = s.simulation_copy()
		forecast.advance_offline(eta-1.)
		assert(D.active(forecast) and D.progress(forecast)>.95)
		forecast.advance_offline(2.)
		assert(not D.active(forecast))

		continuity(s)
		await t.capture("pipe-laid")
		for step in 120:
			if D.progress(s)>=.15: break
			t.wait_for_drive(.2)
			check(t)
		assert(job.help==[job.parent] and not job.has("outlet"))
		await t.capture("pipe-running")

var checks := 0
var shifts := 0
var resumes := 0
var drum_shifts := 0

func check_ratios(t):
	var g = t.game
	var s = g.state
	var n := D.count(s)
	var times := D.gear_times(s)
	for k in 3:
		var trial = s.simulation_copy()
		if trial.Honey.shifting(trial): assert(trial.Honey.allocate(trial,0))
		trial.Honey.shift(trial,k)
		var rate: float = trial.Honey.forecast(trial,k).z
		var expected := D.flow_time(trial,rate)
		var budget := D.pump_budget(s,k)
		assert((budget.x<budget.y)==(rate>0.))
		assert(is_equal_approx(expected,times[k]) or is_inf(expected) and is_inf(times[k]),str([n,k,expected,times]))
		checks += 1
		if n in [0,1,18]:
			trial.governor = true
			trial.North.govern(trial)
			var assisted := D.gear_times(trial)
			assert(assisted.size()==3)
			var auto_rate: float = trial.Honey.forecast(trial,k).z
			assert(is_equal_approx(assisted[k],D.flow_time(trial,auto_rate)) or is_inf(assisted[k]) and not auto_rate)
	var next := D.faster_gear(s,times)
	if next<0: return
	var old: int = s.Honey.gear(s)
	var stalled := is_inf(times[old])
	if next==3:
		var slot: int = 3-s.couplings[4]
		t.key(KEY_1 if slot==1 else KEY_2)
		assert(s.couplings[4]==slot and is_equal_approx(D.gear_times(s)[old],times[3]))
		drum_shifts += 1
		t.wait_for_drive(t.decision)
		return
	var p: Vector2 = t.map.organ.button(next+4).get_center()
	if not resumes and stalled:
		await t.capture("stalled")
		t.click(p,true,false)
		t.move_to(Vector2(790,570))
		t.click(Vector2(790,570),false,false)
		assert(s.Honey.gear(s)==old)
	var angle: float = s.Honey.travel(s)
	var progress := D.progress(s)
	t.click(p,true,false)
	if not resumes and stalled: await t.capture("ratio")
	t.click(p,false,false)
	assert(s.Honey.gear(s)==next and not s.Honey.shifting(s))
	assert(is_equal_approx(angle,s.Honey.travel(s)) and is_equal_approx(progress,D.progress(s)))
	if stalled: resumes += 1
	shifts += 1
	t.wait_for_drive(t.decision)

func play(t):
	var g = t.game
	var s = g.state
	var b = t.map.coast
	var start: float = t.elapsed
	var fast: bool = t.decision==1.
	var focused := "delta" in OS.get_cmdline_user_args() or "prism" in OS.get_cmdline_user_args()
	var chapter := fast and focused
	var follow_loop := "--follow-loop" in OS.get_cmdline_user_args()
	var loop := follow_loop or "--fit-loop" in OS.get_cmdline_user_args()
	var diverted := 0
	var prime := "--delta-prime" in OS.get_cmdline_user_args()
	var bank := prime and "--delta-bank" in OS.get_cmdline_user_args()
	var shifting := "--delta-shifts" in OS.get_cmdline_user_args()
	var pipes := shifting or prime or "--delta-pipes" in OS.get_cmdline_user_args()
	var casting := "--delta-cast" in OS.get_cmdline_user_args()
	var planning := casting or "--delta-queue" in OS.get_cmdline_user_args()
	var pours := 0
	var shown := false
	var early := false
	var gates := focused and not fast and "--delta-gates" in OS.get_cmdline_user_args()
	var crew: bool = gates or t.hands_on or (chapter and "--crew" in OS.get_cmdline_user_args())
	var salvage := crew or (chapter and "--recover" in OS.get_cmdline_user_args())
	var pumps := salvage or ((chapter or not fast) and "--delta-pumps" in OS.get_cmdline_user_args())
	var screens := 0
	var captured := []
	var drained := false
	var assist := fast or pumps or "--delta-divert" in OS.get_cmdline_user_args()
	var engaged := 0
	if fast: t.key(KEY_D)
	else:
		t.key(KEY_U)
		t.settle()
		t.visit(b.LINK.get_center())
	t.settle()
	assert(b.inside and D.open(s))
	var d: Dictionary = s.fleet.delta
	clearance(b)
	for i in 37: assert(Rect2(24,106,730,575).has_point(b.point(g,i)),str([i,b.point(g,i)]))
	t.key(KEY_F1)
	await t.capture("delta-help")
	t.check_controls("Brass screen")
	t.key(KEY_ESCAPE)
	await t.capture("delta")
	if shifting:
		s.governor = false
		s.couplings[4] = 2
		var high: Vector2 = t.map.organ.button(6).get_center()
		t.pull(high,high)
		assert(s.Honey.gear(s)==2 and not s.Honey.shifting(s))
	if focused and not fast and ("--delta-guide" in OS.get_cmdline_user_args() or "--delta-route" in OS.get_cmdline_user_args() or "--guilds" in OS.get_cmdline_user_args()):
		await follow(t)
		return
	assert(not D.lend(s,1,0))
	var poor = s.simulation_copy()
	poor.brass = 0
	assert(not D.submit(poor,D.GATE,0,1) and not D.active(poor))
	assert(not D.submit(s,D.GATE,1,1))
	var aids := 0
	var drains := 0
	var placed := 0
	var quoted := 0
	var last := 0
	var sampled := false
	var protected := false
	for tick in 10000:
		var n := D.count(s)
		if last!=n:
			print("Station ",n," | ",snappedf(t.elapsed-start,.1)," | ",d.levels)
			last = n
			motion(t)
			if chapter and n==4:
				assert(b.trained_rank==1 and D.level(s,1)==1)
				await t.capture("delta-trained")
			if fast and n in [9,17,21]:
				var home: int = 0 if n==17 else 1
				var src: Vector2 = b.card(home).get_center()
				var dst: Vector2 = b.card(1-home).get_center()
				var progress := D.progress(s)
				t.click(src,true,false)
				t.move_to(dst)
				if n==9: await t.capture("guild")
				t.click(dst,false,false)
				assert(d.loans.size()==(0 if n==17 else 1))
				assert(progress==D.progress(s))
			if n in [10,23,36]:
				await t.capture("delta%d"%n)
				if n==36: draw_cost(t,"network")
				t.key(KEY_V)
				t.settle()
				await t.capture("coast%d"%n)
				t.key(KEY_V)
				t.settle()
		if gates:
			if n<3: assert(not D.toggle_gates(s))
			if n==3 and not D.gates(s):
				assert(D.drains(s)==3)
				await t.capture("gates-unlocked")
				var gate: Vector2 = b.GATES.get_center()
				t.pull(gate,b.UNDO.get_center())
				assert(not D.gates(s))
				t.pull(gate,gate)
				assert(D.gates(s))
			if n>=3 and D.active(s):
				var job: Dictionary = d.queue[0]
				assert((job.parent in job.help)==(D.progress(s)>=.15))
				assert(job.has("outlet")==(D.progress(s)>=.55))
				if job.has("outlet"): assert(job.outlet==job.parent)
				if n==10 and job.has("outlet") and not drained:
					drained = true
					await t.capture("auto-drain")
		if crew and n<3: assert(not D.toggle(s))
		if crew and n==3 and not D.automatic(s):
			await t.capture("crew-unlocked")
			var button: Vector2 = b.CREW.get_center()
			var queue: Array = d.queue.duplicate(true)
			t.pull(button,b.UNDO.get_center())
			assert(not D.automatic(s) and queue==d.queue)
			t.pull(button,button)
			assert(D.automatic(s) and queue==d.queue)
		if n==D.SIZE: break
		if planning and not casting and D.active(s) and d.queue.front().has("passed"):
			assert(D.unfunded(s)==0. and D.doubled(s))
		if crew and D.active(s) and n in [10,34] and n not in captured and (d.queue[0].has("automatic") or d.queue[0].has("passed")):
			captured.append(n)
			await t.capture("crew-result%d"%n)
		if gates and n==10 and D.active(s) and D.progress(s)>=.15:
			if not d.queue[0].has("boost"): await t.capture("auto-inlet")
		if follow_loop and D.active(s):
			var cue := D.cue(s)
			if cue.get("kind","")=="Lend":
				var plan := D.transfer(s,cue.donor,0)
				assert(plan.levels[cue.donor]==D.level(s,cue.donor))
				assert(g.survey.goal(s,16,-1)==[cue.action,cue.effect])
				var points: PackedVector2Array = b.cue_points(g,cue)
				if not d.loans:
					await t.capture("fit-spare")
				t.click(points[0],true,false)
				t.move_to(points[1])
				b.change_hint(g.hud,s,-1,cue.donor,0)
				if not d.loans: await t.capture("fit-crew")
				t.click(points[1],false,false)
				assert(d.loans==plan.loans and is_equal_approx(b.change_load,D.load_at(s)))
				assert(absf(s.simulation_copy().advance_station()-b.change_times.y)<.01)
				t.wait_for_drive(t.decision)
				continue
			if cue.get("kind","") in ["Divert","Recover"]:
				var from: Vector2 = b.point(g,cue.src)
				var to: Vector2 = b.point(g,cue.dst)
				var before := D.load_at(s)
				t.click(from,true,false)
				t.move_to(to)
				if cue.kind=="Divert":
					b.change_hint(g.hud,s,cue.src)
					if diverted==0 or n==31: await t.capture("fit-divert%d"%n)
					assert(D.load_at(s)==before)
				t.click(to,false,false)
				if cue.kind=="Divert":
					diverted += 1
					assert(D.load_at(s)<before)
					var trial = s.simulation_copy()
					assert(absf(trial.advance_station()-b.change_times.y)<.01)
				else:
					screens += 1
					assert(d.queue[0].has("reserve") or d.queue[0].has("recovered"))
				t.wait_for_drive(t.decision)
				continue
		if assist and D.active(s) and D.progress(s)>.16:
			for a in [D.GATE]+d.order:
				if not D.can_help(s,a): continue
				if gates and n==0: await t.capture("first-inlet")
				var load := D.load_at(s)
				t.pull(b.point(g,a),b.point(g,d.queue[0].site))
				assert(load>D.load_at(s) and not D.divert(s,a))
				aids += 1
				if n==1 and not D.doubled(s): overload(s)
				if n==10 and d.queue.front().help.size()==1:
					t.wait_for_drive(0.)
					await t.capture("watercourse")
				t.wait_for_drive(1.)
				break
		if D.auxiliary(s) and not D.doubled(s) and not d.queue.front().has("boost"):
			if n==0 or pumps:
				await engage(t,pumps)
				if D.doubled(s): engaged += 1
		if bank and D.salvage(s)>0 and D.unfunded(s)>0. and s.brass<2*D.price(d.queue[0].site):
			var j: Dictionary = d.queue[0]
			var from: Vector2 = b.point(g,j.site)
			var to: Vector2 = b.point(g,j.outlet)
			var price := D.salvage(s)
			t.click(from,true,false)
			t.move_to(to)
			t.wait_for_drive(.35)
			if not screens: await t.capture("brass-return")
			var cash: float = s.brass
			var quote := D.flow_time(s,D.preview(s).z,true)
			t.click(to,false,false)
			assert(s.brass==cash+price and not D.doubled(s))
			assert(is_equal_approx(quote,D.time_left(s)))
			screens += 1
		if salvage and D.salvage(s) and not D.automatic(s):
			var job: Dictionary = d.queue.front()
			var before: float = s.brass
			var rotation: float = s.Honey.travel(s)
			var u := D.progress(s)
			assert(u>=.75 and not D.recover(s,job.site,-1))
			if n==10: await t.capture("screen-ready")
			t.pull(b.point(g,job.site),b.point(g,job.outlet))
			assert(job.recovered==D.price(job.site)/5 and s.brass==before+job.recovered)
			assert(is_equal_approx(u,D.progress(s)) and rotation==s.Honey.travel(s))
			assert(not D.recover(s,job.site,job.outlet) and not D.engage(s,job.site,true))
			screens += 1
			if n==10:
				t.wait_for_drive(0.)
				continuity(s)
				check(t)
				await t.capture("screen-cleared")
		if assist and D.draining(s):
			var job: Dictionary = d.queue.front()
			var load := D.load_at(s)
			var u := D.progress(s)
			assert(not D.drain(s,job.site,-1))
			if gates and n==0: await t.capture("first-drain")
			if n==10: await t.capture("drain")
			t.pull(b.point(g,job.site),b.point(g,job.help[0]))
			assert(job.outlet==job.help[0] and not D.drain(s,job.site,job.help[0]))
			assert(D.load_at(s)<load and D.progress(s)==u)
			assert(not D.recover(s,job.site,job.outlet))
			drains += 1
			if n==10:
				continuity(s)
				t.wait_for_drive(0.)
				await t.capture("drained")
				if crew:
					assert(D.screen_stop(s)<s.fleet.hive.stop)
					var full = s.simulation_copy()
					# One more brass will be minted before the screen fills.
					# Check the balance at collection, not at drain opening.
					full.brass += D.unfunded(full)-1.
					assert(is_equal_approx(D.unfunded(full),1.))
					full.advance_offline(200.)
					assert(full.fleet.delta.links[job.site].has("passed") and not full.fleet.delta.links[job.site].has("recovered"))
					var stopped = s.simulation_copy()
					stopped.couplings[4] = 0
					stopped.advance_offline(200.)
					assert(not stopped.fleet.delta.queue.front().has("recovered"))
					assert(is_equal_approx(D.progress(stopped),D.progress(s)))
					var cut = s.simulation_copy()
					assert(D.toggle(cut) and D.screen_stop(cut)==INF)
					assert(D.toggle(cut) and D.engage(cut,job.site,false))
					assert(D.screen_stop(cut)==INF)
					cut.advance_offline(200.)
					assert(not cut.fleet.delta.links[job.site].has("recovered"))
		if casting and D.casting(s) and d.queue.size()==2 and not d.queue[0].has("mould") and (D.unfunded(s)==0. or D.SOIL[d.queue[1].site]==2):
			var job: Dictionary = d.queue.front()
			var next: Dictionary = d.queue.back()
			var from: Vector2 = b.point(g,job.site)
			var to: Vector2 = b.point(g,next.site)
			assert(not D.route_screen(s,next.site,job.site))
			assert(g.survey.goal(s,16,-1)==D.cast_guide(s))
			if not pours: await t.capture("mould")
			t.click(from,true,false)
			for step in 6:
				t.move_to(from.lerp(to,(step+1)/6.))
				t.wait_for_drive(.1)
			var brass: float = s.brass
			var travel: float = s.Honey.travel(s)
			var stop: float = s.fleet.hive.stop
			if not pours or n==31: await t.capture("pour%d"%n)
			t.click(to,false,false)
			assert(job.get("mould",-1)==next.site or next.has("cast"))
			if not job.has("outlet") and not early:
				var gate = s.simulation_copy()
				assert(D.toggle_gates(gate) and not gate.fleet.delta.queue[0].has("mould"))
				early = true
				await t.capture("early")
			if not pours:
				assert(job.has("mould"))
				t.pull(from,to)
				assert(not job.has("mould"))
				t.pull(from,to)
				var bypass = s.simulation_copy()
				assert(D.engage(bypass,job.site,false) and not bypass.fleet.delta.queue[0].has("mould"))
				var manual = s.simulation_copy()
				assert(D.toggle(manual))
				manual.advance_offline(260.)
				assert(manual.fleet.delta.links[job.site].spent==next.site)
				assert(manual.fleet.delta.links[next.site].cast==job.site)
				var undo = s.simulation_copy()
				assert(D.refund(undo) and not undo.fleet.delta.queue[0].has("mould"))
				continuity(s)
				await t.capture("reserved")
			assert(brass==s.brass and stop==s.fleet.hive.stop and travel==s.Honey.travel(s))
			pours += 1
		if casting and D.active(s) and d.queue[0].has("spent") and not shown:
			await t.capture("cast")
			shown = true
			assert(d.queue.back().cast==d.queue.front().site and not D.salvage(s))
			var copy = s.simulation_copy()
			assert(D.refund(copy) and not D.salvage(copy))
			var active = s.simulation_copy()
			D.finish(active)
			var h: Dictionary = active.fleet.hive
			var j: Dictionary = active.fleet.delta.queue[0]
			assert(is_equal_approx((h.stop-h.start)*D.ratio(j.rank)/TAU,.8*D.turns(active,j.site)))
		var i: int = n+d.queue.size()
		if i==5 or i==6: i = 11-i
		var book := planning and n>=3 and D.doubled(s) and D.progress(s)>=.4
		if i<D.SIZE and d.queue.size()<(D.capacity(s) if fast or book else 1) and s.brass>=D.price(i):
			var parent := -1
			var pair := 1
			var best := INF
			for a in range(37):
				if not D.possible(s,a,i): continue
				for k in 3:
					var rank := D.rank_at(s,a)+k-1
					if rank not in range(3): continue
					var score := absf(float(rank-(2-D.SOIL[i] if fast else 1)))
					if score<best:
						parent = a
						pair = k
						best = score
			assert(parent>=0,str([i,d.order]))
			t.wait_for_drive(t.decision)
			var p: Vector2 = b.point(g,parent)
			var dest: Vector2 = b.point(g,i)
			t.pull(p,dest)
			assert(b.target==i and b.source==parent,str([i,parent,b.source,b.target,p,dest]))
			if chapter:
				for a in range(37):
					if D.possible(s,a,i): quoted += offers(s,b,a,i)
			if chapter and i==1:
				assert(D.rank_at(s,parent)==2)
				var invalid: Vector2 = b.card(2).get_center()
				var booked: Array = d.queue.duplicate(true)
				var balance: float = s.brass
				t.pull(invalid,dest)
				assert(booked==d.queue and balance==s.brass and b.target==i)
				assert(b.feedback.contains("Outside safe speeds"))
			var card: Vector2 = b.card(pair).get_center()
			var funds: float = s.brass
			if loop and i==0:
				# Hitting the inlet first, a missed release and a changed
				# balance must all leave the order uncommitted.
				for mode in ["direct","miss","stale"]:
					t.click(card,true,false)
					if mode!="direct": t.move_to(dest)
					t.move_to(p)
					if mode=="stale": s.brass = 0.
					t.click(Vector2(789,105) if mode=="miss" else p,false,false)
					assert(b.target==i and not d.queue and s.brass==(0. if mode=="stale" else funds))
					s.brass = funds
			t.click(card,true,false)
			t.move_to(dest)
			if i in [0,3,12,27]: await t.capture("delta-offer%d"%i)
			var release := dest
			var eta := 0.
			if loop:
				assert(b.crossed_site and not b.crossed_source)
				var times: Vector3 = b.fitting_times(s,pair)
				assert(times.is_finite(),str([n,times]))
				for mode in 3:
					var trial = s.simulation_copy()
					assert(D.submit(trial,parent,i,pair))
					if mode: assert(D.lay_pipe(trial,i,parent,mode==2))
					trial.advance_offline(times[mode]-.01)
					assert(D.active(trial),str([i,mode,times]))
					trial.advance_offline(.02)
					assert(not D.active(trial) and D.count(trial)==n+1,str([i,mode,times]))
				t.move_to(p)
				assert(b.crossed_source and not d.queue and s.brass==funds)
				if i in [0,14]: await t.capture("fit-pipe%d"%i)
				var twin := i!=0 and times.z<times.y
				release = dest if twin else p
				eta = times.z if twin else times.y
				if twin:
					t.move_to(dest)
					if i in [1,14,30]: await t.capture("fit-twin%d"%i)
			t.click(release,false,false)
			if loop:
				assert(d.queue[0].pipe==parent and d.queue[0].has("primed")==(release==dest))
				assert(absf(s.simulation_copy().advance_station()-eta)<.01)
			assert(d.queue and d.queue.back().site==i and absf(funds-s.brass-D.price(i))<.001)
			assert(not D.submit(s,parent,i,pair))
			if i==1 and fast:
				t.pull(b.UNDO.get_center(),b.UNDO.get_center())
				assert(d.queue.size()==1 and absf(funds-s.brass)<.001)
				t.pull(p,dest)
				t.pull(card,dest)
				assert(d.queue.size()==2)
			if fast and n==9 and d.queue.size()==D.capacity(s):
				var copy = s.simulation_copy()
				assert(D.lend(copy,0,1))
				assert(not D.lend(copy,2,0) and not copy.fleet.delta.loans)
				assert(D.refund(copy) and D.lend(copy,2,0))
				protected = true
			placed += 1
			if gates and i==3: check_gates(s)
			if i==14:
				continuity(s)
				sampled = true
			t.wait_for_drive(.7)
			if shifting: await check_ratios(t)
			if prime: await prime_pipe(t)
			elif pipes: await prepare_pipe(t)
			continue
		if shifting and D.active(s):
			var faster := D.faster_gear(s,D.gear_times(s))
			if faster>=0:
				await check_ratios(t)
				continue
		t.wait_for_drive(1.)
		if tick%41==0: motion(t)
	if chapter:
		assert(quoted>=72)
		print("PASS: Saltglass gear offers ",quoted)
	assert(protected==fast)
	assert(placed==36 and D.count(s)==36 and sampled and (aids>0)==assist)
	assert(not D.active(s) and not D.refund(s))
	for batch in b.batches:
		assert(batch.visible and batch.multimesh.visible_instance_count==batch.parts.size())
		# The headless dummy renderer returns identity for every MultiMesh transform.
		if DisplayServer.get_name()=="headless": continue
		for k in batch.live.size():
			assert(batch.multimesh.get_instance_transform(k).is_equal_approx(batch.live[k].global_transform))
	if OS.get_environment("DELTA_FILM"): await film(t,OS.get_environment("DELTA_FILM"))
	t.key(KEY_ESCAPE)
	t.settle()
	print("Manual drains ",drains," | Delta seconds ",t.elapsed-start)
	assert(drains==(3 if gates else 36 if assist else 0))
	if not prime and not loop: print("Auxiliary pumps ",engaged)
	if pumps: assert(engaged==36)
	if assist:
		assert(aids==(23 if gates else 56))
		for gap in t.gaps: assert(gap[0]<60.)
	# Earlier chapters affect the brass available to fund each diversion.
	# The active route now uses delayed Atlas clutches and releases both keys.
	var expected_seconds := 1588.82 if fast else (1452.30 if pumps else (1725.62 if assist else 2240.70))
	if gates:
		assert(screens==3)
		print("Auto recoveries ",d.links.values().filter(func(job):return job.has("automatic")).size())
		if casting:
			var made: int = d.links.values().filter(func(job):return job.has("cast")).size()
			print("Pours ",pours," cast ",made," time ",t.elapsed-start)
			assert(pours==made and made==10 and shown and early)
			assert(d.links.values().filter(func(job):return job.has("automatic")).size()==22)
			for link in d.links.values():
				if link.has("spent"):
					assert(not link.has("recovered") and d.links[link.spent].cast==link.site)
			for gap in t.gaps: assert(gap[0]<40.)
			print("PASS: Saltglass castings")
		elif planning:
			# The chapter starts with plain outputs. The final five sites are funded.
			# Check that the crew leaves both pumps running in order.
			for index in range(3,D.SIZE):
				var link: Dictionary = d.links[d.order[index]]
				assert(link.has("automatic")==(index<31))
				assert(link.has("passed")==(index>=31))
				assert(link.boost==(index>=31) and link.has("recovered")==(index<31))
			print("PASS: Saltglass queue")
		else: assert(d.links.values().filter(func(job):return job.has("automatic")).size()==24)
		assert(not D.toggle_gates(s))
		expected_seconds = 1262.42 if casting else (1370.08 if planning else 1509.52)
		print("PASS: 33 automatic gates")
	elif focused and not fast:
		expected_seconds = 1552.74 if pumps else (1745.84 if assist else 2260.14)
	if chapter:
		expected_seconds = 1347.5 if salvage else (1471.28 if pumps else 1606.04)
		if crew:
			var taken: int = d.links.values().filter(func(j): return j.has("automatic")).size()
			var passed: int = d.links.values().filter(func(j): return j.has("passed")).size()
			print("Crew ",taken," passed ",passed," time ",t.elapsed-start)
			assert(screens==3 and taken==28 and passed==5)
			assert(not D.toggle(s))
			for gap in t.gaps: assert(gap[0]<27.)
			expected_seconds = 1337.5
			print("PASS: Delta crew")
		elif salvage:
			assert(screens==36)
			for gap in t.gaps: assert(gap[0]<25.)
			print("PASS: 36 brass screens")
	if loop:
		for job in d.links.values(): assert(job.parent==job.pipe and job.outlet==job.pipe)
		if follow_loop:
			assert(d.loans.size()==3 and D.level(s,1)==3 and D.level(s,0)==3)
			assert(diverted>0 and screens>0 and t.elapsed-start<1400.)
			assert(t.gaps.all(func(gap):return gap[0]<60.) and t.elapsed-t.released<60.)
		print("PASS: Delta station loops | ",diverted," extra diversions | ",screens," collections")
	elif shifting:
		print("Manual shift checks ",checks," | ",shifts," shifts | ",resumes," resumes")
		assert(checks>=108 and resumes>0 and drum_shifts>0 and shifts>resumes)
		assert(t.elapsed-start<1950. and t.gaps.all(func(gap):return gap[0]<80.))
		print("PASS: Delta inlet gears | upstream shifts ",drum_shifts)
	elif pipes:
		assert(not D.gates(s) and not aids and not drains)
		for j in d.links.values(): assert(j.outlet==j.pipe and j.help==[j.pipe])
		if prime:
			var twins: int = d.links.values().filter(func(j):return j.get("boost",false)).size()
			print("Twin starts ",twins+screens," | Recoveries ",screens," in ",t.elapsed-start," s")
			assert(twins+screens==36 and screens==(4 if bank else 0))
			assert(absf(t.elapsed-start-(1611.94 if bank else 1645.76))<6.)
			if bank:
				assert(t.gaps.all(func(gap):return gap[0]<60.) and t.elapsed-t.released<60.)
			print("PASS: twin pump loops")
		else:
			assert(absf(t.elapsed-start-1878.88)<12.)
			assert(t.gaps.all(func(gap):return gap[0]<80.))
			print("PASS: 36 return pipes")
	elif t.hands_on:
		print("Crew collections ",d.links.values().filter(func(j): return j.has("automatic")).size()," | manual ",screens)
		assert(screens==3 and absf(t.elapsed-start-1341.5)<12.)
	else: assert(absf(t.elapsed-start-expected_seconds)<12.)
	print("PASS: Saltglass | %.2f seconds | %.2f cumulative | %d manual diversions"%[t.elapsed-start,t.crown+t.elapsed,aids+diverted])

func film(t,folder: String):
	var game = t.game
	var b = t.map.coast
	DirAccess.make_dir_recursive_absolute(folder)
	var old := Vector3(game.yaw,game.pitch,game.zoom)
	var focus: Vector3 = game.focus
	var state = game.state
	var elapsed: float = t.elapsed
	game.state = state.simulation_copy()
	game.hud.hide()
	for i in 240:
		if i==40: t.key(KEY_1)
		if i==114: t.key(KEY_2)
		motion(t,1./30.)
		var u := smoothstep(0.,239.,i)
		game.yaw = lerpf(-.63,.18,u)
		game.pitch = lerpf(.49,1.04,u)
		game.zoom = lerpf(14.1,52.,u)
		game.focus = b.root.global_position+Vector3(lerpf(-6.2,0.,u),lerpf(1.68,.66,u),lerpf(-13.,-20.,u))
		game.update_camera()
		await RenderingServer.frame_post_draw
		var image: Image = t.root.get_texture().get_image()
		assert(image.save_jpg(folder.path_join("%03d.jpg"%i),.958)==OK)
		if i%40==0: print("Frame ",i," | calls ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)," | rpm ",game.state.speed*game.state.ratio(game.state.drive)*game.state.gearing(game.state.couplings[4])*game.state.Honey.ratio(game.state.Honey.gear(game.state))*60/TAU)
	game.state = state
	t.elapsed = elapsed
	game.focus = focus
	game.yaw = old.x
	game.pitch = old.y
	game.zoom = old.z
	game.hud.show()
	game.update_camera()

func loan_cases(t):
	var g = t.game
	var s = g.state
	var b = t.map.coast
	var d: Dictionary = s.fleet.delta
	var before: Array = d.queue.duplicate(true)
	var brass: float = s.brass
	var angle: float = s.Honey.travel(s)
	var progress := D.progress(s)
	var home: Vector2 = b.card(1).get_center()
	var dest: Vector2 = b.card(0).get_center()
	var plan := D.transfer(s,1,0)
	assert(plan.has("levels") and plan.levels==[2,0,1],str([d.levels,plan]))
	var preview := D.pump_change(s,plan.levels[0])
	var r := D.ratio(d.queue[0].rank)
	var load := D.load_at(s)
	t.click(home,true,false)
	t.move_to(dest)
	await t.capture("loan-preview")
	assert(not d.loans and before==d.queue and load==D.load_at(s))
	t.click(Vector2(767,170),false,false)
	assert(not d.loans)
	var at: Vector2 = b.point(g,d.queue[0].site)
	t.click(home,true,false)
	await t.capture("loan-offer")
	t.move_to(at)
	assert(b.loan_target(s,1,at,b.hit(g,at))==0)
	var later = s.simulation_copy()
	var link: Dictionary = g.survey.delta_link(later)
	assert(D.submit(later,link.src,link.dst,link.pair))
	var full = later.simulation_copy()
	var last := D.branch(full,-1,{})
	assert(last)
	assert(D.submit(full,last.src,last.dst,last.pair))
	assert(D.transfer(full,2,0).reason.begins_with("Last queue slot"))
	assert(not D.lend(full,2,0) and D.refund(full) and D.lend(full,2,0))
	var assisted = later.simulation_copy()
	assert(D.lend(assisted,1,0))
	var base_time := stroke_time(later)
	var loan_time := stroke_time(assisted)
	assert(loan_time<base_time)
	var cut: float = later.fleet.hive.stop-later.fleet.hive.start
	var next_cut: float = assisted.fleet.hive.stop-assisted.fleet.hive.start
	assert(is_equal_approx(cut,.9*next_cut))
	print("Station 10 | %.2f s with Foundry | %.2f s with Sluice | next cut %.2f → %.2f turns"%[base_time,loan_time,cut/TAU,next_cut/TAU])
	assert(b.loan_target(later,1,at,later.fleet.delta.queue[0].site)==-1)
	await t.capture("pump-loan")
	t.click(at,false,false)
	assert(d.loans==plan.loans and D.level(s,1)==0)
	assert(is_equal_approx(preview.load*r,D.load_at(s)) and load>D.load_at(s))
	var rpm: float = s.Honey.forecast(s,s.Honey.gear(s)).z*r
	assert(is_equal_approx(rpm,preview.rpm))
	assert(before==d.queue and D.progress(s)==progress and angle==s.Honey.travel(s))
	await t.capture("loan-running")
	t.click(dest,true,false)
	t.move_to(home)
	await t.capture("loan-return")
	t.click(home,false,false)
	assert(not d.loans and before==d.queue and s.brass==brass)
	assert(D.load_at(s)==load and D.progress(s)==progress and angle==s.Honey.travel(s))
	print("Crew loan | %.2f → %.2f Nm at pump | %.2f rpm | stroke %.3f"%[load/r,preview.load,rpm,progress])

func stroke_time(s) -> float:
	for tick in 1800:
		if D.count(s)==10: return tick*.1
		s.advance(.1)
	assert(false,"Pump did not finish")
	return INF

func prime_pipe(t):
	var g = t.game
	var s = g.state
	var b = t.map.coast
	var job: Dictionary = s.fleet.delta.queue[0]
	var n := D.count(s)
	var from: Vector2 = b.point(g,job.site)
	var to: Vector2 = b.point(g,job.parent)
	t.wait_for_drive(t.decision)
	if n==1: verify_curves(s)
	if n==0:
		await t.capture("start-loop")
		t.click(from,true,false)
		t.move_to(to)
		t.click(Vector2(760,110),false,false)
		assert(not job.has("pipe") and not job.has("primed"))
	t.click(from,true,false)
	if n==14:
		# Both pointer samples miss the hub. The stroke crosses its center.
		var past := to+from.direction_to(to)*42.
		assert(b.hit(g,past)!=job.parent)
		t.move_to(past)
	else: t.move_to(to)
	assert(b.traced_inlet==job.parent)
	t.wait_for_drive(.35)
	if n in [0,1,14,31]: await t.capture("loop%d"%n)
	var quote := D.pipe_quote(s)
	var twin := quote.y<quote.x
	var dest := from if twin else to
	if n in [0,1,31]:
		# Commit the pipe separately. A slow first cut opens the
		# inlet later, while the first site is already taking water.
		t.click(to,false,false)
		t.wait_for_drive(0.)
		assert(job.pipe==job.parent and not D.doubled(s))
		var hint := D.cue(s)
		assert(hint.kind=="Pump" and hint.src==job.parent and hint.dst==job.site)
		assert(not D.return_stroke(s,job.site,job.parent))
		await t.capture("return%d"%n)
		if n==1:
			var weak = s.simulation_copy()
			weak.governor = false
			weak.fleet.hive.shift = false
			weak.couplings[4] = 2
			weak.Honey.shift(weak,0)
			assert(not D.return_stroke(weak,job.parent,job.site))
			assert(D.cue(weak).get("kind","")!="Pump")
			# The player can finish the stroke on either side of the
			# gate opening, even after the gravity drain has opened.
			for stage in [.19,.58]:
				var late = s.simulation_copy()
				for tick in 240:
					if D.progress(late)>=stage: break
					late.advance(.5)
				var u := D.progress(late)
				assert(u>=stage)
				var predicted := D.pipe_quote(late)
				assert(D.return_stroke(late,job.parent,job.site))
				assert(D.doubled(late) and is_equal_approx(D.progress(late),u))
				var speed: float = late.Honey.forecast(late,late.Honey.gear(late)).z
				assert(is_equal_approx(predicted.y,D.flow_time(late,speed)))
				late.advance_offline(600.)
				assert(not D.return_stroke(late,job.parent,job.site))
			t.pull(to,Vector2(760,110))
			assert(not job.has("primed") and not D.doubled(s))
		t.click(to,true,false)
		assert(b.return_site==job.site)
		if n==0:
			assert(D.auxiliary(s))
			dest = b.lever(g,job)
	if twin:
		t.move_to(dest)
		t.wait_for_drive(.35)
		if n in [0,1,14,31]: await t.capture("prime%d"%n)
	quote = D.pipe_quote(s)
	var at := D.progress(s)
	var angle: float = s.Honey.travel(s)
	var price: float = s.brass
	t.click(dest,false,false)
	assert(not D.return_stroke(s,job.parent,job.site))
	assert(job.get("pipe",-1)==job.parent,str([n,job,quote,at]))
	assert(is_equal_approx(at,D.progress(s)) and angle==s.Honey.travel(s) and price==s.brass)
	assert(D.doubled(s)==(twin and at>=.15) and job.has("primed")==(twin and at<.15))
	var rate: float = s.Honey.forecast(s,s.Honey.gear(s)).z
	var eta := D.flow_time(s,rate)
	assert(is_equal_approx(eta,quote.y if twin else quote.x),str([n,eta,quote]))
	t.wait_for_drive(0.)
	check(t)
	if n in [0,1,14]:
		print("Loop ",n," at ",at," ",quote)
		await t.capture("armed%d"%n)
		continuity(s)
		if n==1:
			assert(job.has("primed"))
			var weak = s.simulation_copy()
			weak.governor = false
			weak.fleet.hive.shift = false
			weak.couplings[4] = 2
			weak.Honey.shift(weak,0)
			var cut: Dictionary = weak.fleet.delta.queue[0]
			for tick in 1200:
				if cut.help: break
				weak.advance(.1)
			assert(cut.help and not cut.has("primed") and not D.doubled(weak),str([cut,D.progress(weak)]))
			assert(D.preview(weak).z==0.)
			weak.advance_offline(600.)
			assert(D.count(weak)==2 and not cut.has("boost"))
		for step in 140:
			if D.progress(s)>=.15: break
			t.wait_for_drive(.2)
			check(t)
		assert(not job.has("primed") and D.doubled(s)==twin)
		await t.capture("driving%d"%n)

func verify_curves(s):
	var copy = s.simulation_copy()
	for drum in [1,2]:
		for k in 3:
			for auto in [false,true]:
				for shift in [false,true]:
					copy.couplings[4] = drum
					copy.fleet.hive.gear = k
					copy.governor = auto
					copy.fleet.hive.shift = shift
					var lines := D.pump_curves(copy)
					for load in [0.,4.,16.94,22.,33.88,80.,120.]:
						assert(absf(D.pump_rpm(lines,load)-D.steady_rpm(copy,load))<.0001)
	var start := Time.get_ticks_usec()
	for i in 80:
		D.pipe_quote(s)
	var elapsed := Time.get_ticks_usec()-start
	start = Time.get_ticks_usec()
	for i in 80:
		for load in [16.94,13.2,33.88,26.4]: D.steady_rpm(s,load)
	print("Pipe preview | %.3f ms for both times | %.3f ms for four separate load forecasts"%[elapsed/80000.,(Time.get_ticks_usec()-start)/80000.])
