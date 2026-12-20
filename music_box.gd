extends RefCounted
## Arrange the four voices of a single shaft-driven musical clock.
const R = preload("res://rounds.gd")
const N = preload("res://north.gd")
# Reuse the Bell's tuned partials, shifted up to keep the dense runs clear.
const CHORDS = [
	[12,16,19,24], [9,12,16,21], [7,14,19,23], [12,17,21,24],
	[9,14,17,21], [11,14,19,23], [9,12,16,19], [12,16,19,24]
]
const COLOR = [Color("87e9eb"),Color("ffd488"),Color("ff9282"),Color("c0b2ff")]
var dragging := false
var pressed := -1
var legal := 0
var voices: Array[AudioStreamPlayer] = []
var last_beat := -1

func cancel():
	dragging = false
	pressed = -1

func showing(map, s) -> bool:
	return map.detail and map.following and R.available(s) and map.tuning

func sound(game, row: int):
	if game.state.muted: return
	game.chamber.feature()
	while voices.size()<4:
		var player := AudioStreamPlayer.new()
		player.bus = game.effects_bus
		player.stream = game.BELL
		player.volume_db = -11.
		player.max_polyphony = 6
		voices.append(player)
		game.add_child(player)
	voices[row].pitch_scale = pow(2.,CHORDS[R.page_index(game.state)][row]/12.)
	voices[row].play()

# Sample crossings, never frame count. Discard skipped audio on a long
# frame and allow completed movements to work away from the map.
func listen(game, before: float):
	var s = game.state
	if not R.running(s) or not game.north.browsing: return
	var beat := floori(s.shafts[4]/R.BEAT)
	if beat<=floori(before/R.BEAT) or beat<(s.round_stop/R.BEAT-R.cycles(s)*8)-.00001: return
	last_beat = beat
	for row in 4:
		if R.mask(s,row)&(1<<(beat%8)):
			sound(game,row)
			return

func row_box(row: int) -> Rect2:
	return Rect2(778,280+68*row,446,58)

func hub(game) -> Vector2:
	var line = game.north.sites[game.north.selected].tram
	return game.screen_point(line.follower.global_position+Vector3.UP*(line.height+3.4))

func hole(game, j: int) -> Vector2:
	return game.screen_point(game.north.sites[game.north.selected].tram.pin_center(j))

func target(game, p: Vector2) -> int:
	for j in 8:
		if p.distance_to(hole(game,j))<=35: return j
	return -1

func press(game, p: Vector2) -> bool:
	var s = game.state
	if not showing(game.north,s): return false
	for row in 4:
		if row_box(row).has_point(p):
			pressed = row
			return true
	if p.distance_to(hub(game))<=49 and not R.running(s):
		legal = 255 if s.movements==8 else R.options(s,R.TOWNS.find(game.north.selected))
		dragging = true
		return true
	return false

func release(game, p: Vector2):
	var map = game.north
	var row := pressed
	var held := dragging
	cancel()
	if not showing(map,game.state): return
	if row>=0 and row_box(row).has_point(p) and R.TOWNS[row]!=map.selected:
		map.selected = R.TOWNS[row]
		map.frame(game,true,true,false,true)
	elif held:
		var j := target(game,p)
		var seated := R.replay(game.state,j) if game.state.movements==8 else R.seat(game.state,R.TOWNS.find(map.selected),j)
		if seated:
			game.play_sound(game.SEAT,-6.)
			game.save()

func overlay(h) -> Array:
	var game = h.game
	var s = game.state
	var map = game.north
	var page := R.page_index(s)
	var row := R.TOWNS.find(map.selected)
	var focus := target(game,map.pointer) if dragging else -1
	var active := R.running(s)
	var complete: bool = s.movements==8
	var beat := floori(s.shafts[4]/R.BEAT)%8
	var slots := R.mask(s,row)
	var preview := R.pattern(page,row,focus) if focus>=0 and not complete else slots
	var allowed := focus>=0 and (legal&(1<<focus))!=0
	var ink: Color = h.INK
	var handle := hub(game)
	if not active:
		h.ring(handle,33,h.GOLD)
		if dragging:
			var to: Vector2 = hole(game,focus) if focus>=0 else map.pointer
			h.draw_line(handle,to,ink,8,true)
			h.draw_line(handle,to,h.MINT if allowed else h.GOLD,3,true)
	for j in 8:
		var p := hole(game,j)
		var marked := (preview&(1<<j))!=0
		var tint: Color = COLOR[row] if marked else Color("91aab9")
		if dragging and marked and focus>=0 and not allowed: tint = h.CORAL
		if active:
			if marked and beat==j: h.ring(p,17,tint)
			continue
		h.draw_circle(p,18,ink)
		h.draw_circle(p,17,tint,false,2,true)
		h.label(p.x-17,p.y+6,str(j+1),16,tint,false,34)
		if dragging and legal&(1<<j): h.ring(p,23,h.MINT)
		elif marked: h.ring(p,21,tint)
	h.panel(755,135,492,502,h.PANEL,h.EDGE,21)
	h.label(790,176,"NORTHREACH   /   MUSICAL CLOCK",15,h.MINT)
	h.label(790,218,"%02d    %s"%[page+1,R.TITLES[page]],29,h.GOLD,true)
	for j in 8:
		h.label(910+j*38,263,str(j+1),16,h.WHITE if beat==j else h.FAINT,false,36)
	for r in 4:
		var box := row_box(r)
		var tint: Color = COLOR[r]
		var on := row==r
		h.panel(box.position.x,box.position.y,box.size.x,58,ink,tint if on or box.has_point(h.mouse) else h.EDGE,11)
		h.label(793,box.position.y+36,N.NAMES[R.TOWNS[r]],18,tint,true)
		var bits := preview if on else R.mask(s,r)
		for j in 8:
			var p := Vector2(928+j*38,box.get_center().y)
			var used := (bits&(1<<j))!=0
			h.draw_circle(p,9,tint if used else h.EDGE,used,-1 if used else 2,true)
			if active and used and j==beat: h.ring(p,14,h.WHITE)
			if on and dragging and focus>=0 and used and not allowed: h.draw_circle(p,9,h.CORAL)
	var title := "%s   •   Movement %d of 8"%[N.NAMES[map.selected],page+1]
	var help := "Drag from the gold hub to reveal valid sockets   •   Fill each beat once"
	var status := "Select a row to visit that relay"
	var line := "Each movement adds 5% of base northern trade"
	if complete and not active:
		status = R.TITLES[focus] if focus>=0 else "Eight movements mastered"
		line = "Northern trade bonus +40%"
		help = "Drag the hub to a number to replay that movement"
		title = "Musical clock   •   Eight movements"
	elif active:
		var left: float = (s.round_stop-s.shafts[4])/TAU
		status = "Playing   •   %.1f turns left"%left
		help = "Watch the gold hand strike the pins   •   The drive sets the tempo"
		var rpm: float = s.speed*s.ratio(s.drive)*s.gearing(s.couplings[4])*60/TAU
		title = "%s   •   %d beats/min"%[R.TITLES[page],roundi(rpm*8)]
		line = "Replaying your arrangement" if complete else "The clock runs while you work elsewhere"
		if s.speed<=0: help = "Drive stopped   •   Press 1 for Reduction"
	elif dragging:
		status = "Teal rings leave room for every voice"
		help = "Release to seat the pins" if allowed else "Choose a teal socket   •   Release elsewhere to cancel"
	elif slots:
		help = "Select an empty row to visit its relay   •   Drag the hub to move these pins"
	h.label(773,588,status,18,h.WHITE,false,456)
	h.label(773,615,line,15,h.FAINT,false,456)
	return [title,help]
