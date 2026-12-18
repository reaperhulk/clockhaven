extends RefCounted
## A strike fixes the hand at that roof's target. This makes the next
## legal strike independent of every earlier choice, even on backtracks.
var following := {}
var routes := {}
var options := {}
var groups := [0,0]
var memo := {0:[]}
var budget := 0
var exact := true

func build(s,m := -1):
	var net: Dictionary = s.Wire.tree(s)
	var music = s.Post.Music
	if m<0: m = music.movement(s)
	# Each edge costs the same beats in either direction. Subtract
	# the shared trunk twice to get the distance between two roofs.
	var depth := {0:0,27:0}
	var paths := {}
	var notes := {}
	for n in net:
		paths[n] = s.Post.ancestors(net,n)
		depth[n] = music.advance(m,paths[n])
		notes[n] = music.target(m,n)
		groups[paths[n].back()/27] |= 1<<n
	for a in net:
		following[a] = []
		for b in net:
			if a==b or paths[a].back()!=paths[b].back(): continue
			for common in paths[a]:
				if common in paths[b]:
					var distance: int = depth[a]+depth[b]-2*depth[common]
					if (notes[a]+distance-notes[b])%6==0: following[a].append(b)
					break
	for n in net: extend([n],1<<n)
	for key in options:
		options[key].sort_custom(func(a,b): return routes[a].size()>routes[b].size())

func extend(line: Array,mask: int):
	if not routes.has(mask):
		routes[mask] = line
		var first := mask & -mask
		if not options.has(first): options[first] = []
		options[first].append(mask)
	if line.size()==4: return
	for n in following[line.back()]:
		if (mask & (1<<n))==0: extend(line+[n],mask | (1<<n))

static func lower_bound(bits: int) -> int:
	var n := 0
	while bits:
		bits &= bits-1
		n += 1
	return (n+3)/4

func cover(mask: int) -> Array:
	if memo.has(mask): return memo[mask]
	var best := []
	var minimum := lower_bound(mask)
	for subset in options[mask & -mask]:
		if (mask & subset)!=subset: continue
		if best and budget<=0:
			exact = false
			break
		var left: int = mask ^ subset
		if best and 1+lower_bound(left)>=best.size(): continue
		budget -= 1
		var trial: Array = [routes[subset]]+cover(left)
		if not best or trial.size()<best.size(): best = trial
		if best.size()==minimum: break
	if exact: memo[mask] = best
	return best

# A highly unbalanced network can put all 26 bells on one winch.
# Limit work on the UI thread and label unproven results as suggestions.
func plan(used: Array) -> Array:
	var taken := 0
	for line in used:
		for n in line: taken |= 1<<n
	budget = 2400 if maxi(lower_bound(groups[0] & ~taken),lower_bound(groups[1] & ~taken))<=4 else 900
	exact = true
	return cover(groups[0] & ~taken)+cover(groups[1] & ~taken)
