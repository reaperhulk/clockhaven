extends RefCounted
const E = preload("res://engraving.gd")
var gauge = preload("res://tests/ember.gd").new()

func check(t):
	var s = t.game.state
	var e = t.map.engraver
	var last = t.map.choir.drums.back().train.back()
	for d in e.beds:
		for w in d.drive:
			gauge.mesh(last,w,34,34)
			last = w
	if not E.active(s): return
	var j := E.job(s)
	var d = e.beds.back()
	var k: int = j.tooth
	gauge.mesh(d.sun,d.planets[k%3],E.SUN[k/3],E.TEETH[k])
	var angle := E.angle(s)
	assert(absf(angle_difference(d.arm.rotation.y,angle))<.00001)
	assert(absf(angle_difference(d.planets[k%3].rotation.y,angle*(1.+float(E.SUN[k/3])/E.TEETH[k])+PI-PI/E.TEETH[k]))<.00002)
	assert(e.tip(k,j.bore,0.).distance_to(e.tip(k,j.bore,TAU*E.turns(k)))<.00002)
	var pen: Vector3 = d.planets[k%3].transform.affine_inverse()*d.pen.position
	assert((pen*Vector3(1,0,1)).distance_to(e.offset(k,j.bore))<.00005)

func stops(t,n: int):
	var g = t.game
	var s = g.state
	var e = t.map.engraver
	var size := E.capacity(s)
	assert(size in range(1,4))
	var start: Vector2 = e.hub(g)
	var p: Vector2 = e.trim_point(g)
	if n==3 and not E.job(s).adjustments:
		t.pull(start,p+Vector2(87,0))
		assert(not E.pending(s) and not E.job(s).adjustments)
		await t.capture("rim")
	t.click(start,true,false)
	assert(e.held==24)
	for i in size:
		p = e.trim_point(g,i)
		assert(p.y>126 and p.y<676,str(p))
		t.wait_for_drive(.18)
		t.move_to(p)
		assert(e.traced==i+1)
		if i==1 and n==3 and size==3: await t.capture("rim-trace")
	var old := E.load_at(s)
	var now := E.ready(s)
	var a := E.angle(s)
	t.click(p,false,false)
	assert(E.angle(s)==a and E.pending(s)==size-int(now))
	assert(is_equal_approx(E.load_at(s),old*(.85 if now else 1.)))
	if n==3 and size==3 and not now:
		assert(not now and not E.set_stops(s,1))
		t.wait_for_drive(.01)
		await t.capture("rim-armed")
		var off = s.simulation_copy()
		if OS.get_environment("NORTH_SAVE_TEST")=="1":
			assert(s.save_game()==OK)
			off.restore(0.)
		assert(E.pending(off)==3)
		var probe = off.simulation_copy()
		for step in 3:
			var threshold := E.limit(probe)
			probe.shafts[4] = threshold-.0001
			E.finish(probe)
			assert(E.pending(probe)==3-step)
			probe.shafts[4] = threshold
			E.finish(probe)
			assert(E.pending(probe)==2-step and E.job(probe).adjustments==step+1)
			assert(absf(E.angle(probe)/TAU-step-E.TRIGGER)<.000001)
			assert(is_equal_approx(E.load_at(probe),old*pow(.85,step+1)))
		var stalled = off.simulation_copy()
		stalled.couplings[4] = 0
		stalled.advance_offline(200.)
		assert(E.pending(stalled)==3 and E.angle(stalled)==E.angle(off))
		assert(s.Honey.shift(off,(s.Honey.gear(off)+1)%3))
		var other = off.simulation_copy()
		off.advance_offline(5.)
		for tick in 100: other.advance(.05)
		assert(is_equal_approx(E.angle(off),E.angle(other)) and E.pending(off)==E.pending(other))
		off.advance_offline(300.)
		assert(E.count(off)==n+1)
	return size

func play(t):
	var g = t.game
	var s = g.state
	var e = t.map.engraver
	var fast: bool = t.decision==1.
	var preset := "--rim-stops" in OS.get_cmdline_user_args()
	var begin: float = t.elapsed
	var film := OS.get_environment("ENGRAVER_FRAMES")
	var frame := 0
	if film: DirAccess.make_dir_recursive_absolute(film)
	assert(E.open(s) and not E.count(s))
	t.key(KEY_6)
	t.settle()
	assert(e.inside)
	await t.capture("engraver")
	t.key(KEY_F1)
	assert(g.controls_open)
	await t.capture("engraver-help")
	t.key(KEY_ESCAPE)
	for n in E.SIZE:
		var k := E.index(n)
		t.settle()
		assert(e.focus==n/3)
		t.wait_for_drive(t.decision)
		var price: float = s.brass
		if not n:
			t.pull(e.tray(1).get_center(),e.bearing(g,1))
			assert(s.brass==price and not E.job(s))
		t.pull(e.tray(k).get_center(),e.bearing(g,k))
		assert(E.job(s) and is_equal_approx(s.brass,price-E.PRICE))
		t.wait_for_drive(t.decision)
		if n==1: await t.capture("stylus")
		var bore := int(not fast)
		t.pull(e.hub(g),e.socket(g,k,bore))
		assert(E.active(s) and E.job(s).bore==bore and not s.Peal.replay(s,1))
		t.wait_for_drive(.35)
		check(t)
		if n==2:
			var stopped = s.simulation_copy()
			stopped.couplings[4] = 0
			stopped.advance_offline(600.)
			assert(E.angle(stopped)==E.angle(s))
			var off = s.simulation_copy()
			if OS.get_environment("NORTH_SAVE_TEST")=="1":
				assert(s.save_game()==OK)
				off.restore(0.)
				assert(absf(E.angle(off)-E.angle(s))<.00001)
			var shifted = s.simulation_copy()
			assert(s.Honey.shift(shifted,(s.Honey.gear(s)+1)%3))
			assert(absf(E.angle(shifted)-E.angle(s))<.00001)
			off.advance_offline(300.)
			assert(E.count(off)==n+1)
		var assists := 0
		for tick in 700:
			if not E.active(s): break
			if preset or (fast and n==3):
				if E.capacity(s):
					if preset: t.wait_for_drive(t.decision)
					if not E.active(s): break
					assists += await stops(t,n)
			elif E.ready(s) and fast:
				if n==2 and assists==4: await t.capture("cutting")
				var a := E.angle(s)
				var load := E.load_at(s)
				t.pull(e.hub(g),e.trim_point(g))
				assert(E.angle(s)==a and E.load_at(s)<load and not E.ready(s))
				assists += 1
			if film and n==2 and assists>=3 and frame<144:
				for sample in 6:
					var before := E.angle(s)
					t.wait_for_drive(1./24.)
					check(t)
					assert(E.angle(s)>before)
					await RenderingServer.frame_post_draw
					var image: Image = t.root.get_texture().get_image()
					assert(image.save_jpg(film.path_join("%03d.jpg"%frame),.96)==OK)
					frame += 1
			else:
				t.wait_for_drive(.25)
				check(t)
		assert(E.count(s)==n+1 and E.reward(s)==(n+1)*(4+3*bore))
		print("Cut ",n," | ",assists," | ",t.elapsed-begin)
		if fast and not preset: assert(assists==E.turns(k))
		if preset: assert(assists>0)
	if film: assert(frame==144)
	assert(not E.mount(s,0))
	await t.capture("plates")
	t.key(KEY_V)
	t.settle()
	assert(e.wide)
	await t.capture("line")
	var copy = s.simulation_copy()
	copy.rewind()
	assert(not E.count(copy) and not E.open(copy))
	t.key(KEY_ESCAPE)
	t.settle()
	print("PASS: celestial engraver | %.2f seconds | %.2f cumulative"%[t.elapsed-begin,t.crown+t.elapsed])
