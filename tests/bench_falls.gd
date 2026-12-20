extends "res://tests/north_input.gd"
## Repeat identical shaft samples in the restored Eastworks and Twinfalls.
## Times include joint updates and batch submission, excluding rendering.
const CANOPY := 12
var gears = preload("res://tests/eastworks.gd").new()
var pumps = preload("res://tests/twinfalls.gd").new()

const View = preload("res://twinfalls_view.gd")

# Measure in the actual sleeve frame, with +Y pointing out of the bore.
# The pin stays outside while the piston remains inside at both extremes.
func check_stroke(axis: Transform3D,slide: Vector3):
	var p := axis.inverse()*slide
	assert(Vector2(p.x,p.z).length()<.0001)
	assert(p.y-View.PIN_RADIUS>View.MOUTH+.1)
	var tip := p.y-View.ROD_REACH
	assert(tip>View.STOP+.1 and tip<View.MOUTH-.25)

func check_limits(v):
	assert(Vector2(.08,.085).length()<View.BORE*cos(PI/12.))
	var stroke = View.Stroke.new()
	for bank in v.falls.sites:
		for pump in bank.pumps:
			var center: Vector3 = pump.link[0].position+Vector3.UP*.11
			for phase in [0.,PI]:
				stroke.solve(0,-pump.axis.basis.y,center,phase)
				check_stroke(pump.axis,stroke.slide)

func check_wide(v):
	var f = v.falls
	assert(f.moving and f.batches.size()>f.moving.size())
	if DisplayServer.get_name()=="headless": return
	for batch in f.batches:
		assert(batch.visible and batch.live.size()==batch.parts.size())
		for i in batch.live.size():
			assert(batch.multimesh.get_instance_transform(i).is_equal_approx(batch.live[i].global_transform))
	var slots := [0,0]
	for item in v.east.wheels:
		var k: int = item[1]
		var tr: Transform3D = v.east.distant[k].multimesh.get_instance_transform(slots[k])
		assert(tr.origin.distance_to(item[0].position)<.0001)
		var angle: float = v.feed.back().rotation.y
		if k: angle = PI-PI/34.-angle
		assert(absf(angle_difference(tr.basis.get_euler().y,angle))<.0001)
		slots[k] += 1

func run():
	if output: DirAccess.make_dir_recursive_absolute(output)
	game = load("res://main.tscn").instantiate()
	var s = game.chapters.load_start(game.survey,CANOPY)
	assert(s!=null and s.Falls.count(s)==s.Falls.SIZE)
	set_meta("chapter",[CANOPY,s,""])
	set_meta("playtest",true)
	root.add_child(game)
	game.set_process(false)
	map = game.north
	settle()
	var v = map.sunline
	var last: Dictionary = map.road.bays[55]
	var origin: Vector3 = v.root.position
	assert(v.falls.sites.size()==s.Falls.LOCKS)
	check_limits(v)
	var initial: float = last.phase
	for wide in [false,true,false]:
		v.close = -6 if wide else -5
		var east := []
		var falls := []
		var start := []
		for j in 272:
			# Keep the angle unwrapped so fractional pump ratios stay in phase.
			var travel := TAU*4*smoothstep(16.,271.,float(j))
			var angle := initial+travel
			last.phase = angle
			v.feed.back().rotation.y = fmod(angle,TAU)
			if wide and j in [68,136]:
				v.root.position = origin+Vector3.UP if j==68 else origin
			var a := Time.get_ticks_usec()
			v.east.sync(v,map,s,fmod(angle,TAU))
			var b := Time.get_ticks_usec()
			v.falls.sync(v,map,s)
			var c := Time.get_ticks_usec()
			if j>=16:
				east.append(b-a)
				falls.append(c-b)
			var index := 0
			for bank in v.falls.sites:
				for pump in bank.pumps:
					check_stroke(pump.axis,pump.link[2].position)
					var actual: float = pump.pair[1].rotation.y
					if j==0: start.append(actual)
					var ratio: float = s.Falls.RATIOS[pump.setting]
					var expected: float = start[index]+travel*ratio*(-1. if pump.odd else 1.)
					assert(absf(angle_difference(expected,actual))<.00001)
					index += 1
			if j%17==0 or j==271:
				if wide: check_wide(v)
				else: gears.check(v)
				for n in v.falls.sites.size(): pumps.verify(v,s,n)
		east.sort()
		falls.sort()
		print("Update µs median / p95 | wide ",wide," | Eastworks ",east[128]," / ",east[243]," | Twinfalls ",falls[128]," / ",falls[243])
	last.phase = initial
	if output:
		for wide in [false,true]:
			v.falls.view(game,wide)
			settle()
			await capture("falls-wide" if wide else "falls-close")
	print("PASS: restored pump motion | ",v.east.wheels.size()," gears | ",v.falls.sites.size()*2," pumps")
	game.free()
	await process_frame
	quit()
