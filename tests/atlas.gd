extends RefCounted
const E = preload("res://ephemeris.gd")
var train := preload("res://tests/silk.gd").new()

func mesh(t):
	var m = t.map.atlas
	var s = t.game.state
	var last = t.map.arcade.wheels[9]
	for g in m.fixed:
		train.mesh(last,g,32,32)
		last = g
	assert(absf(angle_difference(last.rotation.y,m.reduction[0].rotation.y))<.00001)
	train.mesh(m.reduction[0],m.reduction[1],12,48)
	for j in 3:
		assert(absf(angle_difference(m.pinions[j].rotation.y,m.reduction[1].rotation.y))<.00001)
		train.mesh(m.pinions[j],m.gears[j],E.TEETH[j],60-E.TEETH[j])
		assert(absf(angle_difference(m.arms[j].rotation.y,-E.angle(s,j)))<.00001)

func advance(t,dt: float):
	var b = t.map.atlas
	var s = t.game.state
	var at: float = s.Honey.travel(s)
	var positions := []
	for g in b.gears: positions.append(g.rotation.y)
	t.wait_for_drive(dt)
	var step: float = s.Honey.travel(s)-at
	for j in 3:
		var expected: float = positions[j]-step/E.PERIOD[j]
		assert(absf(angle_difference(expected,b.gears[j].rotation.y))<.00001)
	mesh(t)

func continuity(t):
	var s = t.game.state
	var a = s.simulation_copy()
	var b = s.simulation_copy()
	a.couplings[4] = 0
	var angles := []
	for j in 3: angles.append(E.angle(a,j))
	a.advance_offline(300.)
	for j in 3: assert(angles[j]==E.angle(a,j))
	a = s.simulation_copy()
	if OS.get_environment("NORTH_SAVE_TEST")=="1":
		assert(s.save_game()==OK)
		a = s.get_script().new()
		a.restore(0.)
		assert(E.active(a) and absf(E.motion(a)-E.motion(b))<.00001)
		assert(a.fleet.atlas.get("follow",[])==b.fleet.atlas.get("follow",[]))
	a.advance_offline(180.)
	for i in 720: b.advance(.25)
	assert(not E.active(a) and not E.active(b))
	assert(a.fleet.atlas==b.fleet.atlas)
	assert(is_equal_approx(a.shafts[4],b.shafts[4]) and is_equal_approx(a.brass,b.brass))
	a.rewind()
	assert(not E.open(a) and not E.count(a))

func tap(t,p):
	t.wait_for_drive(t.decision)
	t.pull(p,p)

var plans := 0
var error := 0.

func plan_chart(t):
	var b = t.map.atlas
	var game = t.game
	var s = game.state
	var a: Dictionary = s.fleet.atlas
	var start: int = a.turns
	var chart: int = a.chart
	var longest: int = E.SKY[chart].max()
	var lead: int = E.SKY[chart].find(longest)
	for j in 3:
		if j!=lead: tap(t,b.moon(game,j))
	t.wait_for_drive(t.decision)
	var k := 3
	while E.STEPS[k]>longest: k -= 1
	var src: Vector2 = b.moon(game,lead)
	t.click(src,true,false)
	t.wait_for_drive(.6)
	t.click(b.stop_point(game,lead,k),false,false)
	assert(E.active(s))
	var predicted := 0.
	var scheduled := 0.
	var launch: float = t.elapsed
	var initial: int = a.strokes
	var last := initial
	for frame in 300:
		var left := E.carry(s)
		if left.max() and not a.has("follow") and t.elapsed-t.released>=t.decision and a.stroke-a.remaining+E.motion(s)>=a.stroke*.5:
			var hub: Vector2 = b.center(game)
			var pick := 0
			while pick<3 and E.STEPS[pick+1]<=left.max(): pick += 1
			var end: Vector2 = b.notch(game,pick)
			var before := E.angle(s,lead)
			if not plans:
				assert(not E.schedule(s,8) and not E.schedule(s,3))
				t.pull(hub,hub+Vector2(54,54))
				assert(not a.has("follow"))
				t.pull(hub,b.notch(game,0))
				assert(a.follow[1]==1)
				t.pull(hub,end)
				assert(a.follow[1]==2)
				t.pull(hub,hub)
				assert(not a.has("follow") and E.angle(s,lead)==before)
			t.click(hub,true,false)
			assert(b.held==7)
			t.move_to(end)
			if not plans: await t.capture("next-preview")
			if left.count(0)<2: await t.capture("next-pair")
			scheduled = E.next_preview(s,left,E.STEPS[pick]).z
			advance(t,.6)
			assert(a.strokes==last)
			var stop: float = s.fleet.hive.stop
			var travel: float = s.Honey.travel(s)
			t.click(end,false,false)
			assert(s.fleet.hive.stop==stop and s.Honey.travel(s)==travel)
			assert(a.follow[1]==E.STEPS[pick])
			if not plans:
				await t.capture("next-queued")
				continuity(t)
			plans += 1
		# Across a handoff no sleeve can reverse, jump ahead of its gear,
		# or lose angle while driving through both strokes.
		var driver: float = s.Honey.travel(s)
		var poses := [E.angle(s,0),E.angle(s,1),E.angle(s,2)]
		advance(t,.25)
		var delta: float = s.Honey.travel(s)-driver
		for j in 3:
			var sweep: float = angle_difference(poses[j],E.angle(s,j))*E.PERIOD[j]
			assert(sweep>=-.00001 and sweep<=delta+.00001)
			if j==lead: assert(absf(sweep-delta)<.00001)
		if a.strokes!=last or not E.active(s):
			if last!=initial: error = maxf(error,absf(t.elapsed-launch-predicted))
			predicted = scheduled
			launch = t.elapsed
			last = a.strokes
		if not E.active(s): break
	assert(a.chart==chart+1 and a.turns==start+longest and not a.has("follow"),str(a))

func play(t):
	var b = t.map.atlas
	var game = t.game
	var s = game.state
	var fast: bool = t.decision==1.
	var carry := "--atlas-carry" in OS.get_cmdline_user_args()
	var orbit := carry or "--orbit" in OS.get_cmdline_user_args()
	var start: float = t.elapsed
	t.visit(t.map.lathe.MAP.get_center())
	t.visit(t.map.garden.LINK.get_center())
	t.visit(t.map.hive.LINK.get_center())
	t.visit(t.map.arcade.LINK.get_center())
	t.visit(b.LINK.get_center())
	assert(b.inside and E.open(s))
	assert(not E.start(s,0,1) and not E.start(s,2,2) and not E.start(s,1,3) and not E.brake(s,0))
	var a: Dictionary = s.fleet.atlas
	await t.capture("atlas")
	t.key(KEY_F1)
	await t.capture("atlas-help")
	t.check_controls("Star Atlas")
	t.key(KEY_ESCAPE)
	var prior := -1
	var checked := false
	var catches := 0
	var joins := 0
	var worst := 0.
	for frame in 200:
		mesh(t)
		if a.chart!=prior:
			print("Chart ",a.chart," | ",snappedf(t.elapsed-start,.01))
			prior = a.chart
		if a.chart==24: break
		if carry and a.chart>=8:
			await plan_chart(t)
			continue
		if fast and a.chart>=7 and a.chart<17 and not a.brakes&1:
			tap(t,b.brake(0).get_center())
			assert(a.brakes==1 and not E.brake(s,1))
		if fast and a.chart==16 and not a.brakes&2:
			tap(t,b.brake(1).get_center())
			assert(a.brakes==3)
		if fast and a.chart==17 and a.brakes:
			for j in 2: tap(t,b.brake(j).get_center())
			assert(E.spares(s)==2)
		if orbit:
			if a.chart==3 and E.gap(s,1)==3:
				assert(not E.reachable(s,1,2) and not E.start(s,3,2,1))
				var braked = s.simulation_copy()
				assert(E.brake(braked,0) and E.start(braked,3,2,1))
				braked.advance_offline(120.)
				assert(braked.fleet.atlas.phase[0]==a.goal[0])
				braked.couplings[4] = 0
				assert(is_inf(E.preview(braked,2,0,1).z))
			for j in 3:
				for stop in 4:
					if E.STEPS[stop]>E.gap(s,j): break
					var pos: Vector2 = b.stop_point(game,j,stop)
					assert(Rect2(15,95,740,607).has_point(pos),str(pos))
					assert(b.orbit_stop(game,j,pos)==stop)
		var max_gap := 0
		for j in 3:
			if E.gap(s,j) and (fast or orbit or not max_gap): max_gap = maxi(max_gap,E.gap(s,j))
		var k := 0
		while k<3 and E.STEPS[k+1]<=max_gap: k += 1
		var mask := 0
		var pending := 0
		var lead := -1
		if orbit:
			for j in 3:
				if E.gap(s,j)==max_gap: lead = j
			if a.chart==0:
				var from: Vector2 = b.moon(game,lead)
				t.pull(from,b.center(game))
				assert(not E.active(s) and not b.mask and not a.strokes)
				assert(not E.start(s,1,2,lead) and not E.start(s,1,1,1))
		for j in 3:
			var left := E.gap(s,j)
			if not left: continue
			if orbit:
				if left<E.STEPS[k]:
					if a.chart<5: continue
					pending |= 1<<j
				else: mask |= 1<<j
				if j!=lead: tap(t,b.moon(game,j))
				continue
			if fast and left>E.STEPS[k] and not (left&E.STEPS[k]): continue
			if fast and a.chart>=8 and left<E.STEPS[k]:
				pending |= 1<<j
				continue
			mask |= 1<<j
			tap(t,b.moon(game,j))
			if not fast: break
		var tapped := (mask | pending) ^ (1<<lead) if orbit else mask
		assert(b.mask==tapped and mask!=0,str([a,b.mask,mask]))
		t.wait_for_drive(t.decision)
		var c: Vector2 = b.center(game)
		var to: Vector2 = b.notch(game,k)
		if orbit:
			c = b.moon(game,lead)
			to = b.stop_point(game,lead,k)
		t.click(c,true,false)
		if orbit:
			assert(b.held==lead)
			for m in range(1,7):
				t.wait_for_drive(.1)
				t.move_to(b.point(game,lead,E.angle(s,lead)+TAU*E.STEPS[k]*m/(7.*E.PERIOD[lead])))
			if a.chart==0: await t.capture("first-pull")
			assert(not E.active(s))
		t.move_to(to)
		if orbit and pending and not joins: await t.capture("join-preview")
		if a.chart==14 and k==3: await t.capture("forecast")
		var estimate := E.preview(s,mask,pending,E.STEPS[k]) if orbit else Vector3.ZERO
		var launch: float = t.elapsed
		t.click(to,false,false)
		assert(E.active(s) and a.mask==mask and not b.mask)
		assert(not E.start(s,mask,1) and not E.brake(s,0))
		if a.chart<E.FOLLOW_AT: assert(not E.schedule(s,1))
		var angle: float = s.Honey.travel(s)
		var phase: Array = a.phase.duplicate()
		var delays := {}
		var expected := 0
		var next := []
		for j in 3:
			var steps := mini(E.gap(s,j),E.STEPS[k]) if (mask|pending)&(1<<j) else 0
			if pending&(1<<j): delays[j] = E.STEPS[k]-steps
			expected = maxi(expected,steps)
			next.append((phase[j]+steps)%E.PERIOD[j])
		if orbit and pending:
			assert(a.waiting==pending)
			if not joins:
				await t.capture("join-scheduled")
				var cancel = s.simulation_copy()
				var j: int = delays.keys()[0]
				var before := E.angle(cancel,j)
				assert(E.queue(cancel,j) and E.angle(cancel,j)==before)
				assert(not (cancel.fleet.atlas.waiting & (1<<j)))
				continuity(t)
			joins += delays.size()
			pending = 0
		advance(t,.16)
		if a.chart==1:
			var pose := E.angle(s,1)
			var other := 1 if s.Honey.gear(s)==0 else 0
			t.pull(b.cog(other).get_center(),b.cog(other).get_center())
			assert(E.angle(s,1)==pose and s.Honey.gear(s)==other)
			t.pull(b.cog(3).get_center(),b.cog(3).get_center())
			assert(E.angle(s,1)==pose and s.Honey.shifting(s))
		if a.chart>=6 and not checked:
			continuity(t)
			checked = true
		for i in 240:
			mesh(t)
			if not E.active(s): break
			if fast:
				for j in 3:
					if pending&(1<<j) and E.join_in(s,j)<=1.5:
						assert(E.join_in(s,j)>0.,str([j,a]))
						var point: Vector2 = b.moon(game,j)
						var plus: Vector2 = b.badge(game,point)
						point = plus+point.direction_to(plus)*10.
						assert(Rect2(10,94,756,595).has_point(point))
						var left := E.gap(s,j)
						var stop: float = s.fleet.hive.stop
						var pos := E.angle(s,j)
						if joins==0:
							await t.capture("atlas-offer")
							t.pull(point,point)
							assert(a.waiting&(1<<j))
							t.pull(point,point)
							assert(a.waiting==0 and s.fleet.hive.stop==stop)
						t.pull(point,point)
						assert(a.waiting&(1<<j) and E.angle(s,j)==pos)
						assert(a.step<=a.remaining-left)
						if joins==0:
							await t.capture("atlas-wait")
							continuity(t)
						joins += 1
						pending &= ~(1<<j)
					if E.window(s,j):
						if catches==3: await t.capture("catch")
						var p: Vector2 = b.moon(game,j)
						t.pull(p,p)
						assert(a.manual&(1<<j) and not E.catch_moon(s,j))
						catches += 1
			advance(t,.5)
			var swept: float = (s.Honey.travel(s)-angle)/TAU
			for j in delays:
				var ticks: float = phase[j]+maxf(0.,swept-delays[j])
				assert(absf(angle_difference(-ticks*TAU/E.PERIOD[j],b.arms[j].rotation.y))<.00001)
		if orbit:
			worst = maxf(worst,absf(t.elapsed-launch-estimate.z))
		assert(pending==0 and a.waiting==0)
		assert(not E.active(s) and a.phase==next,str([next,a]))
		assert(absf(s.Honey.travel(s)-angle-TAU*expected)<.00001)
	print("Atlas timing ",t.elapsed-start," | joins ",joins," | catches ",catches)
	if fast:
		assert(catches>=4 and joins==31)
		assert(t.gaps.all(func(gap):return gap[0]<38.))
	if carry:
		print("Queued strokes ",plans," | ETA error ",error)
		assert(plans==28 and error<.5 and a.strokes==55 and a.turns==213)
		assert(absf(t.elapsed-start-903.26)<5.)
		var gaps: Array = t.gaps.map(func(gap): return gap[0])
		gaps.sort()
		assert(gaps[ceili(.95*gaps.size())-1]<25. and gaps.back()<37.)
	elif orbit:
		print("Maximum ETA error ",worst)
		assert(worst<.6)
		assert(joins==36 and a.strokes==55 and a.turns==213)
		assert(absf(t.elapsed-start-1047.3)<5.)
	else: assert(absf(t.elapsed-start-(848.8 if fast else 1677.52))<20.)
	assert(checked and a.chart==24 and not E.start(s,1,1))
	await t.capture("charted")
	t.key(KEY_V)
	t.settle()
	assert(b.side)
	await t.capture("orrery")
	if t.output: print("Orrery | %d draw calls | %d primitives"%[RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	t.key(KEY_ESCAPE)
	t.settle()
	print("Manual catches ",catches)
	print("PASS: star atlas | %.2f seconds | %.2f cumulative | %d strokes | %d turns"%[t.elapsed-start,t.crown+t.elapsed,a.strokes,a.turns])
