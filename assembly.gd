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
	strokes.append([node,start,end,node.scale,closed,casting,node.has_meta("linear")])

func add(node: Node3D, start: float, end: float, drop: float, twist := 0.0, installed := false):
	parts.append([node,node.position,node.rotation.y,start,end,drop,twist,node.scale,installed])

func sample(travel: float):
	for step in strokes:
		var node: Node3D = step[0]
		var t := clampf(inverse_lerp(step[1],step[2],travel),0,1) if step[6] else smoothstep(step[1],step[2],travel)
		node.visible = t>0
		node.scale = step[3]*step[4].lerp(Vector3.ONE,maxf(t,0.001))
		if not step[5].is_empty():
			var casting: Array = step[5]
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

# Extend the first workshop in place. The base of each course stays
# on its support, including when progress jumps across several stages.
func mill_part(node: Node3D):
	if node.has_meta("rise"):
		stroke(node,0.18,0.54,Vector3(1,0,1))
		anchored.append([node,node.position,node,Vector3.UP*node.get_meta("rise")/2])
	elif node.has_meta("window"):
		stroke(node,0.43,0.57,Vector3(1,0,1))
	elif node.has_meta("tier"):
		var start: float = 0.54+node.get_meta("tier")*0.086
		stroke(node,start,start+0.12,Vector3.ZERO)
		anchored.append([node,node.position,node,Vector3.UP*node.mesh.height/2])
	elif node.has_meta("cap"):
		stroke(node,0.83,0.95,Vector3.ZERO)
	elif node.has_meta("foot"):
		stroke(node,0.55,0.66,Vector3.ZERO)
	elif node.position.y<0.30:
		var start := 0.0 if node.position.y<0.15 else 0.07
		stroke(node,start,start+0.11,Vector3.ZERO)
		anchored.append([node,node.position,node,Vector3.UP*node.mesh.height/2])
	else:
		stroke(node,0.74,0.90,Vector3.ZERO)

func workshop(root: Node3D, upgrade: bool):
	var index := 0
	for node in root.get_children():
		if node.has_meta("mill"): continue
		if not upgrade and root.has_meta("gear_mill"):
			mill_part(node)
			continue
		var height: float = node.position.y
		var start := clampf(height*0.19,0.0,0.66)
		var drop := minf(height+0.15,1.6)
		var twist := 0.0
		if height < 0.5 and node.get_child_count() < 4:
			start = 0.0
			twist = PI*0.42
		elif node.get_child_count() >= 4:
			# Corner towers and glazed wall panels follow the structural frame.
			start = (0.53 if height < 0.4 else 0.32)+0.035*(index%4)
			drop = 0.95
			index += 1
		elif height > 1.65:
			twist = PI*0.25
		if upgrade:
			# Installed parts all use the same lift cam. Windows move
			# half a level, walls grow from their feet and roof parts
			# follow the top edge at full travel.
			if node.has_meta("rise"):
				var span: float = node.get_meta("rise")
				expanding.append([node,0.16/span])
				add(node,0,1,0.08,0,true)
			elif node.has_meta("window"):
				add(node,0,1,0.08,0,true)
			elif height>=1.4 and not node.has_meta("joint"):
				add(node,0,1,0.16,0,true)
			continue
		if node.has_meta("jack"):
			# Deploy from the seated roof as a single aligned assembly.
			stroke(node,0.89,1.0,Vector3.ZERO)
		else:
			add(node,start,minf(1.0,start+0.33),drop,twist)
