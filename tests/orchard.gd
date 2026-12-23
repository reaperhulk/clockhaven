extends RefCounted
const O = preload("res://orchard.gd")
var gauge = preload("res://tests/ember.gd").new()

func orders(a: Array,out: Array):
	if a.size()==6:
		out.append(a)
		return
	for k in 3:
		if a.count(k)<2: orders(a+[k],out)

func clearance(b):
	var all := []
	orders([],all)
	assert(all.size()==90)
	for i in 12:
		var points := []
		for seq in all:
			var at: Vector3 = b.inlet(i)
			var source := 32
			var row := [at]
			for j in 6:
				var teeth: int = O.TEETH[seq[j]]
				var next: Vector3 = b.step(at,i*6+j,source,teeth)
				assert(absf(next.distance_to(at)-.05*(teeth+source))<.00001)
				assert(next.x-at.x>2.35)
				for a in range(row.size()-1): assert(row[a].distance_to(next)>4.21)
				row.append(next)
				at = next
				source = teeth
				points.append(at)
			assert(at.x-b.inlet(i).x<19.7)
		var band := [INF,-INF]
		for p in points:
			band[0] = minf(band[0],p.z)
			band[1] = maxf(band[1],p.z)
		if i: assert(b.inlet(i-1).z-.82-band[1]>4.21)
	for k in 3:
		for v in [-1,0,1,2]:
			var box: AABB = b.crown(k,v).get_aabb()
			assert(box.size.x<.10*O.TEETH[k] and box.size.z<.10*O.TEETH[k])

# The trunk is inside the ring bore. Every triangle reaching past
# the trunk stays above this cone, even under uniform growth scaling.
func check_seat(b,w):
	var ring: AABB = w.ring.mesh.get_aabb()
	assert(is_equal_approx(ring.position.y,b.SEAT))
	var radius: float = b.RING_BORE*cos(PI/b.RING_SIDES)
	assert(ring.end.y-b.SEAT<radius*.16)
	for k in 3:
		var arrays: Array = b.crown(k,0).surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for j in range(0,indices.size(),3):
			var outside := false
			var above := true
			for corner in 3:
				var p := points[indices[j+corner]]
				var r := Vector2(p.x,p.z).length()
				if r>=radius: outside = true
				if p.y<.16*r: above = false
			assert(not outside or above)

func check(t):
	var b = t.map.opal
	var s = t.game.state
	var o: Dictionary = s.fleet.orchard
	assert(b.wheels.size()==o.trees.size())
	for i in b.starts.size():
		gauge.axle(t.map.foundry.shops[5*i+4].b,b.starts[i])
		var prev = b.starts[i]
		var teeth := 32
		for j in range(i*6,mini(b.wheels.size(),i*6+6)):
			var unit = b.wheels[j]
			var out: int = O.TEETH[o.trees[j]]
			gauge.mesh(prev,unit.gear,teeth,out)
			assert(unit.gear==unit.tree.get_parent())
			assert(unit.pollen==o.grafts[j])
			assert(unit.weight==O.weight(s,j))
			if unit.weight>=0: assert(unit.ring.get_parent()==unit.gear)
			else: assert(not unit.has("ring"))
			if j>o.done: assert(unit.tree.scale.is_equal_approx(Vector3.ONE*b.SEED))
			if j<o.done: assert(unit.tree.scale.is_equal_approx(Vector3.ONE))
			prev = unit.gear
			teeth = out

func motion(t,dt: float):
	var s = t.game.state
	var b = t.map.opal
	var before: float = s.Honey.travel(s)
	var last: int = b.wheels.size()-1
	var angle: float = b.wheels[last].gear.rotation.y if last>=0 else 0.
	t.wait_for_drive(dt)
	if last>=0:
		var delta: float = (s.Honey.travel(s)-before)*O.speed(s,s.fleet.orchard.trees[last])
		if last%2: delta = -delta
		assert(absf(angle_difference(angle+delta,b.wheels[last].gear.rotation.y))<.0001)
	if t.game.flight and t.game.flight.is_running(): t.settle()

func continuity(s):
	var a = s.simulation_copy()
	var b = s.simulation_copy()
	if OS.get_environment("NORTH_SAVE_TEST")=="1":
		assert(s.save_game()==OK)
		a = s.get_script().new()
		a.restore(0.)
		assert(a.fleet.orchard==s.fleet.orchard)
		assert(absf(O.progress(a)-O.progress(s))<.000001)
	var stop = a.simulation_copy()
	stop.couplings[4] = 0
	var u := O.progress(stop)
	stop.advance_offline(600.)
	assert(is_equal_approx(O.progress(stop),u))
	a.advance_offline(600.)
	for i in 600: b.advance(1.)
	assert(not O.active(a) and a.fleet.orchard==b.fleet.orchard)
	assert(absf(a.Honey.travel(a)-b.Honey.travel(b))<.0001 and is_equal_approx(a.brass,b.brass))
	a.rewind()
	assert(not O.open(a) and O.count(a)==0)

var deliveries := 0
var matched := 0
var inspected_match := false
var choices := 0
var returns := 0
var forks := 0
var early_grafts := 0
var blooms := 0
var prefer_pairs := false
var checked := -1

func move_opal(t,b,s):
	var n := O.count(s)
	var k := O.fruit(s,n)
	var target := -1
	var options := 0
	for i in range(n+1,s.fleet.orchard.trees.size()):
		if not O.waiting(s,i): continue
		options += 1
		if target<0: target = i
		elif prefer_pairs and O.paired(s,i,k)!=O.paired(s,target,k):
			if O.paired(s,i,k): target = i
		elif O.reduction(i,k)>O.reduction(target,k): target = i
	if prefer_pairs and O.bloom_target(s)>=0: assert(target==O.bloom_target(s))
	if target<0:
		if not t.hands_on and "--return-opals" not in OS.get_cmdline_user_args(): return
		for i in range(n/6*6,n):
			if O.returning(s,i) and (target<0 or O.reduction(i,k)>O.reduction(target,k)): target = i
		assert(target>=0 and not O.send(s,n,n/6*6-1))
	if "--guided" in OS.get_cmdline_user_args(): assert(target==O.opal_target(s))
	var back := target<n
	var gear: Node3D = b.wheels[target].gear
	var phase: float = b.wheels[target].phase
	var from: Vector2 = b.tip_point(t.game,n)
	var to: Vector2 = b.point(t.game,target)
	var held := O.load_at(s)
	var before := O.progress(s)
	assert(not O.send(s,n-1,target) and not O.send(s,n,n))
	assert(not O.send(s,n,s.fleet.orchard.trees.size()))
	var inspect := n>=6 and options>1 and not inspected_match and O.climate(target)==k
	if inspect:
		inspected_match = true
		b.notice = ""
		await t.capture("opal-ripe")
	if n==0:
		b.notice = ""
		await t.capture("first-opal")
	if not blooms and O.bloom_target(s)>=0: await t.capture("bloom-choice")
	t.click(from,true,false)
	assert(b.held==103,str([n,from,b.held]))
	t.move_to(to)
	if n==0: await t.capture("first-aim")
	if inspect: await t.capture("opal-aim")
	var bloom := not back and O.paired(s,target,k)
	if bloom and not blooms:
		b.notice = ""
		await t.capture("bloom-aim")
	if back and not returns: await t.capture("opal-return")
	if not back and (t.hands_on or "--return-opals" in OS.get_cmdline_user_args()):
		for i in range(n/6*6,n):
			if not O.returning(s,i): continue
			if not forks:
				var alt = s.simulation_copy()
				assert(O.send(alt,n,i) and not O.send(alt,n,target))
				assert(O.load_at(alt)<held and O.weight(alt,target)<0)
				await t.capture("opal-choice")
			forks += 1
			break
	t.click(to,false,false)
	assert(O.weight(s,target)==k and O.picked(s,n))
	assert(not O.send(s,n,target) and O.progress(s)==before)
	assert(O.destination(s,n)==target)
	if back:
		assert(is_equal_approx(O.load_at(s),held*(1.-.01*O.reduction(target,k))))
		if not returns: continuity(s)
	else: assert(O.load_at(s)==held)
	b.sync(t.map,s)
	assert(b.wheels[target].gear==gear and b.wheels[target].phase==phase)
	assert(b.wheels[target].ring.get_parent()==gear and b.wheels[target].weight==k)
	if bloom:
		if not blooms:
			b.notice = ""
			await t.capture("bloom-set")
			continuity(s)
		blooms += 1
	if not deliveries:
		check_seat(b,b.wheels[target])
		var undo = s.simulation_copy()
		while undo.fleet.orchard.trees.size()>target: assert(O.undo(undo))
		assert(not O.picked(undo,n) and O.weight(undo,target)<0)
		b.sync(t.map,undo)
		assert(b.wheels.size()==target and not b.wheels[n].picked)
		b.sync(t.map,s)
		assert(b.wheels[target].weight==k and b.wheels[n].picked)
		continuity(s)
	motion(t,.05)
	assert(b.wheels[n].picked)
	if not deliveries:
		var ahead = s.simulation_copy()
		ahead.advance_offline(600.)
		assert(O.count(ahead)>n+1)
		b.sync(t.map,ahead)
		assert(b.wheels[n].tree.scale.is_equal_approx(Vector3.ONE))
		b.sync(t.map,s)
	if n==0: await t.capture("first-loaded")
	if inspect: await t.capture("opal-loaded")
	if back:
		if not returns: await t.capture("opal-assist")
		returns += 1
		return
	if options>1: choices += 1
	if O.climate(target)==k: matched += 1
	deliveries += 1

func play(t):
	var start: float = t.elapsed
	var g = t.game
	var b = t.map.opal
	var s = g.state
	var fast: bool = t.decision==1.
	if fast: t.key(KEY_O)
	else:
		t.key(KEY_E)
		t.settle()
		t.visit(b.LINK.get_center())
	t.settle()
	assert(b.inside and O.open(s))
	clearance(b)
	var o: Dictionary = s.fleet.orchard
	var poor = s.simulation_copy()
	poor.brass = 0.
	assert(not O.plant(poor,0))
	await t.capture("opal")
	var first_max := 0.
	var refunded := false
	var crossed := 0
	var lines := "--graft-lines" in OS.get_cmdline_user_args()
	prefer_pairs = "--bloom" in OS.get_cmdline_user_args() or "--guided" in OS.get_cmdline_user_args()
	var saved := 0
	var queued_grafts := []
	var groups := 0
	var previewed := false
	var retuned := 0
	var refine := lines and "--refine" in OS.get_cmdline_user_args()
	var walkway: bool = t.hands_on or "--walkway" in OS.get_cmdline_user_args()
	var guided := "--guided" in OS.get_cmdline_user_args()
	var discoveries := 0
	var holds := {}
	var yarn := "--orchard-yarn" in OS.get_cmdline_user_args()
	var finishes := 0
	var inspected := {}
	var selective := "--selective" in OS.get_cmdline_user_args()
	var compared := {}
	var presses := "--presses" in OS.get_cmdline_user_args()
	var hand_cut := "--hand-cut" in OS.get_cmdline_user_args()
	var enabled := {}
	var orders := {}
	var delivered := {}
	var auto_sent := {}
	var singles := "--single-grafts" in OS.get_cmdline_user_args()
	var planting_only := "--plant-only" in OS.get_cmdline_user_args()
	var pulls := 0
	var planted := 0
	for tick in 14000:
		var n := O.count(s)
		if n==72: break
		if checked!=n and O.active(s):
			checked = n
			var h: Dictionary = s.fleet.hive
			var k: int = o.trees[n]
			var scale: float = (h.stop-h.start)*O.speed(s,k)/(TAU*O.turns(n,k))
			var paired := O.paired(s,n,O.weight(s,n))
			var polished: bool = o.get("polished",{}).has(n)
			assert(is_equal_approx(scale,(.50 if polished else .65) if paired else 1.) and O.blooming(s)==paired)
			if presses and paired:
				var color := O.weight(s,n)
				assert(O.stamp(s,color)!=0)
				if O.stamp(s,color)<0 and not enabled.has(color):
					var button: Vector2 = b.dial(color).get_center()
					t.pull(button,Vector2(790,100))
					assert(not O.automatic(s,color))
					t.pull(button,button)
					assert(O.automatic(s,color))
					enabled[color] = n
					await t.capture("press-%d"%color)
			if paired and blooms==1: await t.capture("bloom-active")
		if n<6: first_max = maxf(first_max,t.elapsed-t.released)
		if guided:
			if selective and not compared.has(n) and t.elapsed-t.released>=12. and O.early(s) and O.automatic(s,O.fruit(s,n)) and not orders.has(n):
				b.finish_request()
				b.compare(s,.5)
				b.finish_request()
				var target := O.planned_pair(s)
				var gain: float = b.advantage(n,target)
				print("Queue ",n," | savings ",b.gains)
				assert(is_finite(gain))
				compared[n] = gain
				for dest in [-1]+b.gains.keys():
					var trial = s.simulation_copy()
					var seconds: float = trial.orchard_time()
					if dest>=0:
						assert(O.reserve(trial,n,dest))
						seconds -= b.advantage(n,dest)
					trial.advance_offline(seconds-.05)
					assert(O.active(trial))
					trial.advance(.1)
					assert(not O.active(trial))
				if compared.size()==1 or n>=67: await t.capture("compare%d"%n)
			if "--inspect-pauses" in OS.get_cmdline_user_args():
				var idle: int = int((t.elapsed-t.released)/10.)
				if idle>0 and not inspected.has(Vector2i(n,idle)):
					inspected[Vector2i(n,idle)] = true
					print("Idle ",n," +",idle*10," | progress ",snappedf(O.progress(s),.01)," | early ",O.early(s)," | planned ",O.planned_pair(s)," | ripe ",O.ripe(s)," | graft ",O.graft_hint(s)," | picked ",O.picked(s,n))
					if n>=67: await t.capture("pause%d-%d"%[n,idle])
			var length := O.guide(s)
			var gesture := Vector2i(O.donor(s),n) if singles else O.graft_hint(s)
			if presses and O.active(s) and O.picked(s,n) and not delivered.has(n):
				var dest := O.destination(s,n)
				if orders.has(n):
					assert(dest==orders[n] and O.saving(s,dest)==50)
					delivered[n] = dest
					if delivered.size()==1:
						b.sync(t.map,s)
						assert(b.wheels[dest].polished)
						check_seat(b,b.wheels[dest])
						var undo = s.simulation_copy()
						while undo.fleet.orchard.trees.size()>dest: assert(O.undo(undo))
						assert(O.saving(undo,dest)==35 and not undo.fleet.orchard.has("delivery"))
						assert(not O.reserve(s,n,dest))
						await t.capture("polished")
						continuity(s)
				elif O.automatic(s,O.fruit(s,n)) and dest>n and O.paired(s,dest,O.weight(s,dest)):
					assert(O.saving(s,dest)==35)
					if not auto_sent:
						assert(o.delivery==dest)
						var late = s.simulation_copy()
						var color := O.fruit(s,n)
						var old: float = late.Honey.travel(late)
						assert(O.toggle(late,color) and O.toggle(late,color))
						assert(late.Honey.travel(late)==old and O.trip(late)==INF)
						await t.capture("automatic")
						continuity(s)
					auto_sent[n] = dest
			if not singles and not planting_only and gesture.x<0 and O.donor(s)>=0 and not O.ripe(s):
				assert(O.planned_pair(s)>n)
				if not holds:
					await t.capture("keep-opal")
					var donor := O.donor(s)
					var phase: float = s.Honey.travel(s)
					# Inspect a cancelled alternative without resetting the replay clock.
					assert(b.press(g,b.point(g,donor)) and b.held==donor)
					t.move_to(b.point(g,n))
					await t.capture("opal-trade")
					b.release(g,Vector2(790,100))
					assert(s.Honey.travel(s)==phase and O.planned_pair(s)>n)
				holds[n] = O.planned_pair(s)
			if t.elapsed-t.released<t.decision: motion(t,1.)
			elif not planting_only and O.ripe(s):
				await move_opal(t,b,s)
				assert(O.picked(s,n))
				if holds.has(n): assert(O.destination(s,n)==holds[n])
			elif yarn and gesture.x<0 and not length and O.silk_hint(s).x>=0:
				var hint := O.silk_hint(s)
				var index := O.cloth(s)
				var old := O.dyes(s,index)
				var a: Vector2 = b.reel(hint.x).get_center()
				var z: Vector2 = b.point(g,hint.y)
				var phase: float = s.Honey.travel(s)
				var cash: float = s.brass
				if not finishes:
					assert(not O.prepare(s,index-1,hint.x,hint.y))
					assert(not O.prepare(s,index,hint.x,n+1))
					t.pull(a,Vector2(790,100))
					assert(O.dyes(s,index)==old)
					await t.capture("twist")
				t.click(a,true,false)
				assert(b.held==b.REEL+hint.x)
				t.move_to(z)
				if finishes<2: await t.capture("yarn%d"%hint.x)
				assert(O.dyes(s,index)==old)
				t.click(z,false,false)
				var pair := O.dyes(s,index)
				assert(pair[hint.x]==o.trees[hint.y] and pair.x!=pair.y)
				assert(s.Honey.travel(s)==phase and cash==s.brass)
				finishes += 1
				if finishes==2:
					var copy = s.simulation_copy()
					assert(O.prepare(copy,index,1-hint.x,hint.y) and O.dyes(copy,index)==Vector2i(pair.y,pair.x))
					assert(O.prepare(copy,index,1-hint.x,hint.y) and O.dyes(copy,index)[1-hint.x]<0)
					continuity(s)
					await t.capture("both-yarns")
			elif presses and gesture.x<0 and not length and O.early(s) and not orders.has(n) and (hand_cut or compared.get(n,0.)>=2. or not O.automatic(s,O.fruit(s,n))):
				var dest := O.planned_pair(s)
				var a: Vector2 = b.point(g,n)
				var z: Vector2 = b.point(g,dest)
				var phase: float = s.Honey.travel(s)
				if not orders:
					assert(not O.reserve(s,n-1,dest) and not O.reserve(s,n,n))
					var color := O.fruit(s,n)
					assert(O.stamp(s,color)==n/6+1 and not O.toggle(s,color))
					await t.capture("polish")
					t.pull(a,Vector2(790,100))
					assert(not o.has("reserved"))
					t.pull(a,z)
					assert(o.reserved==dest and not O.picked(s,n))
					var copy = s.simulation_copy()
					while copy.fleet.orchard.trees.size()>dest: assert(O.undo(copy))
					assert(not copy.fleet.orchard.has("reserved"))
					t.pull(a,z)
					assert(not o.has("reserved"))
				if selective and n==67:
					t.click(a,true,false)
					assert(b.held==b.CUT)
					t.move_to(b.point(g,69))
					b.finish_request()
					b.compare(s,.5)
					b.finish_request()
					assert(b.advantage(n,69)<-9. and b.advantage(n,dest)>4.)
					await t.capture("later")
					t.move_to(z)
					await t.capture("earlier")
					t.click(z,false)
				else: t.pull(a,z)
				assert(o.reserved==dest and not O.picked(s,n) and s.Honey.travel(s)==phase)
				assert(is_equal_approx(O.trip(s),lerpf(s.fleet.hive.start,s.fleet.hive.stop,.6)))
				for donor in range(O.donor_start(n),n):
					if not O.can_graft(s,donor,n): continue
					var alt = s.simulation_copy()
					assert(O.graft(alt,donor,n) and not alt.fleet.orchard.has("reserved"))
					break
				if not orders:
					await t.capture("polish-set")
					continuity(s)
				orders[n] = dest
			elif not planting_only and gesture.x>=0:
				var mature := gesture.y<n
				var size := O.varieties(s)
				var before: float = s.Honey.travel(s)
				if mature and not discoveries: await t.capture("catalogue-hint")
				if gesture.y>n and not groups: await t.capture("line-hint")
				t.pull(b.point(g,gesture.x),b.point(g,gesture.y))
				assert(before==s.Honey.travel(s) and O.graft_hint(s)!=gesture)
				assert(o.grafts[gesture.y]==o.trees[gesture.x])
				if mature:
					assert(O.varieties(s)==size+1)
					discoveries += 1
				elif gesture.y>n:
					groups += 1
					saved += gesture.y-n
					for id in range(n,gesture.y+1): assert(o.grafts[id]==o.trees[gesture.x])
				if size==8 and O.varieties(s)==9: await t.capture("catalogue-full")
				crossed += 1
			elif length:
				var first: int = o.trees.size()
				var start_pos: Vector2 = b.outlet(g,first)
				var end_pos: Vector2 = b.point(g,first+length-1)
				var cash: float = s.brass
				if not pulls:
					var poor_copy = s.simulation_copy()
					poor_copy.brass = O.cost(first,length)-1
					assert(not O.extend(poor_copy,first,length) and poor_copy.fleet.orchard.trees.is_empty())
					assert(not O.extend(s,first,length+1))
					t.pull(start_pos,Vector2(790,100))
					assert(s.brass==cash and o.trees.is_empty())
				t.click(start_pos,true,false)
				assert(b.held==b.EXTEND,str([first,b.held,start_pos]))
				t.move_to(end_pos)
				b.sync(t.map,s)
				assert(b.preview_count==length and s.brass==cash)
				var prev = b.starts[first/6] if first%6==0 else b.wheels[first-1].gear
				var teeth: int = 32 if first%6==0 else O.TEETH[o.trees[first-1]]
				for j in length:
					var out: int = O.TEETH[O.climate(first+j)]
					gauge.mesh(prev,b.preview_wheels[j],teeth,out)
					prev = b.preview_wheels[j]
					teeth = out
				if not pulls or first==6:
					await t.capture("pull%d"%first)
				t.click(end_pos,false,false)
				assert(o.trees.size()==first+length and is_equal_approx(s.brass,cash-O.cost(first,length)))
				b.sync(t.map,s)
				assert(b.preview_count==0)
				for j in length:
					var gear = b.wheels[first+j].gear
					assert(gear.transform.is_equal_approx(b.preview_wheels[j].transform))
				if not pulls: continuity(s)
				pulls += 1
				planted += length
				check(t)
			elif not O.active(s):
				t.pull(b.card(O.climate(n)).get_center(),b.point(g,n))
				assert(O.active(s))
			else: motion(t,1.)
			continue
		if (fast or t.fieldwork) and (n%6 or walkway) and O.ready(s) and o.grafts[n]<0:
			var donor := -1
			var best := -1
			for i in range(O.donor_start(n),n):
				var k: int = o.trees[i]
				var score := 2 if not o.book & (1<<(o.trees[n]*3+k)) else 0
				if k==O.climate(n): score += 1
				if score>best:
					best = score
					donor = i
			assert(donor==O.donor(s))
			var u := O.progress(s)
			var load := O.load_at(s)
			if u<.3 and s.Honey.forecast(s,s.Honey.gear(s)).z>0.:
				assert(u>=.1 and O.varieties(s)==9)
				if not early_grafts:
					var partial = s.simulation_copy()
					partial.fleet.orchard.book &= ~1
					assert(not O.ready(partial) and not O.graft(partial,donor,n))
					b.notice = ""
					await t.capture("early-graft")
				early_grafts += 1
			if n==22:
				b.notice = ""
				await t.capture("graft")
			if n==40 and OS.get_environment("OPAL_FILM"): await film(t,OS.get_environment("OPAL_FILM"))
			var last: int = o.trees.size()-1
			var ids := O.span(s,donor,last)
			if lines and ids.size()>1:
				assert(ids.front()==n and ids.back()==last)
				var a: Vector2 = b.point(g,donor)
				var end: Vector2 = b.point(g,last)
				var angle: float = s.Honey.travel(s)
				var old: Array = o.grafts.duplicate()
				if not groups:
					var partial = s.simulation_copy()
					partial.fleet.orchard.book &= ~1
					assert(not O.spread(partial,donor,last))
					assert(not O.spread(s,n,last) and not O.spread(s,donor,last+1))
					t.pull(a,Vector2(790,100))
					assert(o.grafts==old)
				t.click(a,true,false)
				t.move_to(end)
				if not groups or (n==18): await t.capture("line%d"%n)
				assert(o.grafts==old)
				t.click(end,false,false)
				for i in ids: assert(o.grafts[i]==o.trees[donor])
				assert(not O.spread(s,donor,last) and angle==s.Honey.travel(s))
				groups += 1
				saved += ids.size()-1
				queued_grafts.append_array(ids.slice(1))
				if groups==1:
					continuity(s)
					var undo = s.simulation_copy()
					assert(O.undo(undo) and O.plant(undo,o.trees[last]))
					assert(undo.fleet.orchard.grafts[last]==-1)
					assert(O.spread(undo,donor,last)==1)
					b.notice = ""
					t.wait_for_drive(0.)
					await t.capture("line-set")
			elif n%6==0:
				var a: Vector2 = b.point(g,donor)
				var dest: Vector2 = b.point(g,n)
				assert(a.y>90 and a.y<660 and a.x<790)
				assert(not O.graft(s,n-7,n))
				t.click(a,true,false)
				assert(b.held==donor)
				t.move_to(dest)
				if n==6: await t.capture("pollen")
				t.click(dest,false,false)
			else:
				if n>6 and n%6==1: assert(not O.graft(s,n-2,n))
				t.pull(b.point(g,donor),b.point(g,n))
			assert(o.grafts[n]==o.trees[donor] and not O.graft(s,donor,n))
			assert(load>O.load_at(s) and O.progress(s)==u)
			crossed += 1
			if n==22:
				b.notice = ""
				await t.capture("grafted")
			if n==22: continuity(s)
		if refine and n in queued_grafts and O.active(s):
			var parent := O.donor(s)
			if parent>=0 and not O.ripe(s):
				var load := O.load_at(s)
				var angle: float = s.Honey.travel(s)
				assert(O.relief(n,o.grafts[n])==25)
				if not retuned:
					b.notice = ""
					await t.capture("refine")
				var cam := O.blooming(s)
				var u := O.progress(s)
				t.pull(b.point(g,parent),b.point(g,n))
				assert(O.blooming(s)==cam and O.progress(s)==u)
				assert(O.relief(n,o.grafts[n])==43 and O.donor(s)<0)
				assert(O.load_at(s)<load and angle==s.Honey.travel(s))
				retuned += 1
		if lines and not previewed and n>=2 and not O.fits(s) and not O.ripe(s) and O.donor(s)<0:
			var pair := O.missing_pair(s)
			if pair.x>=0:
				var book: int = o.book
				b.notice = ""
				await t.capture("discover")
				t.click(b.point(g,pair.x),true,false)
				t.move_to(b.point(g,pair.y))
				assert(b.held==pair.x and O.can_graft(s,pair.x,pair.y))
				await t.capture("cross")
				t.click(Vector2(790,100),false,false)
				assert(o.book==book)
				previewed = true
		if fast and O.ripe(s): await move_opal(t,b,s)
		if O.active(s) and O.weight(s,n)>=0:
			var expected := O.demand(s,n,o.trees[n])*(1.-O.relief(n,o.grafts[n])*.01)
			var dest := O.destination(s,n)
			if dest>=0 and dest<n: expected *= 1.-O.reduction(dest,O.weight(s,dest))*.01
			assert(is_equal_approx(O.load_at(s),expected*(.6 if O.weight(s,n)==O.climate(n) else .8)))
		var stage: bool = t.fieldwork and n%6==0 and O.active(s) and o.trees.size()==n+1 and O.progress(s)>=.45
		if O.fits(s) and (fast or stage or not O.active(s)):
			motion(t,t.decision)
			var id: int = o.trees.size()
			var k := O.climate(id) if fast else id%3
			var cash: float = s.brass
			var p: Vector2 = b.point(g,id)
			assert(b.hit(g,p)==id and p.x<755 and p.x>35,str([id,p]))
			if id==0:
				assert(not O.graft(s,0,1))
				t.pull(b.card(k).get_center(),b.point(g,1))
				assert(o.trees.is_empty() and s.brass==cash)
			t.pull(b.card(k).get_center(),p)
			assert(o.trees.size()==id+1,str([id,k,b.notice,s.brass]))
			assert(absf(s.brass+O.PRICE[k]-cash)<.01)
			if id>=6 and id%6==0 and not O.ready(s): assert(not O.graft(s,id-1,id))
			if not refunded and id==1 and fast:
				t.pull(b.UNDO.get_center(),b.UNDO.get_center())
				assert(absf(s.brass-cash)<.01 and o.trees.size()==1)
				refunded = true
				continue
			motion(t,.5)
			check(t)
			if id==0: await t.capture("one-tree")
			if not fast and id==3: await t.capture("one-at-a-time")
			if id==1:
				assert(not O.graft(s,0,1))
				# Assisted play may queue after the first crown has ripened.
				var ripe := O.count(s)==0 and O.progress(s)>=.6
				assert(O.send(s.simulation_copy(),0,1)==ripe)
				if fast: await t.capture("first-growing")
			if not fast and id==22: continuity(s)
		else: motion(t,1.)
	assert(O.count(s)==72 and not O.plant(s,0))
	if guided:
		print("Guided | pulls ",pulls," | planted ",planted," | deliveries ",deliveries," | grafts ",crossed)
		if planting_only:
			assert(deliveries==0 and crossed==0)
		else:
			print("Guide details | lines ",groups," saved ",saved," discoveries ",discoveries," paired ",blooms," returns ",returns," elapsed ",t.elapsed-start)
			if presses:
				print("Presses ",enabled," | orders ",orders.size()," | delivered ",delivered.size()," | automatic ",auto_sent.size())
				assert(orders==delivered and enabled.size()==3)
				assert(not o.has("reserved") and not o.has("delivery") and not o.has("passed"))
				if yarn:
					print("Prepared yarn ",finishes," | ",o.silk," | ",t.elapsed-start)
					if selective:
						assert(compared.size()==16 and auto_sent.size()==8 and orders.size()==25)
						assert(absf(t.elapsed-start-1446.)<2. and t.gaps.all(func(gap): return gap[0]<=29.))
						print("PASS: Selective polish ",compared.size()," comparisons")
					assert(finishes==12 and not O.prepare(s,5,0,70))
					assert(t.gaps.all(func(gap): return gap[0]<=45.) and t.elapsed-t.released<=45.)
					for i in 6:
						var pair := O.dyes(s,i)
						assert(pair.x in [0,1] and pair.y==2)
				elif hand_cut:
					assert(orders.size()==32 and auto_sent.size()==1)
					assert(absf(t.elapsed-start-1422.)<3. and t.gaps.all(func(gap): return gap[0]<35.))
				else:
					assert(orders.size()==9 and auto_sent.size()==24)
					assert(absf(t.elapsed-start-1513.)<3. and t.gaps.all(func(gap): return gap[0]<53.))
				print("PASS: Orchard presses ",orders.size()," polished, ",auto_sent.size()," automatic")
			elif singles:
				assert(planted==72 and pulls==29 and deliveries==52 and returns==17 and crossed==72)
				assert(t.gaps.all(func(gap): return gap[0]<23.))
			else:
				print("Held fruit ",holds.size())
				assert(planted==72 and O.varieties(s)==9 and discoveries==4)
				assert(pulls==27 and groups==11 and saved==44 and crossed==44)
				assert(holds.size()==4 and blooms==38 and deliveries==54 and returns==15)
				assert(t.gaps.all(func(gap): return gap[0]<30.) and t.elapsed-t.released<30.)
				assert(absf(t.elapsed-start-1547.25)<2.)
	elif fast:
		assert(deliveries>=50 and choices>=30 and inspected_match)
		if lines:
			print("Graft lines ",groups," | gestures saved ",saved-retuned," | refinements ",retuned)
			assert(groups==20 and saved==40 and deliveries+returns==69)
			if prefer_pairs and refine:
				assert(deliveries==55 and returns==14 and blooms==32)
				assert(t.gaps.all(func(gap): return gap[0]<24.))
				assert(absf(t.elapsed-start-1585.45)<10.)
			elif not prefer_pairs:
				assert(deliveries==52 and returns==17 and blooms==(25 if refine else 26))
				assert(absf(t.elapsed-start-(1648.45 if refine else 1658.45))<10.)
			assert(retuned==(19 if refine else 0))
			assert(t.gaps.all(func(gap): return gap[0]<40.))
			print("Paired opals ",blooms," | time ",t.elapsed-start)
		else: assert(matched>=8 and first_max<20. and early_grafts>=45)
	else: assert(deliveries==0)
	var excess := maxf(0.,t.elapsed-t.released-15.)
	for gap in t.gaps: excess += maxf(0.,gap[0]-15.)
	print("First row gap ",first_max," | early grafts ",early_grafts)
	print("Return opals ",returns," | two-way choices ",forks," | excess beyond 15s ",excess)
	if fast and not lines and (t.hands_on or "--return-opals" in OS.get_cmdline_user_args()):
		assert(returns>=15 and forks>=20 and excess<65.)
	print("Opals ",deliveries," | matches ",matched," | choices ",choices)
	# Even a player who skips every graft can complete the book
	# using just the final row, with the motor disconnected.
	var late = s.simulation_copy()
	late.couplings[4] = 0
	late.fleet.orchard.book = 0
	late.fleet.orchard.grafts.fill(-1)
	for i in 9:
		var pair := O.missing_pair(late)
		assert(O.varieties(late)==i and O.can_graft(late,pair.x,pair.y))
		assert(O.graft(late,pair.x,pair.y))
		assert(not O.can_graft(late,pair.x,pair.y))
	assert(O.missing_pair(late)==Vector2i(-1,-1))
	assert(O.varieties(late)==9 and O.capacity(late)==5)
	assert(not O.active(late) and O.count(late)==72)
	if not guided: assert(crossed+saved==((71 if walkway else 60) if fast or t.fieldwork else 0))
	assert(not O.graft(s,65,66) and not O.graft(s,71,71))
	check(t)
	if fast:
		if lines: assert(previewed)
		for i in range(66,72):
			for j in range(66,72):
				if i!=j and not o.book & (1<<(o.trees[j]*3+o.trees[i])):
					t.pull(b.point(g,i),b.point(g,j))
		assert(O.varieties(s)==9 and O.capacity(s)==5 and refunded)
	motion(t,1.)
	await t.capture("orchard")
	t.key(KEY_V)
	t.settle()
	assert(b.batches.size()>0)
	motion(t,.25)
	for batch in b.batches:
		assert(batch.visible and batch.multimesh.visible_instance_count==batch.parts.size())
		for part in batch.live: assert(not part.visible)
		if DisplayServer.get_name()=="headless": continue
		for j in batch.live.size():
			assert(batch.multimesh.get_instance_transform(j).is_equal_approx(batch.live[j].global_transform))
	await t.capture("grove")
	if t.output:
		var calls := RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME
		var faces := RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME
		var wide_calls := RenderingServer.get_rendering_info(calls)
		var wide_faces := RenderingServer.get_rendering_info(faces)
		b.ungroup()
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var individual := RenderingServer.get_rendering_info(calls)
		print("Orchard overview draws | individual ",individual," | grouped ",wide_calls," | primitives ",wide_faces)
		assert(wide_calls<individual and wide_faces==RenderingServer.get_rendering_info(faces))
		t.wait_for_drive(0.)
	t.key(KEY_V)
	t.settle()
	assert(not b.batches)
	t.key(KEY_ESCAPE)
	t.settle()
	print("PASS: Opal Orchard | %.2f seconds | %.2f cumulative | %d crosses"%[t.elapsed-start,t.crown+t.elapsed,crossed+saved])
	if yarn: await check_yarn(t)

func bay_time(s,treated: bool) -> float:
	var trial = s.simulation_copy()
	if not treated: trial.fleet.orchard.erase("silk")
	var elapsed := 0.
	for n in 6:
		var pair := O.dyes(trial,n)
		for k in 3:
			assert(trial.Weave.count(trial)==n)
			var quote: Vector4 = trial.Weave.sweep_preview(trial,k)
			assert(trial.Weave.sweep(trial,k))
			var load: float = trial.Weave.LOAD[k]*(.6 if pair.y==k else 1.)
			var turns: float = trial.Weave.TURNS[k]*(2./3. if pair.x==k else 1.)
			var total := 0.
			for j in 2:
				total += load*trial.Weave.gain(trial,n,j)
				var arc: float = trial.Weave.end(trial,j,k+1)-trial.Weave.end(trial,j,k)
				assert(is_equal_approx(arc,TAU*turns))
			assert(is_equal_approx(total*.76,trial.Weave.load_at(trial)))
			assert(is_equal_approx(quote.x,trial.Honey.forecast(trial,trial.Honey.gear(trial)).x))
			for tick in 1800:
				if not trial.Weave.active(trial): break
				trial.advance(.25)
				elapsed += .25
			assert(not trial.Weave.active(trial))
	assert(trial.Weave.count(trial)==6)
	return elapsed

func check_yarn(t):
	var s = t.game.state
	var b = t.map.loom
	t.key(KEY_W)
	t.settle()
	assert(b.inside and s.Weave.count(s)==0)
	var plain := bay_time(s,false)
	var treated := bay_time(s,true)
	assert(treated<plain*.85)
	assert(s.Weave.suggested_yarn(s) in [O.dyes(s,0).x,O.dyes(s,0).y])
	if "--compare-yarn" in OS.get_cmdline_user_args():
		for twist in 3:
			for wax in 3:
				if twist==wax: continue
				var alt = s.simulation_copy()
				for i in 6: alt.fleet.orchard.silk[i] = Vector2i(twist,wax)
				print("First bay | Twist ",s.Weave.YARN[twist]," | Wax ",s.Weave.YARN[wax]," | ",bay_time(alt,true))
	b.finish_request()
	b.compare(s,.5)
	b.finish_request()
	assert(b.links.times.size()==3 and b.links.best==1)
	for k in 3:
		var seconds: float = b.links.times[k]
		var plain_time: float = s.loom_link_seconds(k,true)
		assert(is_equal_approx(seconds+b.links.savings.get(k,0.),plain_time))
		print("Link ",k," ",seconds," vs ",plain_time," | hint ",b.links.best)
		var trial = s.simulation_copy()
		assert(trial.Weave.sweep(trial,k))
		trial.advance_offline(seconds-.05)
		assert(not trial.Weave.ready(trial))
		trial.advance(.1)
		assert(trial.Weave.ready(trial))
	await t.capture("prepared-loom")
	var pair := O.dyes(s,0)
	var eta: float = b.links.times[pair.y]
	var quote: Vector4 = s.Weave.sweep_preview(s,pair.y)
	t.click(b.card(pair.y).get_center(),true,false)
	t.move_to(b.point(t.game,0,0))
	await t.capture("first-ring")
	t.move_to(b.point(t.game,0,1))
	assert(b.caught==0)
	await t.capture("wax-sweep")
	t.click(b.point(t.game,0,1),false,false)
	assert(s.Weave.matching(s) and is_equal_approx(quote.x,s.Honey.load_at(s)))
	var loom = preload("res://tests/loom.gd").new()
	b.compare(s,.1)
	assert(b.links==null)
	loom.motion(t,eta*.5)
	loom.check(t)
	loom.continuity(s)
	await t.capture("tension")
	loom.motion(t,eta*.5+.1)
	assert(s.Weave.ready(s))
	await t.capture("link-ready")
	var load: float = s.Weave.load_at(s)
	t.pull(b.point(t.game,0,0),b.point(t.game,0,1))
	assert(s.fleet.weaving.joined==1 and not s.Weave.ready(s))
	assert(is_equal_approx(s.Weave.load_at(s),load*.78))
	loom.motion(t,.1)
	loom.check(t)
	await t.capture("linked")
	print("PASS: Orchard yarn | first bay ",plain," → ",treated," seconds")

func film(t,folder: String):
	var g = t.game
	var b = t.map.opal
	var original = g.state
	var elapsed: float = t.elapsed
	var focus: Vector3 = g.focus
	var pose := Vector3(g.yaw,g.pitch,g.zoom)
	DirAccess.make_dir_recursive_absolute(folder)
	g.state = original.simulation_copy()
	g.hud.hide()
	var costs := []
	for i in 240:
		motion(t,1./30.)
		var u := smoothstep(0.,239.,i)
		g.yaw = lerpf(-.35,.06,u)
		g.pitch = lerpf(.69,1.1,u)
		g.zoom = lerpf(12.,21.,u)
		g.focus = b.root.global_position+Vector3(26.,4.,-36.4)
		g.update_camera()
		await RenderingServer.frame_post_draw
		var image: Image = t.root.get_texture().get_image()
		assert(image.save_jpg(folder.path_join("%03d.jpg"%i),.96)==OK)
		costs.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	costs.sort()
	print("Orchard draws | median ",costs[120]," | p95 ",costs[228])
	g.state = original
	g.focus = focus
	g.yaw = pose.x
	g.pitch = pose.y
	g.zoom = pose.z
	t.elapsed = elapsed
	g.hud.show()
	g.update_camera()
	t.wait_for_drive(0.)
