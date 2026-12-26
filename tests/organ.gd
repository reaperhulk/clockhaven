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
		for key in ["harmony","seated"]: assert(a.fleet.organ.get(key,0)==s.fleet.organ.get(key,0))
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

var forecasts := 0
var partial := 0

func check_drop(s,i: int,j: int):
	var n := B.count(s)
	var plan = s.chord_forecast(i,j)
	assert(plan.valid)
	var copy = s.simulation_copy()
	assert(B.route(copy,i,j) and copy.fleet.organ.load==plan.start_torque)
	if not is_finite(plan.seconds):
		copy.advance_offline(600.)
		assert(B.count(copy)==n and B.active(copy))
		return
	copy.advance_offline(maxf(0.,plan.seconds-.002))
	assert(B.count(copy)==n and B.active(copy))
	copy.advance(.004)
	if is_finite(plan.finish):
		assert(B.count(copy)==n+1)
		forecasts += 1
	else:
		assert(B.count(copy)==n and not B.active(copy) and plan.missing==B.waiting(copy))
		partial += 1

func audition(t):
	var game = t.game
	var b = t.map.organ
	var original = game.state
	var s = original.simulation_copy()
	var saved: float = t.released
	var gestures: int = t.gaps.size()
	game.state = s
	var dest: Vector2 = b.target(game,0)
	var off := Vector2(40,160)
	var mix := "--audition-audio" in OS.get_cmdline_user_args()
	var stop := source(s,true)
	# A player who keeps all pins for torque relief must still feed
	# the second rank of chord four. The fast route buys a return.
	var spare = s.simulation_copy()
	spare.fleet.organ.stage = 3
	check_drop(spare,stop,0)
	assert(spare.chord_forecast(stop,0).missing==1)
	var start: Vector2 = b.key(game,stop)
	var o: Dictionary = s.fleet.organ
	t.click(start,true,false)
	t.move_to(b.target(game,1))
	game._process(.22)
	assert(not b.heard and not b.after_drop.valid)
	if mix:
		s.muted = false
		for frame in 12: await t.process_frame
	t.move_to(dest)
	game._process(.06)
	assert(not b.heard and b.after_drop.valid)
	game._process(.14)
	assert(b.heard and b.played[0]==0 and not B.active(s))
	assert(o.rates[stop]==s.Wind.ratio(s.fleet.wind.built[stop].path))
	if mix:
		for frame in 90: await t.process_frame
		s.muted = true
	await t.capture("listen")
	t.move_to(off)
	t.click(off,false,false)
	assert(B.connected(s)==0 and not o.load and o.air==[0.,0.,0.])
	t.click(start,true,false)
	t.move_to(dest)
	game._process(.2)
	game._process(.12)
	var ring: float = b.ringing[0]
	assert(ring>0 and ring<.55)
	t.click(dest,false,false)
	assert(b.ringing[0]==ring and o.to[stop]==0)
	var other := source(s,true)
	t.click(b.key(game,other),true,false)
	t.move_to(dest)
	game._process(.2)
	assert(b.before_drop.valid and b.after_drop.valid and o.to[other]==-1)
	await t.capture("compare")
	t.click(off,false,false)
	assert(B.connected(s)==1)
	var button: Vector2 = b.SWITCH.get_center()
	t.pull(button,button)
	t.click(b.key(game,other),true,false)
	var reed: Vector2 = b.target(game,1)
	t.move_to(reed)
	if mix: s.muted = false
	game._process(.2)
	assert(b.heard and b.played[1]==1 and o.next[other]==-1)
	await t.capture("next-note")
	t.click(reed,false,false)
	assert(o.next[other]==1 and B.connected(s)==1)
	if mix:
		for frame in 90: await t.process_frame
		s.muted = true
		t.pull(button,button)
		t.pull(start,start)
		s.muted = false
		t.pull(start,dest)
		for frame in 90: await t.process_frame
		s.muted = true
		print("PASS: audition audio")
		game.state = original
		return
	t.pull(button,button)
	game.state = original
	b.ringing.fill(0.)
	b.played.fill(-1)
	game._process(0.)
	t.gaps.resize(gestures)
	t.released = saved

func pull(t,i: int,j: int):
	var b = t.map.organ
	var s = t.game.state
	var at: float = s.Honey.travel(s)
	if j>=0: check_drop(s,i,j)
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

func chambers(t):
	var b = t.map.organ
	var s = t.game.state
	for i in 2:
		var unit: Dictionary = b.pumps[i]
		var angle := B.phase(s.Honey.travel(s),i)
		assert(absf(angle_difference(unit.axle.rotation.y,-angle))<.00001)
		assert(absf(unit.yoke.position.z-b.CRANK*cos(angle))<.00001)
		for k in 2:
			var side := k*2-1
			var fold = unit.folds[k]
			assert(absf(fold.position.z+side*fold.scale.y-side*b.END)<.00001)
			assert(absf(fold.position.z-unit.yoke.position.z-b.SEAL*side)<.00001)

func crossfeed(original):
	var s = original.simulation_copy()
	var o: Dictionary = s.fleet.organ
	assert(B.divert(s,0,1) and B.divert(s,1,1))
	assert(B.extra(o,1)==2)
	s.advance(.375)
	var angle: float = s.Honey.travel(s)
	var left := [B.remaining(s,0),B.remaining(s,1),B.remaining(s,2)]
	var rerouted := B.estimate(s,20.,0,0)
	assert(B.divert(s,0,0))
	assert(is_equal_approx(rerouted,B.estimate(s,20.)))
	var removed := B.estimate(s,20.,1,-1)
	var copy = s.simulation_copy()
	assert(B.divert(copy,1,-1) and is_equal_approx(removed,B.estimate(copy,20.)))
	assert(B.extra(o,1)==1 and B.extra(o,0)==1)
	for j in 3: assert(absf(left[j]-B.remaining(s,j))<.000001)
	assert(angle==s.Honey.travel(s))
	assert(B.route(s,o.to.find(0),-1))
	assert(B.outlet(o,0)==-1 and B.outlet(o,1)==1)
	s.advance(.5)
	assert(absf(left[0]-B.remaining(s,0))<.000001)

func check_exchange(t):
	var g = t.game
	var s = g.state
	var o: Dictionary = s.fleet.organ
	var b = t.map.organ
	var old: int = o.to.find(0)
	var spare: int = o.rates.find(o.rates.max() if o.rates[old]==o.rates.min() else o.rates.min())
	var start: Vector2 = b.key(g,old)
	var dest: Vector2 = b.key(g,spare)
	var air := B.remaining(s,0)
	var angle: float = s.Honey.travel(s)
	var rpm: float = s.Honey.rpm(s)
	assert(not B.exchange(s,old,spare,1) and not B.exchange(s,old,old,0))
	var blocked = s.simulation_copy()
	blocked.fleet.organ.rest.append(spare)
	assert(not B.exchange(blocked,old,spare,0))
	blocked.fleet.organ.rest.clear()
	blocked.fleet.organ.next[spare] = 1
	assert(not B.exchange(blocked,old,spare,0))
	t.click(start,true,false)
	t.move_to(dest)
	b.listen(g,0.)
	assert(b.after_drop!=null and o.to[old]==0 and o.to[spare]==-1)
	await t.capture("swap")
	var quote = b.after_drop
	print("Windglass exchange | %.2f → %.2f N·m | %.2f → %.2f s"%[o.load,quote.start_torque,b.before_drop.finish,quote.finish])
	t.click(dest,false,false)
	assert(o.to[old]==-1 and o.to[spare]==0 and B.extra(o,0)==1)
	assert(is_equal_approx(o.load,quote.start_torque) and o.used[old]>0.)
	assert(absf(air-B.remaining(s,0))<.000001)
	assert(angle==s.Honey.travel(s) and rpm==s.Honey.rpm(s))
	var trial = s.simulation_copy()
	trial.advance(quote.finish-.01)
	assert(B.count(trial)==0)
	trial.advance(.02)
	assert(B.count(trial)==1)
	t.click(dest,true,false)
	t.move_to(start)
	b.listen(g,0.)
	await t.capture("swap-back")
	t.click(start,false,false)
	assert(o.to[old]==0 and o.to[spare]==-1 and B.extra(o,0)==1)

func check_tune_pump(t):
	var g = t.game
	var b = t.map.organ
	var original = g.state
	var s = original.simulation_copy()
	g.state = s
	var wheel: Vector2 = b.target(g,0)
	var eye: Vector2 = b.valve(g,0)
	var start := B.count(s)
	for i in 500:
		if B.audible(s,0): break
		s.advance(.2)
	assert(B.count(s)==start and B.audible(s,0))
	g._process(0.)
	var air := B.remaining(s,0)
	var load: float = s.fleet.organ.load
	t.pull(wheel,b.valve(g,1))
	assert(not B.tuned(s,0) and not B.extra(s.fleet.organ,0))
	t.click(wheel,true,false)
	assert(b.held==32)
	await t.capture("tune-wheel")
	t.move_to(eye)
	assert(b.pump_at(g,0,eye)==0)
	b.pump_times(s,0,0,true)
	await t.capture("tune-pump")
	assert(load==s.fleet.organ.load and not B.tuned(s,0))
	var solo = s.simulation_copy()
	assert(B.voice(solo,0))
	var alone: float = b.pump_before.seconds
	var together: float = b.pump_after.seconds
	assert(is_finite(together) and is_finite(alone))
	t.click(eye,false,false)
	assert(B.tuned(s,0) and B.extra(s.fleet.organ,0)==1)
	assert(is_equal_approx(s.fleet.organ.load,b.pump_after.start_torque))
	assert(is_equal_approx(air,B.remaining(s,0)))
	for trial in [solo,s]:
		trial.advance_offline((alone if trial==solo else together)-.002)
		assert(B.count(trial)==start)
		trial.advance_offline(.004)
		assert(B.count(trial)==start+1)
	print("Wheel tune | %.2fs alone | %.2fs with crank"%[alone,together])
	g.state = original
	g._process(0.)

func restart_pump(t):
	var g = t.game
	var original = g.state
	var s = original.simulation_copy()
	var b = t.map.organ
	var o: Dictionary = s.fleet.organ
	assert(B.exchange(s,o.to.find(0),o.rates.find(o.rates.max()),0))
	s.governor = false
	s.drive = true
	s.couplings[4] = 2
	s.fleet.hive.shift = false
	s.Honey.shift(s,2)
	s.speed = 0.
	assert(B.pump_forecast(s,0.).z==0.)
	g.state = s
	g._process(0.)
	var pick := B.refit(s,b.refit_cache)
	assert(pick and is_inf(pick.saved) and pick.change<0.)
	await t.capture("restart")
	var src: Vector2 = b.key(g,pick.old)
	var dest: Vector2 = b.key(g,pick.spare)
	t.click(src,true,false)
	t.move_to(dest)
	b.listen(g,0.)
	assert(is_finite(b.after_drop.finish))
	await t.capture("restart-preview")
	t.click(dest,false,false)
	assert(B.pump_forecast(s,0.).z>0.)
	s.advance_offline(600.)
	assert(B.count(s)==1)
	g.state = original
	g._process(0.)

func inspect(t):
	var g = t.game
	var original = g.state
	var s = original.simulation_copy()
	var saved: float = t.released
	var gestures: int = t.gaps.size()
	g.state = s
	var b = t.map.organ
	var eye: Vector2 = b.valve(g,0)
	var wheel: Vector2 = b.target(g,0)
	if "--refit" in OS.get_cmdline_user_args(): await restart_pump(t)
	await check_tune_pump(t)
	assert(not B.divert(s,1,0) and not B.divert(s,0,2))
	t.pull(eye,b.target(g,2))
	assert(B.extra(s.fleet.organ,0)==0)
	var old := B.remaining(s,0)
	var load: float = s.Honey.torque(s)
	var angle: float = s.Honey.travel(s)
	var prediction := B.preview(s,0,0)
	t.click(eye,true,false)
	t.move_to(wheel)
	assert(b.held==35 and s.Honey.torque(s)==load)
	await t.capture("bellows-preview")
	t.click(wheel,false,false)
	assert(B.extra(s.fleet.organ,0)==1 and not B.divert(s,0,0))
	assert(is_equal_approx(load+B.pressure(s,0),s.Honey.torque(s)))
	assert(prediction.is_equal_approx(s.Honey.forecast(s,s.Honey.gear(s))))
	assert(absf(old-B.remaining(s,0))<.000001)
	var detached = s.simulation_copy()
	detached.couplings[4] = 0
	detached.advance_offline(30.)
	assert(not B.divert(detached,1,2))
	assert(absf(B.remaining(detached,0)-old)<.000001)
	if OS.get_environment("BELLOWS_FRAMES"):
		await preload("res://tests/bellows_motion.gd").new().record(t,OS.get_environment("BELLOWS_FRAMES"))
		old = B.remaining(s,0)
		angle = s.Honey.travel(s)
	var prev: float = b.banks[0].rotation.y
	g._process(.25)
	var end: float = s.Honey.travel(s)
	assert(end>angle and absf(angle_difference(prev,b.banks[0].rotation.y)+end-angle)<.00001)
	var sent: float = s.fleet.organ.flow[0]*(end-angle)/TAU+B.volume(end,0)-B.volume(angle,0)
	assert(absf(old-B.remaining(s,0)-sent)<.000001)
	await check_exchange(t)
	chambers(t)
	continuity(s)
	var left := B.remaining(s,0)
	t.pull(eye,eye)
	assert(B.extra(s.fleet.organ,0)==0 and absf(B.remaining(s,0)-left)<.000001)
	g.state = original
	g._process(0.)
	t.released = saved
	t.gaps.resize(gestures)

# Compare the limiting rank at the current and candidate shaft speeds.
func assist(t,used: int) -> int:
	var g = t.game
	var s = g.state
	var b = t.map.organ
	var o: Dictionary = s.fleet.organ
	var best := -1
	var dest := -1
	var cost := INF
	for i in [-1,0,1]:
		if i>=0 and used&(1<<i): continue
		for j in [i,i+1] if i>=0 else [-1]:
			if i>=0 and not B.accepts(s,i,j): continue
			var speed: float = B.preview(s,i,j).z if i>=0 else s.Honey.forecast(s,s.Honey.gear(s)).z
			if speed<=0: continue
			var seconds := 0.
			for rank in 3:
				var rate: float = o.flow[rank]+B.extra(o,rank)+int(rank==j)
				if rate>0: seconds = maxf(seconds,60.*B.remaining(s,rank)/(rate*speed))
			if seconds<cost:
				cost = seconds
				best = i
				dest = j
	if best<0 or cost<3.: return used
	var drop: Vector2 = b.target(g,dest)
	t.click(b.valve(g,best),true,false)
	t.move_to(drop)
	t.wait_for_drive(.45)
	t.click(drop,false,false)
	if B.outlet(o,best)==dest:
		used |= 1<<best
		chambers(t)
	return used

# Keep the slowest of the three ranks for the halfway tuning gesture.
func longest(s) -> int:
	var tail := -1
	var span := -1.
	for j in 3:
		var rate: float = s.fleet.organ.flow[j]+B.extra(s.fleet.organ,j)
		if rate<=0: continue
		var turns := B.remaining(s,j)/rate
		if turns>span:
			span = turns
			tail = j
	return tail

func find_reference(t,j: int) -> int:
	var b = t.map.organ
	for id in range(j*14,j*14+14):
		if B.matches(t.game.state,j,b.chords[id]): return id
	return -1

var phrases := 0
var trios := 0
var seats := 0

func seat_valve(t,j: int):
	var s = t.game.state
	var b = t.map.organ
	var n := B.count(s)
	var o: Dictionary = s.fleet.organ
	var start: Vector2 = b.target(t.game,j)
	var dest := Vector2.ZERO
	for id in range(14*j,14*j+14):
		var ref: int = b.chords[id]
		if ref>=n: continue
		if B.NOTES[ref][j]==B.NOTES[n][j]:
			dest = b.mouth(t.game,id)
		else: assert(not B.seat(s,j,ref))
	assert(dest!=Vector2.ZERO)
	if not seats:
		t.pull(start,start)
		assert(B.can_seat(s,j))
	t.click(start,true,false)
	assert(b.held==b.SEAT+j)
	t.move_to(dest)
	t.wait_for_drive(.25)
	if not seats: await t.capture("valve")
	var load: float = o.load
	var air := B.remaining(s,j)
	var angle: float = s.Honey.travel(s)
	var relief: float = B.pressure(s,j)*.12/.82*(o.flow[j]+B.extra(o,j))
	t.click(dest,false,false)
	assert(B.seated(s,j) and not B.can_seat(s,j))
	assert(is_equal_approx(load-o.load,relief) and air==B.remaining(s,j) and angle==s.Honey.travel(s))
	seats += 1

func play_matches(t) -> int:
	var game = t.game
	var s = game.state
	var b = t.map.organ
	var ids := []
	var n := B.count(s)
	for j in 3:
		var id := find_reference(t,j)
		if id>=0: ids.append(id)
	if ids.size()<2: return 0
	var first: Vector2 = b.mouth(game,ids.front())
	var last: Vector2 = b.mouth(game,ids.back())
	var o: Dictionary = s.fleet.organ
	var load: float = o.load
	if not phrases:
		assert(not B.voice_together(s,{1:b.chords[ids[0]],2:n}))
		t.click(first,true,false)
		t.move_to(last)
		t.click(Vector2(120,120),false,false)
		assert(o.load==load and not o.get("tuned",0))
	var record := n==9 and "--record-sweep" in OS.get_cmdline_user_args()
	if record:
		s.muted = false
		for frame in 12: await t.process_frame
	if n==9: await t.capture("harmony")
	t.click(first,true,false)
	assert(b.held==b.MOUTHS)
	for id in ids:
		t.move_to(b.mouth(game,id))
		if record:
			for frame in 6: await t.process_frame
		t.wait_for_drive(.20)
	assert(b.phrase.size()==ids.size() and load==o.load)
	if n==9 or not phrases: await t.capture("sweep%d"%n)
	var angle: float = s.Honey.travel(s)
	var stop: float = s.fleet.hive.stop
	var relief := 0.
	var left := []
	for id in ids:
		var rank: int = id/14
		left.append(B.remaining(s,rank))
		relief += (o.flow[rank]+B.extra(o,rank))*B.pressure(s,rank)*.18
	t.click(last,false,false)
	assert(b.matched==n and b.voiced==ids.size())
	assert(s.Honey.travel(s)==angle and s.fleet.hive.stop==stop and is_equal_approx(load-o.load,relief))
	for id in ids:
		var rank: int = id/14
		assert(B.tuned(s,rank) and B.remaining(s,rank)==left.pop_front())
		assert(not B.voice(s,rank,b.chords[id]))
	phrases += 1
	if ids.size()==3: trios += 1
	if n==9:
		game._process(0.)
		await t.capture("together")
		continuity(s,2)
		if record:
			for frame in 84: await t.process_frame
			s.muted = true
	return ids.size()

func check_reference(t,id: int):
	var g = t.game
	var s = g.state
	var b = t.map.organ
	var rank := id/14
	var n := B.count(s)
	var before: float = s.fleet.organ.load
	var angle: float = s.Honey.travel(s)
	var air := B.remaining(s,rank)
	assert(air>B.need(s,rank)*.5)
	assert(not B.voice(s,rank) and not B.voice(s,rank,n))
	var p: Vector2 = b.mouth(g,id)
	var saved: float = t.released
	var gestures: int = t.gaps.size()
	for other in n:
		if B.SCORE[other][rank] and B.NOTES[other][rank]!=B.NOTES[n][rank]:
			assert(not B.voice(s,rank,other))
	# A cancelled drag can audition a note but cannot change pressure.
	t.click(p,true,false)
	assert(b.held==b.MOUTHS and b.last_pipe==id)
	t.click(p+Vector2(0,18),false,false)
	assert(not B.tuned(s,rank) and before==s.fleet.organ.load)
	t.gaps.resize(gestures)
	t.released = saved
	var relief: float = B.pressure(s,rank)*.18*(s.fleet.organ.flow[rank]+B.extra(s.fleet.organ,rank))
	t.pull(p,p)
	assert(B.tuned(s,rank) and not B.voice(s,rank,b.chords[id]))
	assert(is_equal_approx(before-s.fleet.organ.load,relief) and B.remaining(s,rank)==air and angle==s.Honey.travel(s))
	assert(b.played[rank]==b.chords[id])
	continuity(s)

func instrument(t):
	var saved: float = t.released
	var gestures: int = t.gaps.size()
	var b = t.map.organ
	var g = t.game
	var s = g.state
	var listing := OS.get_environment("PIPE_NOTES")
	var cues: FileAccess
	if listing:
		cues = FileAccess.open(listing,FileAccess.WRITE)
		s.muted = false
		for frame in 12: await t.process_frame
	var keys := {}
	for id in 42:
		var j := id/14
		var chord: int = b.chords[id]
		assert(B.SCORE[chord][j] and not keys.has(Vector2i(chord,j)))
		keys[Vector2i(chord,j)] = true
		var p: Vector2 = b.mouth(g,id)
		assert(Rect2(18,118,742,216).has_point(p),str([id,p]))
		for other in id: assert(p.distance_to(b.mouth(g,other))>26.)
		var midi: int = 57+B.NOTES[chord][j]
		var hz := 440.*pow(2.,(midi-69.)/12.)
		var column: float = b.pipes[id].mesh.get_aabb().end.y-b.LIP
		assert(absf(column*hz-4.48*440.*pow(2.,-21./12.))<.001)
		b.listen(g,.7)
		t.pull(p,p)
		assert(b.last_pipe==id and b.played[j]==chord)
		if cues:
			cues.store_csv_line([b.note(chord,j),str(hz)])
			for frame in 21: await t.process_frame
		if id==31:
			g._process(0.)
			await t.capture("solo")
	assert(keys.size()==42)
	if cues:
		cues.close()
		for frame in 60: await t.process_frame
		s.muted = true
	# One coalesced motion event crosses the entire front reed row.
	t.click(b.mouth(g,14),true,false)
	t.move_to(b.mouth(g,20))
	assert(b.last_pipe==20)
	t.click(b.mouth(g,20),false,false)
	t.gaps.resize(gestures)
	t.released = saved
	print("PASS: 42 individual Windglass pipes")

var considered := 0
var lighter := 0

func check_suggestion(s,pick: Dictionary):
	var o: Dictionary = s.fleet.organ
	var max_flow := 0.
	for i in 18:
		# A reroute would remove air from another rank.
		if o.to[i]>=0:
			assert(pick.stop!=i)
			continue
		var trial = s.simulation_copy()
		if not B.route(trial,i,pick.rank):
			assert(i!=pick.stop)
			continue
		considered += 1
		var rpm: float = trial.Honey.forecast(trial,trial.Honey.gear(trial)).z
		var seconds := B.estimate(trial,rpm)
		assert(seconds+.00001>=pick.seconds,str([i,pick,seconds]))
		if o.rates[i]==pick.highest: assert(is_equal_approx(seconds,pick.high_time) or seconds==pick.high_time)
		if i==pick.stop: assert(absf(seconds-pick.seconds)<.00001,str([i,pick,seconds]))
		max_flow = maxf(max_flow,o.rates[i])
	if o.rates[pick.stop]+.00001<max_flow: lighter += 1

func refit(t):
	var s = t.game.state
	var b = t.map.organ
	var a: Vector2 = b.pin_head(0,0)
	var z: Vector2 = b.rack_row(1).get_center()
	var r: Vector2 = b.rack_row(2).get_center()
	assert(B.rack(s)==Vector3i(1,0,0) and B.capacity(s)==3)
	var before := B.pressure(s,0)
	await t.capture("rack")
	t.click(a,true,false)
	assert(b.held==b.PIN)
	t.move_to(z)
	await t.capture("pin-preview")
	assert(B.capacity(s)==3)
	t.click(Vector2(750,446),false,false)
	assert(B.rack(s)==Vector3i(1,0,0))
	t.pull(a,z)
	assert(B.capacity(s)==4 and is_equal_approx(B.pressure(s,0)*.89,before))
	if OS.get_environment("NORTH_SAVE_TEST")=="1":
		assert(s.save_game()==OK)
		var copy = s.get_script().new()
		copy.restore(0.)
		assert(B.rack(copy)==Vector3i(0,1,0))
	var trial = s.simulation_copy()
	var o: Dictionary = trial.fleet.organ
	o.stage = 15
	for stops in 4:
		for returns in 4:
			if stops+returns>5: continue
			for source in 3:
				for dest in 3:
					o.links = stops
					o.returns = returns
					var expected := Vector3i(5-stops-returns,stops,returns)
					var allowed := source!=dest and expected[source]>0 and (dest==0 or expected[dest]<3)
					assert(B.move_pin(trial,source,dest)==allowed)
					if allowed:
						expected[source] -= 1
						expected[dest] += 1
					assert(B.rack(trial)==expected)
	var queued = s.simulation_copy()
	for i in 4: assert(B.queue(queued,i,1))
	assert(not B.move_pin(queued,1,0) and not B.move_pin(queued,1,2) and B.capacity(queued)==4)
	assert(B.queue(queued,0,-1) and B.move_pin(queued,1,2))
	t.click(b.pin_head(1,0),true,false)
	t.move_to(r)
	await t.capture("pin-return")
	t.click(r,false,false)
	assert(B.rack(s)==Vector3i(0,0,1))
	# One return covers a pair but cannot feed both missing ranks of a triad.
	var pair = s.simulation_copy()
	var stop := source(pair,true)
	var cache := {}
	assert(B.route(pair,stop,0))
	assert(B.suggest(pair,1,cache).automatic)
	pair.couplings[4] = 0
	assert(not B.suggest(pair,1,cache))
	pair.couplings[4] = s.couplings[4]
	assert(B.route(pair,stop,-1))
	assert(B.suggest(pair,1,cache).has("stop"))
	pair.fleet.organ.stage = 9
	assert(B.route(pair,stop,0))
	assert(B.suggest(pair,2,cache).has("stop"))
	t.pull(b.pin_head(2,0),a)
	assert(B.rack(s)==Vector3i(1,0,0) and before==B.pressure(s,0))

var recalls := 0
var triples := 0

func play_key(t,n: int) -> int:
	var b = t.map.organ
	var g = t.game
	var s = g.state
	var o: Dictionary = s.fleet.organ
	t.key(KEY_V)
	t.settle()
	assert(b.side and B.count(s)==n)
	var i := B.best_chord(s)
	if n==1: i = 0
	assert(i in range(n))
	var p: Vector2 = b.key(g,i)
	for key in 18:
		assert(b.chord_at(g,b.key(g,key))==key)
		for other in key:
			assert(b.key(g,key).distance_to(b.key(g,other))>28.)
	var refs := B.references(s,i)
	var flow: Array = o.flow.duplicate()
	var routes: Array = o.to.duplicate()
	var pressure: float = o.load
	var air := []
	var relief := 0.
	for j in 3:
		air.append(B.remaining(s,j))
		if refs.has(j):
			assert(B.NOTES[i][j]==B.NOTES[n][j] and B.SCORE[i][j])
			relief += .18*B.pressure(s,j)*(flow[j]+B.extra(o,j))
	var stop: float = s.fleet.hive.stop
	var angle: float = s.Honey.travel(s)
	if not recalls:
		var old: Array = b.played.duplicate()
		t.pull(p,b.key(g,n))
		assert(b.played==old and o.load==pressure and b.side)
	t.click(p,true,false)
	assert(b.held==i)
	if refs.size()==3 and not triples: await t.capture("recall-three")
	t.click(p,false,false)
	b.sync(t.map,s)
	assert(b.side and b.recalled==i and b.echo_left>0.)
	assert(is_equal_approx(o.load,pressure-relief) and flow==o.flow and routes==o.to)
	assert(angle==s.Honey.travel(s) and stop==s.fleet.hive.stop)
	for j in 3:
		assert(air[j]==B.remaining(s,j))
		if B.SCORE[i][j]:
			assert(b.played[j]==i and b.ringing[j]>0.)
			assert(b.glows[b.chords.find(i,j*14)].visible)
		if refs.has(j): assert(B.tuned(s,j) and not B.voice(s,j,i))
	assert(B.references(s,i).is_empty())
	if n==1: await t.capture("first-key")
	if refs.size()==3:
		if not triples:
			await t.capture("recall-tuned")
			continuity(s)
		triples += 1
	if refs: recalls += 1
	t.key(KEY_V)
	t.settle()
	assert(not b.side)
	return refs.size()

func check_arrangements(s):
	var stop = s.simulation_copy()
	stop.couplings[4] = 0
	assert(not B.play_arrangement(stop,0,0) and not B.active(stop))
	assert(not B.play_arrangement(s,1,0) and not B.play_arrangement(s,0,2))
	var elapsed := []
	for row in 3:
		for lead in 2:
			var start := Time.get_ticks_usec()
			var setup := B.arrange(s,row,lead,0)
			var cost := Time.get_ticks_usec()-start
			assert(setup.pumps==[2,4,1][row] and setup.to[12]==lead)
			assert(setup.to[1]<0 and is_finite(setup.seconds))
			if lead==0: elapsed.append(setup.seconds)
			var trial = s.simulation_copy()
			if row: assert(B.move_pin(trial,0,row))
			assert(B.play_arrangement(trial,row,lead))
			assert(not B.play_arrangement(trial,row,lead))
			assert(trial.fleet.organ.to==setup.to and is_equal_approx(trial.fleet.organ.load,setup.load))
			for j in 3: assert(is_equal_approx(setup.flow[j],trial.fleet.organ.flow[j]))
			var live := 0.
			while B.count(trial)==3 and live<90.:
				trial.advance(.1)
				live += .1
			assert(absf(live-setup.seconds)<.11 and trial.fleet.organ.rest==setup.rest)
			print("Arrangement | row %d | lead %d | %d pumps | %.2f Nm | %.2fs | %.1fs live | %d us"%[row,lead,setup.pumps,setup.load,setup.seconds,live,cost])
	assert(elapsed[1]<elapsed[0] and elapsed[0]<elapsed[2])
	assert(B.spare(s)==1 and not B.active(s))

# Start with Bass playing and Reed reserved by the final Gale lifts.
func first_pin(t):
	var s = t.game.state
	var b = t.map.organ
	var o: Dictionary = s.fleet.organ
	var start: float = t.elapsed
	assert(o.stage==0 and o.to[12]==0 and o.next[15]==1)
	t.key(KEY_F1)
	await t.capture("tower-controls")
	t.check_controls("Windglass Hall")
	t.key(KEY_ESCAPE)
	assert(not B.upcoming(s,1) and not B.upcoming(s,2))
	for n in 3:
		assert(o.stage==n and B.active(s) and not B.pins(s))
		if n==1:
			await t.capture("idle-wheel")
			assert(B.upcoming(s,2) and not B.direct(s,12,2) and not B.direct(s,15,2))
			assert("Next Flute" in t.game.survey.goal(s,15,-1)[0])
			var src: Vector2 = b.key(t.game,1)
			var flute: Vector2 = b.target(t.game,2)
			assert(B.direct(s,1,2))
			t.wait_for_drive(t.decision)
			t.click(src,true,false)
			t.move_to(flute)
			t.wait_for_drive(.25)
			assert(b.heard and b.played[2]==2 and o.next[1]==-1)
			await t.capture("queue-flute")
			t.move_to(Vector2(35,175))
			t.click(Vector2(35,175),false,false)
			assert(o.next[1]==-1)
			var angle: float = s.Honey.travel(s)
			var load: float = o.load
			t.pull(src,flute)
			assert(o.next[1]==2 and not B.upcoming(s,2))
			t.pull(src,src)
			assert(o.next[1]==-1 and B.upcoming(s,2))
			t.pull(src,flute)
			assert(o.next[1]==2 and o.to[1]==-1 and o.to[15]==1 and o.load==load and s.Honey.travel(s)==angle)
			continuity(s,2)
			await t.capture("flute-ready")
		if n==2:
			assert(o.to[1]==2 and B.connected(s)==1)
			var travel: float = (s.fleet.hive.stop-s.fleet.hive.start)/TAU
			assert(is_equal_approx(travel,B.SCORE[n][n]/o.rates[1]))
			assert(B.upcoming(s,0) and B.upcoming(s,1))
			var pair = s.simulation_copy()
			for j in 2:
				assert(B.direct(pair,j+2,j) and B.queue(pair,j+2,j))
				assert(not B.direct(pair,4,j))
			pair.advance_offline(600.)
			assert(B.count(pair)==4 and not B.active(pair))
		for step in 600:
			if B.audible(s,n): break
			t.wait_for_drive(.25)
		assert(B.audible(s,n))
		t.wait_for_drive(t.decision)
		var before: float = o.load
		var wheel: Vector2 = b.target(t.game,n)
		t.pull(wheel,wheel)
		assert(B.tuned(s,n) and is_equal_approx(o.load,before*.82))
		if n==2: await t.capture("flute-tuned")
		for step in 600:
			if o.stage!=n: break
			t.wait_for_drive(.25)
		assert(o.stage==n+1)
		check(t)
	assert(B.pins(s)==1 and B.spare(s)==1 and B.capacity(s)==3)
	assert(not B.active(s))
	check_arrangements(s)
	await t.capture("pin-earned")
	var earned: float = t.elapsed-start
	t.wait_for_drive(t.decision)
	var pin: Vector2 = b.pin_head(0,0)
	t.click(pin,true,false)
	assert(b.arrangement.row==0 and b.arrangement.pumps==2)
	for row in [1,2]:
		t.move_to(b.rack_row(row).get_center())
		t.wait_for_drive(.25)
		assert(b.arrangement.row==row and B.spare(s)==1 and not B.active(s))
		await t.capture("pin-row%d"%row)
	t.click(b.rack_row(2).get_center(),false,false)
	assert(B.rack(s)==Vector3i(0,0,1))
	await t.capture("pin-chosen")
	var pick := B.suggest(s,0)
	assert(pick.has("stop"))
	t.wait_for_drive(t.decision)
	var wheel: Vector2 = b.target(t.game,0)
	var handle: Vector2 = b.pin_head(2,0)
	t.pull(handle,b.target(t.game,2))
	assert(not B.active(s))
	t.click(handle,true,false)
	t.move_to(wheel)
	t.wait_for_drive(.3)
	assert(b.arrangement.pumps==1 and b.arrangement.lead==0)
	var setup: Dictionary = b.arrangement.duplicate(true)
	await t.capture("pin-wheel")
	t.click(wheel,false,false)
	assert(B.connected(s)==1 and B.suggest(s,1).get("automatic",false))
	assert(o.to==setup.to and is_equal_approx(o.load,setup.load))
	assert(absf(s.chord_forecast().finish-setup.seconds)<.1)
	await t.capture("first-return")
	var run = s.simulation_copy()
	run.advance_offline(400.)
	assert(B.count(run)==4 and run.fleet.organ.swaps==1)
	print("PASS: first Windglass pin | %.2f seconds from landing"%earned)

func arrange(t,n: int):
	var s = t.game.state
	var b = t.map.organ
	if n==6 or n==9:
		t.wait_for_drive(t.decision)
		var row := 1 if n==6 else 2
		t.pull(b.pin_head(0,0),b.rack_row(row).get_center())
		assert(B.rack(s)[row]==1)
	var row := 0 if n<6 else (1 if n<9 else (n-9)%3)
	var lead := B.waiting(s)
	var start: Vector2 = b.pin_head(row,0)
	var end: Vector2 = b.target(t.game,lead)
	t.wait_for_drive(t.decision)
	t.click(start,true,false)
	t.move_to(end)
	t.wait_for_drive(.45)
	assert(b.held==b.PIN+row and b.arrangement.lead==lead)
	var setup: Dictionary = b.arrangement.duplicate(true)
	print("Arrange ",n," | ",row," | ",lead," | ",setup.seconds)
	assert(is_finite(setup.seconds))
	if n in [3,6,9,10,11]: await t.capture("layout%d"%n)
	t.click(end,false,false)
	assert(B.active(s) and B.connected(s)==setup.pumps and s.fleet.organ.to==setup.to)
	assert(is_equal_approx(s.fleet.organ.load,setup.load))
	assert(absf(s.chord_forecast().finish-setup.seconds)<.1)
	if n in [3,6,11]:
		continuity(s)
		await t.capture("pattern%d"%n)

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
	assert(not B.route(s,0,1) and not B.move_pin(s,0,1))
	await t.capture("windglass")
	await audition(t)
	if "--audition-audio" in OS.get_cmdline_user_args(): return
	t.key(KEY_F1)
	await t.capture("organ-help")
	t.check_controls("Windglass Hall")
	t.key(KEY_ESCAPE)
	var refits := 0
	var lighter_swaps := 0
	var swapping := "--refit" in OS.get_cmdline_user_args()
	var keys := "--organ-keys" in OS.get_cmdline_user_args()
	var automatic := "--organ-returns" in OS.get_cmdline_user_args()
	var passive := automatic and "--no-cranks" in OS.get_cmdline_user_args()
	var presets := "--arrange" in OS.get_cmdline_user_args()
	var suggested := presets or automatic or "--organ-stops" in OS.get_cmdline_user_args()
	var covered := 0
	var guided := not fast and ("--organ-guide" in OS.get_cmdline_user_args() or suggested)
	var assists := 0
	var boost := not fast and "--bellows" in OS.get_cmdline_user_args()
	var solo := "--tune-only" in OS.get_cmdline_user_args()
	var combined := "--tune-cranks" in OS.get_cmdline_user_args()
	var paired := 0
	var skipped := 0
	var voice := solo or combined or guided or boost and "--voice-bellows" in OS.get_cmdline_user_args()
	var moves := 0
	var tuned := 0
	var early := 0
	var delayed := -1
	var harmony := "--harmony" in OS.get_cmdline_user_args()
	var echo := "--echo-pipes" in OS.get_cmdline_user_args()
	for n in 18:
		assert(B.count(s)==n)
		if keys and n==1: await play_key(t,n)
		var staged := false
		var used := 0
		if guided and n==3: await refit(t)
		if presets and n>=3: await arrange(t,n)
		if automatic and n in [3,6]:
			t.pull(b.pin_head(0,0),b.rack_row(2).get_center())
			assert(B.rack(s).z==n/3)
		if fast and n in [3,6,9,12]:
			t.wait_for_drive(t.decision)
			var p: Vector2 = b.pin_head(0,0)
			var before := B.spare(s)
			t.pull(p,b.rack_row(2 if n in [3,9] else 1).get_center())
			assert(B.spare(s)==before-1)
		for k in 600:
			if B.count(s)>n: break
			if guided and n==2 and k==0: await t.capture("pin")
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
			var returning := false
			if (automatic or presets) and j>=0:
				var advice := B.suggest(s,j,b.stop_cache)
				if advice.get("automatic",false):
					returning = true
					if covered<=n:
						assert(game.survey.goal(s,15,-1)==[advice.action,advice.effect])
						var trial = s.simulation_copy()
						trial.advance_offline(600.)
						assert(B.count(trial)==n+1)
						if n in [3,9]: await t.capture("automatic%d"%n)
						covered = n+1
					j = -1
			if j>=0 and B.connected(s)<B.capacity(s):
				var i := source(s,fast)
				if suggested:
					var pick := B.suggest(s,j,b.stop_cache)
					assert(pick and pick==B.suggest(s,j))
					assert(game.survey.goal(s,15,-1)==[pick.action,pick.effect])
					var previous := lighter
					check_suggestion(s,pick)
					if previous==0 and lighter>0: await t.capture("less-load")
					i = pick.stop
					if n in [3,11] and not B.connected(s): await t.capture("suggest%d"%n)
				pull(t,i,j)
				moves += 1
				if n==0 and moves==1:
					t.wait_for_drive(.42)
					pull(t,i,-1)
					var air := B.remaining(s,j)
					t.wait_for_drive(1.3)
					assert(not B.active(s) and B.remaining(s,j)==air)
					pull(t,i,j)
					await inspect(t)
				if n==4 and B.connected(s)==1:
					var dest := 2 if j==1 else 1
					t.wait_for_drive(.3)
					pull(t,i,dest)
					t.wait_for_drive(.4)
					pull(t,i,j)
				assert(not B.move_pin(s,0,1))
				t.wait_for_drive(t.decision+.4)
				check(t)
				if not fast and n==11 and B.connected(s)==3:
					await t.capture("chord")
					crossfeed(s)
					continuity(s)
				continue
			assert(B.active(s))
			if swapping:
				var pick := B.refit(s,b.refit_cache)
				if pick:
					var before = s.chord_forecast()
					var load_before: float = o.load
					var a: Vector2 = b.key(game,pick.old)
					var z: Vector2 = b.key(game,pick.spare)
					if pick.change<0: lighter_swaps += 1
					if refits==0 or lighter_swaps==1 and pick.change<0: await t.capture("relief")
					t.click(a,true,false)
					t.move_to(z)
					b.listen(game,0.)
					assert(b.after_drop!=null and b.after_drop.finish+4.99<before.finish)
					if refits==0: await t.capture("relieved")
					t.click(z,false,false)
					assert(o.to[pick.old]<0 and o.to[pick.spare]==pick.rank)
					assert(is_equal_approx(o.load,load_before+pick.change))
					refits += 1
					t.wait_for_drive(t.decision)
					continue
			if harmony or keys:
				var seated := false
				for rank in 3:
					if B.can_seat(s,rank):
						if keys and not seats:
							t.key(KEY_V)
							t.settle()
							await t.capture("keyboard-seat")
							t.key(KEY_V)
							t.settle()
						await seat_valve(t,rank)
						t.wait_for_drive(t.decision-.25 if keys else .65)
						seated = true
						break
				if seated: continue
			if (guided and not passive) or (harmony and o.get("tuned",0)):
				var hint := B.suggest(s,B.waiting(s),b.stop_cache) if returning else B.guide(s)
				if not hint.has("crank"): hint = {}
				if hint:
					var i: int = hint.crank
					var rank: int = hint.rank
					assert(B.outlet(o,i)<0 and B.accepts(s,i,rank))
					var seconds := B.estimate(s,B.preview(s,i,rank).z,i,rank)
					assert(seconds>=5. and seconds+3.<B.estimate(s,s.Honey.forecast(s,s.Honey.gear(s)).z))
					assert(game.survey.goal(s,15,-1)==[hint.action,hint.effect])
					if n in [0,11] and used==0: await t.capture("guide%d"%n)
					if returning and n==11 and not used: await t.capture("return-crank")
					var drop: Vector2 = b.target(game,rank)
					t.click(b.valve(game,i),true,false)
					t.move_to(drop)
					if n==11 and used==0: await t.capture("estimate")
					used += 1
					t.wait_for_drive(.45)
					var left := B.remaining(s,rank)
					t.click(drop,false,false)
					assert(B.outlet(o,i)==rank and absf(B.remaining(s,rank)-left)<.000001)
					assists += 1
					t.wait_for_drive(t.decision)
					continue
			if keys and B.best_chord(s)>=0:
				tuned += await play_key(t,n)
				t.wait_for_drive(t.decision)
				continue
			if boost and used!=3:
				var before := used
				used = assist(t,used)
				if used!=before:
					if n==11: await t.capture("bellows")
					t.wait_for_drive(t.decision)
					continue
			if fast and n in [7,9,10,12,13,14,15,16] and not staged:
				await queue(t)
				staged = true
			if harmony:
				var played := await play_matches(t)
				if played:
					tuned += played
					t.wait_for_drive(1.)
					continue
			if fast or voice:
				if echo and n>=9 and "--match-all" not in OS.get_cmdline_user_args() and delayed<0:
					delayed = longest(s)
				for rank in 3:
					if echo and rank!=delayed and not B.audible(s,rank):
						var id := find_reference(t,rank)
						if id>=0:
							if not early:
								await t.capture("match")
								check_reference(t,id)
								game._process(0.)
								await t.capture("matched")
							else:
								var point: Vector2 = b.mouth(game,id)
								t.pull(point,point)
								assert(B.tuned(s,rank))
							tuned += 1
							early += 1
							if voice: t.wait_for_drive(t.decision-1.)
							break
					if not B.audible(s,rank): continue
					var left := B.remaining(s,rank)
					var old: float = o.load
					var stop: float = s.fleet.hive.stop
					var key: Vector2 = b.target(game,rank)
					if fast and n==17 and tuned==39: await t.capture("tune")
					var dest := key
					if combined:
						var best := INF
						for i in 2:
							if not b.spare_pump(s,i,rank): continue
							b.pump_times(s,i,rank,true)
							if b.pump_after.seconds+.1<minf(best,b.pump_before.seconds):
								dest = b.valve(game,i)
								best = b.pump_after.seconds
						if dest!=key: paired += 1
						else: skipped += 1
					t.pull(key,dest)
					if dest!=key:
						assert(B.extra(o,rank)>0)
					assert(B.tuned(s,rank) and not B.voice(s,rank))
					assert(is_equal_approx(left,B.remaining(s,rank)))
					if dest==key: assert(o.load<old and s.fleet.hive.stop==stop)
					assert(b.played[rank]==n)
					tuned += 1
					if fast and n==17 and tuned==40:
						continuity(s)
						await t.capture("voiced")
					if voice: t.wait_for_drive(t.decision-1.)
					break
			t.wait_for_drive(1.)
		delayed = -1
		assert(not o.has("tuned") and not o.has("harmony") and not o.has("seated"))
		assert(B.count(s)==n+1)
		if n==8:
			t.key(KEY_V)
			t.settle()
			await t.capture("pipes")
			t.key(KEY_V)
			t.settle()
		print("Chord ",n+1," | ",snappedf(t.elapsed-start,.01)," | ",o.swaps)
	assert(not B.route(s,1,0) and (o.swaps>0)==(fast or automatic or presets))
	for part in b.pipes: assert(is_equal_approx(part.scale.y,1.))
	await t.capture("keyboard")
	if echo:
		print("Reference tuning | ",early," early of ",tuned)
		assert(early>15)
		await instrument(t)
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
	var concert := "--record-keys" in OS.get_cmdline_user_args()
	if concert:
		s.muted = false
		for frame in 12: await t.process_frame
	for i in 18:
		var p: Vector2 = b.key(game,i)
		assert(Rect2(20,96,1240,597).has_point(p),str([i,p]))
		t.pull(p,p)
		assert(b.side and i in b.played)
		if concert:
			for frame in 24: await t.process_frame
	if concert:
		for frame in 60: await t.process_frame
		s.muted = true
	t.wait_for_drive(.1)
	assert(b.glows.filter(func(lamp): return lamp.visible).size()==3)
	await t.capture("playing-hall")
	if guided:
		var link: Vector2 = t.map.RIDGE_LINK.get_center()
		t.pull(link,Vector2(800,200))
		assert(b.side and b.inside)
		t.pull(link,link)
		assert(t.map.coast.inside)
	t.key(KEY_ESCAPE)
	t.settle()
	print("Tuned ",tuned," | Windglass seconds ",t.elapsed-start)
	if voice: assert(tuned>0)
	else: assert(tuned==(42 if fast else 0))
	if keys:
		print("Keyboard | ",recalls," matching chords | ",triples," triples | ",tuned," tuned | ",seats," valves")
		assert(recalls>=10 and triples==2 and tuned==42 and seats>=10)
		assert(t.gaps.all(func(gap): return gap[0]<30.))
		print("PASS: earned keyboard")
	elif presets:
		assert(moves==3 and o.swaps==9 and tuned==42)
		assert(t.elapsed-start<900. and t.gaps.all(func(gap):return gap[0]<30.))
		print("PASS: pin arrangements | ",moves," manual | ",o.swaps," returns")
	elif automatic:
		print("Automatic route | ",moves," assignments | ",o.swaps," returns | ",tuned," tuned | ",assists," assists")
		assert(covered==18 and moves==18 and o.swaps==24 and tuned==42)
		if passive:
			assert(assists==0 and t.elapsed-start<1250.)
		else:
			assert(assists>=30 and t.elapsed-start<1010. and t.gaps.all(func(gap):return gap[0]<30.))
	elif suggested:
		print("Stop suggestions | ",considered," candidates | ",lighter," below max flow | ",assists," cranks")
		assert(considered>500 and lighter>0 and moves==42 and tuned==42 and assists>0)
		assert(t.elapsed-start<800. and t.gaps.all(func(gap):return gap[0]<30.))
	elif guided:
		print("Crank hints followed ",assists)
		assert(assists>=18 and t.elapsed-start<950. and t.gaps.all(func(gap):return gap[0]<60.))
	elif swapping:
		print("Refits ",refits," | lower torque ",lighter_swaps)
		assert(refits>=15 and t.elapsed-start<1100. and t.gaps.all(func(gap): return gap[0]<80.))
	elif solo:
		assert(tuned>0 and not paired)
	elif combined:
		assert(t.gaps.all(func(gap):return gap[0]<60.))
		print("Windglass wheel gestures | ",paired," cranks | ",skipped," tune only")
		assert(paired>0 and skipped>0 and t.elapsed-start<1100.)
	elif boost: assert(t.elapsed-start<1310.)
	elif harmony:
		print("Harmonies ",phrases," | trios ",trios," | crank hints ",assists," | valves ",seats)
		assert(seats>10)
		assert(phrases>=6 and trios>=3 and t.elapsed-start<800.)
	elif echo: assert(t.elapsed-start<800.)
	else: assert(absf(t.elapsed-start-(775.12 if fast else 1310.92))<28.)
	print("Stop forecasts | ",forecasts," complete and ",partial," partial chords")
	assert(forecasts>0 and partial>0)
	print("PASS: Windglass Hall | %.2f seconds | %.2f cumulative | %d routes | %d returns"%[t.elapsed-start,t.crown+t.elapsed,moves,o.swaps])
