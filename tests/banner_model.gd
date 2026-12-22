extends SceneTree
const M = preload("res://banner.gd")
const Policy = preload("res://tests/lantern_model.gd")

static func setup():
	var s = preload("res://chapters.gd").new().load_start(preload("res://survey.gd").new(),21)
	assert(not M.launch(s,0))
	for i in 99:
		assert(s.Lantern.send(s,Policy.pick(s,i,false)))
		s.advance(75.)
	return s

static func solve(n: int,start: int) -> Array:
	for choice in 128:
		var pattern := start
		var keys := []
		for k in 7:
			if (choice>>k)&1:
				pattern ^= M.toggle(n,k)
				keys.append(k)
		if pattern==M.target(n): return keys
	return [-1]

func punched(s):
	var stock := M.stock(s)
	assert(stock>0 and not M.fit(s))
	assert(M.launch(s,M.target(0)) and M.flip(s,1) and M.fit(s))
	assert(M.stock(s)==stock-1 and not M.fit(s))
	assert(s.save_game()==OK)
	var saved = preload("res://kingdom.gd").new()
	saved.restore(0.)
	assert(M.programmed(saved,1) and M.stock(saved)==stock-1)
	for n in range(1,4):
		saved.advance(90.)
		assert(M.count(saved)==n and M.draft(saved)==M.target(n))
		assert(not M.flip(saved,1) and not M.launch(saved,M.target(n)^1))
		assert(M.launch(saved,M.draft(saved)))
	saved.advance(90.)
	assert(M.reward(saved)==440 and not M.programmed(saved,4) and M.draft(saved)==0)
	assert(M.flip(saved,2) and not M.fit(saved))

func comb(s):
	# Preserve the patterns on existing saves and check each position
	# against the individual thread gestures, including wrapped keys.
	var prior := 0
	for n in M.SIZE:
		if n%4==0: prior = 0
		var loom := n/4
		var first := (loom*3+n%4*2+loom/7)%7
		prior ^= M.toggle(n,first)
		if n>=4: prior ^= M.toggle(n,(first+2+loom%3)%7)
		if n>=64: prior ^= M.toggle(n,(first+5+n%2)%7)
		assert(M.target(n)==prior and M.align(n,prior)==-1)
		assert(M.align(n,0 if n%4==0 else M.target(n-1))==first)
		for k in 7:
			var mask := 0
			for j in 7:
				if M.teeth(n,k)&(1<<j): mask ^= M.toggle(n,j)
			assert(M.stroke(n,k)==mask)
	for n in 9:
		assert(not M.flip(s,0,true))
		assert(M.launch(s,M.target(n)^int(n==0)))
		assert(not M.flip(s,0,true))
		s.advance(90.)
	assert(M.training(s)==M.COMB_AT)
	var before := M.draft(s)
	var funds: float = s.brass
	assert(not M.flip(s,-1,true) and not M.flip(s,7,true))
	assert(M.flip(s,2,true) and M.draft(s)==before^M.stroke(9,2))
	assert(s.brass==funds and s.save_game()==OK)
	var saved = preload("res://kingdom.gd").new()
	saved.restore(0.)
	assert(M.draft(saved)==M.draft(s) and M.training(saved)==M.COMB_AT)
	assert(M.flip(saved,2,true) and M.draft(saved)==before)
	assert(M.fit(saved) and not M.flip(saved,3,true))
	assert(not M.toggle_guide(saved))
	for n in range(9,17):
		assert(M.launch(saved,M.target(n)))
		saved.advance(90.)
	assert(M.training(saved)==M.GUIDE_AT and M.guided(saved))
	assert(M.toggle_guide(saved) and saved.save_game()==OK)
	var restored = preload("res://kingdom.gd").new()
	restored.restore(0.)
	assert(not M.guided(restored) and M.toggle_guide(restored))
	assert(M.guided(restored) and M.reward(saved)==M.reward(restored))
	print("Comb | 132 targets | 924 key positions | saved draft and card lock")

func _initialize():
	var state = setup()
	punched(state.simulation_copy())
	comb(state.simulation_copy())
	for n in [0,8,40]:
		for start in 128: assert(-1 not in solve(n,start))
	for exact in [false,true]:
		var s = state.simulation_copy()
		var total := 0.
		var worst := 0.
		var trade := 0
		var pattern := 0
		for n in M.SIZE:
			if n%4==0: pattern = 0
			var keys := solve(n,pattern)
			assert(keys.size() in range(1,4))
			pattern = M.target(n)
			var row := pattern if exact else 0
			assert(not M.launch(s,128) and M.launch(s,row) and not M.launch(s,row))
			assert(s.Post.busy(s) and M.load_at(s)>0.)
			var start := total
			if n==3:
				s.advance(1.)
				total += 1.
				assert(M.flip(s,5))
				var pending := M.draft(s)
				assert(pending!=0 and s.save_game()==OK)
				var copy = preload("res://kingdom.gd").new()
				copy.restore(0.)
				var slot = copy.couplings[4]
				copy.couplings[4] = 0
				copy.advance_offline(100.)
				assert(is_equal_approx(M.progress(copy),M.progress(s)))
				copy.couplings[4] = slot
				copy.advance_offline(150.)
				assert(M.count(copy)==4 and M.reward(copy)==trade+M.bonus(n,row))
				assert(M.draft(copy)==pending and M.draft(s)==pending)
			for step in 240:
				if not M.active(s): break
				s.advance(.5)
				total += .5
			worst = maxf(worst,total-start)
			trade += M.bonus(n,row)
			assert(M.count(s)==n+1 and M.reward(s)==trade)
		assert(not M.launch(s,0))
		print("Banner Looms | ",total," seconds | longest ",worst," | trade ",trade)
	print("PASS: banner model")
	quit()
