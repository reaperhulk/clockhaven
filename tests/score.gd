extends RefCounted
const S = preload("res://score.gd")

func verify(s,v):
	var i := S.count(s)
	if not S.active(s): return
	var w: Dictionary = s.fleet.score
	var n := S.site(s,i)
	var flow := s.Canopy.flow(s,n) as float
	var angle: float = (s.Honey.travel(s)-w.start)*s.Rime.ratio(s)*flow/10.5
	assert(absf(angle_difference(v.drums[n].rotor.rotation.y,angle))<.0001)
	assert(v.heard==floori(angle*8./TAU-.5))
	if v.heard>=0:
		var extra := int(w.live.size()==5 and v.heard==8+w.live[4])
		assert(v.voices.size()==S.sheet(s,i).goal[v.heard%8]+extra)

func continuity(s):
	var stall = s.simulation_copy()
	stall.couplings[4] = 0
	assert(is_inf(S.seconds_per_turn(stall,S.count(stall))))
	stall.advance_offline(300.)
	assert(S.revolutions(stall)==S.revolutions(s))
	if s.fleet.score.queue and S.can_echo(s):
		var extended = s.simulation_copy()
		var goals: Array = S.sheet(s,S.count(s)).goal
		var extra := S.seconds_per_turn(s,S.count(s))
		assert(S.echo(extended,goals.find(goals.min())))
		assert(extended.fleet.score.queue==s.fleet.score.queue)
		extended.advance_offline(extra)
		assert(not S.can_echo(extended) and S.revolutions(extended)>=1.)
		extended.advance_offline(230.)
		assert(S.count(extended)==2 and S.reward(extended)==37)
	var a = s.simulation_copy()
	var b = s.simulation_copy()
	if OS.get_environment("NORTH_SAVE_TEST")=="1":
		assert(s.save_game()==OK)
		a.restore(0.)
		assert(a.fleet.score==s.fleet.score)
	a.advance_offline(230.)
	for j in 460: b.advance(.5)
	assert(S.count(a)==2 and a.fleet.score==b.fleet.score and is_equal_approx(a.brass,b.brass))

# Record the final performance at real speed with the exact sample cues
# used by the live audio player, including silent beats and chords.
func record(t,v,s,folder: String):
	var g = t.game
	DirAccess.make_dir_recursive_absolute(folder)
	var events = FileAccess.open(folder.path_join("notes.csv"),FileAccess.WRITE)
	var at := 0
	var previous: int = v.heard
	var n := S.site(s,S.SIZE-1)
	var center: Vector3 = v.drums[n].body.global_position+Vector3.UP*4.1
	var zoom: float = g.zoom
	var yaw: float = g.yaw
	g.hud.hide()
	while S.active(s) and at<2400:
		t.wait_for_drive(1./24.)
		verify(s,v)
		if S.active(s) and v.heard>previous:
			previous = v.heard
			for note in v.voices: events.store_line("%d,%d"%[at,note])
		g.zoom = 11.
		g.yaw = .13*sin(S.revolutions(s)*TAU)
		g.update_camera(center,.38)
		await RenderingServer.frame_post_draw
		var image: Image = t.root.get_texture().get_image()
		assert(image.save_jpg(folder.path_join("%04d.jpg"%at),.94)==OK)
		at += 1
	events.close()
	g.hud.show()
	g.yaw = yaw
	g.zoom = zoom
	g.update_camera()

var decisions := 0

func decide(t):
	decisions += 1
	t.wait_for_drive(t.decision)

func play(t):
	var g = t.game
	var s = g.state
	var line = t.map.sunline
	var v = line.score
	var start: float = t.elapsed
	var encore: bool = t.decision!=1. and not t.fieldwork
	t.key(KEY_3)
	t.settle()
	assert(line.close==-9 and S.open(s))
	await t.capture("score-open")
	for i in S.SIZE:
		var p := S.sheet(s,i)
		assert(S.index(s)==i and not S.send(s,1))
		var plan := S.solve(p,[0,0,0])
		assert(plan)
		if i==0:
			t.pull(v.HINT.get_center(),v.HINT.get_center())
			assert(v.hint)
		for k in p.bands.size():
			if plan[k]==0: continue
			decide(t)
			var delta := posmod(plan[k]+4,8)-4
			var j := 4 if delta<0 else 2
			if i==2 and not encore:
				# Completing the current song must not cancel a drag on the next.
				t.click(v.slot(k,j),true,false)
				for step in 100:
					if not S.active(s): break
					t.wait_for_drive(1.)
				assert(line.held==50+k and S.count(s)==i)
				t.move_to(v.slot(k,j+delta))
				t.click(v.slot(k,j+delta),false,false)
				t.wait_for_drive(.01)
			else: t.pull(v.slot(k,j),v.slot(k,j+delta))
			assert(S.draft(s)[k]==plan[k],str([i,k,plan,S.draft(s)]))
		decide(t)
		if i in [2,35,91]: await t.capture("score-%d"%i)
		var live_choice := encore and i%2==0
		var button: Vector2 = (v.TWICE if encore and not live_choice else v.ONCE).get_center()
		var predicted := S.seconds_per_turn(s,i)
		t.pull(button,button)
		assert(S.active(s) and S.index(s)+int(not s.fleet.score.queue.is_empty())==i+1,str([i,s.brass,v.hint]))
		if i==1: continuity(s)
		for step in 200:
			if not s.fleet.score.queue: break
			t.wait_for_drive(1.)
			verify(s,v)
		if g.flight and g.flight.is_running(): t.settle()
		assert(is_equal_approx(predicted,S.seconds_per_turn(s,i)))
		if i==0:
			var timing = s.simulation_copy()
			var elapsed := 0.
			while S.active(timing) and elapsed<180.:
				timing.advance(.25)
				elapsed += .25
			assert(absf(predicted-elapsed)<1.,str([predicted,elapsed]))
		if encore:
			assert(S.can_echo(s))
			var goals: Array = p.goal
			if goals.min()!=goals.max(): assert(not S.echo(s,goals.find(goals.max())))
			var point: Vector2 = v.beat_point(goals.find(goals.min()))
			decide(t)
			if i==0: await t.capture("score-live")
			if i==90: await t.capture("score-echo")
			if i==1: await t.capture("score-encore")
			var before := S.revolutions(s)
			var paid := S.reward(s)
			assert(s.fleet.score.live[3]==(1 if live_choice else 2))
			t.pull(point,point)
			assert(s.fleet.score.live.size()==5 and not S.can_echo(s))
			assert(s.fleet.score.live[3]==2 and not S.echo(s,0))
			assert(S.reward(s)==paid and S.revolutions(s)==before)
			if i==90: await t.capture("score-extended")
		if i==45:
			t.key(KEY_F1)
			await t.capture("score-help")
			t.key(KEY_F1)
	var folder := OS.get_environment("SCORE_FRAMES")
	if folder: await record(t,v,s,folder)
	for j in 200:
		if not S.active(s): break
		t.wait_for_drive(1.)
		verify(s,v)
	assert(S.count(s)==S.SIZE and not S.editable(s))
	assert(S.reward(s)==S.SIZE*(28 if encore else 9))
	assert(v.drums.size()==28)
	for n in v.drums: assert(v.drums[n].tiers==4)
	await t.capture("score-done")
	t.key(KEY_V)
	t.settle()
	await t.capture("score-survey")
	if t.output: print("Rain Choir survey | ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)," draws | ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)," primitives")
	t.key(KEY_ESCAPE)
	t.settle()
	print("Music timing | score | %d decisions | %.2f s choosing | %.2f s outside choices"%[decisions,decisions*t.decision,t.elapsed-start-decisions*t.decision])
	print("PASS: Rain Choir | %.2f seconds | %.2f cumulative | %d trade"%[t.elapsed-start,t.crown+t.elapsed,S.reward(s)])
