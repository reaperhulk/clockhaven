extends SceneTree
const B = preload("res://skybridge.gd")
const Policy = preload("res://tests/line_model.gd")

static func setup():
	var s = preload("res://chapters.gd").new().load_start(preload("res://survey.gd").new(),19)
	assert(not B.launch(s,Vector2i(1,1)))
	for i in 126:
		assert(s.Line.fit(s,Policy.choice(s,false)))
		s.advance(65.)
	return s

static func pick(i: int,freight: bool) -> Vector2i:
	var pair := B.ends(i/2)
	for k in 3:
		var left := k if freight and i%2==0 else 2-k
		var trial := Vector2i(left,left+B.L.target(pair.x)-B.L.target(pair.y))
		if B.match_pair(pair,trial): return trial
	return Vector2i(-1,-1)

func _initialize():
	var state = setup()
	var pairs := []
	for i in B.LINKS:
		var pair := B.ends(i)
		assert(pair.x>=0 and pair.y<42 and not pairs.has(pair))
		pairs.append(pair)
	assert(B.ends(B.LINKS).x==-1)
	for heavy in [true,false]:
		var s = state.simulation_copy()
		var total := 0.
		var worst := 0.
		var reward := 0
		for i in 66:
			var drums := pick(i,heavy)
			var pair := B.ends(i/2)
			var bad := Vector2i(drums.x,(drums.y+1)%3)
			assert(not B.launch(s,bad))
			assert(B.launch(s,drums) and not B.launch(s,drums))
			assert(absf(B.speed(pair,drums)-B.factor(pair.y)*B.RADII[drums.y])<.00001)
			var start := total
			if i==3:
				s.advance(.5)
				total += .5
				var x := B.distance(s)
				assert(x>0. and s.save_game()==OK)
				var copy = preload("res://kingdom.gd").new()
				copy.restore(0.)
				assert(is_equal_approx(x,B.distance(copy)) and copy.fleet.skybridge.drums==drums)
				var slot = copy.couplings[4]
				copy.couplings[4] = 0
				copy.advance_offline(90.)
				assert(is_equal_approx(x,B.distance(copy)))
				copy.couplings[4] = slot
				copy.advance_offline(120.)
				assert(B.count(copy)==4)
			for j in 300:
				if not B.active(s): break
				s.advance(.5)
				total += .5
			reward += B.bonus(drums,i%2==1)
			assert(B.count(s)==i+1 and B.reward(s)==reward)
			worst = maxf(worst,total-start)
		assert(not B.launch(s,Vector2i(1,1)))
		print("Skybridges | ",total," s | longest ",worst," | trade ",reward)
	print("PASS: bridge model")
	quit()
