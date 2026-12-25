extends "res://tests/bench.gd"
## Verify both motor-only forecasts with live purchases. Bracket the
## Windmill finish within 20 ms and the Skyport finish within 40 ms.
func verify(s, upgrade: bool) -> Vector2:
	var times: Vector2 = s.windmill_route(upgrade)
	var live = s.simulation_copy()
	var elapsed := 0.0
	if upgrade:
		assert(live.buy(0,true) or live.plan_workshop(0))
		while live.levels[0]==2:
			live.advance(.01)
			elapsed += .01
			assert(elapsed<60)
	assert(live.invest(1,2,1) or live.stage(1,1))
	assert(times.x>elapsed+.02 and times.y>times.x+.02 and times.y<200)
	live.advance(times.x-elapsed-.02)
	assert(live.projects[0]==2)
	live.advance(.04)
	assert(live.complete(1))
	assert(live.buy(2,true) or live.plan_workshop(2))
	live.advance(times.y-times.x-.06)
	assert(not live.levels[2])
	live.advance(.08)
	assert(live.levels[2]==1)
	return times

func round_trip(s):
	var file := ConfigFile.new()
	for id in s.SAVE_KEYS: file.set_value("town",id,s.get(id))
	var disk := ConfigFile.new()
	assert(disk.parse(file.encode_to_text())==OK)
	var saved := State.new()
	saved.restore_config(disk,0.)
	assert(saved.windmill_next==s.windmill_next)
	return saved

func verify_link(s, detour: Vector2):
	var linked = s.simulation_copy()
	assert(linked.link_mill() and linked.windmill_next and not linked.link_mill())
	assert(absf(linked.lift_path(linked.simulation_copy(),4).finish-detour.x)<.002)
	var assisted = linked.simulation_copy()
	var seconds: float = assisted.simulation_copy().workshop_elapsed(0).y
	var travel: float = assisted.turn_rim(1,minf(seconds,2.)*s.rim_speed_limit(1))
	assert(is_equal_approx(travel,s.hand_stop(1)))
	var early: float = assisted.lift_path(assisted.simulation_copy(),4).finish
	assert(absf(early+linked.mill_hand_gain(detour.x)-detour.x)<.002)
	assert(absf(early+assisted.mill_hand_gain(early)-detour.x)<.002)
	assisted.cancel_order()
	assert(not assisted.windmill_next and not assisted.hand_remaining(1))
	assert(assisted.stage(1,2) and not assisted.turn_rim(1,TAU))
	assert(assisted.prepared[0]==travel)
	var paid: bool = s.brass>=s.cost(0)
	assert(linked.brass==s.brass-(s.cost(0) if paid else 0))
	var cancel = linked.simulation_copy()
	cancel.cancel_order()
	cancel.advance(300)
	assert(not cancel.windmill_next and cancel.projects[0]==2 and cancel.levels[0]==2+int(paid))
	var override = linked.simulation_copy()
	assert(override.stage(1,2) and not override.windmill_next)
	var saved = round_trip(linked)
	saved.advance_offline(detour.x-.002)
	assert(saved.levels[0]==3 and saved.projects[0]==2 and saved.jobs.has(4) and saved.couplings[0]==1 and not saved.windmill_next)
	saved.advance_offline(.004)
	assert(saved.complete(1))
	var release: float = linked.simulation_copy().workshop_elapsed(0).y
	linked.advance(release-.002)
	assert(linked.jobs.has(0) and not linked.jobs.has(4) and linked.windmill_next)
	linked = round_trip(linked)
	linked.advance(.004)
	assert(linked.levels[0]==3 and not linked.windmill_next and (linked.order==1 or linked.jobs.has(4)))
	linked.advance(detour.x-release-.004)
	assert(linked.projects[0]==2)
	linked.advance(.004)
	assert(linked.complete(1))

func paid_link(s):
	var hud = game.hud
	var p: Vector2 = hud.hits.mill_detour.get_center()
	var gear: Vector2 = hud.production.torque.lift.anchor(game,1,true)
	var other: Vector2 = hud.production.torque.lift.anchor(game,2,true)
	var cash: float = s.brass
	button(other,true)
	move(p)
	button(p,false)
	assert(not s.windmill_next and s.brass==cash and s.jobs.is_empty())
	button(gear,true)
	move(p)
	button(p,false)
	assert(s.windmill_next and s.jobs.has(0) and s.brass==cash-s.cost(0))
	game._process(.1)
	await photo("paid")
	var cancel: Vector2 = hud.hits.cancel_mill.get_center()
	button(cancel,true)
	button(cancel,false)
	assert(not s.windmill_next and s.jobs.has(0) and s.planned_job()<0)
	assert(s.brass<cash and game.region==1)

# Hold a real grip across a same-frame switch from mill to tower.
# An untouched rim must instead allow immediate motor pickup.
func carry_grip(s, pull: bool, hz: int):
	s.couplings[0] = 2
	assert(s.link_mill())
	game.island.populate(s)
	var h = game.hud
	var until: float = s.simulation_copy().workshop_elapsed(0).y
	var before: float = s.shafts[0]
	game._process(until-.2)
	assert(h.queued_rim_percent(s)==0 and s.shafts[0]==before)
	assert(s.windmill_next and s.jobs.has(0))
	var finish: float = s.lift_path(s.simulation_copy(),4).finish
	var partial = s.simulation_copy()
	partial.turn_rim(1,.2*s.rim_speed_limit(1))
	assert(absf(s.mill_hand_gain(finish)+partial.lift_path(partial.simulation_copy(),4).finish-finish)<.002)
	var path: PackedVector2Array = h.fitting_path()
	assert(path.size()>40)
	button(path[0],true)
	assert(game.turning_rim==1)
	for tick in range(1,hz/4+1):
		game._process(1./hz)
		if pull:
			var sample := tick*60./hz
			var j := floori(sample)
			move(path[j].lerp(path[j+1],sample-j).round())
	assert(s.levels[0]==3 and s.jobs.has(4) and not s.windmill_next)
	assert("Gearmill" in h.message and not game.island.cranks.has(0))
	assert(s.couplings[0]==(0 if pull else 1))
	if pull:
		var angle: float = s.shafts[0]
		game._process(.16)
		assert(game.turning_rim==1 and s.shafts[0]==angle)
		check_bridge_plates(game.island.districts.lines[1],1,s.shafts[0])
		await photo("held")
	var coast: float = s.shafts[0]
	button(path[15] if pull else path[0],false)
	game._process(.1)
	assert(s.shafts[0]>coast and s.couplings[0]==1)
	check_bridge_plates(game.island.districts.lines[1],1,s.shafts[0],1)
	if pull: assert(absf(coast-before-15.*s.hand_stop(1)/(path.size()-1))<.025)
	print("Same-frame mill handoff | ",hz," Hz | pulling ",pull," | travel ",coast-before)

func turn_ahead(s):
	var h = game.hud
	var line = game.island.districts.lines[1]
	var passive = s.simulation_copy()
	var start: float = s.shafts[0]
	var peak := 0.
	var path: PackedVector2Array = h.fitting_path()
	assert(path.size()>40 and game.island.cranks.has(4))
	var potential: float = h.mill_rim_gain
	assert(potential>1.)
	var ring: Node3D = game.island.cranks[4]
	var prior: float = ring.rotation.y
	var p1: float = line.wheels[0][0].rotation.y
	var p2: float = line.wheels[0][1].rotation.y
	var idle: float = line.wheels[1][0].rotation.y
	button(path[0].round(),true)
	assert(game.turning_rim==1)
	for j in range(1,path.size()):
		game._process(1./30)
		passive.advance(1./30)
		move(path[j].round())
		if j==12:
			var held: float = s.shafts[0]
			move(path[8].round())
			move(path[12].round())
			assert(absf(s.shafts[0]-held)<.00001)
		game._process(0.)
		var travel: float = s.shafts[0]-start
		var a := angle_difference(p1,line.wheels[0][0].rotation.y)
		var b := angle_difference(p2,line.wheels[0][1].rotation.y)
		peak = maxf(peak,absf(wrapf(a-travel/s.gearing(1),-PI,PI)))
		peak = maxf(peak,absf(wrapf(b+travel,-PI,PI)))
		peak = maxf(peak,absf(wrapf(ring.rotation.y-prior+travel,-PI,PI)))
		assert(idle==line.wheels[1][0].rotation.y and game.dial_slip==0.)
		check_bridge_plates(line,1,s.shafts[0])
		assert(s.windmill_next and s.output_angle==passive.output_angle and s.brass==passive.brass)
		if j==25: await photo("early-rim")
		if j==65: await photo("parallel")
	button(path[-1].round(),false)
	await photo("seated")
	print("Early rim | phase error ",peak," | ",s.prepared[0]," rad | saved ",h.mill_rim_gain," s")
	assert(h.queued_rim_percent(s)==25)
	assert(peak<.00001 and not game.rim_ready() and is_equal_approx(s.progress(4),.25))
	assert(s.jobs.has(0) and absf(h.mill_rim_gain-potential)<.002)
	var saved = round_trip(s)
	assert(saved.windmill_next and saved.prepared[0]==s.prepared[0])
	var finish: float = h.mill_finish
	saved.advance_offline(finish-.002)
	assert(not saved.complete(1))
	saved.advance(.004)
	assert(saved.complete(1))

func try_link(s):
	var hud = game.hud
	var p: Vector2 = hud.hits.mill_detour.get_center()
	var gear: Vector2 = hud.production.torque.lift.anchor(game,1,true)
	assert(gear.is_finite())
	button(gear,true)
	move(p)
	await photo("aim")
	assert(hud.mill_drop(p) and not s.windmill_next)
	button(p,false)
	assert(s.windmill_next and game.region==1)
	game._process(.1)
	await photo("queued")
	assert(hud.hits.has("cancel_mill"))
	assert(absf(hud.mill_finish-s.lift_path(s.simulation_copy(),4).finish)<.11)
	var cancel: Vector2 = hud.hits.cancel_mill.get_center()
	button(cancel,true)
	button(cancel,false)
	assert(not s.windmill_next and s.planned_job()<0 and not s.jobs.has(0))
	game._process(.1)
	await photo("cleared")
	button(gear,true)
	move(p)
	button(p,false)
	assert(s.windmill_next)
	game._process(.1)
	await turn_ahead(s)
	for i in 300:
		if s.jobs.has(0): break
		game._process(.02)
	assert(s.jobs.has(0))
	game._process(.8)
	await photo("building")
	for i in 300:
		if not s.windmill_next: break
		game._process(.05)
	assert(s.levels[0]==3 and s.order==1 and game.region==1)
	await photo("handoff")
	for i in 100:
		if s.jobs.has(4): break
		game._process(1.)
	assert(s.jobs.has(4) and s.couplings[0]==1)
	await photo("tower")

func run():
	var wins := [0,0]
	for fast in [false,true]:
		for charge in [0.,1.5,State.CAPACITY]:
			for cash in [0.,26.,65.,539.,540.,1200.]:
				var trial := State.new()
				trial.levels = [2,2,0,0]
				trial.projects[0] = 2
				trial.brass = cash
				trial.reserve = charge
				trial.speed = trial.steady_speed(false)
				trial.shift(fast)
				var direct := verify(trial,false)
				var detour := verify(trial,true)
				verify_link(trial,detour)
				wins[int(detour.x<direct.x)] += 1
				assert(trial.brass==cash and trial.reserve==charge and trial.jobs.is_empty())
				assert(trial.projects[0]==2 and trial.levels==[2,2,0,0] and trial.planned_job()<0)
	print("Windmill wins for direct and mill first ",wins)
	assert(wins.min()>0)
	if output: DirAccess.make_dir_recursive_absolute(output)
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.levels = [2,2,0,0]
	s.projects[0] = 2
	s.muted = true
	s.speed = s.steady_speed(false)
	game.island.populate(s)
	game.fly_to(1)
	settle()
	var hud = game.hud
	s.brass = 1200
	game._process(.25)
	await photo("funded")
	hud.lift_times(s,1)
	assert(hud.mill_routes[0].x<hud.mill_routes[1].x)
	if output:
		var before = s.simulation_copy()
		await paid_link(s)
		for hz in [60,120,144]:
			game.state = before.simulation_copy()
			await carry_grip(game.state,true,hz)
		game.state = before.simulation_copy()
		await carry_grip(game.state,false,60)
		game.state = before
		s = before
		game.island.populate(s)
	s.brass = 0
	game._process(.25)
	await photo("plan")
	if not output:
		await process_frame
		await process_frame
	assert(hud.mill_routes.size()==2 and hud.hits.has("mill_detour"))
	assert(hud.mill_routes[0].x>hud.mill_routes[1].x)
	assert(hud.mill_routes[0].is_equal_approx(s.windmill_route(false)))
	assert(hud.mill_routes[1].is_equal_approx(s.windmill_route(true)))
	if output:
		var original = s.simulation_copy()
		await try_link(s)
		game.state = original
		s = original
		game.island.populate(s)
		game._process(.1)
		await photo("restored")
	var p: Vector2 = hud.hits.mill_detour.get_center()
	button(p,true)
	button(p,false)
	settle()
	game._process(.25)
	await photo("visit")
	assert(game.region==0 and hud.first_fit_path().size()==2)
	assert(s.jobs.is_empty() and s.planned_job()<0)
	drag(game.bench_source(),game.mount_point(0))
	assert(s.workshop_order==0)
	game._process(.1)
	assert(not hud.mill_visit)
	await photo("fitted")
	game.free()
	print("PASS: 72 Windmill and Skyport forecasts, Gearmill visit and manual placement")
	quit()
