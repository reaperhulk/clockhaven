extends RefCounted
## Two pumps share the pinion on each aqueduct shaft. The inlet gears
## spin continuously, while a separate clutch meters each watering lift.
const SIZE := 30
const TEETH := [24,32,40]
const PRICE := [44000000,72000000,104000000]
const FLOWER := ["Flax","Iris","Lotus"]
const LOAD := [5.,11.,18.]
const TURNS := [3.25,3.5,3.75]
const SEED := 12000000
const GOLD_FIRST := 10
const GOLD_REWARD := 36000000
const RETURN_RELIEF := .32
const SHARE_RELIEF := .38

static func open(s) -> bool:
	return s.Dial.count(s)==s.Dial.SIZE

static func starting_water(s,n: int) -> Array:
	return [1,1] if n<SIZE and n%5==0 and s.Dial.inlet_open(s,n/5) else [0,0]

static func init(s):
	if not open(s) or s.fleet.has("rain"): return
	var beds := []
	beds.resize(SIZE)
	beds.fill(0)
	s.fleet.rain = {"done":0,"beds":beds,"kits":[],"pump":[-1,-1],"angles":[0.,0.],
		"water":starting_water(s,0),"reuse":[false,false],"park":-1,"load":0.}

static func count(s) -> int:
	return s.fleet.rain.done if s.fleet.has("rain") else 0

static func bay(s) -> int:
	return mini(5,count(s)/5)

static func fitted(s) -> bool:
	return s.fleet.has("rain") and count(s)<s.fleet.rain.kits.size()

static func active(s) -> bool:
	return s.fleet.has("rain") and s.fleet.rain.load>0.

static func kind(n: int,id: int) -> int:
	return (n+id%3+id/3*(1+n%2))%3

static func turns(n: int,id: int) -> float:
	return TURNS[kind(n,id)]*(1.+.05*(n/5))

static func terrain(n: int) -> int:
	return (n/5+n%5)%3

# Each terrace asks for a different range on the same terrain.
# Test the settled forecast printed on the card, including incoming water.
static func gold_low(n: int) -> int:
	if n<GOLD_FIRST or n>=SIZE: return 0
	return 6-terrain(n)+[0,1,2,1][n/5-2]

static func gold_mask(s,n: int) -> int:
	return s.fleet.rain.get("gilded",{}).get(n,0)

# Five stations feed the first five towers on each ridge. Their
# common overflow feeds the sixth only once all five pairs bloom.
static func supplies(s,tower: int) -> bool:
	if not s.fleet.has("rain"): return false
	# The first completed pair per terrace also primes an opening tower.
	if tower in range(1,5):
		for slot in 5:
			if supplies(s,(tower+1)*6+slot): return true
		return false
	if tower<12 or tower>=36: return false
	var first := tower/6*5
	for i in 5:
		if tower%6!=5 and tower%6!=i: continue
		var mask := gold_mask(s,first+i)
		if not mask or (s.fleet.rain.beds[first+i]&mask)!=mask: return false
	return true

static func ridge_gold(s,ridge: int) -> int:
	if ridge not in range(2,6): return 0
	var earned := 0
	for slot in 5:
		if supplies(s,ridge*6+slot): earned += 1
	return earned

static func full_ridge(s,tower: int) -> bool:
	return tower>=12 and tower<36 and supplies(s,tower/6*6+5)

static func bonus_fills(s,tower: int) -> int:
	return int(supplies(s,tower))+int(full_ridge(s,tower))

static func first_fill(s) -> int:
	for tower in range(1,5):
		if supplies(s,tower): return tower+1
	return 0

static func extra_fills(s) -> int:
	var total := 0
	for tower in range(1,36):
		total += bonus_fills(s,tower)
	return total

static func gold_available(s) -> bool:
	var n := count(s)
	if not gold_low(n) or gold_mask(s,n): return false
	var r: Dictionary = s.fleet.rain
	var used: int = r.beds[n]
	for id in r.pump:
		if id>=0: used |= 1<<id
	return (used&7)!=7 and (used&56)!=56

static func in_range(n: int,rpm: float) -> bool:
	var low := gold_low(n)
	var hundredths := roundi(rpm*100.)
	return low>0 and hundredths>=low*100 and hundredths<=(low+1)*100

static func gold_label(n: int) -> String:
	var low := gold_low(n)
	return "%d–%d rpm"%[low,low+1]

static func pressure(n: int,id: int) -> float:
	# Ridge, meadow and marsh have different lift heights.
	return LOAD[kind(n,id)]*[.6,1.,1.45][terrain(n)]

static func gain(s,k: int) -> float:
	return s.Rime.ratio(s)*float(TEETH[k])/(64-TEETH[k])

static func price(s,k: int) -> int:
	return PRICE[k] - (PRICE[s.fleet.rain.kits.back()] if fitted(s) else 0)

static func fit(s,k: int) -> bool:
	if not open(s) or k not in range(3) or count(s)>=SIZE: return false
	init(s)
	var r: Dictionary = s.fleet.rain
	if r.pump!=[-1,-1]: return false
	var cost := price(s,k)
	if cost==0 or s.brass<cost: return false
	if fitted(s): r.kits.pop_back()
	r.kits.append(k)
	s.brass -= cost
	return true

static func running(s,j: int) -> bool:
	var r: Dictionary = s.fleet.rain
	return r.pump[j]>=0 and r.park!=j

static func lift(s,j: int) -> float:
	var r: Dictionary = s.fleet.rain
	var angle: float = r.angles[j]
	if running(s,j):
		angle += (s.Honey.travel(s)-s.fleet.hive.start)*gain(s,r.kits.back())
	return angle

static func fraction(s,j: int) -> float:
	var id: int = s.fleet.rain.pump[j]
	if id<0: return 0.
	return clampf(lift(s,j)/(TAU*turns(count(s),id)),0.,1.)

static func load_at(s) -> float:
	return s.fleet.rain.load

static func collect(s):
	var r: Dictionary = s.fleet.rain
	var h: Dictionary = s.fleet.hive
	for j in 2: r.angles[j] = lift(s,j)
	h.travel = s.Honey.travel(s)
	h.anchor = s.shafts[4]
	h.start = h.travel

# The same measure of water can help this pump or be saved for the
# opposite bank on completion. An open return follows the bed, even
# if the pump is braked and resumed.
static func returning(s,j: int) -> bool:
	return bool(s.fleet.rain.get("returns",0) & (1<<j))

# A growing bed can spend its one measure before the lift finishes.
static func sent(s,j: int) -> bool:
	return bool(s.fleet.rain.get("sent",0) & (1<<j))

static func assisted(s,j: int) -> bool:
	return bool(s.fleet.rain.get("assist",0) & (1<<j))

# A single crossover pipe links the two pumps. The donor spends
# its runoff. The charge stays with the receiving lift until it ends.
const VALVE := .30

static func valve(s) -> int:
	return s.fleet.get("rain",{}).get("valve",-1)

static func can_route(s,id: int) -> bool:
	if id not in range(6) or not active(s) or count(s)<2 or not queue_open(s): return false
	var j := id/3
	if s.fleet.rain.pump[j]!=id or not running(s,j) or not running(s,1-j): return false
	if sent(s,j) or returning(s,j) or s.fleet.rain.get("assist",0): return false
	if valve(s)>=0: return false
	# Both clutches must still be engaged when the cam opens. Separate
	# starts can leave the other bed only a fraction of a turn from done.
	var other: int = s.fleet.rain.pump[1-j]
	var needed := TAU*turns(count(s),id)*VALVE-lift(s,j)
	return needed<TAU*turns(count(s),other)-lift(s,1-j)-.0000001

# Prefer helping the more heavily loaded pump. Compare actual demands
# so previous deliveries count, including a tank primed on only one side.
static func donor_bank(s) -> int:
	if not active(s): return -1
	var r: Dictionary = s.fleet.rain
	var bank := -1
	for j in 2:
		if can_route(s,r.pump[j]) and (bank<0 or demand(s,j)<demand(s,bank)): bank = j
	return bank

static func can_share(s,id: int) -> bool:
	return can_route(s,id) and fraction(s,id/3)>=VALVE

static func route(s,id: int) -> bool:
	if not can_route(s,id): return false
	if fraction(s,id/3)>=VALVE: return share(s,id)
	collect(s)
	s.fleet.rain.valve = id
	plan(s)
	return true

static func cancel_valve(s,id: int) -> bool:
	if id<0 or valve(s)!=id: return false
	collect(s)
	s.fleet.rain.erase("valve")
	plan(s)
	return true

static func share(s,id: int) -> bool:
	if not can_share(s,id): return false
	collect(s)
	var r: Dictionary = s.fleet.rain
	r.sent = r.get("sent",0) | (1<<(id/3))
	r.assist = 1<<(1-id/3)
	plan(s)
	return true

static func can_return(s,id: int) -> bool:
	if id not in range(6) or not active(s): return false
	var j := id/3
	return s.fleet.rain.pump[j]==id and running(s,j) and not returning(s,j) and not sent(s,j) and fraction(s,j)>=.5

static func demand(s,j: int) -> float:
	var r: Dictionary = s.fleet.rain
	var base := pressure(r.done,r.pump[j])*gain(s,r.kits.back())
	if assisted(s,j): base *= 1.-SHARE_RELIEF
	return base*(.62 if r.reuse[j] else 1.)*(1.-RETURN_RELIEF if returning(s,j) else 1.)

# Show what could still use the next measure. A lift already under
# way may finish before this one, so only promise unopened beds.
static func reserve_for(s,j: int) -> int:
	var r: Dictionary = s.fleet.rain
	var other := 1-j
	var best := -1
	var remaining := 0
	for id in range(3*other,3*other+3):
		if id==r.pump[other] or r.beds[r.done] & (1<<id): continue
		remaining += 1
		best = maxi(best,kind(r.done,id))
	return best if remaining>r.water[j] else -1

# Prefer returning spare water. A gold flower supplies a separate drop
# even if its normal runoff goes back into the pump.
static func return_bank(s) -> int:
	if not active(s): return -1
	var r: Dictionary = s.fleet.rain
	var best := -1
	for j in 2:
		var id: int = r.pump[j]
		if not can_return(s,id): continue
		if automatic(s) and reserve_for(s,j)>=0 and not (gold_mask(s,r.done) & (1<<id)): continue
		if best<0 or demand(s,j)>demand(s,best): best = j
	return best

static func return_flow(s,id: int) -> bool:
	if not can_return(s,id): return false
	var r: Dictionary = s.fleet.rain
	collect(s)
	r.returns = r.get("returns",0) | (1<<(id/3))
	plan(s)
	return true

static func plan(s):
	var r: Dictionary = s.fleet.rain
	var h: Dictionary = s.fleet.hive
	if r.park>=0 and r.pump[1-r.park]<0: r.park = -1
	var torque := 0.
	var distance := INF
	for j in 2:
		if not running(s,j): continue
		var id: int = r.pump[j]
		var ratio := gain(s,r.kits.back())
		torque += demand(s,j)
		distance = minf(distance,(TAU*turns(r.done,id)-r.angles[j])/ratio)
	var donor := valve(s)
	if donor>=0:
		var gap: float = TAU*turns(r.done,donor)*VALVE-r.angles[donor/3]
		distance = minf(distance,gap/gain(s,r.kits.back()))
	r.load = torque
	h.stop = h.start+distance if torque else h.start
	s.Honey.tune(s)

# Station eleven also unlocks automatic runoff for players who skip training.
# Teach the inlet valves before a pump starts. Redirecting a running
# pump still gives immediate relief, but does not teach the next launch.
static func automatic(s) -> bool:
	return count(s)>=10 or (s.fleet.has("rain") and s.fleet.rain.get("primed",0)==3)

static func lesson_bank(s) -> int:
	if not fitted(s) or automatic(s): return -1
	var r: Dictionary = s.fleet.rain
	for j in 2:
		if r.get("primed",0) & (1<<j) or r.pump[j]>=0 or not r.water[1-j]: continue
		if ((r.beds[r.done]>>(3*j)) & 7)!=7: return j
	return -1

static func with_runoff(s,id: int,prime: bool) -> bool:
	return (prime or automatic(s)) and s.fleet.rain.water[1-id/3]>0

# Plan a single lift after both clutches open. A bed that spends its
# water on return or crossflow no longer supplies the next bank.
static func next_water(s,id: int,spend := -1) -> bool:
	if not automatic(s): return false
	var other := 1-id/3
	var r: Dictionary = s.fleet.rain
	if r.water[other]>0: return true
	if r.pump[other]<0: return false
	if gold_mask(s,r.done) & (1<<r.pump[other]): return true
	return other!=spend and valve(s)!=r.pump[other] and not sent(s,other) and not returning(s,other)

# Launch torque, capacity and pump rpm, followed by seconds until both
# clutches are free. A slower flower keeps the water it started with.
static func compare(s,id: int,k: int,other := -1,spend := -1) -> Vector4:
	var n := count(s)
	var ratio := gain(s,k)
	var first := pressure(n,id)*(1.-SHARE_RELIEF if next_water(s,id,spend) else 1.)
	var second := 0.
	var a := turns(n,id)
	var b := a
	if other>=0:
		second = pressure(n,other)*(1.-SHARE_RELIEF if next_water(s,other,spend) else 1.)
		b = turns(n,other)
	var v := forecast(s,(first+second)*ratio-load_at(s))
	var rpm := v.z*ratio
	var seconds := minf(a,b)*60./rpm if rpm>0. else INF
	if a!=b and rpm>0.:
		var remaining := first if a>b else second
		var after := forecast(s,remaining*ratio-load_at(s)).z*ratio
		seconds += absf(a-b)*60./after if after>0. else INF
	return Vector4(v.x,v.y,rpm,seconds)

# Water each remaining bed in screen order, lower bank first. Stored
# water is local to this projection. Pumps stay in the same gear set.
static func solo_time(s,k: int) -> float:
	var n := count(s)
	if n>=SIZE or active(s) or not s.fleet.has("rain"): return INF
	var r: Dictionary = s.fleet.rain
	return remaining_time(s,k,r.beds[n],r.water.duplicate())

static func remaining_time(s,k: int,done: int,water: Array) -> float:
	var n := count(s)
	var ratio := gain(s,k)
	var seconds := 0.
	# A queued solo lift gets first use of the available water.
	var first: int = s.fleet.rain.get("single",-1)
	for slot in range(-1,6):
		var id := first if slot<0 else slot
		if id<0 or (done & (1<<id)): continue
		done |= 1<<id
		var j := id/3
		var load := pressure(n,id)*ratio
		if automatic(s) and water[1-j]>0:
			load *= 1.-SHARE_RELIEF
			water[1-j] -= 1
		var rpm := forecast(s,load-load_at(s)).z*ratio
		if rpm<=0.: return INF
		seconds += turns(n,id)*60./rpm
		water[j] = mini(3,water[j]+1)
	return seconds

# Extra seconds on later solo lifts if this bloom returns its water.
# A gold drop is paid in both cases, even when the tank is nearly full.
static func runoff_cost(s,id: int) -> float:
	var n := count(s)
	if not automatic(s) or not can_return(s,id): return 0.
	var r: Dictionary = s.fleet.rain
	var j := id/3
	if r.pump[1-j]>=0 or reserve_for(s,j)<0: return 0.
	var water: Array = r.water.duplicate()
	if gold_mask(s,n) & (1<<id): water[j] = mini(3,water[j]+1)
	if water[j]==3: return 0.
	var done: int = r.beds[n] | (1<<id)
	var dry := remaining_time(s,r.kits.back(),done,water.duplicate())
	water[j] += 1
	var wet := remaining_time(s,r.kits.back(),done,water)
	return dry-wet if is_finite(wet) else INF

static func return_gain(s,id: int,rpm: float,after: float) -> float:
	if rpm<=0. or after<=0.: return 0.
	var left := turns(count(s),id)*(1.-fraction(s,id/3))
	return left*60./gain(s,s.fleet.rain.kits.back())*(1./rpm-1./after)

static func blocked(s,spend := -1) -> bool:
	var r: Dictionary = s.fleet.rain
	if not r.has("pair"): return false
	return not is_finite(compare(s,r.pair[0],r.kits.back(),r.pair[1],spend).w)

static func preview(s,id: int,prime := false) -> Vector3:
	var r: Dictionary = s.fleet.rain
	var recycled := with_runoff(s,id,prime)
	var extra := pressure(r.done,id)*gain(s,r.kits.back())*(.62 if recycled else 1.)
	return forecast(s,extra)

# Use the same governor choices as tune() without changing the coupling.
static func forecast(s,extra: float) -> Vector3:
	var best: Vector3 = s.Honey.forecast(s,s.Honey.gear(s),extra)
	if not s.couplings[4]: return Vector3(best.x,0.,0.)
	if s.Honey.shifting(s) and s.couplings[4]:
		for k in 3:
			var test: Vector3 = s.Honey.forecast(s,k,extra)
			if test.z>best.z: best = test
	return best

static func queue_open(s) -> bool:
	return count(s)>=5 or s.fleet.get("rain",{}).get("trained",false)

# Equal turns give the two clutches a common stop. Teach the queue
# with the lightest matching lift that the current gears can drive.
static func lesson(s) -> Vector2i:
	if not active(s) or queue_open(s) or s.fleet.rain.has("pair"): return Vector2i(-1,-1)
	var n := count(s)
	for crop in 3:
		var a := posmod(crop-n,3)
		var b := 3+posmod(crop-n-1-n%2,3)
		if not pairing(s,a,b): return Vector2i(a,b)
	return Vector2i(-1,-1)

# Reserve one bed on either bank for the next time both clutches open.
static func solo_warning(s,id: int) -> String:
	if not queue_open(s): return "Unlock queues with a matching pair first"
	if not active(s) or not fitted(s): return "Drag the pump to the bed to start now"
	var r: Dictionary = s.fleet.rain
	if id not in range(6) or (r.beds[r.done] & (1<<id)) or id in r.pump: return "Choose an empty bed"
	if s.brass<SEED: return "Need 12M brass for one bed"
	if not is_finite(compare(s,id,r.kits.back()).w): return "Lift would stall   •   Try a lighter bed"
	return ""

static func reserve(s,id: int) -> bool:
	if solo_warning(s,id): return false
	var r: Dictionary = s.fleet.rain
	r.erase("pair")
	r.single = id
	return true

# Store only bed ids. A return or gear change can invalidate the forecast
# before the last clutch opens, so repeat every check at the handoff.
static func pairing(s,a: int,b: int) -> String:
	if not fitted(s): return "Fit pump gears first"
	if a not in range(6) or b not in range(6) or a/3==b/3: return "Choose one bed on each bank"
	var r: Dictionary = s.fleet.rain
	for id in [a,b]:
		if r.beds[r.done] & (1<<id) or id in r.pump: return "Choose two empty beds"
	if active(s) and not queue_open(s) and kind(r.done,a)!=kind(r.done,b):
		return "Queue matching flowers first   •   Or wait for both pumps"
	if s.Honey.pending(s): return "Wait for the bee to finish"
	if s.brass<2*SEED: return "Need 24M brass for both beds"
	if not is_finite(compare(s,a,r.kits.back(),b).w): return "Pair would stall   •   Choose a lighter bed or reduce speed"
	return ""

static func connect_beds(s,a: int,b: int) -> bool:
	if pairing(s,a,b): return false
	var r: Dictionary = s.fleet.rain
	var beds := [mini(a,b),maxi(a,b)]
	if active(s):
		r.erase("single")
		r.pair = beds
		return true
	# A reservation cannot lock in its forecast. Check it at engagement.
	if gold_available(s) and in_range(r.done,compare(s,a,r.kits.back(),b).z):
		if not r.has("gilded"): r.gilded = {}
		r.gilded[r.done] = (1<<a)|(1<<b)
	# Apply both bank loads before the governor chooses a ratio.
	collect(s)
	for j in 2:
		r.pump[j] = beds[j]
		r.reuse[j] = with_runoff(s,beds[j],false)
		if r.reuse[j]: r.water[1-j] -= 1
	s.brass -= 2*SEED
	plan(s)
	return true

static func feed(s,id: int,prime := false) -> bool:
	if not fitted(s) or id not in range(6) or s.Honey.pending(s) or s.brass<SEED: return false
	var r: Dictionary = s.fleet.rain
	var j := id/3
	if r.pump[j]>=0 or r.beds[r.done] & (1<<id): return false
	# Apply the saved water before engaging, so a heavy pair never
	# sees an unassisted load or an intermediate governor shift.
	var recycled := with_runoff(s,id,prime)
	if prime and not recycled: return false
	collect(s)
	if id==r.get("single",-1): r.erase("single")
	if id in r.get("pair",[]): r.erase("pair")
	r.pump[j] = id
	s.brass -= SEED
	if recycled:
		r.water[1-j] -= 1
		r.reuse[j] = true
		if prime and not automatic(s): r.primed = r.get("primed",0) | (1<<j)
	plan(s)
	return true

static func brake(s,j: int) -> bool:
	if j not in range(2) or not active(s): return false
	var r: Dictionary = s.fleet.rain
	if r.pump[0]<0 or r.pump[1]<0: return false
	collect(s)
	# A brake breaks the common travel the reservation depends on.
	r.erase("valve")
	r.park = -1 if r.park==j else j
	plan(s)
	return true

static func divert(s,j: int) -> bool:
	if j not in range(2) or not active(s): return false
	var r: Dictionary = s.fleet.rain
	if r.water[j]<=0 or r.reuse[1-j] or r.pump[1-j]<0: return false
	collect(s)
	r.water[j] -= 1
	r.reuse[1-j] = true
	plan(s)
	return true

static func finish(s):
	collect(s)
	var r: Dictionary = s.fleet.rain
	var donor := valve(s)
	if donor>=0 and r.angles[donor/3]>=TAU*turns(r.done,donor)*VALVE-.0000001:
		r.erase("valve")
		r.sent = r.get("sent",0) | (1<<(donor/3))
		r.assist = 1<<(1-donor/3)
	for j in 2:
		if not running(s,j): continue
		var id: int = r.pump[j]
		if r.angles[j]<TAU*turns(r.done,id)-.0000001: continue
		r.beds[r.done] |= 1<<id
		var gold := gold_mask(s,r.done)
		if gold & (1<<id):
			# Each gold bloom collects an extra measure even after a return.
			r.water[j] = mini(3,r.water[j]+1)
			if (r.beds[r.done] & gold)==gold: s.brass += GOLD_REWARD
		if returning(s,j): r.returns &= ~(1<<j)
		elif sent(s,j): r.sent &= ~(1<<j)
		else: r.water[j] = mini(3,r.water[j]+1)
		if assisted(s,j): r.assist = 0
		r.pump[j] = -1
		r.angles[j] = 0.
		r.reuse[j] = false
	if r.beds[r.done]==63:
		r.done += 1
		r.water = starting_water(s,r.done)
	if r.has("single") and r.pump==[-1,-1]:
		var next: int = r.single
		r.erase("single")
		r.load = 0.
		if fitted(s) and preview(s,next).z>0. and feed(s,next): return
	if r.has("pair") and r.pump==[-1,-1]:
		var beds: Array = r.pair
		r.erase("pair")
		r.load = 0.
		if connect_beds(s,beds[0],beds[1]):
			if r.done<5 and kind(r.done,beds[0])==kind(r.done,beds[1]): r.trained = true
			return
	plan(s)
