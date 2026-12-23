extends RefCounted
const W = preload("res://irrigation.gd")
var train := preload("res://tests/silk.gd").new()

var keys := []

func check(t):
	var b = t.map.garden
	var s = t.game.state
	var last = t.map.lathe.fixed.back()
	for g in b.fixed:
		train.mesh(last,g,32,32)
		last = g
	for i in 3:
		var offset: float = b.cranks[i].rotation.y-b.fixed[3+2*i].rotation.y
		if keys.size()==i: keys.append(offset)
		assert(absf(angle_difference(keys[i],offset))<.00006,str([keys[i],offset]))
		var tip: Vector3 = b.cranks[i].to_global(Vector3.FORWARD*W.RADIUS+Vector3.UP*b.PIN)
		var head: Vector3 = b.heads[i].global_position+Vector3.UP*(b.PIN-b.RAIL)
		assert(absf(tip.distance_to(head)-W.ROD)<.00004)
		assert(b.rods[i].to_global(Vector3.BACK*W.ROD*.5).distance_to(tip)<.00004)
		assert(b.rods[i].to_global(Vector3.FORWARD*W.ROD*.5).distance_to(head)<.00004)
		var z: float = b.heads[i].position.z-2.7
		assert(z> -6.48 and z< -4.29)
		var w: Dictionary = s.fleet.water
		var wet := W.level(w,i,s.shafts[4])
		assert(wet>=-.00001 and (w.beds[i]==6 or wet<W.NEED[i][w.beds[i]]+.00001))
		for j in 6:
			var amount: float = b.beds[6*i+j].value
			if j<w.beds[i]: assert(amount==1.)
			if j>w.beds[i]: assert(amount==0.)

func overload(s):
	var a = s.simulation_copy()
	for i in 6:
		if a.fleet.mounts[i]: a.Rose.mount(a,i,0)
	var w: Dictionary = a.fleet.water
	for i in 5:
		W.route(a,0,0,1)
		a.advance_offline(360.)
		assert(w.beds[0]==i+1 and w.dest[0]==-1)
	for i in 3: assert(W.route(a,i,0,3))
	assert(W.load_at(a)==81.)
	a.advance(10.)
	assert(a.speed==0.)
	var at: float = a.shafts[4]
	var wet := W.level(w,0,at)
	a.advance_offline(600.)
	assert(W.level(w,0,a.shafts[4])==wet and a.shafts[4]==at)
	for i in 3: assert(W.route(a,i,0,1))
	a.advance(3.)
	assert(a.speed>0. and W.level(w,0,a.shafts[4])>wet)
	a.advance_offline(200.)
	assert(w.beds[0]==6 and W.load_at(a)==0.)

func offline(s):
	var a = s.simulation_copy()
	for i in 6:
		if not a.fleet.mounts[i]: a.Rose.mount(a,i,1)
	for i in 3: W.route(a,i,i,1)
	var b = a.simulation_copy()
	a.advance_offline(340.)
	for step in 1360: b.advance(.25)
	assert(a.fleet.water.beds==b.fleet.water.beds and W.total(a)>4)
	assert(is_equal_approx(a.brass,b.brass) and is_equal_approx(a.shafts[4],b.shafts[4]))
	for i in 3: assert(absf(W.level(a.fleet.water,i,a.shafts[4])-W.level(b.fleet.water,i,b.shafts[4]))<.00001)
	a.advance_offline(4000.)
	assert(W.total(a)==18 and W.load_at(a)==0. and not W.route(a,2,0,1))
	if OS.get_environment("NORTH_SAVE_TEST")=="1":
		assert(b.save_game()==OK)
		var saved = s.get_script().new()
		saved.restore(0.)
		assert(saved.fleet.water.beds==b.fleet.water.beds and saved.fleet.water.reserve==b.fleet.water.reserve)
		assert(absf(W.limit(saved)-W.limit(b))<.000001)
		saved.advance_offline(4000.)
		assert(W.total(saved)==18)

func tap(t,p: Vector2):
	t.wait_for_drive(t.decision)
	t.pull(p,p)

# Reproduce the original fixed-gear policy for campaign timing.
# Once only the final buds remain, look for a vented bed that can
# take an extra cylinder without reducing total water per minute.
func baseline_boost(s) -> Vector3:
	if not s.couplings[4] or W.total(s)<15 or W.total(s)>=18: return Vector3.ZERO
	var w: Dictionary = s.fleet.water
	var cylinders := 0
	for i in 3:
		if w.dest[i]>=0: cylinders += w.bores[i]
	var load: float = s.North.cam_load(s)
	var slot: int = s.couplings[4]
	var free: Vector2 = s.North.forecast(s,slot,0.)
	if free.x<=load: return Vector3.ZERO
	var current := cylinders*free.y*(1.-load/free.x)
	var best := current*1.05
	var choice := Vector3.ZERO
	for i in 3:
		var bed: int = w.dest[i]
		if bed<0 or not (w.vented & (1<<bed)): continue
		for n in range(w.bores[i]+1,4):
			var extra: int = n-w.bores[i]
			var next: float = load+W.cost(s,i)*extra/w.bores[i]
			var flow: float = (cylinders+extra)*free.y*(1.-next/free.x)
			if flow<=best: continue
			choice = Vector3(i,n,flow)
			best = flow
	return choice

var latched := 0
var rejected := 0

func try_latch(t,i: int,n: int):
	var s = t.game.state
	var b = t.map.garden
	var w: Dictionary = s.fleet.water
	var bed: int = w.dest[i]
	var bud: int = w.beds[bed]
	var normal := W.normal_bore(w,i)
	var point: Vector2 = b.lever(t.game,i)
	var quote := W.preview(s,i,n)
	var at: float = s.shafts[4]
	assert(absf(quote.z-W.suggest(s).z)<.001)
	var before := water(s)
	assert(not W.latch(s,i,n,bed,bud+1))
	# A different bed can discharge and start a higher-pressure bud.
	var changed = s.simulation_copy()
	var other: Dictionary = changed.fleet.water
	for j in 3:
		if j==bed or other.beds[j]==6: continue
		W.settle(changed)
		other.flow[j] = W.NEED[j][other.beds[j]]
		W.unfurl(changed)
		changed.North.govern(changed)
		if not W.improves(changed,i,n):
			assert(not W.latch(changed,i,n,bed,bud))
			rejected += 1
			break
	# Also check a player opening another pump while the offer is up.
	# The real route may never open two flowers in that order.
	if not rejected:
		for k in 3:
			if k==i or w.dest[k]<0 or w.bores[k]>=3: continue
			var boosted = s.simulation_copy()
			assert(W.route(boosted,k,w.dest[k],3))
			if not W.improves(boosted,i,n):
				assert(not W.latch(boosted,i,n,bed,bud))
				rejected += 1
				break
	if not latched:
		t.pull(point,point+Vector2.LEFT*57.)
		assert(w.bores[i]==normal)
	t.click(point,true,false)
	assert(b.held==b.LATCH+i)
	if not latched: await t.capture("latch")
	t.click(point,false,false)
	assert(w.bores[i]==n and W.temporary(w,i)==normal)
	assert(s.shafts[4]==at and absf(water(s)-before)<1e-7)
	var running: Vector2 = s.North.forecast(s,s.couplings[4])
	var cylinders := 0
	for k in 3:
		if w.dest[k]>=0: cylinders += w.bores[k]
	assert(quote.is_equal_approx(Vector3(s.North.cam_load(s),running.x,running.y*cylinders)),str([quote,running,cylinders]))
	if not latched:
		var copy = s.simulation_copy()
		if OS.get_environment("NORTH_SAVE_TEST")=="1":
			assert(s.save_game()==OK)
			copy = s.get_script().new()
			copy.restore(0.)
		assert(W.temporary(copy.fleet.water,i)==normal)
		var timed = copy.simulation_copy()
		for tick in 400: timed.advance(.25)
		copy.advance_offline(100.)
		assert(timed.fleet.water.beds==copy.fleet.water.beds and timed.fleet.water.bores==copy.fleet.water.bores)
		assert(absf(water(timed)-water(copy))<.0001)
		copy.advance_offline(900.)
		assert(copy.fleet.water.beds[bed]>bud and copy.fleet.water.bores[i]==normal)
		assert(not W.temporary(copy.fleet.water,i))
		t.pull(point,point)
		assert(w.bores[i]==normal and not W.temporary(w,i))
		t.pull(point,point)
		assert(w.bores[i]==n and W.temporary(w,i)==normal)
	latched += 1

func play(t):
	var s = t.game.state
	var b = t.map.garden
	var fast: bool = t.decision==1.
	var early: bool = t.hands_on or "--latch" in OS.get_cmdline_user_args()
	var tending := "--unattended-garden" not in OS.get_cmdline_user_args()
	var branches := 0
	var trade := "--trade-garden" in OS.get_cmdline_user_args()
	var shared := 0
	var kept := -1
	var start: float = t.elapsed
	assert(W.open(s) and not s.fleet.has("water"))
	t.visit(t.map.lathe.MAP.get_center())
	t.visit(b.LINK.get_center())
	assert(b.inside)
	train.clearance(t.game,b,t.map.lathe.fixed.back())
	# Both risers and branch pipes clear the cast pot rims. At full
	# extension the face of the moving piston stays short of its end stop.
	assert(b.RISER-.085>.81 and 1.87-b.RISER-.085>.81)
	assert(1.02-.133>.81)
	assert(W.ROD+W.RADIUS+2.7+.07<6.61-.06)
	await t.capture("dry")
	t.key(KEY_F1)
	await t.capture("garden-help")
	t.key(KEY_ESCAPE)
	t.pull(b.intake(t.game,0),b.receiver(t.game,1))
	assert(s.fleet.water.dest[0]==1)
	t.wait_for_drive(.57)
	var w: Dictionary = s.fleet.water
	var wet := W.level(w,1,s.shafts[4])
	assert(wet>0.)
	t.pull(b.intake(t.game,0),b.receiver(t.game,0))
	assert(w.flow[1]==wet and w.dest[0]==0)
	offline(s)
	overflow_checks(s)
	overload(s)
	for i in 6:
		if not s.fleet.mounts[i]: tap(t,b.dial(i).get_center())
		assert(s.fleet.mounts[i]==1)
	for i in [1,2]:
		t.wait_for_drive(t.decision)
		t.pull(b.intake(t.game,i),b.receiver(t.game,i))
	assert(w.dest==[0,1,2])
	var locked = s.simulation_copy()
	locked.couplings[4] = 0
	var at: float = locked.shafts[4]
	locked.advance_offline(500.)
	assert(locked.shafts[4]==at and locked.fleet.water.beds==w.beds)
	var prev := -1
	var returned := 0
	var vents := 0
	var last := start
	var longest := 0.
	var power := []
	for frame in 6000:
		check(t)
		if W.total(s)==18: break
		if tending:
			for j in 3:
				if not W.can_bleed(s,j): continue
				t.wait_for_drive(t.decision)
				if not W.can_bleed(s,j): continue
				var load := W.load_at(s)
				var angle: float = s.shafts[4]
				var wet_before := W.level(w,j,angle)
				var source: Vector2 = b.handle(t.game,j)
				var stop: Vector2 = b.stop(t.game,j)
				t.click(source,true,false)
				t.move_to(source.lerp(stop,.5))
				if vents==6: await t.capture("vent")
				t.move_to(stop)
				t.click(stop,false,false)
				assert(not W.can_bleed(s,j) and not W.bleed(s,j,w.beds[j]))
				assert(is_equal_approx(wet_before,W.level(w,j,angle)) and W.load_at(s)<load)
				vents += 1
				longest = maxf(longest,t.elapsed-last)
				last = t.elapsed
		if prev!=W.total(s):
			longest = maxf(longest,t.elapsed-last)
			last = t.elapsed
			prev = W.total(s)
			print("Conservatory ",w.beds," | ",t.elapsed-start)
			if prev==3: await t.capture("water")
			if prev==9: await t.capture("bloom")
			if fast and tending:
				for i in 3:
					if w.dest[i]<0: continue
					var size := 2 if W.HEAD[w.dest[i]][w.beds[w.dest[i]]]<=3 else 1
					if w.bores[i]!=size: tap(t,b.bore(i,size).get_center())
			if tending:
				for id in 18:
					if not W.captured(s,id): continue
					var best := -1
					var extra := 0.
					var deficit := 0.
					for j in 3:
						if w.beds[j]>=6 or j==id/6: continue
						var gap := W.room(s,j)
						var overflow := W.overflow(s,id,j)
						if overflow>extra:
							best = j
							extra = overflow
						elif extra==0. and gap>deficit:
							best = j
							deficit = gap
					if best<0: continue
					t.wait_for_drive(t.decision)
					if w.beds[best]==6: continue
					var src: Vector2 = b.cup(t.game,id)
					var split := W.overflow(s,id,best)>0.
					var dst: Vector2 = b.branch(t.game,best) if split else b.receiver(t.game,best)
					var paid := W.captured(s,id)
					var before := water(s)
					var delivered := minf(W.room(s,best),paid)+W.overflow(s,id,best)
					if trade and W.save_cup(s,id,best):
						kept = id
						print("Keep ",id," for ",best," spill ",paid-delivered)
						t.click(src,true,false)
						t.move_to(dst)
						await t.capture("keep")
						t.click(Vector2(48,130),false,false)
						assert(W.captured(s,id)==paid and is_equal_approx(water(s),before))
						continue
					assert(delivered<=paid+1.e-7)
					t.click(src,true,false)
					t.move_to(src.lerp(dst,.6))
					if returned==5: await t.capture("recover")
					t.move_to(dst)
					if split:
						if not branches: await t.capture("split")
						branches += 1
					t.click(dst,false,false)
					assert(absf(water(s)-before-delivered)<1.e-6)
					assert(not W.captured(s,id) and not W.transfer(s,id,best))
					returned += 1
		if fast and tending:
			var dial := W.power_dial(s)
			if dial>=0:
				assert(not power.has(dial) and w.beds[w.dest[dial]]==5)
				power.append(dial)
				var torque: float = s.stall_torque()
				if power.size()==1: await t.capture("garden-power")
				tap(t,b.dial(dial).get_center())
				assert(is_equal_approx(s.stall_torque(),torque+s.Rose.TORQUE))
				longest = maxf(longest,t.elapsed-last)
				last = t.elapsed
			var pair := W.spare(s)
			if early and pair.x>=0 and trade:
				t.wait_for_drive(t.decision)
				if pair==W.spare(s):
					var quote := W.tandem(s,pair.x,pair.y)
					var text: Array = t.game.survey.goal(s,9,-1)
					assert(W.NAMES[pair.y] in text[0])
					var idle = s.simulation_copy()
					idle.couplings[4] = 0
					assert(W.spare(idle).x<0 and W.tandem(idle,pair.x,pair.y)==Vector3.ZERO)
					await t.capture("spare%d"%shared)
					var p: Vector2 = b.intake(t.game,pair.x)
					var q: Vector2 = b.receiver(t.game,pair.y)
					t.click(p,true,false)
					t.move_to(q)
					await t.capture("tandem%d"%shared)
					t.click(q,false,false)
					assert(w.dest[pair.x]==pair.y and quote.is_equal_approx(W.preview(s,pair.x,w.bores[pair.x])))
					print("Tandem ",pair," ",quote," after ",t.elapsed-start)
					shared += 1
			var advice := W.suggest(s) if early else baseline_boost(s)
			if advice.z>0.:
				var i := int(advice.x)
				var n := int(advice.y)
				t.wait_for_drive(t.decision)
				if early:
					if W.suggest(s)==advice:
						await try_latch(t,i,n)
						longest = maxf(longest,t.elapsed-last)
						last = t.elapsed
				elif baseline_boost(s)==advice:
					await t.capture("pump-speed")
					var point: Vector2 = b.bore(i,n).get_center()
					t.pull(point,point)
					assert(w.bores[i]==n)
					print("Flow boost ",advice)
					longest = maxf(longest,t.elapsed-last)
					last = t.elapsed
		t.wait_for_drive(.5)
	assert(W.total(s)==18 and not is_finite(W.limit(s)) and W.load_at(s)==0.)
	if trade:
		assert(shared>=2 and kept>=0 and not W.captured(s,kept))
		assert(W.spare(s).x<0 and not W.save_cup(s,kept,2))
	if fast and tending: assert(power.size()==3)
	for dial in power: tap(t,b.dial(dial).get_center())
	if tending: assert(returned>=8 and vents>=8 and branches>0 and longest<50.)
	else: assert(not returned and not vents and not branches)
	if early:
		print("Temporary settings ",latched," | stale offers rejected ",rejected)
		assert(not w.has("backup") and latched>=6 and rejected>0)
		assert(t.gaps.all(func(gap): return gap[0]<28.) and t.elapsed-start<240.)
	print("Garden splits ",branches)
	print("Vents ",vents," | longest ",maxf(longest,t.elapsed-last))
	await t.capture("garden")
	t.key(KEY_V)
	t.settle()
	assert(b.side)
	await t.capture("greenhouse")
	if t.output: print("Garden | %d draw calls | %d primitives"%[RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	var fresh = s.simulation_copy()
	fresh.rewind()
	assert(not W.open(fresh) and not W.total(fresh))
	t.key(KEY_ESCAPE)
	t.settle()
	print("PASS: conservatory | %.2f seconds | %.2f cumulative | %d transfers"%[t.elapsed-start,t.crown+t.elapsed,returned])


func water(s) -> float:
	var w: Dictionary = s.fleet.water
	var amount := 0.
	for j in 3:
		amount += W.level(w,j,s.shafts[4])
		for i in w.beds[j]: amount += W.NEED[j][i]
	return amount


func overflow_checks(s):
	var copy = s.simulation_copy()
	var w: Dictionary = copy.fleet.water
	W.settle(copy)
	w.beds = [1,0,0]
	w.reserve = 1
	w.flow = [0.,15.,16.]
	assert(W.captured(copy,0)>3. and W.overflow(copy,0,1)==2.)
	assert(not W.transfer(copy,0,0,true))
	var angle: float = copy.shafts[4]
	var before := water(copy)
	assert(W.transfer(copy,0,1,true))
	assert(w.beds==[1,1,1] and is_equal_approx(water(copy)-before,3.))
	assert(copy.shafts[4]==angle and not W.transfer(copy,0,2))
