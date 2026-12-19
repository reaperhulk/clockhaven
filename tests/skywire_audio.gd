extends "res://tests/industrial_route.gd"
## Capture the real winch selectors, a stalled west span and the queued
## east handoff. Advance faster after recovery to keep the sample short.
const W = preload("res://skywire.gd")

func run():
	game = load("res://main.tscn").instantiate()
	var s = game.chapters.load_start(game.survey,14)
	s.muted = true
	for i in 3:
		assert(W.send(s,i,i+1) and W.send(s,27-i,26-i))
		s.advance_offline(120.)
	assert(W.tree(s).size()==6)
	set_meta("chapter",[14,s,""])
	set_meta("playtest",true)
	root.add_child(game)
	game.set_process(false)
	map = game.north
	settle()
	key(KEY_ESCAPE)
	settle()
	key(KEY_COMMA)
	settle()
	game.chamber.level = 0
	game.race_sound.level = 1
	var v = map.sunline
	var d = v.wire
	var clips := [0,0]
	var landings := 0
	var contact: int = game.contact_index
	s.muted = false
	for frame in 480:
		if frame in [30,60,90]:
			var k: int = [2,0,1][frame/30-1]
			var p: Vector2 = d.stop(0,k)
			pull(p,p)
			assert(W.gear(s,0)==k and game.contact_index==contact)
		if frame==120: pull(d.point(v,game,3),d.point(v,game,4))
		if frame==150: pull(d.point(v,game,24),d.point(v,game,23))
		if frame==200:
			s.governor = false
			s.fleet.hive.shift = false
			s.couplings[4] = 2
			s.Honey.shift(s,2)
			assert(W.active(s) and is_inf(W.forecast(s,1).z))
		if frame==240:
			assert(d.stopped)
			s.governor = true
			s.fleet.hive.shift = true
			s.couplings[4] = 1
			s.Honey.tune(s)
		var voice: int = game.voice
		var prev: int = d.heard
		var before: int = d.paid
		wait_for_drive(.12 if frame>=240 else 1./30.)
		if game.voice!=voice:
			var sample = game.sounds[voice].stream
			if sample==d.CLIP:
				assert(d.heard==prev and d.paid==before+1)
				clips[s.fleet.wire.pump/27] += 1
				print("Wire clip ",frame," ",s.fleet.wire.pump)
			elif sample==game.SEAT:
				print("Wire dock ",frame)
				landings += 1
			else:
				assert(sample==d.BRAKE)
				print("Wire stop ",frame)
		var next: int = game.voice
		v.wire.tick(v,game)
		assert(game.voice==next)
		await process_frame
	assert(clips==[6,6] and landings==2 and W.tree(s).size()==8)
	print("PASS: Skywire mix")
	game.free()
	quit()
