extends RefCounted
## A pair code is twice its tray index plus one when turned end for end.
const COST := 12000000000

static func count(s) -> int:
	return s.fleet.beacons.get("echo_scores",[]).size() if s.fleet.has("beacons") else 0

static func enabled(s) -> bool:
	return s.fleet.has("beacons") and s.fleet.beacons.get("echo_mode",false)

static func prepare(s,i: int) -> bool:
	var d = s.Beacons.Chimes
	if d.count(s)!=d.SIZE or i<0 or i>=d.SIZE or i>count(s) or s.Post.busy(s): return false
	var b: Dictionary = s.fleet.beacons
	if b.sheets[i].has(-1): return false
	if not b.has("echo_scores"):
		b.echo_scores = []
		b.pairs = {}
	if not b.pairs.has(i):
		var row := []
		row.resize(d.slots(i)/2)
		row.fill(-1)
		b.pairs[i] = row
	b.echo_mode = true
	b.dial = i
	return true

static func start(i: int) -> int:
	return 0 if i<4 else 1+i%3

static func source(i: int,k: int,n: int) -> int:
	return posmod(start(i)+(-k if i>=14 else k),n)

static func pair(i: int,outer: Array,code: int) -> Array:
	if code<0: return [-1,-1]
	var slot := posmod(code/2*(1 if i%2 else -1)+1+i/3,outer.size()/2)
	var a := outer[source(i,slot*2,outer.size())] as int
	var b := outer[source(i,slot*2+1,outer.size())] as int
	var flip := (slot+i)%2 if i>=2 else 0
	return [a,b] if code%2==flip else [b,a]

static func notes(i: int,outer: Array,row: Array) -> Array:
	var pins := []
	for code in row: pins.append_array(pair(i,outer,code))
	return pins

# The drag preview works on a copy. Commit the same move on release so
# even a reversed pair keeps its orientation when exchanging places.
static func arrange(row: Array,slot: int,id: int) -> bool:
	if slot<0 or slot>=row.size() or id< -1 or id>=row.size(): return false
	if id<0:
		if row[slot]<0: return false
		row[slot] = row[slot]^1
	else:
		var code := id*2
		for j in row.size():
			if row[j]>=0 and row[j]/2==id:
				code = row[j]
				row[j] = row[slot]
				break
		row[slot] = code
	return true

static func fit(s,i: int,slot: int,id: int) -> bool:
	if not enabled(s) or s.Post.busy(s) or s.fleet.beacons.dial!=i: return false
	return arrange(s.fleet.beacons.pairs[i],slot,id)

static func matched(i: int,outer: Array,pins: Array) -> int:
	var n := 0
	for k in pins.size():
		if pins[k]==outer[source(i,k,pins.size())]: n += 1
	return n

static func value(i: int,outer: Array,pins: Array) -> int:
	var n := matched(i,outer,pins)
	return 65*n+(160 if n==pins.size() else 0)

static func load_extra(s,i: int,pins: Array) -> float:
	var torque := 1.
	for pitch in pins:
		if pitch>=0: torque += .16+.08*pitch
	return torque*s.Beacons.ratio(s,i)
