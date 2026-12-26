extends RefCounted
## Northreach is a physical tree. One sun shaft feeds all installed
## arbors. The Crown's latch needs every outlying beacon, not a reset.
const Index = preload("res://indexer.gd")
const Relay = preload("res://relay.gd")
const NAMES = ["Dawn Gate","Forge","Mint","Foundry","Exchange","Quarry","Harbor","Kiln","Vault","Crown"]
const PARENT = [-1,0,0,1,2,1,2,3,4,0]
# Each street can turn freely at its arbor. Its pitch length stays fixed.
const BEARINGS = [-166,-104,86,-24,54,-147,149,-29,20,164]
# Direction, teeth, function and number of tool stations.
const PLAN = [
	[], [-85,40,"press",2], [-20,32,"mint",6],
	[-115,40,"press",3], [104,32,"mint",8],
	[-68,48,"press",4], [-117,40,"mint",5],
	[64,40,"press",2], [91,40,"mint",9], [-105,56,"orrery",12]
]

const SOURCE = Vector3(0,-1.25,-12.64)
const STEP = 9.6
const STAGES = ["Link","Tower","Beacon"]
const WORK = [18.0,24.0,22.0]
const COST = [22000,35000,44000]

static func rebate(i: int) -> int:
	return 7500 if i<7 else 12500

static func center(i: int) -> Vector3:
	var pos := SOURCE
	while i>=0:
		var a := deg_to_rad(BEARINGS[i])
		pos += Vector3(sin(a),0,cos(a))*STEP
		i = PARENT[i]
	return pos

# Keep each tool table and the engraving on its foundation concentric.
static func table_radius(i: int) -> float:
	return PLAN[i][1]*0.05

static func table_offset(i: int) -> Vector3:
	var angle := deg_to_rad(PLAN[i][0])
	return Vector3(sin(angle),0,cos(angle))*(1.6+table_radius(i))

static func ready(s, i: int) -> bool:
	if i<0 or i>=NAMES.size() or not s.complete(5) or s.north[i]>=3: return false
	if i==9:
		for j in 9:
			if s.north[j]<3: return false
	return i==0 or s.north[PARENT[i]]==3

# The Sun resumes paid work or an unfinished connection. When the
# player has several new paths to choose from, show the full map.
static func resume_site(s) -> int:
	if s.north_site>=0: return s.north_site
	if s.north[0]<3: return 0
	for stage in [2,1]:
		var i: int = s.north.find(stage)
		if i>=0: return i
	return 9 if ready(s,9) else -1

static func objective(s) -> String:
	if s.north[9]==3: return "Northreach restored   •   Polar sky lit"
	var site := resume_site(s)
	if site>=0:
		return NAMES[site]+"   •   "+["Connect the drive","Raise the tower","Light the beacon"][s.north[site]]
	if s.north.count(3)==1: return "Dawn Gate lit   •   Forge or Mint"
	return "Northreach   •   %d of 9 beacons toward the Crown"%s.north.count(3)

# The base wheel is keyed to the shaft even before the lens clutch
# closes. Counterweighted beacon views expose its front teeth.
static func can_push_hub(s) -> bool:
	var i: int = s.north_site
	return i>=4 and i%2==0 and s.couplings[4]!=0 and s.north[i]==2 and (balanced(s,i) or s.north_delivery>=0)

static func can_push(s) -> bool:
	var i: int = s.north_site
	if i<0 or not s.couplings[4]: return false
	# The finished approach already drives the common shaft. The tower
	# clutch stays open until payment, even while the player helps.
	if s.north[i]==1: return true
	if s.north_left<=0: return false
	if s.north[i]==0: return link_travel(s,i)>=PITCH
	return s.north[i]==2 and engaged(s,i)

static func price(s, i: int) -> int:
	return stage_price(i,s.north[i])

static func stage_price(i: int, stage: int) -> int:
	var tier := 0 if i==0 else (5 if i==9 else (i+1)/2)
	return roundi(COST[stage]*pow(1.27,tier)/100)*100

static func work_scale(i: int) -> float:
	return .65 if i==0 else (1.35 if i==9 else 1.)

static func link_work(i: int) -> float:
	return WORK[0]*work_scale(i)

static func work(s, i: int) -> float:
	return WORK[s.north[i]]*work_scale(i)

static func fraction(s, i: int) -> float:
	return maxf(0,1.0-s.north_left/work(s,i)) if s.north_site==i and s.north_left>0 else 0.0

# A shorter first stroke teaches the handwheel before the heavier lenses.
static func rim_fraction(i: int) -> float:
	return .25 if i<3 else .5

# Dawn Gate teaches the three strokes separately. The counterweight at
# the next towers seats partway up, unloading the line for Overdrive.
# At the outer islands the beacon picks up its lens midway instead.
static func change_at(s,i: int) -> float:
	if s.north[i]==0: return work(s,i)-relay_angle(i)
	if i>0 and s.north[i]==1: return work(s,i)*0.45
	if s.north[i]==2: return work(s,i)*(1.-rim_fraction(i))
	return 0.0

const BALANCED_LOAD := 5.0
const BALANCED_LENS := 9.0

# One parcel fits one specific lift. Shaft travel is the receipt, so
# loading a save or completing a trip offline needs no inventory flag.
const SUPPLIES := {3:5,4:6,7:8,8:9}

static func needs_weight(s, i: int) -> bool:
	var stage := 1 if i%2 else 2
	return s.north[i]<stage or (s.north[i]==stage and s.north_site!=i)

static func supplier(i: int) -> int:
	var source = SUPPLIES.find_key(i)
	return -1 if source==null else source

static func weight_price(s, i: int) -> int:
	return 0 if s.delivered(supplier(i)) else weight_cost(i)

static func can_balance(s, i: int) -> bool:
	if i<=0 or s.north_site>=0 or not ready(s,i): return false
	if s.delivered(supplier(i)): return s.north[i]==(1 if i%2 else 2)
	if i%2: return s.north[2]==3 and s.north[i]==1
	return i>=4 and s.north[1]==3 and s.north[i]==2

static func weight_cost(i: int) -> int:
	var tier := i/2
	if i%2==0: return 12000*tier*tier
	return 30000+6000*tier*tier

static func balanced(s, i: int) -> bool:
	return (s.north_weights & (1<<i))!=0

# Cut the collar once, when it is installed. Reversing the exchange
# later cannot change the mass of a counterweight already on the rail.
static func fit_weight(s, i: int):
	s.north_weights |= 1<<i
	if tooled(s,2): s.minted_weights |= 1<<i

static func minted(s, i: int) -> bool:
	return (s.minted_weights & (1<<i))!=0

static func weight_load(i: int, matched: bool) -> float:
	if i%2: return 2. if matched else BALANCED_LOAD
	return 4. if matched else BALANCED_LENS

static func lens_load(i: int) -> float:
	return 6. if i<3 else 17.0+i*0.65

static func pickup_load(s, i: int) -> float:
	return weight_load(i,minted(s,i)) if i%2==0 and balanced(s,i) else lens_load(i)

# Each pair of 16T idlers runs at twice shaft speed. Reflect the two
# bearing loads (0.25 N·m each) through that ratio. The second pair
# also turns the 32T hub against the 2 N·m seating cam.
const PAIR_LOAD := 2*.25*2
const HUB_LOAD := PAIR_LOAD*2+2.
const LIFT_DRAG := 3.

static func engaged(s, i: int) -> bool:
	return s.north_site==i and s.north_left>0 and s.north_left<=change_at(s,i)+1e-8

static func lift_drag(s) -> float:
	if s.north_left<=0: return 0.
	var i: int = s.north_site
	# Viscous drag reflects with squared speed. Before the second
	# pickup only two of the four idlers and no hub are turning.
	var drag: float = LIFT_DRAG*(s.RACE_DRAG if s.bearing_site==1 else 1.)
	if s.north[i]==0 and not engaged(s,i):
		return drag*(2*4)/(4*4+1)
	return drag

static func tower_load(i: int) -> float:
	return 15.0+i

static func force(s, i: int) -> float:
	# Suspended tower counterweights make the second stroke a torque test.
	if engaged(s,i):
		if s.north[i]==0: return HUB_LOAD
		return 2.0 if s.north[i]==1 else pickup_load(s,i)
	if s.north[i]==1 and balanced(s,i): return weight_load(i,minted(s,i))
	return [PAIR_LOAD,tower_load(i),3. if i<3 else 6.][s.north[i]]

static func supplies_stage(s, source: int, i: int) -> bool:
	return SUPPLIES.has(source) and SUPPLIES[source]==i and s.north[source]==3 and s.freight.has(source) and s.north[i]==(1 if i%2 else 2)

static func start(s, i: int, counterweight := false, shipment := -1) -> bool:
	if not ready(s,i) or s.north_site>=0 or not s.jobs.is_empty() or s.planned_job()>=0: return false
	# A shipped part is already paid for. Never substitute a local one.
	if shipment>=0 and (counterweight or not supplies_stage(s,shipment,i)): return false
	# Extras never create an order. A failed purchase leaves the
	# standard stroke available and the governor untouched.
	if counterweight:
		if not can_balance(s,i) or s.brass<price(s,i)+weight_price(s,i): return false
		s.brass -= weight_price(s,i)
		fit_weight(s,i)
	s.north_site = i
	s.latch_work = 0.
	s.latched_slot = 0
	s.north_delivery = shipment
	if not s.couplings[4]: s.couplings[4] = 1
	fund(s)
	return true

# Each run of five meshes reverses its parent and ends at 1:1.
# Record local offsets only when paid work actually engages, including
# automatic funding during offline travel. Zero preserves older saves.
const PITCH := TAU/32

# Sleep above the live tooth faces. The clutch takes its first bite
# at the matching phase, then slides home over one input tooth.
const FACE := 0.15
const PARK := FACE+0.002
const BITE := FACE-0.002

# Open the second pair only after whole turns of the 32T drive.
# Both the 16T spokes and the final 32T hub then meet their parked pose.
static func relay_angle(i: int) -> float:
	return 2*TAU if i==9 else TAU

static func link_travel(s, i: int) -> float:
	return maxf(0.,work(s,i)-s.north_left) if s.north_site==i and s.north_left>0 else 0.

static func pin_height(travel: float) -> float:
	if travel<=0: return PARK
	return BITE*(1.0-smoothstep(0,PITCH,travel))

static func pickup_height(s, i: int, stage: int) -> float:
	if s.north[i]>stage: return 0.0
	if s.north[i]<stage or s.north_site!=i or s.north_left<=0: return PARK
	return pin_height(work(s,i)-s.north_left)

static func direction_at(i: int) -> float:
	var direction := -1.0
	var parent: int = PARENT[i]
	while parent>=0:
		direction = -direction
		parent = PARENT[parent]
	return direction

static func seat(s, i: int) -> float:
	var stage: int = s.north[i]
	var direction := direction_at(i)
	# Wait for the next matching tooth. A bare sleeve or beacon has
	# no toothed input and can clamp at the current shaft angle.
	var shaft: float = s.shafts[4]
	var engage := shaft
	if stage==0 or (stage==1 and i!=0):
		engage = ceil(shaft/PITCH-1e-10)*PITCH
	var key := i*3
	var prior: float = s.north_seats.get(key,0.0) if stage>0 else 0.0
	s.north_seats[key+stage] = -direction*engage-prior
	return maxf(0,engage-shaft)

static func fund(s):
	var i: int = s.north_site
	var cost := price(s,i)
	if s.north_delivery>=0 and not s.delivered(s.north_delivery): return
	if s.brass>=cost-1e-7:
		if s.north_delivery>=0:
			fit_weight(s,i)
			s.north_delivery = -1
		s.brass = maxf(0,s.brass-cost)
		s.north_left = work(s,i)+seat(s,i)
		govern(s)

# The governor and the two gear previews use the same loaded equilibrium.
# Ignore the spring boost, which can run out before this cam is seated.
# Return the shaft's torque limit and sustained rpm without shifting it.
static func forecast(s, slot: int, next_load := -1.0, torque_drive := false) -> Vector2:
	var motor: float = s.stall_torque()
	var r: float = s.ratio(s.drive and not torque_drive)
	var current: float = s.gearing(s.couplings[4])
	var g: float = s.gearing(slot)
	if g==0.: return Vector2.ZERO
	var load := line_drag(s) if s.north[0]==3 else 0.0
	var weight := cam_load(s)
	if s.north_left>0:
		load += lift_drag(s)
		weight = force(s,s.north_site)
	var other: float = s.gravity()-weight*current
	if next_load>=0: weight = next_load
	var capacity := maxf(0,motor/r-other)/g
	var drag: float = s.drag()+load*(g*g-current*current)
	var drive := maxf(0,(capacity-weight)*g*r)
	var speed: float = drive*r*g/(motor/s.FREE_SPEED+drag*r*r)
	return Vector2(capacity,speed*60/TAU)

# At payment Windmill Auto moves its gear from brass to torque. A
# waiting tower must show the same capacity as the funded first tooth.
static func lift_capacity(s, slot: int, torque_drive := false) -> float:
	if not slot: return 0.
	var extra := 0.
	if s.clutch_fitted() and s.clutch_output()==4: extra = s.GEAR_TORQUE
	return forecast(s,slot,-1.,torque_drive).x+extra/(s.ratio(s.drive and not torque_drive)*s.gearing(slot))

# Northern lifts own the motor exclusively. The temporary spring can
# keep a marginal gear moving, so recommend ratios that hold without it.
enum Shift { NONE, REDUCTION, TORQUE, BOTH }

static func recovery(s) -> Shift:
	if s.north_left<=0: return Shift.NONE
	return required_shift(s,force(s,s.north_site))

static func required_shift(s, load: float) -> Shift:
	var slot: int = s.couplings[4]
	var motor: float = s.stall_torque()
	if slot and motor>load*s.ratio(s.drive)*s.gearing(slot): return Shift.NONE
	if slot!=1 and motor>load*s.ratio(s.drive)*s.gearing(1): return Shift.REDUCTION
	if slot and s.drive and motor>load*s.ratio(false)*s.gearing(slot): return Shift.TORQUE
	return Shift.BOTH

static func stalled(s) -> bool:
	return s.north_left>0 and s.speed<0.001 and s.gravity()*s.ratio(s.drive)>=s.motor_torque()

const ACTIONS = ["","1 for Reduction","X for Torque","X for Torque, then 1 for Reduction"]

# The governor operates the drum only. A light first stroke can mask
# a main drive that lacks the torque to pick up the lens at halfway.
static func lens_advice(s, i: int) -> String:
	var load := pickup_load(s,i)
	if s.lens_cam and i==s.north_site: return "Reduction set for 50%   •   Turn the rim when the arrow appears"
	if i<3: return "At 25%%   •   Rim engages at %.0f N·m   •   Trace the arrow to help"%load
	var shift := required_shift(s,load)
	var action: String = ACTIONS[shift]
	if shift==Shift.NONE: action = "Current gears can lift it"
	if s.governor and s.couplings[4]==2 and governor_slot(s,load)==1:
		action = "Governor shifts to Reduction"
	return "Lens and rim at 50%   •   "+String.num(load,2)+" N·m   •   "+action

static func advice(s) -> String:
	var shift := recovery(s)
	if shift==Shift.NONE: return ""
	var action: String = ACTIONS[shift]
	if not s.couplings[4]: return "Disconnected   •   "+action
	if stalled(s): return "Stalled   •   "+action
	if s.steady_speed(s.drive)>0: return "On spring boost   •   "+action+" for steady power"
	return "Slowing to a stop   •   "+action

# Select the faster steady shaft at a cam stop, using sustained motor
# torque. A passing spring boost should not leave a lift stalled later.
# Each bank unlocks one direction. Manual changes last to the next cam.
static func govern(s):
	if s.fleet: s.Air.govern(s)
	if not s.governor or not s.couplings[4] or (s.north_left<=0 and active_cam(s).is_empty() and Index.active(s).is_empty() and s.relays.is_empty()): return
	s.couplings[4] = governor_slot(s)

static func governor_slot(s, next_load := -1.0) -> int:
	var old: int = s.couplings[4]
	var best := old
	var top := -1.0
	for slot in [old,3-old]:
		var speed := forecast(s,slot,next_load).y
		if speed>top:
			top = speed
			best = slot
	return best if s.north[best+2]==3 else old

const BEACON_TORQUE := 4.0
const VALVE_TORQUE := .25
const PRESSES := [1,3,5,7]

# Each press owns one byte. The Quarry has eight valves across two banks.
static func valve_bit(i: int, j: int) -> int:
	return 1<<((i-1)*4+j)

static func valves(i: int) -> int:
	return PLAN[i][3]*(1 if i in [1,3] else 2)

static func primed(s, i: int) -> int:
	var mask: int = (s.primed>>((i-1)*4))&((1<<valves(i))-1)
	var count := 0
	while mask:
		mask &= mask-1
		count += 1
	return count

# Unboosted stall torque reflected through both gear pairs.
static func valve_gain(s) -> float:
	if not s.couplings[4]: return 0.
	return VALVE_TORQUE/(s.ratio(s.drive)*s.gearing(s.couplings[4]))

# Pair each press with the neighboring coin table in the production
# sequence. The originating machine cuts the tooling for its partner.
const SEAT_TORQUE := 2.
const DIE_PREMIUM := .5

static func paired(s, press: int) -> bool:
	return press in PRESSES and s.north[press]==3 and s.north[press+1]==3 and primed(s,press)==valves(press) and finished(s,press+1)==PLAN[press+1][3]

static func die_turns(source: int) -> int:
	return valves(source) if source in PRESSES else PLAN[source][3]

static func die_progress(s, press: int) -> float:
	if not s.die_orders.has(press): return 0.
	var order: Dictionary = s.die_orders[press]
	var remaining: float = order.finish-s.shafts[4]
	if remaining<=1e-8: return 1.
	return maxf(0.,1.-remaining*tool_ratio(order.source)/(TAU*die_turns(order.source)))

static func cut_die(s, source: int) -> bool:
	var press := source if source%2 else source-1
	if not paired(s,press) or s.north_site>=0 or not s.couplings[4]: return false
	if s.quadrants.has(press): return false
	if s.die_orders.has(press) and (die_progress(s,press)<1. or s.die_orders[press].source==source): return false
	var finish: float = s.shafts[4]+TAU*die_turns(source)/tool_ratio(source)
	s.die_orders[press] = {"source":source,"finish":finish}
	return true

static func tooled(s, target: int) -> bool:
	var press := target if target%2 else target-1
	if quadrant_progress(s,press)==1.: return true
	return s.die_orders.has(press) and s.die_orders[press].source!=target and die_progress(s,press)==1.

# Each pair machines six segments on its fitted spindle. The other
# workshop gets a matching set of tools when the last segment seats.
const QUADRANT_COST := [90000,160000,240000,360000]

static func quadrant_turns(source: int) -> int:
	return 6*die_turns(source)

static func quadrant_progress(s, press: int) -> float:
	if not s.quadrants.has(press): return 0.
	var order: Dictionary = s.quadrants[press]
	var remaining: float = order.finish-s.shafts[4]
	if remaining<=1e-8: return 1.
	var progress := maxf(0.,1.-remaining*tool_ratio(order.source)/(TAU*quadrant_turns(order.source)))
	return snappedf(progress,1./12) if absf(progress-snappedf(progress,1./12))<1e-12 else progress

static func can_route(s, source: int) -> bool:
	var press := source if source%2 else source-1
	return source in range(1,9) and s.north[9]==3 and not s.quadrants.has(press) and tooled(s,source)

static func route_quadrant(s, source: int) -> bool:
	if not can_route(s,source) or not s.couplings[4]: return false
	var press := source if source%2 else source-1
	var price: int = QUADRANT_COST[PRESSES.find(press)]
	if s.brass<price: return false
	s.brass -= price
	var finish: float = s.shafts[4]+TAU*quadrant_turns(source)/tool_ratio(source)
	s.quadrants[press] = {"source":source,"finish":finish}
	return true

static func press_torque(s) -> float:
	var total := BEACON_TORQUE*bonus(s,1)
	if s.primed:
		for i in PRESSES:
			if s.north[i]==3:
				total += VALVE_TORQUE*primed(s,i)
				if tooled(s,i): total += SEAT_TORQUE
	return total

static func bonus(s, first: int) -> int:
	var count := 0
	for i in range(first,9,2):
		if s.north[i]==3: count += 1
	return count

# Bearing friction and the working heads are downstream of Meridian.
# The same tooth count drives the artwork, inspection panel and load.
static func tool_ratio(i: int) -> float:
	return 32.0/PLAN[i][1]

static func line_drag(s) -> float:
	var total := 0.0
	for i in range(1,PLAN.size()):
		if s.north[i]>=2:
			total += (0.045+0.011*PLAN[i][3])*tool_ratio(i)**2
	# The Forge oils the transmission. The Mint rolls a relief into
	# each blank, adding a load reflected through its table gearing.
	if s.bearing_site==1: total *= s.RACE_DRAG
	if s.bearing_site==2: total += .45*tool_ratio(2)**2
	return total*(1.-.03*Relay.built(s)-.015*s.Silk.count(s))*(1.-s.Rose.bonus(s,1)*s.Rose.OIL)

# One blank per station per table revolution. Paired dies work on
# opposite faces and do not double output. Only lit beacons ship brass.
static func blanks(i: int) -> float:
	return PLAN[i][3]*tool_ratio(i)

static func throughput(s) -> float:
	var total := 0.0
	for i in range(2,9,2):
		if s.north[i]==3: total += blanks(i)
	return total

# Finishing a station raises the value of its output by a quarter.
# The number of blanks, cam timing and bearing friction stay unchanged.
const FINISH_BONUS := .25

static func finished(s, i: int) -> int:
	var count := 0
	var mask: int = s.burnished.get(i,0)
	for j in PLAN[i][3]: count += (mask>>j)&1
	return count

static func premium(s, i: int) -> float:
	var gain := FINISH_BONUS+(DIE_PREMIUM if tooled(s,i) else 0.)
	var job := cam_for(s,i)
	if not job.is_empty() and job.finish-s.shafts[4]<=1e-8: gain += cam_bonus(job)*.01
	return gain*finished(s,i)*tool_ratio(i)

static func relief(s) -> float:
	return blanks(2) if s.bearing_site==2 and s.north[2]==3 else 0.

static func premium_total(s, exclude := -1) -> float:
	var total := relief(s) if exclude!=2 else 0.
	for i in s.burnished:
		if i!=exclude and s.north[i]==3: total += premium(s,i)
	return total

# Six blanks per hub turn (the Mint) earn 25% in Reduction. Run the
# trade premium through the coupling once, just like the table shafts.
static func trade(s, extra_blanks := 0.0, exclude := -1, extra_premium := 0.0, extra_trade := 0.) -> float:
	var count := throughput(s)+extra_blanks
	if count<=0: return 1.
	return 1.0+trade_factor(s,count,s.couplings[4],exclude,extra_premium)*(1.+extra_trade+s.movements*s.Rounds.GAIN+.04*s.Glass.total(s)+s.Air.TRADE*s.Air.total(s,1)+s.Skyway.SHOP_TRADE*s.Skyway.shops(s)+.12*s.Organ.count(s)+.16*s.Delta.count(s)+.55*s.Prism.count(s)+.26*s.Helio.count(s)+.12*s.Rime.count(s)+.22*s.Ember.count(s)+.3*s.Orchard.count(s)+s.Weave.reward(s)+.4*s.Dial.count(s)+1.4*s.Rain.count(s)+.4*s.Ballast.count(s)+1.2*s.Cross.count(s)+2.*s.Optics.count(s)+5.*int(s.Sync.count(s)/2)+s.Peal.reward(s)+s.Etch.reward(s)+s.Road.reward(s)+s.Weir.reward(s)+s.Hours.reward(s)+s.Chorus.reward(s)+s.Rail.reward(s)+s.East.reward(s)+s.Falls.reward(s)+s.Canopy.reward(s)+s.Score.reward(s)+s.Duet.reward(s)+s.Wire.reward(s)+s.Post.reward(s)+s.Line.reward(s)+s.Skybridge.reward(s)+s.Lantern.reward(s)+s.Banner.reward(s)+s.Song.reward(s)+s.Parade.reward(s)+s.Beacons.reward(s)+.25*s.Locks.levels(s)[2]+(.05*s.Ice.count(s)+s.Wind.drag(s))*s.Honey.ratio(s.Honey.gear(s)))

static func trade_factor(s,count: float,slot: int,exclude := -1,extra_premium := 0.) -> float:
	var weight: float = s.gearing(slot)/s.gearing(1)
	return (pow(1.25,count/6.0)-1.0)*weight*(1.+(premium_total(s,exclude)+extra_premium)/count)

# Use the same reference gear through pickup, loaded travel and delivery.
# The brass per point is independent of the current additive trade score.
static func overdrive_unit(s) -> float:
	var count := throughput(s)
	if s.north[0]!=3 or count<=0: return 0.
	return s.yield_per_turn()/trade(s)*trade_factor(s,count,2)

# Quote an additive trade reward at fixed gearing. This isolates the
# permanent change in yield from the speedup when a job disengages.
static func trade_gain(s,points: float) -> float:
	if s.north[0]!=3: return 0.
	return s.yield_per_turn()*(trade(s,0.,-1,0.,points)/trade(s)-1.)

# Each finished station adds the same premium per main shaft turn.
# Evaluate one increment at the current ratio, including after the last polish.
static func station_gain(s, i: int) -> float:
	if i not in [2,4,6,8] or s.north[i]!=3: return 0.
	var after := trade(s,0.,-1,FINISH_BONUS*tool_ratio(i))
	return s.yield_per_turn()*(after/trade(s)-1.)

# Show what the beacon will change at the current ratio. Use brass per
# turn because extra bearing drag can change the steady rotation rate.
static func reward(s, i: int) -> String:
	if i==0: return "Open Forge and Mint"
	if i==9: return "Light the polar sky"
	var unlock := " + Lens weights" if i==1 else (" + Tower weights" if i==2 else "")
	if i==3: unlock = " + Auto Reduction"
	if i==4: unlock = " + Auto Overdrive"
	return beacon_gain(s,i)+unlock

static func beacon_gain(s, i: int) -> String:
	if not s.couplings[4]:
		if i%2: return "+4 N·m at motor"
		return String.num(blanks(i),1)+" blanks/hub turn"
	if i%2:
		var ratio: float = s.ratio(s.drive)*s.gearing(s.couplings[4])
		return "+%.1f N·m at hub"%(BEACON_TORQUE/ratio)
	var offset := -blanks(i) if s.north[i]==3 else 0.0
	var gain := 100*(trade(s,offset+blanks(i))/trade(s,offset,i)-1)
	return "+%.1f%% brass/turn"%gain

# Apportion only the trade premium, including each finished station once.
static func table_income(s, i: int) -> float:
	if i<=0 or i>=9 or s.north[i]!=3 or PLAN[i][2]!="mint": return 0.0
	return s.rate()*(1.0-1.0/trade(s))*(blanks(i)+premium(s,i)+(relief(s) if i==2 else 0.))/(throughput(s)+premium_total(s))

# Each pass cuts the leaf in its first half and feeds it automatically
# in its second. A hand delivery only replaces the remaining feed.
static func ready_leaf(s, press: int) -> int:
	var steps := 6.*quadrant_progress(s,press)
	return floori(steps) if fmod(steps,1.)>=.5 else -1

static func seat_leaf(s, press: int, index: int) -> bool:
	if index<0 or ready_leaf(s,press)!=index: return false
	var order: Dictionary = s.quadrants[press]
	order.finish = s.shafts[4]+TAU*(5-index)*die_turns(order.source)/tool_ratio(order.source)
	return true

# The Crown can hold one working cam and one queued pattern. Both heads
# must return to their starting indices without discarding any blanks.
const CAM_PRICE := 24000
const CAM_QUEUE := 2

static func ring_complete(s) -> bool:
	if s.quadrants.size()!=4: return false
	for press in PRESSES:
		if quadrant_progress(s,press)<1.: return false
	return true

static func cam_batch(press: int, table: int) -> int:
	var holes := valves(press)
	var stations: int = PLAN[table][3]
	var count := holes*ceili(24./holes)
	while count%stations: count += holes
	return count

static func cam_for(s, site: int) -> Dictionary:
	for job in s.cam_orders:
		if job.press==site or job.table==site: return job
	return {}

static func active_cam(s) -> Dictionary:
	for job in s.cam_orders:
		if job.finish-s.shafts[4]>1e-8: return job
	return {}

static func cam_head(s, job: Dictionary) -> int:
	if job.is_empty() or job.start-s.shafts[4]>1e-8 or job.finish-s.shafts[4]<=1e-8: return -1
	return job.press if job.transfer-s.shafts[4]>1e-8 else job.table

# The press charges a single return stroke over half a revolution.
# Store the unwrapped angle when spent so idle time cannot refill it.
static func return_charge(s,job: Dictionary) -> float:
	if job.is_empty() or cam_head(s,job)!=job.press or job.balanced.size()>=valves(job.press): return 0.
	var start: float = job.get("returned_at",job.start)
	return clampf((s.shafts[4]-start)*tool_ratio(job.press)/PI,0.,1.)

static func return_pressure(s,table: int,press: int) -> bool:
	var job := active_cam(s)
	if job.is_empty() or job.table!=table or job.press!=press or return_charge(s,job)<1.: return false
	var remaining := 2
	for j in valves(press):
		if j in job.balanced: continue
		job.balanced.append(j)
		remaining -= 1
		if not remaining: break
	job.returned_at = s.shafts[4]
	govern(s)
	return true

static func cam_bonus(job: Dictionary) -> int:
	return job.batch+3*job.get("profiles",0)

# Each quarter of press travel exposes one seat until the next quarter.
# Missing a seat never delays automatic handoff.
static func cam_seat(s,job: Dictionary) -> int:
	if job.is_empty() or cam_head(s,job)!=job.press: return 0
	return mini(3,floori(4.*cam_fraction(s,job)))

static func insert_ready(s,job: Dictionary) -> bool:
	return cam_seat(s,job)>job.get("last_seat",0) and job.balanced.size()==valves(job.press) and s.couplings[4] and s.speed>.001

static func fit_insert(s,press: int,target: int) -> bool:
	var job := active_cam(s)
	if not insert_ready(s,job) or press!=job.press or target not in [9,job.table]: return false
	job.last_seat = cam_seat(s,job)
	if target==9:
		job.rollers = job.get("rollers",0)+1
		govern(s)
	else:
		job.profiles = job.get("profiles",0)+1
	return true

static func cam_limit(s) -> float:
	var cut := Index.active(s)
	if cut: return minf(cut.finish,maxf(s.shafts[4],Index.trip(s,cut)))
	var job := active_cam(s)
	if job.is_empty(): return INF
	return job.transfer if cam_head(s,job)==job.press else job.finish

static func cam_load(s) -> float:
	if not s.cam_orders:
		return Index.active(s).get("load",0.)
	var head := cam_head(s,active_cam(s))
	if head<0: return (s.Rounds.LOAD if s.round_stop>0 else Relay.torque(s))+s.Glass.torque(s)+s.Silk.torque(s)+s.Air.load_at(s)+s.Skyway.load_at(s)+s.Rose.load_at(s)+s.Water.load_at(s)+s.Honey.load_at(s)
	# Cutting force is measured at the tool and reflected to the line.
	if head%2==0: return 2.*tool_ratio(head)
	var job := active_cam(s)
	var balance: float = job.balanced.size()/float(valves(head))
	return (24.+valves(head))*(1.-.65*balance)*tool_ratio(head)*pow(.85,job.get("rollers",0))

static func pending_cams(s) -> int:
	var pending := 0
	for job in s.cam_orders:
		if job.finish-s.shafts[4]>1e-8: pending += 1
	return pending

static func program_cam(s, press: int, table: int) -> bool:
	if press not in PRESSES or table-1 not in PRESSES or not ring_complete(s) or Index.done(s)<Index.SIZE: return false
	if not s.couplings[4] or pending_cams(s)>=CAM_QUEUE: return false
	if not cam_for(s,press).is_empty() or not cam_for(s,table).is_empty(): return false
	var batch := cam_batch(press,table)
	if s.brass<batch*CAM_PRICE: return false
	var start: float = s.shafts[4]
	var idle := active_cam(s).is_empty()
	if not idle: start = s.cam_orders.back().finish
	var transfer := start+TAU*batch/(valves(press)*tool_ratio(press))
	var finish: float = transfer+TAU*batch/(PLAN[table][3]*tool_ratio(table))
	s.brass -= batch*CAM_PRICE
	s.cam_orders.append({"balanced":[],"press":press,"table":table,"start":start,"transfer":transfer,"finish":finish,"batch":batch})
	if idle: govern(s)
	return true

static func cancel_cam(s, site: int) -> bool:
	var job := cam_for(s,site)
	if job.is_empty() or job.start-s.shafts[4]<=1e-8: return false
	s.brass += job.batch*CAM_PRICE
	s.cam_orders.pop_back()
	return true

static func cam_fraction(s, job: Dictionary) -> float:
	if s.shafts[4]<job.transfer-1e-8:
		return clampf((s.shafts[4]-job.start)/(job.transfer-job.start),0.,1.)
	return clampf((s.shafts[4]-job.transfer)/(job.finish-job.transfer),0.,1.)
