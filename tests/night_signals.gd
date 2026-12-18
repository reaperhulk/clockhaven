extends RefCounted
const S = preload("res://night_signals.gd")

func play(t):
	var g = t.game
	var s = g.state
	var w = t.map.sunline.line.parade.watch
	var f = w.signals
	var start: float = t.elapsed
	assert(w.inside and not S.count(s))
	await t.capture("signals")
	for row in 8:
		while S.next(s,row)>=0:
			var i := S.next(s,row)
			var n := S.count(s)
			var a: Vector2 = f.screen(w,g,i+n%2)
			var b: Vector2 = f.screen(w,g,i+1-n%2)
			var reward: int = s.Beacons.reward(s)
			t.wait_for_drive(t.decision)
			t.pull(a,b)
			assert(S.active(s),str([row,i,a,b,f.held]))
			assert(not S.begin(s,row,0) and not s.Parade.begin(s,1))
			t.settle()
			var d: Dictionary = s.fleet.beacons.relay
			assert(d.side==n%2 and d.id==i)
			var total: int = d.total
			assert(not S.pick(s,1,0) and not S.pick(s,2,1))
			assert(not S.pick(s,1,3))
			var gain := 0
			for k in range(1,total):
				t.wait_for_drive(t.decision)
				if n==0 and k==1:
					var paused = s.simulation_copy()
					paused.couplings[4] = 0
					paused.advance_offline(100.)
					assert(is_equal_approx(S.progress(paused),S.progress(s)))
					for tick in 75:
						if d.color<0: break
						t.wait_for_drive(.5)
					assert(d.color==-1 and d.load==0.)
					await t.capture("signals-held")
					t.key(KEY_9)
					assert(g.survey.opened)
					t.key(KEY_R)
					g.survey.pointer = Vector2.ZERO
					await t.capture("signals-survey")
					t.key(KEY_ENTER)
					t.settle()
					assert(w.inside and not g.survey.opened and d.color==-1)
				if d.color>=0:
					var src := S.sender(d,k-1)
					var dst := S.sender(d,k)
					var turns: float = (s.Honey.travel(s)-d.start)*s.Beacons.ratio(s,src)/TAU
					var position: Vector3 = f.tip(w,src).lerp(f.tip(w,dst),turns/2.)
					assert(position.distance_to(f.runner.position)<.0001)
					if turns>.02:
						assert(f.trail.visible)
						assert((f.trail.transform*Vector3(.5,0,0)).distance_to(position)<.0001)
				var send := S.sender(d,k)
				var point: Vector2 = f.screen(w,g,send)
				assert(Rect2(180,245,920,270).has_point(point),str([n,k,point]))
				var color := 2 if S.lens(s,send)==2 else 1
				if not S.allowed(d,k,color): color = 3-color
				if d.color>=0: gain += 10
				gain += S.points(s,d,k,color)
				t.pull(f.tray(color).get_center(),point)
				assert(d.queued==color or (d.step==k and d.color==color),str([n,k,color,d]))
				if n==1 and k==1:
					assert(d.queued==color)
					assert(S.pick(s,k,3-color) and S.pick(s,k,color))
					var a1 = s.simulation_copy()
					var b1 = s.simulation_copy()
					if OS.get_environment("NORTH_SAVE_TEST")=="1":
						assert(s.save_game()==OK)
						a1.restore(0.)
					a1.advance_offline(90.)
					for x in 180: b1.advance(.5)
					assert(a1.fleet.beacons.relay.step==2 and a1.fleet.beacons.relay.color==-1)
					assert(a1.fleet.beacons.relay.gain==b1.fleet.beacons.relay.gain)
				if n in [1,14] and k==2: await t.capture("signals-queue%d"%n)
				for j in 150:
					if d.step>=k: break
					t.wait_for_drive(.5)
				assert(d.step==k and d.color==color,str([n,k,d]))
				if n==2 and k==total-1:
					t.wait_for_drive(2.)
					await t.capture("signals-final")
			for j in 150:
				if not S.active(s): break
				t.wait_for_drive(.5)
			t.settle()
			assert(S.count(s)==n+1 and d.sent==d.amber and s.Beacons.reward(s)==reward+gain)
	assert(S.count(s)==25 and not S.active(s))
	assert(f.rays[0].multimesh.visible_instance_count+f.rays[1].multimesh.visible_instance_count==25)
	await t.capture("signals-complete")
	print("PASS: Night Signals | %.2f seconds | %.2f cumulative"%[t.elapsed-start,t.elapsed+t.crown])
