extends RefCounted
## Direct adjustments in the Brassworks. The detent and die are picked
## from their current world poses. Only a deliberate release changes load.
const EXIT := Rect2(1034,30,210,52)
const TUNE := Rect2(51,355,145,54)
const NONE := -1
const DIE := 0
const CAM := 1
const BACK := 2
const STOCK := 3
const WHEEL := 4
const LEFT := Rect2(35,617,309,70)
const RIGHT := Rect2(936,617,309,70)
var initial_seat := 0
var active := false
var grip := NONE
var start := Vector2.ZERO
var pointer := Vector2.ZERO
var initial_cam := 0.
var initial_twin := false

func accessible(g) -> bool:
	return g.state.levels[1]>0 and not (g.north.browsing or g.region or g.inspecting or g.roof_focused or g.returning_from_map or g.dragging or g.winding or g.placing or g.panning or g.connected_drag or g.seating>=0 or (g.flight and g.flight.is_running()))

func enter(g):
	if not accessible(g): return
	g.remember_view()
	g.stop_flight()
	active = true
	g.hud.production.opened = false
	var frame: Node3D = g.island.press.frame
	g.flight = g.create_tween()
	g.flight.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	g.visit_district(frame.to_global(Vector3(0,.975,.31)),1.74,.24,frame.get_parent().rotation.y)
	g.flight.tween_callback(g.update_camera)

func close():
	active = false
	grip = NONE

func die(g) -> Vector2:
	var p = g.island.press
	return g.screen_point(p.auxiliary.to_global(Vector3(0,-p.DIE+.039,.061)))

func knob(g) -> Vector2:
	return g.screen_point(g.island.press.selector.to_global(Vector3(0,0,.032)))

func stop(g,index: int) -> Vector2:
	var p = g.island.press
	return g.screen_point(p.frame.to_global(Vector3((index-1.5)*p.NOTCH,.492,.414)))

func jig(g) -> Vector2:
	return g.screen_point(g.island.press.jig.bed.global_position)

func socket(pos: Vector2) -> int:
	if LEFT.has_point(pos): return 3
	if RIGHT.has_point(pos): return 4
	return 0

func wheel_seat(s) -> int:
	if s.sun_pair(): return -1
	if s.clutch_fitted(): return s.clutch_output()
	return s.bridge_gears[0] if s.bridge_gears else 0

func pick(g,pos: Vector2) -> int:
	if EXIT.has_point(pos): return BACK
	if g.flight and g.flight.is_running(): return NONE
	var s = g.state
	if s.early_press():
		if not s.bridge_gears and not s.strike_at and (LEFT.has_point(pos) or RIGHT.has_point(pos)): return STOCK
		if s.bridge_gears:
			var seat := wheel_seat(s)
			if seat and socket(pos)==seat: return WHEEL
			if not seat and pos.distance_to(jig(g))<46: return WHEEL
	if knob(g).distance_to(pos)<=30: return CAM
	if die(g).distance_to(pos)<=38: return DIE
	return NONE

func detent(g) -> int:
	var offset := pointer-start
	if absf(offset.y)>64 or absf(offset.x)<18: return NONE
	var pitch := stop(g,1).x-stop(g,0).x
	var position := initial_cam+offset.x/pitch
	if position<-.5 or position>3.5: return NONE
	if position<.5: return 0 if initial_cam!=0. else NONE
	var step := clampi(roundi((position-1.)*4 if position<=2. else 4+(position-2.)*2),0,6)
	return step+1 if step!=g.state.bank_stop() else NONE

func change_die() -> bool:
	var offset := pointer-start
	return absf(offset.x)<80 and offset.y*(-1 if initial_twin else 1)>26 and absf(offset.y)<190

# Move only the part being handled. The driven ram always follows its
# pin, even when the automatic cam trips during a drag. Approach the
# last detent without engaging the second tool until the release.
func pose(g):
	var press = g.island.press
	if grip==CAM:
		var pitch := stop(g,1).x-stop(g,0).x
		press.set_knob(initial_cam+(pointer.x-start.x)/pitch)
	elif grip==DIE:
		var travel: float = press.RECESS*800/g.zoom*cos(g.pitch)
		var offset := (pointer.y-start.y)/travel
		press.set_depth(1.+offset if initial_twin else minf(.85,offset))

func input(g,event) -> bool:
	if not active: return false
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE,KEY_D:
				if grip!=NONE: grip = NONE
				else: g.resume_view()
			KEY_SPACE: g.act("wind")
			KEY_X: g.act("shift")
			KEY_M: g.act("mute")
		return true
	if event is InputEventMouseMotion:
		pointer = event.position
		pose(g)
	if not event is InputEventMouseButton: return true
	pointer = event.position
	if event.button_index!=MOUSE_BUTTON_LEFT:
		grip = NONE
		return true
	var s = g.state
	if event.pressed:
		grip = pick(g,pointer)
		start = pointer
		initial_seat = wheel_seat(s)
		initial_cam = s.knob_position(s.bank_stop())
		initial_twin = s.twin_press
		return true
	var held := grip
	grip = NONE
	if held==STOCK:
		if pointer.distance_to(jig(g))<52 and s.load_sector(RIGHT.has_point(start)):
			g.play_sound(g.SEAT)
			g.save()
	elif held==WHEEL and s.early_press() and initial_seat==wheel_seat(s):
		var to := socket(pointer)
		if to and s.bridge_gears and s.fit_bridge_gear(0,to):
			g.hud.production.gears.fitted(g,to)
			g.play_sound(g.SHIFT)
			g.save()
	elif held==BACK and EXIT.has_point(pointer):
		g.resume_view()
	elif held==DIE and change_die():
		s.twin_press = not initial_twin
		g.play_sound(g.SHIFT)
		g.save()
	elif held==CAM:
		var index := detent(g)
		if index<0: return true
		if index==0:
			var fitted: bool = s.twin_press
			s.twin_press = fitted
		else: s.set_bank(index-1)
		g.play_sound(g.SEAT)
		g.save()
	return true

func draw_jig(h,hover: int):
	var g = h.game
	var s = g.state
	var point := jig(g)
	var n: int = s.sectors()
	if n<3:
		var ready: bool = s.brass>=s.SECTOR_PRICE and not s.strike_at
		var scrap := grip==STOCK and RIGHT.has_point(start)
		var stock := grip==STOCK and not scrap
		var edge: Color = h.GOLD if stock or (hover==STOCK and LEFT.has_point(pointer)) else h.MINT if ready else h.EDGE
		h.panel(35,617,309,70,h.PANEL,edge,12)
		var from := LEFT.get_center()-Vector2(114,0)
		h.draw_arc(from,20,-PI*.8,PI*.7,32,h.EDGE,5,true)
		h.draw_arc(from,20,-PI*.8,-PI*.3,16,h.GOLD,8,true)
		var title := "Feed brass   •   %d"%s.SECTOR_PRICE
		if s.strike_at: title = "Blank queued"
		elif not ready: title = "Need %d more brass"%ceili(s.SECTOR_PRICE-s.brass)
		h.label(106,645,title,18,h.GOLD,true)
		h.label(106,671,"Wait for impact" if s.strike_at else "Drag to the punch",15,h.WHITE)
		var active_scrap := scrap or (hover==STOCK and RIGHT.has_point(pointer))
		h.panel(936,617,309,70,h.PANEL,h.GOLD if active_scrap else h.EDGE if s.strike_at else h.MINT,12)
		h.label(936,645,"Mill scrap   •   0 brass" if not s.strike_at else "Bridge gear   •   %d / 12 teeth"%(4*n),18,h.WHITE,true,309)
		var hint := "Drag to punch   •   3 extra turns"
		if s.strike_at: hint = "%.2f turns until strike"%((s.strike_at-s.output_angle)/TAU)
		h.label(936,671,hint,15,h.MINT,false,309)
		if not s.strike_at and grip!=STOCK:
			h.ring(point,49,h.GOLD)
		if grip==STOCK:
			h.draw_dashed_line(pointer,point,h.GOLD,2.,7.,true,true)
			h.draw_arc(pointer,22,-PI*.42,PI*.24,24,h.GOLD,9,true)
			h.ring(point,53,h.GOLD if pointer.distance_to(point)<52 else h.MINT)
		return
	var seat := wheel_seat(s)
	for site in [3,4]:
		var b := LEFT if site==3 else RIGHT
		var x := b.position.x
		var fitted: bool = seat==site
		var edge: Color = h.GOLD if grip==WHEEL and socket(pointer)==site else h.MINT if fitted else h.EDGE
		h.panel(x,617,309,70,h.PANEL,edge,12)
		var center := b.get_center()-Vector2(114,0)
		if fitted: h.cog(center,23,h.GOLD)
		else: h.draw_circle(center,22,edge,false,3,true)
		var mark := "   •   Auto" if s.clutch_fitted() else "   •   Fitted"
		h.label(x+74,645,("Gearmill" if site==3 else "Brassworks")+(mark if fitted else ""),18,h.WHITE,true)
		h.label(x+74,671,"+2 N·m motor torque" if site==3 else "+15% brass per turn",15,h.MINT)
	if not seat: h.ring(point,48,h.GOLD)
	if grip==WHEEL:
		for site in [3,4]:
			if seat==site: continue
			var target := Vector2(344 if site==3 else 936,652)
			if not socket(pointer): h.draw_dashed_line(pointer,target,h.GOLD,2.,7.,true,true)
		h.cog(pointer,26,h.GOLD)

func draw(h):
	var g = h.game
	var s = g.state
	var panel = h.production
	h.panel(36,30,265,52,h.INK,h.EDGE,14)
	h.label(36,64,"Brassworks",25,h.GOLD,true,265)
	h.panel(EXIT.position.x,EXIT.position.y,EXIT.size.x,EXIT.size.y,h.INK,h.GOLD if EXIT.has_point(h.mouse) else h.EDGE,14)
	h.label(1034,63,"Return   [D]",19,h.WHITE,false,210)
	if g.flight and g.flight.is_running(): return
	var hover := pick(g,h.mouse)
	if grip!=NONE or hover!=NONE: Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND)
	var actual: bool = s.twin_press
	var chosen: int = detent(g) if grip==CAM else NONE
	var bank: int = chosen-1 if chosen>=0 else s.bank_stop()
	var mode: int = 0 if bank<0 else 1 if bank==0 else 3 if bank==6 else 2
	var cam_title: String = panel.bank_name(bank)
	var mode_color: Color = h.GOLD if chosen>=0 else h.MINT
	var note := "Drag the teal die "+("up for Single" if actual else "down for Twin")
	if s.early_press() and grip in [NONE,STOCK,WHEEL] and hover not in [CAM,DIE]:
		if s.forge_site: note = "Forging for %s   •   %d / 12 teeth"%[s.forge_name(s.forge_site),4*s.sectors()]
		elif s.strike_at: note = "Milling scrap   •   Extra drag until impact" if s.milling_scrap else "The next downstroke will stamp four teeth"
		elif not s.bridge_gears: note = "Drag brass or scrap to the ring   •   %d / 12 teeth"%(4*s.sectors())
		elif not wheel_seat(s): note = "Drag the finished gear from the punch to either workshop"
		elif s.sun_pair(): note = "Sunwheel has the gear   •   Leave the press to move it"
		elif s.indexing_star(): note = "Starwatch has the gear   •   Leave the press to move it"
		elif s.clutch_fitted(): note = "Windmill auto   •   Drag to the other workshop for manual control"
		else: note = "Drag the gear between workshops   •   Free to move"
	if s.overloaded():
		note = "Press X for Torque to restart" if s.drive and s.steady_speed(false)>0 else "Return to the lift and reduce the load"
	if grip==DIE:
		note = "Release for manual "+("Single" if initial_twin else "Twin") if change_die() else "Pull "+("up" if initial_twin else "down")+" to switch dies"
	if grip==CAM: note = "Release to fit "+cam_title if chosen>=0 else "Slide to another notch"
	h.panel(308,30,719,52,h.INK,h.EDGE,14)
	h.label(308,63,note,20,h.WHITE,true,719)
	var id: int = panel.active_id(g)
	if id>=0: panel.forecasts(g,id)
	elif s.bench_choice() or (s.sunwheel_choice() and s.levels[1]): panel.compare_fork(s)
	for i in 2:
		var twin := i==1
		var x := 35 if i==0 else 936
		var current := actual==twin
		var preview := grip==DIE and change_die() and twin!=initial_twin
		var color: Color = h.GOLD if preview else h.MINT if current else h.FAINT
		var quote: Vector2 = s.press_forecast(twin,s.drive)
		h.panel(x,220,309,196,h.INK,color,16)
		h.label(x,255,("Twin" if twin else "Single")+("   •   Fitted" if current else ""),22,color,true,309)
		h.label(x,284,"+75% brass per turn" if twin else "Less drag on the shaft",16,h.WHITE,false,309)
		h.label(x,318,"Steady   %s/s   •   %.1f rpm"%[h.amount(quote.x),quote.y],16,h.GOLD,false,309)
		h.draw_line(Vector2(x+21,335),Vector2(x+288,335),h.EDGE,1.5)
		var title := "Brass per turn"
		var result: String = h.amount(s.yield_per_turn()*(s.TWIN_BATCH if twin else 1.)/(s.TWIN_BATCH if actual else 1.))
		if id>=0:
			var k := i*2+int(s.drive)
			title = s.job_name(id)
			result = "Finish in "+h.duration_text(panel.times[k]) if is_finite(panel.times[k]) else "Stalled"
		elif s.workshop_choice():
			title = "Time to build"
			result = panel.fork_line(h,i)
		h.label(x,364,title,16,h.FAINT,false,309)
		h.label(x,393,result,17,h.WHITE,true,309)
	var head := die(g)
	var pos := knob(g)
	h.ring(head,36,h.GOLD if grip==DIE or hover==DIE else h.MINT)
	h.ring(pos,25,h.GOLD if grip==CAM or hover==CAM else h.MINT)
	if grip in [DIE,CAM]:
		var origin := head if grip==DIE else pos
		h.draw_line(origin,pointer,h.GOLD,2,true)
		h.draw_circle(pointer,6,h.GOLD)
	if grip==CAM:
		h.panel(469,655,342,37,h.INK,h.EDGE,12)
		for i in 4:
			var det := stop(g,i)
			h.label(det.x-40,680,["Manual","Lift","1×","1½×"][i],16,h.GOLD if [-1,0,4,6][i]==bank else h.WHITE,true,80)
	var detail := ["Hold the selected die","Switch to Single when a lift starts","Save the lift price, then switch to Single","Save 1½ times the lift price, then switch to Single"]
	h.panel(35,471,309,133,h.INK,h.EDGE,16)
	h.label(35,506,h.balance(s.brass)+" brass",21,h.GOLD,true,309)
	h.label(35,537,"Now   "+h.amount(s.rate())+"/s   •   "+("Speed" if s.drive else "Torque")+" [X]",17,h.MINT,false,309)
	h.label(35,575,"Wind   [Space]   •   %d%%"%roundi(100*s.reserve/s.CAPACITY),16,h.WHITE,false,309)
	h.panel(936,471,309,133,h.INK,h.EDGE,16)
	h.label(936,506,cam_title,21,mode_color,true,309)
	h.label(936,537,"Slide the brass knob",17,h.WHITE,false,309)
	h.label(936,575,"Left for manual   •   Right for Auto",15,h.GOLD,false,309)
	if s.early_press() and grip!=CAM: draw_jig(h,hover)
	h.panel(294,695,692,77,h.INK,h.EDGE,16)
	var stalled: bool = s.overloaded() and grip==NONE
	var message: String = detail[mode]
	if mode==2 and bank!=4: message = "Save %d%% of the lift price, then switch to Single"%(bank*25)
	if stalled:
		message = "Stalled   •   %.1f N·m available   •   %.1f N·m needed"%[s.shaft_capacity(s.drive),s.gravity()]
	h.label(294,726,message,18,h.CORAL if stalled else mode_color,true,692)
	var line := "Slide the knob right for automatic die changes"
	if mode:
		line = "Twin while saving for the next lift"
		if s.jobs:
			var target: int = ceili(.25*bank*s.press_cost())
			line = "Reserve met   •   Single" if s.brass>=target else "%s / %s brass   •   Twin"%[h.balance(s.brass),h.balance(target)]
	if stalled:
		line = "Torque delivers %.1f N·m at the shaft"%s.shaft_capacity(false) if s.drive else "Wind the spring or use Reduction at the drum"
	h.label(294,754,line,16,h.WHITE,false,692)
