extends RefCounted
## Compare interventions on a paid lift, including any second cam.
## A running motor may still stop before it reaches that cam.
const BOTH := Rect2(399,652,236,58)
const CAM := Rect2(643,652,238,58)
var chime_torque := 0.
var brass := 0.
var trade := 0
# Seconds until payment and until the extra motor torque is online.
var mill_times := Vector2.INF
var followups := []
var spring_next := {}
var long_pull
var burst_pull
var shifted_fork := []
var fork_drum := []
var fork_load := 0.
var stamp := []
var until := 0
var paths := {}
var current
var site := 0

func active(s) -> int:
	var connected := 0
	for id in s.jobs:
		if id<4: continue
		if connected or not s.couplings[id-4]: return 0
		connected = id-3
	return connected

func warning(s,tool) -> int:
	var target := active(s)
	if not target or s.overloaded(): return -1
	if not s.can_set_cam(target) and not s.reserve and not s.queued_winds: return -1
	refresh(s,tool,true)
	return current.stop_percent if is_inf(current.finish) else -1

func refresh(s,tool,preview := false):
	site = active(s)
	if not site: return
	var id := site+3
	var compare_mill: bool = tool.opened or not tool.pull.is_empty()
	var reduce: bool = tool.pull.get("reduce",false)
	var key := [s.get_instance_id(),site,s.projects[site-1],s.couplings[site-1],s.drive,
		s.phase_index(id),s.cam_slot(site),s.spring_burst,s.queued_winds,s.wind_slots(),
		s.motor_torque(),s.gravity(),s.jobs.keys(),s.bridge_gears.duplicate(),s.brass>=s.cost(0),
		s.overloaded(),s.order,s.workshop_order,s.levels[0],compare_mill,reduce,not tool.pull.is_empty(),s.forge_site,s.forge_stock,s.strike_at,s.twin_press,s.bearing_site,s.press_cam,s.bank_stop(),via_hub,not held.is_empty()]
	var fresh := key==stamp and Time.get_ticks_msec()<until
	if fresh and (preview or paths): return
	until = Time.get_ticks_msec()+250
	stamp = key
	var keep
	if not fresh:
		paths.clear()
		mill_times = Vector2.INF
		followups.clear()
		spring_next.clear()
		long_pull = null
		burst_pull = null
		shifted_fork.clear()
		fork_drum.clear()
		fork_load = 0.
		routes.clear()
		keep = s.simulation_copy()
		current = s.lift_path(keep,id)
	if preview: return
	# Preview the loose gear on a private drive. The running lift and
	# its other drag destinations still use the fitted pair until release.
	var fork_state = s
	if reduce:
		fork_state = s.simulation_copy()
		fork_state.fit(site,1)
	if tool.pull.has("long"):
		var slow = fork_state.simulation_copy()
		slow.spring_pull(false)
		long_pull = slow.lift_path(slow,id)
		for burst in [false,true]:
			var other = fork_state.simulation_copy()
			other.shift(not s.drive)
			other.spring_pull(burst)
			shifted_fork.append(other.lift_path(other,id))
	if tool.opened and (s.jobs.has(0) or s.workshop_order==0):
		mill_times = s.simulation_copy().workshop_elapsed(0)
	for i in [0,1,2,3,4,8,9]:
		if i==3 and not compare_mill: continue
		var a: Array = tool.action_for_lift(s,site,i)
		if not a: continue
		var trial = s.simulation_copy()
		var twin
		if i==9 and (held or site==2) and s.can_borrow_die(site):
			twin = s.simulation_copy()
			twin.borrow_die(site)
		match a[0]:
			"hand": trial.shift(false)
			"reduce": trial.fit(site,1)
			"rig":
				rig(trial,a)
				if twin: rig(twin,a)
			"downshift":
				downshift(trial,site)
				if twin: downshift(twin,site)
			"wind":
				if a[1]: trial.spring_pull(true)
				else:
					for click in trial.wind_slots(): trial.queue_wind()
			"mill":
				if not trial.buy(0) and not trial.plan_workshop(0): continue
				mill_times = trial.simulation_copy().workshop_elapsed(0)
			"gear":
				trade = (20 if s.precision_gear(a[1]) else 15) if a[2] else 0
				if not trial.fit_bridge_gear(a[1],3): continue
		var sample
		if twin:
			var single = trial
			if via_hub: trial = twin
			sample = trial.simulation_copy()
			routes = [cost_route(single,id),cost_route(twin,id)]
			paths[i] = routes[int(via_hub)]
		else:
			if i==9: sample = trial.simulation_copy()
			paths[i] = trial.lift_path(trial,id)
		if i==2 and tool.pull.has("long"):
			burst_pull = paths[2]
			if reduce:
				var quick = fork_state.simulation_copy()
				quick.spring_pull(true)
				burst_pull = quick.lift_path(quick,id)
		if i==2 and tool.pull.has("long") and s.can_set_cam(site) and s.jobs[id].next_drag>=18:
			# A short winding can run out before the heavy cam reaches
			# the follower. Read the actual spring and gear at that point.
			for burst in [false,true]:
				var path = burst_pull if burst else long_pull
				if not is_finite(path.seconds): break
				var handoff = fork_state.simulation_copy()
				handoff.spring_pull(burst)
				handoff.advance(path.seconds+.000001)
				if not handoff.jobs.has(id) or handoff.phase_index(id)!=1: break
				fork_load = handoff.lift_weight(id)
				fork_drum.append(handoff.drum_capacity(site,handoff.couplings[site-1]))
		if i==2 and tool.pull.has("mill") and is_finite(paths[i].finish):
			spring_next = next_finish(trial,paths[i].finish)
		if i==3 and s.jobs.size()==1 and is_finite(current.finish) and is_finite(paths[i].finish):
			if not keep:
				keep = s.simulation_copy()
				keep.lift_path(keep,id)
			var first := next_finish(keep,current.finish)
			var second := next_finish(trial,paths[i].finish)
			if first and second and first.name==second.name: followups = [first,second]
		if i==9 and is_finite(paths[i].finish):
			brass = trial.finished_stamps.get(id,0.)-s.jobs[id].get("stamped",0.)
			sample.advance(paths[i].seconds+.000001)
			chime_torque = sample.drum_capacity(site,sample.couplings[site-1])

# Close the main clutch first, then the local pair. Replacing a cam
# never moves the shaft. The light load triggers the actual switch.
func downshift(s,target: int,pending := 0.):
	s.shift(false,pending)
	s.fit(target,2)
	s.toggle_cam(target)

func rig(s,a: Array,pending := 0.):
	s.shift(false,pending)
	s.fit(a[1],1)
	if (s.cam_slot(a[1])==2)!=a[2]: s.toggle_cam(a[1])

func outcome(h,path) -> String:
	if is_finite(path.finish): return h.duration_text(path.finish)
	return "Stall at %d%%"%path.stop_percent if path.stop_percent>0 else "Stall"

# Consume only a completed forecast. Pay the planned mill before
# committing the same brass to a second project.
func next_finish(trial,elapsed: float) -> Dictionary:
	if trial.workshop_order==0:
		var wait: float = trial._wait_for_price(trial.cost(0))
		if not is_finite(wait) or not trial.buy(0): return {}
		elapsed += wait
	if trial.planned_job()>=0 or trial.jobs.has(site+3): return {}
	var id: int = trial.followup_job(site)
	if id<0 or trial.jobs.has(id): return {}
	var name: String = trial.job_name(id)
	var price: int = trial.cost(id) if id<4 else trial.project_price(id-3)
	elapsed += trial._wait_for_price(price)
	if not is_finite(elapsed): return {}
	var duration: float
	if id<4:
		if not trial.buy(id): return {}
		duration = trial.workshop_elapsed(id).y
	else:
		if not trial.invest(id-3,trial.projects[id-4],1): return {}
		duration = trial.lift_path(trial,id).finish
	return {"id":id,"name":name,"start":elapsed,"finish":elapsed+duration}

func draw_mill(h,pulling := false):
	if not followups: return
	var s = h.game.state
	var spring: bool = pulling and spring_next and spring_next.name==followups[1].name
	var x := 909
	h.panel(x,348,349,231,h.INK,h.EDGE,14)
	h.label(x,378,"Gearmill or spring" if spring else "Gearmill investment",19,h.GOLD,true,349)
	h.label(x,403,"Finish times from now, including saving",15,h.FAINT,false,349)
	for i in 2:
		var left := x+142+99*i
		var mill: bool = i==0 if spring else i==1
		var tint: Color = h.MINT if mill else h.WHITE
		var name := "Spring" if spring and not mill else "Mill "+str(s.levels[0]+int(mill))
		h.label(left,436,name,16,tint,true,96)
		for j in 2:
			var eta: float = followups[int(mill)].finish if j else (paths[3].finish if mill else current.finish)
			if spring and not mill: eta = spring_next.finish if j else paths[2].finish
			h.label(left,465+j*27,h.duration_text(eta) if is_finite(eta) else "Stall",16,tint,false,96)
	for j in 2:
		var name: String = followups[0].name if j else s.job_name(site+3)
		var size := 15
		while size>12 and ThemeDB.fallback_font.get_string_size(name,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>132: size -= 1
		h.label(x+14,465+j*27,name,size,h.WHITE)
	var gain: float = (spring_next.finish if spring else followups[0].finish)-followups[1].finish
	var verdict: String = "Upgrade   •   "+h.time_difference(gain) if is_finite(gain) else "Both routes stall"
	if is_inf(gain): verdict = "Upgrade avoids a stall" if gain>0 else "Mill route stalls"
	h.label(x,530,verdict,17,h.MINT if gain>0 else h.GOLD,false,349)
	var assumption := "Speed drive" if s.drive else "Torque drive"
	if followups[0].id>=4: assumption += "   •   Next lift in Reduction"
	h.label(x,556,assumption,15,h.FAINT,false,349)

func mill_detail(h) -> String:
	if not is_finite(mill_times.x): return "Cannot fund at this speed   •   Restart the drive first"
	if not is_finite(mill_times.y): return "Mill stalls before the upgrade   •   Change gearing first"
	var text: String = "Fund "+h.duration_text(mill_times.x)+"   •   " if mill_times.x>0. else ""
	text += "Permanent in "+h.duration_text(mill_times.y)
	if not paths.has(3): return text
	var after = paths[3]
	if not is_finite(after.finish): return text+"   •   Lift stalls at %d%%"%after.stop_percent
	if not is_finite(current.finish): return text+"   •   Lift rescued in "+outcome(h,after)
	var gain: float = current.finish-after.finish
	return text+"   •   "+("Lift unchanged" if absf(gain)<.05 else "Lift "+h.time_difference(gain))

func detail(h,i: int,original: String) -> String:
	if i==3 and (paths.has(3) or h.game.state.jobs.has(0) or h.game.state.workshop_order==0):
		return mill_detail(h)
	if not paths.has(i): return original
	var result := outcome(h,paths[i])
	match i:
		0: return "Half the free rpm, twice the torque   •   "+result
		1: return "Slower gearing, more drum torque   •   "+result
		2: return "One winding   •   "+result if is_finite(paths[i].finish) else "One winding cannot finish   •   "+result
		4: return ("Give up +%d%% brass"%trade if trade else "Fit a spare for free")+"   •   "+result
	return original

func draw(h,recommended := -1):
	var s = h.game.state
	var slot: int = s.couplings[site-1]
	var remaining: float = maxf(0.,s.shaft_capacity(s.drive)-s.other_shaft_load(site))
	var drum: float = s.drum_capacity(site,slot)
	var ratio: float = s.gearing(slot)
	var factor := "× %.1f"%(1./ratio) if ratio<1 else "÷ %.1f"%ratio
	var label := "%.2f N·m available   %s   =   %.2f N·m at drum"%[remaining,factor,drum]
	h.label(396,642,label,16,h.WHITE,false,488)
	if not paths.has(8) and not paths.has(9):
		var text := "Reduction trades drum speed for torque" if slot==1 else "Overdrive trades drum torque for speed"
		h.label(398,681,text,17,h.GOLD,false,484)
	for i in [8,9]:
		if not paths.has(i): continue
		var box := BOTH if i==8 else CAM
		var ink: Color = h.GOLD if box.has_point(h.mouse) else h.MINT
		var title := "Torque + Reduction"
		var result := outcome(h,paths[i])
		if i==9:
			var job: Dictionary = s.jobs[site+3]
			var point := roundi(100.*(1.-job.handoff/job.angle))
			if s.roller_stage(site):
				title = "Overdrive at %d%%"%point
				result += "   •   +%s brass"%h.amount(roundf(brass))
			else: title = "Reduction at %d%%"%point
		elif s.cam_slot(site)==2: title = "Hold Reduction"
		elif not s.drive: title = "Fit Reduction"
		elif slot==1: title = "Shift to Torque"
		h.panel(box.position.x,652,box.size.x,58,Color("14433f") if recommended==i else h.PANEL,ink,11)
		if recommended==i: h.draw_rect(Rect2(box.position.x+4,661,4,40),h.MINT)
		h.label(box.position.x,676,title,16,ink,true,box.size.x)
		h.label(box.position.x,698,result,16,h.WHITE,false,box.size.x)
	if paths.has(9) and not paths.has(8):
		h.label(399,676,"Holding Reduction" if slot==1 else "Holding Overdrive",16,h.GOLD,true,236)
		h.label(399,698,outcome(h,current),16,h.WHITE,false,236)
	if paths.has(8) and not paths.has(9):
		var timed: int = s.cam_slot(site)
		var caption: String = ["No brass cost","Timed Reduction","Timed Overdrive"][timed]
		h.label(643,676,caption,16,h.GOLD,true,238)
		h.label(643,698,outcome(h,current) if timed else "Both gears shift now",16,h.WHITE,false,238)

# Pull a spare wheel to the engaged pair to set both stages. The hub
# remains the immediate fit target. Only a live load change may hand
# an unfinished pull to the matching second-stage downshift.
var held := []
var via_hub := false
var routes := []

# Use the same forecast lifetime as the main comparison. A release
# always requotes with the current momentum before engaging either die.
var twin_basis
var restart_paths := []

func recovery_routes(g) -> Array:
	if g.region!=2 or not g.compound_pick: return []
	var s = g.state
	if s.twin_press or s.press_cam or not s.jobs.has(5) or not s.levels[1]: return []
	var basis = g.hud.lift_paths[1][0]
	if twin_basis!=basis:
		twin_basis = basis
		restart_paths = []
		var trial = s.simulation_copy()
		if not trial.fit(2,1): return []
		var local = cost_route(trial.simulation_copy(),5)
		trial.shift(false,g.island.pending_input())
		# A funded automatic order can start at the exact instant the
		# dome finishes. Compare both forks before either spends brass.
		var single = cost_route(trial.simulation_copy(),5)
		if not trial.swap_dome_press(): return []
		var twin = cost_route(trial,5)
		if is_finite(single.finish) and is_finite(twin.finish): restart_paths = [single,twin,local]
	return restart_paths

func recovery_twin(g):
	if not via_hub: return null
	var choices := recovery_routes(g)
	return choices[1] if choices else null

func trace_hub(g,p: Vector2):
	if g.pointer==p: return
	if via_hub:
		# Returning to the spare cancels the detour. Ignore the hub
		# crossed on that return stroke and keep the clutch in hand.
		if g.region==2 and p.distance_to(g.start+g.pair_shift)<=18 and not g.hub_hit(p,g.spare_pair,true):
			via_hub = false
		return
	if p==g.start: return
	if g.compound_pick:
		if g.region!=2 or g.state.press_cam or g.state.twin_press or not g.state.levels[1]: return
	elif not held or not g.state.can_borrow_die(g.region): return
	var hub: Vector2 = g.screen_point(g.island.districts.lines[g.region].origin)
	var contact := Geometry2D.get_closest_point_to_segment(hub,g.pointer,p)
	if g.hub_drop(contact) and contact.distance_to(hub)<clampf(320./g.zoom,16.,32.): via_hub = true

func cost_route(trial,id: int):
	var plan = trial.lift_path(trial,id)
	plan.balance = trial.brass
	if is_finite(plan.finish) and id==5 and trial.order==2:
		# The Starwatch gear staged the Orrery during the completion tick.
		plan.followup = trial.job_name(id)
		plan.ready = plan.finish+trial.funding_seconds(trial.drive)
	elif is_finite(plan.finish) and trial.planned_job()<0:
		var next: int = trial.followup_job(id-3)
		if next>=0:
			plan.followup = trial.job_name(next)
			plan.ready = plan.finish+trial.wait_for_purchase(next)
	return plan

func offer(g) -> Array:
	var site_id: int = g.region
	if not g.state.can_set_cam(site_id) or g.state.cam_slot(site_id): return []
	return g.hud.production.torque.action(g,9)

func pickup(g):
	held = offer(g) if g.spare_pair else []

func aimed(g,p: Vector2) -> bool:
	if not held or held!=offer(g) or not g.spare_pair or g.connected_drag!=g.region: return false
	if not Rect2(0,105,1280,599).has_point(p) or p.distance_to(g.start)<16: return false
	var slot: int = 3-g.spare_pair
	return g.port_at(p)==slot and not g.hub_hit(p,slot,true)

# An oblique view can put the winding ring over one of the two wheels.
# Pick only a center that wins the same hit test as the gesture.
func anchor(g,slot: int,pick: bool) -> Vector2:
	var line = g.island.districts.lines[g.region]
	var center: Vector2 = g.screen_point(line.ports[slot-1])
	var candidates := [center]
	for i in 2:
		candidates.append(g.screen_point(line.wheels[slot-1][i].global_position))
	# When a floating label covers both axles during an orbit, try
	# exposed spokes before withholding the cue for this frame.
	var radius: float = 208./g.zoom
	for direction in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
		candidates.append(center+direction*radius)
	for pos in candidates:
		if not Rect2(24,130,1232,548).has_point(pos): continue
		if g.port_at(pos)!=slot or g.hub_hit(pos,slot,true): continue
		if pick and (g.on_key(pos) or g.on_gate(pos) or g.on_dial_handle(pos) or g.hud.torque_panel().has_point(pos)): continue
		if pick and g.hud.target(pos) in ["cam1","cam2","restart","payment_pair","connecting"]: continue
		return pos
	return Vector2.INF

func guide(h) -> Array:
	var g = h.game
	if h.production.torque.pull.get("reduce",false) and g.pointer.y<180: return []
	if not g.region or g.inspecting or g.ledger or g.turning_rim or g.winding or g.panning or g.placing or g.bridge_connecting(): return []
	var s = g.state
	var action := offer(g)
	if not action: return []
	var pulling: bool = g.connected_drag!=0
	if pulling and action!=held: return []
	if pulling and g.hub_drop(g.pointer):
		if via_hub:
			return ["Release to fit   •   Keep dragging for Twin","Continue to "+h.PAIRS[s.couplings[g.region-1]-1]+" to press extra brass this lift",h.MINT]
		return []
	var target: int = s.couplings[g.region-1]
	var spare := 3-target
	var hover: bool = g.port_at(h.mouse)==spare and not g.hub_hit(h.mouse,spare)
	var intro: bool = not pulling and not hover and not dome_offer(h) and not s.overloaded() and warning(s,h.production.torque)<0
	if intro and (g.region<3 or s.progress(g.region+3)>.13 or g.dragging): return []
	var a := anchor(g,spare,true)
	var b := anchor(g,target,false)
	var visible := a.is_finite() and b.is_finite() and a.distance_to(b)>=44
	if not visible and not pulling: return []
	refresh(s,h.production.torque)
	if not paths.has(9) or is_inf(paths[9].finish): return []
	if not pulling and not hover and spare==1 and h.torque_lesson(s,g.region):
		h.draw_circle(a,18,h.INK,false,6,true)
		h.draw_circle(a,18,h.MINT,false,3,true)
		return ["Tap Reduction to restart   [1]","Or drag it onto Overdrive to schedule a second shift",h.MINT]
	if intro and current.finish-paths[9].finish<3.: return []
	var ready := aimed(g,g.pointer)
	var tint: Color = h.GOLD if ready else h.MINT
	if visible:
		var dir := a.direction_to(b)
		var start := a+dir*16
		var end := b-dir*18
		var show_hub: bool = routes and g.region==2 and (pulling or dome_offer(h))
		if (pulling and routes and via_hub) or show_hub:
			var hub: Vector2 = g.screen_point(g.island.districts.lines[g.region].origin)
			if show_hub and Rect2(32,136,1216,515).has_point(hub) and not h.torque_panel().grow(28).has_point(hub):
				h.draw_circle(hub,26,h.INK,true,-1,true)
				h.label(hub.x-26,hub.y+5,"Twin",15,h.GOLD,false,52)
			h.draw_circle(hub,27,h.INK,false,6,true)
			h.draw_circle(hub,27,h.GOLD,false,3,true)
			for point in [a,b]:
				var toward: Vector2 = hub.direction_to(point)
				if hub.distance_to(point)<=49: continue
				var left := hub+toward*27
				var right: Vector2 = point-toward*16
				h.draw_line(left,right,h.INK,6,true)
				h.draw_dashed_line(left,right,h.GOLD,2,5,true,true)
		if not via_hub and (not pulling or not ready):
			h.draw_line(start,end,h.INK,6,true)
			h.draw_dashed_line(start,end,tint,2,5,true,true)
			var head := PackedVector2Array([end-dir*9+dir.orthogonal()*5,end,end-dir*9-dir.orthogonal()*5])
			h.draw_polyline(head,h.INK,6,true)
			h.draw_polyline(head,tint,2,true)
		for point in [a,b]:
			var radius := 14. if point==a else 16.
			h.draw_circle(point,radius,h.INK,false,5,true)
			h.draw_circle(point,radius,tint,false,2,true)
	var result := outcome(h,paths[9])
	if brass>0: result += "   •   +%s brass"%h.amount(roundf(brass))
	var goal: String = "Drag "+h.PAIRS[spare-1]+" onto "+h.PAIRS[target-1]
	var job: Dictionary = s.jobs[site+3]
	var point := roundi(100.*(1.-job.handoff/job.angle))
	var sequence := "Reduction → Overdrive" if action[0]=="rig" else "Overdrive → Reduction"
	var tip := "Torque   •   "+sequence+" at %d%%   •   "%point+result
	if not visible:
		tip = "Zoom out to see both pairs   •   Esc cancels"
	if ready:
		goal = "Release to set the cam   •   "+result
		tip = "Torque   •   "+sequence+" at %d%%   •   Esc cancels"%point
	if pulling and routes and visible:
		if via_hub:
			tip = "Return to the spare gear for Single   •   Esc cancels" if g.region==2 else "Twin for this lift   •   Returns to Single   •   Esc cancels"
		else: tip = "Cross the hub for Twin this lift   •   More brass, more drag"
	if not pulling and visible and action[0]=="downshift" and is_finite(current.seconds):
		var stage: String = s.LIFTS[site-1][s.projects[site-1]][5]
		var countdown: String = h.duration_text(maxf(.1,current.seconds))
		tip = "%s in %s   •   Torque now, Reduction at %d%%"%[stage,countdown,point]
	return [goal,tip,tint]

func preview(g) -> bool:
	return aimed(g,g.pointer) and valid(g)

func valid(g) -> bool:
	if via_hub and not g.state.can_borrow_die(g.region): return false
	refresh(g.state,g.hud.production.torque)
	return paths.has(9) and is_finite(paths[9].finish)

# The loaded stage needs leverage. On a light return the faster
# output also drives the stamping roller.
func first_pair(s,region: int) -> int:
	return 1 if s.roller_stage(region) else 2

func stage_seconds(stage: int) -> float:
	return paths[9].seconds if stage==0 else paths[9].finish-paths[9].seconds

# The lanterns can turn even when the heavier dome will stall.
# A tap only programs the local pair. A drag also changes the main drive.
func dome_offer(h) -> bool:
	var g = h.game
	var s = g.state
	if g.region!=2 or g.connected_drag or g.winding or g.turning_rim or h.production.torque.opened: return false
	if s.jobs.size()!=1 or not s.can_borrow_die(2) or s.overloaded(): return false
	if h.quote_key.is_empty() or h.quote_key[0]!=2: return false
	refresh(s,h.production.torque)
	return routes.size()==2 and is_finite(routes[0].finish) and is_finite(routes[1].finish)

func draw_dome(h):
	var slot: int = h.game.state.couplings[1]
	var path = h.lift_paths[0][slot-1]
	var risk: bool = path.stop_percent==50
	var baseline: float = path.change_finish if risk else path.finish
	var wallet: float = path.change_brass if risk else path.finish_brass
	h.panel(23,107,301,292,h.INK,h.EDGE,16)
	if risk:
		var fmt: String = h.torque_format(path.stop_capacity,path.stop_need)
		h.label(41,137,"Dome stalls at 50%",19,h.GOLD,true)
		h.label(41,165,"At the dome   "+fmt%path.stop_capacity+" of "+fmt%path.stop_need+" N·m",16,h.WHITE)
	else:
		h.label(41,137,"Lanterns  →  Dome",19,h.WHITE,true)
		h.label(41,165,"Twin stamps more but adds drag",15,h.GOLD)
	h.draw_rect(Rect2(41,178,265,5),h.EDGE)
	h.draw_rect(Rect2(41,178,265*h.game.state.progress(5),5),h.MINT)
	h.draw_rect(Rect2(172,174,2,13),h.GOLD)
	h.label(41,209,h.PAIRS[2-slot] if risk else "Route",14,h.FAINT)
	h.label(139,209,"Finish",14,h.FAINT,false,76)
	h.label(218,209,"Brass left",14,h.FAINT,false,90)
	h.label(41,235,"Tap only" if risk else "Stay in gear",15,h.WHITE)
	h.label(139,235,h.duration_text(baseline) if is_finite(baseline) else "Stall",14,h.WHITE,false,76)
	h.label(218,235,h.balance(wallet) if is_finite(wallet) else "—",14,h.WHITE,false,90)
	for i in 2:
		var y := 262+i*27
		h.label(41,y,"Via Twin" if i else "Drag direct",15,h.GOLD if i else h.MINT)
		h.label(139,y,outcome(h,routes[i]),14,h.WHITE,false,76)
		h.label(218,y,h.balance(routes[i].balance),14,h.WHITE,false,90)
	h.draw_line(Vector2(41,304),Vector2(305,304),h.EDGE,2)
	h.label(23,328,"Drag "+h.PAIRS[2-slot]+" onto "+h.PAIRS[slot-1],16,h.MINT,false,301)
	h.label(23,351,"Torque now   •   Reduction at 50%" if slot==2 else "Overdrive now   •   Reduction at 50%",14,h.WHITE,false,301)
	var note := "Via hub adds Twin for this lift"
	if is_finite(routes[0].ready) and is_finite(routes[1].ready):
		var delta: float = routes[0].ready-routes[1].ready
		if absf(delta)>=.1:
			note = "Twin   •   "+h.purchase_cue(routes[0].followup,delta)
	h.label(23,379,note,14,h.GOLD,false,301)

func draw_recovery(h) -> bool:
	var g = h.game
	var choices := recovery_routes(g)
	if not choices: return false
	var s = g.state
	var direct = choices[0]
	var twin = choices[1]
	if not is_finite(direct.ready) or not is_finite(twin.ready): return false
	var docked: bool = g.hub_drop(g.pointer)
	var selected := 2 if docked else int(via_hub)
	var cap: float = s.drum_capacity(2,1,docked)
	var need: float = s.lift_weight(5)
	var fmt: String = h.torque_format(cap,need)
	h.panel(23,107,301,290,h.INK,h.EDGE,16)
	h.label(41,137,"Reduction alone" if docked else "Torque + Reduction",19,h.WHITE,true)
	h.label(41,161,"Drum "+fmt%cap+" N·m   •   Needs "+fmt%need,15,h.MINT)
	h.draw_line(Vector2(41,172),Vector2(305,172),h.EDGE,2)
	h.label(41,193,"Route",14,h.FAINT)
	h.label(122,193,"Dome",14,h.FAINT,false,80)
	h.label(205,193,"Orrery starts" if s.indexing_star() else "Orrery ready",14,h.FAINT,false,107)
	var best := minf(direct.ready,minf(twin.ready,choices[2].ready))
	for i in 3:
		var y := 218+27*i
		var chosen := i==selected
		if chosen: h.panel(34,y-18,279,25,h.PANEL,h.MINT,7)
		h.label(41,y,["Single","Twin","Hub only"][i],15,h.MINT if chosen else h.WHITE,true)
		h.label(122,y,h.duration_text(choices[i].finish),14,h.WHITE,false,80)
		var due: float = choices[i].ready
		h.label(205,y,h.duration_text(due) if is_finite(due) else "—",14,h.GOLD if due<best+.05 else h.WHITE,false,107)
	var delta: float = direct.ready-twin.ready
	var note := "Orrery ready at the same time"
	if absf(delta)>=.05:
		note = ("Twin" if delta>0 else "Single")+"   •   Orrery "+h.duration_text(absf(delta))+" sooner"
	h.label(23,302,note,15,h.GOLD,false,301)
	var gain := floori(twin.balance)-floori(direct.balance)
	h.label(23,323,"Twin adds %d brass by Dome finish"%gain,14,h.WHITE,false,301)
	h.draw_line(Vector2(41,335),Vector2(305,335),h.EDGE,2)
	var tip := "Return to Reduction for Single" if via_hub else "Cross the hub for Twin"
	h.label(23,358,"Continue to Overdrive for Twin" if docked and via_hub else tip,15,h.MINT,false,301)
	h.label(23,380,"Release here for Reduction alone" if docked else "Drop on Overdrive to engage",14,h.WHITE,false,301)
	return true

const DIE_PAD := Rect2(235,113,76,58)
var press_pick := []
var press_key := []
var press_until := 0
var presses := []

func press_offer(h) -> bool:
	var g = h.game
	if g.region!=2 or g.winding or g.turning_rim or h.production.torque.opened: return false
	if g.connected_drag and (not press_pick or g.moved): return false
	var s = g.state
	if not s.dome_press_available() or h.torque_lesson(s,2): return false
	var key := [s.get_instance_id(),s.phase_index(5),s.drive,s.twin_press,s.queued_winds,s.motor_torque(),
		s.drag(),s.bridge_gears.duplicate(),s.brass>=s.PROJECT_COSTS[1][2],s.forge_site,s.forge_stock,s.strike_at,s.reserve>0]
	if key!=press_key or Time.get_ticks_msec()>=press_until:
		press_key = key
		press_until = Time.get_ticks_msec()+200
		presses.clear()
		for i in 2:
			var fork = s.simulation_copy()
			if fork.twin_press!=bool(i): fork.swap_dome_press()
			presses.append(cost_route(fork,5))
	return is_finite(presses[0].ready) and is_finite(presses[1].ready)

func press_center(g) -> Vector2:
	var hub: Vector2 = g.screen_point(g.island.districts.lines[2].origin)
	if not Rect2(29,134,1222,539).has_point(hub) or Rect2(23,107,301,268).grow(28).has_point(hub): return Vector2.INF
	if g.on_key(hub) or g.on_gate(hub) or g.on_dial_handle(hub): return Vector2.INF
	return hub

func press_target(g,p: Vector2) -> Array:
	if not press_offer(g.hud): return []
	var pad := DIE_PAD.has_point(p)
	if not pad and p.distance_to(press_center(g))>25: return []
	return [g.state.get_instance_id(),g.state.phase_index(5),g.state.twin_press,pad]

func apply_press(g,pick: Array,p: Vector2):
	if pick!=press_target(g,p) or not g.state.swap_dome_press(): return
	g.play_sound(g.SHIFT)
	g.save()

# Sample the Brassworks yoke and retractable die directly. The two
# contact faces keep the same travel, recess and width ratio as the press.
func die_heights(press) -> Vector2:
	var zero: float = press.BED+press.DIE
	return (Vector2(press.ram.position.y,press.auxiliary.position.y)-Vector2.ONE*zero)*48.

func draw_dies(h,press):
	if not is_instance_valid(press.ram): return
	var faces := die_heights(press)
	h.panel(DIE_PAD.position.x,DIE_PAD.position.y,DIE_PAD.size.x,DIE_PAD.size.y,h.PANEL,h.GOLD if press_pick else h.EDGE,7,"dome_die")
	for x in [244,298]: h.draw_rect(Rect2(x,122,4,40),h.EDGE)
	for y in [119,161]: h.draw_rect(Rect2(241,y,64,4),h.GOLD)
	for i in 2:
		var x := 284 if i else 262
		var width := 15 if i else 20
		var y := 161.-faces[i]
		h.draw_rect(Rect2(x-3,123,6,y-129),h.FAINT)
		h.draw_rect(Rect2(x-width*.5,y-7,width,7),h.MINT if i else h.GOLD)
		h.draw_rect(Rect2(x-width*.5,y-2,width,2),h.WHITE)

func draw_press(h):
	var g = h.game
	var s = g.state
	var price: int = s.PROJECT_COSTS[1][2]
	var active := int(s.twin_press)
	var chosen = presses[active]
	h.panel(23,107,301,268,h.INK,h.EDGE,16)
	draw_dies(h,g.island.press)
	h.label(41,137,"Orrery fund",19,h.GOLD,true)
	h.label(41,162,"%s / %s brass"%[h.balance(s.brass),h.balance(price)],16,h.WHITE)
	h.draw_rect(Rect2(41,175,265,6),h.EDGE)
	h.draw_rect(Rect2(41,175,265*clampf(chosen.balance/price,0,1),6),h.GOLD)
	h.draw_rect(Rect2(41,175,265*clampf(s.brass/price,0,1),6),h.MINT)
	h.label(41,206,"At dome finish   •   "+h.balance(chosen.balance)+" brass",14,h.GOLD)
	h.label(41,232,"Press",14,h.FAINT)
	h.label(121,232,"Lift ends",14,h.FAINT,false,87)
	h.label(208,232,"Auto start" if s.indexing_star() else "Orrery ready",14,h.FAINT,false,104)
	for i in 2:
		var y := 257+i*32
		var color: Color = h.MINT if i==active else h.WHITE
		if i==active: h.panel(34,y-20,279,29,h.PANEL,color,7)
		h.label(41,y,"Twin" if i else "Single",15,color)
		h.label(121,y,h.duration_text(presses[i].finish),14,color,false,87)
		h.label(208,y,h.duration_text(presses[i].ready),14,color,false,104)
	var hub := press_center(g)
	if hub.is_finite():
		h.draw_circle(hub,25,h.PANEL if press_pick else h.INK,true,-1,true)
		h.draw_circle(hub,25,h.GOLD if active else h.MINT,false,2,true)
		h.label(hub.x-25,hub.y+5,"Twin" if active else "Single",13,h.WHITE,false,50)
		h.label(23,326,"Tap hub for "+("Single" if active else "Twin"),16,h.MINT,false,301)
	else:
		h.label(23,326,"Tap the press above for "+("Single" if active else "Twin"),15,h.MINT,false,301)
	var note := "Twin releases at dome finish" if active else "Twin trades speed for more brass"
	if s.cam_slot(2): note = "Reduction in "+h.duration_text(chosen.seconds)+"   •   50%"
	h.label(23,354,note,14,h.FAINT,false,301)

func draw_sequence(h,s,spec: Array):
	var path = paths[9]
	var id := site+3
	var first := first_pair(s,site)
	var point := roundi(100.*(1.-s.jobs[id].handoff/s.jobs[id].angle))
	h.label(40,137,"Torque   •   Shift at %d%%"%point,19,h.GOLD,true)
	h.label(40,161,"Drum N·m",14,h.FAINT)
	h.label(137,161,"Available",14,h.FAINT,false,91)
	h.label(228,161,"Needs",14,h.FAINT,false,85)
	for stage in 2:
		var y := 187+stage*54
		var slot := first if stage==0 else 3-first
		var need: float = s.lift_weight(id,spec[1+stage*2])
		var available: float = s.drum_capacity(site,slot,false) if stage==0 else chime_torque
		h.label(40,y,spec[4+stage],16,h.WHITE,true)
		h.label(40,y+19,h.PAIRS[slot-1],14,h.GOLD)
		h.label(137,y,"%.2f"%available,16,h.MINT if available>need else h.CORAL,false,91)
		h.label(228,y,"%.2f"%need if need else "Light",16,h.WHITE,false,85)
		h.label(137,y+19,h.duration_text(stage_seconds(stage)),14,h.FAINT,false,91)
	if routes:
		h.label(40,285,"Press",14,h.FAINT)
		h.label(120,285,"Finish",14,h.FAINT,false,88)
		h.label(210,285,"Brass left",14,h.FAINT,false,100)
		for i in 2:
			var y := 308+23*i
			var tint: Color = h.MINT if i==int(via_hub) else h.WHITE
			h.label(40,y,"Twin" if i else "Single",15,tint,true)
			h.label(120,y,outcome(h,routes[i]),15,tint,false,88)
			h.label(210,y,h.balance(routes[i].balance),15,tint,false,100)
		h.draw_line(Vector2(41,342),Vector2(305,342),h.EDGE,2)
		if is_finite(routes[0].ready) and is_finite(routes[1].ready):
			h.label(23,364,"Time to fund "+routes[0].followup,14,h.GOLD,false,301)
			h.label(23,384,"Single "+h.duration_text(routes[0].ready)+"   •   Twin "+h.duration_text(routes[1].ready),14,h.WHITE,false,301)
		else:
			h.label(23,364,"Twin uses the second die",14,h.GOLD,false,301)
			h.label(23,384,"Single resumes after the lift",14,h.WHITE,false,301)
		return
	h.label(23,288,"Starting torque in N·m",14,h.FAINT,false,301)
	h.draw_line(Vector2(41,301),Vector2(305,301),h.EDGE,2)
	h.label(40,327,"As fitted",16,h.WHITE)
	h.label(159,327,outcome(h,current),16,h.CORAL if is_inf(current.finish) else h.WHITE,false,142)
	h.label(40,354,"Timed shift",16,h.MINT,true)
	h.label(159,354,h.duration_text(path.finish),17,h.MINT,true,142)
	var reward := "+%s brass from stamping"%h.amount(roundf(brass)) if brass>0 else "Reduction   •   "+str(spec[5])
	h.label(23,381,reward,15,h.GOLD,false,301)
