extends RefCounted
## Each score is an eight-colour instruction tape. A pane seats only
## when the hand reaches its socket after the required firing turns.
const R = preload("res://rounds.gd")
const RECOVERY := .75
const BALANCE := .45
const WIDTH := .27
const INNER := 1.88
const PRICE := 200000
const COLORS := [Color("47dad4"),Color("ffbe45"),Color("fc6047"),Color("a582ff")]

static func tape(s, page: int) -> Array:
	var cells := []
	cells.resize(8)
	for voice in 4:
		var pins := R.pattern(page,voice,s.arrangements[page][voice])
		for j in 8:
			if pins&(1<<j): cells[j] = voice
	return cells

static func clashes(line: Array, cells: Array, offset: int) -> int:
	if line.is_empty(): return 0
	var count := 0
	for j in 8:
		if line.back().cells[(j+offset)%8]==cells[j]: count += 1
	return count

static func finished(s, town: int) -> int:
	var count := 0
	for job in s.windows.get(town,[]):
		if job.finish<=s.shafts[4]+1e-8: count += 1
	return count

static func total(s) -> int:
	var count := 0
	for town in s.windows: count += finished(s,town)
	return count

static func available(s, town: int, page: int) -> bool:
	if s.movements!=8 or town not in R.TOWNS or page not in range(8): return false
	var line: Array = s.windows.get(town,[])
	if line.size()>=4 or line.size()-finished(s,town)>=2: return false
	for job in line:
		if job.page==page: return false
	return s.brass>=PRICE*(line.size()+1)

static func program(s, town: int, page: int, offset: int) -> bool:
	if not available(s,town,page) or offset not in range(8): return false
	var cells := tape(s,page)
	var line: Array = s.windows.get(town,[])
	var cost := clashes(line,cells,offset)
	if cost>2: return false
	var layer := line.size()
	var start: float = s.shafts[4] if not layer else maxf(s.shafts[4],line.back().finish)
	var first := (floorf(start/TAU-offset/8.+1e-8)+1.+offset/8.)*TAU-R.BEAT
	var pitch := (1+layer/2)*TAU+R.BEAT
	line.append({"page":page,"offset":offset,"cells":cells.slice(8-offset)+cells.slice(0,8-offset),
		"first":first,"pitch":pitch,"finish":first+8*pitch,"balanced":false,"load":pressure(layer,cost)})
	s.windows[town] = line
	s.brass -= PRICE*(layer+1)
	s.North.govern(s)
	return true

static func active(s, town: int) -> Dictionary:
	var line: Array = s.windows.get(town,[])
	var i := finished(s,town)
	return line[i] if i<line.size() else {}

# The damper recovers heat after the current pane seats. Removing
# only whole turns keeps every subsequent socket under the hand.
static func crossing(job: Dictionary,n: int) -> float:
	return job.first+n*job.pitch-TAU*maxi(0,n-job.get("heat",8))

static func panes(s, job: Dictionary) -> int:
	var n := clampi(floori((s.shafts[4]+1e-8-job.first)/job.pitch),0,8)
	if not job.has("heat") or n<job.heat: return n
	var extra := floori((s.shafts[4]+1e-8-crossing(job,job.heat))/(job.pitch-TAU))
	return mini(8,job.heat+extra)

static func progress(s,job: Dictionary) -> float:
	var n := panes(s,job)
	if n==8: return 1.
	var fraction := inverse_lerp(crossing(job,n),crossing(job,n+1),s.shafts[4])
	return (n+clampf(fraction,0.,1.))/8.

static func can_recover(s,job: Dictionary) -> bool:
	return ready(s,job) and job.pitch>2.*TAU and panes(s,job)<7

static func recover(s,town: int,page: int,dest: int) -> bool:
	var job := active(s,town)
	if not can_recover(s,job) or job.page!=page or dest!=(job.offset+1)%8: return false
	job.load *= RECOVERY
	job.heat = panes(s,job)+1
	var saved: float = (8-job.heat)*TAU
	job.finish -= saved
	var line: Array = s.windows[town]
	if line.back()!=job:
		line.back().first -= saved
		line.back().finish -= saved
	s.North.govern(s)
	return true

static func limit(s) -> float:
	var stop := INF
	for town in s.windows:
		var job := active(s,town)
		if job: stop = minf(stop,job.finish)
	return stop

static func torque(s) -> float:
	var load := 0.
	for town in s.windows:
		load += active(s,town).get("load",0.)
	return load

static func pressure(layer: int, cost: int) -> float:
	return 2.5+.5*layer+2.*cost

static func ready(s,job: Dictionary) -> bool:
	return job and not job.balanced and not job.has("heat") and panes(s,job)>0

static func balance(s,town: int,page: int,opposite: int) -> bool:
	var job := active(s,town)
	if not ready(s,job) or job.page!=page or (job.offset+4)%8!=opposite: return false
	job.balanced = true
	job.load *= BALANCE
	s.North.govern(s)
	return true

# North.forecast is linear in the cutting load down to stall. Sample
# each available gear once for both routes and all eight ring stops.
static func curves(s) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var slot: int = s.couplings[4]
	if slot:
		out.append(s.North.forecast(s,slot,0.))
		var alternate := 3-slot
		if s.governor and s.north[alternate+2]==3:
			out.append(s.North.forecast(s,alternate,0.))
	return out

# Predict when the last assigned pane will seat. Each terminal can
# change load twice, once per ring. Other work keeps its current load.
static func forecast(s,town: int,heat: bool,drive: Array[Vector2]) -> Vector2:
	var job := active(s,town)
	if not ready(s,job) or (heat and not can_recover(s,job)) or not s.couplings[4]:
		return Vector2(0.,INF)
	var load: float = s.North.cam_load(s)
	var saved := (7-panes(s,job))*TAU if heat else 0.
	var events := {}
	for id in s.windows:
		var line: Array = s.windows[id]
		var first := finished(s,id)
		for j in range(first,line.size()):
			var stop: float = line[j].finish-(saved if id==town else 0.)
			var torque_now: float = line[j].load
			if id==town and j==first:
				var ratio := RECOVERY if heat else BALANCE
				load -= torque_now*(1.-ratio)
				torque_now *= ratio
			var after: float = line[j+1].load if j+1<line.size() else 0.
			events[stop] = events.get(stop,0.)+after-torque_now
	var stops := events.keys()
	stops.sort()
	var at: float = s.shafts[4]
	var seconds := 0.
	var initial := 0.
	for stop in stops:
		var rpm := 0.
		for gear in drive:
			if gear.x>load and gear.x>0.:
				rpm = maxf(rpm,gear.y*(1.-load/gear.x))
		if at==s.shafts[4]: initial = rpm
		if rpm<=0.: return Vector2(initial,INF)
		seconds += (stop-at)*60./(TAU*rpm)
		at = stop
		load += events[stop]
	return Vector2(initial,seconds)
