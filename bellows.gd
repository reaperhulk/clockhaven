extends RefCounted
## A Gale rotor displaces one unit of air per revolution. All three pipe
## ranks share the same input angle, but their valves close independently.
const SCORE := [
	[9,0,0],[0,11,0],[0,0,13],
	[12,8,0],[0,10,16],[14,0,8],
	[0,17,11],[10,0,19],[18,13,0],
	[12,9,15],[10,18,12],[17,11,13],
	[9,16,21],[20,14,12],[14,22,10],
	[24,10,16],[13,19,23],[21,18,24]]
# Semitone offsets from A3. Each row sounds when its last pipe seats.
const NOTES := [[-9,3,10],[-7,5,12],[-5,7,14],[-4,3,12],[-2,5,14],[-7,2,10],
	[-9,7,15],[-4,5,12],[-2,7,14],[-9,7,10],[-5,3,10],[-7,5,14],
	[-2,5,13],[-4,3,12],[-5,7,15],[-7,5,14],[-2,5,13],[-9,7,15]]
const LOAD := [2.8,3.4,4.1]
const SIZE := 18
const RANK := ["Bass","Reed","Flute"]

static func open(s) -> bool:
	return s.Wind.count(s)==s.Wind.SIZE

static func zeros(value) -> Array:
	var a := []
	a.resize(18)
	a.fill(value)
	return a

static func init(s):
	if not open(s) or s.fleet.has("organ"): return
	var rates := []
	for tower in s.fleet.wind.built: rates.append(s.Wind.ratio(tower.path))
	s.fleet.organ = {"stage":0,"air":[0.,0.,0.],"to":zeros(-1),"next":zeros(-1),"rates":rates,
		"flow":[0.,0.,0.],"used":zeros(0.),"rest":[],"load":0.,"links":0,"returns":0,"swaps":0,"spent":0}

static func count(s) -> int:
	return s.fleet.organ.stage if s.fleet.has("organ") else 0

static func active(s) -> bool:
	return s.fleet.has("organ") and s.fleet.organ.load>0.

static func pins(s) -> int:
	return mini(5,count(s)/3)

static func spare(s) -> int:
	var o: Dictionary = s.fleet.organ
	return pins(s)-o.links-o.returns

static func capacity(s) -> int:
	return (2 if count(s)<3 else 3)+s.fleet.organ.links

static func connected(s) -> int:
	return 18-s.fleet.organ.to.count(-1)

# Spare pins relieve pump load. A move between fixtures must succeed
# in full or leave both pins and queued stops exactly as they were.
enum Rack { RELIEF, STOPS, RETURNS }
const RELIEF_PERCENT := 11

static func rack(s) -> Vector3i:
	var o: Dictionary = s.fleet.organ
	return Vector3i(spare(s),o.links,o.returns)

static func can_move_pin(s,source: int,dest: int) -> bool:
	if not open(s) or active(s) or pins(s)==0 or count(s)>=SIZE: return false
	if source not in range(3) or dest not in range(3) or source==dest: return false
	var layout := rack(s)
	if layout[source]<=0 or (dest!=Rack.RELIEF and layout[dest]>=3): return false
	return source!=Rack.STOPS or capacity(s)-1>=18-s.fleet.organ.next.count(-1)

static func move_pin(s,source: int,dest: int) -> bool:
	if not can_move_pin(s,source,dest): return false
	var layout := rack(s)
	layout[source] -= 1
	layout[dest] += 1
	s.fleet.organ.links = layout.y
	s.fleet.organ.returns = layout.z
	return true

static func can_arrange(s) -> bool:
	if not open(s) or not pins(s) or count(s)>=SIZE or active(s) or s.Honey.pending(s): return false
	var o: Dictionary = s.fleet.organ
	return not o.air.max() and not o.used.max() and connected(s)==0

# The lead wheel takes the fastest free rotor. Spread the remaining
# rotors over silent ranks first, then reinforce the longest air stroke.
static func arrange(s,row: int,lead: int,source := -1) -> Dictionary:
	if not can_arrange(s) or row not in range(3) or lead not in range(3) or not need(s,lead): return {}
	var trial = s.simulation_copy()
	if source>=0 and source!=row and not move_pin(trial,source,row): return {}
	if rack(trial)[row]<=0: return {}
	var o: Dictionary = trial.fleet.organ
	var free := []
	for i in SIZE:
		if i not in o.rest and o.next[i]<0: free.append(i)
	free.sort_custom(func(a,b): return o.rates[a]>o.rates[b] if o.rates[a]!=o.rates[b] else a<b)
	var ranks: int = 3-SCORE[o.stage].count(0)
	var pumps := ranks
	if row==Rack.STOPS: pumps = capacity(trial)
	if row==Rack.RETURNS: pumps = maxi(1,ranks-o.returns)
	if free.size()<pumps: return {}
	var flow := [0.,0.,0.]
	for k in pumps:
		var rank := lead
		if k>0:
			for j in 3:
				if not need(s,j): continue
				if not flow[j]:
					if flow[rank] or need(s,j)>need(s,rank): rank = j
				elif flow[rank] and need(s,j)/flow[j]>need(s,rank)/flow[rank]:
					rank = j
		var tower: int = free[k]
		o.to[tower] = rank
		flow[rank] += o.rates[tower]
	plan(trial)
	var routes: Array = o.to.duplicate()
	var clutch: Vector3 = trial.Honey.forecast(trial,trial.Honey.gear(trial))
	var quote = trial.advance_chord()
	return {"to":routes,"flow":flow,"lead":lead,"row":row,"pumps":pumps,"load":quote.start_torque,
		"clutch":clutch,"seconds":quote.finish,"rest":o.rest if is_finite(quote.finish) else []}

static func play_arrangement(s,row: int,lead: int) -> bool:
	var setup := arrange(s,row,lead)
	if not setup or not is_finite(setup.seconds): return false
	s.fleet.organ.to = setup.to
	plan(s)
	return true

static func need(s,j: int) -> float:
	return SCORE[count(s)][j] if count(s)<SIZE else 0.

static func turns(s) -> float:
	return (s.Honey.travel(s)-s.fleet.hive.start)/TAU if active(s) else 0.

# Each transfer wheel drives two opposed chambers. A half revolution
# fills one chamber and discharges half a unit through its check valve.
static func phase(angle: float,i: int) -> float:
	return angle+i*PI*.5

static func volume(angle: float,i: int) -> float:
	var a := phase(angle,i)
	return .5*floor(a/PI)+.25*(1.-cos(fposmod(a,PI)))

static func outlet(o: Dictionary,i: int) -> int:
	return o.boost[i] if o.has("boost") else -1

static func extra(o: Dictionary,j: int) -> int:
	return o.boost.count(j) if o.has("boost") else 0

static func pumped(o: Dictionary,j: int,start: float,angle: float) -> float:
	var air := 0.
	if o.has("boost"):
		for i in 2:
			if o.boost[i]==j: air += volume(angle,i)-volume(start,i)
	return air

# Flow is monotone even at crank dead centres because a tower must
# feed the rank. Search only at valve changes, never per frame.
static func until_full(o: Dictionary,j: int,start: float,left: float) -> float:
	var hi: float = TAU*left/o.flow[j]
	if not extra(o,j): return hi
	var lo := 0.
	for step in 40:
		var mid := (lo+hi)*.5
		if mid*o.flow[j]/TAU+pumped(o,j,start,start+mid)<left: lo = mid
		else: hi = mid
	return hi

static func accepts(s,i: int,j: int) -> bool:
	if i not in [0,1] or not active(s): return false
	var o: Dictionary = s.fleet.organ
	if outlet(o,i)==j: return false
	return j==-1 or (j in [i,i+1] and o.flow[j]>0. and remaining(s,j)>.000001)

static func divert(s,i: int,j: int) -> bool:
	if not accepts(s,i,j): return false
	collect(s)
	var o: Dictionary = s.fleet.organ
	if not o.has("boost"): o.boost = [-1,-1]
	o.boost[i] = j
	plan(s)
	return true

static func pressure(s,j: int) -> float:
	if j<0: return 0.
	return LOAD[j]*(.70 if seated(s,j) else (.82 if tuned(s,j) else 1.))*(1.-RELIEF_PERCENT*.01*spare(s))

static func preview(s,i: int,j: int) -> Vector3:
	return pump_forecast(s,pressure(s,j)-pressure(s,outlet(s.fleet.organ,i)))

static func pump_forecast(s,change: float) -> Vector3:
	var best: Vector3 = s.Honey.forecast(s,s.Honey.gear(s),change)
	if s.Honey.shifting(s) and s.couplings[4]:
		for k in 3:
			var next: Vector3 = s.Honey.forecast(s,k,change)
			if next.z>best.z: best = next
	return best

# Compare all sounding ranks at steady speed. Use mean air per turn here,
# leaving the actual piston phase and valve events to until_full().
static func estimate(s,rpm: float,i := -1,dest := -1) -> float:
	if rpm<=0.: return INF
	var o: Dictionary = s.fleet.organ
	var old := outlet(o,i) if i>=0 else -1
	var seconds := 0.
	for j in 3:
		var rate: float = o.flow[j]+extra(o,j)+int(j==dest)-int(j==old)
		if rate>0.: seconds = maxf(seconds,60.*remaining(s,j)/(rate*rpm))
	return seconds

static func comparison(before: float,after: float) -> String:
	if is_inf(after): return "Would stall"
	if is_inf(before): return "Restart   •   ~%.0fs at steady speed"%after
	return "Steady estimate   ~%.0fs → ~%.0fs"%[before,after]

static func waiting(s) -> int:
	var o: Dictionary = s.fleet.organ
	var rank := -1
	var most := .000001
	for j in 3:
		if o.flow[j]>0.: continue
		var left := remaining(s,j)
		if left>most:
			most = left
			rank = j
	return rank

# Rank unused stops by time to fill the slowest working rank, including
# the proposed one. At steady speed the shaft needs the same turns for
# existing ranks under every candidate. Only their shared rpm changes.
static func suggest(s,j: int,cache := {}) -> Dictionary:
	if j<0 or s.Honey.pending(s) or not s.couplings[4]: return {}
	var o: Dictionary = s.fleet.organ
	var torque := pressure(s,j)
	var key := [s.get_instance_id(),s.drive,s.governor,s.couplings[4],s.Honey.gear(s),s.Honey.shifting(s),
		s.Honey.torque(s),s.stall_torque(),s.drag(),s.gravity(),torque]
	if cache.get("key",[])!=key:
		cache.clear()
		cache.key = key
	# Only promise automatic completion if the live simulation can reach
	# the next chord. A free stop can return to an already working rank.
	# Reuse the result while the current pump stroke and load are unchanged.
	if active(s) and o.returns>o.spent and o.flow[j]==0:
		var h: Dictionary = s.fleet.hive
		var stroke := [o.stage,h.start,h.stop,o.spent,o.returns,o.flow[0],o.flow[1],o.flow[2],
			outlet(o,0),outlet(o,1),
			o.get("tuned",0),o.get("seated",0)]
		if cache.get("stroke",[])!=stroke:
			cache.stroke = stroke
			cache.automatic = is_finite(s.chord_forecast().finish)
		if cache.automatic:
			var crank := guide(s,true)
			if crank:
				crank.action = "Optional   •   "+crank.action
				crank.effect = crank.effect.replace("Steady estimate","Active pipes")
				crank.automatic = true
				return crank
			var effect := "Prepare the next chord or tune a pipe" if o.stage<SIZE-1 else "Tune the last pipes as they turn gold"
			return {"automatic":true,"action":"Returns will finish this chord","effect":effect}
	if connected(s)>=capacity(s): return {}
	var turns_left := 0.
	for k in 3:
		if o.flow[k]>0.: turns_left = maxf(turns_left,remaining(s,k)/(o.flow[k]+extra(o,k)))
	var left := remaining(s,j)
	var best := INF
	var pick := -1
	var highest := 0.
	var high_time := INF
	for i in 18:
		if o.to[i]>=0 or o.next[i]>=0 or i in o.rest: continue
		var rate: float = o.rates[i]
		if not cache.has(rate): cache[rate] = pump_forecast(s,torque*rate).z
		var rpm: float = cache[rate]
		var seconds := 60.*maxf(turns_left,left/rate)/rpm if rpm>0. else INF
		if rate>highest:
			highest = rate
			high_time = seconds
		if seconds<best:
			pick = i
			best = seconds
	if pick<0: return {}
	var effect := "Active pipes ~%.0fs at steady speed"%best
	if highest>o.rates[pick]+.00001:
		if is_inf(high_time): effect = "%.2f would stall   •   Pick ~%.0fs"%[highest,best]
		elif roundf(high_time)>roundf(best): effect = "Less load than %.2f   •   ~%.0fs → ~%.0fs"%[highest,high_time,best]
		else: effect = "Less load than %.2f   •   ~%.0fs"%[highest,best]
	return {"stop":pick,"rank":j,"seconds":best,"highest":highest,"high_time":high_time,
		"action":"Drag %.2f air/turn → %s"%[o.rates[pick],RANK[j]],"effect":effect}

# Leave existing assignments alone. Avoid asking for a drag just as
# a wheel finishes, or when its extra load slows another wheel too much.
static func guide(s,covered := false) -> Dictionary:
	if not active(s) or (not covered and waiting(s)>=0): return {}
	# Give the new Flute connection priority over optional crank advice.
	if count(s)==1 and upcoming(s,2) and not tuned(s,1): return {}
	var before := estimate(s,s.Honey.forecast(s,s.Honey.gear(s)).z)
	if is_inf(before): return {}
	var best := before-3.
	var result := {}
	for i in 2:
		if outlet(s.fleet.organ,i)>=0: continue
		for j in [i,i+1]:
			if not accepts(s,i,j): continue
			var after := estimate(s,preview(s,i,j).z,i,j)
			if after<5. or after>=best: continue
			best = after
			result = {"crank":i,"rank":j,"action":"Drag %s crank → %s"%["left" if i==0 else "right",RANK[j]],
				"effect":comparison(before,after)}
	return result

static func remaining(s,j: int) -> float:
	var o: Dictionary = s.fleet.organ
	var left: float = need(s,j)-o.air[j]-turns(s)*o.flow[j]
	if active(s) and o.has("boost"):
		left -= pumped(o,j,s.fleet.hive.start,s.Honey.travel(s))
	return maxf(0.,left)

static func collect(s):
	if not active(s): return
	var o: Dictionary = s.fleet.organ
	var d := turns(s)
	if o.has("boost"):
		for j in 3: o.air[j] += pumped(o,j,s.fleet.hive.start,s.Honey.travel(s))
	for i in 18:
		var j: int = o.to[i]
		if j<0: continue
		var v: float = d*o.rates[i]
		o.used[i] += v
		o.air[j] += v

# A tuned pipe speaks at lower pressure. Recompute the reflected
# torque without changing the pump displacement or its stop angle.
static func tuned(s,j: int) -> bool:
	return (int(s.fleet.organ.get("tuned",0)) & (1<<j))!=0

static func audible(s,j: int) -> bool:
	if not active(s) or j not in range(3) or tuned(s,j) or s.fleet.organ.flow[j]<=0: return false
	var left := remaining(s,j)
	return left>.0000001 and left<=need(s,j)*.5

# A completed pipe in the same rank is a reference for its own pitch.
# It can relieve a new pipe before the ordinary halfway tuning window.
static func matches(s,j: int,reference: int) -> bool:
	var n := count(s)
	if reference<0 or reference>=n or n>=SIZE or j not in range(3): return false
	if not SCORE[reference][j] or NOTES[reference][j]!=NOTES[n][j]: return false
	return active(s) and s.fleet.organ.flow[j]>0 and not tuned(s,j) and remaining(s,j)>.0000001

# Each earned key recalls its actual pipes, including any notes that
# do not belong to the chord in progress. Only exact matches tune it.
static func references(s,key: int) -> Dictionary:
	var refs := {}
	for j in 3:
		if matches(s,j,key): refs[j] = key
	return refs

static func best_chord(s) -> int:
	if not active(s): return -1
	var best := -1
	var hits := 0
	for key in count(s):
		var size := references(s,key).size()
		if size>hits:
			hits = size
			best = key
	return best

static func voice(s,j: int,reference := -1) -> bool:
	return voice_together(s,{j:reference})

# Check every reference before moving the valves. The governor should
# see one load change, independent of which end the player started at.
static func voice_together(s,refs: Dictionary) -> bool:
	if not refs: return false
	var mask := 0
	for j in refs:
		var id: int = refs[j]
		if id<0 and refs.size()>1: return false
		if not (audible(s,j) if id<0 else matches(s,j,id)): return false
		mask |= 1<<j
	var o: Dictionary = s.fleet.organ
	o.tuned = int(o.get("tuned",0)) | mask
	if refs.size()>1: o.harmony = int(o.get("harmony",0)) | mask
	update_load(s)
	s.Honey.tune(s)
	return true

static func seated(s,j: int) -> bool:
	return (int(s.fleet.organ.get("seated",0)) & (1<<j))!=0

static func can_seat(s,j: int) -> bool:
	if not active(s) or j not in range(3) or seated(s,j): return false
	var o: Dictionary = s.fleet.organ
	if not (int(o.get("harmony",0)) & (1<<j)) or not o.flow[j]: return false
	var left := remaining(s,j)
	return left>.0000001 and left<=need(s,j)*.5

static func seat(s,j: int,ref: int) -> bool:
	if not can_seat(s,j) or ref<0 or ref>=count(s): return false
	if not SCORE[ref][j] or NOTES[ref][j]!=NOTES[count(s)][j]: return false
	var o: Dictionary = s.fleet.organ
	o.seated = int(o.get("seated",0)) | (1<<j)
	update_load(s)
	s.Honey.tune(s)
	return true

static func update_load(s):
	var o: Dictionary = s.fleet.organ
	o.load = 0.
	for j in 3:
		o.load += (o.flow[j]+extra(o,j))*pressure(s,j)

static func plan(s):
	var o: Dictionary = s.fleet.organ
	o.load = 0.
	o.flow.fill(0.)
	for i in 18:
		var j: int = o.to[i]
		if j<0: continue
		o.flow[j] += o.rates[i]
	if o.has("boost"):
		for i in 2:
			if o.boost[i]>=0 and not o.flow[o.boost[i]]: o.boost[i] = -1
		if o.boost==[-1,-1]: o.erase("boost")
	update_load(s)
	if active(s):
		var h: Dictionary = s.fleet.hive
		h.travel = s.Honey.travel(s)
		h.anchor = s.shafts[4]
		h.start = h.travel
		var limit := INF
		for j in 3:
			if o.flow[j]>0.: limit = minf(limit,until_full(o,j,h.start,need(s,j)-o.air[j]))
		h.stop = h.start+limit
	s.Honey.tune(s)

static func can_queue(s,i: int,j: int) -> bool:
	if not open(s) or not s.fleet.has("organ") or count(s)>=SIZE-1 or i not in range(18) or j not in [-1,0,1,2]: return false
	var o: Dictionary = s.fleet.organ
	if o.to[i]>=0 or o.used[i]>0 or o.next[i]==j: return false
	if j>=0 and (not SCORE[o.stage+1][j] or o.next[i]<0 and 18-o.next.count(-1)>=capacity(s)): return false
	return true

# Only offer a shortcut on a wheel that has no part in this chord.
# Shared ranks stay available for live routing until the last note.
static func upcoming(s,j: int) -> bool:
	if j not in range(3) or not active(s) or count(s)>=SIZE-1: return false
	var o: Dictionary = s.fleet.organ
	return not SCORE[o.stage][j] and SCORE[o.stage+1][j]>0 and j not in o.next and 18-o.next.count(-1)<capacity(s) and waiting(s)<0

static func direct(s,i: int,j: int) -> bool:
	if not upcoming(s,j) or not can_queue(s,i,j): return false
	var o: Dictionary = s.fleet.organ
	return i not in o.rest and o.next[i]<0

static func queue(s,i: int,j: int) -> bool:
	if not can_queue(s,i,j): return false
	s.fleet.organ.next[i] = j
	return true

static func route(s,i: int,j: int) -> bool:
	if not open(s) or count(s)>=SIZE or s.Honey.pending(s) or i not in range(18) or j not in [-1,0,1,2]: return false
	init(s)
	var o: Dictionary = s.fleet.organ
	if i in o.rest or o.to[i]==j or o.next[i]>=0: return false
	if j>=0 and (remaining(s,j)<=.0000001 or o.to[i]<0 and connected(s)>=capacity(s)): return false
	collect(s)
	o.to[i] = j
	plan(s)
	return true

# Screen exchanges at steady speed, then run the leading candidate through
# the real valve events. Only recommend a gain on the entire chord.
static func refit(s,cache: Dictionary) -> Dictionary:
	if not active(s) or waiting(s)>=0 or s.Honey.pending(s) or not s.couplings[4]: return {}
	var o: Dictionary = s.fleet.organ
	var h: Dictionary = s.fleet.hive
	var key := [s.get_instance_id(),o.stage,h.start,h.stop,o.to.duplicate(),o.next.duplicate(),
		o.load,outlet(o,0),outlet(o,1),s.drive,s.governor,s.couplings[4],s.Honey.gear(s),
		s.Honey.shifting(s),s.Honey.torque(s),s.stall_torque(),s.drag(),s.gravity()]
	# With constant flow the remaining choices shrink as the pumps run.
	# Recheck a live offer every half turn until it expires or a valve changes.
	if cache.get("key",[])!=key or cache.pick and turns(s)>=cache.refresh:
		cache.key = key
		cache.pick = find_refit(s,o)
		cache.refresh = turns(s)+.5
	var pick: Dictionary = cache.pick
	if pick and is_finite(pick.saved) and remaining(s,pick.rank)<o.flow[pick.rank]: return {}
	return pick

static func find_refit(s,o: Dictionary) -> Dictionary:
	var best := estimate(s,pump_forecast(s,0.).z)-3.
	var pick := {}
	for i in 18:
		var rank: int = o.to[i]
		if rank<0 or is_finite(best) and remaining(s,rank)<o.flow[rank]: continue
		var seen := {}
		for k in 18:
			var rate: float = o.rates[k]
			if o.to[k]>=0 or o.next[k]>=0 or k in o.rest or rate==o.rates[i] or seen.has(rate): continue
			seen[rate] = true
			var diff: float = rate-o.rates[i]
			var rpm := pump_forecast(s,diff*pressure(s,rank)).z
			if rpm<=0.: continue
			var seconds := 0.
			for j in 3:
				var flow: float = o.flow[j]+extra(o,j)+(diff if rank==j else 0.)
				if flow>0.: seconds = maxf(seconds,60.*remaining(s,j)/(rpm*flow))
			if seconds<best:
				best = seconds
				pick = {"old":i,"spare":k,"rank":rank}
	if not pick: return {}
	var trial = s.simulation_copy()
	if not exchange(trial,pick.old,pick.spare,pick.rank): return {}
	var after = trial.advance_chord()
	if not is_finite(after.finish): return {}
	var saved: float = s.chord_forecast().finish-after.finish
	if saved<5.: return {}
	pick.saved = saved
	pick.change = after.start_torque-o.load
	return pick

# Keep the rank connected throughout so a paired crank stays engaged.
static func exchange(s,old: int,spare: int,rank: int) -> bool:
	if not active(s) or s.Honey.pending(s) or rank not in range(3): return false
	if old not in range(18) or spare not in range(18): return false
	var o: Dictionary = s.fleet.organ
	if o.to[old]!=rank or o.to[spare]>=0 or o.next[spare]>=0 or spare in o.rest: return false
	if remaining(s,rank)<=.0000001: return false
	var change: float = (o.rates[spare]-o.rates[old])*pressure(s,rank)
	if change>=0 and pump_forecast(s,change).z<=0: return false
	collect(s)
	o.to[old] = -1
	o.to[spare] = rank
	plan(s)
	return true

static func finish(s):
	collect(s)
	var o: Dictionary = s.fleet.organ
	var free := []
	var left := []
	for j in 3:
		left.append(maxf(0.,need(s,j)-o.air[j]))
	for i in 18:
		if o.to[i]>=0 and left[o.to[i]]<.0000001:
			o.to[i] = -1
			free.append(i)
	if left.max()<.0000001:
		# Only the three hardest-working pumps cool down for the next chord.
		o.rest.clear()
		for k in 3:
			var peak: float = o.used.max()
			if peak<.0000001: break
			var i: int = o.used.find(peak)
			o.rest.append(i)
			o.used[i] = 0.
		o.used.fill(0.)
		o.to = o.next
		o.next = zeros(-1)
		o.spent = 0
		o.erase("tuned")
		o.erase("harmony")
		o.erase("seated")
		o.erase("boost")
		o.stage += 1
		o.air.fill(0.)
		if o.stage==SIZE: o.rest.clear()
	else:
		for k in mini(free.size(),maxi(0,o.returns-o.spent)):
			o.spent += 1
			var j: int = left.find(left.max())
			o.to[free[k]] = j
			o.swaps += 1
			left[j] *= .5
	plan(s)
