extends RefCounted
const L = preload("res://lantern.gd")
const B = preload("res://skybridge.gd")
const SIZE := 4*B.LINKS
const COST := 300000000
const COMB_AT := 8
const GUIDE_AT := 16

static func open(s) -> bool:
	return L.count(s)==L.SIZE

static func count(s) -> int:
	return s.fleet.banner.rows.size() if s.fleet.has("banner") else 0

static func active(s) -> bool:
	return s.fleet.has("banner") and not s.fleet.banner.live.is_empty()

static func reward(s) -> int:
	return s.fleet.banner.trade if s.fleet.has("banner") else 0

# First teach single heddles, then coupled pairs and finally triples.
static func toggle(n: int,k: int) -> int:
	var mask := 1<<k
	if n>=8: mask |= 1<<(k+1)
	if n>=40 and k>0: mask |= 1<<(k-1)
	return mask&127

# A comb pushes two or three existing keys. Shared threads flip twice
# and cancel, so a stroke and the individual taps always agree.
static func teeth(n: int,k: int) -> int:
	var keys := 1<<k
	if n>=4: keys |= 1<<((k+2+(n/4)%3)%7)
	if n>=64: keys |= 1<<((k+5+n%2)%7)
	return keys

static func stroke(n: int,k: int) -> int:
	var keys := teeth(n,k)
	var mask := 0
	for j in 7:
		if keys&(1<<j): mask ^= toggle(n,j)
	return mask

static func target(n: int) -> int:
	var mask := 0
	for j in range(n-n%4,n+1):
		var i := j/4
		mask ^= stroke(j,(i*3+j%4*2+i/7)%7)
	return mask

# Count finished cloth, including saves from before the comb existed.
static func training(s) -> int:
	var exact := 0
	for n in count(s):
		if s.fleet.banner.rows[n]==target(n): exact += 1
		if exact==GUIDE_AT: break
	return exact

static func guided(s) -> bool:
	return s.fleet.has("banner") and s.fleet.banner.get("guide",true)

static func toggle_guide(s) -> bool:
	if training(s)<GUIDE_AT: return false
	s.fleet.banner.guide = not guided(s)
	return true

# Only offer an exact one-stroke finish. An edited draft can require
# more than one stroke, in which case the normal thread controls stay live.
static func align(n: int,pattern: int) -> int:
	var delta := pattern^target(n)
	if delta:
		for k in 7:
			if stroke(n,k)==delta: return k
	return -1

static func bits(mask: int) -> int:
	var total := 0
	for k in 7: total += (mask>>k)&1
	return total

static func bonus(n: int,pattern: int) -> int:
	var errors := bits(pattern^target(n))
	return 35+(7-errors)*5+(40 if errors==0 else 0)

static func force_for(pattern: int) -> float:
	return 3.2+.44*bits(pattern)

static func load_at(s) -> float:
	if not active(s): return 0.
	var job: Dictionary = s.fleet.banner.live
	return job.rate*force_for(job.pattern)

static func progress(s) -> float:
	if not active(s): return 0.
	var j: Dictionary = s.fleet.banner.live
	return clampf((s.Honey.travel(s)-j.start)*j.rate/j.run,0.,1.)

static func limit(s) -> float:
	if not active(s): return INF
	var j: Dictionary = s.fleet.banner.live
	var h: Dictionary = s.fleet.hive
	return h.anchor+(j.start+j.run/j.rate-h.travel)/s.Honey.ratio(h.gear)

# Each punched card is assigned to one loom. It selects the remaining
# patterns, while the player still hauls every band on the installed belt.
static func programmed(s,n: int) -> bool:
	return s.fleet.has("banner") and n/4 in s.fleet.banner.get("programs",[])

static func stock(s) -> int:
	return L.cards(s)-(s.fleet.banner.get("programs",[]).size() if s.fleet.has("banner") else 0)

static func can_fit(s) -> bool:
	var n := count(s)+int(active(s))
	return n<SIZE and n%4==1 and not programmed(s,n) and stock(s)>0

static func fit(s) -> bool:
	if not can_fit(s): return false
	var d: Dictionary = s.fleet.banner
	if not d.has("programs"): d.programs = []
	d.programs.append((count(s)+int(active(s)))/4)
	d.erase("pending")
	return true

static func draft(s) -> int:
	if not s.fleet.has("banner"): return 0
	var d: Dictionary = s.fleet.banner
	var n := count(s)+int(active(s))
	if programmed(s,n): return target(n)
	if d.has("pending"): return d.pending
	if (count(s)+int(active(s)))%4==0: return 0
	return d.live.pattern if active(s) else d.rows.back()

static func setup(s):
	if not s.fleet.has("banner"): s.fleet.banner = {"rows":[],"live":{},"trade":0}

static func flip(s,k: int,comb := false) -> bool:
	var n := count(s)+int(active(s))
	if not open(s) or k not in range(7) or n>=SIZE or programmed(s,n): return false
	if comb and training(s)<COMB_AT: return false
	setup(s)
	s.fleet.banner.pending = draft(s)^(stroke(n,k) if comb else toggle(n,k))
	return true

static func launch(s,pattern: int) -> bool:
	var n := count(s)
	if not open(s) or n>=SIZE or s.Post.busy(s) or s.brass<COST or pattern not in range(128): return false
	if programmed(s,n) and pattern!=target(n): return false
	var belt: Dictionary = s.fleet.skybridge.journeys[2*(n/4)+1]
	setup(s)
	s.fleet.banner.erase("pending")
	s.brass -= COST
	s.fleet.banner.live = {"start":s.Honey.travel(s),"pattern":pattern,"run":B.run(belt.drums),"rate":belt.rate}
	s.Honey.tune(s)
	return true

static func finish(s):
	if not active(s) or s.shafts[4]<limit(s)-1e-8: return
	var d: Dictionary = s.fleet.banner
	d.trade += bonus(count(s),d.live.pattern)
	d.rows.append(d.live.pattern)
	d.live = {}
	s.Honey.tune(s)
