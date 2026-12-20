extends RefCounted
## Listen only to the lift under inspection. The shaft angle includes
## hand travel accepted between frames, even with the motor disconnected.
const PALLETS = [preload("res://audio/pallet0.wav"),preload("res://audio/pallet1.wav")]
const TONGUES = [preload("res://audio/workshop0.wav"),preload("res://audio/workshop1.wav")]
const WORKSHOP_NOTCH := TAU/8
const STOP = preload("res://audio/catch.wav")
const NOTCH := TAU/12
const MIN_INTERVAL := 0.08
# Positive sources are districts. Workshops have negative IDs.
var source := 0
var grip := -1
var previous := 0.0
var stalled := false
var cooldown := 0.0
var gain := 0.0
var pitch := 1.0
# Each physical detent has a small, repeatable tuning offset. The two
# alternating samples alone collapse to one timbre at a two-tooth stride.
const PALLET_TRIM := [.004,-.012,.015,.009,-.008,.017,-.015,.002,.011,-.016,-.003,.007]
const TONGUE_TRIM := [-.006,.014,.009,-.012,.017,.002,-.015,.011]

func reset():
	source = 0
	grip = -1
	cooldown = 0
	stalled = false

func sample(s, site: int, before_motor: float, delta: float) -> AudioStreamWAV:
	grip = -1
	if not site or s.muted or delta>0.25 or (not s.jobs.has(site+3) and s.order!=site):
		reset()
		return null
	var stopped: bool = s.jobs.has(site+3) and s.couplings[site-1]!=0 and s.speed==0 and s.overloaded()
	return strike(s,site,s.shafts[site-1],before_motor,delta,stopped)

# Payment transfers the same hand-fitted angle to the new job. Read
# cumulative work so a gear shift or a regrip never resets the beat.
static func workshop_angle(s, site: int) -> float:
	if s.jobs.has(site):
		return s.jobs[site].angle-s.jobs[site].left
	return s.seated[site]

# A press, fast turn and release may all arrive before the next draw.
# Preserve the pre-drag angle and source through that one audio sample.
func begin_grip(s, site: int):
	if s.muted: return
	if source!=-1-site:
		reset()
		source = -1-site
		previous = workshop_angle(s,site)
	grip = site

func workshop(s, site: int, before_motor: float, delta: float) -> AudioStreamWAV:
	grip = -1
	if site<0 or s.muted or delta>0.25:
		reset()
		return null
	return strike(s,-1-site,workshop_angle(s,site),before_motor,delta,false)

func strike(s,id: int, angle: float, before_motor: float, delta: float, stopped: bool) -> AudioStreamWAV:
	if source!=id:
		reset()
		source = id
		previous = before_motor
	var origin := previous
	previous = angle
	var blocked := cooldown
	cooldown = maxf(0,cooldown-delta)
	var caught := stopped and not stalled
	stalled = stopped
	if caught:
		pitch = 1.0
		gain = 0
		cooldown = 0.15
		return STOP
	var notch := WORKSHOP_NOTCH if id<0 else NOTCH
	# Interpolate contact within the frame. At 30 Hz two successive
	# 12 Hz impacts can land just two frames apart, yet the detents
	# really are 83 ms apart. Keep only the first eligible crossing.
	if angle<=origin or blocked>delta+1e-8: return null
	var tooth := floori(origin/notch+1e-9)+1
	if blocked>0 and delta>0:
		var ready := lerpf(origin,angle,blocked/delta)
		tooth = maxi(tooth,ceili(ready/notch-1e-7))
	if tooth>floori(angle/notch+1e-9): return null
	var contact := tooth*notch
	var elapsed := delta*maxf(0,angle-contact)/(angle-origin)
	cooldown = maxf(0,MIN_INTERVAL-elapsed)
	var hand := before_motor>=contact-1e-9
	# A heavier lift damps the bright attack. Use local torque, since
	# the transmission can change the load seen at the motor. A hand
	# stroke can be disconnected, so omit motor drag on that stroke.
	var job := -1-id if id<0 else id+3
	var torque: float = s.lift_torque(job,not hand) if s.jobs.has(job) else 0.
	var trim: Array = TONGUE_TRIM if id<0 else PALLET_TRIM
	pitch = (1.0+trim[tooth%trim.size()])*(1.0-.085*torque/(torque+6.))
	if id<0:
		gain = -1.0 if hand else -10.0
		if tooth%4==0: gain += 1.5
		return TONGUES[tooth%2]
	gain = -1.0 if hand else -6.0
	if tooth%6==0: gain += 2.0
	return PALLETS[tooth%2]
