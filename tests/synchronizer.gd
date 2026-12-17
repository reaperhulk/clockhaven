extends RefCounted
const S = preload("res://synchronizer.gd")
var gauge = preload("res://tests/ember.gd").new()

func check(t):
	var v = t.map.span
	var s = t.game.state
	var n := S.count(s)
	assert(v.gears.size()==n+int(S.active(s)))
	var power := 0
	for j in v.gears.size():
		var pair: Dictionary = v.gears[j]
		gauge.mesh(pair.a,pair.b,pair.teeth,64-pair.teeth)
		if j%10:
			gauge.axle(v.gears[j-1].b,pair.a)
			assert(absf(pair.a.position.y-v.gears[j-1].b.position.y)>.55)
		else: power = s.Cross.target(6+S.spindle(j/2))
		power += s.fleet.sync.kits[j]-1
		var axle := S.spindle(j/2)
		if j%2:
			assert(power==s.Cross.target(7+axle))
			assert(absf(pair.b.global_position.x-t.map.gallery.stations[axle+1].rotor.global_position.x)<.0001)
		else:
			assert(absf(pair.a.global_position.x-t.map.gallery.stations[axle].rotor.global_position.x)<.0001)
		# Non-meshing gears must either clear in height or be well
		# outside the pitch radii including both tooth tips.
		if j>=2 and j%10>=2:
			var prev: Dictionary = v.gears[j-2]
			assert(absf(pair.a.position.y-prev.a.position.y)>.9) # 1.12 less up to .15 axial travel

func continuity(s):
	var still = s.simulation_copy()
	var phase := S.rotation(s,0)
	var pct := S.fraction(s)
	still.couplings[4] = 0
	still.advance_offline(300.)
	assert(S.fraction(still)==pct and S.rotation(still,0)==phase)
	var other = s.simulation_copy()
	if OS.get_environment("NORTH_SAVE_TEST")=="1":
		assert(s.save_game()==OK)
		other = s.get_script().new()
		other.restore(0.)
		assert(absf(S.fraction(other)-pct)<.00001)
		assert(absf(S.rotation(other,0)-phase)<.00001)
		assert(other.fleet.sync.kits==s.fleet.sync.kits)
	if not S.count(s):
		var stuck = s.simulation_copy()
		stuck.governor = false
		stuck.couplings[4] = 2
		stuck.Honey.shift(stuck,2)
		assert(stuck.Honey.forecast(stuck,2).z==0.)
		stuck.advance_offline(1.)
		var angle := S.rotation(stuck,0)
		stuck.advance_offline(30.)
		assert(angle==S.rotation(stuck,0))
		stuck.couplings[4] = 1
		assert(stuck.Honey.shift(stuck,0))
		stuck.advance_offline(120.)
		assert(S.count(stuck)==1)
	var shifted = s.simulation_copy()
	assert(shifted.Honey.shift(shifted,(shifted.Honey.gear(shifted)+1)%3))
	assert(absf(S.fraction(shifted)-pct)<.00001)
	assert(absf(S.rotation(shifted,0)-phase)<.00001)
	var copy = s.simulation_copy()
	for j in 480: copy.advance(.25)
	other.advance_offline(120.)
	assert(S.count(copy)==S.count(s)+1 and S.count(copy)==S.count(other))
	assert(absf(S.rotation(copy,0)-S.rotation(other,0))<.0001)
	assert(is_equal_approx(copy.brass,other.brass))
	other.rewind()
	assert(not S.open(other) and S.count(other)==0)

func choose(s,fast: bool) -> int:
	var winner := -1
	var best := INF
	for k in 3:
		if not S.legal(s,k):
			assert(not S.fit(s,k))
			continue
		var rpm: float = s.Rain.forecast(s,S.demand(s,k)).z*S.gain(s,k)
		if rpm<=0.: continue
		var score: float = S.turns(s)*60./rpm if fast else S.PRICE[k]
		if score<best:
			winner = k
			best = score
	return winner

func play(t):
	var s = t.game.state
	var start: float = t.elapsed
	var v = t.map.span
	var fast: bool = t.decision==1.
	assert(S.open(s))
	if fast: t.key(KEY_C)
	else:
		t.key(KEY_S)
		t.settle()
		t.visit(v.LINK.get_center())
	t.settle()
	assert(v.inside and v.gears.is_empty())
	await t.capture("confluence")
	var poor = s.simulation_copy()
	poor.brass = 0
	assert(not S.fit(poor,choose(s,fast)))
	for n in S.SIZE:
		if t.game.flight and t.game.flight.is_running(): t.settle()
		assert(v.link==n/2 and S.count(s)==n)
		t.wait_for_drive(t.decision)
		var k := choose(s,fast)
		assert(k>=0)
		var a: Vector2 = v.point(t.game,n,0)
		var b: Vector2 = v.port(t.game,n,k)
		assert(Rect2(60,190,1160,490).has_point(a) and Rect2(60,190,1160,490).has_point(b))
		t.click(a,true,false)
		assert(v.held==0)
		t.move_to(b)
		t.wait_for_drive(.25)
		assert(v.preview.visible and v.choice==k)
		if n==0: await t.capture("mesh-preview")
		var funds: float = s.brass
		var pos := S.spindle(n/2)+n%2
		var angle: float = s.Optics.phase(s,pos)
		t.click(b,false,false)
		assert(not v.preview.visible)
		assert(is_equal_approx(funds-s.brass,S.PRICE[k]) and S.active(s))
		assert(absf(s.Optics.phase(s,pos)-angle)<.00001)
		assert(not S.assist(s) and not S.fit(s,k))
		t.wait_for_drive(.1)
		check(t)
		var prev: float = v.gears[n].phase
		var line: float = s.Honey.travel(s)
		var gear: float = t.map.junction.boxes[pos].angles[2]
		angle = s.Optics.phase(s,pos)
		t.wait_for_drive(.25)
		var delta: float = v.gears[n].phase-prev
		var output: float = (s.Honey.travel(s)-line)*s.fleet.sync.ratio
		assert(absf(delta-output*(1. if n%2 else -1.))<.00001 and output>0.)
		var spindle: float = s.Optics.phase(s,pos)-angle
		assert(absf(spindle-(t.map.junction.boxes[pos].angles[2]-gear))<.00001)
		if n%2: assert(absf(delta-spindle)<.00001)
		if not n: continuity(s)
		for tick in 800:
			if not S.active(s): break
			assert(not v.stalled(s))
			if S.can_assist(s) and (fast or n%2):
				var before := S.fraction(s)
				var load := S.load_at(s)
				if n==1: await t.capture("keeper")
				t.click(a,true,false)
				t.wait_for_drive(.25)
				var pin: Vector2 = v.pin(t.game,n)
				t.move_to(pin)
				var depth := S.fraction(s)
				t.click(pin,false,false)
				assert(depth>before and absf(depth-S.fraction(s))<.000001)
				assert(S.load_at(s)<load and not S.assist(s))
				if n==1: continuity(s)
			t.wait_for_drive(.5)
		assert(S.count(s)==n+1)
		if n%10==9: print("Gallery ",1+n/10," | ",t.elapsed-start," s | ",s.brass)
		if n==7: await t.capture("train")
	check(t)
	assert(not S.active(s) and not S.fit(s,1))
	t.key(KEY_V)
	t.settle()
	assert(v.wide and v.batches)
	await t.capture("synchronized")
	if t.output:
		var calls := RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME
		var faces := RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME
		var grouped := RenderingServer.get_rendering_info(calls)
		var triangles := RenderingServer.get_rendering_info(faces)
		v.ungroup()
		t.map.gallery.ungroup()
		t.map.highlift.ungroup()
		t.map.junction.ungroup()
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var separate := RenderingServer.get_rendering_info(calls)
		print("Confluence draws | individual ",separate," | grouped ",grouped," | primitives ",triangles," / ",RenderingServer.get_rendering_info(faces))
		assert(grouped<separate and triangles==RenderingServer.get_rendering_info(faces))
	t.key(KEY_ESCAPE)
	t.settle()
	print("PASS: Confluence | %.2f seconds | %.2f cumulative | %d assists"%[t.elapsed-start,t.crown+t.elapsed,s.fleet.sync.assists])
