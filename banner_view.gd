extends RefCounted
const M = preload("res://banner.gd")
const B = preload("res://skybridge.gd")
const ENTRY := Rect2(472,582,336,66)
const BACK := Rect2(65,126,174,47)
var song := preload("res://song_view.gd").new()
var inside := false
const GUIDE := Rect2(86,507,119,45)
const PUNCH := Rect2(1083,559,156,108)
var armed := false
var held := -1
var draft := 0
var editing := -1
var seen := -1
var note := ""
var exact := 0
var raised := false

# Slide across this strip to compare positions before dropping the comb.
func comb_key(p: Vector2) -> int:
	if exact<M.COMB_AT or held not in range(7) or armed: return -1
	if not Rect2(213,398,854,161).has_point(p): return -1
	return int((p.x-213)/123)

func sweep(p: Vector2):
	if comb_key(p)>=0: raised = true

func guide_key(s) -> int:
	if exact<M.GUIDE_AT or editing>=M.SIZE or not M.guided(s): return -1
	if M.active(s) and M.progress(s)<.5: return -1
	return M.align(editing,draft)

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
	exact = M.training(s)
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
	raised = false
	note = ""
	if BACK.has_point(p):
		held = 9
		return
	if editing>=M.SIZE:
		if song.ENTRY.has_point(p): held = 10
		return
	if GUIDE.has_point(p) and exact>=M.GUIDE_AT:
		held = 12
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
	var comb := comb_key(p)
	held = -1
	if raised and comb<0: return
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
	if pick==12 and GUIDE.has_point(p) and M.toggle_guide(g.state):
		g.play_sound(g.LATCH,-15.)
		g.save()
		return
	if pick==10 and song.ENTRY.has_point(p): return song.entry(g)
	if pick==9 and BACK.has_point(p):
		inside = false
		travel(g)
		return
	if pick in range(7) and (comb>=0 or card(pick).has_point(p)) and editing<M.SIZE:
		if not M.flip(g.state,comb if comb>=0 else pick,comb>=0): return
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
		var key := -1 if fitted else comb_key(g.north.pointer)
		var comb := key>=0
		var preview := draft^M.stroke(editing,key) if comb else draft
		var matches := 7-M.bits(preview^goal)
		var guide := guide_key(s) if held==-1 and not placing else -1
		if exact>=M.GUIDE_AT:
			var ink: Color = h.MINT if M.guided(s) else h.FAINT
			h.panel(86,507,119,45,h.INK,ink,12)
			h.label(86,536,"Guide on" if M.guided(s) else "Guide off",16,ink,true,119)
		if exact<M.GUIDE_AT:
			var learning := exact<M.COMB_AT
			var tool := "comb" if learning else "guide"
			title = "Banner Looms   •   %d / %d exact bands unlock the %s   •   +%d trade"%[exact,M.COMB_AT if learning else M.GUIDE_AT,tool,M.reward(s)]
		if not fitted and not placing and (not live or s.Honey.rpm(s)>.001):
			if live and matches==7:
				tip = "Next pattern set   •   Pull gold to teal when the shuttle lands"
			elif guide>=0:
				tip = "Pull the marked key up for a match   •   Tap Guide to hide hints"
			elif exact>=M.COMB_AT and matches!=7:
				if exact>=M.GUIDE_AT and M.guided(s) and live and M.progress(s)<.5:
					tip = "Pull a key up for the comb   •   The guide checks at halfway"
				elif not ready or exact==M.COMB_AT:
					tip = "Pull a key up to try the comb   •   Tap to flip individual threads"
		if raised and held in range(7) and not comb:
			tip = "Release to cancel   •   Move back onto the strip to try another position"
		if placing: info = "Fit one card to match bands 2–4"
		elif comb:
			info = "Comb preview" if matches<7 else "Exact comb   •   +40 bonus"
			tip = "Slide sideways to compare   •   Release to set   •   Return to the keys to cancel"
		elif matches==7: info = "Exact match   •   +40 bonus"
		elif live and editing%4==0: info = "Next banner   •   "+info
		h.panel(213,507,854,45,h.INK,h.EDGE,12)
		var payout := M.bonus(editing,preview)
		h.label(213,536,"%s  •  %d/7  •  +%d trade  •  %s in Overdrive"%[info,matches,payout,h.trade_yield(s.North.overdrive_unit(s),payout)],17,h.WHITE,false,854)
		h.panel(86,559,119,108,h.INK,h.EDGE,12)
		h.label(86,592,"Target",16,h.WHITE,false,119)
		h.label(86,645,"Preview" if comb else "Next" if live else "Thread",16,h.GOLD,false,119)
		var teeth := M.teeth(editing,key) if comb else 0
		if not fitted and exact>=M.COMB_AT and held in range(7) and not placing:
			h.panel(213,398,854,102,h.INK,h.MINT if comb else h.EDGE,12)
			h.label(213,425,"Comb   •   Slide to align" if comb else "Pull into this strip for the comb",16,h.WHITE,true,854)
			h.draw_line(Vector2(271,450),Vector2(1009,450),h.EDGE,5.,true)
			for j in 7:
				var x := card(j).get_center().x
				var engaged := teeth&(1<<j)
				var color: Color = h.GOLD if engaged else h.EDGE
				h.draw_line(Vector2(x,450),Vector2(x,486 if engaged else 464),color,7.,true)
				h.draw_circle(Vector2(x,450),9.,color,true,-1.,true)
				if j==key: h.ring(Vector2(x,450),15,h.MINT)
		for k in 7:
			var r := card(k)
			var p := r.get_center()
			var mask := 1<<k
			var lit := placing or (not fitted and held in range(7) and M.toggle(editing,held)&mask!=0)
			if comb: lit = (preview^draft)&mask!=0
			var edge = h.GOLD if lit else h.MINT if (preview^goal)&mask==0 else h.EDGE
			if guide==k: edge = h.GOLD
			h.panel(r.position.x,559,116,108,h.INK,edge,13)
			if guide==k:
				var x := p.x+41
				h.draw_line(Vector2(x,640),Vector2(x,589),h.GOLD,3.,true)
				for side in [-1,1]:
					h.draw_line(Vector2(x,587),Vector2(x+8*side,599),h.GOLD,3.,true)
			diamond(h,p-Vector2(0,27),goal&mask!=0,12.)
			diamond(h,p+Vector2(0,23),preview&mask!=0,20.)
			if comb and (preview^goal)&mask==0: h.draw_circle(p+Vector2(43,34),4.,h.MINT,true,-1.,true)
			h.draw_line(p-Vector2(39,4),p+Vector2(39,-4),h.EDGE,1.)
	if live and s.Honey.rpm(s)<=.001: tip = "Drive stopped   •   Try Reduction"
	return [title,note if note else tip]
