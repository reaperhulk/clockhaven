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
