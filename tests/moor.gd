extends "res://tests/rim.gd"
## Exercise the powered winch on all four Cloudspire lifts with both gears.
## Reversal and rapid input must leave the motor and brass untouched.
func run():
	for hz in [30,60,120]:
		game = preload("res://main.tscn").instantiate()
		game.benchmarking = true
		root.add_child(game)
		game.set_process(false)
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
			game._process(100)
			assert(s.projects[3]==step+1)
		game.free()
	print("PASS: twelve Cloudspire takeovers")
	quit()
