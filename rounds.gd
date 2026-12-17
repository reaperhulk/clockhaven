extends RefCounted
## A fixed pin trips when the return sheave's moving index crosses it.
## Each row defines a solvable set of four combs, not a required answer.
const Relay = preload("res://relay.gd")
const TOWNS := [3,4,7,8]
const TITLES := ["First light","The quay","Copper steps","Lanterns","Crosswind","High tide","Night watch","Daybreak"]
const PARTS := ["01230123","01021233","00123123","01213203","01032023","01201203","00122133","01021323"]
const BEAT := TAU/8
const LOAD := 6.
const GAIN := .05

static func available(s) -> bool:
	return s.relays.size()==4 and Relay.built(s)==12

static func running(s) -> bool:
	return s.round_stop>0.

static func page_index(s) -> int:
	return s.encore if s.encore>=0 else mini(s.movements,PARTS.size()-1)

static func cycles(s) -> int:
	return 3+page_index(s)/2

# Cache the four normalized eight-bit pin layouts per movement. The map
# and clock query them every frame and the placement solver tries rotations.
static var layouts := build_layouts()

static func build_layouts() -> Array:
	var pages := []
	for part in PARTS:
		var masks := []
		for row in 4:
			var first: int = part.find(str(row))
			var bits := 0
			for j in 8:
				if part[j]==str(row): bits |= 1<<posmod(j-first,8)
			masks.append(bits)
		pages.append(masks)
	return pages

static func pattern(page: int, row: int, start: int) -> int:
	if start<0: return 0
	var bits: int = layouts[page][row]
	return ((bits<<start)|(bits>>(8-start)))&255

static func mask(s, row: int) -> int:
	return pattern(page_index(s),row,s.combs[row])

# A legal placement leaves a completion for all remaining combs. Reject
# dead ends before committing so the player never needs to reset a page.
static func fits(page: int, rows: int, used: int) -> bool:
	if not rows: return used==255
	for row in 4:
		if not (rows&(1<<row)): continue
		for offset in 8:
			var bits := pattern(page,row,offset)
			if not (bits&used) and fits(page,rows^(1<<row),used|bits): return true
		return false
	return false

static func options(s, row: int) -> int:
	if running(s) or s.movements>=PARTS.size() or row not in range(4): return 0
	var used := 0
	var empty := 0
	for j in 4:
		if j==row: continue
		if s.combs[j]<0: empty |= 1<<j
		else: used |= mask(s,j)
	var result := 0
	for k in 8:
		var bits := pattern(s.movements,row,k)
		if not (bits&used) and fits(s.movements,empty,used|bits): result |= 1<<k
	return result

static func seat(s, row: int, hole: int) -> bool:
	if not available(s) or hole not in range(8) or not (options(s,row)&(1<<hole)): return false
	s.combs[row] = hole
	if not s.combs.has(-1):
		# Begin on the next downbeat, so even a late installation gets
		# complete bars. Assembly and offline progress use shaft travel.
		s.round_stop = (floorf(s.shafts[4]/TAU)+1+cycles(s))*TAU
		s.North.govern(s)
	return true

static func finish(s):
	if not running(s) or s.round_stop-s.shafts[4]>1e-8: return
	s.round_stop = 0.
	if s.encore>=0:
		s.combs = s.arrangements.back().duplicate()
		s.encore = -1
		return
	s.arrangements.append(s.combs.duplicate())
	s.movements += 1
	if s.movements<PARTS.size(): s.combs.fill(-1)

static func replay(s, page: int) -> bool:
	if running(s) or page not in range(8) or s.arrangements.size()!=8: return false
	s.encore = page
	s.combs = s.arrangements[page].duplicate()
	s.round_stop = (floorf(s.shafts[4]/TAU)+1+cycles(s))*TAU
	s.North.govern(s)
	return true
