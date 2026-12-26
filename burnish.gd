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
# A parked hand may catch a blank, but earns nothing until it follows
# that station for the full driven arc.
var seeking := false
var last_contact := Vector2.INF
var origin := 0.
var travel := 0.
var message := ""
var timer := 0.
var savings_key := []
var savings_age := 0.
var savings := {}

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
	seeking = false
	last_contact = Vector2.INF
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

func entry(game) -> Vector2:
	var i: int = game.north.selected
	return point(game,game.north.sites[i].works,N.direction_at(i)*LIMIT)

# Zero while there is a reachable blank. Otherwise measure along the
# actual direction of the rotor, skipping stations already burnished.
func gap(game) -> float:
	var i: int = game.north.selected
	var table = game.north.sites[i].works
	var distance := INF
	for j in table.stations:
		if game.state.burnished.get(i,0)&(1<<j): continue
		var a := angle(table,j)
		if ready(game.state,i,j,a): return 0.
		distance = minf(distance,fposmod(a*N.direction_at(i)-LIMIT,TAU))
	return distance

func can_park(game,p: Vector2) -> bool:
	if not active(game) or not game.state.couplings[4] or p.distance_to(entry(game))>GRIP: return false
	var distance := gap(game)
	return distance>0 and is_finite(distance)

func catch_blank(game,j: int):
	slot = j
	seeking = false
	timer = 0
	travel = 0
	origin = game.north.sites[game.north.selected].works.rotor_angle

func press(game, p: Vector2) -> bool:
	var j := hit(game,p)
	if j<0 and not can_park(game,p): return false
	down = true
	last_contact = Vector2.INF
	if j>=0: catch_blank(game,j)
	else:
		timer = 0.
		seeking = true
	return true

func tick(game, delta: float):
	timer = maxf(0.,timer-delta)
	savings_age -= delta
	if not active(game):
		timer = 0.
		if down: cancel()
		return
	if seeking:
		if not game.state.couplings[4]:
			seeking = false
			message = "Drive disconnected   •   Release and try again"
			return
		var hand: Vector2 = game.north.pointer
		# Don't grab a passing coin under a stationary hand after success.
		if last_contact==Vector2.INF or hand.distance_to(last_contact)>GRIP*1.6:
			var j := hit(game,hand)
			if j>=0: catch_blank(game,j)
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
		last_contact = map.pointer
		seeking = N.finished(s,i)<table.stations
		message = "Burnished   •   +25%% at this station   •   +%s brass/s at this speed"%game.hud.amount(station_rate(s,i))
		game.play_sound(game.LIGHTER,-4.)
		game.save()
	else:
		return
	timer = 1.
	# Consume the release even when a stroke finishes over another object.
	slot = -1

# The player can leave a running table for a bridge. Predict the instant
# each link is affordable with the current gears and no further strokes.
func update_savings(s, exits: PackedInt32Array):
	var key := [s.get_instance_id(),exits,s.drive,s.couplings[4],s.queued_winds,s.reserve>0,s.yield_per_turn()]
	for dest in exits: key.append(s.brass>=N.price(s,dest))
	if savings_age>0 and key==savings_key: return
	savings_key = key
	savings_age = .25
	savings.clear()
	for dest in exits:
		var price := N.price(s,dest)
		savings[dest] = 0. if s.brass>=price else s.simulation_copy()._wait_for_price(price)

func draw_bridges(h, exits: PackedInt32Array):
	var game = h.game
	var s = game.state
	update_savings(s,exits)
	var lamp: Vector2 = game.north.workshop_pin(game)
	h.draw_circle(lamp,34,h.INK,false,7,true)
	h.draw_circle(lamp,34,h.MINT,false,3,true)
	var width := 244+220*exits.size()
	var x := 640-width/2
	h.panel(x,102,width,60,h.INK,h.EDGE,14)
	h.label(x,128,"Drag the blue lamp",17,h.MINT,true,244)
	h.label(x,148,"or polish for more brass",14,h.WHITE,false,244)
	x += 244
	for dest in exits:
		var wait: float = savings[dest]
		var terms: String = "Ready to build" if wait==0 else ("Funded in "+h.duration_text(maxf(.1,wait)) if is_finite(wait) else "Check drive")
		h.draw_line(Vector2(x,114),Vector2(x,150),h.EDGE,1)
		h.label(x,127,N.NAMES[dest]+"   •   "+h.amount(N.price(s,dest)),16,h.GOLD,true,220)
		h.label(x,148,terms,15,h.MINT if wait==0 else h.WHITE,false,220)
		x += 220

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

func station_rate(s,i: int) -> float:
	return N.station_gain(s,i)*s.speed*s.ratio(s.drive)/TAU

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
	var tooling: String = h.game.north.tooling_line(h.game.state,h.game.north.selected)
	h.label(321,770,tooling if tooling else production_line(h),15,h.FAINT,false,710)

func tip(game) -> String:
	var i: int = game.north.selected
	if N.tooled(game.state,i): return "Burnished blanks   •   +25% base value before dies"
	if N.finished(game.state,i)==N.PLAN[i][3]: return "Table complete   •   +25% table income until rewind"
	if not game.state.couplings[4]: return "Connect the drive with 1 for Reduction"
	if (timer>0 and not seeking) or (down and slot<0 and not seeking): return message
	if slot>=0:
		var s = game.state
		var gain := station_rate(s,i)
		return "Follow the blank   •   %d%%   •   +%s brass/s at this speed"%[int(100*travel/STROKE),game.hud.amount(gain)]
	var distance := gap(game)
	if distance==0:
		if seeking and last_contact!=Vector2.INF: return "Burnished   •   Keep holding and sweep back to another gold circle"
		if seeking: return "Move onto a gold circle and follow the blank"
		return "Hold and follow a gold circle   •   +25% brass per finished station"
	var speed := rpm(game.state,i)
	if speed<=.01: return "Waiting for the table to turn"
	var wait := maxf(.1,distance*60/(TAU*speed))
	if seeking and game.north.pointer.distance_to(entry(game))<=GRIP:
		return "Blank arriving in ~%.1f s   •   Follow it along the teal arc"%wait
	var verb := "Sweep back to" if seeking else "Hold"
	return "%s the gold ring   •   Next blank in ~%.1f s"%[verb,wait]

func draw(h):
	var game = h.game
	var i: int = game.north.selected
	var table = game.north.sites[i].works
	if slot<0 and game.state.couplings[4] and (seeking or not down):
		var distance := gap(game)
		if distance>0 and is_finite(distance):
			var start := entry(game)
			var parked := seeking and start.distance_to(game.north.pointer)<=GRIP
			h.draw_circle(start,24,h.INK,false,8,true)
			h.draw_circle(start,24,h.MINT if parked else h.GOLD,false,3,true)
			h.draw_arc(start,17,-PI/2,-PI/2+TAU-distance,48,h.MINT,3,true)
			h.draw_circle(start,4,h.WHITE if parked else h.GOLD,true,-1,true)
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
