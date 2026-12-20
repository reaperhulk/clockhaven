extends RefCounted
const S = preload("res://skyway.gd")
var train = preload("res://tests/silk.gd").new()

# Contact phase alone cannot detect a jump by an integer tooth count.
# Check the actual hub angle against the input across complete turns.
var offsets := []
func check(t):
	var b = t.map.bridge
	var previous = t.map.yard.fixed.back()
	for wheel in b.inlet:
		train.mesh(previous,wheel,32,32)
		previous = wheel
	if b.block.visible:
		var d: Dictionary = b.decks.back()
		var cable: Node3D = b.cable
		assert(cable.position.distance_to(d.drum.position)>S.TEETH[d.k]*.05+.18)
		for rope in b.ropes:
			if not rope.visible: continue
			for j in [-.5,.5]:
				assert(rope.to_global(Vector3.UP*j).y>b.root.global_position.y+.85)
	var travel: float = t.game.state.shafts[4]
	for j in b.decks.size():
		var d: Dictionary = b.decks[j]
		var offset: float = d.drum.rotation.y+travel*S.ratio(d.k)
		if j==offsets.size(): offsets.append(offset)
		assert(absf(angle_difference(offsets[j],offset))<.00001)
		train.mesh(previous,d.drum,32,S.TEETH[d.k])
		# Compare screw travel with the actual line shaft, including
		# a drum that continues to turn after the moving nut seats.
		var span: Dictionary = S.spans(t.game.state)[j]
		var turns: float = minf(S.TURNS[j],(travel-span.start)*S.ratio(d.k)/TAU)
		assert(absf(angle_difference(d.screw.rotation.y,-turns*TAU))<.00001)
		assert(absf(d.beam.position.y+S.RISE-turns*S.RISE/S.TURNS[j])<.00001)
		assert(d.screw.global_position.distance_to(d.drum.global_position)<.00003)
		if d.out.visible:
			train.mesh(d.drum,d.out,S.TEETH[d.k],32)
			assert(absf(angle_difference(previous.rotation.y+PI*(1.-S.TEETH[d.k]/32.),d.out.rotation.y))<.00001)
			previous = d.out

func try_recall(t,k: int,save: bool):
	var g = t.game
	var s = g.state
	var b = t.map.bridge
	var n := S.count(s)
	var hub: Vector2 = b.point(g,k)
	var hook: Vector2 = b.point(g,k,true)
	assert(Rect2(32,118,710,536).has_point(hook),str(hook))
	var start: Vector2 = b.card(k).get_center()
	var price := S.price(s,k)
	var expected := S.linked(s,k)
	if save:
		var before: float = s.brass
		t.pull(start,hook)
		assert(s.brass==before and S.spans(s).size()==n)
		t.click(start,true,false)
		t.move_to(hub)
		t.click(Vector2(60,275),false,false)
		assert(s.brass==before and S.spans(s).size()==n)
	t.click(start,true,false)
	t.move_to(hub)
	t.wait_for_drive(.4)
	assert(b.seated and b.samples[k].visible and S.spans(s).size()==n)
	train.mesh(b.decks.back().out,b.samples[k],32,S.TEETH[k])
	var angle: float = b.samples[k].rotation.y
	t.move_to(hook)
	t.wait_for_drive(.35)
	assert(absf(angle_difference(angle,b.samples[k].rotation.y))>.01)
	if save: await t.capture("recall")
	angle = b.samples[k].rotation.y
	var brass: float = s.brass
	t.click(hook,false,false)
	assert(S.working(s) and S.spans(s).back().harness and S.spans(s).back().mask==7)
	assert(is_equal_approx(brass-s.brass,price) and not S.can_link(s))
	assert(expected.is_equal_approx(S.forecast(s,k,7)))
	g._process(0.)
	assert(absf(angle_difference(angle,b.decks.back().drum.rotation.y))<.00001)
	for wheel in b.samples: assert(not wheel.visible)

func play(t):
	var b = t.map.bridge
	var s = t.game.state
	var start: float = t.elapsed
	var fast: bool = t.decision==1.
	var assist := not fast and "--sky-harness" in OS.get_cmdline_user_args()
	t.visit(t.map.yard.mark(t.game).get_center())
	t.visit(b.LINK.get_center())
	assert(b.inside)
	await t.capture("skyway")
	t.key(KEY_F1)
	assert(t.game.controls_open)
	await t.capture("sky-help")
	t.key(KEY_ESCAPE)
	t.pull(b.card(0).get_center(),Vector2(80,200))
	assert(S.spans(s).is_empty() and not S.place(s,0,true))
	var empty = s.simulation_copy()
	empty.brass = 0
	assert(not S.place(empty,0))
	for n in S.LOAD.size():
		assert(S.count(s)==n)
		if fast and n==6:
			t.visit(b.LINK.get_center())
			var y = t.map.yard
			assert(y.inside)
			for i in 3:
				if s.fleet.roles[i]==1:
					t.wait_for_drive(t.decision)
					t.pull(y.spool(0).get_center(),y.row(i).get_center())
					break
			assert(s.Air.total(s,0)==8)
			t.visit(b.LINK.get_center())
		var k := 2
		if fast:
			for slot in 2:
				if S.forecast(s,slot,7).z>S.forecast(s,k,7).z: k = slot
		elif assist and S.trained(s) and "--wide-spans" not in OS.get_cmdline_user_args():
			for slot in 2:
				if S.linked(s,slot).z>S.linked(s,k).z: k = slot
		elif n<3: k = n
		var fee := S.price(s,k)
		t.wait_for_drive(t.decision)
		for j in 100:
			if s.brass>=fee: break
			t.wait_for_drive(1.)
		print("Span ",n," / ",S.TEETH[k],"T / ",fee," / ",t.elapsed-start)
		var p: Vector2 = b.point(t.game,k)
		assert(Rect2(30,112,710,536).has_point(p),str(p))
		if fast and n==4:
			# Compare both placements from an identical save at the
			# same gear and price, without shifting the baseline clock.
			var elapsed: float = t.elapsed
			var released: float = t.released
			var gestures: int = t.gaps.size()
			t.game.state = s.simulation_copy()
			await try_recall(t,k,true)
			t.game.state = s
			t.elapsed = elapsed
			t.released = released
			t.gaps.resize(gestures)
			t.game._process(0.)
		var recall := assist and S.trained(s)
		if n==0 and S.trial(s)>=0:
			if S.trial(s)!=k: t.pull(b.card(k).get_center(),p)
			assert(S.trial(s)==k)
			b.sync(t.map,s)
			var funds: float = s.brass
			var angle: float = b.samples[k].rotation.y
			assert(b.lift_hit(t.game,k,b.lift_button(p).get_center()))
			t.pull(p,p)
			assert(s.brass==funds-fee and S.trial(s)==-1)
			b.sync(t.map,s)
			assert(absf(angle_difference(angle,b.decks[0].drum.rotation.y))<.00001)
		elif recall:
			await try_recall(t,k,n==4)
		else:
			t.pull(b.card(k).get_center(),p)
		assert(S.working(s) and not S.latch(s) and not S.place(s,k))
		if n==0 and OS.get_environment("SKYWAY_FRAMES"):
			await preload("res://tests/skyway_motion.gd").new().record(t,OS.get_environment("SKYWAY_FRAMES"))
		t.wait_for_drive(.2)
		check(t)
		assert(not b.decks.back().out.visible)
		if not recall and (fast or (assist and n>=2) or not S.forecast(s,k,0).z):
			for ship in 3:
				t.wait_for_drive(t.decision)
				if not S.working(s): break
				t.pull(b.card(ship).get_center(),b.point(t.game,k,true))
				t.game._process(0.)
				check(t)
				assert(S.spans(s).back().mask & (1<<ship))
				assert(not S.tow(s,ship))
				if n==3 and ship==1:
					t.wait_for_drive(.6)
					await t.capture("tow")
		if S.can_link(s) and (fast or assist):
			t.wait_for_drive(t.decision)
			if S.can_link(s):
				t.pull(b.eye(t.game,2),b.eye(t.game,0))
				assert(S.can_link(s))
				for j in 3: assert(Rect2(30,108,728,540).has_point(b.eye(t.game,j)),str(b.eye(t.game,j)))
				t.click(b.eye(t.game,0),true,false)
				t.move_to(b.eye(t.game,1))
				if n==3 or n==11: await t.capture("join%d"%n)
				t.move_to(b.eye(t.game,2))
				t.click(b.eye(t.game,2),false,false)
				assert(S.spans(s).back().harness)
		if n==6:
			if OS.get_environment("NORTH_SAVE_TEST")=="1":
				assert(s.save_game()==OK)
				var saved = s.get_script().new()
				saved.restore(0.)
				assert(S.spans(saved).size()==S.spans(s).size())
				for index in S.spans(s).size():
					var live: Dictionary = S.spans(s)[index]
					var restored: Dictionary = S.spans(saved)[index]
					for field in ["gear","latched","mask","harness"]: assert(live[field]==restored[field])
					# Text saves round the last decimal of the shaft angle.
					for field in ["start","stop"]: assert(absf(live[field]-restored[field])<1e-9)
			var copy = s.simulation_copy()
			var sample = s.simulation_copy()
			copy.advance_offline(360.)
			for step in 720: sample.advance(.5)
			assert(is_equal_approx(copy.brass,sample.brass))
			assert(is_equal_approx(copy.shafts[4],sample.shafts[4]))
		for frame in 1200:
			if not S.working(s): break
			t.wait_for_drive(.25)
			if frame%20==0: check(t)
		assert(not S.working(s))
		if n==7: await t.capture("latch")
		t.wait_for_drive(t.decision)
		t.pull(b.card(0).get_center(),b.point(t.game,k,true))
		t.settle()
		t.wait_for_drive(.8)
		assert(S.count(s)==n+1 and not S.latch(s))
		check(t)
		if n==6: await t.capture("choose")
	assert(b.wide and not S.place(s,2))
	if assist: assert(S.trained(s) and S.spans(s)[4].harness)
	await t.capture("panorama")
	t.key(KEY_V)
	t.settle()
	await t.capture("terminus")
	t.key(KEY_ESCAPE)
	t.settle()
	await t.capture("east")
	print("PASS: skyway | %.2f seconds | %.2f cumulative"%[t.elapsed-start,t.crown+t.elapsed])
