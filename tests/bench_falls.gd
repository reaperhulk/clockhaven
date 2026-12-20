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
	assert(p.y-View.COLLAR_END>View.MOUTH+.03)
	var tip := p.y-View.ROD_REACH
	assert(tip>View.STOP+.1 and tip<View.MOUTH-.25)

func check_limits(v):
	assert(View.PISTON_RADIUS+.03<View.BORE*cos(PI/12.))
	assert(View.COLLAR_START>View.PIN_RADIUS)
	assert(View.BEAM_BOTTOM>View.RAIL_TOP+.08)
	assert(View.PIER_Z+View.PIER_DEPTH*.5<View.RAIL_Z-View.RAIL_OFFSET-View.RAIL_WIDTH*.5)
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

# Sample the dark pin caps on the rendered frame. Predict their centers
# from crank phase and rod length independently of the linkage transforms.
func check_pixels(image: Image,center: Vector3,phase: float):
	var offset := Vector3.BACK.rotated(Vector3.UP,phase)*.42
	var reach := sqrt(2.1*2.1-offset.x*offset.x)-offset.z
	var crank := center+offset+Vector3.UP*.225
	var slide := center-Vector3.BACK*reach+Vector3.UP*.264
	for pin in [crank,slide]:
		var point := Vector2i(game.screen_point(pin))
		var hits := 0
		for dx in range(-2,3):
			for dy in range(-2,3):
				var pixel := image.get_pixelv(point+Vector2i(dx,dy))
				if pixel.v<.48 and pixel.b>pixel.r: hits += 1
		assert(hits>=21,str([phase,point,hits]))

# Turn the common shaft through a complete crank revolution. Inspect
# the moving rod and its actual sleeve at both limits and in between.
func inspect_pump(v,s):
	v.falls.view(game,false)
	settle()
	game.hud.visible = false
	var pump: Dictionary = v.falls.sites.back().pumps[0]
	var center: Vector3 = pump.link[0].global_position-Vector3.BACK*1.82
	game.zoom = 4.7
	game.yaw = PI*.43
	game.update_camera(center,.55)
	var drive: Dictionary = map.road.bays[55]
	var origin: float = drive.phase
	var start: float = pump.pair[1].rotation.y
	var ratio: float = s.Falls.RATIOS[pump.setting]*(-1. if pump.odd else 1.)
	var film := OS.get_environment("PUMP_FRAMES")
	if film: DirAccess.make_dir_recursive_absolute(film)
	var turns := 2 if film else 1
	var frames := 240 if film else 8
	print("Pump inspection | ",ratio," crank turns per shaft revolution")
	for j in frames:
		var target := TAU*j*turns/frames*signf(ratio)
		drive.phase = origin+(target-start)/ratio
		v.feed.back().rotation.y = fmod(drive.phase,TAU)
		v.east.sync(v,map,s,v.feed.back().rotation.y)
		v.falls.sync(v,map,s)
		assert(absf(angle_difference(target,pump.pair[1].rotation.y))<.00001)
		check_stroke(pump.axis,pump.link[2].position)
		if film:
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			check_pixels(image,pump.link[0].global_position,target)
			assert(image.save_jpg(film.path_join("%04d.jpg"%j),.98)==OK)
		else:
			await capture("piston-%d"%j)
			check_pixels(root.get_texture().get_image(),pump.link[0].global_position,target)
	drive.phase = origin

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
		await inspect_pump(v,s)
		report_captures()
	print("PASS: restored pump motion | ",v.east.wheels.size()," gears | ",v.falls.sites.size()*2," pumps")
	game.free()
	await process_frame
	quit()
