extends RefCounted
const S = preload("res://songlines.gd")
const U := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
var root: Node3D
var arm: Node3D
var probe: Node3D
var pickup: Node3D
var installed := 0
var runners := []

func install(d,map,b):
	var c = map.city
	var rail = c.group(b.node,U*(S.Loom.TOP-4.*S.Loom.BAND))
	for k in 7:
		var p := X*S.note_x(k)
		c.drum(rail,p-U*.05,.04,.10,d.GOLD,-1,8)
		c.drum(rail,p-U*.195,.25,.19,d.GOLD,.09,12)
		c.drum(rail,p-U*.30,.26,.03,d.INK,-1,12)
		c.drum(rail,p-U*.36,.06,.09,d.MINT,-1,8)
	map.Batch.bake_upright(rail,c.metal)
	b.chimes = rail
	installed += 1

func build(d,map):
	var c = map.city
	root = c.group(d.root,Vector3.ZERO)
	var grip = c.group(root,Vector3.ZERO)
	c.box(grip,Z*.077,Vector3(.14,.065,.12),d.GOLD)
	map.Batch.bake_upright(grip,c.metal)
	arm = c.group(root,Vector3.ZERO)
	c.box(arm,Z*.107-U*.5,Vector3(.074,1.,.069),d.INK)
	c.box(arm,Z*.15-U*.5,Vector3(.032,1.,.022),d.GOLD)
	map.Batch.bake_upright(arm,c.metal)
	probe = c.group(root,Vector3.ZERO)
	c.box(probe,Vector3.ZERO,Vector3(.07,.07,1.),d.GOLD)
	map.Batch.bake_upright(probe,c.metal)
	pickup = c.group(root,Vector3.ZERO)
	c.drum(pickup,Vector3.ZERO,.18,.23,d.GOLD,.14,12)
	c.drum(pickup,U*.16,.105,.09,d.MINT,-1,12)
	map.Batch.bake_upright(pickup,c.metal)

func sync(d,map,s,wide: bool):
	if not S.open(s): return
	var n := S.count(s)
	while installed<(n+2)/3: install(d,map,d.links[installed])
	for i in installed: d.links[i].chimes.visible = not wide
	var used := 0
	if s.Parade.active(s):
		for t in s.fleet.procession.tracks:
			if not t.has("live"): continue
			if used==runners.size():
				var reader = get_script().new()
				reader.build(d,map)
				runners.append(reader)
			runners[used].root.visible = true
			runners[used].pose(d,s,3*t.live.id+2,t.back,s.Parade.distance(s,t.live))
			used += 1
	for j in range(used,runners.size()): runners[j].root.visible = false
	if root: root.visible = S.active(s)
	if not S.active(s): return
	if not root: build(d,map)
	n = S.current(s)
	pose(d,s,n,S.reverse(n),S.distance(s))

func pose(d,s,n: int,back: bool,travel: float):
	var b: Dictionary = d.links[n/3]
	var a: Dictionary = b.loom
	var p: Vector3 = d.path(b,(b.back if back else 0.)+travel)
	root.position = b.node.position+p+U*a.y
	root.rotation.y = 0. if back else PI
	var step := clampf((p.x-S.note_x(0))/S.Loom.WIDTH,0.,6.)
	var k := int(step)
	var notes: Array = S.part(s,n)
	var height := lerpf(d.loom.row_y(notes[k]),d.loom.row_y(notes[mini(k+1,6)]),smoothstep(.06,.94,step-k))
	var reach := smoothstep(1.27,S.Loom.EDGE,minf(p.x,S.B.SPAN-p.x))
	var drop: float = (a.y-height)*reach
	arm.visible = reach>.001
	arm.scale.y = maxf(.001,drop)
	pickup.visible = reach>.98
	pickup.position = Z*.107-U*drop
	# Leave a gap to the raised front embroidery and the end posts.
	probe.visible = p.x>S.Loom.EDGE+.06 and p.x<S.B.SPAN-S.Loom.EDGE-.06
	var length := absf(p.z)-.16
	probe.position = -Z*length*.5-U*drop
	probe.scale.z = length
