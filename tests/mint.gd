extends "res://tests/north_input.gd"

var recording := OS.get_cmdline_user_args().has("--record")

func check_cycle(table, fps: int, direction: int):
	var hits := [0,0]
	var origin := -8.0*TAU+0.112
	table.rotor_angle = origin
	for j in 2*fps:
		var previous: float = table.rotor_angle
		table.rotor_angle = origin+direction*TAU*(j+1)/(2*fps)
		var face: int = table.strike_since(previous)
		if face>=0:
			hits[face] += 1
			var bearing := PI/2 if face==0 else -PI/2
			var distance := fposmod(direction*(table.rotor_angle-bearing),TAU/table.stations)
			assert(distance<TAU/(2*fps)+1e-8)
			# Reconstruct the actual cam pose at the crossing between
			# samples. The other die only lands with an even table.
			var contact: float = table.rotor_angle-direction*distance
			assert(table.lift_at(bearing-contact)<1e-6)
			var opposite: float = table.lift_at(-bearing-contact)
			assert((opposite<1e-6)==(table.stations%2==0))
		assert(table.strike_since(table.rotor_angle)==-1)
	assert(hits==[table.stations,table.stations if table.stations%2 else 0])
	assert(table.strike_since(origin)==-1)

func check_trade(s):
	var trial = s.simulation_copy()
	trial.north.fill(0)
	trial.north[0] = 3
	var base: float = trial.rate()
	assert(base>0)
	for slot in [1,2]:
		trial.couplings[4] = slot
		for mask in 16:
			var total := 0.0
			var blanks := 0.0
			for k in 4:
				var i := 2*(k+1)
				trial.north[i] = 3 if mask & (1<<k) else 2
				if trial.north[i]==3: blanks += [6.0,8.0,4.0,7.2][k]
			assert(is_equal_approx(N.throughput(trial),blanks))
			for i in [2,4,6,8]:
				var income := N.table_income(trial,i)
				if trial.north[i]==2: assert(income==0)
				else:
					var work = map.sites[i].works
					var expected: float = work.stations*32.0/work.teeth
					assert(is_equal_approx(income*blanks,(trial.rate()-base)*expected))
				total += income
			assert(absf(total+base-trial.rate())<1e-6)
			if slot==1 and mask==1: assert(is_equal_approx(trial.rate()/base,1.25))
	trial.speed = 0.0
	assert(N.table_income(trial,2)==0)

func run():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	s.levels = [3,2,3,1]
	s.projects = [3,3,4,4,4]
	s.couplings.fill(1)
	s.north.fill(3)
	game.island.populate(s)
	game._process(3)
	map = game.north
	map.enter(game)
	settle()
	check_trade(s)
	for i in [2,4,6,8]:
		var table = map.sites[i].works
		for fps in [24,30,60,144]:
			for direction in [-1,1]: check_cycle(table,fps,direction)
		s.couplings[4] = 1
		if recording and i in [4,6]: continue
		map.selected = i
		map.frame(game,true)
		settle()
		s.muted = false
		var strikes := 0
		for j in 180:
			if j==85: key(KEY_2)
			var voice: int = game.voice
			var origin: float = table.rotor_angle
			game._process(1.0/30)
			var face: int = table.strike_since(origin)
			if voice!=game.voice:
				assert(face>=0 and game.sounds[voice].stream==map.DIES[face])
				strikes += 1
				if recording: print("Strike ",i," ",j," ",face)
			else: assert(face==-1)
			if recording: await process_frame
		assert(strikes>5)
		s.muted = true
		var muted: int = game.voice
		for j in 60: game._process(1.0/30)
		assert(game.voice==muted)
		print(N.NAMES[i]," | ",strikes," hits")
	if not recording:
		s.muted = false
		var voice: int = game.voice
		game.controls_open = true
		for j in 60: game._process(1.0/30)
		game.controls_open = false
		map.frame(game,false)
		settle()
		for j in 60: game._process(1.0/30)
		assert(game.voice==voice)
	print("PASS: coin dies and 32 trade combinations")
	game.free()
	await process_frame
	await create_timer(0.4).timeout
	quit()
