extends Node3D
## A line shaft runs from the common drive ring to either dog clutch.
const Batch = preload("res://batch.gd")
const State = preload("res://kingdom.gd")
const Metal = preload("res://metalwork.gd")
const UP = Vector3.UP
var origin: Vector3
var ports: Array[Vector3] = []
var shaft: Node3D
var wheels := []
var positioners := []
var preview := Vector3.INF
var axis: Vector3
var head: Node3D
var last_angles := [0.0,0.0]
var last_shaft := 0.0
var powered := 0

func build(c, ends: PackedVector3Array):
	origin = ends[0]+UP*0.51
	axis = (ends[1]-ends[0]).normalized()
	var tangent := axis.cross(UP).normalized()
	head = c.group(self,origin)
	c.drum(head,-UP*0.21,0.34,0.42,c.DARK,-1,12)
	c.drum(head,Vector3.ZERO,0.41,0.11,c.GOLD,-1,20)
	c.drum(head,UP*0.09,0.32,0.095,c.BRONZE)
	for i in 6: c.drum(head,c.ring_point(i*TAU/6,0.25,0.16),0.045,0.05,c.LIT,-1,6)
	Batch.bake(head)
	shaft = c.group(self,origin)
	c.drum(shaft,Vector3(0,0,0.5),0.144,1.0,c.BRONZE,-1,12).rotation.x=PI/2
	for i in 12:
		var p: Vector3 = c.ring_point(TAU*i/6,0.147)
		c.box(shaft,Vector3(p.x,p.z,(i+0.5)/12.0),Vector3(0.066,0.066,0.078),"54ebed")
	for z in [0.08,0.5,0.92]:
		c.drum(shaft,Vector3(0,0,z),0.188,0.074,c.GOLD,-1,12).rotation.x=PI/2
	Batch.bake(shaft)
	for slot in [1,2]:
		var target := ends[1]+UP*0.5+tangent*(-1.05 if slot==1 else 1.05)
		ports.append(target)
		var pad = c.group(self,target)
		c.drum(pad,-UP*0.29,0.47,0.41,c.DARK,0.55,16)
		c.drum(pad,-UP*0.097,0.55,0.058,c.GOLD,-1,24)
		c.drum(pad,-UP*0.05,0.51,0.051,c.DARK,-1,24)
		var pin = c.drum(pad,UP*0.086,0.11,0.23,"54ebed",-1,12)
		pin.set_meta("joint",true)
		positioners.append(pin)
		var line := (target-origin).slide(UP).normalized()
		var teeth: Vector2i = State.LOCAL[slot-1]
		var pair := []
		for j in 2:
			var pos := target-line*(0.76 if j==0 else 0.0)
			var rotor = c.group(self,pos)
			var mesh := Metal.new()
			var r := 0.019*teeth[j]
			mesh.rim(r,teeth[j],0.105,c.COPPER if slot==1 else c.BRASS,true)
			for i in 6: mesh.bar(i*TAU/6,0.03,r*0.84,0.04,0,0.08,c.EDGE)
			mesh.ring(0.04,0.12,0.03,0.095,c.BRASS,16)
			mesh.attach(rotor,c.metal)
			pair.append(rotor)
		pair.append(c.mesh_phase(atan2(line.x,line.z),0.0,teeth.x,teeth.y))
		wheels.append(pair)
		Batch.bake(pad)
	shaft.hide()

func tick(angle: float, local: float, selected: int):
	head.rotation.y = fmod(angle,TAU)
	if selected and powered==selected:
		last_angles[selected-1] += local-last_shaft
	last_shaft = local
	powered = selected
	for j in 2:
		var theta: float = last_angles[j]
		wheels[j][0].rotation.y = fmod(theta/State.gearing(j+1),TAU)
		wheels[j][1].rotation.y = fmod(wheels[j][2]-theta,TAU)
		positioners[j].visible = selected == j+1
	var end := preview
	if end == Vector3.INF and selected: end = ports[selected-1]
	for j in 2:
		if end == ports[j]: end = wheels[j][0].position
	shaft.visible = end != Vector3.INF and origin.distance_squared_to(end)>0.04
	if shaft.visible:
		var length := origin.distance_to(end)
		if absf((end-origin).normalized().dot(UP))>0.9999:
			shaft.hide()
			return
		shaft.basis = Basis.looking_at(end-origin,UP,true)*Basis(Vector3.BACK,fmod(angle,TAU))*Basis.from_scale(Vector3(1,1,length))
