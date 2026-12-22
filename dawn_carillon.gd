extends RefCounted
## Tune a pin wheel above each beacon. The clutch takes exactly one
## revolution from the local spindle, regardless of upstream shifts.
const Echo = preload("res://echo_rings.gd")
const SIZE := 33
const COST := 9000000000
const NOTES := 6
const MOTIFS := [
	[0,1,2,1,3,2,1,0], [1,0,1,2,3,2,0,1], [0,2,1,3,1,2,3,2],
	[2,1,0,2,3,1,2,0], [1,3,2,0,2,1,3,2], [3,2,1,0,1,2,0,3],
]

static func count(s) -> int:
	return s.fleet.beacons.get("songs",[]).size() if s.fleet.has("beacons") else 0

static func title(s) -> String:
	if s.Beacons.High.Stars.Aurora.Day.inside(s):
		var day: Dictionary = s.fleet.beacons.aurora.day
		if day.has("jubilee"): return "Jubilee"
		if not day.has("noon"): return "Daybreak"
		return "Double Watch" if s.Beacons.High.Stars.Aurora.Day.Noon.paired(day.noon) else "High Noon"
	if s.Beacons.High.Stars.Aurora.inside(s): return "Aurora"
	if s.Beacons.High.Stars.inside(s): return "Starfall"
	if s.Beacons.High.inside(s): return "High Line"
	return "Echo Rings" if Echo.enabled(s) else "Dawn Carillon"

static func progress(s) -> String:
	if s.Beacons.High.Stars.Aurora.Day.inside(s):
		var day: Dictionary = s.fleet.beacons.aurora.day
		if day.has("jubilee"): return "%d / 23 movements"%(day.jubilee.beat+1)
		if day.has("noon"):
			var trial = s.Beacons.High.Stars.Aurora.Day.Noon
			return "%d / 24 medals"%trial.total(day,trial.paired(day.noon))
		return "%d / 23 meetings"%s.Beacons.High.Stars.Aurora.Day.count(s)
	if s.Beacons.High.Stars.Aurora.inside(s): return "%d / 25 clocks"%(s.Beacons.High.Stars.Aurora.count(s)+1)
	if s.Beacons.High.Stars.inside(s): return "%d / 25 maps"%s.Beacons.High.Stars.count(s)
	if s.Beacons.High.inside(s): return "%d / 25 spans"%s.Beacons.High.count(s)
	return "%d / 33 echoes"%Echo.count(s) if Echo.enabled(s) else "%d / 33 wheels"%count(s)

static func active(s) -> bool:
	return s.fleet.has("beacons") and s.fleet.beacons.has("concert")

static func slots(i: int) -> int:
	return 4 if i<4 else (6 if i<14 else 8)

static func score(i: int) -> Array:
	var motif: Array = MOTIFS[i%MOTIFS.size()]
	var out := []
	for k in slots(i):
		var note: int = motif[(k+i/MOTIFS.size())%8]
		out.append(3-note if i%2 else note)
	return out

static func open(s) -> bool:
	return s.Beacons.Signals.count(s)==s.Beacons.Signals.SIZE

static func edit(s,i: int) -> bool:
	if not open(s) or i<0 or i>=SIZE or i>count(s) or s.Post.busy(s): return false
	var b: Dictionary = s.fleet.beacons
	if not b.has("songs"): b.songs = []
	if not b.has("sheets"): b.sheets = {}
	if not b.sheets.has(i):
		var pins := []
		pins.resize(slots(i))
		pins.fill(-1)
		b.sheets[i] = pins
	b.echo_mode = false
	b.dial = i
	return true

static func put(s,i: int,k: int,note: int) -> bool:
	if Echo.enabled(s) or not open(s) or s.Post.busy(s) or note< -1 or note>=NOTES: return false
	var b: Dictionary = s.fleet.beacons
	if b.get("dial",-1)!=i or i<0 or k<0 or k>=slots(i): return false
	b.sheets[i][k] = note
	return true

static func matches(pins: Array,pattern: Array,k: int) -> bool:
	return k>0 and pins[k]>=0 and pins[k-1]>=0 and pins[k]-pins[k-1]==pattern[k]-pattern[k-1]

# The requested note fixes the key of a complete phrase. The last
# streets put the clue in the middle so either half can be solved first.
static func anchor(i: int) -> int:
	if i<4: return -1
	return slots(i)-1 if i<14 else 1+(i*5)%6

static func request(i: int) -> int:
	return score(i)[anchor(i)]+(i+i/3)%3

static func in_key(i: int,pins: Array) -> bool:
	if anchor(i)<0 or pins[anchor(i)]!=request(i) or pins.has(-1): return false
	var pattern := score(i)
	for k in range(1,pins.size()):
		if not matches(pins,pattern,k): return false
	return true

static func value(i: int,pins: Array) -> int:
	var pattern := score(i)
	var total := 0
	for k in pins.size():
		if pins[k]>=0: total += 20+3*pins[k]
		if matches(pins,pattern,k): total += 35
	return total+(120 if in_key(i,pins) else 0)

static func load_for(s,i: int,pins: Array) -> float:
	var torque := 2.
	for pitch in pins:
		if pitch>=0: torque += .25+.18*pitch
	return torque*s.Beacons.ratio(s,i)

static func play(s,i: int) -> bool:
	if s.Beacons.High.inside(s) or not open(s) or i<0 or i>count(s) or i>=SIZE or s.Post.busy(s): return false
	var b: Dictionary = s.fleet.beacons
	if b.get("dial",-1)!=i or b.sheets[i].has(-1): return false
	var echo := Echo.enabled(s)
	var load := load_for(s,i,b.sheets[i])
	if echo:
		if i>Echo.count(s) or b.pairs[i].has(-1): return false
		load += Echo.load_extra(s,i,Echo.notes(i,b.sheets[i],b.pairs[i]))
	if i==(Echo.count(s) if echo else count(s)):
		var cost := Echo.COST if echo else COST
		if s.brass<cost: return false
		s.brass -= cost
	b.concert = {"id":i,"start":s.Honey.travel(s),"load":load,"echo":echo}
	s.Honey.tune(s)
	return true

static func angle(s) -> float:
	if not active(s): return 0.
	var d: Dictionary = s.fleet.beacons.concert
	return clampf((s.Honey.travel(s)-d.start)*s.Beacons.ratio(s,d.id),0.,TAU)

static func limit(s) -> float:
	var h: Dictionary = s.fleet.hive
	var d: Dictionary = s.fleet.beacons.concert
	var stop: float = d.start+TAU/s.Beacons.ratio(s,d.id)
	return h.anchor+(stop-h.travel)/s.Honey.ratio(h.gear)

static func finish(s):
	if s.shafts[4]<limit(s)-1e-8: return
	var b: Dictionary = s.fleet.beacons
	var i: int = b.concert.id
	var earned := value(i,b.sheets[i])
	var records: Array = b.songs
	if b.concert.get("echo",false):
		records = b.echo_scores
		earned = Echo.value(i,b.sheets[i],Echo.notes(i,b.sheets[i],b.pairs[i]))
	if i==records.size(): records.append(0)
	var previous: int = records[i]
	records[i] = maxi(previous,earned)
	b.trade += records[i]-previous
	b.erase("concert")
	s.Honey.tune(s)
