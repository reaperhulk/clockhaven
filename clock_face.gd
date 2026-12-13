extends RefCounted
## The local Y axis points out of the clock. Positive Z is six o'clock.
const State = preload("res://kingdom.gd")
const Metal = preload("res://metalwork.gd")
const GOLD := Color("ffda7b")
const BLUE := Color("0d283e")
const REAR := 0.27
const EPOCH := TAU*(10.0+10.0/60.0)
var wheels := []
var minute: Node3D
var hour: Node3D
var dial: Node3D

func build(city, face: Node3D):
	dial = face
	wheels.append(city.gear(dial,Vector3.UP*0.16,0.15,12,false,-1.8,0,city.STEEL,true))
	for j in 3:
		var azimuth := j*TAU/3
		var phase: float = city.mesh_phase(azimuth,0.0,12,18)
		wheels.append(city.gear(dial,city.ring_point(azimuth,0.375,0.16),0.225,18,false,1.2,phase,city.COPPER if j==0 else city.BRASS,true))
	hour = pointer(city,0.30,0.63,0.082,BLUE)
	minute = pointer(city,0.39,0.92,0.054,Color("116975"))
	var arbor := Metal.new()
	arbor.ring(0,0.046,0.331,0.226,city.BRASS,16)
	arbor.ring(0,0.115,0.46,0.036,GOLD,24)
	arbor.ring(0,0.087,0.483,0.018,BLUE,24)
	arbor.ring(0,0.064,0.504,0.032,Color("c13d23"),12)
	arbor.attach(dial,city.metal)

# Chamfered lance with a flush enamel centre and a short counterweight.
func pointer(city, height: float, length: float, width: float, enamel: Color) -> Node3D:
	var hand: Node3D = city.group(dial,Vector3.UP*height)
	hand.set_meta("joint",true)
	var m := Metal.new()
	var base := [Vector3(0,0,-0.19),Vector3(width,0,length*0.37),
		Vector3(0,0,length),Vector3(-width,0,length*0.37)]
	var low := Vector3.DOWN*0.018
	var high := Vector3.UP*0.012
	var face := Vector3.UP*0.022
	var inset := []
	for p in base: inset.append(p*Vector3(0.62,1,0.85)+face)
	m.quad(base[3]+low,base[2]+low,base[1]+low,base[0]+low,BLUE)
	for j in 4:
		var k := (j+1)%4
		m.quad(base[j]+low,base[k]+low,base[k]+high,base[j]+high,BLUE)
		m.quad(base[j]+high,base[k]+high,inset[k],inset[j],GOLD)
	m.quad(inset[0],inset[1],inset[2],inset[3],enamel)
	m.ring(0.046,0.083,0.002,0.048,GOLD,16)
	m.attach(hand,city.metal)
	return hand

func turn(motion: float):
	var travel := EPOCH+motion*State.DOME_RATIO
	minute.rotation.y = PI-fmod(travel,TAU)
	hour.rotation.y = PI-fmod(travel/12.0,TAU)

func visibility(view: Vector3, shadows: bool):
	# Orthographic projection onto the opaque backing plate. The pinions
	# sweep radius 0.625 and project from at most 0.14 above the plate.
	# At a rear cosine of 0.27 their footprint is inside the 1.15 disc.
	# Preserve shadow casters in close views, and keep updating all phases.
	var shown := shadows or view.dot(dial.global_basis.y.normalized())>-REAR
	for wheel in wheels: wheel.visible = shown
