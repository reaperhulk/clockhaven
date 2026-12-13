extends Node3D
## A blued steel ribbon behind the handwheel. The outer hook stays fixed.
const Metal = preload("res://metalwork.gd")
const INNER := 0.41
const OUTER := 1.05
const WIDTH := 0.034
const STEPS := 216
var casing: MeshInstance3D
var steel := ShaderMaterial.new()
var charge := -1.0

# Keep turns * mean radius constant as the spring tightens. Integrating
# u - k*u*(1-u) gives 1/2 - k/6. The harmonic mean of the two extreme
# turn counts gives equal and opposite curvature at the ends of travel.
static func profile(value: float) -> Vector4:
	var turns := 3.5+value
	var mean := (INNER+OUTER)*0.5
	var k := 6*mean*(1-3.9375/turns)/(OUTER-INNER)
	return Vector4(INNER,OUTER-INNER,turns,k)

func build(metal: Material):
	var casework := Metal.new()
	casework.ring(0.12,1.10,0.03,0.01,Color("0a1828"))
	casework.ring(1.062,1.10,0.056,0.042,Color("d49342"))
	casework.ring(0.374,0.396,0.056,0.042,Color("cc7332"))
	casing = casework.attach(self,metal)
	steel.shader = preload("res://mainspring.gdshader")
	# Parameter space, with x running along the strip. Only the profile
	# uniform changes at runtime, even while winding by hand.
	var ribbon := Metal.new()
	var a := Vector3(0,0.014,-WIDTH/2)
	var b := Vector3(0,0.014,WIDTH/2)
	var c := Vector3(0,-0.014,WIDTH/2)
	var d := Vector3(0,-0.014,-WIDTH/2)
	for i in STEPS:
		var p := Vector3.RIGHT*i/STEPS
		var q := Vector3.RIGHT*(i+1)/STEPS
		ribbon.quad(p+a,q+a,q+b,p+b,Color.WHITE)
		ribbon.quad(p+b,q+b,q+c,p+c,Color.WHITE)
		ribbon.quad(p+d,q+d,q+a,p+a,Color.WHITE)
	var mesh := ribbon.attach(self,steel)
	mesh.custom_aabb = AABB(Vector3(-1.1,0,-1.1),Vector3(2.2,0.1,2.2))

func sample(state, delta: float, following: bool):
	var partial: float = state.stroke/state.CLICK*state.winding_seconds()
	var target := clampf((state.reserve+partial)/state.CAPACITY,0,1)
	# Keyboard strokes have a short take-up animation. Pointer travel and
	# discharge track the actual pawl and reserve without smoothing.
	if following and charge>=0 and delta>0:
		target = minf(target,charge+delta*3)
	if charge==target: return
	charge = target
	steel.set_shader_parameter("profile",profile(charge))
