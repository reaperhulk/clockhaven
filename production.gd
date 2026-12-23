extends RefCounted
## The same shaft controls stay within reach while watching a distant lift.
const CITY := Rect2(481,30,191,61)
const MAP := Rect2(446,28,134,51)
const KEY_CITY := Rect2(682,30,172,39)
const KEY_MAP := Rect2(384,28,58,51)
const CARD := Rect2(32,105,510,318)
const FILL := Rect2(367,359,154,46)
var rollers = preload("res://rollers.gd").new()
var opened := false
var pressed := -1
var start := Vector2.ZERO

var times := PackedFloat64Array()
var balances := PackedFloat64Array()
var following := []
var stamp := []
var refresh := 0
var offer := Vector2i(-1,-1)
var investment_key := []
var investment_time := INF

func build_time(s,site: int) -> float:
	var key := [site,s.levels[site],s.drive,s.twin_press,s.queued_winds,int(s.reserve),int(s.speed*4)]
	if investment_key!=key:
		investment_key = key
		var trial = s.simulation_copy()
		investment_time = trial.workshop_elapsed(site).y if trial.buy(site) else INF
	return investment_time

func active_id(g) -> int:
	var s = g.state
	if s.north_site>=0: return -2
	if g.region and s.jobs.has(g.region+3): return g.region+3
	return s.jobs.keys()[0] if s.jobs else s.planned_job()

# Forecast through the actual payment and cam stops, including spring
# depletion and current flywheel momentum. Only run with the card open.
func completion(s,id: int,twin: bool,fast: bool,record := false) -> float:
	var trial = s.simulation_copy()
	trial.twin_press = twin
	trial.shift(fast)
	var seconds := INF
	if id==-2:
		if trial.couplings[4]:
			seconds = trial.north_elapsed()
	elif id<4: seconds = trial.workshop_elapsed(id).y
	else: seconds = trial.lift_path(trial,id).finish
	if record:
		balances.append(trial.brass)
		if is_finite(seconds) and following.is_empty() and not trial.jobs and trial.planned_job()<0:
			following = reserve_target(trial)
	return seconds

func forecasts(g,id: int):
	if id==-1: return
	var s = g.state
	var key := [id,s.bearing_site,s.north_site,s.twin_press,s.drive,s.couplings.duplicate(),s.queued_winds,s.jobs.size(),s.planned_job()]
	if stamp==key and Time.get_ticks_msec()<refresh: return
	stamp = key
	refresh = Time.get_ticks_msec()+400
	times.clear()
	balances.clear()
	following.clear()
	for i in 4: times.append(completion(s,id,i>=2,i%2==1,true))

func upgrades(s) -> Array[int]:
	var ids: Array[int] = []
	if s.jobs or s.planned_job()>=0 or s.north_site>=0 or s.complete(5): return ids
	for i in 3:
		if s.levels[i] and s.available(i): ids.append(i)
	return ids

func row(j: int) -> Rect2:
	return Rect2(51,478+50*j,470,44)

func reserve_target(s) -> Array:
	if s.complete(5):
		var site: int = s.North.resume_site(s)
		if site>=0: return [s.North.NAMES[site],s.North.price(s,site)]
		return []
	if s.levels[0]>=2 and not s.levels[1]: return ["Brassworks",s.cost(1)]
	for r in range(1,6):
		if s.region_open(r) and not s.complete(r):
			return [s.job_name(r+3),s.PROJECT_COSTS[r-1][s.projects[r-1]]]
	for i in range(1,4):
		if not s.levels[i] and s.available(i): return [s.NAMES[i],s.cost(i)]
	return []

func extent(s) -> int:
	return body_height(s)+(68 if rollers.unlocked(s) else 0)

func body_height(s) -> int:
	if s.jobs or s.planned_job()>=0 or s.north_site>=0: return 360
	var options := upgrades(s)
	return 318 if options.is_empty() else 380+50*options.size()

func available(g) -> bool:
	return g.state.levels[0]>0 and not (g.ledger or g.survey.opened or g.carillon.open or g.hud.confirm or g.display.opened or g.controls_open or g.tour_time>=0 or g.rewinding>0)

func cell(i: int) -> Rect2:
	return Rect2(51+240*(i%2),211+68*(i/2),230,61)

func hit(g,p: Vector2) -> int:
	var map: bool = g.north.browsing
	if not opened and rollers.visible_on_map(g) and rollers.TRAY.has_point(p): return 8
	if (MAP if map else CITY).has_point(p): return 0
	if (KEY_MAP if map else KEY_CITY).has_point(p): return 1
	if opened and Rect2(CARD.position,Vector2(510,extent(g.state))).has_point(p):
		var options := upgrades(g.state)
		for j in options.size():
			if row(j).has_point(p): return 10+options[j]
		if rollers.unlocked(g.state) and rollers.box(extent(g.state)).has_point(p): return 8
		if FILL.has_point(p): return 2
		for i in 4:
			if cell(i).has_point(p): return 3+i
		return 7
	return -1

func input(g,event) -> bool:
	if not available(g):
		opened = false
		pressed = -1
		rollers.held = false
		return false
	if rollers.input(g,event):
		stamp.clear()
		return true
	if event is InputEventKey and event.pressed and not event.echo and opened:
		if event.keycode==KEY_ESCAPE:
			opened = false
			return true
		if event.keycode not in [KEY_X,KEY_SPACE]: opened = false
	if not event is InputEventMouseButton or event.button_index!=MOUSE_BUTTON_LEFT: return false
	var id := hit(g,event.position)
	if event.pressed:
		if id==8:
			rollers.begin(g,event.position)
			pressed = -1 if rollers.held else id
			return true
		pressed = id
		if id>=10: offer = Vector2i(id-10,g.state.levels[id-10])
		start = event.position
		if id<0: opened = false
		return id>=0
	var down := pressed
	pressed = -1
	if down<0: return false
	var s = g.state
	if id!=down: return true
	if id>=10:
		if event.position.x-start.x>=90 and offer==Vector2i(id-10,s.levels[id-10]) and s.brass>=s.cost(id-10):
			g.act(id-10)
			stamp.clear()
		return true
	if start.distance_to(event.position)>9: return true
	match id:
		0: opened = not opened
		1: g.act("wind")
		2:
			for stroke in s.wind_slots(): g.act("wind")
		3,4,5,6:
			var twin := id>=5
			var fast := id in [4,6]
			if twin!=s.twin_press and fast==s.drive: g.play_sound(g.SHIFT)
			s.twin_press = twin
			g.act("drive" if fast else "hand")
			g.save()
	return true

func header(h,map: bool):
	var s = h.game.state
	var box := MAP if map else CITY
	var key := KEY_MAP if map else KEY_CITY
	var edge: Color = h.GOLD if opened or box.has_point(h.mouse) else h.MINT if s.twin_press else h.EDGE
	h.panel(box.position.x,box.position.y,box.size.x,box.size.y,h.PANEL,edge,12)
	var x := box.position.x
	h.label(x,49 if map else 55,h.balance(s.brass)+" brass",16 if map else 20,h.GOLD,true,box.size.x)
	var rate: String = h.amount(s.rate())+"/s"
	if not map:
		rate = ("Twin" if s.twin_press else "Output")+"   "+rate
		if h.roof_timer>0: rate = "Copper  +%.1f brass"%h.roof_credit
	h.label(x,70 if map else 80,rate,14 if map else 15,h.MINT,false,box.size.x-14)
	var p := Vector2(box.end.x-14,65 if map else 75)
	h.draw_polyline(PackedVector2Array([p+Vector2(-4,-2),p+Vector2(0,2),p+Vector2(4,-2)]),h.GOLD,2,true)
	x = key.position.x
	h.panel(x,key.position.y,key.size.x,key.size.y,h.PANEL,h.GOLD if key.has_point(h.mouse) else h.EDGE,10)
	var text := "Wind" if map else "Wind [Space]"
	if s.queued_winds: text = "×%d"%s.queued_winds if map else "Winding ×%d"%s.queued_winds
	elif not s.wind_slots(): text = "Full"
	if not map and s.reserve>0: text += "  +%d%%"%roundi(100*(s.spring_multiplier()-1.))
	h.label(x,56 if map else 52,text,14,h.GOLD,false,key.size.x)
	var bar := Rect2(x+8,key.end.y-11,key.size.x-16,4)
	h.draw_rect(bar,h.EDGE)
	bar.size.x *= s.reserve/s.CAPACITY
	h.draw_rect(bar,h.MINT)

func draw(h):
	if not available(h.game):
		opened = false
		return
	if hit(h.game,h.mouse)>=0: Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND)
	if not opened:
		if rollers.visible_on_map(h.game): rollers.tray(h)
		return
	var s = h.game.state
	var id := active_id(h.game)
	forecasts(h.game,id)
	h.panel(32,105,510,extent(s),h.INK,h.GOLD,16)
	if rollers.unlocked(s): rollers.row(h,rollers.box(extent(s)))
	h.label(52,141,"Brass production",24,h.WHITE,true)
	h.label(295,140,"%.1f rpm   •   %s/turn"%[s.speed*s.ratio(s.drive)*60/TAU,h.amount(s.yield_per_turn())],16,h.MINT,false,226)
	h.label(52,168,"Twin stamps 75% more per turn and slows the shaft.",16,h.WHITE)
	var title_line := "Choose more brass per second or more rpm for faster lifts"
	if id!=-1:
		var name: String = s.North.NAMES[s.north_site] if id==-2 else s.job_name(id)
		title_line = name+"   •   Finish time and brass left"
	h.label(52,193,title_line,15,h.FAINT,false,468)
	for i in 4:
		var fast := i%2==1
		var twin := i>=2
		var active: bool = twin==s.twin_press and fast==s.drive
		var box := cell(i)
		var x := box.position.x
		var y := box.position.y
		var quote: Vector2 = s.press_forecast(twin,fast)
		var edge: Color = h.GOLD if box.has_point(h.mouse) else h.MINT if active else h.EDGE
		h.panel(x,y,230,61,h.PANEL,edge,10)
		var title := ("Twin" if twin else "Single")+("   •   Speed" if fast else "   •   Torque")
		h.label(x+13,y+23,title,16,h.WHITE,true)
		if active: h.label(x+174,y+22,"ON",14,h.MINT)
		var result: String = "%s/s   •   %.1f rpm"%[h.amount(quote.x),quote.y] if quote.y>0 else "Stalled"
		if id!=-1:
			var eta: String = h.duration_text(times[i]) if is_finite(times[i]) else "Stopped"
			result = eta+"   •   "+h.balance(balances[i])+" left" if is_finite(times[i]) else "Stopped"
		h.label(x+13,y+46,result,16,h.MINT if quote.y>0 else h.GOLD)
	h.label(52,378,"Space winds one stroke",16,h.WHITE)
	h.label(52,400,"%.2f turns of spring power left"%(s.reserve*s.CHARGE_ANGLE/TAU),15,h.FAINT)
	h.panel(367,359,154,46,h.PANEL,h.GOLD if s.wind_slots() else h.EDGE,12)
	h.label(367,388,"Fill spring" if s.wind_slots() else "Winding…" if s.queued_winds else "Spring full",16,h.GOLD,false,154)

	if id!=-1:
		var tip := "Estimates include the spring and any queued winds"
		if following: tip = "Next option   •   %s costs %d brass"%following
		h.label(52,443,tip,16,h.MINT,false,468)
		return
	var options := upgrades(s)
	if not options: return
	var target := reserve_target(s)
	var heading := "Workshop upgrades"
	if target:
		var price: int = target[1]
		heading = ("Ready   •   " if s.brass>=price else "Save for ")+"%s   •   %d brass"%target
	h.label(52,441,heading,18,h.GOLD,true,468)
	var tip := "Drag right to invest   •   Income gain without spring power"
	for j in options.size():
		if not row(j).has_point(h.mouse): continue
		var site := options[j]
		if s.brass<s.cost(site): break
		var seconds := build_time(s,site)
		if is_finite(seconds):
			tip = "Drag right   •   %s lift   •   %d brass left after payment"%[h.duration_text(seconds),floori(s.brass-s.cost(site))]
	h.label(52,464,tip,15,h.FAINT,false,468)
	for j in options.size():
		var site := options[j]
		var box := row(j)
		var price: int = s.cost(site)
		var gain: float = s.gain(site)
		var ready: bool = s.brass>=price
		var edge: Color = h.MINT if ready else h.EDGE
		var y := box.position.y
		h.panel(51,y,470,44,h.PANEL,edge,10)
		if pressed==10+site and ready:
			h.draw_rect(Rect2(60,y+38,450*clampf((h.mouse.x-start.x)/90.,0.,1.),3),h.GOLD)
		h.label(64,y+28,"%s %d"%[s.NAMES[site],s.levels[site]+1],17,h.WHITE,true)
		var result: String = "%s%s/s"%["+" if gain>=0 else "",h.amount(gain)]
		if ready and target and s.brass>=target[1] and s.brass-price<target[1]:
			result += "   •   %d left"%floori(s.brass-price)
		h.label(194,y+28,result,14,h.MINT,false,181)
		var cost: String = "%d brass  →"%price if ready else "Need %d more"%ceili(price-s.brass)
		h.label(367,y+28,cost,15,h.GOLD if ready else h.FAINT,false,147)
