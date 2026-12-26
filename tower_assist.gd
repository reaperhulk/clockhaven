extends "res://hand_pawl.gd"
## Push a seated idler or the lens handwheel. Backward travel
## disengages the hand and must be retraced before the next push.
const N = preload("res://north.gd")
var held := false
var selector := preload("res://lens_selector.gd").new()
var at_hub := false
const HUB_RADIUS := 1.48
const HUB_START := .72

func hub_ready(game) -> bool:
	return in_view(game) and N.can_push_hub(game.state) and not game.controls_open

func hub_center(game) -> Vector2:
	var hub: Node3D = game.north.sites[game.north.selected].hub
	return game.screen_point(hub.global_position+Vector3.UP*.075)

func hub_hit(game,p: Vector2) -> bool:
	if not hub_ready(game): return false
	var v: Vector2 = (p-hub_center(game))/Vector2(1,game.view_sine)*game.zoom/800.
	return v.length()>=1.29 and v.length()<=1.74 and v.angle()>=HUB_START-.09 and v.angle()<=PI-HUB_START+.09

var waiting := false
var grip_point := Vector2.ZERO
var grip_origin := Vector2.ZERO
var shaft := 0.0

# Compare the finish time without the hand at each end of a stroke.
# Quotes include the work already done, spring decay and free coasting.
# Reuse the closing quote for the next sample on a continuous pull.
class HandTiming:
	var measured
	var site := -1
	var stage := -1
	var saved := 0.0
	var baseline := INF
	var elapsed := 0.0
	var sampling := false
	var pushed := false
	var sample_age := 0.0
	var slot := 0
	var fast := false
	var governor := false
	var reserve := 0.0
	var winds := 0

	func same_stage(s) -> bool:
		if measured!=s or site!=s.north_site: return false
		if site<0: return s.Skyway.working(s) and stage==s.Skyway.count(s)
		return stage==s.north[site]

	func remaining_time() -> float:
		if site<0: return measured.simulation_copy().hoist_seconds()
		return measured.north_seconds(slot)

	func same_drive(s) -> bool:
		return slot==s.couplings[4] and fast==s.drive and governor==s.governor and s.reserve<=reserve and s.queued_winds<=winds

	func measure(s, arc: float):
		if not arc and not measured: return
		if not same_stage(s):
			sampling = false
			measured = null
			saved = 0.
			sample_age = 0.
			if arc:
				measured = s
				site = s.north_site
				stage = s.north[site] if site>=0 else s.Skyway.count(s)
		if sampling and not same_drive(s): sampling = false
		if not sampling and arc:
			sampling = true
			pushed = false
			slot = s.couplings[4]
			fast = s.drive
			governor = s.governor
			baseline = remaining_time()
			elapsed = 0.

	func record(s, dt: float):
		if not measured: return
		sample_age = maxf(0,sample_age-dt)
		if not sampling: return
		if not same_stage(s):
			sampling = false
			return
		# Changes inside the motor step (automatic shifts and queued winds)
		# are part of the forecast. Only external input resets the comparison.
		slot = s.couplings[4]
		fast = s.drive
		reserve = s.reserve
		winds = s.queued_winds
		pushed = pushed or s.hand_work>0
		elapsed += dt
		if elapsed>=.2-1e-8: sample_gain()

	func sample_gain():
		# A stationary grip, blocked pawl or reversal earns no credit.
		# Avoid repeating the forecast every frame on a stalled motor.
		if not pushed:
			sampling = false
			return
		pushed = false
		var remaining := remaining_time()
		if is_finite(baseline) and is_finite(remaining):
			var gain := baseline-elapsed-remaining
			if gain>1e-6:
				saved += gain
				sample_age = 3.
		baseline = remaining
		elapsed = 0.

	func close_stroke():
		if sampling and same_stage(measured) and same_drive(measured): sample_gain()
		sampling = false

var timing := HandTiming.new()

func available(game) -> bool:
	if at_hub: return hub_ready(game)
	return in_view(game) and N.can_push(game.state) and not game.controls_open

# The hand may follow the rising rim before it seats. The shaft still
# gets no work until the pickup cam is actually engaged.
func approaching(game) -> bool:
	if not in_view(game) or game.controls_open or not lens(game): return false
	var s = game.state
	return s.couplings[4]!=0 and s.north_left>0 and not N.engaged(s,s.north_site)

func in_view(game) -> bool:
	var map = game.north
	return map.browsing and map.detail and map.selected==game.state.north_site and map.selected>=0 and not (game.flight and game.flight.is_running())

func lens(game) -> bool:
	return game.state.north[game.north.selected]==2

# A drag stays on the original axle even if the pointer crosses the
# contact patch or the next pair starts turning under the hand.
const TABLE := 4
var axle := -1

func table_ready(game) -> bool:
	var i: int = game.north.selected
	var s = game.state
	return i>0 and s.north_site==i and s.north[i]==1 and s.north_left>0 and N.work(s,i)-s.north_left>=N.PITCH


func pin_center(game, j: int) -> Vector2:
	var site = game.north.sites[game.north.selected]
	var wheel: Node3D = site.works.rotor if j==TABLE else site.chain[j]
	return game.screen_point(wheel.to_global(Vector3.UP*.075))

func pin_radius(game) -> float:
	return .8*800/game.zoom

func pin_at(game,p: Vector2) -> int:
	var i: int = game.north.selected
	var s = game.state
	var count := 4
	if s.north[i]==0 and N.link_travel(s,i)<N.relay_angle(i)+N.PITCH:
		count = 2
	# Meridian covers the first pinion at Dawn Gate.
	var best := -1
	var nearest := 1.12
	for j in range(1 if i==0 else 0,count):
		var r: float = ((p-pin_center(game,j))/Vector2(1,game.view_sine)).length()/pin_radius(game)
		if r>=.35 and r<=nearest:
			best = j
			nearest = r
	if best<0 and table_ready(game):
		var v := (p-pin_center(game,TABLE))/Vector2(1,game.view_sine)
		var reach: float = v.length()*game.zoom/(800*N.table_radius(i))
		if reach>=.83 and reach<=1.07: return TABLE
	return best

func pin(game) -> int:
	if axle>=0: return axle
	if game.state.north[game.north.selected]==1: return 2
	return 1 if game.north.selected==0 else 0

func brass(game) -> bool:
	return not lens(game) and pin(game)%2==1

func center(game) -> Vector2:
	if at_hub: return hub_center(game)
	if lens(game):
		var rim: Node3D = game.north.sites[game.north.selected].rim
		return game.screen_point(rim.global_position+Vector3.UP*.086)
	return pin_center(game,pin(game))

func radius(game) -> float:
	if at_hub: return HUB_RADIUS*800/game.zoom
	if axle==TABLE: return N.table_radius(game.north.selected)*800/game.zoom
	return game.north.RIM_RADIUS*800/game.zoom if lens(game) else pin_radius(game)

func local(game,p: Vector2) -> Vector2:
	return (p-center(game))/Vector2(1,game.view_sine)/radius(game)

func release():
	work_press = Vector4i.ZERO
	selector.reset()
	rescue_site = -1
	timing.close_stroke()
	at_hub = false
	held = false
	waiting = false
	axle = -1
	sweep = 0
	reset_samples()
	slack = 0

func can_grip(game,p: Vector2) -> bool:
	if not lens(game): return pin_at(game,p)>=0
	var v := local(game,p)
	# The front arc is the part of the wheel clear of the lens.
	return v.y>=0 and absf(v.length()-1)<=.18

func press(game,p: Vector2) -> bool:
	release()
	if hub_hit(game,p):
		at_hub = true
	elif not available(game) and not approaching(game): return false
	elif lens(game):
		if not can_grip(game,p): return false
		waiting = approaching(game)
		grip_origin = p
		grip_point = p
		if waiting: selector.begin(game,local(game,p))
	else:
		axle = pin_at(game,p)
		if axle<0: return false
	if offer_shift(game):
		rescue_site = game.state.north_site
		rescue_stage = game.state.north[rescue_site]
		original = current_cell(game.state)
		rescue_fast = game.north.timing.fast
		rescue_slot = game.north.timing.slot
	shaft = game.state.shafts[4]
	previous = local(game,p)
	held = true
	return held

# The two copper idlers and hub all turn in the same direction.
# A positive world Y rotation projects counterclockwise on screen.
func sense(game) -> float:
	return N.direction_at(game.north.selected) if axle==TABLE or brass(game) else -N.direction_at(game.north.selected)

func direction(game) -> String:
	return "clockwise" if sense(game)>0 else "counterclockwise"

func instruction(game) -> String:
	if at_hub: return "Turn the base gear "+direction(game)
	if axle==TABLE: return "Turn the large wheel "+direction(game)
	if brass(game): return "Turn brass "+direction(game)
	return ("Turn the rim " if lens(game) else "Turn copper ")+direction(game)

func move(game,p: Vector2):
	if at_hub and local(game,p).y<0:
		# The tower masks the far side. Take a fresh grip at the front.
		release()
		return
	if waiting:
		# Reproject both endpoints at the same height. Neither vertical
		# travel nor any strokes before contact can wind up the pawl.
		var prior := grip_point
		grip_point = p
		if not available(game):
			# The hand may stay put while the rim rises past the cursor.
			# Keep a small dead zone around the original press for jitter.
			if not approaching(game) or (p.distance_to(grip_origin)>8 and not can_grip(game,p)):
				release()
			elif p.distance_to(grip_origin)>8:
				previous = local(game,p)
				selector.trace(game,previous)
			return
		if p==prior: return
		previous = local(game,prior)
		waiting = false
	trace_turn(local(game,p),sense(game))

func consume(game, delta: float) -> float:
	if not held: return 0
	if waiting and approaching(game): return 0
	if not available(game):
		release()
		return 0
	shaft = game.state.shafts[4]
	# Express workshop pitch travel at the 16T idler.
	var scale: float = game.north.sites[game.north.selected].works.teeth/16. if axle==TABLE else 1.
	return take_turn(delta,scale,game.state.HAND_HUB_SPEED*(1 if lens(game) else 2))

# Average actual hand work over hub travel, including any part of the
# tick after the pawl ran out of arc. No torque credit for a reversal.
func torque(s) -> float:
	var travel: float = s.shafts[4]-shaft
	return s.hand_work/travel if held and travel>1e-8 else 0.

func hub_guide(h):
	var game = h.game
	var path := turn_path(game,hub_center(game),HUB_RADIUS*800/game.zoom,N.direction_at(game.north.selected)<0,true,HUB_START)
	draw_arrow(h,path)

func rising_guide(h):
	var game = h.game
	var s = game.state
	var i: int = s.north_site
	var ratio := clampf(N.fraction(s,i)/N.rim_fraction(i),0,1)
	var p := center(game)
	var r := radius(game)
	var forward := sense(game)>0
	var path := turn_path(game,p,r,forward,true)
	if selector.visible(s):
		selector.guide(h,path,p,r)
		return
	h.draw_polyline(path,h.INK,8,true)
	h.draw_polyline(path,h.FAINT,3,true)
	var end := ratio*(path.size()-1)
	var lit := path.slice(0,int(end)+1)
	lit.append(path[int(end)].lerp(path[mini(int(end)+1,path.size()-1)],end-int(end)))
	h.draw_polyline(lit,h.GOLD,4,true)
	var grip := path[0]
	if held: grip = p+previous.normalized()*Vector2(1,game.view_sine)*r
	h.draw_circle(grip,9,h.INK,false,6,true)
	h.draw_circle(grip,9,h.GOLD,false,3,true)
	var text := "Hold the rim" if not held else "Wait for the arrow"
	if selector.shifted and not s.drive: text = "Torque engaged"
	if not held and hub_ready(game): text = String.num(N.pickup_load(s,i),2)+" N·m at 50%"
	h.panel(p.x+r+28,p.y-18,184,37,h.INK,h.GOLD,12)
	h.label(p.x+r+28,p.y+7,text,17,h.GOLD,false,184)

# At rest the motor must exceed the load even after the full hand
# contribution. A moving rim can still accept work as it slows down.
func blocked_by(s) -> float:
	if not N.stalled(s): return -1.
	var motor: float = s.shaft_capacity(s.drive)/s.gearing(s.couplings[4])
	return N.force(s,s.north_site)-motor-2*s.HAND_TORQUE

# Pull the same wheel down to engage the high-torque pair. Leave the
# four queue targets to the left free for next-stage latches.
const RESCUE := Rect2(607,704,418,60)
var rescue_fast := false
var rescue_slot := 0
var rescue_site := -1
var rescue_stage := -1

func offer_shift(game, fresh := false) -> bool:
	var s = game.state
	var i: int = s.north_site
	if i<0 or s.north_left<=0 or not available(game) or at_hub or s.north[i]==0: return false
	if not s.drive and s.couplings[4]==1: return false
	if held and (i!=rescue_site or s.north[i]!=rescue_stage or original!=current_cell(s)): return false
	var plan = game.north.running_plan(s,i,fresh)
	if not plan.worth_shifting(): return false
	if held and (plan.fast!=rescue_fast or plan.slot!=rescue_slot): return false
	# A short-lived spring boost can win a time comparison. Only call
	# it a recovery when the unassisted drive can carry this load.
	return target_capacity(s,plan)>maxf(N.forecast(s,s.couplings[4]).x,N.force(s,i))

func target_capacity(s,plan) -> float:
	return s.stall_torque()/s.ratio(plan.fast)/s.gearing(plan.slot)

func shift_target(game) -> bool:
	var map = game.north
	var s = game.state
	return held and rescue_site>=0 and rescue_site==s.north_site and rescue_stage==s.north[rescue_site] and RESCUE.has_point(map.pointer) and map.pointer.distance_to(map.start)>50

# Keep the four options in fixed positions throughout the stroke.
# Each row sets the motor and each column sets the local drum.
var board := Rect2(846,110,406,234)
var receipt := 0.
var receipt_site := -1
var receipt_stage := -1
var receipt_cell := -1
var receipt_from := 0.
var original := -1

# Pick a corner clear of all four idlers and the larger table. Never
# move a target after the player has taken hold of a gear.
func place_board(game):
	var best := -INF
	for corner in [Vector2(846,110),Vector2(28,110),Vector2(846,432),Vector2(28,432)]:
		var rect := Rect2(corner,board.size)
		var dist := INF
		if lens(game):
			var p := center(game)
			dist = p.distance_to(p.clamp(rect.position,rect.end))-radius(game)
		else:
			for j in (5 if table_ready(game) else 4):
				var p := pin_center(game,j)
				var r: float = N.table_radius(game.north.selected)*800/game.zoom if j==TABLE else pin_radius(game)
				dist = minf(dist,p.distance_to(p.clamp(rect.position,rect.end))-r)
		if corner==board.position: dist += 12. # Keep a near tie stable as the rim rises.
		if dist>best:
			best = dist
			board.position = corner

func cell_box(index: int) -> Rect2:
	return Rect2(board.position+Vector2(88+155*(index%2),58+72*(index>>1)),Vector2(148,66))

func cell_at(p: Vector2) -> int:
	for index in 4:
		if cell_box(index).has_point(p): return index
	return -1

func current_cell(s) -> int:
	return 2*int(s.drive)+s.couplings[4]-1

func cell_capacity(s, index: int) -> float:
	return s.stall_torque()/s.ratio(index>=2)/s.gearing(1+index%2)

func viable(s, plan, index: int) -> bool:
	return index>=0 and index!=current_cell(s) and is_finite(plan.times[index]) and plan.loaded[index].x>N.force(s,s.north_site)

func showing_result(game) -> bool:
	var s = game.state
	return receipt>0 and not held and s.north_left>0 and current_cell(s)==receipt_cell and available(game) and s.north_site==receipt_site and s.north[receipt_site]==receipt_stage

func draw_board(h, offered: bool):
	var game = h.game
	var map = game.north
	var s = game.state
	var i: int = s.north_site
	var plan = map.running_plan(s,i)
	var load := N.force(s,i)
	if not held and offered: place_board(game)
	var current := current_cell(s)
	var hover := cell_at(map.pointer if held else h.mouse)
	var x := board.position.x
	var y := board.position.y
	var result := not offered
	if held and hover>=0:
		var start := center(game)
		var tip := start.clamp(board.position,board.end)
		h.draw_line(start,tip,h.INK,6,true)
		h.draw_dashed_line(start,tip,h.GOLD,2,7,true,true)
	h.panel(x,y,board.size.x,board.size.y,h.INK,h.EDGE,16)
	var title := "Hub needs "+String.num(load,2)+" N·m   •   Steady torque"
	if result: title = "Shifted   •   %.2f → %.2f N·m"%[receipt_from,cell_capacity(s,current)]
	h.label(x,y+23,title,17,h.GOLD,true,406)
	for col in 2:
		h.label(x+88+155*col,y+47,"Reduction" if col==0 else "Overdrive",15,h.WHITE,false,148)
		h.label(x,y+94+72*col,"Torque" if col==0 else "Speed",15,h.WHITE,false,88)
	for index in 4:
		var area := cell_box(index)
		var cap: float = plan.loaded[index].x
		var ok := viable(s,plan,index)
		var best: bool = index==int(plan.fast)*2+plan.slot-1
		var color: Color = h.MINT if index==current else (h.GOLD if best else h.FAINT)
		var edge: Color = h.WHITE if hover==index and not result else (color if best or index==current else h.EDGE)
		h.panel(area.position.x,area.position.y,148,66,h.PANEL if index==current or hover==index else h.INK,edge,11)
		var mark := "Now" if index==current else ("Fastest" if best and ok else "")
		h.label(area.position.x,area.position.y+20,(mark+"  " if mark else "")+String.num(cap,2)+" N·m",15,color,false,148)
		var ink: Color = h.WHITE if ok or index==current else h.FAINT
		if is_finite(plan.times[index]) and cap>load:
			h.label(area.position.x,area.position.y+39,h.rpm_text(plan.loaded[index].y),14,ink,false,148)
			h.label(area.position.x,area.position.y+57,h.duration_text(plan.times[index]),15,ink,false,148)
		else:
			h.label(area.position.x,area.position.y+46,"Boost needed" if is_finite(plan.times[index]) else "Stalls",15,ink,false,148)
	var tip := ("Drag the rim" if lens(game) else "Drag a gear")+" here   •   Loaded speed and time"
	if result: tip = "Load %.2f N·m   •   %.2f N·m spare"%[load,cell_capacity(s,current)-load]
	elif hover==current: tip = "Current gears   •   Loaded speed and time"
	elif hover>=0:
		if viable(s,plan,hover):
			var action := "Release" if held else ("Drag the rim here" if lens(game) else "Drag a gear here")
			tip = action+"   •   %.2f N·m spare"%(cell_capacity(s,hover)-load)
		elif plan.loaded[hover].x<=load: tip = "Needs more than %.2f N·m   •   Cannot shift here"%load
		else: tip = "Stalls later in this lift   •   Cannot shift here"
	h.label(x,y+219,tip,15,h.MINT,false,406)

func try_shift(game) -> bool:
	var s = game.state
	var cell := cell_at(game.north.pointer)
	if not held or rescue_site<0 or original!=current_cell(s): return false
	if cell<0 and not shift_target(game): return false
	if not offer_shift(game,true): return false
	if cell>=0:
		if local(game,game.north.pointer).length()<1.5 or not viable(s,game.north.timing,cell): return false
	else: cell = 2*int(rescue_fast)+rescue_slot-1
	fit_cell(game,cell)
	return true

func fit_cell(game,cell: int):
	var s = game.state
	receipt_from = cell_capacity(s,current_cell(s))
	receipt_site = s.north_site
	receipt_stage = s.north[s.north_site]
	receipt_cell = cell
	receipt = 3.
	release()
	if s.drive!=(cell>=2): game.shifts += 1
	s.shift(cell>=2,game.island.pending_input())
	if s.couplings[4]!=1+cell%2:
		s.tower_cam = false
		s.lens_cam = false
	s.couplings[4] = 1+cell%2
	game.play_sound(game.SHIFT)
	game.save()

# While visiting a workshop the lift is out of view. Only offer the
# fastest sustainable change that gives the loaded shaft more torque.
var work_offer := Vector4i.ZERO
var work_press := Vector4i.ZERO

func workshop_shift(game, fresh := false) -> Vector4i:
	var s = game.state
	var site: int = s.north_site
	if site<0 or game.north.return_site!=site or s.north_left<=0 or not s.couplings[4]: return Vector4i.ZERO
	var stage: int = s.north[site]
	if stage==0 or (stage==2 and not N.engaged(s,site)): return Vector4i.ZERO
	var plan = game.north.running_plan(s,site,fresh)
	if not plan.worth_shifting(): return Vector4i.ZERO
	var cell: int = 2*int(plan.fast)+plan.slot-1
	if not viable(s,plan,cell) or plan.loaded[cell].x<=plan.loaded[current_cell(s)].x: return Vector4i.ZERO
	return Vector4i(site,stage,current_cell(s),cell)

func finish_work_shift(game):
	var requested := work_press
	work_press = Vector4i.ZERO
	if requested!=Vector4i.ZERO and requested==work_offer and requested==workshop_shift(game,true):
		fit_cell(game,requested.w)

func draw_work_shift(h):
	var game = h.game
	var s = game.state
	work_offer = workshop_shift(game)
	var site: int = s.north_site
	if site<0 or s.north_left<=0: return
	var load := N.force(s,site)
	var job: String = N.NAMES[site]+" "+("lens" if s.north[site]==2 and site>=3 else N.STAGES[s.north[site]].to_lower())
	if work_offer==Vector4i.ZERO:
		if receipt>0 and receipt_site==site and receipt_stage==s.north[site] and receipt_cell==current_cell(s):
			h.panel(28,104,290,62,h.INK,h.MINT,14)
			h.label(28,129,job+"   •   Shifted",16,h.MINT,true,290)
			h.label(28,151,"%.2f → %.2f N·m"%[receipt_from,cell_capacity(s,receipt_cell)],15,h.WHITE,false,290)
		return
	var plan = game.north.timing
	var status: String = h.duration_text(plan.current)+" left" if is_finite(plan.current) else ("Stalled" if N.stalled(s) else "Slowing to a stop")
	var current: float = plan.loaded[work_offer.z].x
	h.panel(28,104,290,132,h.INK,h.EDGE,14)
	h.label(28,129,job+"   •   "+status,16,h.GOLD,true,290)
	h.label(28,151,"%.2f N·m steady   •   %.2f load"%[current,load],15,h.WHITE,false,290)
	var shifts := PackedStringArray()
	if s.drive!=plan.fast: shifts.append("Speed" if plan.fast else "Torque")
	if s.couplings[4]!=plan.slot: shifts.append("Reduction" if plan.slot==1 else "Overdrive")
	h.panel(36,162,274,66,h.PANEL,h.MINT,11,"work_shift")
	h.cog(Vector2(60,195),15,h.MINT)
	h.label(79,187,"Fit "+" + ".join(shifts),16,h.MINT,true,228)
	h.label(79,211,"%.2f N·m   •   Finish in "%plan.loaded[work_offer.w].x+h.duration_text(plan.best),14,h.WHITE,false,228)

func draw_shift(h):
	var game = h.game
	var s = game.state
	var i: int = s.north_site
	var load := N.force(s,i)
	var base := N.forecast(s,s.couplings[4]).x
	var plan = game.north.timing
	var capacity := target_capacity(s,plan)
	var active := shift_target(game)
	var cell := cell_at(game.north.pointer) if held else -1
	var preview := viable(s,plan,cell)
	if preview: capacity = cell_capacity(s,cell)
	var color: Color = h.GOLD if active else h.MINT
	var status := "Slowing"
	if N.stalled(s): status = "Stalled"
	elif base>load: status = "Heavy load"
	elif torque(s)>0: status = "Hand drive"
	elif s.steady_speed(s.drive)>0: status = "Spring boost"
	var name := "%s   •   %s %d%%"%[N.NAMES[i],N.STAGES[s.north[i]],int(100*N.fraction(s,i))]
	h.label(314,721,name,17,h.GOLD,true,290)
	h.label(314,741,"%s N·m steady   •   %s load"%[String.num(base,2),String.num(load,2)],15,h.WHITE,false,290)
	if preview: status = "After shift   •   %.2f N·m spare"%(capacity-load)
	elif blocked_by(s)>=0: status = "Stalled even with +%.0f N·m by hand"%(2*s.HAND_TORQUE)
	elif is_finite(plan.current): status += "   •   "+h.duration_text(plan.current)+" left"
	h.label(314,760,status,15,h.FAINT,false,290)
	var who := "rim" if lens(game) else "gear"
	var action := "Release for " if active or preview else "Drag "+who+" here for "
	var shifts := PackedStringArray()
	if s.drive!=plan.fast: shifts.append("Speed" if plan.fast else "Torque")
	if s.couplings[4]!=plan.slot: shifts.append("Reduction" if plan.slot==1 else "Overdrive")
	var pair := " + ".join(shifts)
	if preview: pair = ("Speed" if cell>=2 else "Torque")+" + "+("Overdrive" if cell%2 else "Reduction")
	h.panel(RESCUE.position.x,RESCUE.position.y,RESCUE.size.x,RESCUE.size.y,h.PANEL if active else h.INK,color,14)
	h.cog(Vector2(636,734),18,color,0.,20)
	h.label(660,729,action+pair,17,color,true,354)
	h.label(660,751,"%s N·m steady   •   Finish in "%String.num(capacity,2)+h.duration_text(plan.times[cell] if preview else plan.best),16,h.WHITE,false,354)
	if held and not s.latch_ready() and game.north.pointer.y>675:
		var a := center(game)
		var b: Vector2 = game.north.pointer
		var end := a.lerp(b,clampf((696.-a.y)/maxf(1.,b.y-a.y),0.,1.))
		h.draw_line(a,end,h.INK,5,true)
		h.draw_dashed_line(a,end,color,2,7,true,true)

func guide(h):
	var game = h.game
	if not held: axle = -1 if lens(game) else pin_at(game,game.north.pointer)
	var p := center(game)
	var r := radius(game)
	if held:
		var push := torque(game.state)
		var deficit := blocked_by(game.state)
		var tint: Color = h.MINT if waiting else (h.GOLD if push>0 else h.FAINT)
		var cell := cell_at(game.north.pointer)
		var shifting := (shift_target(game) or cell>=0) and offer_shift(game)
		if deficit>=0 or shifting: tint = h.GOLD
		var x := p.x+r+28 if lens(game) else p.x-92
		var y := p.y-18 if lens(game) else p.y-r-56
		if at_hub:
			x = p.x-92
			y = p.y-49
		if axle==TABLE and ((p.x<640 and p.x-r>226) or (p.x>=640 and p.x+r<1054)):
			x = p.x-r-206 if p.x<640 else p.x+r+22
			y = p.y-18
		if rescue_site>=0 and board.intersects(Rect2(x,y,184,37)):
			y = board.end.y+6 if board.position.y<400 else board.position.y-43
		h.panel(x,y,184,37,h.INK,tint,12)
		if shifting:
			var s = game.state
			var from := N.forecast(s,s.couplings[4]).x
			var to := target_capacity(s,game.north.timing) if cell<0 else cell_capacity(s,cell)
			h.label(x,y+25,"%.1f → %.1f N·m"%[from,to],16,h.GOLD,false,184)
		elif deficit>=0:
			var line := "Hand power too low" if deficit<.01 else "Still %.2f N·m short"%deficit
			h.label(x,y+25,line,16,h.GOLD,false,184)
		elif waiting:
			draw_turn(h,p,r,sense(game)>0,true)
			h.label(x,y+25,"Turn "+direction(game),15,h.MINT,false,184)
		else:
			h.label(x,y+25,"Hand   +%.1f N·m"%push,18,tint,false,184)
		if lens(game) or axle==TABLE:
			var grip := p+previous.normalized()*Vector2(1,game.view_sine)*r
			h.draw_circle(grip,9,h.INK,false,5,true)
			h.draw_circle(grip,9,tint,false,3,true)
			return
		h.draw_circle(p,r*0.19,h.INK,false,5,true)
		h.draw_circle(p,r*0.19,tint,false,2,true)
		return
	draw_turn(h,p,r,sense(game)>0,lens(game) or axle==TABLE)
	# Show both ways to drive the tower until the player aims at one.
	if axle<0 and table_ready(game):
		var i: int = game.north.selected
		draw_turn(h,pin_center(game,TABLE),N.table_radius(i)*800/game.zoom,N.direction_at(i)>0,true)

func turn_path(game,p: Vector2,r: float,forward: bool,front: bool, start := .46) -> PackedVector2Array:
	var path := PackedVector2Array()
	var reach := r if front else r*.78
	for j in 25:
		var t := (j if forward else 24-j)/24.0
		var angle := lerpf(start,PI-start,t) if front else lerpf(-2.65,-.5,t)
		path.append(p+Vector2.from_angle(angle)*reach*Vector2(1,game.view_sine))
	return path

func draw_turn(h,p: Vector2,r: float,forward: bool,front: bool):
	draw_arrow(h,turn_path(h.game,p,r,forward,front))

func draw_arrow(h,path: PackedVector2Array):
	var tint: Color = h.MINT
	h.draw_polyline(path,h.INK,8,true)
	h.draw_polyline(path,tint,4,true)
	h.draw_circle(path[0],7,h.INK,true,-1,true)
	h.draw_circle(path[0],5,tint,true,-1,true)
	var end := path[-1]
	var dir := path[-3].direction_to(end)
	var wing := dir.orthogonal()*8
	h.draw_colored_polygon(PackedVector2Array([end+dir*5,end-dir*7-wing,end-dir*7+wing]),tint)
