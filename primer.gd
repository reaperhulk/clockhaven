extends RefCounted
## Drag from the crank to a cylinder, then release near full compression.
## The yoke drives both the physical valve height and the release window.
const N = preload("res://north.gd")
const OPEN := .78
const MIN_TRAVEL := .16
const GRIP := 28.
var down := false
# The first valve stays under pressure only for this compression stroke.
var anchor := -1
var close_angle := 0.
var origin := 0.
var message := ""
var timer := 0.
var bridge_tip := -1
var last_tip := -1
var last_press := -1
var awarded := 0
var prior := 0.
var after := 0.

func active(game) -> bool:
	var map = game.north
	return map.browsing and map.detail and not map.following and not game.controls_open \
		and map.selected in N.PRESSES and game.state.north[map.selected]==3 \
		and not (game.flight and game.flight.is_running())

func reset():
	bridge_tip = -1
	cancel()
	timer = 0.

func cancel():
	down = false
	anchor = -1

func tick(game, delta: float):
	timer = maxf(0.,timer-delta)
	if not down: return
	if not active(game):
		reset()
		return
	var i: int = game.north.selected
	var work = game.north.sites[i].works
	var j := target(game,game.north.pointer)
	if anchor>=0:
		if in_stroke(game,anchor if j<0 else j): return
		anchor = -1
	if j>=0 and ready(game,j):
		anchor = j
		close_angle = work.rotor_angle-N.direction_at(i)*closing(work,j/work.heads,i)

func in_stroke(game,j: int) -> bool:
	if anchor<0 or j<0 or absi(j-anchor)>1: return false
	var i: int = game.north.selected
	var work = game.north.sites[i].works
	return j/work.heads==anchor/work.heads and ready(game,anchor) and (work.rotor_angle-close_angle)*N.direction_at(i)>=-1e-8

# The same pressure window can return part of the cutting stroke
# through a bypass valve. The next press has its own balance settings.
func balancing(s, i: int) -> bool:
	return not s.cam_orders.is_empty() and N.cam_head(s,N.active_cam(s))==i

func set_valve(s, i: int, j: int) -> bool:
	if balancing(s,i): return j in N.active_cam(s).balanced
	return (s.primed&N.valve_bit(i,j))!=0

func count_set(s, i: int) -> int:
	return N.active_cam(s).balanced.size() if balancing(s,i) else N.primed(s,i)

func neighbor(game,j: int) -> bool:
	var i: int = game.north.selected
	return j!=anchor and j>=0 and j<N.valves(i) and not set_valve(game.state,i,j) and in_stroke(game,j)

func pin(game, work) -> Vector2:
	return game.screen_point(work.pin.to_global(Vector3.UP*.94))

func hit(game, p: Vector2) -> bool:
	if not active(game) or not game.state.couplings[4]: return false
	var i: int = game.north.selected
	return count_set(game.state,i)<N.valves(i) and pin(game,game.north.sites[i].works).distance_to(p)<=GRIP

func press(game, p: Vector2) -> bool:
	if not hit(game,p): return false
	down = true
	anchor = -1
	timer = 0.
	last_tip = -1
	origin = game.north.sites[game.north.selected].works.rotor_angle
	return true

func target(game, p: Vector2) -> int:
	var i: int = game.north.selected
	var work = game.north.sites[i].works
	for j in N.valves(i):
		if set_valve(game.state,i,j): continue
		if game.screen_point(work.valve_tip(j)).distance_to(p)<=GRIP: return j
	return -1

func ready(game, j: int) -> bool:
	var work = game.north.sites[game.north.selected].works
	return game.state.couplings[4]!=0 and game.state.speed>0 and absf(work.rotor_angle-origin)>=MIN_TRAVEL \
		and work.compression(j/work.heads)>=OPEN

# Compression is a cosine around the outward end of the slide.
# Predict the leading edge in the actual direction of this press.
func phase(work, bank: int, i: int) -> float:
	var center := 0. if work.radial else signf(work.banks[bank].position.x)*PI/2
	return (work.rotor_angle-center)*N.direction_at(i)

func closing(work, bank: int, i: int) -> float:
	var half := acos(2.*OPEN-1.)
	return clampf(wrapf(phase(work,bank,i),-PI,PI)+half,0.,2.*half)

func remaining(work, bank: int, i: int) -> float:
	var half := acos(2.*OPEN-1.)
	var lead := maxf(0.,MIN_TRAVEL-absf(work.rotor_angle-origin))
	var angle_left := fposmod(phase(work,bank,i)-lead+PI,TAU)-PI
	if absf(angle_left)<=half: return lead
	return lead+fposmod(angle_left-half,TAU)

func release(game, p: Vector2):
	if not down: return
	if not active(game):
		cancel()
		return
	var j := target(game,p)
	var extra := anchor if neighbor(game,j) else -1
	cancel()
	timer = 1.4
	if j<0:
		message = "Drag the crank pin to an open ring"
	elif not ready(game,j):
		var work = game.north.sites[game.north.selected].works
		if not game.state.couplings[4] or game.state.speed<=0:
			message = "Press stopped   •   Check the drive before trying again"
		elif absf(work.rotor_angle-origin)<MIN_TRAVEL:
			message = "Released too soon   •   Let the crank turn until the ring is teal"
		elif wrapf(phase(work,j/work.heads,game.north.selected),-PI,PI)<0:
			message = "Compression ended   •   Release before the teal arc runs out"
		else:
			message = "Still compressing   •   Hold until the ring turns teal"
	elif balancing(game.state,game.north.selected):
		var job := N.active_cam(game.state)
		job.balanced.append(j)
		if extra>=0: job.balanced.append(extra)
		N.govern(game.state)
		message = "Pressure returned   •   %.1f N·m load"%N.cam_load(game.state)
		game.play_sound(game.LATCH,-4.)
		game.save()
	else:
		last_tip = j
		last_press = game.north.selected
		awarded = 2 if extra>=0 else 1
		prior = steady_hub(game.state)
		game.state.primed |= N.valve_bit(game.north.selected,j)
		message = "Valve primed   •   +%.2f N·m at the motor until rewind"%N.VALVE_TORQUE
		if extra>=0:
			game.state.primed |= N.valve_bit(game.north.selected,extra)
			message = "Two valves primed   •   +%.2f N·m at the motor until rewind"%(2*N.VALVE_TORQUE)
		after = steady_hub(game.state)
		game.play_sound(game.LATCH,-4.)
		game.save()

# Show the permanent gain at the selected ratio, excluding spring power.
func steady_hub(s) -> float:
	return s.stall_torque()/(s.ratio(s.drive)*s.gearing(s.couplings[4]))

func gain_box(game, work, j: int) -> Rect2:
	var map = game.north
	var i: int = map.selected
	var p: Vector2 = game.screen_point(work.valve_tip(j))
	var blocked := [Rect2(pin(game,work)-Vector2(34,34),Vector2(68,68))]
	for k in N.valves(i):
		blocked.append(Rect2(game.screen_point(work.valve_tip(k))-Vector2(33,33),Vector2(66,66)))
	for dest in map.workshop_links(game.state):
		var sign: Rect2 = map.workshop_sign(game,dest)
		if map.workshop_gears(game,dest): sign = sign.merge(map.workshop_socket(game,dest,2))
		blocked.append(sign.grow(6))
	if map.workshop_shipping(game.state): blocked.append(map.shipping_sign(game).grow(6))
	if not map.workshop_ready(game.state) and not map.workshop_links(game.state).is_empty():
		blocked.append(Rect2(270,96,740,94))
	var sign_x := 1 if p.x>=640 else -1
	for offset in [Vector2(161*sign_x,0),Vector2(-161*sign_x,0),Vector2(0,82),Vector2(0,-82),Vector2(161*sign_x,88),Vector2(161*sign_x,-88)]:
		var pos: Vector2 = (p+offset-Vector2(112,31)).round()
		var box := Rect2(pos.clamp(Vector2(22,103),Vector2(1034,621)),Vector2(224,62))
		var clear := true
		for obstacle in blocked:
			if box.intersects(obstacle):
				clear = false
				break
		if clear: return box
	return Rect2()

func draw_gain(h,work,focus: int):
	var game = h.game
	var s = game.state
	var i: int = game.north.selected
	if balancing(s,i) or not s.couplings[4] or game.north.held>=0: return
	if down:
		if focus<0: return
	elif timer<=0 or last_tip<0 or last_press!=i: return
	var j := focus if down else last_tip
	var box := gain_box(game,work,j)
	if not box.has_area(): return
	var count := awarded
	# If the player shifts immediately, show the same valves at the
	# new ratio so the readout stays comparable with the drive.
	var finish := steady_hub(s)
	var start := prior if finish==after else finish-awarded*N.valve_gain(s)
	var live := true
	if down:
		live = ready(game,j)
		count = 2 if neighbor(game,j) else 1
		start = finish
		finish = start+count*N.valve_gain(s)
	var p: Vector2 = game.screen_point(work.valve_tip(j))
	var tip := p.clamp(box.position,box.end)
	var ink: Color = h.MINT if live else h.GOLD
	h.draw_line(p.move_toward(tip,31),tip,h.INK,6,true)
	h.draw_line(p.move_toward(tip,31),tip,ink,2,true)
	h.panel(box.position.x,box.position.y,224,62,h.INK,ink,13)
	var action := "Primed" if not down else ("Release" if live else "Hold")
	var title := action+"   •   "+("Two valves" if count==2 else "One valve")
	h.label(box.position.x,box.position.y+24,title,16,ink,true,224)
	h.label(box.position.x,box.position.y+47,"Hub   %s → %s N·m"%[String.num(start,3),String.num(finish,3)],15,h.WHITE,false,224)

func footer(h, links := false):
	var game = h.game
	var s = game.state
	var i: int = game.north.selected
	var count := count_set(s,i)
	var title := "%s   •   %d / %d valves   •   %.2f N·m at motor"%[N.NAMES[i],count,N.valves(i),s.stall_torque()]
	var speed: float = s.speed*s.ratio(s.drive)*s.gearing(s.couplings[4])*N.tool_ratio(i)*60/TAU
	var line := "32 → %d teeth   •   %.1f cycles/min"%[N.PLAN[i][1],speed]
	if count:
		line += "   •   Valves +%.2f N·m at motor"%[count*N.VALVE_TORQUE]
		if s.couplings[4]: line += " → +%.2f N·m at hub"%(count*N.valve_gain(s))
	elif s.couplings[4]: line += "   •   +%.3f N·m at hub per valve"%N.valve_gain(s)
	var tip := "Drag the gold crank pin to a valve   •   +%.2f N·m at motor"%N.VALVE_TORQUE
	if links:
		tip = "All valves primed   •   Drag the crank pin to a district to lay a bridge"
		if timer>0: tip = message
	elif count==N.valves(i): tip = message if timer>0 else "All valves primed   •   Torque boost lasts until rewind"
	elif not s.couplings[4]: tip = "Press 1 to connect the drive"
	elif timer>0: tip = message
	elif down:
		var j := target(game,game.north.pointer)
		tip = "Hold over a valve   •   Release when its ring turns teal"
		if anchor>=0 and j<0 and (neighbor(game,anchor-1) or neighbor(game,anchor+1)): tip = "Sweep to the neighboring ring before the teal arc runs out"
		if j>=0:
			var work = game.north.sites[i].works
			tip = "Hold here until the ring turns teal"
			if neighbor(game,j): tip = "Release to balance two valves" if balancing(s,i) else "Release for two valves   •   +%.2f N·m at motor"%(2*N.VALVE_TORQUE)
			elif ready(game,j):
				tip = "Release now   •   Compression stroke"
				if j==anchor and (neighbor(game,j-1) or neighbor(game,j+1)):
					tip = "Release for one   •   Sweep to a linked ring for two"
			elif speed>0:
				var wait := remaining(work,j/work.heads,i)*60/TAU/speed
				tip = "Hold here   •   Release on teal in ~%.1f s"%maxf(.1,wait)
	var tooling: String = game.north.tooling_line(s,i)
	if tooling: line = tooling
	if balancing(s,i):
		title = "%s   •   %d / %d bypass valves   •   %.1f N·m load"%[N.NAMES[i],count,N.valves(i),N.cam_load(s)]
		line = "Pressing %d%%   •   %.1f cycles/min   •   Esc for map"%[floori(100*N.cam_fraction(s,N.active_cam(s))),speed]
		if count==N.valves(i): tip = "Balanced   •   Cutting load reduced by 65%"
		elif not down: tip = "Drag crank to valve on compression to reduce cutting load"
		if N.required_shift(s,N.cam_load(s))!=N.Shift.NONE: tip = "Press 1 for Reduction or A for the governor"
	h.label(321,724,title,19,h.GOLD,true,710)
	h.label(321,747,tip,16,h.MINT,false,710)
	h.label(321,770,line,15,h.FAINT,false,710)

# A separate gesture keeps a missed compression stroke from placing an order.
func bridge_at(game,p: Vector2) -> int:
	var i: int = game.north.selected
	var work = game.north.sites[i].works
	for j in N.valves(i):
		if not set_valve(game.state,i,j): continue
		if game.screen_point(work.valve_tip(j)).distance_to(p)<=GRIP: return j
	return -1

func bridge_hint(s,i: int,load: float) -> String:
	if not s.couplings[4]: return "Drive disconnected"
	var capacity := N.lift_capacity(s,s.couplings[4])
	if capacity>load: return "%.2f N·m spare"%(capacity-load)
	for count in range(1,N.valves(i)-N.primed(s,i)+1):
		var spare := capacity+count*N.valve_gain(s)-load
		if spare>0.000001:
			return "Prime %d → %.2f spare"%[count,spare]
	return "%.2f N·m short"%(load-capacity)

func draw_bridges(h,exits: PackedInt32Array):
	var game = h.game
	var s = game.state
	var i: int = game.north.selected
	var width := 260+220*exits.size()
	var x := 640-width/2
	var current := N.lift_capacity(s,s.couplings[4])
	var reduced := N.lift_capacity(s,1,true)
	var compare: bool = reduced>current
	var height := 82 if compare else 60
	h.panel(x,102,width,height,h.INK,h.EDGE,14)
	h.label(x,127,"Drag a checked valve",17,h.MINT,true,260)
	h.label(x,148,"Current gears   •   %.2f N·m"%current,14,h.WHITE,false,260)
	if compare:
		var action := "Reduction [1]"
		if s.drive: action = "Torque [X]" if s.couplings[4]==1 else "Torque [X] + [1]"
		h.label(x,170,action+"   •   %.2f N·m"%reduced,14,h.MINT,false,260)
	x += 260
	for dest in exits:
		var load := maxf(N.tower_load(dest),N.lens_load(dest))
		h.draw_line(Vector2(x,114),Vector2(x,90+height),h.EDGE,1)
		h.label(x,127,N.NAMES[dest]+"   •   "+String.num(load,2)+" N·m",16,h.GOLD,true,220)
		h.label(x,148,bridge_hint(s,i,load),15,h.WHITE if current>load else h.GOLD,false,220)
		if compare:
			var alt := "%.2f N·m spare"%(reduced-load) if reduced>load else "More torque needed"
			h.label(x,170,alt,15,h.MINT,false,220)
		x += 220

func draw(h, early := false):
	var game = h.game
	var map = game.north
	var i: int = map.selected
	var work = map.sites[i].works
	var crank := pin(game,work)
	var focus := target(game,map.pointer) if down else -1
	if down:
		var end: Vector2 = game.screen_point(work.valve_tip(focus)) if focus>=0 else map.pointer
		var link := neighbor(game,focus)
		var pivot: Vector2 = game.screen_point(work.valve_tip(anchor)) if anchor>=0 and (focus<0 or link) else end
		h.draw_line(crank,pivot,h.INK,7,true)
		h.draw_line(crank,pivot,h.GOLD,3,true)
		if pivot!=end:
			h.draw_line(pivot,end,h.INK,7,true)
			h.draw_line(pivot,end,h.MINT if link else h.GOLD,3,true)
		if focus==anchor and anchor>=0:
			for j in [anchor-1,anchor+1]:
				if not neighbor(game,j): continue
				var next: Vector2 = game.screen_point(work.valve_tip(j))
				var dir := end.direction_to(next)
				var tip := next-dir*24
				var wing := dir.orthogonal()*6
				h.draw_line(end+dir*27,tip,h.INK,8,true)
				h.draw_line(end+dir*27,tip,h.MINT,3,true)
				h.draw_colored_polygon(PackedVector2Array([tip,tip-dir*9-wing,tip-dir*9+wing]),h.MINT)
	if count_set(game.state,i)<N.valves(i):
		h.draw_circle(crank,22,h.INK,false,7,true)
		h.draw_circle(crank,22,h.GOLD,false,3,true)
	for j in N.valves(i):
		var p: Vector2 = game.screen_point(work.valve_tip(j))
		if set_valve(game.state,i,j):
			if early:
				h.draw_circle(p,21,h.INK,true,-1,true)
				h.draw_circle(p,20,h.MINT,false,3,true)
			else: h.draw_circle(p,11,h.INK,true,-1,true)
			h.draw_polyline(PackedVector2Array([p+Vector2(-6,0),p+Vector2(-2,5),p+Vector2(6,-5)]),h.MINT,3,true)
			continue
		var r := 27. if j==focus or j==anchor else 23.
		var load: float = work.compression(j/work.heads)
		var live := ready(game,j) if down else load>=OPEN
		h.draw_circle(p,r,h.INK,false,8,true)
		h.draw_arc(p,r,-PI/2,-PI/2+TAU*(1. if live else load),36,h.MINT if live else h.GOLD,4,true)
		if live and down and (j==focus or j==anchor):
			var fraction := closing(work,j/work.heads,i)/(2.*acos(2.*OPEN-1.))
			h.draw_circle(p,r-7,h.INK,false,5,true)
			h.draw_arc(p,r-7,-PI/2,-PI/2+TAU*fraction,40,h.MINT,3,true)
	draw_gain(h,work,focus)
