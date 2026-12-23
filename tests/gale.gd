extends RefCounted
const W = preload("res://wind.gd")
var train := preload("res://tests/silk.gd").new()

# Test the swept tip envelopes even for combinations that cannot be engaged.
# A player may fit an invalid draft next to any working gearbox.
func clearance(b):
	var gears := []
	# Clear the top of the gear boss and the underside of the stowed sail.
	assert(b.DRUM_BASE>.15*(1.21+.35/2))
	assert(b.DRUM_TOP<.36+.19-.095*.08)
	assert(b.STEP_RADIUS*2.+.032<3.6-2.5)
	for i in W.SIZE:
		gears.append([b.shaft(i,0),1.7,-1])
		for j in W.PLAN[i][0]:
			for k in 2:
				var axis: Vector3 = b.shaft(i,j+k)+Vector3.UP*b.height(i,j)
				var id: int = i*3+j
				for other in gears:
					if other[2]==id or absf(axis.y-other[0].y)>.42: continue
					assert(axis.distance_to(other[0])>2.5+other[1],str([axis,other]))
				gears.append([axis,2.5,id])

func mesh(t):
	var b = t.map.gale
	var prev = t.map.ice.yard.gears[1]
	for gear in b.spine:
		train.mesh(prev,gear,32,32)
		prev = gear
	for row in b.rows:
		for j in row.path.size():
			var teeth: int = W.TEETH[row.path[j]]
			train.mesh(row.pairs[j][0],row.pairs[j][1],teeth,72-teeth)

func sample(t,seconds := .08):
	var s = t.game.state
	var b = t.map.gale
	var angle: float = s.Honey.travel(s)
	var last := []
	for gear in b.spine: last.append(gear.rotation.y)
	for row in b.rows:
		for pair in row.pairs:
			for part in pair: last.append(part.rotation.y)
		last.append(row.sail.rotation.y)
	t.wait_for_drive(seconds)
	var travel: float = s.Honey.travel(s)-angle
	for j in b.spine.size():
		var a: float = last.pop_front()-b.side(j)*travel
		assert(absf(angle_difference(a,b.spine[j].rotation.y))<.00002,str([j,a,b.spine[j].rotation.y,travel]))
	for i in W.SIZE:
		var row: Dictionary = b.rows[i]
		var step: float = -b.side(i)*travel if i<W.count(s)+int(W.active(s)) else 0.
		for j in row.pairs.size():
			var pair: Array = row.pairs[j]
			assert(absf(angle_difference(last.pop_front()+step,pair[0].rotation.y))<.00002)
			step *= -W.step(row.path[j])
			assert(absf(angle_difference(last.pop_front()+step,pair[1].rotation.y))<.00002)
		assert(absf(angle_difference(last.pop_front()+step,row.sail.rotation.y))<.00002)
	mesh(t)

# Optional real-time inspection. Keep simulation and camera stepping separate
# so the software renderer can run below the recorded rate.
func film(t,folder: String):
	var game = t.game
	var b = t.map.gale
	DirAccess.make_dir_recursive_absolute(folder)
	var old := Vector3(game.yaw,game.pitch,game.zoom)
	var focus: Vector3 = game.focus
	game.hud.hide()
	for i in 240:
		sample(t,1./30.)
		var u := smoothstep(0.,239.,i)
		game.yaw = lerpf(.36,-.31,u)
		game.pitch = lerpf(.56,.43,u)
		game.zoom = lerpf(12.6,33.,u)
		game.focus = b.root.global_position+Vector3(lerpf(6.3,0.,u),4.,lerpf(-47.,-34.,u))
		game.update_camera()
		await RenderingServer.frame_post_draw
		var image: Image = t.root.get_texture().get_image()
		assert(image.save_jpg(folder.path_join("%03d.jpg"%i),.965)==OK)
		if i%60==0: print("Frame ",i," | calls ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)," | primitives ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	game.focus = focus
	game.yaw = old.x
	game.pitch = old.y
	game.zoom = old.z
	game.hud.show()
	game.update_camera()

func offline(s):
	var a = s.simulation_copy()
	var b = s.simulation_copy()
	var start: float = s.Honey.travel(s)
	a.couplings[4] = 0
	a.advance_offline(200.)
	assert(a.Honey.travel(a)==start)
	a = s.simulation_copy()
	if OS.get_environment("NORTH_SAVE_TEST")=="1":
		assert(s.save_game()==OK)
		a = s.get_script().new()
		a.restore(0.)
		var saved: Dictionary = a.fleet.wind
		var live: Dictionary = s.fleet.wind
		assert(saved.get("stops",[])==live.get("stops",[]))
		assert(saved.get("sails",[])==live.get("sails",[]))
		assert(saved.orders==live.orders and saved.draft==live.draft and saved.trim==live.trim)
		assert(saved.built.size()==live.built.size() and absf(saved.drag-live.drag)<1e-12)
		for i in live.built.size():
			assert(saved.built[i].path==live.built[i].path)
			var delta: float = absf(saved.built[i].start-live.built[i].start)
			if delta>0: print("Saved rotor ",i," | phase delta ",String.num(delta,16))
			assert(delta<1e-9)
		assert(absf(W.progress(a)-W.progress(s))<1e-9)
		assert(W.high(a)==W.high(s) and absf(W.origin(a)-W.origin(s))<1e-9)
		assert(W.automatic(a)==W.automatic(s) and W.rigged(a)==W.rigged(s))
	a.advance_offline(400.)
	for j in 1600: b.advance(.25)
	assert(not W.active(a) and W.count(a)==W.count(b))
	assert(is_equal_approx(a.brass,b.brass) and is_equal_approx(a.Honey.travel(a),b.Honey.travel(b)))
	a.rewind()
	assert(not W.count(a) and not W.open(a))

var origins := {}
var stalls := 0

func manual_shifts(s):
	for slot in [1,2]:
		for k in 3:
			var m = s.simulation_copy()
			m.governor = false
			m.fleet.hive.shift = false
			m.couplings[4] = slot
			m.Honey.shift(m,k)
			var normal: Vector3 = m.Honey.forecast(m,k)
			var high := W.preview(m)
			var id := W.count(m)
			if W.unlocked(m) and normal.z>0 and high.z<=0:
				var safe = m.simulation_copy()
				assert(W.toggle_cam(safe) and not W.high(safe) and not is_finite(W.trip(safe)))
				assert(W.progress(safe)==W.progress(m))
			assert(W.shift(m,id,true))
			assert(high.is_equal_approx(m.Honey.forecast(m,k)))
			if normal.z<=0. or high.z>0.: continue
			var u := W.progress(m)
			var coast = m.simulation_copy()
			coast.advance_offline(5.)
			assert(coast.speed<1e-8 and W.progress(coast)>=u)
			m.speed = 0. # Check breakaway torque without stored rotor momentum.
			m.advance_offline(3.)
			assert(absf(W.progress(m)-u)<1e-8)
			assert(W.shift(m,id,false))
			if W.unlocked(m):
				assert(W.toggle_cam(m) and not is_finite(W.trip(m)))
			m.advance_offline(1.)
			assert(W.progress(m)>u)
			stalls += 1

func shift_hoist(t):
	var game = t.game
	var b = t.map.gale
	var s = game.state
	var w: Dictionary = s.fleet.wind
	manual_shifts(s)
	var id := W.count(s)
	var src: Vector2 = b.vane(game,id)
	var current: Vector3 = s.Honey.forecast(s,s.Honey.gear(s))
	var forecast := W.preview(s)
	if forecast.z*2.<=current.z: return
	var u := W.progress(s)
	var angle: float = s.Honey.travel(s)
	var origin := W.origin(s)
	var load := W.work(s)
	var phase: float = b.rows[id].sail.rotation.y
	origins[id] = origin
	assert(not W.shift(s,id+1,true))
	if origins.size()==1:
		t.pull(src,src+Vector2.RIGHT*70.)
		assert(not W.high(s))
	if id==9: await t.capture("hoist")
	t.pull(src,src+Vector2.UP*82.)
	assert(W.high(s) and not W.shift(s,id,true))
	t.wait_for_drive(0.)
	assert(absf(u-W.progress(s))<1e-9 and W.origin(s)==origin)
	assert(is_equal_approx(W.work(s),2.*load) and s.Honey.travel(s)==angle)
	assert(absf(angle_difference(phase,b.rows[id].sail.rotation.y))<.00001)
	assert(forecast.is_equal_approx(s.Honey.forecast(s,s.Honey.gear(s))))
	assert(is_equal_approx(b.band.scale.x,2.))
	if DisplayServer.get_name()!="headless":
		assert(b.drums.get_instance_transform(id).basis.is_equal_approx(Basis(Vector3.UP,phase)))
	if id==9: await t.capture("hoist-fast")
	if origins.size()==1:
		t.pull(src,src+Vector2.DOWN*80.)
		assert(not W.high(s) and absf(u-W.progress(s))<1e-9)
		t.pull(src,src+Vector2.UP*82.)
		assert(W.high(s))
		offline(s)
	sample(t)
	assert(absf(W.progress(s)-u-2.*(s.Honey.travel(s)-angle)*W.ratio(w.orders[0])/(TAU*(5.+id/4)))<1e-8)

# Check the full edit graph, including incomplete and unsafe drafts.
# If each hint reaches a safe train and no legal move can cut more than
# one step off that distance, every suggested route is shortest.
func check_repairs(s):
	var trial = s.simulation_copy()
	var w: Dictionary = trial.fleet.wind
	var checked := 0
	for i in W.SIZE:
		w.built.resize(i)
		var distance := {}
		var moves := {}
		var drafts := [[]]
		var head := 0
		while head<drafts.size():
			var path: Array = drafts[head]
			head += 1
			w.draft = path
			var edges := []
			for j in mini(path.size()+1,W.PLAN[i][0]):
				for k in W.TEETH.size():
					var next := W.trial(trial,j,k)
					edges.append(next)
					if j==path.size(): drafts.append(next)
				for source in j:
					edges.append(W.trial(trial,j,path[source],source))
			moves[path] = edges
			var steps := 0
			while W.fault(i,w.draft):
				var m := W.repair(i,w.draft)
				assert(steps<3 and W.fit(trial,m.x,m.y,m.z),str([i,w.draft,m]))
				steps += 1
			assert(W.repair(i,w.draft).x<0)
			distance[path] = steps
			checked += 1
		for path in drafts:
			for edge in moves[path]:
				assert(distance[path]<=1+distance[edge])
	print("Gale repairs | ",checked," drafts")

func flip_pair(t):
	var b = t.map.gale
	var s = t.game.state
	var w: Dictionary = s.fleet.wind
	var seat: Vector2 = b.point(t.game,0,0)
	t.pull(b.tray(4).get_center(),seat)
	assert(w.draft==[4] and not W.submit(s))
	t.pull(Vector2(1010,535),Vector2(1010,535))
	assert(b.hint==0 and b.swap_hint<0)
	t.wait_for_drive(.05)
	await t.capture("flip-hint")
	t.click(seat,true,false)
	t.wait_for_drive(.05)
	assert(w.draft==[4] and b.rows[0].path==[0] and b.reversing)
	mesh(t)
	await t.capture("flip-preview")
	# Leaving the slot then returning cancels instead of flipping.
	t.move_to(Vector2(90,290))
	t.move_to(seat)
	t.click(seat,false,false)
	assert(w.draft==[4])
	t.pull(seat,seat+Vector2(3,-2))
	t.wait_for_drive(.05)
	assert(w.draft==[0] and b.rows[0].path==[0] and b.hint<0)
	mesh(t)
	await t.capture("flip-ready")
	print("Gale flip | cancelled and seated")

func swap_pairs(t):
	var game = t.game
	var b = t.map.gale
	var s = game.state
	var w: Dictionary = s.fleet.wind
	var a: Vector2 = b.point(game,2,0)
	var z: Vector2 = b.point(game,2,1)
	var away := Vector2(260,234)
	t.pull(b.tray(0).get_center(),a)
	t.click(b.tray(4).get_center(),true,false)
	t.move_to(z)
	t.wait_for_drive(.05)
	assert(w.draft==[0,2] and b.rows[2].path==[0,4])
	assert(W.fault(2,b.preview)==1)
	mesh(t)
	await t.capture("test-fit")
	t.click(z,false,false)
	assert(w.draft==[0,4] and not W.submit(s))
	t.pull(Vector2(1010,535),Vector2(1010,535))
	assert(b.swap_hint==1 and b.hint==4)
	await t.capture("swap-hint")
	t.click(a,true,false)
	t.move_to(z)
	t.wait_for_drive(.05)
	assert(b.preview==[4,0] and b.rows[2].path==b.preview)
	assert(W.ratio(w.draft)==W.ratio(b.preview) and W.fault(2,b.preview)==0)
	assert(s.simulation_copy().fleet.wind.draft==[0,4])
	mesh(t)
	await t.capture("swap")
	t.move_to(away)
	t.wait_for_drive(.05)
	assert(b.rows[2].path==[0,4] and not b.preview)
	t.click(away,false,false)
	assert(w.draft==[0,4])
	t.pull(z,a)
	assert(w.draft==[4,0] and W.fault(2,w.draft)==0)
	t.wait_for_drive(.05)
	mesh(t)
	await t.capture("balanced")
	print("Gale pair swap | 1x rotor | 24 to 6 Nm | preview, cancel and commit")

func fit_cam(t,id: int):
	var s = t.game.state
	var b = t.map.gale
	var initial := W.progress(s)
	var button: Vector2 = b.cam_rect(t.game).get_center()
	var hub: Vector2 = b.vane(t.game,id)
	assert(W.unlocked(s) and b.wide and not W.automatic(s))
	t.pull(button,Vector2(640,644))
	assert(not W.automatic(s))
	t.pull(button,button)
	assert(W.automatic(s))
	t.pull(button,button)
	assert(not W.automatic(s))
	t.click(button,true,false)
	t.move_to(hub)
	await t.capture("cam-fit")
	t.click(hub,false,false)
	assert(W.automatic(s) and W.progress(s)==initial and not W.high(s))
	var auto = s.simulation_copy()
	var manual = s.simulation_copy()
	assert(W.toggle_cam(manual) and not W.automatic(manual))
	var steps := 0
	while not W.high(auto) and steps<2000:
		auto.advance_offline(.025)
		manual.advance(.025)
		steps += 1
	assert(W.high(auto) and W.count(auto)==id and W.progress(auto)>=W.SHIFT_AT)
	assert(W.progress(auto)<W.SHIFT_AT+.01)
	assert(W.shift(manual,id,true))
	assert(absf(W.progress(auto)-W.progress(manual))<.01)
	assert(absf(W.origin(auto)-W.origin(manual))<1e-9)
	assert(W.shift(auto,id,false) and not is_finite(W.trip(auto)))
	var position: float = auto.Honey.travel(auto)
	auto.advance_offline(1.)
	assert(auto.Honey.travel(auto)>position and not W.high(auto))
	await t.capture("cam-armed")
	offline(s)

func set_sail(t,id: int):
	var b = t.map.gale
	var s = t.game.state
	var w: Dictionary = s.fleet.wind
	assert(W.can_rig(s) and not b.ready(s) and "gold grip" in t.game.survey.goal(s,14,-1)[0])
	var wide := id==1
	if wide:
		t.key(KEY_V)
		t.settle()
	var hub: Vector2 = b.vane(t.game,id) if wide else b.WINCH
	var pull: Vector2 = b.direction(s)*(95. if wide else 38.)
	if id<2:
		t.pull(hub,hub-pull)
		assert(not W.rigged(s) and not w.trim)
		await t.capture("rig-ridge" if wide else "rig-start")
	var load := W.work(s)
	t.click(hub,true,false)
	t.move_to(hub+pull)
	t.wait_for_drive(.45)
	if id==0: await t.capture("rig-load")
	var at: float = s.Honey.travel(s)
	t.click(hub+pull,false,false)
	assert(W.rigged(s) and not w.trim and W.work(s)==load and s.Honey.travel(s)==at)
	assert(not W.rig(s,id,W.bearing(id)) and not W.can_shift(s))
	assert(is_equal_approx(W.trip(s),lerpf(s.fleet.hive.start,s.fleet.hive.stop,W.SAIL_AT)))
	if wide:
		t.key(KEY_V)
		t.settle()
	if id==0:
		await t.capture("rig-set")
		offline(s)
	if id==W.CAM_UNLOCK:
		var cam: Vector2 = b.cam_rect(t.game).get_center()
		t.pull(cam,cam)
		assert(W.automatic(s))
		offline(s)
	var last := W.progress(s)
	for step in 200:
		if w.trim: break
		assert(W.rigged(s) and W.work(s)==load)
		last = W.progress(s)
		t.wait_for_drive(.1)
	assert(w.trim and last<W.SAIL_AT and W.progress(s)>=W.SAIL_AT-1e-9)
	assert(not W.rigged(s) and is_equal_approx(W.work(s),load*.35))
	if id==0: await t.capture("rig-caught")

func feed(t,rank: int):
	var b = t.map.gale
	var s = t.game.state
	var w: Dictionary = s.fleet.wind
	var tower := W.count(s)-(2 if rank else 4)
	var pos: Vector2 = b.cap(t.game,tower)
	var dst: Vector2 = b.pipe_center(t.game,rank)
	var angle: float = s.fleet.hive.stop
	var load := W.work(s)
	assert(not s.Organ.open(s) and not s.Organ.active(s))
	assert(not W.prepare(s,W.count(s),rank))
	assert(not b.pipe_box(t.game).has_point(pos))
	if not rank:
		t.key(KEY_F1)
		await t.capture("feed-help")
		if t.output: t.check_controls("Gale Reach")
		t.key(KEY_ESCAPE)
		await t.capture("feed-start")
		t.pull(pos,b.pipe_center(t.game,1))
		assert(not w.has("stops"))
		t.pull(pos,Vector2(650,650))
		assert(not w.has("stops"))
	t.click(pos,true,false)
	assert(b.held==b.FEED)
	t.move_to(dst)
	t.wait_for_drive(.45)
	await t.capture("feed-reed" if rank else "feed-bass")
	t.click(dst,false,false)
	assert(w.stops[rank]==tower and t.map.organ.played[rank]==rank)
	assert(not W.prepare(s,tower,rank))
	assert(s.fleet.hive.stop==angle and W.work(s)==load and not s.Organ.active(s))
	if rank:
		assert(not W.prepare(s,-1,0))
		t.pull(dst,dst)
		assert(w.stops==[12])
		t.pull(pos,dst)
		assert(w.stops==[12,15])
		await t.capture("feed-ready")
		offline(s)
		var run = s.simulation_copy()
		run.advance_offline(400.)
		assert(run.Organ.count(run)==2 and not run.Organ.active(run))
	else:
		t.pull(dst,dst)
		assert(not w.has("stops"))
		var other := W.count(s)-2
		t.pull(b.cap(t.game,other),dst)
		assert(w.stops==[other])
		var solo = s.simulation_copy()
		solo.advance_offline(400.)
		assert(solo.Organ.count(solo)==1 and not solo.Organ.active(solo))
		t.pull(pos,dst)
		assert(w.stops==[12])

func play(t):
	var b = t.map.gale
	var game = t.game
	var s = game.state
	var fast: bool = t.decision==1.
	var halfway: bool = t.fieldwork
	var watched := false
	var pipes := "--pipes" in OS.get_cmdline_user_args()
	var early := pipes or "--rig" in OS.get_cmdline_user_args()
	var bench := early or "--winch" in OS.get_cmdline_user_args()
	var shifts := 0
	var trims := 0
	var assisted: bool = t.hands_on or "--hoist" in OS.get_cmdline_user_args()
	var use_cam: bool = fast and not assisted and not bench and "--manual-hoist" not in OS.get_cmdline_user_args()
	var start: float = t.elapsed
	assert(not W.unlocked(s) and not W.toggle_cam(s))
	if fast: t.key(KEY_Y)
	else:
		t.key(KEY_J)
		t.settle()
		if bench:
			t.key(KEY_V)
			t.settle()
			assert(t.map.ice.side)
			await t.capture("lock-link")
			var link: Vector2 = t.map.RIDGE_LINK.get_center()
			t.pull(link,Vector2(608,284))
			assert(t.map.ice.inside and t.map.ice.side)
			t.visit(link)
		else: t.visit(b.LINK.get_center())
	t.settle()
	t.wait_for_drive(1.8)
	assert(b.inside and W.open(s) and not W.submit(s))
	clearance(b)
	await t.capture("gale")
	t.key(KEY_F1)
	await t.capture("gale-help")
	if t.output: t.check_controls("Gale Reach")
	t.key(KEY_ESCAPE)
	var w: Dictionary = s.fleet.wind
	if bench:
		check_repairs(s)
		await flip_pair(t)
	for i in W.SIZE:
		var solutions := W.solutions(i,[])
		assert(solutions)
		var path: Array = solutions[0]
		for sol in solutions:
			if (W.ratio(sol)>W.ratio(path)) if fast else (W.ratio(sol)<W.ratio(path)): path = sol
		if i==2:
			assert(W.fault(i,[2,2])==1)
			for j in 2: t.pull(b.tray(2).get_center(),b.point(game,i,j))
			t.wait_for_drive(.12)
			assert(not W.submit(s) and w.draft==[2,2])
			await t.capture("overload")
			t.pull(Vector2(1010,535),Vector2(1010,535))
			assert(b.hint==3)
			if bench or assisted: await swap_pairs(t)
		for j in path.size():
			t.wait_for_drive(t.decision+.4)
			var p: Vector2 = b.point(game,i,j)
			assert(Rect2(45,246,682,366).has_point(p),str([i,j,p]))
			t.pull(b.tray(path[j]).get_center(),p)
			assert(w.draft[j]==path[j])
			t.wait_for_drive(.05)
			mesh(t)
		if i==13:
			await t.capture("train")
			if bench or assisted:
				var first: Vector2 = b.point(game,i,0)
				var last: Vector2 = b.point(game,i,2)
				var middle = b.rows[i].pairs[1][0]
				t.click(first,true,false)
				t.move_to(last)
				t.wait_for_drive(.05)
				assert(b.preview==[path[2],path[1],path[0]])
				assert(b.rows[i].pairs[1][0]==middle and w.draft==path)
				mesh(t)
				await t.capture("three-pair")
				t.click(first,false,false)
				t.wait_for_drive(.05)
				assert(w.draft==path and b.rows[i].path==path)
		t.wait_for_drive(t.decision)
		var pos: Vector2 = b.cap(game,i)
		assert(Rect2(45,239,692,395).has_point(pos),str([i,pos]))
		if early and i>W.CAM_UNLOCK:
			var arrow := Vector2.from_angle(W.bearing(i))*45.
			if i==7:
				t.pull(pos,pos-arrow)
				assert(W.next(s)==i and not w.has("sails") and w.draft==path)
				await t.capture("rig-rotor")
			t.click(pos,true,false)
			t.move_to(pos+arrow)
			t.wait_for_drive(.45)
			if i==7: await t.capture("rig-release")
			t.click(pos+arrow,false,false)
			assert(W.next(s)==i+1 and (i in w.get("sails",[]) or (W.count(s)==i and W.rigged(s))))
			t.settle()
			if i==7:
				assert(i in w.sails)
				await t.capture("rig-queue")
				offline(s)
				var bare = s.simulation_copy()
				assert(W.toggle_cam(bare) and not W.automatic(bare))
				for tick in 500:
					if W.count(bare)==i and bare.fleet.wind.trim: break
					bare.advance_offline(.1)
				assert(W.count(bare)==i and bare.fleet.wind.trim and not W.high(bare))
			if i==W.SIZE-1:
				assert(b.wide and b.watching==W.count(s))
				await t.capture("rig-follow")
			var seen := -1
			var age := 0.
			for step in 300:
				if not W.active(s) or (w.orders.size()<3 and i<W.SIZE-1): break
				t.wait_for_drive(.5)
				if i==W.SIZE-1 and W.active(s):
					assert(b.watching==W.count(s))
					if pipes:
						if W.count(s)!=seen:
							seen = W.count(s)
							age = 0.
							t.settle()
						age += .5
						if age==6. and seen>=16:
							await feed(t,seen-16)
					if W.count(s)==i and not W.high(s) and W.progress(s)>=.4 and W.progress(s)<.45 and not watched:
						watched = true
						await t.capture("rig-flight")
						t.settle()
						await t.capture("rig-last")
			assert(w.orders.size()<3)
			continue
		t.pull(pos,pos)
		assert(W.active(s) and W.next(s)==i+1,str([i,pos,w]))
		t.settle()
		if early:
			await set_sail(t,i)
			trims += 1
		elif bench and i==0:
			assert(W.progress(s)<.1)
			t.pull(b.WINCH,b.WINCH-Vector2.from_angle(W.bearing(0))*38.)
			assert(not b.wide and not w.trim)
			t.click(b.WINCH,true,false)
			assert(b.held==15)
			await t.capture("winch-hold")
			for tick in 40:
				if b.ready(s): break
				t.wait_for_drive(.25)
			assert(b.ready(s) and b.held==15)
			var dest: Vector2 = b.WINCH+b.direction(s)*38.
			t.move_to(dest)
			t.click(dest,false,false)
			assert(not b.wide and w.trim)
			trims += 1
		t.wait_for_drive(1.)
		sample(t)
		if i==4:
			offline(s)
			t.key(KEY_V)
			t.settle()
			await t.capture("ridge")
			t.key(KEY_V)
			t.settle()
		for j in 600:
			if early and i==W.CAM_UNLOCK: break
			if not W.active(s) or (fast and w.orders.size()<3 and i<W.SIZE-1): break
			if bench and (b.ready(s) or W.can_shift(s)) and not W.high(s):
				var sail: bool = b.ready(s)
				var times := W.times(s)
				if sail or (times.y>0 and times.y<times.x):
					assert(not b.wide and W.count(s)==i)
					assert("gold grip" in game.survey.goal(s,14,-1)[0])
					var dir: Vector2 = b.direction(s)
					var hub: Vector2 = b.WINCH
					if i==0:
						t.pull(hub,hub-dir*38.)
						assert(not W.high(s) and w.trim!=sail)
					if i==9: await t.capture("winch-sail" if sail else "winch-drum")
					t.click(hub,true,false)
					assert(b.held==(15 if sail else 16))
					t.move_to(hub+dir*38.)
					t.wait_for_drive(.45)
					var angle: float = s.Honey.travel(s)
					var u := W.progress(s)
					var load := W.work(s)
					t.click(hub+dir*38.,false,false)
					assert(not b.wide and angle==s.Honey.travel(s) and absf(u-W.progress(s))<1e-8)
					assert(is_equal_approx(W.work(s),load*(.35 if sail else 2.)))
					if sail: trims += 1
					else: shifts += 1
					t.wait_for_drive(t.decision)
					if i==9 and not sail: await t.capture("winch-fast")
					continue
			if b.ready(s) and (fast or (halfway and W.progress(s)>=.48)):
				if not b.wide:
					if trims==0: await t.capture("sail-ready")
					if trims==0: t.pull(Vector2(1080,140),Vector2(1080,140))
					else: t.key(KEY_V)
				t.settle()
				assert(b.wide and b.watching==W.count(s))
				var id := W.count(s)
				var src: Vector2 = b.vane(game,id)
				var dir := Vector2.from_angle(W.bearing(id))
				var load := W.work(s)
				if trims==0:
					t.pull(src,src-dir*91.)
					assert(not w.trim)
				if trims==9: await t.capture("trim")
				var angle: float = s.Honey.travel(s)
				t.pull(src,src+dir*92.)
				assert(w.trim and W.work(s)<load and angle==s.Honey.travel(s))
				assert(not W.trim(s,id,W.bearing(id)))
				if W.progress(s)<.44: assert(not W.shift(s,id,true))
				trims += 1
				if use_cam and id==W.CAM_UNLOCK: await fit_cam(t,id)
				sample(t)
			if assisted and W.can_shift(s) and not W.high(s): await shift_hoist(t)
			var prior := W.count(s)
			var high := W.high(s)
			t.wait_for_drive(1.)
			if (use_cam or early) and not high and W.high(s):
				assert(prior==W.count(s) and prior>=W.CAM_UNLOCK and W.progress(s)>=W.SHIFT_AT)
				shifts += 1
				if prior==11: await t.capture("cam-fast")
		if b.wide:
			t.key(KEY_V)
			t.settle()
		print("Tower ",i+1," | ",W.count(s)," | ",snappedf(t.elapsed-start,.01))
	assert(W.count(s)==W.SIZE and not W.active(s))
	sample(t)
	if not b.wide: t.key(KEY_V)
	t.settle()
	var finish: float = t.elapsed
	if pipes:
		assert(not w.has("stops") and s.Organ.active(s))
		var o: Dictionary = s.fleet.organ
		assert(o.to[12]==0 and o.next[15]==1 and o.stage==0)
		assert(is_equal_approx(o.load,o.rates[12]*s.Organ.LOAD[0]))
		print("Preset flow ",o.rates[12]," / ",o.rates[15])
	var check = s.simulation_copy()
	# Trade is measured with unloaded pumps, as on a direct lift.
	if pipes:
		check.advance_offline(400.)
		assert(check.Organ.count(check)==2 and not check.Organ.active(check))
	var baseline: float = check.North.trade(check)
	assert(check.Honey.shift(check,2) and check.North.trade(check)>baseline)
	await t.capture("gale-complete")
	if OS.get_environment("GALE_FILM"): await film(t,OS.get_environment("GALE_FILM"))
	if bench:
		var link: Vector2 = t.map.RIDGE_LINK.get_center()
		t.pull(link,Vector2(608,284))
		assert(b.inside and b.wide)
		t.visit(link)
		assert(t.map.organ.inside)
		await t.capture("organ-landing")
		if pipes:
			var organ = preload("res://tests/organ.gd").new()
			organ.check(t)
			organ.continuity(s,2)
			var first: float = s.Organ.SCORE[0][0]/s.fleet.organ.rates[12]
			assert(is_equal_approx((s.fleet.hive.stop-s.fleet.hive.start)/TAU,first))
			var trial = s.simulation_copy()
			for step in 400:
				trial.advance(.1)
				if trial.Organ.count(trial)>0: break
			var o: Dictionary = trial.fleet.organ
			assert(o.stage==1 and o.to[15]==1 and o.to[12]==-1 and 12 in o.rest)
			assert(is_equal_approx(o.load,o.rates[15]*trial.Organ.LOAD[1]))
			var second: float = trial.Organ.SCORE[1][1]/o.rates[15]
			assert(is_equal_approx((trial.fleet.hive.stop-trial.fleet.hive.start)/TAU,second))
			print("PASS: Windglass handoff | %.2f + %.2f turns"%[first,second])
			await organ.first_pin(t)
	t.key(KEY_ESCAPE)
	t.settle()
	if early:
		assert(watched and not w.has("sails") and not W.rigged(s) and trims==7 and shifts==6)
		for i in range(W.CAM_UNLOCK,W.SIZE-1):
			var turns: float = (w.built[i+1].start-w.built[i].start)*W.ratio(w.built[i].path)/TAU
			assert(is_equal_approx(turns,(5.+i/4)*(.5+.5*W.SHIFT_AT)))
		assert(absf(finish-start-495.91)<5.)
		assert(t.gaps.all(func(g): return g[0]<(34. if pipes else 56.)))
		print("PASS: 11 preset sails")
		print("PASS: Gale Reach | %.2f seconds | %.2f cumulative"%[finish-start,t.crown+finish])
		return
	print("Trims ",trims)
	assert(trims==(18 if fast or halfway or bench else 0))
	if bench:
		print("Workbench hoists ",shifts)
		assert(shifts==18 and finish-start<730. and t.gaps.all(func(g): return g[0]<30.))
	elif assisted:
		print("Hoists ",origins.size()," | manual stalls ",stalls)
		assert(origins.size()==W.SIZE and not b.band.visible and stalls>0)
		for id in origins: assert(w.built[id].start==origins[id])
		assert(finish-start<420. and t.gaps.all(func(gap): return gap[0]<20.))
	elif use_cam:
		print("Automatic hoists ",shifts)
		assert(shifts==12 and finish-start<435.)
		assert(t.gaps.all(func(gap):return gap[0]<34.))
	else: assert(absf(finish-start-(467.68 if fast else (890.48 if halfway else 1063.04)))<18.)
	print("PASS: Gale Reach | %.2f seconds | %.2f cumulative"%[finish-start,t.crown+finish])
