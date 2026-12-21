extends RefCounted
const P = preload("res://post.gd")
const M = P.Music
const Score = M.Score
const Planner = preload("res://bell_planner.gd")
const RESTORE := Rect2(766,106,178,44)
const REVISE := Rect2(958,106,226,44)
const LETTERS := "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
const NOTES := [
	preload("res://audio/sky_bell0.wav"),
	preload("res://audio/sky_bell1.wav"),
	preload("res://audio/sky_bell2.wav"),
	preload("res://audio/sky_bell3.wav"),
	preload("res://audio/sky_bell4.wav"),
	preload("res://audio/sky_bell5.wav"),
]
const GOLD := Color("ffd07c")
const INK := Color("0a1c30")
const MINT := Color("64f1d9")
const RIDE := Rect2(756,640,175,46)
const BACK := Rect2(88,640,168,46)
const ENTRY := Rect2(274,640,217,46)
const COMPOSE := Rect2(754,106,195,44)
var composing := false
var retry := -1
var opened := false
var beat := 0
var order := []
var heard := -1
var message := ""
var cache_key := []
var matches := []
var available := []
var lifted := []
var planner
var goal := ""
var estimate := ""
var suggestion := []
var solution := []
var exact_goal := false
var repair := []
var undo_lift := []
var possible := 0
var replacements := 0
var line_count := 0
var goals := []
var prior := 0

func movement_button(m: int) -> Rect2:
	return Rect2(109+361*m,187,340,414)

func setup(s):
	planner = Planner.new()
	planner.build(s)
	solution = planner.plan([])
	exact_goal = planner.exact
	undo_lift = []
	goal = ("Minimum" if planner.exact else "Plan")+" %d"%solution.size()
	update_plan(s)

func update_plan(s):
	cache_key = []
	suggestion = []
	var m := M.movement(s)
	var lines := Score.sheet(s,m).duplicate()
	line_count = lines.size()
	repair = Planner.repair(lines,solution,Score.best(s,m)) if not lifted and not order else []
	for i in range(line_count-1,-1,-1):
		if i in lifted: lines.remove_at(i)
	if order: lines.append(order)
	var plan: Array = planner.plan(lines)
	replacements = plan.size()
	var trips := lines.size()+replacements
	possible = Score.gain(s,m,trips)
	estimate = ("Target" if planner.exact else "Plan")+" %d trips"%trips
	if possible: estimate += "   +%d trade"%possible
	elif lifted: estimate += "   No gain"
	if plan: suggestion = plan[0]

func open_score(s,m: int):
	if not Score.begin(s,m): return
	lifted = []
	beat = 0
	order = []
	setup(s)


func enter(s):
	opened = true
	composing = false
	retry = -1
	beat = 0
	order = []
	message = ""
	heard = M.strikes(s)
	goals.clear()
	cache_key = []
	lifted = []
	planner = null
	if Score.editing(s):
		prior = M.reward(s)
		Score.refresh(s)
		setup(s)

func tick(g):
	var s = g.state
	if composing and not M.playing(s): composing = false
	if Score.editing(s) and not P.active(s) and line_count!=Score.sheet(s,M.movement(s)).size():
		update_plan(s)
		if M.reward(s)>prior: message = "New record   •   +%d trade   •   %d trips"%[M.reward(s)-prior,line_count]
	if M.strikes(s)>heard:
		var w: Dictionary = s.fleet.post
		g.play_chime(w.last_note,NOTES[w.last_note],-2.)
		message = ""
	heard = M.strikes(s)

func slot(i: int) -> Rect2:
	return Rect2(329+67*i,640,57,46)

func point(v,g,n: int) -> Vector2:
	var center: Vector2 = v.wire.point(v,g,n)
	center.y = 392.+(center.y-399.)*.965
	return center

func release(v,g,p: Vector2,d):
	var s = g.state
	message = ""
	var editing := Score.editing(s)
	if M.count(s)==M.SIZE and not editing and not M.playing(s) and not d.riding:
		if BACK.has_point(p): opened = false
		if v.line.ENTRY.has_point(p):
			v.line.enter(v,g)
			return
		for m in 3:
			if movement_button(m).has_point(p):
				open_score(s,m)
				g.save()
		return
	if d.SHIFT.has_point(p):
		if M.playing(s): P.shift(s)
		d.fast = not d.fast
		g.play_sound(g.SEAT,-12.)
		g.save()
		return
	if editing and not d.riding and not M.playing(s) and RIDE.has_point(p) and undo_lift:
		s.fleet.post.sheets[M.movement(s)] = undo_lift
		undo_lift = []
		lifted.clear()
		order = []
		retry = -1
		update_plan(s)
		g.save()
		message = "Last lift undone"
		return
	if d.riding or RIDE.has_point(p):
		d.riding = not d.riding
		g.north.view_rail(g,-10)
		return
	if BACK.has_point(p):
		if editing and Score.leave(s):
			enter(s)
			g.save()
		elif M.playing(s): g.north.sunline.score.view(g,true)
		else: opened = false
		return
	if M.playing(s):
		if COMPOSE.has_point(p) and M.can_compose(s):
			var next := M.queued(s)
			if next:
				order = next[0].duplicate()
				beat = next[1]
				s.fleet.post.erase("next_phrase")
				g.save()
			composing = not composing
			cache_key = []
			retry = -1
			return
		if not composing: return
	if editing and RESTORE.has_point(p) and lifted:
		lifted.clear()
		update_plan(s)
		return
	if editing and RESTORE.has_point(p) and Score.restore(s):
		undo_lift = []
		retry = -1
		lifted.clear()
		order = []
		update_plan(s)
		message = "Best score restored" if Score.played(Score.sheet(s,M.movement(s)))==26 else "Some routes changed   •   Replay the open bells"
		g.save()
		return
	if editing and REVISE.has_point(p):
		retry = -1
		if lifted:
			undo_lift = Score.sheet(s,M.movement(s)).duplicate(true)
			lifted.sort()
			lifted.reverse()
			for i in lifted: Score.lift(s,i)
			lifted.clear()
			g.play_sound(g.SEAT,-12.)
			g.save()
		elif order: order = []
		elif repair:
			lifted = repair.duplicate()
		elif suggestion:
			order = suggestion.duplicate()
			beat = M.setting(s,order)
			g.play_sound(NOTES[beat],-16.)
		update_plan(s)
		return
	for i in 6:
		if slot(i).has_point(p):
			if lifted:
				lifted.clear()
				update_plan(s)
			if i!=beat and order:
				message = "Tap the first stop to clear the phrase before changing beat"
				return
			beat = i
			if retry>=0:
				if M.setting(s,[retry])==beat: message = "Now tap the highlighted bell"
				else: retry = -1
			g.play_chime(6+i,NOTES[i],-16.)
			return
	var n := -1
	for i in 28:
		if point(v,g,i).distance_to(p)<42.:
			n = i
			break
	if n<0: return
	if editing and M.done(s,n):
		if order:
			message = "Clear your new phrase before selecting an old one"
			return
		var i := Score.find(Score.sheet(s,M.movement(s)),n)
		if i in lifted: lifted.erase(i)
		else: lifted.append(i)
		retry = -1
		update_plan(s)
		return
	if lifted:
		message = "Lift the selected phrases or tap them again to deselect"
		return
	if n in [0,27]:
		if not order: message = "Pick a ringed bell first"
		elif s.Wire.source(s.Wire.tree(s),order[0])!=n: message = "Use the highlighted winch"
		elif composing:
			if M.reserve(s,order,beat):
				order = []
				composing = false
				g.play_sound(g.LATCH,-11.)
				g.save()
		elif M.send(s,order,beat,d.fast):
			prior = M.reward(s)
			undo_lift = []
			order = []
			g.play_sound(g.LATCH,-11.)
			g.save()
		else: message = "Finish the other job first"
		return
	if n in order:
		order.resize(order.find(n))
		if editing: update_plan(s)
		g.play_sound(g.SEAT,-13.)
		return
	retry = -1
	message = M.problem(s,order+[n],beat,composing)
	if message:
		if not order and not M.done(s,n) and not P.pending(s,n):
			retry = n
			var start := M.setting(s,[n])
			var delta := M.advance(M.movement(s),P.ancestors(s.Wire.tree(s),n))
			message = "Start %d   •   %s%d beat%s   •   Arrive on %d"%[start+1,"+" if delta>0 else "",delta,"" if absi(delta)==1 else "s",M.target(M.movement(s),n)+1]
		return
	order.append(n)
	if editing: update_plan(s)
	var pitch := M.target(M.movement(s),n)
	g.play_chime(6+pitch,NOTES[pitch],-13.)

func overlay(v,h,d) -> Array:
	var g = h.game
	var s = g.state
	var m := M.movement(s)
	var live: bool = M.playing(s) and (not composing or d.riding)
	var w: Dictionary = s.fleet.post
	var net: Dictionary = s.Wire.tree(s)
	var editing := Score.editing(s)
	var complete := M.count(s)==M.SIZE and not editing
	var lines := Score.sheet(s,m) if editing else []
	var path: Array = w.path.slice(w.leg) if live else P.route(net,order)
	var title := "Sky Bells   •   %d / 78   •   +%d trade"%[M.count(s),M.reward(s)]
	var help := "Choose a start beat to light matching bells, then tap a bell"
	if editing:
		var best := Score.best(s,m)
		title = "Encore   •   %s   •   %s   •   %s"%[M.TITLES[m],goal,"Best %d"%best if best else "No record"]
		help = "%d / 26 bells   •   %s   •   Link up to four bells"%[Score.played(lines),estimate]
		if Score.played(lines)==26: help = "%d trips   •   Select phrases to rearrange   •   Best score kept"%lines.size()
		if repair: help = "Select letters or use Find link   •   Best kept"
		elif not order and not lifted and Score.played(lines)==26 and solution.size()==best and exact_goal and lines.size()==best:
			help = "Minimum reached   •   Scores to return"
		if lifted:
			var desc := "%d selected"%lifted.size()
			if Score.played(lines)==26: desc = "%d → %d trips"%[lifted.size(),replacements]
			help = desc+"   •   "+estimate
	var hand := float(beat)
	if live:
		hand = w.beat+M.step(m,path[0],path[1])*P.distance_fraction(s)
		help = "%d spans left   •   %.2f N·m   •   "%[path.size()-1,P.load_at(s)]
		if s.Honey.rpm(s)<.001: help += "Stopped   •   Try Reduction"
		elif not w.cargo: help += "Returning home"
		else: help += "Next strike on beat %d"%(1+M.target(m,w.stops[0]))
	elif order:
		help = "Tap %s to play   •   %.2f N·m   •   +%d trade"%["E" if path[0] else "W",P.demand(s,path[0],order.size(),d.fast),26*order.size()-8]
		if editing: help = "Tap %s   •   %.2f N·m   •   %s"%["East" if path[0] else "West",P.demand(s,path[0],order.size(),d.fast),estimate]
	if composing and not live and order:
		help = "Tap %s to queue   •   +%d trade   •   Plays on return"%["E" if path[0] else "W",26*order.size()-8]
	if not d.riding: h.panel(65,96,1150,596,Color("07192af5"),Color("536579"),24)
	var lobby := complete and not live
	if not lobby or d.riding:
		h.panel(756,640,175,46,h.INK,GOLD,12)
		var ride := "Route map" if d.riding else "Ride along"
		if editing and not live and not d.riding and undo_lift: ride = "Undo lift"
		h.label(756,670,ride,17,GOLD,true,175)
		if not lobby:
			h.panel(961,640,228,46,h.INK,GOLD,12)
			h.label(961,670,"Express   ×2" if d.fast else "Standard   ×1",17,GOLD,true,228)
	if d.riding: return [title,help if live else "Tap to return to the map"]
	h.panel(88,640,168,46,h.INK,h.EDGE,12)
	h.label(88,670,"Skywire" if M.playing(s) else "Scores" if editing else "Night Post",17,h.WHITE,true,168)
	h.label(104,137,"Encore" if editing else "Sky Bells",24,GOLD,true)
	if lobby:
		score_cards(v,h,s)
		return [title,"Continue to Crown Line   •   Encore is optional"]
	h.label(303,136,"%d   •   %s"%[m+1,M.TITLES[m]],19,h.WHITE,true)
	h.label(514,136,M.RULES[m],16,MINT)
	if editing and not live:
		if lifted or Score.can_restore(s):
			h.panel(766,106,178,44,h.INK,h.EDGE,12)
			h.label(766,135,"Deselect" if lifted else "Restore best",17,h.WHITE,true,178)
		var action := "Lift %d phrases"%lifted.size() if lifted else "Clear phrase" if order else "Suggest phrase" if suggestion else "Find link" if repair else ""
		if lifted.size()==1: action = "Lift phrase "+LETTERS[lifted[0]]
		if action:
			h.panel(958,106,226,44,h.INK,GOLD,12)
			h.label(958,135,action,17,GOLD,true,226)
		else: h.label(958,135,"%d trips"%lines.size(),17,h.WHITE,false,226)
	elif M.can_compose(s):
		var next := M.queued(s)
		h.panel(754,106,195,44,h.INK,GOLD,12)
		h.label(754,135,"Edit queue" if next else "Watch car" if composing else "Compose next",17,GOLD,true,195)
		var status := "Next   %d / 4"%order.size() if composing else "%d bells left"%w.cargo
		if next: status = "%d queued   •   +%d trade"%[next[0].size(),26*next[0].size()-8]
		h.label(958,135,status,17,h.WHITE,false,225)
	else: h.label(903,136,"%d / 4 bells   •   %d spans"%[w.cargo if live else order.size(),maxi(path.size()-1,0)],17,h.WHITE)
	h.label(264,670,"Beat" if live else "Start",16,h.FAINT,true,62)
	var key := [order.duplicate(),beat,M.strikes(s),live]
	if cache_key!=key:
		cache_key = key
		matches.clear()
		available.clear()
		if not live and not complete:
			for n in range(1,27):
				if not order and not M.done(s,n) and not P.pending(s,n): available.append(M.setting(s,[n]))
				if not M.problem(s,order+[n],beat,composing): matches.append(n)
	if not editing and not live and not order and not complete and not matches:
		help = "Choose a lit start beat to reach the remaining bells"
	if not editing and not live and not complete and not message:
		if order and matches:
			help = "%s %s   •   %.1f N·m   •   +%d trade   •   Link +26"%["Queue" if composing else "Play","E" if path[0] else "W",P.demand(s,path[0],order.size(),d.fast),26*order.size()-8]
		elif matches: help = "Tap a teal ring   •   18 per bell   •   +8 per link"
	var required := M.setting(s,[retry]) if not live and retry>=0 else -1
	for i in 6:
		var r := slot(i)
		if i==required: h.panel(r.position.x-3,637,63,52,h.WHITE,h.WHITE,14)
		var lit := posmod(roundi(hand),6)==i
		var option := i in available
		h.panel(r.position.x,640,57,46,GOLD if lit else h.INK,GOLD if lit else MINT if option else h.EDGE,12)
		h.label(r.position.x,670,str(i+1),20,INK if lit else MINT if option else h.FAINT,true,57)
	var points := PackedVector2Array()
	for n in 28: points.append(point(v,g,n))
	for n in net:
		var c: Color = v.wire.TINT[s.Wire.source(net,n)/27]
		h.draw_line(points[n],points[net[n]],Color(c,.36),6.,true)
	if composing:
		# Offset the moving route so a new phrase on the same track
		# never hides the current car's line.
		for i in range(w.leg,w.path.size()-1):
			var a := points[w.path[i]]
			var b := points[w.path[i+1]]
			var offset := Vector2(8,0) if absi(w.path[i]-w.path[i+1])==7 else Vector2(0,-8)
			h.draw_line(a+offset,b+offset,Color("f17e75"),3.,true)
	var preview := editing and not live and lifted.size()>0 and replacements==1
	if preview:
		var route := PackedVector2Array()
		for roof in P.route(net,suggestion): route.append(points[roof])
		h.draw_polyline(route,Color(GOLD,.8),3.,true)
	if path.size()>1:
		var trace := PackedVector2Array()
		for n in path: trace.append(points[n])
		h.draw_polyline(trace,GOLD,4.,true)
	for n in 28:
		var p := points[n]
		var pump := n in [0,27]
		var done := M.done(s,n)
		var chosen: bool = (not live and n in order) or (live and n in w.stops) or (pump and path and n==(w.path[0] if live else path[0]))
		var group := Score.find(lines,n) if editing else -1
		if group in lifted: chosen = true
		var color: Color = v.wire.TINT[s.Wire.source(net,n)/27]
		if chosen or (n in matches and not lifted):
			v.duet.dot(h,p,40.,Color(GOLD if chosen else MINT,.12))
			h.draw_circle(p,37.,GOLD if chosen else MINT,false,3.,true)
		if retry==n and not live: h.draw_circle(p,40.,h.WHITE,false,3.,true)
		if composing and P.pending(s,n): color = Color("f17e75")
		v.duet.dot(h,p,30.,GOLD if done or chosen else color)
		v.duet.dot(h,p,28.,INK if not done else Color("15454c"))
		var note := M.target(m,n)
		if not pump:
			for j in 6:
				var a := Vector2.UP.rotated(j*TAU/6.)
				v.duet.dot(h,p+a*22.,4. if j==note else 2.,GOLD if j==note else Color("55778d"))
		var text := "W" if n==0 else "E" if n==27 else "✓" if done else str(note+1)
		if group>=0:
			text = LETTERS[group]
			if not chosen: color = Color.from_hsv(fmod(.57+group*.618,1.),.48,1.)
		if editing and pump:
			h.draw_circle(p,33.,color,false,2.,true)
			h.label(p.x-28,p.y+5,"West" if n==0 else "East",15,GOLD if chosen else color,true,56)
		else:
			h.label(p.x-20,p.y+7,text,20,color if group>=0 and not chosen else GOLD if chosen or done else h.WHITE,true,40)
		var badges := suggestion if preview else order
		if not live and n in badges:
			v.duet.dot(h,p+Vector2(28,-25),12.,GOLD)
			h.label(p.x+16,p.y-20,str(badges.find(n)+1),15,INK,true,24)
	if M.playing(s):
		var a: int = w.path[w.leg]
		var b: int = w.path[w.leg+1]
		if composing: hand = w.beat+M.step(m,a,b)*P.distance_fraction(s)
		var pos := points[a].lerp(points[b],P.distance_fraction(s))+Vector2(0,-42)
		v.duet.dot(h,pos,17.,GOLD)
		v.duet.dot(h,pos,14.,INK)
		h.draw_line(pos,pos+Vector2.UP.rotated(hand*TAU/6.)*12.,MINT,3.,true)
	return [title,message if message else help]

func score_cards(v,h,s):
	if not goals:
		for m in 3:
			var search := Planner.new()
			search.build(s,m)
			var trips := search.plan([]).size()
			goals.append([trips,search.exact])
	h.label(300,137,"All three movements restored",20,h.WHITE,true)
	h.label(889,136,"%d linked strikes"%s.fleet.post.harmony,17,MINT,false,279)
	for m in 3:
		var r := movement_button(m)
		var x := r.position.x
		var record := Score.best(s,m)
		var tint: Color = [MINT,GOLD,Color("c9acff")][m]
		var lit := r.has_point(h.mouse)
		var optimal: bool = goals[m][1] and goals[m][0]==record
		h.panel(x,187,340,414,Color("14304a") if lit else INK,tint if lit or optimal else h.EDGE,20)
		h.label(x,230,"MOVEMENT   "+["I","II","III"][m],14,tint,false,340)
		h.label(x,274,M.TITLES[m],30,h.WHITE,true,340)
		h.label(x,304,M.RULES[m],16,h.FAINT,false,340)
		# Plot the opening eight pitches of the saved performance.
		var melody := []
		for line in s.fleet.post.get("masters",{}).get(m,[]): melody.append_array(line)
		for i in 5:
			h.draw_line(Vector2(x+33,340+12*i),Vector2(x+307,340+12*i),h.EDGE,1.,true)
		for i in 8:
			var n: int = melody[i] if melody else i+1
			var p := Vector2(x+51+34*i,382-7*M.target(m,n))
			h.draw_line(p+Vector2(5,0),p+Vector2(5,-23),tint,2.,true)
			v.duet.dot(h,p,6.,tint)
		h.label(x,438,"Best   •   %d trips"%record if record else "No saved score",22,GOLD,true,340)
		var caption := "Minimum on these rails" if goals[m][1] else "Suggested route"
		h.label(x,470,caption+"   •   %d"%goals[m][0],16,h.FAINT,false,340)
		var gain := Score.gain(s,m,goals[m][0])
		if gain: h.label(x,495,"Potential   +%d trade"%gain,16,MINT,true,340)
		elif optimal: h.label(x,495,"Minimum reached",16,MINT,true,340)
		var used := Score.played(Score.sheet(s,m))
		var action := "Review score" if optimal else "Rearrange" if used==26 else "Resume   •   %d / 26"%used if used else "Play"
		h.panel(x+33,510,274,55,tint if lit else h.INK,tint,14)
		h.label(x+33,544,action,19,INK if lit else tint,true,274)
	var known := 0
	for k in 3:
		if Score.best(s,k): known += 26-Score.best(s,k)
	var advice := "Each trip saved adds 8 trade when the full score beats your previous best."
	if known<s.fleet.post.harmony:
		advice = "Bonus kept   •   Beat %d links across all three scores."%s.fleet.post.harmony
	h.label(249,669,advice,15,h.WHITE,false,612)
	h.panel(879,636,303,50,GOLD,GOLD,13)
	h.label(879,669,"Crown Line   •   %d / 42"%[s.Line.count(s)/3],19,INK,true,303)
