extends RefCounted
## A pin on a wheel rolling around a fixed sun traces an epitrochoid.
## The carriage clutches to the 1:1 Skyway line for whole orbits only.
const SUN := 48
const TEETH := [18,20,28,30]
const ORBITS := [3,5,7,5]
const PETALS := [8,12,12,8]
const THROW := [.32,.55,.78]
const NAMES := ["Iris","Aster","Crocus","Dahlia","Lotus","Orchid"]
const SCORE := [
	[0,5,10,8],[11,7,3,1],[6,2,9,4],
	[5,8,1,9],[10,0,4,6],[2,11,7,5]]
const TORQUE := 2.
const OIL := .08
const SIZE := 24

static func open(s) -> bool:
	return s.Skyway.count(s)==s.Skyway.LOAD.size()

static func cuts(s) -> Array:
	return s.fleet.get("cuts",[])

static func working(s) -> bool:
	if not s.fleet.has("cuts"): return false
	var a := cuts(s)
	return not a.is_empty() and a.back().stop>s.shafts[4]+1e-8

static func count(s) -> int:
	return cuts(s).size()-int(working(s))

static func mounts(s) -> Array:
	return s.fleet.get("mounts",[])

static func bonus(s,mode: int) -> int:
	if not s.fleet.has("mounts"): return 0
	return s.fleet.mounts.count(mode)

static func target(n: int) -> int:
	return SCORE[n/4][n%4]

static func price(n: int) -> int:
	return 160000+45000*(n/4)+25000*(n%4)

static func effort(n: int) -> float:
	var k := target(n)/3
	# Force at the cutter times its orbital radius, plus spindle drag
	# reflected through the fixed sun to the carriage.
	return (1.45+.42*(n/4)+.32*(n%4))*.05*(SUN+TEETH[k])+1.2*(1.+float(SUN)/TEETH[k])

static func load_at(s) -> float:
	if not working(s): return 0.
	return effort(count(s))*(.46 if cuts(s).back().oiled else 1.)

static func oil(s,n: int) -> bool:
	if not working(s) or count(s)!=n or cuts(s).back().oiled: return false
	cuts(s).back().oiled = true
	s.North.govern(s)
	return true

static func limit(s) -> float:
	return cuts(s).back().stop if working(s) else INF

static func turn(s) -> float:
	if not working(s): return 0.
	return s.shafts[4]-cuts(s).back().start

static func fraction(s) -> float:
	if not working(s): return 0.
	return turn(s)/(TAU*ORBITS[target(count(s))/3])

static func start(s,k: int,pin: int) -> bool:
	if not open(s) or working(s) or k not in range(4) or pin not in range(3): return false
	var n := count(s)
	if n>=SIZE or n/4!=mounts(s).size() or k*3+pin!=target(n) or s.brass<price(n): return false
	if not s.fleet.has("cuts"):
		s.fleet.cuts = []
		s.fleet.mounts = []
	s.brass -= price(n)
	var oiled := n%4<bonus(s,1)
	s.fleet.cuts.append({"start":s.shafts[4],"stop":s.shafts[4]+TAU*ORBITS[k],"oiled":oiled})
	s.North.govern(s)
	return true

static func mount(s,i: int,mode: int) -> bool:
	if i<0 or i>=count(s)/4 or mode not in [0,1]: return false
	var list := mounts(s)
	if i==list.size(): list.append(mode)
	elif i>list.size() or list[i]==mode: return false
	else: list[i] = mode
	s.North.govern(s)
	return true

static func center(k: int) -> float:
	return .05*(SUN+TEETH[k])

static func radius(k: int,pin: int) -> float:
	return .05*TEETH[k]*THROW[pin]

static func point(k: int,pin: int,t: float) -> Vector3:
	var spin: float = t*(1.+float(SUN)/TEETH[k])
	return Vector3(sin(t),0.,cos(t))*center(k)+Vector3(sin(spin),0.,cos(spin))*radius(k,pin)
