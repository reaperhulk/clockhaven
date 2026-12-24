extends RefCounted
## The city owns one bearing set. The drag compares the same lift
## with and without it, including any extra wait to pay for that lift.
var held := false
var origin := Vector2.ZERO
var pointer := Vector2.ZERO
var prices := {}
var last_hover := 0
var until := 0

func unlocked(s) -> bool:
	if s.complete(5): return s.race_socket(1) or s.race_socket(2)
	return s.region_open(3)

func ready(s) -> bool:
	if s.bearing_site==5 and not s.complete(5): return false
	return s.bearing_site!=0 or s.brass>=s.race_price()

const TRAY := Rect2(891,110,356,63)

func visible_on_map(g) -> bool:
	return g.north.browsing and not g.north.detail and unlocked(g.state) and g.state.north[9]!=3

func phase(s,site: int) -> float:
	if site in [1,2]: return -s.shafts[4]*s.North.tool_ratio(site)
	return s.shafts[site-1] if site else 0.

func assignment(site: int) -> String:
	return ["","Forge   •   Faster lifts","Mint   •   More brass"][site] if site in [1,2] else "Forge or Mint"

func tray(h):
	var s = h.game.state
	var site: int = s.bearing_site
	var line := "Drag to fit   •   %d brass"%s.race_price()
	if site==5: line = "Fitted to Meridian"
	elif site: line = "Drag to transfer   •   "+s.REGIONS[site]
	elif not s.race_price(): line = "Made at Brassworks   •   Drag to fit"
	elif not ready(s): line = "Need %d more brass"%ceili(s.race_price()-s.brass)
	var title := "Bearings   •   Half lift friction"
	if s.complete(5):
		title = "Bearings   •   "+assignment(site)
		if site: line = "Drag to compare   •   Free transfer"
	var color: Color = h.GOLD if ready(s) else h.FAINT
	h.panel(TRAY.position.x,TRAY.position.y,TRAY.size.x,TRAY.size.y,h.INK,color,15)
	bearing(h,Vector2(929,141),phase(s,site))
	h.label(967,136,title,17,h.WHITE,true)
	h.label(967,159,line,16,color)

func box(h: int) -> Rect2:
	return Rect2(51,105+h-68,470,58)

func bearing(h,p: Vector2,angle: float):
	h.draw_circle(p,22,h.GOLD)
	h.draw_circle(p,19,h.INK)
	h.draw_circle(p,10,h.MINT)
	h.draw_circle(p,7,h.INK)
	# A fixed outer race and a driven inner race of radius 10.
	for i in 8:
		var a := angle*10./29.+i*TAU/8.
		h.draw_circle(p+Vector2.from_angle(a)*14.5,3.6,h.WHITE)
	h.draw_circle(p+Vector2.from_angle(angle)*8.5,1.6,h.GOLD)

func row(h,area: Rect2):
	var s = h.game.state
	var site: int = s.bearing_site
	var y := area.position.y
	var available := ready(s)
	h.panel(51,y,470,58,h.PANEL,h.GOLD if available else h.EDGE,12)
	bearing(h,Vector2(85,y+29),phase(s,site))
	var title := "Roller bearings   •   %d brass"%s.race_price()
	var help := "Drag to a lift   •   Halve friction   •   Move for free"
	if site:
		title = "Bearings   •   "+s.REGIONS[site]
		help = "Half friction until the Sun rises" if site==5 else "Drag to transfer   •   One lift gets half friction"
	elif not s.race_price():
		title = "Bearings   •   Made at Brassworks"
	elif not available:
		help = "Save %d more   •   One lift gets half friction"%ceili(s.race_price()-s.brass)
	if s.complete(5):
		if site: title = "Bearings   •   "+assignment(site)
		if available: help = "Drag to choose faster lifts or more brass"
		else: help = "Save %d more for the Forge or Mint"%ceili(s.race_price()-s.brass)
	h.label(118,y+24,title,17,h.GOLD,true)
	h.label(118,y+46,help,15,h.MINT if available else h.FAINT)

func projection(g,site: int) -> Vector2:
	var p: Vector2 = g.screen_point(g.region_point(site))
	if g.region==site and not g.north.browsing: p = g.rim_center()
	return p.clamp(Vector2(162,196),Vector2(1118,640))

func socket(g,site: int) -> Vector2:
	if site in [1,2]:
		if g.north.browsing and not g.north.detail and g.state.race_socket(site):
			var anchor: Vector2 = g.north.tool_point(g,site)
			anchor = anchor.clamp(Vector2(192,188),Vector2(1088,597))
			if g.state.race_socket(3-site):
				var opposite: Vector2 = g.north.tool_point(g,3-site)
				var x := clampf(opposite.x,192,1088)
				if absf(x-anchor.x)<384:
					var mid := clampf((x+anchor.x)*.5,384,896)
					anchor.x = mid+(-192 if anchor.x<x or (anchor.x==x and site==1) else 192)
			elif absf(anchor.x-(329 if site==2 else 951))<384:
				anchor.x = 567 if site==1 else 713
			return anchor
		return Vector2(329 if site==1 else 951,350)
	var p := projection(g,site)
	if site==5 or not (g.state.race_socket(3) and g.state.race_socket(4)): return p
	var other := projection(g,7-site)
	if absf(p.x-other.x)<310 and absf(p.y-other.y)<182:
		var mid := clampf((p.x+other.x)*.5,320,960)
		var left := p.x<other.x or (p.x==other.x and site==3)
		p.x = mid+(-156 if left else 156)
	return p

func target(g,p: Vector2) -> int:
	for site in ([1,2] if g.state.complete(5) else [3,4,5]):
		if not g.state.race_socket(site): continue
		var center := socket(g,site)
		if site<=2 and Rect2(center+Vector2(-180,54),Vector2(360,136)).has_point(p): return site
		if center.distance_to(p)<=55 or Rect2(center+Vector2(-148,54),Vector2(296,62)).has_point(p): return site
	return 0

func begin(g,p: Vector2):
	if not ready(g.state): return
	held = true
	origin = p
	pointer = p
	until = 0

func input(g,event) -> bool:
	if not held: return false
	if not unlocked(g.state):
		held = false
		return true
	if event is InputEventMouseMotion: pointer = event.position
	if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE: held = false
	if event is InputEventMouseButton:
		if event.button_index!=MOUSE_BUTTON_LEFT: held = false
		elif not event.pressed:
			held = false
			var site := target(g,event.position)
			if event.position.distance_to(origin)>24 and g.state.fit_race(site):
				g.island.districts.sync_collar(site if site>=3 else 0)
				g.play_sound(g.SEAT)
				g.save()
	return true

func finish(s,site: int,destination: int) -> float:
	var trial = s.simulation_copy()
	if destination and destination!=trial.bearing_site and not trial.fit_race(destination): return INF
	var id := site+3
	if not trial.jobs.has(id) and trial.order!=site:
		if trial.planned_job()>=0 or not trial.stage(site,1): return INF
	return trial.lift_path(trial,id).finish

func advice(h,site: int,hover: int) -> String:
	var s = h.game.state
	var active: bool = s.jobs.has(site+3) or s.order==site
	if s.bearing_site==site and (not active or not hover or hover==site): return "Fitted   •   Half friction"
	if hover and hover!=site and not active: return "Idle"
	if not s.jobs.has(site+3) and s.planned_job()>=0 and s.order!=site: return "Next lift   •   Half friction"
	var before := finish(s,site,0)
	var after := finish(s,site,hover if hover else site)
	if not is_finite(after): return "Check torque and coupling"
	var first: String = h.duration_text(before) if is_finite(before) else "Stopped"
	return "%s  →  %s   •   %s"%[first,h.duration_text(after),"Active" if s.jobs.has(site+3) else "Planned" if s.order==site else "Reduction"]

func draw(h):
	var g = h.game
	var s = g.state
	Input.set_default_cursor_shape(Input.CURSOR_DRAG)
	var hover := target(g,pointer)
	var refresh := Time.get_ticks_msec()>=until or last_hover!=hover
	last_hover = hover
	if refresh: until = Time.get_ticks_msec()+350
	if s.complete(5):
		draw_north(h,hover,refresh)
		return
	for site in [3,4,5]:
		if not s.race_socket(site): continue
		var p := socket(g,site)
		var color: Color = h.MINT if site==hover or site==s.bearing_site else h.GOLD
		var machine: Vector2 = g.screen_point(g.region_point(site))
		if Rect2(0,0,1280,800).has_point(machine) and machine.distance_to(p)>55:
			h.draw_line(p.move_toward(machine,48),machine,color,2,true)
		h.ring(p,48,color)
		if refresh or not prices.has(site): prices[site] = advice(h,site,hover)
		h.panel(p.x-148,p.y+54,296,62,h.INK,color,12)
		h.label(p.x-148,p.y+79,s.REGIONS[site]+"   •   "+s.job_name(site+3),17,color,true,296)
		h.label(p.x-148,p.y+102,prices[site],15,h.WHITE,false,296)
	var title := "Move bearings for free" if s.bearing_site else "Fit for %d brass"%s.race_price()
	if not s.bearing_site and not s.race_price(): title = "Fit the Brassworks bearings for free"
	if hover and hover!=s.bearing_site:
		title = "Move to "+s.REGIONS[hover] if s.bearing_site else "Fit to %s   •   %d brass left"%[s.REGIONS[hover],floori(s.brass-s.race_price())]
	h.panel(241,29,798,49,h.INK,h.GOLD,12)
	h.label(241,60,title+"   •   Times include funding   •   Esc cancels",17,h.WHITE,false,798)
	h.label(321,103,"Before   →   After fitting   •   Drop on a ring or its label",16,h.WHITE,false,638)
	bearing(h,pointer,0.)

func northern_quote(h,site: int) -> Array:
	var trial = h.game.state.simulation_copy()
	if trial.bearing_site!=site and not trial.fit_race(site): return ["","",""]
	var rate := "%s brass/s   •   %.2f rpm"%[h.amount(trial.branch_rate()),trial.equilibrium_speed(trial.drive,trial.stall_torque(),1.)*trial.ratio(trial.drive)*60/TAU]
	var result := "Steady output without winding"
	var next := ""
	if trial.north_site>=0:
		var job: int = trial.north_site
		var name: String = trial.North.NAMES[job]
		var seconds: float = trial.north_elapsed()
		result = "%s in %s   •   %s left"%[name,h.duration_text(seconds),h.amount(trial.brass)] if is_finite(seconds) else name+" stopped   •   Check drive"
		if is_finite(seconds) and trial.North.ready(trial,job):
			var price: int = trial.North.price(trial,job)
			var stage: String = trial.North.STAGES[trial.north[job]]
			if trial.North.can_balance(trial,job):
				price += trial.North.weight_price(trial,job)
				stage += " + weight"
			next = "%s   •   %s"%[stage,"Ready" if trial.brass>=price else h.amount(ceili(price-trial.brass))+" short"]
	return [rate,result,next]

func draw_north(h,hover: int,refresh: bool):
	var g = h.game
	var s = g.state
	var cost := "Move free" if s.bearing_site else "Made at Brassworks" if not s.race_price() else "%d brass"%s.race_price()
	h.panel(241,29,798,66,h.INK,h.GOLD,12)
	h.label(241,56,"One set of bearings   •   "+cost+"   •   Drop on a ring or card",18,h.WHITE,true,798)
	h.label(241,80,"Rates exclude winding   •   Lift forecasts include stored winds   •   Esc cancels",15,h.MINT,false,798)
	for site in [1,2]:
		var p := socket(g,site)
		var open: bool = s.race_socket(site)
		var color: Color = h.FAINT if not open else h.MINT if site==hover or site==s.bearing_site else h.GOLD
		if open and g.north.browsing and not g.north.detail:
			var point: Vector2 = g.north.tool_point(g,site)
			if Rect2(0,0,1280,800).has_point(point) and point.distance_to(p)>12:
				h.draw_line(p.move_toward(point,48 if point.distance_to(p)>48 else 0),point,color,2,true)
				h.draw_circle(point,5,color)
		h.ring(p,48,color)
		if refresh or not prices.has(site):
			prices[site] = northern_quote(h,site) if open else ["Light the "+s.North.NAMES[site]+" beacon to fit","",""]
		h.panel(p.x-180,p.y+54,360,136,h.INK,color,12)
		var status := "   •   Fitted" if site==s.bearing_site else ""
		h.label(p.x-180,p.y+79,assignment(site)+status,17,color,true,360)
		h.label(p.x-180,p.y+102,"Halve line and lift friction" if site==1 else "Emboss each Mint blank   •   More drag",16,h.WHITE,false,360)
		h.label(p.x-180,p.y+128,prices[site][0],16,color,true,360)
		h.label(p.x-180,p.y+151,prices[site][1],15,h.WHITE,false,360)
		h.label(p.x-180,p.y+174,prices[site][2],15,color,true,360)
	bearing(h,pointer,0.)
