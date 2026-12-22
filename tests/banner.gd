extends RefCounted
const M = preload("res://banner.gd")
const Policy = preload("res://tests/banner_model.gd")

var strokes := 0
var punches := 0
var individual := 0

func arrange(t,f,n: int):
	var s = t.game.state
	if "--comb" in OS.get_cmdline_user_args():
		if M.programmed(s,n):
			assert(f.draft==M.target(n))
			return
		var guided: bool = f.exact>=M.GUIDE_AT and "--guide" in OS.get_cmdline_user_args()
		if guided:
			assert(f.guide_key(s)<0)
			for step in 40:
				if M.progress(s)>=.5: break
				t.wait_for_drive(2.)
			assert(M.active(s) and M.progress(s)>=.5 and f.guide_key(s)>=0)
			if n==17:
				await t.capture("guide")
				if OS.get_environment("NORTH_SHOTS"):
					var button: Vector2 = f.GUIDE.get_center()
					t.pull(button,button)
					assert(f.guide_key(s)<0)
					t.pull(button,button)
					assert(f.guide_key(s)>=0)
		if M.can_fit(s) and n>=65:
			t.wait_for_drive(t.decision)
			var cards := M.stock(s)
			if not punches: await t.capture("comb-card")
			t.pull(f.PUNCH.get_center(),f.card(3).get_center())
			assert(M.programmed(s,n) and M.stock(s)==cards-1 and f.draft==M.target(n))
			punches += 1
			return
		if M.training(s)>=M.COMB_AT:
			var before: int = f.draft
			var key := -1
			for k in 7:
				if before^M.stroke(n,k)==M.target(n):
					key = k
					break
			assert(key>=0,str([n,before]))
			if guided: assert(f.guide_key(s)==key)
			var src: Vector2 = f.card(key).get_center()
			var end := Vector2(src.x,449)
			if not strokes and OS.get_environment("NORTH_SHOTS"):
				t.pull(src,Vector2(20,360))
				assert(f.draft==before)
				t.click(src,true,false)
				t.move_to(end)
				t.move_to(src)
				t.click(src,false,false)
				assert(f.raised and f.draft==before)
				await t.capture("comb-ready")
			t.click(src,true,false)
			t.move_to(Vector2(f.card((key+1)%7).get_center().x,449))
			if not strokes: await t.capture("comb-slide")
			t.move_to(end)
			t.wait_for_drive(t.decision)
			assert(f.draft==before and f.comb_key(end)==key)
			if not strokes or n in [41,64,117]: await t.capture("comb-"+str(n))
			t.click(end,false,false)
			assert(f.draft==M.target(n) and M.draft(s)==f.draft,str([n,f.draft,M.target(n)]))
			strokes += 1
			return
	for k in Policy.solve(n,f.draft):
		t.wait_for_drive(t.decision)
		# A pass can end during the decision. The headless driver advances
		# simulation time manually, so finish the camera tween before using
		# the key that was hidden during the crossing.
		if t.map.sunline.line.bridge.crossing(t.game): t.settle()
		var p: Vector2 = f.card(k).get_center()
		t.pull(p,p)
		individual += 1
	assert(f.draft==M.target(n),str([n,f.draft]))

func play(t):
	var g = t.game
	var s = g.state
	var v = t.map.sunline
	var line = v.line
	var d = line.bridge
	var f = d.freight.banner
	var start: float = t.elapsed
	t.key(KEY_COMMA)
	t.settle()
	for button in [v.wire.post.ENTRY,line.ENTRY,d.ENTRY,d.freight.ENTRY,f.ENTRY]:
		t.pull(button.get_center(),button.get_center())
		t.settle()
	assert(f.inside)
	var stock := M.stock(s)
	await arrange(t,f,0)
	for n in M.SIZE:
		t.wait_for_drive(t.decision)
		var a: Vector2 = f.point(d,line,v,g,n%2)
		var b: Vector2 = f.point(d,line,v,g,1-n%2)
		t.pull(a,b)
		assert(M.active(s),str([n,f.note]))
		if n+1<M.SIZE: await arrange(t,f,n+1)
		if n in [0,10,41,70,131]: await t.capture("banner-"+str(n))
		for step in 120:
			if not M.active(s): break
			t.wait_for_drive(2. if M.progress(s)<.8 else .5)
		assert(M.count(s)==n+1 and M.reward(s)==110*(n+1))
		t.settle()
	if "--comb" in OS.get_cmdline_user_args():
		assert(punches==stock and strokes+3*punches==M.SIZE-9)
		assert(M.stock(s)==0)
	print("Banner hands | taps ",individual," | comb ",strokes," | cards ",punches," | gestures ",t.gaps.size())
	await t.capture("banners-done")
	t.key(KEY_ESCAPE)
	t.settle()
	print("PASS: Banner Looms | %.2f seconds | %.2f cumulative | %d trade"%[t.elapsed-start,t.elapsed+t.crown,M.reward(s)])
