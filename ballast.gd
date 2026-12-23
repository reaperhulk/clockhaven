extends RefCounted
## Paired 32T screws have identical leads and opposite rotation.
## Carrier values are the torque relieved at the descending screw.
const SIZE := 36
const ORE := [0,4,9,15,20]
const LEAD := .56
const COST := 18000000

static func open(s) -> bool:
	return s.Rain.count(s)==s.Rain.SIZE

static func init(s):
	if not open(s) or s.fleet.has("ballast"): return
	s.fleet.ballast = {"done":0,"picks":[],"queue":[],"load":0.}

static func count(s) -> int:
	return s.fleet.ballast.done if s.fleet.has("ballast") else 0

static func bay(s) -> int:
	return mini(SIZE-1,count(s)/5)

static func active(s) -> bool:
	return s.fleet.has("ballast") and s.fleet.ballast.load>0.

static func turns(n: int,j: int) -> float:
	return .85+.75*((j+2*n)%5)+.1*(n/6)

static func travel(n: int,j: int) -> float:
	var out := 0.
	for i in j: out += turns(n,i)
	return out

static func weight(n: int,j: int) -> int:
	return 23+(3*j+4*n+n/6)%7+n/6

static func load_for(s,n: int,j: int,k: int) -> float:
	return (weight(n,j)-ORE[k])*s.Rime.ratio(s)

# Even a reserved fill needs enough input torque for its dry start.
static func starting_drive(s,n: int,j: int,k: int) -> Vector3:
	return s.Rain.forecast(s,load_for(s,n,j,k)-s.fleet.ballast.load)

static func arc(s) -> float:
	if not active(s): return 0.
	return (s.Honey.travel(s)-s.fleet.hive.start)*s.Rime.ratio(s)

static func rpm(s) -> float:
	return s.Honey.rpm(s)*s.Rime.ratio(s) if active(s) else 0.

static func position(s,n: int) -> float:
	var j := clampi(count(s)-5*n,0,5)
	return travel(n,j)*TAU+(arc(s) if n==bay(s) else 0.)

static func depth(s) -> int:
	if count(s)<5: return 1
	if count(s)<30: return 3 if s.fleet.ballast.get("rack",false) else 2
	return 5

static func stalled(s) -> bool:
	return active(s) and (not s.couplings[4] or s.Honey.forecast(s,s.Honey.gear(s)).z<=0.)

# The linked workshops and the Goals panel share the same prompts.
static func next_action(s,local_valve := false) -> String:
	if count(s)>=SIZE*5: return "Delivered"
	if not active(s): return "Start tower" if count(s)%5==0 else "Resume lift"
	if stalled(s): return "Restart drive"
	var b: Dictionary = s.fleet.ballast
	if b.picks.size()+b.queue.size()<5 and b.queue.size()<depth(s): return "Stage ore"
	if not b.has("ahead") and b.picks and can_send(s,b.picks[0]): return "Send ahead"
	if not local_valve and can_fill(s): return "Pour water"
	if free_water(s)>0:
		for k in b.queue:
			if eligible(s,k) and not booked(s,k): return "Reserve water"
	return "Lifting"

static func available(s,k: int) -> bool:
	if not open(s) or count(s)>=SIZE*5 or k not in range(5): return false
	init(s)
	var b: Dictionary = s.fleet.ballast
	return not b.picks.has(k) and not b.queue.has(k) and b.queue.size()<depth(s)

static func engage(s):
	var b: Dictionary = s.fleet.ballast
	var h: Dictionary = s.fleet.hive
	h.travel = s.Honey.travel(s)
	h.anchor = s.shafts[4]
	h.start = h.travel
	var j := count(s)%5
	b.load = load_for(s,bay(s),j,b.queue[0])
	h.stop = h.start+turns(bay(s),j)*TAU/s.Rime.ratio(s)
	s.Honey.tune(s)
	var carrier: int = b.queue[0]
	if booked(s,carrier):
		release_charge(s,carrier)
		fill(s)

# Each ridge has its own crew. Gold pairs count towards training but
# only a full terrace changes tank capacity and pressure.
static func training(s) -> int:
	if count(s)<60 or count(s)>=SIZE*5: return 0
	var points: int = s.Rain.ridge_gold(s,bay(s)/6)
	var mask: int = s.fleet.ballast.get("trained",0)
	for k in 5: points += (mask>>k)&1
	return mini(5,points)

static func direct_loading(s) -> bool:
	return training(s)==5

# Trained crews can route a carrier through the cistern.
# Use the same reservation as a shelf tap, including for immediate starts.
static func can_prime(s,k: int) -> bool:
	if not available(s,k) or not direct_loading(s): return false
	if free_water(s)<=0 or s.brass<COST or s.Honey.pending(s): return false
	var j: int = count(s)%5+s.fleet.ballast.queue.size()
	return weight(bay(s),j)-ORE[k]>RELIEF and starting_drive(s,bay(s),j,k).z>0.

static func assign(s,k: int,prime := false) -> bool:
	if prime:
		if not can_prime(s,k): return false
		var b: Dictionary = s.fleet.ballast
		b.bookings = b.get("bookings",0) | (1<<k)
	elif not available(s,k) or s.brass<COST or s.Honey.pending(s): return false
	s.fleet.ballast.queue.append(k)
	s.brass -= COST
	if not active(s): engage(s)
	return true

# Only carriers that have already unloaded can travel ahead. The next
# tower stays disconnected until the final screw travel of this one.
static func can_send(s,k: int) -> bool:
	if not active(s) or bay(s)<1 or bay(s)>=SIZE-1: return false
	var b: Dictionary = s.fleet.ballast
	return b.picks.size()>=3 and b.picks.size()+b.queue.size()==5 and b.picks.has(k)

static func send_ahead(s,k: int) -> bool:
	if not can_send(s,k): return false
	var b: Dictionary = s.fleet.ballast
	if b.get("ahead",-1)==k:
		b.erase("ahead")
		s.brass += COST
	else:
		if not b.has("ahead"):
			if s.brass<COST: return false
			s.brass -= COST
		b.ahead = k
	return true

static func undo(s) -> bool:
	if not active(s) or s.fleet.ballast.queue.size()<2: return false
	var b: Dictionary = s.fleet.ballast
	if b.has("ahead"): send_ahead(s,b.ahead)
	release_charge(s,b.queue.pop_back())
	s.brass += COST
	return true

# Gold pairs add a third fill, complete terraces a fourth. The screw opens four
# metering ports in a quarter turn, including when advancing offline.
const RELIEF := 9.
const PORTS := 4
const STROKE := TAU*.25

# Five connected stations feed a larger ballast chamber on the ridge.
# The float valve always leaves at least 1 N·m on the driving screw.
static func limit(s,n: int) -> float:
	return 16. if s.Rain.full_ridge(s,n) else RELIEF

static func relief(s,n: int,j: int,k: int) -> float:
	return minf(limit(s,n),weight(n,j)-ORE[k]-1.)

static func current_relief(s) -> float:
	var b: Dictionary = s.fleet.ballast
	# A pour in progress retains its calibration across save upgrades.
	if b.has("water"): return b.get("relief",RELIEF)
	return relief(s,bay(s),count(s)%5,b.queue[0])

static func capacity(s,n: int) -> int:
	return clampi(n-4,0,2)+s.Rain.bonus_fills(s,n)

static func reserves(s) -> int:
	if count(s)>=SIZE*5: return 0
	return capacity(s,bay(s))-s.fleet.ballast.get("spent",0)

# A carrier is unique within a tower. Its reservation follows it when
# earlier trips finish, without drawing down the visible tank.
static func booked(s,k: int) -> bool:
	return bool(s.fleet.ballast.get("bookings",0) & (1<<k))

static func free_water(s) -> int:
	var left := reserves(s)
	for k in s.fleet.ballast.queue:
		if booked(s,k): left -= 1
	return left

static func release_charge(s,k: int):
	if not booked(s,k): return
	var b: Dictionary = s.fleet.ballast
	b.bookings &= ~(1<<k)
	if not b.bookings: b.erase("bookings")

static func eligible(s,k: int) -> bool:
	var offset: int = s.fleet.ballast.queue.find(k)
	return offset>0 and reserves(s)>0 and weight(bay(s),count(s)%5+offset)-ORE[k]>RELIEF

static func toggle_charge(s,k: int) -> bool:
	if not eligible(s,k): return false
	if booked(s,k):
		release_charge(s,k)
	elif free_water(s)>0:
		var b: Dictionary = s.fleet.ballast
		b.bookings = b.get("bookings",0) | (1<<k)
	else: return false
	return true

# Estimate a future trip at today's external load. A booked charge
# opens in four steps, with the first sixteenth of a turn running dry.
static func trip_time(s,j: int,k: int,wet: bool) -> float:
	return estimate(s,bay(s),j,k,wet,{})

static func estimate(s,n: int,j: int,k: int,wet: bool,rates: Dictionary) -> float:
	var ratio: float = s.Rime.ratio(s)
	var left := turns(n,j)
	var seconds := 0.
	var offset := relief(s,n,j,k) if wet else 0.
	for i in (PORTS+1 if wet else 1):
		var load: float = weight(n,j)-ORE[k]-offset*i/PORTS
		if not rates.has(load):
			var delta: float = load*ratio-s.fleet.ballast.load
			rates[load] = s.Rain.forecast(s,delta).z*ratio
		var rpm: float = rates[load]
		if rpm<=0.: return INF
		var distance := STROKE/(TAU*PORTS) if wet and i<PORTS else left
		seconds += distance*60./rpm
		left -= distance
	return seconds

static func dry_orders(s,ahead: bool) -> Dictionary:
	return orders(s,ahead,false)

# Compare all first choices. Each subproblem is determined by the
# unused ore mask and how many uncommitted charges remain.
static func orders(s,ahead: bool,use_water := true,whole := false) -> Dictionary:
	if not s.fleet.has("ballast") or count(s)>=SIZE*5: return {}
	var b: Dictionary = s.fleet.ballast
	var n := bay(s)+int(ahead)
	if n>=SIZE: return {}
	var available_mask := 31
	if not ahead and not whole:
		for k in b.picks: available_mask &= ~(1<<k)
		for k in b.queue: available_mask &= ~(1<<k)
	var budget := capacity(s,n) if ahead else free_water(s)
	if not use_water: budget = 0
	var trips := {}
	var rates := {}
	var best := {}
	var plans := {}
	for left in range(budget+1):
		best[left*32] = {"seconds":0.,"order":[],"water":0}
		for mask in range(1,available_mask+1):
			if (mask & available_mask)!=mask: continue
			var j := 5
			for k in 5:
				if mask & (1<<k): j -= 1
			var key := left*32+mask
			for k in 5:
				if not (mask & (1<<k)): continue
				var choice := mask==available_mask and left==budget
				var wet: bool = left>0 and weight(n,j)-ORE[k]>RELIEF
				for cost in (2 if wet else 1):
					var rest: Dictionary = best[(left-cost)*32+(mask^(1<<k))]
					var trip := (j*5+k)*2+cost
					if not trips.has(trip): trips[trip] = estimate(s,n,j,k,cost==1,rates)
					var first: float = trips[trip]
					var total: float = first+rest.seconds
					if not choice and best.has(key) and total>=best[key].seconds: continue
					var option := {"seconds":total,"first":first,"order":[k]+rest.order,
						"water":rest.water | (cost<<k)}
					if not choice: best[key] = option
					elif not cost: plans[k] = option
					else:
						# Compare both drop targets with the best remaining
						# route for each water budget, including the last fill.
						var dry: Dictionary = plans[k]
						var fastest: Dictionary = option if total<dry.seconds else dry
						plans[k] = fastest.merged({"tray":dry,"tank":option})
	return plans

# Keep the carrier order and the number of fills fixed. If the fastest
# route repeats known carriers, price one change that teaches the crew.
static func training_swap(s,plan: Dictionary,ahead := false) -> Dictionary:
	var n := bay(s)+int(ahead)
	if n<12 or n/6!=bay(s)/6 or not plan.water or not is_finite(plan.seconds): return {}
	# Account for the wet loads that arrive before this route starts.
	var b: Dictionary = s.fleet.ballast
	var mask: int = b.get("trained",0) | b.get("bookings",0)
	if b.has("water"): mask |= 1<<b.queue[0]
	if plan.water & ~mask: return {}
	var score: int = s.Rain.ridge_gold(s,n/6)
	for k in 5: score += (mask>>k)&1
	if score>=5: return {}
	var skip := -1
	var train := -1
	var smallest := INF
	var largest := 0.
	var j: int = 5-plan.order.size()
	var rates := {}
	for k in plan.order:
		if weight(n,j)-ORE[k]>RELIEF:
			var saved := estimate(s,n,j,k,false,rates)-estimate(s,n,j,k,true,rates)
			if plan.water & (1<<k):
				if saved<smallest:
					smallest = saved
					skip = k
			elif not (mask & (1<<k)) and saved>largest:
				largest = saved
				train = k
		j += 1
	if skip<0 or train<0: return {}
	return {"skip":skip,"train":train,"seconds":smallest-largest}

# Compare the assigned trips and the best dry order under the same
# drive settings. Thinking time and pauses never count against the player.
static func balance(s) -> Vector2:
	var b: Dictionary = s.fleet.ballast
	var best := INF
	for route in orders(s,false,false,true).values():
		best = minf(best,route.seconds)
	var assigned := 0.
	var rates := {}
	var trip := 0
	for k in b.picks+b.queue:
		assigned += estimate(s,bay(s),trip,k,false,rates)
		trip += 1
	return Vector2(assigned,snappedf(best*1.05,.1) if is_finite(best) else INF)

static func qualifies(score: Vector2) -> bool:
	return is_finite(score.y) and is_finite(score.x) and snappedf(score.x,.1)<=score.y+.0001

static func saving(s,k: int) -> float:
	if not eligible(s,k): return 0.
	var j: int = count(s)%5+s.fleet.ballast.queue.find(k)
	var dry := trip_time(s,j,k,false)
	return dry-trip_time(s,j,k,true) if is_finite(dry) else 0.

# Slots are tower storeys, not offsets into the shrinking queue.
# Keep reservations with their carriers. Never silently discard a charge.
static func can_swap(s,a: int,b: int) -> bool:
	if not active(s) or a==b: return false
	var queue: Array = s.fleet.ballast.queue
	var first := count(s)%5
	for j in [a,b]:
		var offset: int = j-first
		if offset<=0 or offset>=queue.size(): return false
		var k: int = queue[offset]
		if booked(s,k) and weight(bay(s),b if j==a else a)-ORE[k]<=RELIEF: return false
	return true

static func swap_times(s,a: int,b: int) -> Vector2:
	var queue: Array = s.fleet.ballast.queue
	var first := count(s)%5
	var times := Vector2.ZERO
	for j in [a,b]:
		var k: int = queue[j-first]
		var wet := booked(s,k)
		times.x += trip_time(s,j,k,wet)
		times.y += trip_time(s,b if j==a else a,k,wet)
	return times

# Only a move from a light slot to a heavier one can unlock a fill.
# The preview must not spend it or change any existing reservation.
static func unlocked_fill(s,a: int,b: int) -> Vector2:
	if free_water(s)<=0 or not can_swap(s,a,b): return Vector2(-1,0)
	var queue: Array = s.fleet.ballast.queue
	for j in [a,b]:
		var k: int = queue[j-count(s)%5]
		var dest := b if j==a else a
		if eligible(s,k) or weight(bay(s),dest)-ORE[k]<=RELIEF: continue
		var dry := trip_time(s,dest,k,false)
		if is_finite(dry): return Vector2(k,dry-trip_time(s,dest,k,true))
	return Vector2(-1,0)

static func swap(s,a: int,b: int) -> bool:
	if not can_swap(s,a,b): return false
	var queue: Array = s.fleet.ballast.queue
	var first := count(s)%5
	var k: int = queue[a-first]
	queue[a-first] = queue[b-first]
	queue[b-first] = k
	return true

static func can_fill(s) -> bool:
	if not active(s) or free_water(s)<=0: return false
	var b: Dictionary = s.fleet.ballast
	return not b.has("water") and weight(bay(s),count(s)%5)-ORE[b.queue[0]]>RELIEF and turns(bay(s),count(s)%5)*TAU-arc(s)>STROKE+.001

static func dry_rpm(s) -> float:
	return s.Rain.forecast(s,0.).z*s.Rime.ratio(s)

static func filled_rpm(s) -> float:
	var ratio: float = s.Rime.ratio(s)
	var left: int = PORTS-s.fleet.ballast.get("ports",0)
	return s.Rain.forecast(s,-current_relief(s)*ratio*left/PORTS).z*ratio

static func fill(s) -> bool:
	if not can_fill(s): return false
	var b: Dictionary = s.fleet.ballast
	b.spent = b.get("spent",0)+1
	b.relief = current_relief(s)
	b.water = s.Honey.travel(s)
	b.ports = 0
	return true

static func fraction(s) -> float:
	var b: Dictionary = s.fleet.ballast
	if not b.has("water"): return 0.
	return clampf((s.Honey.travel(s)-b.water)*s.Rime.ratio(s)/STROKE,0.,1.)

static func next_port(s) -> float:
	var b: Dictionary = s.fleet.ballast
	if not b.has("water") or b.ports==PORTS: return INF
	return b.water+STROKE*(b.ports+1)/(PORTS*s.Rime.ratio(s))

static func meter(s):
	var b: Dictionary = s.fleet.ballast
	b.ports += 1
	b.load = load_for(s,bay(s),count(s)%5,b.queue[0])-current_relief(s)*b.ports/PORTS*s.Rime.ratio(s)
	s.Honey.tune(s)

static func finish(s):
	var b: Dictionary = s.fleet.ballast
	if b.done>=60 and b.get("ports",0)==PORTS and not direct_loading(s):
		b.trained = b.get("trained",0) | (1<<b.queue[0])
	b.erase("water")
	b.erase("ports")
	b.erase("relief")
	if b.done<25 and b.done%5==4 and not b.get("rack",false) and qualifies(balance(s)):
		b.rack = true
	b.picks.append(b.queue.pop_front())
	b.done += 1
	b.load = 0.
	if b.done%5==0:
		b.picks.clear()
		b.erase("spent")
		if b.done%30==0: b.erase("trained")
		if b.has("ahead"):
			b.queue.append(b.ahead)
			b.erase("ahead")
	if b.queue: engage(s)
	elif b.done==SIZE*5 and s.Optics.engage_first(s): return
	else: s.Honey.tune(s)

# Remaining screw turns at each load, including the first carrier
# sent ahead. Mark the end of the live delivery with the third field.
static func freight_spans(s) -> Array[Vector3]:
	var spans: Array[Vector3] = []
	if not active(s): return spans
	var b: Dictionary = s.fleet.ballast
	var ratio: float = s.Rime.ratio(s)
	for offset in range(b.queue.size()+int(b.has("ahead"))):
		var id := count(s)+offset
		var n := id/5
		var j := id%5
		var k: int = b.queue[offset] if offset<b.queue.size() else b.ahead
		var left := turns(n,j)
		var load := load_for(s,n,j,k)
		var ports := PORTS if booked(s,k) else 0
		var step := STROKE/(TAU*PORTS)
		if offset==0:
			left -= arc(s)/TAU
			load = b.load
			ports = PORTS-b.ports if b.has("water") else 0
			if ports: step = maxf(0.,(next_port(s)-s.Honey.travel(s))*ratio/TAU)
		var per_fill := 0.
		if ports: per_fill = current_relief(s) if offset==0 else relief(s,n,j,k)
		for port in ports:
			spans.append(Vector3(step,load,0.))
			load -= per_fill*ratio/PORTS
			left -= step
			step = STROKE/(TAU*PORTS)
		spans.append(Vector3(maxf(0.,left),load,float(offset==0)))
	spans.append(Vector3(INF,0.,0.))
	return spans
