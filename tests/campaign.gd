extends SceneTree
const State = preload("res://kingdom.gd")

# Use the same commands and shaft integrator as the game. No cash injections.
const DIRECT = [0,0,1,0,1,4,4,4,2,2,2,5,5,5,3,6,6,6,6,7,7,7,7,8,8,8,8]
const TRADE = [0,0,1,0,1,0,1,0,1,1,4,4,4,2,2,2,2,2,5,5,5,3,7,7,7,7,6,6,6,6,8,8,8,8]

func campaign(route: Array, cadence: int, assist: bool) -> int:
	var s := State.new()
	var elapsed := 0
	var next_wind := 0
	for task in route:
		var paid := false
		while elapsed < 1800:
			if elapsed >= next_wind and (not paid or assist):
				s.wind()
				next_wind = elapsed+(1 if elapsed<5 else cadence)
			if not paid:
				paid = s.buy(task) if task<4 else s.invest(task-3,s.projects[task-4])
			s.advance(1.0)
			elapsed += 1
			if paid and s.jobs.is_empty(): break
		assert(paid and s.jobs.is_empty() and s.brass >= 0)
	assert(s.complete(5) and s.levels[3])
	return elapsed

func lift(fast: bool, heavy: bool) -> float:
	var s := State.new()
	s.levels = [3,2,0,0] if heavy else [1,0,0,0]
	s.brass = 5000
	s.shift(fast)
	if heavy:
		s.projects[0] = 3
		assert(s.buy(2))
	else:
		assert(s.buy(0))
	s.advance(3.0)
	return s.progress(2 if heavy else 0)

func transmission():
	assert(lift(true,false)>lift(false,false))
	assert(lift(true,true)<lift(false,true))
	var a := State.new()
	var b := State.new()
	for s in [a,b]:
		s.brass = 500
		s.levels = [2,0,0,0]
		assert(s.buy(0) and s.buy(1))
		assert(not s.buy(0) and not s.buy(1))
		s.advance(2.0)
		s.shift(true)
		s.wind()
	# One offline jump must reproduce two completion events and a change in load.
	a.advance(36)
	for i in 2160: b.advance(1.0/60)
	assert(a.levels == [3,1,0,0] and a.levels == b.levels)
	assert(a.jobs.is_empty() and b.jobs.is_empty())
	assert(absf(a.brass-b.brass)<0.00001)
	assert(absf(a.output_angle-b.output_angle)<0.00001)

# Rapid tapping used to pay on every input and could finish in five minutes.
func hammer(hz: int) -> float:
	var s := State.new()
	var ticks := 0
	for id in DIRECT:
		var paid := false
		while not paid or not s.jobs.is_empty():
			s.wind()
			s.advance(1.0/hz)
			ticks += 1
			assert(ticks < 1300*hz)
			if not paid:
				paid = s.buy(id) if id<4 else s.invest(id-3,s.projects[id-4])
	return float(ticks)/hz

func _initialize():
	var repeated := State.new()
	for j in 1000: repeated.wind()
	assert(repeated.brass == 12 and repeated.buy(0))
	for j in 1000: repeated.wind()
	assert(repeated.brass == 0 and repeated.speed == 0 and repeated.reserve == repeated.CAPACITY)
	var rapid := hammer(5)
	var extreme := hammer(60)
	print("Winding stress | 5 Hz ",rapid," | 60 Hz ",extreme)
	assert(extreme > 780 and absf(rapid-extreme) < 5)
	transmission()
	var direct := campaign(DIRECT,5,false)
	var trade := campaign(TRADE,5,false)
	var idle := campaign(DIRECT,1800,false)
	var active := campaign(DIRECT,3,true)
	print("Campaign seconds | direct ",direct," | trade ",trade," | hands-off ",idle," | assisted ",active)
	assert(direct in range(810,991) and trade in range(720,1000))
	assert(active < direct and idle > direct and idle < 1100)
	print("PASS: shaft load, concurrent construction, offline integration and four fresh campaigns")
	quit()
