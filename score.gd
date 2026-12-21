extends RefCounted
## The garden routes determine the music. Each cylinder has eight beats
## and up to three independently indexed bands of pins.
const SIZE := 112
const PRICE := 875000000
const WATER := 10.5
static var sheets := {}

static func open(s) -> bool:
	return s.Canopy.count(s)==s.Canopy.SIZE

static func count(s) -> int:
	return s.fleet.score.log.size() if s.fleet.has("score") else 0

static func active(s) -> bool:
	return s.fleet.has("score") and s.fleet.score.start>=0.

static func index(s) -> int:
	return count(s)+int(active(s))

static func editable(s) -> bool:
	return open(s) and index(s)<SIZE and (not active(s) or not s.fleet.score.queue)

static func init(s):
	if not s.fleet.has("score"):
		s.fleet.score = {"log":[],"live":[],"queue":[],"start":-1.,"draft":[0,0,0],"reward":0}

static func draft(s) -> Array:
	return s.fleet.score.draft if s.fleet.has("score") else [0,0,0]

static func site(s,i: int) -> int:
	return s.fleet.canopy.log[mini(i,SIZE-1)].back()

static func notes(p: Dictionary,offsets: Array) -> Array:
	var beats := [0,0,0,0,0,0,0,0]
	for k in p.bands.size():
		for pin in p.bands[k]: beats[(pin+offsets[k])%8] += 1
	return beats

static func sheet(s,i: int) -> Dictionary:
	var path: Array = s.fleet.canopy.log[i]
	var seed_value := i+1
	for n in path: seed_value = seed_value*31+n+1
	if sheets.has(seed_value): return sheets[seed_value]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var bands := 1 if i<3 else 2 if i<28 else 3
	var p := {"bands":[]}
	var offsets := [0,0,0]
	while true:
		p.bands = []
		for k in bands:
			var pins := [rng.randi_range(0,7)]
			var length := 1+int(i>=7)+int(i>=56 and k==0)+int(i>=84 and k==2)
			while pins.size()<length:
				var pin := rng.randi_range(0,7)
				if pin not in pins: pins.append(pin)
			p.bands.append(pins)
			offsets[k] = rng.randi_range(1,7)
		p.goal = notes(p,offsets)
		if p.goal!=notes(p,[0,0,0]): break
	sheets[seed_value] = p
	return p

# Prefer a solution that preserves as much of the player's work as possible.
static func solve(p: Dictionary,initial: Array) -> Array:
	var best := []
	var cost := 4
	for code in (1<<(3*p.bands.size())):
		var offsets := [code%8,(code/8)%8,code/64]
		var changes := 0
		for k in 3: changes += int(offsets[k]!=initial[k])
		if changes<cost and notes(p,offsets)==p.goal:
			cost = changes
			best = offsets
	return best

static func shift(s,k: int,delta: int) -> bool:
	if not editable(s) or k<0 or k>=sheet(s,index(s)).bands.size(): return false
	init(s)
	var row := draft(s)
	row[k] = posmod(row[k]+delta,8)
	return true

# The trained drive couples a 32-tooth pump gear to a 16-tooth
# cylinder pinion. The shorter period also doubles reflected torque.
static func quick(s) -> bool:
	return active(s) and s.fleet.score.get("quick",false)

static func turns(s,i: int) -> float:
	var fast := i==count(s) and quick(s)
	return WATER/s.Canopy.flow(s,site(s,i))*(.5 if fast else 1.)

static func load_at(s) -> float:
	if not active(s): return 0.
	return demand(s,count(s))

static func demand(s,i: int) -> float:
	var n := site(s,i)
	var pump: Array = s.fleet.falls.log[5*n+4]
	return s.Falls.load_for(s,pump,n)+1.4*s.Rime.ratio(s)/turns(s,i)

# A queued cylinder replaces the current load at changeover.
static func seconds_per_turn(s,i: int) -> float:
	var rpm: float = s.Rain.forecast(s,demand(s,i)-load_at(s)).z*s.Rime.ratio(s)/turns(s,i)
	return 60./rpm if rpm>0. else INF

static func reward(s) -> int:
	return s.fleet.score.reward if s.fleet.has("score") else 0

static func start(s,job: Array):
	var w: Dictionary = s.fleet.score
	w.live = job
	w.start = s.Honey.travel(s)
	w.queue = []

static func send(s,repeats: int) -> bool:
	return _submit(s,repeats,false)

static func _submit(s,repeats: int,trained: bool) -> bool:
	if not editable(s) or repeats not in [1,2] or s.brass<PRICE: return false
	if s.Honey.pending(s) or s.Peal.active(s) or s.Chorus.active(s): return false
	var p := sheet(s,index(s))
	if notes(p,draft(s))!=p.goal: return false
	var w: Dictionary = s.fleet.score
	var job: Array = w.draft+[repeats]
	w.draft = [0,0,0]
	s.brass -= PRICE
	if active(s): w.queue = job
	else:
		start(s,job)
		if trained: w.quick = true
		s.Honey.tune(s)
	return true

# The conductor learns from completed harmonies, including older saves.
# Book a lead and three followers. Each has its own cylinder, cost,
# hydraulic load, echo window and angular stop.
const TRAINING := 3
const SET_SIZE := 4

static func training(s) -> int:
	if not s.fleet.has("score"): return 0
	var total := 0
	for chart in s.fleet.score.log:
		if chart.size()==5: total += 1
		if total==TRAINING: break
	return total

static func can_arrange(s) -> bool:
	return editable(s) and training(s)==TRAINING and index(s)%28<=28-SET_SIZE

static func booked(s) -> int:
	if not active(s) or not s.fleet.score.has("book"): return 0
	return 1+s.fleet.score.book.size()

static func arrange(s) -> bool:
	if not can_arrange(s) or s.brass<SET_SIZE*PRICE: return false
	var lead := index(s)
	if not _submit(s,1,true): return false
	var w: Dictionary = s.fleet.score
	w.book = []
	for i in range(lead+1,lead+SET_SIZE):
		var chart := solve(sheet(s,i),[0,0,0])+[1]
		if w.queue: w.book.append(chart)
		else: w.queue = chart
	s.brass -= (SET_SIZE-1)*PRICE
	return true

static func dismiss(s) -> bool:
	var unpaid := booked(s)
	if not unpaid: return false
	s.brass += unpaid*PRICE
	s.fleet.score.erase("book")
	s.fleet.score.queue = []
	return true

static func revolutions(s) -> float:
	if not active(s): return 0.
	return maxf(0.,(s.Honey.travel(s)-s.fleet.score.start)*s.Rime.ratio(s)/(TAU*turns(s,count(s))))

# A trained cylinder can engage one bass reed. Store the absolute
# pin contact in this performance so shifting and stopping preserve it.
const ACCENT := 6

static func next_pin(s,row: int) -> int:
	if not quick(s): return -1
	var p := sheet(s,count(s))
	if row not in range(p.bands.size()): return -1
	var w: Dictionary = s.fleet.score
	var first := floori(revolutions(s)*8.-.5)+1
	for beat in range(first,8*w.live[3]):
		if posmod(beat-w.live[row],8) in p.bands[row]: return beat
	return -1

static func struck(s) -> bool:
	if not quick(s) or not s.fleet.score.has("reed"): return false
	return revolutions(s)*8.>=s.fleet.score.reed[1]+.5

static func accent(s,i: int,row: int) -> bool:
	if i!=count(s) or not quick(s) or struck(s): return false
	var w: Dictionary = s.fleet.score
	if w.has("reed") and w.reed[0]==row:
		w.erase("reed")
		return true
	var beat := next_pin(s,row)
	if beat<0: return false
	w.reed = [row,beat]
	return true

# The extra pin is cut during the first turn and sounds on the return.
static func can_echo(s) -> bool:
	return active(s) and s.fleet.score.live.size()==4 and revolutions(s)<1.

static func echo(s,beat: int) -> bool:
	if not can_echo(s) or beat<0 or beat>=8: return false
	var goals: Array = sheet(s,count(s)).goal
	if goals[beat]!=goals.min(): return false
	# A live harmony can extend a single play. Preserve phase and the
	# reserved next cylinder. The bonus is paid only on completion.
	s.fleet.score.live[3] = 2
	s.fleet.score.live.append(beat)
	return true

static func limit(s) -> float:
	if not active(s): return INF
	var w: Dictionary = s.fleet.score
	var h: Dictionary = s.fleet.hive
	return h.anchor+(w.start+TAU*turns(s,count(s))*w.live[3]/s.Rime.ratio(s)-h.travel)/s.Honey.ratio(h.gear)

static func finish(s):
	if not active(s) or s.shafts[4]<limit(s)-1e-8: return
	var w: Dictionary = s.fleet.score
	w.reward += 9 if w.live[3]==1 else 24
	if w.live.size()==5: w.reward += 4
	if w.erase("reed"): w.reward += ACCENT
	w.log.append(w.live)
	w.live = []
	w.start = -1.
	w.erase("quick")
	if w.queue:
		start(s,w.queue)
		if w.has("book"):
			w.quick = true
			if w.book: w.queue = w.book.pop_front()
			else: w.erase("book")
	s.Honey.tune(s)
