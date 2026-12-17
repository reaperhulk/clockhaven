extends RefCounted
## Each order consumes whole revolutions of the selected cam's table.
## All times here are unwrapped radians on the common Northreach line.
const STAGES := ["Bearing","Cage","Beacon"]
const NEED := [64,112,168]
const PRICE := [240000,450000,750000]
const EPS := 1e-8

static func unlocked(s) -> bool:
	return s.cam_orders.size()==4 and s.cam_orders.back().finish-s.shafts[4]<=EPS

static func open(s, town: int) -> bool:
	return unlocked(s) and s.freight.has(town) and s.freight[town].get("back",{}).get("paid",false)

static func active(s, town: int) -> bool:
	return s.relays.has(town) and s.relays[town].finish-s.shafts[4]>EPS

static func tier(s, town: int) -> int:
	if not s.relays.has(town): return 0
	return s.relays[town].stage+int(not active(s,town))

static func built(s) -> int:
	var result := 0
	for town in s.relays: result += tier(s,town)
	return result

static func assigned(s, table: int) -> int:
	for town in s.relays:
		if s.relays[town].table==table and active(s,town): return town
	return -1

static func reserved(s, table: int) -> int:
	for town in s.relay_queue:
		if s.relay_queue[town].table==table: return town
	return -1

static func next_stage(s, town: int) -> int:
	return tier(s,town)+int(active(s,town))

static func eligible(s, town: int, table: int) -> bool:
	if table not in [2,4,6,8] or not open(s,town) or next_stage(s,town)>=3: return false
	if s.relay_queue.has(town) or reserved(s,table)>=0: return false
	return not s.relays.has(town) or s.relays[town].table!=table

# Both dependencies release at known line angles, even if a shift or
# counterweight changes the time taken to reach those angles.
static func dispatch(s):
	for town in s.relay_queue.keys():
		var job: Dictionary = s.relay_queue[town]
		if job.start-s.shafts[4]>EPS: continue
		s.relays[town] = job
		s.relay_queue.erase(town)

static func cancel(s, table: int) -> bool:
	var town := reserved(s,table)
	if town<0: return false
	s.brass += PRICE[s.relay_queue[town].stage]
	s.relay_queue.erase(town)
	return true

# The next cart may be less than a turn away. Wait for a complete batch
# before opening the gate. Rounding each absolute departure avoids drift.
static func slot(order: Dictionary, n: int) -> int:
	return ceili(((n+1)*order.turn-order.gap)/order.spacing-1e-10)

static func departure(order: Dictionary, n: int) -> float:
	return order.start+order.gap+slot(order,n)*order.spacing

static func cart(order: Dictionary, n: int) -> int:
	return posmod(order.first-order.direction*slot(order,n),8)

static func delivered(s, order: Dictionary) -> int:
	# Invert slot() using the last carrier to reach the far bend.
	var last := floori((s.shafts[4]+EPS-order.start-order.half-order.gap)/order.spacing)
	return clampi(floori((last*order.spacing+order.gap)/order.turn+1e-10),0,order.count)

static func begin(s, line, table: int) -> bool:
	var town: int = line.town
	if not eligible(s,town,table) or not s.couplings[4]: return false
	var stage := next_stage(s,town)
	if s.brass<PRICE[stage]: return false
	var next: Dictionary = line.reserve_cart(s,false)
	var half: float = line.length/(2*line.R)
	var start: float = s.shafts[4]
	var source := assigned(s,table)
	if source>=0: start = maxf(start,s.relays[source].finish)
	if active(s,town): start = maxf(start,s.relays[town].finish)
	var spacing := half/4
	var direction: int = line.N.direction_at(town)
	var skip := maxi(0,ceili((start-next.departure)/spacing-1e-10))
	var first := posmod(next.cart-direction*skip,8)
	var order := {"table":table,"stage":stage,"first":first,"gap":next.departure+skip*spacing-start,
		"start":start,"spacing":spacing,"half":half,"turn":TAU/line.N.tool_ratio(table),
		"direction":direction,"count":ceili(float(NEED[stage])/line.N.PLAN[table][3])}
	order.finish = departure(order,order.count-1)+half
	s.brass -= PRICE[stage]
	if start-s.shafts[4]>EPS:
		s.relay_queue[town] = order
	else:
		s.relays[town] = order
		line.N.govern(s)
	return true

static func can_balance(s, town: int) -> bool:
	if not active(s,town): return false
	var order: Dictionary = s.relays[town]
	if order.has("back"): return false
	var n := delivered(s,order)
	var home: float = departure(order,n)+2*order.half
	return home<order.finish-EPS

static func balance(s, town: int) -> bool:
	if not can_balance(s,town): return false
	var order: Dictionary = s.relays[town]
	var n := delivered(s,order)
	order.back = departure(order,n)+2*order.half
	order.ballast = n
	return true

# Each pair of crown segments has a pawl. Once the first half is
# delivered it can be seated by hand. On the last delivery the cam
# seats any outstanding pawls automatically.
static func seats(s,town: int) -> int:
	if not s.relays.has(town): return 0
	return s.relays[town].get("seats",0) if active(s,town) else 3

static func waiting(s,town: int) -> int:
	if not active(s,town): return 0
	var job: Dictionary = s.relays[town]
	var sections := floori(6.*delivered(s,job)/job.count)
	return (sections+1)/2-seats(s,town)

static func fit(s,town: int,index: int) -> bool:
	if waiting(s,town)<=0 or index!=seats(s,town): return false
	s.relays[town].seats = index+1
	s.North.govern(s)
	return true

static func load_at(s, town: int,preview := false) -> float:
	if not active(s,town): return 0.
	var order: Dictionary = s.relays[town]
	var engaged := seats(s,town)+int(preview and waiting(s,town)>0)
	var ballast := .4 if order.get("back",INF)-s.shafts[4]<=EPS else 1.
	return (3.5+order.stage*.75)*(1.-engaged*.2)*ballast

static func torque(s) -> float:
	var total := 0.
	for town in s.relays: total += load_at(s,town)
	return total

static func limit(s) -> float:
	var next := INF
	for order in s.relays.values():
		if order.finish-s.shafts[4]>EPS: next = minf(next,order.finish)
		if order.has("back") and order.back-s.shafts[4]>EPS: next = minf(next,order.back)
	return next
