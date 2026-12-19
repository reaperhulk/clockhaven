extends RefCounted
## The sleeve on each intermediate shaft grips for a measured number
## of input revolutions. Released hands stay on the finished star map.
const Aurora = preload("res://aurora.gd")
const STROKES := [1.,1.5,1.25,1.75]
const SIZE := 25
const TRADE := 650

static func inside(s) -> bool:
	return s.fleet.has("beacons") and s.fleet.beacons.get("high",{}).get("sky",{}).get("inside",false)

static func count(s) -> int:
	return s.fleet.beacons.get("high",{}).get("sky",{}).get("maps",[]).size() if s.fleet.has("beacons") else 0

static func choices(i: int) -> int:
	return 1 if i<4 else (2 if i<12 else 4)

static func fixed(i: int) -> int:
	return -1 if i<4 else (i*3+1)%5

static func star(i: int,j: int) -> float:
	return (i*7+j*5+i*j*3+j*j)%24*TAU/24.

static func enter(s) -> bool:
	var high = s.Beacons.High
	if not high.inside(s) or high.count(s)!=SIZE or s.Post.busy(s): return false
	var h: Dictionary = s.fleet.beacons.high
	if not h.has("sky"): h.sky = {"maps":[]}
	var d: Dictionary = h.sky
	d.inside = true
	var i := mini(count(s),SIZE-1)
	h.at = i
	if count(s)==SIZE: return true
	if d.has("angles") and d.parts==h.built[i].parts: return true
	d.parts = h.built[i].parts.duplicate()
	var path: Array = high.levels(s,i,h.built[i].parts)
	var first: int = high.level(s,i)
	var turns := []
	var angles := []
	var goal: float = STROKES[(i*5+i/3+1)%choices(i)]
	for j in 5:
		var rate: float = high.factor(path[j]-first)*(1 if j%2==0 else -1)
		turns.append(rate)
		var offset := 0. if j==fixed(i) else (2+(i+j*3)%9)*TAU/12.
		angles.append(fposmod(star(i,j)-rate*goal*TAU+offset,TAU))
	d.turns = turns
	d.angles = angles
	d.stroke = 0
	return true

static func leave(s) -> bool:
	if Aurora.inside(s) or not inside(s) or s.Post.busy(s): return false
	var d: Dictionary = s.fleet.beacons.high.sky
	d.inside = false
	return true

static func select(s,k: int) -> bool:
	if not inside(s) or s.Post.busy(s) or count(s)==SIZE or s.fleet.beacons.high.at!=count(s) or k not in range(choices(count(s))): return false
	s.fleet.beacons.high.sky.stroke = k
	return true

static func travel(d: Dictionary,j: int) -> float:
	return d.turns[j]*STROKES[d.stroke]*TAU

static func aligned(d: Dictionary,i: int,j: int) -> bool:
	return absf(angle_difference(d.angles[j]+travel(d,j),star(i,j)))<.00001

static func snap(d: Dictionary,i: int,j: int,angle: float) -> float:
	var target := star(i,j)-travel(d,j)
	return fposmod(target if absf(angle_difference(angle,target))<.18 else angle,TAU)

static func set_hand(s,j: int,angle: float) -> bool:
	var i := count(s)
	if not inside(s) or s.Post.busy(s) or i==SIZE or s.fleet.beacons.high.at!=i or j not in range(5) or j==fixed(i) or not is_finite(angle): return false
	var d: Dictionary = s.fleet.beacons.high.sky
	d.angles[j] = snap(d,i,j,angle)
	return true

static func matches(d: Dictionary,i: int) -> int:
	var total := 0
	for j in 5: total += int(aligned(d,i,j))
	return total

static func load_for(s) -> float:
	var h: Dictionary = s.fleet.beacons.high
	var high = s.Beacons.High
	return 1.25*high.load_for(s,high.levels(s,h.at,h.built[h.at].parts))

static func start(s) -> bool:
	if not inside(s) or s.Post.busy(s) or count(s)==SIZE: return false
	var b: Dictionary = s.fleet.beacons
	var h: Dictionary = b.high
	if h.at!=count(s) or matches(h.sky,h.at)!=5: return false
	b.proof = {"index":h.at,"start":s.Honey.travel(s),"load":load_for(s),"stroke":STROKES[h.sky.stroke]}
	s.Honey.tune(s)
	return true

static func finish(s):
	if not inside(s) or not s.fleet.beacons.get("proof",{}).has("stroke") or s.Beacons.High.progress(s)<.999999: return
	var b: Dictionary = s.fleet.beacons
	var d: Dictionary = b.high.sky
	var ends := []
	for j in 5: ends.append(fposmod(d.angles[j]+travel(d,j),TAU))
	d.maps.append(ends)
	d.erase("angles")
	b.trade += TRADE
	b.erase("proof")
	s.Honey.tune(s)
