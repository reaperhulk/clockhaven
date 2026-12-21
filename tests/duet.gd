extends RefCounted
const D = preload("res://duet.gd")

func continuity(s):
	var idle = s.simulation_copy()
	idle.couplings[4] = 0
	assert(is_inf(D.seconds_left(idle,false)) and is_inf(D.seconds_left(idle,true)))
	idle.advance_offline(200.)
	for paired in [false,true]:
		var test = s.simulation_copy()
		var estimate := D.seconds_left(test,paired)
		if test.fleet.duet.paired!=paired: assert(D.couple(test))
		assert(is_equal_approx(estimate,D.seconds_left(test,paired)))
		var elapsed := 0.
		while D.active(test) and elapsed<210.:
			test.advance(.25)
			elapsed += .25
		assert(absf(estimate-elapsed)<1.,str([paired,estimate,elapsed]))
	assert(D.progress(idle)==D.progress(s))
	var a = s.simulation_copy()
	var b = s.simulation_copy()
	if OS.get_environment("NORTH_SAVE_TEST")=="1":
		assert(s.save_game()==OK)
		a.restore(0.)
		assert(a.fleet.duet.live==s.fleet.duet.live and a.fleet.duet.paired==s.fleet.duet.paired)
		assert(absf(D.progress(a)-D.progress(s))<1e-8,str([a.fleet.duet,s.fleet.duet,D.progress(a),D.progress(s)]))
	a.advance_offline(210.)
	for i in 420: b.advance(.5)
	assert(not D.active(a) and D.count(a)==1)
	assert(a.fleet.duet==b.fleet.duet and is_equal_approx(a.brass,b.brass))

func phases(v,s):
	var job: Array = s.fleet.duet.live
	var flow: float = s.Canopy.flow(s,job[0])
	if s.fleet.duet.paired: flow += s.Canopy.flow(s,job[1])
	var angle: float = s.fleet.duet.filled*TAU+(s.Honey.travel(s)-s.fleet.duet.start)*s.Rime.ratio(s)*flow/21.
	for k in 2:
		var drum: Dictionary = v.score.drums[job[k]]
		assert(absf(angle_difference(drum.rotor.rotation.y,angle))<.0001)
		assert(absf(angle_difference(drum.pins.rotation.y,-k*job[2]*TAU/8.))<.0001)
	assert(v.duet.heard==floori(angle*8./TAU-.5))

var decisions := 0

func decide(t):
	decisions += 1
	t.wait_for_drive(t.decision)

func play(t):
	var g = t.game
	var s = g.state
	var v = t.map.sunline
	var d = v.duet
	var start: float = t.elapsed
	var guided := "--duet-guide" in OS.get_cmdline_user_args()
	var paired_count := 0
	var collect: bool = t.decision!=1. and not t.fieldwork
	t.key(KEY_PERIOD)
	t.settle()
	assert(v.close==-11 and D.open(s))
	var links := D.links(s)
	assert(links.size()==v.canopy.channels.size())
	assert(not D.send(s,6,7,0,0) and not D.send(s,2,2,0,1))
	await t.capture("duet-open")
	var all := links.duplicate()
	if collect: all.append_array(links)
	else: all.append(links[0])
	for step in all.size():
		var id: int = all[step]
		var a := id/28
		var b := id%28
		assert(v.canopy.channels.has(id))
		var kind := int(step<links.size())
		if step%2:
			var tmp := a
			a = b
			b = tmp
		decide(t)
		var first: Vector2 = v.canopy.point(g,a)
		var second: Vector2 = v.canopy.point(g,b)
		if step%3==0:
			t.pull(first,first)
			t.pull(second,second)
		else: t.pull(first,second)
		t.settle()
		assert(v.close==-12 and d.a==a and d.b==b,str([step,a,b,first,second,v.close,d.a,d.b]))
		var values := D.profile(s,a,b)
		var shift := values.find(values.max() if kind else values.min())
		if values.min()!=values.max(): assert(not D.send(s,a,b,shift,1-kind))
		if shift>4: shift -= 8
		decide(t)
		var p: Vector2 = d.STRIP.get_center()
		t.pull(p,p+Vector2.RIGHT*d.STEP*shift)
		assert(d.offset==posmod(shift,8))
		if step in [1,14,links.size()]: await t.capture("duet-%d"%step)
		var load_before := D.demand(s,a)
		decide(t)
		t.pull(d.stop(kind),d.stop(kind))
		assert(D.active(s) and not D.send(s,a,b,d.offset,kind),str([step,d.note]))
		var engage := D.seconds_left(s,true)<D.seconds_left(s,false) if guided else (not collect or step>=links.size())
		if step==0: await t.capture("duet-single")
		if engage:
			paired_count += 1
			decide(t)
			var before := D.progress(s)
			var duration := D.period(s)
			var point: Vector2 = d.handle(v,g)
			t.pull(point,point)
			assert(s.fleet.duet.paired and is_equal_approx(before,D.progress(s)))
			assert(D.load_at(s)>load_before and D.period(s)<duration)
			if step==0:
				t.wait_for_drive(.5)
				await t.capture("duet-paired")
				before = D.progress(s)
				t.pull(point,point)
				assert(not s.fleet.duet.paired and is_equal_approx(before,D.progress(s)))
				t.pull(point,point)
		if step==0: continuity(s)
		for j in 150:
			if not D.active(s): break
			t.wait_for_drive(1.)
			if D.active(s): phases(v,s)
			if step==3 and j==6: await t.capture("duet-play")
		assert(D.mode(s,id)==kind and D.badges(s)==step+1)
		if kind==0: assert(D.demand(s,a)<load_before)
		t.key(KEY_V)
		t.settle()
		if step==12: await t.capture("duet-map")
	assert(D.reward(s)==32*(links.size()*2-all.size()))
	assert(D.count(s)==links.size() and d.bridges.size()==links.size())
	var replay = s.simulation_copy()
	var x: int = links[0]/28
	var y: int = links[0]%28
	var totals := D.profile(s,x,y)
	assert(D.send(replay,x,y,totals.find(totals.min()),0))
	replay.advance_offline(210.)
	assert(D.badges(replay)==D.badges(s) and D.reward(replay)==D.reward(s))
	await t.capture("duet-survey")
	if t.output: print("Duets survey | ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)," draws | ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)," primitives")
	t.key(KEY_ESCAPE)
	t.settle()
	print("Duets paired | %d of %d"%[paired_count,all.size()])
	print("Music timing | duet | %d decisions | %.2f s choosing | %.2f s outside choices"%[decisions,decisions*t.decision,t.elapsed-start-decisions*t.decision])
	print("PASS: Duets | %.2f seconds | %.2f cumulative | %d trade | %d medals"%[t.elapsed-start,t.crown+t.elapsed,D.reward(s),D.badges(s)])
