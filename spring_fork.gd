extends RefCounted
## The pull turns the two sample gear trains. Only a release over a
## complete pair engages the spring and starts the physical ratchet.
var held := false
var start := Vector2.ZERO
var pointer := Vector2.ZERO
var axis := 0.
var target := []
var times := Vector2.INF
var shifted := Vector2.INF
var initial_fast := false
var offer_shift := false
var stops := [-1,-1,-1,-1]

func shift_box(burst: bool) -> Rect2:
	return Rect2(box(burst).position.x,284,288,68)

func can_shift(s,id: int) -> bool:
	# A manual shift releases a payment or Northreach cam. Leave those
	# orders to the normal clutch controls.
	return id>=0 and not (s.payment_shift or s.tower_cam or s.lens_cam or s.governor)

func peak(s,burst: bool,fast: bool) -> float:
	return s.stall_torque()*(1.+s.spring_assist(burst))/s.ratio(fast)

var unassisted := INF
var refresh := 0
var stage := -1

func box(burst: bool) -> Rect2:
	return Rect2(axis+(6 if burst else -294),114,288,156)

func subject(panel,g) -> Array:
	var id: int = panel.active_id(g)
	var s = g.state
	if id==-1: return [id]
	if id==-2: return [id,s.north_site,s.north[s.north_site]]
	return [id,s.levels[id] if id<4 else s.projects[id-4]]

func begin(panel,g,origin: Vector2,p: Vector2):
	held = true
	start = origin
	axis = clampf(origin.x,317,963)
	pointer = p
	target = subject(panel,g)
	initial_fast = g.state.drive
	offer_shift = can_shift(g.state,target[0])
	refresh = 0

func input(panel,g,event) -> bool:
	if event is InputEventMouseMotion: pointer = event.position
	if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:
		held = false
		panel.pressed = panel.CANCELLED
	if event is InputEventMouseButton:
		if event.button_index!=MOUSE_BUTTON_LEFT:
			held = false
			panel.pressed = panel.CANCELLED
		elif not event.pressed:
			held = false
			if subject(panel,g)!=target: return true
			for burst in [false,true]:
				var shift := offer_shift and shift_box(burst).has_point(event.position)
				if not shift and not box(burst).has_point(event.position): continue
				if shift:
					if g.state.drive!=initial_fast or not can_shift(g.state,target[0]): return true
					if not g.state.spring_unlocked() or g.state.spring_burst: return true
					g.state.shift(not initial_fast,g.island.pending_input())
					g.shifts += 1
				engage(panel,g,burst,shift)
	return true

func engage(panel,g,burst: bool,shift := false) -> bool:
	# The long pair can keep an existing full winding on a shift.
	if not g.state.spring_pull(burst) and not shift: return false
	panel.stamp.clear()
	panel.investment_key.clear()
	g.hud.workshop_age = INF
	g.hud.quote_age = INF
	g.play_sound(g.SHIFT if burst or shift else g.LATCH)
	g.save()
	return true

func duration(s,burst: bool) -> String:
	var charge: float = minf(s.CAPACITY,s.reserve+(s.wind_slots()+s.queued_winds)*s.winding_charge())
	var turns: float = charge*s.CHARGE_ANGLE/(s.spring_ratio(burst)*TAU)
	return "1 turn" if is_equal_approx(turns,1.) else "3 turns" if is_equal_approx(turns,3.) else "%.2f turns"%turns

func quote(s,id: int,burst = null,shift := false,pending := 0.) -> float:
	var trial = s.simulation_copy()
	if shift: trial.shift(not s.drive,pending)
	if burst!=null: trial.spring_pull(burst)
	if id==-2: return trial.north_elapsed() if trial.couplings[4] else INF
	if id<4: return trial.workshop_elapsed(id).y
	var path = trial.lift_path(trial,id)
	if burst!=null: stops[int(burst)+2*int(shift)] = path.stop_percent
	return path.finish

func outcome(h,id: int,index: int,seconds: float) -> String:
	if is_finite(seconds): return h.duration_text(seconds)+" finish"
	if id>=4 and stops[index]>0: return "Stall at %d%%"%stops[index]
	return "Stall"

const PITCH := 1.28

func wheel(h,center: Vector2,n: int,angle: float,tint: Color):
	var r := PITCH*n
	h.draw_circle(center,r-3,tint,true,-1,true)
	h.draw_circle(center,r-6,h.INK,true,-1,true)
	for i in n:
		var v := Vector2.RIGHT.rotated(angle+TAU*i/n)
		h.draw_line(center+v*(r-3.5),center+v*(r+2.2),tint,3.6,true)
	for i in 4:
		var v := Vector2.RIGHT.rotated(angle+TAU*i/4)
		h.draw_line(center,center+v*(r-5),tint,3,true)
	h.draw_circle(center,6,tint)
	h.draw_circle(center,3,h.INK)
	h.draw_circle(center+Vector2.RIGHT.rotated(angle)*(r-4.5),2.4,h.MINT)

func draw(panel,h):
	var s = h.game.state
	var valid := subject(panel,h.game)==target
	var id: int = target[0]
	var extra: bool = valid and offer_shift and s.drive==initial_fast and can_shift(s,id)
	var title := "Speed" if s.drive else "Torque"
	title += "   •   Spring gearbox"
	if valid and id!=-1:
		title += "   •   "+(s.North.NAMES[target[1]] if id==-2 else s.job_name(id))
		var phase: int = s.phase_index(id) if id>=4 and s.changing_load(id) else -1
		if phase>=0: title += "   •   "+s.LIFTS[id-4][target[1]][4+phase]
		if phase!=stage or Time.get_ticks_msec()>=refresh:
			stage = phase
			unassisted = quote(s,id)
			times = Vector2(quote(s,id,false),quote(s,id,true))
			if extra:
				var pending: float = h.game.island.pending_input()
				shifted = Vector2(quote(s,id,false,true,pending),quote(s,id,true,true,pending))
			refresh = Time.get_ticks_msec()+200
	h.panel(axis-304,72,608,352 if extra else 274,h.INK,h.EDGE,16)
	h.label(axis-294,100,title,19,h.WHITE,true,588)
	var need: float = s.gravity()
	var demand := "Shaft now   •   %.2f N·m max"%s.shaft_capacity(s.drive)
	if need>0.: demand += "   •   %.2f N·m to start"%need
	h.label(axis-294,379 if extra else 297,demand,16,h.CORAL if s.overloaded() else h.WHITE,false,588)
	var tip := "Release over a pair to wind   •   Pull away to cancel"
	if not valid: tip = "Order changed   •   Release to cancel"
	elif id!=-1: tip = "Without winding   %s   •   Pull away to cancel"%(h.duration_text(unassisted) if is_finite(unassisted) else "Stall")
	for i in 2:
		var burst := i==1
		var b := box(burst)
		var over := valid and b.has_point(pointer)
		var color: Color = h.GOLD if over else h.EDGE
		h.panel(b.position.x,b.position.y,b.size.x,b.size.y,h.PANEL,color,12)
		var change := extra and shift_box(burst).has_point(pointer)
		var pair: Vector2i = s.SPRING_PAIRS[i]
		var x := b.position.x
		var a := Vector2(x+12+PITCH*pair.x,208)
		# Both samples share the input rack. External meshes reverse
		# direction and the motor tooth starts half a pitch out of phase.
		var travel := pointer.y-start.y
		wheel(h,a,pair.x,travel/(PITCH*pair.x),h.MINT)
		var motor := a+Vector2.RIGHT*(PITCH*(pair.y+pair.x))
		wheel(h,motor,pair.y,(PI-travel/PITCH)/pair.y,h.GOLD)
		var name := "Burst" if burst else "Long pull"
		h.label(x+14,140,name,18,h.WHITE,true)
		h.label(x+128,140,"+%d%% torque"%roundi(100*s.spring_assist(burst)),16,h.GOLD,false,151)
		var capacity := peak(s,burst,s.drive)
		h.label(x+128,167,"%.2f N·m max"%capacity,16,h.CORAL if capacity<=need else h.WHITE,false,151)
		h.label(x+141,190,"%d : %d"%[pair.x,pair.y],15,h.FAINT,false,130)
		h.label(x+141,213,duration(s,burst),17,h.WHITE,true,130)
		if valid and id!=-1:
			var result := outcome(h,id,i,times[i])
			h.label(x+128,241,result,16,h.MINT if times[i]<times[1-i] else h.WHITE,false,151)
		else:
			h.label(x+128,241,"Heavy load" if burst else "Sustained lift",15,h.MINT,false,151)
		if extra:
			var lower := shift_box(burst)
			var gear := "Torque" if s.drive else "Speed"
			var tint: Color = h.GOLD if change else h.MINT if shifted[i]<times[i] else h.WHITE
			h.panel(x,lower.position.y,288,68,h.PANEL,tint if change else h.EDGE,12)
			h.label(x,310,"Shift to "+gear+" + "+name,17,tint,true,288)
			var maximum := peak(s,burst,not s.drive)
			var summary := "%.2f N·m max   •   "%maximum+outcome(h,id,i+2,shifted[i])
			h.label(x,336,summary,15,h.CORAL if maximum<=need else tint,false,288)
			if change: name = gear+" + "+name
		if over or change:
			if burst: tip = "Release to burst   •   Refill after discharge"
			else: tip = "Release to wind   •   Top up at any time" if s.wind_slots() else "Keep the long pull"
			if id!=-1:
				var base: String = h.duration_text(unassisted)+" now" if is_finite(unassisted) else ("Stalled" if s.overloaded() else "Would stall")
				var finish := shifted[i] if change else times[i]
				var gain := "Cannot finish"
				if is_finite(finish):
					if not is_finite(unassisted): gain = "Restarts the drive" if s.overloaded() else "Avoids stall"
					elif absf(unassisted-finish)<.05: gain = "Same finish"
					elif unassisted>finish: gain = "Saves "+h.duration_text(unassisted-finish)
					else: gain = "Adds "+h.duration_text(finish-unassisted)
				tip = "%s   •   %s   •   %s"%[base,name,gain]
				if not is_finite(finish):
					if extra and not change and is_finite(shifted[i]):
						var gear := "Torque" if s.drive else "Speed"
						tip = "Pull farther to "+gear+" + "+name+"   •   Finish in "+h.duration_text(shifted[i])
					elif change and is_finite(times[i]):
						tip = "Keep "+("Speed" if s.drive else "Torque")+"   •   Release on "+("Burst" if burst else "Long pull")+" above"
					elif peak(s,burst,s.drive!=change)<=need:
						tip = "Too little torque   •   Try Reduction or lighten the load"
	h.label(axis-294,406 if extra else 326,tip,16,h.GOLD,false,588)
	h.draw_circle(pointer,9,h.INK)
	h.draw_circle(pointer,7,h.GOLD,false,3,true)

var moving := false
var spare_rank := -1
var lift_basis := Basis.IDENTITY
var bids := Vector2.ZERO
var with_burst := INF

func source(g) -> Vector2:
	return g.screen_point(g.island.coupling_point(g.state,0))

func bearing(g) -> Vector2:
	return g.screen_point(g.mount_point(1))

func offer(g) -> bool:
	var s = g.state
	if not s.removable_spare() or s.spring_burst or s.seated[0] or g.region or g.north.browsing: return false
	if moving and s.levels[0]!=spare_rank: return false
	if g.inspecting or g.placing or g.panning or g.roof_focused or g.hud.production.opened or g.hud.production.press_view.active: return false
	if g.flight and g.flight.is_running(): return false
	if not is_instance_valid(g.island.roof_coupling): return false
	var safe := Rect2(32,145,1216,511)
	var a := source(g)
	var b := bearing(g)
	return safe.has_point(a) and safe.has_point(b) and a.distance_to(b)>110 and a.distance_to(g.screen_point(g.bench_source()))>g.pickup_radius()+26

func radius(g) -> float:
	return clampf(270./g.zoom,20,46)

# The spare is captive once the press is paid for. Its hub now
# controls the spring fork, without detaching the running coupling.
var routing := false
var route_state
var route_drive := false

func destination(g,burst: bool) -> Vector2:
	if burst: return g.carriage_center(1)
	return g.screen_point(g.island.handle.global_position+Vector3.UP*g.island.GRIP.y)

func reach(g) -> float:
	return clampf(720./g.zoom,36.,78.)

func route_ready(g) -> bool:
	var s = g.state
	if not s.press_spring() or s.spring_burst or g.region or g.north.browsing: return false
	if g.inspecting or g.placing or g.panning or g.roof_focused or g.hud.production.opened or g.hud.production.press_view.active: return false
	if g.flight and g.flight.is_running(): return false
	if not g.island.cranks.has(1) or not is_instance_valid(g.island.roof_coupling) or not g.island.roof_coupling.is_visible_in_tree(): return false
	var a := source(g)
	var b := destination(g,true)
	var c := destination(g,false)
	var r := reach(g)
	var safe := Rect2(15,113,1250,579).grow(-r)
	return safe.has_point(a) and safe.has_point(b) and safe.has_point(c) and b.distance_to(c)>2*r+16 and minf(a.distance_to(b),a.distance_to(c))>radius(g)+r+24 and a.distance_to(g.screen_point(g.bench_source()))>g.pickup_radius()+radius(g)

func route_choice(g,p: Vector2) -> int:
	if route_state!=g.state or g.state.drive!=route_drive or not route_ready(g): return -1
	for i in 2:
		if not i and not g.state.wind_slots(): continue
		if destination(g,i==1).distance_to(p)<=reach(g): return i
	return -1

func route_input(panel,g,event) -> bool:
	if event is InputEventMouseMotion: pointer = event.position
	elif event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:
		routing = false
		panel.pressed = panel.CANCELLED
	elif event is InputEventMouseButton:
		var choice := route_choice(g,event.position) if not event.pressed and event.button_index==MOUSE_BUTTON_LEFT else -1
		routing = false
		if choice>=0 and engage(panel,g,choice==1):
			g.hud.notify("%s   •   +%d%% torque"%["Burst" if choice else "Long pull",roundi(100*g.state.spring_assist())])
	if not routing: route_state = null
	return true

func draw_route(h):
	var g = h.game
	var s = g.state
	if route_state!=s or s.drive!=route_drive or not route_ready(g):
		h.panel(420,30,440,53,h.INK,h.EDGE,14)
		h.label(420,64,"Lift changed   •   Release to cancel",18,h.WHITE,false,440)
		return
	if Time.get_ticks_msec()>=refresh:
		unassisted = quote(s,1)
		times = Vector2(quote(s,1,false),quote(s,1,true))
		refresh = Time.get_ticks_msec()+100
	var selected := route_choice(g,pointer)
	var a := source(g)
	var r := reach(g)
	h.ring(a,radius(g),h.GOLD)
	for i in 2:
		var burst := i==1
		var end := destination(g,burst)
		var available: bool = burst or s.wind_slots()>0
		var tint: Color = h.GOLD if selected==i else h.MINT if available else h.FAINT
		var start := a.move_toward(end,radius(g)+4)
		var last := end.move_toward(a,r+4)
		h.draw_line(start,last,h.INK,6,true)
		if selected==i: h.draw_line(start,last,tint,3,true)
		else: h.draw_dashed_line(start,last,tint,2,10,true,true)
		h.ring(end,r,tint)
		var x := 651 if burst else 297
		h.panel(x,24,332,100,h.INK,tint,14)
		h.label(x,51,"Press   •   Burst" if burst else "Crank   •   Long pull",19,tint,true,332)
		h.label(x,79,"+%d%% torque   •   %.1f N·m max"%[roundi(100*s.spring_assist(burst)),peak(s,burst,s.drive)],16,h.WHITE,false,332)
		var time: String = "Finish in "+h.duration_text(times[i]) if is_finite(times[i]) else "Stall"
		h.label(x,106,duration(s,burst)+"   •   "+time if available else "Already full",17,tint,false,332)
	var prompt := "Drag to the crank or press"
	if selected>=0: prompt = "Release for "+("Burst" if selected else "Long pull")
	var now: String = h.duration_text(unassisted) if is_finite(unassisted) else "Stall"
	h.panel(293,709,694,65,h.INK,h.EDGE,15)
	h.label(293,736,"Brassworks   •   "+now+" without winding",18,h.WHITE,true,694)
	h.label(293,760,prompt+"   •   Release elsewhere to cancel",16,h.MINT,false,694)

func pickup(g,p: Vector2) -> bool:
	var spring := route_ready(g)
	if not (spring or offer(g)) or p.distance_to(source(g))>radius(g): return false
	if g.on_band(p) or g.on_socket(p) or g.on_knob(p): return false
	for rect in g.hud.hits.values():
		if rect.has_point(p): return false
	var cap = g.island.roof_coupling
	if not cap.is_visible_in_tree(): return false
	var hit := preload("res://orbit_pick.gd").new().pick(g.island,g.camera,source(g))
	if not hit.is_finite() or cap.to_local(hit).length()>.32: return false
	if spring:
		routing = true
		route_state = g.state
		route_drive = g.state.drive
		pointer = p
		refresh = 0
		return true
	lift_basis = cap.global_basis
	pointer = p
	spare_rank = g.state.levels[0]
	moving = true
	refresh = 0
	return true

# A lifted spare has no motor. Preserve the orientation at pickup while
# carrying it in the same orthographic plane as the center gear.
func carry(panel,g):
	if not offer(g):
		moving = false
		panel.pressed = panel.CANCELLED
		return
	var p: Vector2 = bearing(g) if g.mount_at(pointer)==1 else pointer
	var pose: Vector3 = g.camera.project_position(p,23.)
	g.island.roof_coupling.global_transform = Transform3D(lift_basis,pose-Vector3.UP*.064)

func move_input(panel,g,event) -> bool:
	if event is InputEventMouseMotion: pointer = event.position
	if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:
		moving = false
		panel.pressed = panel.CANCELLED
	if event is InputEventMouseButton:
		var drop: bool = not event.pressed and event.button_index==MOUSE_BUTTON_LEFT and offer(g) and g.mount_at(event.position)==1
		moving = false
		if drop and g.state.move_spare():
			panel.stamp.clear()
			panel.investment_key.clear()
			g.hud.workshop_age = INF
			if g.state.jobs.has(1): g.island.populate(g.state,1)
			else: g.island.sample_builds(g.state)
			g.hud.notify("Spare fitted   •   Burst returns at Gearmill 4" if g.state.jobs.has(1) else "Spare reserved   •   [0] Return to Gearmill")
			g.play_sound(g.SEAT)
			g.save()
		elif not event.pressed and offer(g) and event.position.distance_to(source(g))<=radius(g):
			g.hud.notify("Drag the roof gear to Brassworks to save %d brass"%g.state.SPARE_DISCOUNT)
	return true

func roof_tag(h):
	var g = h.game
	var hub := source(g)
	var edge := hub+Vector2.UP*(radius(g)+3)
	var box := Rect2(edge-Vector2(94,65),Vector2(188,34))
	if not h.pin_clear(box.grow(6),h.controls) or h.workshop_area.intersects(box.grow(6)): return
	for rect in h.hits.values():
		if rect.intersects(box.grow(6)): return
	h.draw_line(edge,edge+Vector2.UP*31,h.INK,5,true)
	h.draw_line(edge,edge+Vector2.UP*31,h.GOLD,2,true)
	h.panel(box.position.x,box.position.y,188,34,h.INK,h.GOLD,12)
	h.label(box.position.x,box.position.y+23,"Drag for torque",17,h.GOLD,true,188)

func guide_spare(h):
	var g = h.game
	if g.dragging or g.winding: return
	if route_ready(g):
		var hub := source(g)
		for rect in h.hits.values():
			if rect.has_point(hub): return
		h.ring(hub,radius(g),h.GOLD)
		h.spring_hint = true
		return
	if not offer(g): return
	var a := source(g)
	for rect in h.hits.values():
		if rect.has_point(a): return
	var over: bool = h.mouse.distance_to(a)<=radius(g)
	h.ring(a,radius(g),h.GOLD if over else h.MINT)
	if over: h.coupling_hover = true

func compare_spare(s):
	var keep = s.simulation_copy()
	if keep.workshop_order!=1 and not keep.buy(1): keep.plan_workshop(1)
	var swap = s.simulation_copy()
	swap.move_spare()
	with_burst = quote(keep,1,true)
	bids = Vector2(keep.workshop_elapsed(1).y,swap.workshop_elapsed(1).y)

func draw_move(h):
	var g = h.game
	if not offer(g): return
	var s = g.state
	var a := source(g)
	var b := bearing(g)
	var aimed: bool = g.mount_at(pointer)==1
	if Time.get_ticks_msec()>=refresh:
		refresh = Time.get_ticks_msec()+180
		compare_spare(s)
	var tint: Color = h.GOLD if aimed else h.MINT
	var price: int = s.FIRST_PRESS-s.SPARE_DISCOUNT
	h.panel(249,31,782,90,h.INK,tint,16)
	h.label(249,66,"Fit Brassworks for %d brass   •   Burst returns at Gearmill 4"%price,22,tint,true,782)
	var tip := "Drop on the empty bearing   •   Esc cancels"
	if aimed: tip = "Release to fit" if s.brass>=price else "Release to reserve   •   Pay at %d brass"%price
	h.label(249,99,tip,17,h.WHITE,false,782)
	h.ring(a,radius(g),h.MINT)
	h.ring(b,g.bearing_radius(),tint)
	if not aimed:
		h.ring(pointer,radius(g),tint)
		var dir := pointer.direction_to(b)
		var gap: float = g.bearing_radius()+4
		if pointer.distance_to(b)>radius(g)+3+gap:
			h.fit_arrow(PackedVector2Array([pointer+dir*(radius(g)+3),b-dir*gap]),true)
	h.panel(229,675,822,83,h.INK,h.EDGE,16)
	h.label(229,708,"Brassworks ready   •   Keep the roof gear to use Burst",17,h.WHITE,true,822)
	h.label(229,738,"Keep   %d brass   •   %s"%[s.FIRST_PRESS,h.duration_text(bids.x)],17,h.WHITE,false,274)
	h.label(503,738,"Keep + one Burst   •   "+h.duration_text(with_burst),17,h.GOLD,false,274)
	h.label(777,738,"Move   %d brass   •   %s"%[price,h.duration_text(bids.y)],17,tint,false,274)
