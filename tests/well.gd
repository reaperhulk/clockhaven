extends "res://tests/rim.gd"
## Check a full revolution at every height. The runners can cross the
## bore only once all four axle tips have cleared the deck.
func run():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	s.levels = [3,2,3,1]
	s.projects = [1,1,0,1,0]
	s.couplings = [1,1,0,0,0]
	s.brass = 30000
	game.island.populate(s)
	game.act("home")
	game._process(4)
	var map = game.island.districts
	var dock: Node3D = map.docks[3]
	var hub: Node3D = dock.get_node("Socket")
	var jack: Node3D = dock.get_node("Jack")
	var foundation: Node3D = map.lifts[3][0][0]
	var radius := 0.0
	var rear := INF
	var bottom := INF
	var top := -INF
	for part in hub.find_children("*","MeshInstance3D",true,false):
		var pose: Transform3D = hub.global_transform.affine_inverse()*part.global_transform
		var wheel: bool = part.get_parent().has_meta("joint") and part.get_parent()!=hub
		for vertex in part.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			var p: Vector3 = pose*vertex
			var r := Vector2(vertex.x,vertex.z).length() if wheel else 0.0
			var center := pose.origin if wheel else p
			radius = maxf(radius,Vector2(center.x,center.z).length()+r)
			rear = minf(rear,center.z-r)
			top = maxf(top,p.y)
			bottom = minf(bottom,p.y)
	var wall: float = map.outer.BORE*cos(PI/32)-radius
	assert(wall>0.04)
	assert(is_equal_approx(hub.position.y,0.24))
	assert(s.invest(3,0,1))
	var last := hub.position.y
	var clearance := INF
	var samples := 0
	while s.jobs.has(6):
		assert(hub.visible and hub.position.y<=last+1e-5)
		last = hub.position.y
		assert(absf(jack.position.y+jack.scale.y-hub.position.y-bottom)<0.0001)
		for part in foundation.find_children("*","MeshInstance3D",true,false):
			if not part.is_visible_in_tree(): continue
			var box: AABB = (dock.global_transform.affine_inverse()*part.global_transform)*part.get_aabb()
			# The starter gate sits on the rear ledge, outside the
			# three pinion circles. No wheel reaches its front edge.
			if box.end.z < rear-0.03: continue
			clearance = minf(clearance,box.position.y-hub.position.y-top)
		game._process(1.0/24)
		samples+=1
		assert(samples<1000)
	assert(clearance>0.03 and last<0.0 and samples>200)
	check_shutters(map,s,top)
	print("PASS: ",samples," floodgate poses | bore ",wall," | overhead ",clearance)
	quit()

# Sweep both sides of each cam transition in 0.1% increments. Use the
# actual assembly curves, including the split cam on Starwatch.
# Compare every intermediate surface with the area of a 32-sided
# annulus. Interpolate the same vertex pairs submitted to the renderer.
func check_iris(mesh: Mesh, bore: float, amount: float):
	var arrays := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	if mesh.get_blend_shape_count():
		var folded: PackedVector3Array = mesh.surface_get_blend_shape_arrays(0)[0][Mesh.ARRAY_VERTEX]
		for i in points.size(): points[i] = folded[i].lerp(points[i],amount)
	var area := 0.
	var aperture := lerpf(bore,.055,amount)
	for i in range(0,indices.size(),3):
		var a := points[indices[i]]
		var b := points[indices[i+1]]
		var c := points[indices[i+2]]
		if minf(a.y,minf(b.y,c.y))<-.0001: continue
		var face := (c-a).cross(b-a).y*.5
		assert(face>0.,str([amount,i,face]))
		area += face
		for v in [a,b,c]:
			assert(v.length()>=aperture-.00001 and v.length()<=bore+.00001)
	var expected := 16*sin(TAU/32)*(bore*bore-aperture*aperture)
	assert(absf(area-expected)<.00002,str([amount,area,expected]))

func check_shutters(map, s, tip: float):
	s.brass = 50000
	for region in [1,2,4]:
		assert(s.invest(region,1))
		var dock: Node3D = map.docks[region]
		var hub: Node3D = dock.get_node("Socket")
		var jack: Node3D = dock.get_node("Jack")
		var lid: Node3D = map.lifts[region][1][0].get_node("Shutter")
		var plate: MeshInstance3D = lid.get_child(0)
		var footing: Node3D = map.lifts[region][1][0].get_node("Footing")
		var job: Dictionary = s.jobs[region+3]
		var last := 0.0
		var closing := 0.0
		for i in 501:
			job.left = job.angle*(1.0-i/1000.0)
			map.sample_builds(s)
			assert(hub.visible==jack.visible)
			if i<160: assert(hub.visible)
			if i>160: assert(not hub.visible)
			if lid.visible:
				assert(hub.position.y+tip+0.009 < lid.position.y-0.024)
				var amount := 1.0
				if plate.mesh.get_blend_shape_count(): amount -= plate.get_blend_shape_value(0)
				assert(amount>=closing and amount-closing<0.022)
				if closing<1.:
					check_iris(plate.mesh,map.outer.BORE,amount)
				var color: float = plate.material_override.get_shader_parameter("saturation")
				assert(absf(color-amount)<.0011)
				closing = amount
			if footing.visible:
				assert(not hub.visible and closing==1.0)
				assert(footing.scale.x>=last and footing.scale.x-last<0.014)
				last = footing.scale.x
		assert(last==1.0 and plate.mesh.get_blend_shape_count()==0)
	# Three concurrent lifts can be held at different heights.
	for region in [1,2,4]:
		var job: Dictionary = s.jobs[region+3]
		job.left = job.angle*(1.0-region*0.2)
	map.sample_builds(s)
	for region in [1,2,4]:
		var layer: Node3D = map.lifts[region][1][0]
		var shade: float = map.finishes[layer].travel
		assert(is_equal_approx(shade,region*0.2))
	print("Shutters | 1503 poses across Sunwheel, Starwatch and Cloudspire")
