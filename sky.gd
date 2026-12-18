extends MeshInstance3D

const SKY_LAYER := 1<<19
const CACHE := "res://night_sky.res"
var baked := false
var sky := ShaderMaterial.new()
var starlight := ShaderMaterial.new()
var stars := MeshInstance3D.new()

func _ready():
	layers = SKY_LAYER
	stars.layers = SKY_LAYER
	mesh = QuadMesh.new()
	mesh.size = Vector2(94,60)
	position.z = -67
	sky.shader = preload("res://dusk.gdshader")
	var atlas := load(CACHE) if ResourceLoader.exists(CACHE) else generate()
	baked = atlas.resource_path==CACHE
	sky.set_shader_parameter("curtains",ImageTexture.create_from_image(atlas.get_meta("curtains")))
	material_override = sky
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stars.mesh = atlas.get_meta("stars")
	stars.extra_cull_margin = 40
	stars.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	starlight.shader = preload("res://stars.gdshader")
	stars.material_override = starlight
	add_child(stars)
	set_twilight(0)

func set_twilight(value: float):
	sky.set_shader_parameter("twilight",value)
	stars.visible = value>0
	starlight.set_shader_parameter("twilight",value)

static func generate() -> Resource:
	var atlas := Resource.new()
	atlas.set_meta("curtains",curtain_image())
	atlas.set_meta("stars",star_field())
	return atlas

# All four harmonics complete an integer number of cycles across TAU.
# Bake a single-channel period once, then scroll it at the world clock rate.
static func curtain_image() -> Image:
	const W := 4096
	const H := 96
	var data := PackedByteArray()
	data.resize(W*H)
	var crests := PackedFloat32Array()
	for i in W:
		var x := (i+0.5)*TAU/W
		crests.append(0.45+sin(x*7)*0.12+sin(x*15)*0.024)
	for j in H:
		var y := float(j)/(H-1)
		for i in W:
			var x := (i+0.5)*TAU/W
			var rays := 0.68+0.16*sin(x*97+y*11)+0.13*sin(x*175+y*14)
			data[j*W+i] = roundi(255*exp(-absf(y-crests[i])*5.7)*rays)
	return Image.create_from_data(W,H,false,Image.FORMAT_R8,data)

# Scatter stars once, keeping the high-frequency highlights independent
# of the coarser aurora mesh and of the gameplay random number stream.
static func star_field() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12391
	var field := SurfaceTool.new()
	field.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 440:
		var center := Vector2(rng.randf(),rng.randf())
		var radius := Vector2(1.0/1280,1.0/800)*(2.4+3.2*pow(rng.randf(),3))
		field.set_color(Color(rng.randf(),rng.randf_range(0.25,1),pow(rng.randf(),4)))
		for corner in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
			var p: Vector2 = center+radius*corner
			field.set_uv(corner)
			field.add_vertex(Vector3(p.x,p.y,0))
		for offset in [0,1,2,2,3,0]: field.add_index(i*4+offset)
	return field.commit()
