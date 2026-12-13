extends Node3D
## A line shaft runs from the common drive ring to either dog clutch.
const Batch = preload("res://batch.gd")
const State = preload("res://kingdom.gd")
const Metal = preload("res://metalwork.gd")
const UP = Vector3.UP
const PAD_TOP = -0.0795
const TOOTH_HEIGHT = 0.105
var origin: Vector3
var ports: Array[Vector3] = []
var shaft: Node3D
var wheels := []
var returns := []
var bearings := []
var positioners := []
var preview := Vector3.INF
var axis: Vector3
var head: Node3D

func build(c, ends: PackedVector3Array):
	origin = ends[0]+UP*0.76
	axis = (ends[1]-ends[0]).normalized()
	var tangent := axis.cross(UP).normalized()
	head = c.group(self,origin)
	c.drum(head,-UP*0.39,0.33,0.74,c.DARK,-1,16)
	for y in [-0.68,-0.32,-0.15]:
		c.drum(head,UP*y,0.365,0.062,c.GOLD,-1,24)
	c.drum(head,Vector3.ZERO,0.41,0.11,c.GOLD,-1,20)
	c.drum(head,UP*0.09,0.32,0.095,c.BRONZE)
	for i in 6: c.drum(head,c.ring_point(i*TAU/6,0.25,0.16),0.045,0.05,c.LIT,-1,6)
	Batch.bake(head)
	shaft = c.group(self,origin-UP*0.34)
	c.drum(shaft,Vector3(0,0,0.5),0.106,1.0,c.BRONZE,-1,12).rotation.x=PI/2
	for i in 12:
		var p: Vector3 = c.ring_point(TAU*i/6,0.103)
		c.box(shaft,Vector3(p.x,p.z,(i+0.5)/12.0),Vector3(0.048,0.048,0.076),"54ebed")
	for z in [0.08,0.5,0.92]:
		c.drum(shaft,Vector3(0,0,z),0.142,0.053,c.GOLD,-1,12).rotation.x=PI/2
	Batch.bake(shaft)
	for slot in [1,2]:
		var target := ends[1]+UP*0.76+tangent*(-1.05 if slot==1 else 1.05)
		ports.append(target)
		var pad = c.group(self,target)
		# The clutch is a rigid fork. The horizontal shaft lives below
		# both pitch circles, ending in the input bearing on each arm.
		var line := (target-origin).slide(UP).normalized()
		var frame = c.group(pad,-UP*0.65)
		frame.basis = Basis.looking_at(line,UP,true)
		c.box(frame,Vector3(0,0,-0.43),Vector3(0.76,0.14,1.51),c.DARK)
		for side in [-1,1]:
			c.box(frame,Vector3(side*0.36,0.08,-0.45),Vector3(0.052,0.06,1.40),c.GOLD)
		var base := -line*0.76
		c.drum(pad,base-UP*0.51,0.31,0.34,c.BRONZE,-1,16)
		c.drum(pad,base-UP*0.23,0.17,0.36,c.DARK,-1,16)
		c.drum(pad,base-UP*0.105,0.246,0.06,c.GOLD,-1,20)
		bearings.append(target+base-UP*0.34)
		# Both output axles enter the same drum under the district.
		var reach := axis*1.39-tangent*(-0.41 if slot==1 else 0.41)
		# A split cast saddle ties the output to the rim. Leave the
		# shaft visible between its two journal boxes.
		var saddle = c.group(pad,-UP*0.36)
		saddle.basis = Basis.looking_at(reach,UP,true)
		for side in [-1,1]:
			c.box(saddle,Vector3(side*0.21,-0.11,0.84),Vector3(0.072,0.11,1.11),c.BRONZE)
			c.box(saddle,Vector3(side*0.21,-0.04,0.84),Vector3(0.055,0.035,1.11),c.GOLD)
		var shoe := Vector3(0,0.036,1.34)
		c.drum(saddle,shoe,0.253,0.24,c.DARK,-1,16)
		c.drum(saddle,shoe+UP*0.12,0.269,0.061,c.GOLD,-1,16)
		c.drum(saddle,shoe+UP*0.169,0.16,0.052,c.BRONZE,-1,8)
		c.drum(saddle,shoe+UP*0.21,0.09,0.051,"54ebed",-1,6)
		var coupling = c.group(pad,-UP*0.29)
		coupling.set_meta("joint",true)
		var rod = c.group(coupling,Vector3.ZERO)
		rod.basis = Basis.looking_at(reach,UP,true)
		var tube = c.group(rod,Vector3.ZERO)
		returns.append(tube)
		c.drum(tube,Vector3(0,0,reach.length()/2),0.126,reach.length(),c.BRONZE,-1,12).rotation.x = PI/2
		for j in 5:
			c.drum(tube,Vector3(0,0,0.14+j*0.288),0.146,0.095,c.GOLD,-1,12).rotation.x = PI/2
		for j in 4:
			var p: Vector3 = c.ring_point(j*PI/2,0.125)
			c.box(tube,Vector3(p.x,p.z,0.69),Vector3(0.041,0.041,1.31),c.GOLD)
		Batch.bake(tube)
		c.drum(pad,-UP*0.74,0.24,0.57,c.DARK,-1,16)
		var tie = c.group(pad,-UP*0.62)
		tie.basis = Basis.looking_at(axis,UP,true)
		c.box(tie,Vector3(0,0,-0.28),Vector3(0.20,0.18,1.31),c.GOLD)
		c.box(tie,Vector3(-0.51 if slot==1 else 0.51,0,-0.52),Vector3(1.19,0.16,0.29),c.BRONZE)
		c.drum(pad,-UP*0.342,0.47,0.38,c.DARK,0.55,16)
		c.drum(pad,-UP*0.14,0.55,0.058,c.GOLD,-1,24)
		c.drum(pad,UP*(PAD_TOP-0.0205),0.51,0.041,c.DARK,-1,24)
		var pin = c.drum(pad,UP*0.086,0.11,0.23,"54ebed",-1,12)
		pin.set_meta("joint",true)
		positioners.append(pin)
		var teeth: Vector2i = State.LOCAL[slot-1]
		var pair := []
		for j in 2:
			var pos := target-line*(0.76 if j==0 else 0.0)
			var rotor = c.group(self,pos)
			var mesh := Metal.new()
			var r := 0.019*teeth[j]
			mesh.rim(r,teeth[j],TOOTH_HEIGHT,c.COPPER if slot==1 else c.BRASS,true)
			for i in 6: mesh.bar(i*TAU/6,0.03,r*0.84,0.04,0,0.08,c.EDGE)
			mesh.ring(0.04,0.12,0.03,0.095,c.BRASS,16)
			mesh.bar(0,r*0.38,r*0.77,0.05,0.06,0.026,Color("62fafa"))
			mesh.attach(rotor,c.metal)
			pair.append(rotor)
		pair.append(c.mesh_phase(atan2(line.x,line.z),0.0,teeth.x,teeth.y))
		wheels.append(pair)
		Batch.bake(pad)
	shaft.hide()

func tick(angle: float, turns: Array, selected: int, planned := 0):
	head.rotation.y = fmod(angle,TAU)
	for j in 2:
		var theta: float = turns[j]*State.gearing(j+1)
		wheels[j][0].rotation.y = fmod(turns[j],TAU)
		wheels[j][1].rotation.y = fmod(wheels[j][2]-theta,TAU)
		returns[j].rotation.z = fmod(-theta,TAU)
		positioners[j].visible = (planned if planned else selected) == j+1
	var end := preview
	var attached: int = planned if planned else selected
	if end == Vector3.INF and attached: end = ports[attached-1]
	for j in 2:
		if end == ports[j]: end = bearings[j]
	shaft.visible = end != Vector3.INF and shaft.position.distance_squared_to(end)>0.04
	if shaft.visible:
		var length := shaft.position.distance_to(end)
		if absf((end-shaft.position).normalized().dot(UP))>0.9999:
			shaft.hide()
			return
		var phase: float = turns[attached-1] if attached else angle
		shaft.basis = Basis.looking_at(end-shaft.position,UP,true)*Basis(Vector3.BACK,fmod(phase,TAU))*Basis.from_scale(Vector3(1,1,length))
