extends RefCounted
## A pin catches the actual Starwatch minute hand. Unplayed pins never
## advance in the background, even when offline production is enabled.
const LIFTS := [[0,3],[1,2],[2,3],[3,4],[4,2],[4,4]]
const HOURS := [[2,5,8,11],[10,1,4,7],[4,8,10,1],[7,9,12,4],[11,3,6,9],[12,3,7,10]]
const NOTES := [[0,4,7,12],[12,7,9,4],[2,5,9,7],[7,4,2,0],[4,7,11,9],[7,9,11,12]]
var open := false
var tune := 0
var armed := false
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
	armed = false
	dragging = false
	depth = 0

func pin(game, note: int, fraction: float) -> Vector2:
	var a: float = HOURS[tune][note]*TAU/12
	var r := lerpf(1.1,0.78,fraction)
	return game.screen_point(game.island.clocks[0].dial.to_global(Vector3(r*sin(a),0.25,-r*cos(a))))

func tick(game):
	if not armed: return
	var s = game.state
	var clock = game.island.clocks[0]
	var angle: float = PI-clock.minute.rotation.y
	var travel: float = (s.shafts[1]-previous)*-clock.train.speeds[clock.drivers[0]]
	previous = s.shafts[1]
	var note: int = s.chimes[tune]
	var past := fposmod(angle-HOURS[tune][note]*TAU/12,TAU)
	if travel<=0 or past>travel+0.045: return
	s.chimes[tune] += 1
	select(tune)
	game.save()
	strike(game,note)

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
	if game.state.chimes[tune]==4 and replay and replay.is_running(): sounding = note
	if voices.size()<3:
		var player := AudioStreamPlayer.new()
		player.stream = game.BELL
		player.volume_db = -9
		game.add_child(player)
		voices.append(player)
	voices[voice].pitch_scale = pow(2.0,NOTES[tune][note]/12.0)
	voices[voice].play()
	voice = (voice+1)%3

func leave(game):
	open = false
	select(0)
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
	var n: int = s.chimes[tune]
	if dragging and (event is InputEventMouseMotion or event is InputEventMouseButton):
		var a := pin(game,n,0)
		var v := pin(game,n,1)-a
		depth = clampf((event.position-a).dot(v)/v.length_squared(),0,1)
	if not event is InputEventMouseButton or event.button_index!=MOUSE_BUTTON_LEFT: return
	var hit = game.hud.target(event.position)
	if event.pressed:
		pressed = hit
		if hit==null and not armed and n<4 and (not game.flight or not game.flight.is_running()):
			dragging = event.position.distance_to(pin(game,n,0))<34
	elif dragging:
		dragging = false
		armed = depth>=0.65 and event.position.distance_to(pin(game,n,1))<58
		depth = float(armed)
		previous = s.shafts[1]
	elif pressed==hit:
		if hit=="back": leave(game)
		elif hit is String:
			select(hit.to_int())
			if s.chimes[tune]==4: listen(game)

func overlay(h):
	var game = h.game
	var s = game.state
	var n: int = s.chimes[tune]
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
				if i==tune and j==sounding: tint = h.GOLD
				h.draw_line(pos+Vector2(5,0),pos+Vector2(5,-14),tint,2,true)
				h.draw_circle(pos,6,tint,true,-1,true)
		else: h.label(1062,y+37,"Lift required",15,h.FAINT)
	h.label(848,617,"Each tune adds 0.1 on rewind",18,h.GOLD)
	h.label(848,649,"Production   ×%.1f   →   ×%.1f" % [s.permanent(),s.permanent()+s.rewind_gain()],17,h.MINT)
	h.panel(838,680,370,52,h.PANEL,h.EDGE,12,"back")
	h.label(838,713,"Return to city    [B]",18,h.WHITE,false,370)
	var hint := "Tune complete   •   Tap a finished row to listen"
	if s.chimes.count(4)==6: hint = "Six tunes complete   •   Tap any row to listen"
	if s.muted: hint = "Tune complete   •   Press M to hear the music"
	if n<4:
		var hour: int = HOURS[tune][n]
		hint = "Pull the gold pin inward at %d o’clock" % hour
		if armed: hint = "Pin set   •   Waiting for the long hand at %d" % hour
		if armed and s.speed<0.001: hint = "Drive stalled   •   Check the lift load in the city"
		if not game.flight or not game.flight.is_running():
			var p := pin(game,n,depth)
			var end := pin(game,n,1)
			if not armed:
				h.draw_line(p,end,h.INK,10,true)
				h.draw_line(p,end,h.GOLD,4,true)
				h.draw_circle(end,12,h.INK,true,-1,true)
				h.draw_circle(end,9,h.GOLD,false,2,true)
			h.draw_circle(p,23,h.INK,true,-1,true)
			h.draw_circle(p,19,h.MINT if armed else h.GOLD,true,-1,true)
			h.label(p.x-20,p.y+7,str(hour),18,h.INK,false,40)
	for j in n:
		h.draw_circle(pin(game,j,1),10,h.INK,true,-1,true)
		h.draw_circle(pin(game,j,1),7,h.GOLD if j==sounding else h.MINT,true,-1,true)
	h.panel(103,706,656,72,h.INK,h.EDGE,16)
	h.label(103,736,hint,20,h.GOLD,false,656)
	var clock = game.island.clocks[0]
	var rpm: float = -s.lift_rpm(5)*clock.train.speeds[clock.drivers[0]] if s.couplings[1] else 0.0
	h.label(103,762,"Long hand   %.1f rpm      [X]  %s      [Space]  Wind      [M]  Sound %s" % [rpm,"Speed" if s.drive else "Torque","off" if s.muted else "on"],15,h.FAINT,false,656)
	Input.set_default_cursor_shape(Input.CURSOR_DRAG if dragging else (Input.CURSOR_POINTING_HAND if h.target(h.mouse)!=null else Input.CURSOR_ARROW))
