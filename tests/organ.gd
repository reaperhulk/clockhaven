extends RefCounted
const B = preload("res://bellows.gd")
var train := preload("res://tests/silk.gd").new()

func check(t):
	var b = t.map.organ
	var prev = t.map.gale.spine.back()
	for g in b.line:
		train.mesh(prev,g,32,32)
		prev = g
	for k in 4:
		train.mesh(b.banks[k-1] if k%2 else prev,b.banks[k],32,32)
	var s = t.game.state
	var flow := [0.,0.,0.]
	for i in 18:
		var j: int = s.fleet.organ.to[i]
		if j>=0: flow[j] += s.Wind.ratio(s.fleet.wind.built[i].path)
	for j in 3:
		assert(is_equal_approx(flow[j],s.fleet.organ.flow[j]))

func continuity(s,chords := 1):
	var a = s.simulation_copy()
	var b = s.simulation_copy()
	var angle: float = s.Honey.travel(s)
	var left := []
	for j in 3: left.append(B.remaining(s,j))
	a.couplings[4] = 0
	a.advance_offline(200.)
	assert(a.Honey.travel(a)==angle)
	for j in 3: assert(B.remaining(a,j)==left[j])
	a = s.simulation_copy()
	if OS.get_environment("NORTH_SAVE_TEST")=="1":
		assert(s.save_game()==OK)
		a = s.get_script().new()
		a.restore(0.)
		assert(a.fleet.organ.get("tuned",0)==s.fleet.organ.get("tuned",0))
		assert(a.fleet.organ.to==s.fleet.organ.to and a.fleet.organ.next==s.fleet.organ.next)
		for j in 3: assert(absf(B.remaining(a,j)-left[j])<.000001)
	a.advance_offline(600.)
	for j in 1200: b.advance(.5)
	assert(B.count(a)==B.count(s)+chords and B.count(a)==B.count(b))
	assert(a.fleet.organ.rest==b.fleet.organ.rest and a.fleet.organ.swaps==b.fleet.organ.swaps)
	assert(is_equal_approx(a.brass,b.brass) and is_equal_approx(a.Honey.travel(a),b.Honey.travel(b)))
	a.rewind()
	assert(not B.open(a) and not B.count(a))

func source(s,fast: bool) -> int:
	var o: Dictionary = s.fleet.organ
	var best := -1
	for i in 18:
		if i in o.rest or o.to[i]>=0: continue
		if not fast: return i
		if best<0 or o.rates[i]>o.rates[best]: best = i
	return best

func pull(t,i: int,j: int):
	var b = t.map.organ
	var s = t.game.state
	var at: float = s.Honey.travel(s)
	var amounts := []
	for k in 3: amounts.append(B.remaining(s,k))
	var p: Vector2 = b.key(t.game,i)
	t.pull(p,b.target(t.game,j) if j>=0 else p)
	assert(s.fleet.organ.to[i]==j,str([i,j,p]))
	assert(at==s.Honey.travel(s))
	for k in 3: assert(absf(B.remaining(s,k)-amounts[k])<.000001)

func queue(t):
	var s = t.game.state
	var b = t.map.organ
	var game = t.game
	var o: Dictionary = s.fleet.organ
	var p: Vector2 = b.SWITCH.get_center()
	t.pull(p,p)
	assert(b.preparing==o.stage)
	var at := B.count(s)
	for j in 3:
		if not B.SCORE[at+1][j]: continue
		var best := -1
		for i in 18:
			if o.to[i]!=-1 or o.used[i]>0 or o.next[i]!=-1: continue
			if best<0 or o.rates[best]<o.rates[i]: best = i
		var src: Vector2 = b.key(game,best)
		var dst: Vector2 = b.target(game,j)
		var angle: float = s.Honey.travel(s)
		var torque: float = s.Honey.torque(s)
		t.pull(src,dst)
		assert(o.next[best]==j and not B.route(s,best,j))
		assert(s.Honey.torque(s)==torque and s.Honey.travel(s)==angle)
		if at==9 and j==0:
			t.pull(src,src)
			assert(o.next[best]==-1)
			t.pull(src,dst)
		t.wait_for_drive(1.4)
	if at==9:
		await t.capture("score-next")
		continuity(s,2)
	assert(B.count(s)==at)
	t.pull(p,p)
	assert(b.preparing==-1)

func play(t):
	var s = t.game.state
	var b = t.map.organ
	var game = t.game
	var start: float = t.elapsed
	var fast: bool = t.decision==1.
	if fast: t.key(KEY_U)
	else:
		t.key(KEY_Y)
		t.settle()
		t.visit(b.LINK.get_center())
	t.settle()
	t.wait_for_drive(1.8)
	assert(b.inside and B.open(s))
	var o: Dictionary = s.fleet.organ
	assert(not B.route(s,0,1) and not B.pin(s,0,1))
	await t.capture("windglass")
	t.key(KEY_F1)
	await t.capture("organ-help")
	t.key(KEY_ESCAPE)
	var moves := 0
	var tuned := 0
	for n in 18:
		assert(B.count(s)==n)
		var staged := false
		if fast and n in [3,6,9,12]:
			t.wait_for_drive(t.decision)
			var p: Vector2 = b.button(3 if n in [3,9] else 1).get_center()
			var before := B.spare(s)
			t.pull(p,p)
			assert(B.spare(s)==before-1)
		for k in 600:
			if B.count(s)>n: break
			if n==11 and k==0 and fast:
				await t.capture("chord")
				continuity(s)
			var j := -1
			var score := 0.
			for rank in 3:
				var left := B.remaining(s,rank)
				if left<.000001: continue
				if not fast and o.flow[rank]>0: continue
				var weight: float = left/(o.flow[rank]+.1)
				if weight>score:
					j = rank
					score = weight
			if j>=0 and B.connected(s)<B.capacity(s):
				var i := source(s,fast)
				pull(t,i,j)
				moves += 1
				if n==0 and moves==1:
					t.wait_for_drive(.42)
					pull(t,i,-1)
					var air := B.remaining(s,j)
					t.wait_for_drive(1.3)
					assert(not B.active(s) and B.remaining(s,j)==air)
					pull(t,i,j)
				if n==4 and B.connected(s)==1:
					var dest := 2 if j==1 else 1
					t.wait_for_drive(.3)
					pull(t,i,dest)
					t.wait_for_drive(.4)
					pull(t,i,j)
				assert(not B.pin(s,0,1))
				t.wait_for_drive(t.decision+.4)
				check(t)
				if not fast and n==11 and B.connected(s)==3:
					await t.capture("chord")
					continuity(s)
				continue
			assert(B.active(s))
			if fast and n in [7,9,10,12,13,14,15,16] and not staged:
				await queue(t)
				staged = true
			if fast:
				for rank in 3:
					if not B.audible(s,rank): continue
					var left := B.remaining(s,rank)
					var old: float = o.load
					var stop: float = s.fleet.hive.stop
					var key: Vector2 = b.target(game,rank)
					if n==17 and tuned==39: await t.capture("tune")
					t.pull(key,key)
					assert(B.tuned(s,rank) and not B.voice(s,rank))
					assert(o.load<old and is_equal_approx(left,B.remaining(s,rank)))
					assert(s.fleet.hive.stop==stop and b.played[rank]==n)
					tuned += 1
					if n==17 and tuned==40:
						continuity(s)
						await t.capture("voiced")
					break
			t.wait_for_drive(1.)
		assert(not o.has("tuned"))
		assert(B.count(s)==n+1)
		if n==8:
			t.key(KEY_V)
			t.settle()
			await t.capture("pipes")
			t.key(KEY_V)
			t.settle()
		print("Chord ",n+1," | ",snappedf(t.elapsed-start,.01)," | ",o.swaps)
	assert(not B.route(s,1,0) and (o.swaps>0)==fast)
	for part in b.pipes: assert(is_equal_approx(part.scale.y,1.))
	await t.capture("keyboard")
	var recording := OS.get_environment("ORGAN_WAV")
	if recording:
		var recorder := AudioEffectRecord.new()
		AudioServer.add_bus_effect(0,recorder)
		recorder.set_recording_active(true)
		var started := Time.get_ticks_usec()
		s.muted = false
		for k in [0,3,5,9,11,12,13,14,15,16,17]:
			var p: Vector2 = b.key(game,k)
			print("Organ cue ",k," ",(Time.get_ticks_usec()-started)*.000001)
			t.pull(p,p)
			await t.create_timer(.72).timeout
		await t.create_timer(2.).timeout
		recorder.set_recording_active(false)
		assert(recorder.get_recording().save_to_wav(recording)==OK)
		AudioServer.remove_bus_effect(0,AudioServer.get_bus_effect_count(0)-1)
		s.muted = true
	t.key(KEY_V)
	t.settle()
	await t.capture("hall")
	for i in 18:
		var p: Vector2 = b.key(game,i)
		assert(Rect2(20,96,1240,597).has_point(p),str([i,p]))
		t.pull(p,p)
		assert(b.side and i in b.played)
	t.wait_for_drive(.1)
	assert(b.glows.filter(func(lamp): return lamp.visible).size()==3)
	await t.capture("playing-hall")
	t.key(KEY_ESCAPE)
	t.settle()
	print("Tuned ",tuned," | Windglass seconds ",t.elapsed-start)
	assert(tuned==(42 if fast else 0))
	assert(absf(t.elapsed-start-(775.12 if fast else 1310.92))<28.)
	print("PASS: Windglass Hall | %.2f seconds | %.2f cumulative | %d routes | %d returns"%[t.elapsed-start,t.crown+t.elapsed,moves,o.swaps])
