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

static func open(s) -> bool:
	return s.Rime.count(s)==60

static func init(s):
	if open(s) and not s.fleet.has("ember"):
		s.fleet.ember = {"done":0,"parts":[],"cold":false}

static func count(s) -> int:
	return s.fleet.ember.done if s.fleet.has("ember") else 0

static func active(s) -> bool:
	return s.fleet.has("ember") and s.fleet.ember.parts.size()>count(s)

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
	return 2+int(count(s)>=10)+int(count(s)>=25)+int(count(s)>=40)

static func fits(s) -> bool:
	var n := count(s)
	return n<TOTAL and s.fleet.ember.parts.size()<mini(n+capacity(s),n-n%5+5)

static func speed(s,r: float) -> float:
	return s.Rime.ratio(s)*r

static func turns(n: int) -> float:
	return (3.2+n/15*.32)*[.72,1.,1.37,1.1][kind(n)]

static func demand(s,n: int,r: float,cooled := false) -> float:
	return [22.,17.,12.,19.][kind(n)]*(1.+.04*(n/10))*speed(s,r)*(.62 if cooled else 1.)

static func load_at(s) -> float:
	var f: Dictionary = s.fleet.ember
	var n: int = f.done
	return demand(s,n,relative(f.parts,n)*gain(f.parts[n]),f.cold)

static func forecast(s,n: int,r: float) -> Vector3:
	var v: Vector3 = s.Delta.output(s,demand(s,n,r))
	return Vector3(v.x,v.y,60.*turns(n)/maxf(.001,v.z*speed(s,r)))

static func plan(s):
	var h: Dictionary = s.fleet.hive
	var f: Dictionary = s.fleet.ember
	var n: int = f.done
	var r := relative(f.parts,n)*gain(f.parts[n])
	h.travel = s.Honey.travel(s)
	h.anchor = s.shafts[4]
	h.start = h.travel
	h.stop = h.start+TAU*turns(n)/speed(s,r)
	s.Honey.tune(s)

static func fit(s,k: int) -> bool:
	if not open(s) or k not in range(5) or s.Honey.pending(s) or s.brass<COST: return false
	init(s)
	var f: Dictionary = s.fleet.ember
	if not fits(s) or options(f.parts)[k]<=0: return false
	s.brass -= COST
	f.parts.append(k)
	if f.parts.size()==f.done+1: plan(s)
	return true

static func refund(s) -> bool:
	if not active(s) or s.fleet.ember.parts.size()<=count(s)+1: return false
	s.fleet.ember.parts.pop_back()
	s.brass += COST
	return true

static func progress(s) -> float:
	if not active(s): return 0.
	var h: Dictionary = s.fleet.hive
	return clampf((s.Honey.travel(s)-h.start)/(h.stop-h.start),0.,1.)

static func ready(s) -> bool:
	return active(s) and not s.fleet.ember.cold and (progress(s)>=.3 or s.Honey.forecast(s,s.Honey.gear(s)).z<=0.)

static func quench(s,n: int) -> bool:
	if count(s)!=n or not ready(s): return false
	s.fleet.ember.cold = true
	s.Honey.tune(s)
	return true

static func finish(s):
	var f: Dictionary = s.fleet.ember
	f.done += 1
	f.cold = false
	if active(s): plan(s)
	else: s.Honey.tune(s)
