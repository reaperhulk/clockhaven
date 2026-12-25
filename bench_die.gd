extends RefCounted
## Slide the drive between adjacent die collars or link them to the press.
## Both pinions keep meshing. Only the punch load changes.
var held := false
var opening := false
var crossed := false
var press_rank := 0
var setting := -1
var source := 0
var pointer := Vector2.ZERO
var start := Vector2.ZERO

func ready(g) -> bool:
	var s = g.state
	if held and (s.levels[1]!=press_rank or s.bank_stop()!=setting or int(s.twin_press)!=source): return false
	if not s.levels[0] or g.region or g.north.browsing or g.inspecting: return false
	if g.placing or g.panning or g.roof_focused or g.hud.production.opened or g.connected_drag: return false
	if g.flight and g.flight.is_running(): return false
	return g.island.die_collars.size()==2 and g.island.wings.is_visible_in_tree()

func hub(g,i: int) -> Vector2:
	return g.screen_point(g.island.die_collars[i].to_global(Vector3.UP*.15))

func clear_path(g) -> bool:
	if not ready(g): return false
	var a := hub(g,0)
	var b := hub(g,1)
	var safe := Rect2(34,144,1212,516)
	if not safe.has_point(a) or not safe.has_point(b) or a.distance_to(b)<49: return false
	for rect in g.hud.hits.values():
		if rect.has_point(a) or rect.has_point(b): return false
	return true

func radius(g) -> float:
	return clampf(420./g.zoom,19,hub(g,0).distance_to(hub(g,1))*.44)

func begin(g,p: Vector2) -> bool:
	if not clear_path(g): return false
	source = int(g.state.twin_press)
	if p.distance_to(hub(g,source))>radius(g): return false
	# The lock tab extends past the physical roof. A projected tab can
	# occupy the same pixels as an otherwise unobstructed die.
	if g.on_band(p) or g.on_socket(p) or g.roof_at(p)>=0 or g.on_knob(p): return false
	if g.state.levels[1] and g.hud.target(p)!=null: return false
	for rect in g.hud.pins.values():
		if rect.has_point(p): return false
	# A close roof or the winding wheel can eclipse the collar after orbiting.
	var part = g.island.flank_wheels[source]
	var hit := preload("res://orbit_pick.gd").new().pick(g.island,g.camera,hub(g,source))
	if not hit.is_finite() or part.to_local(hit).length()>.41: return false
	pointer = p
	start = p
	press_rank = g.state.levels[1]
	setting = g.state.bank_stop()
	opening = can_route(g)
	crossed = false
	held = true
	g.hud.production.stamp.clear()
	g.hud.production.savings_key.clear()
	return true

func aimed(g) -> bool:
	return start.distance_to(pointer)>18 and pointer.distance_to(hub(g,1-source))<=radius(g)

# Let the player land on either the roof drive or the punch beneath it.
# Hide the offer if the building projects over a manual grip.
func press_point(g) -> Vector2:
	var rank: int = g.state.levels[1]
	var frame = g.island.press.frame
	if not rank or rank>g.island.works_pairs.size() or not is_instance_valid(frame) or not frame.is_visible_in_tree(): return Vector2.INF
	var roof: Vector2 = g.screen_point(g.island.roof_socket(1,rank))
	var face := press_face(g)
	if not Rect2(55,110,1170,580).has_point(roof): return Vector2.INF
	for i in 2:
		var p := hub(g,i)
		if p.distance_to(Geometry2D.get_closest_point_to_segment(p,roof,face))<radius(g)+54: return Vector2.INF
	return roof

func press_face(g) -> Vector2:
	return g.screen_point(g.island.press.frame.to_global(Vector3(0,.84,.36)))

func press_tag(g,spot: Vector2) -> Rect2:
	for offset in [60,-192]:
		var tag := Rect2(spot.x+offset,spot.y-18,132,36)
		if tag.position.x<12 or tag.end.x>1268: continue
		var margin := tag.grow(radius(g)+6)
		if not margin.has_point(hub(g,0)) and not margin.has_point(hub(g,1)): return tag
	return Rect2()

func linking(g) -> bool:
	var spot := press_point(g)
	if not spot.is_finite(): return false
	var closest := Geometry2D.get_closest_point_to_segment(pointer,spot,press_face(g))
	return pointer.distance_to(closest)<=48 or press_tag(g,spot).has_point(pointer)

# A continuous stroke can fit a die and send its output to a workshop.
# Only offer this when both quotes and sockets fit clear of the grips.
func route_box(g,i: int) -> Rect2:
	var center: Vector2 = g.screen_point(g.mount_point(i))
	return Rect2(center-Vector2(132,g.placement_axes(i).y+118),Vector2(264,107))

func can_route(g) -> bool:
	var s = g.state
	if s.levels[1] or not s.bench_choice(): return false
	var safe := Rect2(12,126,1256,560)
	var previous := Rect2()
	for i in 2:
		if not s.available(i): return false
		var center: Vector2 = g.screen_point(g.mount_point(i))
		var axes: Vector2 = g.placement_axes(i)
		var area := route_box(g,i).merge(Rect2(center-axes,axes*2))
		if not safe.encloses(area) or previous.intersects(area): return false
		for j in 2:
			if area.grow(radius(g)).has_point(hub(g,j)): return false
		previous = area
	return true

func destination(g) -> int:
	if not opening or not crossed or aimed(g): return -1
	for i in 2:
		var offset: Vector2 = pointer-g.screen_point(g.mount_point(i))
		if (offset/g.placement_axes(i)).length()<=1.: return i
	return -1

func input(g,event) -> bool:
	if not ready(g):
		held = false
		return true
	opening = opening and can_route(g)
	if event is InputEventMouseMotion:
		pointer = event.position
		if opening and aimed(g): crossed = true
		elif pointer.distance_to(hub(g,source))<=radius(g): crossed = false
	if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE: held = false
	if event is InputEventMouseButton:
		held = false
		pointer = event.position
		if event.button_index!=MOUSE_BUTTON_LEFT or event.pressed: return true
		var site := destination(g)
		if site>=0:
			g.state.twin_press = source==0
			g.act(site,true)
			g.hud.notify(("Twin" if not source else "Single")+" fitted   •   "+g.state.NAMES[site]+(" building" if g.state.jobs.has(site) else " planned"))
		elif linking(g):
			if g.state.set_bank(0):
				g.hud.notify("Auto   •   Twin to save, Single to lift")
				g.play_sound(g.SEAT)
				g.save()
		elif aimed(g):
			g.hud.production.fit_die(g,source==0)
			if setting>=0: g.hud.notify("Auto off   •   "+("Twin" if not source else "Single")+" fitted")
	return true

func guide(h):
	var g = h.game
	if not held and (g.dragging or not clear_path(g)): return
	var from := source if held else int(g.state.twin_press)
	var a := hub(g,from)
	var b := hub(g,1-from)
	var hover: bool = h.mouse.distance_to(a)<=radius(g)
	var s = g.state
	var teach: bool = s.levels[1]==1 and not s.projects[0] and not s.press_cam and press_point(g).is_finite()
	var automatic: bool = not hover and not held and s.bank_stop()==0 and not s.region_open(1) and (s.workshop_order>=0 or not s.jobs.is_empty())
	var saving: bool = not s.press_cam and s.workshop_order in [0,1] and not from
	var lifting: bool = not s.press_cam and from and (s.jobs.has(0) or s.jobs.has(1))
	if not held and not hover and not teach and not automatic and (s.press_cam or not s.bench_choice()) and not saving and not lifting: return
	var tint: Color = h.GOLD if held and aimed(g) else h.MINT
	var dir := a.direction_to(b)
	var r := minf(17,a.distance_to(b)*.22)
	h.ring(a,r,h.MINT if automatic else h.GOLD)
	if teach and not held:
		var target := press_point(g)
		var toward := a.direction_to(target)
		h.fit_arrow(PackedVector2Array([a+toward*(r+3),a+toward*58]),false)
	elif not automatic:
		h.ring(b,r,tint)
		var tip := b-dir*(r+4)
		for width in [5,2]:
			var c: Color = h.INK if width==5 else tint
			h.draw_line(a+dir*(r+2),tip,c,width,true)
			for side in [-1,1]: h.draw_line(tip,tip-dir.rotated(.55*side)*9,c,width,true)
	if held:
		h.cog(pointer,11,h.GOLD,g.island.flank_wheels[source].rotation.y)
		return
	var mid := (a+b)*.5
	var box := Rect2(clampf(mid.x-108,18,1046),maxf(a.y,b.y)+25,216,37)
	if box.end.y>697 or h.workshop_area.intersects(box): return
	for rect in h.hits.values():
		if rect.intersects(box): return
	h.panel(box.position.x,box.position.y,216,37,h.INK,h.EDGE,13)
	var cue := "Drag for Twin  ·  +75% / turn" if not from else "Drag for Single  ·  Less drag"
	if lifting: cue = "Drag for Single  ·  Lift faster"
	if teach: cue = "Drag to Brassworks for Auto"
	elif automatic: cue = "Auto  ·  Twin until payment" if from else "Auto  ·  Single during lift"
	elif s.press_cam: cue = "Slide across for manual"
	h.label(box.position.x,box.position.y+24,cue,14,h.WHITE,false,216)

# Use the real lift-first cam. Forecast the same work and remaining brass
# as the two manual dies, including an unpaid order's funding time.
func auto_line(h,id: int,choice: bool) -> String:
	var g = h.game
	var panel = h.production
	if choice: return panel.fork_line(h,2)
	if id<0: return "Ready for the next order"
	var seconds: float = panel.times[4]
	if not is_finite(seconds): return "Stalled"
	return "Done in %s   •   %s left"%[h.duration_text(seconds),h.amount(panel.balances[4])]

# An orbit can put the press and the die pair at opposite screen edges.
# In that case use a short strip that leaves all three drop targets exposed.
func tray(g,spot: Vector2) -> Rect2:
	var low := minf(hub(g,0).y,hub(g,1).y)-24
	var high := maxf(hub(g,0).y,hub(g,1).y)+24
	var left := 319.
	if spot.is_finite():
		low = minf(low,spot.y-52)
		high = maxf(high,spot.y+52)
		left = 164.
	var width := 1280.-2.*left
	if low>=237: return Rect2(left,24,width,213)
	if high<=570: return Rect2(left,572,width,213)
	return Rect2(left,8 if low>104 else 700,width,92)

func draw_route(h):
	var g = h.game
	var s = g.state
	var site := destination(g)
	var die := "Twin" if not source else "Single"
	var header := "Drop on a workshop   •   Esc cancels both"
	if aimed(g): header = "Release for "+die+" free   •   Or continue to a workshop"
	if site>=0:
		var action := "build " if s.brass>=s.cost(site) else "plan "
		header = "Release to fit "+die+" and "+action+s.NAMES[site]
	h.panel(319,18,642,94,h.INK,h.GOLD,16)
	h.label(319,52,header,20,h.WHITE,true,642)
	var rates: Vector2 = s.press_forecast(source==0,s.drive)
	h.label(319,87,"%s   •   %.2f brass/s   •   %.1f rpm   •   %s N·m max   •   %s brass"%[die,rates.x,rates.y,h.amount(s.base_shaft_capacity()),h.amount(s.brass)],17,h.MINT,false,642)
	for i in 2:
		var box := route_box(g,i)
		var x := box.position.x
		var y := box.position.y
		var tint: Color = h.MINT if site==i else h.GOLD
		h.socket_outline(h.placement_outline(i),site==i,true)
		h.panel(x,y,264,107,h.INK,tint,12)
		var title := "Gearmill 2" if not i else "Brassworks"
		h.label(x,y+24,"%s   •   %s brass"%[title,h.amount(s.cost(i))],17,tint,true,264)
		var reward := "+%d N·m motor   •   Burst"%s.MILL_TORQUE if not i else "More brass   •   Auto shift"
		h.label(x,y+48,reward,16,h.WHITE,false,264)
		var row: Vector2 = h.production.fork_times[1-source]
		var output: Vector2 = h.production.fork_output[2*(1-source)+i]
		h.label(x,y+71,"%.2f brass/s   •   %s N·m max"%[output.x,h.amount(output.y)],16,h.WHITE,false,264)
		var eta := "Ready in "+str(h.duration_text(row[i])) if is_finite(row[i]) else "Check drive"
		h.label(x,y+94,eta,16,tint,false,264)
	guide(h)

func draw(h):
	var g = h.game
	var s = g.state
	var panel = h.production
	var id: int = panel.active_id(g)
	var choice: bool = id<0 and (s.bench_choice() or (s.levels[1]==1 and s.sunwheel_choice()))
	if choice: panel.compare_fork(s)
	elif id>=0: panel.forecasts(g,id)
	if opening and crossed and choice and can_route(g):
		draw_route(h)
		return
	var spot := press_point(g)
	var offer := spot.is_finite()
	var auto := offer and linking(g)
	var box := tray(g,spot)
	var x0 := box.position.x
	var y := box.position.y
	var width := box.size.x
	var compact := box.size.y<100
	h.panel(x0,y,width,box.size.y,h.INK,h.GOLD,16)
	var header := "Slide onto the other gear   •   Esc cancels"
	var note := "Twin earns more per turn   •   Single lets the shaft run faster"
	if opening: header = "Slide across, then drag to a workshop   •   Esc cancels"
	if choice: note = "Build times include saving and lifting without extra winding"
	if id>=0:
		var k := int(s.drive)
		var single: float = panel.times[k]
		var twin: float = panel.times[k+2]
		if is_finite(single) and is_finite(twin):
			var gain := absf(single-twin)
			var owner := "Single" if single<twin else "Twin"
			note = "Both finish together" if gain<.05 else owner+" finishes "+h.duration_text(gain)+" sooner"
			var extra: float = panel.balances[k+2]-panel.balances[k]
			if extra>.05: note += "   •   Twin leaves "+h.amount(extra)+" more brass"
	if offer:
		header = "Slide across for manual   •   Drag to Brassworks for Auto"
		note = "Auto runs Twin while saving, Single during lifts   •   Esc cancels"
		var x := x0+635
		var tint: Color = h.MINT if auto or (s.bank_stop()==0 and not aimed(g)) else h.FAINT
		if compact:
			h.label(x,y+54,"Brassworks  ·  Auto",17,tint,true,302)
			h.label(x,y+79,auto_line(h,id,choice),15,h.GOLD,false,302)
		else:
			h.panel(x,y+45,302,119,h.PANEL,tint,11)
			h.label(x,y+73,"Brassworks  ·  Auto",18,tint,true,302)
			h.label(x,y+101,"Shift when the lift starts",17,h.WHITE,false,302)
			h.label(x,y+133,auto_line(h,id,choice),16,h.GOLD,false,302)
		if auto:
			header = "Release for automatic die changes   •   Free"
			if id>=0 and is_finite(panel.times[4]) and is_finite(panel.times[2+int(s.drive)]):
				var k := 2+int(s.drive)
				var saved: float = panel.times[k]-panel.times[4]
				var cost: float = panel.balances[k]-panel.balances[4]
				if saved>=.05 and cost>=.05:
					note = "Auto finishes %s sooner   •   Twin leaves %s more brass"%[h.duration_text(saved),h.amount(cost)]
		h.ring(spot,48,h.GOLD if auto else h.MINT)
		var tag := press_tag(g,spot)
		if tag.has_area():
			h.panel(tag.position.x,tag.position.y,132,36,h.INK,h.GOLD if auto else h.MINT,12)
			h.label(tag.position.x,tag.position.y+24,"Fit Auto",17,h.WHITE,true,132)
	if setting>=0 and aimed(g): note = "This turns off automatic die changes   •   Esc cancels"
	if not compact: h.label(x0,y+194,note,16,h.WHITE,false,width)
	if aimed(g): header = "Release to fit "+("Twin" if not source else "Single")+"   •   Free"
	h.label(x0,y+30,header,20,h.WHITE,true,width)
	for i in 2:
		var x := x0+15+310*i
		var preferred: bool = not auto and (i!=source if aimed(g) else i==source and not s.press_cam)
		var tint: Color = h.MINT if preferred else h.FAINT
		var rates: Vector2 = s.press_forecast(i==1,s.drive)
		var mode := "Twin  ·  +75% per turn" if i else "Single  ·  Less resistance"
		if not compact:
			h.panel(x,y+45,302,119,h.PANEL,tint,11)
			h.label(x,y+101,"%.2f brass/s   •   %.1f rpm"%[rates.x,rates.y],17,h.WHITE,false,302)
		h.label(x,y+(54 if compact else 73),mode,17 if compact else 18,tint,true,302)
		var line := "Steady output without winding"
		if choice: line = panel.fork_line(h,i)
		elif id>=0:
			var seconds: float = panel.times[2*i+int(s.drive)]
			var cash: float = panel.balances[2*i+int(s.drive)]
			line = "Done in %s   •   %s left"%[h.duration_text(seconds),h.amount(cash)] if is_finite(seconds) else "Stalled"
		h.label(x,y+(79 if compact else 133),line,15 if compact else 16,h.GOLD,false,302)
	guide(h)
