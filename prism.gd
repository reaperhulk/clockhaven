extends RefCounted
## All three grinding beds share one inlet. Integrate in inlet radians
## up to the next completed facet, even when several finish offline.
const PORT := [31,33,35]
const GLASS := ["Amber","Beryl","Iris"]
const RECIPES := ["0","12","012","2201","10120","210012","002211","111020","020202","122021","110011","212100"]
const TOTAL := 12

static func open(s) -> bool:
	return s.Delta.count(s)==36

static func init(s):
	if open(s) and not s.fleet.has("prism"):
		s.fleet.prism = {"lit":0,"beds":[[],[],[]],"cut":{},"water":-1,"pins":[0,0]}

static func count(s) -> int:
	return s.fleet.prism.lit if s.fleet.has("prism") else 0

static func active(s) -> bool:
	if not s.fleet.has("prism"): return false
	var b: Array = s.fleet.prism.beds
	return b[0] or b[1] or b[2]

static func size(s) -> int:
	return RECIPES[count(s)].length() if count(s)<TOTAL else 0

static func kind(s,i: int) -> int:
	return int(RECIPES[count(s)][i])

static func price(s,i: int) -> int:
	return (3+kind(s,i)+count(s)/3)*1000000

static func ratio(s,k: int) -> float:
	return s.Delta.ratio(s.Delta.rank_at(s,PORT[k]))*32./48.

static func capacity(s) -> int:
	return 1+int(count(s)>=3)+int(count(s)>=8)

static func spare(s) -> int:
	var f: Dictionary = s.fleet.prism
	return mini(count(s)/2,5)-f.pins[0]-f.pins[1]

static func location(s,i: int) -> int:
	for k in 3:
		if s.fleet.prism.beds[k].has(i): return k
	return -1

# One pulse per lit tower per lens. Record it on the facet, so lifting a
# blank or changing beds cannot discharge the mirror a second time.
static func treatment(s,i: int) -> int:
	return s.fleet.prism.get("light",{}).get(i,-1)

const LINK_START := 6

static func linking(s) -> bool:
	return count(s)>=LINK_START and count(s)<TOTAL

static func linked(s,k: int) -> int:
	return s.fleet.prism.get("links",{}).get(k,-1)

static func charged(s,j: int) -> bool:
	return j>=0 and j<count(s) and count(s)<TOTAL and not s.fleet.prism.get("light",{}).values().has(j)

static func available(s,j: int) -> bool:
	return charged(s,j) and not s.fleet.prism.get("links",{}).values().has(j)

# A link moves with its lamp. Changing the routing cannot recharge it.
static func link(s,k: int,j: int) -> bool:
	if not linking(s) or k not in range(3) or j < -1 or j>=count(s) or linked(s,k)==j: return false
	var f: Dictionary = s.fleet.prism
	if active(s): settle(s)
	var links: Dictionary = f.get("links",{})
	if j<0: links.erase(k)
	else:
		var old = links.find_key(j)
		if old!=null: links.erase(old)
		links[k] = j
	if links: f.links = links
	else: f.erase("links")
	if active(s): plan(s)
	return true

static func ready(s,k: int) -> bool:
	if not active(s) or k not in range(3): return false
	var bed: Array = s.fleet.prism.beds[k]
	return not bed.is_empty() and treatment(s,bed[0])<0 and progress(s,bed[0])>=.2

static func focus(s,j: int,k: int) -> bool:
	if not available(s,j) or not ready(s,k): return false
	var f: Dictionary = s.fleet.prism
	settle(s)
	if not f.has("light"): f.light = {}
	f.light[f.beds[k][0]] = j
	plan(s)
	return true

# Change abrasive pressure on the last pass. The setting follows the
# glass, even if a player lifts it and moves it onto another bed.
static func finish_mode(s,i: int) -> int:
	return s.fleet.prism.get("finish",{}).get(i,0)

static func can_finish(s,k: int) -> bool:
	if not active(s) or k not in range(3): return false
	var bed: Array = s.fleet.prism.beds[k]
	return bed and not finish_mode(s,bed[0]) and progress(s,bed[0])>=.45

# The safety check considers all available gears. A player choosing a
# finish needs the load and speed their current drive will actually use.
static func preview(s,k: int,i: int,mode: int,installed := false) -> Vector3:
	var factor := 1.22 if mode>0 else .62
	var water: int = heaviest(s,k,factor) if automatic(s) else s.fleet.prism.water
	var load_after := 0.
	for other in 3:
		var bed: Array = s.fleet.prism.beds[other]
		if bed: load_after += dry_load(s,other,bed[0])*(factor if k==other else 1.)*(.53 if water==other else 1.)
	var output: Vector3
	if installed:
		if not s.couplings[4]: return Vector3(0.,0.,INF)
		var extra := load_after-load_at(s)
		var gear: int = s.Honey.best_gear(s,extra) if s.Honey.shifting(s) else s.Honey.gear(s)
		output = s.Honey.forecast(s,gear,extra)
	else:
		output = s.Delta.output(s,load_after)
	var turns_left := turns(s,k,i)*(1.-progress(s,i))*(.62 if mode>0 else 1.)
	var seconds := 60.*turns_left/(output.z*ratio(s,k)) if output.z>0. else INF
	return Vector3(output.x,output.y,seconds)

static func polish(s,k: int,i: int,mode: int) -> bool:
	if mode not in [-1,1] or not can_finish(s,k): return false
	var f: Dictionary = s.fleet.prism
	if f.beds[k][0]!=i: return false
	# Do not allow a permanent high-pressure setting that no gear
	# can start. Soft pressure is always safe, even during a stall.
	if mode==1 and is_inf(preview(s,k,i,mode).z): return false
	settle(s)
	if not f.has("finish"): f.finish = {}
	f.finish[i] = mode
	plan(s)
	return true

# A lit beacon feeds its own colour of bed until the next lens is finished.
static func powered_bed(s) -> int:
	if count(s)<4 or count(s)>=TOTAL or not s.fleet.prism.get("cross_grind",false): return -1
	return (count(s)-1)%3

static func turns(s,k: int,i: int) -> float:
	var j := treatment(s,i)
	var rate := .38 if j>=0 and j%3==kind(s,i) else 1.
	if finish_mode(s,i)>0: rate *= .62
	var factor := 1. if kind(s,i)==k else (.75 if powered_bed(s)==k else 1.55)
	return rate*(5.+count(s)*.45+kind(s,i))*factor*(1.-.09*s.fleet.prism.pins[0])

static func load_of(s,k: int,i: int) -> float:
	return dry_load(s,k,i)*(.53 if s.fleet.prism.water==k else 1.)

static func dry_load(s,k: int,i: int) -> float:
	var f: Dictionary = s.fleet.prism
	var j := treatment(s,i)
	var scale := .3 if j>=0 and j%3!=kind(s,i) else 1.
	var mode := finish_mode(s,i)
	if mode: scale *= 1.22 if mode>0 else .62
	if kind(s,i)!=k and powered_bed(s)==k: scale *= 1.35
	return scale*(7.+kind(s,i)*4.)*ratio(s,k)*(1.-.11*f.pins[1])

static func load_at(s) -> float:
	var total := 0.
	for k in 3:
		var bed: Array = s.fleet.prism.beds[k]
		if bed: total += load_of(s,k,bed[0])
	return total

static func progress(s,i: int) -> float:
	var f: Dictionary = s.fleet.prism
	var u: float = f.cut.get(i,0.)
	var k := location(s,i)
	if k>=0 and f.beds[k][0]==i:
		u += (s.Honey.travel(s)-s.fleet.hive.start)*ratio(s,k)/(TAU*turns(s,k,i))
	return clampf(u,0.,1.)

static func settle(s):
	var f: Dictionary = s.fleet.prism
	for bed in f.beds:
		if bed: f.cut[bed[0]] = progress(s,bed[0])

static func plan(s):
	var h: Dictionary = s.fleet.hive
	h.travel = s.Honey.travel(s)
	h.anchor = s.shafts[4]
	h.start = h.travel
	h.stop = INF
	for k in 3:
		var bed: Array = s.fleet.prism.beds[k]
		if not bed: continue
		var i: int = bed[0]
		var f: Dictionary = s.fleet.prism
		var j := linked(s,k)
		var goal := 1.
		# Split travel at the exact optical trip point, including offline.
		# A transferred facet may already be beyond the mark.
		if j>=0 and charged(s,j) and treatment(s,i)<0:
			if f.cut[i]>=.2-1e-8:
				if not f.has("light"): f.light = {}
				f.light[i] = j
			else: goal = .2
		var arc := TAU*turns(s,k,i)/ratio(s,k)
		h.stop = minf(h.stop,h.start+arc*(goal-f.cut[i]))
	if not active(s): h.stop = h.start
	if automatic(s): s.fleet.prism.water = heaviest(s)
	s.Honey.tune(s)

static func place(s,i: int,k: int,transfer := false) -> bool:
	if not open(s) or i not in range(size(s)) or k not in range(3) or s.Honey.pending(s): return false
	init(s)
	var f: Dictionary = s.fleet.prism
	var old := location(s,i)
	if old==k or (old>=0 and not transfer): return false
	if f.beds[k].size()>=capacity(s) or f.cut.get(i,0.)>=1.: return false
	if not f.cut.has(i):
		if s.brass<price(s,i): return false
		s.brass -= price(s,i)
		f.cut[i] = 0.
	# Capture all three cuts at the old ratios before changing either
	# queue. Tune once so the motor never sees a temporary empty bed.
	settle(s)
	if old>=0: f.beds[old].erase(i)
	f.beds[k].append(i)
	plan(s)
	return true

static func lift(s,i: int) -> bool:
	if not active(s): return false
	var k := location(s,i)
	if k<0: return false
	settle(s)
	s.fleet.prism.beds[k].erase(i)
	plan(s)
	return true

static func cooled(s) -> int:
	return s.fleet.prism.get("cooled",0)

static func automatic(s) -> bool:
	return s.fleet.prism.get("auto_cool",false)

# One jet can cool one head. Compare loads without coolant, including
# any proposed change in pressure, so the valve cannot oscillate.
static func heaviest(s,changed := -1,factor := 1.) -> int:
	var best := -1
	var peak := 0.
	for k in 3:
		var bed: Array = s.fleet.prism.beds[k]
		if not bed: continue
		var dry := dry_load(s,k,bed[0])*(factor if changed==k else 1.)
		if dry>peak:
			peak = dry
			best = k
	return best

static func toggle(s) -> bool:
	if not open(s) or not s.fleet.has("prism") or cooled(s)<3 or count(s)>=TOTAL: return false
	var f: Dictionary = s.fleet.prism
	f.auto_cool = not automatic(s)
	if f.auto_cool: f.water = heaviest(s)
	if active(s): s.Honey.tune(s)
	return true

# Prefer a matching pulse on the longest remaining cut. If no ready
# glass matches, compare inlet loads including any automatic coolant move.
static func pulse(s) -> Dictionary:
	if not active(s) or not count(s): return {}
	var lamps := [-1,-1,-1]
	var first := -1
	for j in count(s):
		if not available(s,j): continue
		if first<0: first = j
		if lamps[j%3]<0: lamps[j%3] = j
	if first<0: return {}
	var f: Dictionary = s.fleet.prism
	var best := {}
	for k in 3:
		if not ready(s,k): continue
		var i: int = f.beds[k][0]
		var lamp: int = lamps[kind(s,i)]
		var match_light := lamp>=0
		if best.get("quick",false) and not match_light: continue
		var saving := 0.
		var effect := ""
		if match_light:
			saving = turns(s,k,i)*(1.-progress(s,i))*.62
			effect = "Save %.1f bed turns"%saving
		else:
			lamp = first
			var wet := heaviest(s,k,.3) if automatic(s) else int(f.water)
			saving = load_at(s)
			for b in 3:
				if f.beds[b]:
					saving -= dry_load(s,b,f.beds[b][0])*(.3 if b==k else 1.)*(.53 if b==wet else 1.)
			effect = "Save %.1f N·m at the inlet"%saving
		if best and best.quick==match_light and best.saving>=saving: continue
		best = {"bed":k,"lamp":lamp,"quick":match_light,"saving":saving,
			"action":"Drag %s light to %s bed"%[GLASS[lamp%3],GLASS[k]],"effect":effect}
	return best

static func advice(s,beam = null) -> Array:
	if not s.fleet.has("prism") or count(s)>=TOTAL: return []
	var f: Dictionary = s.fleet.prism
	if cooled(s)==3 and not f.has("auto_cool"):
		return ["Tap Auto cool","Route coolant to the heaviest load"]
	if active(s) and not automatic(s):
		var k := heaviest(s)
		if k!=f.water:
			var saving := dry_load(s,k,f.beds[k][0])
			if f.water>=0 and f.beds[f.water]:
				saving -= dry_load(s,f.water,f.beds[f.water][0])
			if saving>.1:
				return ["Tap "+GLASS[k]+" for coolant","Save %.1f N·m at the inlet"%(saving*.47)]
	if spare(s)>0:
		return ["Fit a pin to Turns or Load","−9% turns or −11% polishing torque"]
	if beam==null: beam = pulse(s)
	if beam: return [beam.action,beam.effect]
	if linking(s) and not f.has("links") and not active(s):
		return ["Drag a beacon to a bed name","Link once to fire at 20% on each lens"]
	if count(s)==0 and not active(s):
		if f.cut.has(0): return ["Return amber to its bed","Keep the polish already earned"]
		if s.brass<price(s,0): return ["Save 3M brass for amber","The first lens powers a beacon"]
		return ["Drag the amber blank to the amber bed","Light your first beacon"]
	if count(s)==1 and not active(s):
		# The second lens introduces parallel beds. The first beacon
		# often lights before both blanks are affordable.
		for i in size(s):
			if f.cut.has(i) and f.cut[i]<1.: return ["Return lifted glass to a bed","Your polish is preserved"]
		for i in size(s):
			if f.cut.has(i): continue
			var name: String = GLASS[kind(s,i)]
			if s.brass<price(s,i): return ["Save %dM brass for %s"%[price(s,i)/1000000,name],"Light the second beacon to earn a pin"]
			var tip := "Use separate beds to polish both at once" if f.cut.is_empty() else "Finish the second lens to earn a pin"
			return ["Fit %s on its matching bed"%name,tip]
	return []

static func cool(s,k: int) -> bool:
	if not active(s) or k not in range(3) or not s.fleet.prism.beds[k]: return false
	if automatic(s): s.fleet.prism.auto_cool = false
	s.fleet.prism.water = k
	s.Honey.tune(s)
	return true

static func pin_plan(s,k: int) -> Array:
	if not s.fleet.has("prism") or k not in range(2) or count(s)>=TOTAL: return []
	var pins: Array = s.fleet.prism.pins.duplicate()
	var from := 1-k
	if pins[k]>=3 or (not spare(s) and pins[from]==0): return []
	if not spare(s): pins[from] -= 1
	pins[k] += 1
	return pins

static func spec(s,k: int) -> bool:
	var pins := pin_plan(s,k)
	if not pins: return false
	if active(s): settle(s)
	s.fleet.prism.pins = pins
	if active(s): plan(s)
	return true

static func finish(s):
	var f: Dictionary = s.fleet.prism
	settle(s)
	for k in 3:
		var bed: Array = f.beds[k]
		if bed and f.cut[bed[0]]>=1.-1e-7:
			if k==f.water: f.chilled = true
			f.cut[bed.pop_front()] = 1.
	if f.cut.size()==size(s) and f.cut.values().all(func(v): return v==1.):
		if f.erase("chilled"): f.cooled = mini(3,cooled(s)+1)
		f.lit += 1
		if f.lit==TOTAL: f.erase("links")
		# Old saves keep the original travel and torque until the lens clears.
		if f.lit>=4: f.cross_grind = true
		f.cut.clear()
		f.erase("light")
		f.erase("finish")
		f.water = -1
	plan(s)
