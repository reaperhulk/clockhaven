extends RefCounted
## Compare at the same shaft. A drum's starting torque is a separate
## measurement, after the local reduction and the other running lifts.
const TAB := Rect2(484,68,370,27)
const PANEL := Rect2(382,104,516,527)
var lift = preload("res://lift_advice.gd").new()
var priority = preload("res://bridge_priority.gd").new()
var opened := false
var down := -1
var offer := []
var recommended := -1

func row(i: int) -> Rect2:
	return Rect2(399,219+68*i,482,62)

func slow(s) -> bool:
	if not s.jobs and not s.north_left: return false
	# A lift can be slow under drag even with plenty of starting torque.
	return s.gravity()>=.65*s.shaft_capacity(s.drive) or s.steady_speed(s.drive)<s.FREE_SPEED*.35

# Use loaded output speeds. A downshift that slows the drum or leaves
# the shaft stalled is never offered as the immediate fix.
func remedy(g) -> int:
	var s = g.state
	if s.shared_drive():
		priority.refresh(s)
		var options := {}
		var site: int = priority.best_reduction()
		if s.drive: options[0] = priority.shifted
		if site: options[reduction_action(s,site)] = priority.reduced[site]
		if action_for_lift(s,0,2): options[2] = priority.wound
		for id in [3,4]: options[id+3] = priority.routes[id]
		var best: float = priority.routes[0].finish
		var pick := -1
		for i in options:
			var finish: float = options[i].finish
			if finish+.25<best:
				best = finish
				pick = i
		return pick
	if lift.active(s):
		lift.refresh(s,self)
		var best: float = lift.current.finish
		var pick := -1
		# Only highlight free interventions that bring completion forward.
		for i in [0,1,8,2]:
			if not lift.paths.has(i): continue
			if i==8 and (not s.drive or s.couplings[lift.site-1]!=2 or s.cam_slot(lift.site)): continue
			var finish: float = lift.paths[i].finish
			if finish+.25<best:
				best = finish
				pick = i
		return pick
	if s.drive and s.steady_speed(false)>s.steady_speed(true)*s.ratio(true): return 0
	var site := drum(g)
	if site and s.hoist_speed(site,1)>s.hoist_speed(site,2): return 1
	if s.overloaded(): return -1
	if s.wind_slots() and not s.reserve and not s.queued_winds: return 2
	return -1

func advice(g,i: int) -> String:
	var s = g.state
	match i:
		0: return "X for Torque   %.1f → %.1f N·m"%[s.shaft_capacity(true),s.shaft_capacity(false)]
		1,REDUCE_TIDE,REDUCE_CLOUD: return "Fit Reduction at "+s.REGIONS[drum(g)]
		2: return "Wind for Burst" if s.spring_unlocked() else "Wind the spring"
		6,7: return s.REGIONS[i-3]+" first"
		8: return "Torque + Reduction"
	return "Check loads and upgrades"

func shared_stall(s) -> bool:
	if not s.shared_drive(): return false
	priority.refresh(s)
	return not is_finite(priority.routes[0].finish)

var shift_key := []
var shift_from := 0.
var shift_until := 0

func confirm_shift(g,before: float):
	shift_key = [g.state.get_instance_id(),g.region,g.state.projects[g.region-1],g.state.output_slot(g.region)]
	shift_from = before
	shift_until = Time.get_ticks_msec()+2200

func header(h):
	var s = h.game.state
	var stop: int = lift.warning(s,self)
	var later: bool = shared_stall(s) and not s.overloaded()
	var low := slow(s) or stop>=0 or later
	var color: Color = h.CORAL if s.overloaded() else h.GOLD if low else h.MINT
	var hover := TAB.has_point(h.mouse)
	var text := "%s [X]   •   %.1f N·m max   •   Get more torque"%["Speed" if s.drive else "Torque",s.shaft_capacity(s.drive)]
	if not low and mill_ready(s):
		text = "%s [X]   •   %.1f N·m max   •   Build mill +%.1f N·m"%["Speed" if s.drive else "Torque",s.shaft_capacity(s.drive),s.MILL_TORQUE/s.ratio(s.drive)]
	if not low and (s.jobs.has(0) or s.workshop_order==0) and s.levels[0]:
		text = "%s [X]   •   %.1f N·m max   •   Mill pending +%.1f N·m"%["Speed" if s.drive else "Torque",s.shaft_capacity(s.drive),s.MILL_TORQUE/s.ratio(s.drive)]
	if low:
		var reason := "Stall at %d%%"%stop if stop>=0 else "Stall ahead" if later else "Overload" if s.overloaded() else "Heavy load"
		var fix := remedy(h.game)
		text = reason+"   •   "+advice(h.game,fix)
		if fix==2 and stop<0 and not later and not s.overloaded() and mill_ready(s) and lift.active(s):
			text = "Wind now   •   Gearmill +%.1f N·m permanent"%(s.MILL_TORQUE/s.ratio(s.drive))
		if fix==1 and h.stamp_target(s) and not s.overloaded():
			text = "Reduction [1]   •   More torque, stamp pauses"
		if fix==8:
			text += "   "+h.duration_text(lift.paths[8].finish)
			if h.game.region==lift.site and s.drive and s.couplings[lift.site-1]==2 and not h.game.bridge_connecting():
				text = reason+"   •   Reduction [1] → Torque [X]"
			if lift.dome_offer(h) and lift.routes[0].finish<lift.paths[8].finish:
				text = "Torque now   •   Reduction at 50%   •   "+h.duration_text(lift.routes[0].finish)
		if fix<0 and not later and not s.overloaded() and mill_ready(s):
			text = reason+"   •   Gearmill +%.1f N·m after build"%(s.MILL_TORQUE/s.ratio(s.drive))
		var quoted := quote_id(s)
		if quoted>=0:
			workshop_quotes(h.game,quoted)
			if recommended>=0:
				var spring := "Burst" if s.spring_unlocked() else "Fill"
				var pick: String = ["Torque [X]","Torque + "+spring,spring][recommended]
				text = reason+"   •   "+pick+"   •   "+left_text(h,finishes[recommended])
				if not opened and recommended!=0: text = reason+"   •   Open for "+pick
			elif not s.overloaded():
				text = reason+"   •   Gearmill +%.1f N·m after build"%(s.MILL_TORQUE/s.ratio(s.drive)) if mill_ready(s) else reason+"   •   Compare torque"
			if shift_both(s) and not s.overloaded():
				var before: float = s.steady_speed(true)*s.ratio(true)*60/TAU
				var after: float = s.steady_speed(false)*s.ratio(false)*60/TAU
				if after>before:
					text = "Torque [X]   •   Loaded shaft %.1f → %.1f rpm"%[before,after]
	if Time.get_ticks_msec()<shift_until and not s.drive and stop<0 and not later and not s.overloaded():
		var site: int = h.game.region
		if site and s.jobs.has(site+3) and shift_key==[s.get_instance_id(),site,s.projects[site-1],s.output_slot(site)]:
			text = "Torque   •   Drum %.1f → %.1f N·m"%[shift_from,s.drum_capacity(site,s.output_slot(site))]
			low = false
			color = h.MINT
	var live: int = s.live_district() if h.cut_cam.live(h.game) else 0
	if live and s.changing_load(live+3) and (stop>=0 or s.overloaded()):
		var need: float = lift.current.stop_need if stop>=0 else s.lift_weight(live+3)
		var capacity: float = lift.current.stop_capacity if stop>=0 else s.drum_capacity(live,s.output_slot(live))
		var reason := "Stall at %d%%"%stop if stop>=0 else "Stalled"
		text = reason+"   •   Drum %.1f of %.1f N·m"%[capacity,need]
	elif live and s.cam_slot(live):
		var pct := roundi(100*s.LIFTS[live-1][s.projects[live-1]][2])
		text = "Drum max %.1f N·m   •   %s at %d%%"%[s.drum_capacity(live,s.output_slot(live)),h.PAIRS[s.cam_slot(live)-1],pct]
		low = false
		color = h.MINT
	elif live and s.changing_load(live+3) and low and s.drum_load(live)>0:
		text = "Drum %.2f N·m max   •   %.2f N·m peak load"%[s.drum_capacity(live,s.output_slot(live)),s.drum_load(live)]
	elif live:
		text = "%s [X]   •   Shaft max %.1f N·m   •   %s"%["Speed" if s.drive else "Torque",s.shaft_capacity(s.drive),"Stalled" if s.overloaded() else "Heavy load" if low else "Get more torque"]
	var fill: Color = Color("492333") if s.overloaded() else Color("45341c") if low else h.PANEL
	h.panel(TAB.position.x,TAB.position.y,TAB.size.x,TAB.size.y,fill,color if low or hover or opened else h.EDGE,8)
	var px := 15
	while px>12 and ThemeDB.fallback_font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>345: px -= 1
	h.label(TAB.position.x,87,text,px,color,false,345)
	h.draw_polyline(PackedVector2Array([Vector2(835,80),Vector2(840,85),Vector2(845,80)]),color,2,true)

func drum(g) -> int:
	var s = g.state
	if s.shared_drive():
		priority.refresh(s)
		return priority.best_reduction()
	var best := 0
	var load := -1.
	for id in s.jobs:
		if id<4 or s.couplings[id-4]!=2: continue
		var force: float = s.lift_weight(id)
		if force>load or (force==load and g.region==id-3):
			load = force
			best = id-3
	return best

func mill_ready(s) -> bool:
	return s.available(0) and not s.overloaded() and s.planned_job()<0 and not s.district_run and not s.indexing_star() and not s.sun_pair() and not s.payment_shift and s.opening_next<0

# Recheck every offer on release. A roof can take payment or a drum
# can change stages between mouse down and mouse up.
func action_for_lift(s,site: int,i: int) -> Array:
	match i:
		0:
			if s.drive: return ["hand"]
		1:
			if site and s.couplings[site-1]==2: return ["reduce",site,s.projects[site-1]]
		2:
			if not s.spring_burst and (s.wind_slots() or s.spring_unlocked()):
				return ["wind",s.spring_unlocked()]
		3:
			if mill_ready(s): return ["mill",s.levels[0],s.brass>=s.cost(0)]
		4:
			if s.sun_pair() or s.pair_mode==1: return []
			for seat in [0,4]:
				var index: int = s.bridge_gears.find(seat)
				if index>=0 and s.bridge_price(index)==0: return ["gear",index,seat]
		8,9:
			if not site or s.peak_weight(site+3)<=0: return []
			if i==9 and s.can_set_cam(site) and not s.roller_stage(site) and not s.cam_slot(site):
				return ["downshift",site,s.projects[site-1],s.drive,s.couplings[site-1]]
			var roller: bool = s.can_set_cam(site) and s.roller_stage(site)
			var both: bool = s.drive and s.couplings[site-1]==2
			if not roller and (i==9 or not both): return []
			if not s.drive and s.couplings[site-1]==1 and (s.cam_slot(site)==2)==(i==9): return []
			return ["rig",site,i==9,s.projects[site-1],s.phase_index(site+3),s.drive,s.couplings[site-1],s.cam_slot(site)]
	return []

# A blank needs three impacts. Restart a stalled shaft before milling.
const STOCK := 10
var forge_key := []
var forge_until := 0
var forecasts := {}

var forge_shift := false
var forge_reduce := 0

# Offer the clutch when starting a new order. Keep a fixed Gearmill
# order fixed when the Windmill finishes partway through a stroke.
func forge_target(s) -> int:
	return s.WINDMILL_CLUTCH if s.can_forge_auto() and s.forge_site in [0,s.WINDMILL_CLUTCH] else 3

func start_gear(s,paid: bool) -> bool:
	var target := forge_target(s)
	if paid and not s.order_brass_gear(): return false
	return s.forge_site==target or s.route_scrap(target)

func forecast_gear(s,site: int,paid: bool,reduce: bool) -> Vector2:
	var trial = s.simulation_copy()
	if forge_shift: trial.shift(false)
	if reduce and not trial.fit(site,1): return Vector2.INF
	if not start_gear(trial,paid): return Vector2.INF
	var eta: float = trial.forge_seconds()
	if not is_finite(eta): return Vector2.INF
	var finish := 0.
	var workshop := single_workshop(s)
	if site:
		finish = trial.lift_path(trial,site+3).finish
	elif workshop>=0:
		finish = trial.workshop_elapsed(workshop).y
	return Vector2(eta,finish) if is_finite(finish) else Vector2.INF

func forge_action(s,i: int) -> Array:
	var site: int = lift.active(s)
	var key := [s.get_instance_id(),s.forge_site,s.sectors(),s.strike_at,s.drive,s.forge_stock,
		s.jobs.keys(),s.projects.duplicate(),s.couplings.duplicate(),s.overloaded(),s.brass>=s.forge_price(),
		s.planned_job(),s.cam_slot(site) if site else 0,s.phase_index(site+3) if site else 0]
	if forge_key!=key or Time.get_ticks_msec()>=forge_until:
		forge_key = key
		forge_until = Time.get_ticks_msec()+200
		forge_shift = s.drive and s.overloaded()
		forge_reduce = 0
		for k in [4,STOCK]: forecasts[k] = forecast_gear(s,site,k==STOCK,false)
		# For a stopped lift, prefer Reduction only when it brings both
		# the gear and lift forward. Keep any cam the player has armed.
		if site and s.overloaded() and s.couplings[site-1]==2 and not s.cam_slot(site):
			var faster := {}
			for k in [4,STOCK]:
				var t := forecast_gear(s,site,k==STOCK,true)
				if not t.is_finite() and not forecasts[k].is_finite(): continue
				if t.x>=forecasts[k].x or t.y>=forecasts[k].y:
					faster.clear()
					break
				faster[k] = t
			if faster:
				forge_reduce = site
				forecasts.merge(faster,true)
	if not forecasts[i].is_finite() or (s.forge_site in [3,s.WINDMILL_CLUTCH] and not forge_shift and not forge_reduce): return []
	return ["forge",forge_shift,key,i==STOCK,forge_reduce]

func forge_card(i: int) -> Rect2:
	return Rect2(399 if i==4 else 643,510,238,43)

func forge_title(h) -> String:
	var s = h.game.state
	var prefix := "Torque + Reduction" if forge_shift and forge_reduce else "Torque" if forge_shift else "Reduction" if forge_reduce else "Forge"
	var ratio: float = s.ratio(s.drive and not forge_shift)
	var steps: String = h.amount(s.base_shaft_capacity())
	if forge_shift: steps += " → "+h.amount(s.stall_torque())
	var name: String = s.forge_name(forge_target(s))
	if forge_target(s)==s.WINDMILL_CLUTCH: name += " on lifts"
	return prefix+"   •   "+name+"   "+steps+" → "+h.amount((s.stall_torque()+s.GEAR_TORQUE)/ratio)+" N·m"

func draw_forge(h):
	var s = h.game.state
	var heading := forge_title(h)
	var px := 16
	while px>12 and ThemeDB.fallback_font.get_string_size(heading,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>474: px -= 1
	h.label(399,505,heading,px,h.WHITE,true,482)
	for i in [4,STOCK]:
		var rect := forge_card(i)
		var x := rect.position.x
		var active := not action(h.game,i).is_empty()
		var bid: Vector2 = forecasts[i]
		var color: Color = h.GOLD if active and rect.has_point(h.mouse) else h.MINT if active else h.FAINT
		h.panel(x,510,238,43,h.PANEL,color if active else h.EDGE,10)
		var title := "Mill scrap   •   Free" if i==4 else "Stamp   •   %d brass"%s.forge_price()
		h.label(x,527,title,16,color,true,238)
		var result := "Reduce the load first"
		if bid.is_finite():
			result = "Gear in "+h.duration_text(bid.x)
			if bid.y:
				var id := single_workshop(s)
				var name: String = s.NAMES[id] if id>=0 else "Lift"
				var gear: String = "Gear "+h.duration_text(bid.x)
				var job: String = name+" "+h.duration_text(bid.y)
				result = gear+" → "+job if bid.x<bid.y else job+" → "+gear
		elif i==STOCK and s.brass<s.forge_price():
			result = "Need %d more brass"%ceili(s.forge_price()-s.brass)
		var size := 14
		while size>12 and ThemeDB.fallback_font.get_string_size(result,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>226: size -= 1
		h.label(x,546,result,size,h.WHITE,false,238)

const REDUCE_TIDE := 11
const REDUCE_CLOUD := 12

func split_reduction(s) -> bool:
	return s.shared_drive() and s.couplings[2]==2 and s.couplings[3]==2

func reduction_action(s,site: int) -> int:
	if not split_reduction(s): return 1
	return REDUCE_TIDE if site==3 else REDUCE_CLOUD

func reduction_box(site: int) -> Rect2:
	return Rect2(399+244*(site-3),row(1).position.y,238,62)

# A city workshop has no local drum. Its second row can use the
# spring and the main clutch together while that same lift is active.
func single_workshop(s) -> int:
	if not s.levels[0] or s.jobs.size()!=1 or s.planned_job()>=0: return -1
	var id: int = s.jobs.keys()[0]
	return id if id<4 else -1

func wind(s,burst: bool):
	if burst: s.spring_pull(true)
	else:
		for click in s.wind_slots(): s.queue_wind()

# Paired actions are ranked by the later completion, independent of
# which handwheel the player is currently turning.
var pair_times := {}
var mill_payments := {}
var finishes := {}
var workshop_key := []
var mill_finish := INF

func quote_id(s) -> int:
	return 0 if s.paired_workshops() else single_workshop(s)

func shift_both(s) -> bool:
	if not s.drive or not s.paired_workshops() or s.planned_job()>=0: return false
	# Compare the later finish across the two lifts and
	# don't promise a saving by delaying either individual lift.
	var shifted: Vector2 = pair_times[0]
	var keep: Vector2 = pair_times[-1]
	if shifted.x>keep.x or shifted.y>keep.y: return false
	if not is_finite(finishes[0]) or finishes[-1]-finishes[0]<s.WORKSHOP_SAVING: return false
	if finishes.has(2) and finishes[2]<=finishes[0]: return false
	return true

func pair_text(h,i: int) -> String:
	var times: Vector2 = pair_times[i]
	var pay: float = mill_payments[i]
	var start := "Fund "+left_text(h,pay)+"   •   " if pay>0 else ""
	return start+"Mill "+left_text(h,times.x)+"   •   Press "+left_text(h,times.y)

func workshop_quotes(g,id: int):
	var s = g.state
	# Reuse the city table's live countdown for the three common choices.
	# Only simulate the combined clutch, Burst and optional construction.
	var h = g.hud
	h.update_workshop_times(s,id)
	var rows: Array = h.workshop_rows
	var pair: bool = s.paired_workshops()
	var key := [s.get_instance_id(),id,s.drive,rows,h.other_finish,s.spring_burst,s.spring_unlocked(),
		s.wind_slots(),opened,opened and mill_ready(s),s.brass>=s.cost(0)]
	if key!=workshop_key:
		workshop_key = key
		finishes.clear()
		pair_times.clear()
		mill_payments.clear()
		mill_finish = INF
		finishes[-1] = rows[0].y
		if s.drive: finishes[0] = rows[2].y
		for i in [2,1,3]:
			if (i==3 and not opened) or not action(g,i): continue
			if i==2 and not s.spring_unlocked():
				finishes[2] = rows[1].y
				continue
			var trial = s.simulation_copy()
			if i==1: trial.shift(false,g.island.pending_input())
			if i in [1,2]: wind(trial,s.spring_unlocked())
			if i==3:
				if not trial.buy(0) and not trial.plan_workshop(0): continue
				mill_finish = trial.simulation_copy().workshop_elapsed(0).y
			if pair:
				var mill: Vector2 = trial.simulation_copy().workshop_elapsed(0)
				mill_payments[i] = mill.x
				pair_times[i] = Vector2(mill.y,trial.workshop_elapsed(1).y)
				continue
			finishes[i] = trial.workshop_elapsed(id).y
		if pair:
			for i in [-1,0,2]:
				if not finishes.has(i): continue
				var j := 0 if i==-1 else 2 if i==0 else 1
				mill_payments[i] = rows[j].x
				pair_times[i] = Vector2(rows[j].y,h.other_finish[j].y)
			for i in pair_times:
				finishes[i] = maxf(pair_times[i].x,pair_times[i].y)
	recommended = -1
	for i in [0,2,1]:
		if finishes.has(i) and finishes[i]<finishes[recommended]: recommended = i
	if recommended>=0 and finishes[-1]-finishes[recommended]<.25: recommended = -1

func left_text(h,seconds: float) -> String:
	return h.duration_text(seconds) if is_finite(seconds) else "Stalled"

func action(g,i: int) -> Array:
	var s = g.state
	if i==1 and s.drive and quote_id(s)>=0 and action_for_lift(s,0,2):
		var id := quote_id(s)
		return ["assist",id,s.levels[id],s.spring_unlocked(),s.paired_workshops(),s.workshop_order]
	if i in [REDUCE_TIDE,REDUCE_CLOUD]:
		if not split_reduction(s): return []
		return action_for_lift(s,3 if i==REDUCE_TIDE else 4,1)
	if i in [4,STOCK] and s.early_press() and not s.bridge_gears: return forge_action(s,i)
	if i in [0,1,2,3,4]: return action_for_lift(s,drum(g) if i==1 else 0,i)
	if i in [8,9]: return action_for_lift(s,lift.active(s),i)
	match i:
		5:
			if s.region_open(3) and not s.complete(3) and g.region!=3: return ["visit3"]
		6,7:
			if s.shared_drive():
				priority.refresh(s)
				if is_finite(priority.routes[i-3].finish):
					return ["priority",i-3,s.projects[2],s.projects[3],s.couplings[2],s.couplings[3],s.drive]
	return []

func apply(g,a: Array):
	var s = g.state
	match a[0]:
		"priority":
			g.prioritize(a[1])
			return
		"hand","visit3": g.act(a[0])
		"downshift":
			lift.downshift(s,a[1],g.island.pending_input())
			g.shifts += 1
			g.play_sound(g.SHIFT)
			g.hud.notify("Overdrive   •   Reduction at the chime")
		"rig":
			lift.rig(s,a,g.island.pending_input())
			g.shifts += 1
			g.play_sound(g.SHIFT)
			g.hud.notify("Reduction   •   Overdrive at the chime" if a[2] else "Torque + Reduction engaged")
		"reduce": g.fit_pair(a[1],1)
		"assist":
			g.act("hand")
			wind(s,a[3])
			g.hud.notify("Torque   •   %.1f N·m base   •   "%s.base_shaft_capacity()+("Burst" if a[3] else "Filling spring"))
		"reduce_fork":
			if not s.fit(a[2],1): return
			if g.hud.production.spring_fork.engage(g.hud.production,g,a[1]):
				g.hud.notify("Reduction engaged   •   "+("Burst" if a[1] else "Long pull"),a[2])
			return
		"fork":
			g.hud.production.spring_fork.engage(g.hud.production,g,a[1])
			return
		"wind":
			if a[1]: s.spring_pull(true)
			else:
				for click in s.wind_slots(): g.act("wind")
		"mill": g.act(0)
		"forge":
			if a[1]:
				s.shift(false,g.island.pending_input())
				g.shifts += 1
			if a[4]: s.fit(a[4],1)
			if a[1] or a[4]: g.play_sound(g.SHIFT)
			if start_gear(s,a[3]):
				g.play_sound(g.SEAT)
				g.hud.notify(s.forge_name(s.forge_site)+"   •   Torque on lifts after 12 teeth")
		"gear":
			if s.fit_bridge_gear(a[1],3):
				g.hud.production.gears.fitted(g,3)
				g.play_sound(g.SEAT)
	g.hud.quote_age = INF
	g.hud.workshop_age = INF
	g.hud.production.stamp.clear()
	g.hud.production.investment_key.clear()
	g.save()

func close():
	workshop_key.clear()
	opened = false
	down = -1
	offer = []

func choice(site: int) -> Rect2:
	return Rect2(399+244*(site-3),657,238,45)

func pick(g,p: Vector2) -> int:
	var s = g.state
	if s.early_press() and not s.bridge_gears and not s.strike_at and row(4).has_point(p):
		for i in [4,STOCK]:
			if forge_card(i).has_point(p): return i
		return -1
	if split_reduction(s) and row(1).has_point(p):
		if reduction_box(3).has_point(p): return REDUCE_TIDE
		if reduction_box(4).has_point(p): return REDUCE_CLOUD
		return -1
	for i in 6:
		if row(i).has_point(p): return i
	if lift.CAM.has_point(p) and action(g,9): return 9
	if lift.BOTH.has_point(p) and action(g,8): return 8
	if g.state.shared_drive():
		for site in [3,4]:
			if choice(site).has_point(p): return site+3
	return -1

func input(g,event) -> bool:
	if event is InputEventKey and event.pressed:
		close()
		return event.keycode==KEY_ESCAPE
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		if event.pressed:
			down = pick(g,event.position)
			offer = action(g,down)
		else:
			if down in [4,STOCK]: forge_until = 0
			var chosen := offer
			var valid := down>=0 and not chosen.is_empty() and pick(g,event.position)==down and chosen==action(g,down)
			close()
			if valid: apply(g,chosen)
	return true

func option(h,i: int,title: String,detail: String,tag: String):
	var box := row(i)
	var active := not action(h.game,i).is_empty()
	var tint: Color = h.GOLD if active and box.has_point(h.mouse) else h.MINT if active else h.FAINT
	var x := box.position.x
	var y := box.position.y
	var highlight := active and i==recommended
	h.panel(x,y,482,62,Color("14433f") if highlight else h.PANEL,tint if active else h.EDGE,11)
	if highlight: h.draw_rect(Rect2(x+4,y+10,4,42),h.MINT)
	h.label(x+14,y+25,title,18,h.WHITE,true)
	h.label(x+304,y+25,tag,16,tint,false,170)
	h.label(x+14,y+49,lift.detail(h,i,detail) if lift.site else detail,15,h.WHITE if active else h.FAINT)

# Permanent rewards exclude spring charge, which can expire during a lift.
func shaft_gain(s,motor: float) -> String:
	return "+%.1f N·m base shaft"%(motor/s.ratio(s.drive))

func margin(cap: float,load: float) -> String:
	if load<=0.: return ""
	var gap := absf(cap-load)
	if gap<.000001: return "At stall limit"
	var value := "%.2f"%gap if gap>=.01 else "<0.01"
	return value+(" N·m short" if cap<load else " N·m spare")

# The flywheel can carry a load above motor capacity while slowing.
# Compare both torques at the current rpm, then show the equilibrium.
func shaft_motion(s) -> Vector4:
	var lines: Vector4 = s.shaft_lines()
	var speed: float = s.speed*s.ratio(s.drive)
	var steady: float = s.steady_speed(s.drive)*s.ratio(s.drive)
	return Vector4(lines.x+speed*lines.z,lines.y+speed*lines.w,speed,steady)

func workshop_readout(h):
	var s = h.game.state
	var motion := shaft_motion(s)
	var live := "Shaft now   •   Drive %.2f N·m   /   Load %.2f N·m"%[motion.x,motion.y]
	h.label(395,652,live,17,h.WHITE,false,490)
	var status: String = h.shaft_status(s.shaft_lines(),motion.z)
	if motion.y>s.shaft_capacity(s.drive) and motion.w>0.: status = "Flywheel coasting"
	var change := "%s   •   %s → %s steady"%[status,h.rpm_text(motion.z*60/TAU),h.rpm_text(motion.w*60/TAU)]
	h.label(395,686,change,16,h.MINT if motion.x>=motion.y-.005 else h.GOLD,false,490)

func bridge_card(h,box: Rect2,title: String,path: Dictionary,highlight: bool,detail := ""):
	var ink: Color = h.CORAL if not is_finite(path.finish) else h.GOLD if box.has_point(h.mouse) else h.MINT
	var x := box.position.x
	var y := box.position.y
	h.panel(x,y,box.size.x,box.size.y,Color("14433f") if highlight else h.PANEL,ink,11)
	if highlight: h.draw_rect(Rect2(x+4,y+9,4,box.size.y-18),h.MINT)
	h.label(x,y+18,title,16,ink,true,238)
	if detail: h.label(x,y+37,detail,14,h.WHITE,false,238)
	var result: String = priority.result(h,path)
	var px := 14
	while px>12 and ThemeDB.fallback_font.get_string_size(result,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>222: px -= 1
	h.label(x,box.end.y-7,result,px,h.WHITE,false,238)

func draw(h):
	var g = h.game
	var s = g.state
	var cap: float = s.shaft_capacity(s.drive)
	var load: float = s.gravity()
	var color: Color = h.CORAL if s.overloaded() else h.GOLD if slow(s) else h.MINT
	recommended = remedy(g) if s.shared_drive() or slow(s) or lift.warning(s,self)>=0 else -1
	var shared: bool = s.shared_drive()
	if shared: priority.refresh(s)
	lift.refresh(s,self)
	var panel := PANEL
	var workshop: bool = not lift.site and not shared and not s.jobs.is_empty()
	var quoted := quote_id(s)
	if quoted>=0: workshop_quotes(g,quoted)
	if shared or lift.site or workshop: panel.size.y = 611 if shared else 616
	h.panel(panel.position.x,panel.position.y,panel.size.x,panel.size.y,h.INK,color,18)
	h.label(403,138,"More torque",25,h.GOLD,true)
	h.label(773,137,"Close  [Esc]",16,h.WHITE,false,110)
	h.label(567,137,margin(cap,load),17,color,true,200)
	var ratio := "÷ 2" if s.drive else "× 1"
	var line := "Motor %.2f %s = %.2f N·m shaft max"%[s.motor_torque(),ratio,cap]
	line += "   •   %.2f N·m to start"%load if load>0. else ("   •   Load rises with rpm" if quoted>=0 or lift.site else "   •   Friction only")
	var px := 16 if ThemeDB.fallback_font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x>490 else 17
	h.label(395,169,line,px,color,false,490)
	var diagnosis := "Upgrade gains show shaft torque before spring boosts."
	var site := drum(g)
	if slow(s):
		diagnosis = "Wind for a short boost or upgrade the motor below."
		if s.overloaded(): diagnosis = "Change gearing or disconnect a load to restart."
		if site and s.lift_weight(site+3)>0 and s.drum_capacity(site,1)>s.lift_weight(site+3):
			diagnosis = "Try Reduction to give the "+s.REGIONS[site]+" drum more torque."
		if s.drive and s.steady_speed(false)>s.steady_speed(true)*s.ratio(true):
			diagnosis = "Shift to Torque to restart now." if s.overloaded() else "Shift to Torque to turn faster under this load."

	if quoted>=0:
		diagnosis = s.job_name(quoted)+"   •   Keep gear   "+left_text(h,finishes[-1])
		if recommended>=0:
			diagnosis += "   •   "+["Torque","Torque + spring","Spring"][recommended]+"   "+left_text(h,finishes[recommended])
	if s.paired_workshops(): diagnosis = "Keep gear   •   "+pair_text(h,-1)
	if shared:
		diagnosis = "At completion   •   "+priority.result(h,priority.routes[0]) if is_finite(priority.routes[0].finish) else "Current gearing stalls before both lifts finish."
	if lift.site:
		var now: String = lift.outcome(h,lift.current)
		var need_now: float = s.lift_weight(lift.site+3)
		diagnosis = s.job_name(lift.site+3)+"   •   "+now
		if lift.current.stop_need>0 and not need_now:
			diagnosis += "   •   Needs %.2f N·m then"%lift.current.stop_need
		elif need_now: diagnosis += "   •   Drum needs %.2f N·m"%need_now
	h.label(403,197,diagnosis,16,h.CORAL if lift.site and is_inf(lift.current.finish) else h.WHITE)
	var shift := "Speed doubles free rpm and halves starting torque."
	if s.drive: shift = "Under this load   •   "+h.rpm_text(s.steady_speed(true)*s.ratio(true)*60./TAU)+" → "+h.rpm_text(s.steady_speed(false)*60./TAU)+" at steady speed"
	if quoted>=0 and s.drive:
		shift = "Steady %.1f → %.1f rpm   •   Finish %s"%[s.steady_speed(true)*s.ratio(true)*60/TAU,s.steady_speed(false)*60/TAU,left_text(h,finishes[0])]
	if s.paired_workshops() and s.drive: shift = pair_text(h,0)
	if shared and s.drive: shift = "Both in Torque   •   "+priority.result(h,priority.shifted)
	option(h,0,"Shift to Torque  [X]" if s.drive else "Torque 1:1 engaged",shift,"%.1f → %.1f N·m"%[cap,s.shaft_capacity(false)] if s.drive else "1:1 ratio")
	if quoted>=0 and finishes.has(1):
		var both := "Torque + Burst" if s.spring_unlocked() else "Torque + Fill"
		var max_torque: float = s.stall_torque()*(1.+s.spring_assist(s.spring_unlocked()))
		var result := pair_text(h,1) if s.paired_workshops() else "Shift now and wind the spring   •   Finish "+left_text(h,finishes[1])
		option(h,1,both,result,"Up to %.1f N·m"%max_torque)
	elif split_reduction(s):
		for id in [3,4]:
			var change := "%.1f → %.1f N·m"%[s.drum_capacity(id,2),s.drum_capacity(id,1)]
			bridge_card(h,reduction_box(id),s.REGIONS[id]+" · Reduction",priority.reduced[id],recommended==reduction_action(s,id),change)
	elif site:
		var need: float = s.lift_weight(site+3)
		var tag := "%.1f → %.1f N·m"%[s.drum_capacity(site,2),s.drum_capacity(site,1)]
		var tip := "Drum needs %.2f N·m to start   •   Trades rpm for torque"%need
		if not need: tip = "Trade drum rpm for more torque and less shaft drag."
		if s.cam_slot(site)==1: tip = "Shift now instead of waiting for the cam"
		if shared and site in [3,4]:
			tip = "Needs %.2f N·m   •   "%need
			tip += priority.result(h,priority.reduced[site])
		option(h,1,s.REGIONS[site]+"   •   Reduction",tip,tag)
	else:
		option(h,1,"Reduction","Use the large gear pair on a lift for more drum torque.","No Overdrive")
	var burst: bool = s.spring_unlocked()
	var peak: float = s.stall_torque()*(1.+s.spring_assist(burst))/s.ratio(s.drive)
	var detail := "Temporary boost   •   Space winds one click"
	if s.spring_burst: detail = "Wait for the spring to discharge before winding again."
	elif peak<=load: detail = "Winding alone cannot restart this load."
	elif burst: detail = "Spend the spring in one motor turn for a stronger push."
	if quoted>=0 and finishes.has(2):
		detail = pair_text(h,2) if s.paired_workshops() else "Temporary boost   •   Finish "+left_text(h,finishes[2])
	if shared and s.spring_burst and is_inf(priority.routes[0].finish) and not s.overloaded():
		detail = "The lifts will stall when this burst runs out."
	elif shared and action(g,2):
		detail = "One winding   •   "+priority.result(h,priority.wound)
	option(h,2,"Wind for Burst" if burst else "Fill spring  [Shift+Space]" if quoted>=0 else "Wind the spring",detail,"Up to %.1f N·m"%peak)
	var mill: int = s.levels[0]
	var title := "Gearmill %d   •   "%(mill+1)+shaft_gain(s,s.MILL_TORQUE)
	var status := "%d brass"%s.cost(0)
	var tip := "Permanent gain before boosts   •   Adds load while building"
	if mill>=5:
		title = "Gearmill 5"
		status = "Maximum"
		tip = "Each mill level adds 2 N·m to the motor."
	elif not mill:
		title = "Gearmill 1   •   Start motor"
		if s.jobs.has(0): status = "Building"
		tip = "Replaces the starter spring with a permanent motor."
	elif s.jobs.has(0): status = "Building"
	elif s.workshop_order==0: status = "Planned"
	elif s.overloaded(): tip = "Restart the shaft to build this upgrade."
	elif not mill_ready(s): tip = "Finish or cancel your current order first."
	else: status = ("Build   " if s.brass>=s.cost(0) else "Plan   ")+status
	if s.paired_workshops():
		tip = "Permanent at "+left_text(h,pair_times[-1].x)+"   •   "
		tip += "Turn the roof clockwise to help" if s.can_push_roof(0) or s.can_seat(0) else "Waiting for brass" if s.workshop_order==0 else "Shaft finishing"
	if quoted>=0 and finishes.has(3):
		title = "Gearmill %d   •   +%.1f N·m in %s"%[mill+1,s.MILL_TORQUE/s.ratio(s.drive),"Speed" if s.drive else "Torque"]
		tip = "Permanent gain at %s   •   %s finishes at %s"%[left_text(h,mill_finish),s.job_name(quoted),left_text(h,finishes[3])]
	option(h,3,title,tip,status)
	var gear := action(g,4)
	var gear_title := "Bridge gear to Gearmill"
	var bonus := shaft_gain(s,s.GEAR_TORQUE)
	var info := "Brassworks 2 unlocks bridge gear forging."
	if s.early_press() and not s.bridge_gears:
		var bid: Vector2 = forecasts[4]
		gear_title = "Reroute to Gearmill" if s.forge_site==4 else "Forge "+s.forge_name(forge_target(s))
		if s.forge_site==3: gear_title = "Forging for Gearmill"
		if s.forge_site==s.WINDMILL_CLUTCH: gear_title = "Forging Windmill Auto"
		if bid.is_finite():
			if forge_shift: gear_title = "Shift to Torque + forge"
			if forge_reduce: gear_title = "Torque + Reduction + forge" if forge_shift else "Reduction + forge"
			bonus = "+%.1f N·m base shaft"%(s.GEAR_TORQUE/s.ratio(s.drive and not forge_shift))
			info = "Gear in "+h.duration_text(bid.x)
			if forge_target(s)==s.WINDMILL_CLUTCH: bonus = "+%.1f N·m on lifts"%(s.GEAR_TORQUE/s.ratio(s.drive and not forge_shift))
			if bid.y:
				var id := single_workshop(s)
				var name: String = s.NAMES[id] if id>=0 else "Lift"
				info += "   •   "+name+" in "+h.duration_text(bid.y)
			if s.forge_stock: info += "   •   %d prepaid"%s.forge_stock
		else:
			bonus = "Blocked"
			info = "Press cannot finish   •   Reduce the load first."
	elif gear:
		bonus = shaft_gain(s,s.GEAR_TORQUE+int(s.precision_gear(gear[1])))
		info = "Fit a spare bridge gear to the Gearmill for free."
		if gear[2]: info = "Trade the +%d%% base brass bonus for torque."%(20 if s.precision_gear(gear[1]) else 15)
	elif s.sun_pair() or s.indexing_star() or s.pair_mode==1:
		info = "The bridge gear is committed to an automatic order."
	elif s.clutch_fitted():
		var lifting: bool = s.clutch_output()==3
		gear_title = "Windmill Auto"
		var gain: float = s.GEAR_TORQUE/s.ratio(s.drive)
		bonus = "+%.1f N·m base shaft"%gain if lifting else "+15% base brass"
		info = "Powering lifts now   •   +15% base brass between lifts" if lifting else "Next connected lift   •   %.1f → %.1f N·m base shaft"%[s.base_shaft_capacity(),s.base_shaft_capacity()+gain]
	elif s.bridge_gears:
		info = "Already adding %.1f N·m at the shaft before boosts."%(s.bridge_torque()/s.ratio(s.drive))
		bonus = "Fitted" if s.bridge_torque() else "Automatic"
	elif s.levels[3]: info = "Run both bridges together to cut a gear."
	if s.early_press() and not s.bridge_gears and not s.strike_at: draw_forge(h)
	else: option(h,4,gear_title,info,bonus)
	var hint := "Raise the Great Bell to open Tideforge."
	if s.complete(3): hint = "All four Tideforge lifts are powering the motor."
	elif s.region_open(3): hint = "Next   •   "+s.job_name(6)+" adds permanent shaft torque"
	var tag := "Visit" if action(g,5) else "Complete" if s.complete(3) else "Here" if s.region_open(3) else "Locked"
	if lift.site and not s.region_open(3) and s.can_set_cam(lift.site):
		h.panel(399,559,482,62,h.PANEL,h.EDGE,11)
		var roller: bool = s.roller_stage(lift.site)
		var title_cam := "Tower first   •   Sails at the chime" if roller else "A heavier load is coming"
		var hint_cam := "Start in Torque + Reduction. Overdrive stamps brass later." if roller else "Both options use Torque. Choose when to fit Reduction."
		if not roller and s.cam_slot(lift.site)==1: hint_cam = "Reduction is set to engage at the chime."
		elif not roller and s.couplings[lift.site-1]==1: hint_cam = "Keep Reduction engaged for the heavier stage."
		h.label(413,584,title_cam,18,h.GOLD,true)
		h.label(413,608,hint_cam,15,h.WHITE)
	else: option(h,5,"Tideforge   •   "+shaft_gain(s,s.TIDE_TORQUE),hint,tag)
	if shared:
		h.label(393,644,"Take turns   •   The second lift restarts automatically",16,h.WHITE,false,494)
		for id in [3,4]:
			bridge_card(h,choice(id),s.REGIONS[id]+" first",priority.routes[id],recommended==id+3)
	elif lift.site:
		lift.draw(h,recommended)
		lift.draw_mill(h)
	elif workshop: workshop_readout(h)
	var clickable: bool = not panel.has_point(h.mouse) or h.mouse.y<151 or not action(g,pick(g,h.mouse)).is_empty()
	Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if clickable else Input.CURSOR_ARROW)

# Pull a working drum toward the motor. Keep the original gear-pair
# destinations and require the same purchase terms at both ends.
var pull := {}
const MILL_SOCKET := Rect2(484,26,186,68)
const SPRING_SOCKET := Rect2(679,26,175,68)

func drum_offer(g) -> Dictionary:
	var s = g.state
	var id: int = g.region
	if not id or s.jobs.size()!=1 or not s.jobs.has(id+3) or not s.couplings[id-1]: return {}
	if g.inspecting or g.ledger or g.bridge_connecting(): return {}
	if s.levels[0]==5:
		if s.spring_burst: return {}
		if g.spare_pair and (g.spare_pair!=1 or s.couplings[id-1]!=2 or s.cam_slot(id)): return {}
		return {"reduce":g.spare_pair==1,"lift":[s.get_instance_id(),id,s.projects[id-1],s.phase_index(id+3),s.drive,s.couplings[id-1],s.cam_slot(id)],
			"long":s.wind_slots()>0}
	if not mill_ready(s): return {}
	return {"lift":[s.get_instance_id(),id,s.projects[id-1],s.phase_index(id+3),s.drive,s.couplings[id-1]],
		"price":s.cost(0),"mill":action_for_lift(s,id,3),"spring":action_for_lift(s,id,2)}

func pull_target(g,p: Vector2) -> int:
	if not pull or g.connected_drag!=g.region or g.start.distance_to(p)<42: return -1
	if MILL_SOCKET.has_point(p): return 3
	if SPRING_SOCKET.has_point(p): return 2
	return -1

func pull_action(g,p: Vector2) -> Array:
	var id := pull_target(g,p)
	if id<0 or pull!=drum_offer(g): return []
	if pull.has("long"):
		if id==3 and not pull.long: return []
		if pull.reduce: return ["reduce_fork",id==2,g.region]
		return ["fork",id==2]
	return pull.mill if id==3 else pull.spring

func draw_pull(h):
	var g = h.game
	var s = g.state
	if pull!=drum_offer(g):
		h.label(484,54,"Lift or offer changed",16,h.GOLD,true,370)
		h.label(484,79,"Release and grab the hub again",15,h.WHITE,false,370)
		return
	lift.refresh(s,self)
	var target := pull_target(g,g.pointer)
	if pull.has("long"):
		draw_fork(h,target)
		return
	for i in [3,2]:
		var box := MILL_SOCKET if i==3 else SPRING_SOCKET
		var available: bool = lift.paths.has(i)
		var hot: bool = target==i and available
		var color: Color = h.GOLD if hot else h.MINT if available else h.FAINT
		var x := box.position.x
		var w := box.size.x
		h.panel(x,26,w,68,Color("44341a") if hot else h.PANEL,color,11)
		var title := "Mill %d   +%.1f N·m"%[s.levels[0]+1,s.MILL_TORQUE/s.ratio(s.drive)] if i==3 else ("Burst" if s.spring_unlocked() else "Wind spring")
		var note := "Temporary   •   Free"
		if i==3: note = "%s   •   %d brass"%["Build" if pull.mill[2] else "Plan",s.cost(0)]
		if not available: note = "Spring in use" if s.spring_burst else "Spring full"
		h.label(x,46,title,16,color,true,w)
		h.label(x,67,note,14,h.WHITE,false,w)
		var eta: String = lift.outcome(h,lift.paths[i]) if available else lift.outcome(h,lift.current)
		h.label(x,86,"Lift   "+eta,14,color,false,w)
	if g.pointer.y<180: lift.draw_mill(h,true)

func reduction_hint(g) -> Array:
	var tip := "Hub to fit now   •   Drag up to fit and wind"
	var cam := lift.offer(g)
	if cam and (not g.connected_drag or cam==lift.held):
		tip = "Hub fits now   •   Overdrive sets the cam   •   Up adds spring"
	return [tip,"Choose where to drag Reduction"]

func pull_hint(h) -> Array:
	var g = h.game
	if not pull:
		if not g.region or g.connected_drag or g.dragging or g.winding or g.turning_rim or g.panning or opened or h.production.opened: return []
		var hover = h.target(h.mouse)
		if g.state.levels[0]==5 and is_same(hover,"pair") and g.port_at(h.mouse)==1:
			if g.state.couplings[g.region-1]==2 and not g.state.cam_slot(g.region) and drum_offer(g):
				return reduction_hint(g)
		if not is_same(hover,"hub") or not drum_offer(g): return []
		if h.torque_lesson(g.state,g.region): return []
		var line = g.island.districts.lines[g.region]
		var hub: Vector2 = g.screen_point(line.origin+Vector3.UP*line.GRIP_Y)
		if not Rect2(18,128,1244,554).has_point(hub): return []
		if g.state.levels[0]==5: return ["Drag hub up for Long pull or Burst"]
		return ["Drag hub up for Gearmill or spring"]
	if pull!=drum_offer(g): return []
	var aimed := pull_target(g,g.pointer)
	if pull.has("long"):
		if aimed==3 and not pull.long: return ["Already wound   •   Release to cancel"]
		if aimed>0:
			var path = lift.burst_pull if aimed==2 else lift.long_pull
			var name := "Burst" if aimed==2 else "Long pull"
			if pull.reduce: name = "Reduction + "+name
			if not is_finite(path.finish):
				return ["Try changing gears before winding",name+"   •   "+lift.outcome(h,path)]
			return ["No brass spent   •   Esc cancels winding","Release for "+name+"   •   Finish in "+h.duration_text(path.finish)]
		if pull.reduce:
			if g.hub_drop(g.pointer) or lift.aimed(g,g.pointer): return []
			if g.rescue_pick and not g.moved: return ["Drag up to fit Reduction and wind instead"]
			return reduction_hint(g)
		if g.pair_drop(g.pointer): return []
		return ["Drag up for Long pull or Burst   •   Drag to gears to shift"]
	if aimed==3:
		var action := "build" if pull.mill[2] else "plan"
		return [lift.mill_detail(h),"Release to %s Gearmill %d   •   %d brass"%[action,g.state.levels[0]+1,g.state.cost(0)]]
	if aimed==2:
		if not pull.spring: return ["No winding available   •   Release to cancel"]
		return ["Release for a temporary boost", "No brass spent   •   The crank winds the spring"]
	if g.pair_drop(g.pointer): return []
	if g.holding_drum(): return ["Drag up for Gearmill or spring   •   Esc cancels"]
	return ["Drag up for Gearmill or spring   •   Drag to gears to shift"]

func draw_fork(h,target: int):
	var g = h.game
	var s = g.state
	var fork = h.production.spring_fork
	for i in 2:
		var burst := i==1
		var box := SPRING_SOCKET if burst else MILL_SOCKET
		var path = lift.burst_pull if burst else lift.long_pull
		var active: bool = burst or pull.long
		var hot: bool = target==3-i and active
		var x := box.position.x
		var w := box.size.x
		var color: Color = h.GOLD if hot else h.MINT if active else h.FAINT
		h.panel(x,26,w,68,Color("44341a") if hot else h.PANEL,color,11)
		var name := "Burst" if burst else "Long pull" if active else "Spring full"
		h.label(x,46,name+"   +%d%%"%roundi(s.spring_assist(burst)*100),16,color,true,w)
		h.label(x,67,fork.duration(s,burst)+"   •   %.1f N·m"%fork.peak(s,burst,s.drive),14,h.WHITE,false,w)
		h.label(x,86,lift.outcome(h,path),14,color if is_finite(path.finish) else h.CORAL,false,w)
	if g.pointer.y>=180: return
	var x := 909
	var show_load: bool = lift.fork_drum.size()==2
	h.panel(x,326,349,373 if show_load else 341,h.INK,h.EDGE,14)
	h.label(x,355,"Reduction + spring" if pull.reduce else "Spring gearbox",19,h.GOLD,true,349)
	h.label(x,381,"Finish times in "+("Speed" if s.drive else "Torque"),15,h.FAINT,false,349)
	var travel: float = g.start.y-g.pointer.y
	for i in 2:
		var pair: Vector2i = s.SPRING_PAIRS[i]
		var a := Vector2(x+19+171*i+fork.PITCH*pair.x,445)
		var motor: Vector2 = a+Vector2.RIGHT*fork.PITCH*(pair.x+pair.y)
		fork.wheel(h,a,pair.x,travel/(fork.PITCH*pair.x),h.MINT)
		fork.wheel(h,motor,pair.y,(PI-travel/fork.PITCH)/pair.y,h.GOLD)
		var title := "Long pull" if i==0 else "Burst"
		var left := x+171*i
		h.label(left,516,title+"   %d:%d"%[pair.x,pair.y],15,h.GOLD if target==3-i else h.WHITE,false,175)
		var path = lift.burst_pull if i else lift.long_pull
		h.label(left,542,lift.outcome(h,path),16,h.MINT if is_finite(path.finish) else h.CORAL,false,175)
		var other = lift.shifted_fork[i]
		h.label(left,622,lift.outcome(h,other),16,h.GOLD if other.finish<path.finish else h.FAINT,false,175)
	h.draw_line(Vector2(x+16,556),Vector2(x+333,556),h.EDGE,1.)
	var mode := "Torque" if s.drive else "Speed"
	h.label(x,586,"X to shift to "+mode+" while holding",16,h.WHITE,false,349)
	var detail: String = ("Keep Overdrive" if pull.reduce else "Without winding")+"   •   "+lift.outcome(h,lift.current)
	if not is_finite(lift.long_pull.finish) and not is_finite(lift.burst_pull.finish):
		var fix := remedy(g)
		detail = advice(g,fix) if fix in [0,1,8] else "Both stall   •   Check the drive ratio"
	if show_load:
		var stage: String = s.LIFTS[g.region-1][s.projects[g.region-1]][5]
		h.label(x,650,"%s needs %.2f N·m at the drum"%[stage,lift.fork_load],15,h.WHITE,false,349)
		for i in 2:
			var value: float = lift.fork_drum[i]
			h.label(x+171*i,677,"%.2f N·m in %s"%[value,"Speed" if s.drive else "Torque"],15,h.CORAL if value<=lift.fork_load else h.GOLD if value<1.1*lift.fork_load else h.MINT,false,175)
	else:
		h.label(x,650,detail,15,h.WHITE,false,349)
