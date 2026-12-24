extends RefCounted
## Compare coasting in Reduction with one temporary overdrive stroke.
## Both copies carry the actual brass, seat phase and queued beacon.
const N = preload("res://north.gd")
var key := []
var until := 0
var steady := Vector3.INF
var timed := Vector3.INF

func route(s, armed: bool) -> Vector3:
	var trial = s.simulation_copy()
	var i: int = trial.north_site
	var next: int = trial.latched_slot
	trial.tower_cam = false
	trial.couplings[4] = 1
	if armed: trial.set_tower_cam()
	var tower: float = trial.north_elapsed()
	if not is_finite(tower): return Vector3.INF
	var cash: float = trial.brass
	# WATCH_NORTH stops before the latch. A weighted order cannot
	# fire if the faster tower no longer earns enough to pay for it.
	if not trial.start_latched(i,next if next else 1): return Vector3(tower,INF,cash)
	return Vector3(tower,tower+trial.north_elapsed(),cash)

func refresh(s):
	var i: int = s.north_site
	var state := [s.get_instance_id(),i,s.tower_cam,N.engaged(s,i),s.latched_slot,s.queued_winds,s.reserve>0,s.primed]
	if state==key and Time.get_ticks_msec()<until: return
	key = state
	until = Time.get_ticks_msec()+250
	steady = route(s,false)
	timed = route(s,true)

func visible(game) -> bool:
	var s = game.state
	var hand = game.north.assist
	if not hand.available(game) or hand.at_hub or hand.rescue_site>=0: return false
	return s.tower_cam or s.can_set_tower_cam()

func can_apply(s, result: Vector3) -> bool:
	return is_finite(result.x) and (not s.latched_slot or is_finite(result.y))

func target(game) -> bool:
	var map = game.north
	return map.assist.held and map.assist.RESCUE.has_point(map.pointer) and map.start.distance_to(map.pointer)>50

func drop(game) -> bool:
	var s = game.state
	if not target(game) or not s.can_set_tower_cam() or not visible(game): return false
	if not can_apply(s,route(s,true)): return false
	game.north.assist.release()
	s.set_tower_cam()
	game.play_sound(game.LATCH)
	game.save()
	return true

func draw(h):
	var game = h.game
	var map = game.north
	var s = game.state
	var i: int = s.north_site
	refresh(s)
	var box: Rect2 = map.assist.RESCUE
	var armed: bool = s.tower_cam
	var shifted := N.engaged(s,i)
	show_trip(h,i,shifted,armed)
	var active := not armed and target(game)
	var valid := can_apply(s,timed)
	var color: Color = h.GOLD if active or armed else h.MINT
	var name := "%s   •   Tower %d%%"%[N.NAMES[i],int(100*N.fraction(s,i))]
	h.label(314,721,name,17,h.WHITE,true,290)
	var first: String = "Tower   "+h.duration_text(steady.x)+" → "+h.duration_text(timed.x)
	var second: String = "Brass   "+h.amount(steady.z)+" → "+h.amount(timed.z)
	if armed:
		first = "Tower in "+h.duration_text(timed.x)
		second = "Seats with "+h.amount(timed.z)+" brass"
	h.label(314,741,first,15,h.WHITE,false,290)
	h.label(314,760,second,15,h.FAINT,false,290)
	var title := "Overdrive now" if shifted else "Overdrive at 55%"
	if armed: title = "Overdrive until seated   •   1 cancels" if shifted else "Overdrive at 55%   •   1 cancels"
	else: title = ("Release for " if active else "Drag gear here for ")+title
	var help := "Queued beacon" if s.latched_slot else "If beacon next"
	if not valid:
		title = "Keep Reduction"
		help = "Earlier finish would block the queue"
		color = h.GOLD
	elif not is_finite(timed.y):
		help += "   •   Shift at pickup"
	elif armed or not is_finite(steady.y):
		help += "   •   Lit in "+h.duration_text(timed.y)
	else:
		help += "   "+h.duration_text(steady.y)+" → "+h.duration_text(timed.y)
	h.panel(box.position.x,box.position.y,box.size.x,box.size.y,h.PANEL if active else h.INK,color,14)
	h.cog(Vector2(636,734),16,color,0.,14)
	h.label(660,729,title,17,color,true,354)
	h.label(660,751,help,16,h.GOLD if timed.y>steady.y and not armed else h.WHITE,false,354)

# The bridge shoes make a return stroke under tower load. Mark the
# actual heads and stops without drawing across a tooth or hand grip.
func show_trip(h,i: int,shifted: bool,armed: bool):
	var game = h.game
	var map = game.north
	var rail: Node3D = map.sites[i].rail
	var z: float = map.sites[i].slider.position.z
	var stop: float = map.SLIDER_END if shifted else map.SLIDER_START
	var tint: Color = h.GOLD if armed else h.MINT
	for side in [-1.,1.]:
		var x: float = side*map.SLIDER_AXIS
		var p: Vector2 = game.screen_point(rail.to_global(Vector3(x,.145,z)))
		var q: Vector2 = game.screen_point(rail.to_global(Vector3(x,.145,stop)))
		if p.distance_to(q)>35:
			var dir := p.direction_to(q)
			var a := p+dir*13
			var b := q-dir*8
			h.draw_line(a,b,h.INK,4,true)
			h.draw_dashed_line(a,b,tint,1.6,6,true,true)
			for sign_y in [-1.,1.]:
				h.draw_line(q,q-dir*10+dir.orthogonal()*sign_y*5,tint,2.4,true)
		h.draw_arc(p,10,0,TAU,36,h.INK,5,true)
		h.draw_arc(p,10,0,TAU,36,tint,2,true)
