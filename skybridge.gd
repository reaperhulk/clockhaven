extends RefCounted
const L = preload("res://crown_line.gd")
const STREETS := [0,5,13,22,30,37,42]
const LINKS := 33
const SPAN := 20.4
const RADII := [.49,.70,1.]
const COST := 160000000

static func open(s) -> bool:
	return L.count(s)==126

static func busy(s) -> bool:
	return active(s) or s.Lantern.active(s) or s.Banner.active(s) or s.Song.active(s) or s.Parade.active(s) or s.Beacons.active(s) or s.Beacons.Signals.active(s) or s.Beacons.Chimes.active(s) or s.Beacons.High.active(s)

static func active(s) -> bool:
	return s.fleet.has("skybridge") and s.fleet.skybridge.start>=0.

static func count(s) -> int:
	return s.fleet.skybridge.journeys.size() if s.fleet.has("skybridge") else 0

static func index(s) -> int:
	return mini(LINKS-1,count(s)/2)

# Visit the lowest unconnected row first across all six streets.
static func ends(i: int) -> Vector2i:
	for row in 8:
		for street in 5:
			var a: int = STREETS[street]+row
			var b: int = STREETS[street+1]+row
			if a>=STREETS[street+1] or b>=STREETS[street+2]: continue
			if i==0: return Vector2i(a,b)
			i -= 1
	return Vector2i(-1,-1)

static func factor(n: int) -> float:
	return pow(10./7.,L.target(n))

# Exponents of 10/7 encode exact equality of rim speeds.
static func match_pair(pair: Vector2i,drums: Vector2i) -> bool:
	return drums.x in range(3) and drums.y in range(3) and L.target(pair.x)+drums.x==L.target(pair.y)+drums.y

static func speed(pair: Vector2i,drums: Vector2i) -> float:
	return factor(pair.x)*RADII[drums.x]

static func reward(s) -> int:
	return s.fleet.skybridge.trade if s.fleet.has("skybridge") else 0

static func bonus(drums: Vector2i,back: bool) -> int:
	# Narrow drums pull heavier loads. Express service favours wide ones.
	var total := drums.x+drums.y
	return 45+12*(total if back else 4-total)

static func load_at(s) -> float:
	if not active(s): return 0.
	var d: Dictionary = s.fleet.skybridge
	return d.rate*(4.1 if count(s)%2 else 5.8)

static func run(drums: Vector2i) -> float:
	var delta: float = RADII[drums.x]-RADII[drums.y]
	return sqrt(SPAN*SPAN-delta*delta)

static func distance(s) -> float:
	if not active(s): return 0.
	var d: Dictionary = s.fleet.skybridge
	return clampf((s.Honey.travel(s)-d.start)*d.rate,0.,run(d.drums))

static func limit(s) -> float:
	if not active(s): return INF
	var d: Dictionary = s.fleet.skybridge
	var h: Dictionary = s.fleet.hive
	return h.anchor+(d.start+run(d.drums)/d.rate-h.travel)/s.Honey.ratio(h.gear)

# The first span can be rigged before Skybridges is open. Keep the drum
# sizes with the line until the first paid haul takes ownership of them.
static func first_drums(s) -> Vector2i:
	if not s.fleet.has("line"): return Vector2i(-1,-1)
	return s.fleet.line.get("first_drums",Vector2i(-1,-1))

static func stage_first(s,drums: Vector2i) -> bool:
	if not L.last_beacon(s) and not open(s): return false
	if active(s) or count(s)>0 or drums.x not in range(-1,3) or drums.y not in range(-1,3): return false
	s.fleet.line.first_drums = drums
	return true

static func launch(s,drums: Vector2i) -> bool:
	if not open(s) or count(s)>=LINKS*2 or s.Post.busy(s) or s.brass<COST: return false
	var pair := ends(index(s))
	if not match_pair(pair,drums): return false
	if not count(s): s.fleet.line.erase("first_drums")
	if not s.fleet.has("skybridge"): s.fleet.skybridge = {"journeys":[],"trade":0}
	var d: Dictionary = s.fleet.skybridge
	s.brass -= COST
	d.drums = drums
	d.rate = s.Rime.ratio(s)*speed(pair,drums)
	d.start = s.Honey.travel(s)
	s.Honey.tune(s)
	return true

static func finish(s):
	if not active(s) or s.shafts[4]<limit(s)-1e-8: return
	var d: Dictionary = s.fleet.skybridge
	d.trade += bonus(d.drums,count(s)%2==1)
	d.journeys.append({"drums":d.drums,"start":d.start,"rate":d.rate})
	d.start = -1.
	s.Honey.tune(s)
