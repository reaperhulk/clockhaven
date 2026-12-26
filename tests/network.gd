extends "res://tests/bench.gd"
const Train = preload("res://drive_train.gd")
var error := 0.0

func contact(first: Node3D, second: Node3D, a: int, b: int):
	var delta := second.global_position-first.global_position
	assert(absf(delta.y)<0.00001)
	assert(absf(delta.length()-(a+b)*2.326/58)<0.00001)
	var axis := atan2(delta.x,delta.z)
	var phase := a*(axis-first.global_rotation.y)+b*(axis+PI-second.global_rotation.y)
	error = maxf(error,absf(angle_difference(PI,phase)))
	assert(error<0.0001)

# Read the two outer corners of every engraved division from the
# baked support. The cyan zero points to the actual idler journal.
func check_register(branch, tick_radius: float):
	var arrays: Array = branch.support.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var direction: Vector3 = branch.support.to_local(branch.idler.global_position)
	var zero := atan2(direction.x,direction.z)
	var marks := {}
	for i in vertices.size():
		var v := vertices[i]
		if absf(v.y-0.323)>0.0001 or absf(Vector2(v.x,v.z).length()-tick_radius)>0.0001: continue
		if colors[i].g<0.5: continue
		var phase := angle_difference(zero,atan2(v.x,v.z))*38/TAU
		var tick := posmod(roundi(phase),38)
		assert((colors[i].b>0.8)==(tick==0))
		if not marks.has(tick): marks[tick] = []
		marks[tick].append(phase-roundf(phase))
	assert(marks.size()==38)
	for pair in marks.values():
		assert(pair.size()==2 and absf(pair[0]+pair[1])<0.0001)

# Sample the two supports from their first movement through fully
# seated gears. A final-pose contact check misses a floating journal.
func check_takeoffs(city, s):
	var trial = s.simulation_copy()
	var saved: float = city.motion
	var poses := 0
	for site in 3:
		var branch = city.takeoffs[site]
		check_register(branch,1.354 if site==0 else 1.370)
		var teeth := Train.idler_teeth(site)
		var journal: MeshInstance3D = branch.idler.get_parent().get_child(1)
		var ring: MeshInstance3D = branch.ring.get_child(0)
		var bore := INF
		for v in branch.post.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			bore = minf(bore,Vector2(v.x,v.z).length())
		assert(bore*cos(PI/12)>journal.mesh.top_radius+0.0019)
		trial.levels[site] = 0
		trial.jobs[site] = {"angle":10.0,"left":10.0}
		var rising := false
		var engaged := false
		for j in range(280,561):
			var t := j/1000.0
			trial.jobs[site].left = 10.0*(1-t)
			city.motion = saved+10.0*t
			city.drive_takeoffs(trial)
			if not branch.assembly.visible: continue
			var post: AABB = branch.post.global_transform*branch.post.get_aabb()
			var support: AABB = branch.support.global_transform*branch.support.get_aabb()
			assert(absf(post.position.y-0.0195)<0.00001)
			assert(absf(support.position.y-(0.163 if site==0 else 0.271))<0.00001)
			if not branch.wheels.visible:
				assert(not engaged)
				rising = true
				continue
			assert(rising)
			engaged = true
			var shaft: AABB = journal.global_transform*journal.get_aabb()
			assert(shaft.position.y>=post.position.y and shaft.position.y<post.end.y)
			assert(shaft.end.y>post.end.y)
			var race: AABB = ring.global_transform*ring.get_aabb()
			assert(race.position.y>support.end.y and race.position.y-support.end.y<0.0071)
			contact(city.core_wheel,branch.idler,40,teeth)
			contact(branch.idler,branch.ring,teeth,38)
			poses += 1
		assert(engaged)
		trial.jobs.erase(site)
		trial.levels[site] = s.levels[site]
	city.motion = saved
	city.drive_takeoffs(s)
	print("Workshop bearings | ",poses," supported mesh poses")

# Sample the assembled coupling on every available spindle. The top
# wheel follows the shaft while a planned wheel can still move by hand.
func check_coupling(city,s):
	var t = s.simulation_copy()
	var motion: float = city.motion
	var least := INF
	var samples := 0
	for site in 2:
		t.bridge_gears = [site+3]
		for level in range(1+site,6):
			t.levels[site] = level
			t.workshop_order = site if level<5 else -1
			city.drive_roofs(t)
			var part: MeshInstance3D = city.roof_coupling
			assert(part.visible)
			var bounds: AABB = part.mesh.get_aabb()
			var upper := part.position.y+bounds.end.y
			var axle = city.spindle_axle if not site else city.works_axles[0]
			assert(upper<axle.position.y+axle.scale.y*.5)
			if level<5:
				var next: MeshInstance3D = city.mill_wheels[level-1] if not site else city.works_pairs[level-1][0]
				var gap := next.position.y+next.mesh.get_aabb().position.y-upper
				assert(gap>0.,str([site,level,gap]))
				least = minf(least,gap)
			var phase: float = part.global_rotation.y
			for i in 120:
				t.seated[site] = .01*i if level<5 else 0.
				city.motion = motion+TAU*i/120.
				city.drive_roofs(t)
				assert(absf(wrapf(part.global_rotation.y-phase+(city.motion-motion)*t.local_ratio(site),-PI,PI))<.00001)
				samples += 1
			t.seated[site] = 0.
			city.motion = motion
		t.levels[site] = s.levels[site]
	city.drive_roofs(s)
	assert(not city.roof_coupling.visible)
	print("Bridge coupling | ",samples," poses | minimum next wheel gap ",least)

func run():
	var train: Train = Train.build(true,1)
	assert(is_equal_approx(train.speeds[Train.MILL_WHEEL],-1.0))
	assert(is_equal_approx(train.available(Train.MILL_WHEEL,3),3))
	train.clutch(Train.ARBOR,false)
	assert(train.speeds[Train.MILL_PINION]==0 and train.speeds[Train.MILL_WHEEL]==0)
	assert(train.speeds[Train.JACK]!=0 and train.speeds[Train.DRUM]!=0)
	train.clutch(Train.ARBOR,true)
	assert(is_equal_approx(train.speeds[Train.PRESS],2.0))
	train.clutch(Train.ARBOR+1,false)
	assert(train.speeds[Train.PRESS]==0 and train.available(Train.PRESS,3)==0)
	assert(train.speeds[Train.MILL_WHEEL]!=0 and train.speeds[Train.JACK]!=0)
	train.clutch(Train.ARBOR+1,true)
	assert(is_equal_approx(train.speeds[Train.ROOF],-train.speeds[Train.DRUM]/3))
	assert(is_equal_approx(train.available(Train.ROOF,3),3*train.available(Train.DRUM,3)))
	var worm := train.worm(Train.DRUM,2,48)
	var track := train.roller(worm,0.08,1.6)
	assert(is_equal_approx(train.speeds[track],-1.0/360))
	assert(is_equal_approx(train.available(track,3),1080))
	assert(is_equal_approx(train.reflected_load(track,1080),3))
	assert(is_equal_approx(train.speeds[worm],1.0/18))
	assert(is_equal_approx(train.available(worm,3),54))
	assert(is_equal_approx(train.reflected_load(worm,54),3))
	train.clutch(Train.BELT,false)
	assert(train.speeds[Train.RACE]==0 and train.available(Train.BRANCH,3)==0)
	assert(train.speeds[Train.CENTER]!=0 and train.speeds[Train.MILL_WHEEL]!=0)
	train.clutch(Train.BELT,true)
	assert(train.speeds[Train.BELT]==train.speeds[Train.OUTPUT] and train.speeds[Train.BRANCH]!=0)
	train.clutch(Train.RACE,false)
	assert(train.speeds[Train.ROOF]==0 and train.available(Train.ROOF,3)==0)
	assert(train.speeds[track]==0 and train.available(track,3)==0)
	assert(train.speeds[worm]==0 and train.available(worm,3)==0 and train.speeds[Train.CENTER]!=0)
	train.clutch(Train.OUTPUT,false)
	for i in range(1,train.steps.size()): assert(train.speeds[i]==0)
	train.clutch(Train.OUTPUT,true)
	assert(train.speeds[Train.ARBOR]!=0 and train.speeds[worm]==0)

	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	check_loads()
	var s = game.state
	s.levels = [3,2,1,0]
	s.muted = true
	s.brass = 100000
	s.projects[0] = 2
	game.island.populate(s)
	game._process(1)
	check_takeoffs(game.island,s)
	check_coupling(game.island,s)
	var core: Node3D = game.island.core_wheel
	var prior := []
	for branch in game.island.takeoffs: prior.append(branch.ring.rotation.y)
	for i in 480:
		var output: float = s.output_angle
		if i==120: s.shift(true)
		if i==240: s.wind()
		game._process(1.0/60)
		contact(game.island.deck_pinion,core,18,40)
		for site in 3:
			var parts = game.island.takeoffs[site]
			var teeth := 12 if site==2 else 15
			contact(core,parts.idler,40,teeth)
			contact(parts.idler,parts.ring,teeth,38)
			# One fixed graduation passes per output pinion tooth.
			var travel := angle_difference(prior[site],parts.ring.rotation.y)
			assert(absf(38*travel-18*(s.output_angle-output))<0.0001)
			prior[site] = parts.ring.rotation.y
	print("114 fixed divisions | 1,440 collar steps across shift and wind")
	assert(s.drum_capacity(1,2)==4 and s.drum_capacity(1,1)==9)
	assert(s.drum_capacity(1,2,false)==8 and s.drum_capacity(1,1,false)==18)
	assert(s.drive and s.drum_capacity(1,0)==0)
	assert(s.invest(1,2,2))
	assert(s.drum_capacity(1,2)==4 and s.drum_capacity(1,1)==9)
	game._process(4)
	assert(s.overloaded() and s.speed==0 and is_inf(s.stage_seconds(1,2)))
	assert(s.torque()==6)
	assert("Reduction" in game.hud.stall_warning(s,1)[1])
	assert("Sunwheel" in game.hud.stall_warning(s,0)[0])
	var position: float = s.progress(4)
	var money: float = s.brass
	var phase := core.rotation.y
	# Stop the second bridge halfway through seating its pinion. Even
	# an offline interval must leave the cap and tower exactly there.
	var map = game.island.districts
	var pin: Node3D = map.pinions[2]
	var line = map.lines[2]
	map.deploying[2] = s.output_angle-0.43/map.CAM_RATIO
	game._process(0)
	var head: Transform3D = line.head.global_transform
	var gear := pin.global_transform
	assert(pin.scale.y>0.5 and pin.scale.y<1 and line.base.visible)
	game._process(28800)
	assert(head.is_equal_approx(line.head.global_transform) and gear.is_equal_approx(pin.global_transform))
	assert(s.progress(4)==position and s.brass==money and core.rotation.y==phase)
	assert(s.fit(1,1))
	var peak := 0.0
	for i in 60:
		var previous := pin.rotation.y
		var ring: float = game.island.distribution.rotation.y
		game._process(1.0/60)
		var travel := angle_difference(previous,pin.rotation.y)
		var drive := angle_difference(ring,game.island.distribution.rotation.y)
		peak = maxf(peak,absf(18*travel+144*drive))
		assert(absf(angle_difference(pin.rotation.y,line.head.rotation.y))<0.00001)
		assert(line.housing.rotation.y==0)
	assert(pin.scale.y==1 and line.base.scale.y>0.1 and peak<0.0001)
	print("Starwatch pickup | stall, restart and rise | peak mesh step error ",peak)
	assert(s.progress(4)>position and s.brass>money)
	assert(s.uncouple(1))
	position = s.progress(4)
	phase = core.rotation.y
	game._process(2)
	assert(s.progress(4)==position and core.rotation.y!=phase)
	var dock = game.island.districts.drives[1]
	var start_pin: Vector3 = dock.pinion.basis.z
	var start_rim: Vector3 = dock.rim.basis.z
	var motor: float = s.output_angle
	var hand: float = s.turn_rim(1,0.75)
	game._process(0)
	assert(hand>0 and s.output_angle==motor)
	assert(absf(start_pin.signed_angle_to(dock.pinion.basis.z,Vector3.UP)-hand)<0.00001)
	assert(absf(start_rim.signed_angle_to(dock.rim.basis.z,Vector3.UP)+hand*12/52)<0.00001)
	check_lanes()
	for instances in [false,true]:
		check_full_stall(instances)
		check_dock_trains()
	print("PASS: six live meshes | peak phase ",error," rad | stall, restart, clutch and worm reduction")
	quit()

# Sample every visible transform, including meshes outside the primary
# train. A wall-clock animation on a remote rotor must fail this check.
func check_full_stall(instances: bool):
	game.free()
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	game.island.districts.compare_instances = instances
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	s.levels = [3,2,3,1]
	s.projects = [3,3,4,4,3]
	s.couplings = [1,2,1,2,2]
	s.brass = 150000
	game.island.populate(s)
	game._process(12)
	s.shift(true)
	assert(s.invest(5,3,2))
	game._process(120)
	assert(s.overloaded() and s.speed==0 and s.phase_index(8)==1)
	var map = game.island.districts
	assert(not map.group_repeated and map.repeated.is_empty()!=instances)
	assert(map.casting_groups.is_empty())
	map.overview_mode(true,instances)
	check_bridges()
	map.overview_mode(false)
	for batch in map.repeated:
		assert(not batch.visible and batch.live.is_empty())
		for part in batch.parts: assert(part.visible)
	map.overview_mode(true,instances)
	check_bridges()
	var still := {}
	for node in game.island.find_children("*","Node3D",true,false):
		if node.is_visible_in_tree(): still[node] = node.global_transform
	for i in 13:
		game._process(0.137)
		check_bridges()
		for node in still:
			assert(node.global_transform.is_equal_approx(still[node]),str(node.get_path()))
	s.shift(false)
	game._process(0.5)
	var active := 0
	for node in still:
		if not node.global_transform.is_equal_approx(still[node]): active += 1
	assert(active>100 and s.speed>0)
	print("Sun core stall held ",still.size()," transforms, restarted ",active)

# Every comparison in the stage panel must predict the sign of
# acceleration at rest, even when two other drums share the motor.
func check_loads():
	var checked := 0
	var recoveries := 0
	var saved = game.state
	var forecasts := 0
	var multiple := 0
	for fast in [false,true]:
		for a in 3:
			for b in 3:
				for c in 3:
					var s := State.new()
					s.levels = [3,2,3,1]
					s.projects = [2,1,2,0,0]
					s.brass = 20000
					s.drive = fast
					for region in [1,2,3]:
						assert(s.invest(region,s.projects[region-1]))
						var job: Dictionary = s.jobs[region+3]
						if region>1:
							job.left = job.handoff
							assert(s.change_cam(region+3))
					s.couplings = [a,b,c,0,0]
					# Compare every tap prompt with a physical step after fitting
					# Reduction, keeping both of the neighboring loads in place.
					for site in [1,2,3]:
						var reduced = s.simulation_copy()
						assert(reduced.fit(site,1))
						reduced.advance(1.0/120)
						var restart: bool = s.couplings[site-1]==2 and s.overloaded() and reduced.speed>0
						assert(s.can_tap_reduction(site)==restart)
						assert(not reduced.can_tap_reduction(site))
					if fast and a==2 and b==2 and c==2:
						# Main Torque alone still stalls all three in overdrive.
						var options = s.compare_pairs(3)
						assert(is_inf(options.torque_time.y))
						assert(is_finite(options.torque_time.x))
						assert(not s.recovery(3).restart)
					if s.overloaded():
						game.state = s
						for region in [1,2,3]:
							var slot: int = s.couplings[region-1]
							if not slot: continue
							var hint: Array = game.north.lift_hint(game.hud,region)
							assert(hint[0].contains(s.REGIONS[region]))
							if not fast: continue
							var quote: Array = game.north.stall_hint(game.hud,region,true)
							var trial = s.simulation_copy()
							trial.shift(false)
							var need: float = trial.holding(trial.jobs[region+3].drag)
							var supply: float = trial.drum_capacity(region,slot)
							var amount: String = game.hud.torque_format(supply,need)%supply
							assert(quote[1].contains(amount+" N·m"))
							trial.advance(1.0/120)
							assert(quote[1].contains("restarts")==(trial.speed>0))
							assert(quote[1].contains("first step")==(trial.speed==0))
							if trial.speed==0: multiple += 1
							forecasts += 1
						for view in 4:
							check_recovery(s.simulation_copy(),view)
							recoveries += 1
					for region in [1,2,3]:
						for slot in [1,2]:
							for shifted in [false,true]:
								var trial = s.simulation_copy()
								var gear: bool = not fast if shifted else fast
								var capacity: float = s.drum_capacity(region,slot,gear)
								trial.shift(gear)
								assert(trial.fit(region,slot))
								assert(is_equal_approx(capacity,trial.drum_capacity(region,slot)))
								trial.advance(0.025)
								assert((trial.speed>0)==(capacity>s.holding(s.jobs[region+3].drag)))
								checked += 1
	game.state = saved
	assert(multiple>0 and forecasts>multiple)
	print("Map shift forecasts ",forecasts," | further adjustments ",multiple)
	print("Drum forecasts from rest ",checked)
	assert(recoveries>0)
	print("Stalled load combinations and views ",recoveries)

# The turntable must remain on the underside of the deck, even when
# deployment pauses. Check the baked hulls, including their shoes.
func check_lanes():
	var s = game.state
	var city = game.island
	var map = city.districts
	assert(not map.sky_lanes.visible)
	s.levels[2] = 3
	map.refresh(s,true)
	assert(map.unfolding and map.sky_lanes.get_parent()==city.distribution)
	var origin: float = s.output_angle
	var originals: Dictionary = map.lane_finish.originals.duplicate()
	for part in map.sky_lanes.find_children("*","MeshInstance3D",true,false):
		assert(originals.has(part))
	var bounds := AABB()
	for part in map.fleet[0].get_children():
		if part is MeshInstance3D and not part.mesh is QuadMesh:
			bounds = bounds.merge(part.transform*part.get_aabb())
	assert(absf(bounds.position.y-(map.HULL_BASE-map.SHOE))<0.00001)
	for i in 101:
		s.output_angle = origin+map.LANE_STROKE*i/100.0
		city.tick(0,s)
		assert(absf(map.sky_lanes.global_position.y-city.KEEL_Y)<0.00001)
		var boat: Node3D = map.fleet[0]
		var pose := boat.global_transform
		city.tick(3.0,s)
		assert(boat.global_transform.is_equal_approx(pose))
		if i<100:
			assert(is_equal_approx(map.lane_finish.travel,i*i/10000.0))
			for part in originals:
				var paint = part.material_override
				assert(paint!=originals[part])
				if paint is ShaderMaterial:
					assert(is_equal_approx(paint.get_shader_parameter("saturation"),smoothstep(0,10000,i*i)))
		if not boat.visible: continue
		var bottom: Vector3 = boat.to_global(Vector3.UP*bounds.position.y)
		var top: Vector3 = boat.to_global(Vector3.UP*bounds.end.y)
		var rail: Vector3 = map.sky_lanes.to_global(Vector3.UP*(map.RAIL_Y+map.RAIL_HEIGHT/2))
		assert(absf(bottom.y-rail.y)<0.00001)
		if top.y>city.KEEL_Y:
			assert(bottom.slide(Vector3.UP).length()+bounds.position.z>6.3)
	assert(not map.lane_finish)
	for part in originals: assert(part.material_override==originals[part])
	assert(not map.unfolding and map.sky_lanes.scale.is_equal_approx(Vector3.ONE))
	# Sample the actual rail and spoke meshes under each mounting shoe.
	for vessel in map.fleet:
		var highest := -INF
		for part in map.sky_lanes.get_children():
			if not part is MeshInstance3D: continue
			var local: Transform3D = vessel.transform.affine_inverse()*part.transform
			for surface in part.mesh.get_surface_count():
				for vertex in part.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
					var v: Vector3 = local*vertex
					if absf(v.x)<=0.31 and absf(v.z)<=0.17:
						highest = maxf(highest,v.y)
		assert(absf(highest-bounds.position.y)<0.00001,str(highest))
	for i in 361:
		s.output_angle = origin+TAU*8*i/360.0
		city.tick(0,s)
		for j in 2:
			var pos: Vector3 = map.fleet[j].global_position.slide(Vector3.UP)
			var expected: Vector3 = city.ring_point(s.output_angle/8+PI*j,map.LANE_RADIUS)
			assert(pos.distance_to(expected)<0.00001)
	print("Sky lanes | 101 lift positions, 361 paired vessel positions on the 18:144 race")

# Measure motion on rendered joints after a real stall, restart, clutch
# release and ratio change. The shaft turns about local Z, the gears
# about Y. Read the basis so an Euler wrap cannot mask a skipped tooth.
func check_dock_trains():
	var s = game.state
	var drives: Dictionary = game.island.districts.drives
	var worst := 0.0
	var offsets := {}
	var travel := {}
	for id in drives:
		var d = drives[id]
		offsets[id] = (d.pinion.global_position-d.rim.global_position)
		travel[id] = 0.0
	for frame in 180:
		if frame==35: assert(s.uncouple(5))
		if frame==85: assert(s.fit(5,1))
		var before := {}
		for id in drives:
			var d = drives[id]
			before[id] = [s.shafts[id-1],d.rod.basis.x,d.pinion.basis.z,d.rim.basis.z]
		game._process(1.0/[30,60,144][frame%3])
		check_bridges()
		for id in drives:
			var d = drives[id]
			var prev: Array = before[id]
			var delta: float = s.shafts[id-1]-prev[0]
			if id==5 and frame>=35 and frame<85: assert(delta==0)
			travel[id] += delta
			var rod: float = prev[1].signed_angle_to(d.rod.basis.x,Vector3.BACK)
			var pin: float = prev[2].signed_angle_to(d.pinion.basis.z,Vector3.UP)
			var rim: float = prev[3].signed_angle_to(d.rim.basis.z,Vector3.UP)
			assert(absf(rod+delta)<0.00001 and absf(pin-delta)<0.00001)
			assert(absf(rim+delta*12/d.teeth)<0.00001)
			var line: Vector3 = d.pinion.global_position-d.rim.global_position
			assert(line.is_equal_approx(offsets[id]) and absf(line.y)<0.00001)
			assert(absf(line.length()-d.pitch*(1+12.0/d.teeth))<0.00001)
			var a := atan2(line.x,line.z)
			var phase: float = d.teeth*(a-d.rim.global_rotation.y)+12*(a+PI-d.pinion.global_rotation.y)
			worst = maxf(worst,absf(angle_difference(phase,PI)))
	for distance in travel.values(): assert(distance>0.2)
	assert(worst<0.0001)
	print("Five dock drives | 900 samples | max contact error ",worst," rad")

# Use acceleration from the live integrator to verify each recommended
# action. Multiple shifts may be needed before the pawl lifts.
func check_recovery(s, view: int):
	for step in 8:
		var plan = s.recovery(view)
		assert(plan.region>0 and s.couplings[plan.region-1])
		var load: float = s.gravity()*s.ratio(s.drive)
		if plan.main:
			assert(s.drive)
			s.shift(false)
		elif plan.release:
			assert(s.uncouple(plan.region))
		else:
			assert(s.fit(plan.region,1))
		assert(s.gravity()*s.ratio(s.drive)<load)
		s.advance(1.0/120)
		assert((s.speed>0)==plan.restart)
		if s.speed>0: return
	assert(false,"Could not restart connected loads")

# The renderer must see the same joint poses during a stall, recovery,
# clutch release and ratio change. Dummy rendering has no GPU readback.
func check_bridges():
	var map = game.island.districts
	assert(map.batched_stage==map.stage and map.stage>0)
	var count := 0
	var saved := 0
	for batch in map.repeated:
		var exposed := true
		for part in batch.parts:
			if not part.get_parent().is_visible_in_tree(): exposed = false
			assert(part.visible!=batch.visible)
		assert(batch.visible==exposed)
		if batch.visible: saved += batch.parts.size()-1
	assert(saved>=30 if map.group_repeated else map.repeated.is_empty())
	for batch in map.bridge_batches+map.repeated:
		if not batch.visible and batch in map.repeated: continue
		assert(batch.visible and batch.live.size()==batch.parts.size())
		assert(batch.multimesh.visible_instance_count==batch.live.size())
		for i in batch.live.size():
			var part: MeshInstance3D = batch.live[i]
			assert(not part.visible and part.mesh==batch.multimesh.mesh)
			if DisplayServer.get_name()!="headless":
				var pose: Transform3D = batch.global_transform*batch.multimesh.get_instance_transform(i)
				assert(pose.is_equal_approx(part.global_transform))
			count += 1
	assert(count>=50)
