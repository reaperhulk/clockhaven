extends RefCounted
## The gear trains always follow their orchard shafts. The friction
## clutches meter actual bobbin travel independently, including at rest.
const SIZE := 36
const YARN := ["Dawn","Mist","Night"]
const PRICE := [4000000,6000000,8000000]
const LOAD := [7.,11.,15.]
const TURNS := [4.8,3.9,3.2]

static func open(s) -> bool:
	return s.Orchard.count(s)==72

static func init(s):
	if not open(s) or s.fleet.has("weaving"): return
	var threads := []
	for i in SIZE*2: threads.append([])
	s.fleet.weaving = {"done":0,"threads":threads,"cuts":[0,0],"angle":[0.,0.],
		"park":-1,"joined":0,"stitches":[0,0],"load":0.}

static func count(s) -> int:
	return s.fleet.weaving.done if s.fleet.has("weaving") else 0

static func active(s) -> bool:
	return s.fleet.has("weaving") and s.fleet.weaving.load>0.

static func teeth(n: int,j: int) -> int:
	return 28 if (n+n/6+j)%2==0 else 36

static func gain(s,n: int,j: int) -> float:
	return s.Rime.ratio(s)*32./teeth(n,j)

# A punched card selects the double-row reed for the entire tapestry.
# Undo releases the offcut feeder but never changes a spindle's phase.
static func paired(s,n: int) -> bool:
	return bool(s.fleet.weaving.get("paired",0) & (1<<n))

static func turns(s,n: int,k: int) -> float:
	var base: float = TURNS[k]*(1.+.05*(n/6))*(.5 if paired(s,n) else 1.)
	return base*2./3. if n<6 and s.Orchard.dyes(s,n).x==k else base

static func yarn_load(s,n: int,k: int) -> float:
	return LOAD[k]*(.60 if n<6 and s.Orchard.dyes(s,n).y==k else 1.)

static func contrast(s) -> int:
	return 18 if paired(s,count(s)) else 6

static func spool(s,j: int) -> Array:
	return s.fleet.weaving.threads[2*count(s)+j] if count(s)<SIZE else []

static func running(s,j: int) -> bool:
	var w: Dictionary = s.fleet.weaving
	return w.park!=j and w.cuts[j]<spool(s,j).size()

static func angle(s,j: int) -> float:
	var w: Dictionary = s.fleet.weaving
	if not running(s,j): return w.angle[j]
	return w.angle[j]+(s.Honey.travel(s)-s.fleet.hive.start)*gain(s,w.done,j)

static func end(s,j: int,cuts: int) -> float:
	var arc := 0.
	var order := spool(s,j)
	for i in cuts: arc += TAU*turns(s,count(s),order[i])
	return arc

static func progress(s,j: int) -> float:
	var w: Dictionary = s.fleet.weaving
	var c: int = w.cuts[j]
	if c>=spool(s,j).size(): return c
	return c+clampf((angle(s,j)-end(s,j,c))/(end(s,j,c+1)-end(s,j,c)),0.,1.)

# A full orchard catalogue supplies a three-slot strip after the tutorial.
static func copy_at(s) -> int:
	return 2 if open(s) and s.Orchard.varieties(s)==9 else 6

static func capacity(s) -> int:
	return 1+int(count(s)>=2)+int(count(s)>=copy_at(s))

static func fits(s,j: int) -> bool:
	var n := spool(s,j).size()
	return count(s)<SIZE and n<3 and n<s.fleet.weaving.cuts[j]+capacity(s)

static func matching(s) -> bool:
	var w: Dictionary = s.fleet.weaving
	return running(s,0) and running(s,1) and spool(s,0)[w.cuts[0]]==spool(s,1)[w.cuts[1]]

# The gear always turns with the row. The clutch drives only a live band.
static func rpm(s,j: int) -> float:
	return s.Honey.rpm(s)*gain(s,count(s),j) if count(s)<SIZE and running(s,j) else 0.

static func load_at(s) -> float:
	return s.fleet.weaving.load

# Settle both clutches before installing a thread or changing the
# brake. Band ends and card punches share the same shaft clock.
static func collect(s):
	var w: Dictionary = s.fleet.weaving
	var h: Dictionary = s.fleet.hive
	var travel: float = s.Honey.travel(s)
	for j in 2: w.angle[j] = angle(s,j)
	h.travel = travel
	h.anchor = s.shafts[4]
	h.start = travel

static func live_yarn(s,j: int) -> int:
	return spool(s,j)[s.fleet.weaving.cuts[j]] if running(s,j) else -1

# Both the drag forecast and the live motor reflect these loads to the same shaft.
static func tension(s,lower: int,upper: int) -> float:
	var w: Dictionary = s.fleet.weaving
	var torque := 0.
	if lower>=0: torque += yarn_load(s,w.done,lower)*gain(s,w.done,0)
	if upper>=0: torque += yarn_load(s,w.done,upper)*gain(s,w.done,1)
	if lower==upper: torque *= .76
	if w.joined & (1<<w.done): torque *= 1.-link_relief(edge(s,w.done))*.01
	torque *= 1.-.14*embroidery(s)
	return torque*(1.-.01*contrast(s)*w.get("relief",0))

# For an empty clutch. Queued bands leave the drive unchanged until engaged.
# Input torque, available torque, settled bobbin rpm, gear index.
static func preview(s,j: int,dye: int) -> Vector4:
	var lower := dye if j==0 else live_yarn(s,0)
	var upper := dye if j==1 else live_yarn(s,1)
	return forecast(s,j,lower,upper)

static func forecast(s,j: int,lower: int,upper: int) -> Vector4:
	var extra := tension(s,lower,upper)-load_at(s)
	var gear: int = s.Honey.best_gear(s,extra) if s.Honey.shifting(s) and s.couplings[4] else s.Honey.gear(s)
	var drive: Vector3 = s.Honey.forecast(s,gear,extra)
	return Vector4(drive.x,drive.y if s.couplings[4] else 0.,drive.z*gain(s,count(s),j) if s.couplings[4] else 0.,gear)

static func plan(s):
	var w: Dictionary = s.fleet.weaving
	var h: Dictionary = s.fleet.hive
	if w.park>=0 and not running(s,1-w.park): w.park = -1
	var distance := INF
	for j in 2:
		if not running(s,j): continue
		var c: int = w.cuts[j]
		var ratio := gain(s,w.done,j)
		distance = minf(distance,(end(s,j,c+1)-w.angle[j])/ratio)
	if automatic(s) and w.joined & (1<<w.done):
		distance = minf(distance,next_punch(s))
	w.load = tension(s,live_yarn(s,0),live_yarn(s,1))
	h.stop = h.start+distance if w.load else h.start
	s.Honey.tune(s)

static func thread(s,j: int,k: int) -> bool:
	if not open(s) or j not in range(2) or k not in range(3) or s.Honey.pending(s): return false
	init(s)
	if not fits(s,j) or k in spool(s,j) or s.brass<PRICE[k]: return false
	collect(s)
	spool(s,j).append(k)
	s.brass -= PRICE[k]
	plan(s)
	return true

# One continuous pass threads the same band on both spindles.
# Settle both clutches once so no intermediate single load shifts the drive.
static func can_sweep(s,k: int) -> bool:
	if not open(s) or not s.fleet.has("weaving") or k not in range(3): return false
	if s.Honey.pending(s) or s.fleet.weaving.park>=0: return false
	if spool(s,0).size()!=spool(s,1).size(): return false
	return fits(s,0) and fits(s,1) and k not in spool(s,0) and k not in spool(s,1)

static func sweep_preview(s,k: int) -> Vector4:
	if not can_sweep(s,k): return Vector4.ZERO
	var lower := live_yarn(s,0) if running(s,0) else k
	var upper := live_yarn(s,1) if running(s,1) else k
	return forecast(s,0,lower,upper)

static func suggested_yarn(s) -> int:
	if active(s) or count(s)>=copy_at(s): return -1
	var finishes: Vector2i = s.Orchard.dyes(s,count(s))
	var best := -1
	var seconds := INF
	for dye in 3:
		if s.brass<2*PRICE[dye]: continue
		var forecast := sweep_preview(s,dye)
		if forecast.z<=0.: continue
		if finishes==Vector2i(-1,-1): return dye
		# Both bobbins have the same yarn length. The slower one sets
		# the finishing time under the current steady-state forecast.
		var rpm := forecast.z*minf(1.,gain(s,count(s),1)/gain(s,count(s),0))
		var duration := 60.*turns(s,count(s),dye)/rpm
		if duration<seconds:
			best = dye
			seconds = duration
	return best

static func sweep(s,k: int) -> bool:
	if not can_sweep(s,k) or s.brass<2*PRICE[k] or sweep_preview(s,k).z<=0.: return false
	collect(s)
	for j in 2: spool(s,j).append(k)
	s.brass -= 2*PRICE[k]
	plan(s)
	return true

static func copy_order(s,j: int) -> bool:
	if j not in range(2) or count(s)<copy_at(s) or count(s)>=SIZE or s.Honey.pending(s): return false
	if spool(s,j) or s.brass<PRICE[0]+PRICE[1]+PRICE[2]: return false
	var w: Dictionary = s.fleet.weaving
	collect(s)
	spool(s,j).append_array(w.threads[2*(w.done-1)+j])
	s.brass -= PRICE[0]+PRICE[1]+PRICE[2]
	plan(s)
	return true

# Read the last complete three-colour inlay directly from the cloth
# history. Older saves receive their cards without migrating any data.
const AUTO_AT := 12
const CARD_PRICE := 36000000

static func tricolour(dyes: Array) -> bool:
	return dyes.size()==3 and 0 in dyes and 1 in dyes and 2 in dyes

static func pattern_source(s) -> int:
	var inlays: Dictionary = s.fleet.weaving.get("inlays",{})
	for i in range(count(s)-1,-1,-1):
		if inlays.has(i) and tricolour(inlays[i]): return i
		# Hand-fed cards last for one cloth. A fresh three-colour inlay
		# renews the card. The automatic reader can recall any prior card.
		if count(s)<AUTO_AT and paired(s,i): break
	return -1

static func pattern(s) -> Array:
	var source := pattern_source(s)
	return s.fleet.weaving.inlays[source].duplicate() if source>=0 else []

static func card_available(s) -> bool:
	return count(s)>0 and count(s)<SIZE and not spool(s,0) and not spool(s,1) and pattern_source(s)>=0

# The last offcut can outlive the last revolution. Only a two-colour
# seal on the immediately preceding cloth can be finished at rest.
static func missing(s) -> int:
	var n := count(s)
	if not n or n>=SIZE or spool(s,0) or spool(s,1): return -1
	var dyes: Array = s.fleet.weaving.get("inlays",{}).get(n-1,[])
	if dyes.size()!=2 or dyes[0]==dyes[1] or pattern_source(s)>=0: return -1
	return 3-dyes[0]-dyes[1]

static func mend(s,cloth: int,dye: int) -> bool:
	if cloth!=count(s)-1 or dye not in range(3) or missing(s)!=dye: return false
	# A stationary repair earns just the pattern. Do not apply a live
	# tension reduction or a matching trade premium to the next cloth.
	s.fleet.weaving.inlays[cloth].append(dye)
	return true

static func card_preview(s,j: int) -> Vector4:
	if j not in [0,1] or not card_available(s): return Vector4.ZERO
	var dye: int = pattern(s)[2*j]
	return forecast(s,j,dye,dye)

static func feed_card(s,j: int,auto_inlay := false) -> bool:
	if not open(s) or not card_available(s) or s.Honey.pending(s) or s.brass<CARD_PRICE: return false
	if auto_inlay and count(s)<AUTO_AT: return false
	if card_preview(s,j).z<=0.: return false
	var order := pattern(s)
	if j: order.reverse()
	collect(s)
	for side in 2: spool(s,side).append_array(order)
	var w: Dictionary = s.fleet.weaving
	w.paired = w.get("paired",0) | (1<<w.done)
	if auto_inlay: w.auto_inlay = true
	s.brass -= CARD_PRICE
	plan(s)
	return true

static func refund(s,j: int) -> bool:
	if not active(s) or j not in range(2) or spool(s,j).size()<=s.fleet.weaving.cuts[j]+1: return false
	if automatic(s):
		collect(s)
		s.fleet.weaving.erase("auto_inlay")
		plan(s)
	s.brass += PRICE[spool(s,j).pop_back()]
	return true

static func brake(s,j: int) -> bool:
	if not active(s) or j not in range(2): return false
	var w: Dictionary = s.fleet.weaving
	if w.park!=j and not (running(s,0) and running(s,1)): return false
	collect(s)
	w.park = -1 if w.park==j else j
	plan(s)
	return true

# The first bay teaches a plain link. A narrower selvedge frees more
# tension. Brocade leaves the original load and earns a trade premium.
const PLAIN := 0
const LIGHT := 1
const BROCADE := 2
const BORDER_TRADE := .35

static func edge(s,n: int) -> int:
	return s.fleet.weaving.get("edges",{}).get(n,PLAIN)

static func style(n: int,source: int) -> int:
	if n<6: return PLAIN
	return LIGHT if teeth(n,source)==28 else BROCADE

static func link_relief(kind: int) -> int:
	return 34 if kind==LIGHT else 22

static func link_at(n: int) -> float:
	return .5 if n<6 else .34

static func ready(s) -> bool:
	if not s.fleet.has("weaving") or count(s)>=SIZE or s.fleet.weaving.joined & (1<<count(s)): return false
	return minf(progress(s,0),progress(s,1))>=link_at(count(s))

static func join(s,source: int) -> bool:
	if source not in [0,1] or not ready(s): return false
	var moving := active(s)
	if moving: collect(s)
	var w: Dictionary = s.fleet.weaving
	var kind := style(w.done,source)
	if kind!=PLAIN:
		if not w.has("edges"): w.edges = {}
		w.edges[w.done] = kind
		if kind==BROCADE: w.brocades = w.get("brocades",0)+1
	w.joined |= 1<<w.done
	if moving: plan(s)
	return true

static func embroidery(s) -> int:
	var w: Dictionary = s.fleet.weaving
	return int(bool(w.stitches[0] & (1<<w.done)))+int(bool(w.stitches[1] & (1<<w.done)))

static func shuttle(s) -> int:
	if not active(s): return -1
	var w: Dictionary = s.fleet.weaving
	if not (w.joined & (1<<w.done)): return -1
	var k := embroidery(s)
	if k==2: return -1
	var at := 1.35+.91*k if w.done<6 else 1.12+.81*k
	if minf(progress(s,0),progress(s,1))<at: return -1
	return k

static func stitch(s,k: int) -> bool:
	if k not in [0,1] or shuttle(s)!=k: return false
	collect(s)
	var w: Dictionary = s.fleet.weaving
	w.stitches[k] |= 1<<w.done
	plan(s)
	return true

static func finish(s):
	var w: Dictionary = s.fleet.weaving
	collect(s)
	for j in 2:
		if not running(s,j): continue
		var limit := end(s,j,w.cuts[j]+1)
		if w.angle[j]>=limit-.0000001:
			w.angle[j] = limit
			w.cuts[j] += 1
	if w.cuts==[3,3]:
		w.erase("auto_inlay")
		w.done += 1
		w.relief = 0
		w.cuts = [0,0]
		w.angle = [0.,0.]
		w.park = -1
	plan(s)

# Each pair of bands exposes a socket between shuttle passes. The
# inserted yarn comes from the offcuts, independent of the feed queues.
const INLAY_AT := [.92,1.81,2.64]
const EARLY_INLAY := [.75,1.54,2.42]
const PREMIUM := .20

static func automatic(s) -> bool:
	return s.fleet.weaving.get("auto_inlay",false)

# Both sides must reach the punch. A brake can delay one side indefinitely.
# A late link can expose several punches at once, each paid exactly once.
static func next_punch(s) -> float:
	var w: Dictionary = s.fleet.weaving
	var k: int = w.get("inlays",{}).get(w.done,[]).size()
	while k<3:
		var distance := 0.
		for j in 2:
			var target := lerpf(end(s,j,k),end(s,j,k+1),EARLY_INLAY[k]-k)
			var left: float = target-w.angle[j]
			if left<=.0000001: continue
			if not running(s,j): return INF
			distance = maxf(distance,left/gain(s,w.done,j))
		if distance>0.: return distance
		place_offcut(s,k,spool(s,1)[k])
		k += 1
	return INF

# Progress between successive inlay marks, governed by the slower side.
static func inlay_progress(s,k: int) -> float:
	var marks := INLAY_AT if count(s)<6 else EARLY_INLAY
	var start: float = marks[k-1] if k else link_at(count(s))
	return clampf(inverse_lerp(start,marks[k],minf(progress(s,0),progress(s,1))),0.,1.)

static func inlay_slot(s) -> int:
	# A completed band leaves its offcut behind even if both queues
	# have run dry. The next cloth clears the old sockets.
	if not s.fleet.has("weaving") or count(s)>=SIZE or automatic(s): return -1
	var w: Dictionary = s.fleet.weaving
	if not (w.joined & (1<<w.done)): return -1
	var k: int = w.get("inlays",{}).get(w.done,[]).size()
	if k>=3 or inlay_progress(s,k)<1.: return -1
	return k

# Prefer the free trade match unless it would repeat an inlay.
static func suggested_inlay(s,slot: int) -> int:
	var dye: int = spool(s,1)[slot]
	var used: Array = s.fleet.weaving.get("inlays",{}).get(count(s),[])
	if count(s)==SIZE-1 or not dye in used or (slot==2 and used[0]==used[1]): return dye
	for k in 3:
		if not k in used: return k
	return dye

static func inlay(s, slot: int, dye: int) -> bool:
	if slot not in range(3) or dye not in range(3) or inlay_slot(s)!=slot: return false
	var moving := active(s)
	if moving: collect(s)
	place_offcut(s,slot,dye)
	if moving: plan(s)
	return true

static func place_offcut(s,slot: int,dye: int):
	var w: Dictionary = s.fleet.weaving
	if not w.has("inlays"): w.inlays = {}
	if not w.inlays.has(w.done): w.inlays[w.done] = []
	w.inlays[w.done].append(dye)
	if dye==spool(s,1)[slot]: w.premiums = w.get("premiums",0)+1
	else: w.relief = w.get("relief",0)+1

static func bonus(s) -> float:
	var w: Dictionary = s.fleet.weaving
	return PREMIUM*w.get("premiums",0)+BORDER_TRADE*w.get("brocades",0)

static func reward(s) -> float:
	return .85*count(s)+bonus(s) if s.fleet.has("weaving") else 0.
