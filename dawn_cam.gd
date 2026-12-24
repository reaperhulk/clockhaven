extends RefCounted
## A direct Sun drag preserves both ratios. A detour through either fork
## selects Torque, with a choice of steady or timed local gearing.
var slot := 0
var origin := Vector2.ZERO
var stamp := []
var until := 0
var quotes := []
const SIZE := Vector2(554,259)

func pickup(g):
	slot = 0
	stamp.clear()
	# Place the forks off the straight Sun-to-gate stroke, even after
	# orbiting. Keep them fixed for the duration of this gesture.
	var sun: Vector2 = g.sun_point()
	var gate: Vector2 = g.dawn_target()
	var best := -INF
	for left in [28,698]:
		for top in [111,434]:
			var pos := Vector2(left,top)
			var gap := INF
			for i in 21:
				var p := sun.lerp(gate,i/20.)
				gap = minf(gap,p.distance_to(p.clamp(pos,pos+SIZE)))
			if gap>best:
				best = gap
				origin = pos

func center(pair: int) -> Vector2:
	return origin+Vector2(48+(pair-1)*269,112)

func trace(g,p: Vector2):
	if g.dawn_drop(p): return
	if p.distance_to(g.sun_point())<g.hud.sun_radius():
		slot = 0
		return
	# Keep a chosen gear engaged across the return stroke even if
	# the other gear lies between it and the gate after orbiting.
	if slot: return
	for pair in [1,2]:
		if p.distance_to(center(pair))<=36: slot = pair

func configure(s,choice: int,pending := 0.):
	if not choice: return
	s.shift(false,pending)
	s.couplings[4] = choice
	s.dawn_return = choice==2

func connect_gate(g):
	# Revalidate the original, unoccupied gate before changing the drive.
	if not g.dawn_visible(): return
	configure(g.state,slot,g.island.pending_input())
	g.north.begin(g,0)

func refresh(s):
	var key := [s.get_instance_id(),s.drive,s.couplings[4],s.queued_winds,s.reserve>0,s.motor_torque(),
		s.brass>=s.North.price(s,0),s.twin_press,s.bank_stop()]
	if key==stamp and Time.get_ticks_msec()<until: return
	stamp = key
	until = Time.get_ticks_msec()+250
	quotes.clear()
	for choice in 3:
		var plan = s.simulation_copy()
		configure(plan,choice)
		if not plan.couplings[4]: plan.couplings[4] = 1
		quotes.append(plan.district_quote(0))

func result(h,i: int) -> String:
	var q = quotes[i]
	if is_finite(q.finish): return h.duration_text(q.finish)
	return h.game.state.North.STAGES[q.stalled_stage]+" stalls" if q.stalled_stage>=0 else "Stall"

func draw(h):
	var g = h.game
	var s = g.state
	refresh(s)
	var sun: Vector2 = g.sun_point()
	var gate: Vector2 = g.dawn_target()
	var ready: bool = g.dawn_drop(g.pointer)
	var end: Vector2 = gate if ready else g.pointer
	var tint: Color = h.GOLD if ready else h.MINT
	var grip := center(slot) if slot else sun
	h.sun_marks(sun,h.sun_radius()+5,h.MINT)
	h.sun_marks(gate,g.dawn_radius(),tint)
	if not ready:
		var dir := sun.direction_to(gate)
		g.north.arrow(h,sun+dir*(h.sun_radius()+10),gate-dir*(g.dawn_radius()+6),h.MINT,false)
	var stroke := PackedVector2Array([sun,grip,end] if slot else [sun,end])
	h.draw_polyline(stroke,h.INK,7,true)
	h.draw_polyline(stroke,tint,3,true)
	var x := origin.x
	var y := origin.y
	h.panel(x,y,SIZE.x,SIZE.y,h.INK,h.EDGE,18)
	h.label(x+18,y+31,"Dawn Gate",22,h.GOLD,true)
	h.label(x+174,y+30,"Beacon opens the Forge and Mint",17,h.WHITE)
	h.label(x+18,y+56,"Drag via a gear for Torque or straight to the gate to keep your gears",15,h.FAINT)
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
	var q = quotes[slot]
	var caption := "Current gears" if not slot else "Torque + Reduction" if slot==1 else "Overdrive → Reduction"
	var summary := caption+"   •   "+result(h,slot)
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
	var goal := "Drag through a gear, then onto the marked gate"
	var help := "Release away from the gate to cancel   •   Esc"
	if ready:
		goal = "Release to pay "+h.balance(price)+" brass for the link" if s.brass>=price else "Release to reserve   •   "+h.balance(ceili(price-s.brass))+" more brass needed"
		if is_inf(q.finish): help = result(h,slot)+"   •   Pass through Reduction before dropping"
		else: help = "Link in "+h.duration_text(q.dawn_link)+"   •   Tower and beacon ordered later"
	elif slot:
		goal = "Continue to Dawn Gate   •   "+caption
		help = "Return to the Sun to clear the gear   •   Esc cancels"
	h.label(227,742,goal,21,tint,true,826)
	h.label(227,768,help,16,h.WHITE,false,826)

# The first fork shares the Sun cam. Keep the price/name target for
# straight links. Each socket below it commits gearing and the link
# together, so passing over a gear never mutates the live city.
var fork_quotes := {}
var fork_gain := {}
var fork_stamp := []
var fork_until := 0

func socket_box(box: Rect2, pair: int) -> Rect2:
	return Rect2(box.position+Vector2(0,box.size.y+10+(pair-1)*76),Vector2(box.size.x,68))

func socket(g, site: int, p: Vector2) -> int:
	if site not in [1,2] or g.north.detail or not g.north.gate_source(g.state): return 0
	var box: Rect2 = g.north.site_tag(g,site)
	for pair in [1,2]:
		if socket_box(box,pair).has_point(p): return pair
	return 0

func refresh_fork(s):
	var key := [s.get_instance_id(),s.drive,s.couplings[4],s.queued_winds,s.reserve>0,s.motor_torque(),
		s.brass>=s.North.price(s,1),s.twin_press,s.bank_stop(),s.jobs.size(),s.planned_job()]
	if key==fork_stamp and Time.get_ticks_msec()<fork_until: return
	fork_stamp = key
	fork_until = Time.get_ticks_msec()+250
	for pair in [1,2]:
		var plan = s.simulation_copy()
		configure(plan,pair)
		for site in [1,2]:
			if pair==1: fork_gain[site] = s.North.beacon_gain(plan,site)
			fork_quotes[Vector2i(site,pair)] = plan.district_quote(site)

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
		h.cog(Vector2(x+28,y+34),17,color,0.,20 if pair==1 else 14)
		h.label(x+54,y+21,"Steady Reduction" if pair==1 else "Timed shift",16,color,true)
		if is_finite(q.finish):
			h.label(x+54,y+41,"Link "+h.duration_text(q.dawn_link)+"   •   Lit "+h.duration_text(q.finish),14,h.WHITE)
			h.label(x+54,y+59,"≈ "+h.amount(q.balance)+" brass left",14,h.FAINT)
		else:
			h.label(x+54,y+46,"Finish current job",15,h.FAINT)

func draw_choice(h,site: int,pair: int):
	var s = h.game.state
	var q = fork_quotes[Vector2i(site,pair)]
	if not is_finite(q.finish):
		h.label(321,748,"Finish the current job first",18,h.GOLD,true,710)
		return
	var cost: int = s.North.price(s,site)
	var action: String = "Release to link for "+h.balance(cost)+" brass" if s.brass>=cost else "Release to reserve   •   "+h.balance(ceili(cost-s.brass))+" brass short"
	var local := "Reduction" if pair==1 else "Overdrive → Reduction"
	h.label(321,722,s.North.NAMES[site]+"   •   "+action,18,h.GOLD,true,710)
	h.label(321,746,"Torque + "+local+"   •   Link in "+h.duration_text(q.dawn_link),16,h.WHITE,false,710)
	h.label(321,771,"Tower   •   %.1f N·m available, %.1f needed   •   "%[q.dawn_capacity,q.dawn_load]+fork_gain[site],16,h.MINT,false,710)
