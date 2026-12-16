extends "res://tests/rim.gd"
## Exercise the powered winch on all four Cloudspire lifts with both gears.
## Reversal and rapid input must leave the motor and brass untouched.
var film := OS.get_environment("QUAY_FILM")
var frame := 0
var cursor

func sample(p: Vector2, held: bool):
	if not cursor: return
	cursor.show_at(p,held)
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_jpg(film.path_join("%03d.jpg"%frame),0.98)==OK)
	frame += 1

func quay(hz: int, slot: int):
	var s = game.state
	var dt := 1.0/hz
	assert(not game.dial_ready())
	for i in hz*50:
		game._process(dt)
		if game.dial_ready(): break
	assert(game.dial_ready() and s.progress(7)>=0.5)
	var gear: Node3D = game.island.districts.drives[4].rim
	var key: int = game.quay_key()
	var local := Vector3.BACK.rotated(Vector3.UP,key*TAU/6)*2.435+Vector3.UP*(0.335-gear.position.y)
	var target: Vector2 = game.dial_mark(s.dial_remaining(4)/6)
	for i in 6:
		game._process(dt)
		await sample(game.dial_mark(),false)
	var p: Vector2 = game.dial_mark()
	assert(game.hud.target(p)=="rim")
	button(p,true)
	assert(game.turning_dial and not s.couplings[3])
	var base: float = s.shafts[3]
	var motor: float = s.input_angle
	var before: float = s.brass
	for j in 30: move(game.dial_mark(0.02*j))
	assert(s.shafts[3]-base<=dt*4.0+1e-5 and s.input_angle==motor and s.brass==before)
	button(p,false)
	assert(s.couplings[3]==slot)
	game._process(dt)
	p = game.dial_mark()
	button(p,true)
	base = s.shafts[3]
	move(game.dial_mark(-0.1))
	move(p)
	assert(is_equal_approx(s.shafts[3],base))
	# Project an absolute pointer path. Integrating rounded screen samples
	# back into the next input introduces drift on fast displays.
	for j in hz*4:
		game._process(dt)
		assert(game.quay_key()==key)
		assert(game.screen_point(gear.to_global(local)).distance_to(game.dial_mark())<0.01)
		assert(target.distance_to(game.dial_mark(s.dial_remaining(4)/6))<0.01)
		await sample(p,true)
		var next: float = (j+1)*dt*3.0-(s.shafts[3]-base)
		p = game.dial_mark(minf(next,s.dial_remaining(4))/6)
		move(p)
		if not game.dial_ready(): break
		assert(absf(s.shafts[3]-base-(j+1)*dt*3.0)<0.0002)
	assert(is_equal_approx(s.progress(7),0.75) and s.couplings[3]==slot)
	assert(not game.turning_dial)
	button(p,false)
	for i in 8:
		game._process(dt)
		await sample(p,false)
	assert(s.progress(7)>0.75)

# Verify the actual gold outline even when the white grip is on top
# of it. The stop stays fixed through the last few pixels of hand travel.
func check_stop(target: Vector2, file: String):
	game.hud.queue_redraw()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	assert(image.save_png(file)==OK)
	var visible := 0
	var gold: Color = game.hud.GOLD
	for i in 24:
		var p := Vector2i(target+Vector2.from_angle(i*TAU/24)*6)
		var color := image.get_pixelv(p)
		if Vector3(color.r,color.g,color.b).distance_to(Vector3(gold.r,gold.g,gold.b))<0.15:
			visible += 1
	print("Gold stop ",visible,"/24 at ",game.dial_mark().distance_to(target)," px")
	assert(visible>=18)

# Seat the same rail before funding. The fourth stroke ends at the
# trade cam, where the mast takes over only after the bill is paid.
func planned_rail(hz: int):
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	s.levels = [3,2,3,1]
	s.projects = [3,3,0,0,0]
	game.island.populate(s)
	game._process(2)
	var dt := 1.0/hz
	var folder := OS.get_environment("QUAY_PLAN")
	if folder: DirAccess.make_dir_recursive_absolute(folder)
	for step in 4:
		game.fly_to(4)
		settle()
		var slot := 1+step%2
		assert(s.stage(4,slot))
		var price: int = s.order_price()
		s.brass = s.tooling_price(4)-1
		assert(s.turn_rim(4,100)>0 and not game.dial_ready())
		s.brass += 1
		game.island.sync_sections(s)
		game._process(0)
		assert(game.dial_ready())
		var rail: Node3D = game.island.districts.drives[4].rim
		var key: int = game.quay_key()
		var local := Vector3.BACK.rotated(Vector3.UP,key*TAU/6)*2.435+Vector3.UP*(0.335-rail.position.y)
		if step==3:
			local = Vector3.BACK.rotated(Vector3.UP,(key+0.25)*TAU/6)*2.43+Vector3.UP*(0.411-rail.position.y)
		var target: Vector2 = game.dial_mark(s.dial_remaining(4)/6)
		var start: float = s.shafts[3]
		var fork: float = s.turns[3][slot-1]
		var p: Vector2 = game.dial_mark()
		assert(game.hud.target(p)=="rim")
		if folder and hz==60:
			game.hud.queue_redraw()
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_png(folder.path_join("rail%d.png"%step))==OK)
		button(p,true)
		assert(game.turning_dial)
		var checked_stop := false
		for j in hz*2:
			game._process(dt)
			assert(game.quay_key()==key)
			assert(game.screen_point(rail.to_global(local)).distance_to(game.dial_mark())<0.01)
			assert(target.distance_to(game.dial_mark(s.dial_remaining(4)/6))<0.01)
			if folder and hz==60 and not checked_stop and game.dial_mark().distance_to(target)<10:
				await check_stop(target,folder.path_join("stop%d.png"%step))
				checked_stop = true
			var brass: float = s.brass
			p = game.dial_mark(minf(3*dt,s.dial_remaining(4))/6)
			move(p)
			assert(s.brass==brass)
			if hz==120 and j==15:
				s.brass = price
				game._process(dt)
				assert(game.turning_dial and not s.couplings[3] and s.jobs.has(7))
				assert(game.dial_mark().distance_to(p)<0.01)
			if not game.turning_dial: break
		if folder and hz==60: assert(checked_stop)
		button(p,false)
		if hz==120:
			assert(not game.turning_dial and s.couplings[3]==slot)
			assert(is_equal_approx(s.progress(7),s.tooling_stop(4)))
			assert(game.dial_ready()==(step==3))
		else:
			assert(not game.turning_dial and not game.dial_ready())
			var stop := 0.35 if step==3 else 0.4
			assert(is_equal_approx(s.progress(7),stop))
			assert(is_equal_approx(s.shafts[3]-start,(s.turns[3][slot-1]-fork)*s.gearing(slot)))
			s.cancel_order()
			assert(not game.dial_ready() and s.turn_dial(1.0,4)==0)
			assert(s.stage(4,slot) and is_equal_approx(s.progress(7),stop))
			s.brass = price
			var paid = s.simulation_copy()
			assert(paid.invest(4,step,slot) and paid.brass==0)
			paid.advance(dt)
			game._process(dt)
			assert(s.jobs.has(7) and s.progress(7)>=stop)
			assert(is_equal_approx(s.brass,paid.brass) and is_equal_approx(s.shafts[3],paid.shafts[3]))
			assert(s.phase_index(7)==int(step==3))
		game._process(100)
		assert(s.projects[3]==step+1)
	game.free()

func capture_paid(name: String):
	var folder := OS.get_environment("QUAY_PLAN")
	if not folder: return
	game.hud.timer = 0
	game.hud.queue_redraw()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(folder.path_join(name+".png"))==OK)

func paid_rail(hz: int, slot: int):
	var s = game.state
	var mast: bool = s.projects[3]==3
	var stop: float = s.tooling_stop(4)
	var target: Vector2 = game.dial_mark(s.dial_remaining(4)/6)
	var p: Vector2 = game.dial_mark()
	assert(game.dial_ready() and game.hud.target(p)=="rim")
	if hz==60: await capture_paid("paid%d"%s.projects[3])
	button(p,true)
	assert(game.turning_dial and not s.couplings[3])
	var initial: float = s.shafts[3]
	for i in 2*hz:
		game._process(1./hz)
		assert(target.distance_to(game.dial_mark(s.dial_remaining(4)/6))<.01)
		p = game.dial_mark(minf(3./hz,s.dial_remaining(4))/6)
		move(p)
		if not game.turning_dial: break
	assert(not game.turning_dial and s.couplings[3]==slot)
	assert(is_equal_approx(s.progress(7),stop) and game.dial_ready()==mast)
	assert(is_equal_approx(s.shafts[3]-initial,(stop-.25)*s.jobs[7].angle))
	if mast:
		if hz==60: await capture_paid("mast")
		move(game.dial_mark())
		assert(not game.turning_dial and s.couplings[3]==slot)
	button(p,false)

func run():
	for hz in [30,60,120]:
		await planned_rail(hz)
		game = preload("res://main.tscn").instantiate()
		game.benchmarking = true
		root.add_child(game)
		game.set_process(false)
		if film and hz==30:
			DirAccess.make_dir_recursive_absolute(film)
			cursor = preload("res://tests/pointer.gd").new()
			game.hud.add_child(cursor)
		var s = game.state
		s.muted = true
		s.levels = [3,2,3,1]
		s.projects = [3,3,4,0,0]
		s.brass = 500000
		game.island.populate(s)
		game._process(5)
		var dt: float = 1.0/hz
		for step in 4:
			game.fly_to(4)
			settle()
			var line = game.island.districts.lines[4]
			drag(line.origin,line.ports[step%2])
			game._process(dt)
			assert(s.jobs.has(7) and game.rim_ready())
			var p := 2.85
			var shaft: float = s.shafts[3]
			button(point(p),true)
			assert(game.turning_rim==4)
			var cash: float = s.brass
			var motor: float = s.input_angle
			move(point(p-0.2))
			move(point(p))
			assert(s.couplings[3]==step%2+1 and s.shafts[3]==shaft)
			for j in 32: move(point(p+(j+1)*0.2))
			assert(s.shafts[3]-shaft<=4.0*dt+0.00001 and s.couplings[3]==0)
			assert(s.brass==cash and s.input_angle==motor)
			var held: float = s.shafts[3]
			game._process(0.3)
			assert(s.shafts[3]==held and s.input_angle>motor)
			button(point(p+6.4),false)
			assert(s.couplings[3]==step%2+1)
			button(point(p),true)
			# Move at 2 rad/s. On alternating lifts coalesce samples
			# to 30 Hz even on a fast display.
			var stride := int(hz/30) if step%2 else 1
			for j in hz*5:
				game._process(dt)
				if (j+1)%stride: continue
				# The clutch opens only on the first positive movement.
				if j+1==stride: held = s.shafts[3]
				move(point(p+(j+1)*dt*2))
				if j<hz: assert(absf(s.shafts[3]-held-(j+1)*dt*2)<0.0001)
				if not game.rim_ready(): break
			button(point(p),false)
			assert(deployed(game.island.districts.lifts[4][step][0]))
			assert(is_equal_approx(s.progress(7),0.25) and s.couplings[3]==step%2+1)
			await paid_rail(hz,step%2+1)
			if step<3: await quay(hz,step%2+1)
			game._process(100)
			assert(s.projects[3]==step+1)
		cursor = null
		game.free()
	print("PASS: twelve Cloudspire takeovers and twelve rail plans")
	quit()
