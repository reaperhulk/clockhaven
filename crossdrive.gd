extends RefCounted
## Three compound pairs take power from each Highlift freight gear.
## A seated pair stays meshed. Its commissioning load drops at the
## angular stop even when the same line is still raising freight.
const SIZE := 90
const TEETH := [24,32,40]
const PRICE := [16000000,20000000,26000000]

static func open(s) -> bool:
	return s.Ballast.count(s)>=30

static func count(s) -> int:
	return s.fleet.cross.done if s.fleet.has("cross") else 0

static func active(s) -> bool:
	return s.fleet.has("cross") and s.fleet.cross.load>0.

static func load_at(s) -> float:
	return s.fleet.cross.load if active(s) else 0.

static func tower(s) -> int:
	return mini(35,6+count(s)/3)

static func ready(s) -> bool:
	return open(s) and count(s)<SIZE and tower(s)<=s.Ballast.bay(s)

static func target(n: int) -> int:
	return [0,1,-1,-1,1,0][(n+n/6-1)%6]

static func step(s) -> int:
	var j := count(s)%3
	var power := 0
	for i in j: power += s.fleet.cross.kits[count(s)-j+i]-1
	return power

static func legal(s,k: int) -> bool:
	if k not in range(3) or not ready(s) or active(s): return false
	return absi(target(tower(s))-(step(s)+k-1))<=2-count(s)%3

static func factor(power: int) -> float:
	return pow(5./3.,power)

static func ratio(s,k: int) -> float:
	return s.Rime.ratio(s)*factor(step(s)+k-1)

static func load_for(s,k: int) -> float:
	var n := tower(s)
	return [4.,7.,6.][(count(s)%3+n%3)%3]*ratio(s,k)

static func turns(s) -> float:
	return 2.+.25*((tower(s)+count(s)%3)%4)

static func fit(s,k: int) -> bool:
	if not legal(s,k) or s.brass<PRICE[k] or s.Honey.pending(s): return false
	if not s.fleet.has("cross"): s.fleet.cross = {"done":0,"kits":[],"load":0.}
	var b: Dictionary = s.fleet.cross
	b.start = s.Honey.travel(s)
	b.stop = b.start+turns(s)*TAU/ratio(s,k)
	b.load = load_for(s,k)
	b.kits.append(k)
	s.brass -= PRICE[k]
	s.Honey.tune(s)
	return true

static func fraction(s) -> float:
	if not active(s): return 0.
	var b: Dictionary = s.fleet.cross
	return clampf(inverse_lerp(b.start,b.stop,s.Honey.travel(s)),0.,1.)

static func limit(s) -> float:
	if not active(s): return INF
	var h: Dictionary = s.fleet.hive
	return h.anchor+(s.fleet.cross.stop-h.travel)/s.Honey.ratio(h.gear)

static func finish(s):
	if not active(s) or s.shafts[4]<limit(s)-1e-8: return
	var b: Dictionary = s.fleet.cross
	b.load = 0.
	b.done += 1
	s.Honey.tune(s)
