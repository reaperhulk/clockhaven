extends RefCounted
## Drag from the crank to a cylinder, then release near full compression.
## The yoke drives both the physical valve height and the release window.
const N = preload("res://north.gd")
const OPEN := .78
const MIN_TRAVEL := .16
const GRIP := 28.
var down := false
var origin := 0.
var message := ""
var timer := 0.

func active(game) -> bool:
	var map = game.north
	return map.browsing and map.detail and not map.following and not game.controls_open \
		and map.selected in N.PRESSES and game.state.north[map.selected]==3 \
		and not (game.flight and game.flight.is_running())

func reset():
	cancel()
	timer = 0.

func cancel():
	down = false

func tick(game, delta: float):
	timer = maxf(0.,timer-delta)
	if down and not active(game): reset()

func pin(game, work) -> Vector2:
	return game.screen_point(work.pin.to_global(Vector3.UP*.94))

func hit(game, p: Vector2) -> bool:
	if not active(game) or not game.state.couplings[4]: return false
	var i: int = game.north.selected
	return N.primed(game.state,i)<N.valves(i) and pin(game,game.north.sites[i].works).distance_to(p)<=GRIP

func press(game, p: Vector2) -> bool:
	if not hit(game,p): return false
	down = true
	timer = 0.
	origin = game.north.sites[game.north.selected].works.rotor_angle
	return true

func target(game, p: Vector2) -> int:
	var i: int = game.north.selected
	var work = game.north.sites[i].works
	for j in N.valves(i):
		if game.state.primed&N.valve_bit(i,j): continue
		if game.screen_point(work.valve_tip(j)).distance_to(p)<=GRIP: return j
	return -1

func ready(game, j: int) -> bool:
	var work = game.north.sites[game.north.selected].works
	return game.state.couplings[4]!=0 and game.state.speed>0 and absf(work.rotor_angle-origin)>=MIN_TRAVEL \
		and work.compression(j/work.heads)>=OPEN

# Compression is a cosine around the outward end of the slide.
# Predict the leading edge in the actual direction of this press.
func remaining(work, bank: int, i: int) -> float:
	var center := 0. if work.radial else signf(work.banks[bank].position.x)*PI/2
	var half := acos(2.*OPEN-1.)
	var lead := maxf(0.,MIN_TRAVEL-absf(work.rotor_angle-origin))
	var angle_left := fposmod((work.rotor_angle-center)*N.direction_at(i)-lead+PI,TAU)-PI
	if absf(angle_left)<=half: return lead
	return lead+fposmod(angle_left-half,TAU)

func release(game, p: Vector2):
	if not down: return
	down = false
	if not active(game): return
	var j := target(game,p)
	timer = 1.4
	if j<0:
		message = "Drag the crank pin to an unprimed valve"
	elif not ready(game,j):
		message = "Missed compression   •   Hold over the valve until the ring turns teal"
	else:
		game.state.primed |= N.valve_bit(game.north.selected,j)
		message = "Valve primed   •   +%.2f N·m at the motor until rewind"%N.VALVE_TORQUE
		game.play_sound(game.LATCH,-4.)
		game.save()

func footer(h, links := false):
	var game = h.game
	var s = game.state
	var i: int = game.north.selected
	var count := N.primed(s,i)
	var title := "%s   •   %d / %d valves   •   %.2f N·m at motor"%[N.NAMES[i],count,N.valves(i),s.stall_torque()]
	var speed: float = s.speed*s.ratio(s.drive)*s.gearing(s.couplings[4])*N.tool_ratio(i)*60/TAU
	var line := "32 → %d teeth   •   %.1f cycles/min"%[N.PLAN[i][1],speed]
	if count:
		line += "   •   Valves +%.2f N·m at motor"%[count*N.VALVE_TORQUE]
		if s.couplings[4]: line += " → +%.2f N·m at hub"%(count*N.valve_gain(s))
	elif s.couplings[4]: line += "   •   +%.3f N·m at hub per valve"%N.valve_gain(s)
	var tip := "Drag the gold crank pin to a valve   •   +%.2f N·m at motor"%N.VALVE_TORQUE
	if links: tip = "All valves primed   •   Drag the crank pin to a district to lay a bridge"
	elif count==N.valves(i): tip = "All valves primed   •   Torque boost lasts until rewind"
	elif not s.couplings[4]: tip = "Press 1 to connect the drive"
	elif timer>0: tip = message
	elif down:
		var j := target(game,game.north.pointer)
		tip = "Hold over a valve   •   Release when its ring turns teal"
		if j>=0:
			var work = game.north.sites[i].works
			tip = "Hold here until the ring turns teal"
			if ready(game,j): tip = "Release now   •   Compression stroke"
			elif speed>0:
				var wait := remaining(work,j/work.heads,i)*60/TAU/speed
				tip = "Hold here   •   Release on teal in ~%.1f s"%maxf(.1,wait)
	h.label(321,724,title,19,h.GOLD,true,710)
	h.label(321,747,tip,16,h.MINT,false,710)
	h.label(321,770,line,15,h.FAINT,false,710)

func draw(h):
	var game = h.game
	var map = game.north
	var i: int = map.selected
	var work = map.sites[i].works
	var crank := pin(game,work)
	var focus := target(game,map.pointer) if down else -1
	if down:
		var end: Vector2 = game.screen_point(work.valve_tip(focus)) if focus>=0 else map.pointer
		h.draw_line(crank,end,h.INK,7,true)
		h.draw_line(crank,end,h.GOLD,3,true)
	if N.primed(game.state,i)<N.valves(i):
		h.draw_circle(crank,22,h.INK,false,7,true)
		h.draw_circle(crank,22,h.GOLD,false,3,true)
	for j in N.valves(i):
		var p: Vector2 = game.screen_point(work.valve_tip(j))
		if game.state.primed&N.valve_bit(i,j):
			h.draw_circle(p,11,h.INK,true,-1,true)
			h.draw_polyline(PackedVector2Array([p+Vector2(-6,0),p+Vector2(-2,5),p+Vector2(6,-5)]),h.MINT,3,true)
			continue
		var r := 27. if j==focus else 23.
		var load: float = work.compression(j/work.heads)
		var live := ready(game,j) if down else load>=OPEN
		h.draw_circle(p,r,h.INK,false,8,true)
		h.draw_arc(p,r,-PI/2,-PI/2+TAU*(1. if live else load),36,h.MINT if live else h.GOLD,4,true)
