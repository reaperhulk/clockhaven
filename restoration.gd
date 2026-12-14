extends "res://section_finish.gd"
## Northreach uses the same finish across every part of a single operation.
const N = preload("res://north.gd")
var site_id := -1
var stage := -1

func start(site):
	var roots := []
	match stage:
		0:
			roots = site.chain+[site.hub,site.rail,site.bed]
		1:
			roots = [site.spindle,site.tower]
			if site.works: roots.append(site.works.root)
		2:
			roots = [site.beacon]
			if site.tram: roots.append(site.tram.root)
	attach(roots)

func sync(s, sites: Array):
	var id: int = s.north_site if s.north_left>0 else -1
	var level: int = s.north[id] if id>=0 else -1
	if id!=site_id or level!=stage:
		clear()
		site_id = id
		stage = level
		if id>=0: start(sites[id])
	if id>=0: sample(N.fraction(s,id))
