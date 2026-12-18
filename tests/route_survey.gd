extends "res://tests/bridge_input.gd"
const R = preload("res://route_survey.gd")

func key(g,k: int):
	var event := InputEventKey.new()
	event.keycode = k
	event.pressed = true
	g._input(event)

func run():
	var g = load("res://main.tscn").instantiate()
	var a = g.survey
	for i in range(16,24):
		var sample = g.chapters.load_start(a,i)
		var n: int = [1,2,3,3,4,5,6,7][i-16]
		assert(R.current(sample)==n,str([i,R.current(sample)]))
		assert(R.unlocked(sample).count(true)==n+1)
	var s = g.chapters.unison_start(a,23)
	set_meta("chapter",[23,s])
	set_meta("playtest",true)
	root.add_child(g)
	g.set_process(false)
	frame(g)
	var v = g.north.sunline
	var line = v.line
	var d = line.bridge
	assert(R.current(s)==9)
	for i in 14:
		key(g,KEY_9)
		assert(a.opened and a.page==R.PAGE)
		var p := R.box(i).get_center()
		if i==0:
			gesture(g,p,R.box(1).get_center())
			assert(a.opened)
			a.pointer = Vector2.ZERO
			frame(g)
			await shot("survey-all-routes")
		press(g,p)
		frame(g)
		assert(not a.opened)
		match i:
			0: assert(v.close==-10 and not v.wire.post.opened)
			1: assert(v.close==-10 and v.wire.post.opened and not v.wire.post.bells.opened)
			2: assert(v.close==-10 and v.wire.post.bells.opened)
			3: assert(v.close==-13 and not d.inside and not line.wide)
			4: assert(d.inside and not d.freight.inside)
			5: assert(d.freight.inside and not d.freight.banner.inside)
			6: assert(d.freight.banner.inside and not d.freight.banner.song.inside)
			7: assert(d.freight.banner.song.inside and d.freight.banner.song.revise==-1)
			12: assert(d.freight.banner.song.inside and d.freight.banner.song.revise==2)
			8,9,13: assert(line.parade.inside and line.wide and line.scores)
			10: assert(v.close==-11)
			11: assert(v.close==-13 and line.wide and not line.scores)
	press(g,line.parade.PLAY.get_center())
	assert(s.Parade.trial(s))
	key(g,KEY_9)
	key(g,KEY_ENTER)
	frame(g)
	assert(line.parade.inside and s.Parade.trial(s))
	press(g,line.parade.PLAY.get_center())
	assert(not s.Parade.active(s))
	key(g,KEY_9)
	press(g,a.TABS[0].get_center())
	frame(g)
	assert(a.page==7)
	await shot("survey-kingdom")
	key(g,KEY_R)
	assert(a.page==R.PAGE)
	key(g,KEY_2)
	frame(g)
	assert(line.wide and not line.scores)
	print("PASS: route survey | 10 routes | 4 challenges")
	g.free()
	await process_frame
	await create_timer(.4).timeout
	quit()
