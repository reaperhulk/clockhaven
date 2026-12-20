extends SceneTree
## In rotor space, clip the other triangles against the axial slab
## occupied by the turning mesh. Check their projected distance from
## the axis against the full swept disc, including between frames.
const BEARING_RADIUS = 0.26
const AXIAL_MARGIN = 0.01
const RADIAL_MARGIN = 0.05

func _initialize():
	call_deferred("run")

func cut(poly: PackedVector3Array, plane: float, upper: bool) -> PackedVector3Array:
	var result := PackedVector3Array()
	if poly.is_empty(): return result
	var a := poly[-1]
	for b in poly:
		var prev := a.y<=plane if upper else a.y>=plane
		var inside := b.y<=plane if upper else b.y>=plane
		if prev != inside: result.append(a.lerp(b,(plane-a.y)/(b.y-a.y)))
		if inside: result.append(b)
		a = b
	return result

func bounds(poly: PackedVector3Array) -> Vector2:
	var lo := INF
	var hi := 0.0
	var flat := PackedVector2Array()
	for p in poly: flat.append(Vector2(p.x,p.z))
	if flat.size()>=3 and Geometry2D.is_point_in_polygon(Vector2.ZERO,flat):
		lo = 0
	var a := flat[-1]
	for v in poly:
		var b := Vector2(v.x,v.z)
		var edge := b-a
		var t := clampf(-a.dot(edge)/edge.length_squared(),0,1) if edge.length_squared()>1e-12 else 0.0
		lo = minf(lo,(a+edge*t).length())
		hi = maxf(hi,a.length())
		a = b
	return Vector2(lo,hi)

# Bound each spinning band's full axial and radial sweep. Test the
# bearing, its pillar and the deck against every orbit, including those
# on either side of the post's own band.
func check_cradle(layer: Node3D):
	var cradle := layer.find_child("MeridianCradle",true,false) as Node3D
	assert(cradle and cradle.get_child_count()==3)
	for axis in cradle.get_children():
		var frame: Transform3D = axis.global_transform.affine_inverse()
		var outer := 0.0
		var inner := INF
		var height := 0.0
		for item in axis.find_children("*","MeshInstance3D",true,false):
			var faces: PackedVector3Array = (frame*item.global_transform)*item.mesh.get_faces()
			for i in range(0,faces.size(),3):
				var band := bounds(faces.slice(i,i+3))
				inner = minf(inner,band.x)
				outer = maxf(outer,band.y)
				height = maxf(height,maxf(absf(faces[i].y),maxf(absf(faces[i+1].y),absf(faces[i+2].y))))
		# The running tire is tangent to its own track. Bound the full
		# rotating wheel by a cylinder and check its axle alignment too.
		var wheel := layer.find_child("TrackWheel%d"%axis.get_index(),true,false) as Node3D
		var pose := frame*wheel.global_transform
		assert(pose.basis.y.distance_to(Vector3.UP)<0.00001 and absf(pose.origin.y)<0.00001)
		# Project the full circular sweep onto the vertical. A tire can
		# clear all three tracks while still cutting into the compass.
		var local := cradle.global_transform.affine_inverse()*wheel.global_transform
		var vertical := local.basis.y.y
		var floor_gap := INF
		var tire := 0.0
		var width := 0.0
		for v in wheel.get_child(0).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			var r := Vector2(v.x,v.z).length()
			floor_gap = minf(floor_gap,2.325+local.origin.y+v.y*vertical-r*sqrt(1-vertical*vertical))
			tire = maxf(tire,r)
			if r>0.07: width = maxf(width,absf(v.y))
		print("Track wheel deck clearance ",floor_gap)
		assert(floor_gap>0.01)
		assert(width>0.02 and width<0.038)
		assert(absf(pose.origin.length()-tire-outer)<0.0002)
		var clearance := INF
		for item in layer.find_children("*","MeshInstance3D",true,false):
			if cradle.is_ancestor_of(item) or wheel.is_ancestor_of(item): continue
			var faces: PackedVector3Array = (frame*item.global_transform)*item.mesh.get_faces()
			for i in range(0,faces.size(),3):
				var poly := cut(cut(faces.slice(i,i+3),height+0.002,true),-height-0.002,false)
				if poly.is_empty(): continue
				var span := bounds(poly)
				clearance = minf(clearance,maxf(inner-span.y,span.x-outer))
		print("Cradle %.4f %.4f | support gap %.5f" % [inner,outer,clearance])
		assert(clearance>0.003)

# The eight spires can cross the tooth tips from below even when they
# clear the outer hand rim. A telescoping post never rises higher or
# moves closer to the dial than its installed pose.
func check_zodiac(dock: Node3D, layer: Node3D):
	var dial := dock.find_child("ZodiacFace",true,false) as Node3D
	var frame := dock.global_transform.affine_inverse()
	var outer := 0.0
	var bottom := INF
	for part in dial.get_children():
		for v in (frame*part.global_transform)*part.mesh.get_faces():
			outer = maxf(outer,Vector2(v.x,v.z).length())
			bottom = minf(bottom,v.y)
	var triangles := 0
	var highest := 0.0
	var feet := {}
	var corridor := Vector2(INF,0)
	var nearest := INF
	for item in layer.get_children():
		if not item is MeshInstance3D: continue
		var faces: PackedVector3Array = (frame*item.global_transform)*item.mesh.get_faces()
		for i in range(0,faces.size(),3):
			var triangle := faces.slice(i,i+3)
			# The core and its cage stay above the dial.
			if minf(triangle[0].y,minf(triangle[1].y,triangle[2].y))>2.5: continue
			triangles += 1
			# During extension the eaves also pass between the viaduct
			# capitals and the bearing track supports below the dial.
			var sweep := bounds(triangle)
			corridor.x = minf(corridor.x,sweep.x)
			corridor.y = maxf(corridor.y,sweep.y)
			for v in triangle:
				highest = maxf(highest,v.y)
				var index := posmod(roundi(atan2(v.x,v.z)*8/TAU),8)
				feet[index] = minf(feet.get(index,INF),v.y)
			var poly := cut(triangle,bottom-0.025,false)
			if not poly.is_empty(): nearest = minf(nearest,bounds(poly).x)
	print("Zodiac lower face %.4f | spire tips %.4f | vertical margin %.4f" % [bottom,highest,bottom-highest])
	assert(triangles>100 and outer>2.3 and highest>1.35)
	print("Lantern sweep ",corridor," | track starts at 2.565")
	assert(corridor.x>2.17+0.02 and corridor.y<2.565-0.02)
	assert(feet.size()==8)
	for foot in feet.values(): assert(absf(foot-0.072)<0.0001) # top of the brass ticks
	assert(nearest>outer+0.025)

func probe(dock,rotor, min_radius := 1.0, mate: Node3D = null, shaft := 0.0) -> float:
	var outer := 0.0
	var height := 0.0
	var bottom := 0.0
	# The Gearmill spindle extends beyond the wheel through a close-fit
	# journal. Probe its entire span separately from the broad tooth disc.
	var rear := INF
	var front := -INF
	var shaft_gap := INF
	var frame: Transform3D = rotor.global_transform.affine_inverse()
	for item in rotor.find_children("*","MeshInstance3D",true,false):
		if item.mesh is QuadMesh: continue
		# get_faces() welds vertices on a 0.0001 grid. Read the cast
		# spindle directly so a rounded edge cannot widen the tooth slab.
		var points: PackedVector3Array = item.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] if shaft>0 else item.mesh.get_faces()
		for point in (frame*item.global_transform)*points:
			var radius := Vector2(point.x,point.z).length()
			if shaft>0 and radius<=shaft+0.00001:
				rear = minf(rear,point.y)
				front = maxf(front,point.y)
				continue
			outer = maxf(outer,radius)
			height = maxf(height,point.y)
			bottom = minf(bottom,point.y)
	var clearance := INF
	var obstacle := ""
	for item in dock.find_children("*","MeshInstance3D",true,false):
		if mate and mate.is_ancestor_of(item): continue
		if not item.is_visible_in_tree() or rotor.is_ancestor_of(item) or item.mesh is QuadMesh: continue
		var vertices: PackedVector3Array = (frame*item.global_transform)*item.mesh.get_faces()
		for i in range(0,vertices.size(),3):
			var triangle := vertices.slice(i,i+3)
			if shaft>0:
				# Permit end contact with the drive at the rear plane.
				var section := cut(cut(triangle,front,true),rear+0.00001,false)
				if not section.is_empty(): shaft_gap = minf(shaft_gap,bounds(section).x-shaft)
			var poly := cut(cut(triangle,height+AXIAL_MARGIN,true),bottom-AXIAL_MARGIN,false)
			if poly.is_empty(): continue
			var span := bounds(poly)
			if span.y<BEARING_RADIUS: continue
			if span.x-outer<clearance:
				clearance = span.x-outer
				obstacle = str(item.get_path()," ",poly)
	if shaft>0:
		print(rotor.name," spindle clearance ",shaft_gap)
		assert(rear< -0.16 and front>0.13 and shaft_gap>0.003 and shaft_gap<0.008)
	print(rotor.name," radius %.4f | clearance %.4f" % [outer,clearance])
	if clearance<RADIAL_MARGIN: printerr("Interference at ",obstacle)
	assert(outer>min_radius and height>0)
	return clearance

# Count submitted geometry after static batching. Include every visible
# metalwork surface, even small bearings deep inside the mechanism.
func check_metal(city):
	var painted_vertices := 0
	for item in city.find_children("*","MeshInstance3D",true,false):
		if item.material_override!=preload("res://batch.gd").painted: continue
		var format: int = item.mesh.surface_get_format(0)
		assert(format & Mesh.ARRAY_FORMAT_COLOR)
		assert(not (format & (Mesh.ARRAY_FORMAT_TEX_UV | Mesh.ARRAY_FORMAT_TEX_UV2)))
		var size: int = item.mesh.surface_get_array_len(0)
		assert(RenderingServer.mesh_surface_get_format_attribute_stride(format,size)==4)
		painted_vertices += size
	assert(painted_vertices>0)
	print("Painted batches | ",painted_vertices," vertices with four color bytes each")
	var vertices := 0
	var unique := {}
	var resident := 0
	var triangles := 0
	var flat := 0
	for item in city.find_children("*","MeshInstance3D",true,false):
		if not item.is_visible_in_tree() or item.material_override!=city.metal: continue
		if not unique.has(item.mesh):
			unique[item.mesh] = item.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size()
			resident += unique[item.mesh]
		vertices += unique[item.mesh]
		var faces: PackedVector3Array = item.mesh.get_faces()
		triangles += faces.size()/3
		for i in range(0,faces.size(),3):
			var normal := (faces[i+1]-faces[i]).cross(faces[i+2]-faces[i])
			if normal.length_squared()<1e-18: flat += 1
	print("Metalwork | ",vertices," vertices | ",triangles," triangles | ",flat," degenerate")
	print("Metalwork buffers | ",resident," unique vertices | ",vertices-resident," reused")
	assert(vertices>resident and resident>0 and triangles>0 and flat==0)

# A rotating rim sweeps an annulus. Check both the dock and the fixed
# clutch fork at the installed pose against each moving assembly's
# radial and vertical extent. The central structure sits inside the bore.
func check_rim(city, region: int):
	var map = city.districts
	var dock = map.docks[region]
	var frame: Transform3D = dock.global_transform.affine_inverse()
	var radius: float = city.RADII[region+3]
	var carriage = city.carriage(region+3)
	carriage.position = dock.position+Vector3.UP*city.rim_height(region+3)
	carriage.scale = Vector3(radius,1,radius)
	carriage.get_node("Posts").scale.y = city.post_height(region+3)
	var bands := []
	for mesh in carriage.find_children("*","MeshInstance3D",true,false):
		var faces: PackedVector3Array = (frame*mesh.global_transform)*mesh.mesh.get_faces()
		var lower := INF
		var upper := -INF
		var inner := INF
		var outer := 0.0
		for v in faces:
			lower = minf(lower,v.y)
			upper = maxf(upper,v.y)
		for i in range(0,faces.size(),3):
			var span := bounds(faces.slice(i,i+3))
			inner = minf(inner,span.x)
			outer = maxf(outer,span.y)
		bands.append([lower,upper,inner,outer])
	assert(bands.size()>=2)
	var checked := 0
	for part in [dock,map.lines[region]]:
		for item in part.find_children("*","MeshInstance3D",true,false):
			if not item.is_visible_in_tree() or item.mesh is QuadMesh: continue
			var faces: PackedVector3Array = (frame*item.global_transform)*item.mesh.get_faces()
			for i in range(0,faces.size(),3):
				var low := minf(faces[i].y,minf(faces[i+1].y,faces[i+2].y))
				var high := maxf(faces[i].y,maxf(faces[i+1].y,faces[i+2].y))
				for band in bands:
					if high<band[0] or low>band[1]: continue
					var poly := cut(cut(faces.slice(i,i+3),band[1],true),band[0],false)
					if poly.is_empty(): continue
					checked += 1
					var span := bounds(poly)
					assert(span.y<band[2] or span.x>band[3],str(region," rim intersects ",item.get_path()," at ",poly))
	assert(checked>0)
	carriage.free()
	city.cranks.erase(region+3)

# Each bridge has a 0.87-wide deck and raised handrails. Clip the
# moving fork to the width and height of the pedestrian walkway.
func rail_clearance(map, region: int):
	var line = map.lines[region]
	var start: Vector3 = line.origin-Vector3.UP*0.76+line.axis*map.APRON
	var finish: Vector3 = map.bridge_ends(map.location(region))[1]
	var local := Transform3D(Basis.looking_at(line.axis,Vector3.UP,true),start).affine_inverse()
	var length := start.distance_to(finish)
	for part in line.find_children("*","MeshInstance3D",true,false):
		if not part.is_visible_in_tree(): continue
		var faces: PackedVector3Array = (local*part.global_transform)*part.mesh.get_faces()
		for j in range(0,faces.size(),3):
			var a := faces[j]
			var b := faces[j+1]
			var c := faces[j+2]
			if minf(a.y,minf(b.y,c.y))>0.23 or maxf(a.y,maxf(b.y,c.y))< -0.105: continue
			var slice := cut(cut(faces.slice(j,j+3),0.23,true),-0.105,false)
			for k in slice.size():
				var v := slice[k]
				slice[k] = Vector3(v.x,v.z,v.y)
			slice = cut(cut(slice,length,true),0,false)
			if slice.is_empty(): continue
			var lo := INF
			var hi := -INF
			for v in slice:
				lo = minf(lo,v.x)
				hi = maxf(hi,v.x)
			assert(hi < -0.445 or lo > 0.445,str("Bridge ",region," rail obstruction at ",slice," in ",part.get_path()))

# Sum the actual triangles on the mating plane. A flush shaft cap
# doubles part of this patch and flickers even with the clutch open.
func check_contact_skin(root: Node3D, plane: float):
	var area := 0.0
	var radius := 0.0
	for item in root.find_children("*","MeshInstance3D",true,false):
		var faces: PackedVector3Array = item.transform*item.mesh.get_faces()
		for i in range(0,faces.size(),3):
			var a := faces[i]
			var b := faces[i+1]
			var c := faces[i+2]
			if maxf(absf(a.z-plane),maxf(absf(b.z-plane),absf(c.z-plane)))>0.0001: continue
			area += absf((b-a).cross(c-a).z)*0.5
			for point in [a,b,c]:
				radius = maxf(radius,Vector2(point.x,point.y).length())
	var fill := area/(PI*radius*radius) if radius>0 else 0.0
	assert(fill>0.93 and fill<=1.0001,str("Clutch contact coverage ",fill," on ",root.get_path()))

# Test the swept cylinder, including the pressure plate's full stroke,
# against both bridge leaves. Work in the fixed journal frame so a
# closed clutch and an open one give identical clearance measurements.
func bridge_clearance(map, region: int) -> float:
	var line = map.lines[region]
	var gap := INF
	for j in 2:
		var shaft: Node3D = line.shafts[j]
		var frame := Transform3D(Basis(Vector3.RIGHT,-PI/2),Vector3.ZERO)*shaft.get_parent_node_3d().global_transform.affine_inverse()
		var radius := 0.0
		var stop := 0.0
		for item in shaft.find_children("*","MeshInstance3D",true,false):
			for v in item.transform*item.mesh.get_faces():
				stop = maxf(stop,v.z)
				radius = maxf(radius,Vector2(v.x,v.y).length())
		assert(radius>0.15)
		var contact := INF
		for item in line.sleeves[j].find_children("*","MeshInstance3D",true,false):
			for v in (frame*item.global_transform)*item.mesh.get_faces():
				contact = minf(contact,v.y)
		# Batched vertices are quantized to a ten-thousandth.
		assert(absf(contact-stop)<0.0001)
		check_contact_skin(shaft,stop)
		check_contact_skin(line.sleeves[j],-line.FACE)
		var bearing: Vector3 = frame*(line.global_transform*line.bearings[j])
		assert(absf(bearing.y-stop-line.FACE)<0.0001)
		assert(Vector2(bearing.x,bearing.z).length()<0.00001)
		for leaf in map.hinges.slice(2*region-2,2*region):
			for item in leaf.find_children("*","MeshInstance3D",true,false):
				var vertices: PackedVector3Array = (frame*item.global_transform)*item.mesh.get_faces()
				for i in range(0,vertices.size(),3):
					var poly := cut(cut(vertices.slice(i,i+3),stop,true),0,false)
					if not poly.is_empty(): gap = minf(gap,bounds(poly).x-radius)
	return gap

# Check the whole swept annulus. Individual tooth contacts with the
# specified neighbours are covered by the phase and flank tests.
func workshop_clearance(city, site: int, idler: bool):
	var row = city.takeoffs[site]
	var target: Node3D = row.idler if idler else row.ring
	var pivot := target.global_position
	var inner := 0.074 if idler else 1.37
	var outer := (14 if site==2 else 17)*2.326/58 if idler else 40*2.326/58
	var half := 0.068 if idler else 0.060
	var extent := Vector3(outer,half,outer)
	var sweep := AABB(pivot-extent,2*extent).grow(0.003)
	var gap := INF
	for part in city.find_children("*","MeshInstance3D",true,false):
		if not part.is_visible_in_tree() or part.mesh is QuadMesh: continue
		if row.idler.is_ancestor_of(part) or row.ring.is_ancestor_of(part): continue
		if idler and city.core_wheel.is_ancestor_of(part): continue
		var box: AABB = part.global_transform*part.get_aabb()
		if not box.intersects(sweep): continue
		var t: Transform3D = part.global_transform
		t.origin -= pivot
		var points: PackedVector3Array = t*part.mesh.get_faces()
		for j in range(0,points.size(),3):
			var poly := cut(cut(points.slice(j,j+3),half+0.003,true),-half-0.003,false)
			if poly.is_empty(): continue
			var span := bounds(poly)
			gap = minf(gap,maxf(span.x-outer,inner-span.y))
			assert(gap>0.003,"Workshop %d %s obstructed by %s"%[site,"idler" if idler else "ring",part.get_path()])
	return gap

# Only the six mating gears and their journal bores can occupy the
# swept volume. Clip each neighbouring triangle to the gear face slab.
func race_clearance(city):
	var map = city.districts
	var wheels: Array = map.pinions.values()
	wheels.append(city.race_driver)
	var excluded: Array = wheels.duplicate()
	excluded.append(city.distribution)
	var gap := INF
	var obstacle := ""
	var checked := 0
	for item in city.find_children("*","MeshInstance3D",true,false):
		if not item.is_visible_in_tree() or item.mesh is QuadMesh or item.get_parent() in excluded: continue
		var box: AABB = item.global_transform * item.get_aabb()
		if box.end.y<map.RACE_Y-0.055 or box.position.y>map.RACE_Y+0.055: continue
		var points: PackedVector3Array = item.global_transform*item.mesh.get_faces()
		for n in range(0,points.size(),3):
			var poly := cut(cut(points.slice(n,n+3),map.RACE_Y+0.055,true),map.RACE_Y-0.055,false)
			if poly.is_empty(): continue
			var span := bounds(poly)
			if span.y<4.9 or span.x>7: continue
			var distance := maxf(5.08*cos(PI/144)-span.y,span.x-map.PITCH*(map.RACE_TEETH+2))
			checked += 1
			for wheel in wheels:
				var relative := PackedVector3Array()
				for v in poly: relative.append(v-wheel.global_position)
				var radii := bounds(relative)
				if radii.y<0.225: continue
				var margin: float = radii.x-map.PITCH*(map.PINION_TEETH+2)
				distance = minf(distance,margin)
			if distance<gap:
				gap = distance
				obstacle = str(item.get_path()," ",poly)
	print("Ring and pinions | radial clearance %.4f" % gap)
	assert(checked>0 and is_finite(gap) and gap>=0.025,obstacle)

# Probe the actual baked pedestal just off axis, away from triangle
# fan seams. The top of the journal must support the rotating boss.
func seat_height(deck: Node3D, center: Vector3) -> float:
	var point := center.slide(Vector3.UP)+Vector3(0.037,0,0.018)
	var y := -INF
	for part in deck.get_children():
		if not part is MeshInstance3D: continue
		var faces: PackedVector3Array = part.global_transform*part.mesh.get_faces()
		for i in range(0,faces.size(),3):
			var hit = Geometry3D.segment_intersects_triangle(point,point-Vector3.UP,faces[i],faces[i+1],faces[i+2])
			if hit!=null: y = maxf(y,hit.y)
	return y

func check_pickups(city):
	var map = city.districts
	var peak := 0.0
	for id in 6:
		var pin: Node3D = map.pinions[id] if id else city.race_driver
		var seat := seat_height(city.deck,pin.global_position)
		var boss := Vector2(INF,-INF)
		var tooth := Vector2(INF,-INF)
		for v in pin.get_child(0).mesh.get_faces():
			var r := Vector2(v.x,v.z).length()
			if r<0.23: boss = Vector2(minf(boss.x,v.y),maxf(boss.y,v.y))
			if r>0.70: tooth = Vector2(minf(tooth.x,v.y),maxf(tooth.y,v.y))
		assert(boss.x<boss.y and tooth.x<tooth.y)
		assert(absf(seat-pin.global_position.y-boss.x)<0.0001)
		if not id: continue
		var line = map.lines[id]
		var spindle := INF
		for part in line.head.get_children():
			spindle = minf(spindle,part.get_aabb().position.y)
		for step in 101:
			map.extend(id,step/100.0)
			var y := pin.global_position.y
			var scale_y := pin.global_basis.y.length()
			peak = maxf(peak,absf(seat-(y+boss.x*scale_y)))
			assert(y+tooth.y*scale_y>map.RACE_Y-map.FACE/2)
			assert(y+tooth.x*scale_y<map.RACE_Y+map.FACE/2)
			if line.base.visible:
				var foot: Vector3 = line.head.to_global(Vector3.UP*spindle)
				peak = maxf(peak,foot.distance_to(pin.to_global(Vector3.UP*boss.y)))
		map.extend(id,map.DOCK_SEATED)
	assert(peak<0.0001)
	print("Pickup seating | six journals, 505 lift poses | peak gap ",peak)

# The underside is culled in upright batches. Use the lower edges
# of the hanger walls and the actual top of the fixed bronze crown.
func check_quay_seat(line, dock: Node3D):
	var foot := INF
	var crown := -INF
	var pad: Node3D = line.positioners[0].get_parent()
	for node in [dock,pad]:
		for part in node.get_children():
			if not part is MeshInstance3D: continue
			for v in part.global_transform*part.mesh.get_faces():
				var delta: Vector3 = v-line.dock_anchor
				if node==dock and delta.slide(Vector3.UP).length()<0.13*dock.scale.x:
					foot = minf(foot,delta.y)
				elif node==pad and delta.slide(Vector3.UP).length()<0.125:
					crown = maxf(crown,delta.y)
	assert(absf(foot)<0.0001 and absf(crown)<0.0001,"Quay seat %f / %f"%[foot,crown])

func check_shoe(line, j: int, beam: AABB):
	var pad: Node3D = line.positioners[j].get_parent()
	var rim := {}
	for part in pad.get_children():
		if not part is MeshInstance3D: continue
		for p in part.global_transform*part.mesh.get_faces():
			if absf(p.y-line.feet[j].y)>0.00001 or p.distance_to(line.feet[j])>0.22: continue
			var at: Vector3 = line.tie.to_local(p)
			assert(absf(at.y-beam.end.y)<0.00001)
			assert(absf(at.x)<beam.end.x and absf(at.z)<beam.end.z)
			rim[p] = true
	assert(rim.size()>=10)

func check_deployment(map):
	for region in range(1,6):
		var line = map.lines[region]
		var dock = map.docks[region]
		var pin = map.pinions[region]
		var socket: Node3D = map.hinges[2*region-1]
		var lip := INF
		for v in socket.get_child(0).mesh.get_faces():
			# Ignore the flanking trusses, which extend below the landing.
			if absf(v.x)<0.30 and v.z<0: lip = minf(lip,v.y)
		assert(is_finite(lip))
		var beam_box: AABB = line.tie.get_child(0).get_aabb()
		for angle in [0.23,0.64,1.2,1.42,1.53,1.6,1.68,1.75,1.84,1.9,2.10,2.3,2.6,3.22]:
			map.extend(region,angle)
			assert(dock.visible==(angle>2.12))
			if line.visible:
				assert(socket.scale.is_equal_approx(Vector3.ONE))
				var under := socket.to_global(Vector3.UP*lip)
				var beam: Vector3 = line.tie.to_global(Vector3.UP*beam_box.end.y)
				assert(absf(under.y-beam.y)<0.0001)
				for j in 2:
					var arm: Node3D = line.arms[j]
					if arm.visible:
						assert(line.tie.scale.is_equal_approx(Vector3.ONE))
						var foot: Vector3 = arm.to_global(line.feet[j])
						if angle==3.22: check_shoe(line,j,beam_box)
						assert(foot.distance_to(line.feet[j])<0.00001 and absf(foot.y-beam.y)<0.0001)
					if line.shafts[j].visible:
						assert(arm.scale.is_equal_approx(Vector3.ONE))
				if angle<=2.1: rail_clearance(map,region)
			if dock.visible:
				for shaft in line.shafts: assert(shaft.scale.is_equal_approx(Vector3.ONE))
				if region==4:
					check_quay_seat(line,dock)
				else:
					var edge := 2.1 if region<3 else 2.62
					assert(dock.position.distance_to(line.dock_anchor)<=edge*dock.scale.x)
			for leaf in map.hinges.slice(2*region-2,2*region):
				if not leaf.visible: continue
				assert(line.base.scale.is_equal_approx(Vector3.ONE))
				for item in leaf.find_children("*","MeshInstance3D",true,false):
					for v in item.global_transform*item.mesh.get_faces():
						assert((v-pin.global_position).dot(line.axis)>=0.79)

# The knob can stop at any angle while either ratio keeps running.
# Compare the outer envelopes of the actual meshes in shaft space.
func throw_radius(rotor: Node3D) -> float:
	var radius := 0.0
	for item in rotor.find_children("*","MeshInstance3D",true,false):
		for v in item.transform*item.mesh.get_faces():
			radius = maxf(radius,Vector2(v.x,v.z).length())
	return radius

# Check the winding key against the fully built town. Its own
# concentric journal and powered head are the intended mating parts.
func check_key(city, region: int):
	var line = city.districts.lines[region]
	var frame: Transform3D = line.winder.global_transform.affine_inverse()
	var radius := throw_radius(line.winder)
	var gap := INF
	for other in city.find_children("*","MeshInstance3D",true,false):
		if not other.is_visible_in_tree() or other.mesh is QuadMesh: continue
		if line.winder.is_ancestor_of(other) or line.head.is_ancestor_of(other): continue
		var local: Transform3D = frame*other.global_transform
		var box: AABB = local*other.get_aabb()
		if box.end.y< -0.12 or box.position.y>0.125: continue
		var faces: PackedVector3Array = local*other.mesh.get_faces()
		for i in range(0,faces.size(),3):
			var poly := cut(cut(faces.slice(i,i+3),0.125,true),-0.12,false)
			if not poly.is_empty(): gap = minf(gap,bounds(poly).x-radius)
	print("Key ",region," clearance ",gap)
	assert(radius>0.7 and is_finite(gap) and gap>RADIAL_MARGIN)

func check_barrel(city):
	# Sweep all wheel triangles through every relative phase. Only the
	# central boss may descend into the opening in the barrel lid.
	var base: Transform3D = city.spring.global_transform.affine_inverse()
	var casing: MeshInstance3D = city.spring.casing
	var lid := casing.mesh.get_aabb().end.y
	var gap := INF
	var floor_gap := INF
	var hub := 0.0
	for item in city.handwheel.find_children("*","MeshInstance3D",true,false):
		var faces: PackedVector3Array = (base*item.global_transform)*item.mesh.get_faces()
		for i in range(0,faces.size(),3):
			var tri := faces.slice(i,i+3)
			var outer := bounds(tri).y
			if outer<0.374: hub = maxf(hub,outer)
			for v in tri:
				floor_gap = minf(floor_gap,v.y-0.035)
				if outer>=0.374: gap = minf(gap,v.y-lid)
	print("Barrel | wheel ",gap," plate ",floor_gap," boss ",0.374-hub)
	assert(hub>0.35 and 0.374-hub>0.004)
	assert(is_finite(gap) and gap>0.007 and floor_gap>0.004)

func check_lamps(city):
	var radius := throw_radius(city.handwheel)
	var gap := INF
	for i in city.LAMP_ANGLES.size():
		var local: Vector3 = city.lamp_center(i)
		var p: Vector3 = city.bench.to_global(local)-city.handwheel.global_position
		var r := local.slide(Vector3.UP).length()
		assert(r-city.LAMP_RADIUS>2.62 and r+city.LAMP_RADIUS<2.82)
		gap = minf(gap,p.slide(Vector3.UP).length()-radius-city.LAMP_RADIUS)
	print("Starter wheel to lamp clearance ",gap)
	assert(radius>1.4 and gap>RADIAL_MARGIN)

func shaft_span(node: Node3D, frame: Transform3D, stub_end := -INF) -> Vector2:
	var span := Vector2(INF,-INF)
	var radius := 0.0
	for part in node.get_children():
		if not part is MeshInstance3D: continue
		var faces: PackedVector3Array = (frame*part.global_transform)*part.mesh.get_faces()
		for i in faces.size():
			var p := faces[i]
			span.x = minf(span.x,p.z)
			span.y = maxf(span.y,p.z)
			var r := Vector2(p.x,p.y)
			radius = maxf(radius,r.length())
			if p.z<=stub_end:
				var q := faces[i-2 if i%3==2 else i+1]
				# Check the flats of the polygonal bore as well as the vertices.
				assert(Geometry2D.get_closest_point_to_segment(Vector2.ZERO,r,Vector2(q.x,q.y)).length()>0.082)
	assert(radius>0.13 and radius<0.164)
	return span

func check_return_shaft(line, j: int, pad: Node3D):
	var tube: Node3D = line.returns[j]
	var inverse := tube.get_parent_node_3d().global_transform.affine_inverse()
	var stub := shaft_span(tube,inverse)
	var hub := shaft_span(line.drums[j],inverse)
	var plate: Node3D = line.plates[j]
	var original := plate.position.z
	for step in 11:
		var gap: float = line.RETURN_GAP*step/10.0
		plate.position.z = line.RETURN_FACE-line.RETURN_START-gap
		var sleeve := shaft_span(plate,inverse,stub.y)
		assert(sleeve.x<stub.y and sleeve.x>stub.x+0.044)
		assert(absf(hub.x-sleeve.y-gap)<0.0001)
	plate.position.z = original
	# Shoot along the common axis toward each stationary journal.
	var low := stub.x
	var high := hub.y
	assert(high-low>0.4)
	for side in [-1,1]:
		var end := low if side<0 else high
		var start := Vector3(0.031,0.06,(low+high)/2)
		var distance := INF
		for part in pad.get_children():
			if not part is MeshInstance3D: continue
			var faces: PackedVector3Array = (inverse*part.global_transform)*part.mesh.get_faces()
			for i in range(0,faces.size(),3):
				var hit = Geometry3D.segment_intersects_triangle(start,start+Vector3.BACK*side,
					faces[i],faces[i+1],faces[i+2])
				if hit!=null: distance = minf(distance,absf(hit.z-start.z))
		# Use the same 0.0001 casting grid as the input clutch faces.
		assert(absf(distance-absf(end-start.z))<0.0001,"Return shaft must meet both journal faces")

# Probe the baked journal directly under the rotating hub. Sampling off
# center avoids the triangle fan's common vertex and the selector above.
func check_forks(city):
	var map = city.districts
	for id in map.lines:
		var line = map.lines[id]
		for j in 2:
			var pad: Node3D = line.positioners[j].get_parent()
			check_return_shaft(line,j,pad)
			for k in 2:
				var joint: Node3D = line.wheels[j][k]
				var wheel: MeshInstance3D = joint.get_child(0)
				var local := joint.global_transform.affine_inverse()
				var top := -INF
				var point := Vector3(0.034,0,0.023)
				for part in pad.get_children():
					if not part is MeshInstance3D or part in line.positioners: continue
					var faces: PackedVector3Array = (local*part.global_transform)*part.mesh.get_faces()
					for i in range(0,faces.size(),3):
						var p = Geometry3D.segment_intersects_triangle(point+Vector3.UP,point-Vector3.UP,
							faces[i],faces[i+1],faces[i+2])
						if p!=null: top = maxf(top,p.y)
				var bottom := INF
				for v in wheel.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
					if Vector2(v.x,v.z).length()<0.125: bottom = minf(bottom,v.y)
				assert(absf(top-bottom)<0.00001,"Unseated fork hub %d/%d/%d at %f vs %f"%[id,j,k,top,bottom])
				if k==1:
					var pin: MeshInstance3D = line.positioners[j]
					var base := (local*pin.global_transform*pin.get_aabb().position).y
					assert(absf(base-wheel.get_aabb().end.y)<0.00001)
					# Check the actual contact circle through a full turn.
					# The recessed bolt must clear the stationary selector.
					var faces := wheel.mesh.get_faces()
					for step in 32:
						var axis := Vector3.BACK.rotated(Vector3.UP,TAU*(step+0.23)/32)
						for radius in [0.103,0.031]:
							var probe := axis*float(radius)
							var surface := -INF
							for i in range(0,faces.size(),3):
								var hit = Geometry3D.segment_intersects_triangle(probe+Vector3.UP,probe,
									faces[i],faces[i+1],faces[i+2])
								if hit!=null: surface = maxf(surface,hit.y)
							assert(is_finite(surface))
							if radius>0.1: assert(absf(surface-base)<0.00001)
							else: assert(surface<base-0.002)
	# The five bridges share four castings. Test each spoke on both
	# profiles. Its upper edge must pass inside the bore at both ends.
	for slot in [1,2]:
		for k in 2:
			for mesh in city.wheel_meshes[["fork",slot,k]]:
				var vertices: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
				var bore := INF
				var hub := 0.0
				var ends := []
				for p in vertices:
					var r := Vector2(p.x,p.z).length()
					if is_equal_approx(p.y,0.0525): bore = minf(bore,r)
					if is_equal_approx(p.y,preload("res://transmission.gd").SHOULDER): hub = maxf(hub,r)
					if is_equal_approx(p.y,0.04): ends.append(p)
				assert(hub>0 and is_finite(bore))
				for i in 6:
					var inner := INF
					var outer := 0.0
					for p in ends:
						var v: Vector3 = p.rotated(Vector3.UP,-i*TAU/6)
						if v.z<=0 or absf(absf(v.x)-0.02)>0.00001: continue
						inner = minf(inner,v.z)
						outer = maxf(outer,v.z)
					assert(inner<hub and outer>bore,"Spoke detached from hub or rim")
	print("Forks | 20 seated hubs, 10 return shafts, 10 selectors and 48 spoke spans")

# In belt coordinates the entire moving loop lies in a capsule about
# the Z axis. Bound each triangle against the straight span and both
# pulley wraps, including the raised wheel flanges.
func check_belt(city):
	var belt = city.belt
	var frame: Transform3D = belt.global_transform.affine_inverse()
	var low: float = belt.HEIGHT-0.071
	var high: float = belt.HEIGHT+0.123
	var radius: float = belt.radius+belt.THICKNESS
	var nearest := INF
	var obstacle := ""
	for item in city.find_children("*","MeshInstance3D",true,false):
		if not item.is_visible_in_tree() or item.mesh is QuadMesh or belt.is_ancestor_of(item): continue
		var local: Transform3D = frame*item.global_transform
		var box: AABB = local*item.get_aabb()
		if box.end.y<low or box.position.y>high or box.end.x< -1 or box.position.x>1: continue
		var vertices: PackedVector3Array = local*item.mesh.get_faces()
		for i in range(0,vertices.size(),3):
			var poly := cut(cut(vertices.slice(i,i+3),low,false),high,true)
			if poly.is_empty(): continue
			# Rotate the slab so cut() clips along the pulley axis.
			for j in poly.size():
				var p := poly[j]
				poly[j] = Vector3(p.x,p.z,p.y)
			for k in 3:
				var points := cut(poly,0,true) if k==0 else (cut(poly,belt.span,false) if k==2 else cut(cut(poly,0,false),belt.span,true))
				if points.is_empty(): continue
				for j in points.size():
					var p := points[j]
					points[j] = Vector3(p.x,0,p.y-clampf(p.y,0,belt.span))
				var gap := bounds(points).x-radius
				if gap<nearest:
					nearest = gap
					obstacle = str(item.get_path(),points)
	print("Belt clearance ",nearest)
	assert(is_finite(nearest) and nearest>0.05,obstacle)
	# Both output wheels now slide onto one full-length, keyed arbor.
	for pair in city.pairs:
		var hub: Node3D = pair[2]
		var axis: Vector3 = city.output_arbor.to_local(hub.global_position)
		assert(axis.slide(Vector3.UP).length()<.00001)
		var limits: AABB = city.output_arbor.get_aabb()
		assert(axis.y>limits.position.y and axis.y<limits.end.y)
	check_seat(city.output_arbor,belt.drums[0])
	check_seat(city.race_driver,belt.drums[1])
	var handle: Node3D = city.handle
	for part in handle.find_children("*","MeshInstance3D",true,false):
		var box: AABB = frame*part.global_transform*part.get_aabb()
		assert(box.end.y<low-0.10)

func check_seat(shaft: Node3D, pulley: Node3D):
	var seat := shaft.to_local(pulley.global_position)
	assert(seat.slide(Vector3.UP).length()<0.00001)
	var tip := -INF
	var points := layer_points(shaft)
	if shaft is MeshInstance3D: points.append_array(shaft.mesh.get_faces())
	for p in points: tip = maxf(tip,p.y)
	var foot := INF
	for p in layer_points(pulley): foot = minf(foot,p.y)
	assert(absf(tip-seat.y-foot)<0.00001,"Pulley seat gap %s"%(seat.y+foot-tip))

func check_crank(city):
	var handle: Node3D = city.handle
	var reach := throw_radius(handle)
	assert(reach>city.GRIP.x)
	for pair in city.pairs:
		var center: Vector3 = pair[1].global_position-handle.global_position
		var radius := throw_radius(pair[1])
		assert(radius>0.7)
		var gap := center.slide(Vector3.UP).length()-reach-radius
		print("Crank sweep | clearance %.4f" % gap)
		assert(gap>=RADIAL_MARGIN)

# Inspect the real geometry before the completed layers are merged.
func layer_points(node: Node3D) -> PackedVector3Array:
	var points := PackedVector3Array()
	var frame := node.global_transform.affine_inverse()
	for item in node.find_children("*","MeshInstance3D",true,false):
		points.append_array((frame*item.global_transform)*item.mesh.get_faces())
	return points

# The flank edges of a straight bevel gear are rays from one apex.
# Intersect both sets of rays with the same plane to test the whole
# conical face, including the heel and toe of each tooth.
func bevel_rays(joint: Node3D) -> Array[Vector3]:
	var part: MeshInstance3D = joint.get_child(0)
	var rays: Array[Vector3] = []
	for v in part.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		if absf(v.length()-0.36)<0.00001 and v.y<0 and v.y> -0.32 and not rays.has(v):
			rays.append(v)
	rays.sort_custom(func(a,b): return atan2(a.x,a.z)<atan2(b.x,b.z))
	assert(rays.size()==16*12)
	return rays

func bevel_edges(rays: Array[Vector3], rotation: Basis) -> Array[Vector2]:
	var edges: Array[Vector2] = []
	var previous := rotation*rays[-1].normalized()
	for ray in rays:
		var point := rotation*ray.normalized()
		if -point.y-point.z>1.05 and -previous.y-previous.z>1.05:
			for v in [previous,point]:
				edges.append(Vector2(v.x,(v.y-v.z)/sqrt(2))/(-v.y-v.z))
		previous = point
	return edges

func check_miter(post: Node3D, driven: Node3D):
	var input := bevel_rays(post)
	var output := bevel_rays(driven)
	var low := INF
	var high := 0.0
	var bearing := driven.get_parent_node_3d()
	assert(post.get_child(0).global_position.distance_to(driven.global_position)<0.00001)
	for step in 128:
		var angle := TAU*step/(128*16)
		var a := bevel_edges(input,Basis(Vector3.UP,angle))
		var b := bevel_edges(output,bearing.basis*Basis(Vector3.UP,-angle))
		var gap := INF
		for i in range(0,a.size(),2):
			for j in range(0,b.size(),2):
				if absf(a[i].x-b[j].x)>0.25: continue
				var pair := Geometry2D.get_closest_points_between_segments(a[i],a[i+1],b[j],b[j+1])
				gap = minf(gap,pair[0].distance_to(pair[1]))
		low = minf(low,gap)
		high = maxf(high,gap)
	print("Miter | 128 phases per tooth | projected clearance ",low," to ",high)
	assert(low>0.0001 and high<0.008)

func check_press(press):
	check_miter(press.riser,press.cross)
	var stem: MeshInstance3D = press.stem
	var half: float = stem.mesh.height/2
	var foot: Vector3 = press.frame.to_local(stem.to_global(Vector3.DOWN*half))
	assert(absf(foot.y-press.BED)<0.00001)
	var bevel: MeshInstance3D = press.riser.get_child(0)
	var neck: float = bevel.mesh.get_aabb().position.y*bevel.scale.y
	assert(stem.to_global(Vector3.UP*half).distance_to(press.riser.to_global(Vector3.UP*neck))<0.00001)
	var radius := 0.0
	var rear := INF
	var output := -INF
	var crank_back := INF
	for p in layer_points(press.riser):
		radius = maxf(radius,p.slide(Vector3.UP).length())
	for p in layer_points(press.cross):
		rear = minf(rear,p.y)
		output = maxf(output,p.y)
	for p in layer_points(press.crank): crank_back = minf(crank_back,p.z)
	var apex: Vector3 = press.riser.global_position
	var wall_gap: float = press.frame.get_parent().to_local(apex).z-press.WALL+rear
	var crank_gap: float = press.crank.to_global(Vector3.BACK*crank_back).distance_to(apex)-radius
	print("Press | wall clearance ",wall_gap," | crank clearance ",crank_gap)
	assert(wall_gap>0.01 and crank_gap>0.001)
	assert(press.crank.to_global(Vector3.BACK*crank_back).distance_to(press.cross.to_global(Vector3.UP*output))<0.00001)

# Once visible, the rotor's rear bearing must stay on the end of
# the shaft through every stage of radial expansion.
func check_windmill(map):
	var layer = map.lifts[1][2]
	var rotor: Node3D = layer[0].find_child("Sails",true,false)
	var shaft: Node3D = layer[0].find_child("SailShaft",true,false)
	var axle: Node3D = shaft.find_child("SailAxle",true,false)
	var pin: Node3D = layer[0].find_child("SailPinion",true,false)
	var post: Node3D = layer[0].find_child("SailRiser",true,false)
	var journal: Node3D = layer[0].find_child("SailJournal",true,false)
	layer[1].sample(1.0)
	check_miter(post,layer[0].find_child("SailMiter",true,false))
	var bore := INF
	var sleeve := 0.0
	var faces := layer_points(journal)
	for j in range(0,faces.size(),3):
		bore = minf(bore,bounds(faces.slice(j,j+3)).x)
	for p in layer_points(axle): sleeve = maxf(sleeve,p.slide(Vector3.UP).length())
	assert(bore-sleeve>0.01 and sleeve>0.12)
	var cap := 0.0
	for p in layer_points(pin): cap = maxf(cap,p.y)
	var rear := INF
	var tip := -INF
	for v in layer_points(rotor): rear = minf(rear,v.y)
	for v in layer_points(shaft): tip = maxf(tip,v.z)
	# Sample actual vertices of the sleeve-facing disk. Contact of
	# the two center points alone would allow a pin-sized bearing.
	var face: MeshInstance3D = rotor.get_child(0)
	var full: PackedVector3Array = face.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var edge := []
	for j in full.size():
		if is_equal_approx(full[j].y,rear) and is_equal_approx(full[j].slide(Vector3.UP).length(),0.19):
			edge.append(j)
	assert(edge.size()>=24)
	var cover := INF
	var poses := 0
	for i in 201:
		layer[1].sample(i/200.0)
		if post.get_parent().visible:
			assert(pin.to_global(Vector3.UP*cap).distance_to(post.global_position)<0.00001)
		if shaft.visible:
			# The leading sleeve is wider than the rod. Check its whole
			# swept cylinder as it enters and exits the rooftop bearing.
			var local := journal.global_transform.affine_inverse()*axle.global_transform
			assert(local.origin.slide(Vector3.UP).length()<0.00001)
			assert(local.basis.y.normalized().is_equal_approx(Vector3.UP))
			assert(local.basis.x.length()*sleeve+0.01<bore)
		if not rotor.get_parent().visible: continue
		var contact := rotor.to_global(Vector3.UP*rear)
		assert(shaft.visible and contact.distance_to(shaft.to_global(Vector3.BACK*tip))<0.0001)
		var weight := 0.0
		var folded := full
		if face.get_blend_shape_count():
			weight = face.get_blend_shape_value(0)
			folded = face.mesh.surface_get_blend_shape_arrays(0)[0][Mesh.ARRAY_VERTEX]
		for j in edge:
			var vertex := full[j].lerp(folded[j],weight)
			var radius := contact.distance_to(rotor.to_global(vertex))
			cover = minf(cover,radius*cos(PI/24)-sleeve)
		poses += 1
	assert(poses>=80 and cover>0 and face.get_blend_shape_count()==0)
	print("Windmill | minimum hub overlap beyond shaft ",cover)
	print("Windmill | ",poses," seated rotor poses | journal clearance ",bore-sleeve)

# Sweep the entire moving shoulder past the stationary deck and
# handrail posts, allowing only the thrust contact at the feet.
func check_carrier(map):
	var dock: Node3D = map.docks[4]
	var gear: Node3D = map.drives[4].rim
	var fleet: Node3D = map.lifts[4][3][0]
	assert(fleet.get_parent()==gear and fleet.basis==Basis.IDENTITY)
	var carrier: MeshInstance3D = gear.get_node("TowCarrier")
	var deck := dock.global_transform.affine_inverse()
	var points: PackedVector3Array = (deck*carrier.global_transform)*carrier.mesh.get_faces()
	var base := INF
	var top := -INF
	var sections := {}
	for point in points:
		base = minf(base,point.y)
		top = maxf(top,point.y)
	# Separate the narrow keys, the broad shoulder and the uprights.
	# Only vertical faces contribute depth to each swept annulus.
	for i in range(0,points.size(),3):
		var tri := points.slice(i,i+3)
		var low := minf(tri[0].y,minf(tri[1].y,tri[2].y))
		var high := maxf(tri[0].y,maxf(tri[1].y,tri[2].y))
		if high-low<0.0001: continue
		var band := Vector2(low,high)
		var extent := bounds(tri)
		var prev: Vector2 = sections.get(band,extent)
		sections[band] = Vector2(minf(extent.x,prev.x),maxf(extent.y,prev.y))
	assert(sections.size()>=4)
	assert(absf(base-gear.position.y-map.drives[4].FACE/2)<0.0001)
	var rail := INF
	for point in layer_points(fleet):
		rail = minf(rail,(deck*fleet.global_transform*point).y)
	assert(absf(top-rail)<0.0001,str(top," rail at ",rail))
	var bridge: Node3D = map.lines[4]
	var fixtures := dock.find_children("*","MeshInstance3D",true,false)
	fixtures.append_array(bridge.find_children("*","MeshInstance3D",true,false))
	for part in fixtures:
		if gear.is_ancestor_of(part) or not part.is_visible_in_tree(): continue
		var faces: PackedVector3Array = (deck*part.global_transform)*part.mesh.get_faces()
		for i in range(0,faces.size(),3):
			var tri := faces.slice(i,i+3)
			var low := minf(tri[0].y,minf(tri[1].y,tri[2].y))
			var high := maxf(tri[0].y,maxf(tri[1].y,tri[2].y))
			if high<base or low>top: continue
			for band in sections:
				if high<=band.x+0.0001 or low>=band.y-0.0001: continue
				var poly := cut(cut(tri,band.y,true),band.x,false)
				if poly.is_empty(): continue
				var span := bounds(poly)
				var envelope: Vector2 = sections[band]
				assert(span.y<envelope.x or span.x>envelope.y,str("Tow carrier interference ",part.get_path(),poly))
	sweep_landing(map,4,dock,sections,"tow cage")
	print("Tow carrier | ",sections.size()," swept sections from dock gear to balloon rail")

# All six handles must land on exposed enamel. Find the actual colored
# edges in the mesh rather than comparing two copies of the HUD formula.
func check_rail(fleet, motion):
	const State = preload("res://kingdom.gd")
	var track: Node3D = fleet.get_child(0)
	var model: MeshInstance3D = track.get_child(0)
	var arrays := model.mesh.surface_get_arrays(0)
	var edges := PackedVector3Array()
	for i in arrays[Mesh.ARRAY_VERTEX].size():
		var tint: Color = arrays[Mesh.ARRAY_COLOR][i]
		if tint.g<0.96 or tint.r>0.41: continue
		var p: Vector3 = track.transform*model.transform*arrays[Mesh.ARRAY_VERTEX][i]
		if absf(p.y-0.411)<0.0001: edges.append(p)
	for i in 6:
		for radius in [2.40,2.46]:
			var p: Vector3 = Vector3.BACK.rotated(Vector3.UP,(i+0.25)*TAU/6)*radius+Vector3.UP*0.411
			var found := false
			for edge in edges:
				if edge.distance_to(p)<0.0001: found = true
			assert(found,"Rail marker misses its inlay")
	for i in 2:
		motion.sample([State.RAIL_START,State.RAIL_STOP][i])
		assert(fleet.get_child(2+i*2).scale.is_equal_approx(Vector3.ONE))
		assert(fleet.get_child(4+i*2).scale.y<0.99)
	motion.sample(1.0)

func check_harbor(map):
	var layers: Array = map.lifts[4]
	for layer in layers: layer[1].sample(1.0)
	for quay in layers[0][0].get_children():
		for v in layer_points(quay):
			# Adjacent tapered blocks leave a reveal on each side.
			assert(absf(v.x)+0.025<(1.75+v.z)*tan(PI/12))
			assert(Vector2(v.x,1.75+v.z).length()<2.33)
	var fixed = layers[2][0]
	var fleet = layers[3][0]
	check_rail(fleet,layers[3][1])
	var anchors := {}
	for i in 4:
		var berth: Node3D = fixed.get_child(i)
		var support: Node3D = layers[1][0].get_child(6 if not i else 2*i-1)
		var top := AABB(layer_points(support)[0],Vector3.ZERO)
		for v in layer_points(support): top = top.expand(v)
		assert(berth.position.distance_to(support.position+Vector3.UP*top.end.y)<0.0001)
		anchors[berth] = support
		if i:
			for v in layer_points(berth):
				var pos: Vector3 = berth.position+v
				assert(pos.slide(Vector3.UP).length()<2.18 and pos.y<3.25)
	for i in 3:
		var rod: Node3D = fleet.get_child(1+i*2)
		var berth: Node3D = fleet.get_child(2+i*2)
		anchors[berth] = rod
		var height := 0.0
		for v in layer_points(rod):
			height = maxf(height,v.y)
			assert(rod.position.slide(Vector3.UP).length()-v.slide(Vector3.UP).length()>2.23)
		assert(berth.position.distance_to(rod.position+Vector3.UP*height)<0.0001)
		# Bound every rotating triangle over a full revolution. The
		# basket clears the fixed silk radially, the hull clears above.
		var points := layer_points(berth)
		for j in range(0,points.size(),3):
			var tri := points.slice(j,j+3)
			var low := minf(tri[0].y,minf(tri[1].y,tri[2].y))
			assert(berth.position.y+low>3.30 or berth.position.slide(Vector3.UP).length()-bounds(tri).y>2.22)
	var bottoms := {}
	for berth in anchors:
		var bottom := INF
		for v in layer_points(berth): bottom = minf(bottom,v.y)
		bottoms[berth] = bottom
	for i in 101:
		layers[2][1].sample(i/100.0)
		layers[3][1].sample(i/100.0)
		for berth in anchors:
			if not berth.visible: continue
			assert(anchors[berth].scale.y>0.99999)
			assert(absf(berth.scale.y*bottoms[berth])<0.0001)
	print("Cloudspire | 12 quays, 7 seated baskets, 101 inflation poses and full fleet sweep")

# Two active lifts may share geometry, never pose, scale or visibility.
func check_carriages(city):
	var shop = city.carriage(0)
	var left = city.carriage(4)
	var right = city.carriage(5)
	assert(shop.get_child(0).mesh!=left.get_child(0).mesh)
	assert(left.get_child(0).mesh==right.get_child(0).mesh)
	for i in left.get_node("Posts").get_child_count():
		var piece = left.get_node("Posts").get_child(i)
		assert(piece.mesh==shop.get_node("Posts").get_child(i).mesh)
		assert(piece.mesh==right.get_node("Posts").get_child(i).mesh)
	left.rotation.y = 0.75
	left.get_node("Posts").hide()
	left.scale = Vector3.ONE*2
	assert(right.transform==Transform3D.IDENTITY and right.get_node("Posts").visible)
	for id in [0,4,5]:
		city.cranks[id].free()
		city.cranks.erase(id)
	print("PASS: shared carriage meshes with independent lift transforms")

# Test separate swept annuli for the tooth roots, main plate and raised
# crank. The lip supports the plate and the crank passes over the pinion.
func check_dome(dock: Node3D):
	var roof := dock.find_child("Dome",true,false) as Node3D
	var pin := dock.find_child("RoofPinion",true,false) as Node3D
	var frame := roof.global_transform.affine_inverse()
	var vertices := layer_points(roof)
	var gap := INF
	for slab in [Vector2(1.941,1.949),Vector2(1.949,2.08),Vector2(2.08,2.28)]:
		var inner := INF
		var outer := 0.0
		for i in range(0,vertices.size(),3):
			var poly := cut(cut(vertices.slice(i,i+3),slab.y-0.0001,true),slab.x+0.0001,false)
			if poly.is_empty(): continue
			var span := bounds(poly)
			inner = minf(inner,span.x)
			outer = maxf(outer,span.y)
		assert(inner>0.47 and outer>1.08)
		for part in dock.find_children("*","MeshInstance3D",true,false):
			if not part.is_visible_in_tree() or roof.is_ancestor_of(part) or part.mesh is QuadMesh: continue
			# The involute contact below the handle is tested tooth by tooth.
			if pin.is_ancestor_of(part) and slab.y<2.1: continue
			var faces: PackedVector3Array = (frame*part.global_transform)*part.mesh.get_faces()
			for i in range(0,faces.size(),3):
				var poly := cut(cut(faces.slice(i,i+3),slab.y-0.0001,true),slab.x+0.0001,false)
				if poly.is_empty(): continue
				var span := bounds(poly)
				gap = minf(gap,maxf(inner-span.y,span.x-outer))
		print("Dome sweep ",slab," | ",inner," to ",outer," | gap ",gap)
	assert(gap>0.025 and is_finite(gap))

# Clip the roof and both flues to each rotor's occupied height. The
# housing is batched on completion, so use the real transformed triangles.
func check_stacks(city):
	var gap := INF
	var crown: Node3D = city.workshop_lifts[1][1]
	for pair in city.works_pairs:
		for wheel in pair:
			var rotor: MeshInstance3D = wheel
			var box := rotor.get_aabb()
			var radius := 0.0
			for v in rotor.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				radius = maxf(radius,Vector2(v.x,v.z).length())
			var frame := rotor.global_transform.affine_inverse()
			for part in crown.find_children("*","MeshInstance3D",true,false):
				if city.works_carrier.is_ancestor_of(part): continue
				var points: PackedVector3Array = (frame*part.global_transform)*part.mesh.get_faces()
				for i in range(0,points.size(),3):
					var poly := cut(cut(points.slice(i,i+3),box.end.y,true),box.position.y,false)
					if poly.is_empty(): continue
					gap = minf(gap,bounds(poly).x-radius)
	print("Brassworks gear to flue gap ",gap)
	assert(is_finite(gap) and gap>0.05)

func run():
	var game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	# Triangle probes walk MeshInstance3D nodes. Expose the individual
	# pinions at their live axle transforms for all clearance checks.
	for socket in game.island.districts.sockets:
		socket.hide()
		for wheel in socket.wheels: wheel.get_child(0).show()
	var s = game.state
	check_windmill(game.island.districts)
	for id in [1,2]: check_roof_lift(game.island.districts,id)
	check_harbor(game.island.districts)
	check_carriages(game.island)
	check_lamps(game.island)
	s.levels = [5,5,5,1]
	s.projects = [3,3,4,4,4]
	s.couplings.fill(1)
	game.island.populate(s)
	game._process(3)
	# Probe the individual source triangles, including all deployed bridges.
	game.island.districts.overview_mode(false)
	var sunwheel: Node3D = game.island.districts.docks[1]
	var takeoff := sunwheel.find_child("SailPinion",true,false) as Node3D
	var windlass := sunwheel.find_child("Windlass",true,false) as Node3D
	var pin_gap := probe(sunwheel,takeoff,0.43,windlass)
	assert(pin_gap>RADIAL_MARGIN and is_finite(pin_gap))
	check_sky_gallery(game)
	check_forks(game.island)
	check_stacks(game.island)
	check_press(game.island.press)
	var mill: Node3D = game.island.sites[0]
	var wheel := mill.find_child("MillWheel",true,false)
	var pinion := mill.find_child("MillPinion",true,false)
	assert(wheel and pinion)
	var riser: Node3D = mill.find_child("MillRiser",true,false)
	var cross: Node3D = mill.find_child("MillCross",true,false)
	check_miter(riser,cross)
	var rear := INF
	var radial := 0.0
	for v in layer_points(cross): rear = minf(rear,v.y)
	for v in layer_points(riser): radial = maxf(radial,v.slide(Vector3.UP).length())
	assert(game.island.MILL_POST+rear>0.815)
	assert(game.island.MILL_POST+radial<game.island.MILL_SEAT)
	for t in [0.0,0.5,1.0]:
		game.island.lift_workshop(0,t)
		for pair in [[wheel,pinion,0.59],[pinion,wheel,0.32]]:
			var gap := probe(mill,pair[0],pair[2],pair[1],(24 if pair[0]==wheel else 12)*game.island.MILL_UNIT*0.089)
			assert(gap>RADIAL_MARGIN and is_finite(gap))
	check_cradle(game.island.districts.lifts[5][2][0])
	check_zodiac(game.island.districts.docks[5],game.island.districts.lifts[5][3][0])
	check_dome(game.island.districts.docks[2])
	check_crank(game.island)
	check_belt(game.island)
	check_barrel(game.island)
	check_pickups(game.island)
	check_deployment(game.island.districts)
	race_clearance(game.island)
	for i in 3:
		var driver: float = workshop_clearance(game.island,i,true)
		var rim: float = workshop_clearance(game.island,i,false)
		print("Workshop ",i," | idler ",driver," | ring ",rim)
	check_metal(game.island)
	var map = game.island.districts
	for pair in [[1,"Sails"],[3,"Paddles"]]:
		var dock = map.docks[pair[0]]
		var rotor = dock.find_child(pair[1],true,false)
		assert(rotor and rotor.is_visible_in_tree())
		var gap := probe(dock,rotor)
		assert(gap>=RADIAL_MARGIN and is_finite(gap))
	for region in range(1,6):
		check_key(game.island,region)
		rail_clearance(map,region)
		check_rim(game.island,region)
		check_dock_drive(map,region)
	check_carrier(map)
	for density in [32.0,160.0]:
		game.island.wheel_detail(density)
		for region in range(1,6):
			var margin := bridge_clearance(map,region)
			print("Bridge ",region," clearance ",margin," at ",density," px/unit")
			assert(is_finite(margin) and margin>0.03)
	print("PASS: bridge shafts, hand rims, windmill sails and tidal paddles clear their surroundings")
	quit()

# Find the underside of the carrier, including the shoes. Both the
# radius and depth grow monotonically, so the final lower cylinder
# includes every intermediate position, independent of phase.
func check_sky_gallery(game):
	var map = game.island.districts
	var lanes: Node3D = map.sky_lanes
	assert(lanes.is_visible_in_tree() and lanes.scale.is_equal_approx(Vector3.ONE))
	var floor_y := INF
	var outer := 0.0
	var roof_y := -INF
	for part in lanes.find_children("*","MeshInstance3D",true,false):
		if part.mesh is QuadMesh: continue
		for p in part.global_transform*part.mesh.get_faces():
			outer = maxf(outer,p.slide(Vector3.UP).length())
			floor_y = minf(floor_y,p.y)
			roof_y = maxf(roof_y,p.y)
	assert(outer>map.LANE_RADIUS+0.4 and floor_y<game.island.KEEL_Y)
	var nearest := INF
	for ward in game.streets.get_children():
		for part in ward.get_children():
			var faces: PackedVector3Array = part.global_transform*part.mesh.get_faces()
			for i in range(0,faces.size(),3):
				var poly := cut(faces.slice(i,i+3),floor_y-0.02,false)
				if not poly.is_empty(): nearest = minf(nearest,bounds(poly).x)
	print("Gallery | floor ",floor_y," | hull radius ",outer," | nearest street ",nearest)
	assert(nearest>outer+0.03 and is_finite(nearest))
	# Masts extend only after the shoes have passed outside the
	# main deck. Check the bridges, gearboxes and outlying plinths.
	var band := Vector2(floor_y-0.02,roof_y+0.02)
	var sweep := Vector2(6.3,outer+0.03)
	for root_node in [map,game.island.deck]:
		var parts := []
		for item in root_node.find_children("*","MeshInstance3D",true,false):
			if lanes.is_ancestor_of(item) or not item.is_visible_in_tree() or item.mesh is QuadMesh: continue
			var box: AABB = item.global_transform*item.get_aabb()
			if box.position.y>band.y or box.end.y<band.x: continue
			parts.append([item.global_transform*item.mesh.get_faces(),box])
		assert(not intersects_landing(parts,Transform3D.IDENTITY,band,sweep),"Sky lane obstruction in "+str(root_node.get_path()))

# Sweep the actual dock castings against the fixed foundation and lift
# hardware. The mating pair is covered separately by the involute tests.
func check_dock_drive(map, region: int):
	var dock: Node3D = map.docks[region]
	var drive = map.drives[region]
	var gap := probe(dock,drive.pinion,0.43,drive.rim)
	assert(gap>RADIAL_MARGIN and is_finite(gap))
	var bridge: Node3D = map.lines[region]
	assert(probe(bridge,drive.pinion,0.43)>RADIAL_MARGIN)
	var fixtures := dock.find_children("*","MeshInstance3D",true,false)
	fixtures.append_array(bridge.find_children("*","MeshInstance3D",true,false))
	var frame: Transform3D = drive.rim.global_transform.affine_inverse()
	var inner := INF
	var outer := 0.0
	var half: float = drive.FACE/2
	for point in drive.rim.get_child(0).mesh.get_faces():
		var r := Vector2(point.x,point.z).length()
		inner = minf(inner,r)
		outer = maxf(outer,r)
	inner *= cos(PI/(2*drive.teeth))
	var seated := false
	for item in fixtures:
		if drive.rim.is_ancestor_of(item) or drive.pinion.is_ancestor_of(item): continue
		if not item.is_visible_in_tree() or item.mesh is QuadMesh: continue
		var points: PackedVector3Array = (frame*item.global_transform)*item.mesh.get_faces()
		for i in range(0,points.size(),3):
			var tri := points.slice(i,i+3)
			if absf(tri[0].y+half)<0.0001 and absf(tri[1].y+half)<0.0001 and absf(tri[2].y+half)<0.0001:
				var pad := bounds(tri)
				if pad.x<inner and pad.y>inner: seated = true
			var poly := cut(cut(tri,half+0.008,true),-half+0.0001,false)
			if poly.is_empty(): continue
			var span := bounds(poly)
			assert(span.y<inner or span.x>outer,str(region," race interference ",item.get_path()," ",poly))
	assert(seated)
	# Restrict the shaft sweep to the space between its two journals.
	# Check that both housings actually meet the shaft on its centerline.
	var radial: Transform3D = Transform3D(Basis(Vector3.RIGHT,-PI/2),Vector3.ZERO)*drive.rod.global_transform.affine_inverse()
	var end: Vector3 = radial*drive.pinion.global_position
	assert(absf(Vector2(end.x,end.z).length()-drive.DROP)<0.00001)
	var start_contact := false
	var end_contact := false
	for item in fixtures:
		if drive.rod.is_ancestor_of(item) or not item.is_visible_in_tree() or item.mesh is QuadMesh: continue
		var box: AABB = radial*item.global_transform*item.get_aabb()
		if not box.intersects(AABB(Vector3(-0.11,0,-0.11),Vector3(0.22,end.y,0.22))): continue
		var points: PackedVector3Array = (radial*item.global_transform)*item.mesh.get_faces()
		for i in range(0,points.size(),3):
			var tri := points.slice(i,i+3)
			var contact = Geometry3D.segment_intersects_triangle(Vector3.ZERO,Vector3.UP*end.y,tri[0],tri[1],tri[2])
			if contact!=null:
				if contact.y<0.035: start_contact = true
				if contact.y>end.y-0.195: end_contact = true
			var poly := cut(cut(tri,end.y-0.195,true),0.035,false)
			if not poly.is_empty(): assert(bounds(poly).x>0.105,str(region," shaft interference ",poly))
	assert(start_contact and end_contact)
	var race := {Vector2(-half,half+0.008):Vector2(inner,outer)}
	sweep_landing(map,region,drive.rim,race,"race")
	var pin: MeshInstance3D = drive.pinion.get_child(0)
	var radius := 0.0
	var slab := Vector2(INF,-INF)
	for v in pin.transform*pin.mesh.get_faces():
		radius = maxf(radius,Vector2(v.x,v.z).length())
		slab.x = minf(slab.x,v.y)
		slab.y = maxf(slab.y,v.y)
	sweep_landing(map,region,drive.pinion,{slab:Vector2(0,radius)},"pinion")

# Each cam pose sweeps the full angular range, independent of the gear's
# initial phase. Keep the bridge fixed and transform into the growing part.
func sweep_landing(map, region: int, rotor: Node3D, sections: Dictionary, label: String):
	var parts := []
	for item in map.lines[region].find_children("*","MeshInstance3D",true,false):
		if item.is_visible_in_tree():
			parts.append([item.global_transform*item.mesh.get_faces(),item.global_transform*item.get_aabb()])
	assert(not parts.is_empty() and not sections.is_empty())
	var hits := []
	for j in range(1,81):
		map.extend(region,lerpf(map.DOCK_RISE,map.DOCK_SEATED,j/80.0))
		var frame := rotor.global_transform.affine_inverse()
		for band in sections:
			if intersects_landing(parts,frame,band,sections[band]):
				hits.append(j)
				break
	print("Landing ",region," ",label," | 80 poses | interference ",hits)
	assert(hits.is_empty())

func intersects_landing(parts: Array, frame: Transform3D, band: Vector2, radii: Vector2) -> bool:
	var r := radii.y
	var volume := AABB(Vector3(-r,band.x,-r),Vector3(2*r,band.y-band.x,2*r))
	for item in parts:
		if not volume.intersects(frame*item[1]): continue
		var points: PackedVector3Array = frame*item[0]
		for i in range(0,points.size(),3):
			var poly := cut(cut(points.slice(i,i+3),band.y,true),band.x,false)
			if poly.is_empty(): continue
			var span := bounds(poly)
			if span.y>=radii.x and span.x<=r: return true
	return false

# Both roof trains telescope out of the near bay. Check the entire
# corridor occupied by the pinion from the first radial stroke onward.
func check_roof_lift(map, id: int):
	var dock: Node3D = map.docks[id]
	var pin := dock.find_child("RoofPinion",true,false) as Node3D
	var axle := dock.find_child("RoofArbor",true,false) as Node3D
	var rim := dock.find_child("Windlass" if id==1 else "Dome",true,false) as Node3D
	var layers: Array = map.lifts[id]
	for layer in layers: layer[1].sample(1.0)
	check_roof_seats(layers,id)
	var reach := 0.0
	var bottom := INF
	for v in layer_points(pin):
		reach = maxf(reach,Vector2(v.x,v.z).length())
		bottom = minf(bottom,v.y)
	var top := 0.0
	for v in layer_points(axle): top = maxf(top,v.y)
	var gap := INF
	for v in layer_points(layers[0][0]):
		if v.z>0 and v.y>0: gap = minf(gap,absf(v.x)-reach)
	assert(gap>0.03 and is_finite(gap),str(gap))
	var target: float = (map.MILL_PITCH if id==1 else map.DOME_PITCH)*4.0/3
	var layer: Array = layers[2 if id==1 else 1]
	var cam = layer[1]
	# The involute check covers the teeth. Bound the fully rotating
	# handles above them against the maximum tip radius beneath.
	var face := 0.035 if id==1 else 0.053
	var plane: float = 0 if id==1 else map.DOME_Y
	var grip_gap := INF
	var points := layer_points(rim)
	for i in range(0,points.size(),3):
		var tri := points.slice(i,i+3)
		if maxf(tri[0].y,maxf(tri[1].y,tri[2].y))<=plane+face+0.0001: continue
		if bounds(tri).y+reach<=target: continue
		grip_gap = minf(grip_gap,minf(tri[0].y,minf(tri[1].y,tri[2].y))-plane-face)
	assert(grip_gap>0.009 and is_finite(grip_gap),str(grip_gap))
	var samples := 0
	for i in 301:
		cam.sample(i/300.0)
		var active := pin.get_parent_node_3d()
		while active!=layer[0] and active.visible: active = active.get_parent_node_3d()
		if active!=layer[0]: continue
		var scale_x := pin.global_basis.x.length()
		var center := rim.to_global(Vector3.ZERO if id==1 else Vector3.UP*map.DOME_Y)
		var delta := pin.global_position-center
		assert(absf(delta.y)<0.00001 and absf(delta.length()-target*scale_x)<0.00001)
		assert(pin.to_global(Vector3.UP*bottom).distance_to(axle.to_global(Vector3.UP*top))<0.00001)
		samples += 1
	assert(samples>150)
	print("Roof drive ",id," | ",samples," seated poses | terrace clearance ",gap," | grip ",grip_gap)

# The second lift must start exactly on the first lift's finished roofs.
# Check the mounting polygons themselves, including their narrowest span.
func check_roof_seats(layers, id: int):
	var margin := INF
	for i in range(1,16,2):
		var roof: MeshInstance3D = layers[0][0].find_child(("SunRoof%d" if id==1 else "Cupola%d")%i,true,false)
		var cap: MeshInstance3D = layers[1][0].find_child(("Steeple%d" if id==1 else "Finial%d")%i,true,false)
		var pose := roof.global_transform.affine_inverse()*cap.global_transform
		var seat := roof.get_aabb().end.y
		var radius := 0.0
		for v in roof.mesh.get_faces():
			if absf(v.y-seat)<0.0001: radius = maxf(radius,Vector2(v.x,v.z).length())
		var foot := INF
		for v in pose*cap.mesh.get_faces():
			foot = minf(foot,v.y)
			if absf(v.y-seat)<0.0001:
				margin = minf(margin,radius*cos(PI/8)-Vector2(v.x,v.z).length())
		assert(absf(foot-seat)<0.0001)
		# Sample the actual mesh transform throughout its radial opening.
		# Its base stays centered on the roof and cannot jump to full width.
		var cam = layers[1][1]
		var mount := cap.get_parent_node_3d()
		var found := false
		for stroke in cam.strokes:
			if stroke[0]!=mount: continue
			found = true
			for sample in 17:
				var t := sample/16.
				cam.sample(lerpf(stroke[1],stroke[2],t))
				var local := roof.global_transform.affine_inverse()*cap.global_transform
				assert(local.origin.distance_to(Vector3.UP*seat)<.0001)
				var extent := maxf(.001,smoothstep(0,1,t))
				assert(absf(local.basis.x.length()-extent)<.0001 and absf(local.basis.z.length()-extent)<.0001)
			break
		assert(found)
		cam.sample(1.)
	assert(is_finite(margin) and margin>0.002)
	print("District ",id," | 8 seated finials | minimum radial margin ",margin)
