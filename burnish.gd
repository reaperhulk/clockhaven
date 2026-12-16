extends RefCounted
## Follow a blank between the dies. Only the rotating table supplies
## travel. A stationary pointer cannot cover the whole stroke.
const N = preload("res://north.gd")
const Works = preload("res://works.gd")
const LIMIT := 1.08
const STROKE := .80
const GRIP := 25.

var down := false
var slot := -1
var origin := 0.
var travel := 0.
var message := ""
var timer := 0.

func active(game) -> bool:
	var map = game.north
	return map.browsing and map.detail and not map.following and not game.controls_open \
		and map.selected in [2,4,6,8] and game.state.north[map.selected]==3 \
		and not (game.flight and game.flight.is_running())

func reset():
	cancel()
	timer = 0.

func cancel():
	down = false
	slot = -1
	travel = 0.

func angle(table, j: int) -> float:
	return wrapf(table.rotor_angle+TAU*j/table.stations,-PI,PI)

func point(game, table, a: float) -> Vector2:
	var p := Vector3(sin(a),0,cos(a))*float(table.radius)*.72
	return game.screen_point(table.root.to_global(p+Vector3.UP*Works.BLANK_TOP))

func ready(s, i: int, j: int, a: float) -> bool:
	if not s.couplings[4] or s.burnished.get(i,0)&(1<<j): return false
	# Each table meshes directly with its hub, reversing its sign.
	return absf(a)<=LIMIT and absf(a-N.direction_at(i)*STROKE)<=LIMIT

func hit(game, p: Vector2) -> int:
	if not active(game): return -1
	var i: int = game.north.selected
	var table = game.north.sites[i].works
	for j in table.stations:
		var a := angle(table,j)
		if ready(game.state,i,j,a) and point(game,table,a).distance_to(p)<=GRIP: return j
	return -1

func press(game, p: Vector2) -> bool:
	slot = hit(game,p)
	if slot<0: return false
	down = true
	timer = 0
	travel = 0
	origin = game.north.sites[game.north.selected].works.rotor_angle
	return true

func tick(game, delta: float):
	timer = maxf(0.,timer-delta)
	if not active(game):
		timer = 0.
		if down: cancel()
		return
	if slot<0: return
	var map = game.north
	var i: int = map.selected
	var table = map.sites[i].works
	var a := angle(table,slot)
	travel = (origin-table.rotor_angle)*N.direction_at(i)
	if not game.state.couplings[4] or travel<0 or absf(a)>LIMIT+.12 or point(game,table,a).distance_to(map.pointer)>GRIP:
		message = "Lost the blank   •   Release and try the next gold circle"
	elif travel>=STROKE:
		var s = game.state
		s.burnished[i] = s.burnished.get(i,0)|(1<<slot)
		message = "Burnished   •   +25% brass from this station until rewind"
		game.play_sound(game.LIGHTER,-4.)
		game.save()
	else:
		return
	timer = 1.
	# Consume the release even when a stroke finishes over another object.
	slot = -1

func title(h) -> String:
	var s = h.game.state
	var i: int = h.game.north.selected
	var income := N.table_income(s,i)
	var rate: float = rpm(s,i)*N.PLAN[i][3]
	var text := "%s   •   %d/%d burnished   •   %s brass/s"%[N.NAMES[i],N.finished(s,i),N.PLAN[i][3],h.amount(income)]
	if rate>0: text += "   •   %s/blank"%h.amount(60*income/rate)
	return text

func rpm(s, i: int) -> float:
	return s.speed*s.ratio(s.drive)*s.gearing(s.couplings[4])*N.tool_ratio(i)*60/TAU

func production_line(h) -> String:
	var s = h.game.state
	var i: int = h.game.north.selected
	var speed := rpm(s,i)
	var rate: float = speed*N.PLAN[i][3]
	var line := "32 → %d teeth   •   %.1f rpm   •   %.1f blanks/min"%[N.PLAN[i][1],speed,rate]
	if s.couplings[4]:
		var count := N.finished(s,i)
		var gain := N.station_gain(s,i)
		if count: line += "   •   Burnishing +%s brass/turn"%h.amount(count*gain)
		else: line += "   •   +%s brass/turn per station"%h.amount(gain)
	return line

func footer(h, links := false):
	h.label(321,724,title(h),19,h.GOLD,true,710)
	h.label(321,747,"Table complete   •   Drag the blue lamp to a district to lay a bridge" if links else tip(h.game),16,h.MINT,false,710)
	h.label(321,770,production_line(h),15,h.FAINT,false,710)

func tip(game) -> String:
	var i: int = game.north.selected
	if N.finished(game.state,i)==N.PLAN[i][3]: return "Table complete   •   +25% table income until rewind"
	if not game.state.couplings[4]: return "Connect the drive with 1 for Reduction"
	if timer>0: return message
	if slot>=0: return "Follow the blank   •   %d%%"%int(100*travel/STROKE)
	var table = game.north.sites[i].works
	var distance := TAU
	for j in table.stations:
		if game.state.burnished.get(i,0)&(1<<j): continue
		var a := angle(table,j)
		if ready(game.state,i,j,a):
			return "Hold and follow a gold circle   •   +25% brass per finished station"
		distance = minf(distance,fposmod(a*N.direction_at(i)-LIMIT,TAU))
	var speed := rpm(game.state,i)
	if speed<=.01: return "Waiting for the table to turn"
	return "Next blank in ~%.1f s   •   Follow the gold circle when it appears"%(distance*60/(TAU*speed))

func draw(h):
	var game = h.game
	var i: int = game.north.selected
	var table = game.north.sites[i].works
	for j in table.stations:
		var a := angle(table,j)
		if absf(a)>LIMIT+.12: continue
		var p := point(game,table,a)
		if game.state.burnished.get(i,0)&(1<<j):
			h.draw_circle(p,7,h.INK,true,-1,true)
			h.draw_circle(p,5,h.MINT,true,-1,true)
		elif j==slot or (slot<0 and ready(game.state,i,j,a)):
			var r := 24.
			if j==slot:
				var path := PackedVector2Array()
				for k in 17:
					path.append(point(game,table,a-N.direction_at(i)*(STROKE-travel)*k/16.))
				h.draw_polyline(path,h.INK,7,true)
				h.draw_polyline(path,h.MINT,3,true)
				h.draw_circle(path[-1],6,h.MINT,true,-1,true)
			h.draw_circle(p,r,h.INK,false,7,true)
			h.draw_circle(p,r,h.GOLD,false,3,true)
			if j==slot:
				h.draw_arc(p,r,-PI/2,-PI/2+TAU*travel/STROKE,36,h.MINT,5,true)
				h.draw_circle(game.north.pointer,5,h.WHITE,true,-1,true)
