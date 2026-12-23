extends RefCounted
const G = preload("res://glass.gd")
const R = preload("res://rounds.gd")

func fit_silk(t):
	var game = t.game
	var s = game.state
	var m = t.map.mill
	var ui = t.map.works_ui
	var town: int = t.map.selected
	assert(s.Silk.accessible(s) and not s.Silk.open(s))
	await t.capture("glass-harbor")
	t.visit(ui.HARBOR.get_center())
	assert(m.inside and not t.map.glazing)
	var shaft: float = s.shafts[4]
	var parts := [3,2,2]
	for i in 3:
		t.wait_for_drive(t.decision)
		var a: Vector2 = m.tray(parts[i]).get_center()
		var b: Vector2 = m.center(game,i)
		t.click(a,true,false)
		t.move_to(b)
		t.wait_for_drive(.4)
		if i==2: await t.capture("pairing")
		var brass: float = s.brass
		var load := G.torque(s)
		t.click(b,false,false)
		assert(s.brass==brass and G.torque(s)==load and s.shuttle[i]==parts[i])
		t.wait_for_drive(.1)
		assert(m.rolls[i].rotation.y==0. and s.Silk.torque(s)==0.)
		assert(m.gears[2*i].visible and m.gears[2*i+1].visible)
	assert(s.shafts[4]>shaft and not s.Silk.open(s))
	t.pull(m.clutch(game),m.center(game,0))
	assert(not s.Silk.engage(s) and not s.silk and s.shuttle==parts)
	await t.capture("glass-silk")
	var copy = s.simulation_copy()
	if OS.get_environment("NORTH_SAVE_TEST")=="1":
		assert(s.save_game()==OK)
		copy = s.get_script().new()
		copy.restore(0.)
	assert(copy.shuttle==parts and not copy.Silk.open(copy))
	var boundary = s.simulation_copy()
	var last := 0.
	for line in boundary.windows.values():
		last = maxf(last,line.back().finish)
	boundary.shafts[4] = last-.001
	assert(not boundary.Silk.open(boundary) and not boundary.Silk.engage(boundary))
	boundary.shafts[4] = last
	assert(boundary.Silk.open(boundary) and not boundary.silk and boundary.Silk.engage(boundary))
	copy.advance_offline(120.)
	assert(copy.Silk.open(copy) and not copy.silk and copy.shuttle==parts)
	assert(copy.Silk.engage(copy) and copy.silk[0].parts==parts)
	t.visit(m.GLASS.get_center())
	assert(t.map.glazing and t.map.selected==town)
	print("Silk prepared at ",t.crown+t.elapsed)

func play(t):
	var map = t.map
	var game = t.game
	var ui = map.works_ui
	var s = game.state
	var start: float = t.elapsed
	var invalid := false
	var staged := false
	var balanced := 0
	var reclaimed := 0
	var unattended := "--unattended-glass" in OS.get_cmdline_user_args()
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
			assert(not s.Silk.accessible(s) and not s.Silk.editable(s))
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
			if i==3 and not staged and t.decision==1. and "--no-prep" not in OS.get_cmdline_user_args():
				var panes := 0
				for rings in s.windows.values():
					for ring in rings: panes += G.panes(s,ring)
				if panes>=112:
					await fit_silk(t)
					staged = true
			if t.decision==1. or (i==3 and not unattended):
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
					var save_heat := false
					if G.can_recover(s,active):
						var drive := G.curves(s)
						var cool := G.forecast(s,id,false,drive)
						var hot := G.forecast(s,id,true,drive)
						save_heat = (t.decision==1. and "--single-ring" not in OS.get_cmdline_user_args()) or roundf(hot.y)<roundf(cool.y)
						check_forecast(s,id,false,cool.y)
						check_forecast(s,id,true,hot.y)
					if save_heat:
						var start_depth := G.progress(s,active)
						var old: float = active.finish
						var next: float = G.crossing(active,G.panes(s,active)+1)
						if not reclaimed: await t.capture("glass-damper")
						t.pull(a,ui.point(game,(active.offset+1)%8))
						assert(active.has("heat") and G.torque(s)<initial and active.finish<old)
						assert(absf(G.progress(s,active)-start_depth)<.000001)
						assert(absf(next-G.crossing(active,active.heat))<.000001)
						assert(not G.balance(s,id,active.page,(active.offset+4)%8))
						if not reclaimed: check_heat(s,id)
						reclaimed += 1
						continue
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
	if t.decision==1.: assert(balanced>=8)
	if not unattended: assert(reclaimed>0 and t.gaps.all(func(gap): return gap[0]<=60.))
	print("Weights ",balanced," | Heat returns ",reclaimed)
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
		# Camera settling advances the motor. Keep photo-only visits
		# off the campaign shaft and out of the player gesture trace.
		var released: float = t.released
		var gestures: int = t.gaps.size()
		game.state = s.simulation_copy()
		for k in 4:
			if map.selected!=R.TOWNS[k]: t.pull(ui.tab(k).get_center(),ui.tab(k).get_center())
			t.settle()
			await t.capture("window%d"%k)
		game.state = s
		t.gaps.resize(gestures)
		t.released = released
		map.sync(s)
	var reset = s.simulation_copy()
	reset.rewind()
	assert(reset.windows.is_empty())
	t.visit(ui.CLOCK.get_center())
	assert(not map.glazing)
	print("PASS: four windows | 128 panes | %.2f seconds | %.2f cumulative"%[t.elapsed-start,t.crown+t.elapsed])

func check_forecast(s,id: int,recycle: bool,estimate: float):
	var sim = s.simulation_copy()
	var job := G.active(sim,id)
	if recycle: assert(G.recover(sim,id,job.page,(job.offset+1)%8))
	else: assert(G.balance(sim,id,job.page,(job.offset+4)%8))
	assert(estimate>2. and estimate<300.)
	sim.advance_offline(estimate-2.)
	assert(G.torque(sim)>0.)
	sim.advance_offline(4.)
	assert(G.torque(sim)==0.)

func check_heat(s,id: int):
	var job := G.active(s,id)
	var sim = s.simulation_copy()
	for k in 8:
		var at := G.crossing(job,k+1)
		assert(absf(angle_difference(at,R.BEAT*(k+job.offset)))<.00001)
		sim.shafts[4] = at-.0001
		assert(G.panes(sim,job)==k)
		sim.shafts[4] = at
		assert(G.panes(sim,job)==k+1)
	var line: Array = s.windows[id]
	if line.back()!=job:
		assert(G.crossing(line.back(),1)>job.finish)
		assert(G.crossing(line.back(),1)-job.finish<=line.back().pitch+TAU)
	sim = s.simulation_copy()
	if OS.get_environment("NORTH_SAVE_TEST")=="1":
		assert(s.save_game()==OK)
		sim = s.get_script().new()
		sim.restore(0.)
		assert(G.active(sim,id).heat==job.heat)
	var step = s.simulation_copy()
	sim.advance_offline(200.)
	for k in 800: step.advance(.25)
	assert(absf(step.shafts[4]-sim.shafts[4])<.0001)
	assert(is_equal_approx(step.brass,sim.brass))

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
