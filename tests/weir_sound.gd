extends "res://tests/industrial_route.gd"
## Record the first spillway on the actual drive, with a two-second
## interruption as the water advances. Skip only the lower lift.
func run():
	game = load("res://main.tscn").instantiate()
	# Reopen the weir from the Kingdom Clocks chapter checkpoint.
	var s = game.chapters.load_start(game.survey,9)
	s.fleet.erase("weir")
	s.brass += 64*s.Weir.COST
	set_meta("playtest",true)
	game.state = s
	root.add_child(game)
	game.set_process(false)
	map = game.north
	map.browsing = true
	map.frame(game,false)
	settle()
	key(KEY_8)
	settle()
	var view = map.weir
	assert(view.inside)
	var w = s.Weir
	assert(w.connect_side(s,1) and w.balance(s,w.target(s,0,false)) and w.connect_side(s,2))
	for step in 160:
		if s.fleet.weir.upper: break
		wait_for_drive(.25)
	assert(s.fleet.weir.upper)
	s.muted = false
	var coupled: int = s.couplings[4]
	var arrival := -1
	var seat := -1
	var held := 0.
	for frame in 660:
		if frame==30:
			pull(view.hub(game,0),view.hub(game,2))
			assert(w.outlet(s,0)==2)
		if frame==60:
			held = w.flow(s,0)
			assert(held>0. and held<1.)
			s.couplings[4] = 0
		if frame==120: s.couplings[4] = coupled
		wait_for_drive(1./30.)
		if frame>=60 and frame<120: assert(w.flow(s,0)==held)
		if arrival<0 and w.flow(s,0)==1.: arrival = frame
		if seat<0 and w.count(s)==1: seat = frame
		await process_frame
	assert(arrival>120 and seat>arrival and seat<630)
	print("PASS: spillway mix | ",arrival," | ",seat)
	game.free()
	quit()
