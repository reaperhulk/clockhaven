extends RefCounted
## The same shaft controls stay within reach while watching a distant lift.
const CITY := Rect2(484,27,190,40)
const MAP := Rect2(446,28,134,51)
const KEY_CITY := Rect2(682,27,172,40)
const KEY_MAP := Rect2(384,28,58,51)
const CARD := Rect2(32,105,510,318)
const FILL := Rect2(367,359,154,46)
const TORQUE := 24
var torque = preload("res://torque_help.gd").new()
var dies = preload("res://bench_die.gd").new()
var spring_fork = preload("res://spring_fork.gd").new()
var press_view = preload("res://press_view.gd").new()
var gears = preload("res://bridge_gears.gd").new()
var rollers = preload("res://rollers.gd").new()
var opened := false
var pressed := -1
const CATCH := -3
const FEED := -4
const JACK := -5
const DIAL := Vector2(453,60)
var catch_site := -1
var catch_rank := -1
var catch_armed := false

func can_catch(g) -> bool:
	return g.state.workshop_catch() and not (opened or g.region or g.inspecting or g.north.browsing or g.placing or g.seating>=0 or g.dragging or g.panning or g.winding)

func same_order(g) -> bool:
	var s = g.state
	return can_catch(g) and s.workshop_order==catch_site and s.levels[catch_site]==catch_rank and s.payment_shift==catch_armed

func catch_target(g,p: Vector2) -> bool:
	if not same_order(g) or p.y<105 or p.y>704: return false
	if g.mount_at(p)==catch_site: return true
	if catch_site in [1,2] and g.island.cranks.has(catch_site):
		var d: Vector2 = (p-g.carriage_center(catch_site))/Vector2(1,g.view_sine)
		return d.length()<=g.carriage_radius(catch_site)+10
	return false

func draw_catch(h):
	var g = h.game
	var hint := "Order changed   •   Release to cancel"
	if same_order(g):
		var center: Vector2 = g.screen_point(g.mount_point(catch_site))
		var title: String = g.state.NAMES[catch_site]
		var tint: Color = h.GOLD if catch_target(g,pick) else h.MINT
		h.ring(center,maxf(34,g.placement_axes(catch_site).x),tint)
		h.draw_dashed_line(pick,center,tint,2,8,true,true)
		hint = "Drop on "+title+"   •   "+("Cancel automatic shift" if catch_armed else "Speed now, Torque when funded")
	h.panel(315,710,650,62,h.INK,h.GOLD,16)
	h.label(315,749,hint,19,h.WHITE,true,650)
	h.cog(pick,19,h.GOLD,h.brass_phase())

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
	var key := [site,s.levels[site],s.drive,s.bank_stop(),s.twin_press,s.queued_winds,int(s.reserve),int(s.speed*4)]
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
func completion(s,id: int,twin: bool,fast: bool,record := false,cam := 0) -> float:
	var trial = s.simulation_copy()
	if cam: trial.set_press_cam(cam)
	else: trial.twin_press = twin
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
	var key := [id,selecting(),dies.held,s.bank_stop(),s.bearing_site,s.north_site,s.twin_press,s.drive,s.couplings.duplicate(),s.queued_winds,s.jobs.size(),s.planned_job()]
	if stamp==key and Time.get_ticks_msec()<refresh: return
	stamp = key
	refresh = Time.get_ticks_msec()+400
	times.clear()
	balances.clear()
	following.clear()
	for i in 4: times.append(completion(s,id,i>=2,i%2==1,true))
	if selecting() and s.levels[1]:
		for cam in range(1,4): times.append(completion(s,id,false,s.drive,true,cam))
	elif dies.held and s.levels[1]:
		times.append(completion(s,id,false,s.drive,true,s.PressCam.LIFT))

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
			return [s.job_name(r+3),s.project_price(r)]
	for i in range(1,4):
		if not s.levels[i] and s.available(i): return [s.NAMES[i],s.cost(i)]
	return []

func extent(s) -> int:
	return body_height(s)+(68 if s.levels[3] or gears.early(s) else 0)+(68 if rollers.unlocked(s) else 0)+(68 if rollers.air_visible(s) else 0)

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
	if rollers.JACK_TRAY.has_point(p) and rollers.jack_ready(g): return 22
	if gears.CREST.has_point(p) and gears.blank(g): return 23
	if gears.box(self,g).has_point(p): return 20
	if not opened and rollers.sling_ready(g) and rollers.sling_box(g).has_point(p): return 9
	if not opened and rollers.visible_on_map(g):
		if rollers.TRAY.has_point(p): return 8
		if rollers.air_visible(g.state) and rollers.AIR_TRAY.has_point(p): return 9
	if not map and torque.TAB.has_point(p) and not g.fit_shift: return TORQUE
	if (MAP if map else CITY).has_point(p): return 0
	if (KEY_MAP if map else KEY_CITY).has_point(p): return 1
	if opened and Rect2(CARD.position,Vector2(510,extent(g.state))).has_point(p):
		var options := upgrades(g.state)
		for j in options.size():
			if row(j).has_point(p): return 10+options[j]
		if rollers.unlocked(g.state) and rollers.box(extent(g.state)).has_point(p): return 8
		if rollers.air_visible(g.state) and rollers.air_box(extent(g.state)).has_point(p): return 9
		if FILL.has_point(p): return 2
		if press_view.accessible(g) and press_view.TUNE.has_point(p): return 21
		for i in 4:
			if cell(i).has_point(p): return 3+i
		return 7
	return -1

func input(g,event) -> bool:
	if not available(g):
		torque.close()
		opened = false
		dies.held = false
		spring_fork.held = false
		spring_fork.moving = false
		spring_fork.routing = false
		spring_fork.route_state = null
		pressed = -1
		rollers.held = false
		gears.slot = -1
		return false
	if torque.opened: return torque.input(g,event)
	if spring_fork.routing: return spring_fork.route_input(self,g,event)
	if spring_fork.moving: return spring_fork.move_input(self,g,event)
	if dies.held: return dies.input(g,event)
	if spring_fork.held: return spring_fork.input(self,g,event)
	if pressed==1 and g.state.spring_unlocked() and not g.state.spring_burst:
		if event is InputEventMouseMotion:
			if event.position.y-start.y>12:
				opened = false
				pressed = -1
				spring_fork.begin(self,g,start,event.position)
			return true
		if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:
			pressed = CANCELLED
			return true
	if press_view.input(g,event): return true
	if pressed==JACK:
		rollers.jack_input(self,g,event)
		return true
	if pressed==FEED:
		if event is InputEventMouseMotion:
			pick = event.position
			if not gears.feed_stroke: gears.trace_stock(g,pick)
		if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE: pressed = CANCELLED
		if event is InputEventMouseButton:
			if event.button_index!=MOUSE_BUTTON_LEFT: pressed = CANCELLED
			elif not event.pressed:
				pressed = -1
				if gears.feed_stroke:
					gears.drop_feeds(g,event.position)
					return true
				var scrap: bool = gears.SCRAP.has_point(event.position)
				if not scrap and not gears.CREST.has_point(event.position):
					gears.drop_stock(g,event.position)
				elif gears.blank(g) and g.state.load_sector(scrap):
					g.play_sound(g.SEAT)
					g.save()
		return true
	if pressed==CATCH:
		if event is InputEventMouseMotion: pick = event.position
		if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE: pressed = CANCELLED
		if event is InputEventMouseButton:
			if event.button_index!=MOUSE_BUTTON_LEFT: pressed = CANCELLED
			elif not event.pressed:
				pressed = -1
				if catch_target(g,event.position): g.set_workshop_catch()
		return true
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_D and pressed==-1 and gears.slot<0 and not rollers.held and press_view.accessible(g):
		press_view.enter(g)
		return true
	if pressed==CANCELLED:
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
			pressed = -1
			if not event.pressed: return true
		elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT: return true
	if pressed==0 or selecting():
		if event is InputEventMouseMotion:
			if pressed==0:
				var delta: Vector2 = event.position-start
				if delta.x < -16 and -delta.x>absf(delta.y) and gears.blank(g):
					gears.feed_stroke = g.state.strike_at
					pressed = CANCELLED if gears.feed_stroke and not g.state.spare_feeds() else FEED
					gears.feed_until = 0
					gears.stock_offer = []
					if pressed==FEED and not gears.feed_stroke: gears.trace_stock(g,event.position)
				elif delta.y>12: begin_selector(event.position,false,g.state.levels[1]>0 and active_id(g)>=0)
			pick = event.position
			return true
		if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:
			pressed = CANCELLED
			return true
		if selecting():
			if event is InputEventMouseButton:
				if not event.pressed and event.button_index==MOUSE_BUTTON_LEFT: drop(g,event.position)
				pressed = -1
			return true
	if gears.input(g,event):
		stamp.clear()
		investment_key.clear()
		return true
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
		if id<0 and can_catch(g) and event.position.distance_to(DIAL)<=29:
			pressed = CATCH
			pick = event.position
			catch_site = g.state.workshop_order
			catch_rank = g.state.levels[catch_site]
			catch_armed = g.state.payment_shift
			return true
		if id<0 and not event.shift_pressed and dies.begin(g,event.position):
			return true
		if id<0 and not event.shift_pressed and spring_fork.pickup(g,event.position): return true
		if id<0 and not opened and not event.shift_pressed and rollers.cargo_hit(g,event.position):
			id = 9
		if id<0 and not event.shift_pressed and rollers.pickup(g,event.position):
			rollers.begin_cast(g,event.position)
			pressed = -1
			return true
		if id<0 and not opened and not event.shift_pressed:
			var site: int = gears.top_gear(g,event.position)
			if site:
				gears.begin(g,gears.FREE,event.position,site)
				pressed = -1
				return true
		if id<0 and not opened and not event.shift_pressed and gears.pickup(g,event.position):
			gears.begin(g,gears.CREST,event.position)
			pressed = -1
			return true
		if id<0 and not opened and not event.shift_pressed and die_hit(g,event.position):
			start = event.position
			begin_selector(start,true)
			return true
		if id==22:
			pressed = JACK
			rollers.jack_region = g.region
			rollers.begin_drive_preview(g,event.position)
			rollers.feed_catch = false
			rollers.cross_new = g.region==1 and g.state.can_start_feed()
			rollers.jack_step = g.state.projects[g.region-1]
			rollers.jack_until = 0
			rollers.pointer = event.position
			return true
		if id==23:
			gears.begin_blank(g,event.position)
			pressed = -1
			return true
		if id==20:
			gears.begin(g,gears.box(self,g),event.position)
			pressed = -1
			return true
		if id in [8,9]:
			rollers.begin(g,event.position,id==9)
			pressed = -1 if rollers.held else id
			return true
		pressed = id
		if id in range(10,13): offer = Vector2i(id-10,g.state.levels[id-10])
		start = event.position
		if id<0: opened = false
		return id>=0
	var down := pressed
	pressed = -1
	if down<0: return false
	var s = g.state
	if id!=down: return true
	if id==TORQUE:
		if start.distance_to(event.position)<10:
			opened = false
			torque.opened = true
		return true
	if id==21:
		if start.distance_to(event.position)<10: press_view.enter(g)
		return true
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

func balance_header(h,map: bool):
	var s = h.game.state
	var box := MAP if map else CITY
	var edge: Color = h.GOLD if opened or box.has_point(h.mouse) else h.MINT if s.twin_press else h.EDGE
	h.panel(box.position.x,box.position.y,box.size.x,box.size.y,h.PANEL,edge,12)
	var x := box.position.x
	h.label(x,49 if map else 44,h.balance(s.brass)+" brass",16 if map else 17,h.GOLD,true,box.size.x)
	var rate: String = h.amount(s.rate())+"/s"
	if not map:
		var mode := "Twin" if s.twin_press else "Single"
		if s.twin_until>=0: mode = "Twin · lift"
		if s.press_cam: mode = ("Auto " if s.bank_quarters==4 else "%d%% "%(s.bank_stop()*25))+mode
		rate = mode+"   "+rate
		if h.roof_timer>0: rate = "Copper  +%.1f brass"%h.roof_credit
	h.label(x,70 if map else 62,rate,14,h.MINT,false,box.size.x-14)
	var p := Vector2(box.end.x-14,65 if map else 55)
	h.draw_polyline(PackedVector2Array([p+Vector2(-4,-2),p+Vector2(0,2),p+Vector2(4,-2)]),h.GOLD,2,true)

func header(h,map: bool):
	balance_header(h,map)
	var s = h.game.state
	var key := KEY_MAP if map else KEY_CITY
	var x := key.position.x
	h.panel(x,key.position.y,key.size.x,key.size.y,h.PANEL,h.GOLD if key.has_point(h.mouse) else h.EDGE,10)
	var text := "Wind" if map else "Wind [Space]"
	if s.queued_winds: text = "×%d"%s.queued_winds if map else "Winding ×%d"%s.queued_winds
	elif not s.wind_slots(): text = "Full"
	if s.spring_burst and s.reserve>0:
		text = "Burst" if map else "Burst  +%d%%   %.2f rev"%[roundi(100*s.spring_assist()),s.reserve*s.charge_angle()/TAU]
	else:
		if not map and s.reserve>0 and not s.queued_winds: text += "  +%d%%"%roundi(100*(s.spring_multiplier()-1.))
		if s.spring_unlocked() and not s.spring_burst: text += " ↓"
	h.label(x,56 if map else 52,text,14,h.GOLD,false,key.size.x)
	var bar := Rect2(x+8,key.end.y-11,key.size.x-16,4)
	h.draw_rect(bar,h.EDGE)
	bar.size.x *= s.reserve/s.CAPACITY
	h.draw_rect(bar,h.GOLD if s.spring_burst else h.MINT)

func draw(h):
	if not available(h.game):
		opened = false
		return
	if torque.opened:
		torque.draw(h)
		return
	if hit(h.game,h.mouse)>=0: Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND)
	if not opened:
		if h.game.north.browsing: gears.row(h,gears.box(self,h.game))
		if rollers.sling_ready(h.game): rollers.sling(h)
		if rollers.visible_on_map(h.game):
			rollers.tray(h)
			if rollers.air_visible(h.game.state): rollers.air_row(h,rollers.AIR_TRAY)
		return
	var s = h.game.state
	var id := active_id(h.game)
	forecasts(h.game,id)
	h.panel(32,105,510,extent(s),h.INK,h.GOLD,16)
	gears.row(h,gears.box(self,h.game))
	if rollers.air_visible(s): rollers.air_row(h,rollers.air_box(extent(s)))
	if rollers.unlocked(s): rollers.row(h,rollers.box(extent(s)))
	h.label(52,141,"Brass production",24,h.WHITE,true)
	h.label(295,140,"%.1f rpm   •   %s/turn"%[s.speed*s.ratio(s.drive)*60/TAU,h.amount(s.yield_per_turn())],16,h.MINT,false,226)
	var note := "Twin stamps 75% more per turn and slows the shaft."
	if s.levels[1]: note = "Drag the balance down to automate the press"
	if s.press_cam: note = "Auto   •   "+bank_name(s.bank_stop())+"   •   Choose a die for manual control"
	if s.early_press():
		note = "Forge your first gear at the city press [D]"
		if gears.early(s): note = "Drag the bridge gear to compare both workshops"
	h.label(52,168,note,16,h.WHITE)
	var title_line := "Choose more brass per second or more rpm for faster lifts"
	if id!=-1:
		var name: String = s.North.NAMES[s.north_site] if id==-2 else s.job_name(id)
		title_line = name+"   •   Finish time and brass left"
	h.label(52,193,title_line,15,h.FAINT,false,468)
	for i in 4:
		var fast := i%2==1
		var twin := i>=2
		var active: bool = not s.press_cam and twin==s.twin_press and fast==s.drive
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
	if press_view.accessible(h.game):
		h.panel(51,355,145,54,h.PANEL,h.GOLD,12)
		h.label(51,388,"Tune press [D]",16,h.GOLD,true,145)
		h.label(201,378,"Drag Wind ↓" if s.spring_unlocked() else "Wind [Space]",16,h.WHITE,false,159)
		h.label(201,400,"%.2f turns left"%(s.reserve*s.charge_angle()/TAU),15,h.FAINT,false,159)
	else:
		h.label(52,378,"Drag Wind down to choose spring gears" if s.spring_unlocked() else "Space winds one stroke",16,h.WHITE)
		h.label(52,400,"%.2f turns of spring power left"%(s.reserve*s.charge_angle()/TAU),15,h.FAINT)
	h.panel(367,359,154,46,h.PANEL,h.GOLD if s.wind_slots() else h.EDGE,12)
	var action := "Fill spring" if s.wind_slots() else "Winding…" if s.queued_winds else "Spring full"
	if s.spring_burst: action = "Burst engaged"
	h.label(367,388,action,16,h.GOLD,false,154)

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
	var tip := "Drag right to invest   •   Income gain without spring power"
	if s.dock_routes():
		heading = "Skyport   •   Gearmill 4 or Brassworks 2"
		tip = ("Mill adds torque" if s.spring_unlocked() else "Mill unlocks Burst")+"   •   Press saves %d brass on the jack"%s.JACK_PRICE
	elif s.bell_routes() and s.separate_bearing(): tip = "One press lends Skyport rollers   •   Four make a set"
	elif s.bell_routes(): tip = "Skyport 3 for income   •   Brassworks 4 for free bearings"
	h.label(52,441,heading,18,h.GOLD,true,468)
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

# The balance opens the full ledger on a tap. Pull down for a direct
# comparison at the current gear ratio, leaving the world in view.
const CANCELLED := -2
const SELECT := 9
var pick := Vector2.ZERO
var anchor := Vector2.ZERO
var savings := Vector2.ZERO
var savings_key := []
var savings_until := 0

func selecting() -> bool:
	return pressed==SELECT

func die_hit(g,p: Vector2) -> bool:
	if p.y<110 or p.y>704 or g.north.browsing or g.region or not g.state.levels[1] or g.zoom>5. or g.roof_focused: return false
	var press = g.island.press
	if not is_instance_valid(press.frame) or not press.frame.is_visible_in_tree(): return false
	if p.distance_to(g.screen_point(press.frame.to_global(Vector3(0,.84,.36))))>510./g.zoom: return false
	for rect in g.hud.hits.values():
		if rect.has_point(p): return false
	# Confirm the press is in front of any tower under the cursor.
	var hit: Vector3 = preload("res://orbit_pick.gd").new().pick(g.island,g.camera,p)
	var local: Vector3 = press.frame.to_local(hit)
	if press.jig.bed.visible and local.z>.41 and local.z<=.476 and absf(local.x-press.jig.CENTER.x)<=.106 and local.y>=.544 and local.y<=1.33: return true
	if absf(local.x)<.36 and local.y>=.345 and local.y<=.535 and local.z>=.36 and local.z<=.415: return true
	return absf(local.x)<.31 and local.y>=.56 and local.y<=1.32 and local.z>=.25 and local.z<=.41

func begin_selector(p: Vector2, world := false, track := false):
	tuning = track
	tuned_key.clear()
	pressed = SELECT
	opened = false
	pick = p
	anchor = Vector2(clampf(start.x,318,962),start.y+58)
	# Keep the yoke and both dies visible while the player compares them.
	if world: anchor.y = 18 if start.y>=400 else 430
	stamp.clear()
	savings_key.clear()

func choice(twin: bool) -> Rect2:
	return Rect2(anchor+Vector2(6 if twin else -294,40),Vector2(288,122))

func drop(g,p: Vector2):
	if start.distance_to(p)<18: return
	var step := tune_at(p)
	if step>=0 and g.state.set_bank(step):
		g.play_sound(g.SEAT)
		g.save()
		return
	for twin in [false,true]:
		if not choice(twin).has_point(p) or (not g.state.press_cam and twin==g.state.twin_press): continue
		fit_die(g,twin)
		return
	if g.state.levels[1]:
		for cam in range(1,4):
			if cam_box(cam).has_point(p) and g.state.set_press_cam(cam):
				g.play_sound(g.SEAT)
				g.save()
				return

func fit_die(g,twin: bool):
	g.state.twin_press = twin
	if g.state.bench_choice() or not g.state.levels[1]:
		var mode := "Twin" if twin else "Single"
		var drag := "More drag" if twin else "Less drag"
		g.hud.notify("%s   •   %s brass per turn   •   %s"%[mode,g.hud.amount(g.state.yield_per_turn()),drag])
	g.play_sound(g.SHIFT)
	g.save()

func save_times(s,target: Array):
	if not target: return
	var key := [target,s.drive,s.queued_winds,s.brass>=target[1]]
	if savings_key==key and Time.get_ticks_msec()<savings_until: return
	savings_key = key
	savings_until = Time.get_ticks_msec()+350
	for i in 2:
		var trial = s.simulation_copy()
		trial.twin_press = i==1
		savings[i] = trial._wait_for_price(target[1])

var fork_times: Array[Vector2] = []
var fork_output: Array[Vector2] = []

func compare_fork(s, pick := -1):
	var fast: bool = s.drive if pick<0 else pick==1
	var key := ["Sunwheel",fast,s.levels[0],s.levels[1],s.drive,s.queued_winds,s.brass>=s.cost(0),s.brass>=s.cost(1)]
	if savings_key==key and Time.get_ticks_msec()<savings_until: return
	savings_key = key
	savings_until = Time.get_ticks_msec()+350
	fork_times.clear()
	fork_output.clear()
	for option in (5 if s.levels[1] else 2):
		var row := Vector2(INF,INF)
		for site in 2:
			var trial = s.simulation_copy()
			if option<2: trial.twin_press = option==1
			else: trial.set_press_cam(option-1)
			trial.shift(fast)
			if not s.levels[1]: fork_output.append(trial.bench_output(site,fast))
			if trial.buy(site) or trial.plan_workshop(site):
				row[site] = trial.workshop_elapsed(site).y
		fork_times.append(row)

func fork_line(h,option: int) -> String:
	var row := fork_times[option]
	if not row.is_finite(): return "Check drive"
	return "Mill %s  •  Press %s"%[h.duration_text(row.x).replace(" ",""),h.duration_text(row.y).replace(" ","")]

func draw_selector(h):
	var g = h.game
	var s = g.state
	var id := active_id(g)
	var target := []
	var heading := "Compare dies"
	var fork: bool = id==-1 and (s.dock_routes() or s.bench_choice() or (s.levels[1]>0 and s.sunwheel_choice()))
	if fork:
		compare_fork(s)
		heading = "Open Sunwheel   •   Gearmill 3 or Brassworks 2"
		if s.dock_routes(): heading = "Time to build   •   Gearmill 4 or Brassworks 2"
		elif s.bench_choice():
			heading = "Time to build   •   Gearmill 2 or Brassworks %d"%(s.levels[1]+1)
	elif id==-1:
		target = reserve_target(s)
		save_times(s,target)
		if target: heading = "%s   •   %s brass"%[target[0],h.amount(target[1])]
	else:
		forecasts(g,id)
		heading = s.North.NAMES[s.north_site] if id==-2 else s.job_name(id)
		if id in [0,1,2]: heading += " "+str(s.levels[id]+1)
	Input.set_default_cursor_shape(Input.CURSOR_DRAG)
	h.draw_line(start,pick,h.GOLD,2,true)
	var map: bool = g.north.browsing
	var origin := MAP if map else CITY
	if origin.has_point(start): balance_header(h,map)
	else: h.draw_circle(start,6,h.GOLD)
	h.panel(anchor.x-304,anchor.y,608,442 if tuning else 346 if s.levels[1] else 202,h.INK,h.EDGE,16)
	h.label(anchor.x-294,anchor.y+27,heading+"   •   "+("Speed" if s.drive else "Torque"),18,h.WHITE,true,588)
	var hint := "Drag to choose   •   Release outside to cancel"
	for i in 2:
		var twin := i==1
		var box := choice(twin)
		var x := box.position.x
		var y := box.position.y
		var quote: Vector2 = s.press_forecast(twin,s.drive)
		var hovered := box.has_point(pick)
		var active: bool = not s.press_cam and twin==s.twin_press
		var tint: Color = h.GOLD if hovered else h.MINT if active else h.EDGE
		h.panel(x,y,288,122,h.PANEL,tint,11)
		var name := "Twin" if twin else "Single"
		if hovered:
			hint = ("Keep " if active else "Release to fit ")+name+"   •   Esc cancels"
			h.draw_circle(Vector2(x+266,y+99),7,h.GOLD)
			h.draw_circle(Vector2(x+266,y+99),3,h.INK)
		h.label(x+15,y+25,name+("   •   Fitted" if active else ""),18,h.MINT if active else h.WHITE,true)
		h.label(x+15,y+50,"+75% per turn" if twin else "Less friction",16,h.FAINT)
		h.label(x+15,y+77,"%s brass/s   •   %.1f rpm"%[h.amount(quote.x),quote.y],17,h.WHITE)
		var line := "Shaft stopped" if quote.y==0 else "No lift ordered"
		if id!=-1:
			var k: int = i*2+int(s.drive)
			line = "Done in %s   •   %s left"%[h.duration_text(times[k]),h.balance(balances[k])] if is_finite(times[k]) else "Check load and coupling"
		elif fork: line = fork_line(h,i)
		elif target and is_finite(savings[i]):
			line = "Ready to build" if not savings[i] else "Funded in "+h.duration_text(savings[i])
		h.label(x+15,y+104,line,16,h.GOLD,true)
		# Each miniature ram follows the actual output shaft, even at rest.
		var height := 9.*(1.-cos(h.brass_phase()))
		h.draw_rect(Rect2(x+222,y+49,50,4),h.FAINT)
		for j in i+1:
			var px := x+238 if not twin else x+226+j*23
			h.draw_rect(Rect2(px+6,y+10,6,29-height),h.FAINT)
			h.draw_rect(Rect2(px,y+39-height,18,10),h.MINT if j else h.GOLD)
	if s.levels[1]: hint = draw_cams(h,id,hint,fork)
	if tuning: draw_track(h,id,hint)
	else: h.label(anchor.x-294,anchor.y+(332 if s.levels[1] else 188),hint,16,h.WHITE,false,588)

const CAM_NAMES := ["Manual","Lift first","Bank 1×","Bank 1½×"]

func cam_box(cam: int) -> Rect2:
	return Rect2(anchor+Vector2(-294+(cam-1)*198,224),Vector2(192,82))

func draw_cams(h,id: int,hint: String,fork: bool) -> String:
	var s = h.game.state
	h.label(anchor.x-294,anchor.y+188,"Auto   •   Twin while saving, Single once the reserve is full",17,h.WHITE,true,588)
	var detail := "Reserve uses the most expensive active lift   •   No brass spent"
	if fork: detail = "Mill adds torque   •   Press earns more brass and counts toward Skyport"
	h.label(anchor.x-294,anchor.y+211,detail,15,h.FAINT,false,588)
	var price: int = s.press_cost()
	for cam in range(1,4):
		var box := cam_box(cam)
		var x := box.position.x
		var y := box.position.y
		var active: bool = cam==s.press_cam and s.bank_quarters==4
		var hover := box.has_point(pick)
		var color: Color = h.GOLD if hover else h.MINT if active else h.EDGE
		h.panel(x,y,192,82,h.PANEL,color,11)
		if hover: hint = "Release for "+CAM_NAMES[cam]+"   •   Stays active across lifts"
		var name: String = CAM_NAMES[cam]
		if active: name += "   •   On"
		h.label(x,y+23,name,17,h.MINT if active else h.WHITE,true,192)
		var goal: String = ["","Switch at payment","Save the lift price","Save 150% of price"][cam]
		if price and cam>1:
			var mark := price if cam==2 else price+ceili(.5*price)
			goal = "Switch at "+h.amount(mark)
		h.label(x,y+46,goal,15,h.FAINT,false,192)
		var estimate := fork_line(h,cam+1) if fork else "Twin until a lift starts"
		if id!=-1:
			var k := 3+cam
			estimate = "%s   •   %s left"%[h.duration_text(times[k]),h.balance(balances[k])] if is_finite(times[k]) else "Check drive"
		h.label(x,y+68,estimate,15,h.GOLD,false,192)
	return hint

func bank_name(step: int) -> String:
	match step:
		-1: return CAM_NAMES[0]
		0: return CAM_NAMES[1]
		4: return CAM_NAMES[2]
		6: return CAM_NAMES[3]
	return "Bank %d%%"%(step*25)

# Extend the balance pull past the three presets to tune the changeover.
# Keep the track fixed for the drag, even if a lift finishes under it.
var tuning := false
var tuned_key := []
var tuned_until := 0
var tuned_line := ""
var tuned_balance := INF

func mark(step: int) -> Vector2:
	return anchor+Vector2(-246+82*step,367)

func tune_at(p: Vector2) -> int:
	if not tuning or absf(p.y-mark(0).y)>32: return -1
	var step := roundi((p.x-mark(0).x)/82.)
	return step if step in range(7) else -1

func tune_quote(h,id: int,step: int) -> String:
	var s = h.game.state
	var key := [id,step,s.drive,s.queued_winds,s.planned_job(),s.jobs.keys(),s.press_cost(),s.projects.duplicate(),s.levels.duplicate()]
	if key==tuned_key and Time.get_ticks_msec()<tuned_until: return tuned_line
	tuned_key = key
	tuned_until = Time.get_ticks_msec()+180
	var trial = s.simulation_copy()
	trial.set_bank(step)
	tuned_balance = INF
	if id<0:
		tuned_line = "Twin while saving   •   Switch at %d%% of the lift price"%(step*25)
		return tuned_line
	var finish: float = trial.workshop_elapsed(id).y if id<4 else trial.lift_path(trial,id).finish
	tuned_line = "Check load and coupling"
	if not is_finite(finish): return tuned_line
	if (s.jobs.size()==1 and s.planned_job()<0) or (not s.jobs and s.pair_mode<0):
		tuned_balance = trial.brass
	tuned_line = "Finish %s   •   %s brass left"%[h.duration_text(finish),h.balance(trial.brass)]
	if trial.jobs or trial.planned_job()>=0: return tuned_line
	var next := reserve_target(trial)
	if next:
		var funds: float = finish+trial._wait_for_price(next[1])
		if is_finite(funds):
			tuned_line = "Finish %s   •   %s funded in %s"%[h.duration_text(finish),next[0],h.duration_text(funds)]
	return tuned_line

func draw_track(h,id: int,hint: String):
	var s = h.game.state
	var selected := tune_at(pick)
	var step := selected
	for cam in range(1,4):
		if cam_box(cam).has_point(pick): step = [0,0,4,6][cam]
	var text := "Slide here to set the reserve   •   % of lift price"
	if step>=0:
		text = tune_quote(h,id,step)
		var price: int = s.press_cost()
		if not price and s.planned_job()>=0: price = s.lift_price(s.planned_job())
		var threshold := ceili(price*step*.25)
		hint = "Release for "+bank_name(step)
		if not step: hint += "   •   Single during lifts"
		elif tuned_balance<threshold: hint += "   •   Twin through this lift"
		elif price: hint += "   •   Single at %d brass"%threshold
	h.label(anchor.x-294,anchor.y+332,text,16,h.WHITE,true,588)
	h.draw_line(mark(0),mark(6),h.EDGE,5,true)
	for i in 7:
		var p := mark(i)
		var fitted: bool = s.bank_stop()==i
		var tint: Color = h.GOLD if i==step else h.MINT if fitted else h.FAINT
		h.draw_circle(p,11 if i==step or fitted else 6,tint)
		if fitted: h.draw_circle(p,5,h.INK)
		h.label(p.x-40,p.y+29,"%d%%"%(i*25),15,tint,false,80)
	h.label(anchor.x-294,anchor.y+426,hint,16,h.WHITE,false,588)
