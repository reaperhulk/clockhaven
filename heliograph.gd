extends RefCounted
## Plate format: source row, receiver row, mirror cells, stars, initial mask.
## Rows run north to south. A clear bit sends incident east light north.
const PLATES := [
	[3, 2, [12, 17], [16], 2],
	[2, 0, [3, 4, 14], [13], 5],
	[0, 1, [4, 5, 9, 17], [3], 0],
	[0, 3, [3, 15, 16, 21, 23], [8], 19],
	[0, 1, [0, 7, 11, 20, 22], [17], 10],
	[2, 1, [3, 9, 10, 17, 20, 24], [22], 55],
	[4, 2, [7, 9, 10, 15, 19, 22], [17], 1],
	[4, 0, [0, 1, 2, 4, 6, 9, 21], [16], 118],
	[3, 4, [3, 5, 10, 13, 15, 20, 23], [18, 12], 31],
	[4, 1, [1, 3, 7, 10, 17, 18, 21], [2, 6], 1],
	[2, 3, [4, 10, 12, 14, 15, 17, 19, 23], [16, 13], 224],
	[0, 3, [1, 6, 8, 11, 13, 15, 16, 24], [17, 12], 32],
	[0, 3, [1, 2, 4, 16, 17, 19, 22, 24], [3, 18], 142],
	[1, 3, [9, 11, 12, 13, 15, 16, 18, 22, 24], [17, 8], 298],
	[2, 1, [1, 3, 6, 10, 11, 12, 14, 15, 18], [8, 13], 65],
	[3, 2, [1, 3, 5, 8, 9, 14, 16, 17, 20], [11, 2], 64],
	[2, 1, [0, 1, 4, 9, 10, 12, 14, 15, 16], [11, 2, 6], 298],
	[0, 4, [1, 3, 7, 10, 11, 13, 14, 15, 19, 23], [17, 18, 6], 260],
	[3, 2, [2, 5, 9, 10, 15, 18, 19, 20, 23, 24], [11, 12, 8], 771],
	[0, 1, [0, 1, 4, 5, 7, 8, 9, 16, 17, 20], [6, 11, 3], 946],
	[3, 2, [2, 4, 10, 12, 16, 18, 19, 21, 23, 24], [22, 13, 3], 866],
	[3, 1, [2, 3, 4, 6, 7, 10, 15, 16, 18, 20, 21], [8, 17, 13], 941],
	[4, 2, [1, 2, 7, 8, 9, 10, 15, 18, 21, 23, 24], [6, 11, 16], 385],
	[2, 1, [2, 4, 5, 9, 10, 15, 19, 20, 21, 22, 24], [12, 17, 16], 1669],
]

const TOTAL := 24
const FOIL := 4000000

static func open(s) -> bool:
	return s.Prism.count(s)==s.Prism.TOTAL

static func init(s):
	if open(s) and not s.fleet.has("helio"):
		s.fleet.helio = {"printed":0,"jobs":[],"mask":PLATES[0][4],"quick":0}

static func count(s) -> int:
	return s.fleet.helio.printed if s.fleet.has("helio") else 0

static func active(s) -> bool:
	return s.fleet.has("helio") and not s.fleet.helio.jobs.is_empty()

static func draft(s) -> int:
	return count(s)+s.fleet.helio.jobs.size()

static func ratio(s) -> float:
	return s.Prism.ratio(s,2)*48./112.

static func trace(n: int,mask: int) -> Dictionary:
	var plate: Array = PLATES[n]
	var cursor := Vector2i(0,plate[0])
	var ray := Vector2i.RIGHT
	var lit := 0
	var path := PackedInt32Array()
	while cursor.x>=0 and cursor.x<5 and cursor.y>=0 and cursor.y<5:
		var cell := cursor.x+5*cursor.y
		path.append(cell)
		var j: int = plate[2].find(cell)
		if j>=0: ray = Vector2i(ray.y,ray.x)*(1 if mask&(1<<j) else -1)
		if cell in plate[3]: lit |= 1<<cell
		cursor += ray
		# The mirrors are reversible. A ray from the boundary cannot
		# enter a closed orbit, even if it crosses its own path.
		assert(path.size()<=100)
	var solved := cursor==Vector2i(5,plate[1])
	for target in plate[3]:
		if not lit&(1<<target): solved = false
	return {"path":path,"exit":cursor,"lit":lit,"solved":solved}

const ENTRY := 29
const EYE := 25

# Only offer the next actual reflection. Revisiting a mirror must respect
# the orientation chosen earlier in this stroke, even at a crossing.
static func stops(n: int,chain: Array,mask: int) -> Dictionary:
	var last: int = chain.back()
	var options := {}
	if last==EYE: return options
	var mirrors: Array = PLATES[n][2]
	var variants := [mask]
	if last!=ENTRY and chain.find(last)==chain.size()-1:
		variants.append(mask^(1<<mirrors.find(last)))
	for layout in variants:
		var ray := trace(n,layout)
		var seen := 0
		for id in ray.path:
			if id not in mirrors: continue
			seen += 1
			if seen==chain.size():
				options[id] = layout
				break
		if seen==chain.size()-1 and ray.exit==Vector2i(5,PLATES[n][1]):
			options[EYE] = layout
	return options

# Search only physically reachable continuations of a failed stroke.
# A crossing may visit the same mirror twice with one fixed orientation.
static func can_complete(n: int,chain: Array,layout: int) -> bool:
	if chain.back()==EYE: return trace(n,layout).solved
	var options := stops(n,chain,layout)
	for id in options:
		if can_complete(n,chain+[id],options[id]): return true
	return false

static func recovery(n: int,chain: Array,layouts: Array) -> int:
	for i in range(chain.size()-2,0,-1):
		var prefix := chain.slice(0,i+1)
		var options := stops(n,prefix,layouts[i])
		for id in options:
			if id!=chain[i+1] and can_complete(n,prefix+[id],options[id]): return i
	return -1

static func align(s,n: int,start: int,layout: int) -> bool:
	if not open(s) or n>=TOTAL or draft(s)!=n or reserved(s): return false
	if s.fleet.helio.mask!=start or not trace(n,layout).solved: return false
	s.fleet.helio.mask = layout
	return true

static func hint(n: int,mask: int) -> int:
	# Search at most 2048 layouts, only on request. Suggest a mirror
	# on the current ray in a solution requiring the fewest flips.
	var best := 100
	var help := -1
	var mirrors: Array = PLATES[n][2]
	var path: PackedInt32Array = trace(n,mask).path
	for j in 1<<mirrors.size():
		var diff := mask^j
		var cost := 0
		while diff:
			cost += 1
			diff &= diff-1
		if cost>=best or not trace(n,j).solved: continue
		best = cost
		for i in path:
			var k := mirrors.find(i)
			if k>=0 and (mask^j)&(1<<k):
				help = i
				break
	return help if best>0 else -1

static func turn(s,i: int) -> bool:
	if not open(s) or draft(s)>=TOTAL or reserved(s): return false
	var k: int = PLATES[draft(s)][2].find(i)
	if k<0: return false
	s.fleet.helio.mask ^= 1<<k
	return true

const HEAT_LOAD := .60

static func reserved(s) -> bool:
	return active(s) and s.fleet.helio.has("reserve")

static func heated(s) -> bool:
	return active(s) and (s.fleet.helio.get("heated",false) or (reserved(s) and count(s)>=8))

# The draft remains on the board until the next handoff. This protects
# its solved mirror mask, limits the buffer and allows a full refund.
static func reserve(s,foil: bool) -> bool:
	if not active(s) or not open(s) or reserved(s) or draft(s)>=TOTAL: return false
	var f: Dictionary = s.fleet.helio
	if f.jobs.size()!=2 or (foil and s.brass<FOIL) or not trace(draft(s),f.mask).solved: return false
	if foil: s.brass -= FOIL
	f.reserve = foil
	if heated(s): s.Honey.tune(s)
	return true

static func cancel(s) -> bool:
	if not reserved(s): return false
	var hot := heated(s)
	if s.fleet.helio.reserve: s.brass += FOIL
	s.fleet.helio.erase("reserve")
	s.fleet.helio.erase("heated")
	if hot: s.Honey.tune(s)
	return true

static func feed(s,foil: bool) -> bool:
	if active(s) and s.fleet.helio.jobs.size()==2: return reserve(s,foil)
	return submit(s,foil)

# Commit the mirror layout and feed as one operation. A missed
# reservation or unaffordable foil must leave the original draft intact.
static func expose(s,n: int,start: int,layout: int,foil: bool) -> bool:
	if not align(s,n,start,layout): return false
	if feed(s,foil): return true
	s.fleet.helio.mask = start
	return false

static func advice(s) -> Array:
	if not s.fleet.has("helio"): return ["Drag gold light through the mirrors","Light every star and reach the teal eye"]
	if can_focus(s): return ["Drag gold light to teal","Soften the plate to reduce load"]
	if auto_next(s): return ["Next plate saves 20% of its turns","Drag heat to Now at 40% to override"]
	if can_split(s): return ["Drag the eighth lamp to Now or Next","Save turns on one of the two plates"]
	if reserved(s): return ["Next plate reserved","Tap Cancel to release the draft"]
	var n := draft(s)
	if n==TOTAL:
		return ["Print the last plates","The dial opens the Rimeworks"]
	if trace(n,s.fleet.helio.mask).solved:
		if s.fleet.helio.jobs.size()==2:
			var benefit := "It feeds when the press frees a slot"
			if count(s)>=4: benefit = "Focus heat at 40% to reduce load"
			if count(s)>=8: benefit = "Auto heat cuts pressure by 40%"
			if count(s)>=PREHEAT_AT: benefit = "Unused heat preheats the waiting sheet"
			return ["Drag the eye to reserve a plate",benefit]
		return ["Drag the eye to copper or foil","Compare times before spending brass"]
	return ["Drag gold light through the mirrors","Light every star and reach the teal eye"]

static func can_focus(s) -> bool:
	# Lamp four is fully raised after the fourth print. Automatic heat
	# takes over on reservations after the eighth.
	return active(s) and (draft(s)==TOTAL or (reserved(s) and count(s)>=4)) and not heated(s) and progress(s)>=.4

static func focus(s,plate: int) -> bool:
	if count(s)!=plate or not can_focus(s): return false
	s.fleet.helio.heated = true
	s.Honey.tune(s)
	return true

# The eighth lamp redirects spare heat once per exposure. Both sheets
# are already on the press, independent of the refundable reservation.
const NOW := 1
const NEXT := 2
const FINISH_CUT := .45
const PREHEAT_CUT := .20

const PREHEAT_AT := 12

# The twelfth fin captures unused heat at handoff. Until then a
# reservation can be refunded, or the eighth lamp can override it.
static func auto_next(s) -> bool:
	return count(s)>=PREHEAT_AT and reserved(s) and not s.fleet.helio.has("split")

static func can_split(s) -> bool:
	return reserved(s) and count(s)>=8 and not s.fleet.helio.has("split") and progress(s)>=.4

static func savings(s,choice: int) -> float:
	if choice==NEXT: return cycles(count(s)+1,s.fleet.helio.jobs[1])*PREHEAT_CUT
	return (s.fleet.hive.stop-s.Honey.travel(s))*ratio(s)/TAU*FINISH_CUT

static func split(s,plate: int,choice: int) -> bool:
	if plate!=count(s) or choice not in [NOW,NEXT] or not can_split(s): return false
	s.fleet.helio.split = choice
	if choice==NOW:
		# Compress the pitch around the current shaft position. Neither
		# the gears nor the visible fraction of the print jump.
		var at: float = s.Honey.travel(s)
		var h: Dictionary = s.fleet.hive
		h.start = at+(h.start-at)*(1.-FINISH_CUT)
		h.stop = at+(h.stop-at)*(1.-FINISH_CUT)
	return true

static func pressure(s) -> float:
	return (45. if s.fleet.helio.jobs.front() else 26.)*(HEAT_LOAD if heated(s) else 1.)

static func load_at(s) -> float:
	return ratio(s)*pressure(s)

static func cycles(n: int,foil: bool) -> float:
	return (1.35+.16*(n/8))*(.55 if foil else 1.)

static func plan(s,preheated := false):
	var h: Dictionary = s.fleet.hive
	h.travel = s.Honey.travel(s)
	h.anchor = s.shafts[4]
	h.start = h.travel
	var turns := cycles(count(s),s.fleet.helio.jobs.front())
	h.stop = h.start+TAU*turns*(1.-PREHEAT_CUT if preheated else 1.)/ratio(s)
	s.Honey.tune(s)

static func submit(s,foil: bool) -> bool:
	if not open(s) or s.Honey.pending(s) or draft(s)>=TOTAL: return false
	var f: Dictionary = s.fleet.helio
	if f.jobs.size()>=2 or (foil and s.brass<FOIL): return false
	if not trace(draft(s),f.mask).solved: return false
	if foil: s.brass -= FOIL
	f.jobs.append(foil)
	f.mask = PLATES[draft(s)][4] if draft(s)<TOTAL else 0
	if f.jobs.size()==1: plan(s)
	return true

static func progress(s) -> float:
	if not active(s): return 0.
	var h: Dictionary = s.fleet.hive
	return clampf(inverse_lerp(h.start,h.stop,s.Honey.travel(s)),0.,1.)

static func finish(s):
	var f: Dictionary = s.fleet.helio
	var preheated: bool = f.get("split")==NEXT or auto_next(s)
	f.erase("heated")
	if f.jobs.pop_front(): f.quick += 1
	f.printed += 1
	if f.has("reserve"):
		f.jobs.append(f.reserve)
		f.erase("reserve")
		f.mask = PLATES[draft(s)][4] if draft(s)<TOTAL else 0
	f.erase("split")
	if f.jobs: plan(s,preheated)
	else: s.Honey.tune(s)
