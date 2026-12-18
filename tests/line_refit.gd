extends "res://tests/line_input.gd"

func frame(g):
	settle(g)
	g.update_camera()

func run():
	var g = load("res://main.tscn").instantiate()
	var s = g.chapters.load_start(g.survey,19)
	for i in 126:
		assert(L.fit(s,Policy.choice(s,false)))
		s.advance(65.)
	assert(L.stars(s)==14)
	set_meta("chapter",[19,s])
	set_meta("playtest",true)
	root.add_child(g)
	g.set_process(false)
	var v = g.north.sunline
	var d = v.line
	frame(g)
	press(g,d.VIEW.get_center())
	frame(g)
	await shot("line-missing")
	for n in 42:
		if not L.missed(s,n): continue
		var before := L.stars(s)
		var original := L.installed(s,n)
		var point: Vector2 = d.marker(v,g,n,true)
		assert(Rect2(45,110,1190,575).has_point(point),str([n,point]))
		press(g,point)
		frame(g)
		assert(d.tuning==n,str([n,point,d.tuning]))
		assert(not d.bays[n].badge.visible)
		if n==0:
			await shot("line-refit")
			press(g,d.plate(1).get_center())
			assert(L.stars(s)==14)
			gesture(g,d.marker(v,g,0,false),d.marker(v,g,2,false))
			frame(g)
			assert(d.draft!=original)
			press(g,d.plate(0).get_center())
			assert(d.draft==original)
			gesture(g,d.marker(v,g,0,false),d.marker(v,g,2,false))
			frame(g)
			press(g,d.VIEW.get_center())
			frame(g)
			check(v,s,n)
			assert(L.installed(s,n)==original)
			press(g,point)
			frame(g)
		for step in 2:
			if L.gallery(d.draft)==L.seal(n): break
			var slow := L.gallery(d.draft)>L.seal(n)
			var j := 0 if (d.draft[0]>0 if slow else d.draft[0]<2) else 1
			var a: Vector2 = d.marker(v,g,j if slow else 2,false)
			var b: Vector2 = d.marker(v,g,2 if slow else j,false)
			if n==0:
				press(g,a)
				press(g,b)
			else: gesture(g,a,b)
			frame(g)
			assert(L.installed(s,n)==original)
		if n==0: await shot("line-match")
		press(g,d.plate(1).get_center())
		frame(g)
		assert(d.wide and L.stars(s)==before+1,str([n,d.notice,d.draft]))
		assert(d.bays[n].badge.visible)
		check(v,s,n)
		for j in 3:
			assert(d.bays[n].pairs[j][2]==L.TEETH[L.installed(s,n)[j]])
	assert(L.stars(s)==42)
	await shot("line-repaired")
	print("PASS: recovered all 28 seals by refitting")
	quit()
