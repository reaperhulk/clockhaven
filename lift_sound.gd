extends RefCounted
## Listen only to the district under inspection. The shaft angle includes
## hand travel accepted between frames, even with the motor disconnected.
const PALLETS = [preload("res://audio/pallet0.wav"),preload("res://audio/pallet1.wav")]
const STOP = preload("res://audio/catch.wav")
const NOTCH := TAU/12
const MIN_INTERVAL := 0.08
var region := 0
var previous := 0.0
var stalled := false
var cooldown := 0.0
var gain := 0.0

func reset():
	region = 0
	cooldown = 0
	stalled = false

func sample(s, site: int, before_motor: float, delta: float) -> AudioStreamWAV:
	if not site or s.muted or delta>0.25 or (not s.jobs.has(site+3) and s.order!=site):
		reset()
		return null
	var angle: float = s.shafts[site-1]
	if region!=site:
		region = site
		previous = before_motor
		cooldown = 0
		stalled = false
	var origin := previous
	previous = angle
	var blocked := cooldown
	cooldown = maxf(0,cooldown-delta)
	var stopped: bool = s.jobs.has(site+3) and s.couplings[site-1]!=0 and s.speed==0 and s.overloaded()
	var caught := stopped and not stalled
	stalled = stopped
	if caught:
		gain = 0
		cooldown = 0.15
		return STOP
	# Interpolate contact within the frame. At 30 Hz two successive
	# 12 Hz impacts can land just two frames apart, yet the detents
	# really are 83 ms apart. Keep only the first eligible crossing.
	if angle<=origin or blocked>delta+1e-8: return null
	var tooth := floori(origin/NOTCH+1e-9)+1
	if blocked>0 and delta>0:
		var ready := lerpf(origin,angle,blocked/delta)
		tooth = maxi(tooth,ceili(ready/NOTCH-1e-7))
	if tooth>floori(angle/NOTCH+1e-9): return null
	var contact := tooth*NOTCH
	var elapsed := delta*maxf(0,angle-contact)/(angle-origin)
	cooldown = maxf(0,MIN_INTERVAL-elapsed)
	gain = -1.0 if before_motor>=contact-1e-9 else -6.0
	if tooth%6==0: gain += 2.0
	return PALLETS[tooth%2]
