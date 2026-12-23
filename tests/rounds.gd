extends RefCounted
## Exercise the eight arrangements with real map and dial input.
const R = preload("res://rounds.gd")

func play(t):
	var game = t.game
	var s = game.state
	var map = game.north
	var music = map.music
	var first: float = t.elapsed
	var notes := 0
	assert(R.available(s) and s.movements==0 and map.following)
	t.key(KEY_F1)
	assert(game.controls_open)
	await t.capture("music-help")
	t.key(KEY_ESCAPE)
	for page in R.PARTS.size():
		for row in 4:
			var start_at: int = R.PARTS[page].find(str(row))
			var layout := R.pattern(page,row,start_at)
			for j in 8:
				assert(bool(layout&(1<<j))==(R.PARTS[page][j]==str(row)))
		assert(s.movements==page and not R.running(s))
		for row in ([3] if page==0 else ([3,2,1,0] if page%2 else [0,1,2,3])):
			var town: int = R.TOWNS[row]
			if map.selected!=town:
				t.visit(music.row_box(row).get_center())
			assert(map.selected==town and map.tuning)
			for j in 8:
				var p: Vector2 = music.hole(game,j)
				assert(Rect2(36,132,680,530).has_point(p),str([town,j,p]))
				assert(music.target(game,p)==j)
			t.wait_for_drive(t.decision)
			var start: Vector2 = music.hub(game)
			var legal := R.options(s,row)
			assert(legal)
			t.click(start,true,false)
			assert(music.dragging)
			var invalid := -1
			var choice := -1
			for n in 8:
				var j: int = (n+page*3+row*5)%8
				if legal&(1<<j): choice = j
				else: invalid = j
			if invalid>=0:
				t.click(music.hole(game,invalid),false,false)
				assert(s.combs[row]==-1 and not music.dragging)
				t.click(start,true,false)
			var end: Vector2 = music.hole(game,choice)
			t.move_to(end)
			t.wait_for_drive(.45)
			if page==0 or (page==6 and row==3): await t.capture("score%d"%page)
			t.click(end,false,false)
			assert(s.combs[row]==choice and not music.dragging)
		assert(R.running(s) and not R.seat(s,0,0))
		var all := 0
		for row in 4:
			var bits := R.mask(s,row)
			assert(not (all&bits))
			all |= bits
		assert(all==255)
		var parked = s.simulation_copy()
		parked.couplings[4] = 0
		parked.advance_offline(500.)
		assert(parked.movements==page and parked.shafts[4]==s.shafts[4])
		var offline = s.simulation_copy()
		if OS.get_environment("NORTH_SAVE_TEST")=="1":
			assert(s.save_game()==OK)
			offline.combs.fill(-1)
			offline.restore(0.)
			assert(offline.combs==s.combs and is_equal_approx(offline.round_stop,s.round_stop))
		# Optional real-time audio capture. Ordinary CI simulates the
		# same angular crossings without waiting on the audio server.
		var recorder: AudioEffectRecord
		var started := 0
		var export_path := OS.get_environment("CLOCK_RECORD")
		if export_path and page==6:
			recorder = AudioEffectRecord.new()
			AudioServer.add_bus_effect(0,recorder)
			recorder.set_recording_active(true)
			s.muted = false
			started = Time.get_ticks_usec()
		var beats := 0
		var played := 0.
		var count := R.cycles(s)*8
		var downbeat: int = roundi(s.round_stop/R.BEAT)-count
		for tick in 6000:
			var before := floori(s.shafts[4]/R.BEAT)
			var dt := .05
			if recorder:
				await t.process_frame
				dt = (Time.get_ticks_usec()-started)/1e6-played
			t.wait_for_drive(dt)
			played += dt
			var after := floori(s.shafts[4]/R.BEAT)
			if not R.running(s): break
			if before==after or after<downbeat: continue
			assert(after==downbeat+beats and music.last_beat==after)
			var strikes := 0
			for town in R.TOWNS:
				var line = map.sites[town].tram
				var index := after%8
				if not line.fitted_mask&(1<<index): continue
				strikes += 1
				# Interpolate the crossing back from the end of the frame.
				var extra: float = (s.shafts[4]-after*R.BEAT)*t.N.direction_at(town)
				var angle: float = line.follower.rotation.y-extra
				var point: Vector3 = line.root.to_global(Vector3.BACK*line.span+Vector3(0,line.height+.444,1.69).rotated(Vector3.UP,angle))
				assert(point.distance_to(line.pin_center(index))<.00002)
			assert(strikes==1)
			beats += 1
			if page==6 and beats==6: await t.capture("playing")
		if recorder:
			await t.create_timer(2.1).timeout
			recorder.set_recording_active(false)
			assert(recorder.get_recording().save_to_wav(export_path)==OK)
			AudioServer.remove_bus_effect(0,AudioServer.get_bus_effect_count(0)-1)
			s.muted = true
		assert(beats==count and s.movements==page+1,str([page,beats,count]))
		notes += beats
		offline.advance_offline(played)
		assert(is_equal_approx(offline.shafts[4],s.shafts[4]))
		assert(is_equal_approx(offline.brass,s.brass))
		assert(offline.movements==page+1)
		print(R.TITLES[page]," | ",beats," beats | ",snappedf(played,.01)," s")
	var finish: float = t.elapsed
	assert(absf(finish-first-(174. if t.decision==1. else 326.))<12.)
	await t.capture("mastered")
	assert(s.arrangements.size()==8)
	t.report("musical clock")
	await t.chapter(preload("res://tests/glass.gd"))
	t.key(KEY_ESCAPE)
	t.settle()
	await t.chapter(preload("res://tests/silk.gd"))
	await t.chapter(preload("res://tests/fleet.gd"))
	await t.chapter(preload("res://tests/skyway.gd"))
	await t.chapter(preload("res://tests/rose.gd"))
	await t.chapter(preload("res://tests/garden.gd"))
	if "--trade-garden" in OS.get_cmdline_user_args(): return
	await t.chapter(preload("res://tests/apiary.gd"))
	await t.chapter(preload("res://tests/arcade.gd"))
	await t.chapter(preload("res://tests/atlas.gd"))
	await t.chapter(preload("res://tests/frostmere.gd"))
	await t.chapter(preload("res://tests/locks.gd"))
	await t.chapter(preload("res://tests/gale.gd"))
	await t.chapter(preload("res://tests/organ.gd"))
	await t.chapter(preload("res://tests/delta.gd"))
	await t.chapter(preload("res://tests/prism.gd"))
	await t.chapter(preload("res://tests/heliograph.gd"))
	await t.chapter(preload("res://tests/rime.gd"))
	await t.chapter(preload("res://tests/ember.gd"))
	await t.chapter(preload("res://tests/orchard.gd"))
	await t.chapter(preload("res://tests/loom.gd"))
	await t.chapter(preload("res://tests/dials.gd"))
	await t.chapter(preload("res://tests/rain.gd"))
	await t.chapter(preload("res://tests/highlift.gd"))
	await t.chapter(preload("res://tests/crossdrive.gd"))
	await t.chapter(preload("res://tests/optics.gd"))
	await t.chapter(preload("res://tests/synchronizer.gd"))
	await t.chapter(preload("res://tests/peal.gd"))
	await t.chapter(preload("res://tests/engraving.gd"))
	await t.chapter(preload("res://tests/causeway.gd"))
	await t.chapter(preload("res://tests/weir.gd"))
	await t.chapter(preload("res://tests/hours.gd"))
	await t.chapter(preload("res://tests/chorus.gd"))
	await t.chapter(preload("res://tests/sunline.gd"))
	await t.chapter(preload("res://tests/mosaic.gd"))
	await t.chapter(preload("res://tests/eastworks.gd"))
	await t.chapter(preload("res://tests/twinfalls.gd"))
	await t.chapter(preload("res://tests/canopy.gd"))
	await t.chapter(preload("res://tests/score.gd"))
	await t.chapter(preload("res://tests/duet.gd"))
	await t.chapter(preload("res://tests/skywire.gd"))
	await t.chapter(preload("res://tests/post.gd"))
	await t.chapter(preload("res://tests/skybells.gd"))
	await t.chapter(preload("res://tests/crown_line.gd"))
	await t.chapter(preload("res://tests/skybridge.gd"))
	await t.chapter(preload("res://tests/lantern_freight.gd"))
	await t.chapter(preload("res://tests/banner.gd"))
	await t.chapter(preload("res://tests/songlines.gd"))
	await t.chapter(preload("res://tests/procession.gd"))
	await t.chapter(preload("res://tests/firewatch.gd"))
	await t.chapter(preload("res://tests/night_signals.gd"))
	await t.chapter(preload("res://tests/dawn_carillon.gd"))
	await t.chapter(preload("res://tests/echo_rings.gd"))
	await t.chapter(preload("res://tests/high_line.gd"))
	await t.chapter(preload("res://tests/starfall.gd"))
	await t.chapter(preload("res://tests/aurora.gd"))
	await t.chapter(preload("res://tests/daybreak.gd"))
	t.key(KEY_ESCAPE)
	t.settle()
	t.visit(map.freight_point(game,8,true))
	assert(not map.tuning)
	t.visit(music.hub(game))
	assert(map.tuning)
	var bonus: float = t.N.trade(s)
	t.pull(music.hub(game),music.hole(game,3))
	assert(s.encore==3 and s.combs==s.arrangements[3] and R.running(s))
	assert(not R.replay(s,0))
	t.wait_for_drive(60.)
	assert(s.encore==-1 and s.movements==8 and is_equal_approx(t.N.trade(s),bonus))
	assert(not R.seat(s,0,0))
	var next = s.simulation_copy()
	next.rewind()
	assert(next.movements==0 and next.combs==[0,1,2,-1] and not R.running(next) and next.arrangements.is_empty())
	print("PASS: musical clock | %d strikes | %.2f seconds | %.2f cumulative"%[notes,finish-first,t.crown+finish])
