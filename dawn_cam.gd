extends RefCounted
## A direct Sun drag preserves both ratios. A detour through either fork
## selects Torque, with a choice of steady or timed local gearing.
# Both bearings accept a pickup. Keep hit radii and reset gestures tied
# to the end the player actually grabbed, even after an orbit.
var reverse := false
var gate_label := Rect2()
var slot := 0
var origin := Vector2.ZERO
var stamp := []
var until := 0
var quotes := []
const SIZE := Vector2(554,259)

# Optional second stop after the main fork. Never dismantle Windmill
# Auto or a Starwatch indexer to make a gear available.
var wheel := -1
var seat := -1
var bonus := 0
var rack := Rect2()
var outcomes := {}

func select_wheel(s) -> int:
	var free: int = s.bridge_gears.find(0)
	if free>=0: return free
	for i in range(s.bridge_gears.size()-1,-1,-1):
		if s.bridge_gears[i] in [3,4]: return i
	return -1

func valid_wheel(s) -> bool:
	return wheel>=0 and wheel<s.bridge_gears.size() and s.bridge_gears[wheel]==seat and s.bridge_price(wheel)==0

func socket_center(site: int,box := rack) -> Vector2:
	return box.position+Vector2(47,111+(site-3)*106)

func clearance(p: Vector2,a: Vector2,b: Vector2) -> float:
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p,a,b))

func source(g) -> Vector2:
	return g.dawn_target() if reverse else g.sun_point()

func destination(g) -> Vector2:
	return g.sun_point() if reverse else g.dawn_target()

func pickup_radius(g) -> float:
	return g.dawn_radius() if reverse else g.hud.sun_radius()

func drop_radius(g) -> float:
	return g.hud.sun_radius() if reverse else g.dawn_radius()

func ready(g,p: Vector2) -> bool:
	return g.dawn_visible() and (p.distance_to(destination(g))<=drop_radius(g) or
		(not reverse and gate_label.has_point(p)))

func find_rack(g,grip: Vector2) -> Rect2:
	var result := Rect2()
	if not valid_wheel(g.state): return result
	var end: Vector2 = destination(g)
	var start: Vector2 = source(g)
	var best := -INF
	var radius: float = pickup_radius(g)
	var target_radius: float = drop_radius(g)
	# Neither detour should accidentally pick the other bonus or
	# brush the source on the return leg. Keep the direct route clear.
	for x in [28,152,276,400,524,648,772,896,980]:
		for y in [111,190,266,348,428]:
			var box := Rect2(x,y,272,265)
			if box.intersects(Rect2(origin,SIZE).grow(10)): continue
			if gate_label.has_area() and gate_label.intersects(box.grow(5)): continue
			if box.grow(target_radius+10).has_point(end) or box.grow(radius+10).has_point(start): continue
			var gap := INF
			for site in [3,4]:
				var p := socket_center(site,box)
				var other := socket_center(7-site,box)
				gap = minf(gap,clearance(p,grip,end)-30)
				gap = minf(gap,clearance(other,grip,p)-30)
				gap = minf(gap,minf(clearance(start,grip,p),clearance(start,p,end))-radius)
			if gap<8: continue
			var score := minf(60,gap)-.04*(grip.distance_to(box.get_center())+end.distance_to(box.get_center()))
			# Keep the central clock in view when an edge is clear.
			score -= .1*minf(box.position.x,1280-box.end.x)
			if score>best:
				best = score
				result = box
	return result

func place_rack(g):
	rack = find_rack(g,center(slot))

func pickup(g,from_gate := false):
	reverse = from_gate
	wheel = select_wheel(g.state)
	seat = g.state.bridge_gears[wheel] if wheel>=0 else -1
	bonus = 0
	rack = Rect2()
	slot = 0
	stamp.clear()
	gate_label = g.hud.hits.get("dawn_gate",Rect2()) if g.linking_dawn else Rect2()
	# Place the forks off the direct stroke, even after
	# orbiting. Keep them fixed for the duration of this gesture.
	var start: Vector2 = source(g)
	var end: Vector2 = destination(g)
	var best := -INF
	var chosen := Vector2.ZERO
	var radius: float = pickup_radius(g)
	var needs_rack := valid_wheel(g.state)
	# Favor the corners. A fork must also have a clear return stroke
	# to the destination, since touching the source deliberately clears a choice.
	var columns := [28.,698.,349.]
	if gate_label.has_area():
		for edge in [gate_label.position.x-SIZE.x-8,gate_label.end.x+8]:
			if edge>28 and edge<698: columns.append(edge)
	for left in columns:
		for top in [111,434,272]:
			origin = Vector2(left,top)
			var gap := INF
			for i in 21:
				var p := start.lerp(end,i/20.)
				gap = minf(gap,p.distance_to(p.clamp(origin,origin+SIZE)))
			var score := gap
			if gate_label.has_area() and gate_label.intersects(Rect2(origin,SIZE)): score -= 900
			if Rect2(origin,SIZE).grow(radius+8).has_point(start) or Rect2(origin,SIZE).grow(drop_radius(g)+8).has_point(end): score -= 1000
			for pair in [1,2]:
				var grip := center(pair)
				if gate_label.has_area() and clearance(grip,g.sun_point(),gate_label.get_center())<49: score -= 8000
				if clearance(grip,start,end)<49: score -= 8000
				if clearance(start,grip,end)<radius+10: score -= 3000
				if clearance(center(3-pair),start,grip)<46: score -= 3000
			if score<=best: continue
			if needs_rack:
				for pair in [1,2]:
					if not find_rack(g,center(pair)).has_area(): score -= 1300
			if score>best:
				best = score
				chosen = origin
	origin = chosen
	if gate_label.intersects(Rect2(origin,SIZE)): gate_label = Rect2()

func center(pair: int) -> Vector2:
	return origin+Vector2(48+(pair-1)*269,112)

func trace(g,p: Vector2):
	if ready(g,p): return
	# Only the bearing resets a detour. A bonus route can cross the nameplate.
	if p.distance_to(source(g))<pickup_radius(g):
		slot = 0
		bonus = 0
		rack = Rect2()
		return
	# Keep a chosen gear engaged across the return stroke even if
	# the other gear lies between it and the end after orbiting.
	if slot:
		if not bonus and rack.has_area() and valid_wheel(g.state):
			for site in [3,4]:
				if p.distance_to(socket_center(site))<=30: bonus = site
		return
	for pair in [1,2]:
		if p.distance_to(center(pair))<=36:
			slot = pair
			place_rack(g)

func configure(s,choice: int,pending := 0.):
	if not choice: return
	s.shift(false,pending)
	s.couplings[4] = choice
	s.dawn_return = choice==2

func connect_gate(g):
	# Revalidate the original, unoccupied gate before changing the drive.
	if not g.dawn_visible(): return
	if bonus:
		if not valid_wheel(g.state):
			g.hud.notify("Gear moved   •   Start the link again")
			return
		if seat!=bonus:
			if not g.state.fit_bridge_gear(wheel,bonus): return
			g.hud.production.gears.fitted(g,bonus)
	configure(g.state,slot,g.island.pending_input())
	g.north.begin(g,0)

func refresh(s):
	var key := [s.get_instance_id(),s.drive,s.couplings[4],s.queued_winds,s.reserve>0,s.motor_torque(),
		s.brass>=s.North.price(s,0),s.twin_press,s.bank_stop(),slot,bonus,s.bridge_gears.duplicate(),s.precision_mask]
	if key==stamp and Time.get_ticks_msec()<until: return
	stamp = key
	until = Time.get_ticks_msec()+250
	quotes.clear()
	for choice in 3:
		var plan = s.simulation_copy()
		if bonus and valid_wheel(s) and seat!=bonus: plan.fit_bridge_gear(wheel,bonus)
		configure(plan,choice)
		if not plan.couplings[4]: plan.couplings[4] = 1
		quotes.append(plan.district_quote(0))
	outcomes.clear()
	if not slot or not rack.has_area() or not valid_wheel(s): return
	for site in [3,4]:
		if site==(bonus if bonus else seat):
			outcomes[site] = quotes[slot]
			continue
		var plan = s.simulation_copy()
		if site!=seat and not plan.fit_bridge_gear(wheel,site): continue
		configure(plan,slot)
		outcomes[site] = plan.district_quote(0)

func draw_rack(h):
	if outcomes.is_empty(): return
	var s = h.game.state
	var x := rack.position.x
	var y := rack.position.y
	h.panel(x,y,rack.size.x,rack.size.y,h.INK,h.EDGE,16)
	var name := "Precision gear" if s.precision_gear(wheel) else "Bridge gear"
	var source: String = "free" if not seat else "on "+s.REGIONS[seat]
	h.label(x,y+25,"%s %d   •   %s"%[name,wheel+1,source],16,h.WHITE,true,272)
	var prompt := "Pass through a cog to fit"
	if bonus: prompt = ("Keep at " if seat==bonus else "Fit at ")+s.REGIONS[bonus]
	h.label(x,y+47,prompt,15,h.GOLD if bonus else h.FAINT,false,272)
	for site in [3,4]:
		var q = outcomes[site]
		var p := socket_center(site)
		var color: Color = h.GOLD if bonus==site else h.MINT
		h.panel(x+10,p.y-51,252,95,h.PANEL,color,12)
		h.cog(p,21,color,0.,16)
		var gain := "+3 N·m" if s.precision_gear(wheel) else "+2 N·m"
		if site==4: gain = "+20% brass" if s.precision_gear(wheel) else "+15% brass"
		h.label(p.x+30,p.y-24,s.REGIONS[site]+"   "+gain,15,color,true)
		if is_finite(q.finish):
			h.label(p.x+30,p.y+3,"Beacon   "+h.duration_text(q.finish),16,h.WHITE)
			h.label(p.x+30,p.y+28,"≈ "+h.amount(q.balance)+" brass left",15,h.FAINT)
		else: h.label(p.x+30,p.y+3,"Would stall",16,h.CORAL)

func result(h,i: int) -> String:
	var q = quotes[i]
	if is_finite(q.finish): return h.duration_text(q.finish)
	return h.game.state.North.STAGES[q.stalled_stage]+" stalls" if q.stalled_stage>=0 else "Stall"

func draw(h):
	var g = h.game
	var s = g.state
	refresh(s)
	var start := source(g)
	var target := destination(g)
	var to := "Sun" if reverse else "gate"
	var back := "gate" if reverse else "Sun"
	var dropping := ready(g,g.pointer)
	var end: Vector2 = target if dropping else g.pointer
	var tint: Color = h.GOLD if dropping else h.MINT
	var grip := center(slot) if slot else start
	h.sun_marks(start,pickup_radius(g),h.MINT)
	h.sun_marks(target,drop_radius(g),tint)
	if gate_label.has_area(): h.dawn_tag(gate_label,tint,false)
	if not dropping:
		var dir := start.direction_to(target)
		g.north.arrow(h,start+dir*(pickup_radius(g)+10),target-dir*(drop_radius(g)+6),h.MINT,false)
	var stroke := PackedVector2Array([start,grip,end] if slot else [start,end])
	if bonus: stroke.insert(2,socket_center(bonus))
	h.draw_polyline(stroke,h.INK,7,true)
	h.draw_polyline(stroke,tint,3,true)
	var x := origin.x
	var y := origin.y
	h.panel(x,y,SIZE.x,SIZE.y,h.INK,h.EDGE,18)
	h.label(x+18,y+31,"Dawn Gate",22,h.GOLD,true)
	h.label(x+174,y+30,"Beacon opens the Forge and Mint",17,h.WHITE)
	var note := "Drag via a gear for Torque or straight to the "+to+" to keep your gears"
	if bonus: note = "Gear %d at %s   •   Return to the %s to reset"%[wheel+1,s.REGIONS[bonus],back]
	h.label(x+18,y+56,note,15,h.FAINT)
	for pair in [1,2]:
		var p := center(pair)
		var color: Color = h.GOLD if slot==pair else h.MINT
		h.panel(p.x-35,p.y-42,258,109,h.PANEL,color,12)
		h.cog(p,26,color,0.,16 if pair==2 else 24)
		h.label(p.x+36,p.y-17,"Steady Reduction" if pair==1 else "Timed shift",18,color,true)
		h.label(p.x+36,p.y+7,"Link   "+(h.duration_text(quotes[pair].dawn_link) if is_finite(quotes[pair].dawn_link) else "stalled"),16,h.WHITE)
		h.label(p.x+36,p.y+28,"Beacon   "+result(h,pair),16,h.WHITE)
		var route = quotes[pair]
		if is_finite(route.finish):
			h.label(p.x+36,p.y+51,"≈ "+h.amount(route.balance)+" brass left",15,h.FAINT)
	draw_rack(h)
	var q = outcomes.get(bonus,quotes[slot])
	var caption := "Current gears" if not slot else "Torque + Reduction" if slot==1 else "Overdrive → Reduction"
	var summary := caption+"   •   "+result(h,slot)
	if bonus: caption = s.REGIONS[bonus]+" + "+("Reduction" if slot==1 else "Timed shift")
	if slot and q.dawn_capacity>0:
		summary = "%s   •   Tower   %.1f N·m available, %.1f needed"%[caption,q.dawn_capacity,q.dawn_load]
	if q.stall_load>0:
		summary = "%s   •   %.1f N·m available, %.1f needed"%[result(h,slot),q.stall_capacity,q.stall_load]
	h.label(x,y+209,summary,15,tint,false,554)
	h.label(x,y+237,"All stages   •   "+h.balance(q.total)+" brass   •   Order each as soon as ready",15,h.FAINT,false,554)
	h.draw_circle(end,9,h.INK,true,-1,true)
	h.draw_circle(end,6,tint,true,-1,true)
	h.panel(227,712,826,73,h.INK,tint,14)
	var price: int = s.North.price(s,0)
	var goal := "Drag through a gear, then onto the "+to
	var help := "Release away from the "+to+" to cancel   •   Esc"
	if dropping:
		goal = "Release to pay "+h.balance(price)+" brass for the link" if s.brass>=price else "Release to reserve   •   "+h.balance(ceili(price-s.brass))+" more brass needed"
		if is_inf(q.finish): help = result(h,slot)+"   •   Pass through Reduction before dropping"
		else:
			help = "Link in "+h.duration_text(q.dawn_link)+"   •   Tower and beacon ordered later"
			if bonus:
				help = "Gear %d → %s   •   Link %s   •   Beacon %s"%[wheel+1,s.REGIONS[bonus],h.duration_text(q.dawn_link),h.duration_text(q.finish)]
	elif slot:
		goal = "Continue to the "+to+"   •   "+caption
		help = "Return to the "+back+" to clear the gear   •   Esc cancels"
		if outcomes and not bonus: help = "Optional   •   Pass through a bridge cog to move the gear for free"
	h.label(227,742,goal,21,tint,true,826)
	h.label(227,768,help,16,h.WHITE,false,826)

# The first fork shares the Sun cam. Keep the price/name target for
# straight links. Each socket below it commits gearing and the link
# together, so passing over a gear never mutates the live city.
var fork_quotes := {}
var fork_gain := {}
var workshop_current := {}
var fork_stamp := []
var fork_until := 0

func socket_box(box: Rect2, pair: int) -> Rect2:
	return Rect2(box.position+Vector2(0,box.size.y+10+(pair-1)*76),Vector2(box.size.x,68))

# Each chain has two pairs of idlers. Mark the input of each pair
# in the same projection as the metal and the hit test.
func pinion(g,site: int,pair: int) -> Vector2:
	return g.screen_point(g.north.sites[site].chain[(pair-1)*2].global_position)

const PIN_RADIUS := 18.

func pair_mark(h,p: Vector2,pair: int,color: Color):
	h.cog(p,16,color,0.,16)
	h.draw_circle(p,11,h.INK,true,-1,true)
	if pair==1:
		h.cog(p,8,color,0.,8)
	else:
		h.draw_arc(p,8,0,TAU,24,color,1.5,true)
		h.draw_polyline(PackedVector2Array([p+Vector2.UP*6,p,p+Vector2(4,2)]),color,2,true)

func draw_pinions(h):
	var g = h.game
	for site in [1,2]:
		var choice := socket(g,site,g.north.pointer)
		for pair in [1,2]:
			var p := pinion(g,site,pair)
			var color: Color = h.GOLD if site==1 else h.MINT
			h.draw_circle(p,PIN_RADIUS,h.PANEL if choice==pair else h.INK,true,-1,true)
			pair_mark(h,p,pair,color)
			if choice==pair: h.draw_circle(p,PIN_RADIUS,h.WHITE,false,2,true)

func socket(g, site: int, p: Vector2) -> int:
	if g.north.detail:
		if not g.north.workshop_gears(g,site): return 0
		for pair in [1,2]:
			if g.north.workshop_socket(g,site,pair).has_point(p): return pair
		return 0
	if site not in [1,2] or not g.north.gate_source(g.state): return 0
	var box: Rect2 = g.north.site_tag(g,site)
	for pair in [1,2]:
		if socket_box(box,pair).has_point(p) or p.distance_to(pinion(g,site,pair))<=PIN_RADIUS: return pair
	return 0

func refresh_fork(s, routes := PackedInt32Array([1,2])):
	var key := [routes,s.get_instance_id(),s.drive,s.couplings[4],s.queued_winds,s.reserve>0,s.motor_torque(),
		s.brass>=s.North.price(s,routes[0]),s.brass>=s.North.price(s,routes[-1]),s.bridge_gears.duplicate(),s.precision_mask,s.twin_press,s.bank_stop(),s.jobs.size(),s.planned_job()]
	if key==fork_stamp and Time.get_ticks_msec()<fork_until: return
	fork_stamp = key
	fork_until = Time.get_ticks_msec()+250
	workshop_current.clear()
	for pair in [1,2]:
		var plan = s.simulation_copy()
		configure(plan,pair)
		for site in routes:
			if pair==1: fork_gain[site] = s.North.beacon_gain(plan,site)
			fork_quotes[Vector2i(site,pair)] = plan.district_quote(site)
			if site>=3 and pair==1:
				# The standard setup already models the live gears on most visits.
				workshop_current[site] = s.district_quote(site) if s.drive or s.couplings[4]!=1 else fork_quotes[Vector2i(site,1)]

func draw_sockets(h,site: int,box: Rect2,color: Color):
	var g = h.game
	var choice := socket(g,site,g.north.pointer)
	for pair in [1,2]:
		var q = fork_quotes[Vector2i(site,pair)]
		var area := socket_box(box,pair)
		var x := area.position.x
		var y := area.position.y
		var active: bool = pair==choice
		h.panel(x,y,area.size.x,area.size.y,h.PANEL if active else h.INK,color if active else h.EDGE,14)
		pair_mark(h,Vector2(x+28,y+34),pair,color)
		h.label(x+54,y+21,"Steady Reduction" if pair==1 else "Timed shift",16,color,true)
		if is_finite(q.finish):
			h.label(x+54,y+41,"Link "+h.duration_text(q.dawn_link)+"   •   Lit "+h.duration_text(q.finish),14,h.WHITE)
			h.label(x+54,y+59,"≈ "+h.amount(q.balance)+" brass left",14,h.FAINT)
		else:
			h.label(x+54,y+46,"Finish current job",15,h.FAINT)

	# Both fork settings arrive at the beacon in Torque + Reduction.
	# Compare the unlocked plant under that same load-free gearing.
	var result = fork_quotes[Vector2i(site,maxi(choice,1))]
	if not is_finite(result.finish): return
	var x := box.position.x
	var y := socket_box(box,2).end.y+9
	h.panel(x,y,254,126,h.INK,h.EDGE,14)
	h.label(x,y+24,"After lighting "+g.state.North.NAMES[site],16,color,true,254)
	var context := "Torque + Reduction"
	if g.state.clutch_fitted():
		var auto_gain: float = g.state.GEAR_TORQUE/(g.state.ratio(false)*g.state.gearing(1))
		context += "   •   Auto +%.0f N·m"%auto_gain
	h.label(x,y+44,context,13,h.FAINT,false,254)
	h.label(x,y+67,"Lift   %.1f → %.1f N·m"%[result.dawn_capacity,result.beacon_capacity],15,h.WHITE,false,254)
	h.label(x,y+89,"Idle   %s → %s brass/s"%[h.balance(result.link_rate),h.balance(result.beacon_rate)],15,h.WHITE,false,254)
	h.label(x,y+113,"Next   •   Foundry shifts down" if site==1 else "Next   •   Exchange shifts up",14,color,false,254)

func draw_choice(h,site: int,pair: int,handle := ""):
	var s = h.game.state
	var q = fork_quotes[Vector2i(site,pair)]
	if not is_finite(q.finish):
		h.label(321,748,"Finish the current job first",18,h.GOLD,true,710)
		return
	var cost: int = s.North.price(s,site)
	var action: String = "Release to link for "+h.balance(cost)+" brass" if s.brass>=cost else "Release to reserve   •   "+h.balance(ceili(cost-s.brass))+" brass short"
	if handle: action = "Drag the "+handle+" here to link for "+h.amount(cost)+" brass"
	var local := "Reduction" if pair==1 else "Overdrive → Reduction"
	h.label(321,722,s.North.NAMES[site]+"   •   "+action,18,h.GOLD,true,710)
	h.label(321,746,"Torque + "+local+"   •   Link in "+h.duration_text(q.dawn_link),16,h.WHITE,false,710)
	if site>=3:
		h.label(321,771,"Now %.2f → Lift %.2f N·m   •   Tower needs %.1f   •   Lens needs %.2f"%[h.game.north.hub_capacity(s),q.dawn_capacity,q.dawn_load,s.North.lens_load(site)],16,h.MINT,false,710)
		return
	h.label(321,771,"Tower   •   %.1f N·m available, %.1f needed   •   "%[q.dawn_capacity,q.dawn_load]+fork_gain[site],16,h.MINT,false,710)
