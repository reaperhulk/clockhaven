extends RefCounted
## A blank can finish cutting while it is being dragged. Keep the same
## slot and only ever charge the lower, live price on release.
const AUTO := Rect2(288,624,704,130)
const CREST := Rect2(23,24,301,73)
const FREE := Rect2(23,24,222,73)
var from_reward := false
var source_site := 0
const TRAY := Rect2(402,110,476,63)
var slot := -1
var ceiling := 0
var origin := Vector2.ZERO
var pointer := Vector2.ZERO
var from_press := false
var from_blank := false
var stamp_cost := 0
var forge_eta := INF
const STOP := Rect2(469,650,342,66)

func routing() -> bool:
	return from_blank and slot==0

func begin_blank(g,p: Vector2):
	tower_drag = false
	from_reward = false
	queue_step = -1
	sun_site = 0
	sun_step = g.state.projects[0] if ready_for_pair(g) else -1
	star_step = -1
	refresh = 0
	roof_hits.clear()
	from_blank = true
	stamp_cost = 0
	from_press = false
	slot = 0
	origin = p
	pointer = p

func early(s) -> bool:
	return s.early_press() and not s.bridge_gears.is_empty()

func tray_available(g) -> bool:
	if not g.state.levels[3]: return false
	if g.north.browsing or g.hud.production.opened or g.carillon.armed or g.carillon.last_strike>0: return false
	var rollers = g.hud.production.rollers
	return not rollers.jack_ready(g) and not (g.region==1 and g.state.can_start_feed() and rollers.can_cross(g))

func reward_ready(g) -> bool:
	return g.state.bridge_gears.has(0) and tray_available(g)

# Keep the uppermost fitted gear on each bridge reachable at city
# scale. A newly cut gear always gets the first turn in the tray.
func fitted_sites(g) -> Array:
	var s = g.state
	if g.region or g.inspecting or s.bridge_gears.has(0) or not tray_available(g) or s.complete(5): return []
	var sites := []
	for site in [3,4]:
		if s.bridge_gears.has(site): sites.append(site)
	return sites

func tray_site(g,p: Vector2) -> int:
	var sites := fitted_sites(g)
	if sites.is_empty() or not FREE.has_point(p): return 0
	return sites[0] if sites.size()==1 or p.x<FREE.get_center().x else sites[1]

func bells(h):
	h.panel(251,24,73,73,h.INK,h.EDGE,15,"carillon")
	h.label(251,54,"Bells",16,h.GOLD,true,73)
	h.label(251,79,"[B]",15,h.MINT,false,73)

func rack(h):
	var g = h.game
	var sites := fitted_sites(g)
	var width := FREE.size.x/sites.size()
	for i in sites.size():
		var x := FREE.position.x+i*width
		var site: int = sites[i]
		var fine: bool = g.state.precision_gear(g.state.bridge_gears.rfind(site))
		var tint: Color = h.GOLD if tray_site(g,h.mouse)==site else h.MINT
		h.panel(x,24,width-2,73,h.INK,tint,14)
		var point := Vector2(x+width*.5,43) if sites.size()==2 else Vector2(x+29,60)
		h.cog(point,12 if sites.size()==2 else 17,h.GOLD,0.,12)
		if fine: h.ring(point,15 if sites.size()==2 else 22,h.GOLD)
		var bonus := ("+3" if fine else "+2")+" N·m" if site==3 else ("+20%" if fine else "+15%")+" brass"
		if sites.size()==2:
			h.label(x,73,"Drag "+g.state.REGIONS[site],13,h.WHITE,true,width-2)
			h.label(x,90,bonus,13,tint,false,width-2)
		else:
			h.label(x+57,54,g.state.REGIONS[site]+" gear",17,h.WHITE,true)
			h.label(x+57,79,"Drag   •   "+bonus,14,tint)
	bells(h)

func reward(h):
	var s = h.game.state
	var index: int = s.bridge_gears.find(0)
	var fine: bool = s.precision_gear(index)
	var tint: Color = h.MINT if FREE.has_point(h.mouse) else h.GOLD
	h.panel(23,24,222,73,h.INK,tint,15)
	h.cog(Vector2(52,60),17,h.GOLD,0.,12)
	if fine: h.ring(Vector2(52,60),22,h.GOLD)
	h.label(80,54,"Drag precision gear" if fine else "Drag bridge gear",15 if fine else 16,h.WHITE,true)
	h.label(80,79,"+3 N·m or +20% brass" if fine else "+2 N·m or +15% brass",14,tint)
	bells(h)

func box(panel,g) -> Rect2:
	if reward_ready(g) or fitted_sites(g): return FREE
	if early(g.state):
		if not panel.opened: return TRAY if g.north.browsing else CREST
	elif not g.state.levels[3]: return Rect2()
	if panel.opened: return Rect2(51,105+panel.body_height(g.state),470,58)
	if g.north.browsing and not g.north.detail and not g.state.complete(5): return TRAY
	return Rect2()

func begin(g,b: Rect2,p: Vector2,site := 0):
	var s = g.state
	sun_site = 0
	queue_step = s.projects[0] if queue_view(g) else -1
	star_refresh = 0
	star_step = s.projects[1] if star_view(g) else -1
	sun_step = s.projects[0] if ready_for_pair(g) else -1
	var index := floori((p.x-b.position.x-5)/47.)
	source_site = site
	via_site = 0
	lift_steps = s.projects.slice(2,5) if b==FREE and idle_bridges(g) else []
	from_reward = b==FREE
	if from_reward:
		if not site: source_site = tray_site(g,p)
		index = s.bridge_gears.rfind(source_site) if source_site else s.bridge_gears.find(0)
		if index<0: return
	elif early(s): index = 0
	elif index not in range(3):
		index = s.bridge_gears.find(0)
		if index<0: index = mini(2,s.bridge_gears.size())
	ceiling = s.bridge_price(index)
	if ceiling<0: return
	refresh = 0
	roof_hits.clear()
	hub_point = Vector2.INF
	from_blank = false
	stamp_cost = 0
	from_press = early(s)
	tower_drag = from_press and tower_open(g)
	slot = index
	origin = p
	pointer = p

# In the city the actual arbor is a drop target. Keep both forecasts
# reachable if a tower, a close zoom or another card obscures a roof.
var roof_hits := {}

func city(g) -> bool:
	return (early(g.state) or routing()) and not g.region and not g.north.browsing and not g.inspecting

var hover_key := []
var hover_hit := false
var hover_until := 0

func pickup(g,p: Vector2,preview := false) -> bool:
	if routing() or p.y<110 or p.y>704: return false
	var queued: bool = g.state.sun_pair()!=0
	if queued:
		if not queue_view(g): return false
	elif not city(g) or g.state.bridge_gears[0] not in [3,4]: return false
	var id: int = -1 if queued else g.state.bridge_gears[0]-3
	if not queued and (g.state.jobs.has(id) or g.state.workshop_order==id or g.state.seated[id]>0): return false
	var part = g.island.star_coupling if queued else g.island.roof_coupling
	if not is_instance_valid(part) or not part.is_visible_in_tree(): return false
	var center := pickup_center(g)
	if p.distance_to(center)>maxf(16,232./g.zoom): return false
	for rect in g.hud.hits.values()+g.hud.pins.values():
		if rect.has_point(p): return false
	# When the projected hub is tiny, allow a small hit margin but
	# still test visibility at the center to reject a hidden shaft.
	var sample := center if g.zoom>13. else p
	# Hover may reuse a recent visibility test. A press always samples
	# the current frame so moving scenery cannot intercept a transfer.
	var key := [id,center,g.zoom,g.pitch,g.yaw,sample.round()]
	if preview and key==hover_key and Time.get_ticks_msec()<hover_until: return hover_hit
	hover_key = key
	hover_until = Time.get_ticks_msec()+120
	var hit := preload("res://orbit_pick.gd").new().pick(g.island,g.camera,sample)
	var local: Vector3 = part.to_local(hit)
	hover_hit = local.y>=0 and local.y<=.19 and Vector2(local.x,local.z).length()<=.263
	return hover_hit

# Only the exposed face of the top coupling is removable. Leave
# the hand key and the projected bridge control available underneath.
func top_gear(g,p: Vector2,preview := false) -> int:
	if not g.state.levels[3] or g.zoom>10 or g.north.browsing or g.inspecting or g.placing: return 0
	if p.y<110 or p.y>700 or g.on_key(p): return 0
	for site in [3,4]:
		if not g.state.bridge_gears.has(site) or not g.island.districts.lines.has(site) or g.island.districts.deploying.has(site): continue
		var line = g.island.districts.lines[site]
		var part: MeshInstance3D = line.fitted
		if not part or not part.is_visible_in_tree(): continue
		var center := face(g,part)
		if p.distance_to(center)>224./g.zoom or p.distance_to(reward_hub(g,site))<10: continue
		for rect in g.hud.hits.values()+g.hud.pins.values():
			if rect.has_point(p): return 0
		var key := [site,center,g.zoom,g.pitch,g.yaw,p.round()]
		if not preview or key!=hover_key or Time.get_ticks_msec()>=hover_until:
			hover_key = key
			hover_until = Time.get_ticks_msec()+120
			var hit := preload("res://orbit_pick.gd").new().pick(g.island,g.camera,p)
			var local := part.to_local(hit)
			var depth := part.mesh.get_aabb().end.y-local.y
			hover_hit = depth>=-.001 and depth<.036 and Vector2(local.x,local.z).length()<=.26
		if hover_hit: return site
	return 0

func face(g,part: MeshInstance3D) -> Vector2:
	return g.screen_point(part.to_global(Vector3.UP*(part.mesh.get_aabb().end.y-.022)))

func pickup_center(g) -> Vector2:
	if g.state.sun_pair(): return g.screen_point(g.island.star_coupling.to_global(Vector3.UP*.064))
	return projected(g,g.state.bridge_gears[0])

func projected(g,site: int) -> Vector2:
	return g.screen_point(g.island.coupling_point(g.state,site-3))

# Anchor the free wheel to the live bridge. Keep both cards usable
# when the camera crops one district or a tower hides the spindle.
func reward_hub(g,site: int) -> Vector2:
	return g.hud.production.torque.priority.hub(g,site)

func drop_center(g,site: int) -> Vector2:
	var part: MeshInstance3D = g.island.districts.lines[site].fitted
	return face(g,part) if part and part.is_visible_in_tree() else reward_hub(g,site)

func drop_radius(g) -> float:
	return maxf(43.,220./g.zoom)

func card(g,site: int) -> Rect2:
	if from_reward and slot>=0:
		var left := reward_hub(g,3).x<=reward_hub(g,4).x
		return Rect2(26 if left==(site==3) else 874,121,380,158)
	if city(g):
		var left := projected(g,3).x<=projected(g,4).x
		return Rect2(25 if left==(site==3) else 875,416 if g.state.clutch_available(0) or forging_auto(g) else 555,380,190)
	return Rect2(socket(g,site)+Vector2(-190,54),Vector2(380,190 if early(g.state) or routing() else 158))

func roof(g,site: int,feed := false) -> Vector2:
	if feed:
		if g.region or g.inspecting or g.north.browsing or not blank(g): return Vector2.INF
	elif not city(g): return Vector2.INF
	var p := projected(g,site)
	if not Rect2(49,151,1182,589).has_point(p): return Vector2.INF
	if g.state.clutch_available(0) and AUTO.grow(46).has_point(p): return Vector2.INF
	if forging_auto(g) and FORGE_AUTO.grow(46).has_point(p): return Vector2.INF
	if routing() and g.state.forge_site and STOP.grow(46).has_point(p): return Vector2.INF
	if feed and not Rect2(60,250,1160,398).has_point(p): return Vector2.INF
	for i in [3,4]:
		if not feed and card(g,i).grow(46).has_point(p): return Vector2.INF
	if p.distance_to(projected(g,7-site))<94: return Vector2.INF
	var center: Vector3 = g.island.coupling_point(g.state,site-3)
	if not roof_hits.has(site) or not roof_hits[site][0].is_equal_approx(p):
		var hit := preload("res://orbit_pick.gd").new().pick(g.island,g.camera,p)
		roof_hits[site] = [p,hit.distance_to(center)<.22]
	return p if roof_hits[site][1] else Vector2.INF

func socket(g,site: int) -> Vector2:
	if from_reward and slot>=0:
		var spot := drop_center(g,site)
		var radius := drop_radius(g)+3
		var fallback := card(g,site).get_center()
		if not Rect2(4,109,1272,687).grow(-radius).has_point(spot): return fallback
		if g.state.clutch_available(slot) and AUTO.grow(radius).has_point(spot): return fallback
		for other in [3,4]:
			if card(g,other).grow(radius).has_point(spot): return fallback
		if spot.distance_to(drop_center(g,7-site))<2*radius+4: return fallback
		if not roof_hits.has(site) or roof_hits[site][0]!=spot:
			var hit := preload("res://orbit_pick.gd").new().pick(g.island,g.camera,spot)
			roof_hits[site] = [spot,hit.distance_to(g.island.districts.lines[site].origin)<.45]
		return spot if roof_hits[site][1] else fallback
	if pairing(g) or queueing(g) or (slot==0 and tower_drag): return Vector2(225 if site==3 else 1055,211)
	if star_offer(g):
		var hub: Vector2 = g.screen_point(g.island.districts.lines[2].origin)
		# Leave the 3D pickup exposed when the camera swings behind the dome.
		var x := 204. if site==3 else 1076.
		if absf(hub.x-x)<242: x = 640.
		return Vector2(x,286)
	if city(g):
		var spot := roof(g,site)
		return spot if spot.is_finite() else card(g,site).get_center()
	if early(g.state) or not g.north.browsing or g.north.detail or g.state.complete(5):
		if g.state.clutch_available(0) or forging_auto(g): return Vector2(225 if site==3 else 1055,310)
		return Vector2(335 if site==3 else 945,340)
	var p: Vector2 = g.screen_point(g.region_point(site))
	var other: Vector2 = g.screen_point(g.region_point(7-site))
	var left := p.x<other.x or (p.x==other.x and site==3)
	var mid := clampf((p.x+other.x)*.5,400,880)
	p.x = clampf(p.x,200,mid-200) if left else clampf(p.x,mid+200,1080)
	return p.clamp(Vector2(200,185),Vector2(1080,400 if g.state.clutch_available(slot) else 504))

# Test the retaining cap once per view while holding the gear. A
# shift-click ray ignores the glow and stops at the first solid face.
var hub_point := Vector2.INF
var hub_visible := false
const CAP := Vector3(0,.216,0)

const FORGE_AUTO := Rect2(421,486,438,144)

func forging_auto(g) -> bool:
	return routing() and g.state.can_forge_auto()

func windmill(g,route := false) -> Vector2:
	if g.north.browsing or (not route and not g.state.clutch_available(slot) and not forging_auto(g)): return Vector2.INF
	var hub = g.island.districts.sail_hub
	if not is_instance_valid(hub) or not hub.is_visible_in_tree(): return Vector2.INF
	if hub.global_basis.y.normalized().dot(g.camera.basis.z)<.25: return Vector2.INF
	var center: Vector3 = hub.to_global(CAP)
	var part = g.island.windmill_coupling
	if is_instance_valid(part) and part.is_visible_in_tree():
		center = part.to_global(Vector3.UP*.086)
	var p: Vector2 = g.screen_point(center)
	if not Rect2(55,155,1170,420).has_point(p): return Vector2.INF
	if not route:
		if forging_auto(g) and FORGE_AUTO.grow(48).has_point(p): return Vector2.INF
		for site in [3,4]:
			var q := socket(g,site)
			if q.distance_to(p)<100 or card(g,site).grow(48).has_point(p): return Vector2.INF
	if not hub_point.is_finite() or not hub_point.is_equal_approx(p):
		hub_point = p
		var hit := preload("res://orbit_pick.gd").new().pick(g.island,g.camera,p)
		hub_visible = hit.distance_to(center)<.01
	return p if hub_visible else Vector2.INF

const STAR_TRACK := Rect2(226,109,828,118)
var star_step := -1
var star_paths := []
var windmill_paths := []
var windmill_pair := 1
var star_refresh := 0

func star_view(g) -> bool:
	return g.region==2 and not g.north.browsing and not g.hud.production.opened and not g.inspecting and not g.bridge_connecting() and (g.state.can_index_star() or g.state.indexing_star())

func star_offer(g) -> bool:
	return slot==0 and star_step>=0 and star_step==g.state.projects[1] and star_view(g)

func star_drum(g) -> Vector2:
	var p: Vector2 = g.screen_point(g.island.districts.lines[2].origin)
	if not Rect2(48,279,1184,292).has_point(p): return Vector2.INF
	for site in [3,4]:
		if p.distance_to(socket(g,site))<102 or card(g,site).grow(50).has_point(p): return Vector2.INF
	return p

var star_quotes := {}
var star_drums := {}
var star_preview := 1
const DOME_PLAN := 3

func star_choice(s) -> bool:
	return not s.indexing_star() and s.order!=2 and not s.jobs.has(5)

func star_card(pair: int) -> Rect2:
	return Rect2(334+310*(pair-1),13,302,88)

func star_pair(s,p: Vector2) -> int:
	if star_card(DOME_PLAN).has_point(p) and s.can_program_dome(): return DOME_PLAN
	if star_choice(s) or s.can_queue_star():
		for pair in [1,2]:
			if star_card(pair).has_point(p): return pair
	return 0

func draw_star_choices(h,hover: int):
	var s = h.game.state
	for pair in [1,2]:
		var b := star_card(pair)
		var times: Array = star_quotes[pair]
		var selected: bool = hover==s.STAR_INDEX and pair==star_preview
		var blocked := times.is_empty() or not is_finite(times.back())
		var tint: Color = h.CORAL if blocked else h.MINT
		var edge: Color = h.GOLD if selected else tint
		var x := b.position.x
		h.panel(x,b.position.y,b.size.x,b.size.y,Color("14433f") if selected else h.INK,edge,14)
		h.label(x,39,"%s   •   %.1f N·m drum"%[h.PAIRS[pair-1],star_drums[pair]],20,edge,true,b.size.x)
		if times.is_empty(): continue
		var first: String = s.job_name(5)+"   "+span(h,times.front())
		h.label(x,65,first,17,h.WHITE,false,b.size.x)
		var result := "Orrery   "+span(h,times.back())
		if blocked: result = "Stalls at "+s.PROJECTS[1][star_step+times.size()-1]
		h.label(x,88,result,17,tint,true,b.size.x)

	if star_quotes.has(DOME_PLAN):
		var b := star_card(DOME_PLAN)
		var times: Array = star_quotes[DOME_PLAN]
		var selected := star_preview==DOME_PLAN
		var edge: Color = h.GOLD if selected else h.MINT
		var x := b.position.x
		h.panel(x,b.position.y,b.size.x,b.size.y,Color("14433f") if selected else h.INK,edge,14)
		h.label(x,39,"Overdrive → Reduction",20,edge,true,b.size.x)
		h.label(x,65,"Shift after Lantern row",17,h.WHITE,false,b.size.x)
		h.label(x,88,"Orrery   "+span(h,times.back()),17,h.MINT if is_finite(times.back()) else h.CORAL,true,b.size.x)

func refresh_star_queue(s):
	star_preview = star_pair(s,pointer)
	if not star_preview and not STAR_TRACK.has_point(pointer): star_preview = s.star_pair()
	if Time.get_ticks_msec()>=star_refresh or not star_quotes.has(0):
		star_quotes.clear()
		for pair in 3:
			var trial = s.simulation_copy()
			trial.queue_star(pair)
			star_quotes[pair] = trial.star_times()
		windmill_paths = []
		star_refresh = Time.get_ticks_msec()+300
	star_paths = star_quotes[star_preview]
	if not windmill_paths or windmill_pair!=star_preview:
		windmill_pair = star_preview
		var manual = s.simulation_copy()
		manual.queue_star(star_preview)
		windmill_paths = manual.star_times(true)

func draw_star_queue(h):
	var s = h.game.state
	var next: String = s.PROJECTS[1][star_step+1]
	for pair in [1,2]:
		var b := star_card(pair)
		var x := b.position.x
		var times: Array = star_quotes[pair]
		var selected: bool = pair==star_preview
		var edge: Color = h.GOLD if selected else h.MINT
		var result: String = "Orrery in "+span(h,times.back())
		if not is_finite(times.back()): result = "Stalls at "+s.PROJECTS[1][star_step+times.size()-1]
		h.panel(x,b.position.y,b.size.x,b.size.y,Color("14433f") if selected else h.INK,edge,14)
		h.label(x,39,next+"   •   "+h.PAIRS[pair-1],19,edge,true,b.size.x)
		h.label(x,64,result,17,h.WHITE if is_finite(times.back()) else h.CORAL,false,b.size.x)
		var action := "Queued" if s.star_pair()==pair else "Drop to queue"
		if star_step==0: action += "   •   %.1f N·m now"%s.drum_capacity(2,pair)
		h.label(x,87,action,16,edge,true,b.size.x)

func refresh_star(s):
	if s.can_queue_star():
		refresh_star_queue(s)
		return
	var choice := star_choice(s)
	star_preview = maxi(1,star_pair(s,pointer))
	if Time.get_ticks_msec()>=star_refresh or star_quotes.has(0) or choice!=star_quotes.has(2) or s.can_program_dome()!=star_quotes.has(DOME_PLAN):
		star_quotes = {1:s.star_times()}
		if choice:
			star_quotes[2] = s.star_times(false,2)
			if s.can_program_dome(): star_quotes[DOME_PLAN] = s.star_times(false,2,true)
			var trial = s.simulation_copy()
			trial.bridge_gears[0] = s.STAR_INDEX
			for pair in [1,2]: star_drums[pair] = trial.drum_capacity(2,pair)
		windmill_paths = []
		star_refresh = Time.get_ticks_msec()+300
	star_paths = star_quotes[star_preview]
	if not windmill_paths or windmill_pair!=star_preview:
		windmill_pair = star_preview
		windmill_paths = s.star_times(true,mini(2,star_preview),star_preview==DOME_PLAN)

func draw_star(h,hover: int):
	var g = h.game
	var s = g.state
	var choice: bool = star_choice(s) or s.can_queue_star()
	refresh_star(s)
	var active: bool = s.indexing_star()
	var color: Color = h.GOLD if hover==s.STAR_INDEX or active else h.MINT
	var drum := star_drum(g)
	if drum.is_finite():
		h.ring(drum,46,color)
		h.ring(drum,43,color,.5)
	if s.can_queue_star():
		draw_star_queue(h)
	elif choice:
		draw_star_choices(h,hover)
	else:
		var title := "Drop on the track to run Starwatch   •   Keep current order"
		if active: title = "Starwatch running   •   Move gear to stop after this order"
		h.panel(226,19,828,82,h.INK,color,16)
		h.label(226,50,title,22,color,true,828)
		h.label(226,81,"Pay at each start   •   Last ratio carries over   •   Trade roof bonus for automatic orders",16,h.WHITE,false,828)
	h.panel(226,109,828,118,h.INK,color,16)
	if choice:
		var hint := "Drop on a pair for automatic orders   •   Hub or track uses Reduction"
		if s.can_queue_star():
			hint = s.job_name(5)+" keeps turning   •   Drop on the track to carry the final ratio forward"
			if not s.jobs.has(5):
				var first: int = s.star_resume if s.star_resume else s.ordered_slot
				hint = "Saving for "+s.job_name(5)+" in "+h.PAIRS[first-1]+"   •   Drop on a pair for "+s.PROJECTS[1][star_step+1]
			if star_step==0 and is_finite(star_paths.front()) and not is_finite(star_quotes[2].back()) and is_finite(star_quotes[1].back()):
				var phase := "Lantern row turning" if s.jobs.has(5) else "Saving for Lantern row"
				var advice := "Choose Reduction"
				if s.star_pair()==1: advice = "Reduction queued"
				if star_preview==2: advice = "Overdrive would stall"
				if STAR_TRACK.has_point(pointer) and s.star_pair():
					advice = "Clear shift" if is_finite(star_quotes[0].back()) else "Clearing shift would stall"
				hint = "%s   •   Dome needs %.1f N·m   •   %s"%[phase,s.holding(s.LIFTS[1][1][3]),advice]
			elif s.jobs.has(5) and not is_finite(star_paths.front()): hint = "Current lift stalls   •   Shift now before setting the next pair"
		elif star_preview==DOME_PLAN or (star_preview==2 and star_quotes.has(DOME_PLAN) and not is_finite(star_paths.back())):
			var load_nm: float = s.holding(s.LIFTS[1][1][3])
			var action := "Auto shift" if star_preview==DOME_PLAN else "Drop on Overdrive → Reduction"
			hint = "Dome needs %.1f N·m   •   %s   •   %.1f → %.1f N·m"%[load_nm,action,star_drums[2],star_drums[1]]
		elif hover==s.STAR_INDEX:
			hint = h.PAIRS[star_preview-1]+" carries forward   •   Pay at each start   •   Replaces roof bonus"
			if star_paths and not is_finite(star_paths.back()):
				var fix := "Switch to Reduction [1]" if star_preview==2 and is_finite(star_quotes[1].back()) else "Check torque before starting"
				hint = h.PAIRS[star_preview-1]+" stalls   •   "+fix
		h.label(226,132,hint,16,color,false,828)
	for i in 3:
		var x := 226+276*i
		if i: h.draw_line(Vector2(x,141 if choice else 121),Vector2(x,215),h.EDGE,2)
		var current: bool = i==star_step
		var tint: Color = h.GOLD if current else h.MINT
		var paid: bool = i<star_step or (current and s.jobs.has(5))
		var cost := "Paid" if paid else "%d brass"%s.PROJECT_COSTS[1][i]
		if current and not paid and s.brass<s.lift_price(5):
			cost = "%d / %d brass"%[floori(s.brass),s.lift_price(5)]
		var time := "Complete" if i<star_step else "Waiting"
		if i>=star_step and i-star_step<star_paths.size():
			var t: float = star_paths[i-star_step]
			time = "Finish in "+h.duration_text(t) if is_finite(t) else "Stalled"
			if not is_finite(t): tint = h.CORAL
		h.label(x,159 if choice else 142,s.PROJECTS[1][i],20,tint,true,276)
		h.label(x,186 if choice else 174,cost,17,h.WHITE,false,276)
		h.label(x,213 if choice else 205,time,17,tint,false,276)

func target(g,p: Vector2) -> int:
	if star_offer(g) and (star_pair(g.state,p) or STAR_TRACK.has_point(p) or p.distance_to(star_drum(g))<=46): return g.state.STAR_INDEX
	if forging_auto(g) and (FORGE_AUTO.has_point(p) or p.distance_to(windmill(g))<46): return g.state.WINDMILL_CLUTCH
	if g.state.clutch_available(slot) and (AUTO.has_point(p) or p.distance_to(windmill(g))<46): return g.state.WINDMILL_CLUTCH
	for site in [3,4]:
		var center := socket(g,site)
		if card(g,site).has_point(p): return site
		if from_reward:
			var r := drop_radius(g)
			if not card(g,site).has_point(center) and ((p-center)/Vector2(r,maxf(43.,r*g.view_sine))).length()<=1: return site
		elif p.distance_to(center)<=(46 if city(g) else 54): return site
	return 0

# A Sunwheel order needs two deliberate contacts in one drag. Dropping
# directly on a workshop remains a free transfer, even with a full till.
var sun_site := 0
var sun_step := -1
var sun_paths := {}
var sun_paid := false

var queue_step := -1
var queue_times := [Vector2.INF,Vector2.INF]
var manual_times := {}

func queue_view(g) -> bool:
	return g.region==1 and g.state.can_queue_sun() and not g.inspecting and not g.north.browsing and not g.hud.production.opened

func queueing(g) -> bool:
	return slot==0 and queue_step>=0 and g.state.projects[0]==queue_step and queue_view(g)

func draw_queue(h):
	var s = h.game.state
	var pair := draw_pair_tags(h)
	var name: String = s.PROJECTS[0][queue_step+1]
	var price: int = s.PROJECT_COSTS[0][queue_step+1]
	var title := "Drop on a pair to queue %s   •   Pay %d brass at start"%[name,price]
	if pair: title = "Queue %s in %s   •   Pay %d brass at start"%[name,h.PAIRS[pair-1],price]
	h.panel(141,12,998,102,h.INK,h.GOLD,16)
	h.label(141,41,title,21,h.GOLD,true,998)
	var first: Vector2 = queue_times[0]
	var note: String = "Gear returns to the press after "+s.job_name(4)
	if s.bridge_gears[0]:
		var cost := "Give up 2 N·m" if s.bridge_gears[0]==3 else "Give up 15% brass"
		note = "%s until %s finishes in %s"%[cost,s.job_name(4),span(h,first.x)]
	if not is_finite(first.x): note = "Removing the gear stalls "+s.job_name(4)
	var warning: bool = pair!=0 and not is_finite(queue_times[pair-1].y)
	note += "   •   Drop on a workshop for manual orders"
	if warning:
		note = "This setup stalls   •   "
		if is_finite(queue_times[2-pair].y): note += "Choose "+h.PAIRS[2-pair]+" instead"
		else: note += "Keep the gear on Gearmill or shift the main drive to Torque"
	h.label(141,69,note,16,h.CORAL if warning else h.WHITE,false,998)
	for i in 2:
		var eta: Vector2 = queue_times[i]
		var line: String = "%s   •   %s"%[h.PAIRS[i],name+" in "+span(h,eta.y) if is_finite(eta.y) else "Stalled"]
		h.label(141+i*499,99,line,18,h.CORAL if not is_finite(eta.y) else h.GOLD if pair==i+1 else h.MINT,true,499)

# Once the Windmill is paid for, a workshop can be fitted on its own
# or coupled to a Torque downshift via the actual Sunwheel gears.
var tower_drag := false
var tower_paths := {}

func tower_open(g) -> bool:
	var s = g.state
	return g.region==1 and not g.inspecting and not g.hud.production.opened and s.live_district()==1 and s.can_set_cam(1) and not s.cam_slot(1)

func tower_route(g,site: int,pair: int) -> Dictionary:
	var trial = g.state.simulation_copy()
	trial.fit_bridge_gear(0,site)
	if pair:
		trial.shift(false,g.island.pending_input())
		trial.fit(1,pair)
	var cap: float = trial.drum_capacity(1,trial.output_slot(1))
	var path = trial.lift_path(trial,4)
	return {"capacity":cap,"finish":path.finish,"brass":path.finish_brass}

func drop_tower(g,pair: int):
	var s = g.state
	if not tower_open(g) or not sun_site or not is_finite(tower_route(g,sun_site,pair).finish): return
	var before: float = s.drum_capacity(1,s.output_slot(1))
	if s.bridge_gears[0]!=sun_site and not s.fit_bridge_gear(0,sun_site): return
	if s.drive:
		s.shift(false,g.island.pending_input())
		g.shifts += 1
	s.fit(1,pair)
	fitted(g,sun_site)
	g.hud.production.torque.confirm_shift(g,before)
	g.hud.notify("%s   •   Drum %.1f → %.1f N·m"%[s.forge_name(sun_site),before,s.drum_capacity(1,pair)])
	g.play_sound(g.SEAT)
	g.save()

func draw_tower(h):
	var g = h.game
	var s = g.state
	var stamp := [s.drive,s.couplings[0],s.bridge_gears[0],s.reserve>0,s.queued_winds,s.twin_press]
	if stamp!=sun_key or Time.get_ticks_msec()>=refresh:
		sun_key = stamp
		refresh = Time.get_ticks_msec()+250
		for site in [3,4]:
			for n in 3: tower_paths[Vector2i(site,n)] = tower_route(g,site,n)
	var pair := draw_pair_tags(h)
	var hover := target(g,pointer)
	var need: float = s.lift_weight(4)
	var before: float = s.drum_capacity(1,s.output_slot(1))
	var title := "Windmill   •   Drum %.1f N·m"%before
	var hint := "Drop on a workshop to fit only   •   Drag through its cog to a pair for Torque"
	if sun_site or hover:
		var site := hover if hover else sun_site
		var route: Dictionary = tower_paths[Vector2i(site,pair)]
		var mode: String = "Torque + "+h.PAIRS[pair-1] if pair else "Fit only"
		title = "%s   •   %s   •   %.1f → %.1f N·m"%[s.forge_name(site),mode,before,route.capacity]
		if pair:
			hint = "Would stall   •   Release to cancel"
			if is_finite(route.finish):
				hint = "Release to fit and shift   •   Windmill in %s   •   %s brass at finish"%[span(h,route.finish),h.balance(route.brass)]
		elif sun_site:
			hint = "Continue to a gear pair for Torque   •   Esc cancels"
		if hover and not is_finite(route.finish): hint = "Would stall   •   Drag through the workshop cog to Reduction"
		elif not pair and not hover: hint = "Drop on a gear pair to shift   •   Release here to cancel"
	title += "   •   Load %.1f N·m"%need
	h.panel(140,20,1000,90,h.INK,h.GOLD,16)
	h.label(140,55,title,22,h.GOLD,true,1000)
	h.label(140,88,hint,17,h.WHITE,false,1000)
	for site in [3,4]:
		var selected: bool = site==(hover if hover else sun_site)
		var tint: Color = h.GOLD if selected else h.MINT
		var center := socket(g,site)
		h.ring(center,46,tint)
		h.cog(center,26,tint,0.,12)
		var b := card(g,site)
		var x := b.position.x
		var y := b.position.y
		h.panel(x,y,380,190,h.INK,tint,16)
		h.label(x,y+32,s.forge_name(site)+("   +2 N·m motor" if site==3 else "   +15% brass"),19,tint,true,380)
		h.label(x+14,y+61,"Gearing",15,h.FAINT)
		h.label(x+162,y+61,"N·m",15,h.FAINT,false,60)
		h.label(x+222,y+61,"Finish",15,h.FAINT,false,85)
		h.label(x+307,y+61,"Brass",15,h.FAINT,false,65)
		for n in 3:
			var q: Dictionary = tower_paths[Vector2i(site,n)]
			var row := y+94+n*36
			var color: Color = h.CORAL if not is_finite(q.finish) else h.GOLD if n==pair and selected and (pair or hover) else h.WHITE
			h.label(x+14,row,"Fit only" if not n else "Torque + "+h.PAIRS[n-1],15,color)
			h.label(x+162,row,"%.1f"%q.capacity,16,color,false,60)
			h.label(x+222,row,span(h,q.finish),15,color,false,85)
			h.label(x+307,row,h.balance(q.brass) if is_finite(q.finish) else "—",16,color,false,65)
	if not hover and not pair: h.cog(pointer,18,h.GOLD,0.,12)

func ready_for_pair(g) -> bool:
	var s = g.state
	var usable: bool = early(s) or (blank(g) and not s.forge_site)
	return g.region==1 and usable and not s.complete(1) and not g.bridge_connecting() and not g.inspecting and not g.north.browsing and not g.hud.production.opened and s.jobs.is_empty() and s.planned_job()<0

func pairing(g) -> bool:
	return slot==0 and sun_step>=0 and g.state.projects[0]==sun_step and ready_for_pair(g)

func pair_drop(g,p: Vector2,outlines := [],tags := []) -> int:
	if not queueing(g) and (not sun_site or not (pairing(g) or (tower_drag and tower_open(g)))): return 0
	if target(g,p) or p.y<115: return 0
	var line = g.island.districts.lines[1]
	var nearest := 0
	var distance := INF
	if not outlines: outlines = [g.hud.pair_outline(line,0),g.hud.pair_outline(line,1)]
	for i in 2:
		if not Geometry2D.is_point_in_polygon(p,outlines[i]): continue
		var d: float = g.pair_center(p,i+1).distance_squared_to(p)
		if d<distance:
			nearest = i+1
			distance = d
	if not nearest:
		if not tags: tags = pair_tags(g,outlines)
		for i in 2:
			if tags[i].has_point(p): return i+1
	return nearest

var fit_times := {}
var balances := {}
var sun_key := []
const OUTLOOK := 120.

var scrap_finish := {}

func cut_for(s,site: int) -> bool:
	if not stamp_cost: return s.route_scrap(site)
	if site not in [3,4] or stamp_cost!=s.forge_price() or not s.order_brass_gear(): return false
	return site==3 or s.route_scrap(4)

# Compare the same drive without the press, with cutting in progress,
# or with a gear that can already be fitted. The bonus begins at impact.
func compare_pairs(s):
	var paid: bool = s.brass>=s.lift_price(4)+stamp_cost
	var stamp := [stamp_cost,s.brass>=s.lift_price(4),s.drive,s.queued_winds,s.twin_press,s.sectors(),s.strike_at,floor(s.output_angle/TAU+.25)]
	if Time.get_ticks_msec()<refresh and paid==sun_paid and stamp==sun_key: return
	sun_key = stamp
	refresh = Time.get_ticks_msec()+300
	sun_paid = paid
	sun_paths.clear()
	scrap_finish.clear()
	fit_times.clear()
	balances.clear()
	if routing():
		var alone = s.simulation_copy()
		cut_for(alone,3)
		forge_eta = alone.run_forge()
	for site in ([0,3,4] if routing() else [3,4]):
		for pair in [1,2]:
			var trial = s.simulation_copy()
			if routing():
				if site: cut_for(trial,site)
			else: trial.fit_bridge_gear(0,site)
			if not trial.invest(1,sun_step,pair): trial.stage(1,pair)
			var key := Vector2i(site,pair)
			if stamp_cost and site:
				var free_cut = s.simulation_copy()
				free_cut.route_scrap(site)
				if not free_cut.invest(1,sun_step,pair): free_cut.stage(1,pair)
				scrap_finish[key] = free_cut.lift_path(free_cut,4).finish
			if routing():
				if site: fit_times[key] = trial.forge_seconds()
				var saving = trial.simulation_copy()
				saving.advance(OUTLOOK)
				balances[key] = saving.brass if saving.projects[0]>sun_step else INF
			sun_paths[key] = trial.lift_path(trial,4,false,true)

func cutting_hint(h,pair: int) -> String:
	var key := Vector2i(sun_site,pair)
	var t: float = fit_times[key]
	if not is_finite(t): return "Press stalled   •   Check the gearing or cancel with Esc"
	var cue: String = "Gear fits in "+h.duration_text(t)
	var baseline: float = scrap_finish[key] if stamp_cost else sun_paths[Vector2i(0,pair)].finish
	var cut = sun_paths[key]
	if not is_finite(cut.finish): return cue+"   •   Lift stalls"
	if not is_finite(baseline): return cue+"   •   Gear prevents a stall"
	var gain: float = baseline-cut.finish
	if absf(gain)>=.05: cue += "   •   Lift "+h.duration_text(absf(gain))+(" faster" if gain>0 else " slower")+(" than scrap" if stamp_cost else " than alone")
	if t>=cut.finish: cue += "   •   Bonus starts after lift"
	elif sun_site==3: cue += "   •   +%s N·m shaft during lift"%h.amount(h.game.state.GEAR_TORQUE/h.game.state.ratio(h.game.state.drive))
	else: cue += "   •   More brass during lift"
	return cue

# Place both captions against the same exclusions. At a quarter turn the
# two pairs stack vertically, so neither has a guaranteed free side.
func pair_tags(g,outlines: Array) -> Array[Rect2]:
	var occupied := [card(g,3).grow(8),card(g,4).grow(8)]
	for site in [3,4]:
		occupied.append(Rect2(socket(g,site)-Vector2(52,52),Vector2(104,104)))
	for outline in outlines:
		var bounds := Rect2(outline[0],Vector2.ZERO)
		for pt in outline: bounds = bounds.expand(pt)
		occupied.append(bounds.grow(10))
	var tags: Array[Rect2] = []
	for i in 2:
		var bounds: Rect2 = occupied[4+i]
		var best := Rect2()
		var score := INF
		for y in [bounds.end.y,bounds.position.y-36,bounds.get_center().y-18,472.,534.,596.,658.,720.]:
			for offset in [0,-55,55,-112,112,-174,174,-252,252]:
				var x := clampf(bounds.get_center().x+offset-73,10,1124)
				var box := Rect2(x,y,146,36)
				if y<122 or y>752: continue
				var d := box.get_center().distance_squared_to(bounds.get_center())
				if d>=score: continue
				var clear := true
				for other in occupied:
					if box.intersects(other):
						clear = false
						break
				if clear:
					best = box
					score = d
		tags.append(best)
		occupied.append(best.grow(10))
	return tags

func draw_pair_tags(h) -> int:
	var line = h.game.island.districts.lines[1]
	var outlines := [h.pair_outline(line,0),h.pair_outline(line,1)]
	var tags := pair_tags(h.game,outlines)
	var pair := pair_drop(h.game,pointer,outlines,tags)
	for i in 2:
		var outline: PackedVector2Array = outlines[i]
		var color: Color = h.GOLD if pair==i+1 else h.MINT
		h.draw_polyline(outline,h.INK,6,true)
		h.draw_polyline(outline,color,2,true)
		var box := tags[i]
		if not box.has_area(): continue
		var anchor := outline[0]
		var center := box.get_center()
		for pt in outline:
			if pt.distance_squared_to(center)<anchor.distance_squared_to(center): anchor = pt
		h.draw_line(anchor,center,h.INK,5,true)
		h.draw_line(anchor,center,color,2,true)
		h.panel(box.position.x,box.position.y,146,36,h.INK,color,12)
		h.label(box.position.x,box.position.y+24,h.PAIRS[i],17,color,true,146)
	return pair

func draw_pairs(h):
	var g = h.game
	var s = g.state
	compare_pairs(s)
	var pair := draw_pair_tags(h)
	var title: String = "%s   •   %d brass"%[s.job_name(4),s.lift_price(4)]
	var hint := "Drag through a workshop cog to a gear pair   •   Drop on the workshop alone to fit for free"
	if sun_site:
		title = s.NAMES[sun_site-3]+"   →   "+title
		hint = "Drop on a pair to order   •   Drop on a workshop to fit only   •   Esc cancels"
		if pair:
			var action := "Pay now" if sun_paid else "Start when funded"
			hint = h.PAIRS[pair-1]+"   •   "+action+"   •   Esc cancels"
	if routing():
		if pair:
			title += "   •   "+h.PAIRS[pair-1]+(" now" if sun_paid else " when funded")
			hint = cutting_hint(h,pair)
		else:
			title = "%s   •   %s costs %d brass"%["Stamp gear" if stamp_cost else "Mill scrap",s.job_name(4),s.lift_price(4)]
			hint = "Drop on a workshop to forge only   •   Drag through its cog to a pair to order the lift too"
			var hover := target(g,pointer)
			if hover:
				title = "Forge for "+s.NAMES[hover-3]+"   •   "+span(h,forge_eta)
				hint = "Release to forge only   •   Pass through the cog to a pair to add %s for %d brass"%[s.job_name(4),s.lift_price(4)]
			elif sun_site: hint = s.NAMES[sun_site-3]+" selected   •   Continue to a pair to add the lift   •   Esc cancels"
	if routing() and not s.strike_at:
		var price: int = s.forge_price()
		var mode := "Free scrap   •   Hold Shift to stamp for %d brass"%price
		if s.brass<price: mode = "Free scrap   •   Faster stamping needs %d brass"%price
		if stamp_cost:
			mode = "Stamp for %d brass   •   %s left for lift   •   Release Shift for free scrap"%[stamp_cost,h.balance(s.brass-stamp_cost)]
		h.panel(203,8,874,104,h.INK,h.GOLD,16)
		h.label(203,38,title,21,h.GOLD,true,874)
		h.label(203,68,hint,16,h.WHITE,false,874)
		h.label(203,96,mode,17,h.MINT,true,874)
	else:
		h.panel(203,26,874,86,h.INK,h.GOLD,16)
		h.label(203,61,title,23,h.GOLD,true,874)
		h.label(203,93,hint,16,h.WHITE,false,874)
	var best := Vector2(INF,INF)
	for key in sun_paths:
		if not key.x: continue
		var path = sun_paths[key]
		best = best.min(Vector2(path.finish,path.ready))
	var next: String = s.PROJECTS[0][sun_step+1] if sun_step<2 else s.NAMES[2]
	for site in [3,4]:
		var color: Color = h.GOLD if site==sun_site else h.MINT
		var cog := socket(g,site)
		h.ring(cog,46,color)
		h.cog(cog,26,color,0.,12)
		var box := card(g,site)
		var x := box.position.x
		var y := box.position.y
		h.panel(x,y,380,190,h.INK,color,16)
		var bonus := "   +2 N·m" if site==3 else "   +15% base brass"
		h.label(x,y+31,s.NAMES[site-3]+bonus,20,color,true,380)
		h.label(x+115,y+66,"Finish",16,h.WHITE,false,95)
		h.label(x+210,y+66,next+" funded",15,h.WHITE,false,165)
		h.draw_line(Vector2(x+16,y+77),Vector2(x+364,y+77),h.EDGE,2)
		var first := ""
		var funds := ""
		for i in 2:
			var path = sun_paths[Vector2i(site,i+1)]
			var row := y+109+36*i
			h.label(x+16,row,h.PAIRS[i],17,h.GOLD if site==sun_site and pair==i+1 else h.WHITE)
			h.label(x+115,row,span(h,path.finish),17,h.MINT if is_finite(path.finish) and path.finish<=best.x+.01 else h.WHITE,true,95)
			h.label(x+210,row,span(h,path.ready),17,h.MINT if is_finite(path.ready) and path.ready<=best.y+.01 else h.WHITE,true,165)
			if is_finite(path.finish) and path.finish<=best.x+.01: first = h.PAIRS[i]
			if is_finite(path.ready) and path.ready<=best.y+.01: funds = h.PAIRS[i]
		var benefit := "Times include saving and lifting"
		if first and funds: benefit = first+" is fastest for both" if first==funds else first+" to finish   •   "+funds+" to fund"
		elif first: benefit = first+" finishes "+s.job_name(4)+" first"
		elif funds: benefit = funds+" funds "+next+" first"
		if routing() and not first and not funds: benefit = "Includes cutting time and press load"
		if routing() and pair:
			var cash: float = balances[Vector2i(site,pair)]
			var base: float = balances[Vector2i(0,pair)]
			if is_finite(cash) and is_finite(base):
				benefit = "%+.1f brass in 2 min vs lift alone"%(cash-base)
		h.label(x,y+176,benefit,15,h.WHITE,false,380)
	if not target(g,pointer) and not pair: h.cog(pointer,18,h.GOLD,0.,12)

func fitted(g,site: int):
	g.island.drive_coupling(g.state)
	g.hud.quote_age = INF
	g.hud.workshop_age = INF
	g.hud.production.stamp.clear()
	g.hud.production.investment_key.clear()
	if site==g.state.WINDMILL_CLUTCH: g.hud.notify("Auto   •   Torque on lifts, brass between")
	elif site in [3,4] and early(g.state):
		var gain: float = g.state.GEAR_TORQUE/g.state.ratio(g.state.drive)
		g.hud.notify("Gearmill   •   +%s N·m base shaft"%g.hud.amount(gain) if site==3 else "Brassworks   •   +15% brass per turn")

# Passing through a real hub selects where the reward will work.
# Only a second, separate contact on a bridge pair orders construction.
var via_site := 0
var lift_steps := []
var lift_quotes := {}
var next_refresh := 0
var lift_snapshot

func idle_bridges(g) -> bool:
	var s = g.state
	return not g.region and not g.inspecting and not g.north.browsing and s.jobs.is_empty() and s.planned_job()<0 and (g.map_buildable(3) or g.map_buildable(4) or g.map_buildable(5))

func chain_ready(g) -> bool:
	return from_reward and not lift_steps.is_empty() and idle_bridges(g) and g.state.projects.slice(2,5)==lift_steps

func track_hub(g,p: Vector2):
	if via_site or not chain_ready(g): return
	for site in [3,4]:
		if p.distance_to(drop_center(g,site))>24: continue
		if socket(g,site)!=drop_center(g,site) or target(g,p)!=site: continue
		via_site = site
		next_refresh = 0

func next_box(g,id: int) -> Rect2:
	return Rect2(card(g,id).position+Vector2(0,166),Vector2(380,90))

func clear_pair(g,p: Vector2) -> bool:
	if not Rect2(0,110,1280,590).has_point(p) or target(g,p): return false
	for id in [3,4]:
		if (g.map_buildable(id) or g.map_buildable(5)) and next_box(g,id).has_point(p): return false
	return true

func next_pair(g,p: Vector2) -> Vector2i:
	if not via_site or not chain_ready(g) or not clear_pair(g,p): return Vector2i.ZERO
	for id in [3,4,5]:
		if not g.map_buildable(id): continue
		var pair: int = g.hud.bridge_part(p,id)
		if pair>0:
			# Never order from a sliver of a pair hidden by a card.
			var wheel = g.island.districts.lines[id].wheels[pair-1][0]
			var center: Vector2 = g.screen_point(wheel.global_position)
			if clear_pair(g,center) and g.hud.bridge_part(center,id)==pair: return Vector2i(id,pair)
	return Vector2i.ZERO

func next_path(s,id: int,pair: int,site: int) -> Dictionary:
	var trial = s.simulation_copy()
	if trial.bridge_gears[slot]!=site and not trial.fit_bridge_gear(slot,site): return {}
	if not trial.stage(id,pair): return {}
	var capacity: float = trial.drum_capacity(id,pair)
	var path: Dictionary = s.district_remaining(trial)
	path.capacity = capacity
	return path

func order_next(g,pick: Vector2i):
	var s = g.state
	var path := next_path(s,pick.x,pick.y,via_site)
	var wheel := slot
	slot = -1
	if not is_finite(path.get("finish",INF)):
		g.hud.notify("Lift would stall   •   Gear unchanged")
		return
	if s.bridge_gears[wheel]!=via_site:
		if not s.fit_bridge_gear(wheel,via_site): return
		fitted(g,via_site)
	g.fit_project(pick.x,s.projects[pick.x-1],pick.y)

func quote_next(g,pick: Vector2i):
	var s = g.state
	if Time.get_ticks_msec()>=next_refresh or (pick.x and not lift_quotes.has(Vector3i(pick.x,pick.y,via_site))):
		next_refresh = Time.get_ticks_msec()+250
		lift_snapshot = s.simulation_copy()
		lift_quotes.clear()
		for id in [3,4,5]:
			if not g.map_buildable(id): continue
			for pair in [1,2]:
				for site in ([3,4] if id==5 else [via_site]):
					lift_quotes[Vector3i(id,pair,site)] = next_path(lift_snapshot,id,pair,site)
	if pick.x:
		var key := Vector3i(pick.x,pick.y,7-via_site)
		if not lift_quotes.has(key): lift_quotes[key] = next_path(lift_snapshot,pick.x,pick.y,7-via_site)

func draw_next(h,pick: Vector2i):
	var g = h.game
	var s = g.state
	var anchor := drop_center(g,via_site)
	h.cog(anchor,20,h.GOLD,0.,12)
	for side in [3,4]:
		var id: int = 5 if g.map_buildable(5) else side
		if not g.map_buildable(id): continue
		var site: int = side if id==5 else via_site
		var b := next_box(g,side)
		var x := b.position.x
		var y := b.position.y
		var cost: int = s.project_price(id)
		h.panel(x,y,380,90,h.INK,h.GOLD if pick.x==id and site==via_site else h.EDGE,14)
		var heading := "%s   •   %d brass"%[s.job_name(id+3),cost]
		if id==5 and s.drum_load(id)>0: heading += "   •   Load %.1f N·m"%s.drum_load(id)
		h.label(x,y+25,heading,16,h.WHITE,true,380)
		for pair in [1,2]:
			var key := Vector3i(id,pair,site)
			if not lift_quotes.has(key): continue
			var path: Dictionary = lift_quotes[key]
			var selected := site==via_site and pick==Vector2i(id,pair)
			var tint: Color = h.GOLD if selected else h.MINT
			if not is_finite(path.finish): tint = h.CORAL
			var left: float = x+190*(pair-1)
			h.label(left,y+51,h.PAIRS[pair-1],16,tint,false,190)
			var caption := span(h,path.finish)
			if id==5: caption += "  •  %.1f N·m max"%path.capacity
			h.label(left,y+76,caption,16,tint,true,190)
			if site!=via_site: continue
			var line = g.island.districts.lines[id]
			var outline: PackedVector2Array = h.pair_outline(line,pair-1)
			var center: Vector2 = g.screen_point(line.wheels[pair-1][0].global_position)
			if next_pair(g,center)!=Vector2i(id,pair): continue
			h.draw_polyline(outline,h.INK,5,true)
			h.draw_polyline(outline,tint,2.5,true)
			if selected: h.fit_arrow(PackedVector2Array([anchor,pointer]),true)

func valid_drag(g) -> bool:
	if from_reward:
		if slot<0 or slot>=g.state.bridge_gears.size() or g.state.bridge_price(slot)!=0: return false
		if source_site and g.state.bridge_gears.rfind(source_site)!=slot: return false
		return g.state.bridge_gears[slot]==source_site
	if tower_drag and not tower_open(g): return false
	if routing() and not blank(g): return false
	if stamp_cost and (g.state.strike_at or g.state.brass<stamp_cost or stamp_cost!=g.state.forge_price()): return false
	if queue_step>=0 and not queueing(g): return false
	if sun_step>=0 and not pairing(g): return false
	return from_press==early(g.state) and (star_step<0 or star_offer(g))

func input(g,event) -> bool:
	if slot<0: return false
	if not valid_drag(g):
		slot = -1
		return true
	# Only arm a spend on a fresh keypress during the drag.
	if routing() and pairing(g) and event is InputEventKey and event.keycode==KEY_SHIFT and not event.echo:
		stamp_cost = 0
		if event.pressed and not g.state.strike_at and g.state.brass>=g.state.forge_price():
			stamp_cost = g.state.forge_price()
	if event is InputEventMouseMotion:
		pointer = event.position
		track_hub(g,pointer)
		if pairing(g) or tower_drag:
			for site in [3,4]:
				if pointer.distance_to(socket(g,site))<=46: sun_site = site
	if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE: slot = -1
	if event is InputEventMouseButton:
		if event.button_index!=MOUSE_BUTTON_LEFT: slot = -1
		elif not event.pressed:
			# A moving airship may have crossed the hub during the drag.
			roof_hits.clear()
			hub_point = Vector2.INF
			var pick := next_pair(g,event.position)
			if pick.x:
				order_next(g,pick)
				return true
			var site := target(g,event.position)
			var pair := pair_drop(g,event.position)
			if routing():
				if stamp_cost and not event.shift_pressed:
					slot = -1
					return true
				if pair:
					slot = -1
					if cut_for(g.state,sun_site):
						g.hud.quote_age = INF
						g.fit_project(1,sun_step,pair)
					return true
				if g.state.forge_site and STOP.has_point(event.position): site = 0
				elif not site: site = -1
				if origin.distance_to(event.position)>24 and site>=0 and cut_for(g.state,site):
					g.hud.quote_age = INF
					g.hud.workshop_age = INF
					g.play_sound(g.SEAT)
					g.hud.notify("Stop after this piece" if not site else ("Stamp → " if stamp_cost else "Scrap → ")+g.state.forge_name(site)+"   •   Drag to reroute")
					g.save()
				slot = -1
				return true
			if tower_drag and pair:
				drop_tower(g,pair)
				slot = -1
				return true
			if pair and queueing(g):
				slot = -1
				if g.state.queue_sun(pair):
					fitted(g,0)
					g.hud.notify("%s queued   •   %s"%[g.state.PROJECTS[0][queue_step+1],g.hud.PAIRS[pair-1]])
					g.play_sound(g.SEAT)
					g.save()
				return true
			if site==g.state.STAR_INDEX:
				slot = -1
				if origin.distance_to(event.position)<=24: return true
				var next := star_pair(g.state,event.position)
				if g.state.can_queue_star():
					if not next and not STAR_TRACK.has_point(event.position): return true
					if g.state.queue_star(next):
						fitted(g,site)
						var name: String = g.state.PROJECTS[1][star_step+1]
						g.hud.notify(name+"   •   "+(g.hud.PAIRS[next-1]+" queued" if next else "Keep last ratio"))
						g.play_sound(g.SEAT)
						g.save()
				elif g.state.index_star(clampi(next,1,2),next==DOME_PLAN):
					fitted(g,site)
					g.island.sync_sections(g.state)
					if next==DOME_PLAN: g.hud.notify("Lantern row in Overdrive   •   Reduction queued for Observatory")
					else: g.hud.notify("Auto to Orrery   •   R to supply Bell" if g.state.star_supplier(1) else "Starwatch   •   Automatic orders through Orrery")
					g.play_sound(g.SEAT)
					g.save()
				return true
			if pair:
				slot = -1
				g.state.fit_bridge_gear(0,sun_site)
				fitted(g,sun_site)
				g.fit_project(1,sun_step,pair)
				return true
			var price: int = g.state.bridge_price(slot)
			if site and price<=ceiling and origin.distance_to(event.position)>24:
				if g.state.fit_bridge_gear(slot,site):
					g.play_sound(g.SEAT)
					g.save()
					fitted(g,site)
					if from_reward and site in [3,4]:
						var fine: bool = g.state.precision_gear(slot)
						var gain := ("+3" if fine else "+2")+" N·m motor" if site==3 else ("+20%" if fine else "+15%")+" base brass"
						g.hud.notify(g.state.REGIONS[site]+"   •   "+gain)
			slot = -1
	return true

func crest(h):
	var g = h.game
	var s = g.state
	var seat: int = s.bridge_gears[0]
	var b := box(h.production,g)
	var color: Color = h.GOLD if b.has_point(h.mouse) or not seat else h.MINT
	var y := b.get_center().y
	var x := b.position.x+65
	var name := "Bridge gear ready"
	if seat: name = "Gearmill   +2 N·m" if seat==3 else "Brassworks   +15%"
	if s.clutch_fitted(): name = "Auto   +2 N·m" if s.clutch_output()==3 else "Auto   +15% brass"
	if s.sun_pair(): name = "Next   •   "+s.PROJECTS[0][s.projects[0]+1]
	if s.indexing_star(): name = "Auto   •   "+s.job_name(5)
	h.panel(b.position.x,b.position.y,b.size.x,b.size.y,h.INK,color,16)
	var part = g.island.star_coupling if s.indexing_star() or s.sun_pair() else g.island.roof_coupling
	var phase := 0.
	if (s.sun_pair() or seat in [3,4,s.STAR_INDEX]) and is_instance_valid(part) and part.visible:
		phase = -part.global_rotation.y
	h.cog(Vector2(x-32,y),20,color,phase,12)
	h.label(x,y-4,name,21,h.WHITE,true)
	var location: String = g.elapsed() if g.playtest else s.REGIONS[g.region]
	var hint := "Drag to either roof" if city(g) else "Drag gear   •   "+location
	if ready_for_pair(g): hint = "Drag gear to a workshop"
	if tower_open(g): hint = "Drag gear to add torque" if s.overloaded() else "Drag to compare lifts"
	if b!=CREST: hint = "Drag to compare torque and brass production"
	if s.clutch_available(0) and not s.clutch_fitted(): hint = "Drag for Auto   •   "+location
	if star_view(g) and not s.indexing_star(): hint = "Drag to run Starwatch"
	if queue_view(g): hint = "Drag to queue "+s.PROJECTS[0][s.projects[0]+1]
	if s.sun_pair(): hint = h.PAIRS[s.sun_pair()-1]+"   •   Drag to change"
	if s.indexing_star(): hint = "Drag to take gear back"
	if g.region==2 and s.can_queue_star():
		hint = "Drag for next ratio"
		if s.star_pair(): hint = "Next   •   "+h.PAIRS[s.star_pair()-1]
		if s.jobs.has(5) and s.overloaded() and s.couplings[1]==2 and s.drum_capacity(2,1)>s.lift_weight(5):
			hint = "Restart   •   Reduction [1]"
	h.label(x,y+19,hint,16,color)

func row(h,b: Rect2):
	if not b.has_area(): return
	var s = h.game.state
	if early(s):
		crest(h)
		return
	var n: int = s.bridge_gears.size()
	var ready: bool = s.bridge_gears.has(0)
	var y := b.get_center().y
	var x := b.position.x
	h.panel(x,b.position.y,b.size.x,b.size.y,h.INK,h.GOLD if ready else h.EDGE,13)
	for i in 3:
		var p := Vector2(x+29+i*47,y)
		var site: int = s.bridge_gears[i] if i<n else -1
		var color: Color = h.GOLD if site==0 else h.MINT if site>0 else h.FAINT if i==n else h.EDGE
		if s.precision_gear(i):
			h.draw_arc(p,22,0,TAU,48,h.GOLD,2.,true)
			color = h.GOLD
		h.draw_arc(p,20,0,TAU,48,color,1.5,true)
		if i==n and s.matching_angle>0:
			h.draw_arc(p,20,-PI/2,s.matching_angle/s.GEAR_TURNS[i]-PI/2,48,h.MINT,4,true)
		h.cog(p,15,color)
		if site>0:
			h.draw_circle(p,10,h.INK)
			h.label(p.x-10,y+5,"A" if site==s.WINDMILL_CLUTCH else "T" if site==3 else "C",14,h.WHITE,true,20)
	var title := "Bridge gears   •   Run both lifts"
	var line := "Drag to buy for %d brass"%s.bridge_price(n)
	if ready:
		title = "Bridge gear ready   •   Drag to fit"
		line = "+2 N·m or +15% base brass per turn"
	elif n==3:
		title = "Bridge gears   •   Drag to transfer"
		line = "+%d N·m   •   +%d%% base brass per turn"%[roundi(s.bridge_torque()),roundi(100*s.bridge_yield())]
	elif s.complete(3) or s.complete(4):
		title = "Bridge gears   •   Drag to compare"
	elif s.matching_angle or s.matching_ratio():
		title = "Paired turns   •   %.2f / %d"%[s.matching_angle/TAU,s.GEAR_TURNS[n]]
		line = "Run both lifts or drag to pay %d brass"%s.bridge_price(n)
	else: line = "Earn free or drag to pay %d brass"%s.bridge_price(n)
	if ready and s.precision_gear(s.bridge_gears.find(0)):
		title = "Precision gear   •   Drag gold rim"
		line = "+3 N·m or +20% base brass per turn"
	if s.clutch_fitted() and not ready and not s.matching_ratio() and not s.matching_angle:
		title = "Auto   •   "+("Torque during lift" if s.clutch_output()==3 else "Brass between lifts")
		if n<3: line = "Drag A to lock   •   Next gear %d brass"%s.bridge_price(n)
	h.label(x+155,y-4,title,16,h.WHITE,true)
	h.label(x+155,y+18,line,15,h.GOLD if ready else h.MINT)

# Solve both alternatives from the same instant, including any brass
# spent on the blank. Keep forecasts off the frame-by-frame draw path.
var refresh := 0
var comparisons := {}
var last_job := -1
var last_ready := false
var last_pair := 1

func duration(h,s,id: int) -> String:
	var t: float = h.production.completion(s,id,s.twin_press,s.drive,false,s.press_cam)
	return h.duration_text(t) if is_finite(t) else "stalled"

# Advance each alternative until the same order is complete. Faster
# lifting can leave less in the bank for the next machine.
func workshop_result(h,trial,id: int,pair := 1) -> Array:
	if id<0:
		var next: Array = h.production.reserve_target(trial)
		if not next: return ["No lift ordered",""]
		# An idle player can be choosing which workshop to power before
		# planning the lift. Compare both workshops at the previewed ratio.
		for region in [1,2]:
			if not trial.region_open(region) or trial.complete(region): continue
			var lift: int = region+3
			if next[0]!=trial.job_name(lift) or not trial.stage(region,pair): continue
			var shortfall := maxi(0,ceili(next[1]-trial.brass))
			var funding: float = trial.funding_seconds(trial.drive) if shortfall else 0.
			var done: float = trial.lift_path(trial,lift).finish
			var title: String = next[0]+" funded"
			if shortfall: title += " in "+h.duration_text(funding) if is_finite(funding) else " when restarted"
			var stock := "%s / %s brass"%[h.balance(next[1]-shortfall),h.balance(next[1])]
			var eta: String = "Finish in "+h.duration_text(done) if is_finite(done) else "Stalled"
			return [title,stock if shortfall else "Ready to build",h.PAIRS[pair-1]+"   •   "+eta]
		if trial.brass>=next[1]:
			if next[0]==trial.NAMES[2] and trial.buy(2):
				var preview := workshop_result(h,trial,2)
				preview[0] = "Start now   •   "+preview[0]
				return preview
			return [next[0]+" funded","%.1f brass / s at steady speed"%trial.forecast(trial.drive)]
		var wait: float = trial._wait_for_price(next[1])
		return [next[0]+" funded in "+h.duration_text(wait) if is_finite(wait) else "Shaft stalled",h.balance(next[1])+" brass total"]
	var name: String = trial.job_name(id)
	var finish: float = trial.workshop_elapsed(id).y if id<4 else trial.lift_path(trial,id).finish
	if not is_finite(finish): return [name+" stalled","Reduce the load or shift to Torque"]
	var result := [name+" in "+h.duration_text(finish),h.balance(trial.brass)+" brass at finish"]
	if id in [2,4,5] and not trial.jobs and trial.planned_job()<0:
		var next: int = trial.followup_job(id-3) if id>=4 else (5 if not trial.complete(2) else -1)
		if next>=0:
			var wait: float = trial._wait_for_price(trial.lift_price(next))
			var title: String = trial.job_name(next)
			if next in [1,2]: title += " "+str(trial.levels[next]+1)
			if is_finite(wait): result.append(title+" funded in "+h.duration_text(finish+wait))
	return result

func compare(h,price: int,enough: bool):
	var s = h.game.state
	var id: int = h.production.active_id(h.game)
	if not routing() and not early(s) and (id not in [6,7,8] or not s.jobs.has(id)): id = -1
	var pair := clampi(star_pair(s,pointer),1,2) if star_offer(h.game) else 1
	if Time.get_ticks_msec()<refresh and last_pair==pair and last_job==id and enough==last_ready and s.clutch_available(slot)==comparisons.has(s.WINDMILL_CLUTCH): return
	comparisons.clear()
	refresh = Time.get_ticks_msec()+300
	last_ready = enough
	last_pair = pair
	last_job = id
	if queueing(h.game):
		queue_times = [s.sun_times(1),s.sun_times(2)]
		for site in [3,4]:
			manual_times[site] = [s.sun_times(1,site).y,s.sun_times(2,site).y]
	if routing():
		for site in [3,4]:
			var trial = s.simulation_copy()
			trial.route_scrap(site)
			var result := workshop_result(h,trial.simulation_copy(),id)
			forge_eta = trial.run_forge()
			comparisons[site] = [s.forge_site!=site,0.,0.,trial.forecast(trial.drive),result]
		return
	var current := duration(h,s,id) if id>=0 and enough and not early(s) else ""
	var options := [3,4]
	if s.clutch_available(slot): options.append(s.WINDMILL_CLUTCH)
	for site in options:
		var trial = s.simulation_copy()
		trial.brass = maxf(trial.brass,price)
		var changed: bool = trial.fit_bridge_gear(slot,site)
		var outcome := "More torque helps heavy lifts" if site==3 else "More brass funds the next lift"
		if site==s.WINDMILL_CLUTCH: outcome = "Torque during lifts" if trial.clutch_output()==3 else "Brass between lifts"
		if from_reward and trial.shared_drive():
			var result: Dictionary = trial.bridge_finish()
			outcome = "Both lifts in "+h.duration_text(result.finish) if is_finite(result.finish) else "Both lifts cannot finish"
		elif from_reward and trial.live_district():
			var which: int = trial.live_district()
			var path: Dictionary = trial.district_alternative(trial.output_slot(which))
			var last: int = trial.district_limit-1 if trial.district_run else trial.projects[which-1]
			outcome = "%s   •   %s"%[trial.PROJECTS[which-1][last],span(h,path.finish)]
		elif current: outcome = s.job_name(id)+"   "+current+" → "+duration(h,trial,id)
		var result := [changed,trial.stall_torque(),trial.yield_per_turn(),0. if early(s) else trial.forecast(trial.drive),outcome]
		if early(s): result[4] = workshop_result(h,trial,id,pair)
		comparisons[site] = result

func draw_clutch(h,hover: int):
	var s = h.game.state
	var preview: Array = comparisons[s.WINDMILL_CLUTCH]
	var tint: Color = h.GOLD if hover==s.WINDMILL_CLUTCH else h.MINT
	var hub := windmill(h.game)
	if hub.is_finite():
		h.ring(hub,41,tint)
		h.panel(hub.x-33,hub.y+41,66,29,h.INK,tint,12)
		h.label(hub.x-33,hub.y+61,"Auto",16,tint,true,66)
	var x := AUTO.position.x
	var y := AUTO.position.y
	h.panel(x,y,AUTO.size.x,AUTO.size.y,h.INK,tint,16)
	var title := "Windmill   •   Auto" if preview[0] else "Windmill   •   Auto fitted"
	h.label(x+95,y+31,title,21,tint,true)
	var lifting: bool = s.clutch_output()==3
	h.label(x+95,y+64,"+2 N·m while lifting",17,h.GOLD if lifting else h.FAINT)
	h.label(x+95,y+93,"+15% brass between lifts",17,h.FAINT if lifting else h.GOLD)
	var a := Vector2(x+49,y+39)
	var b := Vector2(x+49,y+91)
	h.draw_line(a,b,h.EDGE,6,true)
	h.ring(a,21,h.EDGE)
	h.ring(b,21,h.EDGE)
	h.cog(a if lifting else b,19,h.GOLD)
	h.draw_line(Vector2(x+338,y+18),Vector2(x+338,y+112),h.EDGE,2)
	if star_offer(h.game) and windmill_paths and star_paths:
		var title_pair: String = "Orrery in "+h.PAIRS[mini(2,star_preview)-1] if star_choice(s) else "Orrery with current gearing"
		if star_preview==DOME_PLAN: title_pair = "Orrery with downshift"
		if s.can_queue_star(): title_pair = "Orrery from now"
		h.label(x+340,y+38,title_pair,19,h.GOLD,true,360)
		h.label(x+340,y+70,span(h,windmill_paths.back())+"   •   Order each lift immediately",16,h.WHITE,false,360)
		h.label(x+340,y+102,span(h,star_paths.back())+"   •   Let Starwatch order",16,h.MINT,false,360)
	elif early(s):
		var lines: Array = preview[4]
		for i in lines.size():
			h.label(x+340,y+38+32*i,lines[i],18,h.GOLD if i==0 else h.WHITE,i==0,360)
	else:
		h.label(x+340,y+53,preview[4],17,h.WHITE,true,360)
		h.label(x+340,y+85,"%.1f N·m   •   %.1f brass / turn"%[preview[1],preview[2]],17,h.MINT,false,360)

func draw_auto_forge(h,hover: int):
	var s = h.game.state
	var color: Color = h.GOLD if hover==s.WINDMILL_CLUTCH else h.MINT
	var hub := windmill(h.game)
	if hub.is_finite():
		h.ring(hub,46,color)
		h.panel(hub.x-32,hub.y-42,64,26,h.INK,color,12)
		h.label(hub.x-32,hub.y-23,"Auto",16,color,true,64)
	var b := FORGE_AUTO
	var x := b.position.x
	var y := b.position.y
	var w := b.size.x
	h.panel(x,y,w,b.size.y,h.INK,color,16)
	h.label(x,y+32,"Windmill Auto",23,color,true,w)
	h.label(x,y+63,"+2 N·m motor torque during lifts",18,h.WHITE,false,w)
	h.label(x,y+89,"+15% base brass between lifts",18,h.WHITE,false,w)
	var action := "Queued" if s.forge_site==s.WINDMILL_CLUTCH else "Drop here"
	var eta: String = "Fits in "+h.duration_text(forge_eta) if is_finite(forge_eta) else "Cannot finish"
	h.label(x,y+124,action+"   •   "+eta,18,h.GOLD,true,w)

func forge_header(h,hover: int):
	var s = h.game.state
	var stop: bool = s.forge_site and STOP.has_point(pointer)
	var title := "Mill scrap   •   %d / 12 teeth   •   No brass spent"%(4*s.sectors())
	if hover: title = "Forge for "+s.forge_name(hover)+"   •   No brass spent"
	if s.forge_stock: title = "Prepaid gear   •   %d / 12 teeth   •   Drag to reroute"%(4*s.sectors())
	if stop: title = "Finish this piece and stop the feed"
	h.panel(226,26,828,86,h.INK,h.GOLD,16)
	h.label(226,61,title,22,h.GOLD,true,828)
	var hint := "Extra shaft load until fitted   •   Drop on a roof or card   •   Esc cancels"
	if h.game.region: hint = "Extra shaft load until fitted   •   Drop on either card   •   Esc cancels"
	if s.can_forge_auto(): hint = "Extra shaft load until fitted   •   Drop on the sail hub or a card   •   Esc cancels"
	if not is_finite(forge_eta): hint = "Press cannot finish   •   Check the drive or the Bell order"
	if s.forge_stock: hint = "Keep the current stroke   •   Stop for a refund of %d brass"%(s.forge_stock*s.SECTOR_PRICE)
	h.label(226,92,hint,16,h.WHITE,false,828)
	if s.forge_site:
		var color: Color = h.GOLD if stop else h.MINT
		h.panel(469,650,342,66,h.INK,color,15)
		h.label(469,678,"Stop after this piece",19,color,true,342)
		h.label(469,702,"Return %d brass"%(s.forge_stock*s.SECTOR_PRICE) if s.forge_stock else "Keep the teeth already cut",16,h.WHITE,false,342)

func draw(h):
	var g = h.game
	var s = g.state
	if not valid_drag(g): return
	if tower_drag:
		draw_tower(h)
		return
	if pairing(g):
		draw_pairs(h)
		return
	var pick := next_pair(g,pointer)
	var chaining: bool = via_site!=0 and chain_ready(g)
	if chaining: quote_next(g,pick)
	var price: int = s.bridge_price(slot)
	var enough: bool = s.brass>=price
	var action := "Free transfer" if slot<s.bridge_gears.size() and s.bridge_gears[slot] else "Free to fit"
	if price: action = "Release to spend %d brass"%price if enough else "Need %d more brass"%ceili(price-s.brass)
	if pick.x:
		var verb := "build" if s.brass>=s.project_price(pick.x) else "queue"
		action = "Release to "+verb+" "+s.job_name(pick.x+3)
		if not is_finite(lift_quotes[Vector3i(pick.x,pick.y,via_site)].finish):
			action = "Would stall   •   Release to cancel"
			if pick.y==2 and is_finite(lift_quotes[Vector3i(pick.x,1,via_site)].finish):
				action = "Would stall   •   Try Reduction"
			elif s.drive: action = "Would stall   •   Shift to Torque [X] after canceling"
	if not queueing(g) and not routing() and not star_offer(g): h.panel(300,36,680,68,h.INK,h.GOLD,16)
	var prefix := "Precision gear" if s.precision_gear(slot) else "Bridge gear"
	if not queueing(g) and not routing() and not star_offer(g): h.label(300,65,"%s %d   •   "%[prefix,slot+1]+action,21,h.GOLD,true,680)
	var hint := "Drop on a district to fit   •   Move it again for free   •   Esc cancels"
	if early(s): hint = "Drop on a workshop   •   All times from now without winding   •   Esc cancels"
	if city(g): hint = "Drop on a roof or its forecast   •   No extra winding   •   Esc cancels"
	if s.clutch_available(slot): hint = "Windmill for Auto   •   Gear for manual   •   No winding assumed   •   Esc cancels"
	var hover := target(g,pointer)
	if from_reward:
		hint = "Drop on a hub or card   •   "+("Windmill for Auto   •   " if s.clutch_available(slot) else "")+"Esc cancels"
		if hover and hover==source_site: hint = "Release to keep this gear here"
		elif hover:
			var name: String = "Windmill Auto" if hover==s.WINDMILL_CLUTCH else s.REGIONS[hover]
			hint = "Release to fit at "+name+"   •   "+("Open brass to move it again" if hover==s.WINDMILL_CLUTCH else "Move it again for free")
	if chain_ready(g) and hover!=s.WINDMILL_CLUTCH:
		if pick.x:
			var cost: int = s.project_price(pick.x)
			hint = "Fit at %s   •   %s   •   %d brass at start"%[s.REGIONS[via_site],h.PAIRS[pick.y-1],cost]
			if not is_finite(lift_quotes[Vector3i(pick.x,pick.y,via_site)].finish):
				hint = "Release here to cancel   •   Keep your gear and brass"
		elif hover and chaining: hint = "Release for "+s.REGIONS[hover]+" only   •   Continue to gears to build with "+s.REGIONS[via_site]
		elif hover: hint = "Release to fit at "+s.REGIONS[hover]+"   •   Pass through a hub to plan construction"
		elif via_site: hint = s.REGIONS[via_site]+" gear   •   Drop on a gear pair to build   •   Times include saving"
		else: hint = "Drop on a hub to fit   •   Pass through a hub to compare the next lifts"
	if not queueing(g) and not routing() and not star_offer(g): h.label(300,90,hint,16,h.WHITE,false,680)
	compare(h,price,enough)
	if queueing(g): draw_queue(h)
	elif routing(): forge_header(h,hover)
	elif star_offer(g): draw_star(h,hover)
	for site in [3,4]:
		var p := socket(g,site)
		var color: Color = h.GOLD if (hover==site or (not hover and chaining and via_site==site)) else h.MINT
		var preview: Array = comparisons[site]
		var box := card(g,site)
		if city(g) or from_reward:
			if not box.has_point(p):
				var edge := p.clamp(box.position,box.end)
				var radius := drop_radius(g) if from_reward else 43.
				var height := maxf(43.,radius*g.view_sine)
				var reach := 1./(p.direction_to(edge)/Vector2(radius,height)).length()
				var end := p.move_toward(edge,reach)
				h.draw_line(end,edge,h.INK,6,true)
				h.draw_line(end,edge,color,2,true)
				h.face_ring(p,radius,height,color)
				if from_reward and hover==site and (not chaining or via_site!=site): h.cog(p,21,h.GOLD,0.,12)
		else:
			h.ring(p,47,color)
			h.cog(p,26,color,0.,12)
		var x := box.position.x
		var y := box.position.y
		var compact: bool = hover==s.STAR_INDEX and star_offer(g)
		var panel_height := 190 if early(s) or routing() else 158
		h.panel(x,y,380,43 if compact else panel_height,h.INK,color,16)
		var bonus := "+2 N·m" if site==3 else "+15% base brass"
		if s.precision_gear(slot): bonus = "+3 N·m" if site==3 else "+20% base brass"
		var name: String = s.NAMES[site-3] if early(s) or routing() else s.REGIONS[site]
		h.label(x,y+28,name+"   •   "+(bonus if preview[0] or routing() else "Fitted"),21,color,true,380)
		if compact: continue
		if early(s) or routing():
			var info := "%.1f N·m   •   %.1f brass / turn"%[preview[1],preview[2]]
			if routing():
				info = "No fitting"
				if is_finite(forge_eta):
					var when := "Fits in " if preview[0] else "Queued · "
					info = when+h.duration_text(forge_eta)+"   →   %.2f brass/s"%preview[3]
			h.label(x,y+55,info,17,h.WHITE,false,380)
			h.draw_line(Vector2(x+28,y+69),Vector2(x+352,y+69),h.EDGE,1.5)
			h.label(x,y+102,preview[4][0],22,h.GOLD,true,380)
			if queueing(g):
				h.label(x,y+131,"Order "+s.PROJECTS[0][queue_step+1]+" immediately by hand",16,h.WHITE,false,380)
				for i in 2:
					var t: float = manual_times[site][i]
					h.label(x+190*i,y+164,h.PAIRS[i]+"   "+(span(h,t) if is_finite(t) else "Stalled"),16,h.MINT if is_finite(t) else h.CORAL,true,190)
				continue
			h.label(x,y+132,preview[4][1],18,h.WHITE,false,380)
			if preview[4].size()>2: h.label(x,y+164,preview[4][2],17,h.MINT,true,380)
			continue
		h.label(x,y+56,"Motor torque   %.1f → %.1f N·m"%[s.stall_torque(),preview[1]],17,h.WHITE,false,380)
		h.label(x,y+82,"Brass per turn   %.1f → %.1f"%[s.yield_per_turn(),preview[2]],17,h.WHITE,false,380)
		h.label(x,y+109,"Steady output   %.1f → %.1f/s"%[s.forecast(s.drive),preview[3]],17,h.MINT,false,380)
		var outcome: String = preview[4]
		if pick.x:
			var plan: Dictionary = lift_quotes[Vector3i(pick.x,pick.y,site)]
			outcome = ("Selected   •   " if site==via_site else "Alternative   •   ")+span(h,plan.finish)
			if is_finite(plan.finish): outcome += "   •   "+h.balance(plan.brass)+" brass left"
		h.label(x,y+136,outcome,16,color,false,380)
	if forging_auto(g): draw_auto_forge(h,hover)
	elif s.clutch_available(slot): draw_clutch(h,hover)
	if chaining and hover!=s.WINDMILL_CLUTCH: draw_next(h,pick)
	if from_reward and (hover or pick.x): return
	if queueing(g) and (hover or pair_drop(g,pointer)): return
	if star_offer(g) and hover: return
	if routing() and (hover or (s.forge_site and STOP.has_point(pointer))): return
	h.cog(pointer,18,h.GOLD,0.,12)

# The top-left blank mirrors the same three strikes as the physical jig.
# A horizontal pull from the balance leaves the downward die selector free.
func blank(g) -> bool:
	return g.state.early_press() and not g.state.bridge_gears and not g.north.browsing and not g.hud.production.opened

func blank_crest(h):
	var s = h.game.state
	var n: int = s.sectors()
	var waiting: bool = s.strike_at>0.
	var ready: bool = s.brass>=s.SECTOR_PRICE and not waiting
	var color: Color = h.GOLD if ready else h.MINT
	var p := Vector2(62,60)
	h.panel(23,24,301,73,h.INK,color,19)
	for i in 3:
		var a := -PI/2+TAU*i/3.
		var tint: Color = h.GOLD if i<n else h.MINT if i==n and waiting else h.EDGE
		h.draw_arc(p,15,a+.06,a+TAU/3.-.06,24,tint,11,true)
		for tooth in 4:
			var v := Vector2.RIGHT.rotated(a+(tooth+.5)*TAU/12.)
			h.draw_line(p+v*19,p+v*25,tint,6,true)
	var title := "Bridge gear   %d / 3"%n if n or waiting else "+2 N·m or +15% brass"
	if s.can_forge_auto(): title = "Forge Windmill Auto"
	if s.forge_site: title = "%s   •   %d/12 teeth"%[s.forge_name(s.forge_site),4*n]
	h.label(100,54,title,18,color,true)
	var hint := "Drag gear to a workshop" if ready_for_pair(h.game) else "Drag gear to mill scrap"
	if not h.game.region and not waiting: hint = "Drag brass here to stamp"
	if s.can_forge_auto(): hint = "Drag gear   •   Free scrap"
	if waiting:
		var turns: float = (s.strike_at-s.output_angle)/TAU
		var tool := "Milling" if s.milling_scrap else "Strike in"
		hint = "%s  %.2f turns"%[tool,turns] if s.speed>0 or s.steady_speed(s.drive)>0 else "Press stopped"
		h.draw_arc(p,30,-PI/2,-PI/2+TAU*(1.-turns/(1.25+(s.SCRAP_TURNS if s.milling_scrap else 0))),64,h.WHITE,3,true)
	if s.forge_site and hint!="Press stopped": hint = "%.1f turns  •  Drag to reroute"%((s.strike_at-s.output_angle)/TAU)
	if s.forge_stock and hint!="Press stopped": hint = "%d paid  •  Drag to reroute"%s.forge_stock
	if s.spare_feeds() and s.brass>=s.SECTOR_PRICE and hint!="Press stopped":
		hint = "Drag brass  •  %d per piece"%s.SECTOR_PRICE
	h.label(100,80,hint,15,h.WHITE)

var feed_until := 0
const SCRAP := Rect2(23,119,301,73)
var feed_key := []
var feed_quotes: Array[Vector2] = []
var feed_note := ""

func span(h,seconds: float) -> String:
	return h.duration_text(seconds) if is_finite(seconds) else "Stopped"

# Both blanks reach the same punch. Compare the time of impact and
# the lift the player is paying for, including the scrap roller load.
func compare_stock(h,id: int):
	var s = h.game.state
	var key := [id,s.drive,s.queued_winds,s.twin_press,s.planned_job(),s.sectors(),s.strike_at,s.brass>=s.SECTOR_PRICE,floor(s.output_angle/TAU+.25),s.couplings.duplicate()]
	if key==feed_key and Time.get_ticks_msec()<feed_until: return
	feed_key = key
	feed_until = Time.get_ticks_msec()+150
	feed_quotes.clear()
	feed_note = ""
	for scrap in [false,true]:
		var trial = s.simulation_copy()
		if not trial.load_sector(scrap):
			feed_quotes.append(Vector2.INF)
			continue
		var punch: float = trial.strike_seconds()
		var finish := INF
		if id>=0:
			if s.planned_job()==id and not scrap:
				feed_note = "Payment   %s → %s"%[span(h,s.funding_seconds(s.drive)),span(h,trial.funding_seconds(trial.drive))]
			finish = trial.workshop_elapsed(id).y if id<4 else trial.lift_path(trial,id).finish
		feed_quotes.append(Vector2(punch,finish))

# Arm a full order only after the brass actually touches the blank.
# A direct release on either feed still buys just the next sector.
var stock_offer := []

func trace_stock(g,p: Vector2):
	if not CREST.has_point(p) or not roof(g,3,true).is_finite(): return
	var tool = g.hud.production.torque
	stock_offer = tool.action(g,tool.STOCK)

func drop_stock(g,p: Vector2):
	if not stock_offer or p.distance_to(roof(g,3,true))>46: return
	var tool = g.hud.production.torque
	tool.forge_until = 0
	if stock_offer==tool.action(g,tool.STOCK): tool.apply(g,stock_offer)

func stock_guide(h,p: Vector2):
	var g = h.game
	var pos := roof(g,3,true)
	if not pos.is_finite(): return
	var tool = h.production.torque
	var valid: bool = stock_offer and stock_offer==tool.action(g,tool.STOCK)
	var aim := p.distance_to(pos)<=46
	var tint: Color = h.GOLD if valid and aim else h.MINT if valid else h.FAINT
	h.ring(pos,46,tint)
	var x := clampf(pos.x-187,23,883)
	var y := pos.y+58 if pos.y<550 else pos.y-130
	h.panel(x,y,374,70,h.INK,tint,14)
	var price: int = g.state.forge_price()
	var title := "Gearmill   •   %d brass for the gear"%price
	var hint := "Drag through Stamp to this roof"
	if valid:
		title = ("Release" if aim else "Drop here")+"   •   %d brass   •   "%price+h.duration_text(tool.forecasts[tool.STOCK].x)
		hint = tool.forge_title(h)
	elif g.state.brass<price: hint = "Need %d more brass"%ceili(price-g.state.brass)
	elif aim: hint = "Release to cancel"
	h.label(x,y+28,title,18,tint,true,374)
	h.label(x,y+54,hint,15,h.WHITE,false,374)

# Lock the drag to this stroke. Crossing the impact must never buy
# the next blank or switch a two-piece order into a single purchase.
var feed_stroke := 0.

func feed_count(p: Vector2) -> int:
	return 1 if CREST.has_point(p) else 2 if SCRAP.has_point(p) else 0

func drop_feeds(g,p: Vector2):
	var s = g.state
	var count := feed_count(p)
	if not blank(g) or s.strike_at!=feed_stroke or not s.prepay_feeds(count): return
	g.hud.quote_age = INF
	g.hud.workshop_age = INF
	g.play_sound(g.SEAT)
	g.hud.notify("Brass queued   •   %d paid   •   Current cut continues"%(count*s.SECTOR_PRICE))
	g.save()

var stock_times: Array[Vector3] = []

# Compare the gear with the next purchase, even when the current
# cut lasts longer than the lift itself.
func feed_times(s,id: int,count: int) -> Vector3:
	var trial = s.simulation_copy()
	if count and not trial.prepay_feeds(count): return Vector3.INF
	var fit: float = trial.forge_seconds()
	if id<0: return Vector3(fit,INF,INF)
	if id<4: return Vector3(fit,trial.workshop_elapsed(id).y,INF)
	var path = trial.lift_path(trial,id,false,id==4 and s.projects[0]<2)
	return Vector3(fit,path.finish,path.ready)

func draw_feeds(h,p: Vector2):
	var g = h.game
	var s = g.state
	if s.strike_at!=feed_stroke or not blank(g) or not s.spare_feeds():
		h.panel(330,22,620,70,h.INK,h.GOLD,16)
		h.label(330,65,"Cut finished   •   Release to cancel",19,h.WHITE,true,620)
		return
	var id: int = h.production.active_id(g)
	var key := ["stock",feed_stroke,s.forge_site,s.forge_stock,id,s.projects[0],s.planned_job(),s.drive,s.twin_press,s.queued_winds,s.couplings.duplicate(),mini(2,int(s.brass/s.SECTOR_PRICE))]
	if key!=feed_key or Time.get_ticks_msec()>=feed_until:
		feed_key = key
		feed_until = Time.get_ticks_msec()+200
		stock_times.clear()
		for n in s.spare_feeds()+1: stock_times.append(feed_times(s,id,n))
	var aimed := feed_count(p)
	var work: String = s.job_name(id) if id>=0 else "Brass left"
	var next: bool = id==4 and s.projects[0]<2
	var w := 785 if next else 605
	h.panel(340,24,w,168,h.INK,h.EDGE,16)
	if next:
		h.label(935,52,("Spires" if not s.projects[0] else "Windmill")+" funded",16,h.WHITE,false,176)
	var name: String = s.forge_name(s.forge_site)
	if s.forge_site==3: name += "   +2 N·m"
	elif s.forge_site==4: name += "   +15%"
	h.label(356,52,name,18,h.GOLD,true)
	h.label(591,52,"Gear fitted",16,h.WHITE,false,160)
	h.label(752,52,work,16,h.WHITE,false,180)
	for n in stock_times.size():
		var cost: int = s.SECTOR_PRICE*n
		var ready: bool = s.brass>=cost
		var tint: Color = h.FAINT if not ready else h.GOLD if n==aimed else h.MINT if n else h.WHITE
		var row := 86+n*32
		var title := "Keep milling scrap" if not n else "Stamp %d   •   %d brass"%[n,cost]
		if n:
			var b := CREST if n==1 else SCRAP
			h.panel(b.position.x,b.position.y,b.size.x,b.size.y,h.PANEL,tint,16)
			h.cog(b.position+Vector2(38,36),22,tint,h.brass_phase())
			h.label(96,b.position.y+32,title,17,tint,true)
			var note := "Drop here to queue" if n!=aimed else "Release to queue"
			if not ready: note = "Need %d more brass"%ceili(cost-s.brass)
			h.label(96,b.position.y+56,note,15,h.WHITE)
		h.label(356,row,title,16,tint)
		var q := stock_times[n]
		h.label(591,row,span(h,q.x) if ready else "—",16,tint,false,160)
		var end: String = span(h,q.y) if id>=0 else h.balance(s.brass-cost)
		h.label(752,row,end if ready else "—",16,tint,false,180)
		if next: h.label(935,row,span(h,q.z) if ready else "—",16,tint,false,176)
	h.label(340,179,"Current cut continues   •   Only later pieces change   •   Esc cancels",15,h.WHITE,false,w)
	if not aimed: h.cog(p,18,h.GOLD,h.brass_phase())

func feed_preview(h,p: Vector2):
	if feed_stroke:
		draw_feeds(h,p)
		return
	var g = h.game
	var s = g.state
	var id: int = h.production.active_id(g)
	if not blank(g) or s.strike_at:
		h.panel(330,22,620,70,h.INK,h.GOLD,16)
		h.label(330,65,"Press busy   •   Release to cancel",19,h.WHITE,true,620)
		return
	compare_stock(h,id)
	var aimed := 0 if CREST.has_point(p) else 1 if SCRAP.has_point(p) else -1
	var ready: bool = s.brass>=s.SECTOR_PRICE
	var full := p.distance_to(roof(g,3,true))<=46
	var hint := "Drop on a feed at left"
	if aimed==0: hint = "Release to spend %d brass"%s.SECTOR_PRICE if ready else "Need %d more brass"%ceili(s.SECTOR_PRICE-s.brass)
	if aimed==1: hint = "Release to mill scrap"
	var heading := "Gear piece %d of 3"%(s.sectors()+1)
	if full:
		heading = "Full gear   •   Gearmill"
		var tool = h.production.torque
		hint = "Release to cancel"
		if stock_offer and stock_offer==tool.action(g,tool.STOCK):
			hint = "%s brass left"%h.balance(s.brass-s.forge_price())
	h.panel(949,24,308,168,h.INK,h.GOLD,16)
	h.label(949,57,heading,21,h.WHITE,true,308)
	h.label(949,89,"%s brass on hand"%h.balance(s.brass),17,h.MINT,false,308)
	h.draw_line(Vector2(972,106),Vector2(1234,106),h.EDGE,1.5)
	h.label(949,137,hint,17,h.GOLD,true,308)
	h.label(949,168,"Esc to cancel",16,h.FAINT,false,308)
	for i in 2:
		var b := SCRAP if i else CREST
		var y := b.position.y
		var tint: Color = h.CORAL if not i and not ready else h.GOLD if aimed==i else h.MINT
		h.panel(23,y,301,73,h.PANEL,tint,16)
		h.cog(Vector2(61,y+36),23,tint,h.brass_phase())
		h.label(98,y+30,"Mill scrap   •   0 brass" if i else "Stamp   •   %d brass"%s.SECTOR_PRICE,18,tint,true)
		h.label(98,y+56,"3 extra turns under load" if i else "One piece per stroke",16,h.WHITE)
		var q := feed_quotes[i]
		h.draw_line(Vector2(324,y+36),Vector2(346,y+36),tint,2,true)
		h.panel(346,y,581,73,h.INK,tint,14)
		var line := ("Scrap" if i else "Brass")+("   •   Strike in "+span(h,q.x) if is_finite(q.x) else "   •   No strike")
		if id>=0: line += "   •   "+s.job_name(id)+(" in "+span(h,q.y) if is_finite(q.y) else " stopped")
		var detail := "Keeps your brass   •   Slows the shaft" if i else feed_note
		if not detail: detail = "One piece   •   %s brass left"%h.balance(maxf(0,s.brass-s.SECTOR_PRICE))
		if not i and not ready:
			line = "Brass   •   Need %d more"%ceili(s.SECTOR_PRICE-s.brass)
			detail = "Scrap is available now"
		h.label(346,y+30,line,17,tint,true,581)
		h.label(346,y+56,detail,16,h.WHITE,false,581)
	stock_guide(h,p)
	if aimed<0: h.cog(p,18,h.GOLD,h.brass_phase())
