extends RefCounted
## Three simultaneous clocks. Count crossings in signed dial hours,
## excluding a bell at the starting position and including the endpoint.
const H = preload("res://hours.gd")
const SIZE := 24
const PRICE := 480000000
const PERM := [[0,1,2],[1,2,0],[2,0,1],[2,1,0],[0,2,1],[1,0,2]]
const NAMES := ["Dawn","Market","Vespers","Moonrise"]
const NOTES := [[0,4,7],[2,5,9],[-3,0,4],[-5,2,7]]

static func open(s) -> bool:
	return H.count(s)==H.SIZE

static func ready(s) -> bool:
	return s.fleet.has("chorus")

# The last signal can prepare the Weir's Dawn pair. Keep the live
# transmission in place until the player actually opens Grand Chime.
static func stage(s,k: int) -> bool:
	if H.count(s)!=H.SIZE-1 or H.progress(s)<.5 or k!=part(0,2): return false
	if s.fleet.hours.has("dawn"): return false
	s.fleet.hours.dawn = k
	return true

static func begin(s) -> bool:
	if not open(s) or ready(s): return false
	s.fleet.chorus = {"start":-1.,"log":[],"bells":[0,4,8],"reward":0}
	s.fleet.hours.pairs = [0,1,2]
	if s.fleet.hours.has("dawn"):
		swap(s,2,s.fleet.hours.dawn)
		s.fleet.hours.erase("dawn")
	return true

static func count(s) -> int:
	return s.fleet.chorus.log.size() if ready(s) else 0

static func active(s) -> bool:
	return ready(s) and s.fleet.chorus.start>=0.

static func reward(s) -> int:
	return s.fleet.chorus.reward if ready(s) else 0

static func measure(n: int) -> float:
	return [4.375,5.25,5.625,6.125,6.75,7.375][n%6]

static func part(n: int,i: int) -> int:
	return PERM[(1+n*5+n/6*2)%6][i]

static func accent(n: int,i: int) -> int:
	return posmod(2+n*5+i*(3+n/6)+n/3,12)

static func sweep(s,i: int,k: int) -> float:
	return 12.*H.feed(s,i)*H.gain(k)*measure(mini(count(s),SIZE-1))

static func strikes(hand: float,delta: float,bell: int) -> int:
	var a := (hand-bell)*signf(delta)/12.
	return floori(a+absf(delta)/12.+1e-8)-floori(a+1e-8)

static func target(s,i: int) -> int:
	var n := count(s)
	return strikes(s.fleet.hours.hand[i],sweep(s,i,part(n,i)),accent(n,i))

static func forecast(s,i: int,bell: int) -> int:
	return strikes(s.fleet.hours.hand[i],sweep(s,i,H.fitted(s,i)),bell)

static func load_for(s,a := -1,b := -1) -> float:
	var load := 0.
	for i in 3:
		load += (1.1+.15*i+.16*(count(s)/6))*absf(H.feed(s,i))*H.gain(H.fitted(s,a+b-i if i==a or i==b else i))
	return load

static func load_at(s) -> float:
	return load_for(s) if active(s) else 0.

static func swap(s,i: int,j: int) -> bool:
	if not ready(s) or active(s) or i==j or i not in range(3) or j not in range(3): return false
	var pairs: Array = s.fleet.hours.pairs
	var prev: int = pairs[i]
	pairs[i] = pairs[j]
	pairs[j] = prev
	return true

static func hang(s,i: int,j: int) -> bool:
	if not ready(s) or active(s) or i not in range(3) or j not in range(12): return false
	if s.fleet.chorus.bells[i]==j: return false
	s.fleet.chorus.bells[i] = j
	return true

# A gold strike frees the next socket on this dial. The live bell
# remains on its current pin through the last crossing of the score.
static func echoes(s) -> int:
	return s.fleet.chorus.get("echoes",0) if active(s) else 0

static func gold(s,i: int) -> bool:
	return count(s)<SIZE and s.fleet.chorus.bells[i]==accent(count(s),i)

static func sounded(s,i: int) -> int:
	var hand: float = s.fleet.hours.hand[i]
	return strikes(hand,tick(s,i)-hand,s.fleet.chorus.bells[i])

static func can_mark(s,i: int) -> bool:
	return active(s) and count(s)+1<SIZE and i in range(3) and gold(s,i) and sounded(s,i)>0 and not echoes(s)&(1<<i)

static func mark(s,i: int,j: int) -> bool:
	if not can_mark(s,i) or j!=accent(count(s)+1,i): return false
	s.fleet.chorus.echoes = echoes(s)|(1<<i)
	return true

static func unmark(s,i: int) -> bool:
	if i not in range(3) or not echoes(s)&(1<<i): return false
	s.fleet.chorus.echoes = echoes(s)&~(1<<i)
	return true

static func fits(s,i: int,k: int) -> bool:
	var delta := sweep(s,i,k)
	var wanted := target(s,i)
	for j in 12:
		if strikes(s.fleet.hours.hand[i],delta,j)==wanted: return true
	return false

static func exchange(s) -> Array:
	for i in 3:
		if not fits(s,i,H.fitted(s,i)):
			return [i,s.fleet.hours.pairs.find(part(count(s),i))]
	return []

static func lesson(s) -> Array:
	if not ready(s): return ["Open the Grand Chime","Bring the three clocks together"]
	var n := count(s)
	if n==SIZE: return ["Follow the Sunline   [T]","Or rehearse any rhythm for free"]
	if active(s):
		for i in 3:
			if can_mark(s,i): return ["Visit %s"%H.NAME[i],"Pull the bell to the next gold ring"]
		return ["Playing %s"%NAMES[n/6],"Each pass rings a bell"]
	if matched(s): return ["Pull the hub to the bell","480M brass   •   +15 trade, +5 per gold"]
	var pair := exchange(s)
	if pair: return ["Drag %s"%H.NAME[pair[0]],"Onto %s to change gears"%H.NAME[pair[1]]]
	for i in 3:
		if forecast(s,i,s.fleet.chorus.bells[i])!=target(s,i):
			return ["Visit %s"%H.NAME[i],"Drag the bell to a matching socket"]
	return []

static func matched(s) -> bool:
	if not ready(s): return false
	if count(s)==SIZE: return true
	for i in 3:
		if forecast(s,i,s.fleet.chorus.bells[i])!=target(s,i): return false
	return true

static func play(s) -> bool:
	if active(s) or s.Rail.active(s) or s.East.active(s) or s.Falls.active(s) or s.Canopy.active(s) or s.Score.active(s) or s.Duet.active(s) or s.Wire.active(s) or s.Post.active(s) or (s.Line.active(s) or s.Skybridge.busy(s)) or not matched(s) or s.Honey.pending(s) or s.Peal.active(s): return false
	if count(s)<SIZE:
		if s.brass<PRICE: return false
		s.brass -= PRICE
	s.fleet.chorus.start = s.Honey.travel(s)
	s.Honey.tune(s)
	return true

static func progress(s) -> float:
	if not active(s): return 0.
	return clampf((s.Honey.travel(s)-s.fleet.chorus.start)/(TAU*measure(mini(count(s),SIZE-1))),0.,1.)

static func tick(s,i: int) -> float:
	var base: float = s.fleet.hours.hand[i]
	if not active(s): return base
	return base+12.*H.feed(s,i)*H.gain(H.fitted(s,i))*(s.Honey.travel(s)-s.fleet.chorus.start)/TAU

static func limit(s) -> float:
	if not active(s): return INF
	var h: Dictionary = s.fleet.hive
	var stop: float = s.fleet.chorus.start+TAU*measure(mini(count(s),SIZE-1))
	return h.anchor+(stop-h.travel)/s.Honey.ratio(h.gear)

static func finish(s):
	if not active(s) or s.shafts[4]<limit(s)-1e-8: return
	var n := count(s)
	var w: Dictionary = s.fleet.chorus
	var bonus := 0
	for i in 3:
		if w.bells[i]==accent(n,i): bonus += 1
		s.fleet.hours.hand[i] = fposmod(s.fleet.hours.hand[i]+sweep(s,i,H.fitted(s,i)),12.)
	if n<SIZE:
		w.reward += 15+5*bonus
		w.log.append([s.fleet.hours.pairs.duplicate(),w.bells.duplicate(),bonus])
		for i in 3:
			if echoes(s)&(1<<i): w.bells[i] = accent(n+1,i)
	w.erase("echoes")
	w.start = -1.
	s.Honey.tune(s)
