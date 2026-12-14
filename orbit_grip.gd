extends RefCounted
## A tilted ring grows around a rising center. Parameterize the projected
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
var pose := Transform3D.IDENTITY
var size := 0.0
var source := 0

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

func point(left: float) -> Vector2:
	var a := finish+left+key*TAU/Outer.OUTER_STUDS
	var scale := smoothstep(Outer.RING_CAM,1.0,State.RING_STOP-left/radians)
	return base+(rise+x*sin(a)+z*cos(a))*scale

func press(p: Vector2, left: float):
	offset = p-point(left)
	initial = left
	least = left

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
	if pointer_at(at).distance_squared_to(p)>28*28: return 0
	# A whole-pixel mouse can miss the center by half a pixel per
	# axis. Require proximity along the arc as well as on screen.
	if at<0.00001 or (at<0.04 and p.distance_squared_to(point(0))<=0.5): at = 0
	var travel := least-at
	least = at
	return travel
