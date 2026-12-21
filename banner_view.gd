extends RefCounted
const M = preload("res://banner.gd")
const B = preload("res://skybridge.gd")
const ENTRY := Rect2(472,582,336,66)
const BACK := Rect2(65,126,174,47)
var song := preload("res://song_view.gd").new()
var inside := false
const PUNCH := Rect2(1083,559,156,108)
var armed := false
var held := -1
var draft := 0
var editing := -1
var seen := -1
var note := ""

func index(s) -> int:
	if song.inside: return song.index(s)
	return mini(B.LINKS-1,M.count(s)/4)

func point(d,line,v,g,k: int) -> Vector2:
	var pair := B.ends(index(g.state))
	var y: float = 14.+.67*(line.street(pair.x)%2)
	return g.screen_point(v.root.to_global(d.origin(line,v,pair[k])+Vector3.UP*y))

func card(k: int) -> Rect2:
	return Rect2(213+123*k,559,116,108)

func prepare(s):
	var n := M.count(s)+int(M.active(s))
	if editing==n: return
	editing = n
	armed = false
	draft = M.draft(s)

func travel(g):
	g.north.view_rail(g,-13)
	g.survey.arrive(g)

func enter(g):
	if not M.open(g.state): return
	inside = true
	song.inside = false
	held = -1
	note = ""
	editing = -1
	seen = M.count(g.state)
	prepare(g.state)
	travel(g)

func tick(g):
	if song.inside: return song.tick(g)
	var n := M.count(g.state)
	if seen==n: return
	seen = n
	prepare(g.state)
	g.play_sound(g.FINISH if n%4==0 else g.SEAT,-10.)
	if n%4==0 and n<M.SIZE: g.north.sunline.line.bridge.handoff(g,n/4-1,n/4)

func press(d,line,v,g,p: Vector2):
	if song.inside: return song.press(d,line,v,g,p)
	held = -1
	note = ""
	if BACK.has_point(p):
		held = 9
		return
	if editing>=M.SIZE:
		if song.ENTRY.has_point(p): held = 10
		return
	if PUNCH.has_point(p) and M.can_fit(g.state):
		held = 11
		return
	for k in 7:
		if card(k).has_point(p): held = k
	if not M.active(g.state):
		for k in 2:
			if p.distance_to(point(d,line,v,g,k))<70.: held = 7+k

func release(d,line,v,g,p: Vector2):
	if song.inside: return song.release(d,line,v,g,p)
	var pick := held
	held = -1
	if pick==11 or armed:
		if pick==11 and PUNCH.has_point(p):
			armed = not armed
			return
		armed = false
		if (pick==11 or pick in range(7)) and Rect2(213,559,854,108).has_point(p) and M.fit(g.state):
			draft = M.draft(g.state)
			g.play_sound(g.SEAT,-9.)
			g.save()
			return
		if pick==11: return
	if pick==10 and song.ENTRY.has_point(p): return song.entry(g)
	if pick==9 and BACK.has_point(p):
		inside = false
		travel(g)
		return
	if pick in range(7) and card(pick).has_point(p) and editing<M.SIZE:
		if not M.flip(g.state,pick): return
		draft = M.draft(g.state)
		g.play_sound(g.LATCH,-15.)
		return
	var s = g.state
	if pick not in [7,8] or M.active(s): return
	var side := M.count(s)%2
	if pick!=7+side or p.distance_to(point(d,line,v,g,1-side))>70.:
		note = "Pull the gold spindle to the teal spindle"
	elif M.launch(s,draft):
		g.play_sound(g.SEAT,-9.)
		prepare(s)
		g.save()
	else: note = "Finish the other job first" if s.Post.busy(s) else "Need 300M brass"

func diamond(h,p: Vector2,lit: bool,r: float):
	var color = h.GOLD if lit else h.MINT
	for j in 4:
		var a := Vector2.UP.rotated(j*PI*.5)
		var b := a.rotated(PI*.5)
		h.draw_line(p+a*r,p+b*r,color,3.,true)
	if lit: h.draw_circle(p,r*.39,color,true,-1.,true)

func overlay(d,line,v,h) -> Array:
	if song.inside: return song.overlay(d,line,v,h)
	var g = h.game
	var s = g.state
	var count := M.count(s)
	var pair := B.ends(index(s))
	var title := "Banner Looms   •   %d / 132 bands   •   +%d trade"%[count,M.reward(s)]
	h.panel(65,126,174,47,h.INK,h.EDGE,12)
	h.label(65,157,"Lantern Freight",16,h.WHITE,true,174)
	h.panel(250,110,780,85,h.INK,h.EDGE,14)
	h.label(250,144,"%s    ↔    %s"%[g.survey.PLACE[pair.x],g.survey.PLACE[pair.y]],21,h.GOLD,true,780)
	var live := M.active(s)
	var tip := "Pull gold to teal   •   300M brass"
	var task := "Band %d of 4   •   Pull the shuttle across"%[1+count%4]
	if count==M.SIZE:
		h.panel(472,582,336,66,h.GOLD,d.INK,14)
		h.label(472,624,"Songlines   •   %d / 33"%(song.S.count(s)/3),20,d.INK,true,336)
		h.label(250,174,"All 33 banners fly above the streets",17,h.WHITE,false,780)
		return [title,"V   •   See the whole line"]
	if live:
		var rate: float = s.Honey.rpm(s)*TAU/60.*s.fleet.banner.live.rate
		task = "Weaving %d of 4   •   %d%%   •   %.2f m/s   •   %.1f N·m on line"%[1+count%4,int(100*M.progress(s)),rate,s.North.cam_load(s)]
		tip = "Set the next band while the shuttle moves" if editing<M.SIZE else "Weaving the last band"
		var b: Dictionary = d.links[index(s)]
		if b.has("loom") and b.loom.shuttle:
			var spot: Vector2 = g.screen_point(b.loom.clamp.global_position)
			var q := spot-Vector2(0,47)
			var sign := -1. if count%2 else 1.
			h.draw_line(spot,q,h.GOLD,2.,true)
			h.draw_circle(q,20.,h.INK,true,-1.,true)
			h.draw_circle(q,19.,h.GOLD,false,2.,true)
			for dy in [-8.,8.]:
				h.draw_line(q+Vector2(-4*sign,dy),q+Vector2(5*sign,0),h.GOLD,3.,true)
		if rate<=.001: tip = "Drive stopped   •   Try Reduction"
	else:
		for k in 2:
			var p := point(d,line,v,g,k)
			h.draw_circle(p,52.,d.INK,false,9.,true)
			h.draw_circle(p,52.,h.GOLD if count%2==k else h.MINT,false,4.,true)
		if held in [7,8]: h.draw_line(point(d,line,v,g,held-7),h.mouse,h.GOLD,4.,true)
	h.label(250,174,task,17,h.WHITE,false,780)
	if editing<M.SIZE:
		var goal := M.target(editing)
		var stock := M.stock(s)
		var fitted := M.programmed(s,editing)
		var ready := M.can_fit(s)
		var placing := armed or held==11
		if stock or fitted:
			var edge: Color = h.MINT if fitted else h.GOLD if ready else h.EDGE
			h.panel(PUNCH.position.x,559,156,108,h.INK,edge,13)
			h.label(1083,586,"Fitted  •  %d left"%stock if fitted else "%d cards"%stock if stock!=1 else "1 card",17,h.WHITE,true,156)
			var p: Vector2 = h.mouse if held==11 else PUNCH.get_center()
			h.panel(p.x-48,p.y-14,96,28,h.GOLD if ready else h.MINT,d.INK,5)
			for k in 7:
				h.draw_circle(p+Vector2(12*(k-3),-5 if goal&(1<<k) else 5),3.5,d.INK,true)
			var action := "Auto pattern" if fitted else "Set bands 2–4" if ready else "After band 1" if editing%4==0 else "Next loom"
			h.label(1083,651,action,15,h.WHITE,false,156)
			if ready: tip = "Tap a thread to fit   •   Tap card to cancel" if placing else "Drag a card onto the keys to set bands 2–4"
			if fitted and live: tip = "Card sets the pattern   •   Pull again when the shuttle lands"
		var info := "Tap a key to flip its diamond" if editing<8 else "Flip key + right" if editing<40 else "Flip key + neighbours"
		var matches := 7-M.bits(draft^goal)
		if placing: info = "Fit one card to match bands 2–4"
		elif matches==7: info = "Exact match   •   +40 bonus"
		elif live and editing%4==0: info = "Next banner   •   "+info
		h.panel(213,507,854,45,h.INK,h.EDGE,12)
		var payout := M.bonus(editing,draft)
		h.label(213,536,"%s  •  %d/7  •  +%d trade  •  %s in Overdrive"%[info,matches,payout,h.trade_yield(s.North.overdrive_unit(s),payout)],17,h.WHITE,false,854)
		h.panel(86,559,119,108,h.INK,h.EDGE,12)
		h.label(86,592,"Target",16,h.WHITE,false,119)
		h.label(86,645,"Next" if live else "Thread",16,h.GOLD,false,119)
		for k in 7:
			var r := card(k)
			var p := r.get_center()
			var mask := 1<<k
			var lit := placing or (not fitted and held in range(7) and M.toggle(editing,held)&mask!=0)
			var edge = h.GOLD if lit else h.MINT if (draft^goal)&mask==0 else h.EDGE
			h.panel(r.position.x,559,116,108,h.INK,edge,13)
			diamond(h,p-Vector2(0,27),goal&mask!=0,12.)
			diamond(h,p+Vector2(0,23),draft&mask!=0,20.)
			h.draw_line(p-Vector2(39,4),p+Vector2(39,-4),h.EDGE,1.)
	return [title,note if note else tip]
