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
