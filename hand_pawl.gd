extends RefCounted
## Angular travel measured on a hand-driven pitch circle. Reversals
## release the pawl and must be retraced before it can do more work.
var previous := Vector2.ZERO
var slack := 0.0
var sweep := 0.0
# Spread a measured arc over at most one 30 Hz pointer interval.
# Each entry stores unspent seconds and radians per second.
const WINDOW := 1.0/30
var samples: Array[Vector2] = []
var quiet := 0.0
var tracking := false

func reset_samples():
	samples.clear()
	quiet = 0.0
	tracking = false

func trace_turn(v: Vector2,direction: float):
	var a := previous
	previous = v
	var angle := a.angle_to(v)*direction
	if angle<0: reset_samples()
	if maxf(a.length(),v.length())>1.45 or absf(angle)>PI/2 or Geometry2D.get_closest_point_to_segment(Vector2.ZERO,a,v).length()<0.28:
		reset_samples()
		return
	sweep += maxf(0,angle-slack)
	slack = maxf(0,slack-angle)

func take_turn(delta: float,scale: float,cap: float) -> float:
	if delta<=0: return 0
	# A flick beyond the speed cap gets one tick only. Normal strokes
	# overlap, so individual pixel steps do not switch the pawl on/off
	# when the screen refreshes faster than the mouse.
	var arc := sweep*scale
	sweep = 0
	if arc>0:
		# Allow one 60 Hz packet for pixel rounding on faster displays.
		var span := clampf(quiet+delta,1./60,WINDOW)
		# Fast continuous strokes can exceed the speed limit on every
		# packet. Clip each to one window of travel and still interpolate
		# it. Treat only an isolated overspeed packet as a one-tick flick.
		if quiet<WINDOW and (tracking or arc<=cap*span) and delta<WINDOW:
			samples.append(Vector2(WINDOW,minf(cap,arc/WINDOW)))
			arc = 0
		tracking = true
		quiet = 0
	else:
		quiet += delta
	for i in range(samples.size()-1,-1,-1):
		var dt := minf(delta,samples[i].x)
		arc += dt*samples[i].y
		samples[i].x -= dt
		if samples[i].x<1e-8: samples.remove_at(i)
	return arc
