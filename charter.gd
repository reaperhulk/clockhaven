extends RefCounted

# The aqueducts join opposite colours on the 7 x 4 garden grid. Every
# pump is a garden destination, so there are no isolated vertices. A
# maximum matching pairs as many pumps as possible with a single Balance
# bridge. Each remaining pump needs exactly one further bridge.
static func augment(n: int,neighbours: Dictionary,paired: Dictionary,seen: Dictionary) -> bool:
	for other in neighbours[n]:
		if seen.has(other): continue
		seen[other] = true
		if not paired.has(other) or augment(paired[other],neighbours,paired,seen):
			paired[other] = n
			return true
	return false

static func minimum(paths: Array) -> Array:
	var neighbours := {}
	for id in paths:
		var n := int(id)/28
		var other := int(id)%28
		if n%2: # odd width makes the linear index parity the grid colour
			var swap := n
			n = other
			other = swap
		if not neighbours.has(n): neighbours[n] = []
		neighbours[n].append(other)
	var paired := {}
	for n in neighbours: augment(n,neighbours,paired,{})
	var used := {}
	var cover := []
	for other in paired:
		var n: int = paired[other]
		cover.append(mini(n,other)*28+maxi(n,other))
		used[n] = true
		used[other] = true
	for id in paths:
		if used.has(id/28) and used.has(id%28): continue
		cover.append(id)
		used[id/28] = true
		used[id%28] = true
	return cover

static func coverage(plan: Array) -> Dictionary:
	var covered := {}
	for id in plan:
		covered[id/28] = true
		covered[id%28] = true
	return covered

static func solved(paths: Array,plan: Array) -> bool:
	if plan.size()!=minimum(paths).size(): return false
	for id in plan:
		if id not in paths: return false
	return coverage(plan).size()==28

static func signed_plan(s) -> Array:
	return s.fleet.duet.get("charter",[]) if s.fleet.has("duet") else []

static func crowned(s) -> bool:
	return s.fleet.has("duet") and s.fleet.duet.get("crowned",false)

static func missing(s,paths: Array,plan: Array) -> int:
	for id in paths:
		if s.Duet.mode(s,id)!=int(id not in plan): return id
	return -1

static func check(s,paths: Array):
	var plan := signed_plan(s)
	if plan and missing(s,paths,plan)<0: s.fleet.duet.crowned = true
	if crowned(s): engage(s)

# Recall only fittings that were actually played. Unlearned arrangements
# still require a full shaft-driven duet and never get a free medal.
static func sign_plan(s,plan: Array) -> bool:
	if s.Wire.active(s) or s.Post.active(s) or (s.Line.active(s) or s.Skybridge.active(s)) or not s.Duet.count(s) or s.Duet.active(s) or crowned(s): return false
	var paths: Array = s.Duet.links(s)
	if not solved(paths,plan): return false
	s.fleet.duet.charter = plan.duplicate()
	for id in paths:
		var kind := int(id not in plan)
		if s.Duet.earned(s,id,kind): s.Duet.install(s,id,kind)
	check(s,paths)
	s.Honey.tune(s)
	return true

# Once the whole city performs the signed arrangement, both earned
# fittings stay engaged. Replays cannot duplicate either contribution.
static func engage(s):
	var w: Dictionary = s.fleet.duet
	w.trade = 0
	w.assists.fill(0)
	for medal in w.medals:
		if medal%2:
			w.trade += 32
		else:
			var id := int(medal)/2
			w.assists[id/28] += 1
			w.assists[id%28] += 1
