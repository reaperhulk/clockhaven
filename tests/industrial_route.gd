extends "res://tests/crown_route.gd"

const Campaign = preload("res://tests/campaign.gd")
var industry_time := 0.
var crown := 0.
var index_time := 0.
var fieldwork := "--fieldwork" in OS.get_cmdline_user_args() and "--explore" in OS.get_cmdline_user_args()
var unattended := "--unattended-cams" in OS.get_cmdline_user_args()

# Measure gaps between pointer gestures on the campaign clock. A held
# drag is activity. Instant test probes contribute no extra elapsed time.
var released := 0.
var gaps := []
var section_start := 0.
var cadence: FileAccess
var update_us := PackedInt64Array()
var wall_start := 0
var pointer_down := false
var holding_seconds := 0.

func wait_for_drive(dt: float):
	if pointer_down: holding_seconds += dt
	var start := Time.get_ticks_usec()
	super.wait_for_drive(dt)
	update_us.append(Time.get_ticks_usec()-start)

func click(point: Vector2, down: bool, shift := true):
	pointer_down = down
	if down:
		gaps.append([elapsed-released,crown+released])
	else:
		released = elapsed
	super.click(point,down,shift)

func report(section: String):
	gaps.append([elapsed-released,crown+released])
	released = elapsed
	gaps.sort_custom(func(a,b): return a[0]<b[0])
	var worst: Array = gaps.back()
	var long_count := gaps.filter(func(x): return x[0]>60.).size()
	if section in ["post","skybells","crown_line","skybridge","lantern_freight","banner","songlines","procession","firewatch","night_signals","dawn_carillon","echo_rings","high_line","starfall","aurora","daybreak"] or (decision==1. and "--skip-pawls" not in OS.get_cmdline_user_args()):
		assert(long_count==0,str([section,worst]))
	var excess := 0.
	for gap in gaps: excess += maxf(0.,gap[0]-15.)
	assert(holding_seconds+excess<=elapsed-section_start+.01,str([section,holding_seconds,excess]))
	var p95: float = gaps[ceili(.95*gaps.size())-1][0]
	print("Pointer gaps | %s | p95 %.2f | max %.2f at %.2f | over60 %d"%[section,p95,worst[0],worst[1],long_count])
	var now := Time.get_ticks_usec()
	var wall := (now-wall_start)/1e6
	wall_start = now
	update_us.sort()
	var samples := update_us.size()
	var p95_ms := update_us[ceili(.95*samples)-1]/1000. if samples else 0.
	var total := 0
	for us in update_us: total += us
	update_us.clear()
	print("Replay wall time | %s | %.2fs | %d updates | %.2fs in updates | p95 %.3f ms"%[section,wall,samples,total/1e6,p95_ms])
	if cadence:
		cadence.store_csv_line([section,str(gaps.size()-1),"%.2f"%p95,"%.2f"%worst[0],"%.2f"%worst[1],str(long_count),
			"%.2f"%(elapsed-section_start),"%.2f"%(crown+elapsed),"%.2f"%holding_seconds,"%.2f"%excess,
			"%.3f"%wall,str(samples),"%.3f"%(total/1e6),"%.3f"%p95_ms])
		cadence.flush()
	holding_seconds = 0.
	section_start = elapsed
	gaps.clear()

func snapshot(id: String,s):
	var path := OS.get_environment("CLOCKHAVEN_CHAPTERS")
	if path.is_empty(): return
	var cfg := ConfigFile.new()
	for key in s.SAVE_KEYS:
		if key!="muted": cfg.set_value("town",key,s.get(key))
	cfg.set_value("town","time",0)
	assert(cfg.save(path.path_join(id+".cfg"))==OK)
	print("Captured ",id)

func chapter(suite: Script):
	var id := suite.resource_path.get_file().get_basename()
	for entry in preload("res://chapters.gd").STARTS:
		if entry[1]==id: snapshot(id,game.state)
	# The late skyline can change between consecutive draws, even
	# with the lagoon frozen. Preserve the second draw from here on.
	if suite==preload("res://tests/dawn_carillon.gd"): single_frame = false
	if not wall_start: wall_start = Time.get_ticks_usec()
	await suite.new().play(self)
	report(id)

func prepare(s):
	var opening := Campaign.campaign(Campaign.DIRECT,5,false,s)
	snapshot("north",s)
	assert(opening in range(840,1021))
	var pace := decision==1.
	for i in [0,1,3,2,4,5,6,7,8,9]:
		for stage in 3:
			s.advance(decision)
			industry_time += decision
			s.governor = pace and (s.north[3]==3 or s.north[4]==3)
			assert(N.start(s,i))
			for k in 1200:
				if pace and k%24==0: s.wind()
				s.advance(.25)
				industry_time += .25
				if s.north_site<0: break
			assert(s.north[i]==stage+1)
	crown = opening+industry_time
	if cadence:
		# The opening uses simulation commands, so leave gesture data blank.
		cadence.store_csv_line(["sun","","","","","","%.2f"%opening,"%.2f"%opening,"","","","","",""])
		cadence.store_csv_line(["crown","","","","","","%.2f"%industry_time,"%.2f"%crown,"","","","","",""])
	print("Sun %.1f | Crown %.1f | brass %.0f"%[opening,crown,s.brass])

func move_to(p: Vector2):
	var motion := InputEventMouseMotion.new()
	motion.position = p
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	game._input(motion)

func blank(table, j: int) -> Vector2:
	var center: Vector3 = game.island.ring_point(TAU*j/table.stations,table.radius*.72,.9985)
	return game.screen_point(table.rotor.to_global(center))

func fit(i: int):
	var s = game.state
	visit(map.tool_point(game,i))
	assert(map.selected==i and map.detail)
	var work = map.sites[i].works
	var dt := 1./30
	if i%2:
		for j in N.valves(i):
			wait_for_drive(decision)
			click(map.primer.pin(game,work),true,false)
			assert(map.primer.down)
			var p: Vector2
			for tick in 360:
				p = game.screen_point(work.valve_tip(j))
				move_to(p)
				wait_for_drive(dt)
				if tick>=10 and map.primer.ready(game,j): break
			click(p,false,false)
			assert(N.primed(s,i)==j+1)
	else:
		for station in work.stations:
			wait_for_drive(decision)
			var j := -1
			for tick in 540:
				for k in work.stations:
					if map.polish.hit(game,blank(work,k))==k:
						j = k
						break
				if j>=0: break
				wait_for_drive(dt)
			assert(j>=0)
			var p := blank(work,j)
			click(p,true,false)
			for tick in 90:
				p = blank(work,j)
				move_to(p)
				wait_for_drive(dt)
				if map.polish.slot<0: break
			click(p,false,false)
			assert(N.finished(s,i)==station+1,str([i,station,j]))
	map.frame(game,false)
	settle()
	wait_for_drive(.8)

# Use the shipped chapter save to compare the same stations and funds.
func delta_chapter():
	game = load("res://main.tscn").instantiate()
	var index := 4
	assert(game.chapters.STARTS[index][1]=="delta")
	var s = game.chapters.load_start(game.survey,index)
	assert(s)
	set_meta("chapter",[index,s,""])
	set_meta("playtest",true)
	root.add_child(game)
	game.set_process(false)
	map = game.north
	settle()
	key(KEY_ESCAPE)
	settle()
	await chapter(preload("res://tests/delta.gd"))
	report_captures()
	for voice in game.sounds: voice.stop()
	game.free()
	await process_frame
	quit()

func run():
	if "--delta-chapter" in OS.get_cmdline_user_args():
		await delta_chapter()
		return
	var path := OS.get_environment("NORTH_CADENCE")
	if path:
		cadence = FileAccess.open(path,FileAccess.WRITE)
		assert(cadence!=null)
		cadence.store_csv_line(["section","gestures","p95_s","longest_s","start_s","over_60s","duration_s","cumulative_s","held_s","beyond_15s",
			"wall_s","updates","update_s","update_p95_ms"])
	single_frame = true
	if output: writer = Thread.new()
	if audit_frames:
		# Only the audit freezes the shader clock, in memory, so the two
		# renders see the same water even when the renderer runs slowly.
		var lagoon: Shader = preload("res://lagoon.gdshader")
		lagoon.code = lagoon.code.replace("TIME","1.0")
	wall_start = Time.get_ticks_usec()
	await route()
	report("freight")
	var s = game.state
	map.frame(game,false)
	settle()
	for press in N.PRESSES:
		fit(press)
		fit(press+1)
		assert(N.paired(s,press))
		var source: int = press if press in [1,5] else press+1
		var target: int = map.die_partner(source)
		wait_for_drive(decision)
		pull(map.tool_point(game,source),map.tool_point(game,target))
		for tick in 600:
			if N.tooled(s,target): break
			wait_for_drive(.1)
		assert(N.can_route(s,target))
		wait_for_drive(decision)
		var poor = s.simulation_copy()
		poor.brass = 0.
		assert(not N.route_quadrant(poor,target))
		var p: Vector2 = map.tool_point(game,9)
		click(map.tool_point(game,target),true,false)
		move_to(p)
		await capture("route%d"%press)
		var funds: float = s.brass
		click(p,false,false)
		assert(s.quadrants.has(press) and funds-s.brass==N.QUADRANT_COST[N.PRESSES.find(press)])
		assert(not N.cut_die(s,target) and not N.route_quadrant(s,target))
		print("Pair ",press," at ",crown+elapsed," | brass ",s.brass)
		wait_for_drive(1.)
		check_order(s,press)
		await capture("pair%d"%press)
	visit(map.tool_point(game,9))
	var work = map.sites[9].works
	var fitted := 0
	for tick in 3000:
		if N.quadrant_progress(s,7)==1.: break
		wait_for_drive(.05)
		var index := N.ready_leaf(s,7)
		if index<0 or chart.next_pair(s)!=7: continue
		var p: Vector2 = chart.pin_point(game,7,index)
		var dock: Vector2 = chart.reader_point(game)
		if p.distance_to(dock)<52: continue
		if not fitted:
			click(p,true,false)
			click(p+Vector2(120,0),false,false)
			assert(N.ready_leaf(s,7)==index and chart.leaf_press<0)
			var late = s.simulation_copy()
			for k in 240:
				late.advance(.1)
				if N.ready_leaf(late,7)==index+1: break
			assert(N.ready_leaf(late,7)==index+1 and not N.seat_leaf(late,7,index))
		click(p,true,false)
		assert(chart.leaf_press==7)
		wait_for_drive(.35*decision)
		move_to(dock)
		if not fitted: await capture("fitting")
		click(dock,false,false)
		assert(chart.leaf_press==-1 and not N.seat_leaf(s,7,index))
		if is_equal_approx(N.quadrant_progress(s,7)*6,index+1.): fitted += 1
	assert(fitted>0)
	wait_for_drive(.1)
	for press in N.PRESSES:
		assert(N.tooled(s,press) and N.tooled(s,press+1))
	assert(work.leaves.size()==4)
	for leaf in work.leaves.values():
		assert(leaf.visible and leaf.get_parent()==work.rotor and leaf.get_meta("count")==6)
	print("Fitted ",fitted," by hand")
	await capture("crown")
	assert(absf(crown+elapsed-(1839. if decision==1. else 2348.))<30.)
	print("Industrial route | %.2f seconds"%[crown+elapsed])
	report("quadrants")
	var prior := elapsed
	await chapter(preload("res://tests/indexing.gd"))
	index_time = elapsed-prior
	await run_cams()
	report("cams")
	await run_relays()
	report("relays")
	await preload("res://tests/rounds.gd").new().play(self)
	if cadence: cadence.close()
	await preload("res://tests/survey.gd").complete(self)
	report_captures()
	print("PASS: industrial route and automatic cams")
	quit()

func check_order(s, press: int):
	var copy = s.simulation_copy()
	copy.couplings[4] = 0
	var progress := N.quadrant_progress(copy,press)
	copy.advance(120.)
	assert(progress==N.quadrant_progress(copy,press))
	if OS.get_environment("NORTH_SAVE_TEST")=="1":
		assert(s.save_game()==OK)
		copy.restore(0.)
		assert(absf(N.quadrant_progress(copy,press)-progress)<.00001)
	copy = s.simulation_copy()
	var offline = s.simulation_copy()
	offline.advance_offline(180)
	for k in 360: copy.advance(.5)
	assert(is_equal_approx(copy.shafts[4],offline.shafts[4]))
	assert(is_equal_approx(copy.brass,offline.brass))
	assert(N.tooled(offline,press) and N.tooled(offline,press+1))
	offline.rewind()
	assert(offline.quadrants.is_empty())

func check_matches(s):
	for press in N.PRESSES:
		for table in [2,4,6,8]:
			var trial = s.simulation_copy()
			trial.governor = true
			assert(N.program_cam(trial,press,table))
			var job: Dictionary = trial.cam_orders[0]
			assert(job.batch>=24 and job.batch%N.valves(press)==0 and job.batch%N.PLAN[table][3]==0)
			assert(is_equal_approx((job.transfer-job.start)*N.tool_ratio(press)/TAU,job.batch/float(N.valves(press))))
			assert(is_equal_approx((job.finish-job.transfer)*N.tool_ratio(table)/TAU,job.batch/float(N.PLAN[table][3])))
			assert(not N.return_pressure(trial,table,press))
			var pump = trial.simulation_copy()
			var order := N.active_cam(pump)
			var step := PI/N.tool_ratio(press)
			pump.shafts[4] = job.start+.5*step
			assert(is_equal_approx(N.return_charge(pump,order),.5))
			pump.couplings[4] = 0
			pump.advance_offline(300.)
			assert(is_equal_approx(N.return_charge(pump,order),.5))
			pump.couplings[4] = 1
			pump.shafts[4] += step
			assert(not N.return_pressure(pump,table,(press+2)%8))
			order.balanced.append(0)
			assert(N.return_pressure(pump,table,press))
			assert(order.balanced==range(mini(3,N.valves(press))) and not N.return_pressure(pump,table,press))
			order.balanced = range(N.valves(press))
			pump.speed = 1.
			pump.shafts[4] = lerpf(order.start,order.transfer,.249)
			assert(not N.fit_insert(pump,press,table))
			pump.shafts[4] = lerpf(order.start,order.transfer,.26)
			pump.couplings[4] = 0
			assert(not N.fit_insert(pump,press,9))
			pump.couplings[4] = 1
			assert(N.fit_insert(pump,press,table))
			assert(not N.fit_insert(pump,press,9))
			pump.shafts[4] = lerpf(order.start,order.transfer,.76)
			assert(N.fit_insert(pump,press,9))
			assert(not N.fit_insert(pump,press,table))
			pump.shafts[4] = order.transfer
			assert(not N.insert_ready(pump,order))
			assert(is_equal_approx(N.cam_load(pump),2.*N.tool_ratio(table)))
			assert(not N.return_pressure(pump,table,press))
			var halted = trial.simulation_copy()
			halted.couplings[4] = 0
			halted.advance_offline(900)
			assert(halted.shafts[4]==trial.shafts[4])
			trial.advance_offline(900)
			assert(N.active_cam(trial).is_empty())

func order_cam(press: int, table: int):
	var s = game.state
	wait_for_drive(decision)
	var p: Vector2 = map.tool_point(game,table)
	var funds: float = s.brass
	click(map.tool_point(game,press),true,false)
	move_to(p)
	await capture("program%d"%press)
	click(p,false,false)
	assert(s.cam_orders.back().press==press and s.cam_orders.back().table==table)
	assert(is_equal_approx(funds-s.brass,N.cam_batch(press,table)*N.CAM_PRICE))

func run_cams():
	var s = game.state
	check_matches(s)
	assert(not map.detail)
	if s.governor: key(KEY_A)
	key(KEY_F1)
	assert(game.controls_open)
	await capture("instructions")
	key(KEY_ESCAPE)
	assert(not game.controls_open)
	await capture("ready")
	await order_cam(1,4)
	wait_for_drive(6.)
	assert(s.speed<.001 and s.couplings[4]==2)
	await capture("stall")
	key(KEY_A)
	assert(s.governor and s.couplings[4]==1)
	for pair in [[1,4,3,2],[5,8,7,6]]:
		if pair[0]>1: await order_cam(pair[0],pair[1])
		var funds: float = s.brass
		pull(map.tool_point(game,pair[2]),map.tool_point(game,pair[3]))
		assert(N.pending_cams(s)==2 and s.brass<funds)
		assert(not N.program_cam(s,5,6))
		pull(map.tool_point(game,pair[2]),map.tool_point(game,9))
		assert(N.pending_cams(s)==1 and is_equal_approx(s.brass,funds))
		await order_cam(pair[2],pair[3])
		assert(not N.cancel_cam(s,pair[0]))
		if OS.get_environment("NORTH_SAVE_TEST")=="1":
			assert(s.save_game()==OK)
			var saved = s.simulation_copy()
			saved.cam_orders.clear()
			saved.restore(0.)
			assert(N.pending_cams(saved)==2)
			assert(is_equal_approx(N.cam_limit(s),N.cam_limit(saved)))
		var offline = s.simulation_copy()
		var spent := 0.
		var last := -1
		var steps := 0
		for tick in 3600:
			var head := N.cam_head(s,N.active_cam(s))
			if head<0: break
			if last!=head:
				print(N.NAMES[head]," | ",snappedf(crown+elapsed,.1)," | gear ",s.couplings[4]," | ",N.cam_load(s)," Nm")
				assert(s.couplings[4]==(1 if head%2 else 2))
				await capture("working%d"%head)
				if head%2 and decision==1.:
					var start := elapsed
					await balance(head)
					spent += elapsed-start
				steps += 1
				last = head
			var job := N.active_cam(s)
			if decision>1. and not unattended and N.return_charge(s,job)>=1.:
				wait_for_drive(decision)
				spent += decision
				if N.return_charge(s,job)<1.: continue
				var load := N.cam_load(s)
				if not job.balanced: await capture("return%d"%head)
				pull(map.tool_point(game,job.table),map.tool_point(game,head))
				assert(N.cam_load(s)<load and N.return_charge(s,job)==0.)
				assert(not N.return_pressure(s,job.table,head))
				if head==5 and job.balanced.size()==2 and OS.get_environment("NORTH_SAVE_TEST")=="1":
					assert(s.save_game()==OK)
					var resumed = s.get_script().new()
					resumed.restore(0.)
					assert(N.active_cam(resumed).balanced==job.balanced)
					assert(N.return_charge(resumed,N.active_cam(resumed))<.000001)
					var stepped = s.simulation_copy()
					for i in 600: stepped.advance(.25)
					resumed.advance_offline(150.)
					assert(is_equal_approx(stepped.brass,resumed.brass))
					assert(absf(stepped.shafts[4]-resumed.shafts[4])<.0001)
			if not unattended and N.insert_ready(s,job):
				wait_for_drive(decision)
				spent += decision
				if not N.insert_ready(s,job): continue
				# Compare a full-value profile route with the slower route's
				# mixed strategy of easing the press first.
				var roller := decision>1. and N.cam_seat(s,job)==1
				var dest: int = 9 if roller else job.table
				var load := N.cam_load(s)
				var bonus := N.cam_bonus(job)
				assert(not N.fit_insert(s,job.table,9))
				assert(not N.fit_insert(s,head,head))
				if head==1 and not roller: await capture("insert%d"%N.cam_seat(s,job))
				click(map.tool_point(game,head),true,false)
				var drop: Vector2 = map.tool_point(game,dest)
				move_to(drop)
				if head==1: await capture("fit%d"%N.cam_seat(s,job))
				click(drop,false,false)
				assert(not N.insert_ready(s,job) and not N.fit_insert(s,head,dest))
				assert(is_equal_approx(N.cam_load(s),load*(.85 if roller else 1.)))
				assert(N.cam_bonus(job)==bonus+(0 if roller else 3))
				if head==1 and OS.get_environment("NORTH_SAVE_TEST")=="1":
					assert(s.save_game()==OK)
					var restored = s.get_script().new()
					restored.restore(0.)
					assert(is_equal_approx(N.cam_load(restored),N.cam_load(s)))
					assert(N.cam_bonus(N.active_cam(restored))==N.cam_bonus(job))
					assert(not N.insert_ready(restored,N.active_cam(restored)))
			var work = map.sites[head].works
			var before: float = work.rotor_angle
			var shaft: float = s.shafts[4]
			wait_for_drive(.25)
			spent += .25
			assert(absf(absf(work.rotor_angle-before)-(s.shafts[4]-shaft)*N.tool_ratio(head))<.00001)
		assert(steps==4 and N.pending_cams(s)==0)
		offline.advance_offline(spent)
		if decision==1. or not unattended:
			assert(offline.shafts[4]<s.shafts[4])
		else:
			assert(is_equal_approx(offline.brass,s.brass))
			assert(is_equal_approx(offline.shafts[4],s.shafts[4]))
	await capture("complete")
	visit(map.tool_point(game,9))
	var work = map.sites[9].works
	assert(work.cams.size()==4)
	for i in 4:
		var cam: MeshInstance3D = work.cams[i]
		assert(cam.get_parent()==work.rotor)
		var bounds := cam.get_aabb()
		assert(absf(bounds.position.y-(.28+.12*i))<.0001 and bounds.end.y<.77)
		assert(bounds.size.x<3.23 and bounds.size.z<3.23)
		var job: Dictionary = s.cam_orders[i]
		var gain := N.premium(s,job.table)/N.blanks(job.table)
		assert(is_equal_approx(gain,.75+.01*(job.batch+3*job.get("profiles",0))))
	var fresh = s.simulation_copy()
	fresh.rewind()
	assert(fresh.cam_orders.is_empty() and N.cam_load(fresh)==0)
	var target := 2075. if decision==1. else (2804. if unattended else 2602.)
	assert(absf(crown+elapsed-index_time-target)<35)
	if not unattended: assert(gaps.all(func(gap):return gap[0]<=40.))
	await capture("drive")
	print("PASS: automatic cams | %.2f seconds"%[crown+elapsed])

func balance(press: int):
	var s = game.state
	var job := N.active_cam(s)
	var work = map.sites[press].works
	var start_load := N.cam_load(s)
	visit(map.tool_point(game,press))
	assert(map.detail and map.selected==press)
	var dt := 1./20
	for j in N.valves(press):
		wait_for_drive(.35)
		click(map.primer.pin(game,work),true,false)
		assert(map.primer.down)
		var p: Vector2
		for tick in 480:
			p = game.screen_point(work.valve_tip(j))
			move_to(p)
			wait_for_drive(dt)
			if tick>=5 and map.primer.ready(game,j): break
		if not j: await capture("balance%d"%press)
		click(p,false,false)
		assert(j in job.balanced,str([press,j,job]))
	assert(is_equal_approx(N.cam_load(s),.35*start_load))
	key(KEY_ESCAPE)
	settle()
	wait_for_drive(.8)

const Relay = preload("res://relay.gd")
const ROUTES := [3,4,7,8]
func program_relay(town: int, table: int):
	var s = game.state
	var line = map.sites[town].tram
	wait_for_drive(decision)
	var start: Vector2 = map.tool_point(game,table)
	var dock: Vector2 = map.freight_point(game,town,true)
	var funds: float = s.brass
	assert(Relay.eligible(s,town,table))
	pull(start,start.lerp(dock,.1))
	assert(s.brass==funds)
	click(start,true,false)
	move_to(dock)
	if town==3: await capture("route-cable%d"%Relay.tier(s,town))
	click(dock,false,false)
	assert(Relay.active(s,town),str([s.brass,town,table,dock]))
	var job: Dictionary = s.relays[town]
	assert(funds-s.brass==Relay.PRICE[job.stage])
	assert(not Relay.begin(s,line,table))
	verify_schedule(s,line,job)

func verify_schedule(s,line,job: Dictionary):
	var phase: float = line.cable_phase
	var copy = s.simulation_copy()
	for n in job.count:
		var index := Relay.cart(job,n)
		var depart := Relay.departure(job,n)
		var ready: float = job.start+job.turn*(n+1)
		assert(depart>=ready-1e-8 and depart<ready+job.spacing+1e-8)
		var arrival: float = depart+job.half
		copy.shafts[4] = arrival-.0001
		assert(Relay.delivered(copy,job)==n)
		copy.shafts[4] = arrival
		assert(Relay.delivered(copy,job)==n+1)
		for end in 2:
			var angle: float = arrival if end else depart
			line.sync(phase+N.direction_at(line.town)*(angle-s.shafts[4]),true)
			var pos: Vector3 = line.loads[index].position
			assert(pos.distance_to(Vector3.BACK*(line.span+line.R if end else -line.R))<.0001,str([index,n,pos,line.town]))
	line.sync(phase,true)

var hand_fits := 0
var skip_pawls := "--skip-pawls" in OS.get_cmdline_user_args()

func fit_pawl(town: int):
	var s = game.state
	if not map.following:
		visit(map.freight_point(game,town,true))
	elif map.selected!=town:
		assert(map.next_relay(s)==town)
		if hand_fits%2: key(KEY_V)
		else: pull(map.NEXT_RELAY.get_center(),map.NEXT_RELAY.get_center())
		settle()
		wait_for_drive(.8)
	assert(map.following and map.selected==town)
	var line = map.sites[town].tram
	if map.pawl_ready(s,town):
		var start: Vector2 = map.freight_point(game,town,false)
		var i := Relay.seats(s,town)
		var stage: int = s.relays[town].stage
		var src: Vector2 = map.pawl_point(game,town,i)
		assert(Rect2(36,136,1208,512).has_point(src),str([town,stage,src]))
		if not hand_fits:
			click(start,true,false)
			move_to(src)
			assert(map.caught_at.is_finite())
			move_to(start)
			click(start,false,false)
			assert(Relay.seats(s,town)==i and not Relay.fit(s,town,i+1))
		if hand_fits in [0,14,25]: await capture("pocket%d"%hand_fits)
		click(start,true,false)
		assert(map.pawl_index==i,str([town,i,start,map.pawl_index]))
		move_to(src)
		wait_for_drive(.32)
		if Relay.active(s,town):
			assert(map.caught_at.is_finite())
			if hand_fits in [0,14,25]: await capture("caught%d"%hand_fits)
			var load_before := Relay.load_at(s,town)
			var expected := Relay.load_at(s,town,true)
			var phase: float = s.shafts[4]
			click(src,false,false)
			assert(Relay.seats(s,town)==i+1 and not Relay.fit(s,town,i))
			assert(Relay.load_at(s,town)==expected and expected<load_before and phase==s.shafts[4])
			hand_fits += 1
			wait_for_drive(.1)
			if Relay.active(s,town):
				assert(line.pawls==3*stage+i+1)
				assert(map.pawl_point(game,town,i).distance_to(src)>1.)
			if hand_fits==1 and OS.get_environment("NORTH_SAVE_TEST")=="1":
				assert(s.save_game()==OK)
				var a = s.get_script().new()
				a.restore(0.)
				assert(Relay.seats(a,town)==i+1 and is_equal_approx(Relay.torque(s),Relay.torque(a)))
		else: click(src,false,false)
	if decision!=1. or (not map.pawl_ready(s,town) and map.next_relay(s)<0):
		key(KEY_ESCAPE)
		settle()
		wait_for_drive(.8)

func run_relays():
	key(KEY_ESCAPE)
	settle()
	var s = game.state
	assert(Relay.unlocked(s) and not map.detail)
	var drag := N.line_drag(s)
	key(KEY_F1)
	await capture("cable-help")
	key(KEY_ESCAPE)
	await capture("cables-open")
	for tier in 3:
		for i in 4:
			await program_relay(ROUTES[i],2+2*((i+tier)%4))
		assert(Relay.built(s)==4*tier)
		for town in ROUTES:
			var status := preload("res://cam_map.gd").relay_status(s,town)
			assert("carts" in status[0] and "N·m" in status[1])
		await capture("cables%d"%tier)
		if tier==0: await check_reservations(s)
		if decision==1. or not skip_pawls:
			for town in ROUTES:
				# The slower route counterbalances only the two longest cable jobs.
				if decision!=1. and s.relays[town].table not in [2,6]: continue
				visit(map.freight_point(game,town,true))
				assert(map.following and map.selected==town)
				var dock: Vector2 = map.freight_point(game,town,true)
				var home: Vector2 = map.freight_point(game,town,false)
				wait_for_drive(decision)
				if tier==0 and town==3: await capture("ballast")
				pull(dock,home)
				assert(s.relays[town].has("back") and not Relay.balance(s,town))
				key(KEY_ESCAPE)
				settle()
				wait_for_drive(.8)
		var offline = s.simulation_copy()
		if OS.get_environment("NORTH_SAVE_TEST")=="1":
			assert(s.save_game()==OK)
			offline.relays.clear()
			offline.restore(0.)
			assert(offline.relays.size()==4)
		var frozen = s.simulation_copy()
		frozen.couplings[4] = 0
		frozen.advance_offline(900.)
		assert(frozen.shafts[4]==s.shafts[4])
		var waited := 0.
		for step in 3600:
			if Relay.built(s)==4*(tier+1): break
			if not skip_pawls:
				var target := -1
				for town in ROUTES:
					if decision!=1. and s.relays[town].table not in [2,6]: continue
					if map.pawl_ready(s,town) and (target<0 or s.relays[town].finish>s.relays[target].finish):
						target = town
				if map.following:
					target = map.selected if map.pawl_ready(s,map.selected) else map.next_relay(s)
				if target>=0:
					offline.advance_offline(waited)
					assert(is_equal_approx(offline.shafts[4],s.shafts[4]) and is_equal_approx(offline.brass,s.brass))
					await fit_pawl(target)
					offline = s.simulation_copy()
					waited = 0.
					continue
			wait_for_drive(.25)
			waited += .25
		assert(Relay.built(s)==4*(tier+1),str(s.relays))
		offline.advance_offline(waited)
		assert(is_equal_approx(offline.shafts[4],s.shafts[4]))
		assert(is_equal_approx(offline.brass,s.brass))
		for town in ROUTES:
			var line = map.sites[town].tram
			assert(line.sections==6*(tier+1) and line.crown.get_parent()==line.follower)
			assert(line.pawls==3*(tier+1) and not Relay.fit(s,town,0))
			assert(not Relay.eligible(s,town,s.relays[town].table))
		print("Cable tier ",tier+1," at ",crown+elapsed," | brass ",s.brass)
	print("Pawls fitted ",hand_fits)
	assert(is_equal_approx(N.line_drag(s),.64*drag))
	if crown>0:
		var target := 2340. if decision==1. else 3175.
		if skip_pawls: target = 2364. if decision==1. else 3262.
		else:
			assert(hand_fits>=(30 if decision==1. else 12))
			assert(gaps.all(func(gap):return gap[0]<50.))
		if decision>1. and not unattended: target -= 201.5
		assert(absf(crown+elapsed-index_time-target)<15.)
	await capture("network")
	visit(map.freight_point(game,3,true))
	await capture("relay")
	for town in ROUTES:
		var line = map.sites[town].tram
		assert(line.dial.get_parent()==line.fixed and line.dial.visible)
		var top: float = line.dial.position.y+line.dial.get_aabb().end.y
		var bottom: float = line.crown.position.y+line.crown.get_aabb().position.y
		assert(bottom-top>.07)
		var phase: float = line.follower.rotation.y
		var shaft: float = s.shafts[4]
		wait_for_drive(.125)
		var expected: float = N.direction_at(town)*(s.shafts[4]-shaft)
		assert(absf(angle_difference(phase+expected,line.follower.rotation.y))<.00001)
	var next = s.simulation_copy()
	next.rewind()
	assert(next.relays.is_empty())
	print("PASS: cable works | %.2f seconds"%[crown+elapsed])

# Cross-reserve all four cams while their first tiers still turn. The
# first destination to clear can depend on a much slower remote table.
func check_reservations(s):
	var balance_before: float = s.brass
	for i in 4:
		var town: int = ROUTES[i]
		var table := 2+2*((i+1)%4)
		var start: Vector2 = map.tool_point(game,table)
		var dock: Vector2 = map.freight_point(game,town,true)
		pull(start,dock)
		assert(Relay.reserved(s,table)==town)
		var job: Dictionary = s.relay_queue[town]
		assert(job.start==maxf(s.relays[town].finish,s.relays[Relay.assigned(s,table)].finish))
		verify_schedule(s,map.sites[town].tram,job)
		assert(not Relay.eligible(s,town,table))
		assert(not Relay.eligible(s,ROUTES[(i+2)%4],table))
	game.hud.mouse = map.tool_point(game,4)
	await capture("reserve")
	game.hud.mouse = Vector2.ZERO
	var offline = s.simulation_copy()
	if OS.get_environment("NORTH_SAVE_TEST")=="1":
		assert(s.save_game()==OK)
		offline.relay_queue.clear()
		offline.restore(0.)
		assert(offline.relay_queue.size()==4)
	var sample = s.simulation_copy()
	offline.advance_offline(600.)
	for k in 1200: sample.advance(.5)
	assert(is_equal_approx(offline.shafts[4],sample.shafts[4]))
	assert(is_equal_approx(offline.brass,sample.brass))
	assert(Relay.built(offline)==8 and offline.relay_queue.is_empty())
	assert(not Relay.cancel(offline,4))
	for table in [2,4,6,8]:
		pull(map.tool_point(game,table),map.tool_point(game,9))
	assert(s.relay_queue.is_empty() and is_equal_approx(s.brass,balance_before))
