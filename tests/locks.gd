extends RefCounted
const L = preload("res://locks.gd")
var train := preload("res://tests/silk.gd").new()

func check(t):
	var b = t.map.ice
	var y = b.yard
	var s = t.game.state
	for k in 3:
		train.mesh(b.wheels[27+k],y.gears[k],32,32)
		if k: train.mesh(y.gears[k-1],y.gears[k],32,32)
		assert(is_equal_approx(y.gates[k].position.y,1.84+.62*(L.levels(s)[k]+L.progress(s,k))))

func continuity(s):
	var a = s.simulation_copy()
	var b = s.simulation_copy()
	var g: int = s.fleet.ice.raising.gate
	var start := L.progress(s,g)
	a.couplings[4] = 0
	a.advance_offline(90.)
	assert(is_equal_approx(start,L.progress(a,g)))
	a = s.simulation_copy()
	if OS.get_environment("NORTH_SAVE_TEST")=="1":
		assert(s.save_game()==OK)
		a = s.get_script().new()
		a.restore(0.)
		assert(is_equal_approx(start,L.progress(a,g)))
	a.advance_offline(240.)
	for j in 960: b.advance(.25)
	assert(not L.active(a) and L.levels(a)==L.levels(b))
	assert(is_equal_approx(a.brass,b.brass) and is_equal_approx(a.shafts[4],b.shafts[4]))
	a.rewind()
	assert(not L.open(a) and not L.count(a))

func play(t):
	var b = t.map.ice
	var y = b.yard
	var game = t.game
	var s = game.state
	var f: Dictionary = s.fleet.ice
	var fast: bool = t.decision==1.
	var hits := 0
	var start: float = t.elapsed
	t.key(KEY_J)
	t.settle()
	t.wait_for_drive(1.8)
	assert(b.inside and L.open(s) and not L.submit(s,1,[1,28]))
	await t.capture("locks")
	t.key(KEY_F1)
	await t.capture("locks-help")
	t.key(KEY_ESCAPE)
	for j in 18:
		var g: int = [1,0,2][j%3] if fast else 2-j/6
		var n: int = L.levels(s)[g]
		var target: Vector2 = y.button(g).get_center()
		t.wait_for_drive(t.decision)
		t.pull(target,target)
		assert(y.selected==g and y.options==[L.SOURCE[g]],str([j,g,y.selected,y.options]))
		var route := []
		for length in range(6,L.LIMIT[n]+1):
			route = L.solve(g,n,[],length)
			if route: break
		assert(route)
		if not j:
			t.pull(Vector2(1090,428),Vector2(1090,428))
			assert(y.hint==route[0])
			t.pull(b.point(game,route[0]),b.point(game,route[0]))
			t.pull(Vector2(900,428),Vector2(900,428))
			assert(y.draft.is_empty())
		for k in route.size():
			var p: Vector2 = b.point(game,route[k])
			assert(route[k] in y.options,str([j,k,y.options]))
			t.wait_for_drive(.45 if fast else 1.2)
			if fast:
				if not k: t.click(p,true,false)
				else: t.move_to(p)
				if j==0 and k==1:
					t.move_to(b.point(game,route[0]))
					assert(y.draft==[route[0]])
					t.move_to(p)
				if k==route.size()-1: t.click(p,false,false)
			else: t.pull(p,p)
			if j==11 and k==4: await t.capture("pipeline")
		assert(L.active(s) and not y.draft and not L.submit(s,g,route))
		check(t)
		if fast and j in [1,7]:
			assert(f.has("waiting"))
			continuity(s)
			await t.capture("lockqueue")
		for k in 300:
			if not L.active(s) or (fast and not f.has("waiting") and j<17): break
			var valve := L.valve(s)
			if fast and valve>=0 and not (f.get("valves",0)&(1<<valve)):
				var gate: int = f.raising.gate
				var before := L.progress(s,gate)
				var load: float = s.Honey.torque(s)
				var p: Vector2 = b.point(game,valve)
				t.pull(p,p)
				assert(is_equal_approx(before,L.progress(s,gate)) and s.Honey.torque(s)<load)
				assert(not L.relieve(s,valve))
				hits += 1
			t.wait_for_drive(1.0)
			check(t)
		print("Lift ",j+1," | ",L.levels(s)," | ",snappedf(t.elapsed-start,.01))
		if j==11:
			t.key(KEY_V)
			t.settle()
			await t.capture("raising")
			t.key(KEY_V)
			t.settle()
	print("Valves ",hits)
	assert(hits==(26 if fast else 0))
	assert(absf(t.elapsed-start-(603.5 if fast else 1676.))<18.)
	assert(L.count(s)==18 and not L.active(s))
	t.key(KEY_V)
	t.settle()
	await t.capture("pass")
	t.pull(Vector2(505,321),Vector2(505,321))
	t.settle()
	assert(y.wide and b.side)
	await t.capture("valley-wide")
	t.key(KEY_ESCAPE)
	t.settle()
	print("PASS: North Locks | %.2f seconds | %.2f cumulative"%[t.elapsed-start,t.crown+t.elapsed])
