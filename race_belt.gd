extends Node3D
## An open belt drives the race pinion in the same direction as the
## gearbox output. Each straight run spans five pulley circumferences.
const Metal = preload("res://metalwork.gd")
const UP := Vector3.UP
const HEIGHT := 1.04
const RUN := 5
const WRAP := 32
const HALF := 0.047
const THICKNESS := 0.047
const SEATED := preload("res://kingdom.gd").BELT_SEATED
var span: float
var radius: float
var drums: Array[Node3D] = []
var band: MeshInstance3D
var material := ShaderMaterial.new()
var seats: Array[float] = []
var installed := -1.0

func build(city, source: Vector3, target: Vector3):
	set_meta("joint",true)
	position = source.slide(UP)
	var reach := (target-source).slide(UP)
	basis = Basis.looking_at(reach,UP,true)
	span = reach.length()
	radius = span/(TAU*RUN)
	seats = [source.y,target.y]
	for i in 2:
		var drum := Node3D.new()
		drum.position = Vector3.BACK*span*i+UP*seats[i]
		add_child(drum)
		drums.append(drum)
		var h := HEIGHT-seats[i]
		var body := Metal.new(true)
		body.ring(0,0.081,(h-0.071)/2,h-0.071,city.COPPER,16,Metal.SEATED)
		if i==1:
			for j in 6:
				body.bar(j*TAU/6,0.078,0.092,0.023,h*0.45,0.70,city.EDGE,0,true)
			for y in [0.06,h-0.125]:
				body.ring(0.077,0.12,y,0.075,city.BRASS,16,Metal.SHAFT)
		for sign_y in [-1,1]:
			body.ring(0,radius+0.021,h+sign_y*0.061,0.020,city.BRASS,32,Metal.SEATED)
		body.ring(0,radius,h,0.102,city.COPPER,64,Metal.SEATED)
		body.ring(0,radius-0.017,h+0.079,0.016,city.INK,32,Metal.SEATED)
		body.ring(0,0.085,h+0.105,0.036,city.EDGE,12,Metal.SEATED)
		for j in 8:
			body.bar(PI/2+TAU*j/8,0.090,radius-0.022,0.039,h+0.093,0.012,
				Color("287bff") if j==0 else city.BRASS)
		body.attach(drum,city.metal)
	build_band()

func build_band():
	var surface := Metal.new(true)
	var uv := PackedVector2Array()
	var slide := PackedVector2Array()
	for i in 2:
		var center := Vector3.BACK*span*i
		var start := i*(RUN+0.5)
		for j in WRAP:
			var a := PI*i+PI*j/WRAP
			var b := PI*i+PI*(j+1)/WRAP
			strip(surface,uv,slide,center,center,Vector3(cos(a),0,-sin(a)),Vector3(cos(b),0,-sin(b)),
				start+0.5*j/WRAP,start+0.5*(j+1)/WRAP,0,0)
		# Feed two half lengths from opposite ends. The free ends meet
		# at the midpoint, leaving the wrapped portions on their drums.
		var outward := Vector3.LEFT if i==0 else Vector3.RIGHT
		var middle := Vector3.BACK*(span/2)
		var offset := center.z-middle.z
		strip(surface,uv,slide,center,middle,outward,outward,start+0.5,start+0.5+RUN*0.5,0,offset)
		strip(surface,uv,slide,middle,Vector3.BACK*span*(1-i),outward,outward,
			start+0.5+RUN*0.5,start+0.5+RUN,-offset,0)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = surface.vertices
	arrays[Mesh.ARRAY_INDEX] = surface.indices
	arrays[Mesh.ARRAY_NORMAL] = surface.normals
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = slide
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	band = MeshInstance3D.new()
	band.mesh = mesh
	band.position.y = HEIGHT
	material.shader = preload("res://race_belt.gdshader")
	band.material_override = material
	add_child(band)

func strip(m: Metal, uv: PackedVector2Array, slide: PackedVector2Array, a: Vector3, b: Vector3,
		left: Vector3, right: Vector3, u: float, v: float, from: float, to: float):
	var section := [Vector2(THICKNESS,-HALF),Vector2(THICKNESS,HALF),Vector2(0,HALF),Vector2(0,-HALF)]
	for i in 3:
		var p: Vector2 = section[i]
		var q: Vector2 = section[i+1]
		m.quad(a+left*(radius+p.x)+UP*p.y,a+left*(radius+q.x)+UP*q.y,
			b+right*(radius+q.x)+UP*q.y,b+right*(radius+p.x)+UP*p.y,Color.WHITE)
		uv.append_array(PackedVector2Array([Vector2(u,0),Vector2(u,1),Vector2(v,1),Vector2(v,0)]))
		slide.append_array(PackedVector2Array([Vector2(from,0),Vector2(from,0),Vector2(to,0),Vector2(to,0)]))

func fit(progress: float, deployed: float):
	if installed==progress: return
	installed = progress
	var lift := smoothstep(deployed,0.46,progress)
	for drum in drums:
		drum.visible = lift>0
		drum.scale.y = maxf(0.001,lift)
	var wrap := smoothstep(0.46,SEATED,progress)
	band.visible = wrap>0
	material.set_shader_parameter("remaining",1.0-wrap)

func turn(driver: float):
	var angle := fmod(driver,TAU)
	for drum in drums: drum.rotation.y = angle
	material.set_shader_parameter("turn",angle/TAU)
