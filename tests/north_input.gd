extends "res://tests/zoom.gd"

const N = preload("res://north.gd")
var map
var last_angles := {}
var last_source := 0.0
var contacts := 0
var worst := 0.0
var seconds := 0
# Headless runs have no frame_post_draw signal, even if a previous
# rendered replay exported the capture directory in the same shell.
var output := "" if DisplayServer.get_name()=="headless" else OS.get_environment("NORTH_SHOTS")
var single_frame := false
var audit_frames := OS.get_environment("NORTH_FRAME_AUDIT")=="1"
var capture_filter := OS.get_environment("NORTH_ONLY").split(",",false)

func settle():
	if game.flight and game.flight.is_running():
		game.flight.custom_step(3)
	game.update_camera()
	game._process(0.01)

var capture_count := 0
var draw_us := 0
var extra_us := 0
var png_us := 0
var writer: Thread
var pending_file := ""

# A Callable targeting image.save_png only holds the image's object ID.
# Bind the Image as an argument to keep it alive until the worker runs.
static func write_png(image: Image,path: String) -> Error:
	return image.save_png(path)

# One private image in flight at most. Join before starting another
# write because some chapter probes deliberately reuse the same name.
func finish_png():
	if writer and writer.is_started():
		var result = writer.wait_to_finish()
		assert(result==OK,"Could not write "+pending_file)

func report_captures():
	if not output: return
	var start := Time.get_ticks_usec()
	finish_png()
	png_us += Time.get_ticks_usec()-start
	print("Captures %d | render %.2fs | audit draw %.2fs | PNG wait %.2fs"%[
		capture_count,draw_us/1e6,extra_us/1e6,png_us/1e6])

func check_controls(section: String):
	if not output: return
	var bounds: Dictionary = game.hud.control_bounds
	assert(game.controls_open and bounds.has(section),str(bounds))
	for key in bounds:
		assert(bounds[key].end.y<game.hud.CONTROL_FOOTER,key)
		for other in bounds:
			if other!=key: assert(not bounds[key].intersects(bounds[other]),str([key,other]))

func capture(title: String):
	if not output: return
	var started := Time.get_ticks_usec()
	game.hud.queue_redraw()
	await RenderingServer.frame_post_draw
	if not capture_filter.is_empty() and title not in capture_filter: return
	var first: Image
	if audit_frames and single_frame: first = root.get_texture().get_image()
	var drawn := Time.get_ticks_usec()
	if not single_frame or first: await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var ready := Time.get_ticks_usec()
	if first: assert(first.get_data()==image.get_data(),"Unsettled frame: "+title)
	var saving := Time.get_ticks_usec()
	var path := output.path_join(title+".png")
	if writer:
		finish_png()
		pending_file = path
		var save := write_png.bind(image,path)
		image = null # Exercise ownership before the worker can start.
		var result := writer.start(save)
		assert(result==OK,"Could not start PNG writer for "+path)
	else:
		assert(image.save_png(path)==OK)
	capture_count += 1
	draw_us += (drawn if first else ready)-started
	if first: extra_us += ready-drawn
	png_us += Time.get_ticks_usec()-saving
	if audit_frames and capture_count%100==0: print("Audited ",capture_count," | ",title)

# The slides translate without rotating, so a single cross-section
# checks the fit over the whole stroke. Measure the actual shell and
# collar vertices in the local frame of each guide.
func check_slide(site: Dictionary, band: MeshInstance3D, rails: int):
	assert(band.get_parent()==site.tower)
	var shell: MeshInstance3D = site.tower.get_child(0)
	var bounds := band.get_aabb()
	var low: float = map.LOWER+bounds.position.y
	var high: float = (map.UPPER if band==map.collar else site.height-0.87)+bounds.end.y
	# The ribs extend past the stops into the end caps. Include every
	# triangle crossing the swept volume even if both ends lie outside.
	var arrays := shell.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var faces: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var cage := PackedVector3Array()
	for k in range(0,faces.size(),3):
		var a := shell.transform*vertices[faces[k]]
		var b := shell.transform*vertices[faces[k+1]]
		var c := shell.transform*vertices[faces[k+2]]
		if maxf(a.y,maxf(b.y,c.y))<low or minf(a.y,minf(b.y,c.y))>high: continue
		cage.append_array(PackedVector3Array([a,b,c]))
	var slide = band.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for j in rails:
		var angle := TAU*j/rails
		var reach := 0.0
		for v in cage:
			reach = maxf(reach,v.rotated(Vector3.UP,-angle).z)
		var bore := INF
		var half_width := 0.0
		for vertex in slide:
			var v: Vector3 = (band.basis*vertex).rotated(Vector3.UP,-angle)
			if absf(atan2(v.x,v.z))>PI/24+0.0001: continue
			if v.z<bore:
				bore = v.z
				half_width = absf(v.x)
		assert(half_width>0.0335)
		assert(absf(bore-reach-0.003)<0.00001,"Rail %d clearance %f"%[j,bore-reach])

func check_meshes():
	var s = game.state
	for i in map.sites.size():
		var a: Node3D = map.source if i==0 else map.sites[N.PARENT[i]].hub
		var teeth := 32
		for k in 5:
			var b: Node3D = map.sites[i].hub if k==4 else map.sites[i].chain[k]
			if not b.visible: break
			assert(a.visible)
			var n := 32 if k==4 else 16
			var axis := b.global_position-a.global_position
			assert(absf(axis.length()-(n+teeth)*0.05)<0.00001)
			var bearing := atan2(axis.x,axis.z)
			var error := absf(wrapf((bearing-a.rotation.y)*teeth+(bearing+PI-b.rotation.y)*n,0,TAU)-PI)
			# Both faces of the parked relay sit above their neighbors.
			if k in [2,3] and map.sites[i].chain[2].get_child(0).position.y>N.FACE:
				assert(not s.north[i] and N.link_travel(s,i)<=N.relay_angle(i))
				a = b
				teeth = n
				continue
			worst = maxf(worst,error)
			assert(error<0.0002)
			contacts += 1
			a = b
			teeth = n
		if s.north[i]>0:
			var sign_y := -1 if i==0 else 1
			if i>0 and N.PARENT[i]!=0: sign_y = -1 if N.PARENT[i] in [1,2] else 1
			# Bearings contribute a constant phase. Compare angular travel.
			if last_angles.has(i):
				var travel: float = (s.shafts[4]-last_source)*sign_y
				assert(absf(wrapf(a.rotation.y-last_angles[i]-travel,-PI,PI))<0.0001)
			last_angles[i] = a.rotation.y
	last_source = s.shafts[4]

func pull(a: Vector2,b: Vector2):
	click(a,true,false)
	for j in 8:
		var p := InputEventMouseMotion.new()
		p.position = a.lerp(b,(j+1)/8.0)
		p.button_mask = MOUSE_BUTTON_MASK_LEFT
		game._input(p)
	click(b,false)

func check_ward(s, ward: int, expected: float):
	game.streets.sync(s)
	map.dormant.sync(s)
	if ward in range(1,6):
		expected = lerpf(1.0/3.0,1.0,expected)
		for j in s.PROJECTS[ward-1].size():
			var key := "lift%d-%d"%[ward,j]
			if map.dormant.groups.has(key):
				var warmth = map.dormant.groups[key].get_instance_shader_parameter("warmth")
				assert(is_equal_approx(warmth,smoothstep(0,1,expected)))
	if ward==5:
		var link = map.dormant.groups.link0
		assert(is_equal_approx(link.get_instance_shader_parameter("upstream"),smoothstep(0,1,expected)))
	assert(is_equal_approx(game.streets.progress[ward],expected))
	for part in game.streets.get_child(ward).get_children():
		assert(is_equal_approx(part.material_override.get_shader_parameter("link_progress"),expected))

# Freeze the camera and all moving parts. Only the Sunwheel street
# changes. Compare actual rendered paving against both endpoints.
func check_street_light():
	if not output: return
	var s = preload("res://kingdom.gd").new()
	s.levels = [3,1,0,0]
	s.engage(4,s.LIFTS[0][0])
	var frames := []
	for fraction in [0.0,0.5,1.0]:
		# At the midpoint the bridge is seated and the lift is 25% through.
		s.jobs[4].left = s.jobs[4].angle*(1.0-maxf(0,(fraction*3-1)/2))
		game.streets.sync(game.state if fraction==0 else s)
		assert(is_equal_approx(game.streets.progress[1],fraction))
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		frames.append(root.get_texture().get_image())
	game.streets.sync(game.state)
	var samples := 0
	var dips := 0
	for y in range(110,680):
		for x in range(0,640):
			var a: Color = frames[0].get_pixel(x,y)
			var b: Color = frames[2].get_pixel(x,y)
			if absf(b.b-b.r)<0.045 or absf(a.b-a.r)>0.01: continue
			var mid: Color = frames[1].get_pixel(x,y)
			samples += 1
			if mid.get_luminance()+0.016<minf(a.get_luminance(),b.get_luminance()): dips += 1
	print("Sunwheel street | ",samples," changed pixels, ",dips," below both endpoints")
	assert(samples>250 and dips<samples*0.02)

# Sample just the upper stories, leaving the street and the bridge cold.
func check_skyline():
	if not output: return
	var s = preload("res://kingdom.gd").new()
	s.levels = [3,1,0,0]
	s.engage(4,s.LIFTS[0][0])
	var frames := []
	for t in [0.0,0.5,1.0]:
		s.jobs[4].left = s.jobs[4].angle*(1.0-maxf(0,(t*3-1)/2))
		map.dormant.tint(game.state if t==0 else s,1,null)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		frames.append(root.get_texture().get_image())
	map.dormant.sync(game.state)
	var samples := 0
	var uneven := 0
	for y in range(110,680):
		for x in range(640):
			var a: Color = frames[0].get_pixel(x,y)
			var b: Color = frames[2].get_pixel(x,y)
			if a.s>0.02 or b.s<0.18: continue
			var m: Color = frames[1].get_pixel(x,y)
			samples += 1
			if m.s<=a.s or m.s>=b.s: uneven += 1
	print("Sunwheel skyline | ",samples," colored pixels, ",uneven," outside range")
	assert(samples>100 and uneven<samples*0.02)

# Hold everything except the preview still. A second pass over the same
# hidden teeth would make the midpoint visibly too opaque.
func check_preview():
	var s = preload("res://kingdom.gd").new()
	s.levels = [3,1,0,0]
	var key := "lift1-0"
	var frames := []
	for angle in [-1.0,0.0,PI/4,PI/2]:
		if angle==0: s.engage(4,s.LIFTS[0][0])
		if angle>=0: s.jobs[4].left = s.jobs[4].angle-angle
		map.dormant.sync(s)
		assert(map.dormant.groups[key].visible==(angle<PI/2))
		if output:
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			frames.append(root.get_texture().get_image())
	map.dormant.sync(game.state)
	assert(map.dormant.fades.is_empty())
	if not output: return
	var samples := 0
	var pops := 0
	var uneven := 0
	for y in range(110,680):
		for x in range(0,640):
			var a: float = frames[0].get_pixel(x,y).get_luminance()
			var b: float = frames[3].get_pixel(x,y).get_luminance()
			if absf(a-b)<0.06: continue
			samples += 1
			if absf(frames[1].get_pixel(x,y).get_luminance()-a)>0.01: pops += 1
			var mid: float = frames[2].get_pixel(x,y).get_luminance()
			if absf(mid-0.5*(a+b))>0.15*absf(a-b)+0.006: uneven += 1
	print("Preview | ",samples," pixels, ",pops," jumps, ",uneven," uneven")
	assert(samples>40 and pops==0 and uneven<samples*0.1)

func check_preview_handoff():
	var s = preload("res://kingdom.gd").new()
	s.levels = [3,1,0,0]
	s.brass = 10000
	for era in [0,100]:
		s.suns = era
		var stroke := minf(PI/2,s.hand_stop(1)*0.4)
		assert(s.stage(1,1))
		assert(s.turn_rim(1,stroke/2)>0)
		map.dormant.sync(s)
		var paint: ShaderMaterial = map.dormant.fades["lift1-0"]
		assert(is_equal_approx(paint.get_shader_parameter("opacity"),0.5))
		map.dormant.set_reveal(0.5)
		map.dormant.sync(s)
		assert(is_equal_approx(paint.get_shader_parameter("opacity"),0.25))
		assert(map.dormant.groups["lift1-0"].material_override.next_pass==paint)
		map.dormant.set_reveal(1.0)
		assert(s.invest(1,0))
		assert(s.uncouple(1))
		s.advance(3)
		map.dormant.sync(s)
		assert(map.dormant.fades["lift1-0"]==paint)
		assert(is_equal_approx(paint.get_shader_parameter("opacity"),0.5))
		assert(s.fit(1,1))
		s.advance(100)
		map.dormant.sync(s)
		assert(map.dormant.fades.is_empty())
		assert(not map.dormant.groups["lift1-0"].visible)
		s.projects[0] = 0
	map.dormant.sync(game.state)

func check_workshop_previews():
	var frozen = map.dormant
	for id in [1,2]:
		var key := "site%d"%id
		var s = preload("res://kingdom.gd").new()
		s.levels = [3,2,3,0]
		s.levels[id] = 0
		s.projects = [3,3,0,0,0]
		s.brass = 0
		assert(s.plan_workshop(id))
		frozen.sync(s)
		assert(frozen.groups[key].visible and not frozen.fades.has(key))
		var stroke := minf(PI/2,0.1*s.WORK[id][0])
		assert(s.seat(id,stroke/2)>0)
		s.cancel_order()
		frozen.sync(s)
		var paint: ShaderMaterial = frozen.fades[key]
		assert(is_equal_approx(paint.get_shader_parameter("opacity"),0.5))
		s.brass = s.cost(id)
		assert(s.buy(id))
		frozen.sync(s)
		assert(frozen.fades[key]==paint)
		assert(is_equal_approx(paint.get_shader_parameter("opacity"),0.5))
		s.jobs[id].left = s.jobs[id].angle-stroke*1.01
		frozen.sync(s)
		assert(not frozen.groups[key].visible and frozen.fades.is_empty())
	frozen.sync(game.state)

func check_deployment_previews():
	var s = preload("res://kingdom.gd").new()
	s.levels = [3,2,2,0]
	s.projects = [3,3,0,0,0]
	var replica = preload("res://island.gd").new()
	game.add_child(replica)
	replica.build(s)
	var docks = replica.districts
	var frozen = map.dormant
	for id in [2,3]:
		var keys := ["site3"] if id==2 else ["bridge3","bridge4"]
		frozen.sync(s,docks)
		for key in keys: assert(frozen.groups[key].visible)
		s.levels[id] += 1
		docks.refresh(s,true)
		var origin: float = s.output_angle
		var ratio: float = 1.0 if id==2 else docks.CAM_RATIO
		var halfway: float = (docks.DOCK_RISE+docks.DOCK_SEATED)/PI
		for fraction in [0.0,0.5,0.5,1.1,halfway,halfway,3.0]:
			s.output_angle = origin+fraction*PI/2/ratio
			replica.tick(0,s)
			frozen.sync(s,docks)
			game.streets.sync(s,docks)
			for key in keys:
				if key.begins_with("bridge"):
					var region := int(key.trim_prefix("bridge"))
					var turn := minf(1.0,fraction*PI/2/docks.DOCK_SEATED)/3.0
					assert(is_equal_approx(game.streets.progress[region],turn))
					var dock := "dock%d"%region
					assert(frozen.groups[dock].visible==(fraction<3.0))
					if fraction==halfway:
						assert(is_equal_approx(docks.docks[region].scale.x,0.5))
						assert(is_equal_approx(frozen.fades[dock].get_shader_parameter("opacity"),0.5))
					else: assert(not frozen.fades.has(dock))
					var top = frozen.groups["lift%d-1"%region]
					assert(is_equal_approx(top.get_instance_shader_parameter("warmth"),smoothstep(0,1,turn)))
				assert(frozen.groups[key].visible==(fraction<1))
				if fraction==0.5:
					assert(is_equal_approx(frozen.fades[key].get_shader_parameter("opacity"),0.5))
				else: assert(not frozen.fades.has(key))
		assert(not frozen.groups.site3.visible)
	replica.free()
	frozen.sync(game.state)

# The frozen terrace must contain every spire tip, and the pier must
# contain its skyline. Neither may stay suspended as its support fades.
func check_roof_previews():
	var layers = map.dormant.groups
	var docks = game.island.districts
	for region in [1,2]:
		var side := -1 if region==1 else 1
		var center: Vector3 = docks.location(region)
		var terrace: Mesh = layers["lift%d-0"%region].mesh
		var vertices: PackedVector3Array = terrace.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for index in range(1,docks.HOUSES+1,2):
			var seat: Vector3 = center+docks.house(index,side)
			var height: float = docks.steeple_height(index)
			var tip := -INF
			for v in vertices:
				if (v-seat).slide(Vector3.UP).length_squared()<0.01: tip = maxf(tip,v.y)
			assert(absf(tip-seat.y-height)<0.001)
		assert(layers["lift%d-1"%region].mesh.get_aabb().end.y>center.y+3.5)
		assert(not layers.has("lift%d-2"%region))
	print("Sleeping terraces | 16 spire tips and two supported crowns")

func check_kingdom():
	check_roof_previews()
	var s = preload("res://kingdom.gd").new()
	var layers = map.dormant.groups
	for i in 6: s.wind()
	assert(s.buy(0))
	check_ward(s,0,0.0)
	assert(layers.plate.visible and layers.site0.visible)
	s.advance(1.0)
	assert(s.progress(0)>0 and s.progress(0)<1)
	check_ward(s,0,s.progress(0))
	var alpha := 1.0-smoothstep(0,0.1,s.progress(0))
	assert(alpha>0 and alpha<1)
	for key in ["plate","site0"]:
		assert(layers[key].visible)
		assert(is_equal_approx(map.dormant.fades[key].get_shader_parameter("opacity"),alpha))
	s.advance(100)
	check_ward(s,0,1.0)
	assert(not layers.plate.visible and not layers.site0.visible)
	assert(map.dormant.fades.is_empty())
	s.levels = [3,2,3,1]
	s.brass = 1000000
	var replica = preload("res://island.gd").new()
	game.add_child(replica)
	replica.build(s)
	var districts = replica.districts
	for region in range(1,6):
		var id := region+3
		assert(s.stage(region,1))
		check_ward(s,region,0.0)
		assert(not layers["bridge%d"%region].visible and not layers["dock%d"%region].visible)
		assert(s.turn_rim(region,s.hand_stop(region)*0.5)>0)
		check_ward(s,region,0.125)
		s.cancel_order()
		check_ward(s,region,0.125)
		for j in s.PROJECTS[region-1].size():
			assert(s.invest(region,j))
			assert(s.uncouple(region))
			s.advance(2.0)
			check_ward(s,region,0.125 if j==0 else 1.0)
			for k in s.PROJECTS[region-1].size():
				var key := "lift%d-%d"%[region,k]
				if layers.has(key): assert(layers[key].visible==(k>j or (k==j and s.progress(id)==0)))
			assert(s.fit(region,1))
			var job: Dictionary = s.jobs[id]
			var saved_left: float = job.left
			var layer: Node3D = districts.lifts[region][j][0]
			for travel in [s.progress(id),0.5,0.92]:
				job.left = job.angle*(1.0-travel)
				districts.sample_builds(s)
				var coat = districts.finishes[layer]
				assert(not coat.originals.is_empty())
				assert(is_equal_approx(coat.travel,travel))
				for mesh in layer.find_children("*","MeshInstance3D",true,false):
					assert(mesh.material_overlay==null and mesh.material_override==coat.paints[coat.originals[mesh]])
			job.left = saved_left
			s.advance(200)
			districts.sample_builds(s)
			assert(districts.finishes.is_empty())
			for mesh in layer.find_children("*","MeshInstance3D",true,false):
				assert(mesh.material_overlay==null)
			assert(not s.jobs.has(id))
			check_ward(s,region,1.0)
	replica.free()
	game.streets.sync(game.state)
	map.dormant.sync(game.state)
	print("Kingdom | 18 lifts, partial funding, clutch stops and street color")

# Audit the exact tooth approach, including the 40/48/56-tooth tools
# and cable loads whose position cannot be reconstructed from one turn.
func check_seating():
	var s = game.state.simulation_copy()
	s.levels = [3,2,3,1]
	s.projects = [3,3,4,4,4]
	s.couplings.fill(1)
	s.north.fill(3)
	s.shafts[4] = 0
	s.brass = 100000000
	map.sync(s)
	var reference := {}
	var stages := []
	for site in map.sites:
		var link: Array = site.chain+[site.hub]
		var tower := [site.tower,site.spindle]
		var beacon := [site.beacon]
		if site.works: tower.append(site.works.rotor)
		if site.tram: beacon += site.tram.loads+[site.tram.driver,site.tram.follower]
		for group in [link,tower,beacon]:
			stages.append(group)
			for part in group: reference[part] = part.transform
	for fraction in [0.0,0.0001,0.48,0.9999]:
		s.north.fill(0)
		s.north_seats.clear()
		for key in stages.size():
			var i := key/3
			s.shafts[4] = (key*173+fraction)*N.PITCH
			assert(N.start(s,i))
			var stroke := N.work(s,i)
			var wait_angle: float = s.north_left-stroke
			var geared: bool = key%3==0 or (key%3==1 and i>0)
			var expected: float = N.PITCH*(1.0-fraction) if geared and fraction>0 else 0.0
			assert(absf(wait_angle-expected)<1e-9)
			map.sync(s)
			for part in stages[key]: assert(not part.is_visible_in_tree())
			s.shafts[4] += wait_angle+1e-8
			s.north_left = stroke-1e-8
			map.sync(s)
			for part in stages[key]:
				assert(part.is_visible_in_tree())
				assert(part.transform.is_equal_approx(reference[part]),str("Engagement ",key," ",part.get_path()))
			s.north[i] += 1
			s.north_left = 0
			s.north_site = -1
	map.sync(game.state)
	print("Northreach | 120 gear and clutch starts")

# Inspect actual tooth tips in the combined sleeping mesh as well as
# the moving casting. Pitch circles alone miss axial interference.
func tooth_faces(mesh: MeshInstance3D, center: Vector3, teeth: int) -> Vector2:
	var heights := Vector2(INF,-INF)
	var tips := 0
	var vertices: PackedVector3Array = mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var pose := mesh.global_transform
	for vertex in vertices:
		var p: Vector3 = pose*vertex-center
		if absf(Vector2(p.x,p.z).length()-(teeth+2)*0.05)>0.00002: continue
		if absf(p.y)>0.3: continue
		tips += 1
		heights.x = minf(heights.x,p.y)
		heights.y = maxf(heights.y,p.y)
	assert(tips>=4*teeth)
	assert(absf(heights.y-heights.x-N.FACE)<0.00002)
	return heights

func check_pickups():
	var s = game.state.simulation_copy()
	s.levels = [3,2,3,1]
	s.projects = [3,3,4,4,4]
	s.couplings.fill(1)
	s.brass = 100000000
	var smallest := INF
	var count := 0
	for i in map.sites.size():
		var site = map.sites[i]
		for stage in (1 if i==0 else 2):
			s.north.fill(3)
			s.north[i] = stage
			s.north_seats.clear()
			s.north_site = -1
			s.north_left = 0
			s.shafts[4] = 10.5*N.PITCH
			assert(N.start(s,i))
			map.sync(s)
			var driver: Node3D = map.source if i==0 else map.sites[N.PARENT[i]].hub
			if stage: driver = site.hub
			var gear: MeshInstance3D = site.works.wheel if stage else site.chain[0].get_child(0)
			var teeth: int = site.works.teeth if stage else 16
			var center := gear.get_parent_node_3d().global_position
			var layer: MeshInstance3D = map.dormant.groups[("tower%d" if stage else "link%d")%i]
			assert(layer.visible and not gear.is_visible_in_tree())
			var parked := tooth_faces(layer,center,teeth)
			var drive := tooth_faces(driver.get_child(0),driver.global_position,32)
			smallest = minf(smallest,parked.x-drive.y)
			var previous := parked.x
			var axis := center-driver.global_position
			var bearing := atan2(axis.x,axis.z)
			var stroke := N.work(s,i)
			for tick in range(1,33):
				var travel := tick*N.PITCH/32
				s.shafts[4] = 11*N.PITCH+travel
				s.north_left = stroke-travel
				map.sync(s)
				assert(not layer.visible and gear.is_visible_in_tree())
				var live := tooth_faces(gear,center,teeth)
				assert(live.x<previous and live.x<drive.y and live.x>=drive.x-0.00001)
				var turn := gear.global_basis.get_euler().y
				var phase := (bearing-driver.rotation.y)*32+(bearing+PI-turn)*teeth
				assert(absf(wrapf(phase,0,TAU)-PI)<0.0002)
				previous = live.x
			assert(absf(previous-drive.x)<0.00001)
			count += 1
	assert(count==19 and smallest>0.0019)
	map.sync(game.state)
	print("Northreach | ",count," sliding wheels | minimum parked clearance ",smallest)

# Check registration against the actual built transforms, including
# the cached street scene. A rotated or off-center engraving fails here.
func check_beds():
	for i in map.sites.size():
		var site = map.sites[i]
		var p: Vector3 = site.base.global_position
		var axis: Vector3 = site.rail.global_basis.z
		var mat: ShaderMaterial = game.streets.get_child(6+i).get_child(0).material_override
		var bed: Vector4 = mat.get_shader_parameter("bed")
		assert(bed.is_equal_approx(Vector4(p.x,p.z,axis.x,axis.z)))
		var table: Vector3 = mat.get_shader_parameter("work_table")
		if site.works:
			var offset: Vector3 = site.works.root.position
			assert(table.is_equal_approx(Vector3(offset.x,offset.z,site.works.radius)))
		else: assert(table==Vector3.ZERO)

func check_bench_guidance():
	var s = preload("res://kingdom.gd").new()
	s.levels[0] = 1
	s.brass = 2
	assert(s.plan_workshop(0))
	assert("11 brass" in map.bench_hint(s)[0])
	s.brass = s.cost(0)
	assert(s.buy(0))
	assert("roof wheel" in map.bench_hint(s)[1])
	s.jobs[0].left = 0.2*s.jobs[0].angle
	assert("roof wheel" not in map.bench_hint(s)[1])
	s.jobs.clear()
	s.levels[0] = 2
	assert("torque" in map.bench_hint(s)[1])
	s.brass = s.cost(1)
	assert(s.buy(1))
	s.jobs[1].left = 0.65*s.jobs[1].angle
	assert("lifting ring" in map.bench_hint(s)[1])

func check_sun_grip(s):
	var sun: Vector2 = game.sun_point()
	var gate: Vector2 = map.point(game,0)
	var initial: float = s.brass
	s.brass = 75000
	# A sideways drag can even cross the bisector without making
	# meaningful forward progress. Preview and release must agree.
	for side in [-1,1]:
		for fraction in [0.36,0.43,0.48]:
			var p := sun.lerp(gate,fraction)
			var q := p+sun.direction_to(gate).orthogonal()*float(side)*10.0
			if fraction==0.48: q += sun.direction_to(gate)*3
			click(p,true,false)
			assert(map.held==0 and map.link_target(game,0,q)==-1)
			click(q,false,false)
			assert(s.north_site<0 and s.brass==75000 and not map.detail)
	pull(sun.lerp(gate,0.57),gate)
	assert(s.north_site<0 and not map.detail)
	click(sun,true,false)
	assert(map.link_target(game,0,gate)==0)
	assert(map.link_target(game,0,map.site_tag(game,0).get_center())==0)
	var motion := InputEventMouseMotion.new()
	motion.position = gate
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	game._input(motion)
	click(sun,false,false)
	assert(not map.detail and s.brass==75000)
	for down in [true,false]: click(sun,down,false)
	assert(map.detail and map.selected==0 and s.north_site<0 and s.brass==75000)
	settle()
	map.action(game,"wide")
	settle()
	assert(not map.detail)
	s.brass = initial

func run():
	if output: DirAccess.make_dir_recursive_absolute(output)
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	game._process(0)
	await capture("opening")
	await preload("res://tests/survey.gd").opening(self)
	map = game.north
	# Retrace the zoom through the old pop-in boundary, then open the
	# map from a half-visible city without resetting its opacity.
	game.automatic = false
	for z in [14.0,17.0,20.0,17.0]:
		game.zoom = z
		game.update_camera()
		game._process(0)
		if z==14.0:
			assert(not map.visible)
			continue
		var frozen = map.dormant
		assert(frozen.is_visible_in_tree())
		assert(is_equal_approx(frozen.reveal,0.5 if z==17.0 else 1.0))
		for layer in frozen.groups.values():
			assert(layer.material_override==(frozen.veil if z==17.0 else frozen.chalk))
		if z==17.0: assert(is_equal_approx(frozen.veil.next_pass.get_shader_parameter("opacity"),0.5))
	var held: float = map.dormant.reveal
	key(KEY_K)
	assert(map.dormant.reveal==held)
	game.flight.custom_step(0.39)
	assert(is_equal_approx(map.dormant.reveal,0.75))
	settle()
	assert(map.dormant.reveal==1.0)
	assert(map.visible)
	assert(map.dormant.groups.plate.visible)
	for fraction in game.streets.progress: assert(fraction==0)
	for layer in map.dormant.groups.values():
		assert(layer.visible and layer.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	check_beds()
	await check_street_light()
	await check_skyline()
	await check_preview()
	check_preview_handoff()
	check_workshop_previews()
	check_deployment_previews()
	check_kingdom()
	check_seating()
	check_pickups()
	await capture("sleep")
	key(KEY_F1)
	assert(game.controls_open)
	await capture("guide")
	key(KEY_ESCAPE)
	assert(not game.controls_open and map.visible)
	pull(map.point(game,-1),map.point(game,0))
	assert(game.state.north_site==-1)
	key(KEY_K)
	settle()
	assert(not map.browsing and is_equal_approx(game.zoom,17.0))
	assert(is_equal_approx(map.dormant.reveal,held))
	var s = game.state
	s.muted = true
	for funded in [false,true]:
		s.brass = s.cost(0) if funded else 0
		key(KEY_K)
		settle()
		assert(map.browsing and not map.detail and s.starting())
		var bench: Vector2 = map.bench_center(game)
		var target: Vector2 = map.bench_tag(bench,true).get_center() if funded else bench
		if funded: await capture("first-fit")
		for down in [true,false]: click(target,down,false)
		settle()
		assert(not map.browsing and not game.region and is_equal_approx(game.zoom,game.overview()))
		assert(s.brass==(s.cost(0) if funded else 0) and s.starting())
	check_bench_guidance()
	s.brass = 0
	s.levels[0] = 1
	game.island.populate(s)
	key(KEY_K)
	settle()
	var tag: Vector2 = map.bench_tag(map.bench_center(game),false).get_center()
	for down in [true,false]: click(tag,down,false)
	settle()
	assert(not map.browsing and not game.region and is_equal_approx(game.zoom,game.overview()))
	s.levels = [3,2,3,1]
	s.projects = [3,3,4,4,4]
	s.couplings = [1,1,1,1,1]
	game.island.populate(s)
	game._process(5)
	game.change_zoom(999)
	game.change_zoom(1.2)
	settle()
	assert(map.visible)
	assert(not map.dormant.groups.plate.visible)
	await capture("first")
	check_sun_grip(s)
	for i in [0,1,2,3,4,5,6,7,8,9]:
		for j in 3:
			var a: Vector2 = map.grip_point(game,i if j else N.PARENT[i])
			var b: Vector2 = a+Vector2(112,0) if j==1 else a+Vector2(0,-112)
			if not j: b = map.point(game,i)
			pull(a,b)
			assert(s.north_weights==0)
			assert(s.north_site==i,"Failed to engage %d step %d from %s to %s" % [i,j,a,b])
			settle()
			if i==0 and j==1:
				key(KEY_2)
				key(KEY_X)
				game._process(15)
				var angle: float = s.shafts[4]
				var light: float = game.streets.progress[6]
				var shade: float = map.restoration.travel
				game._process(4)
				assert(s.shafts[4]==angle and s.north_left>0)
				assert(game.streets.progress[6]==light)
				assert(map.restoration.travel==shade)
				assert(N.advice(s)=="Stalled   •   1 for Reduction")
				await capture("stall")
				key(KEY_1)
				game._process(0.25)
				assert(s.shafts[4]>angle and N.advice(s).is_empty())
				key(KEY_X)
			if i==5 and j==0:
				key(KEY_A)
				assert(s.governor)
			if i<5:
				if j==0: key(KEY_2)
				else: key(KEY_1)
			for k in 140:
				game._process(1)
				seconds += 1
				check_meshes()
				if s.north_left>0 and N.fraction(s,i)>0:
					var active = map.restoration
					assert(active.site_id==i and active.stage==j)
					assert(not active.originals.is_empty())
					var shade: float = active.travel
					assert(is_equal_approx(shade,N.fraction(s,i)))
					for surface in game.streets.get_child(6+i).get_children():
						assert(is_equal_approx(surface.material_override.get_shader_parameter("stages"),j+shade))
					if j==0:
						for child in range(1,N.PARENT.size()):
							if N.PARENT[child]==i:
								var next_link = map.dormant.groups["link%d"%child]
								assert(is_equal_approx(next_link.get_instance_shader_parameter("upstream"),smoothstep(0,1,shade)))
						for prefix in ["beacon","tower"]:
							var preview = map.dormant.groups[prefix+str(i)]
							assert(is_equal_approx(preview.get_instance_shader_parameter("warmth"),smoothstep(0,1,shade)))
						for surface in game.streets.get_child(6+i).get_children():
							assert(is_equal_approx(surface.material_override.get_shader_parameter("link_progress"),shade))
					assert(not map.dormant.groups[["link","tower","beacon"][j]+str(i)].visible)
					for part in active.originals:
						assert(part.material_overlay==null and part.is_visible_in_tree())
						assert(part.material_override==active.paints[active.originals[part]])
						if part.material_override is ShaderMaterial:
							assert(is_equal_approx(part.material_override.get_shader_parameter("saturation"),smoothstep(0,1,shade)))
						assert(part.global_basis.get_scale().is_equal_approx(Vector3.ONE))
				if k==5 and i in [0,1,2,9]: await capture("site%d-%d"%[i,j])
				if s.north_site<0: break
			assert(s.north[i]==j+1)
			assert(map.restoration.originals.is_empty())
			for part in map.sites[i].base.find_children("*","MeshInstance3D",true,false):
				assert(part.material_overlay==null)
			if j==2 and i>0 and i<9:
				await check_tool_flight(i)
			settle()
		if i in [0,4,9]:
			game._process(3)
			await capture("wide%d"%i)
			await compare_instances(i)
	if output:
		for id in ["overdrive","reduction"]:
			var button: Vector2 = game.hud.hits[id].get_center()
			click(button,true,false)
			click(button,false)
			assert(s.couplings[4]==(2 if id=="overdrive" else 1))
	check_bridges()
	for i in [7,8]:
		game.hud.mouse = game.screen_point(map.sites[i].works.root.global_position+Vector3.UP)
		await capture("route%d"%i)
		if output:
			assert(map.route==PackedInt32Array([0,1,3,7] if i==7 else [0,2,4,8]))
			for j in map.sites.size():
				assert((map.sites[j].rail.get_child(0).material_override==map.trace_finish)==(j in map.route))
	game.hud.mouse = Vector2.ZERO
	for i in map.Tram.ROUTES:
		var line = map.sites[i].tram
		var cap: Vector2 = game.screen_point(line.follower.global_position+Vector3.UP*line.height)
		click(cap,true,false)
		click(cap,false)
		settle()
		assert(map.following and map.selected==i,"Missed terminal %d"%i)
		for pulley in [line.driver,line.follower]:
			assert(Rect2(75,144,1130,490).has_point(game.screen_point(pulley.global_position)))
		assert(is_zero_approx(line.passes_per_minute(0)))
		# At the displayed rate, one interval advances a carrier to
		# the next carrier's old position, even around a bend.
		for rpm in [12.3,-24.6]:
			var phase: float = map.sites[i].phase+s.north_seats.get(i*3+2,0.0)
			var next: Vector3 = line.loads[1 if rpm>0 else -1].position
			line.sync(phase+TAU*rpm/line.passes_per_minute(rpm),true)
			assert(line.loads[0].position.distance_to(next)<0.00001)
			line.sync(phase,true)
		await capture("cable%d"%i)
		key(KEY_ESCAPE)
		settle()
		assert(not map.detail and not map.following)
	for i in range(1,9):
		var work = map.sites[i].works
		var point: Vector2 = game.screen_point(work.root.global_position+Vector3.UP)
		click(point,true,false)
		click(point,false)
		settle()
		assert(map.selected==i and map.detail and not map.following,"Wrong view for "+N.NAMES[i])
		for die in work.dies:
			assert(Rect2(80,140,1120,480).has_point(game.screen_point(die.global_position)))
		await capture("work%d"%i)
		key(KEY_ESCAPE)
		settle()
	map.selected = 9
	map.frame(game,true)
	settle()
	await capture("crown")
	survey()
	assert(s.north.count(3)==10)
	for fraction in game.streets.progress: assert(fraction==1)
	for layer in map.dormant.groups.values(): assert(not layer.visible)
	print("PASS: polar drive | ",contacts," contacts, peak phase error ",worst," rad, ",seconds," active and funding seconds (excludes deliberate stall)")
	quit()

# Check the actual scene graph with the entire drive awake. Sweep both
# directions through the phase wrap and a complete stop between motions.
func survey():
	var s = game.state
	var wheels := [[map.source,32]]
	var joints := {}
	for site in map.sites:
		var i: int = map.sites.find(site)
		var previous: Node3D = map.source if i==0 else map.sites[N.PARENT[i]].hub
		for part in site.chain+[site.hub]:
			joints[[previous,part]] = true
			wheels.append([part,32 if part==site.hub else 16])
			previous = part
		if site.works:
			wheels.append([site.works.rotor,site.works.teeth])
			joints[[site.hub,site.works.rotor]] = true
	var gap := INF
	for j in wheels.size():
		for k in j:
			var a = wheels[k]
			var b = wheels[j]
			var room: float = a[0].global_position.distance_to(b[0].global_position)-(a[1]+b[1])*0.05
			if joints.has([a[0],b[0]]): assert(absf(room)<0.00001)
			else: gap = minf(gap,room-0.2)
	assert(gap>0.0)
	for site in map.sites:
		if site.works and site.works.stations: survey_cam(site.works)
	var start: float = s.shafts[4]
	var strokes := 0
	var deliveries := 0
	var poses := {}
	for j in 363:
		var travel := (j if j<=180 else maxi(0,361-j))*TAU/83.0
		s.shafts[4] = start + travel
		map.sync(s)
		for i in range(1,map.sites.size()):
			var site = map.sites[i]
			var work = site.works
			var bearing: float = work.angle
			var a: float = site.hub.rotation.y
			var b: float = work.rotor.rotation.y + bearing
			var error := absf(wrapf((bearing-a)*32+(bearing+PI-b)*work.teeth,0,TAU)-PI)
			assert(error<0.0002)
			if work.slide:
				var pin: Vector3 = work.slide.to_local(work.pin.global_position)
				assert(absf(pin.x)<0.00002 and absf(pin.z)<=work.throw_radius+0.00002)
				strokes += 1
			if site.tram:
				var line = site.tram
				var pulley: float = a+s.north_seats.get(i*3+2,0.0)
				assert(absf(wrapf(line.follower.rotation.y+line.angle-pulley,-PI,PI))<0.00001)
				assert(absf(wrapf(line.driver.rotation.y+line.angle-site.beacon.rotation.y,-PI,PI))<0.00001)
				for load in line.loads:
					var p: Vector3 = load.position
					var axis := Vector3(0,0,clampf(p.z,0,line.span))
					assert(absf(p.distance_to(axis)-line.R)<0.00001)
					if j in [181,362]: assert(poses[load]==p)
					poses[load] = p
					deliveries += 1
	s.shafts[4] = start
	map.sync(s)
	print("City survey | ",wheels.size()," wheels | minimum free gap ",gap," | ",strokes," crank poses | ",deliveries," cable loads")

# Match every visible casting to its individual moving joint.
func check_station_poses() -> int:
	var saved := 0
	for batch in map.station_batches:
		var n := 0
		for part in batch.parts:
			assert(not part.visible)
			if not part.get_parent().is_visible_in_tree(): continue
			assert(batch.live[n]==part and batch.multimesh.mesh==part.mesh)
			assert(batch.material_override==part.material_override)
			assert(batch.multimesh.get_instance_transform(n).is_equal_approx(part.global_transform))
			n += 1
		assert(n==batch.multimesh.visible_instance_count)
		saved += maxi(0,n-1)
	return saved

# Toggle only the submission path. The camera, world clock, movement,
# labels and lighting are unchanged during this comparison.
func compare_instances(stage: int):
	var s = game.state
	assert(map.grouped)
	var visible := 0
	for batch in map.batches:
		visible += batch.multimesh.visible_instance_count
	var expected := 0
	for i in s.north.size():
		if s.north[i]>=1: expected += 6
		if s.north[i]>=3 and map.sites[i].tram: expected += 8
	assert(visible==expected)
	var saved := check_station_poses()
	if stage==9:
		if map.Library.hits and map.Library.misses==0: assert(saved>=37)
		# Exercise forward motion, a stop and reverse motion on the wide
		# camera before comparing the exact original pose.
		var shaft: float = s.shafts[4]
		for step in [1,2,3,3,2,1,0]:
			s.shafts[4] = shaft+step*.187
			map.sync(s)
			assert(check_station_poses()==saved)
	if not output: return
	var reference: Image
	var separate_calls := 0
	var separate_faces := 0
	var train_calls := 0
	for mode in 3:
		if mode==2: map.submit(false,s.north)
		map.submit(mode!=0,s.north)
		if mode==1:
			for batch in map.station_batches: batch.enable(false)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		var calls := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		var faces := int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		if mode==0:
			reference = image
			separate_calls = calls
			separate_faces = faces
			continue
		var diff = preload("res://benchmark.gd").pixel_difference(image,reference)
		if mode==1:
			train_calls = calls
		else:
			print("Station draws saved ",train_calls-calls," at site ",stage)
			assert(train_calls-calls==saved)
		print("Northreach ",stage," | ",visible," instances | ",separate_calls," -> ",calls," draws | ",separate_faces," -> ",faces," primitives | ",diff)
		assert(diff.changed==0)
		assert(faces==separate_faces and calls<separate_calls)

# Cast onto the baked track. The die can touch the face of a blank
# only when that blank's center is under the tool.
func survey_cam(work):
	var cam = work.rotor.get_child(1).get_child(0)
	# Mesh.get_faces() rounds through the physics triangle cache.
	# Read the renderer's indexed vertex stream at full precision.
	var arrays: Array = cam.mesh.surface_get_arrays(0)
	var faces := PackedVector3Array()
	for index in arrays[Mesh.ARRAY_INDEX]: faces.append(arrays[Mesh.ARRAY_VERTEX][index])
	var surface := PackedVector3Array()
	for j in range(0,faces.size(),3):
		if minf(faces[j].y,minf(faces[j+1].y,faces[j+2].y))<work.TRACK-0.0001: continue
		if Vector2(faces[j].x,faces[j].z).length()<0.4: continue
		surface.append_array(faces.slice(j,j+3))
	assert(surface.size()==work.stations*work.SECTIONS*6)
	var worst_gap := 0.0
	var stamps := [0,0]
	var samples: int = work.stations*32
	for j in samples:
		var bearing := PI/2+j*TAU/samples
		# Drive the assembled train from its input shaft.
		var shaft: float = work.angle-((bearing-PI)*work.teeth+PI)/32
		work.sync(game.island,shaft,true)
		for k in 2:
			var die = work.dies[k]
			var bottom: float = die.position.y
			assert(bottom>=work.BLANK_TOP-0.000001)
			if absf(bottom-work.BLANK_TOP)<0.000001:
				stamps[k]+=1
				var v: Vector3 = work.rotor.to_local(die.global_position)
				assert(absf(wrapf(atan2(v.x,v.z)*work.stations,-PI,PI))<0.0001)
			var tip: Vector3 = work.rotor.to_local(die.to_global(Vector3(-die.position.x*0.37,work.TRACK-work.BLANK_TOP,0)))
			var gap := INF
			for p in range(0,surface.size(),3):
				var hit = Geometry3D.ray_intersects_triangle(tip+Vector3.UP,Vector3.DOWN,surface[p],surface[p+1],surface[p+2])
				if hit!=null:
					gap = absf(hit.y-tip.y)
					break
			assert(gap<0.00003,"Follower gap %f at %d"%[gap,j])
			worst_gap = maxf(gap,worst_gap)
	assert(stamps==[work.stations,work.stations])
	print("Coin table | ",samples*2," contacts | ",stamps," strikes | peak gap ",worst_gap)


# In plan view, each cart stays inside a capsule swept between the
# sheaves. Check every bridge edge against that full envelope, including
# the first corner of the Exchange where line and deck converge.
func check_bridges():
	var margin := INF
	var supports := 0
	var streets := []
	for ward in game.streets.get_children():
		for part in ward.get_children():
			streets.append([part.global_transform*part.mesh.get_aabb(),part.global_transform*part.mesh.get_faces()])
	for i in map.sites.size():
		var site = map.sites[i]
		var rail: Node3D = site.rail
		var mesh: MeshInstance3D = rail.get_child(0)
		var faces := mesh.mesh.get_faces()
		# A taller upstream beacon can obscure the center of the span.
		var picked := false
		for z in [4.8,4.0,5.6,3.2,6.4]:
			var point: Vector2 = game.screen_point(rail.to_global(Vector3.BACK*z))
			if map.pick(game,point).x==i: picked = true
		assert(picked,"Cannot inspect bridge %d"%i)
		for joint in site.chain:
			var axle := rail.to_local(joint.global_position)
			var deck := false
			var bottom := INF
			for vertex in faces:
				if absf(vertex.z-axle.z)>0.2: continue
				bottom = minf(bottom,vertex.y)
				if absf(vertex.x)<0.1 and vertex.y>=-0.12: deck = true
			var under := false
			var start: Vector3 = joint.global_position
			for block in streets:
				if not block[0].intersects_segment(start,start+Vector3.DOWN*3): continue
				var pavement: PackedVector3Array = block[1]
				for k in range(0,pavement.size(),3):
					var hit = Geometry3D.ray_intersects_triangle(start,Vector3.DOWN,pavement[k],pavement[k+1],pavement[k+2])
					if hit!=null and hit.y>=start.y+bottom:
						under = true
						break
				if under: break
			assert(deck and under,"No seat below bridge %d at %s"%[i,axle])
			supports += 1
		for j in map.Tram.ROUTES:
			var line = map.sites[j].tram
			var pose: Transform3D = line.root.global_transform.affine_inverse()*mesh.global_transform
			var end: Vector3 = Vector3.BACK*line.span
			var bound: AABB = line.loads[0].get_child(0).mesh.get_aabb()
			var sweep := Vector2(line.R+bound.end.x,bound.end.z).length()
			# Each shoe translates the full length of the rail. Sweep a
			# capsule around the centreline, extended by half a shoe at
			# each end, and check both the cable and the gear tip circles.
			var shoes: AABB = site.slider.get_child(0).mesh.get_aabb()
			var half_width: float = shoes.end.x-map.SLIDER_AXIS
			assert(map.SLIDER_AXIS-half_width>.93)
			assert(map.SLIDER_END+shoes.position.z>2.35 and map.SLIDER_START+shoes.end.z<7.25)
			for side in [-1,1]:
				var x: float = side*map.SLIDER_AXIS
				var from := pose*Vector3(x,0,map.SLIDER_END+shoes.position.z)
				var to := pose*Vector3(x,0,map.SLIDER_START+shoes.end.z)
				from.y = 0
				to.y = 0
				var closest := Geometry3D.get_closest_points_between_segments(from,to,Vector3.ZERO,end)
				margin = minf(margin,closest[0].distance_to(closest[1])-sweep-half_width)
			for k in range(0,faces.size(),3):
				var a: Vector3 = pose*faces[k+2]
				a.y = 0
				for t in 3:
					var b: Vector3 = pose*faces[k+t]
					b.y = 0
					if a!=b:
						var points := Geometry3D.get_closest_points_between_segments(a,b,Vector3.ZERO,end)
						margin = minf(margin,points[0].distance_to(points[1])-sweep)
					a = b
	assert(margin>0.02,"Carrier clearance %f"%margin)
	print("Viaducts | ",supports," piers | minimum cable clearance ",margin)

func check_tool_flight(i: int):
	var s = game.state
	assert(map.detail and map.selected==i and s.north_site<0)
	var work = map.sites[i].works
	var film := OS.get_environment("TOOL_FLIGHT_FILM")
	if film and i in [1,2]:
		DirAccess.make_dir_recursive_absolute(film)
	else: film = ""
	var bearing: float = game.yaw
	var max_turn := 0.
	var ticks := 0
	var joint: Vector3 = map.sites[i].hub.global_position.lerp(work.root.global_position,1.6/(1.6+work.radius))
	while game.flight.is_running() and ticks<180:
		game.flight.custom_step(1./60)
		game._process(1./60)
		game.update_camera()
		max_turn = maxf(max_turn,absf(game.yaw-bearing)*60)
		bearing = game.yaw
		ticks += 1
		if ticks in [40,42,44]:
			var point := joint+Vector3.UP*.16
			assert(Rect2(100,120,1080,530).has_point(game.screen_point(point)))
			assert(not preload("res://tests/inspection.gd").obscured(map,point+game.camera.basis.z*24,point),str(i))
		if (ticks==42 and output) or (film and ticks%2==0):
			# Rendering may span several ticks on a software GPU. Only
			# the fixed-step replay can advance the flight during capture.
			game.flight.set_speed_scale(0.)
			if ticks==42: await capture("handoff%d"%i)
			if film and ticks%2==0: await tool_frame(film,i,ticks)
			game.flight.set_speed_scale(1.)
	print("Tool ",i," | frames ",ticks," | peak rad/s ",max_turn)
	assert(ticks>=60 and ticks<150 and max_turn<2.4)
	assert(map.primer.active(game) if i in N.PRESSES else map.polish.active(game))
	assert(not map.primer.down and not map.polish.down)
	if film:
		for j in 45:
			game._process(1./30)
			await tool_frame(film,i,ticks+1+j)
	await capture("new-tool%d"%i)
	key(KEY_ESCAPE)
	assert(not map.detail and s.north_site<0)

func tool_frame(dir: String, i: int, tick: int):
	game.hud.queue_redraw()
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	assert(image.save_jpg(dir.path_join("%d-%03d.jpg"%[i,tick]),.96)==OK)
