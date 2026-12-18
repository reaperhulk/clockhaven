extends SceneTree
const S = preload("res://songlines.gd")

static func setup():
	var s = preload("res://chapters.gd").new().load_start(preload("res://survey.gd").new(),22)
	assert(not S.send(s,[0,0,0,0,0,0,0]))
	for n in S.M.SIZE:
		assert(s.Banner.launch(s,s.Banner.target(n)))
		s.advance(70.)
	return s

# Retain the best path ending on each row of the previous column.
static func solve(s,n: int) -> Array:
	var last := []
	for k in 7:
		var next := []
		for row in 4:
			var best := {"score":0,"path":[]}
			for r in last.size():
				var total: int = last[r].score+S.step_bonus(row,r)
				if absi(r-row)<=1 and total>best.score:
					best = {"score":total,"path":last[r].path}
			next.append({"score":best.score+S.value(s,n,k,row),"path":best.path+[row]})
		last = next
	last.sort_custom(func(a,b): return a.score>b.score)
	return last[0].path

func registers(base):
	var path := [1,1,1,1,1,1,1]
	var treble := 0.
	for deep in [false,true]:
		var s = base.simulation_copy()
		var job := S.program(s,0,path,deep)
		var forecast := S.forecast(s,job)
		assert(job.bonus==S.score(s,0,path)+(54 if deep else 0))
		assert(S.send(s,path,deep))
		assert(absf(s.North.cam_load(s)-forecast.x)<.001)
		var next := S.forecast(s,S.program(s,1,path,not deep))
		assert(S.send(s,path,not deep) and S.cancel(s))
		assert(S.bass_free(s,1)==(not deep))
		assert(S.send(s,path,not deep))
		assert(s.save_game()==OK)
		var restored = preload("res://kingdom.gd").new()
		restored.restore(0.)
		assert(S.low(restored,0)==deep)
		var elapsed := 0.
		while S.count(restored)==0 and elapsed<45.:
			restored.advance(.1)
			elapsed += .1
		assert(absf(elapsed-forecast.z)<.25)
		assert(S.count(restored)==1 and S.low(restored,1)!=deep)
		assert(absf(s.North.cam_load(restored)-next.x)<.001)
		var funds: float = restored.brass
		assert(not S.send(restored,path,true) and restored.brass==funds)
		assert(S.send(restored,path))
		restored.advance_offline(120.)
		assert(S.count(restored)==3 and S.bass_free(restored,3))
		if deep: assert(elapsed>treble+3.)
		else: treble = elapsed
		print("Register | bass ",deep," | forecast ",forecast," | elapsed ",elapsed)

func _initialize():
	var initial = setup()
	registers(initial)
	for plain in [false,true]:
		var s = initial.simulation_copy()
		if plain: s.fleet.banner.rows.fill(0)
		var total := 0.
		var longest := 0.
		var trade := 0
		var beats := 0
		for n in S.SIZE:
			assert(not S.send(s,[0,1,3,2,1,1,2]) and not S.send(s,[2,2]))
			if not S.active(s): assert(S.send(s,solve(s,n)))
			assert(s.Post.busy(s) and S.load_at(s)>0.)
			var start := total
			var job: Dictionary = s.fleet.songlines.live
			assert(job.bonus==S.score(s,n,job.notes))
			trade += job.bonus
			if S.can_queue(s):
				var next := solve(s,n+1)
				var funds: float = s.brass
				assert(S.send(s,next) and not S.send(s,next))
				assert(S.cancel(s) and not S.cancel(s) and s.brass==funds)
				assert(S.send(s,next))
				next.clear()
				assert(S.valid(s.fleet.songlines.queue.notes))
			if n==0:
				assert(s.save_game()==OK)
				var copy = preload("res://kingdom.gd").new()
				copy.restore(0.)
				var slot = copy.couplings[4]
				copy.couplings[4] = 0
				copy.advance_offline(180.)
				assert(S.active(copy) and not S.strikes(copy))
				copy.couplings[4] = slot
				copy.advance_offline(180.)
				assert(S.count(copy)==2 and S.reward(copy)==trade+s.fleet.songlines.queue.bonus)
			for step in 200:
				if S.count(s)!=n: break
				if n==2 and S.ready(s,1):
					assert(S.accent(s,1) and not S.accent(s,1))
					trade += 12
					assert(s.save_game()==OK)
					var restored = preload("res://kingdom.gd").new()
					restored.restore(0.)
					assert(S.strikes(restored)==beats and not S.accent(restored,1))
					restored.advance_offline(90.)
					assert(S.count(restored)==3 and S.reward(restored)==trade)
				s.advance(.5)
				total += .5
				assert(S.strikes(s)-beats in [0,1])
				beats = S.strikes(s)
			assert(beats==7*(n+1) and S.count(s)==n+1 and S.reward(s)==trade)
			if n==2: assert(job.accents==2)
			longest = maxf(longest,total-start)
		assert(not S.send(s,[0,0,0,0,0,0,0]))
		print("Songlines | ",total," seconds | longest ",longest," | trade ",trade," | beats ",beats)
	print("PASS: song model")
	quit()
