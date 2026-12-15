extends "res://tests/roof_view.gd"
## Follow the first suggested action after the spindle seats, then
## leave the machine alone. Each frame advances exactly one real tick.
func run():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	for i in 6: game.act("wind")
	drag(game.bench_source(),game.mount_point(0))
	for i in 400:
		if s.levels[0]: break
		game._process(1.0/24)
	assert(s.levels[0]==1)
	settle()
	game.act("home")
	if folder:
		DirAccess.make_dir_recursive_absolute(folder)
		cursor = preload("res://tests/pointer.gd").new()
		game.hud.add_child(cursor)
	var src: Vector2 = game.screen_point(game.bench_source())
	var dst: Vector2 = game.screen_point(game.mount_point(0))
	for i in 32:
		var p := src.lerp(dst,smoothstep(5,28,i))
		if i==5: button(p,true)
		if i>=5 and i<=28: move(p)
		if i==28: button(p,false)
		await sample(p,i>=5 and i<28)
	assert(s.workshop_order==0)
	focus_key()
	if not folder: settle()
	for i in 34: await sample(dst.lerp(grip(0),smoothstep(19,33,i)))
	button(grip(0),true)
	for i in 24:
		var p := grip(s.seat_limit(0)*smoothstep(0,23,i))
		move(p)
		await sample(p,true)
	var end := grip(s.seat_limit(0))
	button(end,false)
	assert(is_equal_approx(s.seated[0],s.seat_limit(0)))
	var rest := Vector2(960,580)
	for i in 36: await sample(end.lerp(rest,smoothstep(0,14,i)))
	var hud = game.hud
	hud.workshop_age = INF
	var tip: String = hud.workshop_wait(s,0)
	print(tip)
	var action: int = hud.best_workshop_action
	assert(action>0 and tip.contains("sooner"))
	var forecast: Vector2 = hud.workshop_rows[action]
	var key := InputEventKey.new()
	key.keycode = KEY_X if action==2 else KEY_SPACE
	key.pressed = true
	game._input(key)
	var start := frames
	var paid := INF
	for i in 600:
		await sample(rest)
		if not is_finite(paid) and s.jobs.has(0): paid = (frames-start)/24.0
		if s.levels[0]==2: break
	var actual := Vector2(paid,(frames-start)/24.0)
	print("Predicted ",forecast," actual ",actual)
	assert(s.levels[0]==2)
	assert(absf(actual.x-forecast.x)<0.042 and absf(actual.y-forecast.y)<0.042)
	for i in 30: await sample(rest)
	assert(game.roof_focused and game.offer_driver())
	focus_key()
	if not folder: settle()
	for i in 32: await sample(rest)
	assert(game.automatic and not game.roof_focused)
	var pickup: Vector2 = game.screen_point(game.bench_source())
	assert(game.hud.target(pickup)=="driver")
	drag(game.bench_source(),game.mount_point(1))
	assert(s.workshop_order==1 and s.can_seat(1))
	print("PASS: first roof advice | ",frames," frames")
	quit()
