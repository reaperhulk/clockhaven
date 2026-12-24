extends RefCounted
## A blank can finish cutting while it is being dragged. Keep the same
## slot and only ever charge the lower, live price on release.
const CREST := Rect2(23,24,301,73)
const TRAY := Rect2(402,110,476,63)
var slot := -1
var ceiling := 0
var origin := Vector2.ZERO
var pointer := Vector2.ZERO
var from_press := false

func early(s) -> bool:
	return s.early_press() and not s.bridge_gears.is_empty()

func box(panel,g) -> Rect2:
	if early(g.state):
		if not panel.opened: return TRAY if g.north.browsing else CREST
	elif not g.state.levels[3]: return Rect2()
	if panel.opened: return Rect2(51,105+panel.body_height(g.state),470,58)
	if g.north.browsing and not g.north.detail and not g.state.complete(5): return TRAY
	return Rect2()

func begin(s,b: Rect2,p: Vector2):
	var index := floori((p.x-b.position.x-5)/47.)
	if early(s): index = 0
	elif index not in range(3):
		index = s.bridge_gears.find(0)
		if index<0: index = mini(2,s.bridge_gears.size())
	ceiling = s.bridge_price(index)
	if ceiling<0: return
	refresh = 0
	from_press = early(s)
	slot = index
	origin = p
	pointer = p

func socket(g,site: int) -> Vector2:
	if early(g.state) or not g.north.browsing or g.north.detail or g.state.complete(5):
		return Vector2(335 if site==3 else 945,340)
	var p: Vector2 = g.screen_point(g.region_point(site))
	var other: Vector2 = g.screen_point(g.region_point(7-site))
	var left := p.x<other.x or (p.x==other.x and site==3)
	var mid := clampf((p.x+other.x)*.5,400,880)
	p.x = clampf(p.x,200,mid-200) if left else clampf(p.x,mid+200,1080)
	return p.clamp(Vector2(200,185),Vector2(1080,504))

func target(g,p: Vector2) -> int:
	for site in [3,4]:
		var center := socket(g,site)
		if p.distance_to(center)<=54 or Rect2(center+Vector2(-190,54),Vector2(380,190 if early(g.state) else 158)).has_point(p): return site
	return 0

func input(g,event) -> bool:
	if slot<0: return false
	if from_press!=early(g.state):
		slot = -1
		return true
	if event is InputEventMouseMotion: pointer = event.position
	if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE: slot = -1
	if event is InputEventMouseButton:
		if event.button_index!=MOUSE_BUTTON_LEFT: slot = -1
		elif not event.pressed:
			var site := target(g,event.position)
			var price: int = g.state.bridge_price(slot)
			if site and price<=ceiling and origin.distance_to(event.position)>24:
				if g.state.fit_bridge_gear(slot,site):
					g.play_sound(g.SEAT)
					g.save()
					g.hud.quote_age = INF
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
	h.panel(b.position.x,b.position.y,b.size.x,b.size.y,h.INK,color,16)
	h.cog(Vector2(x-32,y),20,color)
	h.label(x,y-4,name,21,h.WHITE,true)
	var location: String = g.elapsed() if g.playtest else s.REGIONS[g.region]
	var hint := "Drag gear   •   "+location
	if b!=CREST: hint = "Drag to compare torque and brass production"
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
		h.draw_arc(p,20,0,TAU,48,color,1.5,true)
		if i==n and s.matching_angle>0:
			h.draw_arc(p,20,-PI/2,s.matching_angle/s.GEAR_TURNS[i]-PI/2,48,h.MINT,4,true)
		h.cog(p,15,color)
		if site>0:
			h.draw_circle(p,10,h.INK)
			h.label(p.x-10,y+5,"T" if site==3 else "C",14,h.WHITE,true,20)
	var title := "Bridge gears   •   Run both lifts"
	var line := "Drag to buy for %d brass"%s.bridge_price(n)
	if ready:
		title = "Bridge gear ready   •   Drag to fit"
		line = "+2 N·m or +15% base brass per turn"
	elif n==3:
		title = "Bridge gears   •   Drag to transfer"
		line = "+%d N·m   •   +%d%% base brass per turn"%[2*s.bridge_gears.count(3),15*s.bridge_gears.count(4)]
	elif s.complete(3) or s.complete(4):
		title = "Bridge gears   •   Drag to compare"
	elif s.matching_angle or s.matching_ratio():
		title = "Paired turns   •   %.2f / %d"%[s.matching_angle/TAU,s.GEAR_TURNS[n]]
		line = "Run both lifts or drag to pay %d brass"%s.bridge_price(n)
	else: line = "Earn free or drag to pay %d brass"%s.bridge_price(n)
	h.label(x+155,y-4,title,16,h.WHITE,true)
	h.label(x+155,y+18,line,15,h.GOLD if ready else h.MINT)

# Solve both alternatives from the same instant, including any brass
# spent on the blank. Keep forecasts off the frame-by-frame draw path.
var refresh := 0
var comparisons := {}
var last_job := -1
var last_ready := false

func duration(h,s,id: int) -> String:
	var t: float = h.production.completion(s,id,s.twin_press,s.drive,false,s.press_cam)
	return h.duration_text(t) if is_finite(t) else "stalled"

# Advance each alternative until the same order is complete. Faster
# lifting can leave less in the bank for the next machine.
func workshop_result(h,trial,id: int) -> Array:
	if id<0:
		var next: Array = h.production.reserve_target(trial)
		if not next: return ["No lift ordered",""]
		if trial.brass>=next[1]: return [next[0]+" funded",h.balance(trial.brass)+" brass available"]
		var wait: float = trial._wait_for_price(next[1])
		return [next[0]+" in "+h.duration_text(wait) if is_finite(wait) else "Shaft stalled",h.balance(next[1])+" brass needed"]
	var name: String = trial.job_name(id)
	var finish: float = trial.workshop_elapsed(id).y if id<4 else trial.lift_path(trial,id).finish
	if not is_finite(finish): return [name+" stalled","Reduce the load or shift to Torque"]
	var result := [name+" in "+h.duration_text(finish),h.balance(trial.brass)+" brass at finish"]
	if id in [4,5] and not trial.jobs and trial.planned_job()<0:
		var next: int = trial.followup_job(id-3)
		if next>=0:
			var wait: float = trial._wait_for_price(trial.lift_price(next))
			var title: String = trial.job_name(next)
			if next in [1,2]: title += " "+str(trial.levels[next]+1)
			if is_finite(wait): result.append(title+" funded in "+h.duration_text(finish+wait))
	return result

func compare(h,price: int,enough: bool):
	var s = h.game.state
	var id: int = h.production.active_id(h.game)
	if not early(s) and (id not in [6,7,8] or not s.jobs.has(id)): id = -1
	if Time.get_ticks_msec()<refresh and last_job==id and enough==last_ready: return
	refresh = Time.get_ticks_msec()+300
	last_ready = enough
	last_job = id
	var current := duration(h,s,id) if id>=0 and enough and not early(s) else ""
	for site in [3,4]:
		var trial = s.simulation_copy()
		trial.brass = maxf(trial.brass,price)
		var changed: bool = trial.fit_bridge_gear(slot,site)
		var outcome := "More torque helps heavy lifts" if site==3 else "More brass funds the next lift"
		if current: outcome = s.job_name(id)+"   "+current+" → "+duration(h,trial,id)
		var result := [changed,trial.stall_torque(),trial.yield_per_turn(),0. if early(s) else trial.forecast(trial.drive),outcome]
		if early(s): result[4] = workshop_result(h,trial,id)
		comparisons[site] = result

func draw(h):
	var g = h.game
	var s = g.state
	if from_press!=early(s): return
	var price: int = s.bridge_price(slot)
	var enough: bool = s.brass>=price
	var action := "Free transfer" if slot<s.bridge_gears.size() and s.bridge_gears[slot] else "Free to fit"
	if price: action = "Release to spend %d brass"%price if enough else "Need %d more brass"%ceili(price-s.brass)
	h.panel(300,36,680,68,h.INK,h.GOLD,16)
	h.label(300,65,"Bridge gear %d   •   "%(slot+1)+action,21,h.GOLD,true,680)
	var hint := "Drop on a district to fit   •   Move it again for free   •   Esc cancels"
	if early(s): hint = "Drop on a workshop   •   All times from now without winding   •   Esc cancels"
	h.label(300,90,hint,16,h.WHITE,false,680)
	compare(h,price,enough)
	var hover := target(g,pointer)
	for site in [3,4]:
		var p := socket(g,site)
		var color: Color = h.GOLD if hover==site else h.MINT
		var preview: Array = comparisons[site]
		h.ring(p,47,color)
		h.cog(p,26,color)
		var x := p.x-190
		var y := p.y+54
		h.panel(x,y,380,190 if early(s) else 158,h.INK,color,16)
		var bonus := "+2 N·m" if site==3 else "+15% base brass"
		var name: String = s.NAMES[site-3] if early(s) else s.REGIONS[site]
		h.label(x,y+28,name+"   •   "+(bonus if preview[0] else "Fitted"),21,color,true,380)
		if early(s):
			h.label(x,y+55,"%.1f N·m   •   %.1f brass / turn"%[preview[1],preview[2]],17,h.WHITE,false,380)
			h.draw_line(Vector2(x+28,y+69),Vector2(x+352,y+69),h.EDGE,1.5)
			h.label(x,y+102,preview[4][0],22,h.GOLD,true,380)
			h.label(x,y+132,preview[4][1],18,h.WHITE,false,380)
			if preview[4].size()>2: h.label(x,y+164,preview[4][2],17,h.MINT,true,380)
			continue
		h.label(x,y+56,"Motor torque   %.1f → %.1f N·m"%[s.stall_torque(),preview[1]],17,h.WHITE,false,380)
		h.label(x,y+82,"Brass per turn   %.1f → %.1f"%[s.yield_per_turn(),preview[2]],17,h.WHITE,false,380)
		h.label(x,y+109,"Steady output   %.1f → %.1f/s"%[s.forecast(s.drive),preview[3]],17,h.MINT,false,380)
		h.label(x,y+136,preview[4],16,color,false,380)
	h.cog(pointer,18,h.GOLD)
