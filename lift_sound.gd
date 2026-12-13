extends RefCounted
## Listen only to the district under inspection. The shaft angle includes
## hand travel accepted between frames, even with the motor disconnected.
const PALLETS = [preload("res://audio/pallet0.wav"),preload("res://audio/pallet1.wav")]
const STOP = preload("res://audio/catch.wav")
const NOTCH := TAU/12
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
	cooldown = maxf(0,cooldown-delta)
	var stopped: bool = s.jobs.has(site+3) and s.couplings[site-1]!=0 and s.speed==0 and s.overloaded()
	var caught := stopped and not stalled
	stalled = stopped
	if caught:
		gain = 0
		cooldown = 0.15
		return STOP
	# Use absolute detents. Reversing, holding and unpowered replay
	# produce no new sound. Never queue missed ticks after a slow frame.
	var tooth := floori(angle/NOTCH)
	if cooldown>0 or tooth<=floori(origin/NOTCH): return null
	var manual := before_motor>origin
	gain = -1.0 if manual else -6.0
	if tooth%6==0: gain += 2.0
	cooldown = 0.08
	return PALLETS[tooth%2]
