extends RefCounted
const G = preload("res://glass.gd")
const R = preload("res://rounds.gd")

func play(t):
	var map = t.map
	var game = t.game
	var ui = map.works_ui
	var s = game.state
	var start: float = t.elapsed
	var invalid := false
	var balanced := 0
	t.visit(ui.SWITCH.get_center())
	assert(map.glazing)
	await t.capture("glass")
	t.key(KEY_F1)
	assert(game.controls_open)
	await t.capture("glass-help")
	t.key(KEY_ESCAPE)
	var before: float = t.N.trade(s)
	for i in 4:
		for j in 4:
			var off := (j+i)%8
			var town: int = R.TOWNS[off%4]
			if map.selected!=town:
				t.visit(ui.tab(off%4).get_center())
			assert(map.glazing and map.selected==town)
			var page := (off%4*2+i)%8
			t.wait_for_drive(t.decision)
			var line: Array = s.windows.get(town,[])
			var cells := G.tape(s,page)
			var best := 9
			var choice := -1
			var bad := -1
			for k in 8:
				var p: Vector2 = ui.point(game,k)
				assert(Rect2(30,111,692,569).has_point(p),str([i,town,k,p]))
				assert(ui.target(game,p)==k)
				var cost := G.clashes(line,cells,k)
				if cost>2: bad = k
				if cost<best:
					best = cost
					choice = k
			assert(best<=2)
			var price := G.PRICE*(i+1)
			var handle: Vector2 = ui.strip(page).get_center()
			if bad>=0:
				var balance: float = s.brass
				t.pull(handle,ui.point(game,bad))
				assert(s.brass==balance and line.size()==i)
				invalid = true
			assert(G.available(s,town,page),str([i,town,s.brass,line.size(),G.finished(s,town)]))
			t.click(handle,true,false)
			assert(ui.page==page)
			var end: Vector2 = ui.point(game,choice)
			t.move_to(end)
			t.wait_for_drive(.5)
			if i==2 and j==2: await t.capture("glass-preview")
			var balance: float = s.brass
			t.click(end,false,false)
			assert(s.windows[town].size()==i+1 and is_equal_approx(balance-s.brass,price))
			assert(not G.available(s,town,page))
			var job: Dictionary = s.windows[town].back()
			for k in 8:
				var angle: float = job.first+job.pitch*(k+1)
				assert(absf(angle_difference(angle,R.BEAT*(k+choice)))<.00001)
				assert(job.cells[(k+choice)%8]==cells[k])
		print("Glass ring ",i+1," at ",t.crown+t.elapsed," load ",G.torque(s)," gear ",s.couplings[4])
		if i==1:
			var idle = s.simulation_copy()
			idle.couplings[4] = 0
			idle.advance_offline(600.)
			assert(idle.shafts[4]==s.shafts[4])
			var copy = s.simulation_copy()
			if OS.get_environment("NORTH_SAVE_TEST")=="1":
				assert(s.save_game()==OK)
				copy.windows.clear()
				copy.restore(0.)
				for id in R.TOWNS:
					for n in 2:
						assert(copy.windows[id][n].cells==s.windows[id][n].cells)
						assert(is_equal_approx(copy.windows[id][n].finish,s.windows[id][n].finish))
			var sample = s.simulation_copy()
			copy.advance_offline(600.)
			for step in 1200: sample.advance(.5)
			assert(G.total(copy)==8 and G.total(sample)==8)
			assert(is_equal_approx(copy.shafts[4],sample.shafts[4]) and is_equal_approx(copy.brass,sample.brass))
		var target: int = [0,4,8,16][i]
		for n in 2400:
			if G.total(s)>=target: break
			if t.decision==1.:
				for k in 4:
					var id: int = R.TOWNS[k]
					var active := G.active(s,id)
					if not G.ready(s,active): continue
					if map.selected!=id: t.visit(ui.tab(k).get_center())
					t.wait_for_drive(t.decision)
					if active!=G.active(s,id): continue
					var a: Vector2 = ui.point(game,active.offset)
					var b: Vector2 = ui.point(game,(active.offset+4)%8)
					if not balanced:
						t.pull(a,a)
						assert(not active.balanced)
						await t.capture("balance-glass")
					var initial: float = G.torque(s)
					t.pull(a,b)
					assert(active.balanced and G.torque(s)<initial)
					assert(not G.balance(s,id,active.page,(active.offset+4)%8))
					balanced += 1
			t.wait_for_drive(.25)
		assert(G.total(s)>=target,str([i,G.total(s),s.speed]))
	t.wait_for_drive(.1)
	for id in R.TOWNS:
		assert(map.sites[id].tram.rose_count==32)
		check_space(game,map.sites[id].tram)
	if t.decision==1.: assert(balanced>8)
	# Sweep the zodiac pinions as well as the initial camera sample.
	var moving = s.simulation_copy()
	for n in 12:
		moving.advance(.24)
		map.sync(moving)
		for id in [3,4]: check_space(game,map.sites[id].tram)
	map.sync(s)
	assert(invalid and G.torque(s)==0 and t.N.trade(s)>before)
	await t.capture("glass-complete")
	if t.output:
		for k in 4:
			if map.selected!=R.TOWNS[k]: t.pull(ui.tab(k).get_center(),ui.tab(k).get_center())
			t.settle()
			await t.capture("window%d"%k)
	var reset = s.simulation_copy()
	reset.rewind()
	assert(reset.windows.is_empty())
	t.visit(ui.SWITCH.get_center())
	assert(not map.glazing)
	print("PASS: four windows | 128 panes | %.2f seconds | %.2f cumulative"%[t.elapsed-start,t.crown+t.elapsed])

# For each rendered neighbour, clip faces to the thin horizontal band
# occupied by the panes. Check the whole segment, including its interior.
func cut(points: Array, y: float, sign_y: float) -> Array:
	var out := []
	for i in points.size():
		var a: Vector3 = points[i-1]
		var b: Vector3 = points[i]
		var inside := (b.y-y)*sign_y>=0
		if inside!=((a.y-y)*sign_y>=0):
			out.append(a.lerp(b,(y-a.y)/(b.y-a.y)))
		if inside: out.append(b)
	return out

func check_space(game,line):
	var base: Vector3 = line.rose.global_position
	var direction := 1. if line.town==3 else -1.
	var extent := 0.
	for vertex in line.rose.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		var pos: Vector3 = line.rose.global_basis*vertex
		extent = maxf(extent,pos.x*direction)
		assert(Vector2(pos.x,pos.z).length()<2.961)
	var box := AABB(base+Vector3(-3,.176,-3),Vector3(6,.145,6))
	for part in game.find_children("*","MeshInstance3D",true,false):
		if part==line.rose or not part.is_visible_in_tree() or not part.mesh: continue
		var pose: Transform3D = part.global_transform
		if not box.intersects(pose*part.get_aabb()): continue
		var vertices: PackedVector3Array = part.mesh.get_faces()
		pose.origin -= base
		vertices = pose*vertices
		for i in range(0,vertices.size(),3):
			var poly := cut([vertices[i],vertices[i+1],vertices[i+2]],.176,1.)
			if not poly: continue
			poly = cut(poly,.32,-1.)
			for j in poly.size():
				var a: Vector3 = poly[j-1]*Vector3(1,0,1)
				var b: Vector3 = poly[j]*Vector3(1,0,1)
				if maxf(a.length(),b.length())<1.878: continue
				if minf(a.x*direction,b.x*direction)>extent+.002: continue
				var depth := Geometry3D.get_closest_point_to_segment(Vector3.ZERO,a,b).length()
				assert(depth>=2.961,str([line.town,part.get_path(),a,b,depth,extent]))
