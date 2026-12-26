extends RefCounted
## Offer a clear front tooth on the actual lifting hoop. The same shaft,
## hand stop and ratchet are used when the player visits the district.
var site := 0
var step := -1
var phase := -1
var center := Vector2.ZERO
var radius := 0.
var pickup := Vector2.ZERO
var travel := 0.

func available(g,id: int) -> bool:
	var s = g.state
	return not g.region and id in [3,4,5] and s.live_district()==id and not s.order \
		and s.hand_remaining(id,true)>1e-7 and not g.island.districts.deploying.has(id) \
		and not (g.flight and g.flight.is_running()) and not g.panning and not g.winding

func grab(g) -> bool:
	if not available(g,site): return false
	var s = g.state
	if s.projects[site-1]!=step or s.phase_index(site+3)!=phase: return false
	if center.distance_to(g.rim_center(site))>1. or absf(radius-g.rim_radius(site))>1.: return false
	travel = 0.
	g.dragging = false
	g.turning_rim = site
	g.rim_takeover = true
	g.rim_angle = g.rim_vector(g.start).angle()
	g.rim_pickup = g.rim_angle-s.shafts[site-1]
	g.rim_valid = true
	return true

func draw(h):
	var g = h.game
	var s = g.state
	site = 0
	if g.region or g.inspecting or g.tour_time>=0 or g.ledger: return
	if g.turning_rim:
		if not s.couplings[g.turning_rim-1]: h.held_rim_guide()
		return
	if not h.cut_cam.live(g): return
	var id: int = s.live_district()
	if not available(g,id): return
	center = g.rim_center(id)
	radius = g.rim_radius(id)
	if radius<44 or radius*g.view_sine<24: return
	var axes := Vector2(radius,radius*g.view_sine)
	var safe := Rect2(20,128,1240,552)
	var occupied: Array = h.hits.values()+h.pins.values()
	for shift in [0.,.46,-.46,.92,-.92]:
		var path := PackedVector2Array()
		for i in 13:
			var p := center+axes*Vector2.from_angle(1.06+shift+i*.074)
			if not safe.has_point(p): break
			var blocked := false
			for rect in occupied:
				if rect.grow(12).has_point(p):
					blocked = true
					break
			if blocked: break
			path.append(p)
		if path.size()!=13: continue
		pickup = path[0]
		var hit = h.target(pickup)
		if hit!=null and not is_same(hit,"visit"+str(id)): continue
		if h.bridge_part(pickup,id)>=0: continue
		var grip := Rect2(pickup-Vector2.ONE*16,Vector2.ONE*32)
		var clear := true
		for rect in occupied:
			if rect.intersects(grip):
				clear = false
				break
		if not clear: continue
		site = id
		step = s.projects[id-1]
		phase = s.phase_index(id+3)
		h.hits["hoist_rim"] = grip
		h.arc_guide(path)
		h.draw_arc(pickup,11,0,TAU,28,h.MINT if not grip.has_point(h.mouse) else h.WHITE,2,true)
		return


func hint(h) -> Array:
	var g = h.game
	var s = g.state
	if g.turning_rim:
		var id: int = g.turning_rim
		var gain: float = 100*travel/s.jobs[id+3].angle
		var left: float = s.hand_remaining(id,true)
		var goal := "%s   •   %.1f%% raised by hand"%[s.job_name(id+3),gain]
		return [goal,"Clockwise   •   %d° left   •   Release to reconnect"%ceili(rad_to_deg(left))]
	if site and h.hits.hoist_rim.has_point(h.mouse):
		return [s.job_name(site+3)+"   •   Hand lift","Drag the teal ring clockwise to %d%%   •   Release to reconnect"%roundi(100*(s.hand_start(site)+s.HAND_LIMIT))]
	return []
