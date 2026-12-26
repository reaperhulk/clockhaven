extends RefCounted

# A part has one rest pose, and a cam interval along the hoist's stroke.
# No independent tweens: changing shaft speed or restoring a save simply
# samples the same motion at a different angle.
var parts := []
var expanding := []
var strokes := []
var slides := []
var anchored := []
var retracting := []
var silk: Node3D
const LAUNCH_SCALE := .80

# Each extent is in local coordinates. A drum telescopes vertically,
# a shaft extends along its axis, and a rotor unfolds in its own plane.
func stroke(node: Node3D, start: float, end: float, closed: Vector3):
	assert(start>=0 and start<end and end<=1)
	var casting: Array = node.get_meta("casting",[])
	if not casting.is_empty(): node.remove_meta("casting")
	if node.has_meta("anchor"):
		var anchor: Array = node.get_meta("anchor")
		anchored.append([node,node.position,anchor[0],anchor[1]])
		node.remove_meta("anchor")
	if node.has_meta("slide"): slides.append([node,node.position,node.get_meta("slide")])
	if node.has_meta("retract"): retracting.append([node,node.get_meta("retract")])
	strokes.append([node,start,end,node.scale,closed,casting,node.has_meta("linear"),node.has_meta("early_rise")])

# Throw more of the cam's travel into the first half of the stroke.
# The input already eases to rest at both endpoints.
static func early_rise(t: float) -> float:
	return t*(2.0-t)

func add(node: Node3D, start: float, end: float, drop: float, twist := 0.0, installed := false):
	parts.append([node,node.position,node.rotation.y,start,end,drop,twist,node.scale,installed])

func sample(travel: float):
	# The folded envelope rides up with the cabin before taking air.
	if silk: silk.scale.y = lerpf(0.10,1.0,smoothstep(0.78,0.92,travel))
	for step in strokes:
		var node: Node3D = step[0]
		var t := clampf(inverse_lerp(step[1],step[2],travel),0,1) if step[6] else smoothstep(step[1],step[2],travel)
		if step[7]: t = early_rise(t)
		node.visible = t>0
		node.scale = step[3]*step[4].lerp(Vector3.ONE,maxf(t,0.001))
		for casting in step[5]:
			var part: MeshInstance3D = casting[0]
			if t>=1:
				if part.mesh!=casting[1]: part.mesh = casting[1]
			else:
				if part.mesh!=casting[2]: part.mesh = casting[2]
				part.set_blend_shape_value(0,1.0-maxf(t,0.001))
	# Move concentric parts together so the growing frame stays seated
	# on its pivot even when the inner casting grows more slowly.
	for mount in anchored:
		mount[0].position = mount[1]-mount[3]*(1.0-mount[2].scale.y)
	for sled in slides:
		var spec: Array = sled[2]
		var path: Vector3 = spec[2]*clampf(inverse_lerp(spec[0],spec[1],travel),0,1)
		sled[0].position = sled[1]+path.lerp(spec[3],smoothstep(spec[1],1,travel))
	for grip in retracting:
		var spec: Array = grip[1]
		if travel>spec[0]:
			grip[0].scale.y = 1-0.65*smoothstep(spec[0],spec[1],travel)
	# Keep the bottom of every telescoping wall fixed to the foundation.
	for wall in expanding:
		var node: Node3D = wall[0]
		node.scale.y = 1.0-wall[1]*(1.0-smoothstep(0,1,travel))
	for part in parts:
		var node: Node3D = part[0]
		var t := smoothstep(part[3],part[4],travel)
		node.visible = t > 0 or part[8]
		if not part[8]:
			# Open the catch gradually, including elevated parts such as sails.
			var opening := maxf(0.001,smoothstep(0.0,0.32,t))
			node.scale = part[7]*opening
		node.position = part[1] - Vector3.UP * (part[5]*(1.0-t))
		node.rotation.y = part[2] - part[6]*(1.0-t)

# Extend each workshop in place. The base of each course stays
# on its support, including when progress jumps across several stages.
func workshop_part(node: Node3D):
	if node.has_meta("rise"):
		stroke(node,0.18,0.54,Vector3(1,0,1))
		anchored.append([node,node.position,node,Vector3.UP*node.get_meta("rise")/2])
	elif node.has_meta("ports"):
		for port in node.get_children(): stroke(port,.43,.57,Vector3.ZERO)
	elif node.has_meta("window"):
		stroke(node,0.43,0.57,Vector3(1,0,1))
	elif node.has_meta("tier"):
		var start: float = 0.54+node.get_meta("tier")*0.086
		stroke(node,start,start+0.12,Vector3.ZERO)
		anchored.append([node,node.position,node,Vector3.UP*node.mesh.height/2])
	elif node.has_meta("press"):
		# Keep both pitch cones circular as they grow from the sill.
		stroke(node,0.54,0.72,Vector3.ZERO)
		anchored.append([node,node.position,node,node.get_meta("press")])
	elif node.has_meta("chimney"):
		stroke(node,0.78,0.98,Vector3(1,0,1))
	elif node.has_meta("cap"):
		stroke(node,0.84,0.95,Vector3.ZERO)
	elif node.has_meta("foot"):
		stroke(node,0.55,0.66,Vector3.ZERO)
	elif node.position.y<0.30:
		var start := 0.0 if node.position.y<0.15 else 0.07
		stroke(node,start,start+0.11,Vector3.ZERO)
		anchored.append([node,node.position,node,Vector3.UP*node.mesh.height/2])
	else:
		stroke(node,0.74,0.90,Vector3.ZERO)

func workshop(root: Node3D, upgrade: bool):
	var launch: Node3D
	for node in root.get_children():
		if node.has_meta("mill") or node.name=="Plinth": continue
		if not upgrade:
			if node.has_meta("jack"): launch = node
			else: workshop_part(node)
		# Installed walls extend from their feet, the windows travel
		# half a level, and the complete roof rides the same cam.
		elif node.has_meta("rise"):
			var span: float = node.get_meta("rise")
			expanding.append([node,0.16/span])
			add(node,0,1,0.08,0,true)
		elif node.has_meta("window"):
			add(node,0,1,0.08,0,true)
		elif node.position.y>=1.4 and not node.has_meta("joint"):
			add(node,0,1,0.16,0,true)
	if launch:
		# Seat all three eaves before the jack opens. Reserve the last
		# part of the stroke for inflation and a view of the filled hull.
		for step in strokes:
			step[1] *= LAUNCH_SCALE
			step[2] *= LAUNCH_SCALE
		stroke(launch,0.67,0.81,Vector3.ZERO)
		silk = launch.get_meta("jack")
