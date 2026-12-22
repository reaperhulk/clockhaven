extends RefCounted
const N = preload("res://noon.gd")
const RECOVER := Rect2(1048,575,194,49)
const REDRAW := Rect2(1056,183,178,46)
var last := -1
var note := ""

func card(i: int) -> Rect2:
	return Rect2(34+(i%2)*101,224+(i/2)*63,94,54)

func trace(a,v,g,p: Vector2):
	var d: Dictionary = g.state.fleet.beacons.aurora
	if N.connected(d): return
	var k: int = a.hit(v,g,p)
	if k<0 or k==last: return
	last = k
	if k==d.path.back(): return
	var undo: bool = k in d.path
	if N.extend(g.state,k):
		note = ""
		g.play_sound(a.REEL if undo else g.SEAT,-12.,p.x)
	elif d.path.size()>N.LIMIT: note = "Ten pipes used   •   Tap an earlier clock to unwind"
	elif d.path.size()==1 and k==d.day.noon.end: note = "Leave at least one clock between A and B"
	elif k in d.day.noon.links[d.path.back()]:
		note = "No valid pair that way   •   Follow a teal pipe" if N.paired(d.day.noon) else "No way to B within ten pipes   •   Follow a teal pipe"
	else: note = "Trace the dashed pipes from the end of the teal line"

func board(a,v,h,d: Dictionary) -> Array:
	var g = h.game
	var t: Dictionary = d.day.noon
	var watch := N.paired(t)
	var path: Array = d.path
	var exits := N.exits(a.A.EDGES,t,path)
	h.panel(242,119,796,49,h.INK,h.EDGE,12)
	var hover: int = a.hit(v,g,h.mouse)
	var heading := "Trace A to B   •   %d / 10 pipes   •   Hover over a clock to compare shafts"%(path.size()-1)
	if hover in exits:
		var load: float = a.A.load_for(g.state,path+[hover])
		var kind := "Peak" if watch else "Pipe"
		var gate: float = .25/a.A.ratio(g.state,hover)
		heading = "Next %d / 10   •   %s %.3f / %.3f N·m   •   Single gate %.3f turns"%[path.size(),kind,N.score(t,load,0.).x,t.load,gate]
	elif hover>=0:
		var rate: float = a.A.ratio(g.state,hover)
		heading = "%d / 10 pipes   •   This clock draws %.3f N·m   •   Single gate %.3f turns"%[path.size()-1,.55*rate,.25/rate]
	h.label(242,151,heading,18,h.WHITE,true,796)
	h.label(34,204,"Crossings",19,h.WHITE,true,195)
	for i in N.RUNS.size():
		var box := card(i)
		var mask := N.earned(d.day,i,watch)
		h.panel(box.position.x,box.position.y,94,54,h.PANEL,h.GOLD if i==t.index else h.EDGE,10)
		h.label(box.position.x,box.position.y+23,str(i+1),17,h.GOLD if i==t.index else h.WHITE,true,94)
		for j in 2:
			var col: Color = h.MINT if j==0 else h.GOLD
			var pos := box.get_center()+Vector2(25*j-12,12)
			h.ring(pos,6,col)
			if mask&(1<<j): h.draw_circle(pos,4,col)
	var points := PackedVector2Array()
	for k in 25: points.append(a.point(v,g,k))
	for i in 25:
		for j in t.links[i]:
			if i>=j: continue
			h.draw_line(points[i],points[j],h.INK,8.,true)
			var next: bool = (i==path.back() and j in exits) or (j==path.back() and i in exits)
			if next: h.draw_dashed_line(points[i],points[j],h.MINT,4.,8.,true,true)
			else: h.draw_dashed_line(points[i],points[j],h.FAINT,2.,6.,true,true)
	if t.has("first_path"):
		for j in t.first_path.size()-1:
			var a1 := points[t.first_path[j]]
			var b1 := points[t.first_path[j+1]]
			h.draw_line(a1,b1,h.INK,8.,true)
			h.draw_line(a1,b1,h.GOLD,3.,true)
	for j in path.size()-1:
		h.draw_line(points[path[j]],points[path[j+1]],h.MINT,5.,true)
	for k in 25:
		var p := points[k]
		var label := "A" if k==path.front() else "B" if k==t.end else ""
		var reachable := k in exits
		var col: Color = h.GOLD if k==t.end else h.MINT if k in path or reachable else h.FAINT
		var r := 21 if label else 13
		h.draw_circle(p,r,h.INK)
		h.ring(p,r,col)
		if label: h.label(p.x-20,p.y+7,label,19,col,true,40)
		else: h.draw_circle(p,5,col)
		if k==path.back(): h.ring(p,r+5,h.MINT)
		if reachable: h.ring(p,r+4,h.MINT)
		if k==hover: h.ring(p,r+8,h.WHITE)
	if exits.is_empty(): note = "No route left   •   Tap an earlier clock to unwind or choose Redraw"
	if watch:
		var leg := 1 if N.first(t) else 2
		var guide := "Leave a second route open   •   Ten pipes per run" if leg==1 else "Gold pipes reserved   •   Tap this crossing to restart"
		return ["Double Watch   •   %d / 12   •   Route %d / 2   •   %d / 24 medals"%[t.index+1,leg,N.total(d.day,true)],note if note else guide]
	return ["High Noon   •   Crossing %d / 12   •   %d / 24 medals"%[t.index+1,N.total(d.day)],note if note else "Trace a teal pipe   •   Tap an earlier clock to unwind"]

func targets(c,h,d: Dictionary,angle := -1.) -> String:
	var t: Dictionary = d.day.noon
	var watch := N.paired(t)
	var mask := N.earned(d.day,t.index,watch)
	var edges: Array = h.game.state.Beacons.High.Stars.Aurora.EDGES
	var possible := N.prospects(edges,t,d.path)
	var selected := N.prospects(edges,t,d.path,angle/TAU) if angle>=0 else possible
	var start := N.prospects(edges,t,[d.path.front()]) if t.has("first_path") else 3
	var restart := (start&(3^mask))==0
	h.panel(1048,250,194,192,h.INK,h.EDGE,14)
	var load: float = h.game.state.Beacons.High.Stars.Aurora.load_for(h.game.state,d.path)
	var score := N.score(t,load,angle/TAU)
	for j in 2:
		var col: Color = h.MINT if not j else h.GOLD
		var y := 279+j*83
		var value := score.x if not j else (score.y if angle>=0 else -1.)
		var target: float = t.load if not j else t.turns
		var name := "Pipe N·m" if not j else "Drive turns"
		if watch: name = "Peak N·m" if not j else "Total turns"
		if not j and not N.connected(d): name = "N·m so far" if not watch else "Peak N·m so far"
		h.label(1054,y,name,17,col,true,182)
		var actual := "—" if value<0 else "%.3f"%value
		h.label(1054,y+24,actual+" / %.3f"%target,17,h.WHITE,true,182)
		var line := "Target met" if N.connected(d) and is_equal_approx(target,value) else "Lowest wins"
		if N.first(t): line = "First of two"
		if possible>=0:
			line = "Within reach"
			if possible==3 and not mask: line = "Separate runs"
			if angle>=0 and not N.first(t): line = "Target met"
			if not (possible&(1<<j)):
				line = "Change route" if start&(1<<j) else "Retry pair"
				col = Color("ffa367")
			elif not (selected&(1<<j)):
				line = "Change meeting"
				col = Color("ffa367")
		if mask&(1<<j):
			line = "Medal earned"
			col = h.MINT if not j else h.GOLD
		h.label(1054,y+46,line,15,col,false,182)
	if mask!=3 and (possible&(3^mask))==0:
		c.button(h,RECOVER,"Retry pair" if restart else "Undo to fork",true)

	if t.has("first_path"):
		h.panel(1048,460,194,96,h.INK,h.EDGE,12)
		h.label(1048,486,"First route",16,h.FAINT,false,194)
		h.label(1048,512,"%.3f N·m"%t.first_load,18,h.GOLD,true,194)
		h.label(1048,537,"%.3f turns"%t.first_turns,16,h.MINT,true,194)
	elif d.day.has("last_noon"):
		var last: Array = d.day.last_noon
		var result := ["No new medal","Load medal","Turns medal","Both medals"][last[2]] as String
		h.panel(1048,460,194,96,h.INK,h.EDGE,12)
		h.label(1048,486,"Crossing %d"%(last[0]+1),16,h.FAINT,false,194)
		h.label(1048,512,result,18,h.GOLD,true,194)
		h.label(1048,537,"+%d trade"%(last[1]*N.PRIZE) if last[1] else "Try another path",16,h.MINT,true,194)

	if mask==3 or possible<0: return ""
	if restart: return "First route misses the remaining targets   •   Retry pair to replace it"
	if (possible&(3^mask))==0: return "No new medal on this path   •   Undo to fork keeps useful pipes"
	if (selected&(3^mask))==0: return "Try another meeting clock   •   Keep the same pipes"
	if possible==3 and not mask: return "Each medal needs a different route   •   Choose torque or turns"
	return ""
