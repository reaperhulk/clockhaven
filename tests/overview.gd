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
	await capture("open"+str(id))
	assert(game.hud.branch_status(id).begins_with("Plan"))
	visit_part(id,line.origin)
	drag(line.ports[0],line.origin)
	assert(s.order==id and s.jobs.is_empty())
	game.act("home")
	await capture("plan"+str(id))
	assert(game.hud.branch_status(id).begins_with("Planned"))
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
	visit_part(id,line.origin+Vector3.UP*line.GRIP_Y)
	var funds: float = s.brass
	drag(line.origin,line.ports[0])
	assert(s.couplings[id-1]==1 and s.brass==funds)
	game._process(0.5)
	assert(s.progress(id+3)>held and game.hud.branch_status(id).begins_with("Lifting"))
	print("Resumed ",s.REGIONS[id]," at ",held)

func run():
	for id in range(1,6):
		game = preload("res://main.tscn").instantiate()
		game.benchmarking = true
		root.add_child(game)
		game.set_process(false)
		await check_bridge(id)
		game.free()
	print("PASS: overview visits through 20 gears and five hubs, plans, pauses and resumes")
	quit()
