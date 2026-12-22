extends RefCounted
## Flat train from the last Eastworks street, then three compound
## meshes per station. A pair always spans 68 teeth (3.4 world units).
const SIZE := 42
const STREETS := [0,5,13,22,30,37]
const TEETH := [28,34,40]
const NAMES := ["Reduction","Direct","Overdrive"]
const PART := ["Plinth","Gallery","Beacon"]
const COST := 65000000
const WIDE := 1.5
const FIRST_DRUM := 3
const PICKUP := .25
const LENDING := 5

static func open(s) -> bool:
	return s.Post.Music.count(s)==78

static func active(s) -> bool:
	return s.fleet.has("line") and s.fleet.line.start>=0.

static func count(s) -> int:
	return s.fleet.line.parts.size() if s.fleet.has("line") else 0

static func site(s) -> int:
	return mini(SIZE-1,count(s)/3)

static func stage(s) -> int:
	return count(s)%3

static func target(n: int) -> int:
	return [0,1,-1,1,0,-1,-1,0,1][n%9]

# A slower second shaft earns the seal at some sites. Others want a
# fast intermediate and a reduction at the final takeoff.
static func seal(n: int) -> int:
	return clampi(target(n)+(-1 if (n/3+n)%2==0 else 1),-1,1)

static func stars(s) -> int:
	return s.fleet.line.stars if s.fleet.has("line") else 0

static func reward(s) -> int:
	return count(s)*22+stars(s)*60+(s.fleet.line.get("bell_trade",0) if s.fleet.has("line") else 0)

static func power(s) -> int:
	var e := 0
	for i in stage(s): e += s.fleet.line.parts[count(s)-stage(s)+i]-1
	return e

static func ratio(s,k: int) -> float:
	return pow(40./28.,power(s)+k-1)

# The six wheels between streets leave the next takeoff at 1:1.
static func staging(s) -> bool:
	return active(s) and stage(s)==2 and site(s)<SIZE-1

static func crossing(s) -> bool:
	return staging(s) and site(s)+1 in STREETS

static func adjoining(s) -> bool:
	return staging(s) and not crossing(s)

static func last_beacon(s) -> bool:
	return active(s) and count(s)==3*SIZE-1

static func next_site(s) -> int:
	return site(s)+int(staging(s))

static func next_stage(s) -> int:
	return 0 if staging(s) else stage(s)+int(active(s))

static func next_power(s) -> int:
	return 0 if staging(s) else power(s)+(s.fleet.line.k-1 if active(s) else 0)

# A reminder only. The player may reserve any time during the lift.
static func cue(s) -> float:
	if wide(s) and staging(s): return .68
	# The last seal path has a direct plinth and a slow gallery.
	# Prompt sooner so the last beacon can be staged mid-rise.
	if site(s)==SIZE-1 and active(s):
		if stage(s)==0 and s.fleet.line.k==1: return .68
		if stage(s)==1 and power(s)==0: return .54
	return .5 if staging(s) else .8

# The extra reminder belongs to the drum, not the normal queue ring.
static func loan_cue(s) -> float:
	if active(s) and site(s)!=SIZE-1:
		if loan(s) and not wide(s): return .45
		if stage(s)==0 and lender(s)>=0: return .62
	return cue(s)

static func queued(s) -> bool:
	return active(s) and s.fleet.line.has("next")

static func legal(s,k: int) -> bool:
	if not open(s) or maintenance(s)>=0 or queued(s) or count(s)>=SIZE*3 or k not in range(3): return false
	var e := next_power(s)+k-1
	return absi(e)<=1 and absi(target(next_site(s))-e)<=2-next_stage(s)

static func prepare(s,k: int) -> bool:
	if not active(s) or not legal(s,k) or s.brass<COST: return false
	s.brass -= COST
	s.fleet.line.next = k
	return true

# A finished seal teaches one three-pair train. Prefer the most
# recent matching build so a different plinth can be taught by hand.
static func pattern(s) -> int:
	if queued(s) or next_stage(s)!=0 or count(s)>=3*SIZE: return -1
	return template_for(s,next_site(s))

static func template_for(s,n: int) -> int:
	if n<0 or n>=SIZE: return -1
	for i in range(count(s)/3-1,-1,-1):
		if target(i)==target(n) and seal(i)==seal(n) and not missed(s,i): return i
	return -1

static func copy_train(s) -> bool:
	var source := pattern(s)
	if source<0 or s.brass<3*COST: return false
	return _start_train(s,installed(s,source))

static func _start_train(s,gears: Array) -> bool:
	if active(s):
		if not prepare(s,gears[0]): return false
	else:
		if not fit(s,gears[0]): return false
	s.brass -= 2*COST
	var w: Dictionary = s.fleet.line
	if w.has("next"):
		w.plan = gears.slice(1)
	else:
		w.next = gears[1]
		w.plan = [gears[2]]
	return true

# Open one station ahead while the current train has every pair
# committed. A draft can stay open across handoffs, even into idle.
static func workbench(s) -> int:
	if not active(s) or stage(s)==2 or reserved(s)!=2-stage(s): return -1
	return template_for(s,site(s)+1)

# The bell hoist has a slip clutch on the input side of the first
# mesh. Its rating is separate from upstream North shaft capacity.
const HOIST_LIMIT := 6.

static func bell_load(n: int) -> float:
	return 2.1 if seal(n)>0 else 4.

static func bell_pay(n: int) -> int:
	return 48 if seal(n)>0 else 80

static func hoist_load(n: int,k: int) -> float:
	return (base_load(n,0)+bell_load(n))*pow(40./28.,k-1)

static func bell(s,n: int) -> bool:
	return s.fleet.has("line") and n in s.fleet.line.get("bells",[])

# Old saves have completed stations but no bell orders. The maintenance
# hoist uses the plinth shaft without adding to the construction count.
const FIRST_ORDER := 5

static func maintenance(s) -> int:
	return s.fleet.line.get("maintenance",-1) if s.fleet.has("line") else -1

static func busy(s) -> bool:
	return active(s) or maintenance(s)>=0

static func needs_bell(s,n: int) -> bool:
	return n>=FIRST_ORDER and n<count(s)/3 and not missed(s,n) and not bell(s,n)

static func next_order(s,after := -1) -> int:
	for step in SIZE:
		var n := (after+step+1)%SIZE
		if needs_bell(s,n): return n
	return -1

static func retrofit(s,n: int,gears: Array) -> bool:
	if not open(s) or s.Post.busy(s) or not needs_bell(s,n) or gears.size()!=3: return false
	for k in gears:
		if typeof(k)!=TYPE_INT or k not in range(3): return false
	if gallery(gears)!=seal(n) or gallery(gears)+gears[2]-1!=target(n): return false
	if hoist_load(n,gears[0])>HOIST_LIMIT: return false
	replace_pairs(s,n,gears)
	var w: Dictionary = s.fleet.line
	w.maintenance = n
	w.anchor = s.Honey.travel(s)
	if not w.has("bells"): w.bells = []
	w.bells.append(n)
	s.Honey.tune(s)
	return true

static func maintenance_travel(s,n: int) -> float:
	var r := pow(40./28.,s.fleet.line.parts[3*n]-1)
	return TAU*lift_turns(n,0)/(r*s.Rime.ratio(s))

static func maintenance_progress(s) -> float:
	var n := maintenance(s)
	if n<0: return 0.
	return clampf((s.Honey.travel(s)-s.fleet.line.anchor)/maintenance_travel(s,n),0.,1.)

static func drop_order(s):
	var w: Dictionary = s.fleet.line
	if w.has("bells"):
		w.bells.erase(site(s)+1)
		if w.bells.is_empty(): w.erase("bells")

static func plan_ahead(s,n: int,gears: Array,order := false) -> bool:
	if n>=SIZE or n<0 or count(s)+int(active(s))+reserved(s)!=3*n: return false
	if n>site(s)+1 or template_for(s,n)<0 or s.brass<3*COST or gears.size()!=3: return false
	for k in gears:
		if typeof(k)!=TYPE_INT or k not in range(3): return false
	if gallery(gears)!=seal(n) or gallery(gears)+gears[2]-1!=target(n): return false
	if order and hoist_load(n,gears[0])>HOIST_LIMIT: return false
	var w: Dictionary = s.fleet.line
	if not queued(s):
		if not _start_train(s,gears): return false
	else:
		if not w.has("plan"): w.plan = []
		w.plan.append_array(gears)
		s.brass -= 3*COST
	if order:
		if not w.has("bells"): w.bells = []
		w.bells.append(n)
		if site(s)==n: s.Honey.tune(s)
	return true

static func booked(s) -> bool:
	return active(s) and stage(s)<2 and reserved(s)==5-stage(s)

static func unbook(s) -> bool:
	if not booked(s): return false
	var w: Dictionary = s.fleet.line
	drop_order(s)
	w.plan.resize(w.plan.size()-3)
	if w.plan.is_empty(): w.erase("plan")
	s.brass += 3*COST
	return true

static func reserved(s) -> int:
	if not queued(s): return 0
	return 1+s.fleet.line.get("plan",[]).size()

static func cancel(s) -> bool:
	if not queued(s): return false
	drop_order(s)
	s.brass += COST*reserved(s)
	s.fleet.line.erase("next")
	s.fleet.line.erase("plan")
	return true

static func base_load(n: int,j: int) -> float:
	return 3.2+.34*j+.11*(n%6)

static func demand(s,n: int,j: int,r: float,order := false) -> float:
	var extra := bell_load(n) if j==0 and (order or bell(s,n)) else 0.
	return (base_load(n,j)+extra)*r*s.Rime.ratio(s)

static func torque(s,k: int) -> float:
	return demand(s,site(s),stage(s),ratio(s,k))

# Replace the current lift's load at the next handoff. The six street
# takeoff wheels reset the input ratio before the next plinth starts.
# Hive load, output rpm, North shaft demand and available torque.
static func preview(s,k: int) -> Vector4:
	if not legal(s,k): return Vector4.ZERO
	return projection(s,next_site(s),next_stage(s),next_power(s)+k-1)

static func projection(s,n: int,j: int,e: int,drum := 1.,order := false) -> Vector4:
	var r := pow(40./28.,e)
	var load := demand(s,n,j,r,order)*drum
	if not s.couplings[4]: return Vector4(load,0.,0.,0.)
	var extra := load-load_at(s)
	var gear: int = s.Honey.best_gear(s,extra) if s.Honey.shifting(s) else s.Honey.gear(s)
	var drive: Vector3 = s.Honey.forecast(s,gear,extra)
	return Vector4(load,drive.z*s.Rime.ratio(s)*r,drive.x,drive.y)

# Normal drum estimate for the three lifts, excluding any current
# beacon. Each pair replaces the previous load on the shared drive.
# Each row holds normal seconds and savings if the sleeve is fitted
# at the first opportunity. A nonpositive saving favors the normal drum.
static func plan_times(s,gears: Array,n := -1) -> Array[Vector2]:
	if n<0: n = next_site(s)
	var e := 0
	var rows: Array[Vector2] = []
	for j in 3:
		e += gears[j]-1
		var rpm := projection(s,n,j,e).y
		var wide_rpm := projection(s,n,j,e,WIDE).y
		var work := 60.*lift_turns(n,j)
		var normal := work/rpm if rpm>.001 else INF
		var saved := (1.-PICKUP)*(normal-work/(wide_rpm*WIDE)) if wide_rpm>.001 and is_finite(normal) else -INF
		rows.append(Vector2(normal,saved))
	return rows

# After a plinth the difference determines the one gallery pair
# that earns the seal. At the beacon the gallery is already fixed.
static func seal_pair(n: int,plinth: int) -> int:
	var k := seal(n)-plinth+1
	return k if k in range(3) else -1

# One detachable sleeve per station. The cable moves farther per
# output turn in the same proportion as the extra reflected torque.
static func wide(s) -> bool:
	return active(s) and s.fleet.line.has("pickup")

# Five seals open the lending rack. The previous station lends its
# sleeve only to this gallery, even if our own is already on the plinth.
static func lender(s) -> int:
	var n := site(s)-1
	if n<0 or stars(s)<LENDING or missed(s,n): return -1
	return n

static func loan(s) -> bool:
	if not active(s) or stage(s)!=1: return false
	# A refit during winding must not retroactively free a local sleeve.
	if wide(s): return s.fleet.line.get("sleeve",-1)!=1
	return lender(s)>=0

static func available(s) -> bool:
	if not active(s) or wide(s) or site(s)<FIRST_DRUM: return false
	if loan(s): return true
	# The second cable occupies the sleeve groove until the bell seats.
	return not s.fleet.line.has("sleeve") and not (stage(s)==0 and bell(s,site(s)))

static func load_at(s) -> float:
	var n := maintenance(s)
	if n>=0: return hoist_load(n,s.fleet.line.parts[3*n])*s.Rime.ratio(s)
	if not active(s): return 0.
	return torque(s,s.fleet.line.k)*(WIDE if wide(s) else 1.)

# Settled shaft rpm, reflected load, seconds left for each drum size.
static func drum_preview(s,large: bool) -> Vector3:
	if not active(s): return Vector3.ZERO
	var k: int = s.fleet.line.k
	var factor := WIDE if large else 1.
	var load := torque(s,k)*factor
	var extra := load-load_at(s)
	var gear: int = s.Honey.best_gear(s,extra) if s.Honey.shifting(s) else s.Honey.gear(s)
	var rpm: float = s.Honey.forecast(s,gear,extra).z*s.Rime.ratio(s)*ratio(s,k) if s.couplings[4] else 0.
	return Vector3(rpm,load,60.*turns(s)*(1.-progress(s))/(rpm*factor) if rpm>0. else INF)

static func widen(s,queue_beacon := false) -> bool:
	if not available(s) or progress(s)<PICKUP or progress(s)>=1.: return false
	if drum_preview(s,true).x<=0.: return false
	if queue_beacon:
		if not loan(s): return false
		# Exactly one pair can reach the beacon from this live gallery.
		if not prepare(s,target(site(s))-next_power(s)+1): return false
	var w: Dictionary = s.fleet.line
	if not loan(s): w.sleeve = stage(s)
	w.pickup = s.Honey.travel(s)-w.start
	s.Honey.tune(s)
	return true

static func turns(s) -> float:
	return lift_turns(site(s),stage(s))

static func lift_turns(n: int,j: int) -> float:
	return 4.+j+float(n%3)*.5

static func travel(s) -> float:
	return TAU*turns(s)/(ratio(s,s.fleet.line.k)*s.Rime.ratio(s))

static func progress(s) -> float:
	if not active(s): return 0.
	var w: Dictionary = s.fleet.line
	var arc: float = s.Honey.travel(s)-w.start
	if wide(s): arc = w.pickup+(arc-w.pickup)*WIDE
	return clampf(arc/travel(s),0.,1.)

static func revolutions(s) -> float:
	if not active(s): return 0.
	return (s.Honey.travel(s)-s.fleet.line.start)*turns(s)/travel(s)

static func stroke(s) -> float:
	if not wide(s): return travel(s)
	var pickup: float = s.fleet.line.pickup
	return pickup+(travel(s)-pickup)/WIDE

static func limit(s) -> float:
	if not busy(s): return INF
	var h: Dictionary = s.fleet.hive
	var n := maintenance(s)
	if n>=0:
		return h.anchor+(s.fleet.line.anchor+maintenance_travel(s,n)-h.travel)/s.Honey.ratio(h.gear)
	return h.anchor+(s.fleet.line.start+stroke(s)-h.travel)/s.Honey.ratio(h.gear)

static func fit(s,k: int) -> bool:
	if not legal(s,k) or s.Post.busy(s) or s.brass<COST: return false
	if not s.fleet.has("line"): s.fleet.line = {"parts":[],"stars":0}
	var w: Dictionary = s.fleet.line
	s.brass -= COST
	w.k = k
	w.start = s.Honey.travel(s)
	s.Honey.tune(s)
	return true

static func finish(s):
	if not busy(s) or s.shafts[4]<limit(s)-1e-8: return
	var w: Dictionary = s.fleet.line
	var n := maintenance(s)
	if n>=0:
		w.bell_trade = w.get("bell_trade",0)+bell_pay(n)
		w.erase("maintenance")
		w.erase("anchor")
		s.Honey.tune(s)
		return
	if stage(s)==0 and bell(s,site(s)):
		w.bell_trade = w.get("bell_trade",0)+bell_pay(site(s))
	if stage(s)==2 and power(s)==seal(site(s)): w.stars += 1
	w.erase("pickup")
	if stage(s)==2: w.erase("sleeve")
	w.parts.append(w.k)
	if w.has("next"):
		w.k = w.next
		if w.has("plan"):
			w.next = w.plan.pop_front()
			if w.plan.is_empty(): w.erase("plan")
		else: w.erase("next")
		w.start = s.Honey.travel(s)
	else: w.start = -1.
	s.Honey.tune(s)

# A transfer reverses one speed step on the source mesh and adds it
# to the destination. The product of the three ratios stays constant.
static func installed(s,n: int) -> Array:
	if n<0 or n>=count(s)/3: return []
	return s.fleet.line.parts.slice(n*3,n*3+3)

static func gallery(parts: Array) -> int:
	return parts[0]+parts[1]-2

static func missed(s,n: int) -> bool:
	if n<0 or n>=count(s)/3: return false
	var parts: Array = s.fleet.line.parts
	return parts[n*3]+parts[n*3+1]-2!=seal(n)

static func transfer(parts: Array,source: int,dest: int) -> Array:
	if parts.size()!=3 or source not in range(3) or dest not in range(3) or source==dest: return []
	if parts[source]==0 or parts[dest]==2: return []
	var trial := parts.duplicate()
	trial[source] -= 1
	trial[dest] += 1
	return trial if absi(gallery(trial))<=1 else []

static func refit(s,n: int,trial: Array) -> bool:
	# Only completed stations can be missed. Their preserved output ratio
	# leaves the independent branch lifting the next station untouched.
	if not open(s) or maintenance(s)>=0 or s.Skybridge.busy(s) or not missed(s,n) or trial.size()!=3: return false
	for k in trial:
		if typeof(k)!=TYPE_INT or k<0 or k>2: return false
	if gallery(trial)!=seal(n) or gallery(trial)+trial[2]-1!=target(n): return false
	replace_pairs(s,n,trial)
	s.fleet.line.stars += 1
	return true

static func replace_pairs(s,n: int,trial: Array):
	# The original three pairs define the keyway of the installed output
	# shaft. Preserve it when replacing gears, including on older saves.
	var line: Dictionary = s.fleet.line
	if not line.has("keyways"): line.keyways = {}
	if not line.keyways.has(n): line.keyways[n] = installed(s,n)
	for j in 3: line.parts[3*n+j] = trial[j]
