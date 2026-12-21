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

static func resistance(n: int,i: int) -> float:
	return [4.,7.,6.][(i+n)%3]

static func load_for(s,k: int) -> float:
	return resistance(tower(s),count(s)%3)*ratio(s,k)

static func work_turns(n: int,i: int) -> float:
	return 2.+.25*((n+i)%4)

static func turns(s) -> float:
	return work_turns(tower(s),count(s)%3)

# The first mesh reverses the Highlift takeoff. Each new pair
# reverses again. Positive Y rotation is counterclockwise from above.
static func speeds(s) -> Vector3:
	var out := Vector3.ZERO
	var base := (tower(s)-6)*3
	var rpm: float = -s.Honey.rpm(s)*s.Rime.ratio(s)
	for i in count(s)+int(active(s))-base:
		var k: int = s.fleet.cross.kits[base+i]
		rpm *= -factor(k-1)
		out[i] = rpm
	return out

# Return the quickest valid continuation for each first choice.
# Freight and seating both advance in input-shaft turns. Split at every
# water port and delivery, carrying fractional travel into the next pair.
static func plans(s,spans: Array[Vector3],rates: Dictionary) -> Dictionary:
	var result := {}
	if not ready(s) or active(s): return result
	extend_plan(s,spans,rates,result,step(s),[],0.,0.,0)
	return result

static func extend_plan(s,spans: Array[Vector3],rates: Dictionary,result: Dictionary,power: int,path: Array,start: float,elapsed: float,price: int):
	var n := tower(s)
	var i := count(s)%3+path.size()
	for k in 3:
		var output := power+k-1
		if absi(target(n)-output)>2-i: continue
		var gain := factor(output)
		var distance := work_turns(n,i)/gain
		var extra: float = resistance(n,i)*gain*s.Rime.ratio(s)
		var duration := 0.
		var cursor := 0.
		for span in spans:
			var end := cursor+span.x
			var shared := minf(end,start+distance)-maxf(cursor,start)
			if shared>0.: duration += shared*seconds_per_turn(s,span.y+extra,rates)
			if end>=start+distance: break
			cursor = end
		if spans.is_empty(): duration = distance*seconds_per_turn(s,extra,rates)
		var order := path+[k]
		var cost: int = price+PRICE[k]
		var seconds := elapsed+duration
		if i<2:
			extend_plan(s,spans,rates,result,output,order,start+distance,seconds,cost)
		else:
			var first: int = order[0]
			if result.has(first):
				var old: Dictionary = result[first]
				if seconds>old.seconds or (seconds==old.seconds and cost>=old.price): continue
			result[first] = {"order":order,"price":cost,"seconds":seconds}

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

# Both jobs consume turns on the same line. Split the first delivery
# at the pair stop or continue the pair through later freight changes.
# Return seconds to seat, to deliver with the pair and to deliver alone.
# The fourth component compares the same queued freight and one pair
# in parallel vs sequentially. Only shared turns change the total.
static func overlap(s,k: int,spans: Array[Vector3],rates: Dictionary) -> Vector4:
	var remaining := turns(s)*(1.-fraction(s))/factor(step(s)+k-1)
	var clock := 0.
	var result := Vector4(INF if remaining>0. else 0.,INF,0.,0.)
	var live := true
	var extra := load_for(s,k)
	for span in spans:
		var together := minf(remaining,span.x)
		var alone := span.x-together
		if together>0.:
			var shared := seconds_per_turn(s,span.y+extra,rates)
			clock += together*shared
			if is_finite(span.x):
				if not is_finite(shared): result.w = -INF
				else: result.w += together*(seconds_per_turn(s,span.y,rates)+seconds_per_turn(s,extra,rates)-shared)
			remaining -= together
			if remaining<=0.: result.x = clock
		if live:
			var dry := seconds_per_turn(s,span.y,rates)
			if alone>0.: clock += alone*dry
			if span.x>0.: result.z += span.x*dry
			if span.z>0.:
				result.y = clock
				live = false
		if not live and (remaining<=0. or is_inf(clock)): break
	return result

static func seconds_per_turn(s,load: float,rates: Dictionary) -> float:
	if not rates.has(load):
		var delta: float = load-s.fleet.ballast.load-load_at(s)
		var rpm: float = s.Rain.forecast(s,delta).z*s.Rime.ratio(s) if s.couplings[4] else 0.
		rates[load] = 60./rpm if rpm>0. else INF
	return rates[load]
