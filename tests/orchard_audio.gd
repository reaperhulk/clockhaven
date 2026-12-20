extends "res://tests/industrial_route.gd"
const O = preload("res://orchard.gd")

func run():
	game = load("res://main.tscn").instantiate()
	var s = game.chapters.load_start(game.survey,5)
	s.muted = true
	set_meta("chapter",[5,s,""])
	set_meta("playtest",true)
	root.add_child(game)
	game.set_process(false)
	map = game.north
	settle()
	key(KEY_ESCAPE)
	settle()
	key(KEY_O)
	settle()
	var b = map.opal
	var route = preload("res://tests/orchard.gd").new()
	# Finish a row and discover its crosses to open the waiting sockets.
	for i in 6:
		assert(O.plant(s,O.climate(i)))
		s.advance_offline(120.)
		assert(O.count(s)==i+1)
	for i in 6:
		for j in 6:
			if i!=j: O.graft(s,i,j)
	assert(O.capacity(s)==5)
	route.motion(self,.1)
	settle()
	game.chamber.level = 0
	game.race_sound.level = 0
	s.muted = false
	for frame in 450:
		if frame in [30,64,98,132,166]:
			var n: int = s.fleet.orchard.trees.size()
			pull(b.card(O.climate(n)).get_center(),b.point(game,n))
			assert(s.fleet.orchard.trees.size()==n+1)
			route.motion(self,.1)
		if frame==190:
			var before: int = game.voice
			pull(b.point(game,6),b.point(game,7))
			assert(before==game.voice)
		if frame==210:
			for i in 100:
				if O.ripe(s): break
				route.motion(self,1.)
			assert(O.count(s)==6 and O.ripe(s))
			pull(b.tip_point(game,6),b.point(game,7))
			assert(O.weight(s,7)==2)
		if frame==239:
			for i in 100:
				if O.count(s)==7 and O.ready(s): break
				route.motion(self,1.)
			assert(O.count(s)==7 and O.ready(s))
		if frame==263:
			pull(b.point(game,6),b.point(game,7))
			assert(O.fruit(s,7)==2)
		if frame==300:
			for i in 100:
				if O.ripe(s): break
				route.motion(self,1.)
			assert(O.count(s)==7 and O.ripe(s))
			pull(b.tip_point(game,7),b.point(game,10))
			assert(O.weight(s,10)==O.climate(10))
		if frame==344:
			assert(O.plant(s,O.climate(11)))
			route.motion(self,600.)
			assert(O.count(s)==12)
		await process_frame
	print("PASS: Orchard mix")
	game.free()
	quit()
