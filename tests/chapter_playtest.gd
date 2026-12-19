extends SceneTree

var output := OS.get_environment("CHAPTER_SHOTS")

func _initialize():
	call_deferred("run")

func shot(id: String):
	if output.is_empty(): return
	for i in 2: await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(output.path_join(id+".png"))==OK)

func tap(id: String):
	if output.is_empty():
		current_scene.act(id)
		return
	await RenderingServer.frame_post_draw
	var hud = current_scene.hud
	assert(hud.hits.has(id),str([id,hud.hits.keys()]))
	var event := InputEventMouseButton.new()
	event.position = hud.hits[id].get_center()
	event.button_index = MOUSE_BUTTON_LEFT
	assert(hud.target(event.position)==id)
	for down in [true,false]:
		event.pressed = down
		current_scene._input(event)

func gesture(g,a: Vector2,b: Vector2):
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	event.position = a
	g._input(event)
	if a!=b:
		var drag := InputEventMouseMotion.new()
		drag.position = b
		drag.relative = b-a
		drag.button_mask = MOUSE_BUTTON_MASK_LEFT
		g._input(drag)
	event.pressed = false
	event.position = b
	g._input(event)

func first_chart(g):
	var atlas = g.north.atlas
	var moon: Vector2 = atlas.moon(g,0)
	gesture(g,moon,moon)
	assert(atlas.mask==1)
	gesture(g,atlas.center(g),atlas.notch(g,0))
	assert(g.state.Stars.active(g.state))
	for step in 120:
		g._process(.25)
		if g.chapters.progress(g)!=g.chapters.initial: break
	g._process(.01)
	assert(g.gaps.report(g).contains("0 / 24 charts → 1 / 24 charts"))
	assert(g.splits.has("First progress"))

func first_score(g):
	var s = g.state
	var v = g.north.sunline.score
	var sheet = s.Score.sheet(s,0)
	var plan = s.Score.solve(sheet,[0,0,0])
	for k in sheet.bands.size():
		var delta := posmod(plan[k]+4,8)-4
		if not delta: continue
		var j := 4 if delta<0 else 2
		gesture(g,v.slot(k,j),v.slot(k,j+delta))
	gesture(g,v.ONCE.get_center(),v.ONCE.get_center())
	assert(s.Score.active(s))

func first_duet(g):
	var s = g.state
	var line = g.north.sunline
	var d = line.duet
	assert(not g.camera.get_cull_mask_value(1) and g.camera.cull_mask & g.backdrop.layers)
	var id: int = -1
	for key in d.links:
		var x: Vector2 = line.canopy.point(g,key/28)
		var y: Vector2 = line.canopy.point(g,key%28)
		var mid := x.lerp(y,.5)
		assert(d.nearest(line,g,mid)<0 and d.channel(line,g,mid)==key)
		if s.Duet.demand(s,key/28)>s.Duet.demand(s,key%28): id = key
	assert(id>=0)
	var center: Vector2 = line.canopy.point(g,id/28).lerp(line.canopy.point(g,id%28),.5)
	gesture(g,center,center+Vector2(0,30))
	assert(line.close==-11)
	gesture(g,center,center)
	assert(line.close==-12 and d.a==id%28 and d.b==id/28)
	if g.flight: g.flight.custom_step(3.)
	g._process(.01)
	assert(g.camera.get_cull_mask_value(1))
	gesture(g,d.BACK.get_center(),d.BACK.get_center())
	if g.flight: g.flight.custom_step(3.)
	g._process(.01)
	assert(line.close==-11 and not g.camera.get_cull_mask_value(1))
	var a := id/28
	var b := id%28
	gesture(g,line.canopy.point(g,a),line.canopy.point(g,b))
	assert(line.close==-12 and d.a==a and d.b==b)
	if g.flight: g.flight.custom_step(3.)
	var values: Array = s.Duet.profile(s,a,b)
	var shift := values.find(values.max())
	if shift>4: shift -= 8
	var p: Vector2 = d.STRIP.get_center()
	gesture(g,p,p+Vector2.RIGHT*d.STEP*shift)
	gesture(g,d.stop(1),d.stop(1))
	assert(s.Duet.active(s))

func sunburst(s):
	await tap("display")
	await tap("chapters")
	await tap("chapter_10")
	await shot("sunburst-picker")
	await tap("sunburst")
	var saved := FileAccess.get_file_as_bytes(s.SAVE)
	await scene_changed
	var g = current_scene
	assert(g.playtest and g.chapters.site()==36 and g.chapters.initial=="0 / 48 rays")
	assert(g.state.Rail.reward(g.state)==868 and g.state.Mosaic.ready(g.state))
	if g.flight: g.flight.custom_step(3.)
	g._process(.1)
	var v = g.north.sunline
	assert(v.inside and v.close==-1)
	await shot("sunburst-start")
	gesture(g,v.tag(g,2),v.tag(g,2))
	gesture(g,v.hub(g,0),v.hub(g,1))
	assert(g.state.Rail.active(g.state))
	for i in 120:
		g._process(.25)
		if g.state.Mosaic.releasable(g.state): break
	gesture(g,v.guide(g,2),v.tag(g,2))
	assert(g.state.fleet.mosaic.trained==4)
	g.save()
	assert(FileAccess.get_file_as_bytes(s.SAVE)==saved)
	await tap("display")
	await tap("playtest")
	await scene_changed
	assert(not current_scene.playtest and current_scene.state.brass==817)
	print("PASS: Sunburst playtest, train first press, save isolation")

func run():
	var s := preload("res://kingdom.gd").new()
	if FileAccess.file_exists(s.SAVE):
		printerr("Use a fresh XDG_DATA_HOME")
		quit(1)
		return
	s.muted = true
	s.brass = 817
	assert(s.save_game()==OK)
	assert(change_scene_to_file("res://main.tscn")==OK)
	await scene_changed
	if "--late-only" in OS.get_cmdline_user_args():
		await late_routes(s)
		quit()
		return
	await sunburst(s)
	if "--sunburst-only" in OS.get_cmdline_user_args():
		quit()
		return
	var menu = current_scene.chapters
	for i in menu.STARTS.size():
		var state = menu.load_start(current_scene.survey,i)
		assert(state!=null,str(menu.STARTS[i]))
		print(menu.STARTS[i][1]," | ",current_scene.survey.progress(state,menu.STARTS[i][0]))
	for i in menu.STARTS.size():
		var site: int = menu.STARTS[i][0]
		if output and site not in [12,40,41]: continue
		await tap("display")
		await tap("chapters")
		await tap("chapter_"+str(i))
		await shot("menu"+str(i))
		await tap("begin")
		var saved := FileAccess.get_file_as_bytes(s.SAVE)
		await scene_changed
		var g = current_scene
		assert(g.playtest and g.chapters.active==i and g.state.muted)
		assert(g.north.browsing and g.started_at>=0)
		assert(g.chapters.initial.begins_with("0 / "),g.chapters.initial)
		if site>1 and site<33: assert(g.survey.inspected(g.north)==site,str(site))
		if site==33: assert(g.north.hours.inside)
		if g.chapters.songlines(): assert(g.north.sunline.line.bridge.freight.banner.song.inside)
		elif g.chapters.banner(): assert(g.north.sunline.line.bridge.freight.banner.inside)
		elif g.chapters.lantern(): assert(g.north.sunline.line.bridge.freight.inside)
		elif g.chapters.skybridge(): assert(g.north.sunline.line.bridge.inside)
		elif g.chapters.line(): assert(g.north.sunline.close==-13)
		elif g.chapters.postal():
			assert(g.north.sunline.close==-10 and g.north.sunline.wire.post.opened)
			assert(g.north.sunline.wire.post.bells.opened==(menu.STARTS[i][1] in ["skybells","encore"]))
		elif site>=37: assert(g.north.sunline.inside and g.north.sunline.close==-3-2*(site-37))
		if g.flight: g.flight.custom_step(3.)
		g._process(.1)
		assert(g.splits.is_empty())
		g.save()
		assert(FileAccess.get_file_as_bytes(s.SAVE)==saved)
		await shot("world"+str(i))
		if site==41 and output:
			var calls := Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
			var primitives := Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
			print("Duets chart | ",calls," calls | ",primitives," primitives")
			assert(calls<240 and primitives<60000)
		if g.chapters.charter():
			assert(g.north.sunline.duet.planning)
			assert(g.north.sunline.duet.budget>=14)
			assert(g.state.Duet.count(g.state)==g.north.sunline.duet.links.size())
		match site:
			12: first_chart(g)
			40:
				if g.chapters.songlines():
					var rail = g.north.sunline
					var d = rail.line.bridge
					var song = d.freight.banner.song
					for k in 7:
						var point: Vector2 = song.point(d,rail.line,rail,g,k,2)
						gesture(g,point,point)
					var hub: Vector2 = song.hub(d,rail.line,rail,g)
					gesture(g,hub,hub)
					assert(g.state.Song.active(g.state))
				elif g.chapters.banner():
					var rail = g.north.sunline
					var d = rail.line.bridge
					var loom = d.freight.banner
					gesture(g,loom.point(d,rail.line,rail,g,0),loom.point(d,rail.line,rail,g,1))
					assert(g.state.Banner.active(g.state))
				elif g.chapters.lantern():
					var rail = g.north.sunline
					var d = rail.line.bridge
					gesture(g,d.freight.plate(1).get_center(),d.freight.dock(d,rail.line,rail,g))
					assert(g.state.Lantern.active(g.state))
				elif g.chapters.skybridge():
					var rail = g.north.sunline
					var span = rail.line.bridge
					var left: Vector2 = span.point(rail.line,rail,g,0)
					var right: Vector2 = span.point(rail.line,rail,g,1)
					gesture(g,span.plate(0).get_center(),left)
					gesture(g,span.plate(1).get_center(),right)
					gesture(g,left,right)
					assert(g.state.Skybridge.active(g.state))
				elif g.chapters.line():
					var v = g.north.sunline
					gesture(g,v.line.plate(0).get_center(),v.line.socket(v,g))
					assert(g.state.Line.active(g.state))
				elif g.chapters.postal():
					var line = g.north.sunline
					var stops := [1,0]
					if menu.STARTS[i][1]=="encore":
						var b = line.wire.post.bells
						var choice: Vector2 = b.movement_button(0).get_center()
						gesture(g,choice,choice)
						for n in [1,2]:
							var p: Vector2 = b.point(line,g,n)
							gesture(g,p,p)
						gesture(g,b.REVISE.get_center(),b.REVISE.get_center())
						stops = [1,2,0]
					for n in stops:
						var point: Vector2 = line.wire.point(line,g,n)
						gesture(g,point,point)
					assert(g.state.Post.active(g.state))
				else: first_score(g)
			41: if not g.chapters.charter(): first_duet(g)
		if site in [40,41] and not g.chapters.charter():
			await shot("playing"+str(i))
			if site==41:
				var line = g.north.sunline
				gesture(g,line.duet.BACK.get_center(),line.duet.BACK.get_center())
				if g.flight: g.flight.custom_step(3.)
				g._process(.1)
				assert(line.close==-11 and g.state.Duet.active(g.state))
				await shot("channel-flow")
			for step in 600:
				g._process(.25)
				if g.splits: break
			assert(g.splits.has("First progress"))
			if site==41:
				assert(g.north.sunline.duet.a==-1 and g.north.sunline.duet.b==-1)
				await shot("channel-medal")
		g.save()
		assert(FileAccess.get_file_as_bytes(s.SAVE)==saved)
		await tap("display")
		assert(g.display.opened)
		assert(g.gaps.report(g).contains(g.chapters.title(g)))
		await shot("results"+str(i))
		await tap("playtest")
		await scene_changed
		assert(not current_scene.playtest and current_scene.state.brass==817)
		assert(current_scene.chapters.active==-1)
		print("Restored after ",i)
	await tap("display")
	await tap("chapters")
	await tap("chapter_23")
	await tap("archive")
	await scene_changed
	var trial = current_scene
	assert(trial.playtest and trial.chapters.songlines() and trial.state.Song.count(trial.state)==99)
	var song = trial.north.sunline.line.bridge.freight.banner.song
	assert(song.inside and song.revise==-1)
	await shot("chorus-archive")
	var at: Vector2 = song.street(0).get_center()
	gesture(trial,at,at)
	assert(song.revise==2)
	await tap("display")
	await tap("playtest")
	await scene_changed
	assert(not current_scene.playtest and current_scene.state.brass==817)
	if "--core-only" not in OS.get_cmdline_user_args(): await late_routes(s)
	print("PASS: chapter starts, progress reports and save isolation")
	quit()

func late_routes(s):
	for mode in ["unison","canon","firewatch","echoes","high","starfall","aurora","daybreak","high_noon","signals"]:
		await tap("display")
		await tap("chapters")
		await tap("chapter_23")
		if mode=="unison": await shot("unison-menu")
		await tap(mode)
		var saved := FileAccess.get_file_as_bytes(s.SAVE)
		await scene_changed
		var trial = current_scene
		var v = trial.north.sunline
		var view = v.line.parade
		assert(trial.playtest and view.inside and trial.chapters.title(trial)==("Night Signals" if mode=="signals" else "Echo Rings" if mode=="echoes" else "High Line" if mode=="high" else mode.capitalize()))
		await shot(mode+"-start")
		if mode=="signals":
			var w = view.watch
			assert(w.inside and trial.chapters.progress(trial)=="0 / 25 links")
			gesture(trial,w.signals.screen(w,trial,0),w.signals.screen(w,trial,1))
			assert(trial.state.Beacons.Signals.active(trial.state))
		elif mode=="high_noon":
			var line = view.watch.chimes.high
			var a = line.aurora
			assert(trial.chapters.progress(trial)=="0 / 24 medals")
			gesture(trial,a.point(line,trial,0),a.point(line,trial,1))
			assert(trial.state.fleet.beacons.aurora.path==[0,1])
		elif mode=="daybreak":
			var a = view.watch.chimes.high.aurora
			var plan = a.A.Day.plan(trial.state)
			assert(trial.chapters.progress(trial)=="0 / 23 meetings")
			var rail: Vector2 = a.day.RAIL.get_center()
			gesture(trial,rail,rail+Vector2.RIGHT*a.day.WIDTH*plan.offset/plan.angle)
			gesture(trial,a.SEND.get_center(),a.SEND.get_center())
			assert(trial.state.Beacons.High.active(trial.state))
		elif mode=="aurora":
			var line = view.watch.chimes.high
			var a = line.aurora
			assert(trial.chapters.progress(trial)=="1 / 25 clocks")
			gesture(trial,a.point(line,trial,0),a.point(line,trial,1))
			assert(trial.state.fleet.beacons.aurora.path==[0,1])
			gesture(trial,a.SEND.get_center(),a.SEND.get_center())
			assert(trial.state.Beacons.High.active(trial.state))
			var roll = trial.race_sound
			if not roll.player: roll.setup(trial)
			var muted: bool = trial.state.muted
			trial.state.muted = false
			roll.level = 1
			var dt := 1./60.
			trial._process(dt)
			var phase: float = line.shutters[0]
			trial._process(dt)
			var parts: Array = trial.state.fleet.beacons.high.built[0].parts
			var teeth: int = trial.state.Beacons.High.TEETH[parts[3]]
			var pitch: float = absf(line.shutters[0]-phase)*teeth*roll.ARBOR.get_length()/(32.*TAU*dt)
			assert(roll.player.stream==roll.ARBOR and is_equal_approx(roll.player.pitch_scale,pitch),str([pitch,roll.player.pitch_scale,roll.hub]))
			roll.stop()
			trial.state.muted = muted
		elif mode=="starfall":
			var line = view.watch.chimes.high
			var d: Dictionary = trial.state.fleet.beacons.high.sky
			assert(trial.chapters.progress(trial)=="0 / 25 maps")
			var stars = trial.state.Beacons.High.Stars
			gesture(trial,line.stars.point(line,trial,0,d.angles[0]),line.stars.point(line,trial,0,stars.star(0,0)-stars.travel(d,0)))
			assert(stars.aligned(d,0,0))
			await inspect_drag(trial,line,d)
		elif mode=="high":
			var v_high = view.watch.chimes.high
			assert(trial.chapters.progress(trial)=="0 / 25 spans")
			gesture(trial,v_high.tray(0).get_center(),v_high.seat(trial,0))
			assert(trial.state.fleet.beacons.high.drafts[0][0]==0)
			preload("res://tests/high_line.gd").new().refit(self,trial,v_high)
		elif mode=="echoes":
			var w = view.watch
			var wheel = w.chimes
			assert(wheel.inside and trial.chapters.progress(trial)=="0 / 33 echoes")
			gesture(trial,wheel.tray(1).get_center(),wheel.socket(w,trial,0,wheel.INNER))
			assert(trial.state.fleet.beacons.pairs[0][0]==2)
			await check_echo_edit(trial,w)
		elif mode=="firewatch":
			var w = view.watch
			assert(w.inside and trial.chapters.progress(trial)=="0 / 33 beacons")
			gesture(trial,w.point(v.line,v,trial,0,false),w.point(v.line,v,trial,0,true))
			assert(trial.state.Beacons.active(trial.state))
			trial.state.advance_offline(90.)
			assert(trial.chapters.progress(trial)=="1 / 33 beacons")
		else:
			assert(view.canon==(mode=="canon") and not view.watch.inside)
			assert(trial.chapters.progress(trial)=="0 / 11 medals")
			gesture(trial,view.PLAY.get_center(),view.PLAY.get_center())
			assert(trial.state.Parade.trial(trial.state))
			assert(trial.state.fleet.procession.trial.get("canon",false)==view.canon)
		trial.save()
		assert(FileAccess.get_file_as_bytes(s.SAVE)==saved)
		await tap("display")
		await tap("playtest")
		await scene_changed
		assert(not current_scene.playtest and current_scene.state.brass==817)
		print("PASS: isolated ",mode)

func echo_jump(g,at: Vector2):
	gesture(g,at,at)
	if g.flight and g.flight.is_running(): g.flight.custom_step(3.)
	g.update_camera()
	g._process(.01)

func check_echo_edit(g,w):
	var wheel = w.chimes
	var b: Dictionary = g.state.fleet.beacons
	var row: Array = b.pairs[0]
	var a: Vector2 = wheel.socket(w,g,0,wheel.INNER)
	var bar: Vector2 = a.lerp(wheel.socket(w,g,1,wheel.INNER),.5)
	var other: Vector2 = wheel.socket(w,g,2,wheel.INNER)
	assert(row==[2,-1] and wheel.hole(w,g,bar)==0)
	var outer: Vector2 = wheel.socket(w,g,2)
	var brass: float = g.state.brass
	var muted: bool = g.state.muted
	g.state.muted = false
	var high: int = wheel.voice
	var low: int = wheel.bass_voice
	gesture(g,outer,outer)
	assert(wheel.cue_pin==2 and g.sounds[6+high].stream==wheel.NOTES[b.sheets[0][2]])
	wheel.cue_time = Time.get_ticks_msec()-340
	wheel.tick(g)
	assert(g.sounds[12+low].stream==g.sounds[6+high].stream and g.sounds[12+low].pitch_scale==.5)
	wheel.tick(g)
	assert(wheel.bass_voice==(low+1)%6 and row==[2,-1] and g.state.brass==brass)
	g.state.muted = muted
	await shot("echoes-listen")
	gesture(g,bar,bar)
	assert(row==[3,-1])
	gesture(g,bar,other)
	assert(row==[-1,3])
	gesture(g,wheel.tray(0).get_center(),bar)
	assert(row==[0,3])
	gesture(g,bar,Vector2(725,440))
	assert(row==[0,3])
	gesture(g,bar,a)
	assert(row==[0,3])
	var down := InputEventMouseButton.new()
	down.position = bar
	down.pressed = true
	down.button_index = MOUSE_BUTTON_LEFT
	g._input(down)
	var drag := InputEventMouseMotion.new()
	drag.position = other
	drag.relative = other-bar
	drag.button_mask = MOUSE_BUTTON_MASK_LEFT
	g._input(drag)
	await shot("echoes-swap")
	assert(row==[0,3])
	down.pressed = false
	down.position = other
	g._input(down)
	assert(row==[3,0])
	gesture(g,a,a)
	assert(row==[2,0])
	gesture(g,wheel.PLAY.get_center(),wheel.PLAY.get_center())
	assert(b.has("concert"))
	g.state.advance_offline(60.)
	g._process(.01)
	assert(b.echo_scores.size()==1)
	# Leave an old melody unfinished and approach it from the next echo.
	echo_jump(g,wheel.MODE.get_center())
	var note: Vector2 = wheel.socket(w,g,0)
	gesture(g,note,note)
	assert(b.sheets[0][0]==-1)
	echo_jump(g,wheel.NEXT.get_center())
	echo_jump(g,wheel.MODE.get_center())
	assert(b.echo_mode and b.dial==1)
	echo_jump(g,wheel.PREV.get_center())
	assert(not b.echo_mode and b.dial==0 and wheel.notice.contains("outer"))
	gesture(g,wheel.keycap(2).get_center(),wheel.socket(w,g,0))
	echo_jump(g,wheel.MODE.get_center())
	assert(b.echo_mode and b.dial==0 and b.pairs[0]==[2,0])
	print("PASS: direct echo moves, cancellation, swap preview and melody repair")

func inspect_drag(g,line,d):
	var v = line.stars
	var stars = g.state.Beacons.High.Stars
	var j := 4
	var original: float = d.angles[j]
	var landing: Vector2 = v.point(line,g,j,original+stars.travel(d,j))
	var target: Vector2 = v.point(line,g,j,stars.star(0,j))
	assert(Rect2(0,0,1280,800).has_point(landing) and Rect2(0,0,1280,800).has_point(target))
	var down := InputEventMouseButton.new()
	# A drop at the spindle or beyond the dial cancels the edit.
	for invalid in [v.point(line,g,j,0.,0.),target+Vector2(0,-112)]:
		gesture(g,landing,invalid)
		assert(d.angles[j]==original)
	down.position = landing+Vector2(-3,2)
	down.pressed = true
	down.button_index = MOUSE_BUTTON_LEFT
	g._input(down)
	var move := InputEventMouseMotion.new()
	move.button_mask = MOUSE_BUTTON_MASK_LEFT
	move.position = target+Vector2(3,-2)
	move.relative = move.position-landing
	g._input(move)
	g._process(.016)
	assert(v.landing and d.angles[j]==original)
	if DisplayServer.get_name()=="headless":
		down.position = move.position
		down.pressed = false
		g._input(down)
		assert(stars.aligned(d,0,j))
		return
	var basis: Basis = line.groups[12].get_instance_transform(j).basis
	var angle := Vector3.BACK.signed_angle_to(basis.z,Vector3.UP)
	var error := absf(angle_difference(angle+stars.travel(d,j),stars.star(0,j)))
	assert(error<.00001)
	await shot("landing")
	down.position = move.position
	down.pressed = false
	g._input(down)
	assert(stars.aligned(d,0,j))
	assert(absf(angle_difference(d.angles[j],angle))<.00001)
	print("PASS: Starfall off-center drag | first frame error ",rad_to_deg(error)," degrees")
