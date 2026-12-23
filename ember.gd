extends RefCounted
## Twelve streets share the Rimeworks shaft. Each street has one
## cassette of each size. Five external meshes reverse the output
## and their combined speed ratio is always one.
const TEETH := [20,24,30,36,40]
const MARK := ["Hammer","Mill","Bellows","Kiln"]
const LOW := [.5,2./3.,1.,.5]
const HIGH := [1.,1.5,2.,2.]
const STREET := ["03333","23333","01123","21203","02013","10123","22103","00213","12013","00223","11113","21023"]
const TOTAL := 60
const COST := 1500000
const DIRECT := .58
const STORED := .78
const TRAINING := 5
const QUENCH := .3
const EXHAUST := .6

static func open(s) -> bool:
	return s.Rime.count(s)==60

# The Rimeworks sun drives the gears as soon as they are mounted.
# The die clutch stays open until the crane releases the common shaft.
static func preparing(s) -> bool:
	return s.Rime.active(s) and s.Rime.count(s)+s.fleet.rime.jobs.size()==s.Rime.TOTAL

static func visitable(s) -> bool:
	# If a lift is refunded, keep access to already paid gear pairs.
	return open(s) or preparing(s) or (s.fleet.has("ember") and not s.fleet.ember.parts.is_empty())

static func init(s):
	if visitable(s) and not s.fleet.has("ember"):
		s.fleet.ember = {"done":0,"parts":[],"cold":false}

static func count(s) -> int:
	return s.fleet.ember.done if s.fleet.has("ember") else 0

static func booked(s) -> bool:
	return s.fleet.has("ember") and s.fleet.ember.parts.size()>count(s)

static func active(s) -> bool:
	return booked(s) and open(s)

static func kind(n: int) -> int:
	return int(STREET[n/5][n%5])

static func gain(k: int) -> float:
	return float(TEETH[k])/(60-TEETH[k])

static func allowed(n: int,r: float) -> bool:
	var m := kind(n)
	return r>=LOW[m]-.000001 and r<=HIGH[m]+.000001

# A route is viable only if its unused pairs can supply every
# downstream machine. Five sockets bound the search to 120 paths.
static func routes(n: int,r: float,used: int) -> int:
	if used==31: return 1
	var total := 0
	for k in 5:
		if used&(1<<k): continue
		var rpm := r*gain(k)
		if allowed(n,rpm): total += routes(n+1,rpm,used|(1<<k))
	return total

static func relative(parts: Array,n: int) -> float:
	var r := 1.
	for j in range(n-n%5,n): r *= gain(parts[j])
	return r

static func options(parts: Array) -> Array:
	var n := parts.size()
	if n>=TOTAL: return []
	var used := 0
	for j in range(n-n%5,n): used |= 1<<parts[j]
	var choices := []
	for k in 5:
		var r := relative(parts,n)*gain(k)
		if used&(1<<k): choices.append(-2)
		elif not allowed(n,r): choices.append(-1)
		else: choices.append(routes(n+1,r,used|(1<<k)))
	return choices

static func capacity(s) -> int:
	# Finish the prepared street even if the last lift lands mid-drag.
	if preparing(s) or (count(s)<5 and s.fleet.get("ember",{}).get("rack",false)): return 5
	return 2+int(count(s)>=10)+int(count(s)>=25)+int(count(s)>=40)

static func fits(s) -> bool:
	if not open(s) and not preparing(s): return false
	var n := count(s)
	return n<TOTAL and s.fleet.ember.parts.size()<mini(n+capacity(s),n-n%5+5)

static func speed(s,r: float) -> float:
	return s.Rime.ratio(s)*r

static func turns(n: int) -> float:
	return (3.2+n/15*.32)*[.72,1.,1.37,1.1][kind(n)]

# Surplus steam from the last kiln preheats the next two moulds.
# Store the street number so a save or refund cannot duplicate the heat.
static func preheated(s,n: int) -> bool:
	return n<TOTAL and n%5<2 and s.fleet.ember.get("preheat",-1)==n/5

# A freshly seated neighbour catches waste heat until the exhaust cam
# opens. The jacket belongs to the socket, so swapping gears keeps it.
static func jacket(s,n: int) -> bool:
	return n<TOTAL and n/5==count(s)/5 and (s.fleet.ember.get("jackets",0)&(1<<(n%5)))!=0

# The final crane deliveries carry heat for the first street. Count
# spent charges separately so refunds cannot duplicate a delivery.
static func deliveries(s) -> int:
	if not booked(s) or (not open(s) and not preparing(s)): return 0
	var f: Dictionary = s.fleet.ember
	if not f.get("rack",false) or f.parts.size()!=5 or f.done>=5: return 0
	var cold := 0
	for j in range(first_loose(s),5):
		if not jacket(s,j): cold += 1
	return clampi(mini(3,s.Rime.count(s)-56)-f.get("spent",0),0,cold)

static func saving(s,id: int) -> float:
	if id<first_loose(s) or id>=5 or not deliveries(s) or jacket(s,id): return 0.
	var parts: Array = s.fleet.ember.parts
	return .18*turns(id)/(relative(parts,id)*gain(parts[id]))

static func deliver(s,id: int) -> bool:
	if saving(s,id)<=0.: return false
	var f: Dictionary = s.fleet.ember
	f.spent = f.get("spent",0)+1
	f.jackets = f.get("jackets",0)|(1<<id)
	return true

static func catch_heat(s) -> bool:
	if not active(s) or lessons(s)<TRAINING or not fits(s): return false
	var next: int = s.fleet.ember.parts.size()
	return next==count(s)+1 and not preheated(s,next) and progress(s)<EXHAUST-1.e-8

static func work(s,n: int) -> float:
	return turns(n)*(.82 if preheated(s,n) or jacket(s,n) else 1.)

static func demand(s,n: int,r: float,cooled := false) -> float:
	return [22.,17.,12.,19.][kind(n)]*(1.+.04*(n/10))*speed(s,r)*(.62 if cooled else 1.)

static func load_at(s) -> float:
	var f: Dictionary = s.fleet.ember
	var n: int = f.done
	return demand(s,n,relative(f.parts,n)*gain(f.parts[n]),f.cold)*f.get("steam",{}).get(n,1.)

static func forecast(s,n: int,r: float) -> Vector3:
	var v: Vector3 = s.Delta.output(s,demand(s,n,r))
	return Vector3(v.x,v.y,60.*work(s,n)/maxf(.001,v.z*speed(s,r)))

static func plan(s):
	var h: Dictionary = s.fleet.hive
	var f: Dictionary = s.fleet.ember
	var n: int = f.done
	var r := relative(f.parts,n)*gain(f.parts[n])
	h.travel = s.Honey.travel(s)
	h.anchor = s.shafts[4]
	h.start = h.travel
	h.stop = h.start+TAU*work(s,n)/speed(s,r)
	s.Honey.tune(s)
	if automatic(s) and ready(s): quench(s,n)

static func fit(s,k: int) -> bool:
	if (not open(s) and not preparing(s)) or k not in range(5) or s.Honey.pending(s) or s.brass<COST: return false
	init(s)
	var f: Dictionary = s.fleet.ember
	if not fits(s) or options(f.parts)[k]<=0: return false
	s.brass -= COST
	if catch_heat(s): f.jackets = f.get("jackets",0)|(1<<(f.parts.size()%5))
	f.parts.append(k)
	if preparing(s): f.rack = true
	elif f.parts.size()==f.done+1: plan(s)
	return true

# The active die and everything upstream of it are locked. Pairs
# downstream can trade places while their rams run without a load.
static func first_loose(s) -> int:
	return count(s)+int(active(s))

static func adjustable(s) -> bool:
	if not booked(s): return false
	var end: int = s.fleet.ember.parts.size()
	return end%5==0 and end-first_loose(s)>=2

static func exchange(s,a: int,b: int) -> Array:
	if not adjustable(s) or a==b: return []
	var parts: Array = s.fleet.ember.parts
	if mini(a,b)<first_loose(s) or maxi(a,b)>=parts.size(): return []
	var order := parts.duplicate()
	order[a] = parts[b]
	order[b] = parts[a]
	# Downstream of the second swapped pair the product is unchanged.
	for j in range(mini(a,b),maxi(a,b)):
		if not allowed(j,relative(order,j)*gain(order[j])): return []
	return order

static func swap_pairs(s,a: int,b: int) -> bool:
	var order := exchange(s,a,b)
	if not order: return false
	s.fleet.ember.parts = order
	return true

# Total unloaded queue work in inlet turns and the highest torque
# reflected to that same inlet, before any future manual quenching.
static func envelope(s,order: Array) -> Vector2:
	var turns_left := 0.
	var peak := 0.
	var steam: Dictionary = s.fleet.ember.get("steam",{})
	for j in range(first_loose(s),order.size()):
		var r := relative(order,j)*gain(order[j])
		turns_left += work(s,j)/r
		peak = maxf(peak,demand(s,j,r)*steam.get(j,1.)/speed(s,1.))
	return Vector2(turns_left,peak)

static func refund(s) -> bool:
	if not booked(s) or (open(s) and s.fleet.ember.parts.size()==count(s)+1): return false
	var f: Dictionary = s.fleet.ember
	f.parts.pop_back()
	if not f.parts: f.erase("rack")
	# Removing a charged cassette vents its accumulator.
	clear_charge(f,f.parts.size())
	if f.has("jackets"):
		f.jackets &= ~(1<<(f.parts.size()%5))
		if not f.jackets: f.erase("jackets")
	if f.get("pin",-1)==f.parts.size(): f.erase("pin")
	s.brass += COST
	return true

static func progress(s) -> float:
	if not active(s): return 0.
	var h: Dictionary = s.fleet.hive
	return clampf((s.Honey.travel(s)-h.start)/(h.stop-h.start),0.,1.)

static func trained(s) -> int:
	return s.fleet.ember.get("training",0)

static func automatic(s) -> bool:
	return s.fleet.ember.get("valve",false)

static func toggle(s) -> bool:
	if not s.fleet.has("ember") or trained(s)<TRAINING or count(s)>=TOTAL: return false
	s.fleet.ember.valve = not automatic(s)
	if not automatic(s):
		s.fleet.ember.erase("pin")
		s.fleet.ember.routing = false
	elif ready(s): quench(s,count(s))
	return true

static func lessons(s) -> int:
	return s.fleet.ember.get("lessons",0)

static func routing(s) -> bool:
	return automatic(s) and s.fleet.ember.get("routing",false)

static func toggle_route(s) -> bool:
	if not automatic(s) or lessons(s)<TRAINING or count(s)>=TOTAL: return false
	var f: Dictionary = s.fleet.ember
	f.routing = not routing(s)
	f.erase("pin")
	# Switching on after the cam passed must never rewind the shaft.
	if routing(s) and pressure(s): run_valve(s)
	return true

static func trip(s) -> float:
	if not automatic(s): return INF
	var h: Dictionary = s.fleet.hive
	if not s.fleet.ember.cold: return lerpf(h.start,h.stop,QUENCH)
	if routing(s) and not s.fleet.ember.has("vented"): return lerpf(h.start,h.stop,EXHAUST)
	return INF

static func run_valve(s):
	if not s.fleet.ember.cold: quench(s,count(s))
	elif routing(s): divert(s,count(s),destination(s))

static func aiming(s) -> bool:
	return active(s) and routing(s) and s.fleet.ember.cold and not s.fleet.ember.has("vented")

static func pin(s,source: int,id: int) -> bool:
	if source!=count(s) or not aiming(s) or not candidate(s,id): return false
	s.fleet.ember.pin = id
	return true

# Compare savings at the exhaust cam, even when previewing earlier.
static func destination(s) -> int:
	if not aiming(s): return -1
	var f: Dictionary = s.fleet.ember
	if f.has("pin") and candidate(s,f.pin): return f.pin
	var best: int = f.done
	var saving := -INF
	for id in range(f.done,f.parts.size()):
		if not candidate(s,id): continue
		var delta := estimate(s,id,false)-estimate(s,id,true)
		if delta>saving:
			best = id
			saving = delta
	return best

static func advice(s) -> Array:
	if deliveries(s) and not ready(s):
		return ["Drag the lantern to a gold mould","Save 18% of its casting turns"]
	if not open(s):
		if not preparing(s): return ["Return to Rimeworks","Rebook the last lifts to continue"]
		if booked(s) and not fits(s): return ["First street fitted","Casting starts after the crane stops"]
		return ["Fit the first street early","Drag gear pairs to the gold sockets"]
	if not s.fleet.has("ember"): return ["Drag a teal pair to the gold socket","Keep the output inside the speed range"]
	var f: Dictionary = s.fleet.ember
	if ready(s): return ["Drag the teal crank to its furnace","Quenching cuts load by 38%"]
	if trained(s)==TRAINING and not f.has("valve"):
		return ["Tap Auto quench","Cool each furnace at 30% travel"]
	if catch_heat(s): return ["Fit the next pair before 60%","Capture heat to save 18% of its turns"]
	if aiming(s): return ["Auto steam at 60%","Drag Steam to override the destination"]
	if pressure(s):
		for i in range(f.done,f.parts.size()):
			if accepts(s,i): return ["Drag Steam to a gold crank","Use it now or store it for a queued pair"]
	if fits(s): return ["Hold a pair to test the gears","Drag it to the gold socket to fit"]
	if count(s)<5: return ["Watch the active crank","At 30% drag it to its furnace"]
	return ["Watch for steam at 60%","Five pairs restore inlet speed"]

static func ready(s) -> bool:
	return active(s) and not s.fleet.ember.cold and (progress(s)>=QUENCH-1.e-8 or s.Honey.forecast(s,s.Honey.gear(s)).z<=0.)

static func quench(s,n: int) -> bool:
	if count(s)!=n or not ready(s): return false
	s.fleet.ember.cold = true
	if not automatic(s): s.fleet.ember.training = mini(TRAINING,trained(s)+1)
	s.Honey.tune(s)
	return true

# One exhaust pulse per casting, available on the return stroke
# after quenching. A queued accumulator loses pressure in storage.
static func pressure(s) -> bool:
	if not active(s) or count(s)<5: return false
	var f: Dictionary = s.fleet.ember
	return f.cold and not f.has("vented") and progress(s)>=EXHAUST-1.e-8

# The automatic valve can switch a running accumulator from stored
# pressure to live pressure. Replace the factor, never stack discounts.
static func top_up(s,id: int) -> bool:
	return automatic(s) and id==count(s) and s.fleet.ember.get("steam",{}).get(id)==STORED

static func accepts(s,id: int) -> bool:
	return pressure(s) and candidate(s,id)

static func candidate(s,id: int) -> bool:
	var f: Dictionary = s.fleet.ember
	return id>=f.done and id<f.parts.size() and (not f.get("steam",{}).has(id) or top_up(s,id))

static func divert(s,source: int,id: int) -> bool:
	if source!=count(s) or not accepts(s,id): return false
	var f: Dictionary = s.fleet.ember
	if top_up(s,id) and id%5==4 and id<TOTAL-1: f.preheat = id/5+1
	if not f.has("steam"): f.steam = {}
	f.steam[id] = DIRECT if id==source else STORED
	f.vented = true
	f.erase("pin")
	if not routing(s): f.lessons = mini(TRAINING,lessons(s)+1)
	if id==source: s.Honey.tune(s)
	return true

# Compare the same remaining shaft travel, using best steady gears.
# Assume a queued casting will be quenched at 30 percent.
static func estimate(s,id: int,assist: bool) -> float:
	var f: Dictionary = s.fleet.ember
	var r := relative(f.parts,id)*gain(f.parts[id])
	var now := id==count(s)
	var factor := (DIRECT if now else STORED) if assist else (STORED if top_up(s,id) else 1.)
	var scale := 60.*work(s,id)/speed(s,r)
	var cold: float = s.Delta.output(s,demand(s,id,r,true)*factor).z
	if cold<=0.: return INF
	if now: return scale*(1.-maxf(EXHAUST,progress(s)))/cold
	var hot: float = s.Delta.output(s,demand(s,id,r)*factor).z
	return scale*(.3/hot+.7/cold) if hot>0. else scale/cold

static func clear_charge(f: Dictionary,id: int):
	if f.has("steam"):
		f.steam.erase(id)
		if not f.steam: f.erase("steam")

static func finish(s):
	var f: Dictionary = s.fleet.ember
	f.erase("vented")
	clear_charge(f,f.done)
	if f.has("jackets"):
		f.jackets &= ~(1<<(f.done%5))
		if not f.jackets: f.erase("jackets")
	f.done += 1
	if f.done==5:
		f.erase("rack")
		f.erase("spent")
	if f.done%5==2: f.erase("preheat")
	f.cold = false
	if active(s): plan(s)
	else: s.Honey.tune(s)
