extends "res://tests/rim.gd"
## Verify the projected contact against both spinning shaft ends.
var film := OS.get_environment("AXLE_FILM")
var frame := 0
var cursor
var tips := {}
var peak := 0.0

func mark(side: int) -> Vector2:
	return game.screen_point(tips[side].to_global(Vector3.UP*side*1.51))

func sample(p: Vector2, down := false):
	game.hud.mouse = p
	cursor.show_at(p,down)
	game._process(1.0/30)
	var s = game.state
	for side in tips:
		assert(tips[side].is_visible_in_tree())
		assert(absf(angle_difference(tips[side].rotation.y,-s.shafts[2]/2))<0.0001)
		var guide: Vector2 = game.gate_mark(s.progress(6),side)
		peak = maxf(peak,mark(side).distance_to(guide))
		assert(peak<0.002)
	if film:
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_jpg(film.path_join("%03d.jpg"%frame),0.98)==OK)
		frame += 1

func check_payment(s):
	var trial = s.simulation_copy()
	trial.cancel_order()
	assert(trial.slide_axle(1)==0 and trial.stage(3,2))
	trial.brass = trial.order_price()-0.1
	var angle: float = trial.shafts[2]
	trial.advance(0.5,3)
	assert(trial.jobs.has(6) and not trial.couplings[2] and trial.shafts[2]==angle)
	trial.release_rim(3)
	assert(trial.couplings[2]==2 and not trial.phase_index(6))
	assert(trial.slide_axle(1)>0 and trial.phase_index(6) and trial.couplings[2]==2)

func run():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	if film: DirAccess.make_dir_recursive_absolute(film)
	var s = game.state
	s.muted = true
	s.levels = [3,2,3,1]
	s.projects = [3,3,2,0,0]
	s.couplings = [1,1,0,0,0]
	game.island.populate(s)
	game.act("home")
	game._process(3)
	game.fly_to(3)
	settle()
	var dock: Node3D = game.island.districts.docks[3]
	for spindle in dock.find_children("Spindle","Node3D",true,false):
		tips[signi(roundi(dock.to_local(spindle.global_position).x))] = spindle
	assert(tips.size()==2)
	cursor = preload("res://tests/pointer.gd").new()
	game.hud.add_child(cursor)
	s.brass = s.AXLE_ALIGN_PRICE-1
	assert(s.stage(3,1) and s.turn_rim(3,8)>0)
	game._process(0)
	assert(not game.gate_ready() and s.slide_axle(1)==0)
	s.brass = s.AXLE_ALIGN_PRICE
	var staged = s.simulation_copy()
	var saved_brass: float = staged.brass
	assert(staged.slide_axle(1)>0 and is_equal_approx(staged.progress(6),s.AXLE_ALIGN))
	assert(staged.brass==saved_brass and staged.slide_axle(1)==0)
	staged.cancel_order()
	assert(staged.stage(3,2) and staged.next_tool_price(3)==s.AXLE_JOIN_PRICE)
	staged.brass = s.AXLE_JOIN_PRICE-1
	assert(staged.slide_axle(1)==0)
	staged.brass += 1
	assert(staged.slide_axle(1)>0 and staged.phase_index(6)==1)
	s.brass = s.AXLE_JOIN_PRICE
	assert(game.gate_ready() and not game.gate_blocked())
	var pose := Vector2(game.yaw,game.pitch)
	for pitch in [0.35,0.85,1.30]:
		for heading in range(0,360,5):
			game.pitch = pitch
			game.yaw = deg_to_rad(heading)
			game.update_camera()
			for side in [-1,1]:
				var visible: bool = game.axle_clear(side)
				assert(game.on_gate(mark(side))==visible)
				if heading==25 and pitch==0.85 and side==1: assert(not visible)
				if heading==0 and pitch==1.30: assert(visible)
	game.yaw = pose.x
	game.pitch = pose.y
	game.update_camera()
	var center: Vector2 = game.gate_mark(0.5)
	var p := center+Vector2(0,80)
	for side in [-1,1]:
		var start := mark(side)
		var origin := p
		for i in 18:
			p = origin.lerp(start,(i+1)/18.0)
			await sample(p)
		assert(game.on_gate(p))
		button(p,true)
		assert(game.axle_side==side)
		for i in 30:
			p = start.lerp(center,(i+1)/(60.0 if side==-1 else 30.0))
			move(p)
			await sample(p,true)
			if i<25: assert(p.distance_to(mark(side))<0.01)
		if side==-1:
			check_payment(s)
			var before: float = s.progress(6)
			var mid := p
			for i in 9:
				p = mid.lerp(start,(i+1)/9.0)
				move(p)
				await sample(p,true)
			assert(s.progress(6)==before)
		else:
			for i in 8: await sample(p,true)
		button(p,false)
	assert(s.order==3 and s.phase_index(6)==1 and not s.jobs.has(6))
	assert(mark(1).distance_to(mark(-1))<0.002 and s.slide_axle(1)==0)
	for i in 24: await sample(p+Vector2(i*3,i*2))
	var plan = s.compare_plan()
	for slot in [1,2]:
		var trial = s.simulation_copy()
		assert(trial.stage(3,slot))
		trial.advance(plan.funding.x+0.01)
		assert(trial.phase_index(6)==1 and trial.jobs[6].drag==s.LIFTS[2][2][3])
		assert(trial.turn_rim(3,1,true)>0)
	game._process(plan.times[0]+1)
	settle()
	assert(s.projects[2]==3 and is_equal_approx(game.pitch,0.68))
	s.brass = 0
	assert(s.stage(3,1) and s.next_tool_price(3)==4900)
	assert(s.turn_rim(3,10)>0)
	var late = s.simulation_copy()
	late.brass = s.CASTING_PRICE
	assert(late.pull_paddle(TAU)>0 and is_equal_approx(late.progress(6),s.CASTING_STOP))
	for stop in [s.JOURNAL_STOP,s.CARRIER_STOP,s.CASTING_STOP]:
		var price: int = s.next_tool_price(3)
		assert(price=={s.JOURNAL_STOP:4900,s.CARRIER_STOP:7250,s.CASTING_STOP:9600}[stop])
		s.brass = price-1
		game._process(0)
		assert(not game.paddle_ready() and s.pull_paddle(1)==0)
		await snapshot("wait",stop)
		s.brass += 1
		game._process(0)
		assert(game.paddle_ready())
		await snapshot("ready",stop)
		var path: PackedVector2Array = game.hud.paddle_path()
		assert(path.size()==25 and game.hud.target(path[0])=="rim")
		button(path[0],true)
		assert(game.pulling_paddle)
		for i in range(1,path.size()):
			game._process(1.0/24)
			var balance: float = s.brass
			move(path[i])
			assert(s.brass==balance)
			if i==5: check_payment_paddle(s)
		button(path[-1],false)
		assert(not game.pulling_paddle and is_equal_approx(s.progress(6),stop))
		assert(s.pull_paddle(1)==0)
		var held: float = s.shafts[2]
		s.cancel_order()
		assert(s.stage(3,1) and is_equal_approx(s.progress(6),stop) and s.shafts[2]==held)
		game._process(0)
		await snapshot("held",stop)
	assert(is_equal_approx(s.shafts[2],late.shafts[2]))
	s.brass = s.order_price()
	game._process(0.01)
	assert(game.paddle_ready() and s.couplings[2]==1)
	print("PASS: Tidal axle | guide error ",peak," px, reversal, payment and wheel handoff")
	quit()

func check_payment_paddle(s):
	var trial = s.simulation_copy()
	var angle: float = trial.shafts[2]
	trial.brass = trial.order_price()-0.1
	trial.advance(0.5,3)
	assert(trial.jobs.has(6) and not trial.couplings[2] and trial.shafts[2]==angle)
	assert(trial.pull_paddle(TAU)>0 and trial.couplings[2]==1)
	assert(is_equal_approx(trial.progress(6),trial.PADDLE_STOP))

func snapshot(label: String, stop: float):
	var folder := OS.get_environment("PADDLE_STILLS")
	if not folder: return
	await RenderingServer.frame_post_draw
	var path := folder.path_join("%s-%d.png" % [label,roundi(100*stop)])
	assert(root.get_texture().get_image().save_png(path)==OK)
