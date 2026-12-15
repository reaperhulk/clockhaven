extends "res://tests/rim.gd"
func run():
	game=preload("res://main.tscn").instantiate()
	game.benchmarking=true
	root.add_child(game)
	game.set_process(false)
	var s=game.state
	s.muted=true
	s.levels=[3,2,3,0]
	s.projects=[3,0,0,0,0]
	s.couplings[0]=1
	game.island.populate(s)
	game._process(2)
	game.fly_to(2)
	settle()
	s.brass=1728
	assert(s.stage(2,1) and s.turn_rim(2,10)>0)
	game._process(0.01)
	for z in [14,17,20,24]:
		game.change_zoom(float(z)/game.zoom)
		game._process(0.016)
		var mark:Vector2=game.dial_mark()
		assert(game.hud.target(mark)=="rim")
		if z==14: continue
		var skyline=game.north.dormant
		assert(not skyline.groups["lift2-1"].visible)
		assert(skyline.groups["lift3-0"].visible)
		assert(skyline.groups["dock3"].visible)
	var grip:Vector2=game.dial_mark()
	button(grip,true)
	assert(game.turning_dial)
	var start:float=s.shafts[1]
	var end:Vector2=game.dial_mark(0.18)
	move(end)
	button(end,false)
	assert(s.shafts[1]>start)
	var frozen=game.north.dormant
	game.fly_to(0)
	game._process(0.16)
	var roof: String="lift2-1"
	assert(is_equal_approx(frozen.fades[roof].get_shader_parameter("opacity"),0.5))
	game.fly_to(2)
	game._process(0.16)
	assert(not frozen.groups[roof].visible and not frozen.fades.has(roof))
	game.north.enter(game)
	settle()
	game._process(0.4)
	assert(frozen.groups[roof].visible and not frozen.fades.has(roof))
	assert(not frozen.groups["lift2-0"].visible)
	print("PASS: working rim stays exposed through zoom, interrupted overview and map return")
	quit()
