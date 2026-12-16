extends "res://tests/parallel.gd"
## Click the machinery at its rendered height before and after a pause.
func visit_part(id: int, point3: Vector3):
	var p: Vector2 = game.screen_point(point3)
	assert(game.hud.target(p)=="visit"+str(id),"Missed bridge %d at %s, found %s"%[id,p,game.hud.target(p)])
	var funds: float = game.state.brass
	button(p,true)
	button(p,false)
	settle()
	assert(game.region==id and game.state.brass==funds)

# A clickable centre can still be buried behind the tower. Probe
# the visible top and both sides of the winding ring, including
# hardware that the overview draws with a MultiMesh.
func check_sightline(line):
	var picker = preload("res://orbit_pick.gd").new()
	var hub: Vector3 = line.origin+Vector3.UP*line.GRIP_Y
	for offset in [-line.GRIP_RADIUS,0.0,line.GRIP_RADIUS]:
		var point: Vector3 = hub+game.camera.global_basis.x*offset
		var hit: Vector3 = picker.pick(game.island,game.camera,game.screen_point(point))
		assert(hit.distance_to(point)<0.25,"Hidden bridge grip at %s, found %s"%[point,hit])

func check_map_drag(id: int, line):
	var s = game.state
	var hub: Vector2 = game.screen_point(line.origin+Vector3.UP*line.GRIP_Y)
	var pose: Transform3D = game.camera.transform
	var held: float = s.progress(id+3)
	var off := Vector2(78,180)
	var gear_point: Vector2 = game.screen_point(line.ports[1])
	# A camera gesture over the exact same pair must never select it.
	var pan := InputEventMouseButton.new()
	pan.button_index = MOUSE_BUTTON_LEFT
	pan.shift_pressed = true
	pan.pressed = true
	pan.position = hub
	game._input(pan)
	move(gear_point)
	assert(game.panning and not game.connected_drag)
	button(gear_point,false)
	assert(not game.region and not s.couplings[id-1])
	game.act("home")
	button(hub,true)
	move(gear_point)
	var key := InputEventKey.new()
	key.keycode = KEY_ESCAPE
	key.pressed = true
	game._input(key)
	button(gear_point,false)
	assert(not game.region and not game.connected_drag and not s.couplings[id-1])
	# Returning to the origin after a cancelled stroke is not a click.
	button(hub,true)
	move(off)
	move(hub)
	button(hub,false)
	assert(not game.region and not game.connected_drag and not s.couplings[id-1])
	for slot in [1,2]:
		for k in 2:
			var gear: Vector2 = game.screen_point(line.wheels[slot-1][k].global_position)
			var a := gear if k==0 else hub
			var b := hub if k==0 else gear
			button(a,true)
			assert(game.connected_drag==id and game.spare_pair==(slot if k==0 else 0))
			move(b)
			assert(game.map_drop(b)==slot)
			game._process(0)
			assert(is_equal_approx(line.shafts[slot-1].position.z,-0.035))
			assert(is_equal_approx(line.shafts[2-slot].position.z,-line.GAP))
			var gap: float = line.drums[slot-1].global_position.distance_to(line.plates[slot-1].global_position)
			assert(absf(gap-(0.0 if s.output_slot(id)==slot else 0.018))<0.00001)
			var map = game.island.districts
			if map.batched_stage and DisplayServer.get_name()!="headless":
				var checked := 0
				for batch in map.bridge_batches:
					for n in batch.live.size():
						var part = batch.live[n]
						if line.shafts[slot-1].is_ancestor_of(part) or line.plates[slot-1].is_ancestor_of(part):
							assert(batch.multimesh.get_instance_transform(n).is_equal_approx(part.global_transform))
							checked += 1
				assert(checked>0)
			if id==1 or id==5: await capture("preview-%d-%d-%d"%[id,slot,k])
			assert(s.progress(id+3)==held and not s.couplings[id-1])
			move(off)
			button(off,false)
			game._process(line.RETRACT_SECONDS*0.5)
			assert(is_equal_approx(line.shafts[slot-1].position.z,-(line.GAP+0.035)/2))
			game._process(line.RETRACT_SECONDS*0.5)
			assert(is_equal_approx(line.shafts[slot-1].position.z,-line.GAP))
			assert(not s.couplings[id-1] and not game.connected_drag)
			button(a,true)
			move(b)
			var funds: float = s.brass
			button(b,false)
			assert(not game.region and not game.connected_drag and s.brass==funds)
			assert(s.couplings[id-1]==slot and s.progress(id+3)==held)
			assert(game.camera.transform==pose)
			assert(s.uncouple(id))
	print("Map drag ",s.REGIONS[id]," | four connections and cancellations")

# Inspect a first-era hoist directly from the wide kingdom map. The
# camera may change but the flight must never fit a pair or spend brass.
func visit_lift(id: int, status: String, tag: bool):
	var s = game.state
	var map = game.north
	var funds: float = s.brass
	var progress: float = s.progress(id+3)
	var slot: int = s.couplings[id-1]
	game.act("kingdom")
	settle()
	game.update_camera()
	game._process(0)
	assert(map.browsing and map.dormant and not map.detail)
	var center: Vector2 = game.screen_point(game.region_point(id))
	var box: Rect2 = map.lift_tag(center,id)
	assert(map.lift_at(game,center)==id and map.lift_at(game,box.get_center())==id)
	assert(Rect2(0,90,1280,606).encloses(box))
	for i in 10: assert(not map.lift_at(game,map.point(game,i)))
	var info: Array = map.lift_hint(game.hud,id)
	assert(info[0].contains("brass" if status=="Planned" else status) and info[1].contains(s.REGIONS[id]))
	if status=="brass":
		assert(info[0].contains(s.job_name(id+3)) and info[0].contains("brass per turn"))
		assert(info[1].contains("plan"))
	if status=="rpm":
		assert(info[0].contains(game.hud.rpm_text(s.speed*s.ratio(s.drive)*s.gearing(slot)*60/TAU)))
		assert(info[0].contains("Load %.1f N·m"%s.lift_torque(id+3)))
	if status=="Stalled":
		assert(info[0].contains("available") and info[0].contains("needed") and info[1].contains("Reduction"))
	var p := box.get_center() if tag else center
	if status=="brass": await check_trace(id,p)
	if id==5 or (id==1 and status=="rpm"): await capture("kingdom-"+status,p)
	button(p,true)
	button(p,false)
	settle()
	assert(not map.browsing and game.region==id and game.district_framed)
	assert(s.brass==funds and s.progress(id+3)==progress and s.couplings[id-1]==slot)
	game.act("home")
	game._process(0)
	await process_frame
	await process_frame

# Measure the key at its actual projected hub, away from the HUD ring.
# Check the steep Meridian view as well as the two lateral pairs.
func check_trace(id: int, pointer: Vector2):
	var docks = game.island.districts
	var rendered := DisplayServer.get_name()!="headless"
	game.hud.mouse = Vector2.ZERO
	game._process(0)
	var before: Image
	var draws := 0
	if rendered:
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		before = root.get_texture().get_image()
		draws = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	game.hud.mouse = pointer
	game._process(0)
	assert(docks.traced_region==id)
	var originals: Dictionary = docks.trace_originals.duplicate()
	assert(originals.size()>=4)
	for part in originals: assert(part.material_override!=originals[part])
	if rendered:
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var after := root.get_texture().get_image()
		var hub := Vector2i(game.screen_point(docks.lines[id].origin))
		var gain := 0
		for y in range(hub.y-12,hub.y+13):
			for x in range(hub.x-12,hub.x+13):
				if after.get_pixel(x,y).b-before.get_pixel(x,y).b>0.3: gain += 1
		var change := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)-draws
		print("Bridge trace ",id," | hub pixels ",gain," | draw delta ",change)
		assert(gain>20 and change==0)
		if OS.get_environment("BRANCH_SHOTS"):
			assert(after.save_png(OS.get_environment("BRANCH_SHOTS").path_join("trace-%d.png"%id))==OK)
	game.hud.mouse = Vector2.ZERO
	game._process(0)
	assert(docks.traced_region==0 and docks.trace_originals.is_empty())
	for part in originals: assert(part.material_override==originals[part])

func check_bridge(id: int):
	var s = game.state
	s.muted = true
	s.levels = [[3,1,0,0],[3,2,1,0],[3,2,3,1],[3,2,3,1],[3,2,3,1]][id-1]
	s.projects = [[0,0,0,0,0],[3,0,0,0,0],[3,3,0,0,0],[3,3,0,0,0],[3,3,4,4,0]][id-1]
	game.island.populate(s)
	game.act("home")
	game._process(3.0)
	var line = game.island.districts.lines[id]
	check_sightline(line)
	for pair in line.wheels:
		for k in 2:
			game._process(0)
			await process_frame
			await process_frame
			visit_part(id,pair[k].global_position)
			game.act("home")
	s.brass = 0
	await visit_lift(id,"brass",id%2==1)
	await capture("open"+str(id))
	assert(game.hud.branch_status(id).begins_with("Plan"))
	visit_part(id,line.origin)
	drag(line.ports[0],line.origin)
	assert(s.order==id and s.jobs.is_empty())
	game.act("home")
	await capture("plan"+str(id))
	assert(game.hud.branch_status(id).begins_with("Planned"))
	await visit_lift(id,"Planned",true)
	s.brass = s.order_price()
	game._process(1.0)
	assert(s.jobs.has(id+3) and s.order==0)
	visit_part(id,line.origin)
	drag(line.ports[0],line.origin)
	assert(s.couplings[id-1]==0)
	game.act("home")
	await capture("paused"+str(id))
	assert(game.hud.branch_status(id).begins_with("Paused"))
	var held: float = s.progress(id+3)
	game._process(0.4)
	assert(s.progress(id+3)==held)
	assert(game.hud.timer<=0)
	await visit_lift(id,"Paused",false)
	await check_map_drag(id,line)
	visit_part(id,line.origin+Vector3.UP*line.GRIP_Y)
	var funds: float = s.brass
	drag(line.origin,line.ports[0])
	assert(s.couplings[id-1]==1 and s.brass==funds)
	game._process(0.5)
	assert(s.progress(id+3)>held and game.hud.branch_status(id).begins_with("Lifting"))
	await visit_lift(id,"rpm",true)
	print("Resumed ",s.REGIONS[id]," at ",held)

func check_sun():
	var s = game.state
	s.jobs.clear()
	s.projects[4] = 3
	s.brass = 90000
	s.shift(true)
	s.reserve = 0
	game.island.populate(s)
	game.act("home")
	assert(s.invest(5,3,2))
	game.island.sync_sections(s)
	game._process(1.0)
	assert(s.uncouple(5))
	var line = game.island.districts.lines[5]
	var hub: Vector2 = game.screen_point(line.origin+Vector3.UP*line.GRIP_Y)
	var gear: Vector2 = game.screen_point(line.ports[1])
	button(gear,true)
	move(hub)
	await capture("map-warning")
	assert(game.map_drop(hub)==2)
	var advice: String = game.hud.map_advice(5,2)
	assert(advice.begins_with("Stall at") and advice.contains("Reduction finishes"))
	var stop: int = game.hud.lift_paths[0][1].stop_percent
	button(hub,false)
	game._process(120)
	assert(s.overloaded() and s.speed==0 and floori(100*s.progress(8))==stop)
	var progress: float = s.progress(8)
	var funds: float = s.brass
	var pose: Transform3D = game.camera.transform
	move(Vector2(82,180))
	await capture("map-stop")
	assert(game.hud.stall_warning(s,0)[1].contains("coral hub"))
	await visit_lift(5,"Stalled",false)
	button(hub,true)
	move(gear)
	await capture("map-stalled")
	assert(game.hud.map_advice(5,2).begins_with("Overloaded"))
	assert(not game.map_drop(gear) and game.hud.map_option(5,0)==2)
	button(gear,false)
	assert(not game.region and s.couplings[4]==2)
	var active := gear
	gear = game.screen_point(line.ports[0])
	button(active,true)
	move(gear)
	assert(game.map_drop(gear)==1)
	var shift := InputEventKey.new()
	shift.pressed = true
	shift.keycode = KEY_X
	game._input(shift)
	game._process(0)
	assert(not game.connected_drag and not s.overloaded())
	button(gear,false)
	assert(s.couplings[4]==2 and not game.region)
	game._input(shift)
	button(gear,true)
	move(hub)
	assert(game.map_drop(hub)==1)
	move(Vector2(82,180))
	button(Vector2(82,180),false)
	assert(not game.region and s.couplings[4]==2)
	button(hub,true)
	move(gear)
	game._process(1)
	assert(s.couplings[4]==2 and s.progress(8)==progress and s.speed==0)
	await capture("map-restart")
	assert(game.hud.map_advice(5,1).contains("to finish"))
	button(gear,false)
	assert(s.couplings[4]==1 and s.progress(8)==progress and s.brass==funds)
	assert(not game.region and game.camera.transform==pose)
	game._process(1)
	assert(s.speed>0 and s.progress(8)>progress and not game.map_ready(5))
	await capture("map-running")
	game._process(120)
	assert(s.complete(5))
	print("Map warning | ",advice," | verified stall and recovery")

func check_chapter_routes():
	var s = preload("res://kingdom.gd").new()
	var map = game.north
	s.levels = [3,1,0,0]
	for district in [1,2]:
		assert(map.on_map(s,district) and not map.workshop_map(s))
		s.projects[district-1] = s.PROJECTS[district-1].size()
		assert(not map.on_map(s,district) and map.workshop_map(s))
		if district==1:
			assert("Brassworks" in map.bench_hint(s)[1])
			s.levels[1] = 2
			assert("Skyport" in map.bench_hint(s)[1])
			s.levels[2] = 1
		else:
			assert("Skyport" in map.bench_hint(s)[1])
			s.levels[2] = 3
			assert("Great Bell" in map.bench_hint(s)[1])
			s.levels[3] = 1
	assert(not map.workshop_map(s))
	for district in [3,4]:
		assert(map.on_map(s,district))
		for step in s.PROJECTS[district-1].size():
			s.projects[district-1] = step
			var offer: String = map.branch_offer(s,district)
			assert(offer.contains(str(s.PROJECT_COSTS[district-1][step])))
			assert(map.branch_reward(s,district).contains("+%.1f%%"%s.yield_bonus(district)))
		s.projects[district-1] += 1
		assert(not map.on_map(s,district))
	assert(map.on_map(s,5))

# Play the final Cloudspire delivery and all four Meridian lifts with
# the map already open. Preserve the player's custom pivot throughout.
func check_live_map():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	s.levels = [3,2,3,1]
	s.projects = [3,3,4,3,0]
	s.brass = 300000
	game.island.populate(s)
	game.act("home")
	game._process(3)
	game.automatic = false
	game.focus = Vector3(3,1,-2)
	game.zoom = 18.0
	game.update_camera()
	var origin: Transform3D = game.camera.transform
	var map = game.north
	map.enter(game)
	settle()
	game.update_camera()
	game._process(0)
	assert(game.zoom==56.0)
	for id in [4,5,5,5,5]:
		assert(s.invest(id,s.projects[id-1],1))
		game.island.sync_sections(s)
		# Finishing behind a control sheet must not steal the camera.
		game.controls_open = id==4
		var start: float = game.zoom
		game._process(120)
		assert(s.jobs.is_empty() and map.browsing)
		if id==4:
			assert(not game.flight or not game.flight.is_running())
			game.controls_open = false
			game._process(0)
		var target := 61.0 if s.complete(5) else 69.0
		if target!=start:
			assert(game.flight.is_running() and game.zoom==start)
			var flight: Tween = game.flight
			flight.custom_step(0.39)
			game._process(0)
			assert(game.zoom>minf(start,target) and game.zoom<maxf(start,target))
			assert(game.flight==flight)
			settle()
			game.update_camera()
			game._process(0)
		assert(is_equal_approx(game.zoom,target) and not game.flight.is_running())
		assert(is_equal_approx(game.pitch,0.925 if s.complete(5) else 1.19))
	map.action(game,"city")
	settle()
	game.update_camera()
	assert(not map.browsing and game.camera.transform.is_equal_approx(origin))
	assert(is_equal_approx(game.zoom,18.0))
	game.free()
	print("Map | live Meridian and Dawn Gate handoffs preserve the working pivot")

func run():
	check_live_map()
	for id in range(1,6):
		game = preload("res://main.tscn").instantiate()
		game.benchmarking = true
		root.add_child(game)
		game.set_process(false)
		if id==1: check_chapter_routes()
		await check_bridge(id)
		if id==5: await check_sun()
		game.free()
	print("PASS: overview visits through 20 gears and five hubs, plans, pauses and resumes")
	quit()
