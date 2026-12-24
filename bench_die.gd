extends RefCounted
## Slide the drive between adjacent die collars before the first Brassworks.
## Both pinions keep meshing. Only the punch load changes.
var held := false
var source := 0
var pointer := Vector2.ZERO
var start := Vector2.ZERO

func ready(g) -> bool:
	var s = g.state
	if not s.levels[0] or s.levels[1] or g.region or g.north.browsing or g.inspecting: return false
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
	for rect in g.hud.pins.values():
		if rect.has_point(p): return false
	# A close roof or the winding wheel can eclipse the collar after orbiting.
	var part = g.island.flank_wheels[source]
	var hit := preload("res://orbit_pick.gd").new().pick(g.island,g.camera,hub(g,source))
	if not hit.is_finite() or part.to_local(hit).length()>.41: return false
	pointer = p
	start = p
	held = true
	g.hud.production.stamp.clear()
	g.hud.production.savings_key.clear()
	return true

func aimed(g) -> bool:
	return start.distance_to(pointer)>18 and pointer.distance_to(hub(g,1-source))<=radius(g)

func input(g,event) -> bool:
	if not ready(g) or int(g.state.twin_press)!=source:
		held = false
		return true
	if event is InputEventMouseMotion: pointer = event.position
	if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE: held = false
	if event is InputEventMouseButton:
		held = false
		pointer = event.position
		if event.button_index==MOUSE_BUTTON_LEFT and not event.pressed and aimed(g):
			g.hud.production.fit_die(g,source==0)
	return true

func guide(h):
	var g = h.game
	if not held and (g.dragging or not clear_path(g)): return
	var from := source if held else int(g.state.twin_press)
	var a := hub(g,from)
	var b := hub(g,1-from)
	var hover: bool = h.mouse.distance_to(a)<=radius(g)
	var s = g.state
	var saving: bool = s.workshop_order in [0,1] and not from
	var lifting: bool = from and (s.jobs.has(0) or s.jobs.has(1))
	if not held and not hover and not s.bench_choice() and not saving and not lifting: return
	var tint: Color = h.GOLD if held and aimed(g) else h.MINT
	var dir := a.direction_to(b)
	var r := minf(17,a.distance_to(b)*.22)
	h.ring(a,r,h.GOLD)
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
	h.label(box.position.x,box.position.y+24,cue,14,h.WHITE,false,216)

func draw(h):
	var g = h.game
	var s = g.state
	var panel = h.production
	var id: int = panel.active_id(g)
	var choice: bool = id<0 and s.bench_choice()
	if choice: panel.compare_fork(s)
	elif id>=0: panel.forecasts(g,id)
	var y := 24 if (hub(g,0).y+hub(g,1).y)*.5>400 else 540
	h.panel(319,y,642,213,h.INK,h.GOLD,16)
	var header := "Slide onto the other gear   •   Esc cancels"
	var note := "Twin earns more per turn   •   Single lets the shaft run faster"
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
	h.label(319,y+194,note,16,h.WHITE,false,642)
	if aimed(g): header = "Release to fit "+("Twin" if not source else "Single")+"   •   Free"
	h.label(319,y+30,header,20,h.WHITE,true,642)
	for i in 2:
		var x := 334+310*i
		var preferred: bool = (i!=source)==aimed(g)
		var tint: Color = h.MINT if preferred else h.FAINT
		var rates: Vector2 = s.press_forecast(i==1,s.drive)
		var mode := "Twin  ·  +75% per turn" if i else "Single  ·  Less resistance"
		h.panel(x,y+45,302,119,h.PANEL,tint,11)
		h.label(x,y+73,mode,18,tint,true,302)
		h.label(x,y+101,"%.2f brass/s   •   %.1f rpm"%[rates.x,rates.y],17,h.WHITE,false,302)
		var line := "Steady output without winding"
		if choice: line = panel.fork_line(h,i)
		elif id>=0:
			var seconds: float = panel.times[2*i+int(s.drive)]
			var cash: float = panel.balances[2*i+int(s.drive)]
			line = "Done in %s   •   %s left"%[h.duration_text(seconds),h.amount(cash)] if is_finite(seconds) else "Stalled"
		h.label(x,y+133,line,16,h.GOLD,false,302)
	guide(h)
