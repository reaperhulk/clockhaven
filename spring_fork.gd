extends RefCounted
## The pull turns the two sample gear trains. Only a release over a
## complete pair engages the spring and starts the physical ratchet.
var held := false
var start := Vector2.ZERO
var pointer := Vector2.ZERO
var axis := 0.
var target := []
var times := Vector2.INF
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
				if not box(burst).has_point(event.position): continue
				if g.state.spring_pull(burst):
					panel.stamp.clear()
					panel.investment_key.clear()
					g.hud.workshop_age = INF
					g.hud.quote_age = INF
					g.play_sound(g.SHIFT if burst else g.LATCH)
					g.save()
	return true

func quote(s,id: int,burst = null) -> float:
	var trial = s.simulation_copy()
	if burst!=null: trial.spring_pull(burst)
	if id==-2: return trial.north_elapsed() if trial.couplings[4] else INF
	if id<4: return trial.workshop_elapsed(id).y
	return trial.lift_path(trial,id).finish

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
	var title := "Spring gearbox"
	if valid and id!=-1:
		title += "   •   "+(s.North.NAMES[target[1]] if id==-2 else s.job_name(id))
		var phase: int = s.phase_index(id) if id>=4 and s.changing_load(id) else -1
		if phase>=0: title += "   •   "+s.LIFTS[id-4][target[1]][4+phase]
		if phase!=stage or Time.get_ticks_msec()>=refresh:
			stage = phase
			unassisted = quote(s,id)
			times = Vector2(quote(s,id,false),quote(s,id,true))
			refresh = Time.get_ticks_msec()+200
	h.panel(axis-304,72,608,244,h.INK,h.EDGE,16)
	h.label(axis-294,100,title,19,h.WHITE,true,588)
	var tip := "Release over a pair to wind   •   Pull away to cancel"
	if not valid: tip = "Order changed   •   Release to cancel"
	elif id!=-1: tip = "Without winding   %s   •   Pull away to cancel"%(h.duration_text(unassisted) if is_finite(unassisted) else "Stall")
	for i in 2:
		var burst := i==1
		var b := box(burst)
		var over := valid and b.has_point(pointer)
		var color: Color = h.GOLD if over else h.EDGE
		h.panel(b.position.x,b.position.y,b.size.x,b.size.y,h.PANEL,color,12)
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
		h.label(x+141,182,"%d : %d"%[pair.x,pair.y],16,h.FAINT,false,130)
		var charge: float = minf(s.CAPACITY,s.reserve+(s.wind_slots()+s.queued_winds)*s.winding_charge())
		var turns: float = charge*s.CHARGE_ANGLE/(s.spring_ratio(burst)*TAU)
		var span := "1 turn" if is_equal_approx(turns,1.) else "3 turns" if is_equal_approx(turns,3.) else "%.2f turns"%turns
		h.label(x+141,208,span,18,h.WHITE,true,130)
		if valid and id!=-1:
			var result: String = "Stall" if not is_finite(times[i]) else h.duration_text(times[i])+" finish"
			h.label(x+128,241,result,16,h.MINT if times[i]<times[1-i] else h.WHITE,false,151)
		else:
			h.label(x+128,241,"Heavy load" if burst else "Sustained lift",15,h.MINT,false,151)
		if over:
			if burst: tip = "Release to burst   •   Refill after discharge"
			else: tip = "Release to wind   •   Top up at any time" if s.wind_slots() else "Keep the long pull"
			if id!=-1:
				var base: String = h.duration_text(unassisted) if is_finite(unassisted) else "Stall"
				var gain := "Stalled"
				if is_finite(times[i]):
					if not is_finite(unassisted): gain = "Restarts the drive"
					elif absf(unassisted-times[i])<.05: gain = "Same finish"
					elif unassisted>times[i]: gain = "Saves "+str(h.duration_text(unassisted-times[i]))
					else: gain = "Adds "+str(h.duration_text(times[i]-unassisted))
				tip = "Without winding   %s   •   %s   •   %s"%[base,name,gain]
	h.label(axis-294,298,tip,16,h.GOLD,false,588)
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

func pickup(g,p: Vector2) -> bool:
	if not offer(g) or p.distance_to(source(g))>radius(g): return false
	if g.on_band(p) or g.on_socket(p) or g.on_knob(p): return false
	for rect in g.hud.hits.values():
		if rect.has_point(p): return false
	var cap = g.island.roof_coupling
	if not cap.is_visible_in_tree(): return false
	var hit := preload("res://orbit_pick.gd").new().pick(g.island,g.camera,source(g))
	if not hit.is_finite() or cap.to_local(hit).length()>.32: return false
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

func guide_spare(h):
	var g = h.game
	if not offer(g) or g.dragging or g.winding: return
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
