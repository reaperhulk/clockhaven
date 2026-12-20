extends RefCounted
## Seated pins follow the Starwatch shaft in every live view. Only
## strikes are saved, so offline production cannot play a tune.
const LIFTS := [[0,3],[1,2],[2,3],[3,4],[4,2],[4,4]]
const HOURS := [[2,5,8,11],[10,1,4,7],[4,8,10,1],[7,9,12,4],[11,3,6,9],[12,3,7,10]]
const NOTES := [[0,4,7,12],[12,7,9,4],[2,5,9,7],[7,4,2,0],[4,7,11,9],[7,9,11,12]]
var open := false
var tune := 0
var queued := 0
var last_strike := 0.
var armed: bool:
	get: return queued>0
var to_strike := 0.0
var dragging := false
var depth := 0.0
var pressed = null
var previous := 0.0
var voices: Array[AudioStreamPlayer] = []
var voice := 0
var replay: Tween
var sounding := -1

func ready(s,i: int) -> bool:
	return s.projects[LIFTS[i][0]]>=LIFTS[i][1]

func enter(game):
	if not game.state.levels[3] or open: return
	game.remember_view()
	game.stop_flight()
	game.abort_drag()
	game.region = 0
	game.inspecting = false
	game.ledger = false
	open = true
	pressed = null
	if not armed and last_strike<=0:
		select(0)
		for i in LIFTS.size():
			if ready(game.state,i) and game.state.chimes[i]<4:
				select(i)
				break
	var dial = game.island.clocks[0].dial
	game.flight = game.create_tween()
	game.flight.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	game.visit_district(dial.global_position+Vector3.RIGHT*0.8,3.2,0.02,0)
	game.flight.tween_callback(game.update_camera)

func select(i: int):
	if replay and replay.is_valid(): replay.kill()
	replay = null
	sounding = -1
	tune = i
	queued = 0
	last_strike = 0
	dragging = false
	depth = 0

func pin(game, note: int, fraction: float) -> Vector2:
	var a: float = HOURS[tune][note]*TAU/12
	var r := lerpf(1.1,0.78,fraction)
	return game.screen_point(game.island.clocks[0].dial.to_global(Vector3(r*sin(a),0.25,-r*cos(a))))

func seat(game,note: int):
	if not armed:
		previous = game.state.shafts[1]
		var angle: float = PI-game.island.clocks[0].minute.rotation.y
		to_strike = fposmod(HOURS[tune][note]*TAU/12-angle,TAU)
	queued += 1

func tick(game,delta := 0.):
	last_strike = maxf(0,last_strike-delta)
	if not armed: return
	var s = game.state
	var clock = game.island.clocks[0]
	var travel: float = (s.shafts[1]-previous)*-clock.train.speeds[clock.drivers[0]]
	previous = s.shafts[1]
	if travel<=0: return
	# Count forward from the first pin. A slow frame can cross several
	# sockets, including midnight. A strike during a drag leaves its
	# target unchanged because played + queued stays constant.
	to_strike -= travel
	var played := false
	while armed and to_strike<=0:
		var note: int = s.chimes[tune]
		s.chimes[tune] += 1
		queued -= 1
		if armed:
			to_strike += posmod(HOURS[tune][note+1]-HOURS[tune][note],12)*TAU/12
		strike(game,note)
		played = true
	if played:
		last_strike = 3.
		game.save()

# Preview a finished score at listening tempo. This has no connection
# to the train and cannot award progress.
func listen(game):
	if game.state.muted: return
	replay = game.create_tween()
	for j in 4:
		replay.tween_callback(strike.bind(game,j))
		replay.tween_interval(0.42)
	replay.tween_callback(func(): sounding = -1)

func strike(game,note: int):
	if game.state.muted: return
	game.chamber.feature()
	if game.state.chimes[tune]==4 and replay and replay.is_running(): sounding = note
	if voices.size()<3:
		var player := AudioStreamPlayer.new()
		player.bus = game.effects_bus
		player.stream = game.BELL
		player.volume_db = -9
		game.add_child(player)
		voices.append(player)
	voices[voice].pitch_scale = pow(2.0,NOTES[tune][note]/12.0)
	voices[voice].play()
	voice = (voice+1)%3

func leave(game):
	open = false
	# Discard an unfinished gesture without lifting any seated pins.
	dragging = false
	depth = 0
	pressed = null
	if replay: select(0)
	game.resume_view()

func input(game,event):
	var s = game.state
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE, KEY_B: leave(game)
			KEY_SPACE: game.act("wind")
			KEY_X: game.act("shift")
			KEY_M:
				if not event.ctrl_pressed and not event.meta_pressed:
					game.act("mute")
		return
	var n: int = s.chimes[tune]+queued
	if dragging and (event is InputEventMouseMotion or event is InputEventMouseButton):
		var a := pin(game,n,0)
		var v := pin(game,n,1)-a
		depth = clampf((event.position-a).dot(v)/v.length_squared(),0,1)
	if not event is InputEventMouseButton or event.button_index!=MOUSE_BUTTON_LEFT: return
	var hit = game.hud.target(event.position)
	if event.pressed:
		pressed = hit
		if hit==null and n<4 and (not game.flight or not game.flight.is_running()):
			dragging = event.position.distance_to(pin(game,n,0))<34
	elif dragging:
		dragging = false
		if depth>=0.65 and event.position.distance_to(pin(game,n,1))<58:
			seat(game,n)
		depth = 0
	elif pressed==hit:
		if hit=="back": leave(game)
		elif hit is String:
			if hit.to_int()==tune and s.chimes[tune]<4: return
			select(hit.to_int())
			if s.chimes[tune]==4: listen(game)

# Project the remaining sweep through the same camera as the dial.
func sweep(h, note: int):
	var game = h.game
	var dial = game.island.clocks[0].dial
	var end: float = HOURS[tune][note]*TAU/12
	var steps := maxi(1,ceili(to_strike*24))
	var points := PackedVector2Array()
	for i in steps+1:
		var a := end-to_strike*(1.-float(i)/steps)
		points.append(game.screen_point(dial.to_global(Vector3(.92*sin(a),.25,-.92*cos(a)))))
	h.draw_polyline(points,h.INK,6,true)
	h.draw_polyline(points,h.MINT,3,true)
	h.draw_circle(points[0],5,h.MINT,true,-1,true)
	h.draw_circle(pin(game,note,1),22,h.MINT,false,3,true)

func city_score(h):
	var s = h.game.state
	var played: int = s.chimes[tune]
	var name: String = s.PROJECTS[LIFTS[tune][0]][LIFTS[tune][1]-1]
	h.label(91,83,"+0.1 on rewind" if played==4 else name+"  [B]",15,h.MINT if played==4 else h.GOLD)
	for j in 4:
		var p := Vector2(246+18*j,77)
		var color = h.MINT if j<played else (h.WHITE if j<played+queued else h.FAINT)
		if j==played and armed:
			h.draw_arc(p,8,-PI/2,-PI/2+maxf(.001,to_strike),32,h.MINT,2,true)
		if j<played+queued: h.draw_circle(p,4,color,true,-1,true)
		else: h.draw_circle(p,4,color,false,1.5,true)

func overlay(h):
	var game = h.game
	var s = game.state
	var played: int = s.chimes[tune]
	var n := played+queued
	h.panel(814,44,418,712,h.INK,h.EDGE,24)
	h.label(850,99,"Great Bell",32,h.WHITE,true)
	h.label(850,129,"C A R I L L O N     /     %d  of  6" % s.chimes.count(4),16,h.GOLD)
	for i in LIFTS.size():
		var y := 157+i*72
		var live := ready(s,i)
		var color = h.WHITE if live else h.FAINT
		h.panel(836,y,374,62,h.PANEL if live else h.INK,h.GOLD if i==tune else h.EDGE,12,str(i) if live else null)
		h.label(855,y+38,s.PROJECTS[LIFTS[i][0]][LIFTS[i][1]-1],18,color)
		if live:
			for j in 3:
				h.draw_line(Vector2(1044,y+22+j*10),Vector2(1190,y+22+j*10),h.EDGE,1)
			for j in 4:
				var pos := Vector2(1062+j*36,y+43-NOTES[i][j]*1.7)
				var tint = h.MINT if j<s.chimes[i] else (h.GOLD if i==tune and n==j else h.FAINT)
				if i==tune and j>=played and j<n: tint = h.WHITE
				if i==tune and j==sounding: tint = h.GOLD
				h.draw_line(pos+Vector2(5,0),pos+Vector2(5,-14),tint,2,true)
				h.draw_circle(pos,6,tint,true,-1,true)
		else: h.label(1062,y+37,"Lift required",15,h.FAINT)
	h.label(848,617,"Each tune adds 0.1 on rewind",18,h.GOLD)
	h.label(848,649,"Production   ×%.1f   →   ×%.1f" % [s.permanent(),s.permanent()+s.rewind_gain()],17,h.MINT)
	h.panel(838,680,370,52,h.PANEL,h.EDGE,12,"back")
	h.label(838,713,"Keep playing in city    [B]" if armed else "Return to city    [B]",18,h.WHITE,false,370)
	var hint := "Tune complete   •   Tap a finished row to listen"
	if s.chimes.count(4)==6: hint = "Six tunes complete   •   Tap any row to listen"
	if s.muted: hint = "Tune complete   •   Press M to hear the music"
	var settled: bool = not game.flight or not game.flight.is_running()
	if armed:
		if settled: sweep(h,played)
		hint = "All pins set   •   Next strike at %d o’clock" % HOURS[tune][played]
	if n<4:
		var hour: int = HOURS[tune][n]
		hint = "Pull the gold pin inward at %d o’clock" % hour
		if armed: hint = "Next strike at %d   •   Set pin %d ahead of time" % [HOURS[tune][played],hour]
		if settled:
			var p := pin(game,n,depth)
			var end := pin(game,n,1)
			h.draw_line(p,end,h.INK,10,true)
			h.draw_line(p,end,h.GOLD,4,true)
			h.draw_circle(end,12,h.INK,true,-1,true)
			h.draw_circle(end,9,h.GOLD,false,2,true)
			h.draw_circle(p,23,h.INK,true,-1,true)
			h.draw_circle(p,19,h.GOLD,true,-1,true)
			h.label(p.x-20,p.y+7,str(hour),18,h.INK,false,40)
	if armed and (not s.couplings[1] or s.speed<0.001):
		hint = "Hand stopped   •   Check the drive in the city"
	if settled:
		for j in range(played,n):
			var p := pin(game,j,1)
			h.draw_circle(p,19,h.INK,true,-1,true)
			h.draw_circle(p,16,h.WHITE,true,-1,true)
			h.label(p.x-20,p.y+6,str(HOURS[tune][j]),16,h.INK,false,40)
	for j in played:
		h.draw_circle(pin(game,j,1),10,h.INK,true,-1,true)
		h.draw_circle(pin(game,j,1),7,h.GOLD if j==sounding else h.MINT,true,-1,true)
	h.panel(103,706,656,72,h.INK,h.EDGE,16)
	h.label(103,736,hint,20,h.GOLD,false,656)
	var clock = game.island.clocks[0]
	var rpm: float = -s.lift_rpm(5)*clock.train.speeds[clock.drivers[0]] if s.couplings[1] else 0.0
	h.label(103,762,"Long hand   %.1f rpm      [X]  %s      [Space]  Wind      [M]  Sound %s" % [rpm,"Speed" if s.drive else "Torque","off" if s.muted else "on"],15,h.FAINT,false,656)
	Input.set_default_cursor_shape(Input.CURSOR_DRAG if dragging else (Input.CURSOR_POINTING_HAND if h.target(h.mouse)!=null else Input.CURSOR_ARROW))
