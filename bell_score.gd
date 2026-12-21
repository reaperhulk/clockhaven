extends RefCounted
## Installed collars survive every edit. A sheet contains only phrases
## that actually returned to the depot. Keep its high score separately.

static func editing(s) -> bool:
	return s.fleet.has("post") and s.fleet.post.has("encore")

static func sheet(s,m: int) -> Array:
	return s.fleet.post.get("sheets",{}).get(m,[])

static func best(s,m: int) -> int:
	return s.fleet.post.get("records",{}).get(m,0)

# Old saves can retain more harmony than their surviving records show.
# Only links beyond that floor earn trade on the next completed score.
static func gain(s,m: int,trips: int) -> int:
	if best(s,m) and trips>=best(s,m): return 0
	var links := 26-trips
	for other in 3:
		if other!=m and best(s,other): links += 26-best(s,other)
	return 8*maxi(0,links-s.fleet.post.get("harmony",0))

static func played(lines: Array) -> int:
	var total := 0
	for line in lines: total += line.size()
	return total

static func find(lines: Array,n: int) -> int:
	for i in lines.size():
		if n in lines[i]: return i
	return -1

static func begin(s,m: int) -> bool:
	if m not in range(3) or s.Post.Music.count(s)!=78 or s.Post.busy(s): return false
	var w: Dictionary = s.fleet.post
	w.encore = m
	refresh(s)
	return true

# A line moved to a new winch can still be played with a new starting
# beat. Only reopen lines whose notes no longer line up on this tree.
static func refresh(s):
	if not editing(s) or s.Post.active(s): return
	var lines := sheet(s,s.fleet.post.encore)
	for i in range(lines.size()-1,-1,-1):
		var prefix := []
		var beat := -1
		for n in lines[i]:
			prefix.append(n)
			var start: int = s.Post.Music.setting(s,prefix)
			if start<0 or (beat>=0 and start!=beat):
				lines.remove_at(i)
				break
			beat = start

static func can_restore(s) -> bool:
	if not editing(s) or s.Post.active(s): return false
	var w: Dictionary = s.fleet.post
	return w.get("masters",{}).has(w.encore) and w.masters[w.encore]!=sheet(s,w.encore)

static func restore(s) -> bool:
	if not can_restore(s): return false
	var w: Dictionary = s.fleet.post
	w.sheets[w.encore] = w.masters[w.encore].duplicate(true)
	refresh(s)
	return true

static func leave(s) -> bool:
	if not editing(s) or s.Post.active(s): return false
	s.fleet.post.erase("encore")
	return true

static func lift(s,index: int) -> bool:
	if not editing(s) or s.Post.active(s): return false
	var lines := sheet(s,s.fleet.post.encore)
	if index not in range(lines.size()): return false
	lines.remove_at(index)
	return true

static func finish(w: Dictionary):
	var m: int = w.music
	if not w.has("encore"): w.phrases += 1
	w.erase("music")
	# An older save made during a trip knows only the remaining stops.
	if not w.has("performance"): return
	if not w.has("sheets"):
		w.sheets = {}
		w.records = {}
	if not w.sheets.has(m): w.sheets[m] = []
	var lines: Array = w.sheets[m]
	lines.append(w.performance)
	w.erase("performance")
	if played(lines)!=26: return
	if lines.size()<w.records.get(m,27):
		w.records[m] = lines.size()
		if not w.has("masters"): w.masters = {}
		w.masters[m] = lines.duplicate(true)
	if not w.has("encore"): return
	var links := 0
	for trips in w.records.values(): links += 26-trips
	# Pre-Encore saves have an aggregate bonus with no breakdown by
	# movement. Never count the same link twice or lower that floor.
	w.harmony = maxi(w.harmony,links)
