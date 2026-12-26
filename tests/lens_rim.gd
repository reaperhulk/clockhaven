extends "res://tests/dawn_assist.gd"

func rim_contact(rim: Node3D, a: float) -> Vector3:
	var radial := Vector3(cos(a),0,sin(a)).rotated(Vector3.UP,game.yaw)
	return rim.global_position+Vector3.UP*.086+radial*1.60

# The annular handwheel and guide rails share a rotating frame. Bound
# the whole sliding stroke, including the thin graduations on top.
func clearance(rim: MeshInstance3D, posts: int):
	var points: PackedVector3Array = rim.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var bounds := rim.get_aabb()
	assert(map.RIM_LOW+bounds.position.y>.12)
	assert(map.RIM_HIGH+bounds.end.y<.70)
	for post in posts:
		var a := TAU*post/posts
		var bore := INF
		for point in points:
			var local := (rim.basis*point).rotated(Vector3.UP,-a)
			if absf(atan2(local.x,local.z))<PI/map.RIM_FACETS+.0001:
				bore = minf(bore,local.z)
		assert(absf(bore-map.RAIL-map.SLIDE_GAP)<.00001)

func inspect_lens(i: int, weight := false):
	var s = game.state
	s.north.fill(3)
	s.north[9] = 0
	s.north[i] = 2
	for town in range(1,9):
		if s.north[N.PARENT[town]]<3: s.north[town] = 0
	s.north_weights = 0
	s.brass = 1000000
	s.couplings[4] = 1
	s.governor = false
	s.speed = 0.
	map.begin(game,i,weight)
	settle()
	var rim: MeshInstance3D = map.sites[i].rim
	var name: String = N.NAMES[i]+("-weighted" if weight else "")
	clearance(rim,3+i%4)
	if weight: await check_hub(i)
	assert(rim.is_visible_in_tree() and map.restoration.originals.has(rim))
	assert(not map.assist.available(game))
	var pickup := .25 if i<3 else .50
	# A stationary hand can fall outside the moving hit band. A pixel
	# of mouse noise must neither drop that grip nor turn the shaft.
	var bottom: Vector2 = game.screen_point(rim_contact(rim,PI/2))
	click(bottom,true,false)
	assert(map.assist.waiting)
	for step in 300:
		if N.fraction(s,i)>pickup-.02: break
		move_to(bottom+Vector2.RIGHT*(step%2))
		game._process(.05)
		assert(map.assist.held and map.assist.waiting and s.hand_work==0)
		assert(absf(rim.position.y-lerpf(map.RIM_LOW,map.RIM_HIGH,N.fraction(s,i)/pickup))<.00001)
	click(bottom,false,false)
	assert(not map.assist.held and not map.assist.waiting)
	assert(not N.can_push(s) and N.force(s,i)==(3. if i<3 else 6.))
	assert(map.assist.approaching(game))
	var clockwise := i==0 or (i>=3 and i<=6)
	var a := .46 if clockwise else PI-.46
	var sign_y := -1 if clockwise else 1
	var p: Vector2 = game.screen_point(rim_contact(rim,a))
	if i<=3 or i==8: await capture(name+"-approach")
	click(p,true,false)
	assert(map.assist.waiting and map.assist.held)
	move_to(map.assist.center(game))
	assert(not map.assist.held)
	click(p,false,false)
	click(p,true,false)
	for offset in [.3,-.1,.2,0.]:
		move_to(game.screen_point(rim_contact(rim,a-sign_y*offset)))
		assert(map.assist.waiting and map.assist.sweep==0 and map.assist.slack==0)
	if i==3: await capture(name+"-hold")
	var early = s.simulation_copy()
	var passive = s.simulation_copy()
	early.advance(.04,0,false,.1)
	passive.advance(.04)
	assert(early.hand_work==0 and early.shafts==passive.shafts)
	passive = s.simulation_copy()
	for step in 100:
		if N.can_push(s): break
		game._process(.01)
		passive.advance(.01)
		assert(s.hand_work==0 and s.shafts==passive.shafts and map.assist.held)
	assert(map.assist.available(game) and N.force(s,i)==N.pickup_load(s,i))
	assert(is_equal_approx(rim.position.y,map.RIM_HIGH))
	assert(not map.assist.can_grip(game,map.assist.center(game)))
	if i==3: await capture(name+"-ready")
	move_to(p)
	game._process(.01)
	assert(s.hand_work==0 and map.assist.sweep==0 and map.assist.slack==0)
	# Keep the same press through the first driven stroke.
	move_to(game.screen_point(rim_contact(rim,a-sign_y*.12)))
	game._process(1./60)
	assert(s.hand_work>0 and s.hand_work<=.12*6 and map.assist.held)
	click(p,false,false)
	await capture(name)
	for j in 11:
		var target := rim_contact(rim,.46+(PI-.92)*j/10)+Vector3.UP*.03
		assert(not preload("res://tests/inspection.gd").obscured(map,target+game.camera.basis.z*24,target),name)
		assert(Rect2(36,113,1208,570).has_point(game.screen_point(target)))
	p = game.screen_point(rim_contact(rim,a))
	click(p,true,false)
	assert(map.assist.held)
	var credit: float = map.assist.timing.saved
	var control = s.simulation_copy()
	var start: float = s.shafts[4]
	var work := 0.
	for k in 60:
		var before: float = rim.global_rotation.y
		var shaft: float = s.shafts[4]
		p = game.screen_point(rim_contact(rim,a-sign_y*(k+1)*.035))
		move_to(p)
		game._process(1./60)
		var turn: float = s.shafts[4]-shaft
		assert(turn>0 and s.hand_work>0 and s.hand_work<=.035*6+.00001)
		assert(absf(angle_difference(before,rim.global_rotation.y)-turn*sign_y)<.00001)
		assert(is_equal_approx(rim.position.y,map.RIM_HIGH))
		work += s.hand_work
		if k==29: await capture(name+"-push")
	control.advance(1.)
	var lead_time: float = control.north_seconds(s.couplings[4])-s.north_seconds(s.couplings[4])
	assert(lead_time>0 and absf(map.assist.timing.saved-credit-lead_time)<.0001)
	assert(s.shafts[4]>control.shafts[4] and s.reserve==0)
	print(name," gain ",(s.shafts[4]-start)/(control.shafts[4]-start)," | ",work," joules")
	click(p,false,false)
	game._process(.01)
	assert(not map.assist.held and s.hand_work==0)
	if i==3:
		key(KEY_ESCAPE)
		settle()
	game._process(90)
	if i==3:
		assert(not map.detail)
	elif i in [1,2]:
		assert(map.detail and map.selected==i and game.flight.is_running())
		game.flight.custom_step(.3)
		if i==1 or not output: key(KEY_ESCAPE)
		else:
			var button: Vector2 = game.hud.hits["wide"].get_center()
			click(button,true,false)
			click(button,false,false)
		assert(not map.detail and map.browsing)
	settle()
	assert(s.north[i]==3 and not map.assist.available(game))
	assert(is_equal_approx(rim.position.y,map.RIM_HIGH))

func rescue():
	var s = game.state
	s.north = [3,3,0,2,0,0,0,0,0,0]
	s.north_weights = 0
	s.brass = 1000000
	s.couplings[4] = 2
	s.speed = 0.
	s.drive = true
	map.begin(game,3)
	settle()
	game._process(60.)
	assert(N.stalled(s) and map.assist.available(game))
	var stopped: float = s.shafts[4]
	for fast in [true,false]:
		if not fast: key(KEY_X)
		var rim: Node3D = map.sites[3].rim
		var p: Vector2 = game.screen_point(rim_contact(rim,.46))
		click(p,true,false)
		assert(map.assist.held)
		for k in 48:
			p = game.screen_point(rim_contact(rim,.46+.04*(k+1)))
			move_to(p)
			game._process(1./60)
			if fast: assert(s.hand_work==0 and s.shafts[4]==stopped)
			else: assert(s.speed>0 and is_equal_approx(map.assist.torque(s),6.))
		if fast:
			var capacity: float = s.shaft_capacity(s.drive)/s.gearing(2)
			assert(absf(map.assist.blocked_by(s)-(N.force(s,3)-capacity-6.))<.00001)
			assert(map.assist.blocked_by(s)>0)
		else: assert(map.assist.blocked_by(s)<0)
		await capture("blocked" if fast else "restart")
		click(p,false,false)
	assert(s.shafts[4]>stopped)
	key(KEY_X)
	var grip: Vector2 = game.screen_point(rim_contact(map.sites[3].rim,.76))
	map.assist.place_board(game)
	var fast_lift: Vector2 = map.assist.cell_box(0).get_center()
	var unpowered: Vector2 = map.assist.cell_box(1).get_center()
	for p in [unpowered,fast_lift]:
		click(grip,true,false)
		move_to(p)
		if p==fast_lift: await capture("rim-comparison")
		click(p,false,false)
		assert(not map.assist.held)
		if p==unpowered: assert(s.drive and s.couplings[4]==2)
		else:
			assert(not s.drive and s.couplings[4]==1 and map.assist.showing_result(game))
			key(KEY_X)
			key(KEY_2)
	var target: Vector2 = map.assist.RESCUE.get_center()
	click(grip,true,false)
	move_to(target)
	assert(map.assist.shift_target(game))
	await capture("rim-shift")
	var before: float = s.north_left
	click(target,false,false)
	assert(not s.drive and s.couplings[4]==1 and not map.assist.held and s.north_left==before)
	game._process(90)
	assert(s.north[3]==3)

func prepare_lens(i: int, fast: bool, pair: int):
	var s = game.state
	s.north.fill(3 if i==9 else 0)
	var parent: int = N.PARENT[i]
	while parent>=0:
		s.north[parent] = 3
		parent = N.PARENT[parent]
	s.north[i] = 2
	s.north_weights = 0
	s.governor = false
	s.brass = 1000000
	s.couplings[4] = pair
	s.drive = fast
	s.speed = 0.
	map.begin(game,i)
	settle()
	game._process(.5)
	var hand = map.assist
	var selector = hand.selector
	var name: String = N.NAMES[i]
	assert(hand.approaching(game) and selector.visible(s))
	var rim: Node3D = map.sites[i].rim
	var path: PackedVector2Array = hand.turn_path(game,hand.center(game),hand.radius(game),hand.sense(game)>0,true)
	await capture(name+"-selector")
	# A straight chord, a partial trace and repeated reversals give
	# neither a shift nor any work before the lens engages.
	for indices in [[24],[3,6,9,12],[4,7,4,7,4,7,4,7,4,7]]:
		click(path[0],true,false)
		for k in indices: move_to(path[k])
		click(path[indices[-1]],false,false)
		assert(not s.lens_cam and s.drive==fast and s.couplings[4]==pair)
	click(path[0].round(),true,false)
	assert(hand.held and selector.tracing)
	var passive = s.simulation_copy()
	for j in range(1,25):
		var p: Vector2 = hand.turn_path(game,hand.center(game),hand.radius(game),hand.sense(game)>0,true)[j]
		move_to(p.round())
		if j==12: await capture(name+"-trace")
		if j<23:
			game._process(1./60)
			passive.advance(1./60)
		assert(s.hand_work==0 and s.shafts==passive.shafts and s.reserve==passive.reserve)
	assert(not s.drive and s.couplings[4]==pair and s.lens_cam==(pair==2))
	await capture(name+"-set")
	var cfg := ConfigFile.new()
	for id in s.SAVE_KEYS: cfg.set_value("town",id,s.get(id))
	var disk := ConfigFile.new()
	assert(disk.parse(cfg.encode_to_text())==OK)
	var saved = s.get_script().new()
	saved.restore_config(disk,0.)
	assert(saved.lens_cam==s.lens_cam and saved.couplings[4]==pair)
	if i==3:
		click(path[24],false,false)
		map.action(game,"overdrive")
		assert(not s.lens_cam and s.couplings[4]==2)
		click(path[0],true,false)
		for j in range(1,25): move_to(path[j])
		assert(s.lens_cam and hand.held)
	var eta: float = saved.north_seconds(pair)
	var old: float = passive.north_seconds(pair)
	assert(is_finite(eta) and eta<old)
	var first: float = s.shafts[4]
	var left: float = s.north_left
	var peak := 0.
	for frame in 3000:
		if N.engaged(s,i): break
		var angle := rim.global_rotation.y
		var shaft: float = s.shafts[4]
		assert(s.couplings[4]==pair)
		game._process(1./60)
		var delta: float = (s.shafts[4]-shaft)*N.direction_at(i)
		peak = maxf(peak,absf(angle_difference(angle,rim.global_rotation.y)-delta))
		assert(s.hand_work==0 and hand.held)
	assert(N.engaged(s,i) and not s.lens_cam and s.couplings[4]==1)
	assert(peak<.00001 and absf(s.shafts[4]-first-left+s.north_left)<.00001)
	await capture(name+"-pickup")
	click(path[24],false,false)
	saved.advance_offline(eta-.002)
	assert(saved.north[i]==2 and not saved.lens_cam and saved.couplings[4]==1)
	saved.advance(.004)
	assert(saved.north[i]==3)
	game._process(90.)
	settle()
	assert(s.north[i]==3 and not s.lens_cam)
	print(name," lens | held ",old," s | traced ",eta," s | phase error ",peak)

func selector_cases():
	await prepare_lens(3,true,2)
	await prepare_lens(7,false,2)
	await prepare_lens(4,true,1)
	await prepare_lens(9,false,2)

func run():
	if output: DirAccess.make_dir_recursive_absolute(output)
	open_gate()
	game._process(90)
	settle()
	if film:
		await record_dawn()
		quit()
		return
	for i in 10:
		await inspect_lens(i)
		if i>=4 and not i%2: await inspect_lens(i,true)
	await rescue()
	await selector_cases()
	print("PASS: ten lens rims and three counterweights")
	quit()

# Record two independent strokes through the normal pointer path.
# The rim follows the actual shaft, even if the pointer outruns it.
func record_dawn():
	var s = game.state
	assert(s.north[0]==2)
	map.selected = 0
	map.frame(game,true)
	settle()
	var start: Vector2 = map.grip_point(game,0)
	var p := start
	for tick in 20:
		if tick==6: click(start,true,false)
		p = start+Vector2.UP*140*smoothstep(6.,19.,tick)
		if tick>=6: move_to(p)
		game._process(1./24)
		await sample(p)
	click(p,false,false)
	assert(s.north_site==0 and not N.can_push(s))
	var rim: Node3D = map.sites[0].rim
	var released := p
	for tick in 180:
		if map.assist.available(game): break
		game._process(1./24)
		p = released.lerp(game.screen_point(rim_contact(rim,.46)),smoothstep(10.,31.,tick))
		await sample(p)
	assert(map.assist.available(game) and N.force(s,0)==6.)
	for stroke in 2:
		for step in 12:
			game._process(1./24)
			await sample(p)
		click(p,true,false)
		assert(map.assist.held)
		for step in 24:
			p = game.screen_point(rim_contact(rim,.46+(PI-.92)*(step+1)/24))
			move_to(p)
			game._process(1./24)
			assert(s.hand_work>0 and s.hand_work<=6.*(PI-.92)/24+.00001)
			await sample(p)
		click(p,false,false)
		var end := p
		for step in 12:
			p = end.lerp(game.screen_point(rim_contact(rim,.46)),smoothstep(0.,11.,step))
			move_to(p)
			game._process(1./24)
			assert(s.hand_work==0.)
			await sample(p)
	print("PASS: Dawn rim ",frame," frames")

func check_hub(i: int):
	var assist = map.assist
	var saved = game.state
	var s = saved.simulation_copy()
	game.state = s
	var hub: Node3D = map.sites[i].hub
	assert(assist.hub_ready(game) and not N.can_push(s))
	var path: PackedVector2Array = assist.turn_path(game,assist.hub_center(game),assist.HUB_RADIUS*800/game.zoom,N.direction_at(i)<0,true,assist.HUB_START)
	var blocked := 0
	for p in path:
		assert(assist.hub_hit(game,p))
		var ray: Vector3 = game.camera.project_ray_normal(p)
		var origin: Vector3 = game.camera.project_ray_origin(p)
		var end := origin+ray*((hub.global_position.y+.16-origin.y)/ray.y)
		if not Rect2(20,102,1240,586).has_point(p) or preload("res://tests/inspection.gd").obscured(map,end+game.camera.basis.z*24,end):
			blocked += 1
	print("Grip ",i," | blocked ",blocked," | ",path[0]," to ",path[-1])
	assert(blocked==0)
	await capture("base%d"%i)
	var disconnected = s.simulation_copy()
	disconnected.couplings[4] = 0
	disconnected.advance(.1,0,false,.1,true)
	assert(disconnected.hand_work==0 and disconnected.shafts[4]==s.shafts[4])
	click(path[0],true,false)
	move_to(assist.hub_center(game)-Vector2.DOWN*60)
	assert(not assist.held and not assist.at_hub)
	click(path[0],false,false)
	click(path[0],true,false)
	assert(assist.at_hub and assist.held)
	var motor = s.simulation_copy()
	for j in range(1,path.size()):
		var phase := hub.rotation.y
		var before: float = s.shafts[4]
		move_to(path[j])
		game._process(1./60)
		motor.advance(1./60)
		assert(s.hand_work>0 and s.hand_work<=6*s.HAND_HUB_SPEED/60+.00001)
		assert(absf(angle_difference(phase,hub.rotation.y)-N.direction_at(i)*(s.shafts[4]-before))<.00001)
	assert(s.shafts[4]>motor.shafts[4])
	await capture("base%d-held"%i)
	click(path[-1],false,false)
	assert(not assist.at_hub and not assist.held)
	# The load can change halfway through a sweep. The lower wheel
	# stays on its own shaft, regardless of the upper clutch.
	s.north_left = N.change_at(s,i)+.1
	game._process(0)
	click(path[0],true,false)
	for j in range(1,path.size()):
		move_to(path[j])
		game._process(1./60)
		assert(assist.at_hub and assist.held and s.hand_work>0)
	assert(N.engaged(s,i))
	click(path[-1],false,false)
	game.state = saved
	map.sync(saved)
