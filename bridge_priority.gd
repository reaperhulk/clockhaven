extends RefCounted
## Keep the player on the two physical bridge heads. Only a deliberate
## drop on the far hub gives that district the shaft.
var stamp := []
var until := 0
var routes := {}
var reduced := {}
var wound := {}
var shifted := {}

func refresh(s):
	var key := [s.get_instance_id(),s.wind_slots(),s.drive,s.couplings[2],s.couplings[3],s.projects[2],s.projects[3],
		s.phase_index(6),s.phase_index(7),s.cam_slot(3),s.cam_slot(4),s.queued_winds,
		s.spring_burst,s.reserve>0,s.twin_press,s.bearing_site,s.motor_torque(),s.gravity(),s.bridge_gears.duplicate()]
	if key==stamp and Time.get_ticks_msec()<until: return
	stamp = key
	until = Time.get_ticks_msec()+250
	for id in [0,3,4]: routes[id] = s.bridge_finish(id)
	reduced.clear()
	for id in [3,4]:
		if s.couplings[id-1]!=2: continue
		var trial = s.simulation_copy()
		trial.fit(id,1)
		reduced[id] = trial.bridge_finish()
	wound = s.bridge_finish(0,true)
	shifted = s.bridge_finish(0,false,true) if s.drive else routes[0]

# Compare both completions, even when the spring gives a stalled drive
# a short head start. Keep a parallel route on close calls for its gear.
func best_reduction() -> int:
	var best := 0
	for site in reduced:
		if not best or reduced[site].finish<reduced[best].finish: best = site
	return best

func reward(path: Dictionary) -> String:
	if not path.gears: return "No gear"
	return "+%d gear"%path.gears+("s" if path.gears>1 else "")

func result(h,path: Dictionary) -> String:
	if not is_finite(path.finish): return "Stalls before both finish"
	return h.duration_text(path.finish)+" · "+reward(path)+" · "+h.amount(floorf(path.balance))+" brass"

func hub(g,site: int) -> Vector2:
	var line = g.island.districts.lines[site]
	return g.screen_point(line.origin+Vector3.UP*line.GRIP_Y)

func aimed(g,p: Vector2) -> bool:
	if not g.priority_drag or not g.state.shared_drive() or p.distance_to(g.start)<12: return false
	var id: int = g.connected_drag
	if not Rect2(0,108,1280,532).has_point(p): return false
	if g.hud.bridge_part(p,id)>=0: return false
	return g.hud.bridge_part(p,7-id)==0

func duration(h,t: float) -> String:
	return h.duration_text(t) if is_finite(t) else "Stall"

func draw(h):
	var g = h.game
	var s = g.state
	refresh(s)
	var first: int = 7-g.connected_drag
	var active := aimed(g,g.pointer)
	var plan: Dictionary = routes[first]
	var possible := is_finite(plan.finish)
	var tint: Color = h.CORAL if not possible else h.GOLD if active else h.MINT
	var name: String = s.REGIONS[first]
	var second: String = s.REGIONS[7-first]
	var title := "Drop on "+name+" to power it first"
	var tip: String = "Pause "+second+" until "+s.job_name(first+3)+" finishes   •   Esc cancels"
	if not Rect2(30,130,1220,487).has_point(hub(g,first)):
		title = "Zoom out to see both hubs"
		tip = "Release to cancel   •   More torque also lets you choose a lift"
	if active and possible:
		title = "Release for "+name+" first"
		tip = second+" resumes in "+duration(h,plan.first)+"   •   No brass charged"
	if not possible:
		title = "This handoff would stall   •   Release to cancel"
		tip = "Press X for Torque and compare again" if s.drive else "Try Reduction on the heavy drum"
	h.panel(248,16,784,84,h.INK,tint,15)
	h.label(248,49,title,23,tint,true,784)
	h.label(248,80,tip,17,h.WHITE,false,784)
	var a := hub(g,7-first)
	var b := hub(g,first)
	var radius: float = 576./g.zoom+8
	var dir := a.direction_to(b)
	h.shared_hub(g.island.districts.lines[7-first],h.MINT)
	h.shared_hub(g.island.districts.lines[first],tint)
	if a.distance_to(b)>2*radius+48:
		h.fit_arrow(PackedVector2Array([a+dir*radius,b-dir*radius]),false)
	if not active: h.ring(g.pointer,13,tint)
	h.panel(151,652,978,130,h.INK,h.EDGE,16)
	for i in 2:
		var path: Dictionary = routes[first if i else 0]
		var x := 151+489*i
		var color: Color = tint if i else h.WHITE
		h.label(x,685,name+" first" if i else "Together",22,color,true,489)
		var time := "Both done in "+duration(h,path.finish) if is_finite(path.finish) else "Stalls before both finish"
		h.label(x,717,time,19,color,false,489)
		var reward := "No new gears" if not path.gears else "+%d bridge gear"%path.gears
		if path.gears>1: reward += "s"
		var result: String = h.balance(path.balance)+" brass left   •   "+reward if is_finite(path.finish) else "Change gearing to finish"
		h.label(x,750,result,17,h.WHITE,false,489)
	h.draw_line(Vector2(640,671),Vector2(640,763),h.EDGE,2)
