extends RefCounted
const S = preload("res://score.gd")

func verify(s,v):
	var i := S.count(s)
	if not S.active(s): return
	var w: Dictionary = s.fleet.score
	var n := S.site(s,i)
	var flow := s.Canopy.flow(s,n) as float
	var angle: float = (s.Honey.travel(s)-w.start)*s.Rime.ratio(s)*flow/10.5*(2. if S.quick(s) else 1.)
	assert(absf(angle_difference(v.drums[n].rotor.rotation.y,angle))<.0001)
	assert(v.heard==floori(angle*8./TAU-.5))
	if v.heard>=0:
		var extra := int(w.live.size()==5 and v.heard==8+w.live[4])
		assert(v.voices.size()==S.sheet(s,i).goal[v.heard%8]+extra)

# Check the baked vertices, including the extra pin retained for Duets.
# Every point stays inside the reader circle. Only a tip at a scored
# angle reaches it, so the rim cannot strike early between two beats.
func check_contacts(s,v):
	var readers := {}
	for p in v.castings.base.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		if absf(p.x)<.0001 and absf(p.z-1.45)<.0001:
			readers[roundi(p.y*100.)] = true
	for y in [262,362,462,493]:
		var half := 8 if y==493 else 13
		assert(readers.has(y-half) and readers.has(y+half),str([y,readers]))
	var total := 0
	for drum in v.drums.values():
		var i: int = drum.key[0]
		var sheet := S.sheet(s,i)
		var job: Array = s.fleet.score.log[i]
		var expected := {}
		for k in 3:
			for pin in sheet.bands[k]:
				expected[Vector2i(262+k*100,posmod(pin+job[k],8))] = true
		if job.size()==5: expected[Vector2i(493,job[4])] = true
		var tips := {}
		for part in drum.pins.get_children():
			for p in part.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				var radius := Vector2(p.x,p.z).length()
				assert(radius<=1.45001,str([i,radius]))
				if radius<1.44999: continue
				var at := -atan2(p.x,p.z)*8./TAU-.5
				assert(absf(at-roundf(at))<.0001)
				tips[Vector2i(roundi(p.y*100.),posmod(roundi(at),8))] = true
		assert(tips==expected,str([i,tips,expected]))
		total += tips.size()
	print("PASS: ",total," pin contacts across 28 music boxes")

func continuity(s):
	var stall = s.simulation_copy()
	stall.couplings[4] = 0
	assert(is_inf(S.seconds_per_turn(stall,S.count(stall))))
	stall.advance_offline(300.)
	assert(S.revolutions(stall)==S.revolutions(s))
	if s.fleet.score.queue and S.can_echo(s):
		var extended = s.simulation_copy()
		var goals: Array = S.sheet(s,S.count(s)).goal
		var extra := S.seconds_per_turn(s,S.count(s))
		assert(S.echo(extended,goals.find(goals.min())))
		assert(extended.fleet.score.queue==s.fleet.score.queue)
		extended.advance_offline(extra)
		assert(not S.can_echo(extended) and S.revolutions(extended)>=1.)
		extended.advance_offline(230.)
		assert(S.count(extended)==2 and S.reward(extended)==37)
	var reward = s.simulation_copy()
	var before: float = reward.yield_per_turn()
	var gain: float = reward.North.trade_gain(reward,28)
	reward.fleet.score.reward += 28
	assert(gain>0 and is_equal_approx(gain,reward.yield_per_turn()-before))
	var a = s.simulation_copy()
	var b = s.simulation_copy()
	if OS.get_environment("NORTH_SAVE_TEST")=="1":
		assert(s.save_game()==OK)
		a.restore(0.)
		assert(a.fleet.score==s.fleet.score)
	a.advance_offline(230.)
	for j in 460: b.advance(.5)
	assert(S.count(a)==2 and a.fleet.score==b.fleet.score and is_equal_approx(a.brass,b.brass))

# Record the final performance at real speed with the exact sample cues
# used by the live audio player, including silent beats and chords.
func record(t,v,s,folder: String):
	var g = t.game
	DirAccess.make_dir_recursive_absolute(folder)
	var events = FileAccess.open(folder.path_join("notes.csv"),FileAccess.WRITE)
	var at := 0
	var previous: int = v.heard
	var n := S.site(s,S.SIZE-1)
	var center: Vector3 = v.drums[n].body.global_position+Vector3.UP*4.1
	var zoom: float = g.zoom
	var yaw: float = g.yaw
	g.hud.hide()
	while S.active(s) and at<2400:
		t.wait_for_drive(1./24.)
		verify(s,v)
		if S.active(s) and v.heard>previous:
			previous = v.heard
			for note in v.voices: events.store_line("%d,%d"%[at,note])
		g.zoom = 11.
		g.yaw = .13*sin(S.revolutions(s)*TAU)
		g.update_camera(center,.38)
		await RenderingServer.frame_post_draw
		var image: Image = t.root.get_texture().get_image()
		assert(image.save_jpg(folder.path_join("%04d.jpg"%at),.94)==OK)
		at += 1
	events.close()
	g.hud.show()
	g.yaw = yaw
	g.zoom = zoom
	g.update_camera()

# Inspect an actual return turn, including a disconnected drive before
# the harmony note. Keep this separate from the timed campaign.
func reader(t,v,s):
	var g = t.game
	var n := S.site(s,S.SIZE-1)
	var drum: Dictionary = v.drums[n]
	var center: Vector3 = drum.body.global_position+Vector3.UP*4.36+Vector3.BACK*1.45
	var zoom: float = g.zoom
	var yaw: float = g.yaw
	g.hud.hide()
	var echo: int = 8+s.fleet.score.live[4]
	var held := false
	var target := 0
	var marks := [-.27,0.,.27]
	for frame in 1800:
		t.wait_for_drive(1./30.)
		verify(s,v)
		var offset := S.revolutions(s)*8.-.5-echo
		if not held and offset>=-.35:
			var slot: int = s.couplings[4]
			var angle: float = drum.rotor.rotation.y
			var beat: int = v.heard
			s.couplings[4] = 0
			for k in 12:
				t.wait_for_drive(.1)
				assert(angle==drum.rotor.rotation.y and v.heard==beat)
			s.couplings[4] = slot
			held = true
		if offset<marks[target]: continue
		if target==1: assert(v.heard==echo and offset<.05)
		if t.output:
			g.zoom = 3.5
			g.yaw = 1.15
			g.update_camera(center,.19)
			for j in 2: await RenderingServer.frame_post_draw
			var image: Image = t.root.get_texture().get_image()
			assert(image.save_png(t.output.path_join("reader-%d.png"%target))==OK)
		target += 1
		if target==marks.size(): break
	assert(held and target==3)
	g.hud.show()
	g.yaw = yaw
	g.zoom = zoom
	g.update_camera()
	print("PASS: harmony beat ",echo," after drive disconnect")

var decisions := 0

func decide(t):
	decisions += 1
	t.wait_for_drive(t.decision)

var accents := 0
var verified := false

func pluck(t,v,s):
	if not S.quick(s) or s.fleet.score.has("reed") or (S.booked(s) and S.revolutions(s)<.1): return
	var g = t.game
	var i := S.count(s)
	t.settle()
	if S.count(s)!=i: return
	var row := -1
	var beat := -1
	for k in S.sheet(s,i).bands.size():
		var next := S.next_pin(s,k)
		if next>beat:
			beat = next
			row = k
	if row<0: return
	var p: Vector2 = v.reader(g,row)
	assert(v.row_at(g,p)==row,str([i,row,p]))
	var old := S.revolutions(s)
	var before := S.reward(s)
	var live: Array = s.fleet.score.live.duplicate()
	if not accents:
		assert(not S.accent(s,i-1,row))
		await t.capture("ready")
		t.pull(p,p+Vector2(99,0))
		assert(not s.fleet.score.has("reed"))
		t.pull(p,p)
		assert(s.fleet.score.reed==[row,beat])
		t.pull(p,p)
		assert(not s.fleet.score.has("reed"))
	t.pull(p,p)
	assert(s.fleet.score.reed==[row,beat],str([i,row,beat,p]))
	assert(S.revolutions(s)==old and S.reward(s)==before and s.fleet.score.live==live)
	if i==28: await t.capture("chord")
	if not accents:
		await t.capture("armed")
		var idle = s.simulation_copy()
		idle.couplings[4] = 0
		idle.advance_offline(90.)
		assert(not S.struck(idle) and S.revolutions(idle)==old)
		var saved = s.simulation_copy()
		if OS.get_environment("NORTH_SAVE_TEST")=="1":
			assert(s.save_game()==OK)
			saved.restore(0.)
			assert(saved.fleet.score==s.fleet.score)
		var plain = s.simulation_copy()
		plain.fleet.score.erase("reed")
		plain.advance_offline(300.)
		saved.advance_offline(300.)
		assert(saved.fleet.score.log==plain.fleet.score.log and S.reward(saved)==S.reward(plain)+S.ACCENT)
		for step in 1000:
			if S.struck(s): break
			t.wait_for_drive(.04)
		assert(S.struck(s) and v.accent_note==row*2+(i/28)%2 and v.accent_note in v.voices)
		assert(not S.accent(s,i,row) and S.reward(s)==before)
		assert(g.sounds[12+row].pitch_scale==.5 and g.sounds[12+row].stream==g.STARTER_NOTES[v.accent_note])
		await t.capture("strike")
		verified = true
	accents += 1

func play(t):
	var g = t.game
	var s = g.state
	var line = t.map.sunline
	var v = line.score
	var start: float = t.elapsed
	var quartets := "--quartets" in OS.get_cmdline_user_args()
	var encore: bool = quartets or (t.decision!=1. and not t.fieldwork)
	t.key(KEY_3)
	t.settle()
	assert(line.close==-9 and S.open(s))
	await t.capture("score-open")
	var arrangements := 0
	var bass := "--bass" in OS.get_cmdline_user_args()
	if bass: s.muted = false
	for i in S.SIZE:
		if quartets and i>=4 and i%4: continue
		if quartets and i==4:
			t.key(KEY_9)
			await t.capture("choir-goals")
			t.key(KEY_9)
		var p := S.sheet(s,i)
		assert(S.index(s)==i and not S.send(s,1))
		var plan := S.solve(p,[0,0,0])
		assert(plan)
		if i==0:
			t.pull(v.HINT.get_center(),v.HINT.get_center())
			assert(v.hint)
		for k in p.bands.size():
			if plan[k]==0: continue
			decide(t)
			var delta := posmod(plan[k]+4,8)-4
			var j := 4 if delta<0 else 2
			if i==2 and not encore:
				# Completing the current song must not cancel a drag on the next.
				t.click(v.slot(k,j),true,false)
				for step in 100:
					if not S.active(s): break
					t.wait_for_drive(1.)
				assert(line.held==50+k and S.count(s)==i)
				t.move_to(v.slot(k,j+delta))
				t.click(v.slot(k,j+delta),false,false)
				t.wait_for_drive(.01)
			else: t.pull(v.slot(k,j),v.slot(k,j+delta))
			assert(S.draft(s)[k]==plan[k],str([i,k,plan,S.draft(s)]))
		decide(t)
		if i in [2,35,91]: await t.capture("score-%d"%i)
		if quartets and i>=4:
			assert(S.can_arrange(s))
			var control: Vector2 = v.CONDUCT.get_center()
			var funds: float = s.brass
			var already := int(S.active(s))
			if i==4:
				assert(not S.quick(s))
				await t.capture("quartet-lead")
				var poor = s.simulation_copy()
				poor.brass = S.PRICE*4.-1.
				assert(not S.arrange(poor) and poor.fleet.score==s.fleet.score)
			t.pull(control,control)
			arrangements += 1
			assert(S.booked(s)==3+already and not S.arrange(s))
			assert(is_equal_approx(funds-s.brass,4.*S.PRICE))
			if i==4:
				await t.capture("quartet-booked")
				var copy = s.simulation_copy()
				assert(S.dismiss(copy) and not S.dismiss(copy))
				assert(copy.brass==s.brass+S.booked(s)*S.PRICE and S.active(copy))
				if OS.get_environment("NORTH_SAVE_TEST")=="1":
					assert(s.save_game()==OK)
					copy.restore(0.)
					assert(copy.fleet.score==s.fleet.score)
					copy.advance_offline(400.)
					assert(S.count(copy)==i+4 and not S.active(copy))
			for step in 400:
				if bass: await pluck(t,v,s)
				if not S.booked(s): break
				t.wait_for_drive(1.)
				verify(s,v)
			assert(S.count(s)==i+3 and S.quick(s))
			if i==4:
				await t.capture("quartet-fast")
				assert(not S.dismiss(s))
			continue
		var live_choice := encore and i%2==0
		var button: Vector2 = (v.TWICE if encore and not live_choice else v.ONCE).get_center()
		var predicted := S.seconds_per_turn(s,i)
		t.pull(button,button)
		assert(S.active(s) and S.index(s)+int(not s.fleet.score.queue.is_empty())==i+1,str([i,s.brass,v.hint]))
		if i==1: continuity(s)
		for step in 200:
			if not s.fleet.score.queue: break
			t.wait_for_drive(1.)
			verify(s,v)
		if g.flight and g.flight.is_running(): t.settle()
		assert(is_equal_approx(predicted,S.seconds_per_turn(s,i)))
		if i==0:
			var timing = s.simulation_copy()
			var elapsed := 0.
			while S.active(timing) and elapsed<180.:
				timing.advance(.25)
				elapsed += .25
			assert(absf(predicted-elapsed)<1.,str([predicted,elapsed]))
		if encore:
			assert(S.can_echo(s))
			var goals: Array = p.goal
			if goals.min()!=goals.max(): assert(not S.echo(s,goals.find(goals.max())))
			var point: Vector2 = v.beat_point(goals.find(goals.min()))
			decide(t)
			if i==0: await t.capture("score-live")
			if i==90: await t.capture("score-echo")
			if i==1: await t.capture("score-encore")
			var before := S.revolutions(s)
			var paid := S.reward(s)
			assert(s.fleet.score.live[3]==(1 if live_choice else 2))
			t.pull(point,point)
			assert(s.fleet.score.live.size()==5 and not S.can_echo(s))
			assert(s.fleet.score.live[3]==2 and not S.echo(s,0))
			assert(S.reward(s)==paid and S.revolutions(s)==before)
			if i==90: await t.capture("score-extended")
		if i==45:
			t.key(KEY_F1)
			await t.capture("score-help")
			t.key(KEY_F1)
	if encore and "--reader" in OS.get_cmdline_user_args(): await reader(t,v,s)
	var folder := OS.get_environment("SCORE_FRAMES")
	if folder: await record(t,v,s,folder)
	for j in 200:
		if not S.active(s): break
		t.wait_for_drive(1.)
		verify(s,v)
	assert(S.count(s)==S.SIZE and not S.editable(s))
	if quartets:
		assert(arrangements==27 and S.reward(s)==4*28+108*9+S.ACCENT*accents)
		if bass:
			assert(accents>=90 and verified)
			print("PASS: Bass contacts ",accents," | +",S.ACCENT*accents," trade")
		for i in S.SIZE:
			var p := S.sheet(s,i)
			assert(S.notes(p,s.fleet.score.log[i])==p.goal)
		print("PASS: 31 lead scores, 81 automatic followers")
	else: assert(S.reward(s)==S.SIZE*(28 if encore else 9))
	assert(v.drums.size()==28)
	check_contacts(s,v)
	for n in v.drums: assert(v.drums[n].tiers==4)
	await t.capture("score-done")
	t.key(KEY_V)
	t.settle()
	await t.capture("score-survey")
	if t.output: print("Rain Choir survey | ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)," draws | ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)," primitives")
	t.key(KEY_ESCAPE)
	t.settle()
	print("Music timing | score | %d decisions | %.2f s choosing | %.2f s outside choices"%[decisions,decisions*t.decision,t.elapsed-start-decisions*t.decision])
	print("PASS: Rain Choir | %.2f seconds | %.2f cumulative | %d trade"%[t.elapsed-start,t.crown+t.elapsed,S.reward(s)])
