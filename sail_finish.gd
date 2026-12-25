extends RefCounted
## Once the Windmill tower seats, compare the same stretch of play
## for each drive. Early finishers keep their income after the lift.
const AREA := Rect2(23,107,301,304)
var horizon := 0.
var wallets := PackedFloat64Array()
var fastest := 0
var richest := 0

func available(s) -> bool:
	return s.projects[0]==2 and s.couplings[0] and s.jobs.size()==1 and s.jobs.has(4) and s.phase_index(4)==1 and s.planned_job()<0 and not s.sun_die

func refresh(comparison):
	wallets = comparison.wallets
	if wallets.is_empty(): return
	horizon = comparison.horizon
	fastest = 0
	richest = 0
	var best := INF
	for i in 4:
		var eta: float = comparison.paths[int(i>=2)][i%2].finish
		if eta<best:
			best = eta
			fastest = i
		if wallets[i]>wallets[richest]: richest = i

func holding(g) -> bool:
	return not g.sail_pick.is_empty() and not g.moved and g.state.drive and g.state.couplings[0]==1

func showing(h) -> bool:
	var g = h.game
	return g.region==1 and wallets.size()==4 and available(g.state) and not ((g.connected_drag and not holding(g)) or g.turning_rim or g.winding or g.inspecting or h.production.torque.opened)

# Never turn an ordinary local tap into a main shift unless the
# combined action wins by a useful margin over either single change.
func offer(h) -> Array:
	var s = h.game.state
	if not showing(h) or not s.drive or s.couplings[0]!=1 or fastest!=3: return []
	var eta: float = h.lift_paths[1][1].finish
	if eta+.5>minf(h.lift_paths[0][1].finish,h.lift_paths[1][0].finish): return []
	if eta+1.>h.lift_paths[0][0].finish: return []
	return [s.get_instance_id(),s.projects[0],s.twin_press]

func draw(h):
	var s = h.game.state
	h.panel(23,107,301,304,h.INK,h.EDGE,16)
	h.label(41,136,"Sails",19,h.WHITE,true)
	var linked := not offer(h).is_empty()
	var held := linked and holding(h.game)
	h.label(112,136,"Light load",15,h.MINT,false,193)
	h.label(41,161,"Drive  /  Pair",14,h.FAINT)
	h.label(172,161,"Finish",14,h.FAINT,false,61)
	h.label(234,161,"Brass",14,h.GOLD,false,76)
	# Keep each route in place when the main clutch shifts.
	for row in 4:
		var i: int = (row+2)%4 if s.drive else row
		var y := 187+29*row
		var active: bool = i==s.couplings[0]-1
		if held and i==3: h.panel(34,y-20,279,27,h.PANEL,h.GOLD,7)
		elif active: h.panel(34,y-20,279,27,h.PANEL,h.MINT,7)
		var fast: bool = s.drive!=(i>=2)
		var name: String = ("Speed" if fast else "Torque")+" / "+h.PAIRS[i%2]
		h.label(41,y,name,13,h.MINT if active else h.WHITE)
		var eta: float = h.lift_paths[int(i>=2)][i%2].finish
		h.label(172,y,h.duration_text(eta),14,h.MINT if i==fastest else h.WHITE,false,61)
		h.label(234,y,h.balance(wallets[i]),15,h.GOLD if i==richest else h.WHITE,false,76)
	h.label(23,303,"Brass after "+h.duration_text(horizon)+" on every route",14,h.GOLD,false,301)
	h.label(23,325,h.drum_equation(s,1),14,h.FAINT,false,301)
	var tip: String = h.roller_reward(s,1,"Sails")
	if linked:
		tip = "Release for Torque + Overdrive" if held else "Tap Overdrive to shift both"
		var gain: float = h.lift_paths[0][0].finish-h.lift_paths[1][1].finish
		var difference: float = wallets[3]-wallets[0]
		var delta := "%+.1f brass"%difference
		h.label(23,358,tip,15,h.GOLD if held else h.MINT,false,301)
		h.label(23,386,h.duration_text(gain)+" sooner   •   "+delta,15,h.WHITE,false,301)
		return
	elif h.tap_after_cam(s,1)==2: tip = "Tap Overdrive to start stamping"
	elif fastest==s.couplings[0]+1: tip = "Shift to "+("Torque" if s.drive else "Speed")+"   [X]"
	h.label(23,359,tip,15,h.MINT,false,301)
	h.label(23,386,"Overdrive stamps extra brass",14,h.WHITE,false,301)
