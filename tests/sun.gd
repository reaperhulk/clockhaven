extends "res://tests/rim.gd"
## Exercise the second pawl through the same pointer events as a player.
## Optional film captures a real-time hand stroke, including the reversal.
var film := OS.get_environment("SUN_FILM")
var gallery := OS.get_environment("SUN_PROBE")
var crop: Image
var frame := 0
var solar_spindle: Node3D
var pointer
const DT := 1.0/24

func gesture(cage: Node3D, start: Vector2, end: Vector2, down: bool):
	if down: button(start,true)
	for step in range(1,13):
		var p := start.lerp(end,smoothstep(0,12,step))
		if down: move(p)
		if pointer: pointer.show_at(p,down)
		game._process(DT)
		await sample(cage)
	if down: button(end,false)

# Compare the rendered center before, during and after the reverse drag.
# Backdrop shimmer and the pulsing halo can change a few color levels
# even with the clutch open. Moving teeth give a much larger signal.
func measure(image: Image, cage: Node3D, label: String):
	var center := Vector2i(game.screen_point(cage.global_position))
	var next := image.get_region(Rect2i(center-Vector2i(58,58),Vector2i(116,116)))
	next.convert(Image.FORMAT_RGB8)
	if crop:
		var a := crop.get_data()
		var b := next.get_data()
		var delta := 0.0
		for i in a.size(): delta += absi(a[i]-b[i])
		delta /= a.size()
		print("Sun ",label," | mean channel change %.2f" % delta)
		if label in ["held","retraced"]: assert(delta<3.0)
		else: assert(delta>8.0)
	crop = next

func sample(cage: Node3D, label := ""):
	var phase: float = -game.state.shafts[4]*0.5
	assert(cage.is_visible_in_tree() and solar_spindle.is_visible_in_tree())
	assert(cage.basis.is_equal_approx(solar_spindle.basis))
	assert(cage.basis.z.normalized().distance_to(Vector3.BACK.rotated(Vector3.UP,phase))<0.0001)
	if film or (gallery and label):
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		if label:
			measure(image,cage,label)
			if gallery: assert(image.save_png(gallery.path_join("sun-"+label+".png"))==OK)
		if film:
			assert(image.save_jpg(film.path_join("%03d.jpg"%frame),0.96)==OK)
			frame += 1

# A vertex-only test misses a flat chord cutting through a smaller
# sphere. Check the closest point on each triangle, including its edges.
func nearest(a: Vector3, b: Vector3, c: Vector3) -> float:
	var normal := (b-a).cross(c-a)
	if normal.length_squared()>1e-18 and normal.dot(a.cross(b))>=0 and normal.dot(b.cross(c))>=0 and normal.dot(c.cross(a))>=0:
		return absf(normal.normalized().dot(a))
	var ab := Geometry3D.get_closest_point_to_segment(Vector3.ZERO,a,b)
	var bc := Geometry3D.get_closest_point_to_segment(Vector3.ZERO,b,c)
	var ca := Geometry3D.get_closest_point_to_segment(Vector3.ZERO,c,a)
	return minf(ab.length(),minf(bc.length(),ca.length()))

func shell(rotor: Node3D) -> Vector2:
	var bounds := Vector2(INF,0)
	for mesh in rotor.get_children():
		if mesh.mesh is QuadMesh: continue
		var faces: PackedVector3Array = mesh.mesh.get_faces()
		for j in range(0,faces.size(),3):
			var a: Vector3 = mesh.transform*faces[j]
			var b: Vector3 = mesh.transform*faces[j+1]
			var c: Vector3 = mesh.transform*faces[j+2]
			bounds.x = minf(bounds.x,nearest(a,b,c))
			bounds.y = maxf(bounds.y,maxf(a.length(),maxf(b.length(),c.length())))
	assert(bounds.x<bounds.y)
	return bounds

# Each arm passes between the inclined orbits. Bound all rotating
# vertices by a swept tube and each fixed carrier by a capsule. Include
# the sample spacing in the capsule radius to cover the entire segment.
func check_carriers(axes: Array):
	var margin := INF
	for i in 3:
		var axis: Node3D = axes[i]
		var rotor: Node3D = axis.get_child(0)
		var r := 0.88+0.29*i
		for mesh in rotor.get_children():
			for v in mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				var p: Vector3 = mesh.transform*v
				assert(Vector2(p.slide(Vector3.UP).length()-r,p.y).length()<0.15)
		var arm: Node3D = axis.get_child(1)
		var wheel: Node3D = arm.find_child("OrbitWheel%d"%i,true,false)
		var a := Vector3(0,-0.098,0.54)
		var b := wheel.position-Vector3.UP*0.098
		for mesh in arm.get_children():
			if not mesh is MeshInstance3D: continue
			for v in mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				var p: Vector3 = mesh.transform*v
				assert(p.distance_to(Geometry3D.get_closest_point_to_segment(p,a,b))<0.06)
		var tire := shell(wheel).y
		assert(tire<0.11)
		var basis := axis.basis*arm.basis
		for k in 101:
			var center: Vector3 = basis*(wheel.position if k==100 else a.lerp(b,k/99.0))
			var radius := tire if k==100 else 0.06+a.distance_to(b)/198.0
			assert(center.slide(Vector3.UP).length()>0.14+radius)
			for j in 3:
				if i==j: continue
				var local: Vector3 = axes[j].basis.inverse()*center
				var gap := Vector2(local.slide(Vector3.UP).length()-(0.88+0.29*j),local.y).length()
				margin = minf(margin,gap-radius-0.15)
	print("Starwatch carriers | swept orbit clearance >= ",margin)
	assert(margin>0.05)

func check_orrery():
	var frame: Node3D = game.find_child("Armillary",true,false)
	var outer := 0.0
	var spindle := 0.0
	var pivot: Vector3
	var orbits := 0
	var axes := []
	for part in frame.get_children():
		if part is MeshInstance3D:
			for vertex in part.mesh.get_faces():
				var p: Vector3 = part.transform*vertex
				spindle = maxf(spindle,Vector2(p.x,p.z).length())
		elif part.get_child(0) is MeshInstance3D:
			pivot = part.position
			outer = shell(part).y
			print("Starwatch globe ",outer)
			assert(absf(outer-0.56)<0.001)
		else:
			assert(pivot.is_equal_approx(part.position))
			var band := shell(part.get_child(0))
			assert(band.x>outer+0.03 and band.y<pivot.y-0.03)
			# A circular orbit projects to an ellipse. Bound the short
			# radius from below even at the planet's thickest section.
			var height := 0.0
			for mesh in part.get_child(0).get_children():
				for vertex in mesh.mesh.get_faces():
					height = maxf(height,absf((mesh.transform*vertex).y))
			var radial := sqrt(band.x*band.x-height*height)*absf(part.basis.y.y)-height
			print("Starwatch orbit ",band," | spindle gap >= ",radial-spindle)
			assert(radial>spindle+0.03)
			outer = band.y
			axes.append(part)
			orbits += 1
	assert(orbits==3 and spindle>0.13)
	check_carriers(axes)

func check_clearance(cage: Node3D) -> float:
	var lifts = game.island.districts.lifts[5]
	var core = lifts[3][0].get_child(0)
	var sphere: MeshInstance3D = core.get_child(0)
	var radius := 0.0
	for vertex in sphere.mesh.get_faces():
		radius = maxf(radius,(sphere.transform*vertex).length())
	var bounds := shell(cage)
	print("Sun radius ",radius," | cage ",bounds)
	assert(radius>0.88 and bounds.x>radius+0.001 and bounds.y>1.2)
	var outer := bounds.y
	var cradle: Node3D = lifts[2][0].find_child("MeridianCradle",true,false)
	solar_spindle = game.find_child("SolarSpindle",true,false)
	var pole := -INF
	for v in solar_spindle.get_child(0).mesh.get_faces(): pole = maxf(pole,v.y)
	var socket := INF
	for part in cage.get_children():
		for v in part.mesh.get_faces(): socket = minf(socket,(part.transform*v).y)
	var seat := solar_spindle.to_global(Vector3.UP*pole)
	assert(absf(socket+0.949)<0.0001)
	var innermost := INF
	for axis in cradle.get_children():
		assert(axis.position.is_zero_approx())
		var band := shell(axis.get_child(0))
		innermost = minf(innermost,band.x)
		print("Meridian band ",band," | gap ",band.x-outer)
		assert(band.x>outer+0.03)
		outer = band.y
	assert(outer>2.1)
	# At the hand stop the outer frame is seated and the light is
	# half-grown. A reversal or an idle clutch must keep both still.
	var assembly = lifts[3][1]
	for step in 101:
		var travel := 0.5+step*0.005
		assembly.sample(travel)
		var scale: float = cage.get_parent().scale.x
		assert(scale>=core.scale.x)
		assert(cage.global_position.distance_to(core.global_position)<0.00001)
		assert(cage.to_global(Vector3.UP*socket).distance_to(seat)<0.00001)
		# The entire offset shell must clear even the innermost ring.
		assert(cage.global_position.distance_to(cradle.global_position)+scale*bounds.y<innermost-0.03)
		if step==50: assert(is_equal_approx(scale,1) and is_equal_approx(core.scale.x,0.5))
	assembly.sample(game.state.progress(8))
	return bounds.y

# Sweep the whole orbit with the fully raised Bell and moored airship.
# At close range an occupied sight line used to hide the entire roller.
func check_orbit():
	var wheel: Node3D = game.find_child("TrackWheel1",true,false)
	var before: Vector3 = game.focus
	var size: float = game.zoom
	var angle: float = game.pitch
	var heading: float = game.yaw
	var marker: Vector2 = game.screen_point(wheel.global_position)
	game.change_zoom(0.1,marker)
	assert(marker.distance_to(game.screen_point(wheel.global_position))<0.01)
	game.pitch = 0.28
	var peak := 0.0
	var previous := 0.0
	var min_gap := INF
	var samples := 0
	for i in 721:
		game.yaw = (i-360)*PI/360
		game.update_camera()
		var actual := asin(game.camera.basis.z.y)
		if i: peak = maxf(peak,absf(previous-actual))
		if i in [0,720]: assert(absf(actual-game.pitch)<0.0001)
		previous = actual
		var delta: Vector3 = game.island.ship.global_position-wheel.global_position
		if delta.dot(game.camera.basis.z)>0 and absf(delta.dot(game.camera.basis.x))<2.0:
			min_gap = minf(min_gap,-delta.dot(game.camera.basis.y))
			samples += 1
		# Hit testing must use the rendered ellipse even when the view lifts.
		var p: Vector2 = game.rim_center()+Vector2.DOWN*game.rim_radius()*sin(actual)
		assert(absf(game.rim_vector(p).length()-game.rim_radius())<0.001)
	print("Meridian orbit | closest ship ",min_gap," | peak step ",peak," | samples ",samples)
	assert(samples>10 and min_gap>2.0 and peak<0.015)
	game.pitch = angle
	game.yaw = heading
	game.zoom = size
	game.focus = before
	game.update_camera()

func cage_photo(name: String):
	if not gallery: return
	game.hud.queue_redraw()
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(gallery.path_join("sun-"+name+".png"))==OK)

func turn_cage(cage: Node3D):
	var s = game.state
	assert(game.dial_ready() and not game.rim_ready())
	var pick: Vector2 = game.dial_mark()
	var goal: Vector2 = game.dial_mark(s.dial_remaining(5)*0.5)
	assert(Rect2(0,105,1280,599).has_point(pick))
	assert(game.on_dial_handle(pick))
	var spoke: int = game.orbit_grip.spoke(game)
	var mark: Vector3 = Vector3.BACK.rotated(Vector3.UP,spoke*TAU/12)*game.Outer.spoke_radius(spoke)
	assert(game.screen_point(cage.to_global(mark)).distance_to(pick)<0.01)
	if pointer:
		pointer.show_at(pick,false)
		assert(pointer.is_visible_in_tree())
	await cage_photo("cage")
	button(pick,true)
	assert(game.turning_dial and s.couplings[4]==0)
	var start: float = s.shafts[4]
	var fork: float = s.turns[4][0]
	var idle: float = s.turns[4][1]
	var t := 0.0
	var peak := 0.0
	for i in 80:
		t += -0.06 if i>=8 and i<13 else 0.06
		var p: Vector2 = game.dial_mark(t-(s.shafts[4]-start)*0.5)
		move(p)
		if pointer: pointer.show_at(p,true)
		if not game.dial_ready(): break
		game._process(DT)
		var travel: float = s.shafts[4]-start
		assert(absf(travel-0.12*(i+1 if i<8 else maxi(8,i-9)))<0.0001)
		assert(absf(s.turns[4][0]-fork-travel/s.gearing(1))<0.0001)
		assert(s.turns[4][1]==idle and not s.couplings[4])
		assert(game.dial_mark(s.dial_remaining(5)*0.5).distance_to(goal)<0.01)
		if i<8 or i>=17:
			peak = maxf(peak,p.distance_to(game.screen_point(cage.to_global(mark))))
		if i==25: await cage_photo("grip")
		await sample(cage)
	assert(peak<0.01 and is_equal_approx(s.progress(8),s.CAGE_STOP))
	assert(s.couplings[4]==1 and s.turn_dial(TAU,5)==0)
	button(game.dial_mark(),false)
	if pointer: pointer.hide()
	game._process(0)
	assert(game.island.districts.outer.ignition<0.00001)
	await cage_photo("ignition")
	print("Sun cage peak projected error ",peak," px")

# Follow the working Sun into the first northern link, including the
# return trip. Opening the view alone must not place a paid order.
func check_gate():
	var s = game.state
	var map = game.north
	settle()
	game.update_camera()
	game._process(0)
	game.hud.mouse = Vector2.ZERO
	await cage_photo("city")
	var source: Vector2 = game.sun_point()
	assert(game.region==0 and game.hud.target(source)=="sun")
	var balance: float = s.brass
	button(source,true)
	button(source,false)
	assert(map.browsing and map.detail and map.selected==0)
	assert(s.brass==balance and s.north_site<0)
	var previous := source
	for i in 24:
		game.flight.custom_step(0.78/24)
		game.update_camera()
		game._process(0.78/24)
		var next: Vector2 = game.sun_point()
		assert(Rect2(42,130,1196,526).has_point(next))
		assert(next.distance_to(previous)<42,str([i,previous,next]))
		previous = next
		if gallery and i in [5,11,17]:
			# Do not count renderer time in the manually stepped flight.
			game.flight.set_speed_scale(0)
			await cage_photo("flight-%02d"%i)
			game.flight.set_speed_scale(1)
	settle()
	game.update_camera()
	game._process(0)
	await cage_photo("dawn")
	var grip: Vector2 = map.grip_point(game,-1)
	var gate: Vector2 = map.point(game,0)
	assert(grip.is_equal_approx(game.sun_point()))
	assert(grip.distance_to(gate)>250 and grip.y<695 and gate.y>105)
	button(grip,true)
	assert(map.held==0)
	move(gate)
	await cage_photo("join")
	button(gate,false)
	assert(s.north_site==0)
	map.action(game,"city")
	settle()
	game.update_camera()
	game._process(0)
	assert(not map.browsing and game.sun_point().distance_to(source)<0.1)
	assert(s.north_site==0)

func city_link():
	settle()
	game.update_camera()
	game._process(0)
	game.hud.mouse = Vector2.ZERO
	await cage_photo("offer")
	var s = game.state
	var map = game.north
	var source: Vector2 = game.sun_point().round()
	var gate: Vector2 = game.dawn_target().round()
	assert(game.dawn_drop(map.point(game,0)))
	print("City grip ",source," to ",gate)
	assert(game.dawn_visible())
	var cost: int = s.North.price(s,0)
	assert(game.hud.balance(cost-0.1)=="21,999" and game.hud.balance(cost)=="22,000")
	button(source,true)
	move(gate)
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	game._input(escape)
	button(gate,false)
	assert(not game.linking_dawn and not map.browsing and s.north_site<0)
	# The same gesture reserves an unfunded lift or pays just once.
	for cash in [cost-1,cost]:
		s.brass = cash
		for end in [source,gate+Vector2.DOWN*(game.dawn_radius()+2),gate]:
			button(source,true)
			assert(game.linking_dawn)
			move(source.lerp(gate,0.5))
			assert(not game.orbiting())
			if cash==cost and end==gate: await cage_photo("pull")
			move(end)
			assert(game.dawn_drop(end)==(end==gate))
			if end==gate: await cage_photo("pay" if cash==cost else "queue")
			assert(s.brass==cash and s.north_site<0)
			button(end,false)
			if end!=gate:
				assert(s.brass==cash and s.north_site<0 and not map.browsing)
		assert(map.browsing and map.detail and map.selected==0 and s.north_site==0)
		assert((s.north_left>0)==(cash==cost))
		assert(s.brass==(0 if cash==cost else cash))
		settle()
		game.update_camera()
		if cash==cost: await cage_photo("connected")
		map.action(game,"city")
		settle()
		s.north_site = -1
		s.north_left = 0
		map.before = -1
		game.update_camera()
		game._process(0)
	await dawn_routes(source,gate)

func dawn_routes(source: Vector2,gate: Vector2):
	var original = game.state
	var map = game.north
	for choice in [1,2]:
		var trial = original.simulation_copy()
		game.state = trial
		trial.shift(true)
		trial.couplings[4] = 2
		trial.brass = 52000
		button(source,true)
		move(game.dawn.center(choice))
		assert(game.linking_dawn and game.dawn.slot==choice)
		move(source)
		assert(game.dawn.slot==0)
		move(gate)
		game.dawn.refresh(trial)
		if choice==1: await cage_photo("stall")
		move(game.dawn.center(choice))
		move(game.dawn.center(3-choice))
		assert(game.dawn.slot==choice)
		move(gate)
		await cage_photo("timed" if choice==2 else "reduction")
		var quote = game.dawn.quotes[choice]
		var eta: float = quote.dawn_link
		assert(quote.dawn_capacity>quote.dawn_load and quote.dawn_load==15)
		assert(trial.brass==52000 and trial.drive and trial.north_site<0)
		button(gate,false)
		assert(trial.north_site==0 and trial.brass==30000 and not trial.drive)
		assert(trial.couplings[4]==choice and trial.dawn_return==(choice==2))
		settle()
		game.update_camera()
		game._process(0.)
		if choice==2: await cage_photo("timed-link")
		var cfg := ConfigFile.new()
		for key in trial.SAVE_KEYS: cfg.set_value("town",key,trial.get(key))
		var disk := ConfigFile.new()
		assert(disk.parse(cfg.encode_to_text())==OK)
		var saved = trial.get_script().new()
		saved.restore_config(disk,0.)
		assert(saved.dawn_return==trial.dawn_return)
		saved.advance_offline(eta-.001)
		assert(saved.north[0]==0 and saved.couplings[4]==choice)
		var angle: float = saved.shafts[4]
		saved.advance(.002)
		assert(saved.north[0]==1 and saved.north_site==-1 and saved.couplings[4]==1)
		assert(not saved.dawn_return and absf(saved.shafts[4]-angle)<.02)
		var replay = trial.simulation_copy()
		var elapsed := 0.
		while replay.north[0]<3 and elapsed<300:
			if replay.north_site<0: assert(replay.North.start(replay,0))
			replay.advance(.05)
			elapsed += .05
		print("Dawn ",choice," forecast ",quote.finish," replay ",elapsed," brass ",quote.balance," actual ",replay.brass)
		assert(replay.north[0]==3 and absf(elapsed-quote.finish)<.3)
		if choice==2:
			map.action(game,"overdrive")
			assert(not trial.dawn_return and trial.couplings[4]==2)
		map.action(game,"city")
		settle()
		game.state = original
		map.before = -1
		game.update_camera()
		game._process(0)

func check_resume():
	var s = game.state
	var map = game.north
	s.north_site = -1
	s.north_left = 0
	s.north[0] = 3
	assert(s.next_goal().contains("Forge or Mint"))
	game.act("sun")
	settle()
	assert(map.browsing and not map.detail)
	map.action(game,"city")
	settle()
	s.north[1] = 1
	s.north[2] = 2
	assert(s.next_goal().contains("Mint"))
	s.brass = 123
	assert(s.North.start(s,1) and s.north_left==0)
	assert(s.North.resume_site(s)==1)
	for stage in ["saving","building","resume"]:
		game.update_camera()
		game._process(0)
		game.hud.mouse = Vector2.ZERO
		await cage_photo("north-"+stage)
		var source: Vector2 = game.sun_point()
		var balance: float = s.brass
		button(source,true)
		button(source,false)
		settle()
		game.update_camera()
		game._process(0)
		assert(map.browsing and map.detail and map.selected==(2 if stage=="resume" else 1))
		assert(s.brass==balance)
		await cage_photo("north-"+stage+"-detail")
		map.action(game,"city")
		settle()
		if stage=="saving":
			s.brass = s.North.price(s,1)
			game._process(0.1)
			assert(s.north_left>0)
			game._process(3.0)
			assert(s.North.fraction(s,1)>0.01)
		elif stage=="building":
			s.north_site = -1
			s.north_left = 0
			s.north[1] = 3
	s.north[2] = 3
	assert(s.next_goal().contains("3 of 9"))
	s.north.fill(3)
	for level in 3:
		s.north[9] = level
		assert(s.North.resume_site(s)==9 and s.next_goal().contains("Crown"))
	s.north[9] = 3
	assert(s.North.resume_site(s)==-1 and s.next_goal().contains("Polar sky"))

# Hold the loaded drum exactly at the first cage pickup. Exclude the
# spoke itself from the ray test. Replay each drag from the same pose.
func cage_inputs():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	s.levels = [3,2,3,1]
	s.projects = [3,3,4,4,3]
	s.couplings = [1,1,1,1,0]
	s.brass = 86500
	game.island.populate(s)
	game.fly_to(5)
	settle()
	var d = game.island.districts
	var dock = d.docks[5]
	var line = d.lines[5]
	drag(line.origin,line.ports[0])
	s.jobs[8].left = 9.5
	s.shafts[4] = 28.5
	s.change_cam(8)
	game._process(0)
	var cage = game.find_child("SolarCage",true,false)
	var faces := PackedVector3Array()
	for mesh in dock.find_children("*","MeshInstance3D",true,false):
		if cage.is_ancestor_of(mesh): continue
		if not mesh.is_visible_in_tree() or mesh.mesh is QuadMesh: continue
		faces.append_array(mesh.global_transform*mesh.mesh.get_faces())
	var hull := TriangleMesh.new()
	assert(hull.create_from_faces(faces))
	var hidden := 0
	var count := 0
	var fork: float = s.turns[4][0]
	for j in 12:
		game.yaw = TAU*j/12
		for pitch in [0.28,0.6,1.0,1.35]:
			game.pitch = pitch
			game.update_camera()
			var dir: Vector3 = game.camera.basis.z
			var key: int = game.orbit_grip.spoke(game)
			var spoke: Vector3 = Vector3.BACK.rotated(Vector3.UP,key*TAU/12)*game.Outer.spoke_radius(key)
			var world: Vector3 = cage.to_global(spoke)
			assert(not hull.intersect_ray(world,dir))
			if hull.intersect_ray(cage.to_global(Vector3.BACK*game.Outer.SOLAR_INDEX),dir): hidden+=1
			var start: Vector2 = game.dial_mark()
			assert(start.distance_to(game.screen_point(world))<0.01)
			for hz in [30,60,120]:
				var frames := ceili(2.85*hz)
				for k in 5:
					var off := Vector2.ZERO if not k else 8*Vector2.from_angle(k*PI/2)
					var p := (start+off).round()
					game.refill_rim(1.0/hz)
					button(p,true)
					assert(game.ellipse_grip and s.couplings[4]==0)
					for i in range(1,frames+1):
						var t := float(i)/frames
						var point: Vector3 = cage.to_global(spoke.rotated(Vector3.UP,-2.85*t))
						p = (game.screen_point(point)+off*(1-t)).round()
						game.refill_rim(1.0/hz)
						game.drag_rim(p)
						if not game.turning_dial: break
					button(p,false)
					assert(is_equal_approx(s.progress(8),s.CAGE_STOP) and s.couplings[4]==1)
					assert(is_equal_approx(s.shafts[4],34.2))
					count += 1
					s.jobs[8].left = 9.5
					s.shafts[4] = 28.5
					s.turns[4][0] = fork
	assert(hidden>0 and count==720)
	# A flick to the target may spend only one frame. Holding still
	# after the slip must not wind the rest of the mechanism.
	game.refill_rim(1.0/60)
	button(game.dial_mark(),true)
	var end: Vector2 = game.dial_mark(2.85)
	move(end)
	var held: float = s.shafts[4]
	assert(held>28.5 and held<=28.5+8.0/60+0.00001)
	for i in 15:
		game.refill_rim(1.0/60)
		move(end)
		assert(s.shafts[4]==held)
	button(end,false)
	assert(s.couplings[4]==1)
	print("Cage | ",count," pixel strokes | 48 clear starts | fixed spoke hidden in ",hidden)
	game.free()

func focus_sun():
	var press := InputEventKey.new()
	press.pressed = true
	press.keycode = KEY_F
	game._input(press)
	settle()
	game.update_camera()

func run():
	cage_inputs()
	if film: DirAccess.make_dir_recursive_absolute(film)
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	check_orrery()
	var s = game.state
	s.muted = true
	s.levels = [3,2,3,1]
	s.projects = [3,3,4,4,3]
	s.couplings = [1,1,1,1,0]
	s.brass = 86500
	game.island.populate(s)
	game.act("home")
	game._process(4)
	game.fly_to(5)
	settle()
	assert(not is_same(game.hud.target(game.sun_point()),"sun"))
	check_orbit()
	game._process(0.01)
	var line = game.island.districts.lines[5]
	drag(line.origin,line.ports[1])
	game._process(6)
	assert(s.progress(8)>0.25 and s.progress(8)<0.5)
	drag(line.ports[1],line.origin)
	assert(not game.rim_ready())
	drag(line.origin,line.ports[1])
	for i in 240:
		if s.phase_index(8)==1: break
		game._process(DT)
	assert(s.hand_start(5)==0.5 and s.turn_rim(5,TAU)==0)
	var cage = game.find_child("SolarCage",true,false)
	var envelope := check_clearance(cage)
	var estimate: float = s.stage_seconds(5,1)
	var hub: Vector2 = game.screen_point(line.origin)
	var start_port: Vector2 = game.screen_point(line.ports[1])
	if film or gallery:
		assert(DisplayServer.get_name()!="headless")
		if gallery: DirAccess.make_dir_recursive_absolute(gallery)
		var overlay := CanvasLayer.new()
		overlay.layer = 100
		game.add_child(overlay)
		pointer = preload("res://tests/pointer.gd").new()
		overlay.add_child(pointer)
		pointer.show_at(start_port,false)
	for i in 18:
		game._process(DT)
		await sample(cage)
	await gesture(cage,start_port,hub,true)
	assert(game.rim_ready())
	var start: float = s.shafts[4]
	var work: float = s.progress(8)
	var input: float = s.turns[4][1]
	var angle := 2.85
	await gesture(cage,hub,point(angle),false)
	button(point(angle),true)
	assert(game.turning_rim==5)
	var probes := {43:"approach",44:"advance",54:"held",64:"retraced",65:"resume"}
	for i in 120:
		var before: float = s.shafts[4]
		var reverse := i>=45 and i<55
		angle += -0.1 if reverse else 0.1
		move(point(angle))
		if pointer: pointer.show_at(point(angle),true)
		game._process(DT)
		# Ten reverse steps followed by ten forward steps return to
		# the same tooth. Only the next step can move the shaft.
		if reverse: assert(s.shafts[4]==before)
		if i>=55 and i<65: assert(absf(s.shafts[4]-before)<0.00001)
		if i==65: assert(absf(s.shafts[4]-before-0.1)<0.00001)
		assert(is_equal_approx(s.turns[4][1]-input,(s.shafts[4]-start)/s.gearing(2)))
		assert(is_equal_approx(s.progress(8),work+(s.shafts[4]-start)/38))
		await sample(cage,probes.get(i,""))
	button(point(angle),false)
	assert(not game.rim_ready() and is_equal_approx(s.progress(8),0.75))
	await gesture(cage,point(angle),hub,false)
	await gesture(cage,hub,game.screen_point(line.ports[0]),true)
	if pointer: pointer.hide()
	assert(s.couplings[4]==1)
	var remaining: float = s.stage_seconds(5,1)
	assert(remaining<estimate-10)
	for i in 30:
		game._process(DT)
		await sample(cage)
	var previous: Dictionary = game.current_view()
	assert(game.district_roof_subject())
	focus_sun()
	assert(game.roof_focused and game.zoom<previous.zoom)
	assert(game.sun_point().distance_to(Vector2(640,400))<0.1)
	await turn_cage(cage)
	focus_sun()
	assert(not game.roof_focused and is_equal_approx(game.zoom,previous.zoom))
	assert(game.focus.is_equal_approx(previous.focus))
	# Exercise the powered tail in real time. Keep the stall and
	# recovery in the recording so the preview can be checked by eye.
	# Even a fully seated cage cannot ignite the Sun on a stalled fork.
	assert(s.fit(5,2))
	s.shift(true)
	for i in 24:
		game._process(DT)
		await sample(cage)
	assert(s.overloaded() and s.speed==0)
	var held: float = game.island.districts.outer.ignition
	assert(held<0.10)
	await cage_photo("blocked")
	await gesture(cage,start_port,game.screen_point(line.ports[0]),false)
	button(game.screen_point(line.ports[0]),true)
	for i in 18:
		var p: Vector2 = game.screen_point(line.ports[0]).lerp(hub,smoothstep(0,13,i))
		move(p)
		if pointer: pointer.show_at(p,true)
		game._process(DT)
		await sample(cage)
	assert(game.island.districts.outer.ignition==held)
	button(hub,false)
	if pointer: pointer.hide()
	assert(s.couplings[4]==1)
	game.act("shift")
	assert(not s.drive)
	var seconds: float = s.stage_seconds(5,1)
	assert(seconds<remaining*0.5)
	focus_sun()
	assert(game.roof_focused)
	var lit := false
	for i in 360:
		var before: float = s.shafts[4]
		var rotation: float = cage.rotation.y
		game._process(DT)
		await sample(cage)
		if s.jobs.has(8):
			var travel: float = (s.shafts[4]-before)*s.dial_ratio(5)
			assert(absf(angle_difference(cage.rotation.y,rotation)-travel)<0.0001)
			assert(absf(game.island.districts.outer.ignition-inverse_lerp(s.CAGE_STOP,1.0,s.progress(8)))<0.00001)
		if not lit and game.island.districts.outer.ignition>=0.58:
			assert(game.island.districts.outer.ignition<0.61)
			lit = true
			await cage_photo("lighting")
		if s.complete(5): break
	assert(lit)
	film = ""
	await cage_photo("lit")
	var notice: Rect2 = game.hud.notice_area()
	var center: Vector2 = game.sun_point()
	assert(notice.has_area())
	assert(center.distance_to(center.clamp(notice.position,notice.end))>2.18*800/game.zoom)
	assert(game.island.districts.outer.ignition==1.0)
	assert(s.complete(5))
	await sample(cage)
	await city_link()
	s.brass = 47000
	await check_gate()
	await check_resume()
	# The live name table must retain both baked roots until teardown.
	var streets = game.streets
	var skyline = game.north.dormant
	assert(game.get_node("Streets")==streets)
	assert(game.north.get_node("Skyline")==skyline)
	print("PASS: Sun core | cage radius %.3f | reduction %.2f s before, %.2f s after hand lift"%[envelope,estimate,remaining])
	game.free()
	assert(not is_instance_valid(streets) and not is_instance_valid(skyline))
	quit()
