extends Control

const TITLE = preload("res://fonts/LiberationSerif-Bold.ttf")
const GOLD = Color("ffcf78")
const WHITE = Color("fff2da")
const FAINT = Color("a1c3c8")
const CORAL = Color("ff9480")
const MINT = Color("80ead1")
const INK = Color("0b2030")
const PANEL = Color("143343")
const EDGE = Color("335769")
var game
var hits := {}
# Map pins and footer controls can both lead to the same district.
var pins := {}
var prior_pins := {}
var controls: Array[Rect2] = []
var anchors := {}
var last_pitch := 0.0
var socket_area := Rect2()
var confirm := false
var next_star := -1
var message := ""
var timer := 0.0
var mouse := Vector2.ZERO
var funding := Vector2.ZERO
var payment_gain := 0.0
var mill_routes: Array[Vector2] = []
var mill_finish := INF
var mill_rim_gain := 0.
var mill_visit := 0.0
var rim_gain := 0.0
var last_reserve := 0.0
var workshop_area := Rect2()
var lift_focus := -1
var branch_age := INF
var branch_key := []
var branch_tip := ""
var minute_rows: Array[Vector4] = []
var order_rows: Array[Vector4] = []
var mill_alternative := {}
var preview_age := INF
var preview_key := []
var preview_rows: Array[Vector2] = []
var bridge_times := {}
var opening_pair := {}
var swap_due := 0
var swap_times := Vector2.ZERO
var choice_cues := {}
var bench_boxes: Array[Rect2] = []
var choice_origin := Vector2.INF
var choice_stage := -1
var route_key := []
var route_age := INF
var route_times: Array[Vector2] = []
var onward_times: Array[Vector2] = []
var route_rewards: Array[Vector3] = []
var workshop_saved := 0.0
var powered_savings := Vector3(-1,-1,-1)
var workshop_age := INF
var workshop_key := []
var workshop_rows: Array[Vector2] = []
var catch_times := Vector2.INF
var workshop_charge := 0.0
var workshop_clicks := 0
var grip_wait := INF
var tool_wait := INF
var best_workshop_action := 0
var parallel_press := INF
var parallel_mill := INF
var other_finish: Array[Vector2] = []
var payment_saved := 0.
var pair_saved := Vector2.ZERO
var quote_age := INF
var quote_key := []
var quote := Vector2.ZERO
var minted := Vector2.ZERO
var sun_stock := 0.
var common := Vector2.ZERO
var next_stall := [false,false]
var lift_paths := [[],[]]
var winds := [0,0]

var key_clicks := 0
var key_gain := 0.
var key_finish := INF
var key_stored := false
var key_project := Vector2i.ZERO
var key_hold := 0.

func reset_key():
	key_clicks = 0
	key_gain = 0.
	key_hold = 0.

func key_click(s, district: int, clicks: int, before: float):
	if s.order!=district and (not s.jobs.has(district+3) or not s.couplings[district-1]): return
	key_project = Vector2i(district,s.projects[district-1])
	key_clicks += clicks
	key_finish = s.winding_finish(district)
	key_stored = is_finite(before) and is_finite(key_finish) and before-key_finish<.005
	if is_finite(key_finish): key_gain += before-key_finish
	key_hold = 1.8

func key_result(s, district: int) -> String:
	if key_hold<=0 or key_project!=Vector2i(district,s.projects[district-1]): return ""
	if game.connected_drag or (s.order!=district and not s.couplings[district-1]): return ""
	var text := "1 click" if key_clicks==1 else "%d clicks"%key_clicks
	if not is_finite(key_finish): return text+"   ·   Stall ahead"
	if not is_finite(key_gain): return text+"   ·   Enough to finish"
	if key_gain<.05: return text+"   ·   Spring charged"
	return text+"   ·   "+duration_text(key_gain)+" sooner"

var notice_region := 0

func notify(s, district := 0):
	notice_region = district
	message = s
	timer = 2.2

var roof_credit := 0.
var roof_timer := 0.
var roof_region := 0
var roof_owner := 0

func stamp_roof(value: float):
	if roof_timer<=0 or roof_region!=game.region or roof_owner!=game.state.get_instance_id(): roof_credit = 0.
	roof_owner = game.state.get_instance_id()
	roof_region = game.region
	roof_credit += value
	roof_timer = 2.

func tick(delta):
	roof_timer = maxf(0.,roof_timer-delta) if roof_region==game.region and roof_owner==game.state.get_instance_id() else 0.
	if mill_visit>0:
		mill_visit = maxf(0,mill_visit-delta) if not game.region and mill_option(game.state,1) else 0.0
	timer -= delta
	if not game.winding_hub: key_hold -= delta
	if notice_region and notice_region!=game.region: timer = 0
	branch_age += delta
	quote_age += delta
	workshop_age += delta
	preview_age += delta
	route_age += delta
	mouse = get_global_mouse_position()
	queue_redraw()

func target(p):
	for id in hits:
		if hits[id].has_point(p):
			return id
	if game.carillon.open or game.north.browsing or confirm or game.controls_open or game.display.opened or game.tour_time >= 0: return null
	if p.y < 105 or p.y > 704 or (game.ledger and p.x >= 850): return null
	for id in pins:
		if pins[id].has_point(p): return id
	return world_hit(p)

func selector_center() -> Vector2:
	return game.screen_point(game.island.pairs[int(game.state.drive)][1].global_position)

func selector_pitch() -> float:
	return game.state.PAIRS[int(game.state.drive)].x*0.04

func selector_radius() -> float:
	# One addendum beyond the pitch circle on the active input wheel.
	return (selector_pitch()+0.08)*800/game.zoom

func on_selector(p: Vector2) -> bool:
	var delta := (p-selector_center()).abs()
	# Keep the forgiving hub target when the face is nearly edge-on.
	if delta.length()<625/game.zoom: return true
	var radius := selector_radius()
	var half_height: float = game.island.gear_height(selector_pitch())*400/game.zoom
	delta.y = maxf(0,delta.y-half_height*sqrt(maxf(0,1-game.view_sine*game.view_sine)))/game.view_sine
	return delta.length_squared()<=radius*radius

func world_hit(p):
	if game.roof_choice() and p.distance_to(game.roof_hub())<=46: return "roof_choice"
	if game.on_band(p): return "band"
	if game.can_haul() and p.distance_to(game.yoke_point(game.yoke_height()))<=25: return "haul"
	if not game.ledger and (game.on_sail(p) or game.on_gate(p) or game.on_dial_handle(p) or game.on_roof_pinion(p)): return "rim"
	if game.on_socket(p): return "seat"
	if game.roof_at(p)>=0: return "roof"
	var connecting: bool = game.bridge_connecting()
	if connecting and not game.ledger and not game.inspecting:
		var rising = game.island.districts.lines[game.region]
		if rising.base.visible and p.distance_to(game.screen_point(rising.head.global_position))<maxf(33,610/game.zoom):
			return "connecting"
		var slot: int = game.port_at(p)
		if slot and rising.arms[slot-1].visible: return "connecting"
	if game.on_key(p): return "wind"
	var s = game.state
	if game.region and not connecting and not s.complete(game.region):
		var slot: int = game.port_at(p)
		if game.hub_hit(p,slot): return "hub"
		if not game.ledger and slot:
			# A visible wheel takes priority over the walkway below it.
			var line = game.island.districts.lines[game.region]
			for j in 2:
				var center: Vector2 = game.screen_point(line.wheels[slot-1][j].position)
				var offset: Vector2 = (p-center)/Vector2(1,game.view_sine)
				if offset.length()<=0.019*s.LOCAL[slot-1][j]*800/game.zoom: return "pair"
			# A tap on the walkway still goes home even when the projected
			# hit target of an input pinion overlaps the bridge.
			var bridge: PackedVector3Array = game.Districts.bridge_ends(game.Districts.location(game.region))
			var foot := Geometry2D.get_closest_point_to_segment(p,game.screen_point(bridge[0]),game.screen_point(bridge[1]))
			return "visit0" if p.distance_to(foot)<340/game.zoom else "pair"
		if not game.ledger and (game.on_rim(p) or game.on_dial(p) or game.socket_pin_at(p)>=0 or game.on_paddle(p)): return "rim"
	if not game.region and not game.inspecting and not game.ledger and s.levels[3]:
		var strike: Vector3 = game.island.great_bell.global_position-Vector3.UP*0.7
		if p.distance_to(game.screen_point(strike)) < 520/game.zoom: return "rewind"
		for clock in game.island.clocks:
			if clock.dial.global_basis.y.normalized().dot(game.camera.basis.z)>0.5 and p.distance_to(game.screen_point(clock.dial.global_position))<530/game.zoom: return "carillon"
	if not game.region and not game.inspecting and not game.ledger and (not s.starting() or s.brass>=s.cost(0)):
		if p.distance_to(game.screen_point(game.bench_source()))<=game.pickup_radius():
			return "driver"
	if game.on_knob(p) or game.wheel_vector(p).length() < 1100/game.zoom:
		return "wind"
	if on_selector(p): return "shift"
	if not s.levels[0] and not s.jobs.has(0):
		if p.distance_to(game.screen_point(Vector3(-1.88,0.15,3.02))) < 600/game.zoom: return 0
		if s.brass<s.cost(0) and p.distance_to(game.screen_point(Vector3(1.88,0.15,3.02))) < 600/game.zoom: return "shift"
	if game.inspecting: return null
	if s.complete(5) and game.region in [0,5] and not game.ledger and p.distance_to(game.sun_point())<=sun_radius():
		return "sun"
	if s.complete(5) and game.dawn_drop(p): return "dawn_gate"
	for i in range(1,6):
		if not s.region_open(i): continue
		var land: Vector3 = game.region_point(i)
		var ends: PackedVector3Array = game.Districts.bridge_ends(game.Districts.location(i))
		var nearest := Geometry2D.get_closest_point_to_segment(p,game.screen_point(ends[0]),game.screen_point(ends[1]))
		if p.distance_to(nearest) < 340/game.zoom:
			return "visit0" if game.region == i else "visit"+str(i)
		if not s.projects[i-1]: land.y = game.Districts.location(i).y+0.3
		if p.distance_to(game.screen_point(land)) < 1550/game.zoom:
			return "visit"+str(i) if game.region != i else ("visit0" if s.complete(i) else "hub")
	for i in 4:
		if not s.levels[i] and not s.available(i) and not s.jobs.has(i): continue
		var center: Vector2 = game.screen_point(s.PLOTS[i]+Vector3.UP*(1.5 if s.levels[i] else 0.2))
		if i==3 and s.levels[3]:
			var crown: Vector2 = game.screen_point(game.island.great_bell.global_position)
			center = Geometry2D.get_closest_point_to_segment(p,center,crown)
		if (s.levels[0] or s.jobs.has(0)) and p.distance_to(center) < 1010/game.zoom:
			if i == 3 and s.levels[3]: return "rewind"
			return i
	# The bridge deck is lower than the clutch and the two gear pairs.
	# Fill the gaps above it without displacing existing workshop picks.
	if not game.region and not game.ledger:
		var map = game.island.districts
		for i in map.lines:
			if map.deploying.has(i) or not s.region_open(i): continue
			if bridge_part(p,i)>=0: return "visit"+str(i)
	return null

# The same projection selects the gear on pickup, preview and release.
# Resolve overlapping small targets by distance to their centres.
func bridge_part(p: Vector2, id: int) -> int:
	var line = game.island.districts.lines[id]
	var hub: Vector2 = game.screen_point(line.origin+Vector3.UP*line.GRIP_Y)
	var result := -1
	var nearest := INF
	if on_bridge_part(p,hub,0.72):
		result = 0
		nearest = p.distance_squared_to(hub)
	for j in 2:
		for k in 2:
			var center: Vector2 = game.screen_point(line.wheels[j][k].global_position)
			var d := p.distance_squared_to(center)
			if d<nearest and on_bridge_part(p,center,line.UNIT*(game.state.LOCAL[j][k]+2)):
				nearest = d
				result = j+1
	return result

func on_bridge_part(p: Vector2, center: Vector2, radius: float) -> bool:
	var r: float = radius*800/game.zoom
	return ((p-center)/Vector2(maxf(10,r),maxf(10,r*game.view_sine))).length_squared()<=1

# Resolve only conflicts. Free labels stay where their stems point.
# For each blocking rectangle, try its four edges and keep the nearest
# valid center. Reserve the drive even when a landmark crosses it.
func pin_clear(rect: Rect2, blockers: Array[Rect2]) -> bool:
	if not Rect2(10,105,1260,599).encloses(rect): return false
	for other in blockers:
		if rect.intersects(other): return false
	return true

# Full swept height of each tier, including all earlier tiers. Reserve
# the whole stroke so rotating sails and rising spires never chase a pin.
const LIFT_TOP := [[2.2,2.6,6.3],[2.2,2.6,5.8],[0.5,4.3,4.3,4.3],
	[0.7,2.3,5.7,5.7],[1.6,1.9,6.4,6.4]]
const LIFT_RADIUS := [2.3,2.3,2.6,2.9,3.7]

func lift_bounds(id: int) -> Rect2:
	var center: Vector3 = game.Districts.location(id)
	var height: float = LIFT_TOP[id-1][game.state.projects[id-1]]
	var top: Vector2 = game.screen_point(center+Vector3.UP*height)
	var base: Vector2 = game.screen_point(center)
	var radius: float = LIFT_RADIUS[id-1]*800/game.zoom
	var extent := Vector2(radius,radius*game.view_sine)
	return Rect2(top-extent,base-top+2*extent).grow(9)

func reserve_controls():
	controls.clear()
	if socket_area.has_area(): controls.append(socket_area.grow(14))
	if game.region==0:
		var anchor: Vector2 = game.screen_point(game.bench_source())
		var r: float = maxf(26,500/game.zoom)+5
		if not game.inspecting: controls.append(Rect2(anchor-Vector2.ONE*r,Vector2.ONE*2*r))
		var hub: Vector2 = game.screen_point(game.island.handle.global_position+Vector3.UP*game.island.GRIP.y)
		var extent: Vector2 = Vector2(1,game.view_sine)*game.island.GRIP.x*800.0/float(game.zoom)+Vector2.ONE*maxf(17,155/game.zoom)
		controls.append(Rect2(hub-extent,extent*2))
		var selector := selector_center()
		var shift_radius: float = selector_radius()+4
		controls.append(Rect2(selector-Vector2.ONE*shift_radius,Vector2.ONE*2*shift_radius))
		# Remote clutch and lift controls are hidden in the gearbox.
		if game.inspecting: return
		if cut_cam.live(game): controls.append(cut_cam.live_panel(game.state).grow(7))
		if bell_choice(game.state):
			for site in [3,4]: reserve_bridge(site)
		for job in game.state.jobs:
			if job<4: continue
			controls.append(lift_bounds(job-3))
			reserve_bridge(job-3)

func reserve_bridge(id: int):
	var line = game.island.districts.lines[id]
	var clutch: Vector2 = game.screen_point(line.origin+Vector3.UP*line.GRIP_Y)
	var grip: float = 0.72*800/game.zoom+10
	controls.append(Rect2(clutch-Vector2.ONE*grip,Vector2.ONE*grip*2))
	for i in 2:
		var path := pair_outline(line,i)
		var pair := Rect2(path[0],Vector2.ZERO)
		for p in path: pair = pair.expand(p)
		controls.append(pair.grow(5))

# Sample a ring of possible steps, preferring the one closest to the goal.
# The fallback is already clear when escaping a closing gap.
func pin_detour(old: Rect2, fallback: Rect2, goal: Vector2, radius: float,
		avoid: Array[Rect2], samples: int, limit := INF) -> Rect2:
	var best := fallback
	for i in samples:
		var trial := old
		trial.position += Vector2.from_angle(i*TAU/samples)*radius
		var distance := trial.position.distance_to(goal)
		if distance<limit and pin_clear(trial,avoid):
			best = trial
			limit = distance
	return best

func place_pin(rect: Rect2, id, anchor: Vector2, lift: int) -> Rect2:
	var avoid: Array[Rect2] = controls.duplicate()
	# Leave the neighbouring district's skyline clear when finding a
	# home for the progress label between the two rows of islands.
	if lift:
		for i in range(1,6):
			if not game.state.complete(i): continue
			var base: Vector2 = game.screen_point(game.Districts.location(i))
			var top: Vector2 = game.screen_point(game.Districts.location(i)+Vector3.UP*LIFT_TOP[i-1][-1])
			avoid.append(Rect2(top,base-top).grow(1.6*800/game.zoom))
	for other in pins.values(): avoid.append(other.grow(6))
	var goal := rect.position
	var old: Rect2 = prior_pins.get(id,rect)
	# Ignore camera cuts and title changes. Limit travel in UI pixels per
	# second and cap a single frame so a hitch cannot skip a whole row.
	var dt := minf(get_process_delta_time(),0.026)
	var shift := goal-old.position
	var travel := anchor.distance_to(anchors.get(id,anchor))
	anchors[id] = anchor
	var tracking := old.size==rect.size and travel<55
	if tracking:
		var step := 1080*dt
		rect.position = old.position+shift.limit_length(step)
		if travel>0.01 and shift.length()>140 and not pin_clear(rect,avoid):
			# When the direct route is blocked, slide around the whole cluster.
			var chosen := pin_detour(old,rect,goal,maxf(step,18),avoid,16)
			rect.position = old.position.move_toward(chosen.position,step)
	# Leave room for the previous top row when it has no exit at the header.
	var ceiling := 105.0
	if tracking and old.position.y>=147 and rect.position.y<178:
		for key in prior_pins:
			if is_same(id,key) or pins.has(key): continue
			var above: Rect2 = prior_pins[key]
			if above.end.y>old.position.y or above.position.y>142: continue
			if above.position.x<rect.end.x+6 and above.end.x>rect.position.x-6:
				ceiling = maxf(ceiling,105+above.size.y+6)
		rect.position.y = maxf(rect.position.y,ceiling)
		if ceiling>105: avoid.append(Rect2(0,0,1280,ceiling))
	if pin_clear(rect,avoid): return rect
	var best := nearest_edge(rect,old,goal,tracking,dt,avoid)
	# A stationary label must not keep circling a blocked corner.
	if tracking and travel<0.01 and pin_clear(old,avoid):
		if not best.has_area() or best.position.distance_to(goal)>=shift.length()-0.01: return old
	# Use part of the padding while leaving a closing gap. Preserve at
	# least five pixels between prices and the entire active turning arc.
	var step_limit := maxf(18,1700*dt)
	var gap := old.position.distance_to(best.position)
	if tracking and best.has_area() and gap>step_limit:
		var relaxed: Array[Rect2] = []
		for i in avoid.size():
			var pad := 3 if i<controls.size() else 1
			if i==0 and socket_area.has_area(): pad = 12
			relaxed.append(avoid[i].grow(-pad))
		return pin_detour(old,best,best.position,step_limit,relaxed,32,gap)
	return best

func nearest_edge(rect: Rect2, old: Rect2, goal: Vector2, tracking: bool, dt: float, avoid: Array[Rect2]) -> Rect2:
	var best := Rect2()
	var nearest := INF
	for other in avoid:
		for i in 4:
			var axis := i%2
			var trial := rect
			var pos := trial.position
			pos[axis] = other.position[axis]-rect.size[axis] if i<2 else other.end[axis]
			# Round a side wall by sliding vertically to its nearest edge.
			if axis==0 and tracking and not old.is_equal_approx(rect) and (goal.x-pos.x)*(1 if i<2 else -1)>0:
				var lower := other.position.y-rect.size.y
				var upper := other.end.y
				var turn := lower if lower>=137 and absf(lower-old.position.y)<absf(upper-old.position.y) else upper
				pos.y = move_toward(old.position.y,turn,840*dt)
			trial.position = pos
			var score := trial.position.distance_squared_to(rect.position)
			if pin_clear(trial,avoid):
				if score>=nearest: continue
				nearest = score
				best = trial
			else:
				var across := 1-axis
				for blocker in avoid:
					if not blocker.intersects(trial): continue
					for limit in [blocker.position[across]-rect.size[across],blocker.end[across]]:
						var corner := trial
						corner.position[across] = limit
						score = corner.position.distance_squared_to(rect.position)
						if score<nearest and pin_clear(corner,avoid):
							nearest = score
							best = corner
	return best

func mill_reward(s) -> String:
	return "+%s N·m" % amount(s.mill_shaft_gain())

# Compare the two equilibria at the same load and spring charge.
# The live shaft may still be accelerating toward the selected speed.
func selector_tip(s) -> Array[String]:
	var rpm := []
	var limits := []
	for fast in [s.drive,not s.drive]:
		rpm.append(rpm_text(s.steady_speed(fast)*s.ratio(fast)*60/TAU))
		limits.append(amount(s.shaft_capacity(fast)))
	var next := "Torque" if s.drive else "Speed"
	return ["Click to shift to %s   •   X" % next,
		"Steady %s → %s    •    Max %s → %s N·m" % [rpm[0],rpm[1],limits[0],limits[1]]]

func choice_tip(s) -> String:
	if s.levels[1] and s.sunwheel_choice(): return "Either opens Sunwheel   •   Lift rollers or gear press"
	if s.levels[1]: return "Either opens the bridge   •   More torque or more brass per turn"
	return "Drag to either   •   Shaft max %s N·m   •   X for %s (%s N·m)" % [
		amount(s.shaft_capacity(s.drive)), "Torque" if s.drive else "Speed", amount(s.shaft_capacity(not s.drive))]

func dock_reward(s,site: int) -> String:
	if site==0: return "%s max   •   Movable rollers   •   Dock %d brass"%[mill_reward(s),s.COSTS[2]+s.JACK_PRICE]
	return "+%s/s   •   Cut jack locally   •   Dock %d brass"%[amount(s.gain(1)),s.COSTS[2]]

func bell_reward(s,site: int) -> String:
	if site==1: return "Press %d/4   •   Cast Bell + bearings"%(s.levels[1]+1)
	if s.separate_bearing(): return "Skyport %d/3   •   Lend rollers after Bell"%(s.levels[2]+1)
	return "Skyport %d/3   •   Deliver Bell by air"%(s.levels[2]+1)

func workshop_return(s, i: int) -> Array:
	var gain: float = s.gain(i)
	var price: int = s.cost(i)
	if gain<=0: return [s.NAMES[i],"No extra income at this load"]
	var title := "%s   •   %d brass   •   +%s/s" % [s.NAMES[i],price,amount(gain)]
	if i==0: title += "   •   "+mill_reward(s)+" max"
	var payback := duration_text(price/gain)
	if i==0 and s.levels[0]==3 and not s.spring_unlocked(): return [title,"Unlock Burst   •   Payback in %s without winding"%payback]
	if i==1 and s.separate_bearing() and not s.complete(2):
		return [title,"Finish first to keep Starwatch rollers" if s.star_rollers else "Move rollers to Starwatch before recutting"]
	if i==1 and s.lends_race(): return [title,"Keep rollers on the lift" if s.jack_loan else "Borrow Skyport rollers before fitting this press"]
	if i==1 and s.separate_bearing(): return [title,"Remove bearing drag   •   Payback in %s without winding"%payback]
	return [title,"Payback after construction   •   %s without winding" % payback]

func workshop_pin(s, i: int) -> String:
	if i==0 and (s.star_supplier(0) or s.bell_routes()): return "Gearmill  ·  %d  ·  +%s N·m"%[s.cost(0),amount(s.MILL_TORQUE/s.ratio(s.drive))]
	if i and s.supplier_after_star==i: return s.NAMES[i]+"   ·   Queued"
	var title := "%s  ·  %d" % [s.NAMES[i],s.cost(i)]
	if i==2 and s.imported_jack(): return "Skyport  ·  %d  incl. jack"%s.cost(2)
	if (i in [1,2] and s.bell_routes()) or (i in [0,1] and s.dock_routes()):
		return "%s %d  ·  %d brass"%[s.NAMES[i],s.levels[i]+1,s.cost(i)]
	if i in [0,1] and s.workshop_choice():
		title += " brass\n"
		if i==0 and s.bench_choice():
			return title+("Lift heavier loads" if s.levels[1] else "Burst   +%d%% torque for 1 turn"%roundi(100*s.spring_assist(true)))
		if s.bench_choice() and i==1:
			return title+("Sunwheel  ·  Gear press" if s.levels[1] else "Save 12 brass on the press")
		if i==1 and s.levels[1]: return title+"Gear press  ·  +%s brass/s"%amount(s.gain(i))
		title += "Rollers  ·  "+mill_reward(s)+" max" if not i else "Earn faster  ·  +%s brass/s"%amount(s.gain(i))
	return title

func pin(world: Vector3, title: String, id, ready: bool, source := Vector2.ZERO, radius := 0.0, outboard := false, lift := 0, detail := "", detail_color := MINT):
	var p: Vector2 = game.screen_point(world)
	var w := maxf(112,ThemeDB.fallback_font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x+29)
	if p.x < 10 or p.x > 1270 or p.y < 156 or p.y > 695: return
	var x := clampf(p.x-w/2,10,1270-w)
	var rect := Rect2(x,p.y-51,w,36)
	if detail:
		w = maxf(w,ThemeDB.fallback_font.get_string_size(detail,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x+28)
		rect = Rect2(clampf(p.x-w/2,10,1270-w),p.y-69,w,54)
	var anchor := p
	var stem := p-Vector2(0,16)
	if radius>0 or outboard:
		# Leave the finished landmark visible. Lead outwards unless the
		# window edge forces the label back towards the map.
		var side := -1 if p.x<640 else 1
		if outboard and is_same(id,3):
			# Lead away from the moving airship. Use its fixed mooring
			# so that a passing balloon cannot flip the price tag.
			side = -1 if game.screen_point(game.state.PLOTS[2]).x>p.x else 1
		var gap := clampf(1740/game.zoom,75,140) if outboard else minf(140,radius*1.5)
		if minf(p.x,1280-p.x)<gap+w+10: side = -side
		rect.position.x = p.x+gap if side>0 else p.x-gap-w
		rect.position.y = maxf(106,p.y-112) if outboard else p.y-30
		stem = rect.get_center()-Vector2(side*w/2,0)
		p.x += side*gap*0.42
	if radius>0 and not prior_pins.has(id) and mouse.distance_to(source)>radius: return
	if lift in [3,4]:
		# On the near bank the open sky is below the platform.
		var below := lift_bounds(lift).end.y+10
		if below+rect.size.y<=704: rect.position.y = below
	var fitted := place_pin(rect,id,anchor,lift)
	if not fitted.has_area(): return
	if fitted!=rect or lift:
		rect = fitted
		stem = p.clamp(rect.position+Vector2(10,3),rect.end-Vector2(10,3))
	if radius>0 and mouse.distance_to(source)>radius:
		# Only extend an existing hover. Sweeping across empty sky must
		# not summon labels. Follow the pointer all the way to either end.
		var nearest := Geometry2D.get_closest_point_to_segment(mouse,source,rect.get_center())
		if mouse.distance_to(nearest)>w*0.5 and not rect.grow(4).has_point(mouse): return
	if lift or (id is String and id=="cancel_plan" and (game.band_ready() or game.state.workshop_order==3)):
		# A short pointer leaves the raised parts and moving hands exposed.
		p = stem.move_toward(p,18)
	var color := GOLD if ready else FAINT
	draw_line(p,stem,color,2,true)
	draw_circle(p,4,color)
	panel(rect.position.x,rect.position.y,w,rect.size.y,INK,color,17,id,true)
	label(rect.position.x,rect.position.y+(21 if detail else 24),title,15,color,false,w)
	if detail: label(rect.position.x,rect.position.y+41,detail,14,detail_color,false,w)

func sun_radius() -> float:
	return maxf(21,game.Outer.SOLAR_RADIUS*800/game.zoom)

func dawn_guide():
	var sun: Vector2 = game.sun_point()
	var gate: Vector2 = game.dawn_target()
	var radius: float = game.dawn_radius()
	var direction := sun.direction_to(gate)
	var a := sun+direction*(sun_radius()+9)
	var b := gate-direction*(radius+6)
	var box := dawn_label(sun,gate,radius)
	var hover := box.has_point(mouse) or is_same(target(mouse),"dawn_gate")
	sun_marks(gate,radius,WHITE if hover else MINT)
	game.north.arrow(self,b if hover else a,a if hover else b,MINT,false)
	if box.has_area(): dawn_tag(box,WHITE if hover else MINT,true)

func dawn_label(sun: Vector2,gate: Vector2,radius: float) -> Rect2:
	var direction := sun.direction_to(gate)
	# Put a name on the sleeping bearing without covering the shaft.
	var occupied := hits.values()+pins.values()
	for offset in [Vector2.DOWN,Vector2.UP,Vector2.LEFT,Vector2.RIGHT]:
		var size := Vector2(142,34)
		var center: Vector2 = gate+offset*(size/2+Vector2.ONE*(radius+7))
		var box := Rect2(center-size/2,size)
		if not Rect2(12,110,1256,582).encloses(box): continue
		if box.grow(sun_radius()+6).has_point(sun) or offset.dot(direction)<0: continue
		var clear := true
		for rect in occupied:
			if rect.grow(5).intersects(box):
				clear = false
				break
		if not clear: continue
		return box
	return Rect2()

func dawn_tag(box: Rect2,tint: Color,interactive: bool):
	panel(box.position.x,box.position.y,box.size.x,box.size.y,INK,tint,15,"dawn_gate" if interactive else null)
	label(box.position.x,box.position.y+23,"Dawn Gate",16,tint,true,box.size.x)

func sun_guide(s) -> bool:
	if not s.complete(5) or game.region not in [0,5] or game.ledger or game.inspecting or game.placing: return false
	if game.panning or (game.dragging and not game.linking_dawn) or (game.flight and game.flight.is_running()): return false
	var center: Vector2 = game.sun_point()
	var radius := sun_radius()+5
	var area := Rect2(0,105,1280,599)
	if radius*2>=area.size.y: return false
	if not area.grow(-radius).has_point(center) or not is_same(target(center),"sun"): return false
	var hit = target(mouse)
	var hover := is_same(hit,"sun")
	if not hover and s.North.resume_site(s)<0: return false
	sun_marks(center,radius,WHITE if hover else MINT)
	return game.linking_dawn or not hit is int

func sun_marks(center: Vector2, radius: float, color: Color):
	for i in 4:
		var a := PI/4+i*PI/2
		draw_arc(center,radius,a-0.31,a+0.31,12,INK,6,true)
		draw_arc(center,radius,a-0.31,a+0.31,12,color,3,true)

func ring(p: Vector2, radius: float, color: Color, opacity := 1.):
	if p.y<105 or p.y>697: return
	var outline := Color("061528b3")
	outline.a *= opacity
	color.a *= opacity
	draw_arc(p,radius,0,TAU,56,outline,5,true)
	draw_arc(p,radius,0,TAU,56,color,2,true)

# Connect the district name to its actual pickup in the overview.
# A disconnected lift keeps its marker until the player finds it.
# Only show the comparison when both bridge clutches are available.
func bell_choice(s) -> bool:
	return not game.region and s.levels[3]>0 and s.jobs.is_empty() and s.planned_job()<0 and game.map_buildable(3) and game.map_buildable(4)

func branch_gain(s,site: int) -> String:
	var gain := "+%s brass/s"%amount(roundf(s.branch_rate(site)-s.branch_rate()))
	if site==3: gain = "+%s N·m   ·   "%amount(s.base_shaft_capacity(site)-s.base_shaft_capacity())+gain
	return gain

func branch_hover(hover) -> Vector2i:
	if hover not in ["visit3","visit4"] or game.dragging or game.panning: return Vector2i.ZERO
	var site := 3 if hover=="visit3" else 4
	if pins.get(hover,Rect2()).has_point(mouse): return Vector2i.ZERO
	var part := bridge_part(mouse,site)
	return Vector2i(site,part) if part>=0 and branch_grip(site) else Vector2i.ZERO

func branch_grip(site: int) -> bool:
	var line = game.island.districts.lines[site]
	var hub: Vector2 = game.screen_point(line.origin+Vector3.UP*line.GRIP_Y)
	return Rect2(0,105,1280,598).grow(-0.72*800/game.zoom-9).has_point(hub) and is_same(target(hub),"visit"+str(site)) and not pins.get("visit"+str(site),Rect2()).has_point(hub)

func bridge_guide(hover):
	if game.region or game.ledger or game.inspecting or game.placing or game.panning or (game.dragging and game.moved): return
	if confirm or game.controls_open or game.display.opened or (game.flight and game.flight.is_running()): return
	var s = game.state
	if s.shared_restart() and not game.connected_drag:
		for branch in [3,4]:
			shared_hub(game.island.districts.lines[branch],CORAL)
		mark_selector()
		return
	if s.parked_bridge() and not game.connected_drag:
		var held: int = s.parked_bridge()
		var center: Vector2 = production.torque.priority.hub(game,held)
		if Rect2(24,130,1232,512).has_point(center):
			draw_circle(center,19,INK,true,-1,true)
			draw_arc(center,17,-PI/2,TAU*s.progress(10-held)-PI/2,48,GOLD,3,true)
			for dx in [-4,4]:
				draw_line(center+Vector2(dx,-6),center+Vector2(dx,6),GOLD,3,true)
	if s.shared_drive() and not game.connected_drag:
		for branch in [3,4]:
			if branch_grip(branch):
				shared_hub(game.island.districts.lines[branch],MINT)
				var spare: int = 3-s.couplings[branch-1]
				if bridge_part(mouse,branch)==spare and is_same(hover,"visit"+str(branch)):
					cut_cam.guide_spare(self,branch,spare)
		if not s.overloaded(): return
	if bell_choice(s) and not game.connected_drag:
		var focus := branch_hover(hover)
		for site in [3,4]:
			if not branch_grip(site): continue
			var bridge = game.island.districts.lines[site]
			shared_hub(bridge,MINT)
			if focus.x==site:
				for j in 2:
					if focus.y and focus.y!=j+1: continue
					var outline := pair_outline(bridge,j)
					draw_polyline(outline,INK,5,true)
					draw_polyline(outline,GOLD,2,true)
		return
	var id := 0
	if hover is String and hover.begins_with("visit"):
		id = int(hover.substr(5))
	else:
		for job in s.jobs:
			if job<4: continue
			if game.map_reduction(job-3):
				id = job-3
				break
			if not id and not s.couplings[job-4]: id = job-3
	if not id or game.island.districts.deploying.has(id): return
	var line = game.island.districts.lines[id]
	var center: Vector2 = game.screen_point(line.origin+Vector3.UP*line.GRIP_Y)
	if not is_same(target(center),"visit"+str(id)): return
	var radius: float = 0.72*800/game.zoom
	var extent := Vector2(radius,radius*game.view_sine)+Vector2(5,6)
	var bounds := Rect2(center-extent,extent*2).grow(3)
	if not Rect2(0,105,1280,598).encloses(bounds): return
	for rect in pins.values():
		if bounds.intersects(rect): return
	var color := GOLD if s.jobs.has(id+3) and not s.couplings[id-1] else MINT
	if game.map_reduction(id):
		color = CORAL
		if reduction_visible(id):
			var pair := pair_outline(line,0)
			draw_polyline(pair,INK,5,true)
			var restarts: bool = s.drum_capacity(id,1)>s.lift_weight(id+3)
			draw_polyline(pair,MINT if restarts else GOLD,2,true)
	for quarter in 4:
		var arc := PackedVector2Array()
		for i in 17:
			var angle := quarter*PI/2+0.16+(PI/2-0.32)*i/16
			arc.append(center+Vector2.from_angle(angle)*extent)
		draw_polyline(arc,INK,5,true)
		draw_polyline(arc,color,2.5,true)

func map_finish(i: int) -> float:
	var path = lift_paths[0][i]
	return maxf(path.finish,path.overlap.together) if path.overlap else path.finish

func map_forecast(i: int) -> String:
	var path = lift_paths[0][i]
	if path.overlap:
		return duration_text(map_finish(i)) if is_finite(map_finish(i)) else "Stall"
	if not is_finite(path.finish): return "Stall at %d%%" % path.stop_percent if path.stop_percent>=0 else "No funding"
	return duration_text(path.finish)

func map_advice(id: int, option: int) -> String:
	var s = game.state
	if not option:
		return "Reduction  %s   •   Overdrive  %s" % [map_forecast(0),map_forecast(1)]
	var i := option-1
	if game.map_project>=0:
		var project: int = game.map_project
		var price: int = s.PROJECT_COSTS[id-1][project]
		var cost := "%d brass" % price if s.brass>=price else "%d more brass" % ceili(price-s.brass)
		var path = lift_paths[0][i]
		if path.overlap: return overlap_tip(lift_paths[0],i,true)
		if is_finite(path.finish):
			var torque: float = path.start_torque if s.waiting_for_brass(id) else s.drum_capacity(id,option)
			return "%s   •   %.1f N·m at start   •   Finish in %s" % [cost,torque,map_forecast(i)]
		if path.stop_percent<0: return cost+"   •   Funding stalled"
		var precision := torque_format(path.stop_capacity,path.stop_need)
		var tip := "Stall at %d%%   •   %s of %s N·m" % [path.stop_percent,precision%path.stop_capacity,precision%path.stop_need]
		if is_finite(lift_paths[0][1-i].finish): tip += "   •   Try "+PAIRS[1-i]
		elif is_finite(lift_paths[1][i].finish): tip += "   •   Shift [X]"
		return tip
	var need: float = s.lift_weight(id+3)
	var capacity: float = s.drum_capacity(id,option)
	var fmt := torque_format(capacity,need)
	if not is_finite(lift_paths[0][i].finish):
		if capacity<=need: return load_preview(s,id,option)
		var other := 1-i
		if is_finite(lift_paths[0][other].finish):
			return "%s   •   %s finishes in %s" % [map_forecast(i),PAIRS[other],map_forecast(other)]
		if is_finite(lift_paths[1][i].finish):
			return map_forecast(i)+"   •   Press X before fitting"
		return map_forecast(i)+"   •   Click the bridge to inspect the load"
	var load := "Light load" if need==0 else (fmt%need)+" required"
	return "%s to finish   •   %s N·m available   •   %s" % [map_forecast(i),fmt%capacity,load]

func map_option(id: int, slot: int) -> int:
	if game.spare_pair: return game.spare_pair
	if game.map_reduction(id) and bridge_part(game.pointer,id)==2: return 2
	return slot

func serial_finish(slot: int) -> float:
	var path = lift_paths[0][slot-1]
	if path.queue_blocked: return INF
	# If payment is later than the first finish, both routes coincide.
	return path.overlap.serial if path.overlap else path.finish

func map_connection(id: int, slot: int):
	var line = game.island.districts.lines[id]
	var hub: Vector2 = game.screen_point(line.origin+Vector3.UP*line.GRIP_Y)
	var end: Vector2 = hub if slot and game.spare_pair else game.pointer
	var candidate: int = map_option(id,slot)
	var tint := CORAL if candidate and not is_finite(map_finish(candidate-1)) else MINT
	var active: int = game.queue_bridge()
	if game.swap_at_selector(game.pointer):
		end = selector_center()
		tint = GOLD if is_finite(lift_paths[1][candidate-1].finish) else CORAL
	if active and game.queue_drop(game.pointer):
		var working = game.island.districts.lines[active]
		end = game.screen_point(working.origin+Vector3.UP*working.GRIP_Y)
		tint = GOLD if is_finite(serial_finish(candidate)) else CORAL
	for i in 2:
		var path := pair_outline(line,i)
		draw_polyline(path,INK,4,true)
		var color := GOLD
		if game.map_reduction(id): color = MINT if is_finite(lift_paths[0][i].finish) else CORAL
		draw_polyline(path,tint if i+1==candidate else color,2,true)
	if active and not slot:
		shared_hub(game.island.districts.lines[active],GOLD if is_finite(serial_finish(candidate)) else CORAL)
		shared_hub(line,MINT if is_finite(map_finish(candidate-1)) else CORAL)
	elif lift_paths[0][0].overlap:
		var other = game.island.districts.lines[7-id]
		shared_hub(other,tint)
		shared_hub(line,tint if slot else GOLD)
	else:
		ring(hub,0.72*800/game.zoom+4,tint if slot else GOLD)
	if game.start.distance_to(end)>4:
		draw_line(game.start,end,INK,5,true)
		draw_dashed_line(game.start,end,tint,2,6,true,true)
		ring(end,7,tint)
	if game.swap_step>=0 and mark_selector():
		var selector := selector_center()
		if absf(selector.x-hub.x)>172 or absf(selector.y-hub.y)>90:
			var local := "Pair"
			var both := "Both"
			if game.state.drive and candidate==1:
				local = "%.1f N·m"%game.state.drum_capacity(id,1)
				both = "%.1f N·m"%game.state.drum_capacity(id,1,false)
			route_label(hub,local,lift_paths[0][candidate-1].finish,MINT)
			route_label(selector,both,lift_paths[1][candidate-1].finish,GOLD)
	if active:
		var other = game.island.districts.lines[active]
		var remote: Vector2 = game.screen_point(other.origin+Vector3.UP*other.GRIP_Y)
		# Keep both times visible while crossing a hub. At grazing angles
		# the two labels can coincide, so leave the footer in charge.
		if absf(remote.x-hub.x)>172 or absf(remote.y-hub.y)>90:
			route_label(hub,"Together",map_finish(candidate-1),MINT)
			route_label(remote,"Queue",serial_finish(candidate),GOLD)

func route_label(hub: Vector2, action: String, finish: float, tint: Color):
	var offset: float = 0.72*800/game.zoom+17
	var pos := (hub-Vector2(80,offset+30)).round()
	if pos.y<105: pos.y = hub.y+offset
	if pos.x<4 or pos.x>1116 or pos.y>650: return
	if not is_finite(finish): tint = CORAL
	var eta := duration_text(finish) if is_finite(finish) else "Stall"
	draw_line(hub+Vector2.UP*(offset-10)*signf(hub.y-pos.y),pos+Vector2(80,15),tint,2,true)
	panel(pos.x,pos.y,160,30,INK,tint)
	label(pos.x,pos.y+20,action+"  ·  "+eta,15,tint,false,160)

# Track the enamel index on each input spindle. The surrounding
# winding key has its own sleeve and may be completely stationary.
func face_ring(center: Vector2, radius: float, height: float, tint: Color):
	var rim := PackedVector2Array()
	for i in 49:
		rim.append(center+Vector2.from_angle(i*TAU/48)*Vector2(radius,height))
	draw_polyline(rim,INK,5,true)
	draw_polyline(rim,tint,2,true)

func shared_hub(line, tint: Color):
	var center: Vector2 = game.screen_point(line.origin+Vector3.UP*line.GRIP_Y)
	var radius: float = 0.72*800/game.zoom+4
	if not Rect2(0,105,1280,598).grow(-radius-5).has_point(center): return
	face_ring(center,radius,radius*game.view_sine,tint)
	var tick: Vector2 = game.screen_point(line.head.to_global(Vector3(0,line.GRIP_Y,radius*game.zoom/800)))
	draw_circle(tick,5,INK,true,-1,true)
	draw_circle(tick,3,tint,true,-1,true)

var prime_key := []
var prime_times := Vector2.ZERO
var prime_torque := Vector2.ZERO
var prime_rpm := Vector2.ZERO
var prime_covered := false

func first_lift_seconds(s) -> float:
	# A paid click is stored even while the unmounted shaft is stationary.
	# Only completed clicks and queued taps affect the lift after fitting.
	var key := [s.suns,s.guide,s.reserve,s.drive,s.queued_winds,s.next_click_travel() if s.queued_winds else 0.]
	if key!=prime_key:
		for slot in 2:
			var trial = s.simulation_copy()
			trial.brass = trial.cost(0)
			trial.shift(bool(slot))
			if not trial.buy(0): return INF
			if slot==int(s.drive):
				prime_covered = s.reserve*s.charge_angle()*s.ratio(s.drive)*s.local_ratio(0)>=trial.jobs[0].angle
			prime_torque[slot] = trial.shaft_capacity(bool(slot))
			# workshop_elapsed consumes the job, including any pending
			# spring clicks. Measure the complete lift on the output shaft.
			var turns: float = trial.jobs[0].left/(TAU*trial.local_ratio(0))
			prime_times[slot] = trial.workshop_elapsed(0).y
			prime_rpm[slot] = turns*60./prime_times[slot]
		prime_key = key
	return prime_times[int(s.drive)]

func spring_stars(s, clicks: int):
	var sky = game.north.chart
	var tint: Color = sky.TINT[s.guide]
	var handle = game.island.handle
	var angle: float = s.crank+s.crank_slack-s.stroke-clicks*s.CLICK
	# Project the six detents onto the wheel. Keep the knob and its
	# destination clear on edge-on views and at distant zoom levels.
	var knob: Vector2 = game.screen_point(handle.to_global(game.island.GRIP))
	if game.zoom>13 or game.view_sine<.48: return
	for j in 6:
		var ray := Vector3(1.06,.25,0).rotated(Vector3.UP,-angle-(j+1)*s.CLICK)
		var p: Vector2 = game.screen_point(handle.global_position+ray)
		if knob.distance_to(p)<21 or not Rect2(15,120,1250,563).has_point(p): continue
		draw_circle(p,9,INK,true,-1,true)
		if j<clicks: sky.sparkle(self,p,8,tint)
		else: draw_circle(p,5,tint,false,1.5,true)

func covers_path(rect: Rect2,a: Vector2,b: Vector2) -> bool:
	# Separating axes of the rectangle and the line segment.
	if not rect.intersects(Rect2(a,b-a).abs(),true): return false
	var normal := (b-a).orthogonal()
	return absf(normal.dot(rect.get_center()-a))<=normal.abs().dot(rect.size)*.5

# Keep the first instructions on the bench, outside the projected wheel.
# These annotations never enter the input map. Hide them during a gesture.
func bench_cues(s) -> Array:
	var cues := []
	if s.levels[0]>1 or s.region_open(1) or s.rewinds or s.suns or game.region or game.inspecting or game.ledger: return cues
	if game.winding or game.dragging or game.placing or game.seating>=0 or game.panning or game.island.taps_pending(): return cues
	var planned: bool = s.levels[0]==1 and s.workshop_order==0 and s.can_seat(0)
	if not s.jobs.is_empty(): return cues
	if s.planned_job()>=0 and not planned: return cues
	var handle = game.island.handle
	var hub: Vector2 = game.screen_point(handle.global_position+Vector3.UP*game.island.GRIP.y)
	var knob: Vector2 = game.screen_point(handle.to_global(game.island.GRIP))
	var source: Vector2 = game.screen_point(game.bench_source())
	var dest: Vector2 = game.screen_point(game.mount_point(0))
	var winding: bool = s.starting() and s.accepts_wind()
	var targets := [source,dest]
	if winding: targets = [knob]
	elif planned: targets = [game.screen_point(game.socket_face(0))]
	elif first_fit_path().is_empty(): return cues
	if winding and (game.view_sine<.43 or game.zoom>19.): return cues
	reserve_controls()
	var safe := Rect2(20,119,1240,568)
	var wheel: float = game.island.GRIP.x*800/game.zoom
	for i in targets.size():
		var p: Vector2 = targets[i]
		var direction := signf(p.x-(hub.x if winding or planned else targets[1-i].x))
		if direction==0: direction = 1.
		var clearance: float = 29. if winding else game.pickup_radius()+6. if i==0 else game.placement_axes(0).x+7.
		if planned: clearance = game.guide_radius()+10.
		if not safe.grow(-clearance).has_point(p): continue
		var text := "Drag the copper gear" if i==0 else "Fit here"
		var detail := ""
		if winding:
			var remaining := ceili((s.cost(0)-s.brass)/s.starter_value())
			text = "Drag the knob clockwise"
			detail = "One turn earns %d brass"%s.cost(0)
			if s.crank_slack>.0001:
				text = "Turn clockwise"
				detail = "Take up slack   •   %d° to click"%click_degrees(s)
			elif s.stroke>.0001 or s.brass>0:
				text = "Keep turning clockwise"
				detail = "%d° to the next click"%click_degrees(s) if s.stroke>.0001 else "One click left" if remaining==1 else "%d clicks left in this turn"%remaining
		elif planned:
			text = "Turn the roof clockwise"
			detail = "Give the lift a %d%% head start"%roundi(s.SEAT_LIMIT*100)
		elif s.levels[0]:
			if i==1: continue
			text = "Drag to either site"

		var width := 260. if detail else 208. if i==0 else 110.
		var height := 70. if detail else 44.
		var reach := maxf(clearance+38.,(hub.x-p.x)*direction+maxf(270.,4.45*wheel))
		if planned: reach = clearance+24.
		var end := p+Vector2.RIGHT*direction*reach
		if winding: end.y += 48. if p.y>=hub.y-12. else -58.
		# Try the familiar side first, then follow the projected axis
		# outwards. A near-vertical throw needs a label above or below.
		var size := Vector2(width,height)
		var boxes := [Rect2(end-Vector2(0. if direction>0 else width,height*.5),size)]
		if planned:
			# With a shift forecast and roof focus stacked on the left,
			# keep the instruction beside the spindle and below the stack.
			var below: float = workshop_area.end.y+12
			boxes.append(Rect2(Vector2(boxes[0].position.x,below),size))
			for side in [1,-1]:
				boxes.append(Rect2(p+Vector2(0,side*(reach+height*.5))-size*.5,size))
		if not winding and not planned:
			var away: Vector2 = targets[1-i].direction_to(p)
			for axis in [Vector2.RIGHT*direction,Vector2.DOWN*signf(away.y),Vector2.UP*signf(away.y)]:
				if axis==Vector2.ZERO or axis.dot(away)<-.2: continue
				var offset: Vector2 = axis*(clearance+36.+absf(axis.dot(size))*.5)
				var center := p+offset
				center = center.clamp(safe.position+size*.5,safe.end-size*.5)
				boxes.append(Rect2(center-size*.5,size))
		# With a choice on both sides, fit the pickup hint in the space
		# above or below the two paths, including near-vertical views.
		var split: bool = s.bench_choice()
		var other: Vector2 = game.screen_point(game.mount_point(1)) if split else dest
		if split:
			for height_offset in [clearance+58.,clearance+116.,clearance+174.]:
				for side in [-1,1]:
					for dx in [0.,-80.,80.,-165.,165.]:
						boxes.append(Rect2(p+Vector2(dx,side*height_offset)-size*.5,size))
		for rect: Rect2 in boxes:
			if not safe.encloses(rect) or not pin_clear(rect.grow(8),controls) or workshop_area.intersects(rect.grow(8)): continue
			if split:
				if rect.grow(game.placement_axes(1).x+8).has_point(other): continue
				if covers_path(rect.grow(8),source,other): continue
			if pins.values().any(func(pin_rect): return pin_rect.intersects(rect.grow(8))): continue
			if cues and cues[0].rect.intersects(rect.grow(8)): continue
			var tip := end if winding else p.clamp(rect.position,rect.end)
			if p.distance_to(tip)<clearance+18.: continue
			if not winding and not planned:
				if not split and p.direction_to(tip).dot(p.direction_to(targets[1-i]))>.2: continue
				if rect.grow(game.placement_axes(0).x+8).has_point(dest): continue
				if split:
					if covers_path(rect.grow(8),source,dest): continue
				elif rect.grow(8).intersects(Rect2(source,dest-source).abs().grow(1)): continue
			var a := p+p.direction_to(tip)*clearance
			if winding and Geometry2D.get_closest_point_to_segment(source,a,tip).distance_to(source)<game.pickup_radius(): continue
			cues.append({"rect":rect,"start":a,"end":tip,"text":text,"detail":detail,"tint":GOLD if winding or i else MINT})
			break
	return cues

# A camera move may hide the source, the destination, or the stroke
# between them. Never interrupt the gesture or move the camera for them.
func bench_return(s) -> String:
	if s.region_open(1) or (s.levels[0]>1 and not s.sunwheel_choice()) or s.rewinds or s.suns or game.region or game.inspecting or game.ledger: return ""
	if game.winding or game.dragging or game.placing or game.seating>=0 or game.panning or game.island.taps_pending(): return ""
	if not s.jobs.is_empty() or s.planned_job()>=0 or game.tour_time>=0 or (game.flight and game.flight.is_running()): return ""
	if s.starting() and s.accepts_wind():
		var hub: Vector2 = game.screen_point(game.island.handle.global_position+Vector3.UP*game.island.GRIP.y)
		var r: Vector2 = Vector2(1,game.view_sine)*game.island.GRIP.x*800/game.zoom
		if r.x<30 or r.y<12 or not Rect2(20,125,1240,555).encloses(Rect2(hub-r,2*r)):
			return "Overview [R] brings the winding wheel back into reach"
	elif s.workshop_choice():
		if fit_path(0,false).is_empty() or fit_path(1,false).is_empty():
			return "Overview [R] shows both workshops and the drive gear"
	elif game.offer_driver() and first_fit_path().is_empty():
		return "Overview [R] shows the gear and the mill roof" if s.levels[0] else "Overview [R] shows the copper gear and its socket"
	return ""

# Only recommend the main clutch if it beats keeping Speed and
# winding every remaining click. Compare both at the same shaft.
func torque_lift(s) -> int:
	if not s.drive or not s.levels[0] or s.planned_job()>=0: return -1
	if game.region or game.inspecting or game.ledger or game.placing or game.winding or game.panning or game.seating>=0: return -1
	if s.paired_workshops():
		production.torque.workshop_quotes(game,0)
		return 0 if production.torque.shift_both(s) else -1
	if s.jobs.size()!=1: return -1
	var id: int = s.jobs.keys()[0]
	if id>=4 or s.overloaded(): return -1
	update_workshop_times(s,id)
	return id if best_workshop_action==2 else -1

# Pull the clutch to the winding wheel for the same shift and spring
# strokes quoted by the workshop. Hide the gesture in crowded views.
func assist_hub() -> Vector2:
	var island = game.island
	return game.screen_point(island.handle.global_position+Vector3.UP*island.GRIP.y)

func assist_radius() -> float:
	return clampf(440./game.zoom,24.,36.)

func clutch_offer(s) -> Array:
	if torque_lift(s)<0 or not selector_visible(): return []
	var hub := assist_hub()
	var box := Rect2(hub,Vector2.ZERO).grow(assist_radius()+4)
	if not Rect2(0,108,1280,588).encloses(box) or not is_same(target(hub),"wind"): return []
	if hub.distance_to(selector_center())<assist_radius()+30. or on_selector(hub): return []
	var tool = production.torque
	tool.workshop_quotes(game,tool.quote_id(s))
	if tool.recommended!=1: return []
	return tool.action(game,1)

func clutch_drop(p: Vector2) -> bool:
	return game.clutch_action and game.start.distance_to(p)>24 and assist_hub().distance_to(p)<=assist_radius()

func draw_clutch(s) -> Array:
	if game.clutch_action!=clutch_offer(s): return ["Load changed","Release to cancel"]
	var hub := assist_hub()
	var active := clutch_drop(game.pointer)
	var color := MINT if active else GOLD
	var start := selector_center()
	mark_selector()
	draw_line(start,hub,INK,6,true)
	draw_line(start,hub,color,2,true)
	ring(hub,assist_radius(),color)
	draw_circle(game.pointer,8,INK,true,-1,true)
	draw_circle(game.pointer,5,color,true,-1,true)
	var rows: Dictionary = production.torque.finishes
	var title := "Torque + "+("Burst" if s.spring_unlocked() else "Fill")
	var eta: String = production.torque.left_text(self,rows[-1])+" → "+duration_text(rows[1])
	if s.paired_workshops(): title = "Both lifts   •   "+title
	return [title+"   •   "+eta,"Release to shift and wind" if active else "Drop on the handwheel   •   Esc cancels"]

func torque_cue(s) -> Array:
	var id := torque_lift(s)
	if id<0 or not selector_visible(): return []
	var p := selector_center()
	var radius := selector_radius()+5.
	var mount: Vector2 = game.screen_point(game.mount_point(id))
	var pair: bool = s.paired_workshops()
	var save := workshop_rows[0].y-workshop_rows[2].y
	if pair: save = production.torque.finishes[-1]-production.torque.finishes[0]
	var benefit := duration_text(save)+" sooner" if is_finite(save) else "Avoid a stall"
	var detail := "%.1f → %.1f N·m max  •  %s"%[s.shaft_capacity(true),s.shaft_capacity(false),benefit]
	var assist := not clutch_offer(s).is_empty()
	var pull := ""
	if assist:
		var finish: float = production.torque.finishes[1]
		pull = "Drag to handwheel for "+("Burst" if s.spring_unlocked() else "Fill")+"  •  "+duration_text(finish)
		if pair: pull = "Drag to handwheel   •   Both in "+duration_text(finish)
	var title := "Both lifts   •   Tap for Torque" if pair else "Tap copper for Torque"
	var width := maxf(286. if assist else 244.,ThemeDB.fallback_font.get_string_size(detail,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x+26)
	var side := -1 if mount.x>=p.x else 1
	for dir in [side,-side]:
		var start: Vector2 = p+Vector2.RIGHT*dir*radius
		var end: Vector2 = start+Vector2(dir*44,44)
		var rect := Rect2(end-Vector2(width if dir<0 else 0.,32),Vector2(width,94 if assist else 68))
		var span := rect.expand(start).grow(5)
		if not Rect2(12,108,1256,588).encloses(span) or not forecast_clear(rect): continue
		if workshop_area.intersects(span) or span.grow(880/game.zoom).has_point(mount): continue
		if pair and span.grow(880/game.zoom).has_point(game.screen_point(game.mount_point(1))): continue
		if pins.values().any(func(box): return span.intersects(box)): continue
		if hits.values().any(func(box): return span.intersects(box)): continue
		if assist and rect.grow(assist_radius()).has_point(assist_hub()): continue
		return [{"rect":rect,"start":start,"end":end,"text":title,"pull":pull,
			"detail":detail,
			"tint":MINT,"lift":id}]
	return []

# Once the low gear is engaged, the mill can add lasting torque.
# Quote the running press with and without the second construction load.
func mill_offer(s) -> bool:
	if not game or s.drive or s.levels[0]!=1 or s.levels[1] or s.jobs.size()!=1 or not s.jobs.has(1): return false
	if game.region or game.inspecting or game.ledger or game.placing or game.winding or game.panning or game.seating>=0: return false
	return production.torque.mill_ready(s)

func mill_cue(s) -> Array:
	if not mill_offer(s) or not selector_visible(): return []
	var roof: Vector2 = game.screen_point(game.mount_point(0))
	if not Rect2(60,152,1160,492).has_point(roof): return []
	update_workshop_times(s,1)
	if not is_finite(parallel_mill) or not is_finite(parallel_press) or workshop_rows[0].y<1.: return []
	var alone := duration_text(workshop_rows[0].y)
	var together := duration_text(parallel_press)
	var detail := "Brassworks   "+alone+" → "+together
	if alone==together: detail = "Brassworks still finishes in "+alone
	var text := "Gearmill 2   •   %d brass   •   Drag"%s.cost(0)
	var reward := "Permanent +%d N·m in %s"%[s.MILL_TORQUE,duration_text(parallel_mill)]
	var radius: float = clampf(800/game.zoom,24,80)
	for d in [Vector2(-1,1),Vector2(-1,-1),Vector2(1,-1),Vector2(1,1)]:
		var start: Vector2 = roof+d.normalized()*radius
		var end: Vector2 = start+d*46
		var rect := Rect2(end-Vector2(300 if d.x<0 else 0,46),Vector2(300,92))
		var span := rect.expand(start).grow(5)
		if not Rect2(12,108,1256,588).encloses(span) or not forecast_clear(rect): continue
		if workshop_area.intersects(span) or span.grow(selector_radius()).has_point(selector_center()): continue
		if span.grow(60).has_point(game.screen_point(game.mount_point(1))): continue
		if span.grow(game.pickup_radius()).has_point(game.screen_point(game.bench_source())): continue
		if hits.values().any(func(box): return span.intersects(box)): continue
		return [{"rect":rect,"start":start,"end":end,"text":text,"detail":detail,"tint":GOLD,"mill":reward}]
	return []

var mill_due := 0
var mill_funded := -1
var mill_times: Array[Vector3] = []

func mill_socket(i: int) -> Vector2:
	return game.screen_point(game.mount_point(i))

func mill_radius() -> float:
	return minf(clampf(1050/game.zoom,30.,62.),mill_socket(0).distance_to(mill_socket(1))*.4)

func mill_target(p: Vector2) -> int:
	if not Rect2(0,102,1280,600).has_point(p): return -1
	for i in 2:
		if p.distance_to(mill_socket(i))<mill_radius(): return i
	return -1

# Leave the projected sockets clear at every camera angle. Place
# their labels first and give the comparison the next free corner.
func mill_layout() -> Array[Rect2]:
	var radius := mill_radius()
	var view := Rect2(10,107,1260,590)
	var used: Array[Rect2] = []
	for i in 2:
		used.append(Rect2(mill_socket(i),Vector2.ZERO).grow(radius+5))
	var layout: Array[Rect2] = []
	for i in 2:
		var box := Rect2()
		var p := mill_socket(i)
		if view.has_point(p):
			for d in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
				var pos: Vector2 = p+d*(Vector2(94,27)+Vector2.ONE*radius)-Vector2(84,17)
				pos.x = clampf(pos.x,10,1102)
				var candidate := Rect2(pos,Vector2(168,34))
				if not view.encloses(candidate) or used.any(func(r):return r.intersects(candidate)): continue
				box = candidate
				used.append(box.grow(4))
				break
		layout.append(box)
	for origin in [Vector2(23,107),Vector2(899,107),Vector2(23,530),Vector2(899,530),Vector2(461,107),Vector2(461,530)]:
		var table := Rect2(origin,Vector2(358,164))
		if used.any(func(r):return r.intersects(table)): continue
		layout.append(table)
		break
	return layout

func mill_comparison(s) -> Array:
	if not mill_offer(s): return ["Build order changed","Release to cancel"]
	var now := Time.get_ticks_msec()
	var funded: bool = s.brass>=s.cost(0)
	if now>=mill_due or mill_funded!=int(funded):
		mill_funded = int(funded)
		mill_times.assign([s.mill_sequence(false),s.mill_sequence(true)])
		mill_due = now+120
	var target := mill_target(game.pointer)
	var radius := mill_radius()
	var layout := mill_layout()
	for i in 2:
		var box := layout[i]
		if not box.has_area(): continue
		var tint := MINT if target==i else GOLD
		ring(mill_socket(i),radius,tint)
		panel(box.position.x,box.position.y,168,34,INK,tint,11)
		var name := "Build alongside" if funded else "Start when funded"
		label(box.position.x,box.position.y+23,name if not i else "After the press",16,tint,true,168)
	if layout.size()==3:
		var x := layout[2].position.x
		var top := layout[2].position.y
		panel(x,top,358,164,INK,EDGE,15)
		label(x+14,top+28,"Finish in",16,GOLD,true)
		label(x+151,top+28,"Alongside" if funded else "On funding",16,GOLD,true,101)
		label(x+252,top+28,"After press",16,GOLD,true,101)
		for j in 3:
			var y := top+57+29*j
			label(x+14,y,["Brassworks","Gearmill 2","Sunwheel*"][j],16,WHITE)
			for i in 2:
				var t := mill_times[i][j]
				var tint := MINT if i==target else WHITE
				label(x+151+i*101,y,duration_text(t) if is_finite(t) else "Stall",16,tint,false,101)
		label(x,top+145,"* If you build Gearmill 3 next",15,FAINT,false,358)
	cog(game.pointer,20,MINT if target>=0 else GOLD,s.output_angle)
	if not funded and mill_times[0].is_equal_approx(mill_times[1]) and target>=0:
		return ["Release to "+("plan Gearmill 2 now" if target==0 else "queue Gearmill 2 after the press"),"Same timing   •   The press finishes before you have %d brass"%s.cost(0)]
	var delta := mill_times[1]-mill_times[0]
	if target>=0 and delta.is_finite() and -delta.x>=.1 and delta.y>=.1:
		var trade := "Press %s sooner   •   +%d N·m arrives %s later"%[duration_text(-delta.x),s.MILL_TORQUE,duration_text(delta.y)]
		if target==1: return ["Release to queue Gearmill 2 after Brassworks",trade]
		trade = "+%d N·m arrives %s sooner   •   Press %s later"%[s.MILL_TORQUE,duration_text(delta.y),duration_text(-delta.x)]
		return ["Release to "+("build" if funded else "plan")+" Gearmill 2 alongside Brassworks",trade]
	if target==1: return ["Release to queue Gearmill 2 after Brassworks","Keep the press at full speed   •   Pay %d brass when ready"%s.cost(0)]
	if target==0: return ["Release to "+("build" if s.brass>=s.cost(0) else "plan")+" Gearmill 2 alongside Brassworks","Both share the shaft   •   Permanent +%d N·m when built"%s.MILL_TORQUE]
	return ["Drag to the mill or the press","Release elsewhere to cancel   •   Gearmill 3 is optional"]

func draw_bench_cues(s):
	if game.clutch_action and game.moved: return
	if production.torque.opened or game.opening_pick>=0 or (game.mill_pick>=0 and game.moved): return
	var cues := torque_cue(s) if s.jobs else bench_cues(s)
	if s.jobs and not cues: cues = mill_cue(s)
	for cue in cues:
		var rect: Rect2 = cue.rect
		bench_boxes.append(rect)
		var color: Color = cue.tint
		draw_line(cue.start,cue.end,INK,5.,true)
		draw_line(cue.start,cue.end,color,2.,true)
		draw_circle(cue.start,3.5,color,true,-1.,true)
		if cue.has("lift"): mark_selector()
		var hit = null
		if cue.has("lift"): hit = "lift_torque"
		if cue.has("mill"): hit = "mill_torque"
		panel(rect.position.x,rect.position.y,rect.size.x,rect.size.y,INK,color,14,hit)
		label(rect.position.x,rect.position.y+29,cue.text,19,color,true,rect.size.x)
		if cue.has("mill"): label(rect.position.x,rect.position.y+54,cue.mill,16,MINT,false,rect.size.x)
		if cue.get("pull",""):
			label(rect.position.x,rect.position.y+53,cue.detail,15,WHITE,false,rect.size.x)
			label(rect.position.x,rect.end.y-14,cue.pull,15,GOLD,false,rect.size.x)
		elif cue.detail: label(rect.position.x,rect.end.y-14,cue.detail,15,WHITE,false,rect.size.x)

func crank_guide(s):
	var handle = game.island.handle
	var grip: Vector3 = game.island.GRIP
	var center: Vector2 = game.screen_point(handle.global_position+Vector3.UP*grip.y)
	var radius: float = grip.x*800/game.zoom
	var angle: float = game.island.crank_angle+game.yaw
	var slack: float = game.island.starter_slack(s)
	if s.starting() and not game.winding and s.stroke<deg_to_rad(2) and slack==0:
		if not game.island.taps_pending(): starter_arrow(center,radius,angle,s.next_click_travel())
		return
	# Mark the next payout on the actual projected handle orbit. During
	# take-up both the contact and the payout stay fixed on the bench.
	if radius<24: return
	var contact: float = angle+slack
	var stop: float = angle+s.next_click_travel()
	if s.starting() and not s.priming_spring():
		var paid: float = game.island.starter_credit(s)
		stop = contact+s.CLICK*(game.island.starter_clicks(s)+1-paid)
	var path := PackedVector2Array()
	for i in 25:
		var a := lerpf(angle,stop,i/24.0)
		var p := center+Vector2(cos(a),sin(a)*game.view_sine)*radius
		if not Rect2(12,116,1256,580).has_point(p): return
		path.append(p)
	var gap := radius*0.21+5
	if path[0].distance_to(path[-1])<=gap:
		# Keep the destination visible after the arc becomes too short
		# to draw. Let the luminous knob show through the last ring.
		if s.starting() and not game.island.taps_pending():
			ring(path[-1],7,GOLD)
		return
	var first := 1
	while path[first].distance_to(path[0])<gap-4: first += 1
	var arc := path.slice(first-1)
	draw_polyline(arc,INK,5,true)
	draw_polyline(arc,GOLD,2,true)
	if slack>0:
		var catch_point := center+Vector2(cos(contact),sin(contact)*game.view_sine)*radius
		if catch_point.distance_to(path[0])>gap:
			draw_line(arc[0],catch_point,FAINT,3,true)
			ring(catch_point,3,WHITE)
	click_marker(path[-1])

func click_marker(stop: Vector2):
	draw_circle(stop,6,INK,true,-1,true)
	draw_circle(stop,game.CLICK_DOT,GOLD,true,-1,true)

func starter_arrow(center: Vector2, radius: float, angle: float, travel: float):
	if radius<30 or game.dragging or game.ledger: return
	var grip := center+Vector2(cos(angle),sin(angle)*game.view_sine)*radius
	if not Rect2(20,126,1240,558).has_point(grip): return
	var pulse := 0.5+0.5*sin(game.island.time*3.2)
	var circle := clampf(radius*0.22,10,22)+pulse*3
	# Keep the ivory halo distinct from the cyan wheel index.
	ring(grip,circle,WHITE)
	clockwise_arrow(center,radius,angle,travel)

func clockwise_arrow(center: Vector2, radius: float, angle: float, travel := 0.0, bell := false):
	var starter := travel>0
	var arc := PackedVector2Array()
	# A fixed angular gap can hide the entire arrow at close zoom.
	var gap := 0.34
	if bell:
		var tangent_scale := Vector2(sin(angle),cos(angle)*game.view_sine).length()
		gap = minf(gap,26/(radius*tangent_scale))
	for i in (27 if starter else 19):
		var a := angle+(lerpf(0.42,travel,i/26.0) if starter else gap+i*0.044)
		var p := center+Vector2(cos(a),sin(a)*game.view_sine)*radius
		if bell and (not game.BAND_VIEW.has_point(p) or game.ship_covers_index(a)):
			if arc.size()<4: return
			arc.resize(arc.size()-1)
			break
		if not Rect2(12,116,1256,580).has_point(p): return
		arc.append(p)
	# Leave the exact click position exposed. The dot stays in place
	# when the player picks up the handle and the arrow becomes a track.
	var stop := arc[-1]
	if starter:
		while arc.size()>1 and stop.distance_to(arc[-1])<18: arc.resize(arc.size()-1)
		if arc.size()<2:
			click_marker(stop)
			return
	var tip := arc[-1]
	var tangent := (tip-arc[-2]).normalized()
	var edge := tangent.orthogonal()*(8 if starter else 6)
	draw_polyline(arc,INK,9 if starter else 8,true)
	draw_polyline(arc,MINT,4,true)
	var head := PackedVector2Array([tip+tangent*(10 if starter else 8),tip-tangent*5+edge,tip-tangent*5-edge])
	draw_colored_polygon(head,MINT)
	if starter:
		head.append(head[0])
		draw_polyline(head,INK,2,true)
		click_marker(stop)

func recommended_site(s) -> int:
	var partner: int = s.sunwheel_partner()
	return partner if partner>=0 else s.return_site()

# Point from the pickup rim to the real socket, leaving both gear faces
# clear. The first two fits teach installation and then planning.
func first_fit_path(carry := false) -> PackedVector2Array:
	var s = game.state
	var partner: int = recommended_site(s)
	if ((s.levels[0]>1 or s.region_open(1)) and partner<0 and mill_visit<=0) or game.island.taps_pending(): return []
	var id := maxi(0,partner)
	if carry:
		if not game.placing or not game.island.loose.visible or game.mount_at(game.pointer)>=0: return []
	elif game.dragging or not game.offer_driver(): return []
	if (not s.jobs.is_empty() and partner<0) or s.planned_job()>=0: return []
	return fit_path(id,carry)

func fit_path(id: int,carry: bool) -> PackedVector2Array:
	var start: Vector2 = game.screen_point(game.island.loose.global_position if carry else game.bench_source())
	var end: Vector2 = game.screen_point(game.mount_point(id))
	var safe := Rect2(16,120,1248,569)
	if not safe.has_point(start) or not safe.has_point(end): return []
	if game.mount_at(end)!=id: return []
	var axis := start.direction_to(end)
	var gap: float = game.drop_radius(id,axis)
	# At a low angle the pickup target shrinks to clear the socket,
	# but the copper wheel in hand keeps its full tooth radius.
	var rim: float = maxf(24,495/game.zoom) if carry else game.pickup_radius()
	if start.distance_to(end)<rim+gap+44: return []
	return [start+axis*(rim+6),end-axis*(gap+8)]

func first_fit_guide(carry := false):
	if game.restart_site() or game.restart_drag_site:
		var hub: Vector2 = game.restart_hub()
		if not hub.is_finite() or not game.restart_site(): return
		var r: float = game.RESTART_RADIUS
		var source: Vector2 = game.pointer if carry else game.screen_point(game.bench_source())
		var gap: float = source.distance_to(hub)
		if carry:
			var selector: Vector2 = game.restart_selector()
			if selector.is_finite():
				var tint := GOLD if game.restart_torque else MINT
				ring(selector,22,tint)
				var b := Rect2(selector.x-68,selector.y+26,136,28)
				if b.end.y<698 and not b.grow(r).has_point(hub):
					panel(b.position.x,b.position.y,136,28,INK,tint,10)
					label(b.position.x,b.position.y+20,"Torque ready" if game.restart_torque else "Via Torque",15,tint,true,136)
		ring(hub,r,GOLD if gap<=r else MINT)
		ring(hub,r-4,MINT,.6)
		var rim: float = 34 if carry else game.pickup_radius()
		if gap>r+rim+36: fit_arrow(PackedVector2Array([source.move_toward(hub,rim),hub.move_toward(source,r+4)]),carry)
		return
	if game.state.dock_routes() and carry and (game.dock_via>=0 or game.mount_at(game.pointer)>=0): return
	if game.state.dock_routes() or (game.state.workshop_choice() and (not carry or game.state.bench_choice())):
		var left := fit_path(0,carry)
		var right := fit_path(1,carry)
		# A split guide must show both choices without implying one is required.
		if left and right and left[0].direction_to(left[1]).dot(right[0].direction_to(right[1]))<=.6:
			fit_arrow(left,carry)
			fit_arrow(right,carry)
		if not carry:
			for i in 2: socket_outline(placement_outline(i),false,game.state.brass>=game.state.cost(i))
		return
	if game.state.star_supplier(0) and (carry or game.offer_driver()) and not (carry and game.mount_at(game.pointer)>=0):
		var mill := fit_path(0,carry)
		if mill: fit_arrow(mill,carry)
		socket_outline(placement_outline(0),false,game.state.brass>=game.state.cost(0))
	if game.state.bell_routes() or game.state.star_supplier(1):
		if carry and (game.bell_mill or game.bell_target().is_finite()): return
		var mill: Vector2 = game.bell_mill_grip()
		if mill.is_finite(): ring(mill,game.bearing_radius()*.72,GOLD if game.bell_mill else MINT)
		if not carry and (not game.offer_driver() or game.dragging): return
		if carry and game.mount_at(game.pointer)>=0: return
		# Both roofs are on the same side of the drive. At low angles
		# their arrows can coincide, so keep both sockets outlined.
		var press := fit_path(1,carry)
		var sky := fit_path(2,carry)
		if press and sky and press[0].direction_to(press[1]).dot(sky[0].direction_to(sky[1]))<.88:
			fit_arrow(press,carry)
			fit_arrow(sky,carry)
		for site in [1,2]:
			socket_outline(placement_outline(site),false,game.state.brass>=game.state.cost(site))
		return
	var path := first_fit_path(carry)
	if path.is_empty(): return
	fit_arrow(path,carry)
	if not carry and not game.state.starting():
		var id := maxi(0,recommended_site(game.state))
		socket_outline(placement_outline(id),false,game.state.brass>=game.state.cost(id))

func fit_arrow(path: PackedVector2Array,carry: bool):
	var a := path[0]
	var b := path[1]
	var direction := a.direction_to(b)
	var normal := direction.orthogonal()
	# Leave the socket rim as the sole cue on the final approach.
	var opacity := smoothstep(30,57,a.distance_to(b)) if carry else 1.0
	draw_line(a,b,Color(INK,opacity),6,true)
	draw_dashed_line(a,b,Color(MINT,opacity),2,6,true,true)
	var tip := b
	var fade := opacity
	if not carry:
		var t := fposmod(game.island.time,2.0)
		tip = (a+direction*10).lerp(b,smoothstep(0,1.55,t))
		fade = smoothstep(0,0.18,t)*(1.0-smoothstep(1.8,2.0,t))
	var arrow := PackedVector2Array([tip-10*direction+normal*6,tip,tip-10*direction-normal*6])
	draw_polyline(arrow,Color(INK,fade),8,true)
	draw_polyline(arrow,Color(MINT,fade),4,true)

func socket_outline(path: PackedVector2Array, selected: bool, ready: bool):
	draw_polyline(path,INK,5,true)
	if selected or ready:
		draw_polyline(path,MINT if selected else GOLD,2,true)
	else:
		for segment in range(0,64,4):
			draw_line(path[segment],path[segment+2],FAINT,2,true)

# Follow the enamel stripe on the 12-tooth input in the opposite
# direction from the roof. The end stays fixed through a partial turn.
func pinion_guide(s):
	var path := PackedVector2Array()
	var remaining: float = s.pinion_remaining(game.region)
	if not game.turning_pinion:
		var center: Vector2 = game.pinion_center()
		var radius: float = game.pinion_radius()+13
		for i in 21:
			var a := 2.75-i*0.108
			path.append(center+Vector2(cos(a)*radius,sin(a)*(radius*game.view_sine+7)))
		var tip := path[-1]
		var tangent := (tip-path[-2]).normalized()
		var edge := tangent.orthogonal()*5
		draw_polyline(path,INK,7,true)
		draw_polyline(path,MINT,3,true)
		draw_colored_polygon(PackedVector2Array([tip+tangent*8,tip-tangent*4+edge,tip-tangent*4-edge]),MINT)
		path.clear()
	var arm: float = game.Outer.INLAY_INDEX.z if game.region==5 else 0.29
	for i in 25:
		var offset := Vector3.BACK.rotated(Vector3.UP,remaining*i/24.0)*arm
		path.append(game.pinion_center(offset,remaining*i/24.0))
	draw_polyline(path,INK,6,true)
	draw_polyline(path,MINT,2,true)
	draw_circle(path[-1],6,INK)
	draw_circle(path[-1],5,GOLD,false,2,true)
	draw_circle(path[0],6,INK)
	draw_circle(path[0],4,MINT)

# Follow the rising index all the way to the final height of its seat.
# Motor travel advances the index by exactly the same amount it takes
# out of the remaining arc, keeping the target fixed as the roof turns.
func winch_first_arc() -> bool:
	var s = game.state
	return game.viaduct() and s.jobs.has(8) and s.progress(8)<s.VIADUCT_SEAT-1e-8

func guide_travel() -> float:
	var s = game.state
	# A fully paid winch can travel more than one revolution. Keep
	# the first target at the same seat even if funding arrives mid-drag.
	if winch_first_arc():
		return (s.VIADUCT_SEAT-s.progress(8))*s.jobs[8].angle*s.dial_ratio(5)
	return s.dial_remaining(game.region)*s.dial_ratio(game.region)

# Always leave one usable grip visible before the center key unlocks.
# A hovered pin takes priority. Otherwise prefer the one nearest the front.
func first_roof_path() -> PackedVector2Array:
	var s = game.state
	var ratio: float = absf(s.drum_step(s.Train.SOCKET_PIN))
	var left: float = s.first_roof_remaining(game.region)*ratio
	var best := PackedVector2Array()
	if left<=1e-7: return best
	var selected: int = game.socket_pin if game.turning_dial else game.socket_pin_at(mouse)
	var scale := Vector2(1,game.view_sine)
	var radius: float = game.socket_pin_radius()*.9
	var panel := torque_panel().grow(11)
	var depth := -INF
	var span: float = s.hand_stop(game.region)*(s.ROW_SPAN/s.HAND_LIMIT-1.)*ratio
	for i in 3:
		if selected>=0 and i!=selected: continue
		var center: Vector2 = game.socket_pin_center(i)
		if center.y<=depth: continue
		var side: float = ((center-game.dial_center())/scale).angle()
		var start := side-span*.5+left
		if game.socket_pin==i and game.rim_valid: start = -game.rim_angle-game.ratchet_slack+game.dial_slip
		var arc := PackedVector2Array()
		for j in 41:
			var p := center+Vector2.from_angle(start-left*j/40.)*scale*radius
			if panel.has_point(p) or not Rect2(13,117,1254,575).has_point(p): break
			arc.append(p)
		if arc.size()!=41 or game.socket_pin_at(arc[0].round())!=i: continue
		best = arc
		depth = center.y
	return best

# The three pinions share one stroke. Let the gold drain from
# every hub together, leaving the teeth and the pickup arc clear.
func roof_stock(s,region: int):
	var stock: float = s.roof_brass_left(region)
	if stock<.001 or not game.dial_ready(true): return
	var radius: float = game.socket_pin_radius()*.54
	if radius<6: return
	var span: float = TAU*stock/s.roof_batch(region)
	var panel := torque_panel().grow(radius+3)
	for i in 3:
		var center: Vector2 = game.socket_pin_center(i)
		if panel.has_point(center) or center.y<105+radius or center.y>703-radius: continue
		var points := PackedVector2Array()
		for j in 33:
			var axis := Vector2.from_angle(-PI*.5+span*j/32.)
			points.append(center+axis*Vector2(1,game.view_sine)*radius)
		draw_polyline(points,INK,4,true)
		draw_polyline(points,GOLD,2,true)

func dial_guide():
	var s = game.state
	if s.socket_drive(game.region):
		var index: int = game.socket_pin if game.turning_dial else game.socket_pin_at(mouse)
		if index>=0:
			var center: Vector2 = game.socket_pin_center(index)
			var radius: float = game.socket_pin_radius()*.90
			var path := PackedVector2Array()
			var side: float = ((center-game.dial_center())/Vector2(1,game.view_sine)).angle()
			for i in 21:
				path.append(center+Vector2.from_angle(side+1.25-i*.125)*Vector2(1,game.view_sine)*radius)
			arc_guide(path)
	var travel := guide_travel()
	var arc := PackedVector2Array()
	for i in 33:
		arc.append(game.dial_mark(travel*i/32.0))
	if s.socket_drive(game.region) or game.region==4 or game.roof_key():
		# Leave the enamel visible inside the marker, including through
		# the handoff from Cloudspire's mast to the smaller rail inlay.
		var path := PackedVector2Array()
		for p in arc:
			if p.distance_to(arc[0])>=13 and p.distance_to(arc[-1])>=6: path.append(p)
		if path.size()>1:
			draw_polyline(path,INK,5,true)
			draw_polyline(path,WHITE,2,true)
			if path.size()>12:
				var mid := path.size()/2
				var tip := path[mid]
				var dir := path[mid-1].direction_to(tip)
				var wing := dir.orthogonal()*4
				draw_colored_polygon(PackedVector2Array([tip+dir*5,tip-dir*4+wing,tip-dir*4-wing]),WHITE)
		draw_circle(arc[0],10,INK,false,5,true)
		draw_circle(arc[0],10,WHITE,false,2,true)
		# The winch can pause a fraction of a turn before the stop.
		# Nest the target inside the grip and leave the enamel visible.
		draw_circle(arc[-1],6,INK,false,5,true)
		draw_circle(arc[-1],6,GOLD,false,2.5,true)
		return
	draw_polyline(arc,INK,6,true)
	draw_polyline(arc,MINT,2.5,true)
	if arc[0].distance_to(arc[-1])>42 or (game.viaduct() and arc[0].distance_to(arc[16])>30):
		var tip := arc[16]
		var dir := (tip-arc[15]).normalized()
		draw_colored_polygon(PackedVector2Array([tip+dir*8,tip-dir*6+dir.orthogonal()*6,tip-dir*6-dir.orthogonal()*6]),MINT)
	# Distinguish the cage handle from the turquoise graduations
	# sweeping past on all three inclined rings.
	if game.indexed_drive() or game.region==3:
		draw_circle(arc[0],10,INK,false,5,true)
		draw_circle(arc[0],10,MINT,false,2,true)
	draw_circle(arc[0],6,INK,true,-1,true)
	draw_circle(arc[0],4,MINT,true,-1,true)
	draw_circle(arc[-1],8,INK,true,-1,true)
	draw_circle(arc[-1],6,GOLD,false,2.5,true)

func sail_guide(arc: PackedVector2Array):
	var remaining: float = game.state.sail_remaining()
	draw_polyline(arc,INK,5,true)
	draw_polyline(arc,MINT,2,true)
	draw_circle(arc[0],10,INK,false,5,true)
	draw_circle(arc[0],10,MINT,false,2,true)
	draw_circle(arc[-1],8,INK,true,-1,true)
	draw_circle(arc[-1],6,GOLD,false,2.5,true)
	if remaining>0.75:
		var tip := arc[14]
		var tangent := (tip-arc[13]).normalized()
		var wing := tangent.orthogonal()*5
		draw_colored_polygon(PackedVector2Array([tip+tangent*7,tip-tangent*5+wing,tip-tangent*5-wing]),MINT)

# Keep the target on the selected strip of the paddle. The blade grows
# as it turns, so project each remaining point at its future radius.
func held_paddle_path() -> PackedVector2Array:
	var s = game.state
	var angle: float = game.blade_start+game.blade_travel
	var span := minf(s.paddle_remaining()*s.PADDLE_RATIO,maxf(0,game.blade_span-game.blade_travel))
	var arc := PackedVector2Array()
	for i in 17:
		var travel := i*span/16
		arc.append(game.paddle_mark(angle+travel,travel)+game.blade_offset)
	return arc

# The copper pinions engage partway through the final pull. Their
# contact point stays fixed on the guide until the wheel reaches it.
func paddle_contact() -> Vector2:
	var s = game.state
	if not game.pulling_paddle or not s.sliding_pinions(): return Vector2.INF
	var travel: float = (s.PINION_CONTACT-s.progress(6))*s.jobs[6].angle*s.PADDLE_RATIO
	if travel<=0 or travel>game.blade_span-game.blade_travel: return Vector2.INF
	return game.paddle_mark(game.blade_start+game.blade_travel+travel)+game.blade_offset

const PADDLE_STEPS := 24

# The bridge gears can project across the paddle wheel. Keep the longest
# continuous pull clear of their hit areas, including the pickup disc.
func paddle_path() -> PackedVector2Array:
	if game.pulling_paddle: return held_paddle_path()
	var line = game.island.districts.lines[3]
	var hub: Vector2 = game.screen_point(line.origin)
	var crank: Vector2 = game.screen_point(line.origin+Vector3.UP*line.GRIP_Y)
	var panel_area := torque_panel().grow(10)
	var blockers := PackedVector2Array([hub,crank])
	var radii := PackedFloat32Array([43,0.74*800/game.zoom+10])
	for pair in 2:
		for gear in 2:
			blockers.append(game.screen_point(line.wheels[pair][gear].global_position))
			radii.append(game.port_radius()+10)
	var dock: Node3D = game.island.districts.docks[3]
	var center: Vector2 = game.screen_point(dock.to_global(game.PADDLE_CENTER))
	var across: Vector2 = game.screen_point(dock.to_global(game.PADDLE_CENTER+Vector3.RIGHT*0.56))-center
	var arc := PackedVector2Array()
	var span: float = game.paddle_span()
	var sweep: float = game.paddle_sweep(span)
	var pickup := -minf(0.83,game.paddle_limit()*0.75) if game.axle_mode() else -span*0.5
	for i in PADDLE_STEPS+1:
		var travel := i*sweep/PADDLE_STEPS
		arc.append(game.paddle_mark(pickup+travel,travel))
	var best := PackedVector2Array()
	# A sideways shift stays on the same blade and preserves its angle.
	for offset in [Vector2.ZERO,across,-across]:
		var path := PackedVector2Array()
		for point in arc:
			var p: Vector2 = point+offset
			var clear := Rect2(12,117,1256,575).has_point(p) and not panel_area.has_point(p)
			for j in blockers.size():
				if p.distance_to(blockers[j])<radii[j]:
					clear = false
					break
			if clear:
				path.append(p)
			else:
				if path.size()>best.size(): best = path
				path = PackedVector2Array()
		if path.size()>best.size(): best = path
		if best.size()==arc.size(): break
	if best.size()<5: best.clear()
	elif not game.axle_mode():
		# Choose the unobstructed strip on the whole wheel first. Shorten
		# just its free end as the motor approaches the cam stop.
		var clear_span := sweep*(best.size()-1)/PADDLE_STEPS
		var left: float = game.paddle_reach(span)
		if left<clear_span:
			var angle: float = game.paddle_angle(best[0])
			var offset: Vector2 = best[0]-game.paddle_mark(angle)
			for i in range(1,best.size()):
				best[i] = game.paddle_mark(angle+left*i/(best.size()-1))+offset
	return best

func arc_guide(path: PackedVector2Array):
	var end := path[-1]
	var tangent := (end-path[-2]).normalized()
	var crossbar := tangent.orthogonal()*7
	draw_polyline(path,INK,7,true)
	draw_polyline(path,MINT,3,true)
	draw_circle(path[0],7,INK,true,-1,true)
	draw_circle(path[0],5,MINT,true,-1,true)
	draw_colored_polygon(PackedVector2Array([end+tangent*9,end-tangent*6+crossbar,end-tangent*6-crossbar]),MINT)

# The footing takes just under half a revolution. Keep the end of the
# guide fixed and advance the pickup by the delivered shaft angle.
func footing_arc() -> PackedVector2Array:
	var s = game.state
	var center: Vector2 = game.rim_center()
	var radius: float = game.rim_radius()+10
	var source: Vector2 = game.screen_point(game.island.districts.lines[2].origin)
	var side := PI if source.x>center.x else 0.0
	var span: float = s.hand_stop(2)/s.HAND_LIMIT*(s.LIFTS[1][1][2]-s.FINIAL_STOP)
	var left: float = s.hand_remaining(2)
	var path := PackedVector2Array()
	var panel := torque_panel().grow(10)
	for i in 49:
		var angle := side+span*0.5-left*(1.0-i/48.0)
		var p := center+Vector2(cos(angle),sin(angle)*game.view_sine)*radius
		# At close zoom the full sweep may no longer fit. Fall back
		# to the short direction arrow in that case.
		if not Rect2(15,120,1250,565).has_point(p) or panel.has_point(p): return PackedVector2Array()
		path.append(p)
	if target(path[0])!="rim": return PackedVector2Array()
	return path

# Keep the guide on the gripped tooth even if the clutch slips.
# A long stroke shows direction until the stop enters the next half turn.
func held_rim_guide():
	var center: Vector2 = game.rim_center()
	var radius: float = game.rim_radius()+(14 if game.region else 0)
	var start: float = game.rim_pickup+game.state.shafts[game.turning_rim-1]
	var left: float = game.state.hand_remaining(game.turning_rim,true)
	var span := minf(left,PI)
	var path := PackedVector2Array()
	for i in 49:
		path.append(center+Vector2.from_angle(start+span*i/48.)*Vector2(radius,radius*game.view_sine))
	if left>PI:
		arc_guide(path)
	else:
		draw_polyline(path,INK,7,true)
		draw_polyline(path,MINT,3,true)
		draw_circle(path[-1],10,INK,true,-1,true)
		draw_arc(path[-1],8,0,TAU,32,GOLD,3,true)
		draw_circle(path[0],6,INK,true,-1,true)
		draw_circle(path[0],4,MINT,true,-1,true)

# The first dock teaches the whole clockwise stroke. Anchor the far
# stop to the table and advance the grip by delivered shaft radians.
# During a drag the player can pick any other tooth as the origin.
func sunwheel_arc() -> PackedVector2Array:
	var s = game.state
	var arc := PackedVector2Array()
	var center: Vector2 = game.rim_center()
	var radius: float = game.rim_radius()+6
	var axes := Vector2(radius,radius*game.view_sine)
	var left: float = s.hand_remaining(1,true)
	var start: float = -PI/2+s.hand_stop(1)/2-left
	var held: bool = is_finite(game.rim_pickup) and (s.parked_rim(1) or not s.couplings[0])
	if held: start = game.rim_pickup+s.shafts[0]
	var safe := Rect2(17,121,1246,561)
	var panel := torque_panel().grow(15)
	var steps := maxi(8,ceili(left*16))
	for i in steps+1:
		var p := center+Vector2.from_angle(start+left*i/steps)*axes
		if not safe.has_point(p) or panel.has_point(p): return PackedVector2Array()
		arc.append(p)
	if not held and not is_same(target(arc[0]),"rim"): return PackedVector2Array()
	return arc

func sunwheel_guide(path: PackedVector2Array):
	var start := path[0]
	var stop := path[-1]
	var slipping: bool = game.dial_slip*game.rim_radius()>14
	var tint := CORAL if slipping else MINT
	draw_polyline(path,INK,6,true)
	draw_polyline(path,tint,2,true)
	if start.distance_to(stop)>46:
		# Demonstrate a comfortable speed below the governor. Once the
		# player picks up a tooth the shaft alone moves the guide.
		var fraction := .32
		var s = game.state
		if not game.turning_rim and s.parked_rim(1):
			var pace: float = s.rim_speed_limit(1)*.65
			var travel := fmod(game.island.time*pace,s.hand_remaining(1,true)+.8)
			fraction = minf(1.,travel/s.hand_remaining(1,true))
		var sample := fraction*(path.size()-1)
		var i := mini(floori(sample),path.size()-2)
		var p := path[i].lerp(path[i+1],sample-i)
		var axis := path[i].direction_to(path[i+1])
		var tip := p+axis*8
		if p.distance_to(start)>19 and p.distance_to(stop)>19:
			draw_colored_polygon(PackedVector2Array([tip,tip-axis.rotated(.47)*17,tip-axis.rotated(-.47)*17]),tint)
	draw_circle(stop,11,INK,true,-1,true)
	draw_arc(stop,8,0,TAU,32,GOLD,3,true)
	if start.distance_to(stop)>22:
		draw_circle(start,11,INK,true,-1,true)
		draw_arc(start,10,0,TAU,32,tint,2,true)
	draw_circle(start,5,tint,true,-1,true)

# The loose Orrery rim travels more than a revolution. Place a
# reachable grip on the actual pitch circle, clear of the clutch.
func orrery_arc() -> PackedVector2Array:
	var center: Vector2 = game.rim_center()
	var axes: Vector2 = Vector2(1.,game.view_sine)*game.rim_radius()
	var hub: Vector2 = game.screen_point(game.island.districts.lines[2].origin)
	var side := PI if hub.x>center.x else 0.
	var span := minf(1.45,game.state.hand_remaining(2,true))
	var panel_area := torque_panel().grow(14)
	for offset in [0.,.7,-.7,1.4,-1.4,PI]:
		var path := PackedVector2Array()
		for i in 25:
			var point: Vector2 = center+Vector2.from_angle(side+offset+span*(i/24.-.5))*axes
			if not Rect2(18,124,1244,560).has_point(point) or panel_area.has_point(point): break
			path.append(point)
		if path.size()==25 and is_same(target(path[0]),"rim") and not game.port_at(path[0]) and not game.hub_hit(path[0],0): return path
	return PackedVector2Array()

func rim_guide():
	if is_finite(game.rim_pickup) and not game.state.couplings[game.region-1]:
		held_rim_guide()
		return
	if game.state.open_orrery(game.region):
		var guide := orrery_arc()
		if not guide.is_empty():
			arc_guide(guide)
			ring(guide[0],13,MINT)
			return
	if game.state.footing_stage(game.region):
		var path := footing_arc()
		if not path.is_empty():
			arc_guide(path)
			draw_arc(path[-1],10,0,TAU,32,GOLD,2,true)
			return
	var center: Vector2 = game.rim_center()
	var radius: float = game.rim_radius()
	var arc := PackedVector2Array()
	var source: Vector2 = game.screen_point(game.island.districts.lines[game.region].origin)
	var side := PI if source.x>center.x+radius*0.5 else 0.0
	for i in 29:
		var angle := side-0.5+i*0.045
		arc.append(center+Vector2(cos(angle),sin(angle)*game.view_sine)*(radius+14))
	var tip := arc[-1]
	var tangent := (tip-arc[-2]).normalized()
	var crossbar := tangent.orthogonal()*8
	draw_polyline(arc,INK,7,true)
	draw_polyline(arc,MINT,3,true)
	var s = game.state
	var id: int = game.region+3
	var fraction: float = (s.progress(id)-s.hand_start(game.region))/s.HAND_LIMIT if s.assembling(id) else 0.0
	if s.footing_stage(game.region):
		fraction = inverse_lerp(s.FINIAL_STOP,s.LIFTS[1][1][2],s.progress(id))
	var angle := side-0.5+1.08*clampf(fraction,0,1)
	var marker := center+Vector2(cos(angle),sin(angle)*game.view_sine)*(radius+14)
	draw_circle(marker,6,INK,true,-1,true)
	draw_circle(marker,4,GOLD,true,-1,true)
	draw_colored_polygon(PackedVector2Array([tip+tangent*12,tip-tangent*6+crossbar,tip-tangent*6-crossbar]),MINT)

# Trace the outside of both pitch circles, keeping the contact point
# and enamel indices clear. Orthographic tilt foreshortens vertical radii.
func pair_outline(line, i: int) -> PackedVector2Array:
	var points := PackedVector2Array()
	for k in 2:
		var center: Vector2 = game.screen_point(line.wheels[i][k].position)
		var radius: float = (0.019*game.state.LOCAL[i][k]+0.04)*800/game.zoom
		var size := Vector2(radius,radius*game.view_sine)+Vector2(5,8)
		for j in 24:
			points.append(center+Vector2.from_angle(TAU*j/24)*size)
	return Geometry2D.convex_hull(points)

# Reserve the whole remaining stroke while placing the gear labels.
func fitting_path() -> PackedVector2Array:
	var path := PackedVector2Array()
	if game.region==1 and game.rim_ready() and game.rim_radius()>30 and not game.connected_drag:
		return sunwheel_arc()
	if game.state.first_roof_remaining(game.region)>1e-7: return first_roof_path()
	if game.region==1 and game.sail_ready():
		var remaining: float = game.state.sail_remaining()
		for i in 41: path.append(game.sail_mark(remaining*i/40.0))
	elif (game.region in [1,2] or game.state.tower_pull(game.region)) and game.gate_ready() and not game.gate_blocked():
		var start: float = game.state.progress(game.region+3)
		for i in 17: path.append(game.gate_mark(lerpf(start,game.gate_limit(),i/16.0)))
	elif game.region in [1,2,4,5] and game.dial_ready():
		var travel: float = game.state.dial_remaining(game.region)*game.state.dial_ratio(game.region)
		for i in 17: path.append(game.dial_mark(travel*i/16))
	return path

func crosses_stroke(rect: Rect2, path: PackedVector2Array) -> bool:
	var margin := rect.grow(18)
	if game.region==2 and game.gate_ready() and not game.gate_blocked():
		# Leave room for a pickup anywhere on the visible sphere.
		margin = rect.grow(maxf(24,game.globe_radius(game.state.progress(5))+10))
	for point in path:
		if margin.has_point(point): return true
	return false

func fitting_rect(tip: Vector2, axis: Vector2, outline: PackedVector2Array, stroke := fitting_path()) -> Rect2:
	var half := Vector2(71,36)
	var source: Vector2 = game.screen_point(game.island.districts.lines[game.region].origin)
	var side := axis.orthogonal()
	if side.dot(tip-source)<0: side = -side
	# On steep orbits the outer label can hit the footer while both
	# sides cover the tow stroke. Try diagonals clear of the same outline.
	var directions := [axis,side,-side]
	var focused: bool = game.region==3 and game.roof_focused and game.tide_view!=game.TideView.TOWERS
	if focused:
		directions.push_front(Vector2(0,signf(axis.y)))
	if game.region in [1,2,4,5]:
		for angle in [PI/6,-PI/6,PI/3,-PI/3]:
			directions.append(axis.rotated(angle))
	var fork: Vector2 = game.test_shift_end()
	var pin := Rect2()
	if game.region in [1,2] and game.state.projects[game.region-1]==2 and (game.early_pinion() or game.dial_ready()) and game.pinion_clear():
		# Copper can also turn the collar. Protect the full projected
		# wheel and its arrow regardless of the selected tooth.
		var radius: float = game.pinion_radius()
		var size := Vector2(radius+19,radius*game.view_sine+22)
		pin = Rect2(game.pinion_center()-size,2*size)
	for direction: Vector2 in directions:
		var reach := 0.0
		for p in outline: reach = maxf(reach,direction.dot(p-tip))
		var center := tip+direction*(reach+direction.abs().dot(half)+16)
		# The close-up leaves a column between the wheel and the hub.
		# Slide vertically placed labels clear of the right-hand towers.
		if focused and direction.x==0:
			center.x = maxf(center.x,game.rim_center().x+game.rim_radius()+8+half.x)
		var rect := Rect2(center-half,2*half)
		if focused and rect.grow(53).has_point(source): continue
		if game.region==2 and game.state.projects[1]==1 and rect.grow(31).has_point(source): continue
		if pin.has_area() and rect.intersects(pin): continue
		if fork.is_finite() and rect.grow(6).intersects(game.test_shift_zone(fork)): continue
		if crosses_stroke(rect,stroke): continue
		if torque_panel().intersects(rect): continue
		if Rect2(8,106,1264,597).encloses(rect): return rect
	return Rect2()

const PAIRS = ["Reduction","Overdrive"]

# Show enough digits to distinguish a narrow torque surplus from a
# stall. Near equilibrium a moving drum can turn below 0.05 RPM.
static func torque_format(a: float, b: float) -> String:
	if absf(a-b)<0.000001 or "%.1f"%a!="%.1f"%b: return "%.1f"
	return "%.2f" if "%.2f"%a!="%.2f"%b else "%.3f"

static func rpm_text(rpm: float) -> String:
	if rpm>0 and rpm<0.005: return "<0.01 rpm"
	return ("%.2f rpm" if rpm>0 and rpm<0.05 else "%.1f rpm") % rpm

func duration_text(seconds: float) -> String:
	if seconds<60: return "%.1f s" % seconds
	if seconds>=3600 and is_finite(seconds): return "%dh %02dm" % [floori(seconds/3600),floori(seconds/60)%60]
	return "%dm %02ds" % [floori(seconds/60),floori(seconds)%60]

# Pausing removes the load, so the motor can be running even when
# reconnecting the previous pair would immediately stall it again.
func resume_tip(s, stop: int) -> String:
	for shift in 2:
		var reduction := is_finite(lift_paths[shift][0].finish)
		var overdrive := is_finite(lift_paths[shift][1].finish)
		if not reduction and not overdrive: continue
		var pair := 0 if reduction else 1
		var gear := "Torque" if s.drive else "Speed"
		if shift:
			return "X for %s   •   Fit %s [%d] to resume" % [gear,PAIRS[pair],pair+1]
		if reduction!=overdrive:
			var fit := "Drag %s to the hub" % PAIRS[pair]
			var finish: float = lift_paths[0][pair].finish
			var gain: float = finish-lift_paths[1][pair].finish
			if gain>=maxf(2,finish*0.1):
				return "%s   •   X for %s saves %s" % [fit,gear,duration_text(gain)]
			return "%s   •   %s stalls" % [fit,PAIRS[1-pair]]
		return "Turn rim to %d%%   •   Drag a pair to the hub to resume" % stop if game.rim_ready() else "Drag either gear pair to the hub to resume"
	return "Both pairs stall   •   Release another load before refitting"

# Compare the same endpoint for every option, even when a quicker
# purchase means a slower lift. Suggest a single action where possible.
func plan_tip(s) -> String:
	var i: int = s.ordered_slot-1
	var now: float = lift_paths[0][i].finish
	var swap: float = lift_paths[0][1-i].finish
	var shift: float = lift_paths[1][i].finish
	var best := minf(swap,shift)
	var gear := "Torque" if s.drive else "Speed"
	if not is_finite(now) and not is_finite(best):
		if is_finite(lift_paths[1][1-i].finish): return "X + "+PAIRS[1-i]+" avoids stall"
		return "Reduce other loads"
	if not is_finite(now) or now-best>=1.0:
		var action: String = PAIRS[1-i]+" [%d]" % (2-i) if swap<=shift else "X for "+gear
		if not is_finite(now): return action+" avoids stall"
		return action+" · "+duration_text(now-best)+" sooner"
	if funding.x-funding.y>0.5:
		if not is_finite(shift): return gear+" funds sooner but stalls"
		if shift-now>=1.0: return gear+" delays finish "+duration_text(shift-now)
	if s.spring_burst: return "Burst engaged"
	return "Wind the hub clockwise" if s.accepts_wind() else "Spring full"

func rim_benefit(held: bool) -> String:
	if is_inf(rim_gain): return "Stall avoided" if held else "Avoid a stall"
	if rim_gain<0.1: return ""
	return duration_text(rim_gain)+" saved" if held else "Up to "+duration_text(rim_gain)+" sooner"

# progress() defaults to the completed structure when the next lift
# has no geometry yet. An unfunded plan starts with zero shaft travel.
func plan_milestone(s, region: int) -> String:
	if s.order!=region or not s.assembling(region+3): return ""
	var fraction: float = s.progress(region+3)
	if s.globe_stage(region) and fraction>=s.GLOBE_SEAT-1e-8:
		return "Globe seated   •   Lift again when funded   •   [0] Cancel"
	if s.dial_pinion_stage(region) and fraction>=s.CRADLE_STOP-1e-8:
		return "Cradle raised   •   Motor engages at 61,100 brass   •   [0] Cancel" if s.cradle_stage(region) else "Dial raised   •   Motor engages at 40,000 brass   •   [0] Cancel"
	if s.spire_stage(region) and fraction>=s.SPIRE_STOP-1e-8:
		return "Spires raised   •   Motor seats them at 86,500 brass   •   [0] Cancel"
	if region==4 and fraction>=s.tooling_stop(4)-1e-8:
		return "Rail seated   •   Motor starts when funded   •   [0] Cancel"
	if s.socket_drive(region) and fraction>=s.SOCKET_SEAT-1e-8:
		return "Center gear seated   •   Turn again when funded   •   [0] Cancel"
	if s.sail_shaft_stage(region) and fraction>=s.SAIL_SEAT-1e-7:
		return "Shaft seated   •   Watch for the blue sail tip after power starts"
	if region==1 and s.projects[0]==1 and fraction>=s.PIER_SEAT-1e-7:
		return "Crown seated   •   Pull again when funded   •   [0] Cancel"
	if region==3 and s.projects[2]==0 and fraction>=s.SECOND_GATE-1e-7:
		return "Two grates seated   •   Pull again when funded"
	if s.tower_pull(region) and fraction>=s.FIRST_TOWER-1e-7:
		return "First tower raised   •   Turn either crank again when funded"
	return ""

# A slow pair can make even a small hand stroke look spectacular.
# Surface a stall or a much faster finish before asking for that stroke.
func opening_tip(s, marked := false) -> String:
	if not game.turning_rim:
		if not is_finite(lift_paths[0][s.ordered_slot-1].finish):
			return plan_tip(s)+"   •   [0] Cancel"
		var faster := faster_path(s.ordered_slot,s.drive,true)
		if faster: return faster
	return rim_tip(s.prepared[s.order-1]>0,marked)

func rim_tip(held: bool, marked := false) -> String:
	var tip := "Drag teal clockwise to gold" if marked else "Turn rim clockwise to 25%"
	var benefit := rim_benefit(held)
	if benefit: tip += "   •   "+benefit
	return tip+"   •   [0] Cancel"

func time_difference(gain: float) -> String:
	if not is_finite(gain): return "Other pair stalls"
	return "Same time" if absf(gain)<0.05 else "%s %s" % [duration_text(absf(gain)),"faster" if gain>0 else "slower"]

func overlap_tip(paths: Array, i: int, overview := false) -> String:
	var path = paths[i]
	var effect = path.overlap
	var other = paths[1-i]
	var alternative: float = maxf(other.finish,other.overlap.together)
	var finish := maxf(effect.together,path.finish)
	if not is_finite(finish):
		var risk: String = effect.project+" would stall" if not is_finite(effect.together) else "New lift stalls at %d%%" % path.stop_percent
		var best := i if effect.torque_finish<=other.overlap.torque_finish else 1-i
		var torque: float = paths[best].overlap.torque_finish
		if torque+1.0<minf(effect.serial,alternative):
			if overview: return "%s   •   X for Torque → %s" % [risk,PAIRS[best]]
			return "%s   •   X Torque → %d %s   •   Both %s" % [risk,best+1,PAIRS[best],duration_text(torque)]
		if is_finite(alternative) and alternative<=effect.serial: return risk+"   •   Fit "+PAIRS[1-i]+" instead"
		if is_finite(effect.serial):
			if overview and game.queue_bridge(): return risk+"   •   Queue at the other hub"
			return risk+"   •   Wait for the first lift"
		return risk+"   •   Check torque"
	var delay: float = effect.together-effect.alone
	var first := "%s %s %s" % [effect.project,duration_text(absf(delay)),"later" if delay>0 else "sooner"]
	if absf(delay)<0.05: first = effect.project+" unchanged"
	var gain: float = effect.serial-finish
	var total := "Same total time"
	if finish-alternative>maxf(30,finish*0.25):
		var pair: String = PAIRS[1-i] if overview else "%s [%d]" % [PAIRS[1-i],2-i]
		total = "%s saves %s" % [pair,duration_text(finish-alternative)]
	elif not is_finite(gain): total = "Waiting would stall"
	elif absf(gain)>=0.05: total = "Both done %s %s" % [duration_text(absf(gain)),"sooner" if gain>0 else "later"]
	return first+"   •   "+total

# A faster lift can earn less brass. Compare absolute waits as well
# as the two local pairs so an X shift keeps the same point of reference.
func purchase_preview(forecast, other, prefix: String) -> String:
	var gain: float = other.ready-forecast.ready
	var delta := "same time" if absf(gain)<.05 else duration_text(absf(gain))+(" sooner" if gain>0 else " later")
	var detail := "%s   •   %s ready in %s · %s" % [prefix,forecast.followup,duration_text(forecast.ready),delta]
	if ThemeDB.fallback_font.get_string_size(detail,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x<=480:
		return detail
	return "%s   •   %s" % [prefix,purchase_cue(forecast.followup,gain)]

func tradeoff(slot: int) -> String:
	var a := slot-1
	var b := 1-a
	var forecast = lift_paths[0][a]
	if forecast.overlap: return overlap_tip(lift_paths[0],a)
	var other = lift_paths[0][b]
	var follow: bool = is_finite(forecast.ready) and is_finite(other.ready) and (forecast.ready>forecast.finish or other.ready>other.finish)
	if game.region and game.state.waiting_for_brass(game.region):
		if not is_finite(funding.x): return "Drive stalled   •   Release another load to fund"
		if (follow or game.region!=game.state.order) and is_finite(forecast.finish):
			var prefix := "Wait %s   •   Lift %s" % [duration_text(funding.x),duration_text(maxf(0,forecast.finish-funding.x))]
			return purchase_preview(forecast,other,prefix) if follow else prefix+"   •   "+time_difference(quote[b]-quote[a])
		var result := "finish in "+duration_text(forecast.finish) if is_finite(forecast.finish) else "stall at %d%%" % forecast.stop_percent
		return "Power in %s   •   %s" % [duration_text(funding.x),result]
	if not is_finite(forecast.finish): return "Stalls at %d%%   •   Compare the other gears" % forecast.stop_percent
	if not is_finite(other.finish): return "Enough torque   •   The other pair stalls"
	if follow:
		return purchase_preview(forecast,other,"Lift "+time_difference(other.finish-forecast.finish))
	if forecast.finish>forecast.seconds or other.finish>other.seconds:
		return "Lift %s   •   First stage %s" % [time_difference(other.finish-forecast.finish),time_difference(other.seconds-forecast.seconds)]
	var extra := roundf(common[a]-common[b])
	var duration := minf(quote.x,quote.y)
	var speed := time_difference(quote[b]-quote[a])
	var income := "same brass" if not extra else "%s %s brass" % [amount(absf(extra)),"more" if extra>0 else "less"]
	return "%s   •   %s in %.1f s" % [speed,income,duration]

var sails = preload("res://sail_finish.gd").new()

# A tap can straddle the chime. Use the remaining lift at release,
# with no retroactive travel on the spare pair.
func tap_after_cam(s, region: int) -> int:
	if not s.changing_load(region+3) or s.phase_index(region+3)!=1: return 0
	var active: int = s.couplings[region-1]
	if not active or s.jobs.size()!=1 or s.planned_job()>=0 or s.overloaded() or faster_route(active).y: return 0
	var finish: float = lift_paths[0][active-1].finish
	var other: float = lift_paths[0][2-active].finish
	return 3-active if is_finite(finish) and finish-other>=2. else 0

# Compare the scheduled shift with keeping the current pair.
func shift_cue(s, region: int) -> String:
	var id := region+3
	var active: int = s.couplings[region-1]
	if not active or not s.changing_load(id) or game.connected_drag or lift_paths[0].is_empty(): return ""
	var path = lift_paths[0][active-1]
	var other := 3-active
	var now: float = lift_paths[0][other-1].finish
	var when := "Now"
	var target := now
	if s.cam_slot(region):
		var percent := roundi(100*s.LIFTS[region-1][s.projects[region-1]][2])
		return "%s at %d%%   ·   C cancels" % [PAIRS[other-1],percent]
	if s.phase_index(id)==0:
		target = path.change_finish
		if target>=now: return ""
		var split: float = s.LIFTS[region-1][s.projects[region-1]][2]
		when = "At %d%%" % roundi(split*100)
	elif not is_finite(path.finish):
		return "" # Recovery guidance has priority on a stalled drum.
	var saving: float = path.finish-target
	if not is_finite(target) or saving<2: return ""
	var benefit := "avoids stall" if not is_finite(saving) else "saves "+duration_text(saving)
	var key := "C" if s.phase_index(id)==0 else str(other)
	return "%s   ·   %s [%s] %s" % [when,PAIRS[other-1],key,benefit]

# Compare the instant the next purchase is both unlocked and affordable.
# Don't repeat the lift saving if neither route has to wait for brass.
func purchase_gain(s, region: int) -> float:
	var active: int = s.couplings[region-1]
	if not active or lift_paths[0].is_empty(): return NAN
	var path = lift_paths[0][active-1]
	var other = lift_paths[0][2-active]
	var now: bool = s.phase_index(region+3)==1
	var ready: float = other.ready if now else path.change_ready
	var finish: float = other.finish if now else path.change_finish
	if not is_finite(path.ready) or not is_finite(ready): return NAN
	if path.ready==path.finish and ready==finish: return NAN
	# Once armed the simulated alternative is cancelling the shift.
	return ready-path.ready if s.cam_slot(region) else path.ready-ready

func purchase_cue(project: String, gain: float) -> String:
	if absf(gain)<0.05: return project+" ready at the same time"
	return "%s ready %s %s" % [project,duration_text(absf(gain)),"sooner" if gain>0 else "later"]

func significant(slot: int) -> bool:
	# A fast first cam can leave the loaded second cam crawling.
	var candidate: float = lift_paths[0][slot-1].finish
	var current: float = lift_paths[0][2-slot].finish
	return is_finite(candidate) and (not is_finite(current) or current-candidate>=maxf(2.0,current*0.1))

# Keep the caption stable through the short fork and shaft strokes.
func bridge_percent(s, id: int) -> int:
	var origin: float = game.island.districts.deploying[id]
	var travel: float = (s.output_angle-origin)*game.Districts.CAM_RATIO
	return clampi(floori(100*travel/game.Districts.DOCK_SEATED),0,99)

func bridge_title(s, id: int = game.region) -> String:
	return "Connecting "+s.REGIONS[id]+"   •   %d%%" % bridge_percent(s,id)

func first_pair(s) -> bool:
	return game.region==1 and s.projects[0]==0 and not s.jobs.has(4) and s.planned_job()<0

# Leave the teeth and the hub face clear. In a shallow view the two
# outlines can overlap, in which case there is no room for an arrow.
func first_pair_arrow(start: Vector2, outline: PackedVector2Array, end: Vector2, hub: PackedVector2Array):
	var segment := PackedVector2Array([start,end])
	var a := Geometry2D.intersect_polyline_with_polygon(segment,outline)
	var b := Geometry2D.intersect_polyline_with_polygon(segment,hub)
	if a.is_empty() or b.is_empty(): return
	var axis := start.direction_to(end)
	var tail: Vector2 = a[0][-1]+axis*4
	var tip: Vector2 = b[0][0]-axis*5
	if (tip-tail).dot(axis)<15: return
	var safe := Rect2(12,114,1256,579)
	if not safe.has_point(tail) or not safe.has_point(tip): return
	var head := PackedVector2Array([tip-axis*10+axis.orthogonal()*6,tip,tip-axis*10-axis.orthogonal()*6])
	for width in [7,3]:
		var color := INK if width==7 else MINT
		draw_line(tail,tip,color,width,true)
		draw_polyline(head,color,width,true)

# Call out a reversal at the wheels themselves. Leave the normal
# income comparison alone when there is no meaningful tradeoff.
func pair_reward(i: int, brass: float, seconds: float) -> String:
	var path = lift_paths[0][i]
	var other = lift_paths[0][1-i]
	if is_finite(path.ready) and is_finite(other.ready) and next_build(game.state,game.region):
		var lead: float = other.finish-path.finish
		var funding_lead: float = other.ready-path.ready
		if lead>.5 and funding_lead<-.5: return "Faster lift"
		if lead<-.5 and funding_lead>.5: return "Spires sooner" if first_pair(game.state) else "Funds next first"
	return lift_income(brass,seconds)

func lift_income(brass: float, seconds: float) -> String:
	var rate := brass/maxf(seconds,0.000001)
	var rate_text: String = amount(roundf(rate)) if rate>=100 else "%.1f" % rate
	return "Lift · %s brass/s" % rate_text

# Clip the guide against every gear face, even when a low camera angle
# projects one fork onto the other. Keep the actual drop target intact.
func guide_spans(start: Vector2, end: Vector2, faces: Array) -> Array:
	var spans := [PackedVector2Array([start,end])]
	for face in faces:
		var outside := []
		for span in spans:
			outside.append_array(Geometry2D.clip_polyline_with_polygon(span,face))
		spans = outside
	return spans

func test_shift_guide(s):
	var end: Vector2 = game.test_shift_end()
	if not end.is_finite(): return
	var active: bool = game.test_shift_drop(game.pointer)
	var side := -1 if s.drive else 1
	var color := MINT if active else GOLD
	var hub: Vector2 = game.screen_point(game.island.districts.lines[1].origin)
	var start := hub.move_toward(end,maxf(32,445/game.zoom))
	draw_line(start,end,INK,9,true)
	draw_line(start,end,color,3,true)
	draw_circle(end,game.FORK_GRIP,MINT if active else INK,true,-1,true)
	ring(end,game.FORK_GRIP,color)
	if not active:
		var knob := Geometry2D.get_closest_point_to_segment(game.pointer,start,end)
		draw_circle(knob,8,color,true,-1,true)
	label(end.x-22,end.y+5,"1:1" if s.drive else "2:1",14,INK if active else WHITE,false,44)
	var x := end.x+30 if side>0 else end.x-198
	var path = lift_paths[1][s.test_slot-1]
	var mode := "Torque" if s.drive else "Speed"
	var cap: float = path.start_torque if s.waiting_for_brass(1) else s.drum_capacity(1,s.test_slot,not s.drive)
	panel(x,end.y-29,168,58,INK,color,12)
	label(x,end.y-6,mode+"   •   %.1f N·m"%cap,15,color,false,168)
	label(x,end.y+17,s.PROJECTS[0][s.projects[0]]+" "+duration_text(path.finish),15,WHITE,false,168)

func fittings(s, times: Vector2, stroke: PackedVector2Array):
	var region: int = game.region
	var line = game.island.districts.lines[region]
	var source: Vector2 = game.screen_point(line.origin)
	var selected: int = s.ordered_slot if region==s.order else s.couplings[region-1]
	var route := running_route(s) if not game.connected_drag else Vector2i.ZERO
	var after := tap_after_cam(s,region) if not game.connected_drag and not route.y else 0
	var pulse: float = 2.0*sin(game.island.time*5.0)
	var hub := PackedVector2Array()
	for i in 49:
		var a := TAU*i/48
		hub.append(source+Vector2(cos(a),sin(a)*game.view_sine)*(350/game.zoom+pulse))
	draw_polyline(hub,INK,4,true)
	var teach := first_pair(s)
	draw_polyline(hub,MINT if teach else GOLD,3 if teach else 2,true)
	if game.sail_ready() and not game.connected_drag: sail_guide(stroke)
	if game.paddle_ready() and not game.connected_drag and not stroke.is_empty():
		if game.pulling_paddle or stroke[0].distance_to(stroke[-1])<28:
			if stroke[0].distance_to(stroke[-1])>3:
				draw_polyline(stroke,INK,6,true)
				draw_polyline(stroke,MINT,2,true)
			var contact := paddle_contact()
			if contact.is_finite() and contact.distance_to(stroke[0])>9 and contact.distance_to(stroke[-1])>16:
				draw_circle(contact,8,INK,true,-1,true)
				draw_colored_polygon(PackedVector2Array([contact+Vector2.UP*6,contact+Vector2.RIGHT*6,contact+Vector2.DOWN*6,contact+Vector2.LEFT*6]),CORAL)
			ring(stroke[-1],11,GOLD)
			ring(stroke[0],6,MINT)
		else: arc_guide(stroke)
	if game.rim_ready() and game.rim_radius()>30 and not game.connected_drag:
		if region==1 and not stroke.is_empty(): sunwheel_guide(stroke)
		else: rim_guide()
	if not game.connected_drag and s.accepts_wind() and (s.jobs.has(region+3) or (s.order==region and not game.rim_ready()) or game.on_key(mouse)):
		var center: Vector2 = game.screen_point(line.origin+Vector3.UP*line.GRIP_Y)
		var radius: float = .74*800/game.zoom+7
		if game.winding_hub:
			var angle: float = game.wheel_sample.angle()
			radius = clampf(game.wheel_sample.length(),.54*800/game.zoom,.68*800/game.zoom)
			var trail := PackedVector2Array()
			for i in 17:
				var point := center+Vector2.from_angle(angle+s.next_click_travel()*i/16.)*Vector2(1,game.view_sine)*radius
				if not Rect2(12,116,1256,580).has_point(point): break
				trail.append(point)
			if trail.size()==17:
				draw_polyline(trail,INK,5,true)
				draw_polyline(trail,GOLD,2,true)
				click_marker(trail[-1])
		else: clockwise_arrow(center,radius,-1.76)
	var outlines := [pair_outline(line,0),pair_outline(line,1),hub]
	var sequence: bool = game.cam_drop(game.pointer)
	var trace: bool = production.torque.lift.preview(game)
	var candidate: int = game.spare_pair if game.spare_pair else (game.pair_drop(game.pointer) if game.connected_drag else 0)
	if game.connected_drag:
		# The idle pressure plate follows the pull. Torque transfers on release.
		var start: Vector2 = game.start+game.pair_shift if game.releasing or game.spare_pair else source
		var end: Vector2 = game.pointer
		if game.orrery_handoff:
			start = game.start
			ring(start,12,GOLD)
		if production.torque.pull and end.y<108 and start.y>108:
			end = start.lerp(end,(start.y-108.)/(start.y-end.y))
		if game.releasing or game.spare_pair:
			var docked: bool = game.hub_drop(end) or game.test_shift_track(end)
			draw_circle(source,30,INK,false,6,true)
			draw_circle(source,30,MINT if docked else GOLD,false,3,true)
			if docked: end = source
		if start.distance_to(end)>4 and not (trace and production.torque.lift.via_hub):
			var detour: bool = game.compound_pick and region==2 and production.torque.lift.via_hub
			if detour:
				draw_circle(start,18,INK,false,6,true)
				draw_circle(start,18,MINT,false,2,true)
			var path := [start,source,end] if detour else [start,end]
			for leg in range(1,path.size()):
				if path[leg-1].distance_to(path[leg])<1.: continue
				for span in guide_spans(path[leg-1],path[leg],outlines):
					draw_line(span[0],span[-1],INK,6,true)
					draw_dashed_line(span[0],span[-1],GOLD if detour else MINT,3,7,true,true)
			ring(end,8,MINT)
			if game.spare_pair:
				draw_circle(end,16,INK,false,7,true)
				draw_circle(end,16,GOLD,false,4,true)
	var hub_card := Rect2()
	for i in 2:
		var tip: Vector2 = game.screen_point(line.ports[i])
		var linked: bool = region==1 and s.windmill_next and not game.connected_drag
		var tint := MINT if candidate==i+1 or (candidate==0 and selected==i+1) else GOLD
		var restart: bool = i==0 and not game.connected_drag and s.can_tap_reduction(region)
		var timed: bool = not restart and s.can_set_cam(region) and selected!=i+1 and not game.connected_drag
		var armed: bool = timed and s.cam_slot(region)==i+1
		var risk := false
		if timed:
			var path = lift_paths[0][selected-1]
			risk = not is_finite(path.finish if armed else path.change_finish)
		if risk: tint = CORAL
		elif armed: tint = MINT
		var stuck := not is_finite(times[i])
		var current: bool = s.jobs.has(region+3) and selected==i+1
		if stuck and not timed: tint = CORAL
		var suggested := i+1==route.y and route.y!=selected
		if restart or after==i+1 or (suggested and not stuck): tint = MINT
		if game.cam_project>=0 and game.spare_pair==2-i:
			tint = MINT if is_finite(lift_paths[0][game.spare_pair-1].change_finish) else CORAL
		if trace: tint = MINT if i+1==production.torque.lift.first_pair(s,region) else GOLD
		if linked: tint = MINT if i==0 else FAINT
		if game.compound_pick:
			var on_target: bool = game.compound_drop(game.pointer) if i else game.hub_drop(game.pointer)
			tint = MINT if on_target else GOLD
		var outline: PackedVector2Array = outlines[i]
		if teach and not game.connected_drag:
			first_pair_arrow(tip,outline,source,hub)
		elif not game.connected_drag and not selected:
			for span in guide_spans(source,game.screen_point(line.wheels[i][0].position),outlines):
				draw_dashed_line(span[0],span[-1],Color("ffdb8777"),2.0,7.0,true,true)
		draw_polyline(outline,INK,4,true)
		draw_polyline(outline,tint,3 if current and stuck else 2,true)
		if production.torque.pull.get("reduce",false) and game.pointer.y<180: continue
		var axis: Vector2 = (tip-game.screen_point(line.ports[1-i])).normalized()
		if game.orrery_handoff:
			var grip: Vector2 = game.orrery_target(i+1)
			if grip.is_finite() and grip.distance_to(game.pointer)>22:
				draw_circle(grip,10,INK,true,-1,true)
				ring(grip,10,MINT)
				draw_circle(grip,4,MINT,true,-1,true)
		if game.compound_pick and not i:
			# Attach the local shift to its actual drop point.
			axis = source.direction_to((tip+game.screen_point(line.ports[1]))*.5)*-1
			tip = source
			outline = hub
		var rect := fitting_rect(tip,axis,outline,stroke)
		if not rect.has_area(): continue
		if game.compound_pick:
			if not i:
				var blocked := false
				for shape in outlines:
					for point in shape:
						if rect.grow(6).has_point(point): blocked = true
				if blocked: continue
				hub_card = rect
			elif hub_card.has_area() and rect.intersects(hub_card.grow(6)): continue
		var x := rect.position.x
		var y := rect.position.y
		var endpoint := rect.get_center()
		var edge := Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([tip,endpoint]),outline)
		if not edge.is_empty(): draw_line(edge[0][-1],endpoint,tint,1.5,true)
		var hit = "restart" if restart else null
		var payment: bool = selected==i+1 and not game.connected_drag and payment_offer(s,region)
		var punch := stamp_target(s)
		if punch and not current: hit = punch
		if payment: hit = "payment_pair"
		var recovery := suggested and i==0 and not rescue_shift(s,region).is_empty()
		if recovery: hit = "gear_rescue"
		elif i==1 and sails.offer(self): hit = "sail_shift"
		elif after==i+1 or (timed and not suggested): hit = "cam"+str(i+1)
		panel(x,y,142,72,Color("402433") if stuck and current and not trace and not game.compound_pick else INK,tint,12,hit)
		var title: String = ["1   Reduction","2   Overdrive"][i]
		if game.compound_pick: title = "Overdrive" if i else "Drop on hub"
		if armed: title = PAIRS[i]+"   ✓"
		label(x,y+21,title,14,tint,false,142)
		if game.compound_pick:
			var both := i==1
			var twin = production.torque.lift.recovery_twin(game) if both else null
			var eta := duration_text(twin.finish if twin else lift_paths[i][0].finish)
			label(x,y+41,"Torque + Twin" if twin else "Torque + Reduction" if both else "Reduction",14,WHITE,false,142)
			label(x,y+60,eta+"  ·  %.1f N·m"%s.drum_capacity(region,1,not both),13,MINT,false,142)
			continue
		# The free-spin panel already compares both completion times.
		# Show what the shaft earns between payment and the last turn.
		if teach and s.test_slot and is_finite(lift_paths[0][i].finish):
			var earned: float = lift_paths[0][i].minted
			label(x,y+41,"+%s brass"%balance(earned),15,WHITE,false,142)
			label(x,y+60,"During lift",14,tint,false,142)
			continue
		if punch:
			var capacity: float = s.drum_capacity(1,i+1)
			var effect := "Pause stamp" if i==0 else "Resume stamp"
			if current: effect = "Stamp paused" if i==0 else "Stamp running"
			else: effect = "Tap • "+effect
			var path = lift_paths[0][i]
			var time := duration_text(path.finish) if is_finite(path.finish) else "Stall"
			label(x,y+41,"%.1f N·m  ·  "%capacity+time,13,WHITE if is_finite(path.finish) else CORAL,false,142)
			label(x,y+60,effect,13,GOLD if not current else MINT,false,142)
			continue
		if linked:
			var result := "Finish "+duration_text(mill_finish) if is_finite(mill_finish) else "Stall"
			label(x,y+41,"Queued" if i==0 else "Skip queue",14,tint,false,142)
			label(x,y+60,result if i==0 else "Drag to hub",14,WHITE,false,142)
			continue
		if trace:
			var stage := 0 if i+1==production.torque.lift.first_pair(s,region) else 1
			var load: String = s.LIFTS[region-1][s.projects[region-1]][4+stage]
			label(x,y+41,("Then  ·  " if stage else "Start  ·  ")+load,14,WHITE,false,142)
			label(x,y+60,duration_text(production.torque.lift.stage_seconds(stage)),14,tint,false,142)
			continue
		if sequence:
			var second: bool = game.spare_pair!=i+1
			var path = lift_paths[0][game.spare_pair-1]
			var seconds: float = path.change_finish-path.seconds if second else path.seconds
			var load: String = s.LIFTS[4][game.cam_project][5 if second else 4]
			label(x,y+41,("Then  ·  " if second else "Start  ·  ")+load,14,WHITE,false,142)
			label(x,y+60,duration_text(seconds) if is_finite(seconds) else "Stall",14,tint,false,142)
			continue
		if s.test_slot==i+1 and game.test_shift_drop(game.pointer):
			label(x,y+41,"With Torque" if s.drive else "With Speed",14,MINT,false,142)
			label(x,y+60,"Finish "+duration_text(lift_paths[1][i].finish),14,WHITE,false,142)
			continue
		if is_same(hit,"sail_shift"):
			label(x,y+41,"Shift to Torque",14,WHITE,false,142)
			label(x,y+60,("Release • " if sails.holding(game) else "Tap • ")+duration_text(lift_paths[1][1].finish),14,MINT,false,142)
			continue
		if after==i+1:
			var gain: float = lift_paths[0][selected-1].finish-lift_paths[0][i].finish
			label(x,y+41,"Saves "+duration_text(gain),14,WHITE,false,142)
			label(x,y+60,"Tap to shift",14,MINT,false,142)
			continue
		if suggested:
			var finish := duration_text(lift_paths[route.x][i].finish)
			if recovery:
				label(x,y+41,"Finish in "+finish,14,WHITE,false,142)
				label(x,y+60,"Tap for Torque" if route.x else "Tap to shift",14,MINT,false,142)
				continue
			if production.torque.lift.dome_offer(self):
				label(x,y+41,"Drag onto",14,WHITE,false,142)
				label(x,y+60,PAIRS[selected-1],14,MINT,false,142)
				continue
			label(x,y+41,("With X · " if route.x else "Finish · ")+finish,14,WHITE,false,142)
			label(x,y+60,"Shift X first" if stuck else "Drag to hub",14,tint,false,142)
			continue
		if current and i==0 and roller_lesson(s,region):
			label(x,y+41,"Finish in "+duration_text(lift_paths[0][0].finish),14,WHITE,false,142)
			label(x,y+60,"Until "+s.LIFTS[region-1][s.projects[region-1]][5] if s.cam_slot(region) else "Stay in gear",14,MINT,false,142)
			continue
		if current and i==1 and torque_lesson(s,region):
			var need: float = s.lift_weight(region+3)
			var capacity: float = s.drum_capacity(region,2)
			var fmt := torque_format(capacity,need)
			label(x,y+41,fmt%capacity+" N·m",14,WHITE,false,142)
			label(x,y+60,"Needs "+fmt%need+" N·m",14,CORAL,false,142)
			continue
		if restart:
			var capacity: float = s.drum_capacity(region,1)
			var need: float = s.lift_weight(region+3)
			label(x,y+41,torque_format(capacity,need)%capacity+" N·m",14,WHITE,false,142)
			label(x,y+60,"Tap to restart",14,MINT,false,142)
			continue
		if s.waiting_for_brass(region):
			var path = lift_paths[0][i]
			var result := "Finish  "+duration_text(path.finish) if is_finite(path.finish) else "Stall at %d%%" % path.stop_percent
			if not is_finite(funding.x): result = "Funding stalled"
			label(x,y+41,result,14,CORAL if stuck else WHITE,false,142)
			var note := "Planned" if selected==i+1 else "Swap pair"
			if payment: note = "Tap to disarm" if s.payment_shift else "Tap for Speed"
			if region!=s.order:
				if not is_finite(funding.x): note = "Reduce load"
				elif stuck: note = "Check torque"
				elif i==1 and region==1 and production.rollers.can_cross(game): note = "Drag wheel to wheel"
				else: note = pair_reward(i,path.minted,path.seconds)
			label(x,y+60,note,13,tint,false,142)
			continue
		var engaged: bool = s.jobs.has(region+3) and selected!=0
		var action := ("Stay" if selected==i+1 else "Shift") if engaged else "Fit"
		if s.jobs.has(region+3) and not selected and not s.jobs[region+3].has("return_slot"): action = "Resume"
		if teach: action = "Lift"
		if s.jobs.get(region+3,{}).get("return_slot",0)==i+1: action = "Resume"
		var spec: Array = s.LIFTS[region-1][s.projects[region-1]]
		if spec.size()>2 and not s.phase_index(region+3):
			action = spec[4]
		if timed:
			var percent := roundi(100*spec[2])
			var prompt := "Tap to shift at %d%%" % percent
			var now := "Would stall"
			if not armed and not risk:
				now = "Finish in "+duration_text(lift_paths[0][selected-1].change_finish)
			if armed:
				prompt = "Tap to cancel"
				var until: float = lift_paths[0][selected-1].seconds
				now = "Timed shift stalls" if risk else "Shift in "+duration_text(maxf(.1,until))
				if not risk:
					var fraction: float = clampf(s.progress(region+3)/spec[2],0,1)
					draw_rect(Rect2(x+12,y+65,118,3),EDGE)
					draw_rect(Rect2(x+12,y+65,118*fraction,3),MINT)
			label(x,y+41,now,14,CORAL if risk else WHITE,false,142)
			label(x,y+60,prompt,14,MINT if armed else (CORAL if risk else GOLD),false,142)
			continue
		if stuck:
			var status := "Stall at %d%%" % lift_paths[0][i].stop_percent
			if current and s.overloaded(): status = "Stalled" if s.speed==0 else "Slowing"
			label(x,y+41,status,14,CORAL,false,142)
			var alternate := "Reduce load"
			if s.drive and is_finite(lift_paths[1][i].seconds):
				var shifted = lift_paths[1][i]
				alternate = "Torque [X]  "+duration_text(shifted.finish) if is_finite(shifted.finish) else "X stalls at %d%%" % shifted.stop_percent
			label(x,y+60,alternate,13,WHITE,false,142)
			continue
		label(x,y+41,"%s  ·  %s" % [action,duration_text(times[i])],14,WHITE,false,142)
		if next_stall[i]:
			var warning := "Shift stalls" if current and s.cam_slot(region) else str(spec[5])+" stalls"
			label(x,y+60,warning,14,GOLD,false,142)
			continue
		if s.overloaded() and engaged:
			label(x,y+60,"%.1f N·m available" % s.drum_capacity(region,i+1),13,MINT,false,142)
			continue
		if current and i==1 and s.roller_engaged(region) and s.roller_stage(region) and not game.connected_drag:
			var stamped: float = s.jobs[region+3].get("stamped",0.)
			label(x,y+60,"Stamped +%s"%amount(stamped),14,GOLD,false,142)
		elif i==1 and region==1 and production.rollers.can_cross(game) and not game.connected_drag:
			label(x,y+60,"Drag wheel to wheel",13,GOLD,false,142)
		else:
			label(x,y+60,pair_reward(i,minted[i],times[i]) if not engaged else lift_income(minted[i],times[i]),14,GOLD,false,142)

	if s.test_slot: test_shift_guide(s)
	if s.overloaded() and not game.connected_drag and not game.turning_rim and not game.winding_hub:
		var plan = s.recovery(region)
		if plan.region==region and not plan.main:
			recovery_guide(line,selected if plan.release else 1)
	elif route.y and route.y!=selected and not rescue_shift(s,region) and not production.torque.lift.dome_offer(self):
		recovery_guide(line,route.y)
	if s.order==region and s.socket_drive(region) and not game.connected_drag: roof_stock(s,region)
	if s.first_roof_remaining(region)>1e-7 and not game.connected_drag:
		if not stroke.is_empty():
			draw_turn(stroke,CORAL if game.dial_slip>.3 else MINT)
			ring(stroke[-1],7,GOLD)
	elif game.early_pinion() and not game.connected_drag and game.pinion_clear():
		pinion_guide(s)
	elif game.dial_ready() and not game.connected_drag and not game.crank_blocked(): dial_guide()
	if game.gate_ready() and not game.connected_drag and not game.gate_blocked():
		var end: Vector2 = game.gate_mark(game.gate_limit())
		if game.axle_mode():
			for side in [-1,1]:
				if not game.axle_clear(side): continue
				var tip: Vector2 = game.gate_mark(s.progress(6),side)
				var stop: Vector2 = game.gate_mark(game.gate_limit(),side)
				stroke_guide(tip,stop)
				if stop==end and tip.distance_to(end)<28: break
		else:
			var grip: Vector2 = game.gate_mark(s.progress(game.region+3))
			if game.region==2: globe_guide(grip,end)
			else: stroke_guide(grip,end)
			# The crown is still gaining color. Keep its pickup visible
			# against the pale sunburst until the lift reaches its stop.
			if game.region==1 and game.gate_start<0:
				draw_circle(grip,8,INK,true,-1,true)
				draw_circle(grip,6,Color("51c9ff"),true,-1,true)

func globe_guide(center: Vector2,stop: Vector2):
	var radius := maxf(13,game.globe_radius(game.state.progress(5))+3)
	# Broken arcs distinguish the pickup from the three solid tracks.
	for i in 4:
		var angle := i*PI/2
		for width in [5,2]:
			draw_arc(center,radius,angle+0.28,angle+PI/2-0.28,24,INK if width==5 else MINT,width,true)
	var offset: Vector2 = game.globe_offset()
	var point := center+offset
	var goal := stop+offset
	var left := point.distance_to(goal)
	if game.gate_start>=0:
		draw_circle(point,4,INK,true,-1,true)
		draw_circle(point,2,MINT,true,-1,true)
	if left>18:
		var stem := point+Vector2.UP*8
		draw_dashed_line(stem,goal+Vector2.DOWN*7,INK,4,5,true,true)
		draw_dashed_line(stem,goal+Vector2.DOWN*7,MINT,2,5,true,true)
	draw_circle(goal,6,INK,false,5,true)
	draw_circle(goal,6,GOLD,false,2,true)

func stroke_guide(start: Vector2,end: Vector2):
	var axis := start.direction_to(end)
	# The crown has a shorter projected stroke. Leave space between
	# the two outlines without moving the targets off the mechanism.
	var radius := 10 if game.region==1 else 14
	draw_circle(start,radius,INK,false,5,true)
	draw_circle(start,radius,MINT,false,2,true)
	if start.distance_to(end)>(20 if game.region==1 else 28):
		draw_dashed_line(start+axis*(radius+1),end,INK,5,6,true,true)
		draw_dashed_line(start+axis*(radius+1),end,MINT,2,6,true,true)
		draw_circle(end,7,INK,true,-1,true)
		draw_circle(end,6,GOLD,false,2.5,true)
	else:
		# At shallow pitch the target can sit inside the grip.
		var tip := start+axis*25
		for side in [-1,1]:
			var wing: Vector2 = tip-axis*6+axis.orthogonal()*side*5
			draw_line(tip,wing,INK,5,true)
			draw_line(tip,wing,GOLD,2,true)

# Only suggest a shift if it more than doubles output shaft speed.
func near_stall(s) -> bool:
	if not s.drive or s.jobs.is_empty() or s.gravity()<=0: return false
	var fast: float = s.steady_speed(true)*s.ratio(true)
	return fast>0 and fast<0.1 and s.steady_speed(false)>fast*2

# The arrow joins two real drag targets. A release starts at the active
# pair. A downshift starts at the spare reduction pair.
func recovery_guide(line, slot: int):
	var start: Vector2 = game.screen_point(line.ports[slot-1])
	var hub: Vector2 = game.screen_point(line.origin)
	var view := Rect2(18,121,1244,564)
	if not view.has_point(start) or not view.has_point(hub): return
	if game.port_at(start)!=slot or game.on_key(start): return
	var axis := start.direction_to(hub)
	var length := start.distance_to(hub)
	if length<72: return
	var tip := hub-axis*minf(0.38*length,375/game.zoom+5)
	var tail := start+axis*14
	var head := PackedVector2Array([tip-axis*12+axis.orthogonal()*7,tip,tip-axis*12-axis.orthogonal()*7])
	for width in [7,3]:
		var color := INK if width==7 else MINT
		draw_circle(start,11,color,false,width,true)
		draw_line(tail,tip,color,width,true)
		draw_polyline(head,color,width,true)

# Use the torque remaining after every other engaged drum. A forecast
# can include a later stall, so keep the claim specific to breakaway.
func load_preview(s, region: int, option: int) -> String:
	var need: float = s.lift_weight(region+3)
	var capacity: float = s.drum_capacity(region,option)
	var effect := "Restarts" if capacity>need else "Overloaded"
	var fmt := torque_format(capacity,need)
	return "%s   •   %s N·m available   •   %s required" % [effect,fmt%capacity,fmt%need]

func winding_hint(s) -> String:
	if s.spring_burst: return "Burst engaged   •   Refill after discharge"
	if not s.accepts_wind(): return "Spring full"
	var degrees := click_degrees(s)
	var progress := mini(99,roundi(100*s.stroke/s.CLICK))
	var charge := minf(s.winding_charge(),s.CAPACITY-s.reserve)
	var detail := "Take up slack" if s.crank_slack>0.0001 else "Click %d%% complete" % progress
	return "%s   •   %d° clockwise for +%.2f rev" % [detail,degrees,charge*s.charge_angle()/TAU]

func click_degrees(s) -> int:
	return maxi(1,ceili(rad_to_deg(s.next_click_travel())-0.001))

# Approach from the side to avoid pointing at the tower above the selector.
func recovery_arrow(spare: Vector2):
	var center := selector_center()
	var control := Vector2(lerpf(spare.x,center.x,.24),center.y)
	var tip := center.move_toward(control,selector_radius()*.7)
	if control.distance_to(tip)<20:
		control = spare.lerp(center,.5)
		tip = center.move_toward(control,selector_radius()*.55)
	var tail := spare.move_toward(control,13)
	var curve := PackedVector2Array()
	for i in 37:
		var t := i/36.
		curve.append(tail.lerp(control,t).lerp(control.lerp(tip,t),t))
	draw_polyline(curve,INK,6,true)
	for i in range(0,36,2): draw_line(curve[i],curve[i+1],MINT,3,true)
	var dir := control.direction_to(tip)
	var edge := dir.orthogonal()*6
	var head := PackedVector2Array([tip-dir*10+edge,tip,tip-dir*10-edge])
	draw_polyline(head,INK,7,true)
	draw_polyline(head,MINT,3,true)
	draw_circle(spare,8,INK)
	draw_circle(spare,5,MINT)

func recovery_origin(id: int) -> Vector2:
	if not selector_visible() or not reduction_visible(id): return Vector2.INF
	var line = game.island.districts.lines[id]
	var spare: Vector2 = game.screen_point(line.wheels[0][0].global_position)
	var center := selector_center()
	if spare.distance_to(center)<selector_radius()+65 or bridge_part(center,id)>=0: return Vector2.INF
	if not is_same(target(spare),"visit"+str(id)) or bridge_part(spare,id)!=1: return Vector2.INF
	if game.state.drum_capacity(id,1,false)<=game.state.lift_weight(id+3): return Vector2.INF
	return spare

func reduction_visible(id: int) -> bool:
	if game.inspecting or game.ledger: return false
	var line = game.island.districts.lines[id]
	var hub: Vector2 = game.screen_point(line.origin+Vector3.UP*line.GRIP_Y)
	if not is_same(target(hub),"visit"+str(id)): return false
	for point in pair_outline(line,0):
		if not Rect2(0,105,1280,598).has_point(point): return false
	return true

func arrival_hint(s,site: int) -> String:
	if not s.jobs.has(site+3) or not s.jobs[site+3].has("flight"): return ""
	var need: float = s.peak_weight(site+3)*.5
	return "Counterweight in %.1f s   •   Peak load drops to %.2f N·m"%[s.jobs[site+3].flight,need]

func stall_warning(s, region: int) -> Array:
	var plan = s.recovery(region)
	var target: int = plan.region
	var status := "Stalled" if s.speed==0 else "Overloaded"
	var need: float = s.lift_weight(target+3)
	var available: float = s.drum_capacity(target,s.couplings[target-1])
	var fmt := torque_format(available,need)
	var title := "%s   •   %s drum   •   %s of %s N·m" % [status,s.REGIONS[target],fmt%available,fmt%need]
	var incoming := arrival_hint(s,target)
	if incoming: return [title,incoming]
	if not region and s.shared_restart():
		var after: float = s.drum_capacity(target,s.couplings[target-1],false)
		var control := "Tap the center gear or press X" if not game.inspecting and selector_visible() else "Press X for Torque"
		return [title,control+"   •   "+(torque_format(after,need)%after)+" N·m restarts both"]
	if target==region and region==game.region and s.can_tap_reduction(region):
		var after: float = s.drum_capacity(region,1)
		return [title,"Tap Reduction or press 1   •   %s → %s N·m" % [fmt%available,torque_format(after,need)%after]]
	var action := "Drag Reduction to the hub  [1]"
	if not region and game.map_reduction(target):
		var hint := "Drag the coral hub to Reduction" if reduction_visible(target) else "R to find the stalled hub"
		return [title,hint+("   •   X for Torque" if plan.main else "")]
	if plan.main:
		if plan.restart:
			var after: float = s.drum_capacity(target,s.couplings[target-1],false)
			return [title,"Press X for Torque to restart   •   %s → %s N·m" % [fmt%available,torque_format(after,need)%after]]
		action = "Press X for Torque"
	elif target!=region:
		return [title,"Visit "+s.REGIONS[target]+(" to open the clutch" if plan.release else " to fit Reduction [1]")]
	elif plan.release:
		action = "Drag the active pair to the hub  [0]"
	return [title,action+(" to restart" if plan.restart else "   •   First step")]

# Compare static loads at the same drum. Running load also includes
# drag, so it cannot be compared to the breakaway threshold.
# At the windmill the second press can leave a level-two motor
# driving the first heavy cam. Quote the same drum as the table.
func mill_option(s, region: int) -> bool:
	return region==1 and s.can_link_mill()

func mill_drop(p: Vector2) -> bool:
	return game.region==1 and game.connected_drag==1 and game.spare_pair==1 and not game.releasing \
		and hits.has("mill_detour") and hits.mill_detour.has_point(p) and p.distance_to(game.start)>16 and game.state.can_link_mill()

func queued_rim_percent(s) -> int:
	return floori(100*s.HAND_LIMIT*s.prepared[0]/s.hand_stop(1)+.00001)

func mill_queue(s):
	var paid: bool = s.jobs.has(0)
	var fraction: float = s.progress(0) if paid else clampf(s.brass/s.cost(0),0.,1.)
	var progress := "Building   %d%%"%floori(fraction*100) if paid else "%d / %d brass"%[floori(s.brass),s.cost(0)]
	panel(23,107,301,191,INK,MINT,16)
	label(40,135,"Gearmill 3",18,GOLD,true)
	label(157,135,progress,15,WHITE,false,158)
	draw_rect(Rect2(40,148,266,5),EDGE)
	draw_rect(Rect2(40,148,266*fraction,5),MINT)
	var shaft: float = (s.stall_torque()+s.MILL_TORQUE)/s.ratio(s.drive)
	label(23,177,mill_drum_tip(s),14,MINT,false,301)
	label(23,201,"%.1f shaft × %.1f reduction = %.1f N·m"%[shaft,1./s.gearing(1),shaft/s.gearing(1)],14,FAINT,false,301)
	label(23,225,"Next   •   Windmill   •   %d brass"%s.project_price(1),15,WHITE,false,301)
	panel(42,241,263,41,PANEL,EDGE,10,"cancel_mill")
	label(42,267,"Cancel Windmill  [0]" if paid else "Cancel both  [0]",16,GOLD,false,263)

func mill_drum_tip(s) -> String:
	# Show the lasting gain even while the spring is discharging.
	var before: float = s.base_shaft_capacity()/s.gearing(1)
	var after: float = before+s.MILL_TORQUE/s.ratio(s.drive)/s.gearing(1)
	return "Drum %.1f → %.1f N·m without spring"%[before,after]

func payment_offer(s, region: int) -> bool:
	return region>0 and s.order==region and (s.payment_shift or (not s.drive and s.jobs.is_empty() and payment_gain>=1.0))

func stamp_running(s,region: int) -> bool:
	return region==1 and s.sun_die and s.jobs.size()==1 and s.jobs.has(4) and s.can_stamp() and s.couplings[0]!=0 and s.planned_job()<0

func stamp_target(s) -> String:
	if not stamp_running(s,game.region) or game.connected_drag or game.turning_rim or game.winding: return ""
	return stamp_setting(s,3-s.couplings[0],false)+"_tag"

func stamp_setting(s,pair: int,shift: bool) -> String:
	return "punch_%d_%d_%d_%d_%d"%[s.projects[0],s.couplings[0],int(s.drive),pair,int(shift)]

# A simple drum leaves room to compare when the next project can
# start. Keep the table compact when both pairs already cover its price.
func next_build(s, region: int) -> String:
	if not region: return ""
	var step: int = s.projects[region-1]
	if step+1>=s.PROJECTS[region-1].size() or s.LIFTS[region-1][step].size()>2: return ""
	if quote_key.is_empty() or quote_key[0]!=region: return ""
	var name: String = s.PROJECTS[region-1][step+1]
	for row in lift_paths:
		for path in row:
			if path.followup==name and is_finite(path.ready) and path.ready>path.finish+.05: return name
	return ""

# Show one change at a time on a solo lift. Keep the full comparison
# for shared loads, armed shifts, drag previews and the torque menu.
func torque_lesson(s,site: int) -> bool:
	if not site or (game.connected_drag and not game.holding_drum()) or game.turning_rim or game.winding or production.torque.opened: return false
	if s.jobs.size()!=1 or not s.jobs.has(site+3) or s.cam_slot(site) or s.windmill_next or s.test_slot: return false
	if production.rollers.sling_ready(game) or s.LIFTS[site-1][s.projects[site-1]].size()<=2: return false
	if quote_key.is_empty() or quote_key[0]!=site or s.other_shaft_load(site)>1e-7: return false
	var now: float = lift_paths[0][0].finish
	if s.can_tap_reduction(site): return is_finite(now)
	# Once the local repair is working, show the main downshift only
	# when the forecast confirms a substantial improvement under load.
	return s.drive and s.couplings[site-1]==1 and is_finite(now) and production.torque.slow(s) \
		and lift_paths[1][0].finish<now*.8 and now-lift_paths[1][0].finish>=3.

# Only advertise the main clutch when the player can reach the
# spindle inside the winding ring and the loaded drive gains time.
func torque_hub(s,site: int) -> Vector2:
	if not site or not s.drive or s.couplings[site-1]!=1 or not torque_lesson(s,site): return Vector2.INF
	if game.inspecting or game.ledger or game.bridge_connecting() or game.panning: return Vector2.INF
	var line = game.island.districts.lines[site]
	var center: Vector2 = game.screen_point(line.origin+Vector3.UP*line.GRIP_Y)
	if not Rect2(24,128,1232,554).has_point(center) or torque_panel().grow(19).has_point(center): return Vector2.INF
	if not is_same(target(center),"hub") or not production.torque.lift.press_target(game,center).is_empty(): return Vector2.INF
	return center

func drum_equation(s,site: int) -> String:
	var slot: int = s.couplings[site-1]
	var teeth: Vector2i = s.LOCAL[slot-1]
	var output: float = s.drum_capacity(site,slot)
	var input: float = output*s.gearing(slot)
	var source := "Shaft" if is_equal_approx(input,s.shaft_capacity(s.drive)) else "Input"
	return "%s %.1f × %d/%d ≈ %.1f N·m drum"%[source,input,teeth.y,teeth.x,output]

func draw_torque_lesson(s,site: int,stage: String):
	var restart: bool = s.couplings[site-1]==2
	var required: float = s.lift_weight(site+3)
	var now: float = s.drum_capacity(site,s.couplings[site-1])
	var reduced: float = s.drum_capacity(site,1,s.drive if restart else false)
	var fmt := torque_format(now,required)
	panel(23,107,301,244,INK,EDGE,16)
	label(41,136,stage,18,WHITE)
	var tint := CORAL if restart else GOLD
	label(174,136,"Drum stalled" if restart else "Slow lift",15,tint,false,141)
	label(41,162,drum_equation(s,site),14,FAINT)
	label(41,186,"Needs "+fmt%required+" N·m to turn",16,WHITE)
	var scale := 258./reduced
	for i in 2:
		var y := 211+i*45
		var color := MINT if i else tint
		var value := reduced if i else now
		var mode := "Reduction" if i else "Overdrive now"
		if not restart: mode = "Torque" if i else "Speed now"
		label(41,y,mode,15,color)
		label(209,y,torque_format(value,required)%value+" N·m",15,WHITE,false,100)
		draw_rect(Rect2(42,y+8,258,7),EDGE)
		draw_rect(Rect2(42,y+8,value*scale,7),color)
		draw_rect(Rect2(41+required*scale,y+4,2,15),WHITE)
	if restart:
		var single: float = lift_paths[0][0].finish
		var both: float = lift_paths[1][0].finish
		if s.drive and both+.25<single:
			label(41,301,"Tap Reduction [1]",15,WHITE)
			label(207,301,duration_text(single),15,WHITE,false,100)
			label(41,330,"Then Torque [X]",15,MINT)
			label(207,330,duration_text(both),16,MINT,false,100)
		else:
			var teeth: Vector2i = s.Train.LOCAL[0]
			label(23,301,"%d teeth driving %d gives more torque"%[teeth.x,teeth.y],14,FAINT,false,301)
			label(23,330,"Reduction [1]   •   Finish in "+duration_text(single),16,MINT,false,301)
	else:
		var current := duration_text(lift_paths[0][0].finish)
		var faster := duration_text(lift_paths[1][0].finish)
		label(23,301,"Finish time   "+current+"   →   "+faster,15,WHITE,false,301)
		var hub := torque_hub(s,site)
		var tip := "Press X to double drum torque"
		if hub.is_finite():
			var color := GOLD if game.holding_drum() or mouse.distance_to(hub)<=18 else MINT
			draw_circle(hub,16,INK,true,-1,true)
			draw_circle(hub,16,color,false,2,true)
			label(hub.x-16,hub.y+5,"×2",16,color,true,32)
			tip = "Release for Torque" if game.holding_drum() else "Tap hub once for Torque   [X]"
		label(23,330,tip,16,MINT,false,301)

# On a running roller lift, compare the two things the player can do
# with the spare. The change fork means cancellation once the cam is set.
func roller_lesson(s,site: int) -> bool:
	if site!=1 or game.connected_drag or game.turning_rim or game.winding or production.torque.opened: return false
	if s.drive or s.couplings[site-1]!=1 or s.jobs.size()!=1 or s.planned_job()>=0 or s.overloaded(): return false
	if not s.roller_stage(site) or not s.can_set_cam(site) or quote_key.is_empty() or quote_key[0]!=site: return false
	var path = lift_paths[0][0]
	return is_finite(path.shift_surplus) and (s.cam_slot(site)==2 or path.change_finish+2.<=path.finish)

func draw_roller_lesson(s,site: int,spec: Array):
	var path = lift_paths[0][0]
	var armed: bool = s.cam_slot(site)==2
	var split := roundi(100*spec[2])
	panel(23,107,301,306,INK,EDGE,16)
	label(41,136,spec[4]+"  →  "+spec[5],18,WHITE)
	label(41,162,"At %d%% the load gets lighter"%split,15,FAINT)
	draw_rect(Rect2(41,175,265,5),EDGE)
	draw_rect(Rect2(41,175,265*s.progress(site+3),5),MINT)
	draw_rect(Rect2(40+265*spec[2],171,2,13),GOLD)
	label(41,204,"At finish",14,FAINT)
	label(145,204,"Time left",14,FAINT,false,75)
	label(220,204,"Brass",14,GOLD,false,90)
	for i in 2:
		var y := 231+34*i
		var active := armed==bool(i)
		var eta: float = path.finish if active else path.change_finish
		var wallet: float = path.finish_brass if active else path.change_brass
		if active: panel(34,y-21,279,30,PANEL,MINT,7)
		label(41,y,"Shift at %d%%"%split if i else "Stay in gear",14,MINT if active else WHITE)
		label(145,y,duration_text(eta),14,WHITE,false,75)
		label(220,y,balance(wallet),15,GOLD,false,90)
	var gain := purchase_gain(s,site)
	var horizon := duration_text(maxf(path.finish,path.change_finish))
	var winner := "Shift" if path.shift_surplus>0 else "Stay"
	var edge := winner+" +%d brass"%roundi(absf(path.shift_surplus)) if absf(path.shift_surplus)>=.5 else "Same brass"
	label(23,299,"After "+horizon+"   •   "+edge,15,GOLD,false,301)
	var note := purchase_cue(path.followup,gain) if is_finite(gain) else "Includes earnings after the lift"
	label(23,320,note,14,FAINT,false,301)
	label(23,351,"Tap Overdrive to cancel   [C]" if armed else "Tap Overdrive to schedule   [C]",16,MINT,false,301)
	label(23,373,"Shift in "+duration_text(path.seconds) if armed else "Roller starts with the sails",14,FAINT,false,301)
	label(23,397,drum_equation(s,site),14,WHITE,false,301)

func torque_panel() -> Rect2:
	var s = game.state
	var region: int = game.region
	if not region or s.complete(region): return Rect2()
	if region==1 and s.windmill_next and not game.connected_drag: return Rect2(23,107,301,191)
	var stages: bool = s.LIFTS[region-1][s.projects[region-1]].size()>2
	if first_pair(s) and s.test_slot: return Rect2(23,107,301,424 if next_build(s,1) else 402)
	if rescue_shift(s,region):
		var sling: int = production.rollers.SLING_HEIGHT if production.rollers.sling_ready(game) else 0
		return Rect2(23,107,301,208+sling)
	if torque_lesson(s,region): return Rect2(23,107,301,244)
	if production.torque.lift.press_offer(self): return Rect2(23,107,301,268)
	if production.torque.lift.dome_offer(self): return Rect2(23,107,301,292)
	if sails.showing(self): return sails.AREA
	if roller_lesson(s,region): return Rect2(23,107,301,306)
	var height := 290 if stages else 173
	if next_build(s,region): height += 40
	if stamp_target(s): height += 28
	if payment_offer(s,region): height += 52
	if mill_option(s,region): height += 136
	if stages and shift_cue(s,region): height += 50 if is_finite(purchase_gain(s,region)) else 30
	if production.rollers.sling_ready(game): height += production.rollers.SLING_HEIGHT
	return Rect2(23,107,301,height)

func torque_slot(s, region: int) -> int:
	if game.connected_drag and not game.releasing:
		var option: int = game.spare_pair if game.spare_pair else game.pair_drop(game.pointer)
		if option: return option
	return s.ordered_slot if region==s.order else s.couplings[region-1]

# A moving drum can still be hours from finishing. Use the same
# comparison for the torque table, keyboard hint and physical guide.
# x selects the main drive change, y is the one-based local pair.
func faster_route(slot: int) -> Vector2i:
	if not slot: return Vector2i.ZERO
	var full: float = lift_paths[0][slot-1].finish
	if not is_finite(full) or full<90: return Vector2i.ZERO
	var best := full*0.5
	var route := Vector2i.ZERO
	for shift in 2:
		for i in 2:
			var seconds: float = lift_paths[shift][i].finish
			if seconds>=best: continue
			best = seconds
			route = Vector2i(shift,i+1)
	return route

func faster_path(slot: int, fast: bool, shortcuts := false) -> String:
	var route := faster_route(slot)
	if not route.y: return ""
	var main := "Speed" if fast!=bool(route.x) else "Torque"
	var finish := duration_text(lift_paths[route.x][route.y-1].finish)
	if not shortcuts: return "%s + %s   ·   %s" % [main,PAIRS[route.y-1],finish]
	var actions := PackedStringArray()
	if route.x: actions.append(main+" [X]")
	if route.y!=slot: actions.append("%s [%d]" % [PAIRS[route.y-1],route.y])
	return " + ".join(actions)+"   •   Finish in "+finish

# Avoid overriding advice for shared loads, timed shifts or a hand stroke.
func running_route(s) -> Vector2i:
	var site: int = game.region
	if not site or not s.jobs.has(site+3) or s.jobs.size()!=1 or s.planned_job()>=0: return Vector2i.ZERO
	if game.turning_rim or game.winding or s.overloaded() or s.cam_slot(site): return Vector2i.ZERO
	return faster_route(s.couplings[site-1])

# The idle reduction gear can rescue a crawling second stage. Never
# change an armed cam, a shared drive or an ongoing hand stroke.
func rescue_shift(s,site: int) -> Array:
	if not site or site!=game.region or game.connected_drag or game.inspecting or game.ledger or production.torque.opened: return []
	if s.couplings[site-1]!=2 or s.phase_index(site+3)!=1 or not s.jobs.has(site+3) or s.lift_weight(site+3)<=0: return []
	if quote_key.is_empty() or quote_key[0]!=site or lift_paths[0].size()!=2: return []
	var route := running_route(s)
	if route.y!=1 or (route.x and not s.drive): return []
	return [site,s.projects[site-1],s.drive,route.x]

# In the heavy second stage the cam has already tripped. Crossing
# the same two gears can now engage both reductions immediately.
func compound_shift(s,site: int, crossing := false) -> Array:
	if not site or not s.drive or not s.jobs.has(site+3) or s.phase_index(site+3)!=1: return []
	if s.couplings[site-1]!=2 or s.jobs.size()!=1 or s.planned_job()>=0 or s.cam_slot(site): return []
	if (game.connected_drag and not crossing) or game.region!=site or game.inspecting or game.ledger or production.torque.opened: return []
	if game.winding or game.turning_rim or game.panning: return []
	if quote_key.is_empty() or quote_key[0]!=site or lift_paths[1].size()!=2: return []
	# Momentum can carry a stalled load for several frames. A player
	# already pulling the downshift need not wait for zero RPM.
	if s.overloaded():
		if s.drum_capacity(site,1,false)<=s.lift_weight(site+3): return []
		if not is_finite(lift_paths[0][0].finish): return []
	elif running_route(s)!=Vector2i(1,1) or s.lift_weight(site+3)<=0: return []
	if not is_finite(lift_paths[1][0].finish) or lift_paths[1][0].finish+.25>=lift_paths[0][0].finish: return []
	return [site,s.projects[site-1],true,1,s.get_instance_id()]

func draw_rescue(s,site: int,stage: String,offer: Array):
	var need: float = s.lift_weight(site+3)
	var now: float = s.drum_capacity(site,2)
	var after: float = s.drum_capacity(site,1,s.drive and not offer[3])
	var mode := "Torque + Reduction" if offer[3] else "Reduction"
	var eta := duration_text(lift_paths[offer[3]][0].finish)
	panel(23,107,301,208,INK,GOLD,16)
	label(41,136,stage,18,WHITE)
	label(176,136,"Slow lift",15,GOLD,false,133)
	label(41,163,"Drum needs %.2f N·m"%need,16,WHITE)
	label(41,190,"Now",15,FAINT)
	label(125,190,"%.2f N·m"%now,15,GOLD,false,95)
	label(219,190,duration_text(lift_paths[0][1].finish),15,WHITE,false,91)
	label(41,215,"After",15,MINT)
	label(125,215,"%.2f N·m"%after,15,MINT,false,95)
	label(219,215,eta,15,MINT,false,91)
	draw_rect(Rect2(42,230,260,7),MINT)
	draw_rect(Rect2(42,230,260*clampf(now/after,0.,1.),7),GOLD)
	draw_rect(Rect2(41+260*clampf(need/after,0.,1.),226,2,15),WHITE)
	panel(35,253,277,48,PANEL,MINT,10,"drum_rescue")
	label(35,283,"Fit "+mode,17,MINT,true,277)

# Highlight the edge of a stall even if a combination technically
# finishes. The two digit margin can otherwise disappear in rounding.
static func thin_margin(capacity: float, required: float) -> bool:
	return capacity>required and capacity<required*1.01

# The first fork can run on the input shaft alone. Show actual free
# wheel speeds separately from the torque available after engagement.
# The fork's azimuth becomes the horizontal line of centers here.
# Read both physical shafts, including the dead travel before engagement.
func test_angles(pair: Array) -> Vector2:
	var axis: Vector3 = pair[1].position-pair[0].position
	var offset := atan2(axis.x,axis.z)
	return Vector2(offset-pair[0].rotation.y,offset-pair[1].rotation.y)

const DIAL_UNIT := 2.35
const DialMetal = preload("res://metalwork.gd")
var dial_meshes := {}

# Cache the triangulated involute once per tooth count.
func dial_mesh(count: int) -> ArrayMesh:
	if dial_meshes.has(count): return dial_meshes[count]
	var radius := DIAL_UNIT*count
	var flank := PackedVector2Array()
	for r in [radius-2.5*DIAL_UNIT,radius*cos(DialMetal.PRESSURE_ANGLE),radius,radius+DIAL_UNIT,radius+2*DIAL_UNIT]:
		flank.append(Vector2.from_angle(-DialMetal.half_width(count,radius,r))*r)
	var outline := PackedVector2Array()
	for tooth in count:
		var phase := TAU*tooth/count
		for point in flank: outline.append(point.rotated(phase))
		for j in range(flank.size()-1,-1,-1):
			outline.append(Vector2(flank[j].x,-flank[j].y).rotated(phase))
	# Fade a subpixel strip along the flanks. A solid outline would
	# thicken the teeth and close the clearance between the gears.
	var indices := Geometry2D.triangulate_polygon(outline)
	var n := outline.size()
	var colors := PackedColorArray()
	colors.resize(n*2)
	for i in n:
		var j := (i+1)%n
		var p := outline[i]
		var before := outline[(i+n-1)%n].direction_to(p)
		var after := p.direction_to(outline[j])
		var normal := (before+after).orthogonal().normalized()
		outline.append(p+normal*.7)
		var shade := lerpf(.70,1.,smoothstep(radius-2.5*DIAL_UNIT,radius,p.length()))
		colors[i] = Color(shade,shade,shade)
		colors[i+n] = Color(shade,shade,shade,0)
		indices.append_array(PackedInt32Array([i,j,n+i,j,n+j,n+i]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = outline
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	dial_meshes[count] = mesh
	return mesh

# Compare today's drive with the first load that needs starting torque.
# Sampling the resistance directly keeps the free spin mechanically unloaded.
func test_load(s) -> float:
	return s.lift_weight(4,s.LIFTS[0][2][1])

func test_dials(s,slot: int):
	var teeth: Vector2i = s.LOCAL[slot-1]
	var pair: Array = game.island.districts.lines[1].wheels[slot-1]
	var phases := test_angles(pair)
	var rpm: float = s.speed*s.ratio(s.drive)*60./TAU if s.test_input() else 0.
	var status := "Free spin" if s.test_input() else "Engaging"
	label(39,135,PAIRS[slot-1],19,GOLD,true)
	label(172,135,status,15,MINT,false,146)
	for i in 2:
		var radius := DIAL_UNIT*teeth[i]
		var center := Vector2(173+(1 if i else -1)*DIAL_UNIT*teeth[1-i],207)
		var color := MINT if not i else GOLD
		draw_mesh(dial_mesh(teeth[i]),null,Transform2D(phases[i],center),color)
		draw_circle(center,radius-9,INK,true,-1.,true)
		ring(center,radius-14,color)
		draw_circle(center+Vector2.from_angle(phases[i])*(radius-12),3.5,WHITE,true,-1.,true)
		label(center.x-22,207,str(teeth[i]),16,WHITE,true,44)
		label(center.x-22,219,"teeth",11,FAINT,false,44)
		var x := 28+145*i
		var cap: float = s.drum_capacity(1,slot)
		label(x,288,"Drum" if i else "Shaft",14,FAINT,false,145)
		label(x,310,"%.1f rpm"%(rpm*s.gearing(slot) if i else rpm),16,color,false,145)
		label(x,331,"%.1f N·m max"%(cap if i else cap*s.gearing(slot)),15,color,false,145)
	label(23,356,"Larger drum gear   •   More torque" if slot==1 else "Smaller drum gear   •   More rpm",14,WHITE,false,301)
	draw_line(Vector2(39,368),Vector2(308,368),EDGE,1)
	var load_nm := test_load(s)
	label(23,392,"Later   •   Windmill needs %.1f N·m"%load_nm,15,WHITE,true,301)
	for i in 2:
		var fast := i==1
		var capacity: float = s.drum_capacity(1,slot,fast)
		var moves := capacity>load_nm
		var color := MINT if moves else CORAL
		var x := 34+143*i
		if fast==s.drive: panel(x,401,136,46,PANEL,color,8)
		label(x,420,"Speed" if fast else "Torque",14,GOLD if fast==s.drive else FAINT,false,136)
		label(x,439,("%.1f N·m   %s"%[capacity,"Lifts" if moves else "Stalls"]),14,color,false,136)
	draw_line(Vector2(39,456),Vector2(308,456),EDGE,1)
	var next := not next_build(s,1).is_empty()
	label(39,477,"From now",14,FAINT)
	for i in 2:
		var path = lift_paths[0][i]
		var other = lift_paths[0][1-i]
		var x := 132+i*90
		label(x,477,PAIRS[i],14,GOLD if i==slot-1 else FAINT,false,90)
		for row in (2 if next else 1):
			var y := 499+row*22
			var t: float = path.ready if row else path.finish
			var best: bool = t+.05<(other.ready if row else other.finish)
			if not i: label(39,y,"Fund Spires" if row else "Terraces",14,WHITE)
			label(x,y,duration_text(t) if is_finite(t) else "—",14,MINT if best else WHITE,false,90)

func roller_reward(s,region: int,stage: String) -> String:
	var job: Dictionary = s.jobs[region+3]
	var earned: float = job.get("stamped",0.)
	if s.roller_ready(region):
		var total := "+%s brass"%amount(earned)
		if s.roller_engaged(region): return "2× per turn   ·   Roller "+total
		if s.output_slot(region)==2: return "Hand roller   ·   "+total
		if earned>0: return "Roller paused   ·   "+total
	# Only unpassed material can still reach the roller. Quote at today's
	# batch size, since another workshop can finish during this lift.
	var remaining: float = job.left if s.roller_ready(region) else job.handoff
	var estimate: float = remaining*s.roller_batch()/TAU
	return "%s   ·   Overdrive stamps ~%s brass"%[stage,amount(roundf(estimate) if estimate>=1 else estimate)]

func timed_preview(s, spec: Array):
	var first: int = game.spare_pair-1
	var path = lift_paths[0][first]
	var tint := MINT if is_finite(path.change_finish) else CORAL
	label(41,137,"Shift at 50%",18,tint)
	label(41,166,"Drum",14,FAINT)
	label(148,166,"Available",14,FAINT,false,86)
	label(231,166,"Needed",14,FAINT,false,84)
	for stage in 2:
		var y := 189+stage*46
		var need: float = s.lift_weight(8,spec[1+2*stage])
		var available: float = path.change_torque if stage else s.drum_capacity(5,first+1)
		var fmt := torque_format(available,need)
		label(41,y,spec[4+stage],15,WHITE)
		label(41,y+17,PAIRS[1-first if stage else first],13,GOLD)
		label(148,y,fmt%available,15,MINT if available>need else CORAL,false,86)
		label(231,y,fmt%need if need else "Light",15,WHITE,false,84)
	label(41,289,"Both stages",14,FAINT)
	label(148,289,"Fixed",14,FAINT,false,86)
	label(231,289,"Shift",14,FAINT,false,84)
	for shift in 2:
		var route = lift_paths[shift][first]
		var y := 315+shift*26
		label(41,y,"X → "+("Torque" if s.drive else "Speed") if shift else "Now",14,GOLD if shift else WHITE)
		for i in 2:
			var eta: float = route.change_finish if i else route.finish
			label(148+84*i,y,duration_text(eta) if is_finite(eta) else "Stall",14,(MINT if i else WHITE) if is_finite(eta) else CORAL,false,86)
	label(23,379,"Torque in N·m at each stage start",14,FAINT,false,301)

func stages(s, region: int):
	if production.torque.pull and game.pointer.y<180: return
	if region==1 and s.windmill_next and not game.connected_drag:
		mill_queue(s)
		return
	var id := region+3
	var spec: Array = s.LIFTS[region-1][s.projects[region-1]]
	var recovery := rescue_shift(s,region)
	if recovery:
		draw_rescue(s,region,spec[5],recovery)
		return
	if torque_lesson(s,region):
		draw_torque_lesson(s,region,spec[4+s.phase_index(id)])
		return
	if production.torque.lift.press_offer(self):
		production.torque.lift.draw_press(self)
		return
	if production.torque.lift.dome_offer(self):
		production.torque.lift.draw_dome(self)
		return
	if sails.showing(self):
		sails.draw(self)
		return
	if roller_lesson(s,region):
		draw_roller_lesson(s,region,spec)
		return
	var area := torque_panel()
	if production.rollers.sling_ready(game): area.size.y -= production.rollers.SLING_HEIGHT
	if first_pair(s) and not game.connected_drag and not game.port_at(mouse):
		# Keep the timing table available on hover. Start with the two
		# concrete payoffs on the gears and the physical gesture.
		return
	if game.compound_pick and production.torque.lift.draw_recovery(self): return
	if production.torque.lift.preview(game):
		panel(23,107,301,290,INK,GOLD,16)
		production.torque.lift.draw_sequence(self,s,spec)
		return
	panel(area.position.x,area.position.y,area.size.x,area.size.y,INK,EDGE,16)
	if first_pair(s) and s.test_slot:
		test_dials(s,s.test_slot)
		return
	if game.cam_drop(game.pointer):
		timed_preview(s,spec)
		return
	var slot := torque_slot(s,region)
	var current: int = s.phase_index(id)
	var required: float = s.lift_weight(id,spec[1+2*current])
	var waiting: bool = s.waiting_for_brass(region)
	var margin_hint := ""
	if spec.size()>2:
		var pulling: bool = game.test_shift_drop(game.pointer) or game.compound_drop(game.pointer)
		var forecast = lift_paths[int(pulling)]
		var available: float = forecast[slot-1].start_torque if waiting and slot else s.drum_capacity(region,slot,s.drive!=pulling)
		var tint := MINT if available>required else CORAL
		var status := "Enough torque" if available>required else "Too little torque"
		var faster := "" if pulling else faster_path(slot,s.drive)
		if faster:
			status = "Slow lift"
			tint = GOLD
		var stop := -1
		if slot:
			stop = forecast[slot-1].stop_percent
			if stop>=0 and available>required:
				status = "Stalls at %d%%" % stop
				tint = GOLD
			elif stop<0 and available<=required:
				status = "Coasting"
				tint = GOLD
		var caption := "Max at rest" if s.jobs.has(id) else "Available to start"
		if not slot:
			status = "Clutch open" if s.jobs.has(id) else "Choose a pair"
			tint = FAINT
		elif waiting:
			caption = "At funding"
			if not is_finite(funding.x): status = "Funding stalled"
		elif game.connected_drag and not game.releasing:
			caption = "If fitted"
		if pulling: caption = "With Torque" if s.drive else "With Speed"
		var inbound: bool = s.jobs.has(id) and s.jobs[id].has("flight")
		if inbound:
			status = "Landing in %.1f s"%s.jobs[id].flight
			tint = GOLD
		label(41,134,spec[4+current],18,WHITE)
		label(174,134,status,15,tint,false,141)
		label(41,157,caption,14,FAINT)
		label(198,157,"Needed",14,FAINT)
		var fmt := torque_format(available,required)
		if required>0:
			for shift in 2:
				var fast: bool = s.drive!=bool(shift)
				var capacity: float = lift_paths[shift][1].start_torque if waiting else s.drum_capacity(region,2,fast)
				if not thin_margin(capacity,required) or not is_finite(lift_paths[shift][1].finish): continue
				if fmt=="%.1f": fmt = "%.2f"
				var spare := capacity-required
				var amount := "<0.01" if spare<0.01 else "%.2f" % spare
				margin_hint = "%s + Overdrive · %s N·m spare" % ["Speed" if fast else "Torque",amount]
		label(41,181,"—" if not slot or (waiting and not is_finite(funding.x)) else fmt%available+" N·m",21,tint)
		label(198,181,fmt%required+" N·m" if required else "Light lift",21,WHITE)
		var progress: float = s.progress(id) if s.assembling(id) else 0.0
		var split: float = spec[2]
		# Match the whole-project percentage in the footer. The notch
		# marks the load change and the amber trail ends at the stall.
		draw_rect(Rect2(41,191,265,4),EDGE)
		if stop>=0 and stop>100*progress:
			draw_rect(Rect2(41,191,265*stop/100.0,4),GOLD)
		draw_rect(Rect2(41,191,265*clampf(progress,0,1),4),MINT)
		draw_rect(Rect2(40+265*split,188,2,10),WHITE)
		if s.cam_slot(region):
			var notch := Vector2(41+265*split,193)
			draw_circle(notch,6,INK)
			draw_circle(notch,4,MINT)
		var next: float = s.lift_weight(id,spec[3])
		var load := "%.1f N·m" % next if next else "light lift"
		var note: String = "%d%%   %s   ·   %s" % [roundi(split*100),spec[5],load] if not current else spec[4]+" complete"
		var color := FAINT
		if slot and stop>=0:
			color = GOLD
			if winds[slot-1]>0:
				var clicks: int = winds[slot-1]
				var action := "Wind once" if clicks==1 else "Wind %d times" % clicks
				note = action+(" to restart" if s.overloaded() and s.speed==0 else " to avoid a stall")+"   [Space]"
			elif next_stall[slot-1]:
				var capacity: float = lift_paths[0][slot-1].stop_capacity
				var precision := torque_format(capacity,next)
				note = "%s   ·   %s of %s N·m" % [spec[5],precision%capacity,precision%next]
			elif available>required:
				note = "At the stop   ·   %.1f N·m available" % lift_paths[0][slot-1].stop_capacity
		elif faster:
			color = GOLD
			note = faster
		elif margin_hint:
			color = GOLD
			note = margin_hint
		if inbound:
			note = "Peak load after landing   •   %.2f N·m"%(s.peak_weight(id)*.5)
			color = MINT
		label(41,216,note,14,color)
	var cue := shift_cue(s,region)
	var next := next_build(s,region)
	var top := area.end.y-152
	if payment_offer(s,region):
		top -= 52
		var armed: bool = s.payment_shift
		panel(34,top+142,279,48,PANEL,MINT if armed else GOLD,7,"payment")
		label(34,top+161,"Speed now   →   Torque at payment",14,MINT if armed else GOLD,false,279)
		var line := "Tap pair or [C] to cancel" if armed else "Tap pair or [C]   ·   Save "+duration_text(payment_gain)
		label(34,top+181,line,14,WHITE,false,279)
	if mill_option(s,region):
		top -= 136
		var y := top+142
		var carrying: bool = game.connected_drag==1 and game.spare_pair==1
		var aimed: bool = carrying and Rect2(34,y,279,133).has_point(game.pointer)
		panel(34,y,279,133,PANEL,MINT if carrying else EDGE,7,"mill_detour")
		var action := "Fit first" if carrying else "Visit →"
		label(34,y+19,"Gearmill 3   ·   %d brass   ·   %s" % [s.cost(0),action],14,GOLD,false,279)
		label(34,y+39,mill_drum_tip(s),14,MINT,false,279)
		label(43,y+63,"Motor only",13,FAINT)
		label(131,y+63,"Windmill",13,FAINT,false,86)
		label(217,y+63,"Skyport 1",13,FAINT,false,91)
		for i in mill_routes.size():
			var row := y+84+i*21
			label(43,row,"Mill first" if i else "Direct",14,WHITE)
			for j in 2:
				var t := mill_routes[i][j]
				var tint := MINT if t+.05<mill_routes[1-i][j] else WHITE
				label(131+j*86,row,duration_text(t) if is_finite(t) else "Stall",14,tint if is_finite(t) else CORAL,false,86)
		var hint := "Release to queue both" if aimed else "Drag Reduction here for Mill first"
		label(34,y+124,hint,14,MINT,false,279)
	if cue:
		var gain := purchase_gain(s,region)
		var extra := 50 if is_finite(gain) else 30
		top -= extra
		panel(34,top+142,279,extra-3,PANEL,EDGE,7)
		var warning: bool = s.cam_slot(region)!=0 and not is_finite(lift_paths[0][slot-1].finish)
		label(34,top+161,cue,14,CORAL if warning else MINT,false,279)
		if is_finite(gain):
			var purchase := purchase_cue(lift_paths[0][slot-1].followup,gain)
			label(34,top+181,purchase,14,GOLD if gain<=-0.05 else FAINT,false,279)
	var controls := stamp_target(s)!=""
	if controls:
		top -= 28
		label(23,area.end.y-10,"Tap a time to set both gears",14,MINT,false,301)
	var bottom := top+134
	if next: top -= 40
	label(41,top,"Drum",14,FAINT)
	var stamping := stamp_running(s,region)
	var best_lift := INF
	var best_purchase := INF
	if stamping:
		for row in lift_paths:
			for route in row:
				best_lift = minf(best_lift,route.finish)
				best_purchase = minf(best_purchase,route.ready)
	var setting := "At start" if s.payment_shift and s.order==region else "Now"
	if stamping: setting = "Speed" if s.drive else "Torque"
	label(135,top,setting,14,WHITE,false,84)
	label(215,top,"X → "+("Torque" if s.drive else "Speed"),14,GOLD,false,99)
	for i in 2:
		var y := top+25+i*(69 if next else 49)
		var active := slot==i+1
		if active and not controls: panel(34,y-18,279,65 if next else 45,PANEL,EDGE,6)
		if next: label(41,y+38,"Next ready",13,GOLD)
		label(41,y,PAIRS[i],15,WHITE if active else FAINT)
		var timing := "Incl. wait" if waiting else "To finish"
		var queued: int = s.cam_slot(region)
		if queued and s.couplings[region-1]==i+1: timing = "With %d → %d" % [i+1,queued]
		label(41,y+19,timing,13,FAINT)
		for shift in 2:
			var forecast = lift_paths[shift][i]
			var shortfall := not is_finite(forecast.finish)
			var x := 218 if shift else 131
			if controls:
				var chosen := active and not shift
				var target = null if chosen else stamp_setting(s,i+1,shift!=0)
				panel(x+4,y-18,84,65 if next else 45,PANEL,MINT if chosen else EDGE,7,target)
			if waiting and not is_finite(funding[shift]):
				label(x,y,"—",14,FAINT,false,92)
				label(x,y+19,"No power",13,CORAL,false,92)
				continue
			var capacity: float = forecast.start_torque if waiting else s.drum_capacity(region,i+1,not s.drive if shift else s.drive)
			var marginal := thin_margin(capacity,required)
			var color := CORAL if capacity<=required else (GOLD if shortfall or marginal else MINT)
			label(x,y,torque_format(capacity,required)%capacity+" N·m",14,color,false,92)
			var eta := "Stall %d%%" % forecast.stop_percent if shortfall else duration_text(forecast.finish)
			var ahead: bool = stamping and forecast.finish<=best_lift+.05
			label(x,y+19,eta,13,color if shortfall or marginal else MINT if ahead else WHITE,false,92)
			if next:
				var ready: float = forecast.ready
				var earlier: bool = ready<=best_purchase+.05 if stamping else ready+.05<lift_paths[shift][1-i].ready
				label(x,y+38,duration_text(ready) if is_finite(ready) else "—",14,GOLD if earlier else FAINT,false,92)
	if s.roller_stage(region):
		label(23,bottom,roller_reward(s,region,spec[5]),14,GOLD,false,301)
	else:
		var outcome := key_result(s,region) if not game.winding_hub else ""
		if outcome: label(23,bottom,outcome,15,MINT if is_finite(key_finish) else GOLD,false,301)
		elif region==1 and s.jobs.has(4) and s.can_stamp() and not game.connected_drag:
			var step: int = s.projects[0]+1
			var price: int = s.PROJECT_COSTS[0][step]
			var stock := balance(s.brass)
			if sun_stock>=s.brass+1.: stock += " → "+balance(sun_stock)
			var line: String = s.PROJECTS[0][step]+"   •   "+stock+" / %d brass"%price
			if s.brass>=price: line = s.PROJECTS[0][step]+" funded"
			label(23,bottom-3,line,14,GOLD,false,301)
			production.rollers.stock_bar(self,Rect2(42,bottom+3,263,6),s.brass,sun_stock,price)
		elif next:
			var price: int = s.PROJECT_COSTS[region-1][s.projects[region-1]+1]
			label(23,bottom,"Next   ·   %s   ·   %d brass"%[next,price],14,GOLD,false,301)
		elif game.compound_pick and production.torque.lift.recovery_twin(game):
			var twin = production.torque.lift.recovery_twin(game)
			label(23,bottom,"Continue to Overdrive for Twin   •   "+duration_text(twin.finish),14,GOLD,false,301)
		else: label(23,bottom,"RPM = speed    ·    N·m = turning force",14,FAINT,false,301)

# The badges resolve tenths of a second. Requote immediately on a
# shift, load change, plan, or winding stroke. Live RPM bypasses this.
func lift_times(s, region: int) -> Vector2:
	var step: int = s.projects[region-1]
	var simple: bool = step+1<s.PROJECTS[region-1].size() and s.LIFTS[region-1][step].size()==2
	var show_next: bool = game.connected_drag==region or (simple and s.jobs.is_empty()) or stamp_running(s,region)
	# A second grip may unlock while the price and selected gear
	# stay the same. Invalidate as soon as the next target changes.
	var target: int = s.next_tool_price(region) if s.order==region else 0
	if s.brass>=target or s.hand_remaining(region)>1e-7: target = 0
	var key := [region,show_next,s.rollers_at_payment,s.star_rollers,s.sun_rollers,s.sun_die,s.bank_stop(),s.twin_press,s.bearing_site,mill_option(s,region),s.windmill_next,target,s.cam_slot(region),s.cam_slot(7-region) if region in [3,4] else 0,s.queued_winds,s.prepared[region-1]>0,s.hand_remaining(region)>1e-7,s.projects[region-1],s.couplings[region-1],s.drive,
		s.order,s.workshop_order,s.ordered_slot,s.payment_shift,s.jobs.has(region+3),s.phase_index(region+3),s.drag(),s.gravity(),s.motor_torque(),
		s.brass>=s.project_price(region),s.overloaded()]
	if quote_age>=0.1 or key!=quote_key or s.reserve>last_reserve:
		var comparison = s.compare_drop(region,show_next,region==1 and sails.available(s))
		mill_routes.clear()
		if region==1 and s.windmill_next:
			mill_finish = s.lift_path(s.simulation_copy(),4).finish
			mill_rim_gain = s.mill_hand_gain(mill_finish)
		if mill_option(s,region):
			for upgrade in [false,true]: mill_routes.append(s.windmill_route(upgrade))
		quote = comparison.times
		minted = comparison.totals
		if region==1 and s.jobs.has(4) and s.can_stamp():
			var pair: int = s.couplings[0]
			sun_stock = s.brass
			if pair and is_finite(quote[pair-1]) and s.jobs.size()==1 and s.planned_job()<0:
				sun_stock += minted[pair-1]
		common = comparison.common
		next_stall = comparison.next_stall
		lift_paths = comparison.paths
		sails.refresh(comparison)
		winds = comparison.winds
		funding = comparison.funding
		tool_wait = s.funding_seconds(s.drive,float(target)) if target else INF
		rim_gain = comparison.rim_gain
		payment_gain = comparison.payment_gain
		quote_key = key
		quote_age = 0
	last_reserve = s.reserve
	return quote

# Compare speeds at the held wheel. The on-screen wheel speed includes
# the hand's lead, so use the motor alone for the speed to beat.
func pair_hint(s, rpm: float) -> String:
	var ratio: float = s.follower_ratio(game.seating) if game.pushing_gold else 1.
	var hand: float = game.roof_rate*ratio*60/TAU
	var action := "Turn counterclockwise" if game.pushing_gold else "Turn clockwise"
	if game.roof_help_time>0:
		action = "Helping to 75%" if game.pushing_gold else "Switch to gold at 50%"
	return "Hand %.1f rpm  •  Motor %.1f rpm  •  %s" % [hand,rpm*ratio,action]

# Only suggest a new grip if a hand can overrun the shaft and has
# time to reach it. Keep an existing grip visible through the stop.
func offer_roof(s, id: int) -> bool:
	if not s.can_assist(id) and not s.can_push_gold(id): return false
	if game.pushing_roof and game.seating==id: return true
	var rate: float = s.lift_rpm(id)*TAU/60
	var stop: float = s.GOLD_STOP if s.can_push_gold(id) else s.ROOF_STOP
	var remaining: float = s.jobs[id].angle*(stop-s.progress(id))
	return rate<game.ROOF_HAND_SPEED and remaining>rate*0.75

func carriage_guide(id: int) -> bool:
	var center: Vector2 = game.carriage_center(id)
	var radius: float = game.carriage_radius(id)
	var arc := PackedVector2Array()
	var angles: Vector2 = game.carriage_arc(id)
	for i in 33:
		var a := lerpf(angles.x,angles.y,i/32.0)
		arc.append(center+Vector2(cos(a),sin(a)*game.view_sine)*radius)
	var helping: bool = game.pushing_roof and game.seating==id and game.roof_help_time>0
	if radius>=32: draw_turn(arc,GOLD if helping else MINT)
	return helping

func paired_view(s) -> bool:
	return game.roof_focused and game.focused_workshop==0 and s.paired_workshops() and not game.region and not game.inspecting and not game.ledger and not (game.flight and game.flight.is_running())

func workshop_grips(s):
	for i in 2:
		var center: Vector2 = game.screen_point(s.PLOTS[i])
		var box := Rect2(center.x-126,center.y+178,252,66)
		if not Rect2(12,107,1256,590).encloses(box) or not forecast_clear(box) or workshop_area.intersects(box): continue
		var planned: bool = i==s.workshop_order
		var progress: float = hand_fraction(s,i) if planned else s.progress(i)
		var active: bool = game.seating==i
		var ready: bool = (s.can_seat(i) or s.bearing_ready(i)) if planned else offer_roof(s,i)
		var tint := GOLD if active else MINT if ready else FAINT
		var hint := "Shaft finishing"
		if ready: hint = "Roof clockwise" if i==0 else "Rim counterclockwise"
		elif i==1 and s.progress(i)<s.CARRIAGE_START: hint = "Rim unlocks at 25%"
		if planned:
			if s.bearing_ready(i): hint = "Turn locking ring"
			elif not ready:
				hint = "Ring at %d brass"%s.workshop_grip_price(i) if s.brass<s.workshop_grip_price(i) else "Waiting for payment"
		var reward := "+%s N·m motor"%amount(s.MILL_TORQUE) if not i else "+%s brass/turn"%amount(s.main_batch()*s.YIELDS[1]/s.YIELDS[0])
		panel(box.position.x,box.position.y,252,66,INK,tint,12)
		label(box.position.x,box.position.y+23,s.NAMES[i]+"   •   "+reward,15,WHITE,true,252)
		label(box.position.x,box.position.y+45,"%d%%   •   "%floori(progress*100)+hint,15,tint,false,252)
		draw_rect(Rect2(box.position+Vector2(14,53),Vector2(224,4)),EDGE)
		draw_rect(Rect2(box.position+Vector2(14,53),Vector2(224*progress,4)),tint)
		var stop: float = grip_stop(s,i) if planned else s.CARRIAGE_START if i and progress<s.CARRIAGE_START else s.ROOF_STOP
		if stop>0: draw_rect(Rect2(box.position+Vector2(13+224*stop,51),Vector2(2,8)),WHITE)

func socket_guide(s, id: int):
	var c: Vector2 = game.screen_point(game.socket_face(id))
	var r: float = game.guide_radius()
	var arc := PackedVector2Array()
	var powered: bool = s.can_push_roof(id)
	var first: float = s.jobs[id].angle-s.jobs[id].left if powered else s.seated[id]
	var last: float = s.jobs[id].angle*s.ROOF_STOP if powered else s.copper_stop(id)
	var start: float = PI/2+game.yaw+first
	var sweep := minf(5.4,last-first)
	if id==2 and not powered and s.workshop_order<0 and s.levels[2]:
		start = game.winch_end_angle()-sweep
	elif id in [1,2] and s.levels[id]:
		# Keep the guide on the free side of the copper input. The gold
		# follower needs its full face visible through every camera orbit.
		var pair: Array = [game.island.jack_driver,game.island.jack_nut] if id==2 else game.island.works_pairs[s.levels[1]-1]
		var away: Vector3 = pair[0].global_position-pair[1].global_position
		sweep = minf(2.7,sweep)
		start = PI/2+game.yaw-atan2(away.x,away.z)-sweep/2
		if not powered and s.final_stroke(id):
			# Keep the tip stationary as the player turns to the stop.
			start += (first-last*s.FOLLOWER_STOP/s.FINAL_STOP)/2
	for j in 33:
		var a: float = start+sweep*j/32.0
		arc.append(c+Vector2(cos(a),sin(a)*game.view_sine)*r)
	draw_turn(arc,GOLD if powered and game.pushing_roof and game.roof_help_time>0 else MINT)

func draw_turn(arc: PackedVector2Array, tint: Color):
	if arc[0].distance_to(arc[-1])<3:
		draw_circle(arc[0],6,INK)
		draw_circle(arc[0],4,tint)
		return
	draw_polyline(arc,INK,8,true)
	draw_polyline(arc,tint,4,true)
	var tip := arc[-1]
	var back := (arc[-3]-tip).normalized()*14
	draw_colored_polygon(PackedVector2Array([tip,tip+back.rotated(0.52),tip+back.rotated(-0.52)]),tint)
	draw_circle(arc[0],8,INK)
	draw_circle(arc[0],6,tint)

func gearbox_bounds() -> Rect2:
	var gearbox := Rect2()
	if game.inspecting:
		var pair: Array = game.island.pairs[int(game.state.drive)]
		gearbox = Rect2(game.screen_point(pair[1].global_position),Vector2.ZERO)
		gearbox = gearbox.expand(game.screen_point(pair[2].global_position))
		gearbox = gearbox.expand(game.screen_point(game.island.handwheel.global_position))
		# Include the starter wheel's tooth tips at any camera angle.
		gearbox = gearbox.grow(800*1.45/game.zoom)
	return gearbox

# Keep transient news out of the player's current targets. In particular,
# returning from Starwatch puts the crown price in the usual message slot.
func notice_area() -> Rect2:
	var gearbox := gearbox_bounds()
	var bench: Array[Rect2] = bench_boxes.duplicate()
	if not game.region and game.state.levels[0]<=2 and game.offer_driver():
		var source: Vector2 = game.screen_point(game.bench_source())
		bench.append(Rect2(source,Vector2.ZERO).grow(game.pickup_radius()))
		for i in (2 if game.state.workshop_choice() else 1):
			var dest: Vector2 = game.screen_point(game.mount_point(i))
			var extent: Vector2 = game.placement_axes(i)
			bench.append(Rect2(dest-extent,2*extent))
	var orbit := 0.0
	var center := Vector2.ZERO
	if game.state.complete(5) or game.state.solar_cage(5):
		center = game.sun_point()
		# The outermost band can swing past the core at any inclination.
		orbit = (game.Outer.RING_RADIUS+0.15)*800/game.zoom
	var airship := Rect2()
	if game.state.levels[2] and not game.region:
		var extent: Vector2 = Vector2(1600,1170)/game.zoom
		airship = Rect2(game.screen_point(game.island.ship.global_position)-extent,extent*2)
	for pos in [Vector2(435,104),Vector2(435,660),Vector2(23,660),Vector2(847,660),Vector2(23,104),Vector2(847,104)]:
		var area := Rect2(pos,Vector2(410,40))
		var margin := area.grow(6)
		if cut_cam.live(game) and cut_cam.live_panel(game.state).intersects(margin): continue
		if bench.any(func(box): return margin.intersects(box)): continue
		if socket_area.has_area() and margin.intersects(socket_area): continue
		if torque_panel().intersects(margin) or workshop_area.intersects(margin): continue
		if airship.has_area() and margin.intersects(airship): continue
		if gearbox.has_area() and margin.intersects(gearbox): continue
		if orbit>0 and center.distance_to(center.clamp(margin.position,margin.end))<orbit: continue
		if pins.values().any(func(rect): return margin.intersects(rect)): continue
		return area
	return Rect2()

# Keep the same progress scale before and after the motor takes over.
func hand_fraction(s, id: int) -> float:
	return s.SEAT_LIMIT*s.seated[id]/s.seat_limit(id)

func hand_percent(id: int, s = game.state) -> int:
	return floori(100*hand_fraction(s,id)+0.000001)

func pair_in_view() -> bool:
	var line = game.island.districts.lines[game.region]
	var panel_rect := torque_panel()
	for port in line.ports:
		var p: Vector2 = game.screen_point(port)
		if Rect2(8,106,1264,598).has_point(p) and not panel_rect.has_point(p): return true
	return false

func hub_in_view() -> bool:
	var origin: Vector3 = game.island.districts.lines[game.region].origin
	return Rect2(8,106,1264,598).has_point(game.screen_point(origin))

# The orthographic projection of a round bearing is an ellipse.
# The Bell accepts the gear on a vertical face, shown as a circular cue.
func placement_outline(id: int) -> PackedVector2Array:
	var center: Vector2 = game.screen_point(game.mount_point(id))
	var axes: Vector2 = game.placement_axes(id)
	var path := PackedVector2Array()
	# Leave the contact teeth and enamel mark visible as the follower opens.
	var bearing := 0.0
	var gap := 0.0
	if id==1 and is_instance_valid(game.island.roof_mate) and game.island.roof_mate.is_visible_in_tree():
		var mate: MeshInstance3D = game.island.roof_mate
		bearing = ((game.screen_point(mate.global_position)-center)/axes).angle()
		gap = 0.98*smoothstep(0.28,0.85,mate.scale.y)
	for j in 65:
		var angle := bearing+gap+j*(TAU-2*gap)/64
		path.append(center+Vector2.from_angle(angle)*axes)
	return path

func project_summary(s, region: int) -> String:
	var k := region-1
	var step: int = s.projects[k]
	return "%s   •   %d brass   •   Then +%.1f%% brass/turn" % [
		s.PROJECTS[k][step],s.project_price(region),s.yield_bonus(region)]

func tool_hint(s, region: int, price: int) -> String:
	var part := tool_name(s,region)
	if not is_finite(tool_wait): return "%s at %d brass   •   Drive stalled" % [part,price]
	return "%s in %s   •   %d / %d brass" % [part,duration_text(maxf(0.1,tool_wait)),floori(s.brass),price]

func tool_name(s, region: int) -> String:
	if region==4: return "Quay rail"
	if s.socket_drive(region): return "Center gear"
	if s.dial_pinion_stage(region) or s.spire_pinion(region): return "Copper gear"
	if s.spire_stage(region): return "Zodiac for spires"
	if region==5: return "Viaduct winch" if s.projects[4]==0 else "Zodiac dial"
	if s.tower_pull(region): return "Tower finial"
	if region==3 and s.projects[2]==2 and s.tooling_price(3)==s.AXLE_JOIN_PRICE: return "Axle joint"
	if region==3 and not s.projects[2] and s.second_gate(): return "Second grate"
	if region==3: return ["Gate handle","Lift crank","Axle grip","Paddle drive"][s.projects[2]]
	if s.footing_stage(region): return "Outer rim"
	if s.sail_shaft_stage(region): return "Copper gear for shaft"
	if s.pinion_stage(region): return "Copper gear"
	if s.globe_stage(region): return "Globe lift"
	if s.indexing_orrery(region): return "Ring lift"
	if region==1: return "Blue crown" if s.projects[0]==1 else "Teal collar"
	return "Lantern key" if s.projects[1]==1 else "Teal roof"

func roof_button(stroke := PackedVector2Array()):
	var back: bool = game.roof_focused
	if production.torque.opened and game.state.paired_workshops(): return
	if not back and game.roof_subject()<0 and not game.district_roof_subject(): return
	# Keep the same screen position if the forecast has to yield to
	# a district pin. Try another slot only if the button itself overlaps.
	var blockers := controls.duplicate()
	blockers.append_array(pins.values())
	if workshop_area.has_area(): blockers.append(workshop_area)
	var slots := [248,107,300,310,362,414]
	var title := "Focus airship  [F]" if game.roof_subject()==2 else "Focus roof  [F]"
	if game.state.paired_workshops(): title = "Both lifts  [F]"
	if game.region:
		title = "Focus copper  [F]" if game.region==5 or game.early_pinion() else "Focus rings  [F]"
		if game.globe_view(): title = "Focus globe  [F]"
		if game.sail_view(): title = "Focus sails  [F]"
		if game.state.solar_cage(game.region): title = "Focus Sun  [F]"
		if game.region==1 and game.state.socket_drive(1): title = "Focus gears  [F]"
		if game.region==2 and game.state.socket_drive(2): title = "Focus row  [F]"
		if game.region==3:
			title = ["Focus gates  [F]","Focus towers  [F]","Focus axle  [F]","Focus wheel  [F]"][game.tide_tool()]
		slots = [torque_panel().end.y+10,640]
		if game.region==3 and game.dial_ready():
			for row in [-1,1]:
				var r: float = game.dial_radius()+22
				var center: Vector2 = game.screen_point(game.island.districts.docks[3].to_global(game.dial_axis(0,row)))
				blockers.append(Rect2(center-Vector2.ONE*r,Vector2.ONE*r*2))
		if game.region in [2,3]:
			for point in stroke:
				blockers.append(Rect2(point-Vector2(18,18),Vector2(36,36)))
		if game.early_pinion() and game.pinion_clear():
			var r: float = game.pinion_radius()*1.2
			blockers.append(Rect2(game.pinion_center()-Vector2.ONE*r,Vector2.ONE*r*2))
	for y in slots:
		var area := Rect2(23,y,176,42)
		var margin := area.grow(6)
		if blockers.any(func(rect): return rect.intersects(margin)): continue
		panel(23,y,176,42,PANEL,EDGE,12,"focus_roof")
		label(23,y+27,"Previous view  [F]" if back else title,16,MINT,false,176)
		workshop_area = workshop_area.merge(area) if workshop_area.has_area() else area
		break

func grip_stop(s, id: int) -> float:
	if s.can_seat(id): return s.FINAL_STOP if s.final_stroke(id) else s.SEAT_LIMIT
	if s.bearing_ready(id): return s.BEARING_STOP
	if s.shutter_ready(id): return s.CARRIAGE_START
	if s.follower_ready(): return s.FOLLOWER_STOP
	if id==3:
		if s.bell_ring_ready(): return s.FRAME_START
		if s.raising_bell(): return s.FRAME_SEAT
	return 0.

func workshop_goal(s, id: int, stop: float) -> String:
	update_workshop_times(s,id)
	var lift := "Lift %d%%" % hand_percent(id,s)
	if stop>0: lift += " → %d%%" % roundi(100*stop)
	var text := "%s • %d/%d brass • %s" % [s.NAMES[id],floori(s.brass),s.cost(id),lift]
	if workshop_saved>=.05 and not s.paired_workshops(): text += " • "+duration_text(workshop_saved)+" saved"
	return text

func update_workshop_times(s, id: int, single_wind := false):
	var planned: bool = s.workshop_order==id
	var target: int = s.next_workshop_grip(id) if planned and s.seated[id]>=s.seat_limit(id) else 0
	var slots: int = mini(1,s.wind_slots()) if single_wind else s.wind_slots()
	var hand: float = s.workshop_hand(id)
	var pair: bool = id in [0,1] and s.paired_workshops()
	var key := [id,planned,pair,s.payment_shift,s.payment_from_speed,hand>0,slots,s.queued_winds,s.levels[id],s.drive,s.seated[id],s.accepts_wind(),s.planned_job(),
		s.brass<target,id==1 and mill_offer(s),id==1 and s.brass>=s.cost(0),s.jobs.size(),s.motor_torque(),s.gravity(),s.drag()]
	if workshop_age>=0.1 or workshop_key!=key or s.reserve>workshop_charge:
		workshop_clicks = slots
		workshop_rows = s.workshop_times(id,slots)
		other_finish = []
		pair_saved = Vector2.ZERO
		payment_saved = 0.
		if pair:
			other_finish = s.workshop_times(1-id,slots)
			# Retain the same shafts and spring. Remove just the travel
			# credited to the player's hands from both running lifts.
			if hand>0 or s.workshop_hand(1-id)>0 or s.seated[0]>0:
				var unassisted = s.simulation_copy()
				for k in 2:
					if unassisted.jobs.has(k): unassisted.jobs[k].left += s.workshop_hand(k)
					else: unassisted.seated[k] = 0.
				for k in 2:
					var actual := workshop_rows[0].y if k==id else other_finish[0].y
					var alone: Vector2 = unassisted.simulation_copy().workshop_elapsed(k)
					if k==0: payment_saved = maxf(0.,alone.x-workshop_rows[0].x)
					pair_saved[k] = maxf(0.,alone.y-actual)
		parallel_press = INF
		parallel_mill = INF
		if id==1 and mill_offer(s):
			var parallel = s.simulation_copy()
			if parallel.buy(0) or parallel.plan_workshop(0):
				parallel_mill = parallel.simulation_copy().workshop_elapsed(0).y
				parallel_press = parallel.workshop_elapsed(1).y
		catch_times = Vector2.INF
		if planned and s.workshop_catch():
			var alternative = s.simulation_copy()
			alternative.toggle_workshop_catch()
			catch_times = alternative.workshop_elapsed(id)
		# Keep the same brass, charge, gearing and competing jobs. Remove
		# only the hand travel. Compare each powered option against
		# the same action with that much extra shaft travel remaining.
		workshop_saved = 0.
		powered_savings = Vector3(-1,-1,-1)
		if planned and s.seated[id]>0 and is_finite(workshop_rows[0].y):
			var untouched = s.simulation_copy()
			untouched.seated[id] = 0.
			var finish: float = untouched.workshop_elapsed(id).y
			if is_finite(finish): workshop_saved = maxf(0.,finish-workshop_rows[0].y)
		elif not planned and not pair and hand>0:
			var motor = s.simulation_copy()
			motor.jobs[id].left += hand
			var baseline: Array[Vector2] = motor.workshop_times(id,slots)
			for j in 3:
				var finish := workshop_rows[j].y
				if finish>=0 and is_finite(finish) and is_finite(baseline[j].y):
					powered_savings[j] = maxf(0.,baseline[j].y-finish)
		grip_wait = s.funding_seconds(s.drive,float(target)) if s.brass<target else INF
		workshop_key = key
		workshop_age = 0
		best_workshop_action = s.workshop_advice(workshop_rows)
	workshop_charge = s.reserve

# The next available grip and the fastest finish are different events.
# Keep the countdown visible when a pin obscures the comparison table.
func selector_visible() -> bool:
	var center := selector_center()
	var radius := selector_radius()+5
	var bounds := Rect2(center-Vector2.ONE*radius,Vector2.ONE*2*radius)
	if not Rect2(0,105,1280,599).encloses(bounds) or workshop_area.intersects(bounds): return false
	return not game.ledger and is_same(target(center),"shift")

func mark_selector() -> bool:
	if not selector_visible(): return false
	var center := selector_center()
	var radius := selector_radius()+5
	for side in [0.0,PI]:
		var arc := PackedVector2Array()
		for j in 21:
			var a: float = side+0.07*(j-10)
			arc.append(center+Vector2(cos(a),sin(a)*game.view_sine)*radius)
		draw_polyline(arc,INK,6,true)
		draw_polyline(arc,MINT,2.5,true)
	return true

func workshop_wait(s, id: int, draw_guide := false) -> String:
	update_workshop_times(s,id)
	var target: int = s.next_workshop_grip(id)
	var waiting: bool = s.brass<target
	var part := ("Gold wheel" if s.has_follower(id) else "Outer ring") if waiting else "Power"
	if waiting and s.final_stroke(id): part = "Copper wheel"
	if waiting and s.shutter_stage(id): part = "Shutter"
	if waiting and id==3 and target==s.yoke_price(): part = "Blue handle"
	var eta: float = grip_wait if waiting else workshop_rows[0].x
	var next := part+" in "+duration_text(maxf(0.1,eta)) if is_finite(eta) else "Drive stalled"
	var best := best_workshop_action
	if best:
		var action := "Space ×%d" % workshop_clicks if best==1 else ("X for Torque" if s.drive else "X for Speed")
		var gain := workshop_rows[0].y-workshop_rows[best].y
		if draw_guide and best==1 and not game.winding and not game.placing:
			var knob: Vector2 = game.screen_point(game.island.handle.to_global(game.island.GRIP))
			if is_same(target(knob),"wind") and not workshop_area.has_point(knob):
				crank_guide(s)
				action = "Wind %d clicks" % workshop_clicks if workshop_clicks>1 else "Tap crank"
		if draw_guide and best==2 and mark_selector():
			action = "Tap copper or X for "+("Torque" if s.drive else "Speed")
		if not is_finite(gain): return next+"   •   "+action+" avoids a stall"
		return next+"  •  "+action+"  •  Finish "+duration_text(gain)+" sooner"
	if not is_finite(eta): return "Drive stalled   •   Reduce the load"
	if waiting: return next+"   •   Unlocks at %d brass" % target
	return next+"   •   Starts automatically   •   0 to cancel"

func preview_space(area: Rect2) -> bool:
	var margin := area.grow(8)
	for rect in controls:
		if rect.intersects(margin): return false
	for rect in pins.values():
		if rect.intersects(margin): return false
	for i in 2:
		if margin.grow(900/game.zoom).has_point(game.screen_point(game.mount_point(i))): return false
	return not game.placing or not margin.grow(game.pickup_radius()).has_point(game.pointer)

func preview_first_fit(s):
	if not game.placing and not is_same(target(mouse),"driver"): return
	first_lift_seconds(s)
	var slot := int(s.drive!=game.fit_shift)
	var radius: float = game.fit_shift_radius()
	if radius>0 and not game.fit_passed: ring(game.fit_hub(),radius,MINT)
	reserve_controls()
	var area := Rect2(912,115,344,177)
	if not preview_space(area):
		area.position.x = 24
		if not preview_space(area): return
	workshop_area = area
	var x := area.position.x
	panel(x,115,344,177,INK,EDGE,16)
	label(x+15,143,"Gearmill shaft",19,GOLD,true)
	label(x+230,143,"Undo  [X]" if game.fit_shift else "Shift  [X]",15,MINT,false,100)
	draw_line(Vector2(x+14,155),Vector2(x+330,155),EDGE,1)
	first_lift_table(x,177,slot)
	draw_line(Vector2(x+14,247),Vector2(x+330,247),EDGE,1)
	label(x,274,"Speed halves the torque available to start",14,FAINT,false,344)

func first_lift_table(x: float, top: float, slot: int):
	label(x+25,top,"Drive",14,FAINT)
	label(x+99,top,"Max N·m",14,FAINT,false,80)
	label(x+179,top,"Avg rpm",14,FAINT,false,80)
	label(x+259,top,"Lift time",14,FAINT,false,74)
	for i in 2:
		var y := top+28+i*29
		var tint := MINT if slot==i else WHITE
		if slot==i: draw_circle(Vector2(x+14,y-6),4,MINT,true,-1,true)
		label(x+25,y,"Speed" if i else "Torque",16,tint)
		label(x+99,y,"%.2f"%prime_torque[i],16,tint,false,80)
		label(x+179,y,"%.1f"%prime_rpm[i],16,tint,false,80)
		label(x+259,y,"%.2f s"%prime_times[i],16,tint,false,74)

# Count only travel that has passed the pawl. Queued taps have already
# been saved, and shifting midway must preserve the shaft's prior travel.
func starter_travel(s) -> Vector3:
	var pending: float = game.island.pending_input()
	var input: float = maxf(0.,s.input_angle-pending)
	return Vector3(input/s.Train.INPUT_RATIO,input,maxf(0.,s.output_angle-pending*s.ratio(s.drive)))

func starter_readings(s):
	var area := Rect2(912,115,344,332)
	var gears := gearbox_bounds()
	if area.intersects(gears) or not forecast_clear(area):
		area.position.x = 24
		if area.intersects(gears) or not forecast_clear(area): return
	if not is_finite(first_lift_seconds(s)): return
	workshop_area = area
	var x := area.position.x
	panel(x,115,344,area.size.y,INK,EDGE,16)
	label(x+15,143,"Winding train",19,GOLD,true)
	label(x+230,143,"Shift  [X]",15,MINT,false,100)
	draw_line(Vector2(x+14,155),Vector2(x+330,155),EDGE,1)
	label(x+15,178,"Part",14,FAINT)
	label(x+143,178,"Teeth",14,FAINT,false,90)
	label(x+244,178,"Turned",14,FAINT,false,80)
	var pair: Vector2i = s.PAIRS[int(s.drive)]
	var wind: Vector2i = s.Train.WINDING_TEETH
	var teeth := [str(wind.x),str(wind.y),"%d → %d"%[pair.x,pair.y]]
	var travel := starter_travel(s)
	for i in 3:
		var y := 204+25*i
		var tint := MINT if i==2 else WHITE
		label(x+15,y,["Handwheel","Input pinion","Gearbox"][i],16,tint)
		label(x+143,y,teeth[i],16,tint,false,90)
		label(x+244,y,"%d°"%roundi(rad_to_deg(travel[i])),16,tint,false,80)
	var step: float = rad_to_deg(s.CLICK)
	var input_step: float = step*s.Train.INPUT_RATIO
	var caption := "Per click   %.0f°  →  %.0f°  →  %.0f° shaft"%[step,input_step,input_step*s.ratio(s.drive)]
	if not s.accepts_wind() and not game.island.taps_pending():
		caption = "Speed trades half the torque for more rpm"
	label(x,281,caption,15,GOLD,false,344)
	draw_line(Vector2(x+14,294),Vector2(x+330,294),EDGE,1)
	label(x+15,320,"First Gearmill lift",19,GOLD,true)
	first_lift_table(x,345,int(s.drive))
	label(x,431,"RPM is speed   •   N·m is turning force",14,FAINT,false,344)

static func shaft_status(lines: Vector4, speed: float, show_target := false) -> String:
	if lines.y>=lines.x: return "Stalled" if speed<=0. else "Slowing to a stop"
	var net := lines.x-lines.y+speed*(lines.z-lines.w)
	if speed>0. and absf(net)<.005: return "Steady speed"
	if net>0.: return "Speeding up"
	if not show_target: return "Slowing down"
	# A slowing shaft with torque in reserve is approaching a nonzero
	# equilibrium. This is the target at the current spring charge.
	return "Settling at "+rpm_text((lines.x-lines.y)/(lines.w-lines.z)*60./TAU)

# Torque versus output speed. The dots share the current speed. The
# intersection is the equilibrium for this gear, load and spring charge.
func shaft_graph(x: float, lines: Vector4, speed: float):
	var end := maxf(speed,lines.x/maxf(.000001,-lines.z))
	if end<=0.: return
	# Heavy drums can settle at a fraction of free speed. Scale to
	# the working range while keeping the live cursor on the graph.
	if lines.w>0.:
		var window := (1.5*maxf(lines.x,lines.y)-lines.y)/lines.w
		end = maxf(speed,minf(end,window))
	var peak := maxf(lines.x,lines.y+end*lines.w)
	var floor_nm := minf(lines.y,lines.x+end*lines.z)
	var scale := Vector2(300./end,-68./(peak-floor_nm))
	var zero := Vector2(x+22,274-peak*scale.y)
	var drive := zero+Vector2(0.,lines.x*scale.y)
	var load := zero+Vector2(0.,lines.y*scale.y)
	var slope := Vector2(scale.x,lines.z*scale.y)
	var drag := Vector2(scale.x,lines.w*scale.y)
	if floor_nm<=0.: draw_line(zero,zero+Vector2(300.,0.),EDGE,1.)
	draw_line(drive,drive+slope*end,MINT,2.,true)
	draw_line(load,load+drag*end,GOLD,2.,true)
	var cursor := x+22+speed*scale.x
	draw_line(Vector2(cursor,269),Vector2(cursor,347),WHITE,1.,true)
	draw_circle(drive+slope*speed,5.,MINT,true,-1,true)
	draw_circle(load+drag*speed,3.,GOLD,true,-1,true)
	var steady := (lines.x-lines.y)/(lines.w-lines.z)
	var caption := "Load too high"
	if steady>0.:
		draw_circle(drive+slope*steady,7.,WHITE,false,1.5,true)
		caption = "Steady "+rpm_text(steady*60./TAU)
	label(x+15,367,"0 rpm",14,FAINT)
	if steady>0.: draw_circle(Vector2(x+100,362),5.,WHITE,false,1.5,true)
	label(x+108,367,caption,14,WHITE,false,140)
	label(x+257,367,rpm_text(end*60./TAU),14,FAINT,false,80)

# Use the actual local mesh for speed and the inverse ratio for torque.
# The highlighted row explains the main shaft share left after other loads.
const DRUM_ROW := 44

func drum_readings(s,x: float,regions: Array[int]):
	var selected := regions[0]
	var highest := -1.
	var hover := 0
	draw_line(Vector2(x+14,478),Vector2(x+330,478),EDGE,1)
	label(x+15,499,"Visit drum",14,FAINT)
	label(x+118,499,"rpm",14,FAINT,false,63)
	label(x+182,499,"Max / need   N·m",14,FAINT,false,145)
	var y := 505
	for region in regions:
		var id := region+3
		var slot: int = s.couplings[region-1]
		var need: float = s.lift_weight(id)
		var load: float = need*s.local_ratio(id)
		if slot and load>highest:
			selected = region
			highest = load
		var action := "visit"+str(region)
		panel(x+11,y,322,DRUM_ROW-4,PANEL,EDGE,7,action,true)
		if pins[action].has_point(mouse): hover = region
		var cap: float = s.drum_capacity(region,slot)
		var ink := FAINT if not slot else (MINT if cap>need else CORAL)
		var fmt := "%.2f" if torque_format(cap,need)!="%.3f" else "%.3f"
		label(x+18,y+25,s.REGIONS[region]+"  ›",15,WHITE)
		label(x+118,y+25,"%.2f"%s.lift_rpm(id) if slot else "—",14,ink,false,63)
		var text := (fmt%cap+" / "+fmt%need) if slot else "Clutch open"
		label(x+182,y+25,text,14,ink,false,145)
		y += DRUM_ROW
	if hover: selected = hover
	draw_rect(Rect2(x+11,512+DRUM_ROW*regions.find(selected),3,26),GOLD)
	var slot: int = s.couplings[selected-1]
	if not slot:
		label(x,y+23,"Visit "+s.REGIONS[selected]+" to reconnect the drum",15,GOLD,false,344)
		return
	var cap: float = s.shaft_capacity(s.drive)
	var others: float = s.other_shaft_load(selected)
	var left := maxf(0.,cap-others)
	var teeth: Vector2i = s.Train.LOCAL[slot-1]
	var note := "Other loads use all starting torque"
	if others<.00001:
		var rpm: float = s.speed*s.ratio(s.drive)*60./TAU
		if rpm>0.:
			note = "Shaft %.3f × %d/%d ≈ %.2f rpm"%[rpm,teeth.x,teeth.y,s.lift_rpm(selected+3)]
		else:
			note = "%d → %d teeth   •   Drum speed ×%.2f"%[teeth.x,teeth.y,s.gearing(slot)]
	elif cap>others:
		note = "%.2f − %.2f for other loads = %.2f N·m"%[cap,others,left]
	label(x,y+18,note,14,FAINT,false,344)
	label(x,y+40,"%s   %.2f × %d/%d ≈ %.2f N·m"%[s.REGIONS[selected],left,teeth.y,teeth.x,s.drum_capacity(selected,slot)],15,GOLD,false,344)

# Follow the part under the pointer, falling back to the best time.
func first_lift_focus(s) -> int:
	if game.winding: return 1
	var hit = target(mouse)
	if is_same(hit,"shift"): return 2
	if is_same(hit,"wind"): return 1
	return s.workshop_advice(workshop_rows,.1)

func first_lift_guide(s) -> String:
	if lift_focus==2:
		var action := "Tap copper or X" if mark_selector() else "Press X"
		var mode := "Torque" if s.drive else "Speed"
		var gain := workshop_rows[0].y-workshop_rows[2].y
		var delta := time_difference(gain) if is_finite(gain) else ("Restarts" if gain>0 else "Stall")
		if gain<=0: action = "X"
		return "%s for %s   •   %.1f → %.1f N·m max   •   %s"%[action,mode,s.shaft_capacity(s.drive),s.shaft_capacity(not s.drive),delta]
	if lift_focus==1:
		if not s.wind_slots(): return "Spring full   •   Let the shaft turn"
		var knob: Vector2 = game.screen_point(game.island.handle.to_global(game.island.GRIP))
		var action := "Space"
		if is_same(target(knob),"wind") and not workshop_area.has_point(knob) and Rect2(20,125,1240,560).has_point(knob):
			crank_guide(s)
			ring(knob,15,GOLD)
			action = "Tap crank or Space"
		return action+"   •   "+("Extend the boost" if s.reserve>0 else "+%d%% torque for ½ motor turn"%roundi(100*s.spring_assist()))
	return "Keep this gear   •   Hover over copper or the crank to compare"

func first_lift_choices(s,x: float):
	update_workshop_times(s,0,true)
	draw_line(Vector2(x+14,267),Vector2(x+330,267),EDGE,1)
	var best: int = s.workshop_advice(workshop_rows,.1)
	lift_focus = first_lift_focus(s)
	var actions := ["Finish in","Wind once","Torque [X]" if s.drive else "Speed [X]"]
	for i in 3:
		var left := x+7+110*i
		var seconds := workshop_rows[i].y
		var text := "%.2f s"%seconds if is_finite(seconds) else "Stall"
		if seconds<0.: text = "At limit"
		var tint := MINT if best==i and i>0 else WHITE
		var marked := i==lift_focus and i>0
		if marked: draw_line(Vector2(left+14,326),Vector2(left+96,326),GOLD,2,true)
		label(left,291,actions[i],15,GOLD if marked else FAINT,false,110)
		label(left,317,text,17,tint,true,110)

func shaft_readings(s):
	var area := Rect2(912,115,344,373 if game.inspecting else 154)
	var regions: Array[int] = []
	if game.inspecting:
		for region in range(1,6):
			if s.jobs.has(region+3): regions.append(region)
		# Full inspector first, then the shaft alone at tight camera angles.
		var gears := gearbox_bounds()
		while true:
			area.size.y = 373+(70+DRUM_ROW*regions.size() if regions else 0)
			area.position.x = 912
			if area.intersects(gears) or not forecast_clear(area): area.position.x = 24
			if not area.intersects(gears) and forecast_clear(area): break
			if not regions: return
			regions.clear()
	else:
		var mount: Vector2 = game.screen_point(game.mount_point(0))
		var extended := Rect2(area.position,Vector2(344,222))
		if not extended.grow(900/game.zoom).has_point(mount) and forecast_clear(extended):
			area = extended
		elif area.grow(900/game.zoom).has_point(mount) or not forecast_clear(area): return
	workshop_area = area
	var x := area.position.x
	panel(x,115,344,area.size.y,INK,EDGE,16)
	label(x+15,143,"Main shaft" if game.inspecting else "Gearmill shaft",19,GOLD,true)
	label(x+230,143,"Shift  [X]",15,MINT,false,100)
	draw_line(Vector2(x+14,155),Vector2(x+330,155),EDGE,1)
	var motor: float = s.speed*60./TAU
	var shaft: float = motor*s.ratio(s.drive)
	label(x+15,182,"Motor   "+rpm_text(motor),16,WHITE)
	label(x+167,182,"→   Shaft   "+rpm_text(shaft),16,MINT)
	var lines: Vector4 = s.shaft_lines()
	var speed: float = s.speed*s.ratio(s.drive)
	var live := lines.x+speed*lines.z
	var demand := lines.y+speed*lines.w
	var status := shaft_status(lines,speed,true)
	var hint := "Speed 2:1   •   Twice motor rpm, half torque" if s.drive else "Torque 1:1   •   Shaft matches motor rpm"
	if lines.y>=lines.x and s.drive and s.shaft_capacity(false)>lines.y:
		hint = "Shift to Torque [X] for %.2f N·m at rest"%s.shaft_capacity(false)
	elif live < -.005: status = "Motor braking"
	draw_circle(Vector2(x+20,203),5.,MINT,true,-1,true)
	label(x+32,209,"Drive  %.2f N·m"%live,15,MINT)
	draw_circle(Vector2(x+180,203),3.,GOLD,true,-1,true)
	label(x+190,209,"Load  %.2f N·m"%demand,15,GOLD)
	label(x+15,233,"Max  %.2f N·m"%lines.x,15,WHITE)
	label(x+140,233,status,15,CORAL if lines.y>=lines.x else WHITE,false,193)
	label(x,256,hint,14,FAINT,false,344)
	if not game.inspecting:
		if area.size.y>154: first_lift_choices(s,x)
		return
	shaft_graph(x,lines,speed)
	draw_line(Vector2(x+14,378),Vector2(x+330,378),EDGE,1)
	label(x+15,401,"Teeth",14,FAINT)
	label(x+109,401,"Max N·m",14,FAINT,false,86)
	label(x+199,401,"Steady shaft",14,FAINT,false,138)
	for i in 2:
		var teeth: Vector2i = s.PAIRS[i]
		var rpm: float = s.steady_speed(bool(i))*s.ratio(bool(i))*60./TAU
		var color := MINT if bool(i)==s.drive else WHITE
		var y := 431+30*i
		label(x+15,y,"%d → %d"%[teeth.x,teeth.y],16,color)
		label(x+109,y,"%.2f"%s.shaft_capacity(bool(i)),16,color,false,86)
		label(x+199,y,rpm_text(rpm) if rpm>0. else "Stall",16,color if rpm>0. else CORAL,false,138)

	if regions: drum_readings(s,x,regions)

# Reuse the same simulated handoffs as the site cards. Rows stay in
# geographic order (mill first, then works) as funding changes.
func sunwheel_times(s,onward = null,gears := []) -> Array[Vector2]:
	var rows: Array[Vector2] = []
	if not s.sunwheel_choice(): return rows
	var legs := {}
	for first in 2:
		var lift: Array[Vector2] = s.workshop_preview(first,legs,onward,null,gears)
		if s.levels[1]:
			rows.append(Vector2(lift[0].y,lift[1].y) if lift.size()==2 else Vector2(INF,INF))
		else:
			for second in range(1-first,2):
				rows.append(legs.get(second,Vector2(INF,INF)))
	return rows

# Forecast once for both roofs and the comparison panel. Opening a
# different hover preview must not invalidate the long district replay.
func refresh_routes(s,extend: bool):
	var fast := fitting_speed(s)
	var key := [s.get_instance_id(),extend,s.drive,s.levels[1],fast,s.seated[0],s.seated[1],
		s.queued_winds,s.spring_burst,s.motor_torque(),s.brass>=s.cost(0),s.brass>=s.cost(1)]
	if route_key==key and route_age<.10: return
	onward_times.clear()
	route_times = sunwheel_times(s,onward_times if extend else null,[fast])
	route_rewards = s.sunwheel_outcomes(fast)
	route_key = key
	route_age = 0.

func roof_arrivals(s,site: int) -> Vector2:
	if route_times.size()!=2 or onward_times.size()!=2: return Vector2.INF
	return Vector2(route_times[site][int(fitting_speed(s))],onward_times[site].y)

func arrival_text(place: int,seconds: float) -> String:
	var name := "Sunwheel" if place==0 else "Skyport"
	if not is_finite(seconds): return name+" —"
	return name+" "+duration_text(seconds).replace(" ","")

# Use the same outboard labels while carrying. Only idle labels can
# receive input. A drop always has to land on the physical fitting.
func choice_cue(s,i: int) -> bool:
	var point: Vector2 = game.screen_point(game.mount_point(i))
	if not Rect2(10,120,1260,574).has_point(point): return false
	var other: Vector2 = game.screen_point(game.mount_point(1-i))
	# Travel around the drive as the camera orbits. Use coplanar feet
	# to find the outward direction even when a roof passes above a socket.
	var radial: Vector2 = game.screen_point(s.PLOTS[i])-game.screen_point(s.PLOTS[1-i])
	radial = (radial/Vector2(1,game.view_sine)).normalized()
	var gap: float = game.placement_axes(i).x+10
	# Fade at the edge-on crossover instead of sliding a price across
	# the drive. Keep each card on the outside of its own workshop.
	var opacity := snappedf(smoothstep(.045,.30,absf(radial.x)),.05)
	if opacity<=0.: return false
	var reach := gap+163.+205.*(1.-absf(radial.x))
	var offset := Vector2(signf(radial.x)*reach,44. if s.levels[1] else 0.)
	var bench: bool = s.bench_choice()
	var compare: bool = not bench and s.levels[1]==1
	var height := 101 if compare else 73 if bench or s.levels[1] else 50
	var box := Rect2(point+offset-Vector2(118,height*.5),Vector2(236,height))
	box.position = box.position.clamp(Vector2(10,105),Vector2(1034,704-height))
	var count := controls.size()
	for site in [point,other]:
		var extent := Vector2(gap-6,(gap-6)*game.view_sine)
		controls.append(Rect2(site-extent,extent*2))
	if game.placing:
		for cue in choice_cues.values(): controls.append(cue.rect.grow(8))
	box = place_pin(box,i,point,0)
	controls.resize(count)
	if not box.has_area() or workshop_area.intersects(box.grow(8)): return false
	if game.placing and box.grow(game.pickup_radius()+8).has_point(game.pointer): return false
	var end := point.clamp(box.position,box.end)
	var start := point.move_toward(end,game.drop_radius(i,end-point)+6.)
	var lines := workshop_pin(s,i).split("\n")
	var title := lines[0]
	var detail := lines[1]
	var color := Color(GOLD if s.brass>=s.cost(i) else MINT,opacity)
	var output := ""
	if bench:
		var fast := fitting_speed(s)
		var result: Vector2 = s.bench_output(i,fast)
		var gain: float = result.x-s.branch_rate(0,fast)
		var torque_gain: float = result.y-s.stall_torque()/s.ratio(fast)
		output = "+%s brass/s  ·  "%amount(gain)+("+%s N·m"%amount(torque_gain) if i==0 else "Same torque")
	elif s.levels[1]:
		var fast := fitting_speed(s)
		var gain: float = s.gain(i,fast)
		output = "+%s brass/s  ·  %s"%[amount(gain),"+%s N·m"%amount(s.MILL_TORQUE/s.ratio(fast)) if i==0 else "Forge gear"]
		detail = "Stamp brass or lift faster" if i==0 else "+15%% brass or +%s N·m"%amount(s.GEAR_TORQUE/s.ratio(fast))
	choice_cues[i] = {"rect":box,"text":title,"detail":detail,"output":output}
	draw_line(start,end,Color(INK,opacity),6,true)
	draw_line(start,end,color,2,true)
	draw_circle(start,4,color,true,-1.,true)
	panel(box.position.x,box.position.y,236,height,Color(INK,opacity),color,14,null if game.placing else i,true)
	label(box.position.x,box.position.y+20,title,18,color,true,236)
	if output: label(box.position.x,box.position.y+42,output,16,Color(WHITE,opacity),false,236)
	label(box.position.x,box.position.y+(63 if output else 40),detail,15,Color(FAINT if bench else WHITE,opacity),false,236)
	if compare:
		refresh_routes(s,true)
		var times := roof_arrivals(s,i)
		var rival := roof_arrivals(s,1-i)
		choice_cues[i].times = times
		var x := box.position.x
		var y := box.position.y
		draw_line(Vector2(x+10,y+71),Vector2(x+226,y+71),Color(EDGE,opacity),1)
		for k in 2:
			var text := arrival_text(k,times[k])
			var best := times[k]<rival[k] and text!=arrival_text(k,rival[k])
			var px := 14
			while px>11 and ThemeDB.fallback_font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>110: px -= 1
			label(x+4+k*114,y+91,text,px,Color(MINT if best else FAINT,opacity),false,114)
	return true

# Compare the best ordering for each outcome in the selected drive.
# A second press can delay Sunwheel yet bring Skyport forward.
func fitting_speed(s) -> bool:
	return s.drive!=(game.placing and game.fit_shift)

func route_lead(s,skyport: bool) -> String:
	var rows := onward_times if skyport else route_times
	if rows.size()!=3-s.levels[1]: return ""
	var column := 1 if skyport else int(fitting_speed(s))
	var mixed := INF
	for i in rows.size()-1: mixed = minf(mixed,rows[i][column])
	var presses: float = rows.back()[column]
	if not is_finite(mixed) or not is_finite(presses): return ""
	var place := "Skyport" if skyport else "Sunwheel"
	var delta := roundi(absf(mixed-presses))
	if not delta: return place+"   •   Less than a second apart"
	var path := "Gearmill 3" if s.levels[1] else "Both sites"
	if presses<mixed: path = "Brassworks 2" if s.levels[1] else "Brassworks twice"
	return "%s   •   %s ~%d s sooner"%[path,place,delta]

func preview_sunwheel(s):
	var width := 300 if s.levels[1] else 375
	var area := Rect2(1257-width,107,width,188 if s.levels[1] else 214)
	if game.placing: reserve_controls()
	if not preview_space(area):
		area.position.x = 23
		if not preview_space(area):
			area = Rect2(1257-width,107,width,140 if s.levels[1] else 168)
			if not preview_space(area): area.position.x = 23
			if not preview_space(area): return
	var expanded := area.size.y>168
	# A built press brings its socket up toward the panel. Spread its
	# two options across the top so the entire roof stays reachable.
	var wide := Rect2(581,107,676,126) if s.levels[1] else Rect2(734,107,523,214)
	if not preview_space(wide): wide.position.x = 23
	var extend := preview_space(wide)
	var flat: bool = extend and s.levels[1]==1
	if extend:
		area = wide
		width = int(area.size.x)
	var fast := fitting_speed(s)
	refresh_routes(s,extend or s.levels[1]==1)
	preview_key = ["routes"]
	workshop_area = area
	var x := area.position.x
	var top_y := area.position.y
	panel(x,top_y,width,area.size.y,INK,EDGE,16)
	label(x+15,top_y+27,"Routes" if extend else ("Sunwheel" if s.levels[1] else "Time to Sunwheel"),18,GOLD,true)
	var column := x+width-168-(148 if extend else 0)
	label(column,top_y+27,("Sunwheel · Undo [X]" if game.fit_shift else "Sunwheel · Shift [X]") if extend else ("Speed" if fast else "Torque")+"   ·   Shift  [X]",15,MINT,false,152)
	if extend:
		label(column+152,top_y+27,("Speed" if fast else "Torque")+" + Reduction",14,MINT,false,148)
		label(column+152,top_y+52,"Windmill lift",12,FAINT,false,74)
		label(column+226,top_y+52,"Skyport",14,FAINT,false,74)
	if not game.placing: mark_selector()
	if flat:
		label(x+15,top_y+52,"Fit either",14,FAINT)
		label(x+130,top_y+52,"Brass",14,FAINT,false,60)
		label(x+194,top_y+52,"Base N·m",14,FAINT,false,76)
		label(x+270,top_y+52,"Brass/s",14,FAINT,false,84)
	else:
		label(x+15,top_y+52,"Fit in order" if not s.levels[1] else "Fit either",14,FAINT)
	for j in 2:
		label(column+76*j,top_y+52,"Speed" if j else "Torque",14,GOLD if j==int(fast) else FAINT,false,76)
	draw_line(Vector2(x+13,top_y+61),Vector2(x+width-13,top_y+61),EDGE,1)
	var names := ["Gearmill 3","Brassworks 2"] if s.levels[1] else ["Gearmill → Brassworks","Brassworks → Gearmill","Brassworks twice"]
	var best := INF
	for pair in route_times: best = minf(best,minf(pair.x,pair.y))
	for i in route_times.size():
		var last := i==route_times.size()-1
		var y := top_y+86+26*i
		if flat:
			var reward := route_rewards[i]
			label(x+130,y,"%d"%reward.x,15,GOLD,true,60)
			label(x+194,y,"%.0f"%reward.y,15,MINT,false,76)
			label(x+270,y,"%.2f"%reward.z,15,MINT,false,84)
		elif expanded:
			y += 60 if last else 26
			if i==0 or last:
				var reward := route_rewards[int(last)]
				if last: draw_line(Vector2(x+13,y-46),Vector2(x+width-13,y-46),EDGE,1)
				label(x+15,y-25,"%d brass"%reward.x,15,GOLD,true)
				label(x+89,y-25,"%.0f N·m max    ·    %.2f brass/s"%[reward.y,reward.z],14,MINT,false,width-96)
		label(x+15,y,names[i],15,WHITE)
		for j in 2:
			var t := route_times[i][j]
			var tint := MINT if t<=best+.05 else WHITE
			label(column+76*j,y,duration_text(t) if is_finite(t) else "Stall",15,tint if is_finite(t) else CORAL,false,76)
		if extend and onward_times.size()==route_times.size():
			for j in 2:
				var value := onward_times[i][j]
				var top := INF
				for outcome in onward_times: top = minf(top,outcome[j])
				var tint := MINT if value<=top+.05 else WHITE
				label(column+152+74*j,y,duration_text(value) if is_finite(value) else "Stall",15,tint if is_finite(value) else CORAL,false,74)

var dock_times: Array[Vector2] = []

func preview_dock(s):
	var area := Rect2(23,107,376,153)
	if game.placing: reserve_controls()
	if not preview_space(area):
		area.position.x = 881
		if not preview_space(area): return
	var key := ["dock",s.drive,s.bank_stop(),s.twin_press,s.queued_winds,s.seated[0],s.seated[1],s.levels[0],s.levels[1]]
	if preview_age>=.25 or key!=preview_key:
		dock_times.clear()
		for site in 2:
			dock_times.append(Vector2(s.dock_quote(site,false),s.dock_quote(site,true)))
		preview_age = 0.
		preview_key = key
	workshop_area = area
	var x := area.position.x
	panel(x,107,376,153,INK,EDGE,16)
	label(x+15,134,"Skyport in",17,GOLD,true)
	for gear in 2:
		var col := x+209+gear*76
		label(col,134,"Speed" if gear else "Torque",15,MINT if gear==int(s.drive) else FAINT,false,76)
		for site in 2:
			var t := dock_times[site][gear]
			var best := t<dock_times[1-site][gear]
			label(col,170+site*30,duration_text(t) if is_finite(t) else "Stall",15,MINT if best else WHITE,false,76)
	draw_line(Vector2(x+14,144),Vector2(x+362,144),EDGE,1)
	label(x+150,134,"Brass",15,FAINT,false,58)
	for site in 2:
		var total: int = s.cost(site)+s.COSTS[2]+(s.JACK_PRICE if site==0 else 0)
		label(x+150,170+site*30,str(total),15,GOLD,false,58)
	label(x+15,170,"Via Gearmill 4",15,WHITE)
	label(x+15,200,"Via Brassworks 2",15,WHITE)
	var hint := "Trace a roof to the Skyport for both orders"
	if game.dock_via>=0: hint = dock_reward(s,game.dock_via)
	label(x,232,hint,14,FAINT,false,376)

func opening_arrow(first: int, linked: bool):
	var a: Vector2 = game.screen_point(game.mount_point(first))
	var b: Vector2 = game.screen_point(game.mount_point(1-first))
	var axis := a.direction_to(b)
	var gap: float = maxf(game.bearing_radius(),game.placement_axes(0).x)+12
	if a.distance_to(b)<2*gap+32: return
	var tint := GOLD if linked else MINT
	var start := a+axis*gap
	var end := b-axis*gap
	draw_line(start,end,INK,8,true)
	if linked:
		draw_line(start,end,tint,3,true)
		if start.distance_to(end)>106:
			for i in 2:
				var at := start+axis*17 if not i else end-axis*17
				if not Rect2(20,124,1240,556).has_point(at) or workshop_area.grow(18).has_point(at): continue
				draw_circle(at,16,INK,true,-1,true)
				draw_circle(at,14,tint,false,2,true)
				label(at.x-14,at.y+6,str(i+1),17,tint,true,28)
			end -= axis*35
	else: draw_dashed_line(start,end,tint,3,10,true,true)
	var head := PackedVector2Array([end-axis*13+axis.orthogonal()*7,end,end-axis*13-axis.orthogonal()*7])
	draw_polyline(head,INK,7,true)
	draw_polyline(head,tint,3,true)

var supplier_times := []
var supplier_later := {}

func supplier_comparison(s,site: int,x: float):
	var after: bool = game.supplier_step>=0
	var final: bool = s.projects[1]==2
	var roof: String = s.NAMES[site]+" "+str(s.levels[site]+1)
	label(x+15,136,roof+"   •   %d brass"%s.cost(site),18,GOLD,true)
	label(x+218,136,"Switch order [Q]",16,MINT,true,178)
	label(x+15,163,"Pay first",15,FAINT)
	label(x+139,163,"Roof",15,FAINT,false,76)
	label(x+215,163,s.job_name(5),15,FAINT,false,179 if final else 100)
	if not final: label(x+315,163,"Orrery",15,FAINT,false,79)
	for row in 2:
		var active := bool(row)==after
		var y := 191+32*row
		var tint := GOLD if active else WHITE
		if active: panel(x+8,y-20,388,28,Color("14433f"),MINT,8)
		label(x+15,y,roof if not row else "Starwatch",15,tint,true)
		var times: Vector3 = supplier_later[site] if row else supplier_times[site]
		label(x+139,y,production.gears.span(self,times.x),15,tint,false,76)
		label(x+215,y,production.gears.span(self,times.y),15,tint,false,179 if final else 100)
		if not final: label(x+315,y,production.gears.span(self,times.z),15,tint,false,79)
	label(x,264,"Finish times from now   •   Both orders automatic",15,MINT,false,404)

var mill_rescue := ""

# Only recommend the second mill if both upgrades can actually turn
# before the stalled drum stops the workshop shaft.
func star_mill_rescue(s) -> String:
	var low = s.simulation_copy()
	if low.projects[1]==0: low.queue_star(1)
	elif low.jobs.has(5): low.fit(2,1)
	elif low.order==2: low.stage(2,1)
	var path: Array = low.star_times()
	var reduction: bool = path.size()==3-s.projects[1] and is_finite(path.back())
	var trial = s.simulation_copy()
	if trial.supply_star(0):
		var first: Vector2 = trial.workshop_elapsed(0)
		if is_finite(first.y) and trial.star_supplier(0) and is_finite(trial.supply_schedule(0).z):
			var target := "Gearmill %d"%[trial.levels[0]+1]
			return "Reach "+target+" or use free Reduction" if reduction else "Upgrade again to "+target
	return "Still stalls   •   Use free Reduction in Starwatch" if reduction else "Still stalls   •   Check Starwatch drive"

func preview_star_mill(s,area: Rect2):
	var key := ["star-mill",s.get_instance_id(),s.projects[1],s.levels.duplicate(),s.drive,s.jobs.keys(),s.order,s.ordered_slot,s.couplings[1],s.star_pair(),s.brass>=s.cost(0),s.seated[0]]
	if preview_age>=.25 or key!=preview_key:
		var times: Array = s.star_times()
		supplier_times = [Vector3(0,0,times.back()),s.supply_schedule(0)]
		mill_rescue = "" if is_finite(supplier_times[1].z) else star_mill_rescue(s)
		preview_age = 0.
		preview_key = key
	workshop_area = area
	var x := area.position.x
	panel(x,109,404,176,INK,EDGE,16)
	label(x+15,137,"Gearmill %d   •   %d brass"%[s.levels[0]+1,s.cost(0)],18,GOLD,true)
	label(x+206,137,"+%d N·m motor"%s.MILL_TORQUE,16,MINT,true,185)
	for i in 3:
		label(x+110+i*94,163,["Base shaft","Mill ready","Orrery"][i],15,FAINT,false,94)
	for i in 2:
		var y := 191+32*i
		var times: Vector3 = supplier_times[i]
		if i: panel(x+8,y-20,388,28,Color("14433f"),MINT,8)
		label(x+15,y,"Fit mill" if i else "Keep drive",15,GOLD if i else WHITE,true)
		label(x+110,y,"%.1f N·m"%((s.stall_torque()+s.MILL_TORQUE*i)/s.ratio(s.drive)),15,WHITE,false,94)
		label(x+204,y,production.gears.span(self,times.x) if i else "—",15,WHITE,false,94)
		label(x+298,y,production.gears.span(self,times.z),15,MINT if times.z<supplier_times[1-i].z else WHITE,true,94)
	var rate: float = s.branch_rate(0,s.drive)
	var note := "Same load   •   %.1f → %.1f brass/s"%[rate,rate+s.gain(0)]
	if mill_rescue: note = mill_rescue
	if game.supplier_step>=0: note = "Press Q to leave the Bell queue before fitting"
	label(x,264,note,15,MINT,false,404)

func preview_supplier(s):
	reserve_controls()
	var area := Rect2(23,109,404,176)
	var picked: int = game.mount_at(game.pointer)
	var clear := false
	for x in [23,853,438]:
		area.position.x = x
		if preview_space(area) and not area.grow(game.drop_radius(2,Vector2.ZERO)+10).has_point(game.screen_point(game.mount_point(2))):
			clear = true
			break
	if not clear: return
	if picked==0 and s.star_supplier(0):
		preview_star_mill(s,area)
		return
	if not s.star_supplier(1): return
	var key := ["supplier",s.get_instance_id(),s.levels[0],s.projects[1],s.levels[1],s.levels[2],s.drive,s.twin_press,s.jobs.keys(),s.order,s.ordered_slot,s.couplings[1],s.star_pair(),s.brass>=s.cost(1),s.brass>=s.cost(2)]
	if preview_age>=.25 or key!=preview_key:
		var times: Array = s.star_times()
		supplier_times = [Vector3(0,0,times.back() if times else INF),s.supply_schedule(1),s.supply_schedule(2)]
		supplier_later.clear()
		preview_age = 0.
		preview_key = key
	workshop_area = area
	var x := area.position.x
	panel(x,109,404,176,INK,EDGE,16)
	if s.order==2 and picked in [1,2]:
		if not supplier_later.has(picked): supplier_later[picked] = s.supply_schedule(picked,true)
		supplier_comparison(s,picked,x)
		return
	label(x+15,137,"Bell supply   ·   brass",18,GOLD,true)
	label(x+207,137,"Built in",15,WHITE,false,91)
	label(x+298,137,"Orrery",15,WHITE,false,94)
	draw_line(Vector2(x+15,147),Vector2(x+389,147),EDGE,2)
	for site in 3:
		var y := 171+29*site
		var tint := GOLD if picked==site and site else WHITE
		var name := "No upgrade" if not site else "%s %d   ·   %d"%[s.NAMES[site],s.levels[site]+1,s.cost(site)]
		var times: Vector3 = supplier_times[site]
		label(x+15,y,name,16,tint)
		label(x+207,y,("—" if not site else production.gears.span(self,times.x)),15,tint,false,91)
		label(x+298,y,production.gears.span(self,times.z),16,MINT if times.z<supplier_times[0].z else tint,true,94)
	draw_line(Vector2(x+15,242),Vector2(x+389,242),EDGE,1)
	label(x,269,"Press 4 casts bearings   •   Skyport 3 flies cargo",15,MINT,false,404)

var roof_times: Array[Vector2] = []

func preview_space_for_tag(tag: Rect2) -> bool:
	if workshop_area.intersects(tag) or tag.grow(10).has_point(game.pointer): return false
	for cue in choice_cues.values():
		if cue.rect.intersects(tag): return false
	for i in 2:
		if tag.grow(900/game.zoom).has_point(game.screen_point(game.mount_point(i))): return false
	return true

# Compare identical purchases at both ratios while the player is still
# holding the gear. The far column follows Reduction through Sunwheel.
func preview_roof_fit(s,id: int) -> bool:
	reserve_controls()
	var area := Rect2()
	for corner in [Vector2(796,107),Vector2(23,107),Vector2(796,523),Vector2(23,523)]:
		var box := Rect2(corner,Vector2(461,171))
		if preview_space(box):
			area = box
			break
	if not area.has_area(): return false
	var key := ["roof",id,s.drive,s.seated[id],s.queued_winds,s.motor_torque(),s.brass>=s.cost(id)]
	if preview_age>=.1 or key!=preview_key:
		roof_times.clear()
		preview_rows = s.workshop_preview(id,{},roof_times,null,[false,true])
		preview_age = 0.
		preview_key = key
	if preview_rows.size()!=2 or roof_times.size()!=2: return false
	workshop_area = area
	var x := area.position.x
	var y := area.position.y
	panel(x,y,461,171,INK,EDGE,16)
	label(x+15,y+27,"%s %d   •   %d brass"%[s.NAMES[id],s.levels[id]+1,s.cost(id)],18,GOLD,true)
	label(x+320,y+27,"Undo shift [X]" if game.fit_shift else "Shift on fit [X]",15,MINT,false,130)
	label(x+15,y+54,"Drive",14,FAINT)
	for j in 5:
		label(x+85+j*73,y+54,["N·m","Brass/s","Funds","Sunwheel","Skyport"][j],14,FAINT,false,73)
	draw_line(Vector2(x+12,y+62),Vector2(x+449,y+62),EDGE,1)
	for j in 2:
		var on := j==int(fitting_speed(s))
		var tint := MINT if on else WHITE
		var line := y+86+32*j
		if on: panel(x+8,line-21,445,30,Color("14433f"),MINT,8)
		label(x+15,line,"Speed" if j else "Torque",16,tint,true)
		var result: Vector2 = s.bench_output(id,bool(j))
		label(x+85,line,amount(result.y),16,tint,false,73)
		label(x+158,line,"%.2f"%result.x,16,tint,false,73)
		var times := [preview_rows[j].x,preview_rows[j].y,roof_times[j].y]
		for k in 3:
			var t: float = times[k]
			label(x+231+k*73,line,"Now" if t==0. else duration_text(t) if is_finite(t) else "Stall",15,tint,false,73)
	label(x,y+154,"Base output after fitting   •   Skyport via Reduction",15,FAINT,false,461)
	return true

var bell_quotes := {}
var bell_direct := {}

func preview_bell_routes(s):
	reserve_controls()
	var bell: Vector2 = game.bell_target()
	if game.bell_mill:
		var mill: Vector2 = game.screen_point(game.mount_point(0))
		var r: float = game.bearing_radius()
		ring(mill,r,GOLD)
		for site in [1,2]:
			if game.bell_via and site!=game.bell_via: continue
			var spindle: Vector2 = game.screen_point(game.mount_point(site))
			if spindle.distance_to(mill)>2*r+40:
				fit_arrow(PackedVector2Array([mill.move_toward(spindle,r+6),spindle.move_toward(mill,r+6)]),true)
			ring(spindle,r,GOLD if game.bell_via else MINT)
	if bell.is_finite():
		var radius: float = game.bell_radius()
		var tint := GOLD if game.bell_drop(game.pointer) else MINT
		var roof: Vector2 = game.screen_point(game.mount_point(game.bell_via))
		var edge := roof.move_toward(bell,game.bearing_radius()+5)
		if edge.distance_to(bell)>radius+15:
			fit_arrow(PackedVector2Array([edge,bell.move_toward(roof,radius+4)]),true)
		ring(bell,radius,tint)
		panel(bell.x-62,bell.y-radius-30,124,27,INK,tint,10)
		label(bell.x-62,bell.y-radius-11,"Great Bell",16,tint,true,124)
	var area := Rect2(23,107,424,186)
	var visible_area := false
	for x in [23,833,428]:
		area.position.x = x
		if not preview_space(area): continue
		if area.grow(game.bearing_radius()+6).has_point(game.screen_point(game.mount_point(2))): continue
		if bell.is_finite() and area.grow(game.bell_radius()+32).has_point(bell): continue
		visible_area = true
		break
	if not visible_area: return
	var key := ["bell",game.bell_mill,s.get_instance_id(),s.levels.duplicate(),s.drive,s.twin_press,s.queued_winds,s.motor_torque(),s.seated.duplicate(),s.bridge_gears.duplicate(),s.press_cam]
	if preview_age>=.25 or key!=preview_key:
		preview_key = key
		preview_age = 0.
		for site in [1,2]:
			bell_direct[site] = s.bell_quote(site,s.drive)
			bell_quotes[site] = s.bell_quote(site,s.drive,true) if game.bell_mill else bell_direct[site]
	workshop_area = area
	var x := area.position.x
	panel(x,107,424,186,INK,EDGE,16)
	var heading := "Through the Great Bell"
	if game.bell_mill: heading = "Mill first   •   +%s N·m shaft"%amount(s.MILL_TORQUE/s.ratio(s.drive))
	label(x+14,135,heading,18,GOLD,true)
	label(x+246,135,("Speed" if s.drive else "Torque")+"   •   Shift [X]",15,MINT,false,168)
	label(x+14,161,"Supplier",15,FAINT)
	label(x+158,161,"Total brass",15,FAINT,false,88)
	label(x+246,161,"Bell in",15,FAINT,false,84)
	label(x+330,161,"Brass/s",15,FAINT,false,84)
	for site in [1,2]:
		var y: int = 160+site*35
		var result: Dictionary = bell_quotes[site]
		var selected: bool = game.bell_via==site
		if selected: panel(x+8,y-23,408,32,Color("14433f"),MINT,9)
		var tint := GOLD if selected else WHITE
		label(x+14,y,"Brassworks 4" if site==1 else "Skyport 3",16,tint,true)
		label(x+158,y,str(result.cost),16,tint,false,88)
		label(x+246,y,production.gears.span(self,result.finish),16,MINT if result.finish<bell_quotes[3-site].finish else tint,false,84)
		label(x+330,y,"%.1f"%result.output,16,MINT if result.output>bell_quotes[3-site].output else tint,false,84)
	var reward := "Bearings halve drag   •   Airlifts halve weight"
	if game.bell_via==1: reward = "Free bearings halve friction on one lift"
	if game.bell_via==2: reward = "Paid airlifts halve the weight of a heavy lift"
	label(x,258,reward,15,MINT,false,424)
	var detail := "Trace supplier → Bell   •   Pay at each start"
	if game.bell_mill:
		var a: String = production.gears.span(self,bell_direct[1].finish)
		var b: String = production.gears.span(self,bell_direct[2].finish)
		detail = "Without mill   •   Brassworks "+a+"   •   Skyport "+b
	elif game.bell_mill_grip().is_finite():
		detail = "Touch Gearmill first for +%s N·m   •   %d brass"%[amount(s.MILL_TORQUE/s.ratio(s.drive)),s.cost(0)]
	label(x,280,detail,14,WHITE,false,424)

func order_benefit(s,first: int) -> String:
	if s.levels[1]: return "Open Sunwheel" if first else "+%s N·m motor"%amount(s.MILL_TORQUE)
	return "Save 12 brass" if first else "Unlock Burst"

func preview_orders(s,first: int) -> bool:
	reserve_controls()
	var box := Rect2()
	for corner in [Vector2(801,107),Vector2(23,107),Vector2(801,476),Vector2(23,476)]:
		var option := Rect2(corner,Vector2(456,214))
		if covers_path(option.grow(20),game.screen_point(game.mount_point(0)),game.screen_point(game.mount_point(1))): continue
		if preview_space(option):
			box = option
			break
	if not box.has_area(): return false
	var fast: bool = s.drive!=game.fit_shift
	var key := ["orders",fast,s.levels[1],s.twin_press,s.queued_winds,s.motor_torque(),s.seated[0],s.seated[1],s.brass>=s.cost(0),s.brass>=s.cost(1)]
	if key!=preview_key or preview_age>=.2:
		mill_alternative.clear()
		order_rows = s.bench_orders(fast,mill_alternative)
		preview_key = key
		preview_age = 0.
	if order_rows.size()!=2: return false
	workshop_area = box
	var x := box.position.x
	var y := box.position.y
	panel(x,y,456,214,INK,EDGE,16)
	label(x+16,y+29,"Order both",19,GOLD,true)
	label(x+151,y+28,"Swap [Q]",16,MINT,false,132)
	label(x+283,y+28,"Speed [X]" if fast else "Torque [X]",16,MINT,false,154)
	draw_line(Vector2(x+14,y+40),Vector2(x+442,y+40),EDGE,1)
	label(x+16,y+64,"Build first",15,FAINT)
	var headers := ["Cost","Torque","Sunwheel","Brass 60 s"] if s.levels[1] else ["Cost","First up","Both up","Brass 60 s"]
	for j in 4: label(x+118+81*j,y+64,headers[j],14,FAINT,false,81)
	for i in 2:
		var row := order_rows[i]
		var baseline := y+94+i*34
		if i==first: panel(x+8,baseline-22,440,30,Color("14433f"),MINT,9)
		var tint := GOLD if i==first else WHITE
		label(x+16,baseline,s.NAMES[i],16,tint,true)
		label(x+118,baseline,str(s.opening_price(i)),16,tint,false,81)
		for j in 2:
			var time: float = row[1-j if s.levels[1] and i else j]
			var value := duration_text(time) if is_finite(time) else "Stall"
			label(x+199+81*j,baseline,value,15,tint,false,81)
		label(x+361,baseline,amount(row.z),15,tint,false,81)
	draw_line(Vector2(x+14,y+148),Vector2(x+442,y+148),EDGE,1)
	var mill := order_rows[first].x if first==0 else order_rows[first].y
	var torque := "Stall   •   Try Torque [X]"
	if is_finite(mill) and order_rows[first].w>0:
		torque = "Shaft   •   %.1f → %.1f N·m max in %s"%[s.stall_torque()/s.ratio(fast),order_rows[first].w,duration_text(mill)]
	label(x,y+173,torque,16,WHITE,false,456)
	var tip := "Save 12 brass   •   Burst waits for Gearmill 4" if first else "Burst available as soon as Gearmill 2 opens"
	if s.levels[1]:
		tip = "Release for both   •   Pay as each starts"
		if mill_alternative.has("mill_times"):
			tip = "Or fit mill twice   •   %d brass   •   Sunwheel in %s"%[mill_alternative.mill_cost,duration_text(mill_alternative.mill_times[int(fast)])]
	label(x,y+197,tip,15,MINT,false,456)
	return true

func preview_minute(s):
	var box := Rect2()
	for left in [837,23]:
		var option := Rect2(left,107,420,207)
		if not preview_space(option): continue
		if choice_cues.values().any(func(cue): return option.grow(8).intersects(cue.rect)): continue
		box = option
		break
	if not box.has_area(): return
	var fast: bool = s.drive!=game.fit_shift
	var key := ["minute",fast,s.levels[1],s.twin_press,s.queued_winds,s.motor_torque(),s.seated[0],s.seated[1],s.brass>=s.cost(0),s.brass>=s.cost(1)]
	if key!=preview_key or preview_age>=.2:
		minute_rows = s.bench_minute(fast)
		preview_key = key
		preview_age = 0.
	if minute_rows.is_empty(): return
	workshop_area = box
	var x := box.position.x
	panel(x,107,420,207,INK,EDGE,16)
	label(x+15,135,"Brass on hand",19,GOLD,true)
	var setup := ("Twin" if s.twin_press else "Single")+"   •   "+("Speed" if fast else "Torque")
	label(x+210,135,setup+"   [X]",15,MINT,false,200)
	label(x+15,161,"Choice",15,FAINT)
	label(x+117,161,"Ready in",14,FAINT,false,74)
	label(x+191,161,"Max N·m",14,FAINT,false,72)
	label(x+263,161,"30 s",14,FAINT,false,74)
	label(x+337,161,"60 s",14,FAINT,false,74)
	draw_line(Vector2(x+13,171),Vector2(x+407,171),EDGE,1)
	for i in 3:
		var row := minute_rows[i]
		var y := 195+i*29
		label(x+15,y,["No build","Gearmill 2","Brassworks"][i],16,WHITE)
		var time := duration_text(row.x) if is_finite(row.x) else "Stall"
		label(x+117,y,time if i else "—",15,WHITE,false,74)
		label(x+191,y,amount(row.w),16,MINT if row.w>minute_rows[0].w else WHITE,false,72)
		for col in [1,2]:
			var best := row[col]>maxf(minute_rows[(i+1)%3][col],minute_rows[(i+2)%3][col])+.01
			label(x+263+(col-1)*74,y,amount(row[col]),15,MINT if best else WHITE,false,74)
	draw_line(Vector2(x+13,266),Vector2(x+407,266),EDGE,1)
	label(x,294,"After costs   •   No extra winding or hand work",15,FAINT,false,420)

# Quote the permanent change with a relaxed spring at the selected ratio.
# A wound spring can otherwise make an upgrade look like a loss of torque.
func bench_reward(s,id: int,fast: bool) -> String:
	var after: Vector2 = s.bench_output(id,fast)
	if id==0:
		return "Shaft   %s → %s N·m   •   Motor +%s N·m"%[amount(s.stall_torque()/s.ratio(fast)),amount(after.y),amount(s.MILL_TORQUE)]
	return "Steady  %s → %s brass/s  •  Same torque"%[amount(s.branch_rate(0,fast)),amount(after.x)]

func preview_workshop(s):
	if game.restart_drag_site:
		first_fit_guide(true)
		return
	if game.placing and s.bell_routes():
		preview_bell_routes(s)
		return
	if game.placing and (s.star_supplier(1) or (s.star_supplier(0) and game.mount_at(game.pointer)==0)):
		preview_supplier(s)
		return
	if s.dock_routes() and not game.ledger and not game.panning:
		preview_dock(s)
		return
	if s.starting() and s.brass>=s.cost(0):
		preview_first_fit(s)
		return
	if not s.levels[0] or s.region_open(1) or not s.jobs.is_empty() or s.planned_job()>=0 or game.ledger: return
	if not game.placing and (game.dragging or game.panning): return
	var id = game.mount_at(game.pointer) if game.placing else target(mouse)
	if s.bench_choice() and not game.placing and is_same(id,"driver"):
		preview_minute(s)
		return
	if game.sunwheel_fit():
		if id in [0,1] and preview_roof_fit(s,id): return
		if id<0 and game.fit_shift:
			preview_sunwheel(s)
			return
	if game.roof_choice() or (game.roof_handoff and game.placing and id<0):
		preview_sunwheel(s)
		return
	if s.sunwheel_choice() and not is_same(id,0) and not is_same(id,1):
		if not game.placing and choice_origin==Vector2.INF and (is_same(id,"driver") or is_same(id,"shift")):
			preview_sunwheel(s)
		return
	if game.first_roof_fit():
		var first: int = game.opening_first(game.pointer)
		if first>=0 and preview_orders(s,first): return
		if first>=0: id = first
		elif game.first_socket>=0 and id==-1: id = game.first_socket
		var reach: float = game.fit_shift_radius()
		if reach>0 and not game.fit_passed: ring(game.fit_hub(),reach,MINT)
	if not id is int or id not in [0,1] or not s.available(id): return
	if game.placing: reserve_controls()
	var area := Rect2(929,107,328,141)
	if not preview_space(area):
		area.position.x = 23
		if not preview_space(area): return
	var key := [id,s.levels[0],s.levels[1],s.drive,s.twin_press,s.seated[0],s.seated[1],s.queued_winds,s.motor_torque(),s.brass>=s.cost(id)]
	if preview_age>=0.1 or key!=preview_key:
		preview_rows = s.workshop_preview(id,bridge_times,null,opening_pair)
		preview_age = 0
		preview_key = key
	if preview_rows.is_empty(): return
	if not bridge_times.is_empty() or opening_pair.has("times"):
		var extended := area
		extended.size.y += 37+26*maxi(1,bridge_times.size())
		if not preview_space(extended): extended.position.x = 1280-area.end.x
		if preview_space(extended): area = extended
	var reward := ""
	if opening_pair.has("times") and area.size.y>141:
		var taller := area
		taller.size.y += 35
		if preview_space(taller):
			area = taller
			reward = bench_reward(s,id,fitting_speed(s))
	var compare_mill := false
	if reward and opening_pair.has("mill_times"):
		var expanded := area
		expanded.size.y += 27
		if preview_space(expanded):
			area = expanded
			compare_mill = true
	workshop_area = area
	var x := area.position.x
	panel(x,107,328,area.size.y,INK,EDGE,16)
	label(x+15,133,"%s %d  ·  %d brass" % [s.NAMES[id],s.levels[id]+1,s.cost(id)],17,GOLD,true)
	label(x+223,133,"Undo  [X]" if game.fit_shift else "Shift  [X]",14,MINT,false,94)
	if not game.placing: mark_selector()
	label(x+15,158,"Drive",14,FAINT)
	label(x+79,158,"Max N·m",14,FAINT,false,74)
	label(x+153,158,"Funds in",14,FAINT,false,80)
	label(x+233,158,"Finish in",14,FAINT,false,82)
	draw_line(Vector2(x+13,167),Vector2(x+315,167),EDGE,1)
	for j in 2:
		var y := 193+j*30
		var row := preview_rows[j]
		label(x+15,y,"Speed" if j else "Torque",15,GOLD if j==int(s.drive!=game.fit_shift) else WHITE)
		label(x+79,y,"%.1f" % s.shaft_capacity(bool(j)),15,WHITE,false,74)
		label(x+153,y,"Now" if row.x==0 else (duration_text(row.x) if is_finite(row.x) else "Stall"),15,WHITE,false,80)
		var best := row.y+1.0<=preview_rows[1-j].y
		label(x+233,y,duration_text(row.y) if is_finite(row.y) else "Stall",15,(MINT if best else WHITE) if is_finite(row.y) else CORAL,false,82)

	if area.size.y>141:
		draw_line(Vector2(x+13,237),Vector2(x+315,237),EDGE,1)
		var offset := 0
		if reward:
			label(x,260,reward,14,MINT,false,328)
			offset = 35
			draw_line(Vector2(x+13,237+offset),Vector2(x+315,237+offset),EDGE,1)
		var both: bool = opening_pair.has("times")
		var next_name := ("Then Press 2" if s.levels[1] else "Then Brassworks") if id==0 else "Then Gearmill 2"
		if compare_mill: next_name = "Sunwheel via"
		label(x+15,261+offset,next_name if both else "Sunwheel total",15,GOLD,true)
		label(x+153,261+offset,"Torque",14,FAINT,false,80)
		label(x+233,261+offset,"Speed",14,FAINT,false,82)
		if both:
			if compare_mill:
				label(x+15,315+offset,"Mill 3 · %d brass"%opening_pair.mill_cost,15,WHITE)
				for j in 2:
					var time: float = opening_pair.mill_times[j]
					label(x+153+80*j,315+offset,duration_text(time),15,MINT if time<opening_pair.mill_times[1-j] else WHITE,false,80)
			label(x+15,288+offset,("Press 2 · %d brass" if compare_mill else "%d brass total")%opening_pair.price,15,WHITE)
			for j in 2:
				var seconds: float = opening_pair.times[j]
				label(x+153+80*j,288+offset,duration_text(seconds) if is_finite(seconds) else "Stall",15,MINT if seconds<opening_pair.times[1-j] else WHITE,false,80)
			return
		var quickest := INF
		for pair in bridge_times.values():
			quickest = minf(quickest,minf(pair.x,pair.y))
		var y := 288
		for second in bridge_times:
			var times: Vector2 = bridge_times[second]
			var level: int = s.levels[second]+1+int(id==second)
			label(x+15,y,"Then %s %d"%[s.NAMES[second],level],15,WHITE)
			for j in 2:
				var text := duration_text(times[j]) if is_finite(times[j]) else "Stall"
				label(x+153+80*j,y,text,15,MINT if is_finite(times[j]) and times[j]<=quickest+0.05 else WHITE,false,80)
			y += 26

# Hide the comparison when the player pans a target under it.
func forecast_clear(area: Rect2) -> bool:
	var margin := area.grow(8)
	for rect in controls:
		if rect.intersects(margin): return false
	for rect in pins.values():
		if rect.intersects(margin): return false
	return not game.can_haul() or not margin.grow(26).has_point(game.yoke_point(game.yoke_height()))

# The press can accelerate payment by raising income only when it
# opens before the mill is funded. Otherwise work on the mill itself.
func press_pays_first() -> bool:
	return other_finish[0].y<workshop_rows[0].x

func mill_hint(s) -> String:
	if pair_saved.x>=.05:
		return "Torque "+duration_text(pair_saved.x)+" sooner by hand"
	if press_pays_first():
		if offer_roof(s,1):
			return "Turn press rim to fund mill" if game.carriage_radius(1)>=32 else "Reach press rim with [F]"
		if s.progress(1)<s.CARRIAGE_START:
			return "Press rim unlocks at %d%%"%roundi(100*s.CARRIAGE_START)
	if s.can_seat(0): return "Turn mill roof clockwise"
	return "Compare both lifts   [F]"

# In the city the mill's cancel pin can hide the entire comparison.
# Show the three events in their actual order. Brass in the bank can
# start the mill before the press opens. The motor gains torque only
# when the mill finishes, regardless of the order of the first two.
func mill_timeline(s,area: Rect2):
	update_workshop_times(s,0)
	var mill := workshop_rows[0]
	var press := other_finish[0].y
	var events := [["Press opens",press,WHITE],["Mill funded",mill.x,WHITE],["Torque rises",mill.y,MINT]]
	events.sort_custom(func(a,b): return a[1]<b[1])
	workshop_area = area
	panel(area.position.x,area.position.y,area.size.x,area.size.y,INK,EDGE,16)
	var x := area.position.x+16
	var top := area.position.y
	label(x,top+26,mill_change(s,false),16,GOLD,true)
	draw_line(Vector2(x,top+36),Vector2(area.end.x-16,top+36),EDGE,1)
	for i in 3:
		var y := top+59+i*25
		var color: Color = events[i][2]
		label(x,y,events[i][0],16,color)
		label(area.end.x-87,y,production.torque.left_text(self,events[i][1]),16,color,false,76)
	label(area.position.x,top+137,mill_hint(s),15,MINT,false,area.size.x)

func workshop_forecast(s, id: int):
	if game.mill_pick>=0 and game.moved: return
	if production.torque.opened and production.torque.quote_id(s)>=0: return
	if not s.levels[0] or id<0 or id>=4 or game.connected_drag: return
	var planned: bool = s.workshop_order==id
	var credit: bool = not planned and s.workshop_hand(id)>0
	var pair: bool = s.paired_workshops() and id in [0,1]
	if pair: id = 0
	var area := Rect2(23,107,301 if planned or credit or pair else 218,193 if pair else 132)
	if pair and planned and (not paired_view(s) or not forecast_clear(area)):
		var small := Rect2(23,107,268,153)
		if forecast_clear(small):
			mill_timeline(s,small)
			return
	if not forecast_clear(area):
		if not credit or pair: return
		# Keep the original finish column when only the wider table overlaps.
		credit = false
		area.size.x = 218
		if not forecast_clear(area): return
	update_workshop_times(s,id)
	var tool = production.torque
	var combined := false
	if pair:
		tool.workshop_quotes(game,0)
		var expanded := Rect2(area.position,Vector2(area.size.x,220))
		combined = tool.pair_times.has(1) and forecast_clear(expanded)
		if combined: area = expanded
	var extra := false
	if not credit and tool.single_workshop(s)==id and tool.slow(s):
		tool.workshop_quotes(game,id)
		var expanded := Rect2(area.position,Vector2(area.size.x,160))
		extra = (tool.recommended==1 or (tool.recommended==2 and s.spring_unlocked())) and forecast_clear(expanded)
		if extra: area = expanded
	var show_catch: bool = planned and s.workshop_catch() and not game.inspecting
	var larger := Rect2(area.position,Vector2(area.size.x,193))
	if show_catch and forecast_clear(larger):
		area = larger
		var target: Color = MINT if s.payment_shift or catch_times.y<minf(workshop_rows[0].y,workshop_rows[2].y) else WHITE
		panel(23,107,area.size.x,193,INK,EDGE,16)
		draw_line(Vector2(36,237),Vector2(area.end.x-13,237),EDGE,1.)
		label(39,259,"Disarm   [C]" if s.payment_shift else "Speed → Torque",15,target)
		label(151,259,duration_text(catch_times.x) if is_finite(catch_times.x) else "Stall",14,FAINT,false,83)
		label(234,259,duration_text(catch_times.y) if is_finite(catch_times.y) else "Stall",15,target,false,83)
		label(23,284,"Torque at payment   •   Armed" if s.payment_shift else "Drag brass dial to site or press C",15,GOLD,false,301)
	else: panel(23,107,area.size.x,area.size.y,INK,EDGE,16)
	workshop_area = area
	label(39,134,"Finish in" if pair else s.NAMES[id],17,GOLD,true)
	var col := 55 if pair and planned else 83
	var mill_x := 151+col if pair and planned else 151
	if pair:
		if planned: label(151,134,"Fund",14,FAINT,false,col)
		label(mill_x,134,"Mill",16,GOLD,false,col)
		var offset := 27 if combined else 0
		if combined:
			var tint := MINT if tool.recommended==1 else WHITE
			label(39,249,"Torque + Fill",15,tint)
			if planned: label(151,249,duration_text(tool.mill_payments[1]),14,tint,false,col)
			for k in 2: label(mill_x+k*col,249,duration_text(tool.pair_times[1][k]),15,tint,false,col)
		draw_line(Vector2(36,235+offset),Vector2(area.end.x-13,235+offset),EDGE,1)
		label(39,258+offset,"Hand saves",15,MINT)
		for k in range(-1 if planned else 0,2):
			var gain := payment_saved if k<0 else pair_saved[k]
			var delta_text := duration_text(gain) if gain>=.05 else ("<0.1 s" if gain>.0001 else "—")
			label(mill_x+k*col,258+offset,delta_text,15,MINT,false,col)
		label(23,284+offset,mill_change(s,false),15,WHITE,false,301)
	elif planned: label(151,134,"Power in",14,FAINT,false,83)
	elif credit: label(151,134,"Saved",14,GOLD,false,83)
	var end := 234 if planned or credit or pair else 151
	if pair: label(mill_x+col,134,"Press",16,GOLD,false,col)
	else: label(end,134,"Finish in",14,FAINT,false,83)
	draw_line(Vector2(36,144),Vector2(area.end.x-13,144),EDGE,1)
	var wind := "Fill [Shift+Space]" if workshop_clicks>1 else "Wind [Space]"
	if extra:
		var spring := "Burst" if s.spring_unlocked() else "Fill"
		label(39,249,("Torque + " if tool.recommended==1 else "")+spring,15,MINT)
		label(end,249,duration_text(tool.finishes[tool.recommended]),15,MINT,false,83)
	var actions := ["Speed → Torque" if planned and s.payment_shift else "Keep gear",wind,"Torque  [X]" if s.drive else "Speed  [X]"]
	for j in 3:
		var y := 168+j*27
		var row := workshop_rows[j]
		var tint := MINT if j==best_workshop_action and j!=0 and not extra else WHITE
		if pair: tint = MINT if tool.recommended>=0 and tool.recommended==[-1,2,0][j] else WHITE
		label(39,y,actions[j],13 if j==1 and workshop_clicks>1 else 15,tint if row.y>=0 else FAINT)
		if row.y<0:
			label(end,y,"At limit",14,FAINT,false,83)
			continue
		if pair:
			var mill := row.y
			var press := other_finish[j].y
			if planned: label(151,y,duration_text(row.x),14,tint,false,col)
			label(mill_x,y,duration_text(mill),15,tint,false,col)
			label(mill_x+col,y,duration_text(press),15,tint,false,col)
			continue
		if planned: label(151,y,duration_text(row.x) if is_finite(row.x) else "Stall",14,FAINT,false,83)
		elif credit:
			var gain := powered_savings[j]
			var saved := "—" if gain<0 else ("<0.1 s" if gain<.05 else duration_text(gain))
			label(151,y,saved,14,GOLD,false,83)
		label(end,y,duration_text(row.y) if is_finite(row.y) else "Stall",15,tint if is_finite(row.y) else CORAL,false,83)

# Commands are saved immediately. Display the click the player sees,
# even when the starter gear is already fitted against the last tap.
func visible_brass(s) -> float:
	if not game.island.taps_pending(): return s.brass
	return minf(s.cost(0),game.island.starter_clicks(s)*s.starter_value())

func starter_payout(s) -> float:
	return minf(s.starter_value(),maxf(0,s.cost(0)-s.brass))

# The marker tracks the rendered output arbor, including clutch shifts.
# Brass accrues continuously along the arc, even for a partial revolution.
var cut_cam = preload("res://cut_cam.gd").new()
var production = preload("res://production.gd").new()
const BRASS_READOUT := Rect2(420,27,248,67)

func brass_phase() -> float:
	return fposmod(game.island.motion,TAU)

func brass_dial(s):
	var center: Vector2 = production.DIAL
	if not s.levels[0]:
		cog(center,18,GOLD)
		return
	var angle := brass_phase()
	cog(center,16,GOLD,angle)
	draw_circle(center,23,EDGE,false,3,true)
	draw_arc(center,23,-PI/2,angle-PI/2,45,MINT,3,true)
	draw_circle(center+Vector2.UP.rotated(angle)*23,4,WHITE)
	if s.planned_job()>=0:
		var amount_paid := clampf(s.brass/s.order_price(),0.,1.)
		draw_circle(center,29,EDGE,false,3,true)
		draw_arc(center,29,-PI/2,amount_paid*TAU-PI/2,64,MINT if s.payment_shift else GOLD,4,true)
		if production.can_catch(game) and mouse.distance_to(center)<=29:
			Input.set_default_cursor_shape(Input.CURSOR_DRAG)
			draw_circle(center,32,GOLD,false,2,true)
	elif brass_hover(s): ring(center,29,GOLD)

func brass_hover(s) -> bool:
	return BRASS_READOUT.has_point(mouse) and s.levels[0]>0 and s.jobs.is_empty() and not s.order and s.planned_job()<0 and not game.region and not game.dragging and not game.ledger and not game.panning and not game.placing and not game.roof_focused and not game.inspecting

func brass_tip(s) -> Array[String]:
	var rpm: float = s.speed*s.ratio(s.drive)*60/TAU
	return ["Main shaft   •   %.1f rpm   •   %s brass / turn"%[rpm,amount(s.yield_per_turn())],
		"Drag brass down to change dies   •   Click for upgrades"]

# Compare unassisted starting torque in the selected ratio. A spring
# can expire on the same turn that the mill engages.
func mill_change(s,done: bool) -> String:
	var gain: float = s.MILL_TORQUE/s.ratio(s.drive)
	var before: float = s.stall_torque()/s.ratio(s.drive)-(gain if done else 0.)
	return ("Gearmill 2" if done else "Mill upgrade")+"   •   %s → %s N·m base"%[amount(before),amount(before+gain)]

func workshop_notice(s,id: int) -> String:
	if id==0 and s.levels[0]==4 and not s.spare_in_mill: return "Gearmill 4   •   Drag Wind down for a torque burst"
	if id==2 and s.levels[2]==3: return "Skyport   •   Drag the airship during heavy lifts"
	if id==0 and s.levels[0]==3 and s.levels[1]<2 and not s.complete(1): return "Gearmill 3   •   Move rollers during Sunwheel lifts"
	if id==1 and s.levels[1]==2 and s.star_rollers: return "Rollers fitted to Starwatch"
	if id==1 and s.levels[1]==2 and s.early_press(): return "Brassworks 2   •   Forge a bridge gear [D]"
	if id in [1,3] and s.cast_ready(): return "Drag free bearings from Brassworks to a bridge"
	if id==1 and s.levels[1]==4 and not s.bearing_site:
		return "Brassworks 4   •   Free bearings after the Bell" if not s.levels[3] else "Free bearings   •   Open the brass balance"
	if id==3 and s.lends_race(): return "Open the brass balance to borrow Skyport rollers"
	if id==3: return "Great Bell   •   Open the brass balance to fit roller bearings"
	if id==0 and s.levels[0]==1:
		return "%s brass per turn   •   Drag copper to gold"%amount(s.yield_per_turn())
	if id==1 and s.levels[1]==1:
		return "Brassworks   •   Tune the press [D]" if not game.region and not game.north.browsing else "Brassworks   •   Drag brass down for Auto"
	if id==0 and s.levels[0]==2:
		if s.jobs.has(1) or s.levels[1]: return mill_change(s,true)
		if s.spring_unlocked(): return "Drag Wind ↓ to boost Brassworks"
		return "Gearmill 2   •   More torque for Brassworks"
	return s.NAMES[id]+"  •  Level "+str(s.levels[id])

func stroke_tip(s) -> String:
	if s.crank_slack>0.0001 or s.stroke>0.0001:
		var degrees := click_degrees(s)
		var tip := "%d° clockwise for +%s brass" % [degrees,amount(starter_payout(s))]
		if s.crank_slack>0.0001: return "Ratchet held   •   "+tip
		return tip+"   •   Space to finish"
	return "Drag clockwise past each dot   •   Space winds one click"

var coupling_hover := false

func world():
	var stroke := PackedVector2Array()
	var s = game.state
	var times := Vector2.ZERO
	# Keep pins in place on a tap. Draw the guide below the status bars
	# once a deliberate pull begins, even if the pointer leaves the map.
	var pulling: bool = game.connected_drag and not game.region and game.moved
	var drop := 0
	if pulling:
		lift_times(s,game.connected_drag)
		drop = game.map_drop(game.pointer)
		map_connection(game.connected_drag,drop)
	var live: int = -1
	if not s.jobs.is_empty():
		live = game.region+3 if game.region and s.jobs.has(game.region+3) else s.jobs.keys()[0]
	if not game.region and s.paired_workshops() and s.jobs.has(0):
		live = 0 if offer_roof(s,0) or not offer_roof(s,1) else 1
	if game.pushing_roof: live = game.seating
	var connecting: bool = game.bridge_connecting()
	if game.region and not s.complete(game.region):
		times = lift_times(s,game.region)
	panel(331,28,77,65,PANEL,MINT if s.complete(5) else EDGE,15,"kingdom")
	label(331,55,"Map",18,GOLD,true,77)
	label(331,79,"[K]",15,MINT,false,77)
	if game.region==1 and s.can_start_feed() and production.rollers.can_cross(game):
		panel(23,24,301,73,INK,MINT,19)
		production.rollers.bearing(self,Vector2(59,60),-s.output_angle*s.local_ratio(1))
		label(94,54,"Stamp or lift",20,GOLD,true)
		label(94,79,"Drag to Overdrive",16,MINT)
	elif production.rollers.jack_ready(game):
		production.rollers.jack_tray(self)
	elif production.gears.reward_ready(game):
		production.gears.reward(self)
	elif production.gears.fitted_sites(game):
		production.gears.rack(self)
	elif production.gears.blank(game):
		production.gears.blank_crest(self)
	elif production.gears.early(s) and not production.opened:
		production.gears.crest(self)
	else:
		panel(23,24,301,73,Color("0b2030ee"),EDGE,20,"carillon" if s.levels[3] else null)
		if s.guide>=0: game.north.chart.pattern(self,s.guide,Vector2(55,60),.13,6)
		else: cog(Vector2(56,60),20,GOLD)
		label(90,60,"Clockhaven",32,WHITE,true)
		var era: String = "Test "+game.elapsed() if game.playtest else "Era %d" % (s.rewinds+1)
		if game.carillon.armed or game.carillon.last_strike>0: game.carillon.city_score(self)
		elif s.levels[3]: label(91,83,"Carillon   [B]    •    %d / 6" % s.chimes.count(4),15,GOLD)
		elif s.guide>=0 and not game.playtest and not game.region: label(91,83,era+"   •   "+game.north.chart.TITLES[s.guide],15,game.north.chart.TINT[s.guide])
		else: label(91,83,"Gearmill earns brass" if s.starting() and not game.playtest else era+"   •   "+s.REGIONS[game.region],15,FAINT)
	panel(415,24,450,73,INK,EDGE,19)
	brass_dial(s)
	var starter: bool = s.starting() or game.island.taps_pending()
	var priming: bool = s.priming_spring() and not game.island.taps_pending()
	if starter:
		var winds := ceili(s.cost(0)/s.starter_value())
		var credit: float = game.island.starter_credit(s)
		var paid := visible_brass(s)
		var pitch := 157.0/winds
		label(489,55,"%s / %d brass" % [amount(floorf(paid)),s.cost(0)],22,WHITE,true)
		for i in winds:
			var x := 490+pitch*i
			var fill := clampf(credit-i,0,1)
			draw_rect(Rect2(x,72,pitch-4,5),EDGE)
			draw_rect(Rect2(x,72,(pitch-4)*fill,5),MINT if fill==1 else GOLD)
	elif not s.levels[0]:
		label(489,55,"%s brass" % balance(s.brass),22,WHITE,true)
	if starter or not s.levels[0]:
		var winding_text: String = "+%s per 60°" % amount(s.starter_value()) if starter else "Wind spring"
		if s.starting() and not s.accepts_wind(): winding_text = "Mill funded"
		elif s.starting() and starter_payout(s)<s.starter_value(): winding_text = "+%s last click" % amount(starter_payout(s))
		if game.island.taps_pending(): winding_text = "Winding…"
		if s.queued_winds>0: winding_text = "Winding…"
		if s.reserve>0: winding_text = "%.2f rev" % (ceilf(s.reserve*s.charge_angle()/TAU*100)/100)
		if priming and s.reserve==0 and not s.queued_winds: winding_text = "Wind spring"
		if not starter or priming:
			if s.reserve>0: label(763,55,"+%d%% torque" % roundi((s.spring_multiplier()-1)*100),14,MINT)
			draw_rect(Rect2(691,61,137,3),EDGE)
			draw_rect(Rect2(691,61,137*game.island.spring.charge,3),GOLD)
			draw_rect(Rect2(691,61,137*s.reserve/s.CAPACITY,3),MINT)
		label(691,55,winding_text,16,GOLD)
	var gear_text := "Speed  2:1" if s.drive else "Torque  1:1"
	if game.fit_shift: gear_text = "Fit → Torque 1:1" if s.drive else "Fit → Speed 2:1"
	elif starter and not game.inspecting and not game.placing and (s.accepts_wind() or game.island.taps_pending()):
		var degrees: float = rad_to_deg(s.CLICK)
		var total := ceili(s.cost(0)/s.starter_value())
		var turned := minf(total,game.island.starter_credit(s))
		gear_text = "Turn   %d° / %d°" % [floori(turned*degrees+.0001),roundi(total*degrees)]
	elif not starter: gear_text += "   ·   X"
	if starter or not s.levels[0] or game.fit_shift: label(691,80,gear_text,15,FAINT)
	elif not production.torque.pull: production.torque.header(self)
	if not starter and s.levels[0] and not production.torque.pull: production.header(self,false)
	for i in 5:
		var x: int = [874,946,1005,1094,1182][i]
		var width: int = [67,54,84,83,75][i]
		panel(x,37,width,46,INK,EDGE,14,["ledger","tour","survey","controls","display"][i])
		label(x,66,["Book","Tour","Goals [9]","Controls","Display"][i],15,WHITE,false,width)
	if s.starting() and (s.accepts_wind() or game.island.taps_pending()) and not game.region:
		crank_guide(s)
	workshop_area = Rect2()
	lift_focus = -1
	choice_cues.clear()
	bench_boxes.clear()
	# A stationary pointer often rests on the center gear when a lift ends.
	# Wait for deliberate movement before opening the route comparison.
	var choosing := bell_choice(s)
	var destination: int = s.return_site() if not game.region else -1
	var stage: int = s.levels[1] if s.sunwheel_choice() else -1
	if stage!=choice_stage:
		choice_stage = stage
		choice_origin = mouse
	elif stage>=0 and choice_origin.distance_to(mouse)>5:
		choice_origin = Vector2.INF
	socket_area = Rect2()
	# The camera follows the first shaft during deployment. Keep its
	# instrument visible even when the other workshop pins are hidden.
	if game.inspecting and s.starting() and not game.region:
		reserve_controls()
		starter_readings(s)
	elif (game.inspecting or (not s.levels[0] and s.jobs.has(0))) and not s.starting() and not game.island.taps_pending() and not game.region:
		reserve_controls()
		shaft_readings(s)
	if not game.inspecting and not (game.flight and game.flight.is_running()):
		if game.region == 0 and not game.placing and not pulling:
			var grip: int = live if s.can_push_roof(live) else s.grip_site()
			if game.band_ready():
				var extent: Vector2 = Vector2(1,game.view_sine)*game.band_guide_radius()+Vector2.ONE*16
				socket_area = Rect2(game.band_center()-extent,extent*2)
			elif s.can_push_gold(live):
				var extent: Vector2 = Vector2(1,game.view_sine)*game.gold_radius(live)+Vector2.ONE*16
				socket_area = Rect2(game.gold_center(live)-extent,extent*2)
			elif s.can_push_carriage(live):
				var extent: Vector2 = Vector2(1,game.view_sine)*game.carriage_radius(live)+Vector2.ONE*16
				socket_area = Rect2(game.carriage_center(live)-extent,extent*2)
			elif s.hand_socket(grip):
				var center: Vector2 = game.screen_point(game.socket_face(grip))
				var extent := Vector2(1,game.view_sine)*maxf(28,655/game.zoom)+Vector2.ONE*8
				socket_area = Rect2(center-extent,extent*2)
			# Reserve the entire pull even while the handle is waiting
			# for funding. A player can resume anywhere along this path.
			if s.workshop_order==3 or s.raising_bell():
				var path := Rect2(game.yoke_point(0),Vector2.ZERO).expand(game.haul_point(1)).grow(24)
				socket_area = socket_area.merge(path) if socket_area.has_area() else path
			reserve_controls()
			if s.paired_workshops() and live==0 and offer_roof(s,1):
				var rim: Vector2 = Vector2(1,game.view_sine)*game.carriage_radius(1)+Vector2.ONE*18
				controls.append(Rect2(game.carriage_center(1)-rim,rim*2))
			for i in 4:
				if s.starting() or game.linking_dawn: continue
				if s.jobs.has(i):
					# The footer already names the active job. Keep the
					# moving assembly clear while its progress is there.
					if paired_view(s) or (i==live and s.workshop_order<0): continue
					pin(s.PLOTS[i]+Vector3.UP*[2.7,3.6,4.6,6.0][i],job_status(i),i,true)
				elif i==3 and s.levels[3]:
					# The same tower is a working landmark throughout the
					# outer districts. Keep its hands and roof unobstructed.
					var bell: Vector3 = game.island.great_bell.global_position-Vector3.UP*0.7
					var origin: Vector2 = game.screen_point(bell)
					var foot: Vector2 = game.screen_point(s.PLOTS[3]+Vector3.UP*1.5)
					var source := Geometry2D.get_closest_point_to_segment(mouse,foot,origin)
					pin(bell,"Optional rewind" if s.complete(5) else "New era","rewind",true,source,maxf(32,1150/game.zoom))
				elif s.available(i):
					if game.focused_workshop==2 and i==2 and s.workshop_order<0 and s.grip_site()==2: continue
					var pos: Vector3 = s.PLOTS[i]
					if not s.levels[0] and not s.jobs.has(0): pos = Vector3(-1.9,0.35,3)
					var h := 1.16 if not s.levels[i] else 2.8
					if i in [0,1,2] and s.levels[i]:
						pos = game.socket_face(i)
						h = 0.6
					if i==3: h = game.island.BELL_SEAT+0.6
					if i==s.opening_next:
						var hint := "Drag to Planned to swap" if s.can_reorder_opening(i) else ""
						pin(pos+Vector3.UP*h,"%s next   ·   Cancel"%s.NAMES[i],"cancel_second",true,Vector2.ZERO,0,true,0,hint)
					elif i==s.workshop_order:
						if s.paired_workshops() and production.torque.opened: continue
						var title := "Bell  ·  Cancel" if i==3 else "Planned  ·  Cancel"
						if s.paired_workshops(): title = "Mill  %d/%d brass  ·  Cancel"%[floori(s.brass),s.cost(i)]
						pin(pos+Vector3.UP*h,title,"cancel_plan",true,Vector2.ZERO,0,i==3 or (i==2 and s.levels[2]>0))
						if s.can_seat(i): socket_guide(s,i)
					else:
						if i<2 and s.workshop_choice():
							choice_cue(s,i)
							continue
						var occupied: bool = live>=0 or s.workshop_order>=0
						var dock: bool = i in [0,1] and s.dock_routes()
						var fork: bool = dock or (i in [1,2] and s.bell_routes())
						var detail := ""
						if dock:
							detail = "Income  ·  Gear press"
							if i==0: detail = "Torque  ·  Rollers" if s.spring_unlocked() else "Burst  ·  Rollers"
						elif fork and i==2 and s.separate_bearing(): detail = "Airlift  ·  Lend rollers"
						elif fork: detail = "Lv. 4  ·  Free bearings" if i==1 else "Lv. 3  ·  Airlift + income"
						var hover: bool = (occupied or choosing or s.region_open(5) or (destination>=0 and i!=destination and not fork)) and s.levels[i]>0
						pin(pos+Vector3.UP*h,workshop_pin(s,i),i,s.brass>=s.cost(i),
							game.screen_point(game.mount_point(i)),maxf(32,1500/game.zoom) if hover else 0.0,
							fork or (i==2 and s.levels[2]>0) or (i==3 and destination==3),0,detail)
			for i in range(1,6):
				if s.region_open(i):
					if s.jobs.has(i+3) and (game.panning or (game.dragging and game.moved and not game.winding)):
						continue
					var anchor: Vector3 = game.region_point(i)
					anchor.y = game.Districts.location(i).y+0.74 + s.projects[i-1]*0.77
					var title: String = s.REGIONS[i]
					if s.jobs.has(i+3): title = job_status(i+3)
					elif s.pair_mode>=0 and i==7-s.order: title += "  ·  Second"
					elif s.order==i: title += "  ·  Queued" if s.queued_after() else "  ·  Planned"
					var earned: bool = i in [3,4] and s.branch_travel(i)<TAU and not game.connected_drag and not s.overloaded()
					var detail := ""
					if earned: detail = "Earned "+branch_bonus(s,i)
					elif choosing and i in [3,4]: detail = "Next  "+branch_gain(s,i)
					pin(anchor,title,"visit"+str(i),true,
						game.screen_point(game.region_point(i)),1700/game.zoom if s.complete(i) and not earned else 0.0,false,i if s.jobs.has(i+3) else 0,
						detail,GOLD if earned and i==4 else MINT)
			if not production.torque.opened:
				production.rollers.pin_ship(self)
				production.rollers.pin_spindle(self)
			production.spring_fork.guide_spare(self)
			if not coupling_hover: preview_workshop(s)
			workshop_forecast(s,s.workshop_order if s.workshop_order>=0 else live)
			roof_button()
			draw_bench_cues(s)
			production.dies.guide(self)
			if game.offer_driver() and not s.shared_restart():
				var pickup: Vector2 = game.screen_point(game.bench_source())
				ring(pickup,game.pickup_radius()-1,MINT)
				if not priming or not game.winding: first_fit_guide()
				if s.starting():
					var path := placement_outline(0)
					draw_polyline(path,INK,5,true)
					draw_polyline(path,GOLD,2,true)
				if s.workshop_order<0 and s.grip_site()==2 and game.socket_contains(pickup,2):
					ring(pickup,game.pickup_core(),MINT)
		elif not game.region and game.placing:
			preview_workshop(s)
			# Once the socket catches, the footer and forecast take over.
			# Keep the unfolding follower and its enamel mark unobstructed.
			var mate = game.island.roof_mate
			if s.workshop_choice() and game.mount_at(game.pointer)<0 and not (is_instance_valid(mate) and mate.visible):
				reserve_controls()
				for i in 2: choice_cue(s,i)
				if game.first_roof_fit() and game.first_socket<0: preview_minute(s)
		elif game.region and not connecting and not s.complete(game.region):
			stroke = paddle_path() if game.paddle_ready() else fitting_path()
			fittings(s,times,stroke)
	if game.region and not connecting and not s.complete(game.region) and not (game.flight and game.flight.is_running()):
		stages(s,game.region)
		if game.region in [1,2,3,5]: roof_button(stroke)
	if timer > 0 and game.opening_pick<0 and not game.connected_drag and not (game.region and s.changing_load(game.region+3)):
		var area := notice_area()
		if area.has_area():
			panel(area.position.x,area.position.y,area.size.x,area.size.y,INK,GOLD,17)
			label(area.position.x,area.position.y+26,message,17,GOLD,false,area.size.x)
	var planning: bool = not game.region and s.workshop_order>=0 and not game.inspecting and not game.pushing_roof
	var recovery := bench_return(s)
	panel(24,713,1232,71 if planning else 63,Color("0b2030f5"),EDGE,19)
	for i in 4:
		var x: int = 42+[0,51,105,227][i]
		var w := 45 if i<2 else 115
		var highlight: bool = i==2 and (not recovery.is_empty() or (game.region==2 and s.star_supplier(1)))
		panel(x,724,w,41,PANEL,GOLD if highlight else EDGE,13,["wider","closer","home","inspect"][i])
		label(x,751,["−","+","Overview","Back  [G]" if game.inspecting else "Gears  [G]"][i],17,GOLD if highlight else WHITE,false,w)
	district_tabs(s)
	var goal: String = s.next_goal()
	var help_tint := FAINT
	var help := stroke_tip(s) if s.starting() else "Drag the drive gear onto a site   •   Fit early to plan"
	if s.starting() and game.island.taps_pending() and game.island.starter_slack(s)>0.0001:
		help = "Turn clockwise to catch the ratchet   •   Your progress is held"
	if destination>=0 and s.dock_routes():
		help = "Mill adds torque   •   Press builds a cheaper dock" if s.spring_unlocked() else "Mill unlocks Burst   •   Press builds a cheaper dock"
	elif destination==2 and s.imported_jack():
		help = "Imported jack +%d   •   Move rollers to Starwatch"%s.JACK_PRICE
	elif destination>=0 and s.bell_routes():
		help = "Skyport lends rollers   •   Brassworks 4 makes a set" if s.separate_bearing() else "Skyport for airlifts   •   Brassworks for free bearings"
	elif destination>=0:
		help = "Drag the drive gear to the ring   •   Fit early to plan"
	if s.sunwheel_choice() and not game.region:
		goal = "Either upgrade opens Sunwheel" if s.levels[1] else "Sunwheel   •   Fit two gears, one or both at Brassworks"
		help = "Drag the center gear to either site   •   Hover over it to compare"
		if choice_cues.size()<2: help = choice_tip(s)
		elif s.levels[1]:
			help = "Drag gear to a roof   •   Times in "+("Speed" if s.drive else "Torque")+" + Reduction"
		if production.spring_fork.offer(game): help = "Drag center to build   •   Roof to Brassworks saves %d brass"%s.SPARE_DISCOUNT
		if workshop_area.has_area() and not preview_key.is_empty() and is_same(preview_key[0],"routes"):
			goal = "Either opens Sunwheel   •   Skyport needs a jack" if s.levels[1] else "Fit a mill and a press, or two presses"
			help = "Steady output in %s   •   Times assume no extra winding"%("Speed" if s.drive else "Torque")
			var lead := route_lead(s,false)
			if lead: goal = lead+" in "+("Speed" if s.drive else "Torque")
			var later := route_lead(s,true)
			if later: help = later+"   •   No extra winding"
	if s.bench_choice() and not game.region:
		goal = "More lifting power or faster income?"
		help = "Hover over the center gear   •   Drag to one or both sites"
		if workshop_area.has_area() and preview_key and is_same(preview_key[0],"minute"):
			help = "Drag through both sites to build them in that order"
		if s.levels[1]:
			goal = "Open Sunwheel or build a stronger drive"
			help = "Drag to one roof or trace both in order"
	if game.region and s.complete(game.region):
		var slot: int = s.couplings[game.region-1]
		var rpm: float = s.speed*s.ratio(s.drive)*s.gearing(slot)*60/TAU
		goal = "%s   •   %s   •   %.1f rpm" % [s.REGIONS[game.region],["Idle","Reduction","Overdrive"][slot],rpm]
		help = "Select the bridge to return   •   R for overview"
	if not game.region and s.levels[3]:
		help = "Open the map [K] to drive Northreach" if s.complete(5) else "Tideforge adds torque   •   Cloudspire boosts trade"
	elif s.starting() and not s.accepts_wind() and game.island.crank_angle==s.crank:
		goal = "Fit the Gearmill for automatic brass"
		help = "Drag the spare copper gear into the toothed socket"
		if priming and not game.placing and not game.inspecting:
			var sky = game.north.chart
			var seconds := first_lift_seconds(s)
			if s.can_charge():
				help = "Drag copper to fit or keep winding for a faster lift"
				if prime_covered: help = "Lift covered   •   Fit copper or wind ahead for the mill"
				if game.winding or game.on_knob(mouse): crank_guide(s)
			else: help = "Spring full   •   Drag copper to the gold socket"
			var clicks := roundi(s.reserve/s.winding_charge())
			if game.winding or game.on_knob(mouse): spring_stars(s,clicks)
			goal = "Gearmill lift  %.2f s   •   Spring  %d / 6"%[seconds,clicks]
			help_tint = sky.TINT[s.guide]
	if live>=0:
		var id: int = live
		var rpm: float = s.lift_rpm(id)
		var fast: bool = s.steady_speed(true)*2>s.steady_speed(false)
		var tip := "X to shift" if fast == s.drive else "X for "+("Speed" if fast else "Torque")
		if id>=4:
			goal = "%s   •   Drum speed %s" % [job_status(id),rpm_text(rpm)]
		elif id==0 and not s.levels[0] and workshop_area.has_area():
			var job: Dictionary = s.jobs[0]
			goal = "%s   •   %.2f / %.2f lift turns"%[job_status(id),(job.angle-job.left)/TAU,job.angle/TAU]
		else:
			goal = "%s   •   %s   •   Wheel %.1f N·m" % [job_status(id),rpm_text(rpm),s.lift_torque(id)]
		var assist := "%d lifts   •   Space to assist" % s.jobs.size() if s.jobs.size()>1 else "Space winds the spring"
		help = assist+"   •   "+tip
		if id==0 and lift_focus>=0:
			help = first_lift_guide(s)
		var hand: float = s.workshop_hand(id)/s.jobs[id].angle if id<4 else 0.
		var guide: bool = not game.region and not game.inspecting and not game.placing and offer_roof(s,id)
		if guide and s.can_push_gold(id):
			var radius: float = game.gold_radius(id)
			var angles: Vector2 = game.gold_arc(id)
			var center: Vector2 = game.gold_center(id)
			var axes := Vector2(1,game.view_sine)*radius
			var arc := PackedVector2Array()
			for j in 33:
				arc.append(center+Vector2.from_angle(lerpf(angles.x,angles.y,j/32.))*axes)
			var helping: bool = game.pushing_gold and game.roof_help_time>0
			if radius>=28:
				var tint := GOLD if helping else MINT
				var edge: Vector2 = game.gold_point(id,angles.x,true)
				draw_line(edge,arc[0],INK,5,true)
				draw_line(edge,arc[0],tint,2,true)
				draw_turn(arc,tint)
			var teeth: Vector2i = s.WORKS_TEETH if id==1 else s.Train.JACK_TEETH
			help = "Turn gold counterclockwise   •   %d → %d teeth   •   Lift to 75%%" % [teeth.y,teeth.x]
			if radius<28: help = "Focus roof [F] to turn gold"
			elif game.pushing_gold:
				var wheel: float = game.roof_wheel_rpm
				goal = "%s   •   %s %.1f rpm   •   Copper %.1f rpm" % [job_status(id),"Gold" if id==1 else "Nut",wheel*s.follower_ratio(id),wheel]
				help = pair_hint(s,rpm)
		elif guide and s.can_push_carriage(id):
			var radius: float = game.carriage_radius(id)
			var helping := carriage_guide(id)
			help = "Push the rim along the arrow faster than the shaft"
			if radius<32: help = "Zoom in to push the lifting ring"
			elif game.pushing_roof:
				goal = "%s   •   Hand %.0f rpm   •   Shaft %.0f rpm" % [job_status(id),game.roof_rate*60/TAU,rpm]
				if helping: help = "Helping   •   %.1f%% by hand   •   Motor takes over at 50%%" % (100*hand)
		elif guide:
			socket_guide(s,id)
			help = "Turn the roof wheel clockwise faster than the shaft"
			if id in [1,2]:
				help = "Turn copper clockwise   •   At 50% switch to gold"
			if game.pushing_roof:
				goal = "%s   •   Hand %.0f rpm   •   Shaft %.0f rpm" % [job_status(id),game.roof_rate*60/TAU,rpm]
				if id in [1,2]:
					var gold_rpm: float = s.follower_ratio(id)*game.roof_wheel_rpm
					goal = "%s   •   Copper %.1f rpm   •   %s %.1f rpm" % [job_status(id),game.roof_wheel_rpm,"Gold" if id==1 else "Nut",gold_rpm]
					help = pair_hint(s,rpm)
				elif game.roof_help_time>0:
					help = "Helping   •   %.1f%% by hand   •   Motor takes over at 50%%" % (100*hand)
				else:
					help = "Turn clockwise faster than the shaft to help"
		if s.paired_workshops() and not game.region and not game.inspecting and not game.placing:
			if id==0 and guide and not game.pushing_roof:
				help = "Turn the roof clockwise for torque sooner"
				if offer_roof(s,1):
					carriage_guide(1)
					help = "Mill for more torque   •   Press for more brass"
		if game.pushing_roof and guide and rpm>=game.ROOF_HAND_SPEED*60/TAU:
			help = "Motor ahead   •   Release to let the shaft finish"
		elif not guide and hand>0 and not game.region and not game.inspecting:
			help = "%.1f%% by hand   •   %s" % [100*hand,tip]
		if id==3 and not game.region and not game.inspecting:
			if game.band_ready() and s.cap_ready(): help = "Turn the outer ring clockwise to raise the roof to 76%"
			elif game.band_ready(): help = "Turn the outer ring clockwise to raise the base to 40%"
			elif s.progress(3)<0.4: help = "At 40%   •   Pull the blue handle up to raise the belfry"
			elif game.can_haul(): help = "Pull the blue handle up to 58%   •   Then turn the ring"
			else: help = "Belfry seated   •   The shaft raises the roof"
		draw_rect(Rect2(437,769,390,3),EDGE)
		draw_rect(Rect2(437,769,390*s.progress(id),3),MINT)
		if hand>0: draw_rect(Rect2(437,769,390*hand,3),GOLD)
		if id==game.region+3 and s.socket_drive(game.region) and s.progress(id)>=s.DIAL_STOP-1e-8 and s.progress(id)<s.LAST_HOUSE_STOP:
			for limit in [s.LAST_HOUSE_START,s.LAST_HOUSE_STOP]:
				draw_rect(Rect2(436+390*limit,766,3,9),GOLD)
		var partner: int = s.sunwheel_partner()
		if partner>=0 and game.offer_driver() and not game.dragging and not game.roof_focused:
			help = "Drag to Gearmill now or fit a second press after this lift" if partner==0 else "Drag the center gear to Brassworks during this lift"
		if spring_hint:
			production.spring_fork.roof_tag(self)
			help = "Gold hub → press for Burst   •   Hub → crank for Long pull"
	if paired_view(s) and not game.placing and not production.torque.opened: workshop_grips(s)
	if planning:
		var id: int = s.workshop_order
		var stop := grip_stop(s,id)
		goal = workshop_goal(s,id,stop)
		help = "Starts when funded   •   0 to cancel"
		if id==3 and s.seated[3]>=s.seat_limit(3):
			if game.band_ready(): help = "Turn the outer ring clockwise to 40%"
			elif game.can_haul(): help = "Pull the blue handle up to 50% while saving"
			else: help = workshop_wait(s,id,true)
		elif s.can_seat(id):
			var part: String = ["spindle","shaft","shaft","crown"][id]
			if id==2 and s.levels[2]: part = "copper wheel"
			help = "Turn the %s clockwise while saving" % part
			if id==0 and s.levels[0]==1: help = "Turn the roof gear clockwise while the mill earns brass"
			if id==1 and s.levels[1]: help = "Turn copper clockwise   •   16 → 20 teeth"
			if s.final_stroke(id): help = "Turn copper clockwise to finish the hand lift"
		elif s.has_follower(id):
			if s.follower_ready():
				help = "Turn gold counterclockwise to 32%%   •   %d → 16 teeth" % (24 if id==2 else 20)
			else: help = workshop_wait(s,id,true)
		elif s.has_bearing(id):
			if id==0 and s.bearing_ready(id):
				help = "Turn the top ring clockwise to lock the wheel at 22%"
				if not game.mill_guide_visible(): help = "Focus roof [F] to reach the locking ring"
			elif s.bearing_ready(id): help = "Turn the outer ring clockwise to lower the bearing"
			elif s.shutter_ready(id): help = "Turn the outside rim clockwise to close the shutter"
			else: help = workshop_wait(s,id,true)
		elif s.seated[id]>0:
			help = workshop_wait(s,id,true)
		if s.paired_workshops() and press_pays_first() and offer_roof(s,1) and game.seating<0 and not s.bearing_ready(id):
			help = "Turn the press rim counterclockwise to earn brass sooner"
			if game.carriage_radius(1)<32: help = "Both lifts [F] to reach the press rim"
		# Full brass and full lift share a scale. The lower tick marks
		# the mechanical stop, the upper tick the next funding threshold.
		var lift := hand_fraction(s,id)
		draw_rect(Rect2(437,776,390,3),EDGE)
		draw_rect(Rect2(437,776,390*lift,3),MINT)
		if stop>0: draw_rect(Rect2(436+390*stop,775,2,5),WHITE)
		draw_rect(Rect2(437,769,390,3),EDGE)
		draw_rect(Rect2(437,769,390*minf(1,s.brass/s.cost(id)),3),GOLD)
		if id==3 or s.final_pair(id) or s.shutter_stage(id):
			var target: int = s.next_workshop_grip(id)
			if target: draw_rect(Rect2(435+390.0*target/s.cost(id),766,4,9),MINT)
		elif (s.has_follower(id) and hand_percent(id)<32) or (s.has_bearing(id) and hand_percent(id)<roundi(100*s.BEARING_STOP)):
			draw_rect(Rect2(435+390.0*s.workshop_grip_price(id)/s.cost(id),766,4,9),MINT)
	var free_wheel: bool = not game.region and not game.inspecting and not game.placing and not game.pushing_roof and not game.hauling and game.seating in [-1,2] and s.workshop_order<0 and s.grip_site()==2
	if free_wheel:
		if game.socket_contains(game.screen_point(game.bench_source()),2) and game.offer_driver():
			help = "Drag the center to build   •   Turn the rim to lift the airship"
		elif s.seated[2]>0 and s.jobs.is_empty():
			help = "Airship held at %d%%   •   Turn the roof wheel to continue" % hand_percent(2)
		elif s.bell_routes():
			help = "Skyport lends rollers   •   Brassworks 4 makes a set" if s.separate_bearing() else "Skyport for airlifts   •   Brassworks for free bearings"
		elif destination==2:
			help = "Drag to the roof to fit   •   Turn its wheel to lift the airship"
		elif s.levels[2]<3 and s.jobs.is_empty():
			help = "Turn the copper wheel on the Skyport roof to raise the airship"
	if not game.region and not game.inspecting and s.workshop_order<0 and not game.pushing_roof:
		if live>=4 and not s.couplings[live-4]:
			goal = job_status(live)+"   •   Clutch open"
			help = "Drag a "+s.REGIONS[live-3]+" gear to the gold ring   •   Click to visit"
		elif live<0 and s.order:
			goal = "%s   •   %d / %d brass" % [s.job_name(s.order+3),floori(s.brass),s.order_price()]
			help = "Select the "+s.REGIONS[s.order]+" bridge to help by hand"
			if s.tooling_price(s.order) and s.tool_ready(s.order):
				if s.order==1 and s.projects[0]==1: help = "Visit Sunwheel to lift the blue crown"
				elif s.order==3 and not s.projects[2]: help = "Visit Tideforge to pull the gate handle"
				else: help = "Visit "+s.REGIONS[s.order]+(" to join the axle" if s.order==3 and s.projects[2]==2 else " to turn the "+tool_name(s,s.order).to_lower())
			elif s.hand_remaining(s.order)<=1e-7:
				help = "Hand lift seated   •   Power starts when funded"
		elif live<0 and not s.complete(5):
			for district in range(1,6):
				if not s.region_open(district) or s.complete(district): continue
				if district in [3,4]:
					var hovered = target(mouse)
					var choice := branch_preview(s,hovered)
					goal = choice[0]
					help = choice[1]
					if choosing and not game.panning and not game.dragging:
						var focus := branch_hover(hovered)
						if focus.x:
							lift_times(s,focus.x)
							var action: String = "Drag to either gold pair" if not focus.y else "Drag "+PAIRS[focus.y-1]+" to the teal hub"
							goal = s.job_name(focus.x+3)+"   •   "+action
							help = map_advice(focus.x,0)
						elif hovered not in ["visit3","visit4"] and branch_grip(3) and branch_grip(4):
							help = "Drag a teal hub to a gear pair   •   Restore both for Meridian"
				elif district==1 and mill_visit>0:
					goal = "Gearmill 3   •   %d brass   •   %s max" % [s.cost(0),mill_reward(s)]
					help = "Drag the drive gear to the Gearmill roof"
				elif game.island.districts.deploying.has(district):
					goal = bridge_title(s,district)
					help = "Select the bridge to watch   •   Fit gears at 100%"
				else:
					help = "Select the "+s.REGIONS[district]+" bridge to fit a gear pair"
					if game.map_buildable(district): help = "Drag a bridge hub to a gear pair   •   Tap to zoom in"
				break
		if s.levels[0] and s.jobs.is_empty() and not s.order and not game.dragging and not game.ledger:
			var site = target(mouse)
			if brass_hover(s):
				var output := brass_tip(s)
				goal = output[0]
				help = output[1]
			if is_same(site,"shift") and s.planned_job()<0 and not game.panning and not game.placing and not game.roof_focused:
				var tip := selector_tip(s)
				goal = tip[0]
				help = tip[1]
				mark_selector()
			if site is int and site in [0,1,2,3] and s.available(site):
				var preview := workshop_return(s,site)
				goal = preview[0]
				help = preview[1]
				if s.dock_routes() and site in [0,1]:
					help = dock_reward(s,site)
				elif s.bell_routes() and site in [1,2]:
					help = bell_reward(s,site)
				elif site==destination:
					goal = "%s   •   %d brass"%[s.next_goal(),s.cost(site)]
					help = "Drag the drive gear here   •   +%s brass/s"%amount(s.gain(site))
	if game.roof_focused and live<0 and s.planned_job()<0:
		help = "F to return to the drive   •   Drag a gear to your next site" if game.map_origin.auto and game.offer_driver() else "F for previous view   •   R for city overview"
	if free_wheel and (game.seating==2 or game.on_socket(mouse) or game.focused_workshop==2):
		var stop := roundi(100*s.SEAT_LIMIT)
		var price: int = s.cost(2)
		var action := "pay %d brass"%price if s.brass>=price else "queue  •  %d brass short"%ceili(price-s.brass)
		goal = "Airship lift   •   %d%% → %d%%   •   Lv. %d" % [hand_percent(2),stop,s.levels[2]+1]
		help = "Turn clockwise to %s   •   Release early to hold" % action
		socket_guide(s,2)
	if game.placing and not game.restart_drag_site:
		var mount: int = game.mount_at(game.pointer)
		if mount<0: first_fit_guide(true)
		# Draw the selected rim last where two guides intersect.
		var sites: Array[int] = [0,1,2,3]
		if mount>=0:
			sites.remove_at(mount)
			sites.append(mount)
		for i in sites:
			if not s.available(i): continue
			if s.starting() and i!=0: continue
			var ready: bool = s.brass>=s.cost(i)
			var path := placement_outline(i)
			var center: Vector3 = game.mount_point(i)
			if s.levels[i] and mount==i and game.island.loose.visible:
				var pin: Vector2 = game.screen_point(center)
				var gear: Vector2 = game.screen_point(game.island.loose.global_position)
				var along := pin.direction_to(gear)
				var rim: float = 800/game.zoom
				if pin.distance_to(gear)>1.35*rim:
					draw_dashed_line(pin+along*0.75*rim,gear-along*0.54*rim,MINT,2.0,5.0,true,true)
			socket_outline(path,mount==i,ready)
		if mount>=0:
			var price: int = s.cost(mount)
			var gain: float = s.gain(mount)
			goal = "%s   •   %d brass   •   %+.2f / sec" % [s.NAMES[mount],price,gain]
			if mount==2 and s.levels[2]: goal = "Airship lift   •   %d brass   •   +%s/s" % [price,amount(gain)]
			if mount==0 and s.levels[0]:
				goal = "Gearmill   •   %d brass   •   +%s/s   •   %s max" % [price,amount(gain),mill_reward(s)]
			help = "Release to fit   •   Move away to cancel" if price<=s.brass else ("Replace plan" if s.planned_job()>=0 and s.workshop_order!=mount else "Release to plan")+"   •   %d more brass" % ceili(price-s.brass)
			if s.dock_routes() and mount in [0,1]:
				help = "Release   •   "+dock_reward(s,mount)
			elif s.bell_routes() and mount in [1,2]:
				help = "Release to "+("build" if price<=s.brass else "plan")+"   •   "+bell_reward(s,mount)
			elif mount==destination:
				goal = "%s   •   %d brass"%[s.next_goal(),price]
			var tint := MINT if price<=s.brass else GOLD
			if mount in [1,2] and not s.levels[mount]:
				var feed = game.island.feeds[mount]
				draw_dashed_line(game.screen_point(feed[0].global_position),game.screen_point(feed[4].move_toward(feed[5],game.island.BEARING_RADIUS-game.island.FEED_INSET)),tint,2.0,6.0,true,true)
		elif s.dock_routes():
			goal = s.next_goal()
			help = "Mill for torque   •   Press makes the jack and saves %d brass"%s.JACK_PRICE
		elif s.bell_routes():
			goal = s.next_goal()
			help = "Keep one press to borrow Skyport rollers after the Bell" if s.separate_bearing() else "Fit either roof   •   Skyport for income or Brassworks for bearings"
		elif destination>=0:
			goal = s.next_goal()
			help = "Drop on the ring to build" if s.brass>=s.cost(destination) else "Drop on the dashed ring to plan"
		elif s.sunwheel_partner()>=0:
			var other: int = s.sunwheel_partner()
			goal = "Fit %s next   •   %d brass"%[s.NAMES[other],s.cost(other)]
			help = "Drop to build" if s.brass>=s.cost(other) else "Drop to plan   •   Turn the spindle while saving"
		elif s.starting():
			goal = "Fit the Gearmill"
			help = "Move the gear into the gold ring"
		elif s.levels[0]==1 and s.available(0) and not s.levels[1]:
			goal = "Fit the Gearmill roof"
			help = "Drop on the gold ring to build" if s.brass>=s.cost(0) else "Drop on the dashed ring to plan   •   Builds at %d brass"%s.cost(0)
		else:
			goal = "Choose a foundation"
			help = "Gold to build   •   Dashed to plan   •   Hold over a site for cost"
			if s.workshop_choice():
				goal = "Gearmill for torque   •   Brassworks for income"
				help = "Drop on a ring   •   Gold builds now   •   Dashed plans ahead"

	if game.region and not s.complete(game.region):
		var k: int = game.region-1
		var stop := roundi(100*(s.hand_start(game.region)+s.HAND_LIMIT))
		if not s.jobs.has(k+4):
			var price: int = s.project_price(k+1)
			goal = "%s   •   %d brass" % [s.PROJECTS[k][s.projects[k]],price]
			if s.order == game.region:
				var work := floori(100*s.prepared[k]/s.hand_stop(game.region)*s.HAND_LIMIT+0.000001)
				goal = "%s   •   %d%% built   •   %d / %d brass" % [
					s.PROJECTS[k][s.projects[k]],work,floori(s.brass),price]
				if game.rim_ready() and funding.x*s.rim_speed_limit(game.region)<s.hand_remaining(game.region):
					goal = "%s   •   %d%% built   •   Payment in %.1f s" % [s.PROJECTS[k][s.projects[k]],work,funding.x]
				help = opening_tip(s,game.region==1 and not stroke.is_empty()) if game.rim_ready() else "Hand lift seated   •   Power starts when funded   •   0 to cancel"
				if not game.rim_ready() and is_finite(funding.x):
					goal = "%s   •   %d%% built   •   Power in %.1f s" % [s.PROJECTS[k][s.projects[k]],work,funding.x]
					var benefit := rim_benefit(true)
					if benefit:
						var summary := "%s   •   %d%%   •   %s   •   Power in %.1f s" % [s.PROJECTS[k][s.projects[k]],work,benefit,funding.x]
						if ThemeDB.fallback_font.get_string_size(summary,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x<=475: goal = summary
					help = "%d / %d brass   •   %s   •   [0] Cancel" % [floori(s.brass),price,plan_tip(s)]
				draw_rect(Rect2(437,769,390,3),EDGE)
				draw_rect(Rect2(437,769,390*minf(1.0,s.brass/price),3),GOLD)
				var threshold: int = s.next_tool_price(game.region)
				var footing: bool = s.footing_stage(game.region)
				var tool_stop: float = s.LIFTS[1][1][2] if footing else s.tooling_stop(game.region)
				if s.tower_pull(game.region): tool_stop = s.FIRST_TOWER
				if s.globe_stage(game.region): tool_stop = s.GLOBE_SEAT
				if threshold and (s.pinion_stage(game.region) or work<roundi(100*tool_stop)):
					var tick := 437+390.0*threshold/price
					draw_rect(Rect2(tick-2,766,4,9),MINT)
					if s.brass<threshold and not game.rim_ready():
						help = tool_hint(s,game.region,threshold)
				if footing:
					if game.rim_ready(): help = "Turn outer rim clockwise to 50%   •   Raise the footing"
					elif work>=50: help = "Footing seated   •   Turn the rim again when funded"
				var milestone := plan_milestone(s,game.region)
				if milestone: help = milestone
			else:
				goal = project_summary(s,game.region)
				var extra := ""
				if k==0 and s.projects[k]==2: extra = "2× spring charge"
				if k==2: extra = "+%s N·m motor" % amount(s.TIDE_TORQUE)
				if k==4:
					extra = ["Unlock Zodiac","Unlock a tune","Unlock Eternal Sun","Power Northreach"][s.projects[k]]
				var verb := "Fit" if s.brass>=price else ("Replace plan" if s.planned_job()>=0 else "Plan")
				help = verb+" by dragging a gear pair to the hub"
				if first_pair(s):
					help = "Drag to the teal hub   •   Hold to test gears, release to "+("build" if s.brass>=price else "plan")
				if extra: help = extra+"   •   "+help
				if s.can_pair_cam(game.region):
					help = extra+"   •   Drag pair to pair to shift at 50%"
		else:
			if not s.couplings[k]:
				goal = job_status(k+4)+"   •   Motor disconnected"
				help = resume_tip(s,stop)
			else:
				var active: int = s.couplings[k]
				var other := 3-active
				if significant(other) and not next_stall[other-1] and not game.on_key(mouse):
					help = PAIRS[other-1]+"   •   "+tradeoff(other)
				elif times[other-1]<times[active-1] and significant(active) and not next_stall[other-1]:
					var saving: float = lift_paths[0][other-1].finish-lift_paths[0][active-1].finish
					help = "Keep %s   •   Full lift finishes %s sooner" % [PAIRS[active-1],duration_text(saving)]
				elif next_stall[active-1] and not next_stall[other-1] and is_finite(times[other-1]):
					help = "Fit "+PAIRS[other-1]+" before the next stage to avoid a stall"
				elif s.accepts_wind():
					help = "Turn the hub ring clockwise to wind   •   Drag center to shift"
				else:
					help = "Drag a gear pair to the hub to shift or pause"

		# A close-up of the rim can put the hub under the status bar.
		if not game.connected_drag and s.order!=game.region and not (game.flight and game.flight.is_running()) and not hub_in_view():
			help = "Zoom out or right-drag to bring the bridge hub into view"
			if pair_in_view(): help = "Drag a gear pair toward the edge to reveal the hub"
			if game.rim_ready(): help = "Turn the rim to %d%%   •   Zoom out to reach the hub" % stop
		if s.open_orrery(game.region) and not game.connected_drag:
			var price: int = s.project_price(2)
			var percent := floori(25.*s.prepared[1]/s.hand_stop(2)+.000001)
			goal = "Orrery   •   %d%% built   •   %s / %s brass"%[percent,balance(s.brass),balance(price)]
			if game.rim_ready():
				var degrees := ceili(rad_to_deg(s.hand_remaining(2,true)))
				var travel := "1 turn + %d°"%(degrees-360) if degrees>360 else "%d°"%degrees
				help = "Drag teal clockwise   •   %s to 25%%   •   Or fit a pair"%travel
				if game.turning_rim: help = "%d° left   •   Keep holding at the stop to choose a pair"%degrees
			else:
				help = "Drag a pair to the hub to "+("start" if s.brass>=price else "plan")+" the lift"
		if s.can_take_over(game.region) and game.rim_ready() and not game.connected_drag:
			if s.couplings[k]:
				help = "Turn rim clockwise to %d%%   •   Release for power" % stop
			elif s.jobs[k+4].has("return_slot"):
				goal = job_status(k+4)+"   •   Hand lift"
				help = "Turn rim to %d%%   •   Release for motor power" % stop
			if game.region in [1,2] and stop==25 and (s.couplings[k] or s.jobs[k+4].has("return_slot")):
				help = "Turn rim clockwise   •   %s at 25%%" % tool_name(s,game.region)
				if not s.couplings[k]:
					help = "%s at 25%%   •   Release for power" % tool_name(s,game.region)
		if game.globe_view() and s.jobs.has(5) and s.progress(5)>=s.GLOBE_STOP and s.couplings[1] and not game.connected_drag:
			help = "Motor raising the rings"
			if game.roof_focused: help += "   •   F to return"
		if game.region==3 and s.projects[2]==1 and s.jobs.has(6) and not game.connected_drag:
			if s.couplings[k] and s.lift_rpm(6)>0 and s.progress(6)>=s.TOWER_STOP:
				help = "Motor raising the last two towers" if s.progress(6)<0.85 else "Motor raising the last tower"
		if game.gate_ready() and not game.connected_drag and game.region==1:
			help = "Pull the blue crown up to 72% to help the motor"
			if game.gate_blocked(): help = "Orbit higher to see the tower crown"
			elif s.order==1:
				help = "Pull the blue crown up to 52% while saving"
			elif game.gate_start>=0:
				goal = job_status(4)+"   •   Tower lift"
				help = "Lift to 72%   •   "+("Release to resume" if s.jobs[4].has("return_slot") else "Refit gears to resume")
		elif game.gate_ready() and not game.connected_drag and game.region==2:
			help = "Pull the blue globe up to raise the rings"
			if game.gate_blocked(): help = "Press F to see the globe"
			elif s.globe_stage(2): help = "Pull the blue globe up to 60% while saving"
			elif game.gate_start>=0:
				help = "Lift to 75%   •   "+("Release to resume" if s.jobs[5].has("return_slot") else "Refit gears to resume")
		elif game.gate_ready() and not game.connected_drag and s.tower_pull(game.region):
			help = "Pull the gold tip to the ring   •   Finish the first tower"
			if s.jobs.has(6):
				help = "Pull the last gold tip to the ring   •   Motor takes over at 96%"
				if game.gate_blocked(): help = "Press F to see the last tower"
				elif game.gate_start>=0:
					goal = job_status(6)+"   •   Hand lift"
					help = "Lift to 96%   •   "+("Release for motor power" if s.jobs[6].has("return_slot") else "Refit gears to resume")
			elif game.gate_blocked(): help = "Press F to see the first tower"
		elif game.gate_ready() and not game.connected_drag and game.axle_mode():
			help = "Slide a blue axle end toward the gold ring"
			if game.gate_blocked(): help = "Press F to see both axle ends"
			elif s.axle_stop()==s.AXLE_ALIGN: help = "Slide either blue end inward to align the axle   •   Join at 6,350 brass"
			elif game.axle_side: help = "Join the halves at 50% to engage the wheel"
			elif not (game.axle_clear(-1) and game.axle_clear(1)):
				help = "Slide the marked end to the ring   •   F to see both ends"
		elif game.gate_ready() and not game.connected_drag:
			help = "Pull the blue handle along the rails to close the grates"
			if s.order==3:
				if game.gate_blocked(): help = "Press F to see the blue gate handle"
				elif s.second_gate(): help = "Pull to the gold ring to seat the second grate"
				else: help = "Pull to the gold ring to seat the first grate"
			elif game.gate_start>=0:
				goal = job_status(6)+"   •   Gate drive"
				help = "Pull along the rails to 77%   •   "+("Release to resume" if s.jobs[6].has("return_slot") or s.couplings[k] else "Refit gears to resume")
			elif game.gate_blocked():
				help = "F to see the gate   •   "+("Motor engaged" if s.couplings[k] else "Refit gears to resume")
			elif not s.couplings[k]: help = "Pull the gate   •   Refit gears to resume"
			else: help = "Pull the blue handle to seat all four grates"
		if game.region==3 and not s.projects[2] and s.jobs.has(6) and s.couplings[2] and not game.connected_drag:
			if s.progress(6)>=game.Outer.GATE_END: help = "Returning the handle to the tower bearings"
			elif s.progress(6)>=s.GATE_STOP-1e-8: help = "Four grates seated   •   Motor closing the deck"
		if game.region==1 and s.projects[0]==2 and s.jobs.has(4) and s.couplings[0] and not game.connected_drag:
			var lift: float = s.progress(4)
			if lift>=s.SAIL_STOP: help = "Sails spread   •   Motor locking the hub"
			elif lift>=s.SAIL_SEAT and lift<s.SAIL_START: help = "Watch the blue sail tip   •   Turn clockwise at 71.5%"
		if game.region==1 and s.sail_remaining()>1e-7 and not game.connected_drag:
			help = "Turn the blue sail tip clockwise to spread the sails"
			if game.pulling_sail:
				goal = job_status(4)+"   •   Sail drive"
				help = "Follow the arc to the gold ring"
			elif not game.sail_ready(): help = "Orbit to face the sails to help by hand"
			elif not s.couplings[0]: help = "Turn the blue tip   •   Refit gears to resume"
		if game.axle_mode() and s.jobs.has(6) and not game.connected_drag:
			var wheel: float = s.progress(6)
			if s.paddle_remaining()>1e-7 and not game.paddle_ready():
				help = "Press F to face the teal paddles"
			elif s.couplings[k] and not s.overloaded():
				if wheel>=s.BLADE_STOP-1e-8: help = "Paddles spread   •   Motor seating the rim"
				elif wheel>=0.75-1e-8: help = "Blades unfolding   •   Pull the paddles at 80%"
		if game.region==3 and s.projects[2]==3 and (s.order==3 or s.jobs.has(6)) and not game.connected_drag:
			var work_done: float = s.progress(6) if s.jobs.has(6) or s.prepared[2]>0 else 0.0
			if s.paddle_remaining()>1e-7 and not game.paddle_ready():
				help = "Press F to face the teal paddles"
			elif s.order==3:
				if work_done>=s.CASTING_STOP-1e-8:
					help = "Copper gears started   •   Pull again when funded"
				elif s.carriers_raised():
					help = "Carriers raised   •   Cast gears at %d brass" % s.CASTING_PRICE
				elif work_done>=s.JOURNAL_STOP-1e-8:
					help = "Journals seated   •   Pull again at %d brass" % s.CARRIER_PRICE
			elif work_done>=s.PADDLE_STOP and work_done<s.PINION_SLIDE and s.couplings[k]:
				help = "Casting gears   •   Pull the paddles again at 70%"
			elif work_done>=s.COUPLING_STOP-1e-8 and s.couplings[k]:
				help = "Gears meshed   •   Motor seating the coupling"
		if game.paddle_ready() and not game.connected_drag:
			help = "Pull the teal paddles along the arrow to help"
			if game.pulling_paddle:
				goal = job_status(6)+"   •   Paddle drive"
				help = "Pull to the gold ring   •   Cast gears to 60%"
			if s.order==3:
				help = "Pull the paddles to seat the journals at 35%"
				if s.carriers_raised():
					help = "Pull the paddles to cast the copper gears to 55%"
				elif s.journals_seated():
					help = "Pull the paddles to raise the carriers to 45%"
			elif not game.pulling_paddle and not s.couplings[k] and s.jobs.has(6):
				help = "Pull the paddles   •   Refit gears to resume"
			if game.axle_mode():
				help = "Pull the teal paddles to spread the wheel to 92%"
				if game.pulling_paddle: help = "Pull to the gold ring   •   Motor takes over at 92%"
				if not s.couplings[k] and not s.jobs[6].has("return_slot"):
					help = "Pull to 92%   •   Refit gears to finish the wheel"
			if s.sliding_pinions():
				help = "Pull the paddles to mesh both copper gears"
				if game.pulling_paddle:
					help = "Pull to the ring, then grab again" if s.progress(6)<s.PINION_CONTACT else "Gears meshed   •   Pull to 90%"
					if paddle_contact().is_finite(): help = "Gears mesh at 85%   •   Keep pulling to the ring"
			if game.pulling_paddle and game.paddle_slip*game.PADDLE_RADIUS*800/game.zoom>14:
				help = "Clutch slipped   •   Release and pull the paddles more slowly"
			elif game.pulling_paddle and not stroke.is_empty() and stroke[0].distance_to(stroke[-1])<2 and s.paddle_remaining()*s.PADDLE_RATIO>0.08:
				help = "Release and pull again to keep turning the wheel"
			elif not game.pulling_paddle and stroke.is_empty() and not (game.flight and game.flight.is_running()):
				help = "Orbit or zoom in to uncover the paddles"
		if game.region in [1,2] and s.projects[k]==2 and s.jobs.has(k+4) and s.progress(k+4)<s.HAND_LIMIT:
			if not game.connected_drag and not game.turning_rim and game.over_roof_pinion(mouse):
				help = "Roof gear unlocks at 25%   •   Turn the outer rim first"
		if s.solar_cage(game.region) and s.progress(8)>=s.CAGE_STOP-1e-8 and not game.connected_drag:
			if s.couplings[k]:
				var ignition: float = clampf(inverse_lerp(s.CAGE_STOP,1.0,s.progress(8)),0,1)
				var rpm: float = s.lift_rpm(8)*s.dial_ratio(5)
				goal = "Ignition %d%%   •   Cage %s" % [floori(ignition*100),rpm_text(rpm)]
				var degrees := ceilf(rad_to_deg(s.jobs[8].left*s.dial_ratio(5)))
				help = "%d° to light the Sun   •   2 drum turns per cage turn" % degrees
			else:
				help = "Ignition needs power   •   Drag a gear pair to the hub"
		if s.inlay_stage(game.region) and not game.connected_drag:
			if game.early_pinion():
				help = "Turn the copper gear counterclockwise to lay the gold marks"
				if game.turning_pinion:
					goal = job_status(8)+"   •   12 → 60 teeth"
					help = "Bring the blue stripe to the gold ring   •   5:1 reduction"
			elif s.couplings[k]:
				help = "Inlay   •   Copper gear unlocks at 63%" if s.progress(8)<s.INLAY_START else "Motor seating the last gold marks"
		elif game.early_pinion() and not game.connected_drag:
			help = "Turn the copper gear counterclockwise to %d%%"%roundi(s.pinion_stop(game.region)*100)
			if s.sail_shaft_stage(game.region):
				help = "Turn copper counterclockwise to extend the sail shaft"
				if s.jobs.has(4):
					goal = "Sail shaft   •   %d%% extended" % floori(100*inverse_lerp(s.TOWER_CAM,s.SAIL_SEAT,s.progress(4)))
			if not game.pinion_clear(): help = "F to bring the copper gear into view"
			elif s.spire_pinion(game.region):
				help = "Turn copper counterclockwise to raise the spires to 40%"
				if game.turning_pinion: help = "Bring the blue stripe to the gold ring   •   5:1 reduction"
			elif s.dial_pinion_stage(game.region):
				var part := "cradle" if s.cradle_stage(game.region) else "dial"
				help = "Turn the copper gear counterclockwise to raise the "+part+" to 45%"
				if game.turning_pinion:
					help = "Bring the blue stripe to the gold ring   •   5:1 reduction"
			elif game.turning_pinion and s.sail_shaft_stage(game.region): help = "Bring the blue mark to the gold ring to seat the shaft"
			elif game.turning_pinion: help = "Three turns of copper drive one turn of the "+("collar" if game.region==1 else "roof")
		if s.socket_drive(game.region) and s.jobs.has(k+4) and s.couplings[k] and not game.connected_drag:
			var work: float = s.progress(k+4)
			var roofs := "%d/%d roofs up" % [s.roofs_seated(work),s.ROW_HOUSES]
			if work>=s.LAST_HOUSE_STOP-1e-8: help = roofs+"   •   Motor finishing the row"
			elif work>=s.DIAL_STOP-1e-8: help = roofs+"   •   Turn the center gear again at 66%"
		if game.region==4 and s.projects[3]==3 and s.jobs.has(7) and s.couplings[3] and not game.connected_drag:
			if s.progress(7)>=s.RAIL_STOP-1e-8: help = "Motor launching the last balloon"
			elif s.progress(7)>=s.TOW_STOP-1e-8 and not game.dial_ready(): help = "First balloon filling   •   Watch for the teal rail"
		if s.first_roof_remaining(game.region)>1e-7 and not game.connected_drag:
			help = "Copper counterclockwise   •   First roof +%d brass"%ceili(s.roof_brass_left(game.region)-.00001)
			if stroke.is_empty(): help = "Press F to see the copper gears"
			if game.socket_pin>=0:
				help = "Turn counterclockwise to 34%%   •   %d brass left"%ceili(s.roof_brass_left(game.region)-.00001)
				if game.dial_slip>.3: help = "Clutch slipped   •   Regrip the copper gear and slow down"
		elif s.order==game.region and s.socket_drive(game.region) and not game.connected_drag and s.assembling(k+4) and s.roofs_seated(s.progress(k+4))==1 and not game.dial_ready():
			help = "First roof up   •   "+tool_hint(s,game.region,s.tooling_price(game.region))
		if game.dial_ready() and not game.connected_drag:
			var drive := "Clock"
			var action := "Turn the teal roof"
			var mark := "blue mark"
			help = "Turn the teal roof clockwise to raise the clock"
			if game.region==2 and s.projects[1]==2:
				drive = "Ring"
				help = "Turn the teal roof clockwise to lift the rings to 50%"
				if s.indexing_orrery(2): help = "Turn the teal roof clockwise to lift the rings to 43%"
			if s.socket_drive(game.region):
				drive = "Terrace" if game.region==1 else "Lantern"
				action = "Turn the center gear"
				help = "Turn the center gear clockwise   •   Motor resumes at 50%"
				if s.order==game.region: help = "Turn the center gear clockwise to 40% while saving"
				elif s.progress(k+4)>=s.LAST_HOUSE_START-1e-8:
					help = "Turn clockwise to lift the last roof   •   Motor resumes at 83%"
			elif game.region==1:
				drive = "Tower"
				action = "Turn the collar"
				mark = "blue key"
				help = "Pull the collar key to the gold ring to finish the tower"
			elif s.dome_drive(game.region):
				drive = "Dome"
				action = "Turn the roof"
				mark = "roof key"
				help = "Turn the marked roof key clockwise   •   Motor resumes at 94%"
			elif s.finial_drive(game.region):
				drive = "Lantern key"
				action = "Turn the key"
				mark = "key"
				help = "Turn the key clockwise to raise the lantern tops"
			elif game.region==3:
				drive = "Tower"
				action = "Crank the lift"
				mark = "crank"
				help = "Turn either blue crank clockwise   •   Motor resumes at %d%%" % roundi(s.TOWER_STOP*100)
				if s.order==3: help = "Turn a blue crank clockwise to 40% while saving"
				elif not s.couplings[k]: help = "Turn either blue crank clockwise   •   Refit gears to resume"
			elif s.quay_drive(game.region):
				drive = "Quay"
				action = "Turn the rail"
				mark = "teal grip"
				help = "Turn the teal grip clockwise   •   Motor resumes at 75%"
				if s.projects[3]==3: help = "Turn the teal rail clockwise to launch the second balloon"
				if s.seating_quay():
					help = "Turn the teal grip clockwise to %d%%" % roundi(s.tooling_stop(4)*100)
					if s.order==4: help += " while saving"
					elif s.projects[3]==3: help += "   •   Then grab the mast"
			elif game.region==4:
				drive = "Fleet"
				action = "Tow the mast"
				mark = "mast"
				help = "Tow the teal mast clockwise to launch the balloons"
			elif game.viaduct():
				drive = "Viaduct"
				action = "Turn the winch"
				mark = "blue handle"
				help = "Turn the blue handle clockwise to seat the last pier at 76%"
				if s.order==5: help = "Turn the blue handle clockwise to 40%   •   More after payment"
			elif game.region==5 and s.order==5:
				drive = "Zodiac"
				help = "Turn the Zodiac clockwise to 35%   •   Copper gear at 49,000"
				if s.projects[4]==1: help = "Turn the dial clockwise to 35%   •   Copper gear at 32,000"
				if s.projects[4]==3:
					help = "Turn the Zodiac to 35%   •   Copper gear at 59,000 brass"
					if s.brass>=s.SPIRE_FINISH_PRICE: help = "Turn the Zodiac clockwise to raise the spires to 45%"
			elif s.ring_drive(game.region):
				drive = "Outer ring"
				action = "Turn the outer ring"
				mark = "blue stud"
				help = "Guide the blue stud along the arc to raise the rings to 80%"
			elif s.sun_lift(game.region) and not s.solar_cage(game.region):
				drive = "Spires"
				action = "Turn the Zodiac"
				help = "Turn the Zodiac clockwise to raise the spires to 45%"
			elif s.solar_cage(game.region):
				drive = "Sun cage"
				action = "Turn the cage"
				mark = "marked spoke"
				help = "Turn the Sun cage clockwise to 90%   •   Power lights the core"
			elif game.region==5:
				drive = "Zodiac"
				action = "Turn the dial"
				help = "Turn the blue mark clockwise to seat the dial" if s.projects[4]==1 else "Turn the dial clockwise to lift the rings"
			if game.turning_dial:
				goal = job_status(k+4)+"   •   "+drive+" drive"
				if s.socket_drive(game.region) and s.progress(k+4)>=s.LAST_HOUSE_START-1e-8:
					goal = job_status(k+4)+"   •   %d/%d roofs up" % [s.roofs_seated(s.progress(k+4)),s.ROW_HOUSES]
				help = "Bring the "+mark+" to the gold ring"
				if game.ellipse_grip and not s.solar_cage(game.region):
					help = "Follow the arc to the gold ring"
					if game.roof_key(): help = "Follow the arc or pull straight to the gold ring"
				if winch_first_arc():
					help = "Follow the blue handle through the gold ring to the next arc"
				elif game.region in [3,4] and game.dial_slip*game.dial_radius()>14:
					help = "Clutch slipped   •   Release and pull the grip more slowly"
				elif game.ellipse_grip and game.roof_key() and game.orbit_grip.least<=0:
					if not game.crank_pending: help = "Clutch slipped   •   Release and pull the key more slowly"
				elif game.ellipse_grip and game.orbit_grip.least<=0 and not s.solar_cage(game.region):
					help = "Clutch slipped   •   Release and turn the dial more slowly"
				elif game.ellipse_grip and game.orbit_grip.least<=0:
					help = "Clutch slipped   •   Release and turn the spoke more slowly"
				elif s.dome_drive(game.region) and game.orbit_grip.least<=0:
					help = "Clutch slipped   •   Release and turn the roof key more slowly"
				elif s.ring_drive(game.region) and game.orbit_grip.least<=0:
					help = "Clutch slipped   •   Release and drag the blue stud more slowly"
			elif game.crank_blocked():
				help = "Orbit higher to see the cranks"
				if s.order!=3: help += "   •   "+("Motor engaged" if s.couplings[k] else "Refit gears to resume")
			elif not s.couplings[k] and s.order!=game.region:
				help = action+"   •   Refit gears to resume"
			if s.socket_drive(game.region) and not game.turning_rim and game.roof_focused and game.dial_ready() and s.progress(k+4)<s.LAST_HOUSE_START-1e-8:
				help = "Center clockwise   •   Copper counterclockwise for fine control"
			if not game.turning_rim and s.roof_brass_left(game.region)>.001 and s.progress(k+4)>=s.HAND_LIMIT-1e-8:
				help = "Center for speed   •   Copper earns up to %d brass"%ceili(s.roof_brass_left(game.region)-.00001)
			if game.turning_dial and s.socket_drive(game.region) and game.dial_slip>.3:
				help = "Clutch slipped   •   Grab the blue mark again and slow down" if game.socket_pin<0 else "Clutch slipped   •   Turn copper more slowly"
			elif game.socket_pin>=0 or (not game.turning_rim and game.socket_pin_at(mouse)>=0):
				help = "Turn copper counterclockwise   •   12 → 32 teeth"
				if s.roof_brass_left(game.region)>.001:
					help = "Copper counterclockwise   •   %d brass left"%ceili(s.roof_brass_left(game.region)-.00001)
			elif game.turning_pinion or (not game.turning_rim and game.on_roof_pinion(mouse)):
				help = "Copper gear   •   Counterclockwise   •   3:1 reduction"
	elif game.inspecting:
		help = "Tap copper to shift   •   Shift + drag to pan"
		if s.starting():
			if game.island.taps_pending(): help = "Follow the gold handle   •   X to shift"
			elif not s.accepts_wind(): help = "Press G to return and fit the copper gear"
			elif s.crank_slack>0.0001: help = stroke_tip(s)
			else: help = "Drag the gold handle clockwise   •   X to shift"
	var rescue := running_route(s)
	if s.overloaded():
		var warning := stall_warning(s,game.region)
		goal = warning[0]
		help = warning[1]
	elif not game.connected_drag and rescue.y:
		var pair: int = s.couplings[game.region-1]
		if rescue_shift(s,game.region):
			help = "Tap Reduction to fit both gears   •   Or press X then 1" if rescue.x else "Tap Reduction to shift   •   1"
		elif rescue.y!=pair and is_finite(lift_paths[0][rescue.y-1].finish):
			help = "Drag %s to the hub" % PAIRS[rescue.y-1]
			if rescue.x: help += "   •   Press X before release"
		else:
			help = faster_path(pair,s.drive,true)
		help_tint = GOLD
	elif near_stall(s):
		help = "Near stall   •   Press X for more torque and faster lifting"
	# Keep the load in the title, but show the hand stroke while the player
	# is already using the hub. A stall must not obscure the ratchet.
	if is_finite(game.rim_pickup) and game.dial_slip*game.rim_radius()>14:
		help = "Rim slipping   •   Release and turn more slowly"
		help_tint = GOLD
	if game.winding and not starter:
		help = winding_hint(s)
		if game.winding_hub and not s.overloaded():
			var benefit := key_result(s,game.winding_hub)
			if benefit:
				goal = s.job_name(game.winding_hub+3)+"   •   "+benefit
				if key_stored and s.crank_slack<=0: help = "Extra charge stays in the spring   •   "+("Spring full" if not s.accepts_wind() else "%d° to click"%click_degrees(s))
		elif not game.winding_hub and s.accepts_wind(): crank_guide(s)
	if pulling:
		var id: int = game.connected_drag
		var option := map_option(id,drop)
		help = map_advice(id,option)
		goal = s.REGIONS[id]+"   •   "+("Choose a gear pair" if not option else PAIRS[option-1])
		if game.map_project>=0:
			goal = s.job_name(id+3)+"   •   "+(PAIRS[option-1] if option else "Choose a gear pair")
			if option and lift_paths[0][option-1].overlap:
				var price: int = s.PROJECT_COSTS[id-1][game.map_project]
				goal += "   •   "+("%d brass" % price if s.brass>=price else "%d left" % ceili(price-s.brass))
				var finish := map_finish(option-1)
				if not is_finite(finish): help_tint = CORAL
				else:
					var full := goal+"   •   Both "+duration_text(finish)
					if ThemeDB.fallback_font.get_string_size(full,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x<=475: goal = full
			elif not option and lift_paths[0][0].overlap:
				goal = s.job_name(id+3)+"   •   Time for both lifts"
			elif option and not is_finite(lift_paths[0][option-1].finish):
				help_tint = CORAL
				goal += "   •   "+str(s.PROJECT_COSTS[id-1][game.map_project])+" brass"
			elif drop: goal += "   •   Release to plan" if s.waiting_for_brass(id) else "   •   Release to fit"
			elif option: goal += "   •   Drag to hub"
			if game.queue_bridge() and not drop:
				var serial := serial_finish(option)
				var first: String = s.job_name(10-id)
				if game.queue_drop(game.pointer):
					goal = "Release to queue %s after %s"%[s.job_name(id+3),first]
					var result := "Both in "+duration_text(serial) if is_finite(serial) else "Stall   •   Check torque"
					var shared = lift_paths[0][option-1].overlap
					if shared and shared.torque_finish+30<minf(serial,map_finish(option-1)):
						result = "X then Together in "+duration_text(shared.torque_finish)
					elif is_finite(serial) and not is_finite(map_finish(option-1)):
						result += "   •   Avoids stall"
					help = "%s   •   %d brass at start   •   %s"%[PAIRS[option-1],s.PROJECT_COSTS[id-1][game.map_project],result]
					help_tint = GOLD if is_finite(serial) else CORAL
				else:
					goal = "%s   •   %s"%[s.job_name(id+3),PAIRS[option-1]]
					help = "Near hub to fit   •   Other hub to queue after "+first
			if cut_cam.district_menu:
				cut_cam.draw_district(self)
				var limit := cut_cam.limit_at(game,game.pointer)
				goal = "Release for "+s.REGIONS[id]+"   •   All lifts"
				help = "Slide to a stop or equipment   •   Esc cancels"
				if not limit:
					goal = "Release outside to cancel"
				elif cut_cam.supply_at(game,game.pointer)==s.Supply.BOTH:
					goal = "All lifts   •   Bearings + counterweight"
					help = "Move bearings now   •   Pay freight at the heavy lift"
				elif cut_cam.supply_at(game,game.pointer):
					var air: bool = cut_cam.supply_at(game,game.pointer)==s.Supply.AIRSHIP
					goal = "All lifts   •   "+("Fly a counterweight" if air else "Move bearings")
					help = "Pay at the heavy lift   •   Esc cancels" if air else "One set   •   Stays fitted after the run"
				elif not cut_cam.district_drop(game,game.pointer):
					goal = "Stop after "+s.PROJECTS[id-1][limit-1]
					help = "Pay per lift   •   No shared gear   •   [0] Stop orders"
				if not is_finite(cut_cam.forecast.get("finish",INF)) and limit:
					goal = "Route stalled"
					help = "Release to cancel"
			elif cut_cam.enabled(game):
				cut_cam.draw(self)
				var route := cut_cam.target(game,game.pointer)
				if cut_cam.opening(game) and (route>=0 or not drop):
					goal = "Both lifts   •   %s first   •   %s"%[s.job_name(id+3),PAIRS[option-1]]
					help = "Drop on a route for both, or the near hub for one"
					if route==1: help = cut_cam.hint if cut_cam.hint else "Save for both, then time the second for a precision gear"
					elif route==0: help = "Each starts as soon as you can pay"
					elif route==2: help = "Finish the first lift before starting the second"
				elif route==1:
					goal = "Time the final tooth to the first lift’s finish"
					help = cut_cam.hint if cut_cam.hint else "Release for a precision gear   •   %d brass at start"%s.lift_price(id+3)
				elif route>=0:
					goal = "Release for "+cut_cam.TITLES[route]+"   •   "+PAIRS[option-1]
					help = "%d brass at start   •   Times include both lifts"%s.lift_price(id+3)
				elif not drop and not game.queue_drop(game.pointer):
					help = "Drop on the Windmill to time the cut, or pick a route"
			if s.district_run and s.district_run!=id and s.projects[s.district_run-1]+1<s.district_limit:
				help = "Starting here stops future "+s.REGIONS[s.district_run]+" orders"
				help_tint = GOLD
		elif game.swap_step>=0:
			goal = s.job_name(id+3)+"   •   "+PAIRS[option-1]+("   •   Release to shift" if drop else "   •   Drag to hub")
			var here: float = lift_paths[0][option-1].finish
			var shifted: float = lift_paths[1][option-1].finish
			if game.swap_at_selector(game.pointer):
				goal = "Release for "+("Torque" if s.drive else "Speed")+" + "+PAIRS[option-1]
				help = "This lift   •   "+(duration_text(shifted) if is_finite(shifted) else "Would stall")+"   •   No brass cost"
				help_tint = GOLD if is_finite(shifted) else CORAL
				if s.drive and option==1:
					help = "%.1f → %.1f N·m   •   "%[s.drum_capacity(id,2),s.drum_capacity(id,1,false)]+(duration_text(shifted) if is_finite(shifted) else "Would stall")
			elif not drop and selector_visible():
				help = "Bridge hub for the pair   •   Center gear to shift both"
			elif shifted+1.<here:
				help = "%s now   •   [X] for %s   •   %s"%[map_forecast(option-1),"Torque" if s.drive else "Speed",duration_text(shifted)]
				help_tint = GOLD
		elif option and option==s.couplings[id-1]: goal += "   •   Already fitted"
		elif drop: goal += "   •   Release to fit"
		elif option: goal += "   •   Drag to hub"
	elif game.connected_drag and game.region:
		var hub: Vector2 = game.screen_point(game.island.districts.lines[game.region].origin)
		var docked: bool = game.hub_drop(game.pointer)
		var option: int = game.spare_pair if game.spare_pair else game.pair_drop(game.pointer)
		var fitted: int = s.ordered_slot if s.order==game.region else s.couplings[game.region-1]
		if game.releasing and docked:
			goal = "Release to cancel plan" if s.order==game.region else "Release to open clutch"
			help = "Move away from the hub to keep the connection"
		elif game.releasing and (not option or option==fitted):
			goal = "Drag to hub to cancel plan" if s.order==game.region else "Drag to hub to open clutch"
			help = "Release over empty space to keep the connection"
		elif option:
			var action := "Drag to hub" if game.spare_pair and not docked else "Release to fit"
			if not s.jobs.has(game.region+3):
				var price: int = s.project_price(game.region)
				if not game.spare_pair or docked:
					action = "Release to build" if s.brass>=price else "Release to plan"
					if s.brass<price and s.planned_job()>=0 and game.region!=s.order: action = "Replace plan"
				action += "  ·  %d brass" % price
			goal = PAIRS[option-1]+"   •   "+action
			help = tradeoff(option)
			var preview = lift_paths[0][option-1]
			if not is_finite(preview.finish) or (preview.overlap and not is_finite(preview.overlap.together)):
				help_tint = CORAL
			if s.overloaded() and s.jobs.has(game.region+3) and not (game.releasing and option==s.couplings[game.region-1]):
				help = load_preview(s,game.region,option)
			elif not game.releasing and rescue.y==option and rescue.x:
				var drive := "Torque" if s.drive else "Speed"
				var now := "Finish in "+duration_text(preview.finish) if is_finite(preview.finish) else "Would stall"
				help = "%s   •   %s [X] before release · %s" % [now,drive,duration_text(lift_paths[1][option-1].finish)]
			if s.test_slot:
				var mode := "Torque" if s.drive else "Speed"
				help = "X to try "+mode+"   •   Move away to cancel"
				if not is_finite(lift_paths[1][option-1].finish): help = "Keep "+("Speed" if s.drive else "Torque")+"   •   "+mode+" would stall"
				if game.test_shift_drop(game.pointer):
					goal = "Release for "+mode+" + "+PAIRS[option-1]
					help = ("Build now" if s.brass>=s.project_price(1) else "Plan")+"   •   %d brass   •   Pull back to keep gear"%s.project_price(1)
					help_tint = MINT
				elif not is_finite(preview.finish):
					goal = PAIRS[option-1]+"   •   Would stall"
					help = "Pull left for Torque or press X" if game.test_shift_end().is_finite() else "Try Reduction or press X for Torque"
					help_tint = CORAL
				elif game.test_shift_end().is_finite():
					help = "Pull "+("left" if s.drive else "right")+" for "+mode+"   •   X to test   •   Esc cancels"
					if not docked: goal = "Release here to cancel"
		else:
			goal = "Choose a gear pair"
			help = "Drag onto either wheel to compare the drive"
		# Compare the actual second load before paying.
		if game.cam_project>=0 and game.spare_pair and not docked:
			var first: int = game.spare_pair-1
			var route = lift_paths[0][first]
			var timed := is_finite(route.change_finish)
			var single := duration_text(route.finish) if is_finite(route.finish) else "Stall"
			var both := duration_text(route.change_finish) if timed else "Stall"
			goal = "%s → %s at 50%%   •   %d brass"%[PAIRS[first],PAIRS[1-first],s.PROJECT_COSTS[4][game.cam_project]]
			help = "Hub  ·  %s   •   Other pair  ·  %s"%[single,both]
			help_tint = WHITE
			if game.cam_drop(game.pointer):
				help = "Release to build in %s   •   Without shift  ·  %s"%[both,single] if timed else "Shift would stall   •   Move away to cancel"
				var shifted: float = lift_paths[1][first].change_finish
				if shifted+5<route.change_finish:
					help = "Release for "+both if timed else "Shift would stall"
					help += "   •   X before release for "+duration_text(shifted)
				help_tint = MINT if timed else CORAL
		elif (game.releasing or game.spare_pair) and not hub_in_view():
			var tip: Vector2 = game.pair_target(hub)
			var dir := tip.direction_to(hub)
			var wing := dir.orthogonal()*7
			draw_circle(tip,16,INK)
			draw_arc(tip,16,0,TAU,32,GOLD,2,true)
			draw_colored_polygon(PackedVector2Array([tip+dir*10,tip-dir*5+wing,tip-dir*5-wing]),GOLD)
			help = "Drag toward the gold arrow to bring the hub into view"
	var sun_visible := sun_guide(s)
	if sun_visible and live<0 and s.planned_job()<0:
		goal = s.North.objective(s)
		help = "Select the Sun to continue   •   K for the full map" if s.North.resume_site(s)>=0 else "Select the Sun to open Northreach"
		if game.dawn_visible():
			dawn_guide()
			var price: int = s.North.price(s,0)
			var cost := "%s brass"%balance(price)
			goal = "Dawn Gate   •   "+cost+" to link"
			help = "Drag Sun to gate   •   Light the beacon to open Forge and Mint"
			if is_same(target(mouse),"dawn_gate"):
				help = "Tap to inspect   •   Drag to the Sun to link"
			if game.linking_dawn: help = "Drag to compare gears   •   Release here to inspect"
	if s.north_site>=0:
		var site: int = s.north_site
		goal = "%s   •   %s"%[s.North.NAMES[site],s.North.STAGES[s.north[site]]]
		help = "Select the Sun to inspect "+s.North.NAMES[site]+"   •   K for map" if sun_visible else "Northreach   •   K to inspect the drive"
		if s.north_left==0:
			goal += "   •   Saving %s more brass"%amount(ceili(s.North.price(s,site)-s.brass))
			help = "Starts automatically   •   "+("Select the Sun to inspect" if sun_visible else "K to inspect the drive")
		else:
			goal += "   %d%%"%(s.North.fraction(s,site)*100)
			if s.steady_speed(s.drive)==0: help = "Stalled   •   K to shift the northern gears"
	if game.region and game.region==s.order and s.queued_after() and not game.dragging and not game.inspecting:
		goal = "%s queued after %s   •   %d brass at start"%[s.job_name(s.order+3),s.job_name(10-s.order),s.order_price()]
		if s.cut_order(): goal = "Precision cut   •   %s starts at the Windmill mark"%s.job_name(s.order+3)
		if not game.rim_ready() and not game.dial_ready(): help = "Return to Overview to watch both bridges   •   [0] Cancel"
	if not game.region and not game.dragging and not game.inspecting and not game.ledger and live in [6,7] and not s.overloaded():
		var next := 10-live
		if s.queued_after():
			goal = "%s   →   %s   •   %s"%[job_status(live),s.job_name(s.order+3),PAIRS[s.ordered_slot-1]]
			help = "Queued   •   %d brass at start   •   [0] Cancel"%s.order_price()
			if s.cut_order():
				goal = "Windmill   •   "+s.job_name(s.order+3)+" at the cut mark"
				var delay: float = s.cut_delay(s.queued_after(),s.ordered_slot)
				help = ("%.2f turns to start"%[maxf(0.,delay)/TAU] if is_finite(delay) else "Drum paused")+"   •   %d brass   •   [0] Cancel"%s.order_price()
		elif game.map_buildable(next):
			help = "Drag a pair to its hub to fit or the working hub to queue"
			if s.precision_gear(s.bridge_gears.find(0)):
				help = "Open brass and drag the gold rim for +3 N·m or +20% brass"
			elif s.clutch_fitted() and s.bridge_gears.size()<3:
				if s.cut_delay(7-next,1)>0: help = "Drag a spare pair to the Windmill for a precision gear"
			elif s.clutch_available(0) and s.bridge_gears.size()<3:
				help = "Open brass and drag the first gear to Auto for timed cuts"
	if cut_cam.live(game) and not s.order and not s.district_run and not s.overloaded() and production.torque.slow(s):
		var active_site: int = s.live_district()
		if s.cam_slot(active_site) and production.torque.lift.warning(s,production.torque)<0:
			help = "Timed shift armed   •   "+PAIRS[s.cam_slot(active_site)-1]+" at the chime"
		else:
			help = "Drag the spare pair to its hub or tap a time to shift"
	if not game.region and not game.dragging and not game.inspecting and not game.ledger:
		if s.parked_bridge():
			var held: int = s.parked_bridge()
			goal = "%s first   •   %s resumes next"%[s.REGIONS[7-held],s.REGIONS[held]]
			help = "Reconnect the waiting pair to run both again"
			if s.overloaded(): help = "Stalled   •   Tap the bar under Wind for torque"
		elif s.shared_drive() and not s.overloaded():
			help = "Drag a spare to compare gears   •   Hub to hub for priority"
		elif s.district_run:
			var id: int = s.district_run
			goal = "Auto   •   %s   •   %d/%d"%[s.job_name(id+3),s.projects[id-1]+1,s.district_limit]
			help = "Through "+s.PROJECTS[id-1][s.district_limit-1]+"   •   [0] Stop future orders"
			if not s.order and s.projects[id-1]+1==s.district_limit:
				help = "Last lift   •   "+("Adds %s N·m motor torque"%amount(s.TIDE_TORQUE) if id==3 else "Increases brass per turn")
			if s.district_delivery>=0:
				var equipped := "Bearings   •   " if s.bearing_site==id else ""
				var fee: int = s.freight_price(s.PROJECT_COSTS[id-1][s.district_delivery])
				help = equipped+"%d freight at %s   •   [0] Stop"%[fee,s.PROJECTS[id-1][s.district_delivery]]
			if s.overloaded(): help = "Stalled   •   Tap the bar under Wind for torque"
		elif s.pair_mode>=0:
			goal = "%s   •   %s then %s"%[cut_cam.TITLES[s.pair_mode],s.job_name(s.order+3),s.job_name(10-s.order)]
			help = "Saving %d / %d brass   •   [0] Cancel"%[int(s.brass),s.order_price()]
		elif s.clutch_fitted() and s.bridge_gears.size()<3 and s.jobs.is_empty() and game.map_buildable(3) and game.map_buildable(4) and mini(s.projects[2],s.projects[3])<3:
			help = "Pair → district tab for auto   •   Windmill for a gear"
		elif s.jobs.is_empty() and ((game.map_buildable(3) and s.projects[2]<3) or (game.map_buildable(4) and s.projects[3]<3)):
			help = "Drag a bridge pair to its tab to restore the district"
	cut_cam.gauge(self)
	var torque_hint := cut_cam.draw_live(self)
	if torque_hint: help = torque_hint
	if game.panning or game.orbiting() or aiming_pivot():
		goal = "Shift + click to set the orbit pivot"
		help = "Shift + drag or right-drag to pan   •   R to reset"
	elif game.orbit_hint>0 and not game.dragging:
		help = "Shift + click a part to orbit around it   •   Shift + drag to pan"
	if connecting and not s.overloaded() and not s.jobs.has(game.region+3) and s.order!=game.region:
		goal = bridge_title(s)
		help = "Fit gears at 100%%   •   Shaft %.1f rpm   •   X to shift" % (s.speed*s.ratio(s.drive)*60/TAU)
	if game.placing and s.starting():
		var slot := int(s.drive!=game.fit_shift)
		first_lift_seconds(s)
		goal = "Gearmill   •   %s   •   %.2f s lift"%["Speed 2:1" if slot else "Torque 1:1",prime_times[slot]]
		if game.mount_at(game.pointer)==0:
			help = "Release to fit   •   X to change ratio"
		elif game.fit_shift:
			help = "Shift on fit   •   Drop in the gold ring   •   X to undo"
		elif not game.fit_passed and game.fit_shift_radius()>0:
			help = "Drag to gold   •   Pass over the teal hub to shift"
		else: help = "Drop in the gold ring   •   X to change ratio"
	elif game.first_roof_fit():
		var ratio := "Speed 2:1" if s.drive!=game.fit_shift else "Torque 1:1"
		var site: int = game.mount_at(game.pointer)
		goal = ("Gearmill 2 or Press 2" if s.levels[1] else "Gearmill 2 or Brassworks")+"   •   "+ratio
		if site in [0,1]:
			goal = "%s   •   %d brass   •   %s"%[s.NAMES[site],s.cost(site),ratio]
			var action := "Release to build" if s.brass>=s.cost(site) else "Release to plan"
			var reward := "Burst at Mill 2   •   Press costs 38" if site==0 else "Save 12   •   Burst at Gearmill 4"
			if s.levels[1]: reward = order_benefit(s,site)
			help = action+"   •   "+reward
		elif game.fit_shift: help = "Shift on fit   •   Drop on either site   •   X to undo"
		elif not game.fit_passed and game.fit_shift_radius()>0:
			help = "Drop on either site   •   Pass over the teal hub to shift"
		else: help = "Drop on either site   •   X to change ratio"
		var first: int = game.first_socket
		if first>=0:
			var linked: bool = game.opening_drop(game.pointer)
			if linked: first = game.opening_first(game.pointer)
			opening_arrow(first,linked)
			if linked:
				goal = "%s → %s   •   %d brass   •   %s"%[s.NAMES[first],s.NAMES[1-first],s.opening_price(first),ratio]
				help = "Release to order both   •   Q swaps order   •   X shifts drive"
			elif first==site:
				help = "Drop for one   •   Continue to %s for both"%s.NAMES[1-first]
			elif site<0:
				goal = "%s first   •   %s"%[s.NAMES[first],order_benefit(s,first)]
				help = "Continue to the second ring   •   Release outside to cancel"
	if game.island.taps_pending() and not game.placing and not game.inspecting:
		if s.jobs.has(0):
			goal = "Gearmill fitted"
			help = "The lift starts on the last click"
		elif not s.accepts_wind():
			goal = "Winding the Gearmill"
			help = "You can fit the spare copper gear now"
	if s.levels[1] and production.CITY.has_point(mouse) and not game.dragging and not production.opened and (s.jobs or s.planned_job()>=0):
		help = "Drag brass down to set when the press switches to Single"
		help_tint = MINT
	elif s.spring_unlocked() and production.KEY_CITY.has_point(mouse) and not game.dragging:
		help = "Burst engaged   •   Refill after discharge" if s.spring_burst else "Drag Wind down for 3 turns or a stronger 1-turn burst"
		if not s.spring_burst and s.speed==0 and s.overloaded() and s.gravity()*s.ratio(s.drive)<s.stall_torque()*(1.+s.spring_assist(true)):
			help = "Drag Wind down to Burst   •   Enough torque to restart"
		help_tint = MINT
	elif recovery:
		help = recovery
		help_tint = MINT
	if not (production.opened or production.torque.opened or game.dragging or game.panning or game.placing or game.connected_drag or aiming_pivot()):
		var site: int = production.gears.top_gear(game,mouse,true)
		if site:
			coupling_hover = true
			var fine: bool = s.precision_gear(s.bridge_gears.rfind(site))
			goal = s.REGIONS[site]+("   •   Precision gear" if fine else "   •   Bridge gear")
			help = "Drag to "+s.REGIONS[7-site]+" for "+(("+20% brass" if fine else "+15% brass") if site==3 else ("+3 N·m" if fine else "+2 N·m"))
			help_tint = MINT
			face_ring(production.gears.face(game,game.island.districts.lines[site].fitted),220./game.zoom,220.*game.view_sine/game.zoom,MINT)
	if coupling_hover and production.spring_fork.offer(game):
		goal = "Drag the roof gear to Brassworks   •   Save %d brass"%s.SPARE_DISCOUNT
		help = "Keep torque and Wind   •   Burst returns at Gearmill 4"
		help_tint = MINT
	if not (production.opened or game.dragging or game.panning or game.placing or game.connected_drag or aiming_pivot()) and production.gears.pickup(game,mouse,true):
		coupling_hover = true
		var seat: int = s.bridge_gears[0]
		goal = "Bridge gear   •   "+("Gearmill   +2 N·m" if seat==3 else "Brassworks   +15% brass per turn")
		help = "Drag to the other roof for "+("+15% brass per turn" if seat==3 else "+2 N·m")
		help_tint = MINT
		if s.sun_pair():
			goal = "Queued   •   "+s.PROJECTS[0][s.projects[0]+1]+" in "+PAIRS[s.sun_pair()-1]
			help = "Drag to change the pair or return the gear to a workshop"
		var center: Vector2 = production.gears.pickup_center(game)
		var radius := maxf(19.,222./game.zoom)
		var outline := PackedVector2Array()
		for i in 49:
			outline.append(center+Vector2.from_angle(i*TAU/48.)*Vector2(1,game.view_sine)*radius)
		draw_polyline(outline,INK,4.,true)
		draw_polyline(outline,MINT,2.,true)
	if game.region==1 and production.rollers.can_cross(game) and not (game.dragging or game.connected_drag or game.turning_rim or game.winding_hub or game.panning or production.opened):
		var grip: int = production.rollers.wheel_at(game,mouse)
		if grip>=0:
			goal = "Overdrive   •   Drag across the two wheels"
			if s.can_start_feed(): goal = "Cross to order %s   •   %d brass"%[s.job_name(4),s.lift_price(4)]
			help = "Drop on the small wheel to stamp brass" if grip==0 else "Drop on the large wheel to lift faster"
			help_tint = MINT
			production.rollers.guide_cross(self,grip)
	if not game.inspecting and not game.ledger and not game.panning and not game.connected_drag and not game.turning_rim and not game.winding and not game.pushing_roof and game.seating<0:
		if game.restart_drag_site or (game.restart_site() and game.offer_driver()):
			var stalled: int = game.restart_site()
			goal = s.REGIONS[stalled]+" stopped   •   Workshops need a turning shaft"
			help = "Drag center gear to the marked hub for free Reduction"
			if game.restart_drag_site and stalled==game.restart_drag_site:
				var torque: bool = game.restart_torque
				var mode := "Torque + Reduction" if torque else "Reduction"
				var capacity: float = s.drum_capacity(stalled,1,s.drive and not torque)
				goal = "%s   •   %.1f → %.1f N·m   •   Need %.1f"%[mode,s.drum_capacity(stalled,2),capacity,s.lift_weight(stalled+3)]
				var eta: String = production.gears.span(self,game.restart_times[int(torque)])
				help = "Drop on the hub or press 1   •   "+eta
				if not torque and game.restart_selector().is_finite():
					help = "Hub   "+eta+"   •   Via Torque   "+production.gears.span(self,game.restart_times.y)
				if game.pointer.distance_to(game.restart_hub())<=game.RESTART_RADIUS: help = "Release for free restart   •   "+eta
			elif game.restart_drag_site:
				goal = "Drive changed"
				help = "Release and pick up again"
			elif not game.restart_hub().is_finite(): help = "Hold center gear and press 1 for free Reduction"
			help_tint = MINT
		elif not game.region and game.placing and game.supplier_step>=0 and (s.order!=2 or s.projects[1]!=game.supplier_step):
			goal = "Starwatch already started"
			help = "Release and drag again to order a roof"
		elif not game.region and s.supplier_after_star and not game.placing:
			goal = s.job_name(5)+" first   •   "+s.NAMES[s.supplier_after_star]+" queued"
			help = "Remove roof [0]   •   Starwatch keeps its gear"
		elif not game.region and game.placing and s.star_supplier(0) and game.mount_at(game.pointer)==0:
			goal = "Gearmill   •   More torque for every district"
			help = "Pay mill first   •   Keep Starwatch gearing"
			if game.supplier_step>=0: help = "Press Q to switch back to roof first"
		elif not game.region and s.star_supplier(1) and not game.roof_focused:
			var site: int = game.mount_at(game.pointer) if game.placing else -1
			if site in [1,2]:
				goal = "%s %d   •   %d brass"%[s.NAMES[site],s.levels[site]+1,s.cost(site)]
				help = ("Build now" if s.brass>=s.cost(site) else "Pay this roof first")+"   •   "+bell_reward(s,site)
				if s.order==2:
					goal = ("Starwatch then "+s.NAMES[site] if game.supplier_step>=0 else s.NAMES[site]+" then Starwatch")+"   •   Switch [Q]"
					help = bell_reward(s,site)
			elif site<0:
				goal = "Supply the Great Bell   •   "+("Saving for " if s.order==2 else "Building ")+s.job_name(5)
				help = "Drag the center gear to Brassworks or Skyport"
				if s.star_supplier(0): help = "Drag center gear to Gearmill for torque or either supplier for the Bell"
				elif game.placing: help = "Upgrade either roof   •   Starwatch keeps its gear"
				help_tint = MINT
		elif game.region==2 and s.star_resume and not s.jobs.has(5):
			goal = "Saving for "+s.NAMES[s.workshop_order]+" before "+s.job_name(5)
			help = "Overview [R] to help   •   Starwatch resumes at payment"
		elif not game.region and s.star_resume and not game.placing and s.can_seat(s.workshop_order):
			help = "Turn copper clockwise   •   Starwatch keeps its gear"
	if not game.region and not game.inspecting and not game.ledger:
		if game.placing and s.dock_routes():
			var dock: Vector2 = game.dock_target()
			if dock.is_finite():
				var via: int = game.dock_via
				var roof: Vector2 = game.screen_point(game.mount_point(via))
				var radius: float = game.bearing_radius()
				var linked: bool = game.dock_drop(game.pointer)
				var tint := GOLD if linked else MINT
				ring(dock,radius,tint)
				if roof.distance_to(dock)>2*radius+50:
					game.north.arrow(self,roof.move_toward(dock,radius+8),dock.move_toward(roof,radius+10),tint)
				if linked:
					var cost: int = s.cost(via)+s.COSTS[2]+(s.JACK_PRICE if via==0 else 0)
					goal = "%s → Skyport   •   %d brass total"%[s.NAMES[via],cost]
					help = "Release to order both   •   Pay as each starts"
				else:
					help = "Drop on roof for one   •   Continue to Skyport for both"
			elif game.dock_via>=0:
				help = "Skyport obscured   •   Drop on roof for one"
		elif s.dock_after>=0 and not game.placing:
			help = s.NAMES[s.dock_after]+" → Skyport   •   Cancel queue [0]"
		elif game.placing and s.bell_routes():
			if game.bell_drop(game.pointer):
				var via: int = game.bell_via
				var count: int = (4 if via==1 else 3)-s.levels[via]
				goal = ("Mill → " if game.bell_mill else "Queue ")+s.NAMES[via]+" → Great Bell"
				help = "Release for %d roof level%s + Bell   •   Pay at each start"%[count+int(game.bell_mill),"s" if count>1 or game.bell_mill else ""]
			elif game.bell_target().is_finite():
				help = "Drop for supplier only   •   Continue to Bell to include mill" if game.bell_mill else "Drop on roof for one level   •   Continue to Bell for all"
			elif game.bell_mill:
				goal = "Gearmill first   •   Choose Brassworks or Skyport"
				help = "Drop for mill only   •   Trace supplier → Bell to queue all"
			else:
				help = "Touch a supplier or start at the Gearmill for torque" if game.bell_mill_grip().is_finite() else "Touch a roof spindle to choose a route"
		elif s.bell_routes() and not game.dragging and not game.panning:
			help = "Drag center gear to a supplier   •   Gearmill first adds torque" if s.available(0) else "Drag center gear to compare suppliers"
		elif s.bell_after_mill and not game.placing:
			help = "Gearmill → "+s.NAMES[s.bell_after_mill]+" → Bell   •   Cancel queue [0]"
		elif s.bell_chain and not game.placing:
			help = s.NAMES[s.bell_chain]+" → Great Bell   •   Cancel queue [0]"
	if production.gears.blank(game) and production.gears.CREST.has_point(mouse) and not game.dragging:
		goal = "Drag the gear to forge and fit it from scrap"
		if s.can_forge_auto(): goal = "Drag to Windmill Auto for torque on lifts and brass between"
		if s.forge_site: goal = "Drag to reroute or stop after this piece"
		help = "For a faster cut, drag brass left   •   30 brass per piece"
		help_tint = MINT
	# Trace the loose wheel over the rotating train until a socket
	# takes over the highlight.
	if game.roof_handoff and game.island.loose.visible and (not game.placing or game.mount_at(game.pointer)<0):
		var wheel: Vector2 = game.screen_point(game.island.loose.global_position)
		ring(wheel,game.pickup_radius(),MINT)
	if game.roof_choice() and not game.dragging:
		var hub: Vector2 = game.roof_hub()
		if is_same(target(hub),"roof_choice"):
			ring(hub,46,GOLD if hub.distance_to(mouse)<=46 else MINT)
			goal = "Sunwheel   •   Gearmill 3 or Brassworks 2"
			help = "Hold the ringed hub, then drag to either roof"
			help_tint = MINT
	elif game.roof_handoff and not game.placing:
		goal = "Hold to pick up the next gear"
		help = "Release now to look around"
	elif game.roof_handoff and game.mount_at(game.pointer)>=0 and game.start.distance_to(game.pointer)<game.CRANK_SLOP:
		help = "Slide onto a roof to fit   •   Release now to cancel"
	elif game.roof_handoff and game.mount_at(game.pointer)<0:
		goal = "Gearmill for torque   •   Brassworks for income"
		help = "Drag to either roof   •   Release elsewhere to cancel"
		if workshop_area.has_area() and not preview_key.is_empty() and is_same(preview_key[0],"routes"):
			var early := route_lead(s,false)
			var late := route_lead(s,true)
			if early and late:
				goal = early
				help = late+"   •   Drag to a roof"
	if game.sunwheel_fit():
		var site: int = game.mount_at(game.pointer)
		var gear := "Speed" if fitting_speed(s) else "Torque"
		var reach: float = game.fit_shift_radius()
		if reach>0 and site<0:
			var arbor: Vector2 = game.fit_hub()
			var tag := Rect2(arbor+Vector2(-73,reach+16),Vector2(146,32))
			var hint := "Via hub → "+("Torque" if s.drive else "Speed")
			if game.fit_passed: hint = "Fit in "+gear
			if not workshop_area.grow(reach).has_point(arbor): ring(arbor,reach,GOLD if game.fit_passed else MINT)
			if Rect2(10,107,1260,589).encloses(tag) and preview_space_for_tag(tag):
				panel(tag.position.x,tag.position.y,146,32,INK,MINT,10)
				label(tag.position.x,tag.position.y+22,hint,15,MINT,true,146)
		var pick := "X to undo shift" if game.fit_shift else "X to shift on fit"
		if site in [0,1] and game.start.distance_to(game.pointer)>=game.CRANK_SLOP:
			var order := "Build" if s.brass>=s.cost(site) else "Plan"
			goal = "%s %s %d   •   %s   •   %d brass"%[order,s.NAMES[site],s.levels[site]+1,gear,s.cost(site)]
			help = "Release to fit   •   "+pick+"   •   Esc cancels"
			help_tint = MINT
		elif site<0:
			goal = "Fit in "+gear+"   •   Mill for torque or press for brass"
			if workshop_area.has_area() and not preview_key.is_empty() and is_same(preview_key[0],"routes"):
				var lead := route_lead(s,true)
				if lead: goal = lead+" in "+gear
			help = "Cross the mint hub or press X to shift on fit" if reach>0 and not game.fit_passed else pick+"   •   Release away to cancel"
			help_tint = MINT
	if sails.offer(self):
		if sails.holding(game):
			goal = "Release for Torque + Overdrive"
			help = "Drag the gear to the hub to keep Speed   •   Esc cancels"
			help_tint = GOLD
		else:
			var axle: Vector2 = production.torque.lift.anchor(game,2,true)
			if axle.is_finite(): ring(axle,16,MINT)
	if game.holding_drum() and torque_lesson(s,game.region):
		goal = "Release to double drum torque"
		help = "Drag to a gear pair to change the local ratio   •   Esc cancels"
		help_tint = GOLD
	var advice: Array = production.torque.lift.guide(self)
	if advice:
		goal = advice[0]
		help = advice[1]
		help_tint = advice[2]
	if game.region==1 and not game.ledger and not game.inspecting:
		if mill_drop(game.pointer):
			goal = "Gearmill 3 → Windmill   •   Reduction"
			help = "Release to queue both   •   Pay %d then %d brass"%[s.cost(0),s.project_price(1)]
			help_tint = MINT
		elif s.windmill_next and not game.connected_drag and not game.winding:
			goal = "Windmill   •   %d%% by hand"%queued_rim_percent(s)
			if not s.prepared[0]:
				goal = "Windmill   •   Raise 25% by hand"
				if mill_rim_gain>=.05: goal += "   •   Save up to "+duration_text(mill_rim_gain)
			elif mill_rim_gain>=.05: goal += "   •   "+duration_text(mill_rim_gain)+" saved"
			help_tint = MINT
			if not game.rim_ready(): help = "Rim seated   •   Reduction takes over after payment"
			elif game.dial_slip*game.rim_radius()>14:
				help = "Rim slipping   •   Release and turn more slowly"
				help_tint = GOLD
			elif stroke.is_empty(): help = "Turn the rim clockwise to raise the first 25%"
			else: help = "Drag teal clockwise to gold   •   Stop at 25%" if s.prepared[0] else "Drag the teal dot clockwise to the gold ring"
	if game.opening_pick>=0:
		var next: int = game.opening_pick
		if not s.can_reorder_opening(next):
			goal = "First lift paid"
			help = "Build order locked   •   Release to continue"
		else:
			var now := Time.get_ticks_msec()
			if now>=swap_due:
				swap_times = Vector2(s.opening_duration(false),s.opening_duration(true))
				swap_due = now+150
			var onto: bool = pins.has("cancel_plan") and pins.cancel_plan.has_point(game.pointer)
			if pins.has("cancel_plan") and pins.has("cancel_second"):
				var source: Rect2 = pins.cancel_second
				var dest: Rect2 = pins.cancel_plan
				var tint := MINT if onto else GOLD
				var a := dest.get_center().clamp(source.position,source.end)
				var b := source.get_center().clamp(dest.position,dest.end)
				if a.distance_to(b)>48:
					game.north.arrow(self,a.move_toward(b,7),b.move_toward(a,10),tint,false)
				panel(dest.position.x,dest.position.y,dest.size.x,dest.size.y,INK,tint,17)
				label(dest.position.x,dest.position.y+24,"Release to swap" if onto else "Drop here",15,tint,false,dest.size.x)
				panel(source.position.x,source.position.y,source.size.x,source.size.y,INK,tint,17)
				label(source.position.x,source.position.y+21,s.NAMES[next]+" first",15,tint,true,source.size.x)
				var reward := "Save %d brass"%s.SPARE_DISCOUNT if next else "Burst   +%d%% torque"%roundi(100*s.spring_assist(true))
				if s.levels[1]: reward = order_benefit(s,next)
				label(source.position.x,source.position.y+41,reward,14,WHITE,false,source.size.x)
			goal = "%s first   •   Both %d → %d brass"%[s.NAMES[next],s.opening_price(1-next),s.opening_price(next)]
			var time := "Both   "+duration_text(swap_times.x)+" → "+duration_text(swap_times.y)
			var action := "Release to swap" if onto else "Drag to Planned"
			if s.levels[1]:
				goal = "%s first   •   %d brass total"%[s.NAMES[next],s.opening_price(next)]
				help = action+"   •   "+time
			else: help = "%s   •   %s   •   Burst at Gearmill %d"%[action,time,4 if next else 2]
			help_tint = MINT if onto else WHITE
	if game.mill_pick>=0 and game.moved:
		var comparison := mill_comparison(s)
		goal = comparison[0]
		help = comparison[1]
		help_tint = MINT
	if game.clutch_action and game.moved:
		var pull := draw_clutch(s)
		goal = pull[0]
		help = pull[1]
		help_tint = MINT
	if production.torque.pull: production.torque.draw_pull(self)
	var drum_help: Array = production.torque.pull_hint(self) if not advice or production.torque.pull else []
	if drum_help:
		if drum_help.size()>1: goal = drum_help[1]
		help = drum_help[0]
		help_tint = MINT
	if game.orrery_handoff:
		var pair: int = game.pair_drop(game.pointer)
		goal = "Orrery   •   25% built by hand"
		help = "Drag to a teal grip   •   Release here to leave it open"
		if pair:
			var action := "build" if s.brass>=s.project_price(2) else "plan"
			goal = PAIRS[pair-1]+"   •   Release to "+action+"   •   %d brass"%s.project_price(2)
			help = "Finish in "+duration_text(lift_paths[0][pair-1].finish)+"   •   Esc keeps hand work"
		help_tint = MINT
	if game.compound_pick and (not production.torque.pull or game.pointer.y>=180):
		var both: bool = game.compound_drop(game.pointer)
		var single: bool = game.hub_drop(game.pointer)
		goal = "Drag Reduction onto Overdrive for Torque"
		help = "Hub for Reduction alone   •   Esc cancels"
		if both or single:
			goal = "Release for Torque + Reduction" if both else "Release for Reduction"
			help = "%.1f → %.1f N·m   •   Finish in %s   •   Free"%[s.drum_capacity(game.region,2),s.drum_capacity(game.region,1,not both),duration_text(lift_paths[int(both)][0].finish)]
		var twin = production.torque.lift.recovery_twin(game)
		if twin and both:
			goal = "Release for Torque + Reduction + Twin"
			var gain: int = floori(twin.balance)-floori(lift_paths[1][0].finish_brass)
			help = "Finish in %s   •   %+d brass at finish vs Single"%[duration_text(twin.finish),gain]
		elif both and production.torque.lift.via_hub:
			goal = "Twin unavailable   •   Release to cancel"
			help = "Drag to the hub for Reduction alone"
		elif twin:
			help = "Continue to Overdrive for Twin   •   "+duration_text(twin.finish)
		elif game.region==2 and not single and not both and not s.twin_press and not s.press_cam and s.levels[1]:
			help = "Cross the hub first for Twin   •   Extra brass, more drag"
		help_tint = MINT
	elif not game.connected_drag and not game.panning and compound_shift(s,game.region):
		var gear = production.torque.lift
		if gear.anchor(game,1,true).is_finite() and gear.anchor(game,2,false).is_finite():
			goal = "%s   •   %.1f → %.1f N·m"%["Stalled" if s.overloaded() else "Slow lift",s.drum_capacity(game.region,2),s.drum_capacity(game.region,1,false)]
			help = "Drag Reduction onto Overdrive   •   Finish in "+duration_text(lift_paths[1][0].finish)
			help_tint = MINT
	if not game.region:
		game.overview_rim.draw(self)
		var hand_hint: Array = game.overview_rim.hint(self)
		if hand_hint:
			goal = hand_hint[0]
			help = hand_hint[1]
			help_tint = MINT
	label(393,740,goal,16 if planning else 17,GOLD,false,475)
	label(391,762,help,14,help_tint,false,480)

# Compare just the next lift on each side, excluding hand assistance.
func branch_sequence(s) -> String:
	var key := [s.projects[2],s.projects[3],s.drive,s.bank_stop(),s.twin_press,s.bearing_site,s.queued_winds,s.rewinds,s.levels.duplicate()]
	if branch_age<0.1 and branch_key==key: return branch_tip
	branch_key = key
	branch_age = 0
	var tide: Array[float] = s.branch_times(3)
	var trade: Array[float] = s.branch_times(4)
	var first := 3 if tide.min()<trade.min() else 4
	var winner := tide if first==3 else trade
	var fastest: float = winner.min()
	var other: float = trade.min() if first==3 else tide.min()
	branch_tip = "Choose a bridge   •   Restore both for Meridian"
	if not is_finite(fastest):
		if s.drive: branch_tip = "Both orders stall   •   X for Torque"
	elif other-fastest>=1:
		var best := winner.find(fastest)
		var a: String = PAIRS[best >> 1]
		var b: String = PAIRS[best % 2]
		var ratios := "Both in "+a if a==b else a+" → "+b
		var gain := "saves %ds"%roundi(other-fastest) if is_finite(other) else "avoids stall"
		branch_tip = "%s first %s   •   %s"%[s.REGIONS[first],gain,ratios]
	return branch_tip

# Compare the permanent mechanical gain in the current main ratio.
# The spring can expire before payment, so keep its temporary boost out.
func branch_preview(s, hover) -> Array:
	var site := 3 if is_same(hover,"visit3") else (4 if is_same(hover,"visit4") else 0)
	if s.complete(3) or s.complete(4):
		site = 4 if s.complete(3) else 3
	var rate: float = s.branch_rate()
	if not site:
		var title := "Choose a bridge   •   Restore both for Meridian"
		var docks = game.island.districts
		if docks.deploying.has(3) and docks.deploying.has(4):
			var progress := mini(bridge_percent(s,3),bridge_percent(s,4))
			title = "Connecting both bridges   •   %d%%" % progress
		elif not docks.deploying.has(3) and not docks.deploying.has(4) and s.jobs.is_empty() and s.planned_job()<0:
			title = branch_sequence(s)
		return [title,
			"Steady brass/s    Tideforge +%s (+%s N·m)   •   Cloudspire +%s" % [
				amount(roundf(s.branch_rate(3)-rate)),amount(s.base_shaft_capacity(3)-s.base_shaft_capacity()),amount(roundf(s.branch_rate(4)-rate))]]
	var price: int = s.PROJECT_COSTS[site-1][s.projects[site-1]]
	var goal := "%s   •   %s   •   %d brass" % [s.REGIONS[site],s.job_name(site+3),price]
	var before: float = s.base_shaft_capacity()
	var after: float = s.base_shaft_capacity(site)
	var capacity := "Base shaft %s → %s N·m" % [amount(before),amount(after)] if site==3 else "Base shaft %s N·m" % amount(before)
	return [goal,"%s  •  %s → %s brass/turn  •  +%s/s" % [capacity,
		amount(roundf(s.yield_per_turn())),amount(roundf(s.yield_per_turn(site))),amount(roundf(s.branch_rate(site)-rate))]]

# Report the permanent gain at unchanged gearing. The press and the
# Windmill can switch on this same tick, obscuring it in the live rate.
func branch_bonus(s,id: int) -> String:
	if id==3: return "+%s N·m motor"%amount(s.TIDE_TORQUE)
	var before: float = 1.+(s.projects[3]-1)*s.TRADE_GAIN
	return "+%s%% brass/turn"%String.num(100.*s.TRADE_GAIN/before,1).trim_suffix(".0")

func district_tabs(s):
	var options := [1,2]
	if s.region_open(3): options = [3,4,5] if s.region_open(5) else [3,4]
	var width := 352.0/options.size()
	for j in options.size():
		var i: int = options[j]
		var x := 884+width*j
		var open: bool = s.region_open(i)
		if game.connected_drag==i and cut_cam.district_offer(game):
			var b := cut_cam.district_tab(i)
			var hot := b.has_point(game.pointer)
			panel(b.position.x,b.position.y,b.size.x,b.size.y,INK,GOLD if hot else MINT,13)
			label(x,742,"Restore "+s.REGIONS[i],15,GOLD,true,width-8)
			label(x,759,"Slide up for supplies",14,WHITE,false,width-8)
			continue
		panel(x,724,width-8,41,PANEL, MINT if game.region==i else EDGE,13,"visit"+str(i) if open else null)
		var count := "   %d/%d" % [s.projects[i-1],s.PROJECTS[i-1].size()]
		if not open:
			label(x,742,s.REGIONS[i],15,FAINT,false,width-8)
			var need := "Mill 3 or Brassworks 2" if s.levels[1] else "Build Brassworks"
			label(x,759,need if i==1 else "Build the Skyport",13,FAINT,false,width-8)
		elif not s.complete(i):
			label(x,742,s.REGIONS[i]+count,15,WHITE,false,width-8)
			var status := branch_status(i)
			if game.island.districts.deploying.has(i):
				status = "Bridge %d%%" % bridge_percent(s,i)
			elif options.size()==3 and not s.jobs.has(i+3):
				status = "Planned" if s.order==i else "%s brass" % amount(s.PROJECT_COSTS[i-1][s.projects[i-1]])
			var tint := GOLD if s.order==i or (s.jobs.has(i+3) and not s.couplings[i-1]) else MINT
			if s.couplings[i-1] and s.jobs.has(i+3) and s.overloaded(): tint = CORAL
			label(x,759,status,13,tint,false,width-8)
		else:
			label(x,750,s.REGIONS[i]+(count if options.size()==2 else ""),15,WHITE,false,width-8)

# Surface the second hoist while the player is still working on the first.
func branch_status(i: int) -> String:
	var s = game.state
	if i==1 and s.windmill_next: return "After Gearmill"
	if s.jobs.has(i+3):
		var verb := "Lifting" if s.couplings[i-1] else "Paused"
		if i==s.parked_bridge(): verb = "Waiting"
		if s.couplings[i-1] and s.overloaded(): verb = "Stalled" if s.speed==0 else "Slowing"
		if game.turning_rim==i and not s.couplings[i-1]: verb = "By hand"
		return "%s  %d%%" % [verb,floori(100*s.progress(i+3)+0.000001)]
	if i==2 and s.star_resume: return "After "+s.NAMES[s.workshop_order]
	var price: int = s.project_price(i)
	if s.pair_mode>=0:
		if i==s.order: return "First  ·  %d left"%maxi(0,ceili(s.order_price()-s.brass))
		if i==7-s.order: return ["When funded","At the mark","After first lift"][s.pair_mode]
	if s.order==i and s.cut_order(): return "Precision cut"
	if s.order==i and s.queued_after(): return "After "+s.job_name(10-i)
	if s.order==i: return "Planned  ·  %d left" % maxi(0,ceili(price-s.brass))
	var ready: bool = s.brass>=price
	var other := 7-i # Tideforge (3) and Cloudspire (4) share the main drive.
	if i in [3,4] and s.jobs.has(other+3) and s.couplings[other-1] and game.region!=i:
		if s.can_fund_in_parallel(i): return "Build in parallel" if ready else "Plan in parallel"
		if not ready and s.planned_job()<0: return "Need %d brass" % ceili(price-s.brass)
	return ("Fit" if ready else ("Replan" if s.planned_job()>=0 else "Plan"))+"  ·  %d brass" % price

func job_status(id: int) -> String:
	var s = game.state
	return "%s   %d%%" % [s.job_name(id),floori(s.progress(id)*100+0.000001)]

# Bounds of the last rendered help sections, used by capture tests.
const CONTROL_FOOTER := 646
var control_bounds := {}

func control_section(x: int, y: int, title: String, rows: Array):
	# Keep longer sections clear of the second heading.
	var spacing := 28 if rows.size() in [7,10] else 33
	control_bounds[title] = Rect2(x,y-24,450,42+spacing*(rows.size()-1)+30)
	label(x,y,title,24,GOLD,true)
	draw_line(Vector2(x,y+12),Vector2(x+450,y+12),EDGE)
	for i in rows.size():
		var line := y+42+i*spacing
		label(x,line,rows[i][0],16,MINT)
		label(x+178,line,rows[i][1],16,WHITE)

func dome_controls(s) -> bool:
	if game.region!=2 or not s.drive or s.couplings[1]!=2 or s.projects[1]!=1: return false
	if s.jobs.size()!=1 or not s.jobs.has(5) or s.cam_slot(2): return false
	return s.can_set_cam(2) or not compound_shift(s,2).is_empty()

func controls_menu():
	control_bounds.clear()
	hits.clear()
	draw_rect(Rect2(0,0,1280,800),Color("06121cd9"))
	panel(113,62,1054,676,INK,EDGE,24)
	label(155,121,"Controls",38,WHITE,true)
	label(825,117,"?   or   F1   to toggle",16,FAINT,false,210)
	panel(1041,87,86,44,PANEL,EDGE,13,"close")
	label(1041,115,"Esc   ×",17,WHITE,false,86)
	if game.north.browsing:
		control_section(155,175,"Kingdom map",[
			["K   /   R   /   9","Back   /   Overview   /   Survey"],
			["Hover   /   Click","Trace drive   /   Inspect"],
			["Scroll or pinch","Inspect or widen the view"],
			["Esc","Zoom out or leave the map"],
			["P   /   F3","Show frame times"],
			["M  /  Shift M","Sound  /  Music level"]])
		if not game.state.complete(5):
			control_section(670,175,"Find a lift",[
				["Ring around a lift","Click to visit the drive"],
				["Bright arc","Construction progress"],
				["Mint","The motor is connected"],
				["Gold","Planned or paused"],
				["Coral","Overloaded or stalled"],
				["Hover a ring","See load or payment details"]])
			control_section(155,423,"At the district",[
				["Drag hub to gears","Fit a gear pair"],
				["Drag gears to hub","Fit or disconnect a pair"],
				["Turn the gold rim","Raise the first section"],
				["1   /   Reduction","More torque at the drum"],
				["2   /   Overdrive","Faster with a light load"],
				["X","Shift the main drive"]])
			control_section(670,423,"Reading the drive",[
				["rpm","Turns per minute"],
				["N·m","Torque at the drum"],
				["Load","Torque used while turning"],
				["Available","Torque to start from rest"],
				["Needed","Torque to lift from rest"],
				["Paused","The clutch is open"]])
			panel(147,CONTROL_FOOTER,986,67,PANEL,EDGE,12)
			label(147,673,"When stalled, click the marked gear for Torque or visit a district to change its gear pair.",17,WHITE,false,986)
			label(147,698,"Light the Eternal Sun in Meridian to reach the northern beacons.",16,MINT,false,986)
			return
		var cams: bool = game.north.N.ring_complete(game.state)
		var cables: bool = game.north.Relay.unlocked(game.state)
		var musical: bool = game.north.Rounds.available(game.state) and (not game.north.detail or game.north.following)
		var glass: bool = musical and game.state.movements==8
		var silk: bool = game.north.mill.inside or (not game.north.detail and game.state.Silk.accessible(game.state))
		var fleet: bool = game.north.yard.inside or (not game.north.detail and game.state.Air.open(game.state))
		var skyway: bool = game.north.bridge.inside
		var rose: bool = game.north.lathe.inside
		var garden: bool = game.north.garden.inside
		var hive: bool = game.north.hive.inside
		var arcade: bool = game.north.arcade.inside
		var atlas: bool = game.north.atlas.inside
		var ice: bool = game.north.ice.inside
		var advice := []
		if game.north.cutter.inside or (cams and game.north.N.Index.done(game.state)<24):
			control_section(670,175,"Crown mill   [I]",[
				["Drag blank","Choose one of three cutters"],
				["Small gear","More speed and higher load"],
				["A","Governor oils from plate 2"],
				["Steel at 50%","Drag oiled hub to clear or sell"],
				["Queue","Plate 4 holds two waiting blanks"],
				["Teal cup","Drag to active hub to oil"],
				["Plates 3 and 4","Tap oiled hub at 25%"]])
		elif game.north.sunline.inside and game.north.sunline.close==-13 and game.north.sunline.line.scores and game.north.sunline.line.parade.inside and game.north.sunline.line.parade.watch.inside:
			if game.north.sunline.line.parade.watch.chimes.inside and game.state.Beacons.High.Stars.Aurora.Day.inside(game.state):
				if game.state.fleet.beacons.aurora.day.has("jubilee") or game.state.fleet.beacons.aurora.day.at==23:
					control_section(670,175,"Jubilee",[
						["Play Jubilee","Hear all 23 meetings"],
						["Tap a clock","Bring its music next"],
						["White rings","Next destination"],
						["Teal halo","Already played"],
						["Gold ring","Meeting clock"],
						["Earn a sun","Add a second bell"],
						["Finish","Save the running order"],
						["End Jubilee","Keep the earlier order"],
						["Tap +","Retry a missed sun"]])
				elif game.state.fleet.beacons.aurora.day.has("noon"):
					var paired: bool = game.state.Beacons.High.Stars.Aurora.Day.Noon.paired(game.state.fleet.beacons.aurora.day.noon)
					control_section(670,175,"Double Watch" if paired else "High Noon",[
						["Crossing number","Restart or switch pairs" if paired else "Switch routes"],
						["Trace teal pipes","A to B in ten pipes or less"],
						["Tap earlier clock","Unwind to that clock"],
						["Undo to fork","Keep medal chances"],
						["Retry pair","Replace the first route"] if paired else ["Redraw","Start the path again"],
						["Interior clock","Pick a meeting point"],
						["Slide pin to ring","Delay the shorter run"],
						["Teal medal","Lowest peak torque" if paired else "Lowest pipe torque"],
						["Gold medal","Fewest total turns" if paired else "Fewest drive turns"],
						["Each medal","+300 trade once"]])
				else:
					control_section(670,175,"Daybreak",[
						["A and B","Lights start at both ends"],
						["Tap a clock or row","Choose where to meet"],
						["Single ring","Quarter turn to leave"],
						["Double ring","Half turn to leave"],
						["Meeting clock","No turn to leave"],
						["Slide pin to ring","Wait on the shorter side"],
						["Launch","Earn 900 trade"],
						["Fastest meeting","+250 and a sun"],
						["After 23 pairs","Tap + to revisit"]])
			elif game.north.sunline.line.parade.watch.chimes.inside and game.state.Beacons.High.Stars.Aurora.inside(game.state):
				control_section(670,175,"Aurora",[
					["Drag or tap","Wire S to the arrow"],
					["Dashed lines","Available links"],
					["Numbers","Visit in order"],
					["Gold star","Earn 250 extra trade"],
					["Earlier relay","Undo to that point"],
					["Unwind","Clear this route"],
					["After 25 clocks","Tap a missed star"],
					["Send light","Quarter turn per link"],
					["Stalled","Shift to reduction"]])
			elif game.north.sunline.line.parade.watch.chimes.inside and game.state.Beacons.High.Stars.inside(game.state):
				control_section(670,175,"Starfall",[
					["Drag a hand","Set its starting angle"],
					["Drag white ring","Set its landing point"],
					["Gold star","Required landing"],
					["CW / CCW","Clockwise / anticlockwise"],
					["Turns","Set input shaft travel"],
					["Fixed hand","Match with turns first"],
					["Engage","Drive all five hands"],
					["High Line","Return to the spans"]])
			elif game.north.sunline.line.parade.watch.chimes.inside and game.state.Beacons.High.inside(game.state):
				control_section(670,175,"High Line",[
					["Drag gear pair","Fit a numbered stage"],
					["Tap a stage","Cycle its gear pair"],
					["Direct","Keep the current speed"],
					["Reduce / Boost","Step down / up one ratio"]] + ([
					["Match arrows","Keep required speeds"],
					["Economy","Minimize span torque"],
					["Sprint","Maximize turns per input"],
					["Starred mode","Recall certified layout"]] if game.state.Beacons.High.count(game.state)==25 else [
					["Stars","Match for extra trade"],
					["Right arrow","Match to allow a test"],
					["Test drive","Run one turn for 18B"],
					["− and +","Change spans"]]))
			elif game.north.sunline.line.parade.watch.chimes.inside and game.state.Beacons.Chimes.Echo.enabled(game.state):
				control_section(670,175,"Echo Rings",[
					["Tap outer note","Hear and locate its echo"],
					["Inner 1","Start the bass here"],
					["Drag from tray","Fit a pair of notes"],
					["Tap fitted pair","Flip the two notes"],
					["Drag fitted pair","Move or swap pairs"],
					["Centre clutch","Play both rings for 12B"],
					["Outer melody","Edit the upper voice"],
					["− and +","Change towers"]])
			elif game.north.sunline.line.parade.watch.chimes.inside:
				control_section(670,175,"Dawn Carillon",[
					["Drag note → hole","Fit or replace a pin"],
					["Tap a pin","Remove the pin"],
					["Start","Read counterclockwise"],
					["Signed steps","Add to the previous note"],
					["Marked socket","Match the requested key"],
					["Play","Drive one turn for 9B"],
					["Replay","Improve your best trade"],
					["− and +","Change towers"]])
			elif game.state.Beacons.Signals.count(game.state)==25:
				control_section(670,175,"Signal replays",[
					["Dawn Carillon","Tune the beacon wheels"],
					["Beam centre","Select a link to replay"],
					["Mint dot","Perfect in either direction"],
					["Drag lamp","Start from the better end"],
					["Trade","Earn only the improvement"],
					["Record only","Old credit is preserved"],
					["Missed reply","Drag a colour to resume"]])
			elif game.state.Beacons.count(game.state)==33:
				control_section(670,175,"Night Signals",[
					["Gold rings","Drag from either lamp"],
					["Return","Drag colour to the ring"],
					["Queue early","+10 trade before arrival"],
					["Match lens","+25 trade per match"],
					["Jade lamp","30% less sending load"],
					["Amber lamp","+10 trade per colour"]])
			else: control_section(670,175,"Firewatch",[
				["Gold → mint","Power a beacon for 6B"],
				["Mast","Follows the loom spindle"],
				["At 35%","Drag a lens to the ring"],
				["1   Reduction","Restart a stalled jack"],
				["Trials","Return to Unison or Canon"],
				["9   Survey","Visit another district"]])
		elif game.north.sunline.inside and game.north.sunline.close==-13 and game.north.sunline.line.scores and game.north.sunline.line.parade.inside and game.state.Parade.count(game.state)==33:
			control_section(670,175,"Unison & Canon",[
				["<   /   >","Choose a trio of streets"],
				["Unison","Arrive together"],
				["Canon","Park beat 3, then beat 2"],
				["Tap a number","Park a shorter run"],
				["Gold number","Parked • watch its ring"],
				["Mint number","Tap to resume now"]])
		elif game.north.sunline.inside and game.north.sunline.close==-13 and game.north.sunline.line.scores and game.north.sunline.line.parade.inside:
			control_section(670,175,"Procession",[
				["Gold ring","Tap or drag to next shaft"],
				["Direction","Locks for that row"],
				["White square","Cancel reservation"],
				["Mint ring","Engage counterweight"],
				["Moving light","Tap street to listen"],
				["Melodies","Revise a chorus"]])
		elif game.north.sunline.inside and game.north.sunline.close==-13 and game.north.sunline.line.scores:
			control_section(670,175,"Street music",[
				["Hover","See score and target"],
				["Tap a line","Revisit that street"],
				["Gold","Room to improve"],
				["Mint","Perfect chorus"],
				["Filled diamond","Bell struck on best take"],
				["Hollow diamond","Bell missed on best take"]])
		elif game.north.sunline.line.bridge.freight.banner.song.inside:
			control_section(670,175,"Songlines",[
				["Trace or tap","One note per column"],
				["Next pitch","Stay or move one row"],
				["Gold spindle","Play for 400M brass"],
				["Queue","Add the next voice"],
				["Bass","Once per street, +5 N"],
				["Bass payout","+18 and +6 per repeat"]
			])
		elif game.north.sunline.line.bridge.freight.banner.inside:
			control_section(670,175,"Banner Looms",[
				["Tap a key","Flip the thread below"],
				["Upper diamonds","Requested pattern"],
				["8 exact bands","Pull a key up for the comb"],
				["16 exact bands","Guide marks a key halfway"],
				["Pull gold to teal","Weave for 300M brass"],
				["Card to keys","Set bands 2–4 on this loom"],
				["V","Crown Line overview"]])
		elif game.north.sunline.line.bridge.freight.inside:
			control_section(670,175,"Lantern Freight",[
				["Drag car, pin or card","Book at the gold ring"],
				["Or tap car, then gold","Same action"],
				["Tap Stamp at centre","+25 trade on delivery"],
				["Drag cam to stamp","Automate this car"],
				["Next crossing","Reserve a transfer"],
				["Cancel booking","Refund the reservation"],
				["V","Crown Line overview"]])
		elif game.north.sunline.inside and game.north.sunline.close==-13 and game.north.sunline.line.bridge.inside:
			control_section(670,175,"Build a skybridge",[
				["Drag drum to ring","Fit to a spindle"],
				["Next deck   •   ←","Book return for 160M"],
				["After first haul","Drag pair to either ring"],
				["Drag gold to teal","Start a 160M haul"],
				["Tap booked drum","Refund before arrival"],
				["Auto loop","Book on widest pairs"],
				["V","Crown Line overview"]])
		elif game.north.sunline.inside and game.north.sunline.close==-13:
			if game.north.sunline.line.servicing():
				control_section(670,175,"Bell orders",[
					["Plinth to Gallery","Reduce hoist torque"],
					["Installed","Reset the preview"],
					["Raise bell","Lift using this shaft"],
					["Next order","Visit another station"],
					["V","Return to the line"]])
			elif game.north.sunline.line.tuning>=0 and game.north.sunline.line.planning>=0:
				control_section(670,175,"Plan next station",[
					["Add bell","Check the 6 N·m hoist limit"],
					["Gallery to Plinth","Add six driver teeth"],
					["Plinth to Gallery","Remove six driver teeth"],
					["Original","Reset the draft"],
					["Reserve / Fit","Buy all three pairs"],
					["V","Discard the draft"]])
			elif game.north.sunline.line.tuning>=0:
				control_section(670,175,"Gallery refit",[
					["Drag or tap two","Move six driver teeth"],
					["To beacon","Slow the gallery"],
					["From beacon","Speed up the gallery"],
					["Reset preview","Restore original pairs"],
					["Fit seal","Earn 60 trade"],
					["V","Discard preview"]])
			else:
				advice = [
					"From station four, pull the turning hub outward after 25% lift. Release inside the gold ring to cancel.",
					"Wide needs 50% more torque. At five seals, drag Borrow from the gallery to queue a beacon in one move."]
				control_section(670,175,"Crown Line",[
					["Pull ring ← / ↓ / →","Slow / Direct / Fast"],
					["Tap pair / again","Preview torque / cancel"],
					["Copy plan","Drag to repeat a sealed train"],
					["Plan station","Tune the next plinth early"],
					["Turning hub","Pull out for a wide drum"],
					["Refit","Recover a seal during a lift"],
					["V / Sky Bells","See the line / return to scores"]])
		elif game.north.sunline.inside and game.north.sunline.close<=-11:
			control_section(670,175,"Duets   [ . ]",[
				["Drag along a link","Pair music boxes"],
				["Find a medal","Open an unfinished link"],
				["Gold / white","Flow / load"],
				["Slide the teal row","Shift the second tune"],
				["Balance / Chord","Choose a matching total"],
				["Comma","Skywire after the Choir"]])
		elif game.north.sunline.inside and game.north.sunline.close==-10 and game.north.sunline.wire.post.opened and game.north.sunline.wire.post.bells.opened and game.state.Post.Music.count(game.state)==78 and not game.state.Post.active(game.state):
			control_section(670,175,"Encore",[
				["Find link","Preview trips to combine"],
				["Same letter","One recorded trip"],
				["Select letters","Choose trips to edit"],
				["Lift","Reopen those bells"],
				["Undo lift","Before dispatch"],
				["Suggest phrase","Preview one route"],
				["West / East","Send the car"]])
		elif game.north.sunline.inside and game.north.sunline.close==-10 and game.north.sunline.wire.post.opened and game.north.sunline.wire.post.bells.opened:
			control_section(670,175,"Sky Bells",[
				["Number","Required arrival beat"],
				["Start 1–6","Choose the first beat"],
				["Teal ring","Reachable on this beat"],
				["Compose next","Queue during playback"],
				["Tap in order","Link up to four bells"],
				["Tap a stop","Undo from that stop"],
				["W / E","Play from that winch"]])
		elif game.north.sunline.inside and game.north.sunline.close==-10 and game.north.sunline.wire.post.opened:
			control_section(670,175,"Night Post",[
				["Number","Weight of one order"],
				["Tap roofs in order","Pack one colour"],
				["+0 spans","Return delivery earns 6 extra"],
				["Tap a stop again","Remove from route"],
				["W / E","Send from that winch"],
				["Save spans","Sort to cut detours"],
				["White / red","Planned / running"]])
		elif game.north.sunline.inside and game.north.sunline.close==-10 and game.state.Duet.open(game.state):
			control_section(670,175,"Skywire   [ , ]",[
				["After 6 cables","Tap or slide to a winch ratio"],
				["Drag or tap twice","Connect neighbours"],
				["Coloured tower","Start here"],
				["Number","Lamp load"],
				["Arrows","Direction of supply"],
				["Balance hint","Suggest a branch after roof 26"],
				["V / period","Rain Choir / Duets"]])
		elif game.north.sunline.inside and game.north.sunline.close<=-9:
			control_section(670,175,"Rain Choir   [3]",[
				["Tap a band","Preview its note"],
				["Quartet readers","Tap for bass on the next pin"],
				["Slide a row","Shift all its notes"],
				["Eight columns","Beats in one turn"],
				["Need / Have","Target / current count"],
				["Hint","Suggest a shift"],
				["V / 4","Survey / gardens"]])
		elif game.north.sunline.inside and game.north.sunline.close<=-7:
			control_section(670,175,"Hanging Gardens   [4]",[
				["Drag or tap","Connect adjacent sites"],
				["Pump → Bloom","Start or queue irrigation"],
				["Dew / Fruit","Required / extra trade"],
				["Blue drops","Second pump on the route"],
				["Red cross","Closed sluice"],
				["Earlier stop","Undo to this point"],
				["V / Enter","Inspect / Twinfalls"]])
		elif game.north.sunline.inside and game.north.sunline.close<=-5:
			control_section(670,175,"Twinfalls   [Enter]",[
				["Gear card → ring","Preview and fit a ratio"],
				["Tap a fitted ring","Undo that pair"],
				["After five basins","Recall pairs at teal stops"],
				["Gold handle","Drag to preview turns"],
				["Teal stop","Release to start or queue"],
				["Prime → output","Gold crank → other crank"],
				["V / G","Overview / Eastworks"]])
		elif game.north.sunline.inside and game.north.sunline.close<=-3:
			control_section(670,175,"Eastworks   [G]",[
				["Tower → Fit","Preview and fit a branch"],
				["Drag from a gear","Lay a continuous path"],
				["Tap teal ring","Fit one gear   •   X is blocked"],
				["Tap weight dial","Auto catch from street 17"],
				["Undo","Refund a loose gear or plan"],
				["Link / Split","Share torque from street 9"],
				["V / T","Survey / Sunburst"]])
		elif game.north.sunline.inside and game.state.Mosaic.ready(game.state):
			control_section(670,175,"Sunburst   [T]",[
				["Tap or sweep","Toggle a press"],
				["Filled dots","Tiles turned over"],
				["Teal circle","Automatic release"],
				["Hint","Suggest one edit"],
				["Ray → Holly or Ivy","Swap matching presses"],
				["Left → right pulley","Send or queue"],
				["V","Inspect the Sun"]])
		elif game.north.sunline.inside:
			control_section(670,175,"Sunline   [T]",[
				["Goods → station","Book a delivery"],
				["Left → right pulley","Send the car"],
				["Undo","Refund last load"],
				["Tap station","Inspect its buildings"],
				["Gold gear → roller","Fit a bearing"],
				["Each bearing","−1.5% base chassis drag"],
				["Station → station","Book along a teal link"]])
		elif game.north.hours.inside and game.state.Chorus.ready(game.state):
			control_section(670,175,"Grand Chime   [0]",[
				["Tap town","Visit its clock"],
				["Town → town","Swap transmissions"],
				["Bell → rim","Move the bell"],
				["Teal sockets","Correct strike count"],
				["Hub → bell","Play all three"],
				["Gold bell → +","Mark next after first strike"],
				["9","Kingdom survey"]])
		elif game.north.hours.inside:
			control_section(670,175,"Kingdom Clocks   [0]",[
				["Pair → hub","Change the ratio"],
				["Hub → dial","Set departure and go"],
				["Gold","Bonus departure"],
				["Teal","Required arrival"],
				["Teal → hub at 50%","Link the next clock"],
				["Pair → teal","Early link after 3 gold towns"],
				["Hub → gold card","Park setter for −40% load"]])
		elif game.north.weir.inside:
			control_section(670,175,"Crown Weir   [8]",[
				["Gold hub → centre","Fit a lane link"],
				["Weight → centre","Balance the load"],
				["Second lane","Starts both screws"],
				["Tier 3   •   gold +","Stage the upper weight"],
				["Centre → lane","Route water after 50%"],
				["Weight → Prime","Prepay both links for 152M"],
				["Esc","Return to the map"]])
		elif game.north.road.inside:
			control_section(670,175,"North Causeway   [7]",[
				["Pair → gold hub","Drive the lift"],
				["At 40%","Stage the press pair"],
				["Output speed","Match the listed ratio"],
				["Hub → anvil","Release on mint for foil"],
				["Lift → plate","Plan both gear pairs"],
				["V","Survey the five lanes"],
				["Esc","Return to the map"]])
		elif game.north.engraver.inside:
			control_section(670,175,"Celestial engraver   [6]",[
				["Wheel → carrier","Match lobes and turns"],
				["Hub → stylus","Preview then release to cut"],
				["Plate collection","Inspect finished designs"],
				["Fine","Less torque, +4 trade"],
				["Bold","More torque, +7 trade"],
				["Hub → number","Arm a stop for −15% load"],
				["V","Survey the drive"]])
		elif game.north.choir.inside:
			control_section(670,175,"Belfry   [5]",[
				["Gold → ratio","Match the common shaft"],
				["Sweep the score","One pin per lit number"],
				["Tap a drum socket","Set a single pin"],
				["Gold beat","Heavier, more trade"],
				["Teal offbeat","Lighter load"],
				["Tap a seated pin","Remove it before casting"],
				["Hammer on teal","Engage counterweight"]])
		elif game.north.span.inside:
			advice = [
				"Match the next spindle in two steps. Drag from the gold hub to preview each pair.",
				"While the input turns, drag the middle hub right to buy the matching output."]
			control_section(670,175,"Confluence   [C]",[
				["Gold → ratio","Fit the first pair"],
				["Middle hub → right","Queue the matching pair"],
				["First number","Driving teeth"],
				["Second number","Driven teeth"],
				["Gold → moving pin","Seat the keeper faster"],
				["V","Survey the full network"]])
		elif game.north.gallery.inside:
			control_section(670,175,"Luminarium   [S]",[
				["Glass blank","Drag to a spindle"],
				["Plan first lens","Drag between spindles"],
				["Tap last stop","Undo a planned step"],
				["Finished cut","Drag to free tool or swap cuts"],
				["Working spindle","Tap to brake or resume"],
				["Drag while cutting","Queue or clear a handoff"],
				["Auto routing","Repeat a learned path"],
				["Gallery →","Plan ahead after blank 12"],
				["V","Survey the galleries"]])
		elif game.north.junction.inside:
			advice = [
				"Multiply the three speed ratios to match the next shaft. A large driving wheel speeds up a smaller wheel.",
				"Highlift and Crossdrive share torque. If fitting slows down, balance the freight or try Reduction."]
			control_section(670,175,"Crossdrive   [F]",[
				["Pair → bearing","Fit connected gears"],
				["24 → 40","Multiply speed by 0.6"],
				["40 → 24","Multiply speed by 1.67"],
				["Three pairs","Match output speed"],
				["Total","Remaining pairs in sequence"],
				["CW / CCW","Rotation seen from above"],
				["Lift +","Delay to current delivery"],
				["Water → gold","Ease this lift for one charge"],
				["B / Esc","Highlift / map"]])
		elif game.north.highlift.inside:
			advice = [
				"Meet the plan target on any of the first five towers for an extra shelf. Take your time choosing.",
				"Water follows the carrier. If the new load is too light, tap the carrier to cancel its water first."]
			control_section(670,175,"Highlift   [B]",[
				["Carrier → gold tray","Send the next load"],
				["Hover over ore","H₂O suggests a fill"],
				["Tower 2 onward","Stage one or two loads"],
				["Tower 6 onward","Cistern → tray for ballast"],
				["Tap shelf or carrier","Reserve or release water"],
				["Used ore → roof","Start next tower on delivery"],
				["After 6 towers","Queue five  •  F for gears"],
				["Drag load to load","Swap staged carriers"],
				["V","See the ridge"]])
		elif game.north.rain.inside:
			advice = [
				"Drag between matching empty beds while pumping to unlock queues early. Any pair works by terrace two.",
				"With queues from station 3, send a 30% bloom across for −38% load. Auto runoff starts at station 11."]
			control_section(670,175,"Rainworks   [Z]",[
				["Gears → hub","Fit or exchange the set"],
				["Pump → bed","Water now"],
				["Bed → pump","Queue one lift for 12M"],
				["Tap pump","Brake one of two lifts"],
				["Drops → bed","Prime across for −38%"],
				["Flower → pump","Return at 50% for −32%"],
				["Tap beds","Compare one or both"],
				["V / Esc","Terraces / Map"]])
		elif game.north.dial.inside:
			advice = [
				"Compare required and available input torque in N·m. Pick a gear pair to hold it or use Auto.",
				"When the pointer stops, drag between the two drives to seat the star."]
			control_section(670,175,"Astrolabes   [Q]",[
				["Hover","Preview the path"],
				["Sun → gold","Turn clockwise"],
				["Ring → gold","Turn counterclockwise"],
				["Sun → ring","Set a star after aiming"],
				["After 24 stars","Link while aiming"],
				["V","View six dials"],
				["Esc","Return to the map"]])
		elif game.north.loom.inside:
			advice = [
				"Link the glowing rings. From bay two, start at teal for −34% load or gold for −22% and +0.35 trade.",
				"Pull from the upper bobbin to the diamond for trade. Use a different yarn to reduce the load."]
			control_section(670,175,"Starloom   [W]",[
				["Yarn → wheel","One of each per side"],
				["Sweep both","Match yarn for −24%"],
				["Tap wheel","Brake or resume"],
				["Ring → ring","Link the tensioners"],
				["Yarn → diamond","Trade or lower tension"],
				["Copy → wheel","After %d tapestries"%game.state.Weave.copy_at(game.state)],
				["3 inlay colours","2× rows, auto in bay 3"]])
		elif game.north.opal.inside:
			advice = [
				"Graft from the row below for the first tree in a new row. Use the same row for the next five.",
				"Match an opal to a graft for 35% fewer turns. Grow matches in two rows to automate that colour."]
			if game.state.Orchard.cloth(game.state)>=0:
				advice[0] = "Orchard rows 7–12   •   Drag Twist or Wax to a tree at 30% growth. Repeat to remove a finish."
				advice[1] = "Twist saves a third of the turns. Wax cuts torque by 40%. Use different yarns for each finish."
			control_section(670,175,"Opal Orchard   [O]",[
				["Card → socket","Plant two of each tree"],
				["Pull shaft → ring","Match a row of trees"],
				["Tree → tree","Graft at 30% growth"],
				["All 9 crosses","Graft a line at 10%"],
				["Opal → queue","Drag at 60% growth"],
				["Opal → mature","Help now from row 3"],
				["First match","Unlock Polish for its colour"],
				["Gear → graft","Before 60% for half the turns"]])
		elif game.north.foundry.inside:
			advice = [
				"Each machine drives the next. A 20 → 40 pair halves speed and doubles ideal output torque.",
				"Five quenches unlock Auto quench. Five steam transfers unlock Auto steam. Drag early to override it."]
			control_section(670,175,"Emberfall   [E]",[
				["Pair → socket","Fit in street order"],
				["Lantern → mould","Save 18% on the first street"],
				["Drag waiting gears","Compare swaps on a full street"],
				["Crank → furnace","Quench at 30%"],
				["Steam at 60%","Send to a gold crank"],
				["Charge crank 5","Top up to warm next street"],
				["V","See the whole district"]])
		elif game.north.ridge.inside:
			advice = [
				"Tap a pier for finish times including the queue. Drag either handle to book the lift.",
				"Warm three lifts to teach automatic heat. Once all lifts are booked, press E to fit the first street early."]
			control_section(670,175,"Rimeworks   [N]",[
				["Tap pier","Compare both routes"],
				["Plan lantern","Tap a dark pier or tap twice"],
				["Drag handle","Book the numbered pier"],
				["Two lanterns","Pier → handle fills open slots"],
				["Teal → gold","Brace after 12% travel"],
				["Pin every 6 lifts","Drag to change upgrades"],
				["V","Inspect the planetary gear"]])
		elif game.north.sunpress.inside:
			advice = [
				"Hold a mirror to preview the beam. Light every star and drag the teal eye to a plate.",
				"Reserve when full. At eight prints, drag heat at 40%. At twelve, unused heat goes to the next plate."]
			control_section(670,175,"Heliograph   [H]",[
				["Drag from gold","Trace mirrors through stars"],
				["Hold mirror","Preview • slide away to cancel"],
				["Teal eye","Stop or continue to a plate"],
				["Copper","Free and lighter"],
				["Foil","Faster, heavier, 4M brass"],
				["Queue","Reserve to focus after 4 prints"],
				["Last two plates","Drag gold light to teal at 40%"]])
		elif game.north.fjord.inside:
			advice = [
				"After beacon four, another colour on the powered bed takes 25% fewer turns at 35% more load.",
				"From beacon six, drag a light to a bed name for one pulse per lens. Tap the name to unlink."]
			control_section(670,175,"Prism Fjord   [L]",[
				["Drag glass","Compare times or move"],
				["Tap bed","Route coolant to ease load"],
				["Tap card","Lift without losing work"],
				["Beacon → glass","Match at 20% to save turns"],
				["Rim at 45%","Clockwise for fewer turns"],
				["Reverse","Ease torque instead"],
				["Hold a pin bonus","Preview • slide off to cancel"]])
		elif game.north.coast.inside:
			control_section(670,175,"Saltglass Delta   [D]",[
				["Guild card","Tap to plan • drag crew to fit"],
				["Drag hub","Link to a numbered site"],
				["Fit a pair","Drag to site • back for pipe"],
				["Tap 2× or 1×","Engage or bypass pump"],
				["Teal → gold","Divert water after 15%"],
				["Gold → teal → gold","One or two drags for 2×"],
				["After 9 sites","Guild → pump to ease load"]])
		elif game.north.organ.inside:
			control_section(670,175,"Windglass Hall",[
				["Drag a stop","Feed a wheel or queue Next"],
				["Hold over wheel","Hear note • preview time"],
				["Gold wheel","Tap to tune • drag to crank"],
				["Sweep gold pipes","Seat valves at half air"],
				["Rest","Top pumps cool one chord"],
				["Auto returns","Reroute freed stops"],
				["Drag gold pins","Row to refit • wheel to play"]])
		elif game.north.gale.inside:
			advice = [
				"Check each intermediate shaft. Two equal pairs can overload it even at the correct final speed.",
				"Try 48 → 24 followed by 24 → 48. The faster middle shaft carries half the torque."]
			if game.state.Wind.preparing(game.state):
				advice = [
					"Press V to follow the lift. Drag a rotor to Bass and another to Reed. Tap the last stop to undo.",
					"The number is air per turn. Faster pumps need more torque. Bass starts when tower 18 is up."]
			control_section(670,175,"Gale Reach",[
				["Drag to a number","Fit from tray • swap from slot"],
				["Tap a fitted number","Flip driver and driven gears"],
				["Speed","Multiply all ratios"],
				["Trimmed at 45%","Up for 2×, down for 1×"],
				["Shaft load","Rotor × ratios after it"],
				["Tap teal rotor","Start or queue a lift"],
				["Gold grip above tray","Drag now • wind at 10%"],
				["After six towers","Fit cam • drag rotor to rig"]])
		elif ice and game.state.Locks.open(game.state):
			control_section(670,175,"North Locks",[
				["West / Crown / East","Select a gate"],
				["Tap or drag","Go → numbers → triangle"],
				["Gold cam → rings","Link valves in one drag"],
				["Retrace","Undo one step"],
				["Show pipe","Compare complete routes"],
				["Teal valve","Tap to boost a lift"],
				["Pressure → Load","Cut pump load by 25%"],
				["Pressure → Turns","Cut turns left by 15%"],
				["Pressure → Prime","Cut next gate’s load by 25%"],
				["V","Watch the gates rise"]])
		elif ice:
			control_section(670,175,"Frostmere",[
				["Teal ring","Begin a heating route"],
				["Drag","Link adjacent works"],
				["Trace while busy","Queue a second route"],
				["Tap Q1","Cancel the queue"],
				["Gold → teal","Split ice while heating"],
				["J   /   V","Return / inspect valley"]])
		elif atlas:
			control_section(670,175,"Star Atlas",[
				["Tap a moon","Engage or release it"],
				["Drag a moon","Follow numbered stops"],
				["Pull the sun","Choose 1, 2, 4 or 8 turns"],
				["Hold","See time and load"],
				["Tap + after chart 5","Join on the final turns"],
				["V","Inspect the gear stack"]])
		elif arcade:
			control_section(670,175,"Lantern Arcade",[
				["Cell numbers","Poppies, lilies, irises"],
				["Tap a cell","Add or remove its route"],
				["Violet → cell","Reuse a flight for −32%"],
				["Final cell","Run the saved flights"],
				["Teal → gold","Assist one flight"],
				["V","Inspect the lanterns"]])
		elif hive:
			control_section(670,175,"Apiary",[
				["Tap or trace","Visit marked flowers"],
				["Numbered stop","Undo from that stop"],
				["Last flower","Dispatch the bee"],
				["In flight","Queue one more route"],
				["Copper cell","Retry after all 18"],
				["V","Toggle the side view"]])
		elif garden:
			control_section(670,175,"Conservatory",[
				["Pump → bed","Connect or reroute"],
				["Idle pump → bed","Share a line to boost flow"],
				["Tap a pump","Start locally or stop"],
				["Teal latch","Extra cylinders for one bud"],
				["Gold valve ↓","Vent at 25% full"],
				["Drop → other bed","Reuse captured water"],
				["Split","Fill both other beds"]])
		elif rose:
			control_section(670,175,"Rose lathe",[
				["Gear → socket","Match petals and orbits"],
				["Pin → percentage","Set the throw"],
				["Trace 1–2–3–4","Oil the current cut"],
				["Dial → housing","Choose its role"],
				["Click a fitted dial","Inspect its engraving"],
				["V","Lift the cutting head"]])
		elif skyway:
			control_section(670,175,"Skyway",[
				["Trial wheel","Drag to test, tap to lift"],
				["Rings → pier","Gather ships during a lift"],
				["Tow 3 / Linked","Drag to launch with ships"],
				["Output → pier","Ease next lift or earn brass"],
				["Bearing → Tow","Recall a linked fleet"],
				["After 3 spans","Ship → tow grip to refit + lift"],
				["V","See the whole bridge"]])
		elif fleet:
			control_section(670,175,"Silk fleet",[
				["Auto + silk","Queue on a trained lift"],
				["Spool → dock → pin","Fit and tie in one drag"],
				["Ship → center","Tie every loose spring"],
				["Beacon at 35%","Try Skyway gears for free"],
				["Dock → spool","Compare roles over 60 seconds"],
				["V","Toggle the side view"]])
		elif silk:
			control_section(670,175,"East silk mill",[
				["Pair → shaft","Fit or replace the pair"],
				["First pair","Set speed and torque"],
				["Shafts 1 → 3","Trace after the first silk"],
				["Reels 1 → 3","Drop on 3 or pull to clutch"],
				["Clutch → 1","Weave or queue a silk"],
				["Cog → clutch","Speed up a laced weave"],
				["Weight → reel","After six silks, halve drag"]])
		elif glass:
			control_section(670,175,"Glassworks",[
				["Terminal spire","Visit the musical clock"],
				["Open glassworks","See saved patterns"],
				["Score → rim","Choose a starting pane"],
				["Socket number","Colour matches inside"],
				["Teal socket","Two matches or fewer"],
				["Gold → teal","Balance for 55% less load"],
				["Gold → red","Reuse heat on outer rings"]])
		elif musical:
			control_section(670,175,"Musical clock",[
				["Numbered terminal","Visit its musical dial"],
				["Select a row","Travel to that voice"],
				["Gold hub","Drag out to a socket"],
				["Teal outline","A valid starting beat"],
				["Coral preview","Blocks another voice"],
				["Release off dial","Cancel placement"]])
		elif cables and not game.north.detail:
			control_section(670,175,"Cable works",[
				["Numbered gear","Pieces per loaded cart"],
				["Teal → terminal","Assign a free cam"],
				["Gold → terminal","Reserve the next run"],
				["White ring","Cam has a reservation"],
				["Ringed → Crown","Cancel for a full refund"],
				["Visit terminal","Return a counterweight"]])
		elif cams and not game.north.detail:
			control_section(670,175,"Crown drive",[
				["Gold → teal","Drag a press to a table"],
				["Hold over table","Compare cost and premium"],
				["Release","Start or queue one cam"],
				["Teal → matching gold","Return pressure when full"],
				["Queued → Crown","Cancel for a full refund"],
				["Visit active press","Adjust bypass valves"]])
		elif game.north.chart.visible(game.north,game.state):
			control_section(670,175,"Polar sky",[
				["Constellation","Visit a cable or select a chart"],
				["Load → Deliver","Send a chart to the Crown"],
				["Blue globe","Hold to start tracing"],
				["Bright ring","Drag to the next star"],
				["Release early","Clear the unfinished line"],
				["Six stars","Release to start the dial"]])
		elif game.north.following:
			control_section(670,175,"Freight",[
				["Gold parcel","Click to inspect the cable"],
				["Load → Deliver","Drag to book the next cart"],
				["Cart → Visit","Reserve a lift with its weight"],
				["X then 2","Speed and Overdrive for returns"],
				["Return → Home","At 26 rpm recover half the fare"],
				["Visit","Inspect the lift or Crown"]])
		elif game.north.workshop_shipping(game.state):
			control_section(670,175,"Workshop freight",[
				["Gold parcel","Click to inspect the cable"],
				["Crank pin or lamp","Drag to the parcel to ship"],
				["Teal parcel","Release to pay the fare"],
				["Drop off the signs","Cancel without paying"],
				["Moving cart","Drag to Visit to reserve a lift"],
				["Esc","Return to the kingdom map"]])
		elif cams and game.north.detail:
			control_section(670,175,"Production orders",[
				["Esc","Return to the map"],
				["Gold → teal","Drag a press to a table"],
				["Release","Start or queue one cam"],
				["Queued → Crown","Cancel for a full refund"],
				["A","Shift under load"],
				["Completed cam","Inspect the Crown spindle"]])
		elif game.north.detail and game.north.selected in [2,4,6,8] and game.state.north[game.north.selected]==3:
			control_section(670,175,"Coin table",[
				["Gold circle","Hold the moving blank"],
				["Teal arc","Follow it to the end"],
				["Keep holding","Sweep back to the next blank"],
				["Empty gold ring","Hold here for the next blank"],
				["1   /   Reduction","Slow the table"],
				["Blue lamp","Drag to build a bridge"] if not game.north.workshop_links(game.state).is_empty() else ["Teal dot","Station finished until rewind"]])
		elif game.north.detail and game.north.selected in [1,3,5,7] and game.state.north[game.north.selected]==3:
			control_section(670,175,"Press valves",[
				["Gold crank pin","Drag to an unprimed valve"],
				["Teal ring","Release to prime one valve"],
				["Teal link","Sweep to the next valve"],
				["Inner arc","Release before it runs out"],
				["Check mark","Drag to build a bridge" if game.north.selected in [1,3] and not game.north.workshop_links(game.state).is_empty() and not game.north.workshop_ready(game.state) else "Valve primed until rewind"],
				["1   /   Reduction","Slow the press"]])
		else: control_section(670,175,"Restore a beacon",[
			["Drag from a hub","Lay a train of gears"],
			["Tower pin","Right to lift, down to pick gears"],
			["Pull upward","Engage the beacon"],
			["Tower lifts","Turn copper along the arrow"],
			["Lens pickup at 50%","Turn the rim below the lens"],
			["Space","Wind the spring"]])
		var watch_open: bool = game.north.sunline.inside and game.north.sunline.close==-13 and game.north.sunline.line.scores and game.north.sunline.line.parade.inside and game.north.sunline.line.parade.watch.inside
		var aurora: bool = watch_open and game.state.Beacons.High.Stars.Aurora.inside(game.state)
		control_section(155,423,"Transmission",[
			["X","Switch Torque and Speed"],
			["1   /   Reduction","Lift heavy loads"],
			["2   /   Overdrive","Run light gears faster"],
			["Top bar","Current drive speed"] if watch_open or advice else ["Rising chime","The load has eased"],
			["Space","Wind the spring"] if watch_open or advice else ["Falling chime","The lens adds weight"],
			["A","Toggle the governor"]])
		if advice:
			control_section(670,515,"Reading the drive",[
				["N·m","Load and available torque"],
				["rpm","Revolutions per minute"],
				["Stalled","Try Reduction or ease load"]])
			panel(147,CONTROL_FOOTER,986,67,PANEL,EDGE,12)
			label(147,673,advice[0],17,WHITE,false,986)
			label(147,698,advice[1],16,MINT,false,986)
			return
		if aurora and game.state.Beacons.High.Stars.Aurora.Day.inside(game.state) and (game.state.fleet.beacons.aurora.day.has("jubilee") or game.state.fleet.beacons.aurora.day.at==23):
			control_section(670,515,"Optional challenges",[
				["High Noon","One route per crossing"],
				["Double Watch","Two independent routes"],
				["Medals","Save torque or turns"]])
		elif aurora and game.state.Beacons.High.Stars.Aurora.Day.inside(game.state):
			control_section(670,515,"Reading the delay",[
				["Bright number","Longer journey in turns"],
				["Pin left of centre","B waits before leaving"],
				["Pin right","A waits before leaving"]])
		elif aurora:
			control_section(670,515,"Reading the forecast",[
				["Load / capacity","Required / available torque"],
				["Start shaft","Loaded speed at S"],
				["1 and 2","Compare travel times"]])
		elif watch_open:
			control_section(670,515,"Reading the drive",[
				["N·m","Torque at the selected gear"],
				["RPM","Revolutions per minute"],
				["Stall","Load exceeds capacity"]])
		elif game.north.gallery.inside:
			control_section(670,515,"Polishing pads",[
				["At 20% polish","Pull lens to 2× to add a pad"],
				["Lens → 1×","Lift the second pad"],
				["Gallery %","Change in combined work rate"]])
		elif game.north.sunline.inside and game.north.sunline.close==-11 and game.north.sunline.duet.planning:
			control_section(670,423,"Crown Charter",[
				["Tap a link","Change its assignment"],
				["Teal","Protect both pumps"],
				["Gold","Keep 32 trade"],
				["Sign plan","Fit earned settings"],
				["Play next","Learn a missing setting"],
				["Revise","Edit the signed layout"]])
		elif game.north.sunline.inside and game.north.sunline.close==-12 and game.north.sunline.duet.standby:
			control_section(670,423,"Next charter duet",[
				["Top lights","Live beats"],
				["Ring on partner","Toggle second pump"],
				["Teal row","Slide the next tune"],
				["Queue","Start after this turn"],
				["Cancel queue","Keep current turn"],
				["New duet","Starts on one pump"]])
		elif game.north.sunline.inside and game.north.sunline.close==-13 and game.north.sunline.line.scores and game.north.sunline.line.parade.inside and game.north.sunline.line.parade.watch.inside:
			control_section(670,423,"Lens choices",[
				["Plain","80 trade unattended"],
				["Jade","110 trade • lighter lift"],
				["Each jade lens","−1% load on later jacks"],
				["Amber","150 trade • heavier lift"],
				["Alternate colours","+30 on the same avenue"],
				["At the top","Clutch releases"]])
		elif game.north.sunline.inside and game.north.sunline.close==-13 and game.north.sunline.line.scores and game.north.sunline.line.parade.inside and game.state.Parade.count(game.state)==33:
			control_section(670,423,"Arrival gap",[
				["Gold","Within 0.10 turns"],
				["Silver","Within 0.25 turns"],
				["Bronze","Within 0.50 turns"],
				["End trial","Stop without a score"],
				["Replay","Keep the best gap"],
				["Medals","Optional • no trade cost"]])
		elif game.north.sunline.inside and game.north.sunline.close==-13 and game.north.sunline.line.scores and game.north.sunline.line.parade.inside:
			control_section(670,423,"Street rewards",[
				["Every crossing","65 trade for 500M brass"],
				["Last pitch","A +0, B +5, D +10, E +15"],
				["Bass in score","+25 and more load"],
				["Reserve ahead","+30 on delivery"],
				["Three rows","Share the same drive"],
				["Counterweight","40% less reader load"]])
		elif game.north.sunline.inside and game.north.sunline.close==-13 and game.north.sunline.line.scores:
			control_section(670,423,"Replaying a chorus",[
				["White line","Edit the best take"],
				["Play","Spend 400M brass"],
				["Trade","Gain the improvement"],
				["All streets","Compare all scores"],
				["V","Map or score list"],
				["Gear seals","Find missed seals"]])
		elif game.north.sunline.line.bridge.freight.banner.song.inside:
			control_section(670,423,"Three voices",[
				["Melody","Follow gold threads"],
				["Answer","Return along teal"],
				["Chorus","Alternate gold and teal"],
				["New pitch","+4 per different voice"],
				["Change row","+2 and more load"],
				["Bell on cue","+12 trade"]
			])
		elif game.north.sunline.line.bridge.freight.banner.inside:
			control_section(670,423,"Cloth and torque",[
				["Banners 1 and 2","Single keys"],
				["Banners 3 to 10","Also flip the right key"],
				["Banner 11 onward","Flip both neighbours"],
				["Gold thread","Needs more torque"],
				["Exact match","+40 trade bonus"],
				["Four bands","Finish a banner"]])
		elif game.north.sunline.line.bridge.freight.inside:
			control_section(670,423,"Choose a service",[
				["Freight","Heavier earns more"],
				["Mail","Match the requested car"],
				["Express","Book the first pickup"],
				["Pickup","Time until loading"],
				["Transfer","Wait after delivery"],
				["Drive stopped","Try Reduction"]])
		elif game.north.sunline.inside and game.north.sunline.close==-13 and game.north.sunline.line.bridge.inside:
			control_section(670,423,"Match rim speeds",[
				["Drum card","Left and right speeds"],
				["m/s","Metres of belt per second"],
				["Faster spindle","Use a smaller drum"],
				["Slower spindle","Use a larger drum"],
				["Equal rim speeds","Cable can move"],
				["Second haul","Reuse or change drums"]])
		elif game.north.sunline.inside and game.north.sunline.close==-13:
			control_section(670,423,"Compound gearing",[
				["Output","Speed vs Eastworks"],
				["28 → 40","70% speed, more torque"],
				["34 → 34","Same speed"],
				["40 → 28","Faster, less torque"],
				["Pairs in series","Multiply the ratios"],
				["No seal","Refit later via V"]])
		elif game.north.sunline.inside and game.north.sunline.close<=-11:
			control_section(670,423,"Channel settings",[
				["Ring on partner","Toggle second pump"],
				["Column","Multiply both counts"],
				["Pairs","Sum the eight products"],
				["Balance","Minimum pairs"],
				["Chord","Maximum pairs"],
				["Two medals per link","Keep both forever"]])
		elif game.north.sunline.inside and game.north.sunline.close==-10 and game.north.sunline.wire.post.opened and game.north.sunline.wire.post.bells.opened and game.state.Post.Music.count(game.state)==78 and not game.state.Post.active(game.state):
			control_section(670,423,"Personal records",[
				["Target","Cover all 26 bells"],
				["Fewer trips","Improve your score"],
				["Restore best","Recall saved phrases"],
				["Scores","Switch movement"],
				["Rewire","Change eligible routes"],
				["Trade","Best bonus stays"]])
		elif game.north.sunline.inside and game.north.sunline.close==-10 and game.north.sunline.wire.post.opened and game.north.sunline.wire.post.bells.opened:
			control_section(670,423,"Three movements",[
				["Prelude","Advance one per span"],
				["Mirror","Go back one per span"],
				["Counterpoint","Two on vertical lines"],
				["Each bell","18 trade"],
				["Each extra bell","+8 linked strike bonus"],
				["Express","Faster, higher torque"]])
		elif game.north.sunline.inside and game.north.sunline.close==-10 and game.north.sunline.wire.post.opened:
			control_section(670,423,"Courier",[
				["Gold ring","Tap for 4 extra trade"],
				["Ride along","Follow the loaded car"],
				["During a run","Pack and send to queue"],
				["Edit queue","Reopen the next load"],
				["Round two","Toggle Express for speed"],
				["Stalled","Use Standard or Reduction"]])
		elif game.north.sunline.inside and game.north.sunline.close==-10 and game.state.Duet.open(game.state):
			control_section(670,423,"Balancing the grid",[
				["Move an inlet","Transfer a whole branch"],
				["28 on each side","Earn 180 extra trade"],
				["Dashed cable","Next in line"],
				["Cancel queue","Keep the current wire"],
				["Inspect cable","View the lanterns"],
				["Tap close-up","Return to grid"]])
		elif game.north.sunline.inside and game.north.sunline.close<=-9:
			control_section(670,423,"Water music",[
				["3 harmonies","Train a quartet of 4 scores"],
				["One revolution","10.5 measures"],
				["Pump ratios","Set cylinder speed"],
				["Play","One turn for 9 trade"],
				["Encore","Two turns for 24 trade"],
				["Tap gold on turn 1","Encore + harmony for 28 total"]])
		elif game.north.sunline.inside and game.north.sunline.close<=-7:
			control_section(670,423,"Irrigation",[
				["Each terrace","1.25B brass per garden"],
				["Water per turn","Sum of both ratios"],
				["Each link","1.65 measures"],
				["Planting","One extra input turn"],
				["Prime","Reduces pump load"],
				["Hint","Show the next stop"]])
		elif game.north.sunline.inside and game.north.sunline.close<=-5:
			control_section(670,423,"Two pump drives",[
				["One basin","1.65B brass"],
				["One output turn","One measure of water"],
				["First works","Always 4 input turns"],
				["Second terrace","Unlock 1.5× gearing"],
				["Longer cycle","+2 trade per turn"],
				["Prime for 6 trade","75% less load on one side"]])
		elif game.north.sunline.inside and game.north.sunline.close<=-3:
			control_section(670,423,"Street drive",[
				["Gear","65M brass"],
				["Two towers","Connect in either order"],
				["Bridge","Opens the next street"],
				["Each lift","+9 trade"],
				["Weight","+15 for twin pumps"],
				["Weight → bridge","75% less bridge torque"]])
		elif game.north.sunline.inside and game.state.Mosaic.ready(game.state):
			control_section(670,423,"Enamel presses",[
				["Per ray","1B brass   •   +18 trade"],
				["Ray 7","Two paired presses"],
				["Ray 17","Sixth press"],
				["Ray 29","Holly and Ivy"],
				["Refund 1B","Edit the queued ray"],
				["Each heavy press","+6 trade, more torque"],
				["Release all","Crown and +6 trade"]])
		elif game.north.sunline.inside:
			control_section(670,423,"Freight and trade",[
				["Per floor","195M brass"],
				["4 floors","Tap chassis to switch"],
				["Light","3 loads   •   +12 each"],
				["Heavy","4 loads   •   +8 each"],
				["48 floors","Two loads per stop"],
				["Adjacent stations","+12 per market"],
				["V","Inspect or return"]])
		elif game.north.hours.inside and game.state.Chorus.ready(game.state):
			control_section(670,423,"One shared drive",[
				["24 → 36","Two-thirds speed"],
				["30 → 30","Direct drive"],
				["36 → 24","One and a half speed"],
				["Per score","480M brass"],
				["Three in tune","+15 trade"],
				["Each gold bell","+5 trade"]])
		elif game.north.hours.inside:
			control_section(670,423,"Reading the dial",[
				["Offset","Hours past full turns"],
				["+ / −","Clockwise / reverse"],
				["Start + offset","Must land on teal"],
				["Signal","280M brass"],
				["Delivery","+6 trade"],
				["Leave on gold","+8 extra trade"]])
		elif game.north.weir.inside:
			control_section(670,423,"Raising a gate",[
				["Lane link","76M brass"],
				["Weights","Free to swap"],
				["Balanced","Less drive torque"],
				["At 50% and 100%","+3 trade if balanced"],
				["Full lift","+4 trade"],
				["7","North Causeway"]])
		elif game.north.road.inside:
			control_section(670,423,"Paving and trade",[
				["24 → 40","0.60×   •   +7 trade first"],
				["32 → 32","1.00×   •   +5 trade first"],
				["40 → 24","1.67×   •   +3 trade first"],
				["Foil","Adds 3 trade on delivery"],
				["Five arches","Complete one row"],
				["6","Visit the engraver"]])
		elif game.north.engraver.inside:
			control_section(670,423,"Reading the plate",[
				["Sun gear","Fixed at the centre"],
				["Carrier","Driven by the Belfry"],
				["Planet gear","Rolls around the sun"],
				["Rim stops","Fire at 35% of a turn"],
				["Three curves","Finish one plate"],
				["7","North Causeway"]])
		elif game.north.choir.inside:
			control_section(670,423,"The score",[
				["V","Survey all five bells"],
				["One row","One bell, twelve beats"],
				["One voice","Adds two trade points"],
				["Each gold pin","One extra trade point"],
				["Five voices","Complete one score"],
				["After 11 scores","Tap a title to replay it"]])
		elif game.north.coast.inside:
			control_section(670,423,"Brass screen",[
				["Gold → queued","Cast for 20% fewer turns"],
				["3 drained sites","Unlock automatic gates"],
				["2× and open drain","Fill the outlet ring"],
				["Filling ring","Drag gold back to reserve"],
				["Recover 20%","Finish with one pump"],
				["3 recoveries","Unlock the screen crew"]])
		elif game.north.organ.inside:
			control_section(670,423,"Paired bellows",[
				["Teal arrow","Drag crank to save time"],
				["Left crank","Bass or Reed"],
				["Right crank","Reed or Flute"],
				["Tap a crank","Release its load"],
				["Working stop → spare","Compare and swap pumps"],
				["Prepare next chord","Queue unused stops"],
				["V","Play chords you built"]])
		elif ice and game.state.Locks.open(game.state):
			control_section(670,515,"Gate upgrades",[
				["West","Less torque needed"],
				["Crown","Fewer turns per lift"],
				["East","More trade"]])
		elif ice:
			control_section(670,423,"Keys and works",[
				["Route +","Heat one extra site"],
				["Lining +","Cut heat turns by 14%"],
				["Spare key","Cut heating load by 18%"],
				["Kiln","Use fewer turns"],
				["Mill","Lower heating load"],
				["Baths","Split ice and save steam"]])
		elif atlas:
			control_section(670,423,"Brakes and power",[
				["Tap at Catch!","Brake once for free"],
				["Brake key","Stop at the target"],
				["Spare key","Reduce load by 22%"],
				["Auto","Shift at each stop"],
				["24 → 40","Increase torque"],
				["40 → 24","Run light gears faster"]])
		elif arcade:
			control_section(670,423,"Lamp assignments",[
				["Auto shift","Pick gears at landings"],
				["Queue +","Reserve a lamp to plan"],
				["Queue −","Reclaim an empty slot"],
				["Spare lamps","Reduce load 4% each"],
				["24 → 40","Carry heavy loads"],
				["40 → 24","Fly faster when light"]])
		elif hive:
			control_section(670,423,"Flight gearing",[
				["Tap a pair","Change gears in flight"],
				["24 → 40","Lift heavy loads"],
				["32 → 32","Match shaft speed"],
				["40 → 24","Speed up light loads"],
				["Load / max","Torque needed / available"],
				["Bee rpm","Predicted flight speed"]])
		elif garden:
			control_section(670,423,"Lathe dials",[
				["Left dial","Toggle Power and Auto"],
				["Right dial","Toggle Power and Eco"],
				["Power","Add 2 N·m at the motor"],
				["Auto","Start the next flower"],
				["Eco","Reduce pump load 25%"],
				["Off","Disconnect this pump"]])
		elif rose:
			control_section(670,423,"Dial settings",[
				["Petals","Lobes of the pattern"],
				["Orbits","Laps to close the cut"],
				["Throw","Pin radius on the gear"],
				["Power","Add 2 N·m to the motor"],
				["Bearings","Cut line drag by 8%"],
				["Each bearing dial","Auto-oil one more cut"]])
		elif skyway:
			control_section(670,423,"Hoist choices",[
				["16 teeth","Double speed and load"],
				["32 teeth","Match the line"],
				["48 teeth","⅔ speed and load"],
				["Lift ship","Tow 30% of the load"],
				["Trade ship","Tow 12% and save brass"],
				["Three linked ships","58% less remaining load"]])
		elif fleet:
			control_section(670,423,"Planetary gearbox",[
				["Drag gold clutch","Change the driving gear"],
				["Sun","Heavy loads at 2/7 speed"],
				["Ring","Light loads at 5/7 speed"],
				["1 tie or 3 parts","Unlock Auto for trained docks"],
				["Lift per part","+0.8 N·m at the motor"],
				["Trade per part","+12% base northern trade"]])
		elif silk:
			control_section(670,423,"Read the pattern",[
				["Top right","Target speed ratio"],
				["First pair","Sets the overall speed"],
				["Second pair","Drives spools 2 and 3"],
				["Third pair","Drives spool 3"],
				["Trace 1 → 2 → 3","Ease tension by 60%"],
				["Each silk","−1.5% base bearing drag"]])
		elif glass:
			control_section(670,423,"Share the drive",[
				["Terminal name","Check another window"],
				["Each match","+2 N·m while firing"],
				["First pane fitted","A weight is ready"],
				["Gold → teal","Cut ring load by 55%"],
				["Each ring","+4% base northern trade"],
				["Clock hub → number","Replay a score"]])
		elif musical:
			control_section(670,423,"Listen to the drive",[
				["One pin per beat","Start a movement"],
				["Gold hand","Sounds each passing pin"],
				["Gear ratio","Changes the tempo"],
				["Each movement","+5% of base northern trade"],
				["After all eight","Select the spire to listen"],
				["Hub → number","Replay a saved movement"]])
		elif cables:
			control_section(670,423,"Build a relay beacon",[
				["Return the cart","Open its terminal"],
				["Ballast → Home","Cut the load on arrival"],
				["Teal ring","Visit to fit a pawl"],
				["Change cam","Supply the next tier"],
				["Each tier","3% less bearing drag"],
				["Pawl → ring","Release when it catches"]])
		elif cams:
			control_section(670,423,"Balance a working press",[
				["Gold crank pin","Drag to a bypass valve"],
				["Teal ring","Release at compression"],
				["Teal link","Sweep to the next valve"],
				["All valves","65% less cutting load"],
				["Table handoff","Finishing starts automatically"],
				["Cam fitted","The table pays more brass"]])
		else:
			control_section(670,423,"Branch rewards",[
				["West   /   Forge","More torque per beacon"],
				["East   /   Mint","More brass per turn"],
				["Foundry","Automatic downshifts"],
				["Exchange","Automatic upshifts"],
				["Pin left after Mint","Balance a western tower"],
				["Pin left after Forge","Balance an eastern lens"]])
		panel(147,CONTROL_FOOTER,986,67,PANEL,EDGE,12)
		if game.north.coast.inside:
			label(147,673,"Use both pumps with the drain open for 15% of the job. The screen fills at 75% or later.",17,WHITE,false,986)
			label(147,698,"Auto collects until you can pay for all remaining stations. V inspects the valve. Bypass empties the screen.",16,MINT,false,986)
			return
		if game.north.gallery.inside:
			label(147,673,"From gallery 3, drag a grinder to pause until the next cut. Tap to resume early.",17,WHITE,false,986)
			label(147,698,"Two pads double polishing work and torque. Finish at 2× to unlock automatic pads.",16,MINT,false,986)
			return
		if aurora and game.state.Beacons.High.Stars.Aurora.Day.inside(game.state):
			if game.state.fleet.beacons.aurora.day.has("jubilee") or game.state.fleet.beacons.aurora.day.at==23:
				label(147,673,"The Jubilee plays your restored routes. The two lights meet at the clock you chose in Daybreak.",17,WHITE,false,986)
				label(147,698,"Tap a destination without a teal halo to play it next. The gears set the tempo.",16,MINT,false,986)
				return
			if game.state.fleet.beacons.aurora.day.has("noon"):
				if game.state.Beacons.High.Stars.Aurora.Day.Noon.paired(game.state.fleet.beacons.aurora.day.noon):
					label(147,673,"Trace two paths between the same clocks. Gold pipes belong to the first path and cannot be reused.",17,WHITE,false,986)
					label(147,698,"The higher load counts once. Drive turns add up. Tap the crossing number to start the pair again.",16,MINT,false,986)
					return
				label(147,673,"Targets use the pipes you built. Faster shafts take fewer turns to open a shutter and draw more torque.",17,WHITE,false,986)
				label(147,698,"Earn the two medals on separate paths if needed. Your original Aurora routes stay in place.",16,MINT,false,986)
				return
			label(147,673,"Compare the bright numbers. The lowest earns a sun. The ring around the waiting light counts down.",17,WHITE,false,986)
			label(147,698,"Both lights follow the same drive. You can change gears without losing alignment.",16,MINT,false,986)
			return
		if aurora:
			label(147,673,"Finish the wire to compare both gears. Auto shows the governor’s choice for this load.",17,WHITE,false,986)
			label(147,698,"Send light to engage the drive. Each quarter turn hands the light to the next shaft.",16,MINT,false,986)
			return
		if watch_open:
			label(147,673,"The top bar shows the current drive. A heavier load slows the gears.",17,WHITE,false,986)
			label(147,698,"Press A for manual control, then 1 for more torque or 2 for higher speed under light loads.",16,MINT,false,986)
			return
		if game.north.chart.visible(game.north,game.state):
			label(147,673,"Each passing pin lights a star. Finish all four charts to see 24 stars on the kingdom map.",17,WHITE,false,986)
			label(147,698,"Finish a chart to keep it. Choose one at the Bell for your next era. Each delivery still adds 0.2×.",16,MINT,false,986)
			return
		if game.north.sunline.inside and game.north.sunline.close==-13 and game.north.sunline.line.scores and game.north.sunline.line.parade.inside:
			if game.state.Parade.count(game.state)==33:
				label(147,673,"Firewatch follows each avenue in the direction you picked during Procession.",17,WHITE,false,986)
				label(147,698,"Trials are optional. Play the three bells together in Unison or in sequence in Canon.",16,MINT,false,986)
				return
			label(147,673,"Start a row from either end. Tap the next gold ring while a reader moves to reserve its next crossing.",17,WHITE,false,986)
			label(147,698,"Tap the centre ring when it turns mint to reduce the load until that reader arrives. Missing it is fine.",16,MINT,false,986)
			return
		if game.north.sunline.inside and game.north.sunline.close==-13 and game.north.sunline.line.scores:
			label(147,673,"The seven notes on each street trace its best chorus. Select the line to play it or change its notes.",17,WHITE,false,986)
			label(147,698,"Keep the melody and answer. Beat the stored score to replace the chorus and earn the difference.",16,MINT,false,986)
			return
		if game.north.sunline.line.bridge.freight.banner.song.inside:
			label(147,673,"Trace seven notes in the arrow direction. Finish on the gold spindle to start or queue a voice.",17,WHITE,false,986)
			label(147,698,"During the chorus, tap each bell as the reader passes. Missed bells never interrupt the music.",16,MINT,false,986)
			return
		if game.north.sunline.line.bridge.freight.banner.inside:
			label(147,673,"Match as many diamonds as you like. Each match pays 5 trade and any pattern advances the loom.",17,WHITE,false,986)
			label(147,698,"Pull in the opposite direction on each return. The belt runs at the speed of the fitted drums.",16,MINT,false,986)
			return
		if game.north.sunline.line.bridge.freight.inside:
			label(147,673,"Cards predict line torque after pickup. The maximum beside rpm follows the current drive.",17,WHITE,false,986)
			label(147,698,"Stamp when the white dot crosses the teal zone. Unsealed cargo still arrives.",16,MINT,false,986)
			return
		if game.north.sunline.inside and game.north.sunline.close==-13 and game.north.sunline.line.bridge.inside:
			label(147,673,"A larger drum moves more belt per revolution. Match the rim speeds so neither spindle slips.",17,WHITE,false,986)
			label(147,698,"On the first span, try 49 cm on the left and 70 cm on the right. Pull back with 70 cm and 100 cm.",16,MINT,false,986)
			return
		if game.north.sunline.inside and game.north.sunline.close==-13:
			label(147,673,"Match the gallery for an optional seal. Each seal adds 60 trade. The beacon ratio is required.",17,WHITE,false,986)
			label(147,698,"Tap the gold drive at street ends to queue across streets or fit bridge drums. Tap a queued pair to refund it.",16,MINT,false,986)
			return
		if game.north.sunline.inside and game.north.sunline.close<=-11:
			label(147,673,"Tap a channel to use less torque. Drag from the pump with more water per turn for a shorter duet.",17,WHITE,false,986)
			label(147,698,"Balance reduces pump load. Chord adds trade. Complete the Crown Charter to keep both earned bonuses.",16,MINT,false,986)
			return
		elif game.north.sunline.inside and game.north.sunline.close==-10 and game.north.sunline.wire.post.opened and game.north.sunline.wire.post.bells.opened and game.state.Post.Music.count(game.state)==78 and not game.state.Post.active(game.state):
			label(147,673,"Choose a score and tap the letters you want to combine. Lift those phrases, then link their bells.",17,WHITE,false,986)
			label(147,698,"The record updates after the last return. A change to the rails can reopen incompatible phrases.",16,MINT,false,986)
			return
		elif game.north.sunline.inside and game.north.sunline.close==-10 and game.north.sunline.wire.post.opened and game.north.sunline.wire.post.bells.opened:
			label(147,673,"The clock wraps from 6 to 1. The winch starts on your chosen beat. Each span advances the hand.",17,WHITE,false,986)
			label(147,698,"Long routes can reach different beats. Send a single bell or change the cables in Skywire.",16,MINT,false,986)
			return
		elif game.north.sunline.inside and game.north.sunline.close==-10 and game.north.sunline.wire.post.opened:
			label(147,673,"Fewer spans make a faster trip. Pack roofs on one branch together to save the return journey.",17,WHITE,false,986)
			label(147,698,"Express needs more torque. Delivery reduces the load at each stop. The second car waits for the drive.",16,MINT,false,986)
			return
		elif game.north.sunline.inside and game.north.sunline.close==-10 and game.state.Duet.open(game.state):
			label(147,673,"Drag from a coloured tower to its neighbour. Follow the arrows to see which loads move together.",17,WHITE,false,986)
			label(147,698,"Compare times beside the active winch. Higher ratios demand more torque and can slow the drive.",16,MINT,false,986)
			return
		elif game.north.sunline.inside and game.north.sunline.close<=-9:
			label(147,673,"Count the pins in each column. Slide a band horizontally to move all its pins together.",17,WHITE,false,986)
			label(147,698,"Pins wrap around the cylinder. When all eight counts match, play once or choose an encore.",16,MINT,false,986)
			return
		elif game.north.sunline.inside and game.north.sunline.close<=-7:
			label(147,673,"Use short routes to save water or collect fruit for an extra 12 trade.",17,WHITE,false,986)
			label(147,698,"Linked Twinfalls pumps fill two sections at once. The first to finish releases its load.",16,MINT,false,986)
			return
		elif game.north.sunline.inside and game.north.sunline.close<=-5:
			var tip := "Each tank gets input turns × pump ratio. A 20-tooth gear driving 40 teeth halves speed."
			if game.state.Falls.count(game.state)>=5:
				tip = "Pull the gold handle to reuse a finished pair. Fitting either gear by hand overrides recall."
			label(147,673,tip,17,WHITE,false,986)
			label(147,698,"Drag Prime to one crank for 6 trade. Trace both for 15 extra Eastworks trade. Drag a crate to bypass a hoist.",16,MINT,false,986)
			return
		elif game.north.sunline.inside and game.north.sunline.close<=-3:
			label(147,673,"Hold a tower, +15 or bridge. Drag to Fit to build. Release on empty ground to cancel. A lift locks its route.",17,WHITE,false,986)
			label(147,698,"Link both to fit Bridge at half height. From street 17, drag floors to teal to reserve the next tower.",16,MINT,false,986)
			return
		elif game.north.sunline.inside and game.state.Mosaic.ready(game.state):
			label(147,673,"Match Preview to the top row. Each press flips every marked tile, even if another press already flipped it.",17,WHITE,false,986)
			label(147,698,"Gold roller → teal press teaches automatic release. Seal the last press by hand for a crown.",16,MINT,false,986)
			return
		elif game.north.sunline.inside:
			label(147,673,"Load the next car while moving. At 24 floors, pull between the pulleys again to arm its departure.",17,WHITE,false,986)
			label(147,698,"Fit one bearing at each neighboring stop to link them. Drag along a teal link to book the row.",16,MINT,false,986)
			return
		if game.north.hours.inside and game.state.Chorus.ready(game.state):
			label(147,673,"Each pass of a hand rings its bell. Drag between towns to preview a gear swap before you release.",17,WHITE,false,986)
			label(147,698,"Pull a ringing gold bell to + to mark its next socket. Tap the check to undo before the score ends.",16,MINT,false,986)
			return
		if game.north.hours.inside:
			label(147,673,"Drag from the hub to preview your arrival. Release when the second ring lands on the teal hour.",17,WHITE,false,986)
			label(147,698,"Earn gold in each town to drop a pair on teal for 280M. Pull the hub to teal to refund before arrival.",16,MINT,false,986)
			return
		if game.north.weir.inside:
			label(147,673,"Join the lanes on either side of the gate. Match the weight to the load to speed up the screws.",17,WHITE,false,986)
			label(147,698,"Send water right, then left on the next gate for +6 trade. A free lane cuts water pressure by 30%.",16,MINT,false,986)
			return
		if game.north.road.inside:
			label(147,673,"Multiply the two ratios to find the press speed. The slower first pass lays finer paving.",17,WHITE,false,986)
			label(147,698,"Gild an arch to teach its plate. Drag a lift onto that plate to queue both pairs for a later arch.",16,MINT,false,986)
			return
		if game.north.engraver.inside:
			label(147,673,"Reduce the sun and planet tooth counts to get the number of lobes and turns.",17,WHITE,false,986)
			label(147,698,"After plate one, drag through up to three numbers in order. Release on the last number.",16,MINT,false,986)
			return
		if game.north.choir.inside:
			label(147,673,"The last pin starts the drum. Tap the hammer as a pin passes to cut its load by 48%.",17,WHITE,false,986)
			label(147,698,"The drum can finish on its own. If it stalls, use Reduction or turn on the governor.",16,MINT,false,986)
			return
		if game.north.organ.inside:
			label(147,673,"A teal stop suggests a quick route. Each bellows pair adds one air per turn but can slow all three ranks.",17,WHITE,false,986)
			label(147,698,"Tap a gold pipe to match a note early, or tune at half air. Slide across finished pipes to play them.",16,MINT,false,986)
			return
		if ice and game.state.Locks.open(game.state):
			label(147,673,"Each lift trains its outlets. Select Show pipe and drag from Go to the gate in one stroke to set the cam.",17,WHITE,false,986)
			label(147,698,"Drag the gold gear toward Load or Turns. Tap Raising to work the lift, then Resume to continue your pipe.",16,MINT,false,986)
			return
		if ice:
			label(147,673,"Drag from a small ring on a restored building to a teal neighbor. The starting site uses no slot.",17,WHITE,false,986)
			label(147,698,"Kiln −14% turns. Mill −18% load. Drag bath steam to an orange ring for −25% turns and unlock Auto steam.",16,MINT,false,986)
			return
		if atlas:
			label(147,673,"After chart 5, tap a short orbit and drag a longer one. The shorter moon can wait to join.",17,WHITE,false,986)
			label(147,698,"After chart 8, pull the sun mid-stroke to queue more turns. Tap the sun to cancel them.",16,MINT,false,986)
			return
		if arcade:
			label(147,673,"Teal and violet cells keep a solution open. Tap gold to undo. Link one violet route per lamp.",17,WHITE,false,986)
			label(147,698,"Auto shift uses one lamp. Each queue slot holds a whole recipe and uses one more lamp.",16,MINT,false,986)
			return
		if hive:
			label(147,673,"Each flower adds weight. Shift down if the bee stalls on the way home.",17,WHITE,false,986)
			label(147,698,"Beat the turn budget including the return trip. Each gold cell cuts flight load by 1.2%.",16,MINT,false,986)
			return
		if garden:
			label(147,673,"Each pump can feed any bed. Add cylinders for more water, or close one if the drive stalls.",17,WHITE,false,986)
			label(147,698,"When a flower opens, drag its teal drop to a different bed to recover 45% of its water.",16,MINT,false,986)
			return
		if rose:
			label(147,673,"Two gears can make the same number of petals. Match the orbits as well.",17,WHITE,false,986)
			label(147,698,"Drag a dial from its stand to the other housing to change roles for free.",16,MINT,false,986)
			return
		if skyway:
			label(147,673,"Compare required and available torque. Turn the copper hoist wheel clockwise to add up to 6 N·m.",17,WHITE,false,986)
			label(147,698,"Trace all three beacons to link ships. After 3 spans, drag a row onto its balloon to switch Lift and Trade.",16,MINT,false,986)
			return
		if fleet:
			label(147,673,"Pull a ship to its matching pin for one spring, or to the center for all. Tying gives 70% total support.",17,WHITE,false,986)
			label(147,698,"Auto ties springs at trained docks. Drag silk to a moving dock in Auto to train it and queue the next part.",16,MINT,false,986)
			return
		if silk:
			label(147,673,"For 2 ∶ 1 ∶ 1, try Double, Half, Equal. Slow the first pair to keep that pattern with less torque.",17,WHITE,false,986)
			label(147,698,"Trace top reels 1–3 while weaving or continue the clutch drag through them. Tension falls after one wrap.",16,MINT,false,986)
			return
		if glass:
			label(147,673,"Choose four different scores for each window. One can fire while another waits.",17,WHITE,false,986)
			label(147,698,"After assigning all sixteen rings, fit the first silk gears while the last panes fire.",16,MINT,false,986)
			return
		if musical:
			label(147,673,"Fill all eight beats. Each voice has a fixed rhythm that you can rotate until the last row is set.",17,WHITE,false,986)
			label(147,698,"The shaft must turn to play. Your arrangements and bonuses last until rewind.",16,MINT,false,986)
			return
		if cables and (not game.north.detail or game.north.following and game.north.Relay.open(game.state,game.north.selected)):
			label(147,673,"A table loads one batch per revolution. A reservation starts once its table and terminal are both free.",17,WHITE,false,986)
			label(147,698,"All four cables share torque. Use A for automatic shifts or return ballast to reduce the load.",16,MINT,false,986)
			return
		if game.north.following:
			label(147,673,"Each cable pays +0.2× on rewind for delivery and another +0.1× for bringing the empty carrier home.",17,WHITE,false,986)
			label(147,698,"Reach 26 rpm to release the return latch. You can shift down once the cart is booked.",16,MINT,false,986)
			return
		if cams:
			label(147,673,"Balance all valves to expose inserts at 25%, 50% and 75% of press travel.",17,WHITE,false,986)
			label(147,698,"Drag the lit press to its table for +3% base value or to the Crown for 15% less press load. Orders also run unattended.",16,MINT,false,986)
			return
		var active_tower: int = game.state.north_site
		if game.north.detail and game.north.selected==active_tower and game.state.lens_approach():
			label(147,673,"When the mint dot appears, trace the rim to the gear. Torque engages immediately.",17,WHITE,false,986)
			label(147,698,"Overdrive switches to Reduction at 50%. Shift manually to cancel. Turn the rim after pickup to add power.",16,MINT,false,986)
			return
		if game.north.detail and active_tower>0 and game.north.selected==active_tower and game.state.north[active_tower]==1:
			label(147,673,"With the governor off, use Torque + Reduction. Turn a bridge gear until the gold bar fills.",17,WHITE,false,986)
			label(147,698,"Drag to the right target for Overdrive at 55%. It returns to Reduction at the top. Drag left to queue a beacon.",16,MINT,false,986)
			return
		label(147,673,"Gear choices show maximum torque and steady rpm at this load, without a spring boost.",17,WHITE,false,986)
		label(147,698,"The governor checks the load at pickup and when it changes. You can still shift by hand.",16,MINT,false,986)
		return
	control_section(155,175,"Camera",[
		["Drag empty space","Orbit around the pivot"],
		["Shift + click","Set the pivot on a part"],
		["Shift + drag","Pan, or use right-drag"],
		["F","Focus roof / previous view"],
		["Scroll or pinch","Zoom at the pointer"],
		["R   /   Overview","Return to the whole city"]])
	control_section(670,175,"Wind and build",[
		["Crank clockwise","Wind the spring"],
		["Space / Shift+Space","Wind once / fill after first mill"],
		["Brass balance","Drag for Auto, click to invest"],
		["Drag a loose gear","Fit it into a socket"],
		["Drag from the drive","Build or upgrade a workshop"],
		["Drag a mint grip","Follow the arrow or gold ring"],
		["Tab   /   Book","See upgrades and production"]])
	control_section(155,423,"Transmission",[
		["D   /   Brassworks","Tune the press in the city"],
		["X","Switch Torque and Speed"],
		["G","Inspect shaft rpm and torque"],
		["1   /   Reduction","More torque at the drum"],
		["2   /   Overdrive","More speed under light load"],
		["0","Open the district clutch"],
		["Chime rises / falls","Load gets lighter / heavier"]])
	control_section(670,423,"View and sound",[
		["T / K / B / 9","Tour / Map / Carillon / Survey"],
		["←   /   →","Rotate the view"],
		["+   /   −","Zoom around the pivot"],
		["P   /   F3","Show frame times"],
		["F11","Toggle fullscreen"],
		["M  /  Shift M","Sound  /  Music level"]])
	panel(147,CONTROL_FOOTER,986,67,PANEL,EDGE,12)
	label(147,673,"RPM measures speed. A lift starts when available torque in N·m exceeds the amount needed.",17,WHITE,false,986)
	var tip := "C sets or cancels a shift at payment while saving, or at the chime during a lift. X shifts the main gear now."
	if game.state.spring_unlocked(): tip = "Drag Wind down for Long pull or Burst. Drop on a lower row to shift and wind together."
	if game.state.starting():
		tip = "Carry copper through the teal hub or press X to plan a shift. Drop in the gold ring to fit, elsewhere to cancel."
	elif game.inspecting:
		tip = "The dots show torque at your current rpm. The white ring marks the speed where drive meets load."
	elif game.state.open_orrery(game.region) and game.rim_ready():
		tip = "Turn the teal rim clockwise to 25%. Keep holding and drag to a gear pair to fit it, or release to save your work."
	elif dome_controls(game.state):
		tip = "Drag Reduction onto Overdrive for Torque. Drop on the hub for Reduction alone."
		if game.state.levels[1] and not game.state.twin_press and not game.state.press_cam:
			tip = "Drag Reduction onto Overdrive for Torque. Cross the hub on the way to stamp extra brass with Twin."
	elif game.state.press_spring() and not game.state.spring_burst:
		tip = "Drag the gold mill hub to Brassworks for Burst or to the crank for Long pull. Wind also works from any view."
	elif mill_offer(game.state):
		tip = "Drag the Gearmill 2 label to its roof to build alongside Brassworks, or to the press to build afterward."
	elif production.gears.reward_ready(game) or production.gears.fitted_sites(game):
		tip = "Drag a gear to Tideforge for motor torque or Cloudspire for brass per turn. Pass through a hub to a gear pair to order a lift."
	elif game.state.levels[3] and game.zoom<=10 and (game.state.bridge_gears.has(3) or game.state.bridge_gears.has(4)):
		tip = "Drag the top gear on a bridge hub to transfer it for free. The outer ring winds the spring in a district."
	elif not game.region and game.state.levels[3] and not game.state.complete(3) and not game.state.complete(4):
		tip = "Drag a bridge pair to its hub for one lift, a route for both, or the Windmill for a precision gear."
		if not game.state.clutch_fitted(): tip = "To time a precision cut, open the brass balance and drag your first bridge gear to Windmill Auto."
	elif game.region==1 and game.state.windmill_next:
		tip = "Turn the Windmill rim while the Gearmill builds. Press 0 to cancel unpaid orders and keep your hand work."
	elif mill_option(game.state,game.region):
		tip = "Drag Reduction to Gearmill 3 to upgrade before the Windmill, or to the hub to build directly."
	elif production.gears.blank(game):
		tip = "Drag the gear to a roof to mill scrap and fit it. Drag brass left to stamp a piece for 30 brass."
	elif not game.region and game.state.workshop_catch():
		tip = "Drag the brass dial to the site or press C to run Speed until payment, then switch to Torque."
	elif game.sunwheel_fit() or (game.state.sunwheel_choice() and game.state.levels[1]):
		tip = "Carry a gear through the mint winding hub or press X to shift when you fit it. X again undoes the shift."
	elif game.first_roof_fit():
		tip = "Trace both centers. Q swaps the order on the second ring. X shifts on release. Esc cancels."
	elif production.gears.star_view(game):
		tip = "Drag the gear to the Starwatch hub for automatic orders. Drag it back to a workshop to stop after this order."
	elif production.gears.ready_for_pair(game):
		tip = "Drag the top-left gear through a workshop cog to a Sunwheel pair to order a lift. Esc cancels."
	elif game.region==1 and (game.state.can_stamp() or game.state.can_start_feed()):
		tip = "Drag across the Overdrive pair. Drop on the small wheel for brass or the large wheel to lift faster."
	elif first_pair(game.state):
		tip = "Hold a pair at the hub to test it. Release there to fit, or slide to the side ring to shift and fit. Esc cancels."
	elif game.region==3:
		match game.state.projects[2]:
			1: tip = "Press F for the towers. Turn a blue crank, then pull the gold tips when marked on the first and last towers."
			2: tip = "Slide a blue end inward at 4,100 brass. At 6,350, join the axle halves. Press F to see both ends."
	label(147,698,tip,16,MINT,false,986)

func soundtrack_menu():
	var music = game.chamber
	var muted: bool = game.state.muted
	var available: bool = music.enabled and music.level>0 and not muted
	var playing: bool = music.enabled and music.has_piece()
	panel(342,42,596,716,INK,EDGE,22)
	label(342,96,"Clockhaven",33,GOLD,true,596)
	label(342,129,"CHAMBER MUSIC",14,FAINT,false,596)
	label(342,178,music.caption(muted),25,MINT,true,596)
	if playing:
		var seconds := int(music.elapsed())
		var length := int(music.SECONDS[music.track])
		var progress := clampf(float(seconds)/maxi(1,length),0.,1.)
		draw_rect(Rect2(429,207,422,4),EDGE)
		draw_rect(Rect2(429,207,422*progress,4),MINT)
		label(366,215,"%d:%02d"%[seconds/60,seconds%60],15,WHITE,false,58)
		label(856,215,"%d:%02d"%[length/60,length%60],15,WHITE,false,58)
	elif available and music.rest>0. and not music.yielding_to_solo:
		panel(540,190,200,42,PANEL,GOLD,12,"score_resume")
		label(540,217,"Play next now",17,GOLD,false,200)
	for i in music.PIECES.size():
		var x : int = 372+275*(i/6)
		var y : int = 246+58*(i%6)
		var active: bool = i==music.queued or (music.queued<0 and playing and i==music.track)
		var color := MINT if active else WHITE if available else FAINT
		panel(x,y,261,48,PANEL,MINT if active else EDGE,12,"piece_"+str(i) if available else null)
		label(x+15,y+30,"%02d"%(i+1),14,GOLD if active else FAINT)
		label(x+47,y+30,music.PIECES[i].capitalize(),17,color)
		var duration: int = music.SECONDS[i]
		label(x+193,y+30,"%d:%02d"%[duration/60,duration%60],15,FAINT,false,62)
	label(647,566,"11 pieces   •   12 min 42 sec",15,FAINT,false,261)
	var hint := "Select a piece to play it once. Shuffle resumes afterward."
	if muted: hint = "Press M to unmute the game."
	elif music.level==0: hint = "Choose Soft or Full to listen."
	elif music.yielding_to_solo: hint = "Music resumes when the city finishes its solo."
	label(342,606,hint,16,WHITE,false,596)
	label(372,650,"Between pieces",16,WHITE)
	for i in music.BREAKS.size():
		var x: int = 520+132*i
		var active: bool = music.spacing==i
		panel(x,622,124,42,PANEL,MINT if active else EDGE,12,"music_spacing"+str(i))
		label(x,649,music.BREAK_LABELS[i],16,MINT if active else WHITE,false,124)
	label(372,699,"Music",17,WHITE)
	for i in 3:
		var x := 438+85*i
		var active: bool = music.level==i
		panel(x,670,79,46,PANEL,MINT if active else EDGE,12,"music_level"+str(i))
		label(x,699,music.LEVELS[i],16,MINT if active else WHITE,false,79)
	panel(736,670,172,46,GOLD,GOLD,14,"score_back")
	label(736,699,"Back   [Esc]",17,INK,false,172)

func display_menu():
	hits.clear()
	draw_rect(Rect2(0,0,1280,800),Color("06121cd9"))
	if game.chapters.choosing:
		game.chapters.draw(self)
		return
	if game.chamber.browsing:
		soundtrack_menu()
		return
	panel(380,23,520,734,INK,EDGE,22)
	label(380,79,"Display & sound",34,GOLD,true,520)
	var d = game.display
	var size: Vector2i = get_window().size
	label(380,114,"Window   %d × %d pixels    •    HiDPI" % [size.x,size.y],17,WHITE,false,520)
	for i in d.SIZES.size():
		var option: Vector2i = d.SIZES[i]
		var x: int = 414+232*(i%2)
		var y := 134+56*floori(i/2.0)
		var fits: bool = d.fits(option)
		panel(x,y,219,48,PANEL,MINT if size==option else EDGE,12,"size"+str(i) if fits else "size_off")
		label(x,y+31,"%d × %d" % [option.x,option.y],17,WHITE if fits else FAINT.darkened(0.43),false,219)
	panel(414,301,451,48,PANEL,EDGE,12,"size"+str(d.SIZES.size()))
	label(414,332,"Native fullscreen   [F11]",17,WHITE,false,451)
	label(414,393,"Edge smoothing",17,WHITE)
	for i in 3:
		var active: bool = get_window().msaa_3d==d.SAMPLES[i]
		var x := 568+i*101
		panel(x,364,95,46,PANEL,MINT if active else EDGE,12,"aa"+str(i))
		label(x,393,["Off","2×","4×"][i],17,MINT if active else WHITE,false,95)
	label(414,451,"Shadows",17,WHITE)
	for i in 4:
		var x := 528+i*86
		var active: bool = d.shadows==i
		panel(x,422,80,46,PANEL,MINT if active else EDGE,12,"shadow"+str(i))
		label(x,451,["Off","Auto","4K","8K"][i],17,MINT if active else WHITE,false,80)
	var width := 451 if game.playtest else 222
	panel(414,486,width,46,PANEL,GOLD,12,"playtest")
	label(414,515,"End test and return to save" if game.playtest else "Start a fresh playtest",17,GOLD,false,width)
	if not game.playtest:
		panel(646,486,219,46,PANEL,MINT,12,"chapters")
		label(646,515,"Choose chapter",17,MINT,false,219)
	label(414,555,"Test progress disappears on exit. Your save stays safe.",14,FAINT,false,451)
	var levels := [game.effects_level,game.race_sound.level,game.chamber.level]
	for row in 3:
		var y := 570+58*row
		label(407,y+29,["Effects","Gears","Music"][row],17,WHITE)
		for i in 3:
			var x := 480+85*i
			var active: bool = levels[row]==i
			var action: String = ["effects_level","gear_level","music_level"][row]+str(i)
			panel(x,y,79,46,PANEL,MINT if active else EDGE,12,action)
			label(x,y+29,game.chamber.LEVELS[i],16,MINT if active else WHITE,false,79)
	panel(741,570,124,46,PANEL,EDGE,12,"mute")
	label(741,599,"Unmute [M]" if game.state.muted else "Mute [M]",16,WHITE,false,124)
	panel(741,628,124,46,PANEL,GOLD,12,"soundtrack")
	label(741,657,"Soundtrack",16,GOLD,false,124)
	panel(741,686,124,46,GOLD,GOLD,15,"close")
	label(741,715,"Done",17,INK,false,124)
	if game.playtest:
		panel(921,169,313,558,INK,EDGE,22)
		label(921,222,"Playtest   "+game.elapsed(),24,GOLD,true,313)
		if game.chapters.active>=0:
			label(921,300,game.chapters.title(game),22,WHITE,true,313)
			label(921,346,"Start   "+game.chapters.initial,17,FAINT,false,313)
			label(921,382,"Now   "+game.chapters.progress(game),17,MINT,false,313)
		var y := 455 if game.chapters.active>=0 else 263
		for title in game.splits:
			label(946,y,title,16,WHITE)
			label(1142,y,game.splits[title],16,MINT)
			y += 32
		label(921,563,"%d assists   •   %d shifts" % [game.assists,game.shifts],15,FAINT,false,313)
		var gaps = game.gaps
		var text: String = "No gaps of 10s yet" if gaps.first.is_empty() else "First input gap   %02d:%02d" % [gaps.first_at/60000,(gaps.first_at/1000)%60]
		label(921,596,text,16,WHITE,false,313)
		var detail: String = gaps.first if gaps.first else "Includes time watching the machine"
		var font := ThemeDB.fallback_font
		while font.get_string_size(detail,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x>275:
			detail = detail.left(-2)+"…"
		label(921,620,detail,14,FAINT,false,313)
		panel(945,646,265,49,PANEL,MINT,13,"copy_test")
		label(945,677,"Copied" if Time.get_ticks_msec()<gaps.copied_until else "Copy playtest results",17,MINT,false,265)

func label(x,y,s,px,color=WHITE,serif=false,width=-1):
	var font: Font = TITLE if serif else ThemeDB.fallback_font
	draw_string(font,Vector2(x,y),str(s),HORIZONTAL_ALIGNMENT_CENTER if width>0 else HORIZONTAL_ALIGNMENT_LEFT,width,px,color)

var panel_styles := {}

func panel(x,y,w,h,fill,edge,r=12,id=null,is_pin=false):
	var rect := Rect2(x,y,w,h)
	if id != null:
		if is_pin: pins[id] = rect
		else: hits[id] = rect
		if rect.has_point(mouse):
			fill = fill.lightened(0.13)
			edge = WHITE
	var key := [fill,edge,r]
	if not panel_styles.has(key):
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(r)
		style.set_border_width_all(1)
		style.bg_color = fill
		style.border_color = edge
		panel_styles[key] = style
	draw_style_box(panel_styles[key],rect)

# Rounding 21,999 up to 22.0k makes an unfunded Dawn Gate look paid.
func balance(n: float) -> String:
	var whole := floori(n)
	if whole>=10000 and whole<100000:
		return "%d,%03d"%[whole/1000,whole%1000]
	return amount(whole)

func trade_yield(unit: float,points: int) -> String:
	return "+%s brass/turn"%amount(unit*points)

func amount(n):
	if absf(n) >= 999995000000: return "%.2fT" % (n/1.0e12)
	if absf(n) >= 999995000: return "%.2fB" % (n/1.0e9)
	if absf(n) >= 999950: return "%.2fM" % (n/1000000.0)
	if absf(n) >= 10000: return "%.1fk" % (n/1000.0)
	return str(roundi(n)) if absf(n-roundf(n)) < 0.005 else "%.2f" % n

func cog(p,r,color,angle := 0.,teeth := 10):
	for i in teeth:
		var v := Vector2.RIGHT.rotated(angle+i*TAU/teeth)
		draw_line(p+v*r*0.7,p+v*r,color,r*3.4/teeth,true)
	draw_circle(p,r*0.8,color,true,-1,true)
	draw_circle(p,r*0.34,INK,true,-1,true)

func aiming_pivot() -> bool:
	return Input.is_key_pressed(KEY_SHIFT) and game.pivot_area(mouse) and not (
		confirm or game.controls_open or game.display.opened or game.dragging or
		game.turning_rim or game.hauling or game.seating>=0 or game.placing or game.connected_drag)

func rewind_chart(s):
	var sky = game.north.chart
	var choices: int = s.chart_choices()
	next_star = s.next_guide(next_star)
	panel(128,104,1024,600,INK,GOLD,24)
	label(128,161,"Choose a constellation for Era %d"%(s.rewinds+2),36,WHITE,true,1024)
	label(128,200,"Rewind resets the kingdom and Northreach. Keep all finished charts and use one guide per era.",18,FAINT,false,1024)
	for i in 4:
		var x := 158+244*i
		var unlocked: bool = (choices & (1<<i))!=0
		var picked: bool = i==next_star
		var ink: Color = sky.TINT[i] if unlocked else FAINT
		panel(x,222,232,222,PANEL if picked else INK,ink if picked else EDGE,14,"star%d"%i if unlocked else null)
		sky.pattern(self,i,Vector2(x+116,305),.44,6 if unlocked else 0)
		label(x,379,sky.TITLES[i],24,ink,true,232)
		label(x,410,sky.GIFTS[i] if unlocked else "Trace at the Crown",16,WHITE if unlocked else FAINT,false,232)
		if picked: label(x,245,"S E L E C T E D",12,ink,false,232)
	var next: float = s.work_factor(int(s.complete(5)),next_star)
	var summary := "Permanent production  ×%s → ×%s     •     Lift travel  %d%% → %d%%" % [amount(s.permanent()),amount(s.permanent()+s.rewind_gain()),roundi(100*s.work_factor()),roundi(100*next)]
	label(128,477,note_for_guide(next_star),17,WHITE,false,1024)
	label(128,522,summary,19,MINT,false,1024)
	var rewards: Array = s.rewind_rewards()
	label(128,553,"Replay%s +%.1f×     •     Tunes +%.1f×     •     Deliveries +%.1f×     •     Returns +%.1f×"%([" and sun" if s.complete(5) else ""]+rewards),16,FAINT,false,1024)
	label(128,585,rewind_warning(s),16,GOLD,false,1024)
	panel(401,616,222,54,PANEL,EDGE,12,"no")
	panel(657,616,222,54,GOLD,WHITE,12,"yes")
	label(401,650,"Keep playing",18,WHITE,false,222)
	label(657,650,"Rewind",18,INK,false,222)

func rewind_warning(s) -> String:
	var losses := PackedStringArray()
	if s.pending_trips()>0: losses.append("unfinished cable trips")
	if game.north.chart.active(s)>=0: losses.append("unfinished charts")
	return "" if losses.is_empty() else "Rewinding clears "+" and ".join(losses)+"."

func note_for_guide(index: int) -> String:
	return [
		"Carry heavier loads without stalling once the first Gearmill is running.",
		"Reduce friction in the workshops. The lift and its load stay the same.",
		"Wind often to raise the spring’s torque boost from 14% to 40% while charged.",
		"Shorten workshop and district lifts for one era. Northreach uses its own tackle."
	][index]

var spring_hint := false

func _draw():
	spring_hint = false
	coupling_hover = false
	prior_pins = pins
	if absf(last_pitch-asin(game.view_sine))>0.12: prior_pins = {}
	last_pitch = asin(game.view_sine)
	pins = {}
	var s = game.state
	hits.clear()
	if game.linking_dawn and game.moved and game.dawn_visible():
		game.dawn.draw(self)
		return
	if game.shared_spare and game.moved and s.shared_drive():
		production.torque.priority.draw_spare(self)
		return
	if game.priority_drag and game.moved and s.shared_drive() and not game.map_drop(game.pointer):
		production.torque.priority.draw(self)
		return
	if production.dies.held and production.available(game) and production.dies.ready(game):
		production.dies.draw(self)
		return
	if production.spring_fork.routing and production.available(game):
		production.spring_fork.draw_route(self)
		return
	if production.spring_fork.moving and production.available(game):
		production.spring_fork.draw_move(self)
		return
	if production.spring_fork.held and production.available(game):
		production.spring_fork.draw(production,self)
		return
	if production.pressed==production.FEED and production.available(game):
		production.gears.feed_preview(self,production.pick)
		return
	if production.rollers.cross_from>=0 and production.rollers.cross_ready(game):
		production.rollers.draw_cross(self)
		return
	if production.pressed==production.JACK and production.available(game):
		production.rollers.draw_jack(self)
		return
	if production.pressed==production.CATCH and production.available(game):
		production.draw_catch(self)
		return
	if production.press_view.active and production.available(game):
		production.press_view.draw(self)
		return
	if production.selecting() and production.available(game):
		production.draw_selector(self)
		return
	if production.gears.slot>=0 and production.available(game):
		production.gears.draw(self)
		return
	if production.rollers.held and production.available(game):
		production.rollers.draw(self)
		return
	if game.survey.opened:
		game.survey.draw(self)
		return
	if game.carillon.open:
		game.carillon.overlay(self)
		return
	if game.north.browsing:
		game.north.overlay(self)
		production.draw(self)
		game.survey.preview(self)
		if game.display.opened:
			display_menu()
		elif confirm:
			hits.clear()
			draw_rect(Rect2(0,0,1280,800),Color("06121cd9"))
			rewind_chart(s)
			Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if target(mouse)!=null else Input.CURSOR_ARROW)
		elif game.controls_open:
			controls_menu()
			Input.set_default_cursor_shape(Input.CURSOR_ARROW)
		return
	if game.tour_time >= 0:
		Input.set_default_cursor_shape(Input.CURSOR_ARROW)
		draw_rect(Rect2(0,0,1280,49),Color("070e15"))
		draw_rect(Rect2(0,751,1280,49),Color("070e15"))
		label(42,782,"C L O C K H A V E N",16,GOLD)
		label(1072,782,"Click to return",16,FAINT)
		return
	for i in (65 if game.night < 0.4 else 0):
		var p := Vector2(fposmod(i*307.7,855),fposmod(i*i*13.37,762))
		if p.distance_to(Vector2(430,420)) > 374:
			draw_circle(p,1.2+0.55*sin(i+game.island.time),Color("97c7bb92"))
	if game.ledger:
		book(s)
	else:
		world()
		game.survey.preview(self)
		if game.band_ready():
			var center: Vector2 = game.band_center()
			var id: int = game.band_site()
			if s.has_follower(id):
				var arc := PackedVector2Array()
				var stop: float = game.follower_stop_angle()
				var travel: float = s.follower_remaining()
				var radius: float = game.band_radius()
				for j in 33:
					var a := stop+travel*(1.0-j/32.0)
					arc.append(center+Vector2(cos(a),sin(a)*game.view_sine)*radius)
				var handle: PackedVector2Array = game.follower_handle()
				draw_line(handle[0],handle[1],INK,4,true)
				draw_line(handle[0],handle[1],MINT,1.5,true)
				draw_circle(handle[0],4,INK)
				draw_circle(handle[0],2.5,MINT)
				draw_turn(arc,MINT)
			else:
				var radius: float = game.band_guide_radius()
				var angle: float = game.band_grip_angle(center,radius)
				if is_finite(angle) and (id!=0 or game.mill_guide_visible()):
					var grip: Vector2 = center+Vector2(cos(angle),sin(angle)*game.view_sine)*radius
					if id==0 and radius>game.band_radius():
						var tab: Vector2 = game.mill_tab(angle,game.band_radius())
						draw_line(tab,grip,INK,5,true)
						draw_line(tab,grip,MINT,2,true)
						draw_circle(tab,4,INK)
						draw_circle(tab,3,MINT)
					draw_circle(grip,10,INK,false,5,true)
					draw_circle(grip,10,MINT,false,2,true)
					if id==3: clockwise_arrow(center,radius,angle,0,true)
					else:
						var limit: float = s.CARRIAGE_START if game.gripping_shutter(id) else s.BEARING_STOP
						var stop: float = angle+s.seat_limit(id)*limit/s.SEAT_LIMIT-s.seated[id]
						var arc := PackedVector2Array()
						for j in 17:
							var a := lerpf(angle,stop,j/16.0)
							arc.append(center+Vector2(cos(a),sin(a)*game.view_sine)*radius)
						if grip.distance_to(arc[-1])>15:
							draw_polyline(arc,MINT,2,true)
							draw_circle(arc[-1],6,INK)
							draw_circle(arc[-1],6,GOLD,false,2,true)
		if game.can_haul():
			var height: float = game.yoke_height()
			var anchor: Vector2 = game.yoke_point(height)
			var grip: Vector2 = game.haul_point(height)
			var stop: Vector2 = game.haul_point(s.frame_extension(s.yoke_stop()))
			if grip.distance_to(anchor)>6:
				draw_line(anchor,grip,INK,6,true)
				draw_line(anchor,grip,GOLD,2,true)
				draw_circle(anchor,5,INK)
				draw_circle(anchor,3,GOLD)
			draw_circle(grip,18,INK,false,5,true)
			draw_circle(grip,18,MINT,false,2,true)
			if stop.y<grip.y-24 and stop.y>=112:
				for color in [INK,MINT]:
					var width := 5 if color==INK else 2
					draw_dashed_line(grip-Vector2(0,18),stop,color,width,5,true,true)
					for side in [-1,1]:
						draw_line(stop,stop+Vector2(side*6,6),color,width,true)
	if game.pivot_time>0 or game.panning or aiming_pivot():
		var center: Vector2 = game.screen_point(game.focus)
		for width in [4,2]:
			draw_circle(center,9,INK if width==4 else MINT,false,width,true)
		draw_circle(center,2,WHITE)
	if game.controls_open:
		controls_menu()
	elif game.display.opened:
		display_menu()
	if confirm:
		hits.clear()
		draw_rect(Rect2(0,0,1280,800),Color("06121cd9"))
		if s.chart_choices(): rewind_chart(s)
		else:
			panel(370,260,540,280,INK,GOLD,20)
			label(370,322,"Optional replay",37,GOLD,true,540)
			label(370,359,"Reset the whole kingdom, including Northreach.",18,WHITE,false,540)
			var reward := "No reset is needed to open Northreach."
			if s.complete(5):
				reward = "Sun earned   •   Lift travel   %d%%  →  %d%%" % [roundi(s.work_factor()*100),roundi(s.work_factor(1)*100)]
			var warning := rewind_warning(s)
			if warning: reward = warning
			label(370,384,reward,15,GOLD,false,540)
			label(370,418,"Permanent production   ×%s  →  ×%s" % [amount(s.permanent()),amount(s.permanent()+s.rewind_gain())],19,MINT,false,540)
			panel(415,448,210,54,PANEL,EDGE,12,"no")
			panel(655,448,210,54,GOLD,WHITE,12,"yes")
			label(415,482,"Keep playing",18,WHITE,false,210)
			label(655,482,"Rewind",18,INK,false,210)
	var hover = target(mouse)
	bridge_guide(hover)
	var cursor := Input.CURSOR_POINTING_HAND if hover != null else Input.CURSOR_ARROW
	if is_same(hover,"connecting"): cursor = Input.CURSOR_ARROW
	if hover is String and hover in ["driver","wind","hub","rim","dawn_gate","hoist_rim","pair","seat","roof","haul","band"]: cursor = Input.CURSOR_DRAG
	if coupling_hover or game.linking_dawn or game.turning_rim or game.seating>=0: cursor = Input.CURSOR_DRAG
	if game.placing or game.connected_drag: cursor = Input.CURSOR_CAN_DROP
	if is_same(hover,"mill_torque"): cursor = Input.CURSOR_DRAG
	if game.mill_pick>=0: cursor = Input.CURSOR_CAN_DROP if mill_offer(s) and mill_target(game.pointer)>=0 else Input.CURSOR_DRAG
	if aiming_pivot(): cursor = Input.CURSOR_CROSS
	if game.panning: cursor = Input.CURSOR_MOVE if game.moved else Input.CURSOR_CROSS
	Input.set_default_cursor_shape(cursor)
	production.draw(self)

func book(s):
	if game.inspecting or game.zoom < 13.0:
		panel(21,20,326,94,Color("0b2030ee"),EDGE,18)
		panel(27,707,796,58,Color("0b2030ee"),EDGE,18)
	cog(Vector2(63,59),26,GOLD)
	label(103,71,"Clockhaven",46,WHITE,true)
	label(105,99,"E R A   %02d     /     ×%s  production" % [s.rewinds+1,amount(s.multiplier())],15,GOLD)
	panel(368,37,162,42,INK,EDGE,21,"inspect")
	label(368,64,"Kingdom   [G]" if game.inspecting else "Gearbox   [G]",16,GOLD,false,162)
	panel(545,37,138,42,INK,EDGE,21,"ledger")
	label(545,64,"Map   [Tab]",16,GOLD,false,138)
	panel(697,37,126,42,INK,EDGE,21,"mute")
	label(697,64,"Sound off" if s.muted else "Sound on",16,FAINT,false,126)
	panel(45,715,116,42,INK,EDGE,21,"home")
	label(45,742,"Recenter",16,WHITE,false,116)
	label(183,742,"Drag to orbit   •   Shift + drag to pan",16,WHITE)
	var objective: String = s.next_goal()
	if not s.levels[0]:
		if s.jobs.has(0): objective = "Gearmill fitted" if game.island.taps_pending() else job_status(0)
		elif not s.accepts_wind(): objective = "Fit the Gearmill"
	label(496,742,objective,15,GOLD,false,338)
	if timer > 0:
		panel(238,121,384,43,INK,GOLD,21)
		label(238,149,message,18,GOLD,false,384)
	panel(854,24,402,752,INK,EDGE,23)
	cog(Vector2(904,80),22,GOLD)
	label(943,62,"B R A S S",14,GOLD)
	var paid := visible_brass(s)
	var winding: bool = game.island.taps_pending()
	var fitted: bool = winding and s.jobs.has(0)
	var incoming: float = (s.cost(0) if fitted else s.brass)-paid
	label(942,108,int(paid),46,WHITE,true)
	var rate: String = "+%s queued" % amount(incoming) if winding else "+"+amount(s.rate())+" / sec"
	label(1094,91,rate,18,MINT,false,137)
	var dy := int(game.island.kick)
	if s.priming_spring() and not winding:
		var available: bool = s.wind_slots()>0
		panel(877,133+dy,356,65,GOLD if available else PANEL,WHITE if available else EDGE,13,"wind" if available else null)
		var action := "Wind spring" if available else ("Winding…" if s.queued_winds else "Spring full")
		label(877,174+dy,"%s   ·   %d / 6"%[action,roundi(s.reserve/s.winding_charge())],25,INK if available else GOLD,true,356)
		label(877,223,"Fit the Gearmill below   •   %.2f s lift"%first_lift_seconds(s),15,FAINT,false,356)
	elif (s.starting() and not s.accepts_wind()) or fitted:
		panel(877,133+dy,356,65,PANEL,EDGE,13)
		label(877,174+dy,"Winding…" if winding else "Mill funded",26,GOLD,true,356)
		label(877,223,"The lift starts on the last click" if fitted else "Select the Gearmill below to fit the gear",15,FAINT,false,356)
	else:
		panel(877,133+dy,356,65,GOLD,WHITE,13,"wind")
		var payout := starter_payout(s)
		label(877,174+dy,"Wind   +"+amount(payout) if s.starting() else "Wind the spring",28,INK,true,356)
		label(877,223,"Click the front gear or press Space",15,FAINT,false,356)
	label(878,267,"Restoration",28,WHITE,true)
	label(1143,265,"%d / 4" % (4-s.levels.count(0)),17,GOLD,false,90)
	for i in 4:
		var y := 285+i*84
		var level: int = s.levels[i]
		var locked: bool = not s.requirement(i).is_empty()
		var full: bool = not locked and not s.available(i)
		var ready: bool = s.available(i) and s.brass >= s.cost(i)
		panel(877,y,356,74,PANEL if not locked else Color("102937"),GOLD if ready else EDGE,12,i if ready else null)
		label(893,y+30,s.NAMES[i],22,FAINT if locked else WHITE,true)
		if i==0 and level and not full:
			label(1006,y+29,mill_reward(s),14,GOLD)
		if s.jobs.has(i):
			label(893,y+55,"Fitted   •   Winding…" if fitted else "Assembling   %d%%" % floori(s.progress(i)*100),15,MINT)
			draw_line(Vector2(892,y+69),Vector2(892+325*s.progress(i),y+69),MINT,2)
			continue
		if i==s.workshop_order:
			label(893,y+55,"Planned",15,MINT)
		elif locked:
			label(893,y+55,"Needs "+s.requirement(i),15,FAINT)
		elif full:
			label(893,y+55,"Restored" if i == 3 else "Level 5",15,MINT)
		else:
			var gain = s.gain(i)
			label(893,y+55,("Lv. %d   " % level if level else "Build   ")+("+" if gain>=0 else "")+amount(gain)+" / sec",15,MINT)
		if full and i == 3:
			panel(1106,y+15,112,44,GOLD,GOLD,9,"rewind")
			label(1106,y+43,"Rewind",17,INK,false,112)
		elif not locked and not full:
			panel(1106,y+15,112,44,GOLD if ready else INK,EDGE,9)
			cog(Vector2(1127,y+37),10,Color("965028") if ready else GOLD)
			label(1141,y+43,s.cost(i),18,INK if ready else GOLD,false,69)
			draw_line(Vector2(892,y+69),Vector2(892+325*minf(1,paid/s.cost(i)),y+69),GOLD,2)
		else:
			label(1107,y+43,"MAX" if full else "Locked",15,FAINT,false,110)
	label(878,648,"Gearbox",25,WHITE,true)
	if s.starting():
		first_lift_seconds(s)
		label(987,646,"After fitting the Gearmill",16,GOLD,false,247)
	else:
		label(987,646,"%s    Load %.1f N·m" % [rpm_text(s.speed*s.ratio(s.drive)*60/TAU),s.gravity()+s.drag()*s.speed*s.ratio(s.drive)],16,GOLD,false,247)
	for i in 2:
		var selected: bool = s.drive == bool(i)
		var x := 878+i*183
		panel(x,659,172,81,Color("215457") if selected else PANEL,MINT if selected else EDGE,10,["hand","drive"][i])
		label(x,685,["Torque  1:1","Speed  2:1"][i],17,MINT if selected else WHITE,false,172)
		if s.starting():
			label(x,709,"%.2f N·m max"%prime_torque[i],15,WHITE,false,172)
			label(x,730,"%.2f s lift"%prime_times[i],14,GOLD,false,172)
			continue
		label(x,709,"%s N·m max" % amount(s.shaft_capacity(bool(i))),15,WHITE,false,172)
		label(x,730,"%.2f brass/sec" % s.forecast(bool(i)),14,GOLD,false,172)
	if s.guide>=0:
		var sky = game.north.chart
		label(877,762,sky.TITLES[s.guide]+"   •   "+sky.GIFTS[s.guide],15,sky.TINT[s.guide],false,356)
	else: label(877,762,"Speed halves starting torque   •   X to shift",15,FAINT,false,356)
