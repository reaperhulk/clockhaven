extends RefCounted
const W = preload("res://weaving.gd")
var gauge = preload("res://tests/ember.gd").new()

func check(t):
	var s = t.game.state
	var b = t.map.loom
	assert(t.map.dial.units.size()*2==b.inlets.size())
	for dial in t.map.dial.units:
		assert(dial.carrier.rotation.y==0. and dial.sun.rotation.y==0. and dial.ring.rotation.y==0.)
	for i in b.inlets.size():
		var j: int = i%2
		var last: int = i*6+5
		var drive = t.map.opal.wheels[last].gear
		var prev = b.inlets[i]
		gauge.mesh(drive,prev,s.Orchard.TEETH[t.map.opal.layout[last]],32)
		var teeth := 32
		for n in range(i/2*6,i/2*6+6):
			var unit: Dictionary = b.stations[n*2+j]
			gauge.mesh(prev,unit.gear,teeth,W.teeth(n,j))
			teeth = W.teeth(n,j)
			prev = unit.gear
			var u := 3. if n<W.count(s) else (W.progress(s,j) if n==W.count(s) else 0.)
			assert(unit.bar.position.distance_to(unit.start+unit.path*u/3.)<.00001)
			if u>0: assert(unit.cloth.material_override.get_shader_parameter("linked")==bool(s.fleet.weaving.joined & (1<<n)))
			if u>0: assert(is_equal_approx(unit.cloth.material_override.get_shader_parameter("woven"),u))
			var other = b.stations[n*2+1-j]
			assert(unit.bar.position.distance_to(other.bar.position)>.15)
			if n<W.count(s): assert(unit.seated)
			if n>W.count(s): assert(not unit.cloth.visible)

func motion(t,dt: float):
	var s = t.game.state
	var b = t.map.loom
	var n := W.count(s)
	var start: float = s.Honey.travel(s)
	var gears := []
	var spools := []
	var driven := []
	for j in 2:
		var unit = b.stations[n*2+j]
		gears.append(unit.gear.rotation.y)
		spools.append(unit.spin.rotation.y)
		driven.append(W.running(s,j))
	t.wait_for_drive(dt)
	if t.game.flight and t.game.flight.is_running(): t.settle()
	for j in 2:
		var unit = b.stations[n*2+j]
		var delta: float = (s.Honey.travel(s)-start)*W.gain(s,n,j)*(1. if n%2 else -1.)
		assert(absf(angle_difference(gears[j]+delta,unit.gear.rotation.y))<.0001)
		if not driven[j]:
			assert(absf(angle_difference(spools[j],unit.spin.rotation.y))<.0001)
		elif W.count(s)==n and W.running(s,j):
			assert(absf(angle_difference(spools[j]+delta,unit.spin.rotation.y))<.0001)

func continuity(s):
	var a = s.simulation_copy()
	if OS.get_environment("NORTH_SAVE_TEST")=="1":
		assert(s.save_game()==OK)
		a = s.get_script().new()
		a.restore(0.)
		for field in ["done","cuts","park","joined","stitches","threads"]:
			assert(a.fleet.weaving[field]==s.fleet.weaving[field])
		for field in ["inlays","relief","premiums","edges","brocades","auto_inlay","paired"]:
			assert(a.fleet.weaving.get(field)==s.fleet.weaving.get(field))
		for j in 2: assert(absf(W.angle(s,j)-W.angle(a,j))<.000001)
	var idle = a.simulation_copy()
	var old := [W.angle(idle,0),W.angle(idle,1)]
	idle.couplings[4] = 0
	idle.advance_offline(600.)
	assert(idle.fleet.weaving.get("inlays")==s.fleet.weaving.get("inlays"))
	for j in 2: assert(absf(old[j]-W.angle(idle,j))<.000001)
	var b = s.simulation_copy()
	a.advance_offline(600.)
	for i in 600: b.advance(1.)
	assert(not W.active(a) and a.fleet.weaving.done==b.fleet.weaving.done)
	assert(a.fleet.weaving.cuts==b.fleet.weaving.cuts)
	assert(a.fleet.weaving.get("inlays")==b.fleet.weaving.get("inlays"))
	assert(absf(a.Honey.travel(a)-b.Honey.travel(b))<.0001)
	assert(is_equal_approx(a.brass,b.brass))
	a.rewind()
	assert(not W.open(a) and not W.count(a))

func check_feeder(s):
	var delayed = s.simulation_copy()
	var n := W.count(s)
	var starting := W.reward(s)
	for i in 600:
		if minf(W.progress(delayed,0),W.progress(delayed,1))>=2.5: break
		delayed.advance(.25)
	assert(W.reward(delayed)==starting and W.join(delayed,0))
	assert(delayed.fleet.weaving.inlays[n]==W.spool(delayed,1))
	delayed.advance_offline(600.)
	assert(delayed.fleet.weaving.premiums==s.fleet.weaving.premiums+3)
	var parked = s.simulation_copy()
	for i in 600:
		if W.ready(parked): break
		parked.advance(.25)
	assert(W.join(parked,0) and W.brake(parked,1))
	var angle := W.angle(parked,1)
	parked.advance(5.)
	assert(W.angle(parked,1)==angle and not parked.fleet.weaving.inlays.has(n))
	parked.advance_offline(600.)
	assert(parked.fleet.weaving.inlays[n]==W.spool(s,1))

func check_forecast(s,j: int,p: Vector4):
	var actual: Vector3 = s.Honey.forecast(s,s.Honey.gear(s))
	var expected := Vector4(actual.x,actual.y,actual.z*W.gain(s,W.count(s),j),s.Honey.gear(s))
	assert(p.is_equal_approx(expected),str([W.count(s),j,p,expected]))

# Cross-check predictions against real clutch engagement with both
# governor modes and every pair of colours, without changing the route.
func forecasts(s):
	var checked := 0
	var stalled := 0
	for gear in 4:
		for j in 2:
			for dye in 3:
				for other in [-1,0,1,2]:
					var test = s.simulation_copy()
					test.fleet.hive.shift = gear==3
					if gear<3: test.Honey.shift(test,gear)
					if other>=0: assert(W.thread(test,1-j,other))
					var before := W.load_at(test)
					var p := W.preview(test,j,dye)
					assert(W.load_at(test)==before and W.spool(test,j).is_empty())
					assert(W.thread(test,j,dye))
					check_forecast(test,j,p)
					if p.z==0.: stalled += 1
					checked += 1
	var paired := 0
	for gear in 4:
		for k in 3:
			var test = s.simulation_copy()
			test.fleet.hive.shift = gear==3
			if gear<3: test.Honey.shift(test,gear)
			var before: float = test.brass
			var f := W.sweep_preview(test,k)
			var seconds: float = test.loom_link_seconds(k)
			assert(is_finite(seconds)==(f.z>0.))
			assert(W.sweep(test,k)==(f.z>0.))
			if f.z>0.:
				assert(W.matching(test) and not W.sweep(test,k))
				check_forecast(test,0,f)
				assert(is_equal_approx(before-test.brass,2*W.PRICE[k]))
				assert(test.loom_link_seconds((k+1)%3)==INF)
				test.advance_offline(seconds-.05)
				assert(not W.ready(test))
				test.advance(.1)
				assert(W.ready(test))
				paired += 1
			else: assert(test.brass==before and not W.active(test))
	assert(paired>0)
	var off = s.simulation_copy()
	off.couplings[4] = 0
	assert(not W.sweep(off,0) and off.loom_link_seconds(0)==INF)
	var stop := W.preview(off,0,0)
	assert(stop.y==0. and stop.z==0. and W.thread(off,0,0))
	assert(W.rpm(off,0)==0. and stalled>0 and checked==96)
	off.advance_offline(60.)
	assert(W.angle(off,0)==0.)
	print("Starloom forecasts ",checked," | stalls ",stalled," | sweeps ",paired," | blocked ",12-paired)

# Miss the third inlay while watching the cloth finish. On cloth two,
# let the motor pass the seam with the offcut still in the player's hand.
func mend(t,n: int):
	var s = t.game.state
	var b = t.map.loom
	var w: Dictionary = s.fleet.weaving
	var dye: int = W.spool(s,1)[2]
	var crossing := n==1
	assert(W.inlay_progress(s,2)==1.)
	assert(W.missing(s)<0 and not W.mend(s,n,dye))
	if crossing:
		t.click(b.point(t.game,n,1),true,false)
		t.move_to(b.eye(t.game,n))
		assert(b.offcut==2)
	var start: float = t.elapsed
	while W.count(s)==n:
		assert(t.elapsed-start<30.)
		motion(t,.25)
	print("Last inlay window ",n," | ",t.elapsed-start)
	var target: Vector2 = b.seal_point(t.game,n+1)
	var prior := W.reward(s)
	var cash: float = s.brass
	var phase: float = s.Honey.travel(s)
	assert(not W.card_available(s) and W.missing(s)==dye)
	assert(not W.mend(s,n-1,dye) and not W.mend(s,n,3))
	assert("rosette" in t.game.survey.goal(s,22,-1)[0])
	if crossing:
		await t.capture("across-seam")
		t.click(target,false,false)
	else:
		continuity(s)
		var duplicate = s.simulation_copy()
		duplicate.fleet.weaving.inlays[n][1] = w.inlays[n][0]
		assert(W.missing(duplicate)<0)
		var skip = s.simulation_copy()
		assert(W.thread(skip,0,0) and not W.mend(skip,n,dye) and W.missing(skip)<0)
		await t.capture("unfinished%d"%n)
		var origin: Vector2 = b.card(dye).get_center()
		t.pull(b.card((dye+1)%3).get_center(),target)
		t.pull(origin,Vector2(710,120))
		assert(s.brass==cash and W.missing(s)==dye)
		t.click(origin,true,false)
		t.move_to(target)
		await t.capture("repair%d"%n)
		t.click(target,false,false)
	assert(s.brass==cash and W.reward(s)==prior and s.Honey.travel(s)==phase)
	assert(W.card_available(s) and W.missing(s)<0 and not W.mend(s,n,dye))
	assert(W.pattern_source(s)==n and W.pattern(s)==w.threads[n*2+1])
	t.wait_for_drive(0.)
	for j in 2: assert(b.stations[n*2+j].cloth.material_override.get_shader_parameter("tricolour"))
	await t.capture("repaired%d"%n)
	continuity(s)

func play(t):
	var start: float = t.elapsed
	var g = t.game
	var s = g.state
	var b = t.map.loom
	var fast: bool = t.decision==1.
	var decorating: bool = fast or t.fieldwork
	if fast: t.key(KEY_W)
	else:
		t.key(KEY_O)
		t.settle()
		t.visit(b.LINK.get_center())
	t.settle()
	assert(b.inside and W.open(s))
	var w: Dictionary = s.fleet.weaving
	check(t)
	await t.capture("loom")
	if "--check-drives" in OS.get_cmdline_user_args(): forecasts(s)
	var poor = s.simulation_copy()
	poor.brass = 0.
	assert(not W.thread(poor,0,0) and not W.brake(s,0))
	poor.brass = W.PRICE[0]*2-1
	assert(poor.loom_link_seconds(0)==INF)
	assert(not W.sweep(poor,0) and not W.spool(poor,0) and not W.spool(poor,1))
	var sweeping := "--sweep" in OS.get_cmdline_user_args()
	var sweeps := 0
	var linked := 0
	var copies := 0
	var cards := "--pattern-card" in OS.get_cmdline_user_args()
	var auto_inlay := cards and "--auto-inlays" in OS.get_cmdline_user_args()
	var loaded := 0
	var stitched := 0
	var inlaid := 0
	var refunded := false
	var braked := false
	# The focused manual run earns the same pattern two tapestries early.
	var earn_at := 9 if cards and "--bank-card" in OS.get_cmdline_user_args() else 11
	var first_card := cards and "--first-card" in OS.get_cmdline_user_args()
	var repairs := "--mend" in OS.get_cmdline_user_args()
	var mended := 0
	if first_card: earn_at = 0
	var test_early := cards and not first_card and "--check-drives" in OS.get_cmdline_user_args()
	var early := false
	for tick in 18000:
		var n := W.count(s)
		if n==36: break
		if decorating and W.ready(s):
			var load := W.load_at(s)
			var arc := W.angle(s,0)
			if n==4: await t.capture("link")
			var source := 0
			if n>=6:
				var light: bool = t.hands_on or "--light" in OS.get_cmdline_user_args()
				if "--mixed" in OS.get_cmdline_user_args(): light = n%2==0
				if light!=(W.teeth(n,0)==28): source = 1
			var kind := W.style(n,source)
			var trade := W.reward(s)
			assert(not W.join(s,-1) and not W.join(s,2))
			var a: Vector2 = b.point(g,n,source)
			var dest: Vector2 = b.point(g,n,1-source)
			if first_card and n==0:
				var late = s.simulation_copy()
				late.advance_offline(90.)
				assert(not W.active(late) and W.ready(late))
				assert(W.join(late,0) and W.inlay_slot(late)==0 and not W.active(late))
			if n==6:
				b.notice = ""
				await t.capture("trim-choice")
				t.pull(a,Vector2(700,125))
				assert(W.ready(s) and W.reward(s)==trade)
			t.click(a,true,false)
			t.move_to(dest)
			if n==6 or n==7: await t.capture("trim-"+str(n))
			t.click(dest,false,false)
			assert(not W.ready(s) and is_equal_approx(W.load_at(s),load*(.66 if kind==W.LIGHT else .78)))
			assert(W.edge(s,n)==kind)
			assert(is_equal_approx(W.reward(s),trade+(.35 if kind==W.BROCADE else 0.)))
			assert(W.angle(s,0)==arc and not W.join(s,1-source))
			if n==6 or n==7: continuity(s)
			linked += 1
		var pass_id := W.shuttle(s)
		if decorating and pass_id>=0:
			var old := W.load_at(s)
			var angle := W.angle(s,1)
			if n==9 and not pass_id: await t.capture("shuttle")
			if n==11 and pass_id==1: await t.capture("trim-woven")
			t.pull(b.post(g,n,pass_id),b.post(g,n,1-pass_id))
			assert(W.load_at(s)<old and W.angle(s,1)==angle and not W.stitch(s,pass_id))
			if n==15 and pass_id==0 and OS.get_environment("LOOM_FILM"):
				await film(t,OS.get_environment("LOOM_FILM"))
			stitched += 1
			if n==11 and pass_id: continuity(s)
			if auto_inlay and n>=12:
				assert(w.inlays[n].size()==pass_id+1 and W.inlay_slot(s)==-1)
				if n==12:
					continuity(s)
					await t.capture("punch%d"%pass_id)
		# Start the third offcut while the eye is still closed. A drop is
		# judged on the current tapestry when the pointer is released.
		if test_early and n==earn_at and not early and minf(W.progress(s,0),W.progress(s,1))>=2.32:
			assert(W.inlay_slot(s)==-1 and W.embroidery(s)==2)
			t.click(b.card(W.spool(s,1)[2]).get_center(),true,false)
			early = true
		var slot := W.inlay_slot(s)
		if repairs and slot==2 and n in [0,1,5]:
			await mend(t,n)
			mended += 1
			continue
		if decorating and slot>=0:
			var target: Vector2 = b.eye(g,n)
			assert(Rect2(38,135,712,538).has_point(target) and b.hit(g,target)<0,str([n,target]))
			var cash: float = s.brass
			var old_load := W.load_at(s)
			var old_angle := W.angle(s,1)
			var old_trade := W.reward(s)
			var match_yarn: int = W.spool(s,1)[slot]
			var contrast := (slot==1 and not (cards and n==earn_at) and not first_card) or (cards and n>=12)
			var dye := (match_yarn+1)%3 if contrast else match_yarn
			if cards and n==earn_at and slot==2: await t.capture("punch")
			assert(not W.inlay(s,slot,3))
			if n==9 and slot==2:
				if not cards: assert(W.suggested_inlay(s,slot)!=match_yarn)
				await t.capture("inlay")
			if first_card and n<12:
				assert(W.suggested_inlay(s,slot)==match_yarn)
				var upper: Vector2 = b.point(g,n,1)
				if n==0 and not slot:
					var waiting = s.simulation_copy()
					waiting.advance_offline(90.)
					assert(not W.active(waiting) and W.inlay_slot(waiting)==0)
					var phase := W.angle(waiting,1)
					assert(W.inlay(waiting,0,dye) and not W.inlay(waiting,0,dye))
					assert(W.angle(waiting,1)==phase and not W.active(waiting))
					t.pull(upper,Vector2(720,110))
					assert(W.inlay_slot(s)==slot and W.reward(s)==old_trade)
				b.notice = ""
				if n==0: await t.capture("offcut-hint%d"%slot)
				t.click(upper,true,false)
				t.move_to(target)
				assert(b.held==1 and b.offcut==slot and W.reward(s)==old_trade)
				if n==0: await t.capture("offcut-pull%d"%slot)
				t.click(target,false,false)
			elif cards and n==earn_at and slot in [1,2]:
				assert(b.card_result(s,w.inlays[n][0])=="No card")
				assert(b.card_result(s,dye)==("New card" if slot==2 else "2/3 colours"))
				if not (early and slot==2): t.click(b.card(dye).get_center(),true,false)
				t.move_to(target)
				assert(b.held==10+dye and W.reward(s)==old_trade and s.brass==cash)
				await t.capture("offcut%d"%slot)
				t.click(target,false,false)
			else:
				if n==0 and slot==0: await t.capture("first-inlay")
				t.pull(b.card(dye).get_center(),target)
			assert(s.brass==cash)
			assert(w.inlays[n].size()==slot+1 and w.inlays[n][slot]==dye)
			assert(not W.inlay(s,slot,dye) and W.angle(s,1)==old_angle)
			if contrast:
				assert(is_equal_approx(W.load_at(s),old_load*((100.-18.*(slot+1))/(100.-18.*slot) if cards and n>=12 else .94)) and W.reward(s)==old_trade)
			else:
				assert(is_equal_approx(W.reward(s),old_trade+W.PREMIUM) and W.load_at(s)==old_load)
			if cards and n==earn_at and slot==2:
				t.wait_for_drive(0.)
				assert(W.tricolour(w.inlays[n]) and not W.card_available(s))
				await t.capture("rosette")
			if n==9 and slot==2:
				t.wait_for_drive(0.)
				await t.capture("inlaid")
				continuity(s)
			if repairs and n==0 and slot==1:
				assert(W.inlay_progress(s,2)<1.)
				var parked = s.simulation_copy()
				parked.couplings[4] = 0
				var mark := W.inlay_progress(parked,2)
				parked.advance_offline(600.)
				assert(W.inlay_progress(parked,2)==mark)
				await t.capture("missing-colour")
			inlaid += 1
		if cards and n>earn_at and n<12 and not W.spool(s,0) and not W.spool(s,1):
			assert(W.pattern(s)==w.inlays[n-1 if first_card else earn_at] and W.card_available(s))
			assert(not W.feed_card(s,0,true) and not W.automatic(s))
			if n==1:
				assert("card" in g.survey.goal(s,22,-1)[0])
				var prior: float = s.brass
				t.pull(b.CARD.get_center(),b.eye(g,n))
				assert(s.brass==prior and W.card_available(s))
			if not first_card or n==1: await t.capture("banked%d"%n)
		if cards and (n>=12 or first_card and n>=1) and not W.spool(s,0) and not W.spool(s,1):
			assert(W.card_available(s))
			var j := 0 if auto_inlay else n%2
			var card: Vector2 = b.CARD.get_center()
			var source := W.pattern_source(s)
			var physical := first_card and source/6==n/6
			if physical:
				card = b.eye(g,source)
				assert(Rect2(32,120,737,514).has_point(card))
			var cash: float = s.brass
			var pattern := W.pattern(s)
			var expected := pattern.duplicate()
			if j: expected.reverse()
			if n==12:
				assert("card" in g.survey.goal(s,22,-1)[0])
				b.notice = ""
				await t.capture("pattern")
				var locked = s.simulation_copy()
				locked.brass = W.CARD_PRICE-1
				assert(not W.feed_card(locked,j) and not W.active(locked))
				locked.brass = cash
				locked.fleet.hive.shift = false
				locked.governor = false
				locked.couplings[4] = 2
				locked.Honey.shift(locked,2)
				assert(W.card_preview(locked,1).z==0. and not W.feed_card(locked,1))
				assert(locked.brass==cash and not W.spool(locked,1) and not W.spool(locked,0))
				locked.couplings[4] = 0
				assert(not W.feed_card(locked,j) and not W.active(locked))
				t.pull(card,Vector2(710,120))
				assert(s.brass==cash and not W.active(s))
			motion(t,t.decision)
			cash = s.brass
			var punch := auto_inlay and n>=W.AUTO_AT
			var dest: Vector2 = b.eye(g,n) if punch else b.point(g,n,j)
			var preview := W.card_preview(s,j)
			t.click(card,true,false)
			assert(b.pickup==(source if physical else -1))
			t.move_to(dest)
			if n in [1,12,13]: await t.capture("pattern%d"%n)
			assert(s.brass==cash and b.held==52)
			t.click(dest,false,false)
			assert(is_equal_approx(cash-s.brass,W.CARD_PRICE) and W.matching(s))
			assert(W.spool(s,0)==expected and W.spool(s,1)==expected)
			assert(W.automatic(s)==punch)
			assert(is_equal_approx(W.end(s,0,3),TAU*11.9*(1.+.05*(n/6))*.5))
			assert(W.pattern(s)==pattern and not W.feed_card(s,j))
			check_forecast(s,j,preview)
			if n==12 and auto_inlay: check_feeder(s)
			if n in [1,12,13]:
				continuity(s)
				t.wait_for_drive(0.)
				await t.capture("paired%d"%n)
				var undo = s.simulation_copy()
				assert(W.refund(undo,0) and W.spool(undo,1)==expected and not W.automatic(undo))
				if n==1:
					refunded = true
					var spent = s.simulation_copy()
					spent.advance_offline(600.)
					assert(W.count(spent)==2 and not W.card_available(spent))
					assert(W.copy_at(spent)==W.copy_at(s))
			loaded += 1
			motion(t,.1)
			continue
		var fed := false
		for j in 2:
			if not W.fits(s,j): continue
			if not fast and W.running(s,j): continue
			motion(t,t.decision)
			assert(W.count(s)==n)
			var before: float = s.brass
			var pos: Vector2 = b.point(g,n,j)
			# Keep the tree driving the idler and the outer speed plate in frame.
			var source: Vector2 = t.map.opal.point(g,(n/6*2+j)*6+5)
			assert(source.x>60 and pos.x+68<781 and b.hit(g,pos)==j,str([n,j,source,pos]))
			var order := W.spool(s,j)
			var size := order.size()
			if fast and n==2 and j==0 and size==0:
				var locked = s.simulation_copy()
				locked.fleet.orchard.book = 255
				assert(W.capacity(locked)==2 and not W.copy_order(locked,0))
				if W.copy_at(s)==2:
					assert(W.capacity(s)==3)
					await t.capture("orchard-copy")
			if sweeping and j==0 and n%3==0 and not size and not W.spool(s,1):
				var dye := (n/3)%3
				var f := W.sweep_preview(s,dye)
				var first_side := (n/3)%2
				var a: Vector2 = b.point(g,n,first_side)
				var dest: Vector2 = b.point(g,n,1-first_side)
				if n==0:
					assert(W.suggested_yarn(s)==dye)
					t.click(b.card(dye).get_center(),true,false)
					t.move_to(a)
					t.move_to(dest)
					t.click(Vector2(700,125),false,false)
					assert(s.brass==before and not W.active(s))
					t.click(b.card(dye).get_center(),true,false)
					t.move_to(dest)
					t.move_to(a)
					t.move_to(b.eye(g,n))
					t.click(b.eye(g,n),false,false)
					assert(s.brass==before and not W.active(s))
				t.click(b.card(dye).get_center(),true,false)
				t.move_to(a)
				assert(b.caught==first_side)
				if n==0: await t.capture("catch-yarn")
				t.move_to(dest)
				if n in [0,3]: await t.capture("sweep%d"%n)
				assert(s.brass==before and not W.active(s))
				t.click(dest,false,false)
				assert(W.matching(s) and is_equal_approx(before-s.brass,2*W.PRICE[dye]))
				check_forecast(s,0,f)
				sweeps += 1
				if n==3:
					var queue = s.simulation_copy()
					assert(W.sweep(queue,2) and W.refund(queue,1) and not W.can_sweep(queue,0))
					assert(W.refund(queue,0) and is_equal_approx(queue.brass,s.brass))
			elif fast and n>=W.copy_at(s) and n%3 and size==0:
				var copy := W.preview(s,j,w.threads[(n-1)*2+j][0])
				t.click(b.strip(j).get_center(),true,false)
				t.move_to(pos)
				if n==7 and j==1: await t.capture("copy-drive")
				t.click(pos,false,false)
				check_forecast(s,j,copy)
				assert(order==w.threads[(n-1)*2+j] and order.size()==3)
				assert(absf(s.brass+18000000-before)<.01)
				copies += 1
			else:
				var dye: int = (size+(n/3 if fast else j))%3
				var forecast := W.preview(s,j,dye) if size==w.cuts[j] else Vector4.ZERO
				t.click(b.card(dye).get_center(),true,false)
				t.move_to(pos)
				if n==0 and j==1 and size==0: await t.capture("forecast")
				t.click(pos,false,false)
				if forecast!=Vector4.ZERO: check_forecast(s,j,forecast)
				assert(order.size()==size+1 and order.back()==dye,str([n,j,dye,b.notice]))
				assert(absf(s.brass+W.PRICE[dye]-before)<.01)
				assert(not W.thread(s,j,dye))
				if fast and not refunded and size>w.cuts[j]:
					t.pull(b.undo(j).get_center(),b.undo(j).get_center())
					assert(order.size()==size and absf(s.brass-before)<.01)
					refunded = true
			motion(t,.1)
			if fast and not braked and W.matching(s):
				t.pull(pos,pos)
				assert(w.park==j and W.rpm(s,j)==0. and W.rpm(s,1-j)>0.)
				var arc := W.angle(s,j)
				var other := W.angle(s,1-j)
				motion(t,3.)
				await t.capture("braked")
				assert(W.angle(s,j)==arc and W.angle(s,1-j)>other)
				continuity(s)
				t.pull(pos,pos)
				assert(w.park<0 and W.matching(s))
				assert(is_equal_approx(W.rpm(s,0)*W.teeth(n,0),W.rpm(s,1)*W.teeth(n,1)))
				braked = true
			if n==7 and j==1 and size==0: continuity(s)
			if n==35 and size==0 and j==1: await t.capture("last-drive")
			check(t)
			fed = true
			break
		if not fed: motion(t,1.)
	var excess := maxf(0.,t.elapsed-t.released-15.)
	for gap in t.gaps: excess += maxf(0.,gap[0]-15.)
	print("Starloom excess ",excess," | trade ",W.reward(s))
	assert(W.count(s)==36 and not W.active(s),str([W.count(s),w.cuts,w.park,W.load_at(s)]))
	assert(not W.thread(s,0,1) and not W.copy_order(s,0))
	if sweeping:
		print("Yarn sweeps ",sweeps)
		assert(sweeps==(4 if cards else 12))
	assert(not fast or (braked and refunded and copies==(0 if first_card else (8 if cards else 40)+(6 if W.copy_at(s)==2 else 0))))
	if decorating:
		assert(linked==36 and stitched==72 and inlaid+mended==(36 if auto_inlay else 108))
		var premiums := (97 if auto_inlay else 25 if cards else 72)+(11 if first_card else 0)
		premiums -= mended
		assert(w.premiums==premiums and w.relief==0)
		if repairs:
			assert(mended==3 and inlaid==33)
			print("PASS: Starloom repairs ",mended)
		if cards:
			assert(loaded==(35 if first_card else 24) and not W.card_available(s) and (not test_early or early))
			print("Pattern cards ",loaded," | manual inlays ",inlaid)
			assert(not W.automatic(s))
		for i in 72:
			var motif: Vector3 = b.stations[i].cloth.material_override.get_shader_parameter("inlays")
			for j in 3: assert(motif[j]==w.inlays[i/2][j]+1)
			var border = b.stations[i].cloth.material_override.get_shader_parameter("selvedge")
			assert(int(border)==W.edge(s,i/2))
			var seal = b.stations[i].cloth.material_override.get_shader_parameter("tricolour")
			assert(seal==(cards and (first_card or i/2==earn_at or i/2>=12)))
		assert(w.edges.size()==30 and (not fast or excess<90.))
		assert(w.get("brocades",0)==w.edges.values().count(W.BROCADE))
		# Older saves have no border history. Their links retain 22% relief.
		var legacy = s.simulation_copy()
		legacy.fleet.weaving.erase("edges")
		legacy.fleet.weaving.erase("brocades")
		assert(W.edge(legacy,35)==W.PLAIN and is_equal_approx(W.reward(legacy),30.6+.2*premiums))
	for order in w.threads:
		assert(order.size()==3 and order.has(0) and order.has(1) and order.has(2))
	check(t)
	await t.capture("woven")
	t.key(KEY_V)
	t.settle()
	assert(b.batches.size()>0)
	t.wait_for_drive(.25)
	for batch in b.batches:
		assert(batch.visible and batch.multimesh.visible_instance_count==batch.parts.size())
		if DisplayServer.get_name()=="headless": continue
		for j in batch.live.size():
			assert(batch.multimesh.get_instance_transform(j).is_equal_approx(batch.live[j].global_transform))
	await t.capture("bays")
	if t.output:
		var calls := RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME
		var faces := RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME
		var wide_calls := RenderingServer.get_rendering_info(calls)
		var wide_faces := RenderingServer.get_rendering_info(faces)
		b.ungroup()
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var individual := RenderingServer.get_rendering_info(calls)
		print("Starloom overview draws | individual ",individual," | grouped ",wide_calls," | primitives ",wide_faces)
		assert(wide_calls<individual and wide_faces==RenderingServer.get_rendering_info(faces))
		t.wait_for_drive(0.)
	t.key(KEY_ESCAPE)
	t.settle()
	print("PASS: Starloom | %.2f seconds | %.2f cumulative | %d links | %d copies"%[t.elapsed-start,t.crown+t.elapsed,linked,copies])

func film(t,folder: String):
	var g = t.game
	var b = t.map.loom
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
		g.yaw = lerpf(-.56,.13,u)
		g.pitch = lerpf(.69,1.1,u)
		g.zoom = lerpf(9.4,17.,u)
		g.focus = b.root.global_position+Vector3(47.5,4.,-29.2)
		g.update_camera()
		await RenderingServer.frame_post_draw
		var image: Image = t.root.get_texture().get_image()
		assert(image.save_jpg(folder.path_join("%03d.jpg"%i),.96)==OK)
		costs.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	costs.sort()
	print("Starloom draws | median ",costs[120]," | p95 ",costs[228])
	g.state = original
	g.focus = focus
	g.yaw = pose.x
	g.pitch = pose.y
	g.zoom = pose.z
	t.elapsed = elapsed
	g.hud.show()
	g.update_camera()
	t.wait_for_drive(0.)
