extends RefCounted

const NAMES = ["Gearmill", "Brassworks", "Skyport", "Great Bell"]
const COSTS = [12, 56, 300, 3450]
const YIELDS = [1, 5, 24, 80]
const PLOTS = [Vector3(-3.56,0,0.94), Vector3(3.56,0,0.94), Vector3(3.03,0,-3.54), Vector3(0,0,-1.4)]
const SAVE = "user://kingdom.cfg"
var brass := 0.0
var levels := [0, 0, 0, 0]
var rewinds := 0
var chimes := [0,0,0,0,0,0]
var banked_tunes := 0
var banked_freight := 0
var banked_returns := 0
const Chart = preload("res://polar_chart.gd")
# Store learned patterns separately from this era's pin crossings.
var learned_charts := 0
var guide := -1
var freight := {}
var drive := false
var muted := false

const REGIONS = ["Clockhaven","Sunwheel","Starwatch","Tideforge","Cloudspire","Meridian"]
const PROJECTS = [
	["Terraces","Roof spires","Windmill"],["Lantern row","Observatory","Orrery"],
	["Floodgates","Lift towers","Tidal wheel","Power coupling"],
	["Sky docks","Mooring masts","Silk balloons","Trade fleet"],
	["Viaduct","Zodiac dial","Celestial rings","Eternal sun"]
]
const PROJECT_COSTS = [
	[175,330,540],[2000,3290,4040],
	[4900,7200,8500,11950],[5150,7600,10800,14550],
	[24400,40000,61100,86500]
]
var projects := [0,0,0,0,0]
var suns := 0
const North = preload("res://north.gd")
var north := [0,0,0,0,0,0,0,0,0,0]
var governor := false
var dawn_return := false
var tower_cam := false
var lens_cam := false
var north_site := -1
var north_delivery := -1
var north_left := 0.0
var north_seats := {}
var primed := 0
var burnished := {}
var die_orders := {}
var quadrants := {}
var index_cuts := []
var cam_orders := []
var relays := {}
var relay_queue := {}
const Rounds = preload("res://rounds.gd")
const Glass = preload("res://glass.gd")
const Silk = preload("res://silk.gd")
const Air = preload("res://aerostat.gd")
const Skyway = preload("res://skyway.gd")
const Rose = preload("res://rose.gd")
const Water = preload("res://irrigation.gd")
const Honey = preload("res://honey.gd")
const Stars = preload("res://ephemeris.gd")
const Ice = preload("res://thaw.gd")
const Locks = preload("res://locks.gd")
const Wind = preload("res://wind.gd")
const Delta = preload("res://delta.gd")
const Prism = preload("res://prism.gd")
const Helio = preload("res://heliograph.gd")
const Rime = preload("res://rime.gd")
const Weave = preload("res://weaving.gd")
const Dial = preload("res://astrolabe.gd")
const Sync = preload("res://synchronizer.gd")
const Peal = preload("res://peal.gd")
const Etch = preload("res://engraving.gd")
const Weir = preload("res://weir.gd")
const Hours = preload("res://hours.gd")
const Chorus = preload("res://chorus.gd")
const Rail = preload("res://sunline.gd")
const Mosaic = preload("res://mosaic.gd")
const East = preload("res://eastworks.gd")
const Falls = preload("res://twinfalls.gd")
const Canopy = preload("res://canopy.gd")
const Score = preload("res://score.gd")
const Duet = preload("res://duet.gd")
const Wire = preload("res://skywire.gd")
const Line = preload("res://crown_line.gd")
const Skybridge = preload("res://skybridge.gd")
const Lantern = preload("res://lantern.gd")
const Banner = preload("res://banner.gd")
const Song = preload("res://songlines.gd")
const Parade = preload("res://procession.gd")
const Beacons = preload("res://beacons.gd")
const Post = preload("res://post.gd")
const Road = preload("res://causeway.gd")
const Optics = preload("res://optics.gd")
const Cross = preload("res://crossdrive.gd")
const Ballast = preload("res://ballast.gd")
const Rain = preload("res://rainworks.gd")
const Orchard = preload("res://orchard.gd")
const Ember = preload("res://ember.gd")
const Organ = preload("res://bellows.gd")
var fleet := {}
var silk := []
var shuttle := [0,0,0]
var windows := {}
var movements := 0
var combs := [0,1,2,-1]
var round_stop := 0.
var arrangements := []
var encore := -1
var north_weights := 0
var minted_weights := 0
# One radian of hub travel at full hand torque seats the next-stage latch.
const LATCH_WORK := 6.0
var latch_work := 0.0
# 1/2 are the standard ratios, 3/4 fit the same ratios with a weight.
var latched_slot := 0

# One pre-fitted clutch can wait for funds. No brass is reserved. The player
# may spend elsewhere, replace the order or pull the shaft off at any time.
var pair_mode := -1
var district_run := 0
var district_limit := 0
# Only the next heavy drum gets a delivery. The job owns the flight
# once funded, so stopping future orders never cancels paid freight.
var district_delivery := -1
enum Supply { NONE, BEARINGS, AIRSHIP, BOTH }
var order := 0
var ordered_slot := 0
var payment_shift := false
var payment_from_speed := false
# The bench and the district clutches share one automatic purchase.
var workshop_order := -1
var star_resume := 0
var star_pending_pair := 0
var supplier_after_star := 0
var dock_after := -1
var bell_chain := 0
var bell_after_mill := 0
# The opening spare can trace both sockets. Only the first order owns
# the spare or spends brass. The second waits for the first roof.
var opening_next := -1
var windmill_next := false
var spare_reserved := false
# Once the clutch engages, each added roof wheel keeps the angle at
# which the player left it, relative to the common output shaft.
var works_offsets := [0.0,0.0,0.0,0.0]
var mill_offsets := [0.0,0.0,0.0,0.0]
var seated := [0.0,0.0,0.0,0.0]
var feed_phase := [0.0,0.0,0.0,0.0]
# Screen projection and accumulated pointer angles lose a few microradians.
# A stroke ending on the guide must reach the same stop as an overshoot.
const STOP_EPSILON := 0.00002
const SEAT_LIMIT := 0.16
const BEARING_STOP := 0.22
const WORKS_TEETH := Vector2i(16,20)
const FOLLOWER_RATIO := float(WORKS_TEETH.x)/WORKS_TEETH.y
const FOLLOWER_STOP := 0.32
const FINAL_STOP := 0.40

# On the last pair the player can return to the copper input after
# back-driving it with gold. All three grips share one shaft angle.
func final_pair(id: int) -> bool:
	return id in [1,2] and levels[id]==4

func final_stroke(id: int) -> bool:
	return final_pair(id) and seated[id]>=WORK[id][0]*work_factor()*FOLLOWER_STOP-1e-8

func copper_stop(id: int) -> float:
	return WORK[id][0]*work_factor()*FINAL_STOP if final_stroke(id) else seat_limit(id)

# The upper pair is free until payment. The gold wheel back-drives
# the copper input. Store all hand travel in input radians.
func has_follower(id: int) -> bool:
	return id in [1,2] and levels[id]>=1

func follower_ratio(id: int) -> float:
	return absf(trains[0][0].steps[Train.JACK]) if id==2 else FOLLOWER_RATIO

# Gold followers require a whole brass piece. The first bearing
# collars and the Bell ring unlock at exactly half the price.
func workshop_grip_price(id: int) -> int:
	if final_pair(id): return ceili(cost(id)*0.44)
	if has_follower(id) or (id==0 and levels[0] in [1,2,3,4]): return ceili(cost(id)*0.5)
	if id==3 or (id in [1,2] and not levels[id]): return cost(id)/2
	return 0

# The first Brassworks and Skyport share a sliding bronze cover.
# The lock ring is below the lid, so closing it needs a fresh grip.
func shutter_stage(id: int) -> bool:
	return id in [1,2] and not levels[id] and seated[id]>=WORK[id][0]*work_factor()*BEARING_STOP-1e-8

func shutter_ready(id: int) -> bool:
	return workshop_order==id and shutter_stage(id) and next_workshop_grip(id)>0 and brass>=next_workshop_grip(id)

func close_shutter(id: int, radians: float) -> float:
	if not shutter_ready(id) or not is_finite(radians) or radians<=0: return 0.0
	return _advance_socket(id,radians,CARRIAGE_START)

func next_workshop_grip(id: int) -> int:
	if shutter_stage(id):
		return ceili(cost(id)*0.75) if seated[id]<WORK[id][0]*work_factor()*CARRIAGE_START-1e-8 else 0
	if final_stroke(id):
		return ceili(cost(id)*0.76) if seated[id]<copper_stop(id) else 0
	if id==3 and bell_fraction()>=FRAME_START-1e-8:
		return yoke_price() if bell_fraction()<FRAME_SEAT-1e-8 else 0
	return workshop_grip_price(id)

func follower_ready() -> bool:
	var id := workshop_order
	return has_follower(id) and brass>=workshop_grip_price(id) and seated[id]>=seat_limit(id) and follower_remaining()>1e-8

func follower_remaining() -> float:
	var id := workshop_order
	if not has_follower(id): return 0
	return maxf(0,WORK[id][0]*work_factor()*FOLLOWER_STOP-seated[id])*follower_ratio(id)

func turn_follower(radians: float) -> float:
	if not follower_ready() or not is_finite(radians) or radians<=0: return 0
	return _advance_socket(workshop_order,radians/follower_ratio(workshop_order),FOLLOWER_STOP)

# After the feed reaches the socket lip a locking ring drives the same
# spindle down into its well. The second grip costs no extra brass.
func has_bearing(id: int) -> bool:
	return (id==0 and levels[0] in [1,2,3,4]) or (id in [1,2] and not levels[id])

func bearing_ready(id: int) -> bool:
	if not has_bearing(id) or workshop_order!=id or brass<workshop_grip_price(id): return false
	return seated[id]>=seat_limit(id) and seated[id]<WORK[id][0]*work_factor()*BEARING_STOP-1e-8

func turn_bearing(id: int, radians: float) -> float:
	if not bearing_ready(id) or not is_finite(radians) or radians<=0: return 0
	return _advance_socket(id,radians,BEARING_STOP)

func planned_job() -> int:
	return order+3 if order else workshop_order

func plan_workshop(id: int) -> bool:
	if id<0 or id>=4 or starting() or not available(id) or brass>=cost(id): return false
	if star_resume and not jobs.has(5): bridge_gears[0] = WINDMILL_CLUTCH
	cancel_order()
	if sun_pair(): jobs[4].erase("next_pair")
	spare_reserved = id==1 and spare_press()
	workshop_order = id
	return true

func seat_limit(id: int) -> float:
	return WORK[id][0]*work_factor()*SEAT_LIMIT

func hand_socket(id: int) -> bool:
	return (id in [0,1,2] and levels[id] in [1,2,3,4]) or (id in [1,2,3] and not levels[id])

# The Skyport has a permanently installed handwheel. A partial
# stroke holds without placing an order or disturbing another plan.
func grip_site() -> int:
	if planned_job()<0 and levels[2] and available(2) and seated[2]<seat_limit(2): return 2
	return workshop_order

func can_seat(id: int) -> bool:
	if grip_site()!=id or not hand_socket(id): return false
	if final_stroke(id): return seated[id]<copper_stop(id) and brass>=next_workshop_grip(id)
	return seated[id]<seat_limit(id)

func seat(id: int, radians: float) -> float:
	if not can_seat(id) or not is_finite(radians) or radians<=0: return 0
	return _advance_socket(id,radians,FINAL_STOP if final_stroke(id) else SEAT_LIMIT)

func _advance_socket(id: int, radians: float, fraction: float) -> float:
	var prev: float = seated[id]
	var stop: float = WORK[id][0]*work_factor()*fraction
	seated[id] = stop if prev+radians>=stop-STOP_EPSILON else prev+radians
	return seated[id]-prev


# The newest workshop gear has a one-way clutch. Its hand input can
# overtake the arbor until the lift reaches its halfway stop. Only the
# lead over powered travel counts. Earlier wheels stay keyed to the shaft.
const ROOF_STOP := 0.5

# During the first parallel build the mill has a handwheel from the
# start. The press only has a usable rim once the walls are raised.
func paired_workshops() -> bool:
	if levels[0]!=1 or levels[1] or not jobs.has(1): return false
	return (jobs.size()==2 and jobs.has(0)) or (jobs.size()==1 and workshop_order==0)

func can_push_roof(id: int) -> bool:
	return id in [0,1,2] and levels[id] in [1,2,3,4] and jobs.has(id) and progress(id)<ROOF_STOP-1e-8

# First builds have no roof drive until the walls are up. After the
# shutter closes, the traveling ring can overrun its own feed shaft.
const CARRIAGE_START := 0.25

func can_push_carriage(id: int) -> bool:
	if id not in [1,2] or levels[id] or not jobs.has(id): return false
	var t := progress(id)
	return t>=CARRIAGE_START and t<ROOF_STOP-1e-8

# A second pawl on the gold follower catches at half travel.
# Always require a fresh grip so a held copper stroke cannot pass its stop.
const GOLD_STOP := .75

func can_push_gold(id: int) -> bool:
	if not has_follower(id) or not jobs.has(id): return false
	var t := progress(id)
	return t>=ROOF_STOP-1e-8 and t<GOLD_STOP-1e-8

func can_assist(id: int, gold := false) -> bool:
	if gold: return can_push_gold(id)
	return can_push_roof(id) or can_push_carriage(id)

# Radians are stored with the job so regrips and reloads preserve the
# split between hand travel and powered travel. Older saves omit the key.
func roof_share(id: int) -> float:
	return jobs[id].get("roof_hand",0.0)/jobs[id].angle if jobs.has(id) else 0.0

# On a first build the feed and bearing travel precedes the hoist.
# Credit that travel without adding it to the rotating carriage's phase.
func workshop_hand(id: int) -> float:
	if id<0 or id>=4 or not jobs.has(id): return 0.
	return jobs[id].get("fixture_hand",0.)+jobs[id].get("roof_hand",0.)

func push_roof(id: int, target: float, gold := false) -> float:
	if not is_finite(target) or not can_assist(id,gold): return 0
	var job: Dictionary = jobs[id]
	var left := maxf(job.angle*(1-(GOLD_STOP if gold else ROOF_STOP)),job.angle-target)
	var lead: float = job.left-left
	if lead<=1e-8: return 0
	job.left = left
	job.roof_hand = job.get("roof_hand",0.0)+lead
	# The Skyport screw reads cumulative job travel directly. Stacked
	# workshop wheels instead retain their own offset from the shaft.
	if id!=2 and levels[id]:
		var offsets: Array = mill_offsets if id==0 else works_offsets
		offsets[levels[id]-1] += lead
	return lead

# The outer drum can be turned by hand before the clutch engages.
# A pawl holds the work through cancellation and refitting. The stop
# stays below every cam change, so hand work never skips a stage.
const HAND_LIMIT := 0.25
const Train = preload("res://drive_train.gd")
const WINDLASS_RATIO := Train.ROOF_RATIO
const DOME_CAM := -0.24
const DOME_START := 0.84
const DOME_STOP := 0.94
const DOME_RATIO := Train.ROOF_RATIO
const DIAL_STOP := 0.5
var prepared := [0.0,0.0,0.0,0.0,0.0]

# Radians per second at the outer rim, including the Orrery's faster cam.
func rim_speed_limit(region: int) -> float:
	return 4.2 if region==2 and projects[1]==2 else 4.0

func hand_stop(region: int) -> float:
	return LIFTS[region-1][projects[region-1]][0]*work_factor()*HAND_LIMIT

# The Observatory, Tidal wheel and Sun engage a fresh pawl at the heavier cam.
# Older saves without the cam keep their original stop.
func hand_start(region: int) -> float:
	if region==2 and projects[1]==1 and phase_index(5)==1: return 0.5
	if region==3 and projects[2]==2 and phase_index(6)==1: return 0.5
	if region==5 and projects[4]==3 and phase_index(8)==1: return 0.5
	return 0.0

# A funded lift keeps its opening grip. hand_start and hand_remaining
# decide when the first pawl seats and when a second one engages.
func can_take_over(region: int) -> bool:
	return region>=1 and region<=projects.size() and jobs.has(region+3)

# The mill can be taking payment or building while the Windmill
# waits on the other side of the open input clutch.
func parked_rim(region: int) -> bool:
	return region>0 and (order==region or (region==1 and windmill_next))

# The Observatory leaves its handwheel accessible. Mechanical travel
# can be saved before choosing a motor pair or committing any brass.
func open_orrery(region: int) -> bool:
	return region==2 and projects[1]==2 and jobs.is_empty() and planned_job()<0 and not indexing_star()

# Count work already done under power against the current stroke.
func hand_remaining(region: int, allow_takeover := false) -> float:
	if region<1 or region>projects.size(): return 0
	if parked_rim(region) or (allow_takeover and open_orrery(region)):
		var stop := hand_stop(region)
		if footing_stage(region) and brass>=FOOTING_PRICE:
			stop *= LIFTS[1][1][2]/HAND_LIMIT
		return maxf(0,stop-prepared[region-1])
	if not jobs.has(region+3): return 0
	if couplings[region-1] and not (allow_takeover and can_take_over(region)): return 0
	var job: Dictionary = jobs[region+3]
	var stop := maxf(job.angle*(1-hand_start(region)-HAND_LIMIT),job.get("handoff",0.0))
	return maxf(0,job.left-stop)

# A dial grip opens its clutch on contact. Rims wait for positive travel.
# Explicitly opening the clutch still leaves it open after release.
func grip_rim(region: int):
	if not jobs.has(region+3) or not couplings[region-1]: return
	jobs[region+3].return_slot = couplings[region-1]
	uncouple(region)

func release_rim(region: int):
	var job: Dictionary = jobs.get(region+3,{})
	if not job.has("return_slot"): return
	couplings[region-1] = job.return_slot
	job.erase("return_slot")

func turn_rim(region: int, radians: float, allow_takeover := false) -> float:
	if radians<=0 or not is_finite(radians): return 0
	return _hand_travel(region,radians,hand_remaining(region,allow_takeover))

# After the plinth seats, the installed dial can back-drive the
# local shaft. The Zodiac face can also be seated by hand.
const QUAY_SEAT := 0.40
const QUAY_START := 0.50
const QUAY_STOP := 0.75
const TOW_START := 0.35
const TOWER_RATIO := float(Train.TIDE_PAIR.x)/Train.TIDE_PAIR.y
# Hand off when the second tower tops out and the fourth starts.
const TOWER_STOP := 0.70
const SPIRE_PIN_STOP := 0.40
const SPIRE_STOP := 0.45
const SPIRE_PIN_PRICE := 59000
const SPIRE_FINISH_PRICE := 75000
const CAGE_SEATED := 0.75
const CAGE_STOP := 0.90
const TOW_STOP := 0.60
# The dock can be back-driven again between the first two full baskets.
const INFLATE_SPAN := 0.44
const INFLATE_STEP := (1.0-INFLATE_SPAN)/2
const RAIL_START := TOW_START+(1-TOW_START)*INFLATE_SPAN
const RAIL_STOP := RAIL_START+(1-TOW_START)*INFLATE_STEP
const VIADUCT_START := HAND_LIMIT
const VIADUCT_SEAT := 0.40
# Hand off as the last arch starts rising. The motor locks the keystones.
const VIADUCT_STOP := 0.76
const RING_START := 0.65
const RING_STOP := 0.80
const RING_MARKS := 36
const MARKS_PER_TURN := 12.0
const RING_RATIO := MARKS_PER_TURN/RING_MARKS
const ZODIAC_RATIO := float(Train.DIAL_PAIR.x)/Train.DIAL_PAIR.y

# The local drum angle includes coast and hand travel with the fork
# disconnected. Normalize the engaged path to that measured input.
static func drum_step(node: int) -> float:
	var path: Train = trains[0][1]
	return path.speeds[node]/path.speeds[Train.DRUM]

func socket_drive(region: int) -> bool:
	return region in [1,2] and projects[region-1]==0 and (order==region or jobs.has(region+3))

# With just over half the price saved, the center key can
# back-drive the lantern tops. Leave room to retract before the pier
# starts at 38%. No deposit is deducted or refunded on a canceled plan.
const FINIAL_STOP := 0.36
const KEY_PRICE := roundi(PROJECT_COSTS[1][1]*0.52/50)*50
const FOOTING_PRICE := roundi(PROJECT_COSTS[1][1]*0.79/50)*50

# The center key must seat before the outer rim can lower it into the
# shutter and spread the deck. The paid dome stroke has its own pawl.
func footing_stage(region: int) -> bool:
	return region==2 and order==2 and projects[1]==1 and prepared[1]>0 and progress(5)>=FINIAL_STOP-1e-8

# The last lift has a second stop on the same 5:1 dial. Use actual
# shaft travel so a saved or cancelled order retains its position.
const ZODIAC_SEAT := 0.35
const INLAY_START := 0.63
const INLAY_STOP := 0.81

# Once the dial seats the cradle, its exposed input can raise the
# bearings another tenth of the lift while the motor is disconnected.
const CRADLE_STOP := 0.45
const CRADLE_PRICE := 49000

const DIAL_PIN_PRICE := 32000

# First raise the dial itself, then use the same 12:60 pair on the
# next lift to seat the cradle. Neither stroke can cross the load cam.
func dial_pinion_stage(region: int) -> bool:
	return region==5 and order==5 and projects[4] in [1,2] and prepared[4]>0 and progress(8)>=ZODIAC_SEAT-1e-8

func cradle_stage(region: int) -> bool:
	return projects[4]==2 and dial_pinion_stage(region)

# Copper seats the lower half of the spires. Once the full dial
# unlocks it can finish the stroke even if the player skipped copper.
func spire_pinion(region: int) -> bool:
	return spire_stage(region) and brass<SPIRE_FINISH_PRICE and progress(8)<SPIRE_PIN_STOP-1e-8

func spire_stage(region: int) -> bool:
	return region==5 and order==5 and projects[4]==3 and progress(8)>=ZODIAC_SEAT-1e-8

# With the copper input seated the roof can lift the rings to an
# intermediate stop. At full roof funding the pawl clears even if
# the player skipped copper. Shaft travel is the only saved state.
const ORRERY_INDEX := 0.43
const ORRERY_INDEX_PRICE := 2300
const ORRERY_ROOF_PRICE := 2900

func indexing_orrery(region: int) -> bool:
	if region!=2 or order!=2 or projects[1]!=2 or brass>=ORRERY_ROOF_PRICE: return false
	var work := progress(5)
	return work>=FINIAL_STOP-1e-8 and work<ORRERY_INDEX-1e-8

# Tooling unlocks at a savings threshold without spending brass.
func tooling_price(region: int) -> int:
	if region!=order: return 0
	if region==4: return ceili(PROJECT_COSTS[3][projects[3]]*0.75)
	if socket_drive(region): return PROJECT_COSTS[0][0]*4/5 if region==1 else PROJECT_COSTS[1][0]*5/8
	if region==5 and projects[4]==0: return PROJECT_COSTS[4][0]*4/5
	if region==5 and projects[4]==1: return DIAL_PIN_PRICE if dial_pinion_stage(region) else 24000
	if region==5 and projects[4]==2: return CRADLE_PRICE if cradle_stage(region) else 36500
	if region==5 and projects[4]==3:
		if spire_pinion(region): return SPIRE_PIN_PRICE
		return SPIRE_FINISH_PRICE if spire_stage(region) else 47500
	if region==1 and projects[0]==1: return PIER_PRICE
	if region==1 and projects[0]==2: return COLLAR_PRICE
	if region==3 and projects[2]==0: return SECOND_GATE_PRICE if second_gate() else FIRST_GATE_PRICE
	if region==3 and projects[2]==1: return 4050
	if region==3 and projects[2]==2: return AXLE_JOIN_PRICE if prepared[2]>0 and progress(6)>=AXLE_ALIGN-1e-8 else AXLE_ALIGN_PRICE
	if region==3 and projects[2]==3:
		if carriers_raised(): return CASTING_PRICE
		return CARRIER_PRICE if journals_seated() else JOURNAL_PRICE
	if region==2 and projects[1]==1: return KEY_PRICE
	if region==2 and projects[1]==2:
		return ORRERY_INDEX_PRICE if indexing_orrery(region) else ORRERY_ROOF_PRICE
	return 0

# Both roof trains expose the 12-tooth input after the foundation seats.
# The smaller stroke uses the same saved drum travel as the 36-tooth rim.
# Space the three Sunwheel tools and motor pickup 110 brass apart.
# The rim is available as soon as the player places the gears.
const COLLAR_PRICE := 320
const WINDMILL_STEP := 110
const WINDLASS_SEAT := 0.32
# The second stroke extends the horizontal axle to the back of the
# folded sail hub. The motor still unfolds the spars after payment.
const SAIL_CAM := 0.29
const TOWER_CAM := 0.4
const SAIL_SEAT := TOWER_CAM+(1.0-TOWER_CAM)*SAIL_CAM

func sail_shaft_stage(region: int) -> bool:
	return region==1 and projects[0]==2 and (order==1 or jobs.has(4)) and phase_index(4)==1

func pinion_price(region: int) -> int:
	if region==2: return 1650
	if region==1: return COLLAR_PRICE+WINDMILL_STEP if sail_shaft_stage(region) else COLLAR_PRICE-WINDMILL_STEP
	return PROJECT_COSTS[region-1][0]

func pinion_stop(region: int) -> float:
	if sail_shaft_stage(region): return SAIL_SEAT
	return WINDLASS_SEAT if region==1 else FINIAL_STOP

func pinion_stage(region := 2) -> bool:
	if region not in [1,2] or order!=region or projects[region-1]!=2: return false
	if not sail_shaft_stage(region) and brass>=tooling_price(region): return false
	return prepared[region-1]<hand_stop(region)*pinion_stop(region)/HAND_LIMIT-1e-7

func next_tool_price(region: int) -> int:
	if globe_stage(region): return GLOBE_PRICE
	if order==3 and tower_pull(region): return TOWER_PRICE
	if footing_stage(region): return FOOTING_PRICE
	return pinion_price(region) if pinion_stage(region) else tooling_price(region)

func inlay_stage(region: int) -> bool:
	return region==5 and projects[4]==1 and phase_index(8)==1

func pinion_remaining(region := 2) -> float:
	# The copper input shares the dock driver, one turn per drum turn.
	if sail_shaft_stage(region) and jobs.has(4):
		return maxf(0,jobs[4].left-jobs[4].angle*(1.-SAIL_SEAT))
	if spire_pinion(region) and brass>=SPIRE_PIN_PRICE:
		return maxf(0,hand_stop(5)*SPIRE_PIN_STOP/HAND_LIMIT-prepared[4])
	if dial_pinion_stage(region) and brass>=tooling_price(region):
		return maxf(0,hand_stop(5)*CRADLE_STOP/HAND_LIMIT-prepared[4])
	if inlay_stage(region) and progress(8)>=INLAY_START-1e-8:
		return maxf(0,jobs[8].left-jobs[8].angle*(1-INLAY_STOP))
	if not pinion_stage(region) or brass<pinion_price(region): return 0
	var stop := hand_stop(region)
	if prepared[region-1]<stop-1e-7: return 0
	return maxf(0,stop*pinion_stop(region)/HAND_LIMIT-prepared[region-1])

func turn_pinion(radians: float, region := 2) -> float:
	if not is_finite(radians) or radians<=0: return 0
	var left := pinion_remaining(region)
	return _hand_travel(region,left if radians>=left-STOP_EPSILON else radians,left)

const SOCKET_SEAT := 0.40
# When the final house emerges, back-drive the center wheel until
# its lift cam reaches half height. The motor seats the roofs.
const ROW_HOUSES := 15
const ROW_SPAN := 0.34
const LAST_HOUSE_START := 1.0-ROW_SPAN
const LAST_HOUSE_STOP := 1.0-ROW_SPAN/2

# Use the same shaft positions for the roof count and the lift cams.
static func row_start(index: int, count: int) -> float:
	return LAST_HOUSE_START*index/(count-1)

static func roofs_seated(progress: float) -> int:
	return clampi(1+floori((progress-ROW_SPAN)/LAST_HOUSE_START*(ROW_HOUSES-1)+1e-8),0,ROW_HOUSES)

func tooling_stop(region: int) -> float:
	# The fourth lift changes load exactly when the masts seat.
	if region==4: return TOW_START if projects[3]==3 else QUAY_SEAT
	if socket_drive(region): return SOCKET_SEAT
	if dial_pinion_stage(region): return CRADLE_STOP
	if spire_pinion(region): return SPIRE_PIN_STOP
	if spire_stage(region): return SPIRE_STOP
	if region==5: return VIADUCT_SEAT if projects[4]==0 else ZODIAC_SEAT
	if region==3 and projects[2]==0: return SECOND_GATE if second_gate() else FIRST_GATE
	if region==3 and projects[2]==1: return TIDE_SEAT
	if region==3: return CASTING_STOP if projects[2]==3 else LIFTS[2][2][2]
	if region==1: return PIER_SEAT if projects[0]==1 else LIFTS[0][2][2]
	if indexing_orrery(region): return ORRERY_INDEX
	return FINIAL_STOP if projects[1]==1 else DIAL_STOP

static func dome_rise(work: float) -> float:
	return smoothstep(lerpf(LIFTS[1][1][2],1,DOME_CAM),1,work)

func dome_drive(region: int) -> bool:
	return region==2 and projects[1]==1 and jobs.has(5) and progress(5)>=DOME_START-1e-8

func finial_drive(region: int) -> bool:
	return region==2 and projects[1]==1 and (order==2 or jobs.has(5)) and not dome_drive(region)

func sun_lift(region: int) -> bool:
	return region==5 and projects[4]==3 and jobs.has(8)

# The installed Zodiac remains accessible while the spires rise.
# The cage has a different spindle and only accepts a grip at full size.
func solar_cage(region: int) -> bool:
	return sun_lift(region) and progress(8)>=CAGE_SEATED-1e-8

func ring_drive(region: int) -> bool:
	return region==5 and projects[4]==2 and jobs.has(8) and progress(8)>=RING_START-1e-8

func dial_ratio(region: int) -> float:
	if ring_drive(region): return RING_RATIO
	if socket_drive(region) or finial_drive(region): return absf(drum_step(Train.SOCKET))
	if solar_cage(region): return absf(drum_step(Train.SOLAR_SPINDLE))
	if region==5 and projects[4]==0: return absf(drum_step(Train.CAPSTAN))
	if region==3: return TOWER_RATIO
	if region==1: return WINDLASS_RATIO
	if region==4: return absf(drum_step(Train.OUTER_DOCK))
	return ZODIAC_RATIO if region==5 else DOME_RATIO

# The first inlay is on the same shaft before and after funding.
# Leave the trade cam exactly at the mast pickup.
func seating_quay() -> bool:
	return order==4 or (jobs.has(7) and progress(7)<tooling_stop(4)-1e-8)

func quay_drive(region: int) -> bool:
	return region==4 and (seating_quay() or (jobs.has(7) and (projects[3]<3 or progress(7)>=RAIL_START-1e-8)))

# The exposed 12-tooth pinions can seat the first roof while the
# center key is still locked. Measure the stop on the same drum as
# the rim, so regripping, reordering and payment retain the work.
func first_roof_remaining(region: int) -> float:
	if order!=region or not socket_drive(region) or brass>=tooling_price(region): return 0.
	var seat := hand_stop(region)
	var work: float = prepared[region-1]
	if work<seat-1e-7: return 0.
	return maxf(0.,seat*ROW_SPAN/HAND_LIMIT-work)

func dial_remaining(region := 2, copper := false) -> float:
	if dial_pinion_stage(region) or spire_pinion(region): return 0
	if dome_drive(region):
		return maxf(0,jobs[5].left-jobs[5].angle*(1-DOME_STOP))
	if region==1 and projects[0]==1: return 0
	if ring_drive(region):
		return maxf(0,jobs[8].left-jobs[8].angle*(1-RING_STOP))
	var price := 0 if region==3 and projects[2]!=1 else tooling_price(region)
	if price or finial_drive(region) or (region==4 and seating_quay()):
		if brass<price: return first_roof_remaining(region) if copper else 0.
		var id := region+3
		var work := progress(id)
		var stop := tooling_stop(region)
		if work<HAND_LIMIT-1e-8 or work>=stop: return 0
		var angle: float = jobs[id].angle if jobs.has(id) else hand_stop(region)/HAND_LIMIT
		return angle*(stop-work)
	if socket_drive(region):
		var id := region+3
		if progress(id)<HAND_LIMIT-1e-8: return 0
		var last_row := progress(id)>=LAST_HOUSE_START-1e-8
		var stop := LAST_HOUSE_STOP if last_row else DIAL_STOP
		return maxf(0,jobs[id].left-jobs[id].angle*(1.0-stop))
	# Once the cage reaches full size, its equator can back-drive the
	# spindle. Leave the final ignition stroke to the loaded motor.
	if sun_lift(region):
		if progress(8)<HAND_LIMIT-1e-8: return 0
		var stop := CAGE_STOP if solar_cage(region) else SPIRE_STOP
		return maxf(0,jobs[8].left-jobs[8].angle*(1-stop))
	if region==5 and projects[4]==0:
		if not jobs.has(8) or progress(8)<VIADUCT_START-1e-8: return 0
		return maxf(0,jobs[8].left-jobs[8].angle*(1.0-VIADUCT_STOP))
	# Once the outer rim has seated the foundation, the collar can
	# finish the heavy tower stroke. Never drive through the cam change.
	if region==1:
		if projects[0]!=2 or not jobs.has(4) or progress(4)<HAND_LIMIT-1e-8: return 0
		var stop: float = jobs[4].get("handoff",0.0)
		return maxf(0,jobs[4].left-stop) if stop>0 else 0.0
	if region==3:
		if projects[2]!=1 or not jobs.has(6) or progress(6)<HAND_LIMIT-1e-8: return 0
		return maxf(0,jobs[6].left-jobs[6].angle*(1.0-TOWER_STOP))
	if region==4:
		if quay_drive(region):
			if projects[3]==3:
				return maxf(0,jobs[7].left-jobs[7].angle*(1.0-RAIL_STOP))
			if progress(7)<QUAY_START-1e-8: return 0
			return maxf(0,jobs[7].left-jobs[7].angle*(1.0-QUAY_STOP))
		if not jobs.has(7) or projects[3]!=3 or phase_index(7)!=1: return 0
		return maxf(0,jobs[7].left-jobs[7].angle*(1.0-TOW_STOP))
	if region not in [2,5]: return 0
	if projects[region-1]!=2 and not (region==5 and projects[4]==1): return 0
	var id := region+3
	if not jobs.has(id) or progress(id)<HAND_LIMIT-1e-8: return 0
	return maxf(0,jobs[id].left-jobs[id].angle*(1.0-DIAL_STOP))

# The three copper pinions share a single stamping stroke from
# the rim stop to the first roof. The center key bypasses the die.
# Prepared travel survives release, replanning and saving.
func roof_batch(region: int) -> float:
	return PROJECT_COSTS[region-1][0]*.2

func roof_brass_left(region: int) -> float:
	if order!=region or not socket_drive(region): return 0.
	var start := hand_stop(region)
	var span := start*(ROW_SPAN/HAND_LIMIT-1.)
	var used := clampf((prepared[region-1]-start)/span,0.,1.)
	return roof_batch(region)*(1.-used)

func turn_dial(radians: float, region := 2, copper := false) -> float:
	if radians<=0 or not is_finite(radians): return 0
	var ratio := dial_ratio(region)
	var stock := roof_brass_left(region) if copper else 0.
	var moved := _hand_travel(region,radians/ratio,dial_remaining(region,copper))*ratio
	if moved>0 and stock>0: brass += maxf(0.,stock-roof_brass_left(region))
	return moved

# Seat the journal first. Each paddle radian back-drives two input
# radians before the coupling reaches its halfway detent.
const PADDLE_RATIO := TOWER_RATIO

# After the miter shaft seats, a sail can drive the same drum back
# through the equal miter gears and the reciprocal roof reductions.
const SAIL_START := 0.715
const SAIL_STOP := 0.89

func sail_remaining() -> float:
	if projects[0]!=2 or not jobs.has(4) or progress(4)<SAIL_START: return 0
	return maxf(0,jobs[4].left-jobs[4].angle*(1.0-SAIL_STOP))

func turn_sail(radians: float) -> float:
	if not is_finite(radians): return 0
	return _hand_travel(1,radians,sail_remaining())

const PIER_START := 0.16
const PIER_GRIP := HAND_LIMIT
# The first pawl seats on the savings stroke. Payment frees the
# same grip for a second pull while the motor takes up the load.
const PIER_PRICE := 210
const PIER_SEAT := 0.52
const PIER_STOP := 0.72
# The shuttle advances one panel per 13% of shaft travel. Leave the
# solid apron and return stroke to the motor after four open grates.
const GATE_SPAN := 0.13
const FIRST_GATE := HAND_LIMIT+GATE_SPAN
const SECOND_GATE := HAND_LIMIT+2*GATE_SPAN
const GATE_STOP := HAND_LIMIT+4*GATE_SPAN
const FIRST_GATE_PRICE := 2500
const SECOND_GATE_PRICE := 3700

const TIDE_SEAT := 0.40
const FIRST_TOWER := 0.55
const LAST_TIP_START := 0.80
const LAST_TIP_STOP := 0.96
const TOWER_PRICE := PROJECT_COSTS[2][1]*4/5

func second_gate() -> bool:
	return brass>=SECOND_GATE_PRICE or (prepared[2]>0 and progress(6)>=FIRST_GATE-1e-8)

func tower_pull(region: int) -> bool:
	if region!=3 or projects[2]!=1: return false
	if jobs.has(6): return progress(6)>=LAST_TIP_START-1e-8 and progress(6)<LAST_TIP_STOP-1e-8
	return order==3 and prepared[2]>0 and progress(6)>=TIDE_SEAT-1e-8

func pier_remaining() -> float:
	if projects[0]!=1 or progress(4)<PIER_GRIP-1e-8: return 0
	if jobs.has(4): return maxf(0,jobs[4].left-jobs[4].angle*(1.0-PIER_STOP))
	if order!=1 or brass<tooling_price(1): return 0
	return maxf(0,hand_stop(1)/HAND_LIMIT*(PIER_SEAT-progress(4)))

func raise_pier(target: float) -> float:
	if not is_finite(target) or pier_remaining()<1e-7: return 0
	var angle: float = jobs[4].angle if jobs.has(4) else hand_stop(1)/HAND_LIMIT
	return _hand_travel(1,(target-progress(4))*angle,pier_remaining())

const AXLE_ALIGN := .34
const AXLE_ALIGN_PRICE := 4100
const AXLE_JOIN_PRICE := 6350

func axle_stop() -> float:
	# A fully stocked workshop can run through both stops in one pull.
	return AXLE_ALIGN if order==3 and brass<AXLE_JOIN_PRICE else LIFTS[2][2][2]

func axle_remaining() -> float:
	if projects[2]!=2 or progress(6)<HAND_LIMIT-1e-8: return 0
	if jobs.has(6):
		var stop: float = jobs[6].get("handoff",0.0)
		return maxf(0,jobs[6].left-stop) if stop>0 else 0.0
	if order!=3 or brass<tooling_price(3): return 0
	return maxf(0,hand_stop(3)/HAND_LIMIT*(axle_stop()-progress(6)))

func tool_ready(region: int) -> bool:
	if region==2 and globe_remaining()>1e-7: return true
	if footing_stage(region): return hand_remaining(region)>1e-7
	return pinion_remaining(region)>1e-7 or (region==1 and pier_remaining()>1e-7) or (region==3 and (gate_remaining()>1e-7 or axle_remaining()>1e-7 or paddle_remaining()>1e-7)) or dial_remaining(region)>1e-7

func slide_axle(target: float) -> float:
	var remaining := axle_remaining()
	if not is_finite(target) or remaining<=1e-7: return 0
	var angle: float = jobs[6].angle if jobs.has(6) else hand_stop(3)/HAND_LIMIT
	return _hand_travel(3,(target-progress(6))*angle,remaining)

# The roof keys seat at 50%. The globe then takes over the same
# drum, with a short first pull while the motor is awaiting payment.
const GLOBE_PRICE := 3500
const GLOBE_SEAT := 0.60
const GLOBE_STOP := 0.75

func globe_stage(region: int) -> bool:
	return region==2 and order==2 and projects[1]==2 and prepared[1]>0 and progress(5)>=DIAL_STOP-1e-8

func globe_remaining() -> float:
	if projects[1]!=2 or progress(5)<DIAL_STOP-1e-8: return 0
	if jobs.has(5): return maxf(0,jobs[5].left-jobs[5].angle*(1-GLOBE_STOP))
	if not globe_stage(2) or brass<GLOBE_PRICE: return 0
	return maxf(0,hand_stop(2)/HAND_LIMIT*(GLOBE_SEAT-progress(5)))

func lift_globe(target: float) -> float:
	if not is_finite(target) or globe_remaining()<=1e-7: return 0
	var angle: float = jobs[5].angle if jobs.has(5) else hand_stop(2)/HAND_LIMIT
	return _hand_travel(2,(target-progress(5))*angle,globe_remaining())

func gate_remaining() -> float:
	# Both gold tips back-drive a crank through its copper idler.
	# Let the motor seat the last tower, even on a full stroke.
	if tower_pull(3):
		if jobs.has(6): return maxf(0,jobs[6].left-jobs[6].angle*(1.-LAST_TIP_STOP))
		if brass<TOWER_PRICE: return 0
		return maxf(0,hand_stop(3)/HAND_LIMIT*(FIRST_TOWER-progress(6)))
	if projects[2] or progress(6)<HAND_LIMIT-1e-8: return 0
	if jobs.has(6): return maxf(0,jobs[6].left-jobs[6].angle*(1.0-GATE_STOP))
	if order!=3 or brass<tooling_price(3): return 0
	return maxf(0,hand_stop(3)/HAND_LIMIT*(tooling_stop(3)-progress(6)))

func pull_gate(progress_target: float) -> float:
	if not is_finite(progress_target) or gate_remaining()<1e-7: return 0
	var angle: float = jobs[6].angle if jobs.has(6) else hand_stop(3)/HAND_LIMIT
	return _hand_travel(3,(progress_target-progress(6))*angle,gate_remaining())

const JOURNAL_STOP := 0.35
# Four funding intervals between the rim and the powered final cast.
const JOURNAL_PRICE := 4900
const CARRIER_PRICE := 7250
const CASTING_PRICE := 9600
const CARRIER_STOP := 0.45
const CASTING_STOP := 0.55
const BLADE_START := 0.80
const BLADE_STOP := 0.92
const PADDLE_STOP := 0.60
const PINION_SLIDE := 0.70
const PINION_CONTACT := (1.0+PINION_SLIDE)/2
const COUPLING_STOP := 0.90

func journals_seated() -> bool:
	return prepared[2]>0 and progress(6)>=JOURNAL_STOP-1e-8

func carriers_raised() -> bool:
	return prepared[2]>0 and progress(6)>=CARRIER_STOP-1e-8

func sliding_pinions() -> bool:
	return projects[2]==3 and jobs.has(6) and progress(6)>=PINION_SLIDE-1e-8

func paddle_remaining() -> float:
	if projects[2]==2 and jobs.has(6) and phase_index(6)==1 and progress(6)>=BLADE_START-1e-8:
		return maxf(0,jobs[6].left-jobs[6].angle*(1-BLADE_STOP))
	if projects[2]!=3 or progress(6)<HAND_LIMIT-1e-8: return 0
	if jobs.has(6):
		var stop := COUPLING_STOP if sliding_pinions() else PADDLE_STOP
		return maxf(0,jobs[6].left-jobs[6].angle*(1-stop))
	if order!=3 or brass<tooling_price(3): return 0
	# A late start can cross every affordable stop in one turn.
	var limit := JOURNAL_STOP
	if brass>=CARRIER_PRICE: limit = CARRIER_STOP
	if brass>=CASTING_PRICE: limit = CASTING_STOP
	return maxf(0,hand_stop(3)/HAND_LIMIT*(limit-progress(6)))

func pull_paddle(radians: float) -> float:
	if radians<=0 or not is_finite(radians): return 0
	return _hand_travel(3,radians/PADDLE_RATIO,paddle_remaining())*PADDLE_RATIO

# Opening the motor clutch leaves one output linked to the drum
# for hand winding. An unfunded plan can select that fork as well.
func output_slot(region: int) -> int:
	if region==1 and windmill_next: return 1
	if order==region: return ordered_slot
	var slot: int = couplings[region-1]
	if not slot and prepared[region-1]>0 and open_orrery(region): return 1
	if slot or not jobs.has(region+3): return slot
	return jobs[region+3].get("hand_slot",1)

func _hand_travel(region: int, radians: float, remaining: float) -> float:
	var travel := minf(remaining,radians)
	if travel<=1e-7: return 0
	var k := region-1
	var slot := output_slot(region)
	if open_orrery(region):
		# Open the input clutch and back-drive only the reduction pair.
		slot = 1
		prepared[k] += travel
	elif parked_rim(region):
		prepared[k] += travel
	else:
		var job: Dictionary = jobs[region+3]
		grip_rim(region)
		# The hand still drives the output fork. Only material past the
		# cam reaches the roller, even on a stroke crossing the handoff.
		if slot==2 and (roller_stage(region) or (region==1 and sun_die)):
			var stamped := travel if job.get("handoff",0.)==0 else maxf(0,travel-(job.left-job.handoff))
			var payout := stamped*roller_batch(region)/TAU
			brass += payout
			job.stamped = job.get("stamped",0.)+payout
		job.left -= travel
		# A manual stroke can reach the cam boundary between physics
		# frames. Set the new load before another quote or save.
		change_cam(region+3)
	# The hand input back-drives only this fork. The motor stays isolated.
	shafts[k] += travel
	turns[k][slot-1] += travel/gearing(slot)
	couplings[k] = 0
	if remaining-travel<=1e-7: release_rim(region)
	return travel

func assembling(id: int) -> bool:
	return jobs.has(id) or (id>=4 and prepared[id-4]>0)


func order_price() -> int:
	if workshop_order>=0: return cost(workshop_order)
	if not order: return 0
	return project_price(order)+(lift_price(10-order) if pair_mode==1 else 0)

# A sequencing cam rides on the working drum. Its removal at the
# completion angle releases the normal brass order, including offline.
func queued_after() -> int:
	if order not in [3,4]: return 0
	var active := 7-order
	return active if jobs.has(active+3) and jobs[active+3].get("release_order",false) else 0

func stage_after(region: int,slot: int) -> bool:
	if region not in [3,4] or planned_job()>=0 or jobs.size()!=1: return false
	var active := 7-region
	if not jobs.has(active+3) or not couplings[active-1] or not stage(region,slot): return false
	jobs[active+3].release_order = true
	return true

# Pin the Windmill cam to the running drum. It holds the order until
# the final stretch that can cut exactly one more shared gear. The
# cutter advances by the slower drum's travel, including across a shift.
func cut_order() -> bool:
	var active := queued_after()
	return active!=0 and jobs[active+3].get("cut_index",-1)==bridge_gears.size() and bridge_gears.size()<GEAR_TURNS.size()

func cut_delay(active: int,slot: int) -> float:
	var id := active+3
	var current := local_ratio(id)
	if current<=0: return INF
	var other := gearing(slot)
	var left: float = jobs[id].left
	var need: float = GEAR_TURNS[bridge_gears.size()]*TAU-matching_angle
	var fork := cam_slot(active)
	if fork:
		var tail: float = jobs[id].handoff
		var after := gearing(fork)
		var shared := tail*minf(1.,other/after)
		# A negative delay means the shared run would have to begin
		# before the current stroke. Never rewind to recover missed work.
		if need<=shared: return (left-tail)/current+tail/after-need/minf(other,after)
		left -= tail
		need -= shared
	return left/current-need/minf(other,current)

func stage_cut(region: int,slot: int) -> bool:
	if not clutch_fitted() or bridge_gears.size()>=GEAR_TURNS.size(): return false
	if not stage_after(region,slot): return false
	if cut_delay(7-region,slot)<=1e-7:
		cancel_order()
		return false
	jobs[10-region].cut_index = bridge_gears.size()
	return true

func bridge_route(region: int,slot: int,mode: int) -> Dictionary:
	var trial = simulation_copy()
	var step: int = projects[region-1]
	match mode:
		0:
			if not trial.invest(region,step,slot) and not trial.stage(region,slot): return {}
		1:
			if not trial.stage_cut(region,slot): return {}
		2:
			if not trial.stage_after(region,slot): return {}
		_: return {}
	return pair_finish(trial,region)

# Before either lift turns, the Windmill waits for the full budget.
# Each lift still pays only at its own drum's engagement angle.
func plan_pair(first: int,slot: int,mode: int) -> bool:
	if first not in [3,4] or mode not in [0,1,2] or planned_job()>=0 or not jobs.is_empty(): return false
	if not clutch_fitted() or bridge_gears.size()>=GEAR_TURNS.size(): return false
	if not region_open(7-first) or complete(7-first) or not stage(first,slot): return false
	pair_mode = mode
	return true

func pair_route(first: int,slot: int,mode: int) -> Dictionary:
	var trial = simulation_copy()
	if not trial.plan_pair(first,slot,mode): return {}
	var delay: float = trial.funding_seconds(drive)
	var result := pair_finish(trial,7-first)
	result.wait = delay
	return result

func pair_finish(trial,region: int) -> Dictionary:
	var first := 10-region
	var second := region+3
	var index := bridge_gears.size()
	var step: int = projects[region-1]
	var finish: float = trial.lift_path(trial,first).finish
	if is_finite(finish) and trial.projects[region-1]==step:
		if trial.order!=region and not trial.jobs.has(second): return {}
		finish += trial.lift_path(trial,second).finish
	if not is_finite(finish): return {"finish":INF}
	return {"finish":finish,"brass":trial.brass,"fine":trial.precision_gear(index),"gears":trial.bridge_gears.size()-index}

func release_cam():
	if queued_after():
		jobs[10-order].erase("release_order")
		jobs[10-order].erase("cut_index")

func heavy_step(region: int,limit: int) -> int:
	if not deployment_ready(0): return -1
	for step in range(projects[region-1],limit):
		var spec: Array = LIFTS[region-1][step]
		if holding(spec[1])>0 or (spec.size()>2 and holding(spec[3])>0): return step
	return -1

func delivery_due(region: int) -> int:
	if district_run!=region or district_delivery<0 or projects[region-1]!=district_delivery: return 0
	return freight_price(PROJECT_COSTS[region-1][district_delivery])

func project_price(region: int) -> int:
	return lift_price(region+3)+delivery_due(region)

func can_supply(region: int,limit: int,supply: int) -> bool:
	match supply:
		Supply.NONE: return true
		Supply.BEARINGS: return bearing_site!=region and race_socket(region) and race_price()==0
		Supply.AIRSHIP: return heavy_step(region,limit)>=0
		Supply.BOTH: return can_supply(region,limit,Supply.BEARINGS) and can_supply(region,limit,Supply.AIRSHIP)
	return false

func stop_district():
	district_run = 0
	district_delivery = -1

# The winding drum carries one district's sequence. Each stop orders
# just the next job, and only a powered, connected finish can index it.
func start_district(region: int, slot: int, limit := 4, supply := Supply.NONE) -> bool:
	if region not in [3,4] or not jobs.is_empty() or planned_job()>=0: return false
	if limit<=projects[region-1] or limit>PROJECTS[region-1].size(): return false
	if not can_supply(region,limit,supply) or not stage(region,slot): return false
	if supply in [Supply.BEARINGS,Supply.BOTH]: fit_race(region)
	if supply in [Supply.AIRSHIP,Supply.BOTH]: district_delivery = heavy_step(region,limit)
	district_limit = limit
	district_run = region
	return true

func next_district(region: int):
	var delivery := district_delivery
	stop_district()
	var limit := district_limit
	if projects[region-1]>=limit or planned_job()>=0 or not jobs.is_empty(): return
	if start_district(region,couplings[region-1],limit): district_delivery = delivery

func district_path(region: int, slot: int, limit := 4, supply := Supply.NONE) -> Dictionary:
	var trial = simulation_copy()
	if not trial.start_district(region,slot,limit,supply): return {}
	return district_remaining(trial)

# A single Bell branch or Meridian lift can be shifted from Overview. A second
# order or a paired route needs its own shared-load comparison.
func live_district() -> int:
	if pair_mode>=0 or workshop_order>=0: return 0
	if order: return order if order in [3,4,5] and jobs.is_empty() else 0
	if jobs.size()!=1: return 0
	for site in [1,2,3,4,5]:
		if site<=2 and not changing_load(site+3): continue
		if jobs.has(site+3) and couplings[site-1]: return site
	return 0

# The first drum may already be paid and partway through a lift.
# Keep its shaft, cam, flight and funding state on both branches.
func district_alternative(slot: int, fast: bool = drive) -> Dictionary:
	var site := live_district()
	if not site or slot not in [1,2]: return {}
	var trial = simulation_copy()
	trial.shift(fast)
	if order: trial.ordered_slot = slot
	elif slot!=couplings[site-1] and not trial.fit(site,slot): return {}
	if site<=2:
		# Keep the same spring and inertia to the chime, then compare the
		# second fork against staying on this pair.
		var path := lift_path(trial,site+3,trial.can_set_cam(site) and not trial.cam_slot(site))
		return {"finish":path.finish,"timed":path.change_finish,"stop_percent":path.stop_percent,
			"change_torque":path.change_torque,"stop_capacity":path.stop_capacity}
	# The chosen fork carries into subsequent paid orders. Compare the
	# whole run on both paths, including funding and freight after the cam.
	var timed
	if not cam_slot(site) and trial.can_set_cam(site):
		timed = trial.simulation_copy()
		timed.toggle_cam(site)
	var route := district_remaining(trial)
	route.timed = INF
	if timed:
		var chime := StageQuote.new()
		timed._integrate(28800.,site+3,chime)
		if is_finite(chime.seconds):
			route.change_torque = timed.drum_capacity(site,timed.output_slot(site))
			route.timed = chime.seconds+district_remaining(timed).finish
	return route

func district_remaining(trial) -> Dictionary:
	var region: int = trial.live_district()
	var limit: int = trial.district_limit if trial.district_run else projects[region-1]+1
	var total := 0
	var elapsed := 0.
	var stops := []
	for step in range(projects[region-1],limit):
		total += trial.order_price()
		var path := lift_path(trial,region+3)
		elapsed += path.finish
		if not is_finite(elapsed):
			return {"finish":INF,"stop":PROJECTS[region-1][step],"stops":stops,"price":total,
				"stop_percent":path.stop_percent if stops.is_empty() else -1,"stop_capacity":path.stop_capacity}
		stops.append(elapsed)
	return {"finish":elapsed,"stops":stops,"price":total,"brass":trial.brass,
		"torque":trial.stall_torque(),"rate":trial.branch_rate()}

func stage(region: int, slot: int) -> bool:
	if region < 1 or region > 5 or not region_open(region) or complete(region): return false
	if jobs.has(region+3) or slot not in [1,2]: return false
	stop_district()
	star_resume = 0
	release_cam()
	if dock_after>=0 or windmill_next or (order!=region and (payment_shift or order in [1,2])): cancel_order()
	workshop_order = -1
	spare_reserved = false
	if test_slot: test_clutch(0)
	pair_mode = -1
	order = region
	ordered_slot = slot
	return true

# A one-shot main clutch on the brass counter. The local drum pair
# stays fitted. A manual main shift overrides the catch.
# A workshop catch runs Speed until this specific order takes payment.
# Disarming an unused catch restores the ratio in use before fitting it.
func workshop_catch() -> bool:
	return workshop_order>=0 and (payment_shift or jobs.is_empty())

func toggle_workshop_catch() -> bool:
	if not workshop_catch(): return false
	if payment_shift:
		var restore_fast := payment_from_speed
		payment_shift = false
		payment_from_speed = false
		shift(restore_fast)
	else:
		var was_fast := drive
		shift(true)
		payment_from_speed = was_fast
		payment_shift = true
	return true

func toggle_payment(region: int) -> bool:
	if not region or order!=region: return false
	if payment_shift:
		payment_shift = false
		shift(false)
		return true
	if drive or not jobs.is_empty(): return false
	shift(true)
	payment_shift = true
	return true

func cancel_order(engaging := false):
	if not engaging: stop_district()
	supplier_after_star = 0
	dock_after = -1
	bell_chain = 0
	bell_after_mill = 0
	var resume := star_resume
	star_resume = 0
	opening_next = -1
	windmill_next = false
	if not engaging and order==1: return_feed()
	if not engaging and order==2 and indexing_star(): bridge_gears[0] = WINDMILL_CLUTCH
	if not engaging and order==2 and separate_bearing(): star_rollers = false
	release_cam()
	if payment_shift: shift(payment_from_speed)
	payment_shift = false
	payment_from_speed = false
	workshop_order = -1
	spare_reserved = false
	pair_mode = -1
	order = 0
	ordered_slot = 0
	if resume and indexing_star() and not jobs.has(5): stage(2,resume)
	elif not indexing_star(): star_pending_pair = 0

func winding_charge() -> float:
	return 4.0 if complete(1) else 2.0

func work_factor(extra_suns := 0, star := guide) -> float:
	# A restored sun leaves a permanent set of tackle for the next era.
	return 1.0 / sqrt(1.0+(suns+extra_suns+int(star==Chart.KEY))*0.5)


# The spring applies constant assist torque over a finite input angle.
# Each saved charge unit pays for a quarter turn. Keep the old 0–12
# scale so existing saves retain their fraction of a full winding.
const CHARGE_ANGLE := TAU/4
const CAPACITY = 12.0
const BOOST = 0.14
var reserve := 0.0
# The spare can drive the second mill's spring fork or discount the first
# press. A reserved press keeps first claim until paid or cancelled.
var spare_in_mill := false

func spring_unlocked() -> bool:
	return levels[0]>=4 or (levels[0]>=2 and spare_in_mill and not spare_reserved)

var spring_burst := false
# Same shaft centers, same stored energy. Changing from a 24:24 pair
# to 12:36 triples the barrel travel per turn of the motor.
const SPRING_PAIRS := [Vector2i(24,24), Vector2i(12,36)]

func spring_ratio(burst: bool = spring_burst) -> float:
	var pair: Vector2i = SPRING_PAIRS[int(burst)]
	return float(pair.y)/pair.x

func charge_angle() -> float:
	return CHARGE_ANGLE/spring_ratio()

func spring_assist(burst: bool = spring_burst) -> float:
	return (.40 if guide==Chart.FLAME else BOOST)*spring_ratio(burst)

# Drop the fork once for a full winding. Each click still has to
# reach the ratchet. A burst cannot be topped up under load.
func spring_pull(burst: bool) -> bool:
	if not spring_unlocked() or spring_burst: return false
	var slots := wind_slots()
	if not slots and not burst: return false
	queued_winds += slots
	spring_burst = burst
	return true

const CLICK := TAU/6
const TAP_SPEED := TAU*1.5
var queued_winds := 0
var wind_ticks := 0
# The pawl catches twice per charging click. A short return takes up
# slack on the next pull, even across pointer releases or saved games.
const PAWL_PITCH := CLICK/2.0
var crank_slack := 0.0
var crank := 0.0
var stroke := 0.0
const LOCAL = Train.LOCAL
static var trains := [[Train.build(false,0),Train.build(false,1),Train.build(false,2)],
	[Train.build(true,0),Train.build(true,1),Train.build(true,2)]]
var couplings := [0,0,0,0,0]
# The Sunwheel clutch can close its input alone. One tooth of
# shaft travel seats the dog. Only wheel angles survive a save.
var test_slot := 0
var test_remaining := 0.0

func can_test_clutch() -> bool:
	return not couplings[0] and planned_job()<0 and jobs.is_empty() and not windmill_next and region_open(1) and not complete(1)

func test_clutch(slot: int):
	if slot not in [1,2] or not can_test_clutch():
		slot = 0
	if slot==test_slot: return
	test_slot = slot
	test_remaining = TAU/LOCAL[slot-1].x if slot else 0.

func test_input() -> int:
	return test_slot if test_remaining<=0 else 0

# Input radians delivered to each physical gear set. Switching dogs
# leaves the disconnected gears exactly where they stopped.
var turns := [[0.0,0.0],[0.0,0.0],[0.0,0.0],[0.0,0.0],[0.0,0.0]]
var shafts := [0.0,0.0,0.0,0.0,0.0]

static func gearing(slot: int) -> float:
	return trains[0][slot].speeds[Train.DRUM]

func local_ratio(id: int) -> float:
	if id<Train.SITES: return -trains[0][0].speeds[Train.ARBOR+id]
	return gearing(couplings[id-4]) if id >= 4 else 1.0

# Before the Bell, three indexed press strokes can make the first
# bridge gear. Later the two powered hoists share the same blank.
# A partly cut blank can be finished at the foundry for brass.
const GEAR_TURNS := [1.,2.,3.]
const GEAR_PRICES := [12000,32000,70000]
const GEAR_TORQUE := 2.
const GEAR_YIELD := .15
var bridge_gears := []
# Bit i belongs to the actual gear, even after it moves between drives.
var precision_mask := 0

func precision_gear(index: int) -> bool:
	return index in [1,2] and (precision_mask & (1<<index))!=0

func precision_count(site: int) -> int:
	if not precision_mask: return 0
	var count := 0
	for i in range(1,bridge_gears.size()):
		if bridge_gears[i]==site and precision_gear(i): count += 1
	return count

func bridge_torque() -> float:
	return gear_count(3)*GEAR_TORQUE+precision_count(3)

func bridge_yield() -> float:
	return gear_count(4)*GEAR_YIELD+precision_count(4)*.05

var matching_angle := 0.

const SECTOR_PRICE := 30
const SECTOR_ANGLE := TAU/3.
# The scrap rollers work on the output arbor for three turns before
# the normal feed. Their drag lasts through the punch downstroke.
const SCRAP_TURNS := 3
const SCRAP_DRAG := .55
var milling_scrap := false
var strike_at := 0.
var last_strike := 0.
# The stop selects the roof that receives the first finished gear.
# Changing it never restarts the punch or consumes additional brass.
var forge_site := 0
# Paid blanks still in the tray, excluding the piece under the punch.
var forge_stock := 0

func forge_price() -> int:
	return (3-sectors())*SECTOR_PRICE

# The current blank has already passed the guide. Only replace future
# scrap with brass. load_sector consumes this stock on successive impacts.
func spare_feeds() -> int:
	if not forge_site or not strike_at or not early_press() or bridge_gears: return 0
	return maxi(0,2-sectors()-forge_stock)

func prepay_feeds(count: int) -> bool:
	if count<1 or count>spare_feeds() or brass<count*SECTOR_PRICE: return false
	brass -= count*SECTOR_PRICE
	forge_stock += count
	return true

func order_brass_gear() -> bool:
	if not early_press() or bridge_gears or strike_at or brass<forge_price(): return false
	if not load_sector(): return false
	forge_stock = 2-sectors()
	brass -= forge_stock*SECTOR_PRICE
	forge_site = 3
	return true

func return_stock():
	brass += forge_stock*SECTOR_PRICE
	forge_stock = 0

func can_forge_auto() -> bool:
	return early_press() and bridge_gears.is_empty() and complete(1)

func forge_name(site: int) -> String:
	return "Windmill Auto" if site==WINDMILL_CLUTCH else NAMES[site-3]

func forge_destination(site: int) -> bool:
	return site in [3,4] or (site==WINDMILL_CLUTCH and can_forge_auto())

func route_scrap(site: int) -> bool:
	if not early_press() or bridge_gears or (site and not forge_destination(site)) or site==forge_site: return false
	if site and not strike_at and not load_sector(true): return false
	if not site: return_stock()
	forge_site = site
	return true

# Forecast on a private copy, stopping at physical impacts. Loading
# another piece can change the shaft drag before the next strike.
func forge_seconds() -> float:
	return simulation_copy().run_forge()

# Mutates a forecast copy so both the ETA and post-fit output use
# the load at the last downstroke, including any finished lifts.
func run_forge() -> float:
	var destination := forge_site
	if not forge_site: return INF
	var elapsed := 0.
	for piece in range(sectors(),3):
		if not strike_at: return INF
		var hit := StageQuote.new()
		_integrate(28800.,WATCH_STRIKE,hit)
		if not is_finite(hit.seconds): return INF
		elapsed += hit.seconds
	return elapsed if bridge_gears and bridge_gears[0]==destination else INF

func early_press() -> bool:
	return levels[1]>=2 and not levels[3]

func sectors() -> int:
	return 3 if bridge_gears else clampi(roundi(matching_angle/SECTOR_ANGLE),0,2)

func load_sector(scrap := false) -> bool:
	if not early_press() or strike_at or bridge_gears: return false
	if forge_stock:
		forge_stock -= 1
		scrap = false
	elif not scrap:
		if brass<SECTOR_PRICE: return false
		brass -= SECTOR_PRICE
	milling_scrap = scrap
	# Leave the final quarter of a revolution clear for the downstroke.
	# A late feed waits in the guide until the punch rises again.
	strike_at = (floor(output_angle/TAU+.25)+1.+(SCRAP_TURNS if scrap else 0))*TAU
	return true

func matching_ratio() -> float:
	if bridge_gears.size()>=GEAR_TURNS.size() or not jobs.has(6) or not jobs.has(7): return 0.
	return minf(local_ratio(6),local_ratio(7))

# Both drum stops and the tooth crossing are measured in shared
# radians from the start of this stroke, never in rendered frames.
func cut_stroke(angle: float):
	var rate := matching_ratio()
	if rate<=0: return
	var until_stop := rate*minf(jobs[6].left/local_ratio(6),jobs[7].left/local_ratio(7))
	var index := bridge_gears.size()
	var needed: float = TAU*GEAR_TURNS[index]-matching_angle
	cut_gears(angle*rate)
	while index<bridge_gears.size():
		if index>0 and absf(until_stop-needed)<.000001: precision_mask |= 1<<index
		index += 1
		if index<bridge_gears.size(): needed += TAU*GEAR_TURNS[index]

func cut_gears(travel: float):
	matching_angle += travel
	while bridge_gears.size()<GEAR_TURNS.size():
		var mark: float = TAU*GEAR_TURNS[bridge_gears.size()]
		if matching_angle<mark-1e-8: return
		matching_angle = maxf(0.,matching_angle-mark)
		bridge_gears.append(0)
	matching_angle = 0.

func bridge_price(index: int) -> int:
	if early_press() and index==0 and bridge_gears: return 0
	if not levels[3] or index<0 or index>=GEAR_TURNS.size() or index>bridge_gears.size(): return -1
	if index<bridge_gears.size(): return 0
	return maxi(1,ceili(GEAR_PRICES[index]*(1.-matching_angle/(TAU*GEAR_TURNS[index]))-1e-7))

# Sunwheel drives one automatic clutch. Keep its setting separate
# from its output so a forecast or offline step can cross many lifts.
const WINDMILL_CLUTCH := 6

# The same gear can index the three Starwatch lifts instead of driving
# either roof. A notch trips only when a lift finishes. It carries the
# last engaged ratio forward and never overwrites another purchase.
const STAR_INDEX := 7

func indexing_star() -> bool:
	return not bridge_gears.is_empty() and bridge_gears[0]==STAR_INDEX

func can_index_star() -> bool:
	return early_press() and clutch_available(0) and levels[2]>0 and projects[1]<2 and (planned_job()<0 or order==2)

# A new route can reserve the dome ratio before the first payment.
func can_program_dome() -> bool:
	return projects[1]==0 and not jobs.has(5) and not order and can_index_star() and not indexing_star()

func index_star(pair := 1, downshift := false) -> bool:
	if downshift and (pair!=2 or not can_program_dome()): return false
	if pair not in [1,2] or not can_index_star() or indexing_star(): return false
	if not jobs.has(5) and order!=2:
		if brass>=lift_price(5):
			if not invest(2,projects[1],pair): return false
		elif not stage(2,pair): return false
	bridge_gears[0] = STAR_INDEX
	return queue_star(1) if downshift else true

# Give a Bell supplier the next payment without removing the gear
# from Starwatch. A lift already turning can finish during this order.
func defer_supplier(id: int) -> bool:
	if id not in [1,2] or order!=2 or not star_supplier(id): return false
	supplier_after_star = id
	return true

func star_supplier(id: int) -> bool:
	if supplier_after_star or not indexing_star() or workshop_order>=0 or payment_shift: return false
	if order!=2 and not jobs.has(5): return false
	# The mill drives the lift but does not count as a Bell supplier.
	if id==0: return available(0)
	return id in [1,2] and not bell_supplied() and available(1) and available(2)

func supply_star(id: int) -> bool:
	if not star_supplier(id): return false
	if brass>=cost(id): return buy(id)
	star_resume = ordered_slot if order==2 else maxi(1,couplings[1])
	order = 0
	ordered_slot = 0
	workshop_order = id
	return true

# Roof, current Starwatch project and Orrery completion, all from pickup.
# Stop at the first payment before timing the deferred workshop.
func supply_schedule(id: int,star_first := false) -> Vector3:
	var trial = simulation_copy()
	if star_first:
		if not trial.defer_supplier(id): return Vector3.INF
	elif not trial.supply_star(id): return Vector3.INF
	var times: Array = trial.star_times()
	var elapsed := 0.
	if star_first:
		var payment := StageQuote.new()
		trial._integrate(28800.,WATCH_FUNDING,payment)
		elapsed = payment.seconds
		if not is_finite(elapsed): return Vector3.INF
		trial.brass = maxf(trial.brass,trial.order_price())
		if not trial.invest(2,trial.projects[1],trial.ordered_slot): return Vector3.INF
	var roof: float = elapsed+trial.workshop_elapsed(id).y
	return Vector3(roof,times.front() if times else INF,times.back() if times.size()==3-projects[1] else INF)

# The index gear holds one shift until this lift's final tooth. The
# next order may have to wait for payment or a Bell supplier.
func can_queue_star() -> bool:
	if not indexing_star() or projects[1]>=2: return false
	if jobs.has(5): return planned_job()<0 or star_resume!=0
	return order==2 or star_resume!=0

func star_pair() -> int:
	return jobs[5].get("next_pair",0) if jobs.has(5) else star_pending_pair

func queue_star(pair: int) -> bool:
	if not can_queue_star() or pair not in [0,1,2]: return false
	if not jobs.has(5): star_pending_pair = pair
	elif pair: jobs[5].next_pair = pair
	else: jobs[5].erase("next_pair")
	return true

func next_star_lift(pair: int):
	if not indexing_star(): return
	if not pair: pair = maxi(1,couplings[1])
	if star_resume:
		if not complete(2):
			star_resume = pair
			return
		star_resume = 0
	if complete(2) or planned_job()>=0 or not stage(2,pair):
		bridge_gears[0] = WINDMILL_CLUTCH

# Reuse the live handoffs for a cumulative quote, including the dome
# cam and the money still needed for each individual order.
func star_times(manual_orders := false,pair := 1,downshift := false) -> Array:
	var trial = simulation_copy()
	var times := []
	if not trial.indexing_star() and not trial.index_star(pair,downshift): return times
	# Removing the index gear clears the cam. For the manual comparison,
	# repeat its planned shift by hand at the same lift boundary.
	var manual_pair: int = trial.star_pair()
	if manual_orders: trial.fit_bridge_gear(0,WINDMILL_CLUTCH)
	var elapsed := 0.
	for step in range(projects[1],PROJECTS[1].size()):
		if trial.order!=2 and not trial.jobs.has(5) and not trial.star_resume:
			var slot: int = maxi(1,trial.couplings[1])
			if step==projects[1]+1 and manual_pair: slot = manual_pair
			if not manual_orders or trial.planned_job()>=0 or not trial.stage(2,slot): break
		elapsed += trial.lift_path(trial,5).finish
		times.append(elapsed)
		if not is_finite(elapsed): break
	return times

func clutch_available(index: int) -> bool:
	return index==0 and not bridge_gears.is_empty() and complete(1)

func clutch_fitted() -> bool:
	return not bridge_gears.is_empty() and bridge_gears[0]==WINDMILL_CLUTCH

func clutch_output() -> int:
	# A disconnected drum exerts no load. Keep torque on a stalled
	# but connected lift so the clutch can still restart the shaft.
	if north_left>0 and couplings[4]: return 3
	for id in jobs:
		if id<4 or couplings[id-4]: return 3
	return 4

# The running lift holds the bridge gear until its last stroke. Keep
# the original seat so the spring can return it on release, even offline.
func can_queue_sun() -> bool:
	return early_press() and bridge_gears.size()==1 and projects[0]<2 and jobs.has(4) and planned_job()<0

func sun_pair() -> int:
	return jobs[4].get("next_pair",0) if jobs.has(4) else 0

func queue_sun(pair: int) -> bool:
	if not can_queue_sun() or pair not in [1,2]: return false
	jobs[4].next_pair = pair
	return true

# The manual comparison assumes the player orders the next lift at the
# exact handoff, with the gear staying on that workshop throughout.
func sun_times(pair: int,workshop := 0) -> Vector2:
	var trial = simulation_copy()
	if workshop:
		if not can_queue_sun() or workshop not in [3,4]: return Vector2.INF
		trial.fit_bridge_gear(0,workshop)
	elif not trial.queue_sun(pair): return Vector2.INF
	var first: float = trial.lift_path(trial,4).finish
	if workshop and is_finite(first): trial.stage(1,pair)
	if not is_finite(first) or trial.order!=1: return Vector2(first,INF)
	return Vector2(first,first+trial.lift_path(trial,4).finish)

func gear_count(site: int) -> int:
	if bridge_gears and bridge_gears[0]==site and sun_pair(): return 0
	return bridge_gears.count(site)+int(clutch_fitted() and clutch_output()==site)

func fit_bridge_gear(index: int,site: int) -> bool:
	var price := bridge_price(index)
	if price<0 or price>brass: return false
	if site==WINDMILL_CLUTCH:
		if not clutch_available(index): return false
	elif site not in [3,4]: return false
	if price:
		brass -= price
		bridge_gears.append(site)
		matching_angle = 0.
	elif index==0 and sun_pair():
		jobs[4].erase("next_pair")
		bridge_gears[0] = site
	elif bridge_gears[index]!=site:
		if index==0 and indexing_star():
			star_pending_pair = 0
			if jobs.has(5): jobs[5].erase("next_pair")
			supplier_after_star = 0
			star_resume = 0
		bridge_gears[index] = site
		if index==0 and pair_mode==1: cancel_order()
	else: return false
	return true

# One transferable roller race for the outer hoists, then the Forge or Mint.
# It changes the velocity-dependent loss, never the suspended weight.
const RACE_PRICE := PROJECT_COSTS[2][0]
const RACE_DRAG := .5
var bearing_site := 0
# Old saves can already own a paid set alongside an imported jack.
# Only an explicit loan replaces the Skyport race with a plain bush.
var jack_loan := false

func lends_race() -> bool:
	return levels[3]>0 and separate_bearing() and (not bearing_site or jack_loan)

func return_race() -> bool:
	if not jack_loan or (bearing_site==5 and not complete(5)): return false
	jack_loan = false
	bearing_site = 0
	return true

func race_socket(region: int) -> bool:
	if region in [1,2]: return complete(5) and north[region]==3
	return region in [3,4,5] and region_open(region) and not complete(region)

# The fourth press stamps a matched race as a by-product. Existing
# owners still have just one set, with no refund or duplicate.
func race_price() -> int:
	return 0 if bearing_site or levels[1]>=4 or lends_race() else RACE_PRICE

func cast_ready() -> bool:
	return levels[3]>0 and levels[1]>=4 and not bearing_site and (race_socket(3) or race_socket(4))

func fit_race(region: int) -> bool:
	if region==bearing_site or not race_socket(region): return false
	var price := race_price()
	if brass<price: return false
	brass -= price
	jack_loan = lends_race()
	bearing_site = region
	return true

# One air shipment balances a single paid drum. It changes the
# suspended weight, leaving velocity-dependent bearing losses alone.
# The balloons travel independently of the shaft. They can rescue a
# dead stop, but cannot unload a drum before their brackets seat.
const FLIGHT_TIME := 1.6
const DEPARTURE_TIME := 1.25

func flight_stop() -> float:
	var stop := INF
	for id in jobs:
		if jobs[id].has("flight"): stop = minf(stop,jobs[id].flight)
	return stop

func advance_flight(id: int,dt: float):
	var job: Dictionary = jobs[id]
	if job.has("flight"):
		if job.left<=1e-8 or peak_weight(id)<=0:
			brass += job.freight_cost
			job.erase("flight")
			job.erase("freight_cost")
			return
		job.flight -= dt
		if job.flight<=1e-9:
			job.erase("flight")
			job.erase("freight_cost")
			job.airlift = true
			job.seated_at = progress(id)
			job.departure = DEPARTURE_TIME
	elif job.has("departure"):
		job.departure -= dt
		if job.departure<=0: job.erase("departure")

func lift_weight(id: int,resistance := -1.) -> float:
	if resistance<0: resistance = jobs[id].drag
	var balanced: bool = jobs.has(id) and jobs[id].get("airlift",false)
	return holding(resistance)*(.5 if balanced else 1.)

func peak_weight(id: int) -> float:
	var job: Dictionary = jobs[id]
	if job.get("handoff",0.)>0: return lift_weight(id,maxf(job.drag,job.next_drag))
	return lift_weight(id)

# Remaining static load at the drum, before and after payment.
func drum_load(site: int) -> float:
	if jobs.has(site+3): return peak_weight(site+3)
	var spec: Array = LIFTS[site-1][projects[site-1]]
	if spec.size()==2: return holding(spec[1])
	var second: float = holding(spec[3])
	if prepared[site-1]+1e-8>=spec[0]*work_factor()*spec[2]: return second
	return maxf(holding(spec[1]),second)

static func freight_price(price: int) -> int:
	return ceili(price*.2)

func airlift_cost(region: int) -> int:
	var id := region+3
	if region not in [3,4,5] or not deployment_ready(0) or not jobs.has(id): return 0
	if jobs[id].has("flight") or jobs[id].get("airlift",false) or peak_weight(id)<=0: return 0
	return freight_price(lift_price(id))

func airlift(region: int) -> bool:
	var price := airlift_cost(region)
	if not price or brass<price: return false
	brass -= price
	jobs[region+3].flight = FLIGHT_TIME
	jobs[region+3].freight_cost = price
	return true

func lift_damping(id: int,resistance: float, slot := -1) -> float:
	if id==4 and sun_die and (couplings[0] if slot<0 else slot)==2:
		return damping(resistance)+DIE_DRAG
	var rolling := (id==4 and sun_rollers) or (id==5 and star_rollers) or (bearing_site>=3 and id==bearing_site+3)
	return damping(resistance)*(RACE_DRAG if rolling else 1.)

func hoist_speed(region: int, slot: int) -> float:
	var id := region+3
	var g := gearing(slot)
	var load_factor: float = jobs[id].drag if jobs.has(id) else LIFTS[region-1][projects[region-1]][1+2*phase_index(id)]
	var load := drag()+lift_damping(id,load_factor,slot)*g*g
	var weight := gravity()+lift_weight(id,load_factor)*g
	if jobs.has(id):
		load -= lift_damping(id,jobs[id].drag)*local_ratio(id)**2
		weight -= lift_weight(id)*local_ratio(id)
	var r := ratio(drive)
	return g*r*maxf(0,motor_torque()-weight*r)/(stall_torque()/FREE_SPEED+load*r*r)

# With both bridges paid, the waiting drum can park its clutch until
# the other drum finishes. Its original pair and cam stay on the fork.
func shared_drive() -> bool:
	return jobs.has(6) and jobs.has(7) and couplings[2]!=0 and couplings[3]!=0

func parked_bridge() -> int:
	if jobs.has(6) and jobs[6].has("resume_pair"): return 3
	if jobs.has(7) and jobs[7].has("resume_pair"): return 4
	return 0

func give_priority(first: int) -> bool:
	if first not in [3,4] or not shared_drive(): return false
	var job: Dictionary = jobs[10-first]
	var k := 6-first
	job.resume_pair = couplings[k]
	job.hand_slot = couplings[k]
	couplings[k] = 0
	return true

func resume_bridge() -> bool:
	var site := parked_bridge()
	if not site: return false
	return fit(site,jobs[site+3].resume_pair)

# Run the same motor through both handoffs, including spring exhaustion
# and any delivered counterweights. The terminal balance includes the
# extra press turns made when the loads run separately.
func bridge_finish(first := 0, wind := false, main_torque := false) -> Dictionary:
	var trial = simulation_copy()
	if first and not trial.give_priority(first): return {}
	if main_torque: trial.shift(false)
	if wind:
		if trial.spring_unlocked(): trial.spring_pull(true)
		else:
			for click in trial.wind_slots(): trial.queue_wind()
	var lead := first if first else 3
	var elapsed: float = trial.lift_path(trial,lead+3).finish
	var split := elapsed
	if is_finite(elapsed) and trial.jobs.has(10-lead):
		elapsed += trial.lift_path(trial,10-lead).finish
	var fine := 0
	for i in range(bridge_gears.size(),trial.bridge_gears.size()):
		if trial.precision_gear(i): fine += 1
	return {"first":split,"finish":elapsed,"balance":trial.brass,"gears":trial.bridge_gears.size()-bridge_gears.size(),"fine":fine}

# A spare belongs to one bridge. The opposite hub links the two
# forks, while the center selector also shifts the main drive.
func fit_shared(site: int,slot: int,target: int,pending := 0.) -> bool:
	if not shared_drive() or site not in [3,4] or target not in [0,3,4]: return false
	if slot!=3-couplings[site-1] or not fit(site,slot): return false
	if target==0: shift(not drive,pending)
	elif target!=site and couplings[target-1]!=slot: fit(target,slot)
	return true

func shared_pair_path(site: int,slot: int,target: int) -> Dictionary:
	var trial = simulation_copy()
	if not trial.fit_shared(site,slot,target): return {}
	var plan: Dictionary = trial.bridge_finish()
	plan.capacity = trial.drum_capacity(site,slot)
	return plan

func uncouple(region: int) -> bool:
	if not jobs.has(region+3) or not couplings[region-1]: return false
	if not jobs[region+3].has("return_slot"): jobs[region+3].erase("cam_slot")
	jobs[region+3].hand_slot = couplings[region-1]
	couplings[region-1] = 0
	return true

func fit(region: int, slot: int) -> bool:
	if region < 1 or not region_open(region) or slot not in [1,2] or complete(region):
		return false
	if jobs.has(region+3):
		jobs[region+3].erase("resume_pair")
		jobs[region+3].erase("return_slot")
		if cam_slot(region)==slot: jobs[region+3].erase("cam_slot")
	if test_slot and region==1: test_clutch(0)
	couplings[region-1] = slot
	return true

func starting() -> bool:
	return not levels[0] and not jobs.has(0)

func spring_multiplier() -> float:
	return 1.0+spring_assist() if reserve>0 else 1.0

func motor_torque() -> float:
	return stall_torque()*spring_multiplier()

func shaft_capacity(fast: bool) -> float:
	return motor_torque()/ratio(fast)

# Unboosted maximum torque at the main shaft after the proposed lift.
func base_shaft_capacity(after := 0) -> float:
	return (stall_torque()+(TIDE_TORQUE if after==3 else 0.0))/ratio(drive)

func mill_shaft_gain() -> float:
	return MILL_TORQUE*spring_multiplier()/ratio(drive)


func complete(region: int) -> bool:
	return projects[region-1] == PROJECTS[region-1].size()

func delivered(i: int) -> bool:
	return freight.has(i) and shafts[4]>=freight[i].arrival

func freight_progress(i: int) -> float:
	var trip: Dictionary = freight[i]
	return clampf((shafts[4]-trip.departure)/(trip.arrival-trip.departure),-1.,1.)

func returning(i: int) -> bool:
	return freight.has(i) and freight[i].has("back") and not freight[i].back.get("paid",false)

func deliveries() -> int:
	var total := 0
	for i in freight:
		if delivered(i): total += 1
	return total

func pending_trips() -> int:
	var total := freight.size()-deliveries()
	for i in freight:
		if returning(i): total += 1
	return total

func completed_returns() -> int:
	var total := 0
	for i in freight:
		if freight[i].has("back") and freight[i].back.get("paid",false): total += 1
	return total

func permanent() -> float:
	return 1.0 + rewinds*0.5 + suns*1.5 + banked_tunes*0.1 + banked_freight*0.2 + banked_returns*0.1

func rewind_rewards() -> Array[float]:
	return [2.0 if complete(5) else 0.5,chimes.count(4)*0.1,deliveries()*0.2,completed_returns()*0.1]

func rewind_gain() -> float:
	var gain := 0.
	for reward in rewind_rewards(): gain += reward
	return gain

func region_open(region: int) -> bool:
	match region:
		0: return true
		1: return (levels[1] > 0 and (levels[0] >= 3 or levels[1] >= 2)) or levels[2] > 0 or projects[0]>0
		2: return levels[2] > 0 or projects[1]>0
		3,4: return levels[3] > 0
		5: return complete(3) and complete(4)
	return false

# The sky carrier uses slot zero in the deployment save. Other slots
# correspond to the bridges that connect their respective districts.
func deployment_ready(slot: int) -> bool:
	return levels[2]>=3 if slot==0 else region_open(slot)

# A local casting replaces the airship delivery for the Bell only.
# Sky lane deployment still requires the physical Skyport carrier.
func bell_supplied() -> bool:
	return levels[2]>=3 or levels[1]>=4

func bell_routes() -> bool:
	return complete(2) and not levels[3] and not bell_supplied() and jobs.is_empty() and planned_job()<0

# The supplier detent advances only when the previous roof seats.
# The Bell itself becomes a normal workshop order at the final stop.
func link_bell(site: int, mill_first := false) -> bool:
	if site not in [1,2] or not bell_routes(): return false
	if mill_first:
		if not buy(0) and not plan_workshop(0): return false
		bell_after_mill = site
		return true
	if not buy(site) and not plan_workshop(site): return false
	bell_chain = site
	return true

# Compare the two complete routes on private shafts. Each workshop
# finish stops exactly before any payment for the following level.
func bell_quote(site: int,fast: bool,mill_first := false) -> Dictionary:
	var trial = simulation_copy()
	trial.shift(fast)
	if not trial.link_bell(site,mill_first): return {}
	var quote := {"cost":0,"steps":0,"supplier":INF,"finish":INF,"output":0.}
	if mill_first:
		quote.cost = trial.cost(0)
		quote.supplier = trial.workshop_elapsed(0).y
		if not trial.bell_chain: return quote
	while trial.bell_chain:
		quote.cost += trial.cost(site)
		quote.steps += 1
		var step: float = trial.workshop_elapsed(site).y
		if not is_finite(step): return quote
		quote.supplier = step if quote.steps==1 and not mill_first else quote.supplier+step
	quote.cost += trial.cost(3)
	quote.finish = quote.supplier+trial.workshop_elapsed(3).y
	if trial.levels[3]: quote.output = trial.forecast(fast)
	return quote

func bell_supplier() -> int:
	if bell_supplied(): return 3
	return 1 if levels[1]==3 else 2

# A second press cuts the screw jack locally. A fourth mill can
# drive the same assembly with an imported jack on the first dock.
const JACK_PRICE := 90

func imported_jack() -> bool:
	return not levels[2] and levels[0]>=4 and levels[1]<2

# The imported screw still runs on a plain journal when its rollers
# travel to Starwatch. The recut keeps them on whichever shaft holds them.
var star_rollers := false
# The third mill supplies a removable race for the first press.
# A second press replaces that shaft with the bridge gear jig.
var sun_rollers := false
# A four-blank die can run off the 16-tooth return fork before
# Windmill needs the same punch for its automatic sail stroke.
var sun_die := false
# An advance lift order keeps the race at the press until the
# payment stroke. The collar moves only when the drum takes load.
var rollers_at_payment := false

func can_start_feed() -> bool:
	return levels[0]>=3 and levels[1]==1 and projects[0]<2 and jobs.is_empty() and planned_job()<0

func start_feed(stamp: bool, catch_torque := false) -> bool:
	if not fit_feed(stamp): return false
	if catch_torque:
		# No extra clutch impulse when the shaft is already in Speed.
		shift(order==1)
		payment_shift = order==1
	return true

func fit_feed(stamp: bool) -> bool:
	if not can_start_feed(): return false
	if brass>=lift_price(4):
		if not invest(1,projects[0],2): return false
		return place_rollers(3 if stamp else 2,1)
	if not stage(1,2): return false
	if stamp: return place_rollers(3,1)
	rollers_at_payment = true
	return true

const DIE_FEEDS := 4
const DIE_DRAG := 3.0

func can_stamp() -> bool:
	return projects[0]<2 and sun_transfer()

func return_feed():
	rollers_at_payment = false
	sun_rollers = false
	sun_die = false

func sun_transfer() -> bool:
	return levels[0]>=3 and levels[1]==1 and not complete(1) and (order==1 or jobs.has(4))

func borrowed(region: int) -> bool:
	return sun_rollers if region==1 else star_rollers

func roller_transfer() -> bool:
	return separate_bearing() and not complete(2) and (order==2 or jobs.has(5))

# Returning the rollers to the jack leaves the ratio alone. Dropping
# them on a pair selects that pair, including on an unpaid order.
func place_rollers(slot: int, region := 2) -> bool:
	var stamping := region==1 and slot==3 and can_stamp()
	if stamping: slot = 2
	if region not in [1,2] or slot not in [0,1,2]: return false
	if not (sun_transfer() if region==1 else roller_transfer()): return false
	if slot:
		if order==region: ordered_slot = slot
		elif couplings[region-1]!=slot and not fit(region,slot): return false
	if region==1:
		rollers_at_payment = false
		sun_die = stamping
		sun_rollers = slot!=0 and not stamping
	else: star_rollers = slot!=0
	return true

func separate_bearing() -> bool:
	return levels[2]>0 and levels[1]==1

func dock_supplied() -> bool:
	return levels[0]>=4 or levels[1]>=2

# Only the supplier is funded now. The roof's last stroke places
# a normal Skyport order at the then-current price of the jack.
func link_dock(site: int) -> bool:
	if site not in [0,1] or not dock_routes(): return false
	if not buy(site,true) and not plan_workshop(site): return false
	dock_after = site
	return true

func dock_routes() -> bool:
	return complete(1) and not levels[2] and not dock_supplied() and jobs.is_empty() and planned_job()<0

func requirement(i: int) -> String:
	if levels[i]:
		return ""
	match i:
		1:
			if not levels[0]: return "Gearmill Lv. 1"
		2:
			if projects[0] < 3: return "Sunwheel windmill"
			if not dock_supplied(): return "Gearmill 4 or Brassworks 2"
		3:
			if projects[1] < 3: return "Starwatch orrery"
			if not bell_supplied(): return "Skyport 3 or Brassworks 4"
	return ""

# Once the first workshop has taken payment, its partner can use
# the vacant order slot even while the motor is raising the first.
func sunwheel_partner() -> int:
	if levels[0]!=2 or levels[1] or jobs.size()!=1 or planned_job()>=0: return -1
	if jobs.has(0) and available(1): return 1
	if jobs.has(1) and available(0): return 0
	return -1

# Before fitting the second roof, its spare can drive a first press.
# A planned press keeps its price if a parallel mill upgrade finishes.
func spare_press() -> bool:
	return not levels[1] and (spare_reserved or (levels[0]==1 and not jobs.has(0)))

func press_spring() -> bool:
	return spare_in_mill and spring_unlocked() and levels[0] in [2,3] and not levels[1] and jobs.has(1) and jobs.size()==1 and planned_job()<0 and not seated[0]

# A spare bolted to the spring can still be used to build the first
# press. Reserving it disengages the fork. Payment consumes the part.
func removable_spare() -> bool:
	return spare_in_mill and levels[0] in [2,3] and not levels[1] and not spare_reserved and jobs.is_empty() and planned_job() in [-1,1] and available(1)

func move_spare() -> bool:
	if not removable_spare() or spring_burst: return false
	spare_reserved = true
	workshop_order = 1
	if brass>=cost(1): return buy(1,true)
	return true

func bench_choice() -> bool:
	return levels[0]==1 and levels[1]<2 and jobs.is_empty() and planned_job()<0

# Unwound steady income and stall torque at the output shaft, after
# fitting one of the two bench upgrades at the selected ratio.
func bench_output(id: int, fast: bool) -> Vector2:
	levels[id] += 1
	var torque := stall_torque()
	var turns_per_second := equilibrium_speed(fast,torque,1.)*ratio(fast)/TAU
	var output := Vector2(yield_per_turn()*turns_per_second,torque/ratio(fast))
	levels[id] -= 1
	return output

# One minute from the same flywheel position. Keep the current dies,
# pay at the actual funding stop and let each lift load the motor.
# Rows hold time to completion, cash at 30 and 60 s and final shaft capacity.
func bench_minute(fast: bool) -> Array[Vector4]:
	var rows: Array[Vector4] = []
	if not bench_choice(): return rows
	for site in [-1,0,1]:
		var trial = simulation_copy()
		trial.shift(fast)
		var finish := 0.
		if site>=0:
			if not trial.buy(site,true) and not trial.plan_workshop(site): return []
			finish = trial.simulation_copy().workshop_elapsed(site).y
		trial.advance(30.)
		var midway: float = trial.brass
		trial.advance(30.)
		rows.append(Vector4(finish,midway,trial.brass,trial.stall_torque()/trial.ratio(fast)))
	return rows

# Compare orders from identical inertia. Queue the second lift before
# advancing, so even a paid handoff uses the same cam stop as a drop.
# Each row gives first finish, both finished, cash at 60 s, max shaft
# torque once both workshops are running (without spring assistance).
func bench_orders(fast: bool, alternative = null) -> Array[Vector4]:
	var rows: Array[Vector4] = []
	if not bench_choice(): return rows
	for first in 2:
		var trial = simulation_copy()
		trial.shift(fast)
		if not trial.buy(first,true) and not trial.plan_workshop(first): return []
		trial.opening_next = 1-first
		var minute = trial.simulation_copy()
		minute.advance(60.)
		var one: float = trial.workshop_elapsed(first).y
		if alternative!=null and levels[1] and first==0:
			# An already funded second order would spend brass on the
			# press immediately. Simulate two separate mill fits instead.
			var mill = simulation_copy()
			mill.shift(fast)
			if mill.buy(0,true) or mill.plan_workshop(0):
				var ready: float = mill.workshop_elapsed(0).y
				if is_finite(ready): mill.compare_third_mill(alternative,ready,cost(0))
		var both: float = one+trial.workshop_elapsed(1-first).y if is_finite(one) else INF
		var capacity: float = trial.stall_torque()/trial.ratio(fast) if is_finite(both) else 0.
		rows.append(Vector4(one,both,minute.brass,capacity))
	return rows

# Compare a manual second fit at the first possible instant. This
# never reserves the second gear or charges the live workshop.
func compare_third_mill(quote: Dictionary,elapsed: float,paid: int):
	var trial = simulation_copy()
	quote.mill_cost = paid+trial.cost(0)
	if not trial.buy(0,true) and not trial.plan_workshop(0): return
	var times: Vector2 = quote.get("mill_times",Vector2.INF)
	times[int(drive)] = elapsed+trial.workshop_elapsed(0).y
	quote.mill_times = times

func workshop_choice() -> bool:
	return bench_choice() or sunwheel_choice()

func sunwheel_choice() -> bool:
	return levels[0]==2 and not region_open(1) and jobs.is_empty() and planned_job()<0

# Two build orders end at the same mixed workshops. Quote the two
# distinct outcomes at steady load, independent of any spring charge.
func sunwheel_outcomes(fast := drive) -> Array[Vector3]:
	var result: Array[Vector3] = []
	if not sunwheel_choice(): return result
	var trial = simulation_copy()
	trial.shift(fast)
	var common := 0
	if levels[1]==0:
		common = cost(1)
		trial.levels[1] += 1
	for id in 2:
		var price: int = common+trial.cost(id)
		trial.levels[id] += 1
		result.append(Vector3(price,trial.base_shaft_capacity(),trial.branch_rate()))
		trial.levels[id] -= 1
	return result

# The workshop that can open the next district after a return flight.
# Leave active plans, side jobs and the two opening routes alone.
func return_site() -> int:
	if levels[3] or not complete(1) or not jobs.is_empty() or planned_job()>=0: return -1
	if not levels[2] and not dock_supplied(): return 1
	if not levels[2]: return 2
	if not complete(2): return -1
	return bell_supplier()

func next_goal() -> String:
	if not levels[0]: return "Wind for your first Gearmill"
	if levels[0]==1 and not levels[1]: return "Choose Gearmill 2 or Brassworks"
	if levels[0]==1 and levels[1]==1: return "Sunwheel   •   Brassworks 2 or Gearmill 3"
	if sunwheel_choice() and not levels[1]: return "Sunwheel needs Brassworks   •   Choose what to fit first"
	if not levels[1]: return "Build the Brassworks"
	if not region_open(1): return "Sunwheel   •   Gearmill 3 or Brassworks 2"
	if projects[0] < 3: return "Sunwheel  •  "+PROJECTS[0][projects[0]]
	if not levels[2] and not dock_supplied(): return "Skyport   •   Gearmill 4 or Brassworks 2"
	if not levels[2]: return "Skyport opens Starwatch"
	if projects[1] < 3: return "Starwatch  •  "+PROJECTS[1][projects[1]]
	if not bell_supplied(): return "Bell   •   Skyport 3 or Brassworks 4"
	if not levels[3]: return "Great Bell → Tideforge + Cloudspire"
	if not complete(3) and not complete(4): return "Explore Tideforge or Cloudspire"
	for i in range(3,6):
		if not complete(i): return REGIONS[i]+"  •  "+PROJECTS[i-1][projects[i-1]]
	return North.objective(self)

# Workshop IDs 0–3, then one independent hoist per district.
# Each hoist adds viscous load until its drum has turned the required angle.
var jobs := {}
# Completion notices only. Live stamp totals travel with their job in saves.
var finished_stamps := {}
# Transient receipts for the two Bell bridges. Capture the actual stop,
# before a new order can change the fork in the remainder of this frame.
var branch_stop: Array[float] = [-INF,-INF]
var branch_pair := Vector2i.ZERO

func branch_travel(site: int) -> float:
	return output_angle-branch_stop[site-3]

const WORK = [[10,1.1],[13,3.2],[16,4.8],[24,7.2]]
# Each staged cam specifies angle, initial resistance, fraction at
# handoff, final resistance and the two named operations. Resistance
# averaged over angle preserves the work budget of the original lift.
const LIFTS = [
	[[16,2.0],[19,3.0],[22,22.0,TOWER_CAM,2.0,"Tower","Sails"]],[[19,2.0],[22,2.0,0.5,24.0,"Lanterns","Dome"],[26,6.0]],
	[[19,4.0],[25,6.0],[26,2.0,0.5,34.0,"Axle","Waterwheel"],[30,8.0]],[[23,1.0],[24,2.0],[27,2.0],[32,18.0,TOW_START,2.0,"Masts","Balloons"]],
	[[30,5.0],[31,42.0,0.5,2.0,"Dial","Inlay"],[38,7.0],[38,2.0,0.5,48.0,"Spires","Sun core"]]
]

func lift_price(id: int) -> int:
	return cost(id) if id<4 else PROJECT_COSTS[id-4][projects[id-4]]

func engage(id: int, spec: Array):
	var travel := float(spec[0])*work_factor()
	jobs[id] = {"left":travel,"angle":travel,"drag":float(spec[1]),"price":lift_price(id)}
	if spec.size()>2:
		jobs[id].handoff = travel*(1.0-spec[2])
		jobs[id].next_drag = spec[3]

# One shift per two-stage lift. Store the selected fork with the job so
# restoring or replaying a forecast uses the same physical handoff.
func cam_slot(region: int) -> int:
	if not jobs.has(region+3): return 0
	return jobs[region+3].get("cam_slot",0)

# Meridian lets the builder lay both forks in one stroke. A prepared
# lift already on its second cam has no remaining shift to schedule.
func can_pair_cam(region: int) -> bool:
	if region!=5 or complete(5) or not region_open(5) or not jobs.is_empty() or planned_job()>=0: return false
	var step: int = projects[4]
	var spec: Array = LIFTS[4][step]
	return spec.size()>2 and brass>=PROJECT_COSTS[4][step] and prepared[4]+1e-8<spec[0]*work_factor()*spec[2]

func can_set_cam(region: int) -> bool:
	return region>=1 and region<=5 and couplings[region-1]!=0 and changing_load(region+3) and phase_index(region+3)==0

func toggle_cam(region: int) -> bool:
	if not can_set_cam(region): return false
	var job: Dictionary = jobs[region+3]
	if not job.erase("cam_slot"): job.cam_slot = 3-couplings[region-1]
	return true

func change_cam(id: int) -> bool:
	var job: Dictionary = jobs[id]
	if job.get("handoff",0.0)<=0 or job.left>job.handoff+1e-8: return false
	job.drag = job.next_drag
	job.handoff = 0.0
	if job.has("cam_slot"):
		# A hand stroke still owns the drum until release. Change the
		# return fork without adding any angle to the new gear pair.
		if job.has("resume_pair"):
			job.resume_pair = job.cam_slot
			job.hand_slot = job.cam_slot
		elif job.has("return_slot"): job.return_slot = job.cam_slot
		else: couplings[id-4] = job.cam_slot
		job.erase("cam_slot")
	return true

func changing_load(id: int) -> bool:
	return jobs.has(id) and jobs[id].has("handoff")

func phase_index(id: int) -> int:
	# Hand seating can reach the second cam before payment.
	if id==5 and projects[1]==1 and not jobs.has(5) and prepared[1]>0:
		return int(progress(5)>=LIFTS[1][1][2]-1e-10)
	if id==7 and projects[3]==3 and not jobs.has(7) and prepared[3]>0:
		return int(progress(7)>=TOW_START-1e-10)
	if id in [4,6] and projects[id-4]==2 and not jobs.has(id) and prepared[id-4]>0:
		return int(progress(id)>=tooling_stop(id-3)-1e-10)
	return int(changing_load(id) and jobs[id].handoff==0)

const BELT_SEATED := 0.56

# Until the first clutch closes, hold the race at its engagement phase.
# Deriving remaining travel from the lift preserves it on save and reload.
func race_input(extra := 0.0) -> float:
	var travel := output_angle+extra
	if not levels[0] and jobs.has(0):
		travel += maxf(0,BELT_SEATED-progress(0))*jobs[0].angle
	return -travel*trains[int(drive)][0].steps[Train.BELT]

func progress(id: int) -> float:
	if not jobs.has(id):
		if id>=4 and prepared[id-4]>0:
			return HAND_LIMIT*prepared[id-4]/hand_stop(id-3)
		return 1.0
	return 1.0-jobs[id].left/jobs[id].angle

const FRAME_START := 0.40
const FRAME_END := 0.58
const CAP_END := 0.76
const FRAME_SEAT := 0.50

func bell_fraction() -> float:
	return bell_work()/bell_angle()

func yoke_price() -> int:
	return cost(3)*4/5

func yoke_stop() -> float:
	return FRAME_END if jobs.has(3) else FRAME_SEAT

# The outside ring shares the crown spindle until the belfry takes over.
# A saved half-price balance releases it without making a second purchase.
func bell_work() -> float:
	if jobs.has(3): return jobs[3].angle-jobs[3].left
	return seated[3]

func bell_angle() -> float:
	return jobs[3].angle if jobs.has(3) else WORK[3][0]*work_factor()

# The outer ring is clutched out while the cage rises. On the
# second stroke it raises the roof until the flagstaff takes over.
func cap_ready() -> bool:
	if not jobs.has(3): return false
	var fraction := bell_fraction()
	return fraction>=FRAME_END-1e-8 and fraction<CAP_END-1e-8

func bell_ring_ready() -> bool:
	if cap_ready(): return true
	if not jobs.has(3) and (workshop_order!=3 or brass<workshop_grip_price(3)): return false
	var fraction := bell_work()/bell_angle()
	return fraction>=SEAT_LIMIT-1e-8 and fraction<FRAME_START-1e-8

func turn_bell_ring(target: float) -> float:
	if not bell_ring_ready() or not is_finite(target): return 0
	var lead := minf(target,bell_angle()*(CAP_END if cap_ready() else FRAME_START))-bell_work()
	if lead<=1e-8: return 0
	return apply_bell_work(lead)

func apply_bell_work(work: float) -> float:
	if jobs.has(3):
		jobs[3].left -= work
		jobs[3].fixture_hand = jobs[3].get("fixture_hand",0.)+work
	else: seated[3] += work
	return work

static func frame_extension(bell: float) -> float:
	return smoothstep(FRAME_START,FRAME_END,bell)

func raising_bell() -> bool:
	if not jobs.has(3) and (workshop_order!=3 or brass<yoke_price()): return false
	var fraction := bell_fraction()
	return fraction>=FRAME_START-1e-8 and fraction<yoke_stop()-1e-8

func raise_yoke(height: float) -> float:
	if not raising_bell() or not is_finite(height) or height<=0: return 0
	# Convert absolute extension back through the cam. Powered travel
	# and any earlier stroke already count towards the requested height.
	var fraction := 0.5-sin(asin(1-2*minf(1,height))/3)
	var target := minf(yoke_stop(),lerpf(FRAME_START,FRAME_END,fraction))
	var work := maxf(0,bell_angle()*target-bell_work())
	return apply_bell_work(work)

func job_name(id: int) -> String:
	return NAMES[id] if id < 4 else PROJECTS[id-4][projects[id-4]]

func invest(region: int, step: int, slot := 1) -> bool:
	if region < 1 or not region_open(region) or jobs.has(region+3) or complete(region):
		return false
	var index := region-1
	if step != projects[index]: return false
	var price: int = PROJECT_COSTS[index][step]
	var delivery := delivery_due(region)
	if brass < price+delivery or not fit(region,slot): return false
	var supplier := supplier_after_star if region==2 and order==2 else 0
	var mode := pair_mode if region==order and slot==ordered_slot and brass>=order_price() else -1
	if district_run!=region: stop_district()
	if order == region or pair_mode>=0 or (region==1 and windmill_next): cancel_order(true)
	brass -= price
	if region==1 and rollers_at_payment:
		rollers_at_payment = false
		sun_rollers = true
	engage(region+3,LIFTS[index][step])
	if region==2 and star_pending_pair:
		queue_star(star_pending_pair)
		star_pending_pair = 0
	jobs[region+3].left -= prepared[index]
	change_cam(region+3)
	if delivery:
		district_delivery = -1
		airlift(region)
	prepared[index] = 0.0
	if supplier: supply_star(supplier)
	match mode:
		0: stage(7-region,slot)
		1: stage_cut(7-region,slot)
		2: stage_after(7-region,slot)
	return true

func multiplier(after := 0) -> float:
	var tide: int = projects[2]+int(after==3)
	var trade: int = projects[3]+int(after==4)
	var solar: int = projects[4]+int(after==5)
	var guilds := (1.0+tide*0.12)*(1.0+trade*TRADE_GAIN)*(1.0+solar*0.5)
	var output := North.trade(self) if north[0]==3 else 1.0
	return output*permanent()*(1.0+0.15*(projects[0]+projects[1]+int(after==1 or after==2)))*guilds

# Trade in Northreach also counts the turns delivered to its coin tables.
func yield_bonus(region: int) -> float:
	return 100.0*(multiplier(region)/multiplier()-1.0)

func starter_value() -> float:
	return 2.0*permanent()

func wind_value() -> float:
	return starter_value() if starting() else 0.0

# The 28-tooth winding wheel turns a 14-tooth input pinion. The compound
# shaft carries one of two same-center-distance pairs to the output.
const PAIRS = Train.PAIRS
const FREE_SPEED = 2.4 # input rad/s
const FLYWHEEL = 2.8 # kg m²
const ROTOR = 0.27
var speed := 0.0
var input_angle := 0.0
var output_angle := 0.0

static func ratio(fast: bool) -> float:
	return -trains[int(fast)][0].speeds[Train.OUTPUT]

const MILL_TORQUE := 2.0
const TIDE_TORQUE := 3.0
const TRADE_GAIN := 0.35

func stall_torque() -> float:
	# The first purchase engages a starter spring until the mill takes over.
	if not levels[0]: return 7.0 if jobs.has(0) else 0.0
	return (10.0 if guide==Chart.ANVIL else 6.0) + levels[0]*MILL_TORQUE + projects[2]*TIDE_TORQUE + bridge_torque() + (North.press_torque(self) if north[0]==3 else 0.0) + Air.total(self,0)*Air.LIFT + Rose.bonus(self,0)*Rose.TORQUE

# The light return cam feeds blanks to the 16-tooth Overdrive output.
# With the input clutch open only actual hand travel stamps brass.
func roller_stage(region: int) -> bool:
	var id := region+3
	return changing_load(id) and jobs[id].get("next_drag",INF)<18

func roller_ready(region: int) -> bool:
	if region==1 and sun_die: return jobs.has(4)
	return roller_stage(region) and jobs[region+3].handoff==0

func roller_engaged(region: int) -> bool:
	return couplings[region-1]==2 and roller_ready(region)

func roller_region() -> int:
	for id in jobs:
		if id>=4 and roller_engaged(id-3): return id-3
	return 0

# A second die shares the output shaft. Its viscous load costs speed,
# never static lifting torque. Only real shaft travel earns the extra batch.
const TWIN_BATCH := 1.75
const TWIN_LOAD := .14
# A cam on the brass counter holds both dies down until the reserve
# is filled. It follows the heaviest purchase still on the shaft.
enum PressCam { MANUAL, LIFT, MATCH, EXTRA }
var press_cam := PressCam.MANUAL
var bank_quarters := 4
# A routed stroke borrows the second die until this paid lift ends.
# Explicit press controls always take ownership back from the clutch.
var twin_until := -1

func can_borrow_die(site: int) -> bool:
	return site>=2 and levels[1]>0 and not press_cam and not twin_press and jobs.size()==1 and can_set_cam(site) and not cam_slot(site)

# Once the bridge is programmed, its center can engage or release the
# second die without replacing the drum cam or a manual press setting.
func dome_press_available() -> bool:
	if not levels[1] or projects[1]!=1 or jobs.size()!=1 or not jobs.has(5) or planned_job()>=0: return false
	if press_cam or (twin_press and twin_until!=5) or overloaded(): return false
	if phase_index(5)==0: return couplings[1]==2 and cam_slot(2)==1
	return couplings[1]==1

func swap_dome_press() -> bool:
	if not dome_press_available(): return false
	twin_press = not twin_press
	if twin_press: twin_until = 5
	return true

func borrow_die(site: int) -> bool:
	if not can_borrow_die(site): return false
	twin_press = true
	twin_until = site+3
	return true

var twin_press := false:
	get:
		if press_cam==PressCam.MANUAL: return twin_press
		return brass<press_limit()-1e-7
	set(value):
		press_cam = PressCam.MANUAL
		bank_quarters = 4
		twin_until = -1
		twin_press = value

func set_press_cam(cam: int) -> bool:
	if not levels[1] or cam<PressCam.LIFT or cam>PressCam.EXTRA: return false
	bank_quarters = 4
	twin_until = -1
	press_cam = cam as PressCam
	return true

# Intermediate notches use the same brass counter as Bank 1x. Keep
# the original four cam IDs so earlier saves retain their settings.
func set_bank(quarters: int) -> bool:
	if quarters not in range(7): return false
	if quarters==0: return set_press_cam(PressCam.LIFT)
	if quarters==6: return set_press_cam(PressCam.EXTRA)
	if not set_press_cam(PressCam.MATCH): return false
	bank_quarters = quarters
	return true

func bank_stop() -> int:
	match press_cam:
		PressCam.LIFT: return 0
		PressCam.MATCH: return bank_quarters
		PressCam.EXTRA: return 6
	return -1

static func knob_position(stop: int) -> float:
	if stop<0: return 0.
	return 1.+stop*.25 if stop<=4 else 2.+(stop-4)*.5

func press_cost() -> int:
	if north_left>0: return North.price(self,north_site)
	var price := 0
	for id in jobs:
		var paid: int = jobs[id].price if jobs[id].has("price") else lift_price(id)
		price = maxi(price,paid)
	return price

func press_limit() -> float:
	if jobs.is_empty() and north_left<=0: return INF
	if press_cam==PressCam.LIFT: return 0.
	var price := press_cost()
	return ceili(price*.25*bank_stop()) if press_cam else price

func press_drag() -> float:
	return TWIN_LOAD*stall_torque()/FREE_SPEED

# Steady brass/s and output rpm for the four production settings.
func press_forecast(twin: bool, fast: bool) -> Vector2:
	var r := ratio(fast)
	var load := drag()+(int(twin)-int(twin_press))*press_drag()
	var omega := r*maxf(0.,motor_torque()-gravity()*r)/(stall_torque()/FREE_SPEED+load*r*r)
	var batch := yield_per_turn()*(TWIN_BATCH if twin else 1.)/(TWIN_BATCH if twin_press else 1.)
	return Vector2(batch*omega/TAU,60.*omega/TAU)

# With the feed rollers out, the press runs three-quarter blanks on
# the plain journal. Count only the shaft arc before the race returns.
const NARROW_BATCH := .75

func main_batch(after := 0) -> float:
	var base := 0
	for i in levels.size():
		base += levels[i] * YIELDS[i]
	var width := NARROW_BATCH if sun_rollers and levels[1]==1 else 1.
	return width*base*multiplier(after)*(1.+bridge_yield())*TAU/FREE_SPEED*(TWIN_BATCH if twin_press else 1.)

const ROLLER_YIELD := 2.0/3.0
func feed_ratio(region: int) -> float:
	return ROLLER_YIELD*(DIE_FEEDS if region==1 and sun_die else 1)

func roller_batch(region := 0) -> float:
	return main_batch()*feed_ratio(region)

func rolled_batch(batch: float,roller: int) -> float:
	# The 24:16 return pair stamps one batch per feed per shaft turn.
	return batch*(1.0+gearing(2)*feed_ratio(roller)) if roller else batch

func yield_per_turn(after := 0) -> float:
	return rolled_batch(main_batch(after),roller_region())

# Viscous workshop load in N m s/rad. More machines add bearings, while
# higher grades share some of the existing line shaft.
# Heavy cams lift suspended loads. Gravity remains at zero RPM and
# reflects through one power of the speed ratio, viscous drag through two.
static func holding(resistance: float) -> float:
	return resistance*0.19 if resistance>=18 else 0.0

static func damping(resistance: float) -> float:
	return resistance*0.66 if resistance>=18 else resistance

# The first Skyport order erects the dock. Later orders engage the
# screw. Restored tackle offsets the longer lead with counterbalance.
const JACK_STEP := 0.40
const JACK_FORCE := 32.0
func jack_lead() -> float:
	var radians: float = WORK[2][0]*work_factor()*absf(trains[0][0].steps[Train.JACK])
	return TAU*JACK_STEP/radians

# Report both torque and speed at the copper arbor, upstream of the nut.
func jack_torque() -> float:
	var nut_torque := JACK_FORCE*work_factor()*jack_lead()/TAU
	return nut_torque*absf(trains[0][0].steps[Train.JACK])

func gravity() -> float:
	var weight := 0.0
	if (cam_orders or index_cuts): weight += North.cam_load(self)*gearing(couplings[4])
	if north_left>0: weight += North.force(self,north_site)*gearing(couplings[4])
	if jobs.has(2) and levels[2]>0:
		weight += trains[0][0].reflected_load(Train.ARBOR+2,jack_torque())
	for id in jobs:
		if id>=4:
			weight += trains[0][couplings[id-4]].reflected_load(Train.DRUM,lift_weight(id))
	return weight

# Compare a proposed drum against the torque left after other lifts.
# Subtract the current path before trying either replacement clutch.
func other_shaft_load(region: int) -> float:
	var others := gravity()
	var id := region+3
	if jobs.has(id): others -= lift_weight(id)*local_ratio(id)
	return maxf(0.,others)

func drum_capacity(region: int, slot: int, fast: bool = drive) -> float:
	if slot==0: return 0.0
	var torque := motor_torque()
	# Preview the torque that reconnecting this drum would engage.
	if clutch_fitted() and clutch_output()==4: torque += GEAR_TORQUE*spring_multiplier()
	var input := maxf(0,torque-other_shaft_load(region)*ratio(fast))
	return trains[int(fast)][slot].available(Train.DRUM,input)

func overloaded() -> bool:
	return not jobs.is_empty() and gravity()*ratio(drive)>=motor_torque() and gravity()>0

# A stopped cam cannot reach its handoff. Only offer an immediate swap
# when the drum can break away with all other loads still engaged.
func can_tap_reduction(region: int) -> bool:
	if speed!=0 or region<1 or region>couplings.size() or couplings[region-1]!=2: return false
	if not jobs.has(region+3) or not overloaded(): return false
	var need := lift_weight(region+3)
	return need>0 and drum_capacity(region,1)>need

# Both Bell branches must be connected. A main downshift must
# actually produce positive acceleration before we promise a restart.
func shared_restart() -> bool:
	return drive and speed==0 and jobs.has(6) and jobs.has(7) and couplings[2]!=0 and couplings[3]!=0 \
		and overloaded() and steady_speed(false)>0

# Pick a mechanical adjustment that keeps all hoists engaged if possible.
# "restart" means positive acceleration from rest at the current loads.
class Recovery:
	var region := 0
	var main := false
	var release := false
	var restart := false

func recovery(view: int) -> Recovery:
	var plan := Recovery.new()
	if not overloaded(): return plan
	var largest := 0.0
	var reduction := 0
	var best := 0.0
	for id in jobs:
		if id<4: continue
		var weight := lift_weight(id)*local_ratio(id)
		if weight<=0: continue
		var region: int = id-3
		if weight>largest:
			largest = weight
			plan.region = region
		if couplings[region-1]==2 and weight>best:
			best = weight
			reduction = region
		if region==view and couplings[region-1]==2 and drum_capacity(region,1)>lift_weight(id):
			plan.region = region
			plan.restart = true
			return plan
	# A main shift is available from every camera, including the overview.
	if drive:
		plan.main = true
		plan.restart = steady_speed(false)>0
	elif reduction:
		plan.region = reduction
		plan.restart = drum_capacity(reduction,1)>lift_weight(reduction+3)
	else:
		plan.release = true
		plan.restart = gravity()-largest<motor_torque()
	return plan

func drag() -> float:
	var extra := press_drag() if twin_press else 0.0
	if milling_scrap: extra += SCRAP_DRAG
	if north[0]==3: extra += North.line_drag(self)*gearing(couplings[4])**2
	if north_left>0: extra += North.lift_drag(self)*gearing(couplings[4])**2
	for id in jobs:
		var resistance := lift_damping(id,jobs[id].drag)
		extra += resistance*local_ratio(id)**2
	# The first gear pair establishes the two roof shafts. Extra pairs
	# reuse the same bearings and only add the drag of the gears.
	var works := 0.85*mini(2,levels[1]) + 0.16*maxi(0,levels[1]-2)
	# The imported jack runs on its own bearings. When the second
	# press comes online it recuts the jack for the shared arbor.
	if sun_rollers and levels[1]==1: works += .35
	if separate_bearing(): works += .69 + (.90 if star_rollers or jack_loan else 0.)
	var bearings: float = (0.2 + works + 1.48*levels[2] + 2.6*levels[3])/FREE_SPEED
	return extra + bearings*(0.4 if guide==Chart.SCALES else 1.0)

# Main shaft torque as a function of output speed in radians per second.
# The return spring can expire while the flywheel is still overspeed.
# Keep negative motor torque and the full load even when the pawl holds.
func shaft_lines() -> Vector4:
	var r := ratio(drive)
	return Vector4(shaft_capacity(drive),gravity(),-stall_torque()/(FREE_SPEED*r*r),drag())

func torque() -> float:
	if speed==0: return minf(gravity(),motor_torque()/ratio(drive))
	return gravity()+drag()*speed*ratio(drive)

func equilibrium_speed(fast: bool, base: float, boost: float) -> float:
	var r := ratio(fast)
	return maxf(0,base*boost-gravity()*r) / (base/FREE_SPEED + drag()*r**2)

func steady_speed(fast: bool) -> float:
	return equilibrium_speed(fast,stall_torque(),spring_multiplier())

# One lift per bridge, in the chosen order. Reuse the wait for payment
# across both ratios. Each second lift inherits the first lift's actual
# surplus, new production rate, spring reserve and angular velocity.
# The four entries are RR, RO, OR, OO (Reduction and Overdrive).
func branch_times(first: int) -> Array[float]:
	var times: Array[float] = [INF,INF,INF,INF]
	if first not in [3,4] or not region_open(3) or complete(3) or complete(4): return times
	if not jobs.is_empty() or planned_job()>=0: return times
	var second := 7-first
	var start = simulation_copy()
	var wait: float = start.wait_for_purchase(first+3)
	if not is_finite(wait): return times
	for a in [1,2]:
		var midway = start.simulation_copy()
		midway.brass = maxf(midway.brass,midway.order_price())
		if not midway.invest(first,projects[first-1],a): continue
		var lift := lift_path(midway,first+3)
		if not is_finite(lift.finish): continue
		var saving: float = midway.wait_for_purchase(second+3)
		if not is_finite(saving): continue
		for b in [1,2]:
			var last = midway.simulation_copy()
			last.brass = maxf(last.brass,last.order_price())
			if last.invest(second,projects[second-1],b):
				times[(a-1)*2+b-1] = wait+lift.finish+saving+lift_path(last,second+3).finish
	return times

# At the Bell fork both lifts leave bearing drag unchanged. Tideforge
# changes the motor curve as well as the value of each output turn.
func branch_rate(site := 0,fast := drive) -> float:
	var base := stall_torque() + (TIDE_TORQUE if site==3 else 0.0)
	return yield_per_turn(site)*equilibrium_speed(fast,base,1.0)*ratio(fast)/TAU

func forecast(fast: bool) -> float:
	return yield_per_turn()*steady_speed(fast)*ratio(fast)/TAU

# Quote workshop income at the current load without temporary spring power.
func gain(i: int,fast := drive) -> float:
	var before := branch_rate(0,fast)
	levels[i] += 1
	var result := branch_rate(0,fast)-before
	levels[i] -= 1
	return result

func rate() -> float:
	return yield_per_turn()*speed*ratio(drive)/TAU

func shift(fast: bool, pending_input := 0.0):
	if fast == drive:
		return
	payment_shift = false
	payment_from_speed = false
	tower_cam = false
	lens_cam = false
	# Inelastic clutch engagement conserves generalized angular momentum.
	var old := ratio(drive)
	var next := ratio(fast)
	# The saved output includes queued starter strokes. Only the
	# unplayed input travels through the newly selected gear pair.
	output_angle += pending_input*(next-old)
	speed *= (FLYWHEEL + ROTOR*old*next)/(FLYWHEEL + ROTOR*next*next)
	drive = fast

# After a guided replay pays for the mill, the handle winds the spring
# through the ratchet. The input shaft waits for the copper wheel.
func priming_spring() -> bool:
	return guide>=0 and starting() and brass>=cost(0)

func can_charge() -> bool:
	return (not spring_burst or queued_winds>0) and reserve<=CAPACITY-2.0 and (not starting() or priming_spring())

# Reserve room for each requested stroke, never an unlimited backlog.
# Torque becomes available only when the handle reaches the detent.
func wind_slots() -> int:
	if spring_burst or not can_charge(): return 0
	return maxi(0,1+floori((CAPACITY-2.0-reserve)/winding_charge())-queued_winds)

func queue_wind() -> bool:
	if not wind_slots(): return false
	queued_winds += 1
	return true

func accepts_wind() -> bool:
	return brass<cost(0) if starting() else not spring_burst and reserve<=CAPACITY-2.0

# The handle follows both directions. Only the forward stroke drives
# the train. A pawl holds the partial stroke across releases and saves.
func turn_crank(radians: float) -> int:
	if not is_finite(radians): return 0
	crank += radians
	if radians<0:
		crank_slack = fmod(crank_slack-radians,PAWL_PITCH)
		if crank_slack>PAWL_PITCH-0.00001: crank_slack = 0.0
		return 0
	var lost := minf(radians,crank_slack)
	crank_slack -= lost
	radians -= lost
	var clicks := 0
	while radians>0 and (accepts_wind() or can_charge()):
		var funding := starting() and not priming_spring()
		var travel := minf(CLICK-stroke,radians)
		if funding:
			input_angle += Train.INPUT_RATIO*travel
			output_angle += Train.INPUT_RATIO*travel*ratio(drive)
		stroke += travel
		radians -= travel
		if stroke<CLICK-0.00001: break
		stroke = 0.0
		clicks += 1
		if funding:
			brass = minf(cost(0),brass+wind_value())
		else:
			reserve = minf(CAPACITY,reserve+winding_charge())
			queued_winds = maxi(0,queued_winds-1) if can_charge() else 0
	return clicks

# Clockwise handle travel includes the free return to the pawl.
func next_click_travel() -> float:
	return crank_slack+CLICK-stroke

func wind() -> bool:
	if not accepts_wind(): return false
	return turn_crank(next_click_travel())>0

static func integrated_angle(t: float, initial: float, steady: float, tau: float) -> float:
	return steady*t + (initial-steady)*tau*(1.0-exp(-t/tau))

func lift_torque(id: int, powered := true) -> float:
	var resistance: float = jobs[id].drag
	var load := jack_torque() if id==2 and levels[2]>0 else lift_weight(id,resistance)
	if not powered: return load
	return load+lift_damping(id,resistance)*speed*ratio(drive)*local_ratio(id)

func lift_rpm(id: int) -> float:
	return speed*ratio(drive)*local_ratio(id)*60/TAU

# Elapsed seconds to finish the running job alone, that job with
# another attached, and both jobs if we wait before attaching.
class Overlap:
	var project: String
	var alone: float
	var together: float
	var serial: float
	var torque_finish := INF

class StageQuote:
	var north_shift := North.Shift.NONE
	var overlap: Overlap
	var queue_blocked := false
	var funding_target := INF
	var shaft_target := INF
	var parts := 0
	var start_torque := 0.0
	var finish := INF
	var change_finish := INF
	# Sample both wallets before the next purchase simulation spends brass.
	var finish_brass := NAN
	var change_brass := NAN
	var shift_surplus := NAN
	var change_torque := 0.0
	var followup := ""
	var ready := INF
	var change_ready := INF
	var stop_percent := -1
	var stop_capacity := 0.0
	var stop_need := 0.0
	var seconds := INF
	var minted := 0.0
	var balance := 0.0

func stage_seconds(region: int, slot: int) -> float:
	return stage_quote(region,slot).seconds

func simulation_copy():
	var trial = get_script().new()
	for key in SAVE_KEYS:
		var value = get(key)
		if value is Array or value is Dictionary: value = value.duplicate(true)
		trial.set(key,value)
	return trial

const WATCH_NORTH := -3
const WATCH_SHAFT := -4
const WATCH_DOCK := -5
const WATCH_CHORD := -6
const WATCH_PRISM := -7
const WATCH_HELIO := -8
const WATCH_RIME := -9
const WATCH_EMBER := -10
const WATCH_LOCK := -11
const WATCH_ORCHARD := -12
const WATCH_STRIKE := -13
const WATCH_STATION := -14

# Consume a private station proposal through the actual valve events,
# governor shifts and shaft acceleration, stopping at the next opening.
func advance_station() -> float:
	if not Delta.active(self): return INF
	var quote := StageQuote.new()
	quote.parts = Delta.count(self)
	_integrate(28800.,WATCH_STATION,quote)
	return quote.seconds

func strike_seconds() -> float:
	if not strike_at: return INF
	var trial = simulation_copy()
	var estimate := StageQuote.new()
	trial._integrate(28800.,WATCH_STRIKE,estimate)
	return estimate.seconds

# Compare the same planted queue through the last tree, including later
# automatic deliveries that might compete for the chosen socket.
func orchard_time(dest := -1) -> float:
	if not couplings[4] or not Orchard.early(self): return INF
	var trial = simulation_copy()
	trial.fleet.orchard.erase("reserved")
	if dest>=0 and not Orchard.reserve(trial,Orchard.count(trial),dest): return INF
	var quote := StageQuote.new()
	trial._integrate(28800.,WATCH_ORCHARD,quote)
	return quote.seconds


# Stop at the handoff even if the next gate is already queued.
# Future cam trips, shifts and motor acceleration use the live solver.
func pressure_time(step: int) -> float:
	var j := Locks.pressure(self)
	if j<0 or step not in [-1,0,1] or not couplings[4]: return INF
	var trial = simulation_copy()
	var path: Array = trial.fleet.ice.raising.path
	if step and not Locks.divert(trial,path[j],path[j+step]): return INF
	var quote := StageQuote.new()
	quote.parts = Locks.count(self)
	trial._integrate(28800.,WATCH_LOCK,quote)
	return quote.seconds

class FurnaceQuote extends StageQuote:
	var drive := Vector3.ZERO
	func sample(s):
		if drive==Vector3.ZERO and Ember.active(s) and s.fleet.ember.parts.size()==Ember.count(s)+1:
			drive = Honey.forecast(s,Honey.gear(s))

# Follow queued casts and valve trips without assuming any manual steam.
func furnace_forecast(pair: int) -> FurnaceQuote:
	var quote := FurnaceQuote.new()
	var trial = simulation_copy()
	if not trial.couplings[4] or not Ember.fit(trial,pair): return quote
	quote.sample(trial)
	trial._integrate(28800.,WATCH_EMBER,quote)
	return quote

class CraneQuote extends StageQuote:
	var drive := Vector3.ZERO
	var batch := 0
	func sample(s):
		var left: int = s.fleet.rime.jobs.size()
		if batch and left<=batch:
			var demand := Honey.forecast(s,Honey.gear(s))
			if demand.x>drive.x or demand.z<=0.: drive = demand
		elif not batch and drive==Vector3.ZERO and left==1:
			drive = Honey.forecast(s,Honey.gear(s))

# Queue finish and peak demand of the waiting lifts. The active lift
# still takes time but its load cannot change with the pin layout.
func rigging_forecast(src: int,dst: int) -> CraneQuote:
	var quote := CraneQuote.new()
	var trial = simulation_copy()
	if src!=dst and not Rime.move_pin(trial,src,dst): return quote
	if not trial.couplings[4] or not Rime.active(trial): return quote
	quote.batch = trial.fleet.rime.jobs.size()-1
	trial._integrate(28800.,WATCH_RIME,quote)
	return quote

func dispatch_forecast(target: int,mode: int,offer: Dictionary) -> CraneQuote:
	var quote := CraneQuote.new()
	var trial = simulation_copy()
	if not trial.couplings[4] or not Rime.book_dispatch(trial,target,mode,offer): return quote
	quote.batch = offer.sites.size()
	quote.sample(trial)
	trial._integrate(28800.,WATCH_RIME,quote)
	return quote

# Preserve the actual queue, clutch, acceleration and automatic rigging.
# Read the drive when this lift starts, after all preceding handoffs.
func crane_forecast(site: int,mode: int) -> CraneQuote:
	var quote := CraneQuote.new()
	var trial = simulation_copy()
	if not trial.couplings[4] or not Rime.submit(trial,site,mode): return quote
	quote.sample(trial)
	trial._integrate(28800.,WATCH_RIME,quote)
	return quote

# Include all waiting plates and a reserved draft. Never assume the
# player will wind again or focus the last two plates by hand.
func print_time(foil: bool) -> float:
	if not Helio.open(self) or not fleet.has("helio"): return INF
	var trial = simulation_copy()
	if not Helio.reserved(trial) and not Helio.feed(trial,foil): return INF
	if not trial.couplings[4]: return INF
	var quote := StageQuote.new()
	trial._integrate(28800.,WATCH_HELIO,quote)
	return quote.seconds

# All beds share one drive. Recompute speed at every handoff, including
# changes in torque and gear as the other beds finish their work.
class PrismQuote extends StageQuote:
	var drive := Vector3.ZERO

func prism_forecast(piece: int,bed: int) -> PrismQuote:
	var quote := PrismQuote.new()
	if not Prism.open(self) or not fleet.has("prism") or piece not in range(Prism.size(self)) or bed not in range(3): return quote
	var trial = simulation_copy()
	if Prism.location(trial,piece)!=bed and not Prism.place(trial,piece,bed,true): return quote
	if not trial.couplings[4]: return quote
	quote.drive = Honey.forecast(trial,Honey.gear(trial))
	trial._integrate(28800.,WATCH_PRISM,quote)
	return quote

class ChordForecast extends StageQuote:
	var valid := false
	var missing := -1

# Predict until the chord sounds or the last assigned pump stops.
# A partial chord can still finish via the player's automatic returns.
func chord_forecast(stop := -1, rank := -1) -> ChordForecast:
	var result := ChordForecast.new()
	if not Organ.open(self) or not fleet.has("organ") or Organ.count(self)>=Organ.SIZE: return result
	var trial = simulation_copy()
	if stop>=0 and not Organ.route(trial,stop,rank): return result
	return trial.advance_chord()

# Consume a simulation copy with the proposed pump routes already fitted.
func advance_chord() -> ChordForecast:
	var result := ChordForecast.new()
	if not Organ.active(self): return result
	result.valid = true
	result.start_torque = fleet.organ.load
	result.parts = Organ.count(self)
	_integrate(28800.,WATCH_CHORD,result)
	if Organ.count(self)>result.parts: result.finish = result.seconds
	elif is_finite(result.seconds): result.missing = Organ.waiting(self)
	return result

# Consume a simulation copy up to the next docking event. A fixed shaft
# target would drift when Auto changes between sun and ring drive.
func advance_to_dock() -> float:
	if not couplings[4] or not fleet or Air.weight(self)==0.: return INF
	var quote := StageQuote.new()
	quote.parts = Air.total(self)
	_integrate(28800.,WATCH_DOCK,quote)
	return quote.seconds

# Buy the proposed wheel when affordable and run the actual hoist
# through the stop. Do not assume further winding or manual tows.
func skyway_timing(k: int) -> Vector2:
	if not Skyway.docked(self) or k not in range(3): return Vector2(INF,INF)
	var trial = simulation_copy()
	var wait: float = trial._wait_for_price(Skyway.price(trial,k))
	if not is_finite(wait) or not trial.couplings[4] or not Skyway.place(trial,k,Skyway.Launch.FLEET):
		return Vector2(wait,INF)
	return Vector2(wait,wait+trial.hoist_seconds())

# Consume a private copy up to the exact disengagement of the screw.
func hoist_seconds() -> float:
	if not Skyway.working(self) or not couplings[4]: return INF
	var quote := StageQuote.new()
	quote.shaft_target = Skyway.limit(self)
	_integrate(28800.,WATCH_SHAFT,quote)
	return quote.seconds

# Both bobbins start with the same yarn. The slower one reaches the
# tensioner last, before either clutch can run out of its first band.
func loom_link_seconds(dye: int,plain := false) -> float:
	if not Weave.open(self) or Weave.count(self)>=6 or not couplings[4] or not fleet.has("weaving"): return INF
	if Weave.spool(self,0) or Weave.spool(self,1): return INF
	var trial = simulation_copy()
	if plain: trial.fleet.orchard.erase("silk")
	if not Weave.sweep(trial,dye): return INF
	var n := Weave.count(trial)
	var slow := minf(Weave.gain(trial,n,0),Weave.gain(trial,n,1))
	var arc := Weave.end(trial,0,1)*Weave.link_at(n)/slow
	var quote := StageQuote.new()
	quote.shaft_target = trial.shafts[4]+arc/Honey.ratio(Honey.gear(trial))
	trial._integrate(28800.,WATCH_SHAFT,quote)
	return quote.seconds

# Forecast on a copy so a future governor shift never changes the live train.
func silk_seconds() -> float:
	var job := Silk.current(self)
	if not job or not couplings[4]: return INF
	var quote := StageQuote.new()
	quote.shaft_target = job.finish
	simulation_copy()._integrate(28800.,WATCH_SHAFT,quote)
	return quote.seconds

func freight_seconds(i: int, back := false) -> float:
	if not freight.has(i) or (back and not freight[i].has("back")): return INF
	if (back and not returning(i)) or (not back and delivered(i)): return 0.0
	if not couplings[4]: return INF
	var quote := StageQuote.new()
	quote.shaft_target = freight[i].back.arrival if back else freight[i].arrival
	simulation_copy()._integrate(28800.,WATCH_SHAFT,quote)
	return quote.seconds


class DistrictQuote:
	var first_light := INF
	var weighted_finish := INF
	var weighted_balance := 0.0
	var total := 0
	var finish := INF
	var balance := 0.0
	var dawn_link := INF
	var dawn_capacity := 0.0
	var beacon_capacity := 0.0
	var link_rate := 0.0
	var beacon_rate := 0.0
	var dawn_load := 0.0
	var stalled_site := -1
	var stalled_stage := -1
	var stall_load := 0.0
	var stall_capacity := 0.0
	var reduced_capacity := 0.0
	var shift := North.Shift.NONE
	var reward := ""
	var alternative := INF
	var speed_gear := false
	var slot := 0

# Compare a whole district before committing its first link. Subsequent
# stages are requested immediately, without discretionary counterweights.
func district_quote(site: int, fast: bool = drive, slot: int = couplings[4]) -> DistrictQuote:
	return northern_route([site],fast,slot)

# Run each leg on the same copy so the first beacon's torque, income,
# new drag and remaining spring all carry into the next connection.
func northern_route(sites: Array, fast: bool = drive, slot: int = couplings[4]) -> DistrictQuote:
	var quote := DistrictQuote.new()
	var trial = simulation_copy()
	trial.shift(fast)
	trial.couplings[4] = slot
	var duration := 0.0
	for site in sites:
		if not North.ready(trial,site) or trial.north[site]!=0: return quote
		for stage in North.STAGES.size(): quote.total += North.stage_price(site,stage)
		for stage in North.STAGES.size():
			# Branch at the actual Forge bearing, after paying for the
			# bridge. The Mint may just have unlocked the tower weight.
			if site==1 and stage==1 and North.can_balance(trial,site):
				var weighted: StageQuote = trial.lift_quote(site,true)
				quote.weighted_finish = duration+weighted.finish
				quote.weighted_balance = weighted.balance
			if not North.start(trial,site): return quote
			if site==sites[0] and stage==1:
				quote.dawn_load = North.force(trial,site)
				quote.dawn_capacity = North.lift_capacity(trial,trial.couplings[4])
			var step := StageQuote.new()
			trial._integrate(28800.0,WATCH_NORTH,step)
			if not is_finite(step.seconds):
				quote.stalled_site = site
				quote.stalled_stage = stage
				quote.shift = North.recovery(trial)
				# Measure at the predicted stop. The first beacon can change
				# motor torque and the governor can change the selected gear.
				if trial.north_left>0:
					quote.stall_load = North.force(trial,site)
					if trial.couplings[4]:
						quote.stall_capacity = North.forecast(trial,trial.couplings[4]).x
					quote.reduced_capacity = North.forecast(trial,1).x
				return quote
			duration += step.seconds
			if site==sites[0] and stage==0:
				quote.dawn_link = duration
				if site: quote.link_rate = trial.branch_rate()
		if is_inf(quote.first_light):
			quote.first_light = duration
			if site in [1,2]:
				quote.beacon_capacity = North.lift_capacity(trial,trial.couplings[4])
				quote.beacon_rate = trial.branch_rate()
	quote.finish = duration
	quote.balance = trial.brass
	quote.reward = North.reward(trial,sites[-1])
	return quote

# Only suggest a change the player can make before releasing the
# link. Once engaged the governor still controls its usual cam stops.
func district_options(site: int) -> DistrictQuote:
	var current := district_quote(site)
	for fast in [drive,not drive]:
		for slot in [1,2]:
			if fast==drive and slot==couplings[4]: continue
			var option := district_quote(site,fast,slot)
			if option.finish+2.0<current.finish and option.finish<current.alternative:
				if not is_finite(current.finish): current.reward = option.reward
				current.alternative = option.finish
				current.speed_gear = fast
				current.slot = slot
	return current

# Both times start now. Request the beacon the moment the tower seats
# so spending on a faster lift can still delay the light through funding.
func lift_quote(site: int, weighted: bool) -> StageQuote:
	var quote := StageQuote.new()
	if weighted and not North.can_balance(self,site): return quote
	if north[site] not in [1,2]: return quote
	var trial = simulation_copy()
	# A counterweight must be bought outright. Forecast waiting without
	# placing an order, then use the resulting speed, phase and spring.
	quote.ready = 0.0
	if weighted:
		var base := North.price(self,site)
		var total := base+North.weight_price(self,site)
		if brass<total:
			quote.ready = trial._wait_for_price(total)
			# A parcel may arrive before enough brass for a local weight.
			# Keep all brass minted on the trip for the following beacon.
			var source := North.supplier(site)
			if total>base and freight.has(source) and couplings[4]:
				var shipment = simulation_copy()
				var trip := StageQuote.new()
				trip.shaft_target = freight[source].arrival
				shipment._integrate(28800.,WATCH_SHAFT,trip)
				if trip.seconds<quote.ready:
					# The shaft event solver stops within 1e-8 of the dock.
					shipment.shafts[4] = trip.shaft_target
					trial = shipment
					quote.ready = trip.seconds+trial._wait_for_price(base)
			if not is_finite(quote.ready): return quote
	if not North.start(trial,site,weighted): return quote
	trial._integrate(28800.0,WATCH_NORTH,quote)
	quote.seconds += quote.ready
	if north[site]==2:
		quote.finish = quote.seconds
	elif is_finite(quote.seconds) and North.start(trial,site):
		var beacon := StageQuote.new()
		trial._integrate(28800.0,WATCH_NORTH,beacon)
		quote.finish = quote.seconds+beacon.seconds
	# Read the drum after any governor changes, including a shift at
	# the lens pickup. The player's current slot may differ by then.
	quote.north_shift = North.recovery(trial)
	quote.balance = trial.brass
	return quote

# Only used on a forecast copy with no competing order.
func _wait_for_price(target: int) -> float:
	if brass>=target: return 0.
	var wait := StageQuote.new()
	wait.funding_target = target
	_integrate(28800.,WATCH_FUNDING,wait)
	if is_finite(wait.seconds): brass = target
	return wait.seconds

# Compare a manual shift now, keeping the same stored energy and
# letting the governor work at the next cam. No future hand strokes.
class NorthTiming:
	# Torque and Speed rows, Reduction and Overdrive columns.
	var times := PackedFloat64Array([INF,INF,INF,INF])
	var loaded := PackedVector2Array([Vector2.ZERO,Vector2.ZERO,Vector2.ZERO,Vector2.ZERO])
	var payment := 0.0
	var current := INF
	var best := INF
	var fast := false
	var slot := 0

	func worth_shifting() -> bool:
		return best+2.<current

# Compare whole stages, including clutch inertia, spring decay and changes in load.
func north_timing() -> NorthTiming:
	var result := NorthTiming.new()
	if north_site<0: return result
	if north_left==0:
		# A reservation carries no load. Stop before the automatic debit
		# on a separate copy so the complete routes retain their own seat angle.
		var pending = simulation_copy()
		pending.north_site = -1
		pending.north_delivery = -1
		result.payment = pending._wait_for_price(North.price(self,north_site))
		if north_delivery>=0:
			result.payment = maxf(result.payment,freight_seconds(north_delivery))
	for fast in [drive,not drive]:
		for slot in [couplings[4],3-couplings[4]]:
			var route = north_trial(slot,fast)
			var cell: int = 2*int(fast)+slot-1
			if north_left>0: result.loaded[cell] = North.forecast(route,slot)
			var seconds: float = route.north_elapsed()
			result.times[cell] = seconds
			if fast==drive and slot==couplings[4]: result.current = seconds
			if seconds<result.best:
				result.fast = fast
				result.slot = slot
				result.best = seconds
	return result

# Compare holding the current drum ratio against automatic shifts for
# the rest of this job. Switching on evaluates the load immediately.
# An already enabled governor respects manual overrides to the next cam.
func governor_comparison() -> Vector2:
	if north_site<0: return Vector2.INF
	var times := Vector2.INF
	for i in 2:
		var trial = simulation_copy()
		trial.governor = bool(i)
		if trial.governor and not governor:
			trial.tower_cam = false
			trial.lens_cam = false
			North.govern(trial)
		var quote := StageQuote.new()
		trial._integrate(28800.,WATCH_NORTH,quote)
		times[i] = quote.seconds
	return times

# A hand-set cam uses Overdrive only on the unloaded part of the
# tower. Its return stroke precedes any separately latched beacon.
func can_set_tower_cam() -> bool:
	return north_site>0 and north[north_site]==1 and latch_ready() and not governor and not drive and couplings[4]==1 and not tower_cam

func set_tower_cam():
	if not can_set_tower_cam(): return
	tower_cam = true
	if North.engaged(self,north_site): couplings[4] = 2

# The rim selector is unloaded until the lens seats. Completing the
# trace sets the next ratio without moving the shaft or winding a spring.
func lens_approach() -> bool:
	return north_site>=3 and north[north_site]==2 and north_left>0 and not governor and couplings[4]!=0 \
		and (drive or couplings[4]==2) and not North.engaged(self,north_site) and not North.balanced(self,north_site)

func set_lens_cam(pending := 0.):
	if not lens_approach(): return
	shift(false,pending)
	lens_cam = couplings[4]==2

func latch_ready() -> bool:
	return north_site>=0 and north_left>0 and north[north_site]<2 and latch_work>=LATCH_WORK

func start_latched(site: int, slot: int) -> bool:
	if not North.start(self,site,slot>2): return false
	# Like a manual shift, override the governor until the next load change.
	couplings[4] = 1+(slot-1)%2
	return true

class LatchPlan:
	var times := Vector4(INF,INF,INF,INF)
	var lit := Vector4(INF,INF,INF,INF)
	var balance := Vector4.ZERO
	var gap := Vector4.ZERO
	var shift := Vector4i.ZERO
	var alternate := Vector4(INF,INF,INF,INF)
	var ratio := Vector4i.ZERO
	var weight := -1
	var shortfall := 0.

func latch_plan(project_beacon := true) -> LatchPlan:
	var result := LatchPlan.new()
	if not latch_ready(): return result
	var trial = simulation_copy()
	var first := StageQuote.new()
	trial._integrate(28800.,WATCH_NORTH,first)
	if not is_finite(first.seconds): return result
	# Check the unlocked upgrade, cargo arrival and balance at the
	# actual tooth where this lift finishes, including offline income.
	if North.can_balance(trial,north_site):
		result.weight = North.weight_price(trial,north_site)
		result.shortfall = maxf(0.,North.price(trial,north_site)+result.weight-trial.brass)
	for slot in range(1,5 if result.weight>=0 and not result.shortfall else 3):
		var route = trial.simulation_copy()
		if not route.start_latched(north_site,slot): continue
		var step := StageQuote.new()
		route._integrate(28800.,WATCH_NORTH,step)
		if not is_finite(step.seconds): continue
		result.times[slot-1] = first.seconds+step.seconds
		# Keep the simulated cam position, governor and spring. The final
		# beacon is a comparison only. A latch commits exactly one step.
		if not project_beacon: continue
		if route.north[north_site]==2:
			result.gap[slot-1] = maxf(0.,North.price(route,north_site)-route.brass)
			if not North.start(route,north_site): continue
			# The governor can shift when the tower unloads. Compare
			# against the ratio actually engaged when the beacon starts.
			var other: int = 3-route.couplings[4]
			result.ratio[slot-1] = other
			result.alternate[slot-1] = first.seconds+step.seconds+route.north_seconds(other)
			var beacon := StageQuote.new()
			route._integrate(28800.,WATCH_NORTH,beacon)
			if not is_finite(beacon.seconds):
				result.shift[slot-1] = North.recovery(route)
				continue
			step.seconds += beacon.seconds
		result.lit[slot-1] = first.seconds+step.seconds
		result.balance[slot-1] = route.brass
	return result

func latch(slot: int) -> bool:
	if slot not in [1,2,3,4] or not latch_ready(): return false
	if latched_slot==slot:
		latched_slot = 0
		return true
	if not is_finite(latch_plan(false).times[slot-1]): return false
	latched_slot = slot
	return true

func north_trial(slot: int, fast: bool):
	var trial = simulation_copy()
	trial.shift(fast)
	if slot!=couplings[4]:
		trial.tower_cam = false
		trial.lens_cam = false
	trial.couplings[4] = slot
	return trial

func north_seconds(slot: int, fast: bool = drive, start_site := -1) -> float:
	if north_site<0 and start_site<0: return INF
	var trial = north_trial(slot,fast)
	if start_site>=0 and not North.start(trial,start_site): return INF
	return trial.north_elapsed()

# Advance a private forecast to the next Northreach stop.
func north_elapsed() -> float:
	var quote := StageQuote.new()
	_integrate(28800.,WATCH_NORTH,quote)
	return quote.seconds

func beacon_quote(site: int) -> StageQuote:
	return lift_quote(site,false) if north[site]==2 else StageQuote.new()

# Stop at the exact payment angle, including queued winds.
const WATCH_FUNDING := -2
func funding_seconds(fast: bool, target := INF) -> float:
	if planned_job()<0: return INF
	var trial = simulation_copy()
	trial.shift(fast)
	var estimate := StageQuote.new()
	estimate.funding_target = target
	trial._integrate(28800.0,WATCH_FUNDING,estimate)
	return estimate.seconds

# Each row compares one action taken now. Watch the actual payment
# and lift stops on the same trajectory, including any other active load.
func workshop_times(id: int, clicks := 1) -> Array[Vector2]:
	var rows: Array[Vector2] = []
	if id<0 or id>=4 or (workshop_order!=id and not jobs.has(id)): return rows
	for action in 3:
		var trial = simulation_copy()
		if action==1:
			if clicks<1 or clicks>trial.wind_slots():
				rows.append(Vector2(-1,-1))
				continue
			# Play the extra clicks at the actual tap rate, after any
			# existing queue and the unfinished part of the first stroke.
			trial.queued_winds += clicks
		if action==2: trial.shift(not drive)
		rows.append(trial.workshop_elapsed(id))
	return rows

# Consume a private simulation fork through both stops.
func workshop_elapsed(id: int) -> Vector2:
	var payment := 0.0
	if workshop_order==id:
		var pending := StageQuote.new()
		_integrate(28800.0,WATCH_FUNDING,pending)
		payment = pending.seconds
	var lift := StageQuote.new()
	if is_finite(payment): _integrate(28800.0,id,lift)
	return Vector2(payment,payment+lift.seconds)

# Continue a private forecast from the last workshop. Vector2 holds
# Windmill construction alone and total time from the choice to Skyport.
# Fit Reduction to the three Sunwheel lifts, without any hand strokes.
func finish_skyport_route(elapsed: float) -> Vector2:
	var mill := INF
	for step in 3:
		elapsed += _wait_for_price(PROJECT_COSTS[0][step])
		if not is_finite(elapsed) or not invest(1,step,1): return Vector2(INF,INF)
		var duration := lift_path(self,4).finish
		if not is_finite(duration): return Vector2(INF,INF)
		elapsed += duration
		if step==2: mill = duration
	for id in [1,2]:
		if id==1 and dock_supplied(): continue
		if not buy(id,true) and not plan_workshop(id): return Vector2(mill,INF)
		elapsed += workshop_elapsed(id).y
		if not is_finite(elapsed): break
	return Vector2(mill,elapsed)

# Optional bridge times are keyed by the second workshop. Each vector
# holds total elapsed seconds in Torque and Speed, without further input.
func workshop_preview(id: int, bridge: Dictionary = {}, onward = null, opening = null, onward_gears := []) -> Array[Vector2]:
	if opening!=null: opening.clear()
	bridge.clear()
	var rows: Array[Vector2] = []
	if id<0 or id>=4 or not levels[0] or planned_job()>=0 or not jobs.is_empty() or not available(id): return rows
	for fast in [false,true]:
		var trial = simulation_copy()
		trial.shift(fast)
		if not trial.buy(id,true) and not trial.plan_workshop(id): return []
		var elapsed: Vector2 = trial.workshop_elapsed(id)
		rows.append(elapsed)
		# Compare the first two upgrades in either order. Pay for the
		# second only when the first is running, with the same drive.
		if opening!=null and bench_choice() and is_finite(elapsed.y):
			var other := 1-id
			if levels[1] and not id: trial.compare_third_mill(opening,elapsed.y,cost(0))
			opening.price = cost(id)+trial.cost(other)
			if trial.buy(other,true) or trial.plan_workshop(other):
				var times: Vector2 = opening.get("times",Vector2.INF)
				times[int(fast)] = elapsed.y+trial.workshop_elapsed(other).y
				opening.times = times
			continue
		# Always start the comparison from the live inertia. Previewing a
		# different gear must not shift the flywheel twice on the return row.
		var follow: bool = onward!=null and (drive==fast if onward_gears.is_empty() else fast in onward_gears)
		if follow and levels[1]==1 and levels[0]==2:
			onward.append(trial.finish_skyport_route(elapsed.y))
		if levels[0]!=2 or levels[1]!=0 or not is_finite(elapsed.y): continue
		# Continue from the actual handoff. Carry surplus brass, shaft
		# speed and unspent spring charge into either legal second lift.
		for second in [0,1]:
			if second==0 and id==0: continue
			var route = trial.simulation_copy()
			if not route.buy(second,true) and not route.plan_workshop(second): continue
			var total: Vector2 = bridge.get(second,Vector2(INF,INF))
			total[int(fast)] = elapsed.y+route.workshop_elapsed(second).y
			bridge[second] = total
			if follow:
				onward.append(route.finish_skyport_route(total[int(fast)]))
	return rows

# Carry the real handoff speed, surplus and remaining spring turns
# through both purchases. Compare at a common gear without hand work.
func dock_quote(site: int, fast: bool) -> float:
	if site not in [0,1] or not dock_routes(): return INF
	var trial = simulation_copy()
	trial.shift(fast)
	var elapsed := 0.
	for id in [site,2]:
		if not trial.buy(id,true) and not trial.plan_workshop(id): return INF
		elapsed += trial.workshop_elapsed(id).y
		if not is_finite(elapsed): return INF
	return elapsed

# The Reduction pair is parked until Gearmill 3 actually engages.
# Avoid reserving either price or moving a shaft on credit.
func can_link_mill() -> bool:
	return projects[0]==2 and levels[0]==2 and jobs.is_empty() and planned_job()<0 and available(0)

func link_mill() -> bool:
	if not can_link_mill() or not (buy(0,true) or plan_workshop(0)): return false
	windmill_next = true
	return true

# Before the first pull, cap the quoted gain at the travel available
# before the Windmill takes payment. Afterward credit only actual travel.
func mill_hand_gain(finish: float) -> float:
	if not windmill_next or not is_finite(finish): return 0.
	var trial = simulation_copy()
	if prepared[0]>0:
		trial.prepared[0] = 0.
		var baseline := lift_path(trial,4).finish
		return maxf(0.,baseline-finish) if is_finite(baseline) else 0.
	var mill: float = trial.workshop_elapsed(0).y
	if not is_finite(mill) or trial.order!=1: return 0.
	var wait: float = mill+trial.funding_seconds(trial.drive)
	if not is_finite(wait): return 0.
	trial.turn_rim(1,wait*rim_speed_limit(1))
	return maxf(0.,finish-mill-lift_path(trial,4).finish)

# Compare two motor-only routes from the same Windmill footing.
# Keep the main gear, fit Reduction, then build the first Skyport.
# The copy carries any brass, spring charge and momentum between lifts.
func windmill_route(upgrade: bool) -> Vector2:
	var trial = simulation_copy()
	var elapsed := 0.0
	if upgrade:
		if not trial.buy(0,true) and not trial.plan_workshop(0): return Vector2(INF,INF)
		elapsed = trial.workshop_elapsed(0).y
	if not is_finite(elapsed): return Vector2(INF,INF)
	elapsed += trial._wait_for_price(PROJECT_COSTS[0][2])
	if not is_finite(elapsed) or not trial.invest(1,2,1): return Vector2(INF,INF)
	elapsed += lift_path(trial,4).finish
	if not is_finite(elapsed): return Vector2(INF,INF)
	if not trial.buy(2,true) and not trial.plan_workshop(2): return Vector2(elapsed,INF)
	return Vector2(elapsed,elapsed+trial.workshop_elapsed(2).y)

# Keep every quote visible, but reserve prompts for gains large enough
# to justify interrupting a hand stroke. A finite finish beats a stall.
const WORKSHOP_SAVING := 1.0

static func workshop_advice(rows: Array[Vector2], saving := WORKSHOP_SAVING) -> int:
	var best := 0
	for j in [1,2]:
		if rows[j].y>=0 and rows[j].y<rows[best].y: best = j
	return best if best and rows[0].y-rows[best].y>=saving else 0

# Forecast the two alternatives on independent copies. For an unfunded
# lift, quote construction time assuming a start now, excluding saving.
func stage_trial(region: int, slot: int):
	var trial = simulation_copy()
	var id := region+3
	if jobs.has(id):
		if not trial.fit(region,slot): return null
	else:
		var price := project_price(region)
		# An unfunded drop replaces the old plan. A paid drop leaves
		# another district's queued order free to load the motor.
		if brass<price and trial.order!=region: trial.cancel_order()
		trial.brass = maxf(brass,price)
		if not trial.invest(region,projects[region-1],slot): return null
	return trial

# Run the actual connected train through payment and any cam change.
# Re-fitting a hypothetical pair here would change the player's plan.
func winding_finish(region: int) -> float:
	if region<=0: return INF
	if order!=region and (not jobs.has(region+3) or not couplings[region-1]): return INF
	return lift_path(simulation_copy(),region+3).finish

func stage_quote(region: int, slot: int) -> StageQuote:
	var forecast := StageQuote.new()
	var trial = stage_trial(region,slot)
	if trial: forecast.minted = trial._integrate(28800.0,region+3,forecast)
	return forecast

# Sample the slower train again at the instant the faster one reaches
# its cam. Comparing final totals rewards a pair just for taking longer.
class Comparison:
	var rim_gain := 0.0
	var payment_gain := 0.0
	var funding := Vector2(INF,INF)
	var times := Vector2(INF,INF)
	var totals := Vector2.ZERO
	var common := Vector2.ZERO
	var next_stall := [false,false]
	var torque_time := Vector2(INF,INF)
	# Current and shifted main gear, then Reduction and Overdrive.
	var paths := [[],[]]
	var winds := [0,0]
	var horizon := 0.
	var wallets := PackedFloat64Array()

	# All four forks start together. Coast early finishers after the
	# lift without buying the next job or replaying the construction.
	func compare_income(forks: Array):
		if forks.size()!=4 or forks.has(null): return
		for i in 4:
			var finish: float = paths[int(i>=2)][i%2].finish
			if not is_finite(finish): return
			horizon = maxf(horizon,finish)
		for i in 4:
			var remaining: float = horizon-paths[int(i>=2)][i%2].finish
			if remaining>0: forks[i].advance(remaining)
			wallets.append(forks[i].brass)

# After a solo two-stage lift, follow the district to its next
# project or the next unlock. Never replace an existing player order.
func followup_job(region: int) -> int:
	if not complete(region): return region+3
	if region==1 and not levels[2]:
		return 2 if dock_supplied() else 1
	if region==2 and not levels[3]:
		return bell_supplier()
	if region in [3,4]:
		var other := 7-region
		return 8 if complete(other) else other+3
	return -1

# Consume only a finished simulation fork. Stop before spending
# anything, including when the next purchase is already affordable.
func wait_for_purchase(id: int) -> float:
	if id<4:
		if brass>=cost(id): return 0
		if not plan_workshop(id): return INF
	elif not stage(id-3,1): return INF
	var estimate := StageQuote.new()
	_integrate(28800.0,WATCH_FUNDING,estimate)
	return estimate.seconds

# Carry the same trial through the handoff. A partially wound spring can
# get a drum moving without storing enough work to finish the next cam.
func lift_path(trial, id: int, compare_change := false, follow := false, keep_finish := false) -> StageQuote:
	var path := StageQuote.new()
	var change
	path.minted = trial._integrate(28800.0,id,path)
	if not trial.jobs.has(id):
		path.finish = path.seconds
	elif is_finite(path.seconds):
		# Compare changing the pair at the chime with staying in gear.
		# Keep the momentum, spring and other lifts at the same instant.
		if compare_change:
			change = trial.simulation_copy()
			if change.fit(id-3,3-change.couplings[id-4]):
				path.change_torque = change.drum_capacity(id-3,change.couplings[id-4])
				var after := StageQuote.new()
				change._integrate(28800.0,id,after)
				path.change_finish = path.seconds+after.seconds
		var next := StageQuote.new()
		trial._integrate(28800.0,id,next)
		path.finish = path.seconds+next.seconds
	if is_finite(path.finish): path.finish_brass = trial.brass
	if is_finite(path.change_finish): path.change_brass = change.brass
	# The earlier finisher can keep earning while the other lift runs.
	# Keep both purchase forks intact and always report shift minus hold.
	if follow and id==4 and is_finite(path.finish) and is_finite(path.change_finish) \
			and roller_stage(id-3) and not drive and couplings[id-4]==1 and jobs.size()==1 and planned_job()<0:
		var first = trial if path.finish<path.change_finish else change
		var coast = first.simulation_copy()
		coast.advance(absf(path.finish-path.change_finish))
		var delta: float = coast.brass-path.change_brass if path.finish<path.change_finish else path.finish_brass-coast.brass
		path.shift_surplus = delta if cam_slot(id-3) else -delta
	if follow and is_finite(path.finish):
		var job: int = trial.followup_job(id-3)
		if job>=0:
			path.followup = trial.job_name(job)
			# An unfunded order consumes its simulation. Keep the finish
			# available for comparisons at equal elapsed time.
			if keep_finish and (job>=4 or trial.brass<trial.cost(job)):
				trial = trial.simulation_copy()
			path.ready = path.finish+trial.wait_for_purchase(job)
			if is_finite(path.change_finish):
				path.change_ready = path.change_finish+change.wait_for_purchase(job)
	if not is_finite(path.finish):
		path.stop_percent = floori(trial.progress(id)*100+0.000001)
		path.stop_capacity = trial.drum_capacity(id-3,trial.couplings[id-4])
		path.stop_need = trial.lift_weight(id)
	return path

# Only test charges a player can actually add. More clicks extend
# assistance but do not raise the spring's peak torque.
func winds_to_finish(region: int, slot: int) -> int:
	var trial = stage_trial(region,slot)
	var clicks := 0
	while trial.queue_wind():
		clicks += 1
		if is_finite(lift_path(trial.simulation_copy(),region+3).finish): return clicks
	return 0

# Both local gear pairs wait on the same disconnected fork. Advance
# each main gear to payment once, then split there. In particular the
# spring can run out or another load can finish before the motor engages.
func compare_plan(preview := false, follow := false) -> Comparison:
	assert(order>0)
	var result := Comparison.new()
	for shift_main in 2:
		var paid = simulation_copy()
		if shift_main: paid.shift(not drive)
		var wait := StageQuote.new()
		paid._integrate(28800.0,WATCH_FUNDING,wait)
		result.funding[shift_main] = wait.seconds
		# Reuse the Speed payment state to compare a return to Torque
		# with holding the current ratio. Both include spring decay.
		if shift_main and not preview and not drive and jobs.is_empty() and is_finite(wait.seconds) and wait.seconds>=5.0:
			# Leave enough time to finish an opening hand stroke.
			var clutch = paid.simulation_copy()
			clutch.payment_shift = true
			var fork = clutch.stage_trial(order,ordered_slot)
			var finish := wait.seconds+lift_path(fork,order+3).finish
			var held: float = result.paths[0][ordered_slot-1].finish
			if is_finite(finish) and is_finite(held): result.payment_gain = held-finish
		for i in 2:
			var path := StageQuote.new()
			if is_finite(wait.seconds):
				var trial = paid.stage_trial(order,i+1)
				var available: float = trial.drum_capacity(order,i+1)
				path = lift_path(trial,order+3,false,follow)
				path.ready += wait.seconds
				path.start_torque = available
				path.finish += wait.seconds
			result.paths[shift_main].append(path)
			if not shift_main:
				result.times[i] = path.finish
				result.next_stall[i] = is_finite(path.seconds) and not is_finite(path.finish)
		# While saving, the hand drives an isolated fork. The motor
		# reaches payment in the same state with or without that work.
		if not shift_main and not preview and is_finite(wait.seconds):
			var held: bool = paid.prepared[order-1]>0
			var current: float = result.paths[0][ordered_slot-1].finish
			if held: paid.prepared[order-1] = 0.0
			else:
				# Assume release at payment. Continuing by hand then
				# competes with the motor and is a separate choice.
				paid.turn_rim(order,wait.seconds*rim_speed_limit(order))
			var alternative = paid.stage_trial(order,ordered_slot)
			var other: float = wait.seconds+lift_path(alternative,order+3).finish
			var assisted := current if held else other
			var unassisted := other if held else current
			if is_finite(assisted): result.rim_gain = maxf(0,unassisted-assisted)
	return result

func waiting_for_brass(region: int) -> bool:
	return region==order or (not jobs.has(region+3) and brass<PROJECT_COSTS[region-1][projects[region-1]])

# Forecast the second drum before offering parallel work in the footer.
# With one powered load the remaining angle fixes the brass at completion,
# independent of rpm. A heavy cam can stall before reaching that angle.
func can_fund_in_parallel(region: int) -> bool:
	if region not in [3,4] or complete(region) or jobs.size()!=1 or planned_job()>=0: return false
	var active := 7-region
	var id := active+3
	if not jobs.has(id) or not couplings[id-4]: return false
	var job: Dictionary = jobs[id]
	var price: float = PROJECT_COSTS[region-1][projects[region-1]]
	# A set cam changes the remaining output turns and may stall the
	# second stage. Follow both loads instead of extrapolating this ratio.
	if cam_slot(active) or (roller_stage(active) and couplings[id-4]==2):
		var trial = simulation_copy()
		var lift := lift_path(trial,id)
		return is_finite(lift.finish) and trial.brass>price+1e-7
	var balance: float = brass+job.left/local_ratio(id)*yield_per_turn()/TAU
	if balance<=price+1e-7: return false
	var peak := peak_weight(id)
	if peak*local_ratio(id)*ratio(drive)>=stall_torque():
		return is_finite(lift_path(simulation_copy(),id).finish)
	return true

# A drop before payment replaces any other plan. Preview that exact
# handoff, including the spring and live loads when the brass arrives.
func compare_drop(region: int, show_next := false, income := false) -> Comparison:
	# When comparing the pairs, carry both routes through the cam
	# and the next purchase. A competing order can spend that brass.
	var solo := jobs.is_empty() or (jobs.size()==1 and jobs.has(region+3))
	var follow: bool = show_next and solo and (planned_job()<0 or order==region)
	if order==region: return compare_plan(false,follow)
	var result: Comparison
	if waiting_for_brass(region):
		var trial = simulation_copy()
		if trial.stage(region,1): result = trial.compare_plan(true,follow)
	if not result: result = compare_pairs(region,follow,income)
	if show_next and region in [3,4] and jobs.size()==1 and planned_job()<0:
		compare_overlap(region,result)
	return result

# Compare committing now against fitting the same pair at the instant
# the first lift finishes. Both paths carry the spring, cams and inertia.
func compare_overlap(region: int, result: Comparison):
	var active := 7-region
	var id := active+3
	if not jobs.has(id) or not couplings[active-1]: return
	var solo = simulation_copy()
	var alone := lift_path(solo,id).finish
	if not is_finite(alone):
		for path in result.paths[0]: path.queue_blocked = true
		return
	var saving := waiting_for_brass(region)
	if saving and result.funding.x>=alone: return
	var stalled := false
	for i in 2:
		var path: StageQuote = result.paths[0][i]
		var parallel = simulation_copy() if saving else stage_trial(region,i+1)
		if saving: parallel.stage(region,i+1)
		var effect := Overlap.new()
		effect.project = job_name(id)
		effect.alone = alone
		effect.together = lift_path(parallel,id).finish
		effect.serial = alone+lift_path(solo.stage_trial(region,i+1),region+3).finish
		path.overlap = effect
		if not is_finite(path.finish) or not is_finite(effect.together): stalled = true
	# Only simulate a main downshift when one of the drops would stall.
	# The other row already times the new lift. Also follow the original
	# load through its final cam, even if the new lift finishes first.
	if not drive or not stalled: return
	for i in 2:
		var trial = simulation_copy()
		trial.shift(false)
		if saving: trial.stage(region,i+1)
		else: trial.invest(region,projects[region-1],i+1)
		var first := lift_path(trial,id).finish
		result.paths[0][i].overlap.torque_finish = maxf(first,result.paths[1][i].finish)

func compare_pairs(region: int, follow := false, income := false) -> Comparison:
	var result := Comparison.new()
	var forks := []
	var sequence := can_pair_cam(region)
	var solo: bool = changing_load(region+3) and jobs.size()==1 and planned_job()<0 and couplings[region-1]!=0
	for i in 2:
		var fork = stage_trial(region,i+1)
		if not fork: continue
		var alternate = fork.simulation_copy()
		alternate.shift(not drive)
		var engaged: bool = jobs.has(region+3) and couplings[region-1]==i+1
		var option := lift_path(fork,region+3,engaged or sequence,follow or (solo and (engaged or phase_index(region+3)==1)),income)
		var shifted := lift_path(alternate,region+3,sequence,follow,income)
		if income:
			if not forks: forks.resize(4)
			forks[i] = fork
			forks[i+2] = alternate
		result.paths[0].append(option)
		result.paths[1].append(shifted)
		result.next_stall[i] = is_finite(option.seconds) and not is_finite(option.finish)
		if option.stop_percent>=0 and engaged:
			result.winds[i] = winds_to_finish(region,i+1)
		if drive and not is_finite(option.seconds): result.torque_time[i] = shifted.seconds
		result.times[i] = option.seconds
		result.totals[i] = option.minted
	if income: result.compare_income(forks)
	result.common = result.totals
	var first := minf(result.times.x,result.times.y)
	if is_finite(first) and result.times.x!=result.times.y:
		var slower := int(result.times.y>result.times.x)
		var trial = stage_trial(region,slower+1)
		if trial: result.common[slower] = trial.advance(first)
	return result

# The bridge and tower idlers have 16 teeth to the hub's 32.
# A hand can add 3 N·m there, over no more than the arc actually
# dragged. Split that angular stop in the same solver as the spring.
const HAND_TORQUE := 3.0
const HAND_HUB_SPEED := 2.5
var hand_arc := 0.0
var hand_work := 0.0

func advance(seconds: float, held_tool := 0, holding_crank := false, hand_turn := 0.0, at_hub := false, hoist_arc := 0.) -> float:
	hand_work = 0.0
	if hand_turn>0 and is_finite(hand_turn) and seconds>0 and (North.can_push_hub(self) if at_hub else North.can_push(self)):
		# The beacon rim has twice the idler radius and drives the hub
		# directly. Equal hand force and linear speed give the same
		# 6 N·m torque ceiling and 2.5 rad/s hub travel budget.
		var hub_turn := hand_turn if north[north_site]==2 else hand_turn/2
		hand_arc = minf(hub_turn,minf(.09,seconds*HAND_HUB_SPEED))
	elif hoist_arc>0 and is_finite(hoist_arc) and seconds>0 and north_site<0 and couplings[4] and Skyway.working(self):
		# Copper hoist wheels have the same pitch as the 32T line shaft.
		# The view supplies travel already reflected through the installed ratio.
		hand_arc = minf(hoist_arc,minf(.09,seconds*HAND_HUB_SPEED))
	var made := _integrate_motor(seconds,-1,null,held_tool) if holding_crank else _integrate(seconds,-1,null,held_tool)
	hand_arc = 0.0
	return made

# A long absence can span multiple unlocks. Record each new cam origin
# at the same angular stop that changes the load, before advancing again.
func advance_offline(seconds: float) -> float:
	var waiting := {}
	for slot in range(6):
		if not deployment_ready(slot): waiting[slot] = true
	var minted := _integrate(seconds,-1,null,0,waiting)
	branch_stop.fill(-INF)
	return minted

# Return gross brass, including production spent by automatic purchases.
# For a forecast stop at the selected lift's next transition.
func _integrate(seconds: float, watch: int, estimate: StageQuote = null, held_tool := 0, waiting = null) -> float:
	# A click can restart a stalled motor. Spend time up to the tooth
	# on the old load, then integrate the rest with the charged spring.
	var made := 0.0
	var elapsed := 0.0
	while queued_winds>0 and seconds>0:
		if not can_charge():
			queued_winds = 0
			break
		var travel := next_click_travel()
		if travel<=0:
			queued_winds = 0
			break
		var dt := minf(seconds,travel/TAP_SPEED)
		made += _integrate_motor(dt,watch,estimate,held_tool,waiting)
		if estimate and is_finite(estimate.seconds):
			turn_crank(minf(travel,estimate.seconds*TAP_SPEED))
			estimate.seconds += elapsed
			return made
		wind_ticks += turn_crank(minf(travel,dt*TAP_SPEED))
		seconds -= dt
		elapsed += dt
	if seconds>0:
		made += _integrate_motor(seconds,watch,estimate,held_tool,waiting)
		if estimate: estimate.seconds += elapsed
	return made

func _integrate_motor(seconds: float, watch: int, estimate: StageQuote = null, held_tool := 0, waiting = null) -> float:
	var elapsed := 0.0
	# Solve J dw/dt = T_stall - (T_stall/w_free + b*r²) w between
	# completions. Split at the exact shaft angle even for offline earnings.
	var made := 0.0
	var r := ratio(drive)
	while seconds > 0:
		if north_site>=0 and north_left==0: North.fund(self)
		var queued := queued_after()
		var delay := cut_delay(queued,ordered_slot) if queued and cut_order() else INF
		if delay<=1e-8:
			release_cam()
			queued = 0
		var price := float(order_price()) if planned_job()>=0 and not queued else INF
		if watch==WATCH_FUNDING: price = minf(price,estimate.funding_target)
		if brass >= price-1e-7:
			if watch==WATCH_FUNDING:
				estimate.seconds = elapsed
				return made
			brass = maxf(brass,order_price())
			if workshop_order>=0:
				if not buy(workshop_order): cancel_order()
				r = ratio(drive)
			else:
				var site := order
				if not invest(site,projects[site-1],ordered_slot): cancel_order()
				# Open the clutch at the exact payment angle. Even a long
				# frame cannot pull a held mark out from under the pointer.
				elif held_tool==site and (tool_ready(site) or hand_remaining(site,true)>1e-7):
					grip_rim(site)
				r = ratio(drive)
			# Either payment can release a second order on this tooth.
			if planned_job()>=0: continue
			# The order is consumed. Its old price must never limit the next
			# stroke, even if the balance still covers another purchase.
			price = INF
		var resistance := stall_torque()/FREE_SPEED + drag()*r*r
		# Only advance() can supply hand travel, after validating the
		# specific grip. A completed lift must shed any unused stroke.
		var push := hand_arc>1e-8 and (north_site>=0 or Skyway.working(self))
		var extra := 2*HAND_TORQUE*gearing(couplings[4]) if push else 0.0
		var steady := (motor_torque()+(extra-gravity())*r)/resistance
		# A pawl holds the load once the flywheel has spent its energy.
		# Integrate only up to zero speed, never through it into reverse.
		var landing := flight_stop() if levels[2]>=3 and not jobs.is_empty() else INF
		if steady<=0 and speed<=1e-10:
			speed = 0
			# Gas cells can still leave after unloading, even if the
			# combined load on two drums keeps the pawl locked.
			var wait := minf(seconds,landing)
			for id in jobs: advance_flight(id,wait)
			if is_inf(landing): break
			elapsed += wait
			seconds -= wait
			continue
		var tau := (FLYWHEEL + ROTOR*r*r)/resistance
		var limit := delay if queued else INF
		if strike_at: limit = minf(limit,strike_at-output_angle)
		var cam_stop := INF
		if couplings[4] and (cam_orders or index_cuts):
			cam_stop = minf(North.cam_limit(self),North.Relay.limit(self))
			if windows: cam_stop = minf(cam_stop,Glass.limit(self))
			if silk:
				var fabric := Silk.current(self)
				if fabric: cam_stop = minf(cam_stop,Silk.limit(fabric))
			if fleet:
				cam_stop = minf(cam_stop,minf(Air.limit(self),Skyway.limit(self)))
				cam_stop = minf(cam_stop,minf(Rose.limit(self),Water.limit(self)))
				cam_stop = minf(cam_stop,minf(Honey.limit(self),Cross.limit(self)))
				cam_stop = minf(cam_stop,minf(Optics.limit(self),Sync.limit(self)))
				cam_stop = minf(cam_stop,Peal.limit(self))
				cam_stop = minf(cam_stop,Etch.limit(self))
				cam_stop = minf(cam_stop,Road.limit(self))
				cam_stop = minf(cam_stop,Weir.limit(self))
				cam_stop = minf(cam_stop,Hours.limit(self))
				cam_stop = minf(cam_stop,Chorus.limit(self))
				cam_stop = minf(cam_stop,Rail.limit(self))
				cam_stop = minf(cam_stop,East.limit(self))
				cam_stop = minf(cam_stop,Falls.limit(self))
				cam_stop = minf(cam_stop,Canopy.limit(self))
				cam_stop = minf(cam_stop,Score.limit(self))
				cam_stop = minf(cam_stop,Duet.limit(self))
				cam_stop = minf(cam_stop,Wire.limit(self))
				cam_stop = minf(cam_stop,Post.limit(self))
				cam_stop = minf(cam_stop,Line.limit(self))
				cam_stop = minf(cam_stop,Skybridge.limit(self))
				cam_stop = minf(cam_stop,Lantern.limit(self))
				cam_stop = minf(cam_stop,Banner.limit(self))
				cam_stop = minf(cam_stop,Song.limit(self))
				cam_stop = minf(cam_stop,Parade.limit(self))
				cam_stop = minf(cam_stop,Beacons.limit(self))
			if round_stop>0: cam_stop = minf(cam_stop,round_stop)
			limit = (cam_stop-shafts[4])/gearing(couplings[4])
		if watch==WATCH_SHAFT:
			limit = minf(limit,(estimate.shaft_target-shafts[4])/gearing(couplings[4]))
		if couplings[4]:
			# Split at the last tool turn so a new die affects only
			# subsequent motion, including on long offline advances.
			for press in die_orders:
				var left: float = die_orders[press].finish-shafts[4]
				if left>1e-8: limit = minf(limit,left/gearing(couplings[4]))
			for press in quadrants:
				var left: float = quadrants[press].finish-shafts[4]
				if left>1e-8: limit = minf(limit,left/gearing(couplings[4]))
			# A fare rebate can fund the next planned lift mid-frame.
			for town in freight:
				if returning(town):
					limit = minf(limit,maxf(0,freight[town].back.arrival-shafts[4])/gearing(couplings[4]))
		for id in jobs:
			var g := local_ratio(id)
			if g>0: limit = minf(limit,(jobs[id].left-jobs[id].get("handoff",0.0))/g)
		# Brass is minted by output angle, so funding is another exact
		# event like reaching the end of a lift, even during offline play.
		var roller := roller_region()
		var batch := main_batch()
		var value := rolled_batch(batch,roller)/TAU
		# A single stroke can straddle docking, payment and a governor
		# shift. Reprice only its remaining hub arc at the new ratio.
		if push: limit = minf(limit,hand_arc/gearing(couplings[4]))
		if north_site>=0:
			if north_left>0 and couplings[4]:
				var stop := North.change_at(self,north_site)
				if north_left<=stop+1e-8: stop = 0
				limit = minf(limit,(north_left-stop)/gearing(couplings[4]))
			elif north_delivery>=0 and not delivered(north_delivery):
				# While the cart is travelling brass can pass the price.
				# Split at the dock first, then at payment if still short.
				if couplings[4]:
					limit = minf(limit,(freight[north_delivery].arrival-shafts[4])/gearing(couplings[4]))
			elif north_left==0 and value>0:
				limit = minf(limit,(North.price(self,north_site)-brass)/value)
		if is_finite(price) and value>0: limit = minf(limit,(price-brass)/value)
		# A cam changes both batch and drag. Finish the old interval
		# exactly at its brass mark before calculating the next load.
		if press_cam>=PressCam.MATCH and value>0:
			var mark := press_limit()
			if brass<mark-1e-7: limit = minf(limit,(mark-brass)/value)
		# Like a lift, exhaustion is an angular stop on the same train.
		# A stalled pawl can hold torque indefinitely without doing work.
		var per_charge := (charge_angle() if spring_burst else CHARGE_ANGLE)*r
		var spring_limit := reserve*per_charge if reserve>0 else INF
		limit = minf(limit,spring_limit)
		var dt := minf(seconds,landing)
		if steady<0: dt = minf(dt,tau*log(1.0-speed/steady))
		var angle := maxf(0,integrated_angle(dt,speed,steady,tau)*r)
		if angle >= limit:
			var lo := 0.0
			for i in 48:
				var mid := (dt+lo)*0.5
				if integrated_angle(mid,speed,steady,tau)*r < limit: lo = mid
				else: dt = mid
			angle = limit
		made += value*angle
		if jobs.size()>1 and levels[3]: cut_stroke(angle)
		brass += value*angle
		if roller:
			# Track the extra part of the payment already made.
			var press: Dictionary = jobs[roller+3]
			press.stamped = press.get("stamped",0.)+(value-batch/TAU)*angle
		speed = maxf(0,steady + (speed-steady)*exp(-dt/tau))
		input_angle += angle/r
		output_angle += angle
		var struck := strike_at>0 and output_angle>=strike_at
		if struck:
			milling_scrap = false
			last_strike = strike_at
			cut_gears(SECTOR_ANGLE)
			strike_at = 0.
			if forge_site:
				if bridge_gears:
					fit_bridge_gear(0,forge_site)
					forge_site = 0
				else:
					load_sector(true)
		if test_slot:
			# Same branch as an engaged pair, with no reflected drum
			# load. Split a long frame at contact, even across a shift.
			var input: float = -angle/r*trains[int(drive)][test_slot].speeds[Train.BRANCH]
			turns[0][test_slot-1] += maxf(0.,input-test_remaining)
			test_remaining = maxf(0.,test_remaining-input)
		for i in couplings.size():
			if couplings[i] and not parked_rim(i+1):
				var path: Train = trains[int(drive)][couplings[i]]
				turns[i][couplings[i]-1] -= angle/r*path.speeds[Train.BRANCH]
				shafts[i] += angle/r*path.speeds[Train.DRUM]
		if shafts[4]>=cam_stop-1e-8:
			if index_cuts and not cam_orders: North.Index.service(self)
			if silk and silk.back().finish>shafts[4]: Silk.take_up(self)
			Rounds.finish(self)
			North.Relay.dispatch(self)
			if fleet: Water.finish(self)
			if fleet:
				Honey.finish(self)
				Cross.finish(self)
				Optics.finish(self)
				Sync.finish(self)
				Peal.finish(self)
				Etch.finish(self)
				Road.finish(self)
				Weir.finish(self)
				Hours.finish(self)
				Chorus.finish(self)
				Rail.finish(self)
				East.finish(self)
				Falls.finish(self)
				Canopy.finish(self)
				Score.finish(self)
				Duet.finish(self)
				Wire.finish(self)
				Post.finish(self)
				Line.finish(self)
				Skybridge.finish(self)
				Lantern.finish(self)
				Banner.finish(self)
				Song.finish(self)
				Parade.finish(self)
				Beacons.finish(self)
				Air.handoff(self)
			North.govern(self)
		if north_delivery>=0 and couplings[4] and angle>0:
			# Round the last fraction of a shaft step onto the exact dock.
			var dock: float = freight[north_delivery].arrival
			if shafts[4]<dock and shafts[4]>=dock-1e-8: shafts[4] = dock
		for town in freight:
			if returning(town) and shafts[4]>=freight[town].back.arrival-1e-8:
				freight[town].back.paid = true
				var rebate := North.rebate(town)
				brass += rebate
				made += rebate
		if push:
			hand_arc = maxf(0,hand_arc-angle*gearing(couplings[4]))
			hand_work += extra*angle
			if north_left>0 and north[north_site]<2:
				latch_work = minf(LATCH_WORK,latch_work+extra*angle)
		if north_left>0:
			var transition := North.change_at(self,north_site)
			var crossing := north_left>transition+1e-8
			north_left -= angle*gearing(couplings[4])
			if north_left<=1e-8:
				var completed := north_site
				# The cam closes after the last link tooth, before the
				# next stroke. A hand-latched tower still owns its fork.
				if dawn_return and completed<9 and not north[completed]:
					couplings[4] = 1
					dawn_return = false
				if tower_cam:
					couplings[4] = 1
					tower_cam = false
				north[completed] += 1
				north_site = -1
				north_left = 0
				hand_arc = 0.
				var next := latched_slot
				latched_slot = 0
				latch_work = 0.
				# A one-stage quote must still end here. Live and offline
				# advances use the remaining frame on the new load.
				if next and watch!=WATCH_NORTH: start_latched(completed,next)
			elif crossing and north_left<=transition+1e-8:
				if lens_cam:
					lens_cam = false
					couplings[4] = 1
				elif tower_cam: couplings[4] = 2
				else: North.govern(self)
		elif north_site>=0: North.fund(self)
		elapsed += dt
		seconds -= dt
		if reserve>0:
			reserve = 0.0 if angle>=spring_limit else (spring_limit-angle)/per_charge
			if not reserve and not queued_winds: spring_burst = false
		# Commit the entire shaft stroke before returning a forecast.
		# Another lift can change cam or finish on the same stroke.
		var reached := watch==WATCH_NORTH and north_site<0
		if watch==WATCH_STRIKE: reached = struck
		if watch==WATCH_STATION: reached = Delta.count(self)>estimate.parts
		if watch==WATCH_EMBER:
			reached = not Ember.booked(self)
			if not reached: (estimate as FurnaceQuote).sample(self)
		if watch==WATCH_RIME:
			reached = not Rime.active(self)
			if not reached: (estimate as CraneQuote).sample(self)
		if watch==WATCH_HELIO: reached = not Helio.active(self)
		if watch==WATCH_PRISM: reached = not Prism.active(self)
		if watch==WATCH_ORCHARD: reached = not Orchard.active(self)
		if watch==WATCH_LOCK: reached = Locks.count(self)>estimate.parts
		if watch==WATCH_DOCK: reached = Air.total(self)>estimate.parts
		if watch==WATCH_CHORD: reached = Organ.count(self)>estimate.parts or not Organ.active(self)
		if watch==WATCH_SHAFT: reached = shafts[4]>=estimate.shaft_target-1e-8
		var reconnect := false
		for id in jobs.keys():
			jobs[id].left -= angle*local_ratio(id)
			var change := change_cam(id)
			if jobs[id].has("flight") or jobs[id].has("departure"): advance_flight(id,dt)
			if id==watch and (change or jobs[id].left<=1e-8): reached = true
			if jobs[id].left<=1e-8:
				# The Bell hands the existing teeth to the bridge cutters.
				# Return the unstruck sector when the press changes over.
				if id==3 and strike_at:
					return_stock()
					forge_site = 0
					if not milling_scrap: brass += SECTOR_PRICE
					milling_scrap = false
					strike_at = 0.
				if id in [1,4]: return_feed()
				# Recutting the jack leaves its loaned race on the outer shaft.
				if id==1: jack_loan = false
				if id < 4: levels[id] += 1
				else:
					projects[id-4] += 1
					if id==5 and (separate_bearing() or complete(2)): star_rollers = false
					if id in [6,7]:
						reconnect = jobs.has(13-id) and jobs[13-id].has("resume_pair")
						branch_stop[id-6] = output_angle
						branch_pair[id-6] = couplings[id-4]
					finished_stamps[id] = jobs[id].get("stamped",0.)
				if id==twin_until: twin_press = false
				var next_pair: int = jobs[id].get("next_pair",0) if id in [4,5] else 0
				jobs.erase(id)
				# A later explicit purchase takes priority over the detent.
				if id==4 and next_pair and planned_job()<0: stage(1,next_pair)
				if dock_after>=0 and id==dock_after:
					dock_after = -1
					if planned_job()<0 and available(2): workshop_order = 2
				if id==0 and bell_after_mill:
					if planned_job()<0 and not bell_supplied() and available(bell_after_mill):
						bell_chain = bell_after_mill
						workshop_order = bell_chain
					bell_after_mill = 0
				if bell_chain and id==bell_chain:
					if planned_job()>=0:
						bell_chain = 0
					elif bell_supplied():
						bell_chain = 0
						workshop_order = 3
					else:
						workshop_order = id
				if id==5: next_star_lift(next_pair)
				if district_run and id==district_run+3: next_district(district_run)
				if id==0 and windmill_next:
					windmill_next = false
					if planned_job()<0 and projects[0]==2: stage(1,1)
				if opening_next>=0 and id==1-opening_next:
					workshop_order = opening_next
					opening_next = -1
				if waiting:
					for slot in waiting.keys():
						if deployment_ready(slot):
							saved_deployments[slot] = output_angle
							waiting.erase(slot)
		# Finish debiting the old stroke before closing the parked clutch.
		# Otherwise job insertion order can give the second drum free travel.
		if reconnect: resume_bridge()
		if reached:
			estimate.seconds = elapsed
			return made
	return made

const FIRST_PRESS := 38
const SPARE_DISCOUNT := 12

# Park Gearmill 2 behind the paid press. The normal opening detent
# transfers the order on completion, including after an offline catch-up.
func defer_mill() -> bool:
	if levels[0]!=1 or levels[1] or jobs.size()!=1 or not jobs.has(1): return false
	if planned_job()>=0 or opening_next>=0 or not available(0): return false
	opening_next = 0
	return true

# Finish both workshops, then order Gearmill 3 at the first opportunity.
# The last time is a comparison only. Neither drop commits that purchase.
func mill_sequence(defer: bool) -> Vector3:
	var trial = simulation_copy()
	if defer:
		if not trial.defer_mill(): return Vector3.INF
	elif not trial.buy(0) and not trial.plan_workshop(0): return Vector3.INF
	var press: float = trial.workshop_elapsed(1).y
	if not is_finite(press): return Vector3.INF
	var mill: float
	if trial.levels[0]==2:
		var both = simulation_copy()
		if not both.buy(0) and not both.plan_workshop(0): return Vector3.INF
		mill = both.workshop_elapsed(0).y
	else:
		mill = press+trial.workshop_elapsed(0).y
	var sun := INF
	if is_finite(mill) and (trial.buy(0,true) or trial.plan_workshop(0)):
		sun = maxf(mill,press)+trial.workshop_elapsed(0).y
	return Vector3(press,mill,sun)

func can_reorder_opening(next: int) -> bool:
	return next in [0,1] and next==opening_next and workshop_order==1-next and jobs.is_empty() and levels[0]==1 and levels[1]<2

# The spare makes the first press cheaper or unlocks Burst on the mill.
# Keep hand travel on its original wheel and the cam on the first payment.
func reorder_opening(next: int) -> bool:
	if not can_reorder_opening(next): return false
	opening_next = workshop_order
	workshop_order = next
	spare_reserved = next==1 and not levels[1]
	return true

func opening_duration(reverse: bool) -> float:
	if not can_reorder_opening(opening_next): return INF
	var trial = simulation_copy()
	if reverse: trial.reorder_opening(opening_next)
	var first: int = trial.workshop_order
	var elapsed: float = trial.workshop_elapsed(first).y
	if not is_finite(elapsed): return INF
	return elapsed+trial.workshop_elapsed(1-first).y

func opening_price(first: int) -> int:
	return cost(0)+(cost(1) if first==1 or levels[1] else FIRST_PRESS)

func cost(i: int) -> int:
	if i==2 and imported_jack(): return COSTS[2]+JACK_PRICE
	if i == 0 and levels[0] == 1: return 13
	if i == 0 and levels[0] == 2: return 27
	if i == 1 and not levels[1]: return FIRST_PRESS-SPARE_DISCOUNT if spare_press() else FIRST_PRESS
	return roundi(COSTS[i] * pow(1.85, levels[i]))

func available(i: int) -> bool:
	return north_site<0 and not jobs.has(i) and requirement(i).is_empty() and levels[i] < (1 if i == 3 else 5)

func buy(i: int, hand_fitted := false) -> bool:
	if not available(i) or brass < cost(i):
		return false
	if district_run: cancel_order()
	if i==2: dock_after = -1
	if i in [1,2]: supplier_after_star = 0
	if i in [1,2,3]: bell_after_mill = 0
	if i in [1,2,3] and bell_chain!=i: bell_chain = 0
	if opening_next==i: opening_next = -1
	if i==0 and levels[0]==1 and not levels[1] and not jobs.has(1): spare_in_mill = true
	if i==1 and spare_press(): spare_in_mill = false
	brass -= cost(i)
	engage(i,WORK[i])
	if workshop_order==i and i in [1,2]: jobs[i].hoop_origin = output_angle
	if i==0 and not levels[0]: jobs[i].wing_origin = input_angle
	if hand_socket(i):
		if i==0: mill_offsets[levels[0]-1] = seated[0]-output_angle
		elif i==1 and levels[1]: works_offsets[levels[1]-1] = seated[1]-output_angle
		elif not levels[i]: feed_phase[i] = seated[i]-output_angle
		jobs[i].prefit = hand_fitted or workshop_order==i or seated[i]>0
		if i in [0,1,2] and levels[i]: jobs[i].roof_hand = seated[i]
		elif seated[i]>0: jobs[i].fixture_hand = seated[i]
		if (has_follower(i) or i==0) and seated[i]>seat_limit(i):
			jobs[i].wall_start = seated[i]/jobs[i].angle
		jobs[i].left -= seated[i]
		seated[i] = 0.0
	if workshop_order==i:
		if payment_shift: shift(false)
		var next := opening_next
		var linked := windmill_next and i==0
		var dock := dock_after
		var supplier := bell_chain
		var after_mill := bell_after_mill
		cancel_order()
		if i==0: bell_after_mill = after_mill
		if dock==i: dock_after = dock
		if supplier==i: bell_chain = supplier
		windmill_next = linked
		opening_next = next
	return true

func chart_choices() -> int:
	var choices := learned_charts
	if north[9]==3:
		for i in Chart.ROUTES.size():
			if Chart.lit(self,i)==6: choices |= 1<<i
	return choices

func next_guide(choice: int) -> int:
	var choices := chart_choices()
	if choice in range(4) and choices & (1<<choice): return choice
	if guide>=0 and choices & (1<<guide): return guide
	for i in 4:
		if choices & (1<<i): return i
	return -1

func rewind(choice := -1) -> void:
	if levels[3]:
		milling_scrap = false
		strike_at = 0.
		forge_site = 0
		forge_stock = 0
		last_strike = 0.
		precision_mask = 0
		bridge_gears.clear()
		branch_stop.fill(-INF)
		matching_angle = 0.
		bearing_site = 0
		jack_loan = false
		twin_press = false
		guide = next_guide(choice)
		learned_charts = chart_choices()
		rewinds += 1
		banked_tunes += chimes.count(4)
		banked_freight += deliveries()
		banked_returns += completed_returns()
		freight.clear()
		chimes.fill(0)
		if complete(5): suns += 1
		jobs.clear()
		north.fill(0)
		north_seats.clear()
		primed = 0
		burnished.clear()
		die_orders.clear()
		quadrants.clear()
		index_cuts.clear()
		cam_orders.clear()
		relays.clear()
		relay_queue.clear()
		movements = 0
		combs = [0,1,2,-1]
		round_stop = 0.
		arrangements.clear()
		windows.clear()
		silk.clear()
		fleet.clear()
		shuttle.fill(0)
		encore = -1
		minted_weights = 0
		north_weights = 0
		latch_work = 0.
		latched_slot = 0
		governor = false
		dawn_return = false
		tower_cam = false
		lens_cam = false
		north_site = -1
		north_delivery = -1
		north_left = 0
		cancel_order()
		couplings.fill(0)
		shafts.fill(0.0)
		prepared.fill(0.0)
		seated.fill(0.0)
		mill_offsets.fill(0.0)
		works_offsets.fill(0.0)
		feed_phase.fill(0.0)
		for pair in turns: pair.fill(0.0)
		crank_slack = 0
		crank = 0
		stroke = 0
		reserve = 0
		spring_burst = false
		spare_in_mill = false
		return_feed()
		star_rollers = false
		queued_winds = 0
		brass = 0
		levels.fill(0)
		projects.fill(0)
		drive = false
		speed = 0.0
		input_angle = 0.0
		output_angle = 0.0

const SAVE_KEYS = ["dock_after","windmill_next","district_run","district_limit","district_delivery","star_resume","star_pending_pair","supplier_after_star","bell_chain","bell_after_mill","forge_site","forge_stock","rollers_at_payment","opening_next","jack_loan","sun_die","sun_rollers","milling_scrap","star_rollers","spare_in_mill","pair_mode","precision_mask","last_strike","strike_at","spring_burst","payment_from_speed","spare_reserved","bridge_gears","matching_angle","bearing_site","twin_press","press_cam","bank_quarters","twin_until","dawn_return","tower_cam","lens_cam","guide","learned_charts","freight","banked_freight","banked_returns","payment_shift","chimes","banked_tunes","governor","primed","burnished","die_orders","quadrants","index_cuts","cam_orders","relays","relay_queue","movements","combs","round_stop","arrangements","windows","silk","fleet","shuttle","encore","latch_work","latched_slot","north_weights","minted_weights","north","north_site","north_delivery","north_left","north_seats","works_offsets","mill_offsets","workshop_order","seated","feed_phase","prepared","order","ordered_slot","brass","levels","rewinds","drive","muted","speed","projects","jobs","suns","reserve","queued_winds","couplings","turns","shafts","crank","crank_slack","stroke","input_angle","output_angle"]

# In-flight bridge cams and the sky carrier use the same output shaft.
# These visual start angles have no effect on production forecasts.
var saved_deployments := {}

func save_game(deployments := {}) -> Error:
	var cfg := ConfigFile.new()
	for key in SAVE_KEYS:
		cfg.set_value("town",key,get(key))
	if not deployments.is_empty(): cfg.set_value("town","deployments",deployments)
	cfg.set_value("town","time",Time.get_unix_time_from_system())
	# ConfigFile.save can report OK on a short buffered write. Verify
	# the closed file before letting it replace the player's last save.
	var pending := SAVE + ".tmp"
	var expected := cfg.encode_to_text().to_utf8_buffer()
	var out := FileAccess.open(pending,FileAccess.WRITE)
	if not out: return FileAccess.get_open_error()
	out.store_buffer(expected)
	out.close()
	return commit_save(expected)

static func commit_save(expected: PackedByteArray) -> Error:
	var pending := SAVE + ".tmp"
	if expected.is_empty() or FileAccess.get_file_as_bytes(pending)!=expected:
		return ERR_FILE_CANT_WRITE
	return DirAccess.rename_absolute(pending,SAVE)

func restore(now := Time.get_unix_time_from_system()) -> float:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE) != OK:
		return 0
	return restore_config(cfg,now)

func restore_config(cfg: ConfigFile,now: float) -> float:
	dawn_return = false
	tower_cam = false
	lens_cam = false
	stop_district()
	district_limit = 0
	dock_after = -1
	bell_chain = 0
	bell_after_mill = 0
	supplier_after_star = 0
	star_pending_pair = 0
	star_resume = 0
	opening_next = -1
	windmill_next = false
	spring_burst = false
	spare_in_mill = false
	return_feed()
	star_rollers = false
	spare_reserved = false
	pair_mode = -1
	precision_mask = 0
	bridge_gears = []
	milling_scrap = false
	forge_site = 0
	forge_stock = 0
	last_strike = 0.
	strike_at = 0.
	matching_angle = 0.
	bearing_site = 0
	jack_loan = false
	twin_press = false
	test_clutch(0)
	finished_stamps.clear()
	branch_stop.fill(-INF)
	learned_charts = 0
	guide = -1
	primed = 0
	burnished.clear()
	die_orders.clear()
	quadrants.clear()
	index_cuts.clear()
	cam_orders.clear()
	relays.clear()
	relay_queue.clear()
	movements = 0
	combs = [0,1,2,-1]
	round_stop = 0.
	arrangements.clear()
	windows.clear()
	silk.clear()
	fleet.clear()
	shuttle.fill(0)
	encore = -1
	minted_weights = 0
	north_weights = 0
	latch_work = 0.
	latched_slot = 0
	chimes.fill(0)
	banked_tunes = 0
	banked_freight = 0
	banked_returns = 0
	freight.clear()
	north_delivery = -1
	payment_shift = false
	payment_from_speed = false
	for key in SAVE_KEYS:
		set(key,cfg.get_value("town",key,get(key)))
	if not lends_race() or bearing_site not in [1,2,3,4,5]: jack_loan = false
	if not sun_transfer(): return_feed()
	if sun_rollers or not can_stamp(): sun_die = false
	if order!=1 or sun_rollers or sun_die or not can_stamp(): rollers_at_payment = false
	if not levels[2] or complete(2) or (separate_bearing() and not roller_transfer()): star_rollers = false
	var limit := GEAR_TURNS.size() if levels[3] else int(early_press())
	for index in bridge_gears.size():
		if bridge_gears[index]==STAR_INDEX and (index!=0 or not early_press() or not clutch_available(index) or not levels[2] or complete(2)): bridge_gears[index] = 0
		if bridge_gears[index]==WINDMILL_CLUTCH and not clutch_available(index): bridge_gears[index] = 0
	if bridge_gears.size()>limit or not bridge_gears.all(func(site): return site in [0,3,4,WINDMILL_CLUTCH,STAR_INDEX]):
		bridge_gears = []
	if jobs.has(4) and (not can_queue_sun() or jobs[4].get("next_pair",0) not in [1,2]):
		jobs[4].erase("next_pair")
	precision_mask &= ((1<<bridge_gears.size())-1) & 6
	if not limit or not is_finite(matching_angle) or matching_angle<0 or bridge_gears.size()==GEAR_TURNS.size() or matching_angle>=TAU*GEAR_TURNS[bridge_gears.size()]:
		matching_angle = 0.
	if not early_press() or bridge_gears or not is_finite(strike_at) or strike_at<=output_angle or strike_at>output_angle+TAU*(1.25+(SCRAP_TURNS if milling_scrap else 0))+.00001:
		strike_at = 0.
	if not strike_at: milling_scrap = false
	if not strike_at or not forge_destination(forge_site): forge_site = 0
	forge_stock = clampi(forge_stock,0,2-sectors()) if forge_site else 0
	if not is_finite(last_strike) or last_strike>output_angle: last_strike = 0.
	if early_press(): matching_angle = 0. if bridge_gears else sectors()*SECTOR_ANGLE
	if twin_until not in [5,6,7,8] or not jobs.has(twin_until) or press_cam or not twin_press: twin_until = -1
	if not levels[1] or press_cam not in range(4): press_cam = PressCam.MANUAL
	if press_cam!=PressCam.MATCH or bank_quarters not in range(1,6): bank_quarters = 4
	if guide not in range(4) or (learned_charts & (1<<guide))==0: guide = -1
	# Older saves recorded the output stroke but not the initial
	# crank angle. Reconstruct once so a later shift cannot move it.
	if not levels[0] and jobs.has(0) and not jobs[0].has("wing_origin"):
		jobs[0].wing_origin = input_angle-progress(0)*jobs[0].angle/local_ratio(0)
	queued_winds = clampi(queued_winds,0,6)
	if not spring_unlocked() or (reserve<=0 and not queued_winds): spring_burst = false
	saved_deployments.clear()
	var starts = cfg.get_value("town","deployments",{})
	if starts is Dictionary:
		for id in range(6):
			var angle = starts.get(id)
			if (angle is float or angle is int) and angle>=0 and angle<=output_angle:
				saved_deployments[id] = angle
	if not cfg.has_section_key("town","projects"):
		# Preserve districts already restored by pre-0.4 saves.
		projects = [3 if levels[0]>=3 or levels[2] else 0,3 if levels[1]>=3 or levels[3] else 0]
	while projects.size() < 5: projects.append(0)
	if north_site>=0 and not North.ready(self,north_site):
		north_site = -1
		north_left = 0
	if north_delivery>=0 and (north_site<0 or north_left>0 or not North.supplies_stage(self,north_delivery,north_site)):
		# An orphaned reservation must never silently buy a standard lift.
		north_delivery = -1
		if north_left==0: north_site = -1
	if north_site<0 or north_left<=0 or north[north_site]>=2 or not is_finite(latch_work): latch_work = 0.
	if north_site not in range(9) or north[north_site]!=0 or couplings[4]!=2: dawn_return = false
	latch_work = clampf(latch_work,0,LATCH_WORK)
	if latch_work<LATCH_WORK or latched_slot not in [1,2,3,4]: latched_slot = 0
	if lens_cam and (drive or not lens_approach()): lens_cam = false
	if tower_cam and (north_site<=0 or north[north_site]!=1 or not latch_ready() or governor or drive or couplings[4]!=(2 if North.engaged(self,north_site) else 1)):
		tower_cam = false
	if not cfg.has_section_key("town","couplings"):
		for i in projects.size():
			if projects[i] or jobs.has(i+4): couplings[i] = 1
	if order and (order<1 or order>5 or not region_open(order) or complete(order)
			or jobs.has(order+3) or ordered_slot not in [1,2]):
		cancel_order()
	if pair_mode not in [0,1,2] or order not in [3,4] or complete(7-order) or not jobs.is_empty():
		pair_mode = -1
	if workshop_order>=0 and (order or workshop_order>=4 or starting() or not available(workshop_order)):
		workshop_order = -1
	for id in [6,7]:
		if not jobs.has(id) or not jobs[id].has("resume_pair"): continue
		if not jobs.has(13-id) or couplings[id-4] or jobs[id].resume_pair not in [1,2] or jobs[13-id].has("resume_pair"):
			jobs[id].erase("resume_pair")
	if district_run not in [3,4] or not region_open(district_run) or district_limit<=projects[district_run-1] or district_limit>PROJECTS[district_run-1].size() or pair_mode>=0 or not (
			(order==district_run and jobs.is_empty()) or (planned_job()<0 and jobs.size()==1 and jobs.has(district_run+3))):
		stop_district()
	elif district_delivery!=heavy_step(district_run,district_limit) or (jobs.has(district_run+3) and district_delivery==projects[district_run-1]):
		district_delivery = -1
	if star_resume not in [1,2] or not indexing_star() or workshop_order not in [0,1,2]: star_resume = 0
	if indexing_star() and not star_resume and not jobs.has(5) and order!=2: bridge_gears[0] = WINDMILL_CLUTCH
	if dock_after not in [0,1] or not complete(1) or levels[2] or not (workshop_order==dock_after or (jobs.has(dock_after) and planned_job()<0)):
		dock_after = -1
	if bell_after_mill not in [1,2] or not complete(2) or levels[3] or bell_supplied() or bell_chain or not (workshop_order==0 or (jobs.has(0) and planned_job()<0)):
		bell_after_mill = 0
	if bell_chain not in [1,2] or not complete(2) or levels[3] or bell_supplied() or not (jobs.has(bell_chain) or workshop_order==bell_chain):
		bell_chain = 0
	if supplier_after_star:
		var supplier := supplier_after_star
		supplier_after_star = 0
		defer_supplier(supplier)
	if jobs.has(5) or not can_queue_star() or star_pending_pair not in [1,2]: star_pending_pair = 0
	if jobs.has(5) and (not can_queue_star() or jobs[5].get("next_pair",0) not in [1,2]):
		jobs[5].erase("next_pair")
	if windmill_next and (levels[0]!=2 or projects[0]!=2 or jobs.has(4) or order or not (jobs.has(0) or workshop_order==0)):
		windmill_next = false
	if opening_next not in [0,1] or levels[0]!=1 or levels[1]>=2 or not available(opening_next) or not (workshop_order==1-opening_next or (workshop_order<0 and jobs.has(1-opening_next))):
		opening_next = -1
	if workshop_order!=1 or levels[1]: spare_reserved = false
	if not drive or planned_job()<0: payment_shift = false
	if not payment_shift or workshop_order<0: payment_from_speed = false
	if not cfg.has_section_key("town","turns"):
		for i in shafts.size():
			var slot: int = maxi(1,couplings[i])
			turns[i][slot-1] = shafts[i]/gearing(slot)
	# ConfigFile rounds array entries to decimal text. Restore the
	# exact detent before checking grips or advancing offline funding.
	for i in seated.size():
		if seated[i]>0 and absf(seated[i]-seat_limit(i))<1e-9:
			seated[i] = seat_limit(i)
		elif shutter_stage(i) and not next_workshop_grip(i):
			seated[i] = WORK[i][0]*work_factor()*CARRIAGE_START
	# Autosaves can happen mid-drag. Loading counts as releasing the rim
	# before applying any offline production.
	for region in range(1,6): release_rim(region)
	return advance_offline(clampf(now - cfg.get_value("town","time",now),0,28800))
