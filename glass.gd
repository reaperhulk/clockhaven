extends RefCounted
## Each score is an eight-colour instruction tape. A pane seats only
## when the hand reaches its socket after the required firing turns.
const R = preload("res://rounds.gd")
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

static func panes(s, job: Dictionary) -> int:
	return clampi(floori((s.shafts[4]+1e-8-job.first)/job.pitch),0,8)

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
	return job and not job.balanced and panes(s,job)>0

static func balance(s,town: int,page: int,opposite: int) -> bool:
	var job := active(s,town)
	if not ready(s,job) or job.page!=page or (job.offset+4)%8!=opposite: return false
	job.balanced = true
	job.load *= .45
	s.North.govern(s)
	return true
