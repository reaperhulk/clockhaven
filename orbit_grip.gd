extends RefCounted
## A ring, roof key or cage turns about its axis. Trace the projected
## curve by radians left to the stop, so the goal stays fixed as it turns.
const State = preload("res://kingdom.gd")
const Outer = preload("res://outer.gd")
var base := Vector2.ZERO
var rise := Vector2.ZERO
var x := Vector2.ZERO
var z := Vector2.ZERO
var finish := 0.0
var radians := 0.0
var key := 0
var offset := Vector2.ZERO
var initial := 0.0
var least := 0.0
var straight_pull := false
var pose := Transform3D.IDENTITY
var size := 0.0
const ELLIPSE := -1
const PINION := -2
const ROOF := -3
const SHAFT := -4
var source := 0
var screen := Transform2D.IDENTITY

# Unlike the expanding ring, the dome only rises. Preserve the
# projected radius throughout the stroke and lift its pivot separately.
func prepare_dome(game):
	source = 0
	var s = game.state
	var dock: Node3D = game.island.districts.docks[2]
	var anchor := dock.to_global(Vector3.UP*game.Districts.DOME_BASE)
	base = game.screen_point(anchor)
	rise = game.screen_point(dock.to_global(Vector3.UP*game.Districts.DOME_GRIP.y))-base
	x = game.screen_point(anchor+dock.global_basis.x*game.Districts.DOME_GRIP.z)-base
	z = game.screen_point(anchor+dock.global_basis.z*game.Districts.DOME_GRIP.z)-base
	finish = game.dome_key()-(s.shafts[1]+s.dial_remaining(2))*State.DOME_RATIO
	radians = s.jobs[5].angle*State.DOME_RATIO

var cage_axis := Vector3.ZERO
var cage_end := INF
var cage_span := 0.0
var cage_key := 0

# Intersect the sight line with each band's enclosing sphere. A point
# near the plane of the band can be masked by its rim or a passing stud.
# Score once per camera direction, using the same starting phase even
# as the motor advances. Never switch spokes in the middle of a pull.
func spoke(game) -> int:
	if game.ellipse_grip: return cage_key
	var s = game.state
	var dir: Vector3 = game.camera.basis.z
	var end: float = (s.shafts[4]+s.dial_remaining(5))*s.dial_ratio(5)
	var span: float = (s.CAGE_STOP-s.CAGE_SEATED)*s.jobs[8].angle*s.dial_ratio(5)
	if dir==cage_axis and absf(end-cage_end)<0.000001 and span==cage_span: return cage_key
	cage_axis = dir
	cage_end = end
	cage_span = span
	var best := -INF
	for k in 12:
		var angle := k*TAU/12-end+span
		var p := Vector3.BACK.rotated(Vector3.UP,angle)*Outer.spoke_radius(k)
		var depth := p.dot(dir)
		if depth < -0.12: continue
		var gap := 0.27
		for i in 3:
			var r := Outer.band_radius(i)+0.055
			var at := p+dir*(sqrt(depth*depth+r*r-p.length_squared())-depth)
			gap = minf(gap,absf(at.dot(Basis.from_euler(Outer.band_angles(i)).y)))
		var score := gap+0.14*cos(angle-game.yaw-span*0.5)
		if score>best:
			best = score
			cage_key = k
	return cage_key

# The roof keys, cage and installed Zodiac project to ellipses. Keep the target in screen
# coordinates as the spindle rotates, including on an off-center press.
func prepare_ellipse(game):
	source = ELLIPSE
	base = game.dial_center()
	var radius: float = game.dial_radius()
	x = Vector2.RIGHT*radius
	z = Vector2.DOWN*radius*game.view_sine
	var s = game.state
	if game.region in [1,2]:
		source = ROOF
		screen = game.get_viewport().get_screen_transform()
		if game.region==1:
			finish = game.windlass_key()*TAU/game.Districts.WINDLASS_KEYS-(s.shafts[0]+s.dial_remaining(1))*s.WINDLASS_RATIO-game.yaw
		else:
			finish = roof_end(game)
		return
	key = cage_key if s.solar_cage(5) else game.zodiac_hour()
	finish = key*TAU/12-(s.shafts[4]+s.dial_remaining(5))*s.dial_ratio(5)-game.yaw

func roof_end(game) -> float:
	var s = game.state
	return game.dome_key()-(s.shafts[1]+s.dial_remaining(2))*s.DOME_RATIO-game.yaw

# Payment or reaching a new tooling threshold can move the stop
# while the pointer is held. Extend the arc at both ends of the
# remaining-travel coordinate without spending the player's slack.
func extend_dial(game):
	var s = game.state
	var end: float = roof_end(game) if source==ROOF else key*TAU/12-(s.shafts[4]+s.dial_remaining(5))*s.dial_ratio(5)-game.yaw
	var extra := finish-end
	if extra<=0.000001: return
	offset = offset*(least/initial)
	initial = least+extra
	least = initial
	finish = end

func prepare(game):
	var s = game.state
	var axis: Node3D = game.island.districts.celestial_axis
	var end: float = -(s.shafts[4]+s.dial_remaining(5))*State.RING_RATIO
	var length: float = s.jobs[8].angle*State.RING_RATIO
	if source==axis.get_instance_id() and absf(finish-end)<1e-8 and radians==length and pose==game.camera.global_transform and size==game.camera.size: return
	pose = game.camera.global_transform
	size = game.camera.size
	source = axis.get_instance_id()
	radians = length
	finish = end
	var cradle := axis.get_parent() as Node3D
	var carrier := cradle.get_parent() as Node3D
	var anchor := carrier.global_position
	# Undo only the unfolding scale. Preserve the scale of the whole dock.
	var basis := axis.global_basis.scaled(Vector3.ONE/carrier.scale.x)
	base = game.screen_point(anchor)
	rise = game.screen_point(anchor+(axis.global_position-anchor)/carrier.scale.x)-base
	x = game.screen_point(anchor+basis.x*Outer.RING_RADIUS)-base
	z = game.screen_point(anchor+basis.z*Outer.RING_RADIUS)-base
	if game.turning_dial: return
	# Evaluate the full stroke, even on a regrip. Prefer a near-side
	# stud whose projected path never folds back on itself.
	var best := -INF
	var span := radians*(State.RING_STOP-State.RING_START)
	var chosen := 0
	for k in Outer.OUTER_STUDS:
		key = k
		var a := finish+span*0.5+k*TAU/Outer.OUTER_STUDS
		var front := (basis.x*sin(a)+basis.z*cos(a)).normalized().dot(pose.basis.z)
		var score := INF
		var samples := PackedVector2Array()
		for i in 13:
			var p := point(span*i/12)
			for j in i:
				score = minf(score,p.distance_to(samples[j])/(i-j))
			samples.append(p)
		score *= 1.0+0.25*front
		if score>best:
			best = score
			chosen = k
	key = chosen

# The Windmill pinion sits in a fixed plane through payment and
# keeps turning counterclockwise until the axle reaches the hub.
func prepare_shaft(game):
	source = SHAFT
	screen = game.get_viewport().get_screen_transform()
	base = game.pinion_center()
	x = game.pinion_center(Vector3.RIGHT*.29)-base
	z = game.pinion_center(Vector3.BACK*.29)-base
	finish = game.state.pinion_remaining(1)

# The copper stripe rises with the dial, turning in the opposite
# direction. Use the projected curve to absorb pixel rounding at low tilt.
func prepare_pinion(game):
	source = PINION
	var pin: Node3D = game.island.districts.roof_pins[5]
	var anchor := pin.global_position
	anchor.y = pin.get_parent().global_position.y
	base = game.screen_point(anchor)
	rise = game.screen_point(anchor+Vector3.UP*(0.115+Outer.INLAY_INDEX.y))-base
	x = game.screen_point(anchor+pin.global_basis.x*Outer.INLAY_INDEX.z)-base
	z = game.screen_point(anchor+pin.global_basis.z*Outer.INLAY_INDEX.z)-base
	finish = game.state.pinion_remaining(5)
	radians = game.state.hand_stop(5)/State.HAND_LIMIT

func point(left: float) -> Vector2:
	if source==SHAFT: return base+x*sin(finish-left)+z*cos(finish-left)
	if source==PINION:
		var height := smoothstep(0,State.DIAL_STOP,State.CRADLE_STOP-left/radians)
		return base+rise*height+x*sin(finish-left)+z*cos(finish-left)
	if source==ELLIPSE or source==ROOF: return base+x*sin(finish+left)+z*cos(finish+left)
	if not source:
		var height := State.dome_rise(State.DOME_STOP-left/radians)
		return base+rise*height+x*sin(finish+left)+z*cos(finish+left)
	var a := finish+left+key*TAU/Outer.OUTER_STUDS
	var scale := preload("res://assembly.gd").early_rise(smoothstep(Outer.RING_CAM,1.0,State.RING_STOP-left/radians))
	return base+(rise+x*sin(a)+z*cos(a))*scale

func press(p: Vector2, left: float):
	offset = p-point(left)
	initial = left
	least = left
	straight_pull = false

# A player can grab anywhere on the stud, then aim at the center
# of the fixed stop. Taper the pickup offset along the entire stroke.
func pointer_at(left: float) -> Vector2:
	return point(left)+offset*(left/initial)

# One pixel can exceed a single 120 Hz frame on a foreshortened
# band. Carry at most 5 ms of unused motion after a push. The normal
# four radians per second and single-flick ceiling still apply.
func refill(budget: float, spent: bool, delta: float) -> float:
	return minf(0.14,(minf(budget,0.02) if spent else budget)+delta*4.0)

func pull(p: Vector2) -> float:
	# Search the unspent arc, then refine the closest point with its
	# local tangent. Consume overspeed motion even when the clutch slips.
	if least<=0 or p==pointer_at(initial): return 0
	var at := least
	var distance := p.distance_squared_to(pointer_at(at))
	for i in 24:
		var sample := least*i/24
		var d := p.distance_squared_to(pointer_at(sample))
		if d<distance:
			distance = d
			at = sample
	for i in 3:
		var tangent := (pointer_at(at+0.001)-pointer_at(at-0.001))*500
		if tangent.length_squared()<0.0001: return 0
		at = clampf(at+(p-pointer_at(at)).dot(tangent)/tangent.length_squared(),0,least)
	# A straight drag can cover the last few degrees too quickly
	# where the rising roof turns away. Accept the chord if it is
	# a closer fit than the arc, outside pixel rounding tolerance.
	var error := pointer_at(at).distance_squared_to(p)
	if (not source or source==ROOF) and (error>0.5 or straight_pull):
		var end := point(0)
		var chord := pointer_at(initial)-end
		if chord.length_squared()>1:
			var t := clampf((p-end).dot(chord)/chord.length_squared(),0,least/initial)
			var straight := (end+chord*t).distance_squared_to(p)
			if straight<error or (straight_pull and straight<=0.5):
				straight_pull = straight<=0.5
				at = initial*t
				error = straight
	if error>28*28: return 0
	# A whole-pixel mouse can miss the center by half a pixel per
	# axis. Require proximity along the arc as well as on screen.
	if source in [ROOF,SHAFT]:
		# Canvas coordinates can be fractional even for a whole-pixel
		# mouse. Only snap the actual endpoint pixel, leaving precise
		# subpixel strokes on the arc.
		if at<.07 and (screen*p).distance_squared_to((screen*point(0)).round())<.00001: at = 0
	elif at<.04 and p.distance_squared_to(point(0))<=.5: at = 0
	if at<.00001: at = 0
	var travel := least-at
	least = at
	return travel
