extends "res://tests/line_input.gd"
const B = preload("res://skybridge.gd")

func sample(g,v,s) -> float:
	var d = v.line.bridge
	var worst := 0.
	var slot: int = s.couplings[4]
	var velocities := []
	assert(d.links.size()==B.LINKS)
	for tick in 60:
		var angles := []
		for b in d.links:
			for wheel in b.wheels: angles.append(wheel.rotation.y)
		var start: float = s.Honey.travel(s)
		if tick==10: s.Honey.shift(s,1)
		if tick==25: s.couplings[4] = 0
		if tick==35: s.couplings[4] = slot
		if tick==45: s.Honey.shift(s,0)
		g._process(1./60.)
		var delta: float = s.Honey.travel(s)-start
		if tick>=25 and tick<35: assert(delta==0.)
		if tick in [5,15,55]: velocities.append(delta)
		for i in B.LINKS:
			var b: Dictionary = d.links[i]
			# Three external meshes reverse the sign at the belt.
			var expected: float = -delta*s.fleet.skybridge.journeys[2*i+1].rate
			for side in 2:
				var next: float = b.wheels[side].rotation.y
				var arc: float = angle_difference(angles[2*i+side],next)*B.RADII[b.drums[side]]
				var shaft: float = v.line.bays[b.ends[side]].stack[2].rotation.y
				assert(absf(angle_difference(next,shaft))<.00001)
				assert(absf(angle_difference(next,b.loom.wheels[side].rotation.y))<.00001)
				worst = maxf(worst,absf(arc-expected))
	assert(velocities.max()-velocities.min()>.0001,str(velocities))
	assert(worst<.00001,str(worst))
	return worst

func run():
	var g = load("res://main.tscn").instantiate()
	var s = g.chapters.load_start(g.survey,23,true)
	if FileAccess.file_exists(s.SAVE):
		printerr("Use a fresh XDG_DATA_HOME")
		quit(1)
		return
	set_meta("chapter",[23,s])
	set_meta("playtest",true)
	root.add_child(g)
	g.set_process(false)
	var v = g.north.sunline
	var line = v.line
	settle(g)
	var worst := sample(g,v,s)
	var jump := 0.
	var slot: int = s.couplings[4]
	s.couplings[4] = 0
	for n in L.SIZE:
		check(v,s,n)
		if not L.missed(s,n): continue
		var old: float = line.bays[n].stack[2].rotation.y
		for k in 3:
			var trial := [k,L.seal(n)+2-k,L.target(n)-L.seal(n)+1]
			if trial[1] not in range(3): continue
			line.tuning = n
			line.draft = trial
			g._process(0.)
			jump = maxf(jump,absf(angle_difference(old,line.bays[n].stack[2].rotation.y)))
			line.tuning = -1
			g._process(0.)
			assert(L.refit(s,n,trial))
			g._process(0.)
			check(v,s,n)
			jump = maxf(jump,absf(angle_difference(old,line.bays[n].stack[2].rotation.y)))
			break
	assert(L.stars(s)==42 and jump<.00001,str(jump))
	# A fresh scene must mount the replacement gears at the saved phase.
	var original := []
	for b in line.bays: original.append(b.stack[2].rotation.y)
	assert(s.save_game()==OK)
	g.free()
	await process_frame
	g = load("res://main.tscn").instantiate()
	s = preload("res://kingdom.gd").new()
	s.restore(0.)
	set_meta("chapter",[23,s])
	root.add_child(g)
	g.set_process(false)
	v = g.north.sunline
	settle(g)
	for n in L.SIZE:
		var diff := angle_difference(original[n],v.line.bays[n].stack[2].rotation.y)
		assert(absf(diff)<.00001,str([n,diff]))
	s.couplings[4] = slot
	worst = maxf(worst,sample(g,v,s))
	print("PASS: Crown shafts | 66 drum pairs | worst slip ",worst," | refit jump ",jump)
	g.free()
	await process_frame
	await create_timer(.4).timeout
	quit()
