extends "res://tests/choices.gd"
## Exercise the pre-payment clutch via real screen coordinates.
func snapshot(id: String):
	if gallery: await photo(id)
	else:
		game.hud.queue_redraw()
		await process_frame
		await process_frame

func run():
	if gallery: DirAccess.make_dir_recursive_absolute(gallery)
	for trial in 3:
		var j := trial % 2
		game = preload("res://main.tscn").instantiate()
		game.benchmarking = true
		root.add_child(game)
		game.set_process(false)
		var s = game.state
		s.levels = [3,2,0,0]
		if trial==2: s.projects = [2,0,0,0,0]
		s.muted = true
		s.speed = s.steady_speed(false)
		game.island.populate(s)
		game.fly_to(1)
		settle()
		var line = game.island.districts.lines[1]
		drag(line.origin,line.ports[j])
		game._process(.2)
		await snapshot("plan"+str(trial))
		assert(game.hud.hits.has("payment_pair") and s.ordered_slot==j+1)
		var pin = line.positioners[j]
		assert(pin.visible and pin.mesh==line.selector_castings[0])
		var first: Vector2 = game.screen_point(line.wheels[j][0].global_position)
		var second: Vector2 = game.screen_point(line.wheels[j][1].global_position)
		var phase: float = line.wheels[j][0].rotation.y
		button(first,true)
		button(first,false)
		game._process(.1)
		await snapshot("armed"+str(trial))
		assert(s.drive and s.payment_shift and s.order==1 and not s.couplings[0])
		assert(pin.mesh==line.selector_castings[line.PAYMENT_CAP])
		assert(line.wheels[j][0].rotation.y==phase)
		var label: Vector2 = game.hud.hits.payment_pair.get_center()
		button(label,true)
		move(label+Vector2(20,0))
		move(label)
		button(label,false)
		assert(s.payment_shift)
		button(label,true)
		button(label,false)
		assert(not s.payment_shift and not s.drive)
		button(second,true)
		button(second,false)
		assert(s.payment_shift)
		drag(line.wheels[j][0].global_position,line.origin)
		assert(not s.order and not s.drive and not s.payment_shift)
		drag(line.origin,line.ports[j])
		game._process(.1)
		button(first,true)
		button(first,false)
		assert(s.payment_shift)
		game._process(.1)
		game.hud.lift_times(s,1)
		button(first,true)
		s.advance(game.hud.funding.x+.01)
		button(first,false)
		assert(s.jobs.has(4) and not s.payment_shift and not s.drive)
		assert(s.couplings[0]==j+1 and not s.cam_slot(1))
		game._process(.1)
		await snapshot("paid"+str(trial))
		assert(pin.mesh==line.selector_castings[1] and not game.hud.hits.has("payment_pair"))
		game.free()
	print("PASS: payment pair, label, drag cancellation and funded handoff")
	quit()
