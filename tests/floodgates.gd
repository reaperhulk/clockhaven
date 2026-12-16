extends "res://tests/bench.gd"
## Sweep the actual grip and the path ahead of it, then drive it through
## the regular pointer handlers. Run with a fresh XDG_DATA_HOME.
const Inspection = preload("res://tests/inspection.gd")
var shuttle: Node3D

func check_views():
	var s = game.state
	var paths := 0
	var blocked := 0
	var error := 0.0
	for rot in range(-180,180,5):
		for pitch in [0.28,0.35,0.68,0.85,1.09,1.40]:
			game.yaw = deg_to_rad(rot)
			game.pitch = pitch
			game.update_camera()
			for prog in [0.25,0.38,0.51,0.64,0.76]:
				s.jobs[6].left = s.jobs[6].angle*(1-prog)
				game._process(0)
				var pin := shuttle.to_global(Vector3.UP*0.248)
				var grip: Vector2 = game.screen_point(pin)
				if game.gate_blocked():
					assert(not game.on_gate(grip))
					blocked += 1
					continue
				paths += 1
				var ray: Vector3 = game.camera.basis.z
				for j in 5:
					var q := pin.lerp(game.gate_pin(s.GATE_STOP),j/4.0)
					assert(not Inspection.obscured(game.island,q+ray*32,q+ray*0.01),str([rot,pitch,prog,j,q]))
				error = maxf(error,grip.distance_to(game.gate_mark(prog)))
				assert(game.hud.target(grip)=="rim")
				button(grip,true)
				assert(game.gate_start>=0)
				game.abort_drag()
	assert(paths>1200 and blocked>0 and error<0.002)
	print("Floodgates | ",paths," clear paths, ",blocked," orbit hints, peak grip error ",error," px")

func check_deck():
	var map = game.island.districts
	var dock = map.docks[3]
	var panels := []
	for step in map.lifts[3][0][1].strokes:
		if step[0].has_meta("linear"): panels.append(step[0])
	assert(panels.size()==5)
	for j in range(251,1001):
		game.state.jobs[6].left = game.state.jobs[6].angle*(1-j/1000.0)
		map.sample_builds(game.state)
		var edge := -INF
		for panel in panels:
			if panel.visible:
				var lip: Vector3 = dock.to_local(panel.to_global(Vector3.BACK*0.61))
				edge = maxf(edge,lip.z)
		var bar: Vector3 = dock.to_local(shuttle.global_position)
		if j<=900: assert(absf(edge-bar.z)<0.02)
		else: assert(absf(edge-1.895)<0.001 and bar.z>=1.039)
	assert(absf(shuttle.position.z-1.04)<0.001)

func check_pull():
	var s = game.state
	var p: Vector2 = game.gate_mark(0.25)
	assert(game.gate_mark(s.GATE_STOP).distance_to(p)>90)
	button(p,true)
	assert(game.gate_start>=0)
	var motor: float = s.output_angle
	var initial: float = s.shafts[2]
	var funds: float = s.brass
	# Many packets in one draw must share one travel allowance.
	for j in 50: move(game.gate_mark(1))
	assert(s.shafts[2]>initial and s.shafts[2]-initial<=0.18)
	assert(s.output_angle==motor and s.brass==funds and not s.couplings[2])
	assert(game.hud.branch_status(3).begins_with("By hand"))
	var last: float = s.shafts[2]
	for j in 12:
		game._process(1.0/60)
		assert(s.shafts[2]-last<=0.175)
		last = s.shafts[2]
	move(p)
	game._process(0.1)
	assert(s.shafts[2]==last)
	var progress: float = s.progress(6)
	assert(absf(last-initial-(progress-0.25)*s.jobs[6].angle)<0.00001)
	assert(s.save_game()==OK)
	var loaded := State.new()
	loaded.restore()
	assert(loaded.couplings[2]==1 and loaded.progress(6)>=progress-0.00001)
	game.abort_drag()
	assert(s.couplings[2]==1 and game.gate_start<0)
	assert(s.uncouple(3))
	p = game.gate_mark(progress)
	button(p,true)
	move(game.gate_mark(0.45))
	button(game.gate_mark(0.45),false)
	assert(s.progress(6)>progress and not s.couplings[2])
	assert(game.hud.branch_status(3).begins_with("Paused"))
	assert(s.fit(3,2))
	game._process(1.0/60)
	var at: float = s.progress(6)
	button(game.gate_mark(at),true)
	for j in range(1,61):
		var aim: Vector2 = game.gate_mark(lerpf(at,s.GATE_STOP+.01,j/60.0))
		move(aim)
		game._process(1.0/60)
		if j>1 and game.gate_ready():
			var tip: Vector2 = game.screen_point(shuttle.to_global(Vector3.UP*0.248))
			assert(tip.distance_to(aim)<0.002,str([j,tip,aim,s.progress(6)]))
	button(game.gate_mark(s.GATE_STOP+.01),false)
	assert(s.couplings[2]==2 and s.progress(6)>=s.GATE_STOP-1e-8 and not game.gate_ready())
	assert(s.pull_gate(INF)==0 and s.pull_gate(1)==0)

func run():
	if FileAccess.file_exists(State.SAVE):
		printerr("Use a fresh XDG_DATA_HOME for this test.")
		quit(1)
		return
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.levels = [4,3,3,1]
	s.projects = [3,3,0,0,0]
	s.muted = true
	s.brass = 10000
	game.island.populate(s)
	game.act("home")
	game._process(3)
	game.fly_to(3)
	settle()
	game._process(0.01)
	shuttle = game.island.districts.docks[3].find_child("Sluice",true,false)
	assert(s.invest(3,0))
	assert(s.pull_gate(1)==0)
	s.jobs[6].left = s.jobs[6].angle*0.75
	check_pull()
	check_views()
	check_deck()
	print("PASS: floodgate visibility, stroke governor, save, reverse and clutch")
	quit()
