extends RefCounted
## Northreach is a physical tree. One sun shaft feeds all installed
## arbors. The Crown's latch needs every outlying beacon, not a reset.
const NAMES = ["Dawn Gate","Forge","Mint","Foundry","Exchange","Quarry","Harbor","Kiln","Vault","Crown"]
const PARENT = [-1,0,0,1,2,1,2,3,4,0]
# Each street can turn freely at its arbor. Its pitch length stays fixed.
const BEARINGS = [-166,-104,86,-24,54,-147,149,-29,20,164]
const SOURCE = Vector3(0,-1.25,-12.64)
const STEP = 9.6
const STAGES = ["Link","Tower","Beacon"]
const BONUSES = ["Open both paths","+4 N·m","+25% brass","+4 N·m · Auto Reduction","+25% brass · Auto Overdrive","+4 N·m","+25% brass","+4 N·m","+25% brass","Light the polar sky"]
const WORK = [18.0,24.0,22.0]
const COST = [22000,35000,44000]

static func center(i: int) -> Vector3:
	var pos := SOURCE
	while i>=0:
		var a := deg_to_rad(BEARINGS[i])
		pos += Vector3(sin(a),0,cos(a))*STEP
		i = PARENT[i]
	return pos

static func ready(s, i: int) -> bool:
	if i<0 or i>=NAMES.size() or not s.complete(5) or s.north[i]>=3: return false
	if i==9:
		for j in 9:
			if s.north[j]<3: return false
	return i==0 or s.north[PARENT[i]]==3

static func price(s, i: int) -> int:
	var tier := 0 if i==0 else (5 if i==9 else (i+1)/2)
	return roundi(COST[s.north[i]]*pow(1.27,tier)/100)*100

static func work(s, i: int) -> float:
	return WORK[s.north[i]]*(0.65 if i==0 else (1.35 if i==9 else 1.0))

static func fraction(s, i: int) -> float:
	return 1.0-s.north_left/work(s,i) if s.north_site==i and s.north_left>0 else 0.0

# Dawn Gate teaches the three strokes separately. The counterweight at
# the next towers seats partway up, unloading the line for Overdrive.
# At the outer islands the beacon picks up its lens midway instead.
static func change_at(s,i: int) -> float:
	if i>0 and s.north[i]==1: return work(s,i)*0.45
	if i>=3 and s.north[i]==2: return work(s,i)*0.5
	return 0.0

static func force(s, i: int) -> float:
	# Suspended tower counterweights make the second stroke a torque test.
	if s.north_site==i and s.north_left>0 and s.north_left<=change_at(s,i)+1e-8:
		return 2.0 if s.north[i]==1 else 17.0+i*0.65
	return [1.0,15.0+i,6.0][s.north[i]]

static func start(s, i: int) -> bool:
	if not ready(s,i) or s.north_site>=0 or not s.jobs.is_empty() or s.planned_job()>=0: return false
	s.north_site = i
	if not s.couplings[4]: s.couplings[4] = 1
	fund(s)
	return true

static func fund(s):
	var i: int = s.north_site
	var cost := price(s,i)
	if s.brass>=cost-1e-7:
		s.brass = maxf(0,s.brass-cost)
		s.north_left = work(s,i)
		govern(s)

# Select the faster steady shaft at a cam stop, using sustained motor
# torque. A passing spring boost should not leave a lift stalled later.
# Each bank unlocks one direction. Manual changes last to the next cam.
static func govern(s):
	if not s.governor or s.north_left<=0: return
	var old: int = s.couplings[4]
	var best := old
	var top := -1.0
	var motor: float = s.stall_torque()
	var base: float = s.drag()-3*s.gearing(old)**2
	for slot in [old,3-old]:
		var g: float = s.gearing(slot)
		var r: float = s.ratio(s.drive)
		var available: float = motor-force(s,s.north_site)*g*r
		var speed: float = g*r*maxf(0,available)/(motor/s.FREE_SPEED+(base+3*g*g)*r*r)
		if speed>top:
			top = speed
			best = slot
	s.couplings[4] = best if s.north[best+2]==3 else old

static func bonus(s, first: int) -> int:
	var count := 0
	for i in range(first,9,2):
		if s.north[i]==3: count += 1
	return count
