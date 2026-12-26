extends RefCounted
## Drag a spare drive pair in Overview. Each route ends at the later
## of the two district stops, with the actual balance at that stop.
const TITLES := ["As funded","Windmill","Queue"]
var key := []
var until := 0
var rows := []
var hint := ""

func opening(g) -> bool:
	return not g.region and g.map_project>=0 and g.spare_pair>0 and g.connected_drag in [3,4] and g.state.jobs.is_empty() and g.map_ready(g.connected_drag) and g.map_buildable(7-g.connected_drag)

func enabled(g) -> bool:
	return g.state.clutch_fitted() and g.state.bridge_gears.size()<3 and (opening(g) or g.queue_bridge()!=0)

func card(i: int) -> Rect2:
	return Rect2(159+i*324,569,314,125)

func hub(g) -> Vector2:
	var p: Vector2 = g.hud.production.gears.windmill(g,true)
	if p.y>513 or not p.is_finite(): return Vector2.INF
	for id in [3,4]:
		if g.hud.bridge_part(p,id)>=0: return Vector2.INF
	return p

func target(g,p: Vector2) -> int:
	if not enabled(g) or p.distance_to(g.start)<9: return -1
	for i in 3:
		if card(i).has_point(p): return i
	if p.distance_to(hub(g))<46: return 1
	return -1

func update(g):
	var s = g.state
	var id: int = g.connected_drag
	var slot: int = g.spare_pair
	var active := 7-id
	var planning := opening(g)
	var stamp := [planning,id,slot,s.drive,s.couplings[active-1],s.cam_slot(active),s.projects[2],s.projects[3],s.bridge_gears.size(),s.brass>=s.lift_price(id+3)]
	if key==stamp and Time.get_ticks_msec()<until: return
	key = stamp
	until = Time.get_ticks_msec()+180
	rows.clear()
	for route in 3: rows.append(s.pair_route(id,slot,route) if planning else s.bridge_route(id,slot,route))
	hint = ""
	if not rows[1].get("fine",false):
		var other: Dictionary = s.pair_route(id,3-slot,1) if planning else s.bridge_route(id,3-slot,1)
		if other.get("fine",false): hint = "Try "+g.hud.PAIRS[2-slot]
		elif rows[1].is_empty(): hint = "Too little travel left"
		elif not is_finite(rows[1].finish): hint = "Drive would stall"
		else: hint = "Too few shared turns"

func draw(h):
	var g = h.game
	if not enabled(g): return
	update(g)
	var hover := target(g,g.pointer)
	if hover<0 and not opening(g):
		if g.map_drop(g.pointer): hover = 0
		elif g.queue_drop(g.pointer): hover = 2
	var p := hub(g)
	if p.is_finite():
		var tint: Color = h.CORAL if hint else h.GOLD if hover==1 else h.MINT
		h.ring(p,40,tint)
		h.panel(p.x-56,p.y+40,112,27,h.INK,tint,10)
		h.label(p.x-56,p.y+59,"Windmill",16,tint,true,112)
	for i in 3:
		var b := card(i)
		var x := b.position.x
		var y := b.position.y
		var row: Dictionary = rows[i]
		var possible := is_finite(row.get("finish",INF))
		var blocked := i==1 and not hint.is_empty()
		var tint: Color = h.CORAL if blocked or not possible else h.GOLD if i==hover else h.MINT
		h.panel(x,y,314,b.size.y,h.PANEL if i==hover else h.INK,tint,14)
		h.label(x,y+26,TITLES[i],19,tint,true,314)
		if blocked or not possible:
			h.label(x,y+55,hint if blocked else "Drive would stall",17,h.WHITE,false,314)
			h.label(x,y+81,"Precision unavailable" if blocked else "Check torque",16,h.FAINT,false,314)
			continue
		if i==2 and absf(rows[0].get("finish",INF)-row.finish)<.01 and absf(rows[0].brass-row.brass)<.01 and rows[0].gears==row.gears:
			h.label(x,y+54,"Same result at this rate",17,h.WHITE,false,314)
			h.label(x,y+83,"Keeps the lifts separate",16,h.FAINT,false,314)
			continue
		if opening(g):
			var price: int = g.state.lift_price(g.connected_drag+3)
			if i==1: price += g.state.lift_price(10-g.connected_drag)
			var start := "Now" if row.wait<.1 else "Start in "+str(h.duration_text(row.wait))
			h.label(x,y+51,"%s   •   %d brass"%[start,price],16,h.FAINT,false,314)
		else:
			h.label(x,y+51,["Start when funded","Start at the mark","Start after the lift"][i],16,h.FAINT,false,314)
		y += 24
		h.label(x,y+55,"Both in %s   •   %s left"%[h.duration_text(row.finish),h.balance(row.brass)],17,h.WHITE,false,314)
		var prize := "No gear" if not row.gears else "+1 gear" if row.gears==1 else "+%d gears"%row.gears
		if row.fine: prize = "Precision   +3 N·m or +20% brass"
		h.label(x,y+81,prize,16,h.GOLD if row.fine else h.FAINT,true,314)

# The gold marker closes on the release angle. Once the second drum
# engages, the enamel segments track shared travel, even during a stall.
func gauge(h):
	var g = h.game
	var s = g.state
	if g.region or g.ledger or g.dragging or g.inspecting or h.production.opened: return
	if not s.clutch_fitted() or s.bridge_gears.size()>=3: return
	var armed: bool = s.cut_order()
	if not armed and not (s.jobs.has(6) and s.jobs.has(7)): return
	if g.flight and g.flight.is_running(): return
	var p := hub(g)
	if not p.is_finite(): return
	var tint: Color = h.GOLD if armed else h.MINT
	var index: int = s.bridge_gears.size()
	var amount: float = s.matching_angle/TAU/s.GEAR_TURNS[index]
	var note := "Cutting   %d%%"%floori(100*amount)
	var count: int = roundi(s.GEAR_TURNS[index]*12)
	if armed:
		var remaining: float = s.cut_delay(s.queued_after(),s.ordered_slot)
		amount = clampf(1.-remaining/TAU,0.,1.)
		note = "Start in %.2f turns"%(remaining/TAU) if is_finite(remaining) else "Drum paused"
		count = 12
	elif not s.matching_ratio(): note = "Cut paused"
	h.draw_arc(p,44,0,TAU,64,h.INK,12,true)
	for i in count:
		var a := TAU*i/count-PI/2
		var b := a+TAU/count
		h.draw_arc(p,44,a+.027,b-.027,6,tint if i<floori(amount*count) else h.EDGE,7,true)
	h.draw_circle(p+Vector2.UP.rotated(amount*TAU)*44,5,tint,true,-1,true)
	var x := clampf(p.x-87,10,1096)
	h.panel(x,p.y+52,174,32,h.INK,tint,11)
	h.label(x,p.y+74,note,16,tint,true,174)

# Only the matching tab accepts a sequence. Keeping it outside the
# playfield prevents a missed hub or a moving lift from buying a series.
func district_offer(g) -> bool:
	var id: int = g.connected_drag
	return not g.region and id in [3,4] and g.map_project>=0 and g.spare_pair>0 and g.map_ready(id) and g.state.jobs.is_empty() and g.map_project<g.state.PROJECTS[id-1].size()-1

func district_tab(id: int) -> Rect2:
	return Rect2(884+176*(id-3),724,168,41)

func district_drop(g,p: Vector2) -> bool:
	return district_offer(g) and p.distance_to(g.start)>=9 and district_tab(g.connected_drag).has_point(p)

var district_menu := false
var run_stamp := []
var run_until := 0
var forecast := {}
var other_path := {}

func stop_box(step: int, first: int) -> Rect2:
	var width := 836./(4-first)
	return Rect2(222+(step-first)*width,565,width-4,65)

# Only a deliberate drop on a supplier reserves equipment. The tab and
# individual project stops always keep the player's existing setup.
var supplied := {}
var alternatives := {}
var baseline := INF
const Supply = preload("res://kingdom.gd").Supply

func supply_box(kind: int) -> Rect2:
	if kind==Supply.BOTH: return Rect2(204,328,872,60)
	return Rect2(204+440*(kind-1),396,432,112)

func supply_at(g,p: Vector2) -> int:
	if not district_menu or not district_offer(g): return 0
	for kind in [Supply.BEARINGS,Supply.AIRSHIP,Supply.BOTH]:
		if supply_box(kind).has_point(p) and g.state.can_supply(g.connected_drag,4,kind): return kind
	return 0

# Keep the comparison on four stops even when the pointer crosses a
# shorter itinerary. Freight can cost more time than it saves.
func supply_result(h,plan: Dictionary) -> String:
	if not is_finite(plan.finish): return "Stall at "+plan.stop
	var delta: float = baseline-plan.finish
	var gain := "Avoids stall"
	if is_finite(delta):
		gain = "Same time" if absf(delta)<.1 else h.duration_text(absf(delta))+(" sooner" if delta>0 else " later")
	return "All lifts   "+h.duration_text(plan.finish)+"   •   "+gain

func draw_both(h,id: int,chosen: int):
	var s = h.game.state
	var plan: Dictionary = supplied[Supply.BOTH]
	var b := supply_box(Supply.BOTH)
	var fee: int = s.freight_price(s.PROJECT_COSTS[id-1][s.heavy_step(id,4)])
	var tint: Color = h.GOLD if chosen==Supply.BOTH else h.MINT
	if not is_finite(plan.finish): tint = h.CORAL
	h.panel(b.position.x,b.position.y,b.size.x,b.size.y,h.INK,tint,16)
	h.production.rollers.bearing(h,Vector2(241,358),h.production.rollers.phase(s,s.bearing_site))
	h.production.rollers.weight(h,Vector2(296,358))
	h.label(336,365,"Bearings + airship   •   Pay %d brass"%fee,19,tint,true)
	h.label(706,365,supply_result(h,plan),17,h.CORAL if plan.finish>baseline+.1 else h.WHITE,false,354)

func draw_supply(h,id: int,kind: int,chosen: int):
	var s = h.game.state
	var b := supply_box(kind)
	var flight: bool = kind==s.Supply.AIRSHIP
	var tip := "Skyport 3 unlocks airlifts" if flight else "Brassworks 4 casts bearings"
	var title := "Airship   •   Half the weight" if flight else "Bearings   •   Half the friction"
	if s.bearing_site==id and not flight: tip = "Already fitted to "+s.REGIONS[id]
	var result := ""
	var tint: Color = h.GOLD if chosen==kind else h.MINT
	if supplied.has(kind):
		var plan: Dictionary = supplied[kind]
		if flight:
			var step: int = s.heavy_step(id,4)
			tip = "Pay %d brass at %s"%[s.freight_price(s.PROJECT_COSTS[id-1][step]),s.PROJECTS[id-1][step]]
		elif s.bearing_site: tip = "Move set from "+s.REGIONS[s.bearing_site]+"   •   Free"
		elif s.lends_race(): tip = "Borrow from Skyport   •   Slower jack"
		else: tip = "Fit from Brassworks   •   Free"
		result = supply_result(h,plan)
		if not is_finite(plan.finish): tint = h.CORAL
	else:
		tint = h.FAINT
		if flight and s.deployment_ready(0): tip = "No heavy lift remaining"
	h.panel(b.position.x,396,432,112,h.INK,tint,16)
	var icon := b.position+Vector2(38,55)
	if flight: h.production.rollers.weight(h,icon)
	else: h.production.rollers.bearing(h,icon,h.production.rollers.phase(s,s.bearing_site))
	var x := b.position.x+77
	h.label(x,428,title,19,tint,true)
	h.label(x,459,tip,16,h.WHITE)
	h.label(x,488,result,16,h.CORAL if supplied.has(kind) and supplied[kind].finish>baseline+.1 else tint)

func limit_at(g,p: Vector2) -> int:
	if not district_menu or not district_offer(g): return 0
	if district_drop(g,p) or supply_at(g,p): return 4
	for step in range(g.map_project,4):
		if stop_box(step,g.map_project).has_point(p): return step+1
	return 0

func draw_district(h):
	var g = h.game
	var s = g.state
	var id: int = g.connected_drag
	var slot: int = g.spare_pair
	var selected := limit_at(g,g.pointer)
	var limit := selected if selected else 4
	var chosen := supply_at(g,g.pointer)
	var stamp := [id,slot,limit,s.bearing_site,s.levels.duplicate(),s.drive,s.projects.duplicate(),s.bridge_gears.duplicate(),s.press_cam,s.twin_press,s.queued_winds]
	if run_stamp!=stamp or Time.get_ticks_msec()>=run_until:
		run_stamp = stamp
		run_until = Time.get_ticks_msec()+300
		supplied.clear()
		alternatives.clear()
		supplied[Supply.NONE] = s.district_path(id,slot,limit)
		baseline = supplied[Supply.NONE].finish if limit==4 else s.district_path(id,slot).finish
		for kind in [Supply.BEARINGS,Supply.AIRSHIP,Supply.BOTH]:
			if s.can_supply(id,4,kind):
				supplied[kind] = s.district_path(id,slot,4,kind)
		var other_limit: int = s.projects[6-id]+limit-g.map_project
		other_path = s.district_path(7-id,slot,other_limit) if other_limit<=4 else {}
	forecast = supplied[chosen]
	if not alternatives.has(chosen):
		alternatives[chosen] = s.district_path(id,3-slot,limit,chosen)
	if supplied.has(Supply.BOTH): draw_both(h,id,chosen)
	draw_supply(h,id,s.Supply.BEARINGS,chosen)
	draw_supply(h,id,s.Supply.AIRSHIP,chosen)
	var possible := is_finite(forecast.get("finish",INF))
	var color: Color = h.GOLD if possible else h.CORAL
	var x := 204
	h.panel(x,516,872,182,h.INK,color,18)
	var cost: String = "%d brass total"%forecast.price if possible else "Stall at "+forecast.stop
	h.label(x,549,"%s   •   %s"%[s.REGIONS[id],cost],18,color,true,344)
	for pair in [1,2]:
		var route: Dictionary = forecast if slot==pair else alternatives[chosen]
		var time: String = h.duration_text(route.finish) if is_finite(route.finish) else "Stall"
		var tint: Color = h.GOLD if pair==slot else h.WHITE
		if not is_finite(route.finish): tint = h.CORAL
		var left: int = x+344+254*(pair-1)
		if slot==pair: h.panel(left,524,250,34,Color("14433f"),tint,10)
		h.label(left,548,"%s [%d]   •   %s"%[h.PAIRS[pair-1],pair,time],17,tint,true,250)
	for step in range(g.map_project,4):
		var b := stop_box(step,g.map_project)
		var i: int = step-g.map_project
		var tint: Color = color if step+1==selected else h.MINT if step<limit else h.FAINT
		h.panel(b.position.x,b.position.y,b.size.x,b.size.y,h.PANEL,tint,10)
		h.label(b.position.x,591,s.PROJECTS[id-1][step],17,tint,true,b.size.x)
		var t := "Later" if step>=limit else "Stopped"
		if i<forecast.stops.size(): t = h.duration_text(forecast.stops[i])
		h.label(b.position.x,616,t,16,h.WHITE,false,b.size.x)
	if not possible:
		var tip := "Choose an earlier stop or change the main drive [X]"
		if is_finite(alternatives[chosen].finish): tip = "Switch to %s [%d] to finish this route"%[h.PAIRS[2-slot],3-slot]
		h.label(x,670,tip,18,h.WHITE,false,872)
		return
	var reward := "At finish   •   %.1f N·m motor   •   %.1f brass/s   •   %s brass left"%[forecast.torque,forecast.rate,h.balance(forecast.brass)]
	h.label(x,657,reward,18,h.GOLD,false,872)
	var comparison := "One district at a time   •   No shared turns for bridge gears"
	if chosen:
		comparison = "Current equipment   •   "+(h.duration_text(baseline) if is_finite(baseline) else "Stalls")+"   •   Times include saving for freight"
	elif is_finite(other_path.get("finish",INF)):
		comparison = "Same pair at %s   •   %s   •   %.1f N·m   •   %.1f brass/s"%[s.REGIONS[7-id],h.duration_text(other_path.finish),other_path.torque,other_path.rate]
	var faster: float = forecast.finish-alternatives[chosen].finish
	if faster>=1.:
		comparison = "%s [%d] saves %s   •   Drum capacity now   %.1f → %.1f N·m"%[
			h.PAIRS[2-slot],3-slot,h.duration_text(faster),s.drum_capacity(id,slot),s.drum_capacity(id,3-slot)]
	h.label(x,683,comparison,16,h.WHITE,false,872)


const LIVE_PANEL := Rect2(24,110,320,202)
var live_stamp := []
var live_until := 0
var live_paths := []
var pending_paths := []
var snapshot


func live(g) -> bool:
	var s = g.state
	if not s.live_district() or g.region or g.ledger or g.inspecting or g.dragging or g.connected_drag: return false
	if not g.hud.production.available(g) or g.hud.production.opened or g.hud.production.torque.opened: return false
	return true

func live_key(s,choice: int) -> String:
	var site: int = s.live_district()
	return "district_%d_%d_%d_%d"%[site,s.projects[site-1],s.phase_index(site+3),choice]

# Leave the active bridge clear in the opening camera pose.
func live_panel(s) -> Rect2:
	var site: int = s.live_district()
	var box := LIVE_PANEL
	if site==1: box.position.x = 936
	if s.can_set_cam(site): box.size.y += 59
	return box

func live_cell(choice: int, x := 24.) -> Rect2:
	return Rect2(x+125+95*int(choice>2),168+54*((choice-1)%2),90,50)

# Use the same loaded finish estimates as the buttons. A timed shift
# changes the starting pair immediately, then flips it at the chime.
func drum_preview(s,site: int,choice: int,finish: float,button := false) -> String:
	var slot := (choice-1)%2+1
	var before: float = s.drum_capacity(site,s.output_slot(site))
	var after: float = s.drum_capacity(site,slot,choice>2)
	var effect := "Tap to shift"
	if button: effect = "Tap below"
	elif not is_finite(finish):
		effect = "Stalls later" if after>s.lift_weight(site+3) else "Too little torque"
	elif s.overloaded(): effect = "Tap to restart"
	elif after>before: effect = "More torque"
	elif after<before: effect = "Less torque"
	return effect+"   •   %.1f → %.1f N·m"%[before,after]

func draw_live(h) -> String:
	var g = h.game
	if not live(g): return ""
	var s = g.state
	var site: int = s.live_district()
	var current: int = s.output_slot(site)+2*int(s.drive)
	var job: Dictionary = s.jobs.get(site+3,{})
	var key := [s.get_instance_id(),site,s.projects[site-1],s.district_run,s.district_limit,current,s.order,
		s.bearing_site,s.district_delivery,s.queued_winds,s.reserve>0,s.spring_burst,s.stall_torque(),s.phase_index(site+3),s.overloaded(),
		job.has("flight"),job.has("airlift"),s.cam_slot(site),s.press_cam,s.twin_press,s.bridge_gears.duplicate(),s.precision_mask,s.sun_die,s.sun_rollers,s.star_rollers]
	# Publish four estimates from the same instant. A mechanical change
	# needs immediate feedback, routine refreshes can span four frames.
	var changed := live_stamp!=key
	if changed or (not snapshot and Time.get_ticks_msec()>=live_until):
		live_stamp = key
		live_until = Time.get_ticks_msec()+300
		snapshot = s.simulation_copy()
		pending_paths = []
	while snapshot:
		var i := pending_paths.size()
		pending_paths.append(snapshot.district_alternative(1+i%2,i>=2))
		if pending_paths.size()==4:
			live_paths = pending_paths
			snapshot = null
		if not changed: break
	var now: float = live_paths[current-1].finish
	var best := current
	for i in 4:
		if live_paths[i].finish<live_paths[best-1].finish: best = i+1
	var fastest: float = live_paths[best-1].finish
	var timed: bool = s.can_set_cam(site)
	var armed: bool = timed and s.cam_slot(site)!=0
	var cam_start := current
	if timed and not armed:
		for i in 4:
			if live_paths[i].timed<live_paths[cam_start-1].timed: cam_start = i+1
	var eta_timed: float = live_paths[cam_start-1].timed if timed and not armed else now
	var suggest_cam := timed and not armed and eta_timed+.5<fastest
	var preview := 0
	var box := live_panel(s)
	var x := box.position.x
	h.panel(x,box.position.y,box.size.x,box.size.y,h.INK,h.EDGE,16)
	var title: String = "Through "+s.PROJECTS[site-1][s.district_limit-1] if s.district_run else s.job_name(site+3)
	var load_nm: float = s.drum_load(site)
	if load_nm>0 and not s.district_run: title += "   •   Load %.1f N·m"%load_nm
	h.label(x,135,title,17,h.WHITE,true,320)
	h.label(x+4,159,"Drum max",14,h.FAINT,false,120)
	for i in 2:
		h.label(x+125+i*95,159,["Torque","Speed"][i],15,h.GOLD if i==int(s.drive) else h.WHITE,false,90)
		h.label(x+4,198+i*54,"%s [%d]"%[h.PAIRS[i],i+1],15,h.GOLD if s.output_slot(site)==i+1 else h.WHITE,true,120)
	for choice in range(1,5):
		var b := live_cell(choice,x)
		if not s.order and b.has_point(h.mouse) and choice!=current: preview = choice
		var slot := (choice-1)%2+1
		var finish: float = live_paths[choice-1].finish
		var color: Color = h.GOLD if choice==current else h.MINT
		if not is_finite(finish): color = h.CORAL
		var eta: String = h.duration_text(finish) if is_finite(finish) else "Stall"
		if timed and not is_finite(finish) and live_paths[choice-1].stop_percent>0:
			eta = "Stall %d%%"%live_paths[choice-1].stop_percent
		var fill: Color = Color("43321b") if choice==current else Color("10574e") if choice==best and fastest+1.<now and not suggest_cam else h.PANEL
		h.panel(b.position.x,b.position.y,90,50,fill,color,10,live_key(s,choice))
		h.label(b.position.x,b.position.y+21,eta,16,color,true,90)
		h.label(b.position.x,b.position.y+41,"%.1f N·m"%s.drum_capacity(site,slot,choice>2),14,h.WHITE,false,90)
	var tip := "Tap a time to change gears"
	if not is_finite(fastest) and not suggest_cam: tip = "All stall   •   Check torque above"
	elif fastest+1.<now and not suggest_cam:
		var pick := "Speed" if best>2 else "Torque"
		pick += " + "+h.PAIRS[(best-1)%2]
		tip = "Tap "+pick+("   •   Save "+h.duration_text(now-fastest) if is_finite(now) else " to restart")
	elif s.order and s.brass<s.order_price(): tip = "Saving %s / %d brass"%[h.balance(s.brass),s.order_price()]
	if not s.order and not g.map_reduction(site) and not g.island.districts.deploying.has(site) and not (g.flight and g.flight.is_running()):
		var spare: int = 3-s.output_slot(site)
		var hovered: bool = h.bridge_part(h.mouse,site)==spare and is_same(h.target(h.mouse),"visit"+str(site))
		var better: bool = (best-1)%2+1==spare and fastest+1.<now
		if (hovered or better) and guide_spare(h,site,spare) and hovered:
			tip = "Drag "+h.PAIRS[spare-1]+" to the hub"
	var cue: Color = h.WHITE
	if timed:
		var pct := roundi(100*s.LIFTS[site-1][s.projects[site-1]][2])
		if armed or is_finite(eta_timed):
			var code := 9 if armed else cam_start+4
			var tint: Color = h.GOLD if armed else h.MINT
			var line := "Torque" if cam_start<=2 else "Speed"
			line += " + %s → %s at %d%%"%[h.PAIRS[(cam_start-1)%2],h.PAIRS[cam_start%2],pct]
			var action := "Armed   •   Tap to cancel" if armed else "Set timed shift"
			if suggest_cam:
				if s.overloaded(): action = "Restart with timed shift"
				elif not is_finite(now): action = "Prevent stall"
			action += "   •   "+(h.duration_text(eta_timed) if is_finite(eta_timed) else "Stall")
			h.panel(x+10,307,300,54,Color("10574e") if suggest_cam else h.PANEL,tint,10,live_key(s,code))
			h.label(x+10,328,action,16,tint,true,300)
			h.label(x+10,349,line,14,h.WHITE,false,300)
			if armed and is_finite(now) and now<=fastest+1.:
				var spec: Array = s.LIFTS[site-1][s.projects[site-1]]
				var aims := ["Torque","Speed"] if s.cam_slot(site)==2 else ["Speed","Torque"]
				tip = "%s for %s   •   %s for %s"%[aims[0],spec[4].to_lower(),aims[1],spec[5].to_lower()]
			if suggest_cam:
				if s.overloaded():
					tip = drum_preview(s,site,cam_start,eta_timed,true)
				elif not is_finite(now) and live_paths[current-1].stop_percent==pct:
					tip = "At %d%%   •   %.1f → %.1f N·m"%[pct,live_paths[current-1].stop_capacity,live_paths[cam_start-1].change_torque]
				elif not is_finite(now):
					tip = "Tap below to shift before the stall"
				else:
					tip = "Tap below   •   Save "+h.duration_text(now-eta_timed)
				cue = h.MINT
		else:
			h.label(x,340,"Timed shift would stall",15,h.CORAL,false,320)
	if preview:
		var finish: float = live_paths[preview-1].finish
		tip = drum_preview(s,site,preview,finish)
		cue = h.MINT if is_finite(finish) else h.CORAL
	h.label(x,296,tip,14,cue,false,320)
	# Register after the cells so gaps never pick a building underneath.
	h.hits["district_panel"] = box
	if g.star_restart_ready() and g.star_restart_hub().is_finite(): return ""
	# Point to the double downshift only when it improves loaded finish
	# time, with a reachable spare and a separate, visible selector.
	if current!=4 or best!=1 or fastest+1.>=now or not is_finite(fastest): return ""
	if s.order or s.district_run or armed or g.island.districts.deploying.has(site) or (g.flight and g.flight.is_running()): return ""
	if not h.production.torque.slow(s) and is_finite(now): return ""
	var spare: Vector2 = h.recovery_origin(site)
	if not spare.is_finite() or not guide_spare(h,site,1) or not h.mark_selector(): return ""
	h.recovery_arrow(spare)
	return "Drag Reduction along arrow for %.1f N·m"%s.drum_capacity(site,1,false)

func guide_spare(h,site: int,slot: int) -> bool:
	var g = h.game
	if not h.branch_grip(site): return false
	var line = g.island.districts.lines[site]
	var center: Vector2 = g.screen_point(line.wheels[slot-1][0].global_position)
	if not is_same(h.target(center),"visit"+str(site)) or h.bridge_part(center,site)!=slot: return false
	var outline: PackedVector2Array = h.pair_outline(line,slot-1)
	for p in outline:
		if not Rect2(0,105,1280,598).has_point(p) or (not g.state.shared_drive() and live_panel(g.state).has_point(p)): return false
	h.draw_polyline(outline,h.INK,5,true)
	h.draw_polyline(outline,h.MINT,2,true)
	h.shared_hub(line,h.GOLD)
	return true
