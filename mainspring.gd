extends Node3D
## A blued steel ribbon behind the handwheel. The outer hook stays fixed.
const Metal = preload("res://metalwork.gd")
const INNER := 0.41
const OUTER := 1.05
const WIDTH := 0.034
const STEPS := 216
const DRUM := 0.385
const WALL := 1.076
const SECTORS := 96
const HOOK_HEIGHT := 0.042
const HOOK_Y := 0.056
var drum: MeshInstance3D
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

# Extend a single sector of each rim to the radial end of the ribbon.
# The inner jaw runs clockwise from the first sample, the outer one
# counterclockwise from the last. Neither intrudes into a live turn.
static func retainer(m: Metal, moving: bool):
	var low := 0.374 if moving else WALL
	var high := DRUM if moving else 1.10
	var tip := INNER+WIDTH*.5 if moving else OUTER-WIDTH*.5
	var jaw := SECTORS-1 if moving else 0
	var y := Vector3.UP*HOOK_Y
	var h := Vector3.UP*HOOK_HEIGHT*.5
	for i in SECTORS:
		var a := m.radial(PI/2+TAU*i/SECTORS,1.)
		var b := m.radial(PI/2+TAU*(i+1)/SECTORS,1.)
		if i!=jaw:
			m.strip(a*high,b*high,low,HOOK_Y,HOOK_HEIGHT,Color("ce8144") if moving else Color("d49342"),Metal.SEATED)
			continue
		var brass := Color("ffe39b")
		var base := high if moving else low
		m.strip(a*maxf(high,tip),b*maxf(high,tip),minf(low,tip),HOOK_Y,HOOK_HEIGHT,brass,Metal.SEATED)
		var left := minf(base,tip)
		var right := maxf(base,tip)
		m.quad(a*right+y-h,a*left+y-h,a*left+y+h,a*right+y+h,brass)
		m.quad(b*left+y-h,b*right+y-h,b*right+y+h,b*left+y+h,brass)

func build(metal: Material):
	var casework := Metal.new()
	# The fixed backplate supports the barrel below the rotating drum.
	casework.ring(0.12,0.39,0.022,0.002,Color("35262b"))
	casework.ring(0.383,0.39,0.024,0.002,Color("35262b"))
	casework.ring(0.383,1.10,0.03,0.01,Color("0a1828"))
	retainer(casework,false)
	casing = casework.attach(self,metal)
	var arbor := Metal.new()
	arbor.ring(0.12,0.379,0.03,0.01,Color("582e26"))
	retainer(arbor,true)
	drum = arbor.attach(self,metal)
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

func sample(state):
	var partial: float = state.stroke/state.CLICK*state.winding_charge()
	# Opening strokes drive the brass counter until the spring pawl engages.
	if state.starting() and not state.priming_spring(): partial = 0.
	var target := clampf((state.reserve+partial)/state.CAPACITY,0,1)
	if charge==target: return
	charge = target
	var shape := profile(charge)
	drum.rotation.y = -TAU*shape.z
	steel.set_shader_parameter("profile",shape)
