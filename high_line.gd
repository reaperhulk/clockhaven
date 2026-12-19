extends RefCounted
## Six external meshes preserve direction. A step is an exact power of
## 40/28, the ratio already used by the Crown Line below the towers.
const Train = preload("res://drive_train.gd")
const ZERO := [0.,0.,0.,0.,0.,0.]
const SIZE := 25
const COST := 18000000000
const TEETH := [28,34,40]
const SPANS := [0,1,2,3,5,6,7,8,10,11,12,13,15,16,17,18,20,21,22,23,25,26,28,29,31]

static func open(s) -> bool:
	return s.Beacons.Chimes.Echo.count(s)==33

static func inside(s) -> bool:
	return s.fleet.has("beacons") and s.fleet.beacons.get("high",{}).get("inside",false)

static func active(s) -> bool:
	return s.fleet.has("beacons") and s.fleet.beacons.has("proof")

static func count(s) -> int:
	return s.fleet.beacons.get("high",{}).get("built",[]).size() if s.fleet.has("beacons") else 0

static func enter(s,index: int) -> bool:
	if not open(s) or s.Post.busy(s) or index<0 or index>=SIZE or index>count(s): return false
	var b: Dictionary = s.fleet.beacons
	if not b.has("high"): b.high = {"built":[],"drafts":{}}
	var h: Dictionary = b.high
	h.inside = true
	h.at = index
	if not h.drafts.has(index): h.drafts[index] = [-1,-1,-1,-1,-1,-1]
	return true

static func output(phase: float,gear: int) -> float:
	if gear<0: return 0.
	return Train.mesh_phase(PI/2,phase,TEETH[gear],TEETH[2-gear])

static func offsets(h: Dictionary,index: int) -> Array:
	return h.mounts.get(index,ZERO) if h.has("mounts") else ZERO

static func put(s,index: int,k: int,gear: int) -> bool:
	if not inside(s) or s.Post.busy(s) or k not in range(6) or gear not in range(3): return false
	var h: Dictionary = s.fleet.beacons.high
	if index!=h.at: return false
	var parts: Array = h.drafts[index]
	if parts[k]==gear: return true
	# The next pinion clamps to the shaft at its current angle. Register
	# that collar once on installation, including when filling a gap.
	# Every later pair keeps both its old pose and its exact tooth contact.
	if k<5 and parts[k+1]>=0:
		var mount := offsets(h,index).duplicate()
		var phase: float = -s.Honey.travel(s)*s.Beacons.ratio(s,SPANS[index])
		for j in k: phase = output(phase+mount[j],parts[j])
		phase += mount[k]
		mount[k+1] += output(phase,parts[k])-output(phase,gear)
		if not h.has("mounts"): h.mounts = {}
		h.mounts[index] = mount
	parts[k] = gear
	return true

static func level(s,index: int,right := false) -> int:
	return s.Line.target(s.Beacons.hub(s,SPANS[index]+int(right)))

static func factor(step: int) -> float:
	return pow(40./28.,step)

# Every pair of stages can reach the next mark from the last.
static func target(s,index: int,k: int) -> int:
	if k==5: return level(s,index,true)
	if index<3: return level(s,index)
	return (index*2+index/3+(k/2)*(1+index%2))%3-1

static func levels(s,index: int,draft: Array) -> Array:
	var step := level(s,index)
	var result := []
	for gear in draft:
		if gear<0: break
		step += gear-1
		result.append(step)
	return result

static func valid(s,index: int,path: Array) -> bool:
	if path.size()!=6 or path[5]!=level(s,index,true): return false
	for n in path:
		if absi(n)>2: return false
	return true

static func reward(s,index: int,path: Array) -> int:
	if not valid(s,index,path): return 0
	var trade := 400
	for k in [1,3]:
		if path[k]==target(s,index,k): trade += 180
	return trade

static func load_for(s,path: Array) -> float:
	var effort := 1.
	for step in path: effort += .8*factor(step)
	return effort*s.Rime.ratio(s)

static func engage(s,index: int) -> bool:
	if not inside(s) or s.Post.busy(s): return false
	var b: Dictionary = s.fleet.beacons
	if index!=b.high.at: return false
	var path := levels(s,index,b.high.drafts[index])
	if not valid(s,index,path): return false
	if index==count(s):
		if s.brass<COST: return false
		s.brass -= COST
	b.proof = {"index":index,"start":s.Honey.travel(s),"load":load_for(s,path)}
	s.Honey.tune(s)
	return true

static func progress(s) -> float:
	if not active(s): return 0.
	var p: Dictionary = s.fleet.beacons.proof
	return clampf((s.Honey.travel(s)-p.start)*s.Beacons.ratio(s,SPANS[p.index])/TAU,0.,1.)

static func limit(s) -> float:
	var p: Dictionary = s.fleet.beacons.proof
	var h: Dictionary = s.fleet.hive
	var stop: float = p.start+TAU/s.Beacons.ratio(s,SPANS[p.index])
	return h.anchor+(stop-h.travel)/s.Honey.ratio(h.gear)

static func finish(s):
	if s.shafts[4]<limit(s)-1e-8: return
	var b: Dictionary = s.fleet.beacons
	var h: Dictionary = b.high
	var i: int = b.proof.index
	var draft: Array = h.drafts[i]
	var earned := reward(s,i,levels(s,i,draft))
	var best: int = 0 if i==count(s) else h.built[i].best
	if i==count(s): h.built.append({})
	h.built[i] = {"parts":draft.duplicate(),"mount":offsets(h,i).duplicate(),"best":maxi(best,earned)}
	b.trade += maxi(0,earned-best)
	b.erase("proof")
	s.Honey.tune(s)
