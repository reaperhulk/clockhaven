extends RefCounted
## The Crown's 56-tooth orrery drives the cutters through 32-tooth idlers.
## Each order stores unwrapped line angles so a clutch stop also stops the cut.
const TEETH := [20,32,44]
const MATERIAL := ["Brass","Bronze","Steel"]
const COST := [300000,400000,500000]
const FORCE := [4.,10.,15.]
const BATCH := [[0,0,1,1,2,2],[1,0,2,0,1,2],[2,1,0,2,0,1],[0,2,1,1,2,0]]
const SIZE := 24

static func done(s) -> int:
	if s.cam_orders: return SIZE # Already commissioned in pre-indexer saves.
	var n: int = s.index_cuts.size()
	while n>0 and s.index_cuts[n-1].finish>s.shafts[4]+1e-8: n -= 1
	return n

static func active(s) -> Dictionary:
	var n := done(s)
	return s.index_cuts[n] if n<s.index_cuts.size() else {}

static func material(n: int,pin: int) -> int:
	return BATCH[n/6][pin]

static func turns(n: int,pin: int) -> int:
	return [12,10,8][material(n,pin)]+n/6

static func load_at(n: int,pin: int,k: int) -> float:
	return FORCE[material(n,pin)]*32./TEETH[k]

static func used(s,pin: int) -> bool:
	for j in range(done(s)/6*6,s.index_cuts.size()):
		if s.index_cuts[j].pin==pin: return true
	return false

static func slots(s,k: int) -> int:
	var left := 2
	for j in range(done(s)/6*6,s.index_cuts.size()):
		if s.index_cuts[j].head==k: left -= 1
	return left

static func fit(s,pin: int,k: int) -> bool:
	var n := done(s)
	var j: int = s.index_cuts.size()
	if n>=SIZE or not s.North.ring_complete(s) or not s.couplings[4]: return false
	if pin not in range(6) or k not in range(3) or used(s,pin) or not slots(s,k): return false
	if j>n+1 or n/6!=j/6: return false
	var price: int = COST[material(n,pin)]
	if s.brass<price: return false
	s.brass -= price
	var start: float = s.shafts[4] if n==j else s.index_cuts.back().finish
	s.index_cuts.append({"pin":pin,"head":k,"start":start,"finish":start+TAU*turns(n,pin)*TEETH[k]/32.,"load":load_at(n,pin,k)})
	if n==j: s.North.govern(s)
	else: prime_next(s)
	return true

# The first plate opens a return channel within a cutter. The second
# opens the shared reservoir for successive blanks of the same alloy.
static func reuse(n: int,current: Dictionary,pin: int,k: int) -> bool:
	if n<6 or not current.has("oiled"): return false
	return current.head==k or (n>=12 and material(n,current.pin)==material(n,pin))

static func prime_next(s):
	var n := done(s)
	if n<6 or s.index_cuts.size()!=n+2: return
	var current: Dictionary = s.index_cuts[n]
	var next: Dictionary = s.index_cuts[n+1]
	if next.has("oiled") or not reuse(n,current,next.pin,next.head): return
	next.oiled = current.oiled
	next.load *= .55

static func cancel(s) -> bool:
	if s.index_cuts.size()!=done(s)+2: return false
	var order: Dictionary = s.index_cuts.pop_back()
	s.brass += COST[material(done(s),order.pin)]
	return true

# The idle wheel's pump needs three revolutions to fill its oil cup.
static func ready(s,k: int) -> bool:
	var job := active(s)
	return job and job.head!=k and not job.has("oiled") and (s.shafts[4]-job.start)*32./TEETH[k]>=TAU*3

static func oil(s,k: int) -> bool:
	if k not in range(3) or not ready(s,k): return false
	var job := active(s)
	job.oiled = k
	job.load *= .55
	prime_next(s)
	s.North.govern(s)
	return true
