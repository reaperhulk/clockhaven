extends RefCounted
## Each row inherits the last Emberfall shaft. The intermediate
## tooth counts cancel, so the input/output ratio is always 32/T.
const SIZE := 72
const TEETH := [24,32,40]
const TREE := ["Cherry","Citron","Fir"]
const PRICE := [3000000,4000000,5000000]
const CLIMATE := ["Cinder","Rain","Frost"]
const SOIL := ["012021","210120","101220","220110","121002","001221",
	"102012","021210","212100","110022","022101","201102"]

static func open(s) -> bool:
	return s.Ember.count(s)==60

static func init(s):
	if open(s) and not s.fleet.has("orchard"):
		s.fleet.orchard = {"done":0,"trees":[],"grafts":[],"book":0}

static func count(s) -> int:
	return s.fleet.orchard.done if s.fleet.has("orchard") else 0

static func active(s) -> bool:
	return s.fleet.has("orchard") and s.fleet.orchard.trees.size()>count(s)

static func row(s) -> int:
	return mini(11,count(s)/6)

static func climate(n: int) -> int:
	return int(SOIL[n/6][n%6])

static func varieties(s) -> int:
	var found := 0
	for i in 9:
		if s.fleet.orchard.book & (1<<i): found += 1
	return found

static func capacity(s) -> int:
	return 2+varieties(s)/3

static func fits(s) -> bool:
	var o: Dictionary = s.fleet.orchard
	return o.trees.size()<mini((row(s)+1)*6,o.done+capacity(s))

static func stock(s,k: int) -> int:
	return 2-s.fleet.orchard.trees.slice(row(s)*6).count(k)

static func speed(s,k: int) -> float:
	return s.Rime.ratio(s)*32./TEETH[k]

static func turns(n: int,k: int) -> float:
	return [6.2,5.1,4.2][k]*(1.+.07*(n/18))*(.79 if climate(n)==k else 1.)

static func demand(s,n: int,k: int) -> float:
	return [11.,16.,22.][climate(n)]*speed(s,k)*(1.+.05*(n/24))

static func relief(n: int,pollen: int) -> int:
	return 0 if pollen<0 else (43 if climate(n)==pollen else 25)

# A ripe crown supplies one counterweight. Capture the fruit colour
# when picked so later grafts cannot change a weight already in transit.
static func fruit(s,n: int) -> int:
	var o: Dictionary = s.fleet.orchard
	return o.grafts[n] if o.grafts[n]>=0 else o.trees[n]

static func weight(s,n: int) -> int:
	return s.fleet.orchard.get("weights",{}).get(n,Vector2i(-1,-1)).y

# A jewel can travel either way along this row. Its destination
# retains the jewel, even after its one growth cycle of assistance.
static func destination(s,n: int) -> int:
	var weights: Dictionary = s.fleet.orchard.get("weights",{})
	for i in range(n/6*6,(n/6+1)*6):
		if weights.has(i) and weights[i].x==n: return i
	return -1

static func picked(s,n: int) -> bool:
	return destination(s,n)>=0

static func reduction(n: int,k: int) -> int:
	return 0 if k<0 else 40 if climate(n)==k else 20

static func waiting(s,i: int) -> bool:
	return i>count(s) and i<s.fleet.orchard.trees.size() and weight(s,i)<0

static func returning(s,i: int) -> bool:
	var n := count(s)
	return n>=12 and i>=n/6*6 and i<n and weight(s,i)<0

static func ripe(s) -> bool:
	var n := count(s)
	if not active(s) or progress(s)<RIPEN-1.e-8 or picked(s,n): return false
	for i in range(n/6*6,s.fleet.orchard.trees.size()):
		if waiting(s,i) or returning(s,i): return true
	return false

static func send(s,n: int,i: int) -> bool:
	if n!=count(s) or not ripe(s) or not (waiting(s,i) or returning(s,i)): return false
	var o: Dictionary = s.fleet.orchard
	if not o.has("weights"): o.weights = {}
	o.weights[i] = Vector2i(n,fruit(s,n))
	o.erase("reserved")
	if i<n: s.Honey.tune(s)
	return true

static func load_at(s) -> float:
	var o: Dictionary = s.fleet.orchard
	var n: int = o.done
	var pollen: int = o.grafts[n]
	var target := destination(s,n)
	var assist := reduction(target,weight(s,target)) if target>=0 and target<n else 0
	return (1.-assist*.01)*demand(s,n,o.trees[n])*((100-relief(n,pollen))/100.)*(1.-reduction(n,weight(s,n))*.01)

static func forecast(s,n: int,k: int) -> Vector3:
	var v: Vector3 = s.Delta.output(s,demand(s,n,k))
	return Vector3(v.x,v.y,60.*turns(n,k)/maxf(.001,v.z*speed(s,k)))

# Set the growth cam once at handoff. Changing a live graft can alter
# torque and fruit colour, never the travel already assigned to the shaft.
const BLOOM := 35
const POLISHED := 50
const RIPEN := .6

# Award a colour when a paired mould actually engages, never while a
# refundable tree is waiting. A positive stamp identifies its first row.
static func stamp(s,k: int) -> int:
	return s.fleet.orchard.get("stamps",{}).get(k,0)

static func automatic(s,k: int) -> bool:
	return bool(s.fleet.orchard.get("auto",0)&(1<<k))

static func toggle(s,k: int) -> bool:
	if k not in range(3) or stamp(s,k)!=-1 or count(s)>=SIZE: return false
	var o: Dictionary = s.fleet.orchard
	o.auto = o.get("auto",0)^(1<<k)
	if progress(s)>=RIPEN-1.e-8: o.passed = true
	return true

static func early(s) -> bool:
	if not active(s) or progress(s)>=RIPEN-1.e-8: return false
	return stamp(s,fruit(s,count(s)))!=0 and planned_pair(s)>=0

static func reserve(s,source: int,dest: int) -> bool:
	if count(s)!=source or not early(s) or not waiting(s,dest): return false
	if not paired(s,dest,fruit(s,source)): return false
	var o: Dictionary = s.fleet.orchard
	if o.get("reserved",-1)==dest: o.erase("reserved")
	else: o.reserved = dest
	return true

static func trip(s) -> float:
	if not active(s): return INF
	var o: Dictionary = s.fleet.orchard
	# The same stop must be visible both before and after the motor
	# step. Pass the cam even when no matching ring is available.
	if o.has("passed") or (not o.has("reserved") and not o.get("auto",0)): return INF
	var h: Dictionary = s.fleet.hive
	return lerpf(h.start,h.stop,RIPEN)

static func harvest(s):
	var o: Dictionary = s.fleet.orchard
	o.passed = true
	var cut := o.has("reserved")
	if not cut and not automatic(s,fruit(s,o.done)): return
	var dest: int = o.get("reserved",planned_pair(s))
	if not send(s,o.done,dest): return
	o.delivery = dest
	if cut:
		if not o.has("polished"): o.polished = {}
		o.polished[dest] = true

static func saving(s,i: int) -> int:
	return POLISHED if s.fleet.orchard.get("polished",{}).has(i) else BLOOM

static func paired(s,i: int,opal: int) -> bool:
	return opal>=0 and i>=0 and i<s.fleet.orchard.grafts.size() and s.fleet.orchard.grafts[i]==opal

static func bloom_target(s) -> int:
	return planned_pair(s) if ripe(s) else -1

# Before the opal ripens the player can still change its colour.
static func planned_pair(s) -> int:
	if not active(s) or picked(s,count(s)): return -1
	var n := count(s)
	var k := fruit(s,n)
	var best := -1
	for i in range(n+1,s.fleet.orchard.trees.size()):
		if waiting(s,i) and paired(s,i,k):
			if best<0 or reduction(i,k)>reduction(best,k): best = i
	return best

# If no graft pairing is available, show the best climate on a
# waiting gear. A full queue of occupied rings can still help now.
static func opal_target(s) -> int:
	if not ripe(s): return -1
	var pair := bloom_target(s)
	if pair>=0: return pair
	var n := count(s)
	var k := fruit(s,n)
	var best := -1
	for i in range(n/6*6,s.fleet.orchard.trees.size()):
		if not waiting(s,i) and not returning(s,i): continue
		if best<0 or (i>n and best<n) or reduction(i,k)>reduction(best,k): best = i
	return best

static func blooming(s) -> bool:
	if not active(s): return false
	var n := count(s)
	var k: int = s.fleet.orchard.trees[n]
	var h: Dictionary = s.fleet.hive
	return is_equal_approx((h.stop-h.start)*speed(s,k),TAU*turns(n,k)*(1.-.01*saving(s,n)))

static func plan(s):
	var h: Dictionary = s.fleet.hive
	var n := count(s)
	var k: int = s.fleet.orchard.trees[n]
	h.travel = s.Honey.travel(s)
	h.anchor = s.shafts[4]
	h.start = h.travel
	var cam := 1.
	var color := weight(s,n)
	if paired(s,n,color):
		cam -= .01*saving(s,n)
		var o: Dictionary = s.fleet.orchard
		if not o.has("stamps"): o.stamps = {}
		var first := stamp(s,color)
		if first==0: o.stamps[color] = n/6+1
		elif first!=n/6+1: o.stamps[color] = -1
	h.stop = h.start+TAU*turns(n,k)*cam/speed(s,k)
	s.Honey.tune(s)

static func plant(s,k: int) -> bool:
	if not open(s) or k not in range(3) or s.Honey.pending(s) or s.brass<PRICE[k]: return false
	init(s)
	if not fits(s) or not stock(s,k): return false
	var o: Dictionary = s.fleet.orchard
	s.brass -= PRICE[k]
	o.trees.append(k)
	o.grafts.append(-1)
	if o.trees.size()==o.done+1: plan(s)
	return true

# Pull a shaft through consecutive climate matches. A previous manual
# choice can exhaust a variety, in which case the player picks the substitute.
static func reach(s) -> int:
	if not open(s) or not s.fleet.has("orchard") or s.Honey.pending(s): return 0
	var o: Dictionary = s.fleet.orchard
	var end := mini((row(s)+1)*6,o.done+capacity(s))
	var first: int = o.trees.size()
	if first>=end: return 0
	var left := [stock(s,0),stock(s,1),stock(s,2)]
	for i in range(first,end):
		var k := climate(i)
		if not left[k]: return i-first
		left[k] -= 1
	return end-first

static func guide(s) -> int:
	var length := reach(s)
	if not length or ripe(s): return 0
	var first: int = s.fleet.orchard.trees.size()
	if first%6 and first==count(s): return 0
	while length and cost(first,length)>s.brass: length -= 1
	return length

static func cost(first: int,length: int) -> int:
	var price := 0
	for i in range(first,first+length): price += PRICE[climate(i)]
	return price

static func extend(s,first: int,length: int) -> bool:
	if length<=0 or length>reach(s) or first!=s.fleet.orchard.trees.size(): return false
	if cost(first,length)>s.brass: return false
	for i in range(first,first+length):
		if not plant(s,climate(i)): return false
	return true

static func undo(s) -> bool:
	if not active(s): return false
	var o: Dictionary = s.fleet.orchard
	if o.trees.size()<=o.done+1: return false
	s.brass += PRICE[o.trees.pop_back()]
	o.grafts.pop_back()
	if o.has("weights"): o.weights.erase(o.trees.size())
	if o.has("polished"): o.polished.erase(o.trees.size())
	if o.get("reserved",-1)==o.trees.size(): o.erase("reserved")
	if o.get("delivery",-1)==o.trees.size(): o.erase("delivery")
	return true

static func progress(s) -> float:
	if not active(s): return 0.
	var h: Dictionary = s.fleet.hive
	return clampf((s.Honey.travel(s)-h.start)/(h.stop-h.start),0.,1.)

static func graft_percent(s) -> int:
	return 10 if varieties(s)==9 else 30

static func ready(s) -> bool:
	return active(s) and count(s)>0 and (progress(s)>=graft_percent(s)*.01 or s.Honey.forecast(s,s.Honey.gear(s)).z<=0.)

# Only the first growing tree can draw pollen across the walkway.
static func donor_start(n: int) -> int:
	return maxi(0,n-(6 if n%6==0 else n%6))

# Prefer discoveries until the catalogue is full. Break ties by climate.
static func donor(s) -> int:
	if not ready(s): return -1
	var n := count(s)
	var o: Dictionary = s.fleet.orchard
	if o.grafts[n]>=0:
		if varieties(s)==9 and o.grafts[n]!=climate(n):
			for i in range(donor_start(n),n):
				if o.trees[i]==climate(n): return i
		return -1
	var best := -1
	var score := -1
	for i in range(donor_start(n),n):
		var k: int = o.trees[i]
		var value := int(climate(n)==k)
		if not o.book & (1<<(o.trees[n]*3+k)): value += 2
		if value>score:
			score = value
			best = i
	return best

static func can_spread(s) -> bool:
	if not ready(s) or varieties(s)<9: return false
	var o: Dictionary = s.fleet.orchard
	return o.trees.size()>count(s)+1 and o.grafts.back()<0

# A complete catalogue allows one pollen colour to run through the
# planted queue. Preserve previously chosen grafts and picked opals.
static func span(s,a: int,b: int) -> Array:
	var n := count(s)
	if not ready(s) or a<donor_start(n) or a>=n or b<=n or varieties(s)!=9: return []
	var o: Dictionary = s.fleet.orchard
	if b>=o.trees.size() or b/6!=n/6 or o.grafts[b]>=0: return []
	var ids := []
	for i in range(n,b+1):
		if o.grafts[i]<0: ids.append(i)
	return ids

static func spread(s,a: int,b: int) -> int:
	var ids := span(s,a,b)
	if ids.is_empty(): return 0
	var o: Dictionary = s.fleet.orchard
	for i in ids: o.grafts[i] = o.trees[a]
	if ids.front()==count(s): s.Honey.tune(s)
	return ids.size()

# Mature trees can be grafted again. The catalogue records discoveries,
# so the last six trees are sufficient to fill any missing entry.
static func can_graft(s,a: int,b: int) -> bool:
	if not open(s) or a<0 or b<0 or a==b or a>=count(s) or b>count(s): return false
	if b==count(s):
		if not ready(s) or a<donor_start(b): return false
	elif a/6!=b/6: return false
	return s.fleet.orchard.grafts[b]!=s.fleet.orchard.trees[a]

# Visible mature pairs can fill the book even while the drive is idle.
static func missing_pair(s) -> Vector2i:
	var o: Dictionary = s.fleet.orchard
	for a in range(row(s)*6,count(s)):
		for b in range(row(s)*6,count(s)):
			if a!=b and not o.book & (1<<(o.trees[b]*3+o.trees[a])) and can_graft(s,a,b):
				return Vector2i(a,b)
	return Vector2i(-1,-1)

# One gesture for the field arrows, survey and guided replay. A ripe
# opal takes precedence, then a live graft, then the next planting.
# Mature crosses fill gaps in the catalogue while the queue is full.
static func graft_hint(s) -> Vector2i:
	var none := Vector2i(-1,-1)
	if ripe(s): return none
	var a := donor(s)
	if a>=0:
		var o: Dictionary = s.fleet.orchard
		# Keep a useful fruit colour until delivery. The grower can still
		# match the climate afterwards without recolouring the picked opal.
		if o.has("reserved"): return none
		if o.grafts[o.done]>=0 and planned_pair(s)>=0 and s.Honey.forecast(s,s.Honey.gear(s)).z>0.:
			var replace := false
			for i in range(o.done+1,o.trees.size()):
				if waiting(s,i) and paired(s,i,o.trees[a]): replace = true
			if not replace: return none
		var line: bool = o.grafts[o.done]<0 and can_spread(s)
		return Vector2i(a,o.trees.size()-1 if line else o.done)
	if fits(s) or varieties(s)==9: return none
	return missing_pair(s)

static func graft(s,a: int,b: int) -> bool:
	if not can_graft(s,a,b): return false
	var o: Dictionary = s.fleet.orchard
	var k: int = o.trees[a]
	o.grafts[b] = k
	o.book |= 1<<(o.trees[b]*3+k)
	if b==o.done:
		o.erase("reserved")
		s.Honey.tune(s)
	return true

# The last six rows supply the six cloths of the first loom bay.
# A tree can supply fibre after its first growth stroke. Only committed
# gears qualify, so refunding the queue cannot refund a harvested tree.
const SILK_ROW := 6
const TWIST := 0
const WAX := 1

static func cloth(s) -> int:
	return row(s)-SILK_ROW if open(s) and count(s)<SIZE else -1

static func dyes(s,index: int) -> Vector2i:
	return s.fleet.get("orchard",{}).get("silk",{}).get(index,Vector2i(-1,-1))

static func fibre(s,id: int) -> int:
	var n := count(s)
	if cloth(s)<0 or id<row(s)*6 or id>n: return -1
	if id==n and (not active(s) or progress(s)<.30): return -1
	return s.fleet.orchard.trees[id]

static func prepare(s,index: int,tool: int,id: int) -> bool:
	if index<0 or index!=cloth(s) or tool not in [TWIST,WAX]: return false
	var k := fibre(s,id)
	if k<0: return false
	var pair := preview_dyes(dyes(s,index),tool,k)
	var o: Dictionary = s.fleet.orchard
	if not o.has("silk"): o.silk = {}
	o.silk[index] = pair
	return true

static func preview_dyes(pair: Vector2i,tool: int,k: int) -> Vector2i:
	if pair[1-tool]==k: pair[1-tool] = pair[tool]
	pair[tool] = -1 if pair[tool]==k else k
	return pair

static func silk_hint(s) -> Vector2i:
	var index := cloth(s)
	if index>=0:
		var pair := dyes(s,index)
		if pair.x<0 or pair.y<0:
			for i in range(row(s)*6,count(s)+1):
				var k := fibre(s,i)
				if k>=0 and k!=pair.x and k!=pair.y:
					# Save wax for the highest-torque yarn unless the
					# player already assigned Night to the other reel.
					if k==2 and pair.y<0: return Vector2i(WAX,i)
					if pair.x<0: return Vector2i(TWIST,i)
					if pair.x==2: return Vector2i(WAX,i)
	return Vector2i(-1,-1)

static func finish(s):
	s.fleet.orchard.erase("reserved")
	s.fleet.orchard.erase("passed")
	s.fleet.orchard.erase("delivery")
	s.fleet.orchard.done += 1
	if active(s): plan(s)
	else: s.Honey.tune(s)
