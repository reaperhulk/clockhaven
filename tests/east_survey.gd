extends "res://tests/north_input.gd"

# Check the bearing flanges against each straight segment of the
# inner trim. Sample the widest legal street as well as the saved path.
func clearance(e,n: int,path: Array):
	var zones: PackedVector3Array = e.bearings(n,path)
	for f in [-1,1]:
		var last := Vector2(-11.9,3.55-.8)
		for j in range(1,15):
			var x := (j-7)*1.7
			var width: float = e.bank(zones,x,f)
			assert(width<=11.65 and (j!=14 or is_equal_approx(width,3.55)))
			var next := Vector2(x,width-.8)
			for p in zones:
				var center := Vector2(p.x,p.z*f)
				var nearest := Geometry2D.get_closest_point_to_segment(center,last,next)
				assert(nearest.distance_to(center)>1.48,str([n,p,j,nearest]))
			last = next

func run():
	if output: DirAccess.make_dir_recursive_absolute(output)
	game = load("res://main.tscn").instantiate()
	var s = game.chapters.load_start(game.survey,11)
	set_meta("chapter",[11,s,""])
	set_meta("playtest",true)
	root.add_child(game)
	game.set_process(false)
	map = game.north
	var v = map.sunline
	var e = v.east
	e.view(game,true)
	settle()
	assert(s.East.count(s)==40)
	for n in 40:
		var path: Array = s.fleet.east.routes[n]
		clearance(e,n,path)
		clearance(e,n,range(35).filter(func(i): return not s.East.blocked(n,i)))
		assert(e.bays[n].truss.get_child_count()==1)
		for i in path:
			var point: Vector2 = game.screen_point(e.root.to_global(e.tile(n,i)))
			assert(Rect2(0,90,1280,606).has_point(point),str([n,i,point]))
	await capture("city")
	print("Survey draws ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)," | primitives ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	e.view(game,false)
	settle()
	preload("res://tests/eastworks.gd").new().check(v)
	await capture("close")
	report_captures()
	print("PASS: Eastworks architecture")
	quit()
