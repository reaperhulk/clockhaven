extends RefCounted
const P = preload("res://peal.gd")
var gauge = preload("res://tests/ember.gd").new()

func check(t):
	var b = t.map.choir
	var s = t.game.state
	var last = null
	for i in b.drums.size():
		var d = b.drums[i]
		gauge.axle(t.map.span.gears[9+i*10].b,d.input)
		gauge.mesh(d.input,d.idler,d.teeth,64-d.teeth)
		gauge.axle(d.idler,d.driver)
		gauge.mesh(d.driver,d.output,32,32)
		for gear in d.train:
			if last: gauge.mesh(last,gear,34,34)
			last = gear
		assert(absf(last.position.distance_to(d.output.position)-.64)<.00002)
		assert(absf(angle_difference(d.wheel.rotation.y,P.phase(s)))<.00001)
		var angle := P.phase(s)
		var beat := roundi(angle/P.STEP)
		if absf(angle-beat*P.STEP)<.1:
			var raised := bool(P.voice(s,i)&(1<<posmod(beat,12)))
			assert(raised==(d.rocker.rotation.z<-.12))
		for j in 12: assert(d.pins[j].visible==bool(P.voice(s,i)&(1<<j)))

func continuity(s):
	var still = s.simulation_copy()
	var phase := P.phase(s)
	var pct := P.progress(s)
	still.couplings[4] = 0
	still.advance_offline(300.)
	assert(P.progress(still)==pct and P.phase(still)==phase)
	var other = s.simulation_copy()
	if OS.get_environment("NORTH_SAVE_TEST")=="1":
		assert(s.save_game()==OK)
		other = s.get_script().new()
		other.restore(0.)
		assert(absf(P.progress(other)-pct)<.00001)
		assert(other.fleet.peal.pins==s.fleet.peal.pins)
	var shifted = s.simulation_copy()
	assert(shifted.Honey.shift(shifted,(shifted.Honey.gear(shifted)+1)%3))
	assert(absf(P.progress(shifted)-pct)<.00001)
	assert(absf(P.phase(shifted)-phase)<.00001)
	var copy = s.simulation_copy()
	for j in 480: copy.advance(.25)
	other.advance_offline(120.)
	assert(P.count(copy)==P.count(s)+1 and P.count(copy)==P.count(other))
	assert(absf(P.phase(copy)-P.phase(other))<.0001)
	assert(is_equal_approx(copy.brass,other.brass))
	other.rewind()
	assert(not P.open(other) and P.count(other)==0)

func play(t):
	var g = t.game
	var s = g.state
	var b = t.map.choir
	var fast: bool = t.decision==1.
	var start: float = t.elapsed
	assert(P.open(s))
	if fast: t.key(KEY_5)
	else:
		t.key(KEY_C)
		t.settle()
		t.visit(b.LINK.get_center())
	t.settle()
	assert(b.inside)
	t.key(KEY_F1)
	assert(g.controls_open)
	await t.capture("belfry-help")
	t.key(KEY_ESCAPE)
	assert(not g.controls_open)
	var reward := 0
	for n in P.SIZE:
		if g.flight and g.flight.is_running(): t.settle()
		assert(b.focus==n%5 and P.count(s)==n)
		if n<P.ROWS:
			t.wait_for_drive(t.decision)
			var k := 1-P.input(s,n)
			var poor = s.simulation_copy()
			poor.brass = 0
			assert(not P.install(poor,k) and not P.install(s,(k+1)%3))
			t.pull(b.handle(g),b.card(k).get_center())
			t.settle()
			assert(P.built(s)==n+1)
		if not n:
			for j in [0,1,1]: t.pull(b.hole(g,j),b.hole(g,j))
			assert(P.voice(s,0)==0 and not P.pin(s,2))
		if n==34: await t.capture("pinboard")
		var mask := 0
		for j in 12:
			if not (P.pairs(n)&(1<<j)) or j%2!=int(fast): continue
			t.wait_for_drive(t.decision)
			var p: Vector2 = b.hole(g,j)
			t.click(b.center(g) if fast else p,true,false)
			t.wait_for_drive(.18)
			if fast:
				p = b.hole(g,j)
				t.move_to(p)
			t.click(p,false,false)
			mask |= 1<<j
			assert(P.voice(s,b.focus)==mask)
		assert(P.active(s) and not P.pin(s,0))
		t.wait_for_drive(.1)
		check(t)
		var prev := P.phase(s)
		var angles := []
		for d in b.drums: angles.append([d.output.rotation.y,d.train.back().rotation.y])
		t.wait_for_drive(.25)
		var delta := P.phase(s)-prev
		assert(delta>0.)
		for i in b.drums.size():
			var d = b.drums[i]
			assert(absf(angle_difference(angles[i][0],d.output.rotation.y)-delta)<.00001)
			assert(absf(angle_difference(angles[i][1],d.train.back().rotation.y)-delta)<.00001)
		if n in [0,34,54]: continuity(s)
		if n==34: await t.capture("playing")
		if fast:
			for step in 130:
				if P.contact(s) or not P.active(s): break
				t.wait_for_drive(.125)
			assert(P.contact(s))
			var load := P.load_at(s)
			var progress := P.progress(s)
			var hammer: Vector2 = b.hammer(g)
			t.click(hammer,true,false)
			assert(P.load_at(s)<load and not P.assist(s))
			assert(absf(P.progress(s)-progress)<.00001)
			t.click(hammer,false,false)
			if n==34: continuity(s)
		for j in 130:
			if not P.active(s): break
			t.wait_for_drive(.5)
			if fast and j==1:
				assert(b.drums[n%5].weight.position.x>.36)
		reward += 2+P.accents(mask)
		assert(P.count(s)==n+1 and P.reward(s)==reward and s.fleet.peal.scores[n]==mask)
	await t.capture("songbook")
	var card: Vector2 = b.score_card(7).get_center()
	t.pull(card,card)
	assert(P.active(s))
	for i in 5: assert(P.voice(s,i)==s.fleet.peal.scores[35+i])
	t.wait_for_drive(.25)
	check(t)
	t.key(KEY_V)
	t.settle()
	assert(b.wide and b.batches)
	await t.capture("belfry")
	if t.output:
		var calls := RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME
		var grouped := RenderingServer.get_rendering_info(calls)
		b.ungroup()
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var separate := RenderingServer.get_rendering_info(calls)
		print("Belfry draws | individual ",separate," | grouped ",grouped)
		assert(grouped<separate)
	for j in 130:
		if not P.active(s): break
		t.wait_for_drive(.5)
	assert(not P.active(s))
	assert(P.reward(s)==reward and P.count(s)==P.SIZE)
	t.key(KEY_ESCAPE)
	t.settle()
	print("PASS: Belfry | %.2f seconds | %.2f cumulative"%[t.elapsed-start,t.crown+t.elapsed])
