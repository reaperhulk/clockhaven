extends SceneTree
const P = preload("res://procession.gd")

func replay(s,width: int,reverse: bool):
	var dt := 0.
	var wait := 0.
	var longest := 0.
	var prior := 0
	while P.count(s)<33 and dt<2000.:
		for r in P.ROWS:
			if not P.ready(s,r): continue
			var track := P.track(s,r)
			if not track.has("live") and P.running(s)>=width: continue
			assert(P.send(s,r,reverse))
			longest = maxf(longest,wait)
			wait = 0.
		s.advance(.5)
		wait += .5
		dt += .5
		assert(P.count(s)>=prior and P.running(s)<=width)
		prior = P.count(s)
	assert(P.count(s)==33 and not P.active(s))
	if width==3: check_unison(s.simulation_copy())
	print("Procession | ",width," lanes | ",dt," seconds | longest ",longest," | ",P.reward(s)," trade")

func _initialize():
	var s = preload("res://chapters.gd").new().load_start(preload("res://survey.gd").new(),23,true)
	for i in P.ROWS:
		for j in range(1,P.length_of(i)):
			assert(P.B.ends(P.START[i]+j-1).y==P.B.ends(P.START[i]+j).x)
	assert(not FileAccess.file_exists(s.SAVE))
	assert(not P.begin(s,0))
	for width in [1,2,3]: replay(s.simulation_copy(),width,width==2)
	assert(not P.send(s,-1,false) and not P.send(s,8,true))
	for r in 3:
		assert(P.send(s,r,false))
		var funds: float = s.brass
		assert(not P.send(s,r,true) and P.send(s,r,false))
		assert(P.cancel(s,r) and not P.cancel(s,r) and s.brass==funds)
		assert(P.send(s,r,false) and not P.send(s,r,false))
	assert(not P.send(s,3,true) and not s.Song.send(s,[1,1,1,1,1,1,1],false,2))
	s.advance(2.)
	var manual = s.simulation_copy()
	manual.governor = false
	manual.couplings[4] = 2
	manual.fleet.hive.shift = false
	manual.advance(5.)
	assert(manual.Honey.rpm(manual)==0.)
	for r in [2,1,0]:
		assert(P.clutch(manual,r))
		manual.advance(2.)
		assert((manual.Honey.rpm(manual)>0.)==(r<2))
	assert(P.load_at(manual)==0. and is_inf(P.limit(manual)))
	assert(P.clutch(s,2))
	var saved := P.distance(s,P.track(s,2).live)
	var slot = s.couplings[4]
	s.couplings[4] = 0
	var at := P.distance(s,P.track(s,1).live)
	assert(at>0. and s.save_game()==OK)
	var restored = preload("res://kingdom.gd").new()
	restored.restore(0.)
	restored.advance_offline(400.)
	assert(P.distance(restored,P.track(restored,1).live)==at)
	restored.couplings[4] = slot
	restored.advance_offline(400.)
	assert(P.count(restored)==4 and P.active(restored))
	var held := P.track(restored,2)
	assert(held.has("queue") and absf(P.distance(restored,held.live)-saved)<1e-7)
	assert(not P.can_trim(restored,held.live) and P.clutch(restored,2))
	assert(absf(P.distance(restored,held.live)-saved)<1e-7)
	restored.advance_offline(400.)
	assert(P.count(restored)==6 and not P.active(restored))
	print("PASS: procession model")
	quit()

func check_unison(s):
	var trade := P.reward(s)
	var ids := {}
	var elapsed := 0.
	assert(not P.begin(s,-1) and not P.begin(s,11))
	assert(P.begin(s,0) and P.abandon(s) and not P.active(s) and not P.abandon(s))
	for n in P.TRIOS:
		assert(P.begin(s,n) and not P.begin(s,n))
		var longest := 0.
		for t in s.fleet.procession.tracks:
			if not t.has("live"): continue
			assert(not ids.has(t.live.id))
			ids[t.live.id] = true
			longest = maxf(longest,P.remaining(s,t.live))
		for r in P.ROWS:
			var t := P.track(s,r)
			if t.has("live") and P.remaining(s,t.live)<longest: assert(P.clutch(s,r))
		for k in 1000:
			if not P.active(s): break
			s.advance(.15)
			elapsed += .15
			var lead := 0.
			for t in s.fleet.procession.tracks:
				if t.has("live") and not t.live.has("park"): lead = maxf(lead,P.remaining(s,t.live))
			for r in P.ROWS:
				var t := P.track(s,r)
				if t.has("live") and t.live.has("park") and P.remaining(s,t.live)>=lead: assert(P.clutch(s,r))
		assert(not P.active(s) and P.medal(s.fleet.procession.records[n])==3)
		var record: float = s.fleet.procession.records[n]
		assert(P.begin(s,n))
		if n==0:
			assert(P.clutch(s,0))
			s.advance(2.)
			assert(s.save_game()==OK)
			var saved = preload("res://kingdom.gd").new()
			saved.restore(0.)
			saved.advance_offline(300.)
			assert(P.running(saved)==1 and saved.fleet.procession.trial.has("first"))
			assert(P.clutch(saved,0))
			saved.advance_offline(300.)
			assert(not P.active(saved) and saved.fleet.procession.records[n]==record)
			assert(P.clutch(s,0))
		s.advance(200.)
		assert(s.fleet.procession.last.gap>.5 and s.fleet.procession.records[n]==record)
		assert(P.count(s)==33 and P.reward(s)==trade)
	assert(ids.size()==33)
	print("PASS: Unison | 11 gold | ",elapsed," seconds | worst gap ",s.fleet.procession.records.max())
