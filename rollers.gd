extends RefCounted
## The city owns one bearing set. The drag compares the same lift
## with and without it, including any extra wait to pay for that lift.
var held := false
const RETURN_JACK := Rect2(459,98,362,41)
var borrowing := false
var income := ""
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
	elif s.lends_race(): line = "Drag to return or transfer" if site else "Skyport rollers   •   Drag to borrow"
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
	if s.lends_race():
		title = "Skyport rollers   •   "+(s.REGIONS[site] if site else "Borrow free")
		help = "Drag to return or move   •   Jack runs slower" if site else "Drag to halve lift friction   •   Slows the jack"
		if site==5: help = "Locked in Meridian until the Sun rises"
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
	if not shipping and g.state.jack_loan and RETURN_JACK.has_point(p): return -1
	for site in ([1,2] if g.state.complete(5) else [3,4,5]):
		if not g.state.race_socket(site): continue
		var center := socket(g,site)
		if shipping:
			if not manifest.has(site): continue
			center = air_socket(g,site)
			if p.distance_to(center)<=48 or air_choice(center,true).has_point(p) or air_choice(center,false).has_point(p): return site
			continue
		if site<=2 and Rect2(center+Vector2(-180,54),Vector2(360,136)).has_point(p): return site
		if center.distance_to(p)<=55 or Rect2(center+Vector2(-148,54),Vector2(296,62)).has_point(p): return site
	return 0

# Air freight uses the same district sockets as bearings. The manifest
# binds the press to this lift so a late release cannot buy a later one.
const AIR_TRAY := Rect2(33,110,356,63)
var shipping := false
var manifest := {}

func air_visible(s) -> bool:
	if not s.deployment_ready(0): return false
	for id in s.jobs:
		if id>=6 and (s.airlift_cost(id-3) or s.jobs[id].has("flight") or s.jobs[id].get("airlift",false)): return true
	return false

# The ship and the lift-side sling both open the same live freight comparison.
const SLING_HEIGHT := 68

func sling_box(g) -> Rect2:
	var area: Rect2 = g.hud.torque_panel()
	var box := Rect2(area.position.x,area.end.y-SLING_HEIGHT+6,area.size.x,SLING_HEIGHT-6)
	# Cloudspire's bridge enters from the left. Leave the hub and both
	# fork handles accessible after a pan or a change of camera angle.
	var line = g.island.districts.lines[g.region]
	var hub: Vector2 = g.screen_point(line.origin)
	var first: Vector2 = g.screen_point(line.ports[0])
	var second: Vector2 = g.screen_point(line.ports[1])
	for spot in [box.position,Vector2(23,632),Vector2(956,632),Vector2(956,109)]:
		box.position = spot
		var occupied := box.grow(48)
		if not occupied.has_point(hub) and not occupied.has_point(first) and not occupied.has_point(second): break
	return box

func sling_ready(g) -> bool:
	return g.region>=3 and g.state.couplings[g.region-1]!=0 and not g.north.browsing and not g.inspecting and not g.connected_drag \
		and not (g.flight and g.flight.is_running()) and g.state.airlift_cost(g.region)>0

func sling(h):
	var g = h.game
	var cost: int = g.state.airlift_cost(g.region)
	var area := sling_box(g)
	var p := area.position
	h.panel(p.x,p.y,area.size.x,area.size.y,h.INK,h.GOLD,14)
	weight(h,p+Vector2(32,30))
	h.label(p.x+61,p.y+25,"Drag counterweight",17,h.GOLD,true)
	h.label(p.x+61,p.y+47,"Free gears or %d brass"%cost,15,h.WHITE)

# A ship picked up before any district order carries a route, never a
# live counterweight. Keep the original project and drive until release.
var booking := {}
var booking_speed := false
var booking_quotes := {}

func booking_limit(g,site: int) -> int:
	var s = g.state
	if not s.jobs.is_empty() or not g.map_buildable(site): return 0
	return 1+s.heavy_step(site,s.PROJECTS[site-1].size())

func booking_valid(g) -> bool:
	if not in_city(g) or booking_speed!=g.state.drive or not g.state.deployment_ready(0): return false
	for site in booking:
		if booking[site]!=g.state.projects[site-1] or not booking_limit(g,site): return false
	return true

# Compare with the drum at the heavy project. Earlier Tideforge
# lifts add motor torque, and a temporary wind may expire en route.
func booking_capacity(s,site: int,pair: int,limit: int) -> float:
	var trial = s.simulation_copy()
	trial.projects[site-1] = limit-1
	trial.reserve = 0.
	return trial.drum_capacity(site,pair)

func booking_cell(g,site: int,pair: int,paid: int) -> Rect2:
	var pos := cast_box(g,site).position
	return Rect2(pos.x+122+paid*132,pos.y+88+(pair-1)*47,128,43)

func booking_drop(g,p: Vector2) -> Vector3i:
	if not booking_valid(g): return Vector3i.ZERO
	for site in booking:
		var box := cast_box(g,site)
		if not Rect2(box.position,Vector2(394,221)).has_point(p): continue
		for pair in [1,2]:
			for paid in 2:
				if booking_cell(g,site,pair,paid).has_point(p): return Vector3i(site,pair,paid)
		return Vector3i.ZERO
	# A direct fit on a gear takes the weight along with it.
	if p.y<105 or p.y>704: return Vector3i.ZERO
	for site in booking:
		var pair: int = g.hud.bridge_part(p,site)
		if pair>0: return Vector3i(site,pair,1)
	return Vector3i.ZERO

func book_flight(g,p: Vector2):
	var pick := booking_drop(g,p)
	if not pick.x: return
	var s = g.state
	var limit := booking_limit(g,pick.x)
	var kind: int = s.Supply.AIRSHIP if pick.z else s.Supply.NONE
	var route: Dictionary = s.district_path(pick.x,pick.y,limit,kind)
	if not is_finite(route.get("finish",INF)):
		g.hud.notify("Would stall   •   No orders placed")
		return
	if s.start_district(pick.x,pick.y,limit,kind):
		g.island.sample_builds(s)
		g.hud.notify(s.PROJECTS[pick.x-1][limit-1]+("   •   Airlift reserved" if pick.z else "   •   Gears only"))
		g.play_sound(g.LATCH)
		g.save()

func draw_booking(h):
	var g = h.game
	var s = g.state
	var pick := booking_drop(g,pointer)
	h.panel(140,14,1000,84,h.INK,h.GOLD,15)
	if not booking_valid(g):
		h.label(140,64,"Drive or orders changed   •   Pick up the ship again",20,h.GOLD,true,1000)
		return
	var refresh := Time.get_ticks_msec()>=until
	if refresh: until = Time.get_ticks_msec()+500
	var title := "Skyport   •   %s drive   •   Faster time per pair in green"%("Speed" if s.drive else "Torque")
	var over_panel := pointer.y<105
	var hint := "Drop on a gear pair for an airlift or choose a time below   •   Esc cancels"
	for site in booking:
		var limit := booking_limit(g,site)
		var name: String = s.PROJECTS[site-1][limit-1]
		var fee: int = s.freight_price(s.PROJECT_COSTS[site-1][limit-1])
		var base := 0
		for step in range(s.projects[site-1],limit): base += int(s.PROJECT_COSTS[site-1][step])
		var pos := cast_box(g,site).position
		var x := pos.x
		var y := pos.y
		var edge: Color = h.GOLD if pick.x==site else h.MINT
		var line = g.island.districts.lines[site]
		for pair in [1,2]:
			var path: PackedVector2Array = h.pair_outline(line,pair-1)
			h.draw_polyline(path,h.INK,6,true)
			h.draw_polyline(path,h.GOLD if pick==Vector3i(site,pair,1) else h.MINT,2,true)
		over_panel = over_panel or Rect2(pos,Vector2(394,221)).has_point(pointer)
		h.panel(x,y,394,221,h.INK,edge,16)
		h.label(x,y+27,s.REGIONS[site]+"   •   "+name,19,edge,true,394)
		var count: int = limit-s.projects[site-1]
		var scope: String = name if count==1 else s.job_name(site+3)+" through "+name
		h.label(x,y+51,"%d lift%s   •   %d brass   •   Pay at each start"%[count,"" if count==1 else "s",base],15,h.WHITE,false,394)
		h.label(x+12,y+77,"Base max",15,h.FAINT)
		h.label(x+122,y+77,"Gears only",15,h.WHITE,true,128)
		h.label(x+254,y+77,"Airlift +%d"%fee,15,h.WHITE,true,128)
		for pair in [1,2]:
			h.label(x+12,y+106+(pair-1)*47,h.PAIRS[pair-1],16,h.WHITE)
			for paid in 2:
				var key := Vector3i(site,pair,paid)
				if refresh or not booking_quotes.has(key):
					booking_quotes[key] = s.district_path(site,pair,limit,s.Supply.AIRSHIP if paid else s.Supply.NONE)
			var gears: Dictionary = booking_quotes[Vector3i(site,pair,0)]
			if not gears.has("capacity"): gears.capacity = booking_capacity(s,site,pair,limit)
			h.label(x+12,y+125+(pair-1)*47,"%.2f N·m"%gears.capacity,15,h.FAINT)
			var direct: float = gears.finish
			var air: float = booking_quotes[Vector3i(site,pair,1)].finish
			for paid in 2:
				var cell := booking_cell(g,site,pair,paid)
				var key := Vector3i(site,pair,paid)
				var route: Dictionary = booking_quotes[key]
				var ok := is_finite(route.finish)
				var faster: bool = route.finish+.5<(direct if paid else air)
				var tint: Color = h.CORAL if not ok else h.GOLD if key==pick else h.MINT if faster else h.WHITE
				h.panel(cell.position.x,cell.position.y,128,43,h.PANEL if pick==key else h.INK,tint,9)
				h.label(cell.position.x,cell.position.y+28,h.duration_text(route.finish) if ok else "Stalls",17,tint,true,128)
				if pick==key:
					title = "%s   •   %s   •   %d brass total"%[scope,h.PAIRS[pair-1],base+fee*paid]
					hint = "Release to order   •   "+("Pay %d freight when %s starts"%[fee,name] if paid else "No airlift or freight charge")
					if not ok: hint = "Stalls at "+route.stop+"   •   Choose another time"
					if not is_finite(direct) and is_finite(air): hint += "   •   Airlift prevents stall"
					elif is_finite(direct) and is_finite(air) and absf(air-direct)>=.5:
						hint += "   •   "+("Airlift saves " if air<direct else "Gears only save ")+h.duration_text(absf(air-direct))
		var spec: Array = s.LIFTS[site-1][limit-1]
		var load_nm: float = s.holding(maxf(spec[1],spec[3] if spec.size()>2 else 0.))
		h.label(x,y+206,"Peak load at landing   •   %.2f → %.2f N·m"%[load_nm,load_nm*.5],15,h.MINT,false,394)
	h.label(140,47,title,20,h.GOLD,true,1000)
	h.label(140,77,hint,16,h.WHITE,false,1000)
	if not pick.x and not over_panel: weight(h,pointer)

func moored(g) -> bool:
	if not in_city(g) or not g.state.deployment_ready(0): return false
	if not is_instance_valid(g.island.ship) or not g.island.ship.is_visible_in_tree(): return false
	if booking_limit(g,3) or booking_limit(g,4): return true
	for id in g.state.jobs:
		if g.state.airlift_cost(id-3): return true
	return false

func pin_ship(h):
	var g = h.game
	if g.dragging or not moored(g): return
	if g.state.jobs.is_empty():
		h.pin(g.island.ship.global_position,"Drag airship","air_cargo",true,Vector2.ZERO,0,true,0,"Plan heavy lifts")
		return
	h.pin(g.island.ship.global_position,"Drag counterweight","air_cargo",true,Vector2.ZERO,0,true,0,"Compare free gears")

func cargo_hit(g,p: Vector2) -> bool:
	if not moored(g): return false
	if g.hud.pins.get("air_cargo",Rect2()).has_point(p): return true
	if p.y<105 or p.y>704: return false
	var ship = g.island.ship
	if p.distance_to(g.screen_point(ship.global_position))>1560/g.zoom: return false
	for rect in g.hud.pins.values():
		if rect.has_point(p): return false
	var hit := preload("res://orbit_pick.gd").new().pick(g.island,g.camera,p)
	# Match the radii of the silk envelope including the raised ribs.
	return hit.is_finite() and (ship.to_local(hit)/Vector3(1.94,1.02,1.02)).length_squared()<=1.

func air_box(height: int) -> Rect2:
	return Rect2(box(height).position-Vector2(0,68),Vector2(470,58))

func weight(h,p: Vector2):
	h.ring(p,12,h.GOLD)
	h.draw_rect(Rect2(p.x-3,p.y-17,6,12),h.INK)
	for side in [-1,1]:
		h.draw_line(p+Vector2(0,-17),p+Vector2(side*15,2),h.GOLD,2,true)
	h.draw_rect(Rect2(p.x-18,p.y,36,17),h.GOLD)
	h.draw_rect(Rect2(p.x-16,p.y+2,32,13),h.INK)
	for j in 4: h.draw_rect(Rect2(p.x-13+j*7,p.y+3,5,11),h.MINT)

func air_row(h,area: Rect2):
	var s = h.game.state
	var price := 0
	var flight := INF
	for id in s.jobs:
		if s.jobs[id].has("flight"): flight = minf(flight,s.jobs[id].flight)
		var cost: int = s.airlift_cost(id-3)
		if cost and (not price or cost<price): price = cost
	var color: Color = h.GOLD if price and s.brass>=price else h.FAINT
	h.panel(area.position.x,area.position.y,area.size.x,area.size.y,h.INK,color,14)
	weight(h,area.position+Vector2(36,29))
	var title := "Skyport   •   Counterweight"
	var line := "Drag to compare   •   %d brass"%price
	if not price and is_finite(flight): line = "Landing in %.1f s   •   Load unchanged"%flight
	elif not price: line = "Fitted   •   Half the suspended load"
	elif price>s.brass: line = "Drag for free gears   •   %d short"%ceili(price-s.brass)
	h.label(area.position.x+68,area.position.y+24,title,17,h.WHITE,true)
	h.label(area.position.x+68,area.position.y+46,line,15,color)

# Compare the four mechanical settings from identical momentum and
# spring charge. Hold the displayed ratio through release.
func air_quote(h,s,site: int,paid: bool) -> Dictionary:
	var best := INF
	var quote := {}
	for fast in [false,true]:
		for slot in [1,2]:
			var trial = s.simulation_copy()
			if paid and not trial.airlift(site): return {}
			trial.shift(fast)
			if trial.couplings[site-1]!=slot: trial.fit(site,slot)
			var follow: bool = trial.jobs.size()==1 and trial.planned_job()<0
			var path = trial.lift_path(trial,site+3,false,follow)
			var seconds: float = path.finish
			if seconds<best:
				best = seconds
				var next: String = h.balance(trial.brass)+" brass left"
				if path.followup and is_finite(path.ready):
					next = path.followup+" funded in "+h.duration_text(path.ready)
				quote = {"fast":fast,"slot":slot,"time":h.duration_text(best),"next":next,
					"finish":best,"funded":path.ready,"project":path.followup}
	return quote

func tradeoff(h,rows: Array,paid: bool) -> String:
	var choice: Dictionary = rows[int(paid)]
	var other: Dictionary = rows[int(not paid)]
	if not choice or not other: return ""
	var text: String = h.purchase_cue("Lift",other.finish-choice.finish)
	if choice.project and choice.project==other.project and is_finite(choice.funded) and is_finite(other.funded):
		text += "   •   "+h.purchase_cue(choice.project,other.funded-choice.funded)
	return text

func air_socket(g,site: int) -> Vector2:
	var p := socket(g,site)
	p.y = minf(p.y,513)
	# Two lifts may share the drive. Keep both sets of price rows distinct
	# even when the camera projects one district directly behind the other.
	if site in [3,4] and manifest.has(7-site):
		var other := socket(g,7-site)
		if absf(other.x-p.x)<310:
			var mid := clampf((p.x+other.x)*.5,320,960)
			p.x = mid+(-156 if p.x<other.x or (p.x==other.x and site==3) else 156)
	return p

func air_choice(p: Vector2,paid: bool) -> Rect2:
	return Rect2(p.x-148,p.y+(180 if paid else 98),296,77)

func air_draw(h):
	var g = h.game
	var s = g.state
	var hover := target(g,pointer)
	var comparison := ""
	var hint := "Drop on a card to set gears   •   Ring buys weight only   •   Esc cancels"
	for site in manifest:
		if s.projects[site-1]!=manifest[site] or not s.airlift_cost(site): continue
		var id: int = site+3
		var p := air_socket(g,site)
		var cost: int = s.airlift_cost(site)
		var ready: bool = s.brass>=cost
		var force: float = s.peak_weight(id)
		var ring: bool = hover==site and pointer.distance_to(p)<=48
		h.ring(p,48,h.MINT if ring and ready else h.GOLD)
		if not prices.has(site) or Time.get_ticks_msec()>=prices[site].until or prices[site].ready!=ready:
			var trial = s.simulation_copy()
			var after := INF
			if trial.airlift(site): after = trial.lift_path(trial,id).finish
			prices[site] = {"until":Time.get_ticks_msec()+350,"ready":ready,"here":after,
				"rows":[air_quote(h,s,site,false),air_quote(h,s,site,true)]}
		var load := "%.2f → %.2f N·m"%[force,force*.5]
		var available: float = s.drum_capacity(site,s.couplings[site-1])
		var tint: Color = h.CORAL if available<=force else h.MINT
		h.panel(p.x-148,p.y-94,296,39,h.INK,tint,11)
		h.label(p.x-148,p.y-69,"%s   •   %.2f N·m available"%[s.REGIONS[site],available],15,tint,true,296)
		h.panel(p.x-148,p.y+54,296,39,h.INK,h.EDGE,11)
		h.label(p.x-148,p.y+79,s.job_name(id)+"   •   "+load,15,h.WHITE,true,296)
		if ring:
			var after: float = prices[site].here
			hint = "Fit weight only   •   %d brass   •   "%cost+(h.duration_text(after) if is_finite(after) else "Drive stalled")
			if not ready: hint = "Need %d more brass"%ceili(cost-s.brass)
		for paid in [false,true]:
			var box := air_choice(p,paid)
			var q: Dictionary = prices[site].rows[int(paid)]
			var active := box.has_point(pointer) and not q.is_empty()
			var color: Color = h.MINT if active else h.GOLD if paid else h.WHITE
			var name := "Weight   •   %d brass"%cost if paid else "Gears only   •   Free"
			var line := "Need %d more brass"%ceili(cost-s.brass) if paid and not ready else "Check other loads"
			if q:
				name += "   •   "+q.time
				line = ("Speed" if q.fast else "Torque")+" + "+("Reduction" if q.slot==1 else "Overdrive")
			if active:
				comparison = tradeoff(h,prices[site].rows,paid)
				hint = "Release for "+line+"   •   "+("Fit weight   •   %d left"%floori(s.brass-cost) if paid else "Keep your brass")
			h.panel(box.position.x,box.position.y,296,77,h.PANEL if active else h.INK,color,11)
			h.label(box.position.x,box.position.y+22,name,16,color,true,296)
			h.label(box.position.x,box.position.y+43,line,15,h.WHITE,false,296)
			h.label(box.position.x,box.position.y+64,q.get("next","Release outside to cancel"),14,h.FAINT,false,296)
	h.panel(241,29,798,68,h.INK,h.GOLD,12)
	h.label(241,56,hint,18,h.WHITE,true,798)
	h.label(241,80,comparison if comparison else "1.6 s delivery   •   Half load at landing   •   Late deliveries refunded",15,h.MINT,false,798)
	if hover:
		var point := air_socket(g,hover)
		weight(h,point+Vector2(-79 if point.x>640 else 79,0))
	else: weight(h,pointer)

func deliver(g,site: int,pointer_pos: Vector2):
	var s = g.state
	if not manifest.has(site) or manifest[site]!=s.projects[site-1] or not s.airlift_cost(site): return
	var p := air_socket(g,site)
	var paid := air_choice(p,true).has_point(pointer_pos)
	var tuning := paid or air_choice(p,false).has_point(pointer_pos)
	var q := {}
	if tuning:
		q = prices[site].rows[int(paid)] if prices.has(site) else air_quote(g.hud,s,site,paid)
		if q.is_empty(): return
	elif pointer_pos.distance_to(p)>48: return
	else: paid = true
	if paid and not s.airlift(site): return
	if tuning:
		s.shift(q.fast,g.island.pending_input())
		if s.couplings[site-1]!=q.slot: s.fit(site,q.slot)
	g.hud.quote_age = INF
	g.play_sound(g.SEAT if paid else g.SHIFT)
	g.save()

# The fourth press leaves one set on the roof spindle. In Overview the player
# can carry it to a district, or straight onto a pair to order a lift.
var from_press := false
var offers := {}
var quotes := {}

func in_city(g) -> bool:
	if g.region or g.north.browsing or g.hud.production.opened or g.inspecting or g.roof_focused: return false
	if g.placing or g.connected_drag or g.panning or (g.flight and g.flight.is_running()): return false
	return true

func at_press(g) -> bool:
	return in_city(g) and g.state.cast_ready() and is_instance_valid(g.island.cast_bearings) and g.island.cast_bearings.is_visible_in_tree()

func pin_spindle(h):
	var g = h.game
	if not at_press(g) or g.dragging: return
	var part = g.island.cast_bearings
	h.pin(part.global_position,"Drag bearings","cast_race",true,Vector2.ZERO,0,true,0,"Half lift friction")

func pickup(g,p: Vector2) -> bool:
	if not at_press(g): return false
	if g.hud.pins.get("cast_race",Rect2()).has_point(p): return true
	if p.y<105 or p.y>704: return false
	var part = g.island.cast_bearings
	var center: Vector2 = g.screen_point(part.global_position)
	if p.distance_to(center)>maxf(15,225/g.zoom): return false
	for rect in g.hud.pins.values():
		if rect.has_point(p): return false
	var hit := preload("res://orbit_pick.gd").new().pick(g.island,g.camera,center)
	return hit.is_finite() and part.to_local(hit).length()<.28

func begin_cast(g,p: Vector2):
	begin(g,p)
	from_press = true
	offers.clear()
	quotes.clear()
	for site in [3,4]:
		if g.map_buildable(site): offers[site] = g.state.projects[site-1]

func can_order(g,site: int) -> bool:
	return offers.get(site,-1)==g.state.projects[site-1] and g.map_buildable(site)

func cast_box(g,site: int) -> Rect2:
	var left: bool = g.screen_point(g.region_point(3)).x<=g.screen_point(g.region_point(4)).x
	return Rect2(22 if left==(site==3) else 864,113,394,150)

func cast_socket(g,site: int) -> Vector2:
	# Keep the free target clear of the two purchase rows at every pitch.
	var spot := socket(g,site)
	spot.y = maxf(320,spot.y)
	return spot

func stale_cast(g) -> bool:
	for site in offers:
		if not can_order(g,site): return true
	return false

func cast_drop(g,p: Vector2) -> Vector2i:
	if not at_press(g) or stale_cast(g): return Vector2i.ZERO
	for site in [3,4]:
		if not g.state.race_socket(site): continue
		var box := cast_box(g,site)
		if box.has_point(p):
			if can_order(g,site) and p.y>=box.position.y+62:
				return Vector2i(site,1 if p.y<box.position.y+105 else 2)
			return Vector2i(site,0)
	if p.y<105 or p.y>704: return Vector2i.ZERO
	for site in [3,4]:
		if not g.state.race_socket(site): continue
		if p.distance_to(cast_socket(g,site))<=48: return Vector2i(site,0)
	for site in [3,4]:
		if not g.state.race_socket(site): continue
		var pair: int = g.hud.bridge_part(p,site)
		if pair>0 and can_order(g,site): return Vector2i(site,pair)
		if pair==0: return Vector2i(site,0)
	return Vector2i.ZERO

func place_cast(g,p: Vector2):
	var drop := cast_drop(g,p)
	var s = g.state
	if not drop.x or not s.fit_race(drop.x): return
	g.island.cast_bearings.hide()
	g.island.districts.sync_collar(drop.x)
	g.hud.quote_age = INF
	if drop.y:
		g.fit_project(drop.x,offers[drop.x],drop.y)
	else:
		g.hud.notify(s.REGIONS[drop.x]+"   •   Lift friction halved")
		g.play_sound(g.SEAT)
		g.save()

func cast_time(s,site: int,pair: int,fit: bool) -> float:
	var trial = s.simulation_copy()
	if fit and not trial.fit_race(site): return INF
	if not trial.stage(site,pair): return INF
	return trial.lift_path(trial,site+3).finish

func draw_cast(h):
	var g = h.game
	var s = g.state
	if stale_cast(g):
		h.panel(186,18,908,80,h.INK,h.GOLD,16)
		h.label(186,65,"Orders changed   •   Release and pick up the bearings again",20,h.GOLD,true,908)
		return
	var drop := cast_drop(g,pointer)
	var refresh := Time.get_ticks_msec()>=until
	if refresh: until = Time.get_ticks_msec()+300
	var title := "Brassworks bearings   •   Half lift friction"
	var hint := "Drop on a district to fit free   •   Drop on a pair or its row to order   •   Esc cancels"
	if drop.x:
		title = "Fit to "+s.REGIONS[drop.x]+"   •   Free"
		if drop.y:
			var cost: int = s.lift_price(drop.x+3)
			title = "%s   •   %s   •   %d brass"%[s.job_name(drop.x+3),h.PAIRS[drop.y-1],cost]
			hint = "Fit bearings and "+("start now" if s.brass>=cost else "start when funded")+"   •   Esc cancels"
		else: hint = "Fit bearings only   •   Keep current orders   •   Esc cancels"
	h.panel(186,18,908,80,h.INK,h.GOLD,16)
	h.label(186,49,title,21,h.GOLD,true,908)
	h.label(186,78,hint,16,h.WHITE,false,908)
	for site in [3,4]:
		if not s.race_socket(site): continue
		var p := cast_socket(g,site)
		var color: Color = h.GOLD if drop.x==site else h.MINT
		h.ring(p,48,color)
		var box := cast_box(g,site)
		var x := box.position.x
		var y := box.position.y
		var line = g.island.districts.lines[site]
		if can_order(g,site):
			for i in 2:
				var path: PackedVector2Array = h.pair_outline(line,i)
				h.draw_polyline(path,h.INK,6,true)
				h.draw_polyline(path,h.GOLD if drop==Vector2i(site,i+1) else h.MINT,2,true)
		h.panel(x,y,394,150,h.INK,color,16)
		h.label(x,y+27,s.REGIONS[site]+"   •   "+s.job_name(site+3),20,color,true,394)
		if not can_order(g,site):
			if refresh or not quotes.has(site): quotes[site] = advice(h,site,site)
			h.label(x,y+75,quotes[site],17,h.WHITE,false,394)
			h.label(x,y+117,"Drop to fit for free",16,h.MINT,false,394)
			continue
		h.label(x+18,y+53,"%d brass"%s.lift_price(site+3),15,h.WHITE)
		h.label(x+135,y+53,"Without",15,h.FAINT,false,122)
		h.label(x+257,y+53,"With rollers",15,h.MINT,false,122)
		for pair in [1,2]:
			var key := Vector2i(site,pair)
			if refresh or not quotes.has(key):
				quotes[key] = [cast_time(s,site,pair,false),cast_time(s,site,pair,true)]
			var row: float = y+62+(pair-1)*43
			var selected := drop==key
			h.draw_line(Vector2(x+14,row),Vector2(x+380,row),h.EDGE,1.5)
			h.label(x+18,row+27,h.PAIRS[pair-1],17,h.GOLD if selected else h.WHITE)
			for j in 2:
				var t: float = quotes[key][j]
				h.label(x+135+122*j,row+27,h.duration_text(t) if is_finite(t) else "Stalled",17,h.FAINT if not j else color,true,122)
	if not drop.x: bearing(h,pointer,0.)

func begin(g,p: Vector2,air := false):
	from_press = false
	shipping = air
	borrowing = g.state.lends_race()
	manifest.clear()
	booking.clear()
	booking_quotes.clear()
	prices.clear()
	if air:
		for site in [3,4,5]:
			if g.state.airlift_cost(site): manifest[site] = g.state.projects[site-1]
		if manifest.is_empty():
			if not moored(g): return
			booking_speed = g.state.drive
			for site in [3,4]:
				if booking_limit(g,site): booking[site] = g.state.projects[site-1]
			if booking.is_empty(): return
	elif not ready(g.state): return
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
			if event.position.distance_to(origin)<=24: return true
			if from_press:
				place_cast(g,event.position)
			elif booking:
				book_flight(g,event.position)
			elif shipping:
				deliver(g,site,event.position)
			elif borrowing and not g.state.lends_race():
				# A press can finish during the drag. Never turn a free loan into a purchase.
				g.hud.notify("Jack recut   •   Check bearing price")
			elif (g.state.return_race() if site==-1 else g.state.fit_race(site)):
				if g.state.jack_loan: g.hud.notify("Skyport rollers   •   Fit Brassworks 2 to keep them")
				g.island.districts.sync_collar(site if site>=3 else 0)
				g.play_sound(g.SEAT)
				g.save()
	return true

func finish(s,site: int,destination: int) -> float:
	var trial = s.simulation_copy()
	if destination==-1:
		if not trial.return_race(): return INF
	elif destination and destination!=trial.bearing_site and not trial.fit_race(destination): return INF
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
	if from_press:
		draw_cast(h)
		return
	if booking:
		draw_booking(h)
		return
	if shipping:
		air_draw(h)
		return
	var hover := target(g,pointer)
	var refresh := Time.get_ticks_msec()>=until or last_hover!=hover
	last_hover = hover
	if refresh: until = Time.get_ticks_msec()+350
	if s.lends_race() and refresh:
		var trial = s.simulation_copy()
		if hover==-1: trial.return_race()
		elif hover>0: trial.fit_race(hover)
		income = "%s → %s brass/s"%[h.amount(s.branch_rate()),h.amount(trial.branch_rate())]
		if s.jobs and not s.complete(5):
			# Hold current buildings, die and gearing constant. Clearing
			# the loads isolates the cost of the jack between lifts.
			var idle = s.simulation_copy()
			idle.jobs.clear()
			trial.jobs.clear()
			income = "Loaded "+income+"   •   Idle %s → %s brass/s"%[h.amount(idle.branch_rate()),h.amount(trial.branch_rate())]
		income += "   •   No winding"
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
	if hover>0 and hover!=s.bearing_site:
		title = "Move to "+s.REGIONS[hover] if s.bearing_site else "Fit to %s   •   %d brass left"%[s.REGIONS[hover],floori(s.brass-s.race_price())]
	if s.lends_race():
		draw_loan(h,hover)
	else:
		h.panel(241,29,798,49,h.INK,h.GOLD,12)
		h.label(241,60,title+"   •   Times include funding   •   Esc cancels",17,h.WHITE,false,798)
		h.label(321,103,"Before   →   After fitting   •   Drop on a ring or its label",16,h.WHITE,false,638)
	bearing(h,Vector2(494,119) if hover==-1 else pointer,0.)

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

func draw_loan(h,hover: int):
	var s = h.game.state
	var title := "Borrow Skyport rollers   •   Half lift friction, more jack friction"
	if s.jack_loan: title = "Skyport rollers   •   Finish Brassworks 2 before returning them to keep the set"
	if hover==-1: title = "Return to Skyport   •   Restore the jack and remove rollers"
	h.panel(241,20,798,70,h.INK,h.GOLD,12)
	h.label(241,49,title,18,h.WHITE,true,798)
	h.label(241,75,income+"   •   Esc cancels",16,h.MINT,false,798)
	if s.jack_loan:
		var tint: Color = h.MINT if hover==-1 else h.GOLD
		h.panel(459,98,362,41,h.INK,tint,12)
		h.label(459,125,"Return to Skyport",17,tint,true,362)

func draw_north(h,hover: int,refresh: bool):
	var g = h.game
	var s = g.state
	var cost := "Move free" if s.bearing_site else "Made at Brassworks" if not s.race_price() else "%d brass"%s.race_price()
	if s.lends_race():
		draw_loan(h,hover)
	else:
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
	bearing(h,Vector2(494,119) if hover==-1 else pointer,0.)

# A jack imported for the first Skyport supplies one removable race.
# Follow its physical shaft, independently of the later hoist kit.
const RECUT := Rect2(885,109,363,101)
const JACK_TRAY := Rect2(23,24,301,73)
var jack_region := 2
var jack_stock := []
var next_funds := []
var jack_step := -1
var jack_quotes := []
var jack_until := 0
var jack_key := []
var recut_span := Vector2.INF

func jack_ready(g) -> bool:
	if g.region not in [1,2] or g.north.browsing or g.inspecting or g.hud.production.opened: return false
	var available: bool = (g.state.sun_transfer() or g.state.can_start_feed()) if g.region==1 else g.state.roller_transfer()
	return available and not g.bridge_connecting()

func jack_tray(h):
	var s = h.game.state
	var sun: bool = h.game.region==1
	var name := "Starwatch rollers" if s.star_rollers else "Skyport rollers"
	if sun: name = "Sunwheel rollers" if s.sun_rollers else "Brassworks rollers"
	if sun and s.sun_die: name = "Stamping brass" if s.roller_engaged(1) else "Stamp ready"
	h.panel(23,24,301,73,h.INK,h.GOLD if JACK_TRAY.has_point(h.mouse) else h.MINT,16)
	var angle: float
	if sun: angle = s.shafts[0] if s.sun_rollers else -s.output_angle*s.local_ratio(1)
	else: angle = s.shafts[1] if s.star_rollers else h.game.island.jack_driver.rotation.y
	if sun and s.sun_die: angle = h.game.island.districts.lines[1].wheels[1][1].rotation.y
	bearing(h,Vector2(59,60),angle)
	h.label(95,54,name,20,h.WHITE,true)
	var hint := "Drag to move or recut" if recut_offer(s) else "Drag to a pair or hub"
	if sun: hint = "¾ brass   •   Drag to return" if s.sun_rollers else "Drag to halve lift friction"
	if sun and s.can_stamp():
		if s.sun_die:
			hint = "Fit Overdrive to stamp"
			if s.order==1 and s.ordered_slot==2: hint = "Starts at payment"
			if s.jobs.has(4) and not s.couplings[0] and s.output_slot(1)==2: hint = "Turn the rim to stamp"
			if s.roller_engaged(1): hint = "+%s brass  •  Drag to move"%h.amount(s.jobs[4].get("stamped",0.))
		elif s.rollers_at_payment: hint = "Lift rollers at payment"
		elif not s.sun_rollers: hint = "Drag to stamp or lift"
	h.label(95,79,hint,16,h.MINT)

func die_offer() -> bool:
	return jack_region==1 and jack_step in [0,1]

func jack_card(i: int) -> Rect2:
	if die_offer(): return Rect2(18+313*i,676,305,108)
	return Rect2(132+342*i,676 if jack_region==1 else 655,332,108)

func jack_hub(g) -> Vector2:
	var line = g.island.districts.lines[g.region]
	return g.screen_point(line.origin+Vector3.UP*line.GRIP_Y)

func recut_offer(s) -> bool:
	return s.star_rollers and s.projects[1]<2 and s.available(1) and s.workshop_order<0

# Buying the second press is optional. Never turn a missed transfer
# into a brass order, even when the lift ends during the gesture.
func recut_times(s) -> Vector2:
	if not recut_offer(s): return Vector2.INF
	var trial = s.simulation_copy()
	if not trial.buy(1): return Vector2.INF
	var press: float = trial.simulation_copy().workshop_elapsed(1).y
	return Vector2(press,trial.lift_path(trial,5).finish)

# Project two separate drop targets on the Overdrive pair. Keep their
# labels outside the gears, suppressing a tag if the camera crops it.
func die_tag(g,j: int) -> Rect2:
	var line = g.island.districts.lines[1]
	var centers := PackedVector2Array()
	for pair in line.wheels:
		for k in 2: centers.append(g.screen_point(pair[k].global_position))
	var axis := centers[2].direction_to(centers[3])
	var outward := axis.orthogonal()
	if outward.dot(centers[2]-centers[0])<0: outward = -outward
	var sign_j := float(2*j-1)
	var point: Vector2 = centers[2+j]+outward*(80.+g.port_radius())+axis*sign_j*45.
	var box := Rect2(point-Vector2(44,17),Vector2(88,34))
	if not Rect2(6,107,1268,559).encloses(box): return Rect2()
	centers.append(jack_hub(g))
	for center in centers:
		if box.grow(g.port_radius()).has_point(center): return Rect2()
	return box

func jack_target(g,p: Vector2) -> int:
	if not jack_ready(g) or g.region!=jack_region or jack_step!=g.state.projects[jack_region-1]: return -1
	if jack_region==1:
		if cross_new!=g.state.can_start_feed(): return -1
		if cross_new:
			for j in 2:
				if die_tag(g,j).has_point(p): return 2+j
			var wheel := wheel_at(g,p)
			return wheel+2 if wheel>=0 else -1
	for i in (4 if die_offer() else 3):
		if jack_card(i).has_point(p): return i
	if recut_offer(g.state) and RECUT.has_point(p): return 3
	if not Rect2(0,105,1280,jack_card(0).position.y-105).has_point(p): return -1
	if die_offer():
		for j in 2:
			if die_tag(g,j).has_point(p): return 2+j
	if g.hub_hit(p,g.port_at(p),true): return 0
	var slot: int = g.port_at(p)
	if slot==2 and die_offer():
		var wheels = g.island.districts.lines[1].wheels[1]
		var feed: Vector2 = g.screen_point(wheels[0].global_position)
		var die: Vector2 = g.screen_point(wheels[1].global_position)
		if p.distance_squared_to(die)<p.distance_squared_to(feed): return 3
	return slot if slot else -1

# Carry the rollers around the winding hub to change the main drive
# and the local pair together. The hub itself still returns the rollers.
var drive_source := Vector2.ZERO
var drive_via := false
var drive_key := false
var drive_enabled := false
var drive_quotes := {}

func loaded_pair(s,region: int) -> bool:
	return s.jobs.has(region+3) and s.LIFTS[region-1][s.projects[region-1]].size()>2

func begin_drive_preview(g,p: Vector2):
	drive_source = p
	drive_key = false
	drive_via = false
	drive_enabled = loaded_pair(g.state,g.region)

func drive_preview(g) -> bool:
	return drive_enabled and g.region==jack_region and jack_ready(g) and jack_step==g.state.projects[jack_region-1] and loaded_pair(g.state,jack_region)

func drive_radius(g) -> float:
	return clampf(320./g.zoom,16.,31.)

func other_row(p: Vector2) -> bool:
	for slot in [1,2]:
		var box := jack_card(slot)
		if box.has_point(p) and p.y>=box.position.y+69: return true
	return false

func plan_shift(g,p: Vector2) -> bool:
	return lead_shift(g,p)!=other_row(p)

func lead_shift(g,p: Vector2) -> bool:
	if drive_key: return true
	if not drive_via: return false
	# Do not treat a straight pull across the hub as a detour.
	var hub := jack_hub(g)
	var closest := Geometry2D.get_closest_point_to_segment(hub,drive_source,p)
	return closest.distance_to(hub)>drive_radius(g)+5.

func jack_input(panel,g,event):
	if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_X,KEY_C]:
		if event.keycode==KEY_X and drive_preview(g):
			drive_key = not lead_shift(g,pointer)
			drive_via = false
			return
		if not die_offer() or not jack_ready(g) or g.region!=1 or jack_step!=g.state.projects[0]: return
		if event.keycode==KEY_X: g.act("shift")
		elif cross_new: toggle_feed(g,true)
		elif g.state.toggle_payment(1):
			g.shifts += 1
			g.play_sound(g.SHIFT)
			g.save()
		jack_until = 0
		return
	if event is InputEventMouseMotion:
		if drive_preview(g) and not drive_key and not drive_via and pointer!=event.position:
			var hub := jack_hub(g)
			var near := Geometry2D.get_closest_point_to_segment(hub,pointer,event.position)
			drive_via = near.distance_to(hub)<drive_radius(g)
		# Once the detour is clear, keep the rows still as the player
		# moves from a wheel to a particular time on the comparison.
		if drive_via and lead_shift(g,event.position):
			drive_key = true
			drive_via = false
		pointer = event.position
	if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE: panel.pressed = panel.CANCELLED
	if event is InputEventMouseButton:
		if event.button_index!=MOUSE_BUTTON_LEFT: panel.pressed = panel.CANCELLED
		elif not event.pressed:
			panel.pressed = -1
			var slot := jack_target(g,event.position)
			if slot>=2 and jack_region==1 and cross_new: cross_release(g,slot-2)
			elif slot==3 and jack_region==2:
				var span := recut_times(g.state)
				if span.x<span.y and span.is_finite():
					g.act(1)
					g.hud.notify("Brassworks 2   •   Keep rollers on Starwatch")
				else: g.hud.notify("Recut unavailable   •   No brass spent")
			elif slot>=0: transfer(g,slot,slot in [1,2] and drive_preview(g) and plan_shift(g,event.position))

func cross_release(g,drop: int):
	if not cross_new:
		transfer(g,drop+2)
		return
	var s = g.state
	var fast: bool = s.drive
	if not s.start_feed(drop==1,feed_catch): return
	if s.drive!=fast: g.shifts += 1
	g.hud.quote_age = INF
	g.hud.production.stamp.clear()
	g.island.sync_sections(s)
	g.play_sound(g.SEAT if s.jobs.has(4) else g.LATCH)
	var tool := "Stamp" if drop else "Lift rollers"
	if feed_catch and s.payment_shift: g.hud.notify("Speed now   •   Torque + "+tool+" at payment")
	else: g.hud.notify(tool+(" engaged" if s.jobs.has(4) else " at payment   •   Full batches now"))
	g.save()

func transfer(g,slot: int,shift := false):
	if not g.state.place_rollers(slot,jack_region): return
	if shift:
		g.state.shift(not g.state.drive,g.island.pending_input())
		g.shifts += 1
	g.hud.quote_age = INF
	g.hud.production.stamp.clear()
	g.island.sample_builds(g.state)
	var source := "Brassworks" if jack_region==1 else "Skyport"
	if shift:
		var mode := "Speed" if g.state.drive else "Torque"
		g.hud.notify("%s + %s   •   Drum %.1f N·m"%[mode,g.hud.PAIRS[slot-1],g.state.drum_capacity(jack_region,slot)])
	elif slot==3: g.hud.notify("Overdrive punch   •   Four extra batches per shaft turn")
	else: g.hud.notify(g.state.REGIONS[jack_region]+" rollers   •   "+g.hud.PAIRS[slot-1] if slot else source+" rollers   •   Faster saving")
	g.play_sound(g.SEAT)
	g.save()

# Only a deliberate crossing from one physical wheel to the other
# moves the feed. A stroke to the hub still belongs to the clutch.
var cross_from := -1
var cross_new := false

func can_cross(g) -> bool:
	if g.region!=1 or g.bridge_connecting() or g.inspecting or g.north.browsing or g.hud.production.opened: return false
	var s = g.state
	return s.can_start_feed() or (s.jobs.has(4) and s.can_stamp())

func wheel_center(g,index: int) -> Vector2:
	var wheel = g.island.districts.lines[1].wheels[1][index]
	return g.screen_point(wheel.global_position)

func wheel_at(g,p: Vector2) -> int:
	if not Rect2(0,105,1280,598).has_point(p) or g.port_at(p)!=2 or g.hub_hit(p,2,true): return -1
	var a := wheel_center(g,0)
	var b := wheel_center(g,1)
	var span := a.distance_to(b)
	if span<24.: return -1
	var j := int(p.distance_squared_to(b)<p.distance_squared_to(a))
	var radius := maxf(13.,minf(span*.46,(374. if j==0 else 264.)/g.zoom))
	return j if p.distance_to(b if j else a)<=radius else -1

func grip_pair(g,p: Vector2):
	if not can_cross(g): return
	feed_catch = false
	cross_new = g.state.can_start_feed()
	cross_from = wheel_at(g,p)
	if cross_from<0: return
	jack_region = 1
	jack_step = g.state.projects[0]
	jack_until = 0

func cross_ready(g) -> bool:
	return g.connected_drag==1 and can_cross(g) and cross_new==g.state.can_start_feed() and jack_step==g.state.projects[0]

func cross_drop(g,p: Vector2) -> int:
	if cross_from<0 or not cross_ready(g) or p.distance_to(g.start)<12. or g.hub_drop(p): return -1
	var target := wheel_at(g,p)
	if target<0 and die_tag(g,1-cross_from).has_point(p): return 1-cross_from
	return target if target!=cross_from else -1

var feed_catch := false
var alternate_feed := {}

func toggle_feed(g,tray := false) -> bool:
	if not cross_new or not g.state.can_start_feed(): return false
	if not tray and (cross_from<0 or not cross_ready(g)): return false
	if not g.state.drive and g.state.brass>=g.state.lift_price(4): return false
	feed_catch = not feed_catch
	return true

# Leave room for a straight drop on either the gear or its caption.
func feed_radius(g) -> float:
	var hub := jack_hub(g)
	var radius := clampf(320./g.zoom,16.,32.)
	var j := 1-cross_from
	var wheel := wheel_center(g,j)
	var tag := die_tag(g,j)
	var near := Geometry2D.get_closest_point_to_segment(hub,g.start,wheel)
	radius = minf(radius,hub.distance_to(near)-maxf(13.,(264 if j else 374)/g.zoom)-3.)
	if tag.has_area():
		near = Geometry2D.get_closest_point_to_segment(hub,g.start,tag.get_center())
		radius = minf(radius,hub.distance_to(near)-tag.size.length()*.5-3.)
	return radius if radius>=12. and Rect2(0,212,1280,497).grow(-radius).has_point(hub) else 0.

func trace_feed(g,p: Vector2):
	if cross_from<0 or feed_catch or not cross_new or not cross_ready(g): return
	var hub := jack_hub(g)
	if Geometry2D.get_closest_point_to_segment(hub,g.pointer,p).distance_to(hub)<feed_radius(g):
		toggle_feed(g)

func tool_forecast(trial,region: int) -> Dictionary:
	var wait: float = trial.funding_seconds(trial.drive) if trial.order==region else 0.
	var next: bool = region==1 and trial.projects[0]<2
	var drum: float = trial.drum_capacity(region,trial.couplings[region-1])
	var path = trial.lift_path(trial,region+3)
	var finish: float = path.finish
	var stock: float = trial.brass
	var ready := INF
	if next and is_finite(finish) and not trial.jobs and trial.planned_job()<0:
		ready = finish+trial._wait_for_price(trial.lift_price(4))
	return {"times":Vector2(wait,finish),"stock":stock,"ready":ready,"drum":drum,"stop":path.stop_percent,"need":path.stop_need,"cap":path.stop_capacity}

func compare_jack(s):
	var region := jack_region
	var fresh: bool = region==1 and s.can_start_feed()
	var key := [s.get_instance_id(),region,s.motor_torque(),s.gravity(),fresh,feed_catch,fresh and s.brass>=s.lift_price(4),s.rollers_at_payment,s.brass>=s.cost(1),s.drive,s.order,s.payment_shift,s.spring_burst,s.queued_winds,s.projects[region-1],s.output_slot(region),s.cam_slot(region),s.bank_stop(),s.twin_press,s.sun_die,s.borrowed(region),s.phase_index(region+3),s.jobs.keys()]
	if key==jack_key and Time.get_ticks_msec()<jack_until: return
	jack_until = Time.get_ticks_msec()+180
	jack_key = key
	jack_quotes.clear()
	jack_stock.clear()
	next_funds.clear()
	drive_quotes.clear()
	recut_span = recut_times(s)
	for slot in (4 if fresh or (region==1 and s.can_stamp()) else 3):
		var trial = s.simulation_copy()
		if fresh:
			# Only the two Overdrive tools are reachable by crossing.
			if slot<2:
				jack_stock.append(0.)
				jack_quotes.append(Vector2.INF)
				next_funds.append(INF)
				continue
			trial.start_feed(slot==3,feed_catch)
			var other = s.simulation_copy()
			other.start_feed(slot==3,not feed_catch)
			alternate_feed[slot] = tool_forecast(other,region)
		else: trial.place_rollers(slot,region)
		if slot in [1,2] and loaded_pair(s,region):
			var shifted = trial.simulation_copy()
			shifted.shift(not s.drive)
			drive_quotes[slot] = [null,tool_forecast(shifted,region)]
		var quote := tool_forecast(trial,region)
		if drive_quotes.has(slot): drive_quotes[slot][0] = quote
		jack_stock.append(quote.stock)
		jack_quotes.append(quote.times)
		next_funds.append(quote.ready)

func drive_title(h,slot: int,change: bool) -> String:
	var s = h.game.state
	var id := jack_region+3
	var spec: Array = s.LIFTS[jack_region-1][jack_step]
	var heavy := 1 if spec[3]>spec[1] else 0
	var need: float = s.peak_weight(id)
	var phase: String = spec[4+heavy]
	if not need: return "Sails   •   Heavy lift complete   •   Compare finish times"
	var text := phase+" needs %.2f N·m"%need
	if s.phase_index(id)<heavy: text += " at %d%%"%roundi(spec[2]*100)
	if slot in [1,2]:
		var q: Dictionary = drive_quotes[slot][int(change)]
		if not is_finite(q.times.y):
			return "Stall at %d%%   •   %.2f of %.2f N·m at the drum"%[q.stop,q.cap,q.need]
		text += "   •   On drop %.2f N·m"%q.drum
	return text

# A nearly balanced load can turn and still take many minutes.
# Compare actual completion, including the handoff and spring runout.
func faster_drive(slot: int,change: bool) -> Vector2i:
	if slot not in [1,2]: return Vector2i.ZERO
	var selected: float = drive_quotes[slot][int(change)].times.y
	var best := INF
	var route := Vector2i.ZERO
	for pair in [1,2]:
		for j in 2:
			var finish: float = drive_quotes[pair][j].times.y
			if finish<best:
				best = finish
				route = Vector2i(pair,j)
	if not is_finite(best) or selected<maxf(best*2.,best+5.): return Vector2i.ZERO
	return route

func draw_drives(h,box: Rect2,slot: int,change: bool,lead: bool,faster: Vector2i):
	var s = h.game.state
	for j in 2:
		var q: Dictionary = drive_quotes[slot][j]
		var chosen := int(change)==j
		var mode := "Speed" if s.drive!=bool(j) else "Torque"
		var y := box.position.y+38+(1-j if lead else j)*31
		if chosen: h.panel(box.position.x+9,y,box.size.x-18,29,Color("173d45"),h.MINT,7)
		if faster==Vector2i(slot,j): h.panel(box.position.x+9,y,box.size.x-18,29,Color("45341c"),h.GOLD,7)
		var eta: String = h.duration_text(q.times.y) if is_finite(q.times.y) else "Stall %d%%"%q.stop
		var color: Color = h.CORAL if not is_finite(q.times.y) else h.WHITE if chosen else h.FAINT
		if faster==Vector2i(slot,j): color = h.GOLD
		elif faster.x and chosen and jack_target(h.game,pointer)==slot: color = h.CORAL
		h.label(box.position.x+23,y+20,mode,15,color)
		h.label(box.position.x+94,y+20,"%.2f N·m"%q.drum,15,color,false,108)
		h.label(box.position.x+205,y+20,eta,15,color,false,111)

func draw_jack(h):
	var region := jack_region
	var g = h.game
	var s = g.state
	if not jack_ready(g) or g.region!=jack_region or jack_step!=s.projects[jack_region-1] or (region==1 and cross_new!=s.can_start_feed()):
		h.panel(350,28,580,62,h.INK,h.GOLD,14)
		h.label(350,67,"Lift changed   •   Release to cancel",19,h.WHITE,true,580)
		return
	if region==1 and cross_new:
		draw_cross(h,true)
		return
	compare_jack(s)
	var hover := jack_target(g,pointer)
	var line = g.island.districts.lines[g.region]
	h.ring(jack_hub(g),maxf(29,470/g.zoom),h.GOLD if hover==0 else h.MINT)
	for i in 2:
		if i==1 and die_offer():
			for j in 2:
				draw_feed(h,j,h.GOLD if hover==j+2 else h.MINT)
		else: h.draw_polyline(h.pair_outline(line,i),h.GOLD if hover==i+1 else h.MINT,3,true)
	var title := "Hub for Skyport   •   Either pair for Starwatch"
	if hover==0: title = "Return rollers to Skyport   •   Keep the current gears"
	if hover in [1,2]: title = h.PAIRS[hover-1]+"   •   Rollers return after the lift"
	if region==2 and hover in [1,2] and (s.jobs.has(1) or s.workshop_order==1):
		title = h.PAIRS[hover-1]+"   •   Finish Brassworks first to keep the rollers"
	if region==1:
		title = "Hub for Brassworks   •   Either pair for Sunwheel"
		if hover==0: title = "Return rollers to Brassworks   •   Keep the current gears"
		if hover in [1,2]:
			title = h.PAIRS[hover-1]+"   •   Rollers return after lift or at Brassworks 2"
			if s.order==1 and jack_quotes[hover].x>jack_quotes[0].x:
				title = "Move after payment to keep full batches while saving"
	if die_offer():
		if hover==-1:
			title = "Stamp brass for the next build or lift faster now"
			if s.rollers_at_payment: title = "Rollers move at payment   •   Esc keeps this plan"
		if hover==3: title = "Stamp on Overdrive   •   Four extra batches per powered turn"
		if hover in [1,2,3] and is_finite(next_funds[hover]) and is_finite(next_funds[0]):
			var lead: float = next_funds[0]-next_funds[hover]
			if absf(lead)>.1 and (hover==3 or s.order!=1):
				title = "%s funded %s %s than at Brassworks"%[s.PROJECTS[0][s.projects[0]+1],h.duration_text(absf(lead)),"sooner" if lead>0 else "later"]
	if recut_offer(s):
		var fee: int = s.cost(1)
		var span := recut_span
		var valid := span.is_finite() and span.x<span.y
		var edge: Color = h.CORAL if not valid else h.GOLD if hover==3 else h.MINT
		var status := "Need %d more brass"%ceili(fee-s.brass) if fee>s.brass else "Cannot finish before this lift"
		if valid: status = "Press %s   •   Lift %s"%[h.duration_text(span.x),h.duration_text(span.y)]
		h.panel(885,109,363,101,h.INK,edge,13)
		h.label(885,137,"Brassworks 2   •   %d brass"%fee,18,edge,true,363)
		h.label(885,166,status,16,h.WHITE,false,363)
		h.label(885,193,"Recut to keep rollers on Starwatch",16,h.FAINT,false,363)
		if hover==3: title = "Release to buy Brassworks 2" if valid else "Recut unavailable   •   No brass spent"
	var drives := drive_preview(g)
	var lead_drive := drives and lead_shift(g,pointer)
	var change := drives and plan_shift(g,pointer)
	if drives:
		h.ring(jack_hub(g),drive_radius(g),h.GOLD if change or drive_via else h.MINT)
		if hover not in [0,3]: title = drive_title(h,hover,change)
	h.panel(231,22,818,75,h.INK,h.GOLD,14)
	h.label(231,53,title,21,h.WHITE,true,818)
	var tip := "Skyport earns brass faster   •   Starwatch halves drum friction"
	if region==1: tip = "Press for full batches   •   Lift for half friction and 25% less brass per turn"
	if die_offer():
		var drive := "Speed" if s.drive else "Torque"
		tip = drive+"   •   X to shift now   •   Lift halves friction and cuts brass per turn by 25%"
		if hover==3: tip = drive+"   •   X to shift now   •   Stamp adds four batches per powered turn"
		if s.order==1 and s.payment_shift: tip = "Speed now   →   Torque at payment   •   C to cancel the shift"
		elif s.order==1 and not s.drive and not s.jobs and hover==3:
			tip = "Torque   •   X to shift now   •   C for Speed until payment, then Torque"
	var faster := Vector2i.ZERO
	if drives and hover!=3:
		var mode := "Torque" if s.drive else "Speed"
		tip = "Drop on a pair to halve friction   •   Via hub or X to add "+mode
		if change: tip = mode+" on drop   •   X cancels shift   •   Esc cancels move"
		if hover==0: tip = "Drop here to return rollers   •   Continue to a pair for "+mode
		elif hover in [1,2]:
			var q: Dictionary = drive_quotes[hover][int(change)]
			if is_finite(q.times.y):
				var selected := "Speed" if s.drive!=change else "Torque"
				tip = "%s + %s   •   %s brass at finish   •   X to swap drives"%[selected,h.PAIRS[hover-1],h.balance(q.stock)]
			faster = faster_drive(hover,change)
			if faster.x:
				var best_mode := "Speed" if s.drive!=bool(faster.y) else "Torque"
				var best: float = drive_quotes[faster.x][faster.y].times.y
				var warning: String = "Slow lift "+h.duration_text(q.times.y) if is_finite(q.times.y) else "Stalled"
				tip = warning+"   •   Drop on "+best_mode+" + "+h.PAIRS[faster.x-1]+" for "+h.duration_text(best)
	h.label(231,81,tip,17,h.GOLD if faster.x else h.MINT,false,818)
	for i in jack_quotes.size():
		var b := jack_card(i)
		var name: String = "Brassworks" if region==1 else "Skyport"
		if i: name = "Stamp" if i==3 else h.PAIRS[i-1]
		if i==2 and die_offer(): name = "Lift   •   Overdrive"
		if i==0 and s.output_slot(region): name += "   •   "+h.PAIRS[s.output_slot(region)-1]
		elif i==3: name += "   •   Fitted" if s.sun_die and s.output_slot(1)==2 else "   •   Overdrive"
		elif i and (s.order==region or region==1) and s.borrowed(region) and i==s.output_slot(region):
			name = h.PAIRS[i-1]+"   •   Fitted"
		var color: Color = h.GOLD if hover==i else h.MINT
		h.panel(b.position.x,b.position.y,b.size.x,108,h.PANEL if hover==i else h.INK,color,14)
		h.label(b.position.x,b.position.y+30,name,18,color,true,b.size.x)
		if drives and i in [1,2]:
			draw_drives(h,b,i,change if hover==i else lead_drive,lead_drive,faster)
			continue
		var q: Vector2 = jack_quotes[i]
		var note := "Paid"
		if s.order==region: note = "Funded in "+str(h.duration_text(q.x)) if is_finite(q.x) else "Payment stalled"
		elif not s.sun_die and s.borrowed(region)==bool(i) and (not i or i==s.output_slot(region)): note = "Fitted"
		if region==1 and is_finite(q.y):
			var stock: String = h.balance(jack_stock[i])+" brass at finish"
			if s.order==1: note = "Funded in "+h.duration_text(q.x)
			note += "   •   "+stock
			if s.order!=1 and is_finite(next_funds[i]):
				note = s.PROJECTS[0][s.projects[0]+1]+" funded in "+h.duration_text(next_funds[i])
		h.label(b.position.x,b.position.y+60,note,15,h.FAINT,false,b.size.x)
		var eta := "Finish in "+str(h.duration_text(q.y)) if is_finite(q.y) else "Stalled"
		if region==1 and not is_finite(q.y) and s.drive and i==2: eta = "Stall   •   Try Reduction"
		h.label(b.position.x,b.position.y+88,eta,18,h.WHITE if is_finite(q.y) else h.CORAL,true,b.size.x)
	if hover>=0 and hover<jack_quotes.size() and jack_card(hover).has_point(pointer):
		bearing(h,jack_card(hover).position+Vector2(2,2),0.)
	else:
		bearing(h,Vector2(854,158) if hover==3 and region==2 else pointer,0.)

func draw_feed(h,j: int,color: Color):
	var g = h.game
	var center := wheel_center(g,j)
	var radius := maxf(13.,(355 if j==0 else 235)/g.zoom)
	h.ring(center,radius,color)
	var tag := die_tag(g,j)
	if not tag.has_area(): return
	var edge := center.clamp(tag.position,tag.end)
	var start := center.move_toward(edge,radius)
	h.draw_line(start,edge,h.INK,6,true)
	h.draw_line(start,edge,color,2,true)
	h.panel(tag.position.x,tag.position.y,88,34,h.INK,color,12)
	h.label(tag.position.x,tag.position.y+23,"Stamp" if j else "Lift",17,color,true,88)

func guide_cross(h,from: int):
	var g = h.game
	var a := wheel_center(g,from)
	var b := wheel_center(g,1-from)
	var axis := a.direction_to(b)
	var length := minf(30.,a.distance_to(b)*.65)
	var middle := a.lerp(b,.5)
	var tip := middle+axis*length*.5
	var tail := middle-axis*length*.5
	var arrow := PackedVector2Array([tail,tip,tip-axis*8.+axis.orthogonal()*6.,tip,tip-axis*8.-axis.orthogonal()*6.])
	h.draw_polyline(arrow,h.INK,7,true)
	h.draw_polyline(arrow,h.MINT,3,true)
	h.ring(b,maxf(13.,(235 if from==0 else 355)/g.zoom),h.MINT)

# Bars share the next order's actual brass price. The bright part is
# already in the bank and the muted part still requires shaft travel.
func stock_bar(h,box: Rect2,bank: float,expected: float,price: float):
	var have := clampf(bank/price,0.,1.)
	var future := clampf(expected/price,have,1.)
	h.draw_rect(box,h.EDGE)
	h.draw_rect(Rect2(box.position,box.size*Vector2(future,1)),Color("a6783e"))
	h.draw_rect(Rect2(box.position,box.size*Vector2(have,1)),h.GOLD)
	# Match the eight steeples and six sails on the two finished roofs.
	var count := 8 if h.game.state.projects[0]==0 else 6
	for j in range(1,count):
		var x := box.position.x+box.size.x*j/count
		h.draw_rect(Rect2(x-1,box.position.y,2,box.size.y),h.INK)

func draw_cross(h,tray := false):
	var g = h.game
	var s = g.state
	compare_jack(s)
	var drop := jack_target(g,pointer)-2 if tray else cross_drop(g,g.pointer)
	var hub := jack_hub(g)
	var docked: bool = not tray and g.hub_drop(g.pointer)
	var saving: bool = s.brass<s.lift_price(4)
	var offer: bool = cross_new and (saving or s.drive)
	var radius := feed_radius(g) if offer and not tray else 0.
	var direct := "Speed" if s.drive else "Torque"
	var plan := "Speed → Torque" if saving else "Torque"
	var current: String = s.PROJECTS[0][jack_step]
	var upcoming: String = s.PROJECTS[0][jack_step+1]
	var price: float = s.PROJECT_COSTS[0][jack_step+1]
	for j in 2:
		var color: Color = h.GOLD if j==drop else h.MINT
		draw_feed(h,j,color)
		var x := 197.+449.*j
		var q: Vector2 = jack_quotes[j+2]
		var cash: float = jack_stock[j+2]
		var active: bool = s.couplings[0]==2 and (s.sun_die if j else s.sun_rollers)
		var title := "Stamp brass" if j else "Lift faster"
		if active: title += "   •   Fitted"
		h.panel(x,24,437,190 if offer else 148,h.INK,color,17)
		h.label(x+20,54,title,21,color,true)
		var eta: String = h.duration_text(q.y) if is_finite(q.y) else "Stalled"
		h.label(x+238,54,"Finish in "+eta if is_finite(q.y) else eta,17,h.WHITE,true,182)
		h.label(x+20,82,upcoming+" at finish",16,h.FAINT)
		h.label(x+224,82,"%s / %d brass"%[h.balance(cash),price],16,h.GOLD,false,196)
		var bank: float = maxf(0.,s.brass-s.lift_price(4)) if cross_new else s.brass
		stock_bar(h,Rect2(x+20,94,397,13),bank,cash,price)
		var outcome := current+" complete in "+eta if is_finite(q.y) else "Check the drive"
		var ready: float = next_funds[j+2]
		if is_finite(ready):
			outcome = upcoming+" funded in "+h.duration_text(ready)
			if ready<=q.y+.01: outcome = upcoming+" ready at finish"
		h.label(x+20,143,outcome,18,h.WHITE,true,397)
		if offer:
			var alt: Vector2 = alternate_feed[j+2].times
			var name := "Stay in "+direct if feed_catch else plan
			var limit: float = s.stall_torque()/s.ratio(feed_catch and s.drive)
			name += " %.1f N·m"%limit
			var result := "Stalled"
			if is_finite(alt.y): result = "finish in "+h.duration_text(alt.y)
			h.label(x+14,190,name+"   •   "+result,16,h.FAINT,false,409)
	if not tray: h.ring(hub,maxf(29,470/g.zoom),h.GOLD if docked else h.MINT)
	if radius>0: h.ring(hub,radius,h.GOLD if feed_catch else h.MINT)
	var message := "Drag to the other wheel   •   Esc cancels"
	if docked: message = "Release to open the clutch" if g.releasing else "Release to fit Overdrive"
	elif drop>=0:
		message = "Release to stamp brass" if drop else "Release to lift faster"
		if s.couplings[0]==2 and (s.sun_die if drop else s.sun_rollers): message = "Already fitted   •   Release to keep"
	elif not tray: guide_cross(h,cross_from)
	if cross_new:
		var cost: int = s.lift_price(4)
		var order := "Pay %d brass"%cost if s.brass>=cost else "Plan at %d brass"%cost
		if docked:
			message = order+"   •   Overdrive without tools"
			if feed_catch and offer: message = "Drop here for plain Overdrive   •   Continue to "+("Lift" if cross_from else "Stamp")+" for Torque"
		elif drop>=0: message = order+"   •   "+current+"   •   "+("Stamp brass" if drop else "Lift faster")
		elif tray: message = current+"   •   Drop on Lift or Stamp   •   Esc cancels"
		else: message = current+"   •   Cross to order with a tool or drag to the hub"
	var source := Vector2(59,60) if tray else wheel_center(g,cross_from)
	var p: Vector2 = pointer if tray else g.pointer
	if not tray and p.distance_to(source)>5:
		h.draw_line(source,p,h.INK,5,true)
		h.draw_dashed_line(source,p,h.MINT,2,7,true,true)
	bearing(h,p,0.)
	if offer and not docked:
		var mode := "Torque" if feed_catch else direct
		var peak: float = s.stall_torque()/s.ratio(s.drive and not feed_catch)
		mode += " %.1f N·m"%peak
		if feed_catch and saving: mode = "Speed %.1f → "%(s.stall_torque()/s.ratio(true))+mode
		var hint := "C for "+plan
		if radius>0: hint = "Via hub or "+hint
		if feed_catch: hint = "C to cancel shift"
		if saving:
			var wait: float = jack_quotes[2].x
			if is_finite(wait): mode += "   •   Pay in "+h.duration_text(wait)
		h.panel(202,697,876,88,h.INK,h.GOLD,15)
		h.label(202,730,message,19,h.WHITE,true,876)
		h.label(202,763,mode+"   •   "+hint,18,h.MINT,true,876)
		return
	h.panel(330,709,620,65,h.INK,h.GOLD,15)
	h.label(330,749,message,17 if docked and offer else 19,h.WHITE,true,620)
