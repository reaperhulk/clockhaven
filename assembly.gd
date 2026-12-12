extends RefCounted

# A part has one rest pose, and a cam interval along the hoist's stroke.
# No independent tweens: changing shaft speed or restoring a save simply
# samples the same motion at a different angle.
var parts := []

func add(node: Node3D, start: float, end: float, drop: float, twist := 0.0, installed := false):
	parts.append([node,node.position,node.rotation.y,start,end,drop,twist,node.scale,installed])

func sample(travel: float):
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

func workshop(root: Node3D, upgrade: bool):
	var index := 0
	for node in root.get_children():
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
			# Slide installed roof sections up one storey without vanishing
			# or breaking the phase of the facade wheel.
			if height < 1.40 or node.has_meta("joint"): continue
			start = clampf((height-1.40)*0.15,0,0.46)
			add(node,start,start+0.54,0.16,0,true)
			continue
		add(node,start,minf(1.0,start+0.33),drop,twist)
