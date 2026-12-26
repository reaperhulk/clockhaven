extends RefCounted
## Three compound shafts feed three bobbins. Each recipe fixes their
## relative turns, leaving the player free to choose the input speed.
const TITLES := ["Plain silk","Satin","Herringbone","Double damask","Pearl","Cypress",
	"Chevron","Indigo","Firewheel","Swallowtail","Crown braid","Aurora"]
const FEEDS := [[1,1,1],[2,1,1],[1,2,1],[1,2,2],[2,2,1],[1,1,2],
	[2,1,2],[4,2,1],[1,2,4],[2,1,1],[1,2,1],[1,1,1]]
const DRAG := [2.,3.,3.,4.,4.,5.,5.,4.,4.,7.,8.,9.]
const TEETH := [16,24,32]
const N = preload("res://north.gd")

static func open(s) -> bool:
	return s.windows.size()==4 and s.Glass.total(s)==16

# The last four scores expose the gear trays. The clutch still waits
# for every pane, and fitting parts alone never starts a weave.
static func accessible(s) -> bool:
	if s.windows.size()!=4: return false
	for line in s.windows.values():
		if line.size()!=4: return false
	return true

static func count(s) -> int:
	var n: int = s.silk.size()
	while n and s.silk[n-1].finish>s.shafts[4]+1e-8: n -= 1
	return n

static func current(s) -> Dictionary:
	var n := count(s)
	return s.silk[n] if n<s.silk.size() else {}

static func speed(parts: Array) -> Array:
	var ratios := []
	var gain := 1.
	for p in parts:
		gain *= [0.,.5,1.,2.][p]
		ratios.append(gain)
	return ratios

static func torque(s) -> float:
	return current(s).get("load",0.)

static func price(n: int) -> int:
	return 250000+50000*n

static func editable(s) -> bool:
	return accessible(s) and s.silk.size()<TITLES.size() and s.silk.size()-count(s)<2

static func set_pair(s, slot: int, pair: int) -> bool:
	if not editable(s) or slot not in range(3) or pair not in range(1,4): return false
	s.shuttle[slot] = pair
	return true

static func fault(n: int, rates: Array) -> String:
	if rates.has(0.): return "Fit a gear pair at each numbered shaft"
	for i in [1,2]:
		if rates[i]*FEEDS[n][0]!=rates[0]*FEEDS[n][i]:
			return "Spindle %d is too %s   •   Change pair %d"%[i+1,"fast" if rates[i]*FEEDS[n][0]>rates[0]*FEEDS[n][i] else "slow",i+1]
	if rates.max()>2.: return "Above double speed   •   Slow the first pair"
	return ""

static func load_for(n: int, rates: Array) -> float:
	# Equal tension at each reel reflects through its own train.
	return (rates[0]+rates[1]+rates[2])*DRAG[n]

static func turns(n: int, rates: Array) -> float:
	return FEEDS[n][0]*(4+2*(n/4))/rates[0]

# The first pair selects the scale. A pattern card sets the two
# downstream ratios independently of the selected scale.
static func card(n: int, first: int) -> Array:
	var parts := [first]
	for i in [1,2]:
		var step: float = float(FEEDS[n][i])/FEEDS[n][i-1]
		parts.append([0.,.5,1.,2.].find(step))
	return parts

static func estimate(s, n: int, rates: Array, load: float) -> float:
	var slot: int = s.couplings[4]
	if not slot: return INF
	if s.governor: slot = N.governor_slot(s,load)
	var rpm := N.forecast(s,slot,load).y
	return 60*turns(n,rates)/rpm if rpm>0 else INF

# Compare the same three legal starting pairs for unattended and
# hand-threaded play. Index zero is unused, matching the gear tray.
static func comparison(s,n: int) -> Dictionary:
	var rows := [{}]
	var best := [0,0]
	var times := [INF,INF]
	for first in range(1,4):
		var rates := speed(card(n,first))
		if fault(n,rates):
			rows.append({})
			continue
		var load := load_for(n,rates)
		var plain := estimate(s,n,rates,load)
		var seconds := [plain,threaded_time(s,n,rates,load,plain)]
		rows.append({"load":load,"seconds":seconds})
		for k in 2:
			if seconds[k]<times[k]:
				times[k] = seconds[k]
				best[k] = first
	return {"rows":rows,"best":best}

# Use the live shaft angle, including on a resumed or queued pattern.
# Only turns still ahead benefit from threading now.
static func time_left(s,job: Dictionary,load: float) -> float:
	var n := count(s)
	var rates := speed(job.parts)
	var fraction: float = (job.finish-s.shafts[4])/(job.finish-job.start)
	return fraction*estimate(s,n,rates,load)

static func engage(s,threaded := false) -> bool:
	if not open(s) or not editable(s): return false
	var n: int = s.silk.size()
	var rates := speed(s.shuttle)
	if fault(n,rates) or s.brass<price(n): return false
	var load := load_for(n,rates)
	if load>=N.forecast(s,1).x: return false
	var start: float = s.shafts[4] if not n else maxf(s.shafts[4],s.silk.back().finish)
	s.silk.append({"parts":s.shuttle.duplicate(),"start":start,"finish":start+turns(n,rates)*TAU,"laced":false,"load":load})
	# Store the absolute angle on this job, including any wait in the queue.
	if threaded: s.silk.back().anchor = start+TAU/rates.max()
	s.brass -= price(n)
	s.shuttle.fill(0)
	N.govern(s)
	return true

static func limit(job: Dictionary) -> float:
	return job.get("anchor",job.finish)

static func take_up(s):
	var job := current(s)
	if not job.has("anchor") or s.shafts[4]<job.anchor-1e-8: return
	job.erase("anchor")
	job.laced = true
	job.load *= .40

static func can_thread(s) -> bool:
	var job := current(s)
	return not job.is_empty() and not job.laced and not job.has("anchor")

# A loose thread can be laid while the first wrap is moving. Use the
# same absolute catch angle as a thread prepared on the clutch.
static func thread_running(s,index: int) -> bool:
	if index!=count(s) or not can_thread(s): return false
	if can_lace(s): return lace(s,index)
	var job := current(s)
	job.anchor = job.start+TAU/speed(job.parts).max()
	return true

static func can_lace(s) -> bool:
	var job := current(s)
	if not job or job.laced or job.has("anchor"): return false
	# A full wrap on the fastest spool anchors the free end.
	return (s.shafts[4]-job.start)*speed(job.parts).max()>=TAU

static func lace(s, index: int) -> bool:
	if count(s)!=index or not can_lace(s): return false
	var job := current(s)
	job.laced = true
	job.load *= .40
	N.govern(s)
	return true

# The first wrap takes full tension. Threading changes the load, so the
# governor may select a different gear for the remainder of the weave.
static func threaded_time(s,n: int,rates: Array,load: float,plain: float) -> float:
	if not is_finite(plain): return INF
	var anchor: float = 1./(rates.max()*turns(n,rates))
	return plain*anchor+estimate(s,n,rates,load*.4)*(1.-anchor)

# The keeper takes half the tension of one laced reel. Its effect on
# input torque scales with the actual speed ratio of that spindle.
static func can_balance(s) -> bool:
	var job := current(s)
	return count(s)>=6 and job and job.laced and not job.has("keeper") and s.shafts[4]-job.start>=(job.finish-job.start)*.5

static func relief(s,i: int) -> float:
	var job := current(s)
	return speed(job.parts)[i]*DRAG[count(s)]*.4*.5

static func balance(s,n: int,i: int) -> bool:
	if n!=count(s) or i not in range(3) or not can_balance(s): return false
	var job := current(s)
	job.load -= relief(s,i)
	job.keeper = i
	N.govern(s)
	return true

# A tighter ratio costs more input torque. Offer it only if the loaded
# line still delivers the remaining turns sooner, including any keeper.
static func upshift_offer(s) -> Dictionary:
	var job := current(s)
	if not job or not job.laced or job.has("shifted") or job.parts[0]==3: return {}
	var other: float = N.cam_load(s)-job.load
	var now := time_left(s,job,other+job.load)
	if not is_finite(now): return {}
	var best := now
	var offer := {}
	for pair in range(job.parts[0]+1,4):
		if fault(count(s),speed(card(count(s),pair))): break
		var factor: int = 1 << (pair-job.parts[0])
		var load: float = job.load*factor
		var after := time_left(s,job,other+load)/factor
		if after<best and now-after>=1.:
			best = after
			offer = {"pair":pair,"load":load,"now":now,"after":after}
	return offer

static func upshift(s,n: int,pair: int) -> bool:
	if count(s)!=n: return false
	var offer := upshift_offer(s)
	if not offer or offer.pair!=pair: return false
	var job := current(s)
	var factor: int = 1 << (pair-job.parts[0])
	var angle: float = s.shafts[4]
	# Rebase the input zero around the live angle. Both wound and
	# remaining spindle turns stay continuous at the new ratio.
	var end: float = job.finish
	job.start = angle-(angle-job.start)/factor
	job.finish = angle+(end-angle)/factor
	job.parts[0] = pair
	job.load = offer.load
	job.shifted = true
	if s.silk.size()>n+1:
		var next: Dictionary = s.silk[n+1]
		next.start = job.finish
		next.finish += job.finish-end
		if next.has("anchor"): next.anchor += job.finish-end
	N.govern(s)
	return true

# Preview both drops with the live governor and shaft inertia. Neither
# route spends the tension relief until the thread is released.
static func lace_offer(s,n: int) -> Dictionary:
	if count(s)!=n or not can_lace(s): return {}
	var trial = s.simulation_copy()
	if not lace(trial,n): return {}
	var pick := upshift_offer(trial)
	if not pick: return {}
	var before: float = trial.silk_seconds()
	if not upshift(trial,n,pick.pair): return {}
	var after: float = trial.silk_seconds()
	if not is_finite(before) or not is_finite(after) or before-after<1.: return {}
	return {"pair":pick.pair,"load":pick.load,"now":before,"after":after}

static func lace_and_shift(s,n: int,pair: int) -> bool:
	var pick := lace_offer(s,n)
	if not pick or pick.pair!=pair: return false
	return lace(s,n) and upshift(s,n,pair)

# Compare steady shaft speeds. The governor can change the drum on
# its own, but the player still owns the choice of main drive.
static func drive_tip(s) -> Dictionary:
	var slot: int = s.couplings[4]
	if not slot: return {}
	var before := N.forecast(s,slot)
	var best := before
	var shift := N.Shift.NONE
	if slot==2 and not s.governor:
		var reduced := N.forecast(s,1)
		if reduced.y>best.y:
			best = reduced
			shift = N.Shift.REDUCTION
	if s.drive:
		var strong := N.forecast(s,slot,-1.,true)
		if s.governor:
			var other := N.forecast(s,3-slot,-1.,true)
			if other.y>strong.y: strong = other
		if strong.y>best.y and strong.x>before.x:
			best = strong
			shift = N.Shift.TORQUE
		if not s.governor and slot==2 and best.y<=0.:
			best = N.forecast(s,1,-1.,true)
			shift = N.Shift.BOTH
	if best.y<=before.y*1.05: return {}
	return {"before":before,"after":best,"shift":shift}
