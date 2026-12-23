extends RefCounted
const H = preload("res://honey.gd")
const ROUTES := [[2],[0,11],[2,7],[1,15],[4,17],[0,11,17],[0,13,16],[3,4,17],[2,12,13],[1,14,17],[3,14,16],[2,12,17]]
var train := preload("res://tests/silk.gd").new()

func mesh(t):
	var w = t.map.arcade.wheels
	train.mesh(t.map.hive.line.back(),w[0],32,32)
	train.mesh(w[0],w[5],32,32)
	for i in 12:
		if i%6: train.mesh(w[i],w[i+1],32,32)
		if i>=6: train.mesh(w[i-5],w[i+1],32,32)
		var f: Dictionary = t.map.arcade.casings[i]
		var bottom: Vector3 = f.cage.to_global(Vector3.UP*.68)
		var top: Vector3 = f.cage.to_global(Vector3.UP*(.68+f.height))
		assert(bottom.distance_to(w[i+1].to_global(Vector3.UP*.92))<.00005)
		assert(top.distance_to(f.roof.to_global(Vector3.UP*(.68+f.height)))<.00005)

func tap(t,p: Vector2):
	t.wait_for_drive(t.decision)
	t.pull(p,p)

func continuity(s):
	var a = s.simulation_copy()
	var b = s.simulation_copy()
	var at := H.travel(s)
	a.couplings[4] = 0
	a.advance_offline(360.)
	assert(H.travel(a)==at and H.lit(a)==H.lit(s))
	a = s.simulation_copy()
	if OS.get_environment("NORTH_SAVE_TEST")=="1":
		assert(s.save_game()==OK)
		a = s.get_script().new()
		a.restore(0.)
		assert(a.fleet.hive.get("relays",{})==s.fleet.hive.get("relays",{}))
		assert(H.shifting(a) and H.batch(a)==H.batch(s) and H.source(a)==H.source(s))
		assert(absf(H.travel(a)-at)<.00001)
	a.advance_offline(300.)
	for i in 1200: b.advance(.25)
	assert(H.lit(a)==H.batch(s) and H.lit(a)==H.lit(b))
	assert(absf(H.travel(a)-H.travel(b))<.00001)
	assert(is_equal_approx(a.shafts[4],b.shafts[4]) and is_equal_approx(a.brass,b.brass))
	a.rewind()
	assert(not H.lit(a) and not H.batch(a) and not H.ready(a))

# Sample the actual roof pixels. A plain patina material silently ignores
# the gear_finish parameter, leaving every dormant lantern fully painted.
func pigment(t) -> float:
	var frame: Image = t.game.get_viewport().get_texture().get_image()
	var b = t.map.arcade
	var mean := 0.
	for i in 12:
		var center: Vector2 = t.game.screen_point(b.casings[i].roof.to_global(Vector3.UP*(1.1+b.casings[i].height)))
		for y in range(-14,15):
			for x in range(-14,15):
				mean += frame.get_pixel(int(center.x)+x,int(center.y)+y).s
	return mean/(12*29*29)

func choose(s,n: int) -> Array:
	var options := H.recipes(n)
	assert(options.size()==[1,3,2,2,4,7,7,7,10,7,9,6][n])
	var best := []
	var cost := INF
	for mask in options:
		var turns := 0.
		var cells := []
		var donor := -1
		var relay := -1
		for i in 18:
			if not mask & (1<<i): continue
			turns += H.turns(s.fleet.hive.orders[i].path)
			cells.append(i)
			for d in H.lit(s):
				if H.remembers(s,d,i):
					donor = d
					relay = i
					break
		assert(H.fits(n,cells))
		if relay>=0:
			cells.erase(relay)
			cells.push_front(relay)
			turns -= 100.
		if turns<cost:
			cost = turns
			best = [cells,donor]
	return best

func play(t):
	var b = t.map.arcade
	var game = t.game
	var s = game.state
	var fast: bool = t.decision==1.
	var start: float = t.elapsed
	t.visit(t.map.lathe.MAP.get_center())
	t.visit(t.map.garden.LINK.get_center())
	t.visit(t.map.hive.LINK.get_center())
	t.visit(b.LINK.get_center())
	assert(b.inside and H.ready(s))
	assert(not H.program(s,[]) and not H.program(s,[18]) and not H.allocate(s,0))
	assert(not H.fits(1,[0,0]))
	assert(b.choices(0)==1<<2)
	t.pull(t.map.hive.cap(game,0),t.map.hive.cap(game,0))
	assert(b.cards.is_empty())
	await t.capture("arcade")
	var sleeping := pigment(t) if t.output else 0.
	t.key(KEY_F1)
	await t.capture("arcade-help")
	t.key(KEY_ESCAPE)
	var memories := "--lamp-relay" in OS.get_cmdline_user_args()
	var linked := 0
	var seen := {}
	var saved := false
	var checks := false
	var helped := 0
	var last := -1
	for frame in 5000:
		mesh(t)
		var n := H.lit(s)
		if n!=last:
			print("Lamp ",n," | ",snappedf(t.elapsed-start,.01))
			last = n
		if n==12: break
		if n>0 and not H.shifting(s):
			tap(t,b.control(0).get_center())
			assert(H.shifting(s))
		if (fast or memories) and n>=2 and H.buffer_size(s)==0:
			tap(t,b.control(1).get_center())
			assert(H.buffer_size(s)==1)
		if memories and H.running(s) and H.current(s).has("donor") and not seen.has(n):
			seen[n] = true
			assert(H.source(s)==-1 and H.remembers(s,H.current(s).donor,H.current(s).cell))
			var plain = s.simulation_copy()
			H.current(plain).erase("boost")
			assert(is_equal_approx(H.torque(s),.68*H.torque(plain)))
			if seen.size()==3: await t.capture("relay-running")
		if (fast or t.fieldwork or memories) and H.source(s)>=0:
			t.wait_for_drive(t.decision)
			var i := H.source(s)
			if i>=0:
				var a: Vector2 = b.lamp(game,i)
				var goal: Vector2 = b.lamp(game,H.lit(s))
				var load := H.torque(s)
				var angle := H.travel(s)
				t.click(a,true,false)
				t.move_to(a.lerp(goal,.6))
				if helped==13: await t.capture("assist-lamp")
				t.click(goal,false,false)
				assert(H.travel(s)==angle and is_equal_approx(H.torque(s),.68*load) and not H.assist(s,i))
				helped += 1
		var j := H.batch(s)
		if j<12 and j-H.lit(s)<=H.buffer_size(s):
			if j==1:
				# 111 fits under 133 but no single cell supplies the missing 022.
				assert(H.fits(1,[2]) and not (b.choices(1) & (1<<2)))
				assert(not H.program(s,[0,11],0,0))
				var pick: Vector2 = t.map.hive.cap(game,0)
				tap(t,pick)
				assert(b.cards==[0])
				tap(t,pick)
				assert(b.cards.is_empty())
			var route := choose(s,j) if memories else [ROUTES[j],-1]
			for cell in route[0]:
				if j==7 and b.cards.size()==1: await t.capture("recipe")
				var dest: Vector2 = t.map.hive.cap(game,cell)
				if route[1]<0 or cell!=route[0][0]:
					tap(t,dest)
					continue
				var src: Vector2 = b.lamp(game,route[1])
				t.wait_for_drive(t.decision)
				if not linked:
					t.click(src,true,false)
					t.click(Vector2(550,440),false,false)
					assert(b.cards.is_empty())
					t.pull(src,dest)
					assert(b.relay==cell)
					tap(t,dest)
					assert(b.cards.is_empty() and b.relay==-1)
				t.click(src,true,false)
				t.move_to(src.lerp(dest,.7))
				if linked==3: await t.capture("relay")
				t.click(dest,false,false)
				assert(b.donor==route[1] and b.relay==cell)
				linked += 1
			if memories and not saved and s.fleet.hive.get("relays",{}).has(j):
				continuity(s)
				saved = true
			assert(H.batch(s)==j+1,str([j,b.cards]))
		t.wait_for_drive(.5)
		if H.batch(s)-H.lit(s)==2 and not checks:
			assert(not H.allocate(s,-1) and not H.program(s,ROUTES[H.batch(s)]))
			continuity(s)
			checks = true
	assert(H.lit(s)==12 and not H.pending(s) and s.fleet.hive.orders.size()==18)
	assert(not H.program(s,[0]))
	if t.fieldwork: assert(helped>=20)
	if memories:
		print("Relays ",linked," fired ",seen.size())
		assert(saved and linked==8 and seen.size()==linked and helped==17)
		assert(absf(t.elapsed-start-518.2)<5.)
	else: assert(absf(t.elapsed-start-(328.7 if fast else (613.2 if t.fieldwork else 765.7)))<10.)
	if fast:
		assert(checks and helped>=20)
		tap(t,b.control(2).get_center())
		assert(H.buffer_size(s)==0 and H.bearings(s)==11)
	if t.output:
		await t.capture("arcade-lit")
		var awake := pigment(t)
		print("Roof saturation ",sleeping," → ",awake)
		assert(awake-sleeping>.25)
	t.key(KEY_V)
	t.settle()
	assert(b.side)
	await t.capture("lanterns")
	if t.output: print("Arcade | %d draw calls | %d primitives"%[RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	t.key(KEY_ESCAPE)
	t.settle()
	print("PASS: lanterns | %.2f seconds | %.2f cumulative | %d assists"%[t.elapsed-start,t.crown+t.elapsed,helped])
