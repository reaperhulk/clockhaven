extends SceneTree
const L = preload("res://crown_line.gd")

static func choice(s,seal: bool) -> int:
	var m := L.stage(s)
	if m==2: return L.target(L.site(s))-L.power(s)+1
	if not seal:
		for k in [2,1,0]:
			if L.legal(s,k): return k
	var e := L.seal(L.site(s))
	return (e if m==1 else mini(e,0))-L.power(s)+1

func _initialize():
	var menu = preload("res://chapters.gd").new()
	var survey = preload("res://survey.gd").new()
	assert(not L.fit(menu.load_start(survey,17),1))
	for seal in [true,false]:
		var s = menu.load_start(survey,18)
		var total := 0.
		var worst := 0.
		for i in 126:
			var k := choice(s,seal)
			assert(L.fit(s,k),str([i,k,s.brass]))
			assert(not L.fit(s,k) and not s.Wire.send(s,1,8))
			var start := total
			if i==1 and seal:
				s.advance(.5)
				total += .5
				assert(s.save_game()==OK)
				var other = preload("res://kingdom.gd").new()
				other.restore(0.)
				var phase := L.progress(other)
				var funds: float = other.brass
				assert(L.prepare(other,2) and not L.prepare(other,2))
				assert(L.cancel(other) and other.brass==funds and not L.cancel(other))
				assert(L.prepare(other,2))
				assert(other.save_game()==OK)
				other = preload("res://kingdom.gd").new()
				other.restore(0.)
				assert(L.queued(other))
				assert(phase>0 and is_equal_approx(phase,L.progress(s)))
				var slot = other.couplings[4]
				other.couplings[4] = 0
				other.advance_offline(70.)
				assert(is_equal_approx(phase,L.progress(other)))
				other.couplings[4] = slot
				other.advance_offline(200.)
				assert(L.count(other)==3 and L.stars(other)==1)
			for j in 300:
				if not L.active(s): break
				s.advance(.5)
				total += .5
			assert(L.count(s)==i+1,str([i,k,L.load_at(s),s.Honey.rpm(s)]))
			worst = maxf(worst,total-start)
			if i%3==2:
				var sum := 0
				for j in 3: sum += s.fleet.line.parts[i-j]-1
				assert(sum==L.target(i/3))
		assert(not L.fit(s,1))
		if seal: assert(L.stars(s)==42)
		print("Crown Line | ",L.stars(s)," seals | ",total," s | longest ",worst)
	print("PASS: line model")
	quit()
