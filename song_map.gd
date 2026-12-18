extends RefCounted
## One canvas mesh for all seven-note lines. A narrow alpha fringe keeps
## the sloping strokes legible on displays without multisample AA.
const INK := Color("081831")
const CLEAR := Color(INK,0.)
var mesh: ArrayMesh
var vertices := PackedVector2Array()
var colors := PackedColorArray()
var indices := PackedInt32Array()
var camera_pose: Transform3D
var size := -1.
var viewport: Vector2
var hover := -2
var trade := -1
var streets := -1
var trio := -1

func strip(a: int,b: int):
	indices.append_array(PackedInt32Array([a,b,b+1,a,b+1,a+1]))

func trace(path: PackedVector2Array,ink: Color,bold: bool):
	var half := 1.55 if bold else 1.
	var edge := 6. if bold else 4.
	var widths := [-edge-1.,-edge,-half-1.,-half,half,half+1.,edge,edge+1.]
	var shades := [CLEAR,INK,INK,ink,ink,INK,INK,CLEAR]
	for k in path.size():
		var tangent := path[mini(k+1,6)]-path[maxi(0,k-1)]
		var normal := tangent.normalized().orthogonal()
		var first := vertices.size()
		for j in 8:
			vertices.append(path[k]+normal*widths[j])
			colors.append(shades[j])
			if k and j<7: strip(first+j-8,first+j)

func jewel(p: Vector2,ink: Color,hit: bool):
	var widths := [0.,2.1,3.1,5.,6.,7.,8.]
	var middle := ink if hit else INK
	var shades := [middle,middle,ink,ink,INK,INK,CLEAR]
	var start := vertices.size()
	for axis in [Vector2.UP,Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT,Vector2.UP]:
		var first := vertices.size()
		for j in 7:
			vertices.append(p+axis*widths[j])
			colors.append(shades[j])
			if first>start:
				if j<6: strip(first+j-7,first+j)

func draw(line,v,h,over: int):
	var g = h.game
	var s = g.state
	var camera: Camera3D = g.camera
	var frame := camera.get_viewport().get_visible_rect().size
	var total: int = s.Song.reward(s)
	var completed: int = s.Parade.count(s) if line.parade.inside else -1
	var selection: int = line.parade.trio if completed==33 else -1
	if mesh and trio==selection and completed==streets and camera_pose==camera.global_transform and size==camera.size and viewport==frame and hover==over and trade==total:
		h.draw_mesh(mesh,null)
		return
	camera_pose = camera.global_transform
	size = camera.size
	viewport = frame
	hover = over
	trade = total
	streets = completed
	trio = selection
	vertices.clear()
	colors.clear()
	indices.clear()
	var targets: PackedInt32Array = line.bridge.freight.banner.song.targets
	for i in targets.size():
		if trio>=0 and i%s.Parade.TRIOS!=trio: continue
		var job: Dictionary = s.fleet.songlines.parts[3*i+2]
		var done: bool = job.bonus==targets[i]
		if completed>=0:
			var r: int = s.Parade.START.bsearch(i,false)-1
			var t: Dictionary = s.Parade.track(s,r)
			var n: int = s.Parade.START[r+1]-1-i if t.get("back",false) else i-s.Parade.START[r]
			done = n<t.get("done",0)
		var ink: Color = Color.WHITE if i==over else line.MINT if done else Color("8095ad") if completed>=0 else line.GOLD
		if trio>=0: ink = line.GOLD
		var path := PackedVector2Array()
		for k in 7: path.append(line.score_point(v,g,i,k,job.notes[k]))
		trace(path,ink,done or i==over)
		for k in s.Song.ACCENTS: jewel(path[k],ink,bool(job.accents&(1<<k)))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	mesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	h.draw_mesh(mesh,null)
