extends "res://tests/dawn_assist.gd"

func run():
	if output: DirAccess.make_dir_recursive_absolute(output)
	open_gate()
	var s = game.state
	game._process(2)
	var start := point_at(-2.6)
	var reduction := Vector2(101,742)
	var overdrive := Vector2(240,742)
	await capture("before")
	click(start,true,false)
	move_to(overdrive)
	click(overdrive,false,false)
	assert(not s.latched_slot and not s.latch_work)
	click(start,true,false)
	assert(map.assist.held)
	for j in 90:
		move_to(point_at(-2.6+(j+1)*.065))
		game._process(1./30)
		if j==19: await capture("earning")
	assert(s.latch_ready())
	await capture("earned")
	var cash: float = s.brass
	var eta: Vector4 = s.latch_plan().times
	var first: float = s.north_seconds(1)
	move_to(reduction)
	assert(map.latch_target(game)==1)
	await capture("preview")
	click(reduction,false,false)
	assert(s.latched_slot==1 and s.brass==cash)
	key(KEY_0)
	assert(not s.latched_slot and s.latch_ready())
	click(start,true,false)
	move_to(overdrive)
	await capture("overdrive")
	click(overdrive,false,false)
	assert(s.latched_slot==2 and s.couplings[4]==1 and s.brass==cash)
	await capture("queued")
	var cfg := ConfigFile.new()
	for id in s.SAVE_KEYS: cfg.set_value("town",id,s.get(id))
	var copy = s.get_script().new()
	var disk := ConfigFile.new()
	assert(disk.parse(cfg.encode_to_text())==OK)
	copy.restore_config(disk,0.)
	assert(copy.latched_slot==2 and copy.latch_ready())
	copy.advance_offline(eta.y-.002)
	assert(copy.north[0]==2 and copy.north_site==0 and copy.couplings[4]==2)
	copy.advance_offline(.004)
	assert(copy.north[0]==3 and copy.north_site<0)
	assert(absf(s.north_seconds(1)-first)<.001)
	game._process(first-.001)
	assert(s.north[0]==1 and s.latched_slot==2)
	var funds: float = s.brass
	var angle: float = s.shafts[4]
	game._process(.002)
	assert(s.north[0]==2 and s.couplings[4]==2 and s.north_site==0)
	assert(not s.latched_slot and not s.latch_work and absf(s.shafts[4]-angle)<.01)
	assert(absf(funds-s.brass-N.stage_price(0,2))<10)
	settle()
	await capture("engaged")
	game._process(eta.y-first-.013)
	assert(s.north[0]==2)
	game._process(.004)
	assert(s.north[0]==3 and s.north_site<0)
	await forge_weight()
	await quarry_shift()
	await split_lift()
	print("PASS: hand latch | ",first," then both ",eta)
	game.free()
	quit()

func turn_link(i: int):
	var s = game.state
	s.brass = 300000
	s.couplings[4] = 1
	map.frame(game,false)
	settle()
	map.begin(game,i)
	settle()
	game._process(1.)
	var center: Vector2 = map.assist.center(game)
	var radius: float = map.assist.radius(game)*.78
	var p := center+Vector2.RIGHT*radius
	click(p,true,false)
	assert(map.assist.held)
	for j in 90:
		p = center+Vector2.from_angle(-N.direction_at(i)*(j+1)*.08)*Vector2(1.,game.view_sine)*radius
		move_to(p)
		game._process(1./60)
		if s.latch_ready(): break
	assert(s.latch_ready())

func forge_weight():
	var s = game.state
	s.north[2] = 3
	turn_link(1)
	var plan = s.latch_plan()
	var slot := Vector2(518,742)
	move_to(slot)
	var funds: float = s.brass
	s.brass = 0.
	s.brass = ceilf(s.latch_plan().shortfall)+1000.
	map.latch_tick = 0
	await capture("forge-short")
	var tight = s.simulation_copy()
	var preview = tight.latch_plan()
	assert(preview.gap.w>0 and tight.latch(4))
	tight.advance_offline(preview.times.w+.001)
	assert(N.start(tight,1) and not tight.north_left)
	tight.advance_offline(preview.lit.w-preview.times.w-.003)
	assert(tight.north[1]==2)
	tight.advance(.004)
	assert(tight.north[1]==3)
	s.brass = funds
	map.latch_tick = 0
	await capture("forge-weight")
	assert(map.latch_target(game)==4)
	var cash: float = s.brass
	click(slot,false,false)
	assert(s.latched_slot==4 and s.brass==cash and not N.balanced(s,1))
	await capture("forge-queued")
	var first: float = s.north_seconds(1)
	var cfg := ConfigFile.new()
	for id in s.SAVE_KEYS: cfg.set_value("town",id,s.get(id))
	var restored = s.get_script().new()
	var disk := ConfigFile.new()
	assert(disk.parse(cfg.encode_to_text())==OK)
	restored.restore_config(disk,0.)
	assert(restored.latched_slot==4)
	restored.advance_offline(first+.001)
	assert(N.balanced(restored,1) and restored.couplings[4]==2)
	var plain = s.simulation_copy()
	assert(not plain.latch(2) and plain.latched_slot==4)
	assert(plain.latch(1))
	plain.advance_offline(first+.001)
	game._process(first+.001)
	assert(s.north[1]==1 and s.north_left>0 and N.balanced(s,1) and s.couplings[4]==2)
	assert(absf(plain.brass-s.brass-N.weight_cost(1))<10.)
	assert(absf(restored.brass-s.brass)<1.)
	settle()
	await capture("forge-engaged")
	print("Forge tower | standard and weighted ",plan.times," | cost ",plan.weight)

func quarry_shift():
	var s = game.state
	assert(s.north[1]==1)
	game._process(s.north_seconds(2)+.002)
	assert(s.north_site<0)
	s.north[1] = 3
	s.north[3] = 3
	s.north[4] = 3
	turn_link(5)
	var plan = s.latch_plan()
	var slot := Vector2(518,742)
	move_to(slot)
	await capture("quarry-plan")
	assert(plan.ratio.w==1 and plan.alternate.w+30<plan.lit.w)
	click(slot,false,false)
	assert(s.latched_slot==4)
	var carry = s.simulation_copy()
	carry.advance_offline(plan.times.w+.001)
	assert(N.start(carry,5))
	carry.couplings[4] = 1
	carry.advance_offline(plan.alternate.w-plan.times.w-.003)
	assert(carry.north[5]==2)
	carry.advance(.004)
	assert(carry.north[5]==3)
	game._process(s.north_seconds(1)+.002)
	settle()
	game._process(1.)
	assert(s.north[5]==1 and s.couplings[4]==2)
	var center: Vector2 = map.assist.center(game)
	var radius: float = map.assist.radius(game)*.78
	for j in 91:
		var p := center+Vector2.from_angle(-2.65+j*.06)*Vector2(1.,game.view_sine)*radius
		if not j: click(p,true,false)
		else: move_to(p)
		game._process(1./60)
		if s.latch_ready(): break
	assert(s.latch_ready())
	var next = s.latch_plan()
	var reduction := Vector2(101,742)
	move_to(reduction)
	await capture("quarry-shift")
	click(reduction,false,false)
	assert(s.latched_slot==1)
	game._process(next.times.x-.002)
	assert(s.north[5]==2 and s.couplings[4]==1)
	game._process(.004)
	assert(s.north[5]==3 and s.north_site<0)
	print("Quarry beacon | held ",plan.lit.w," s, shift ",plan.alternate.w," s")

func round_trip(s):
	var cfg := ConfigFile.new()
	for id in s.SAVE_KEYS: cfg.set_value("town",id,s.get(id))
	var copy = s.get_script().new()
	var disk := ConfigFile.new()
	assert(disk.parse(cfg.encode_to_text())==OK)
	copy.restore_config(disk,0.)
	return copy

func split_lift():
	var s = game.state
	var cam = map.hoist_cam
	s.north = [3,1,0,0,0,0,0,0,0,0]
	s.north_weights = 0
	s.north_seats.clear()
	s.couplings[4] = 1
	s.brass = 150000
	map.begin(game,1)
	settle()
	game._process(1.)
	var dest: Vector2 = map.assist.RESCUE.get_center()
	var center: Vector2 = map.assist.center(game)
	var radius: float = map.assist.radius(game)*.78
	var grip := center+Vector2.RIGHT*radius
	pull(grip,dest)
	assert(not s.tower_cam and not s.latch_ready())
	click(grip,true,false)
	for j in 120:
		move_to(center+Vector2.from_angle(-(j+1)*.08)*Vector2(1.,game.view_sine)*radius)
		game._process(1./60)
		if s.latch_ready(): break
	assert(s.latch_ready() and cam.visible(game))
	move_to(dest)
	assert(cam.target(game))
	await capture("cam-preview")
	var cash: float = s.brass
	var left: float = s.north_left
	click(dest,false,false)
	assert(s.tower_cam and s.north_left==left and s.brass==cash and s.couplings[4]==1)
	await capture("cam-set")
	key(KEY_F1)
	await capture("cam-help")
	key(KEY_ESCAPE)
	key(KEY_1)
	assert(not s.tower_cam and s.couplings[4]==1)
	var stop := N.change_at(s,1)
	# Restore both sides of the change without accruing any idle time.
	s.north_left = stop+.01
	s.brass = 35000
	cam.until = 0
	cam.refresh(s)
	print("Forge restrained ",cam.steady," vs timed ",cam.timed)
	assert(cam.timed.x<cam.steady.x and cam.timed.y>cam.steady.y)
	await capture("cam-saving")
	s.brass = 100000
	cam.until = 0
	cam.refresh(s)
	print("Forge funded ",cam.steady," vs timed ",cam.timed)
	assert(cam.timed.y<cam.steady.y and cam.timed.z<cam.steady.z)
	pull(grip,dest)
	assert(s.tower_cam)
	var copy = round_trip(s)
	assert(copy.tower_cam and copy.couplings[4]==1)
	var plain = copy.simulation_copy()
	var queued = copy.simulation_copy()
	assert(queued.latch(2))
	var eta: float = copy.north_seconds(1)
	assert(absf(eta-cam.timed.x)<.001)
	plain.advance_offline(eta+.001)
	assert(not plain.tower_cam and plain.north[1]==2 and plain.couplings[4]==1 and plain.north_site<0)
	queued.advance_offline(eta+.001)
	assert(not queued.tower_cam and queued.north[1]==2 and queued.couplings[4]==2 and queued.north_site==1)
	var before: float = s.shafts[4]
	var wheel: Node3D = map.sites[1].chain[2]
	var hub: Node3D = map.sites[1].hub
	var slider: Node3D = map.sites[1].slider
	map.sync(s)
	var peak := 0.
	for step in 12:
		var shaft: float = s.shafts[4]
		var start := wheel.rotation.y
		var axis := hub.rotation.y
		var z := slider.position.z
		game._process(1./120)
		var arc: float = (s.shafts[4]-shaft)*N.direction_at(1)
		assert(arc>0 and absf(slider.position.z-z)<.005)
		peak = maxf(peak,absf(angle_difference(start,wheel.rotation.y)-2.*arc))
		peak = maxf(peak,absf(angle_difference(axis,hub.rotation.y)-arc))
	print("Shift phase error ",peak," rad")
	assert(peak<.00001)
	assert(s.tower_cam and s.couplings[4]==2 and s.north_left<stop)
	assert(absf((stop+.01-s.north_left)-(s.shafts[4]-before))<.0001)
	await capture("cam-engaged")
	copy = round_trip(s)
	assert(copy.tower_cam and copy.couplings[4]==2)
	copy.advance_offline(eta-.1+.001)
	assert(copy.north[1]==2 and not copy.tower_cam and copy.couplings[4]==1)
	key(KEY_1)
	assert(not s.tower_cam and s.couplings[4]==1)
	pull(grip,dest)
	assert(s.tower_cam and s.couplings[4]==2)
	game._process(s.north_seconds(2)+.001)
	assert(s.north[1]==2 and s.north_site<0 and not s.tower_cam and s.couplings[4]==1)
