extends "res://tests/bench.gd"
## Recover the divisions from the brass tips. Use the tilted cradle's
## coordinate system to measure each apparent turn independently.
func divisions(wheel: Node3D, radius: float) -> int:
	var angles := PackedFloat32Array()
	for part in wheel.get_children():
		for v in part.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			var local: Vector3 = part.transform*v
			if absf(local.y-0.0795)>0.0001: continue
			if Vector2(local.x,local.z).length()>radius-0.02: continue
			angles.append(atan2(local.x,local.z))
	angles.sort()
	var centers := []
	for i in angles.size():
		if angle_difference(angles[i-1],angles[i])>0.06:
			centers.append(angles[i])
	return centers.size()

func run():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	s.levels = [3,2,3,1]
	s.projects = [3,3,4,4,3]
	s.couplings = [1,1,1,1,0]
	s.brass = 86500
	game.island.populate(s)
	game.act("home")
	game._process(4)
	var cradle: Node3D = game.find_child("MeridianCradle",true,false)
	var count := []
	for i in 3:
		var rotor := cradle.get_child(i).get_child(0)
		count.append(divisions(rotor,1.45+i*0.31))
	print("Meridian marks ",count)
	assert(count==[60,48,36])
	assert(s.invest(5,3))
	var wheels := []
	var radii := []
	var previous := [0.0,0.0,0.0]
	var slip := 0.0
	for i in 3:
		var wheel: Node3D = game.find_child("TrackWheel%d"%i,true,false)
		var tire := 0.0
		for p in wheel.get_child(0).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			tire = maxf(tire,Vector2(p.x,p.z).length())
		var center := cradle.get_child(i).to_local(wheel.global_position) as Vector3
		radii.append(Vector2(tire,center.length()-tire))
		wheels.append(wheel)
	var prior := [0.0,0.0,0.0]
	var speed := [0.0,0.0,0.0]
	var peak := Vector3.ZERO
	var dt := 1.0/60
	var old := 0.0
	for step in 300:
		if step==24: assert(s.wind())
		if step==49: s.shift(true)
		if step==113: assert(s.uncouple(5))
		if step==138: assert(s.fit(5,2))
		var before: float = s.shafts[4]
		game._process(dt)
		var velocity: float = (s.shafts[4]-before)/dt
		for i in 3:
			var axis: Node3D = cradle.get_child(i)
			var ray: Vector3 = axis.to_local(axis.get_child(0).to_global(Vector3.BACK))
			var angle := atan2(ray.x,ray.z)
			var ratio: float = (12.0 if i==1 else -12.0)/count[i]
			peak.x = maxf(peak.x,absf(angle_difference(angle,s.shafts[4]*ratio)))
			# Sum the signed arcs on both sides of the contact. Even if
			# the band looks correct, a reversed or idle tire must fail.
			var wheel: Node3D = wheels[i]
			var mark := axis.to_local(wheel.to_global(Vector3.BACK))-axis.to_local(wheel.global_position)
			var roll := atan2(mark.x,mark.z)
			var arc := angle_difference(prior[i],angle)
			var step_arc := angle_difference(previous[i],roll)
			slip = maxf(slip,absf(step_arc*radii[i].x+arc*radii[i].y))
			previous[i] = roll
			var angular_speed := arc/dt
			if step: peak.y = maxf(peak.y,absf(angular_speed-velocity*ratio))
			if step>1: peak.z = maxf(peak.z,absf(angular_speed-speed[i]-(velocity-old)*ratio)/dt)
			prior[i] = angle
			speed[i] = angular_speed
		old = velocity
	print("Meridian peak slip per frame ",slip)
	assert(slip<0.00001)
	print("Meridian peak phase, velocity, acceleration deviations ",peak)
	assert(peak.x<0.00001 and peak.y<0.00025 and peak.z<0.03)
	print("PASS: graduation counts and signed transmission through the three celestial rings")
	quit()
