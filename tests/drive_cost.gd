extends SceneTree
## Fixed-step CPU timing. Capture rendered joint transforms outside the
## timed section so a faster but stale drive cannot look like a win.
const Bench = preload("res://benchmark.gd")
const FRAMES := 240
var game
var result := {}

func _initialize():
	call_deferred("run")

func measure(name: String):
	var city = game.island
	var s = game.state
	var times := PackedInt64Array()
	var poses := HashingContext.new()
	poses.start(HashingContext.HASH_SHA256)
	var count := 0
	for frame in FRAMES:
		if name=="winding" and frame%40==0: assert(s.wind())
		if name=="clutch":
			if frame==60: assert(s.uncouple(2))
			if frame==120: assert(s.fit(2,2))
			if frame==180: s.shift(true)
		var start := Time.get_ticks_usec()
		game._process(1.0/60)
		times.append(Time.get_ticks_usec()-start)
		var snapshot := PackedFloat32Array()
		for g in city.gears:
			snapshot.append(g[0].rotation.y)
		for face in city.clocks:
			snapshot.append(face.minute.rotation.y)
			snapshot.append(face.hour.rotation.y)
			for gear in face.wheels: snapshot.append(gear.rotation.y)
		for item in city.districts.spinners:
			if item[0].is_visible_in_tree():
				var q: Quaternion = item[0].quaternion
				snapshot.append_array(PackedFloat32Array([q.x,q.y,q.z,q.w]))
		poses.update(snapshot.to_byte_array())
		count += snapshot.size()
	times.sort()
	result[name] = {"median_us":(times[119]+times[120])/2.0,"p95_us":times[227],
		"peak_us":times[-1],"values":count,"sha256":poses.finish().hex_encode()}

func run():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	measure("starter")
	measure("winding")
	s.levels = [5,5,5,1]
	s.projects = [2,2,2,0,0]
	s.brass = 50000
	game.island.populate(s)
	game._process(1)
	assert(s.invest(2,2,1))
	game.island.sync_sections(s)
	measure("clutch")
	Bench.prepare_stage(game,"complete")
	measure("complete")
	check_restored()
	print("DRIVE ",JSON.stringify(result))
	quit()

# Compare the held pose with the raw shaft after rewinding the visuals
# and after replacing every district joint at the same recorded angle.
func check_restored():
	var city = game.island
	var s = game.state
	assert(s.jobs.is_empty())
	var saved: Array = s.shafts.duplicate()
	var face = city.clocks[0]
	var minute: float = face.minute.rotation.y
	city.tick(0,s,-0.9)
	assert(absf(angle_difference(face.minute.rotation.y,minute))>0.01)
	assert(s.shafts==saved)
	city.tick(0,s)
	assert(absf(angle_difference(face.minute.rotation.y,minute))<0.00001)
	var first = city.gears.filter(func(g): return g.size()>4)[0][0]
	var empty = preload("res://kingdom.gd").new()
	city.populate(empty)
	city.tick(0,empty)
	assert(not is_instance_valid(first))
	city.populate(s)
	for i in 2:
		city.tick(0,s)
		assert(absf(angle_difference(face.minute.rotation.y,minute))<0.00001)
		for g in city.gears:
			if g.size()<=4: continue
			var expected: float = saved[g[4]]*g[1]+g[2]
			assert(absf(angle_difference(g[0].rotation.y,expected))<0.00001)
