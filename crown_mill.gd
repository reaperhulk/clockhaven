extends RefCounted
const I = preload("res://indexer.gd")
const N = preload("res://north.gd")
const M = preload("res://metalwork.gd")
const U := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const GOLD := Color("efb958")
const STEEL := Color("162e42")
const RUST := Color("ad532d")
const BLANKS := [Color("ffd279"),Color("f58552"),Color("b4dafb")]
const DIRECTIONS := [PI,0.,-PI/2]
const OFFSET := Vector3(0,0,-20.4)
var root: Node3D
var inside := false
var held := -1
var stage := -1
const UNDO := Rect2(1062,599,139,55)
const LINK := Rect2(832,575,291,54)
var previous := -1
var serviced := false
const VALVE = preload("res://audio/oil_valve.wav")
const SCREW = preload("res://audio/feed_screw.wav")
const TRIP = preload("res://audio/mill_trip.wav")
const EJECT = preload("res://audio/eject.wav")
var line := []
var heads := []
var cups := []
var pins := []
var markers := []
var feed := []
var cycles := []
var painting := -1
var stock := []
var shavings := []
const FLUSH = preload("res://audio/reel.wav")

func origin() -> Vector3:
	return N.center(9)+N.table_offset(9)+OFFSET

func housing(c,base,p: Vector3,r: float):
	c.drum(base,p-U*.62,r-.12,.23,STEEL,r-.18,48)
	c.drum(base,p-U*.765,r-.11,.061,GOLD,-1,48)
	c.drum(base,p-U*.95,r-.17,.34,RUST,r-.16,32)
	c.drum(base,p-U*.36,.24,.59,GOLD)
	c.drum(base,p-U*1.33,.72,.52,STEEL,.91)
	c.drum(base,p-U*1.61,.68,.09,GOLD)
	c.drum(base,p-U*1.91,.07,.51,RUST,.58)

func build(map):
	var c = map.city
	root = c.group(map,origin())
	root.rotation.y = -PI/2
	var base = c.group(root,Vector3.ZERO)
	c.box(base,X*9.4-U*.99,Vector3(19,.24,.91),STEEL)
	for i in 6:
		var p := X*(5-i)*3.2
		var gear = map.wheel(root,p,32,c.COPPER if i%2 else c.BRASS)
		line.append(gear)
		housing(c,base,p,1.59)
		if i==5: break
		c.drum(gear,U*.16,.37,.18,STEEL)
		c.drum(gear,U*.28,.24,.08,GOLD,-1,8)
	var dial = line.back()
	var m := M.new()
	m.ring(.49,1.36,.29,.1,STEEL)
	m.ring(1.32,1.39,.36,.06,GOLD)
	m.ring(.51,.6,.36,.06,GOLD)
	for i in 48: m.bar(TAU*i/48,1.23 if i%2==0 else 1.28,1.36,.025,.432,.023,GOLD)
	m.attach(dial,c.metal)
	c.drum(dial,U*.28,.55,.41,RUST)
	c.drum(dial,U*.514,.421,.072,GOLD,-1,12)
	for i in 6:
		var p: Vector3 = c.ring_point(i*TAU/6,.93,.4)
		c.drum(dial,p,.342,.18,GOLD,-1,24)
		c.drum(dial,p+U*.11,.307,.06,STEEL)
		pins.append(c.drum(dial,p+U*.21,.255,.17,GOLD,.222,24))
	for k in 3:
		var teeth: int = I.TEETH[k]
		var r := teeth*.05
		var p: Vector3 = c.ring_point(DIRECTIONS[k],1.6+r)
		var gear = map.wheel(root,p,teeth,c.BRASS)
		housing(c,base,p,r)
		c.box(base,p*.5-U*1.19,Vector3(.72,.33,p.length()) if k<2 else Vector3(p.length(),.33,.72),STEEL)
		heads.append(gear)
		var bed := M.new()
		bed.ring(r*.52,r*.76,.234,.128,STEEL)
		bed.ring(r*.73,r*.778,.292,.058,GOLD)
		for j in teeth: bed.bar(j*TAU/teeth,r*.63,r*.722,.035,.307,.026,GOLD)
		for j in 6: bed.bar(j*TAU/6,.26,r*.56,.118,.222,.077,RUST)
		bed.attach(gear,c.metal)
		c.drum(gear,U*.22,.45,.32,STEEL,.37,16)
		c.drum(gear,U*.41,.34,.102,GOLD)
		feed.append(c.drum(gear,U*.499,.268,.099,STEEL))
		var blank := M.new()
		blank.ring(.228,.489,.438,.119,GOLD)
		for j in 16: blank.bar(j*TAU/16,.466,.53,.086,.446,.102,GOLD)
		stock.append(blank.attach(gear,c.metal))
		var chips := M.new()
		for j in 24:
			var a := TAU*j/24
			chips.bar(a,.31,.456,.046,.512+.013*(j%3),.042,BLANKS[2] if j%2 else STEEL,.065)
		shavings.append(chips.attach(stock[k],c.metal))
		var cup := Z*(r*.713)+U*.37
		c.drum(gear,cup,.135,.18,RUST,.159)
		cups.append(c.drum(gear,cup+U*.106,.117,.062,GOLD))
		for j in 2:
			var a: float = DIRECTIONS[k]+(j-.5)*.81
			var at: Vector3 = p+c.ring_point(a,r+.38,-.24)
			c.drum(base,at-U*.41,.177,1.17,STEEL)
			c.drum(base,at+U*.17,.247,.123,GOLD)
			markers.append(c.drum(root,at+U*.267,.18,.138,RUST,.124))
	for j in 4:
		var p := X*(j+1)*3.2
		var ring := M.new()
		ring.ring(.6,1.25,.432,.13,STEEL)
		ring.ring(1.205,1.277,.51,.061,GOLD)
		ring.ring(.59,.65,.51,.061,GOLD)
		for k in 6: ring.bar(TAU*k/6,.16,.68,.154,.407,.093,GOLD)
		c.drum(line[4-j],U*.346,.231,.22,RUST)
		ring.attach(line[4-j],c.metal)
		for k in 6:
			var pt: Vector3 = c.ring_point(k*TAU/6,.932,.54)
			c.drum(line[4-j],pt,.248,.102,RUST)
			cycles.append(c.drum(line[4-j],pt+U*.068,.194,.078,GOLD))
	map.Batch.bake_upright(base,c.metal)

func sync(map,s):
	if not N.ring_complete(s):
		if root: root.hide()
		previous = -1
		return
	if not root: build(map)
	root.show()
	var work = map.sites[9].works
	var angle: float = work.angle+work.rotor_angle+PI/2
	for j in 6:
		angle = map.city.mesh_phase(-PI/2,angle,56 if j==0 else 32,32)
		line[j].rotation.y = fmod(angle,TAU)
	var n := I.done(s)
	var job := I.active(s)
	var c = map.city
	for k in 3:
		heads[k].rotation.y = fmod(c.mesh_phase(DIRECTIONS[k],angle,32,I.TEETH[k]),TAU)
		cups[k].material_override = c.finish_for("54ebed" if I.ready(s,k) else "a54e31")
		var cutting: bool = job and job.head==k
		stock[k].visible = cutting
		shavings[k].visible = cutting and I.swarf(s) and not (inside and held==12 and stage==n)
		if cutting:
			stock[k].material_override = c.finish_for(BLANKS[I.material(n,job.pin)])
			stock[k].position.y = .3*I.progress(s,job)
		feed[k].material_override = c.finish_for(BLANKS[I.material(n,job.pin)] if cutting else STEEL)
		feed[k].scale.y = 1.+stock[k].position.y*10. if cutting else 1.
		feed[k].position.y = .5+stock[k].position.y*.5 if cutting else .5
		for j in 2: markers[k*2+j].material_override = c.finish_for("ffca63" if j<I.slots(s,k) and n<I.SIZE else "253646")
	for i in 6:
		pins[i].visible = n<I.SIZE and not I.used(s,i)
		if pins[i].visible: pins[i].material_override = c.finish_for(BLANKS[I.material(n,i)])
	if painting!=n:
		painting = n
		for i in 24: cycles[i].material_override = c.finish_for("54ebed" if i<n else "253646")

# Sample the live job only. Opening the mill or restoring a save must
# not replay the clicks for a trip that has already occurred.
func listen(game):
	if not inside:
		previous = -1
		return
	var s = game.state
	var n := I.done(s)
	var job := I.active(s)
	var checked := job.has("checked")
	if previous>=0 and n==previous+1 and n<=s.index_cuts.size():
		if n%6==0:
			game.play_sound(game.BELL,-9.)
		else:
			var cut: Dictionary = s.index_cuts[n-1]
			var alloy := I.material(n-1,cut.pin)
			game.play_sound(EJECT,-7.,point(game,feed[cut.head]).x,[1.12,1.,.89][alloy])
	elif n==previous and checked and not serviced:
		var valve := job.has("auto_oil")
		var screw := job.has("auto_feed")
		if valve or screw:
			var cue: AudioStreamWAV = TRIP if valve and screw else VALVE if valve else SCREW
			game.play_sound(cue,-5. if valve and screw else -7.,point(game,feed[job.head]).x)
	previous = n
	serviced = checked

func point(game,node) -> Vector2:
	return game.screen_point(node.global_position)

func press(game,p: Vector2) -> bool:
	if not inside:
		var map = game.north
		if (not map.detail or map.chart.visible(map,game.state)) and N.ring_complete(game.state) and I.done(game.state)<24 and LINK.has_point(p):
			held = 10
			return true
		return false
	var s = game.state
	stage = I.done(s)
	held = -1
	if stage==I.SIZE: return true
	if s.index_cuts.size()>stage+1 and UNDO.has_point(p):
		held = 9
		return true
	if I.swarf(s) and point(game,feed[I.active(s).head]).distance_to(p)<38:
		held = 12
		return true
	if I.adjustable(s) and point(game,feed[I.active(s).head]).distance_to(p)<38:
		held = 11
		return true
	for i in 6:
		if pins[i].visible and point(game,pins[i]).distance_to(p)<32:
			held = i
			return true
	for k in 3:
		if I.ready(s,k) and point(game,cups[k]).distance_to(p)<34:
			held = 6+k
			break
	return true

func release(game,p: Vector2):
	var s = game.state
	var i := held
	held = -1
	if i==10:
		if LINK.has_point(p): game.north.action(game,"index")
		return
	var n := I.done(s)
	if i<0 or stage/6!=n/6: return
	var ok := false
	if i==12:
		if stage!=n or not I.swarf(s): return
		var job := I.active(s)
		for k in 3:
			if point(game,feed[k]).distance_to(p)>46: continue
			if k==job.head:
				if not game.north.link_dragged and point(game,feed[k]).distance_to(p)<38: ok = I.shift(s)
				break
			elif I.route(s,k):
				game.play_sound(FLUSH if k==I.fast_idle(job) else game.PRESS_HIT,-7.,p.x)
				game.save()
				return
	elif i==11:
		if n==stage and I.adjustable(s) and point(game,feed[I.active(s).head]).distance_to(p)<38:
			ok = I.shift(s)
	elif i==9:
		if n==stage and UNDO.has_point(p): ok = I.cancel(s)
	else:
		for k in 3:
			if point(game,feed[k]).distance_to(p)>64: continue
			if i<6: ok = I.fit(s,i,k)
			elif n==stage and I.active(s) and I.active(s).head==k: ok = I.oil(s,i-6)
	if ok:
		if i==11 or i==12:
			game.play_sound(SCREW,-7.,p.x,1. if I.active(s).coarse else 1.28)
		elif i==9:
			game.play_sound(game.LATCH,-8.,p.x)
		elif i>=6:
			game.play_sound(VALVE,-7.,p.x)
		else:
			game.play_sound(game.SEAT,-6.,p.x)
		game.save()

func overlay(h) -> Array:
	var game = h.game
	var s = game.state
	var n := I.done(s)
	var job := I.active(s)
	var full := I.room(s)==0
	var waiting: int = maxi(0,s.index_cuts.size()-n-1)
	var help := "Drag a coloured blank from the hub to a cutter"
	var title := "Crown mill   •   %d / 24 blanks cut"%n
	if n==I.SIZE:
		return ["Four cam plates ready","Esc for map   •   Drag a gold press to a teal table" if s.cam_orders.size()<4 else "Esc to return to the map"]
	if not job:
		title = "Plate %d unlocks "%(n/6+1)+["oil return on the same cutter","oil sharing across matching alloys","a second waiting slot","automatic cams"][n/6]
	var tip := held
	if tip<0:
		for i in 6:
			if pins[i].visible and point(game,pins[i]).distance_to(h.mouse)<30: tip = i
	var aiming := tip>=0 and tip<6
	h.panel(790,120,436,554,h.INK,h.EDGE,21)
	h.label(815,164,"Cam plate   %d / 4"%(1+n/6),26,h.WHITE,true)
	for i in 6:
		h.draw_circle(Vector2(1046+27*i,155),9,h.MINT if i<n%6 else h.EDGE,true,-1,true)
	var status := "Each cutter has two slots per plate"
	var trip := I.trip(s,job)
	if is_finite(trip):
		var depth: float = (trip-job.start)/(job.finish-job.start)
		var action := "Check feed" if job.has("oiled") else "Oil + check feed" if n>=12 else "Oil"
		status = "Governor   •   %s at %d%%"%[action,ceili(depth*100.-.00001)]
		h.draw_rect(Rect2(814+385*depth,522,3,18),h.GOLD)
	elif job.has("auto_oil") or job.has("auto_feed"):
		status = "Governor   •   "+("Oiled" if job.has("auto_oil") else "Manual oil")
		if job.has("auto_feed"): status += "   •   "+("Coarse" if job.coarse else "Fine")
	elif n>=6 and not job:
		status = "Governor   •   Automatic oil" if s.governor else "A   •   Enable automatic oil"
		if n>=12: status += " + feed"
	h.label(815,201,status,18,h.MINT if n>=6 else h.FAINT)
	if aiming:
		var m := I.material(n,tip)
		h.label(815,242,"%s  •  %dk brass  •  %d turns  •  %.0f N·m"%[I.MATERIAL[m],I.COST[m]/1000,I.turns(n,tip),I.FORCE[m]],17,BLANKS[m],true)
	else:
		for i in 3: h.label(815+i*134,242,I.MATERIAL[i],18,BLANKS[i],true)
	var rpm: float = s.speed*s.ratio(s.drive)*s.gearing(s.couplings[4])*60./TAU
	var oil := false
	var chips := I.swarf(s) and not aiming
	var dragging := chips and held==12 and stage==n
	for k in 3:
		var p := point(game,feed[k])
		var left := I.slots(s,k)
		var teeth: int = I.TEETH[k]
		var cutting: bool = job and job.head==k
		var y := 283+k*74
		var color: Color = h.MINT if left and not full else h.FAINT
		if cutting: color = h.GOLD
		h.label(815,y,"%d teeth"%teeth,19,color,true)
		h.label(928,y,"%.1f rpm"%(rpm*32./teeth),18,h.WHITE)
		h.label(1093,y,"1 slot" if left==1 else "%d slots"%left,17,h.FAINT)
		var sub := ["Fastest   •   1.60× load","Direct   •   1.00× load","Reduction   •   0.73× load"][k] as String
		if aiming and left and not full:
			var reuse := I.reuse(n,s.index_cuts.back() if waiting else job,tip,k)
			var load := I.load_at(n,tip,k)*(.55 if reuse else 1.)
			var estimate := I.estimate(s,n,tip,k,reuse)
			sub = "%.1f N·m to start   •   "%load+("Stall" if is_inf(estimate) else "~%.0f s"%estimate)
		if chips and not cutting:
			var fast := k==I.fast_idle(job)
			color = h.MINT if fast else h.GOLD
			var time := I.seconds(s,job,1.,I.CLEARED if fast else 1.)
			sub = "Clear   •   −35% load" if fast else "Press   •   +%dk brass"%(I.SALVAGE/1000)
			sub += "   •   Stall" if is_inf(time) else "   •   ~%.0f s left"%time
			h.ring(p,40,color)
			if dragging and p.distance_to(game.north.pointer)<=46: h.ring(p,46,color)
		h.label(815,y+26,sub,17,color if chips and not cutting else h.FAINT)
		h.panel(p.x-27,p.y-17,54,34,h.INK,color,16)
		h.label(p.x-27,p.y+6,str(teeth),17,color,true,54)
		if cutting:
			var angle: float = TAU*I.progress(s,job)
			h.draw_arc(p,44,-PI/2,angle-PI/2,68,h.MINT if job.has("oiled") else h.GOLD,4,true)
		if (aiming and left and not full) or (held in range(6,9) and cutting): h.ring(p,48,color)
		if I.ready(s,k):
			oil = true
			h.ring(point(game,cups[k]),15,h.MINT)
		elif job and not cutting and not job.has("oiled"):
			var cup := point(game,cups[k])
			var amount := I.pump(s,job,k)
			h.ring(cup,14,h.INK)
			if amount>.001: h.draw_arc(cup,14,-PI/2,TAU*amount-PI/2,32,h.MINT,3,true)
	if held in range(9):
		var at := point(game,pins[held] if held<6 else cups[held-6])
		h.draw_line(at,game.north.pointer,h.MINT,3,true)
		h.draw_circle(game.north.pointer,11,h.MINT)
	var text := "Release over a numbered cutter" if aiming else "Choose a blank to see cut times"
	var progress := 0.
	if job:
		progress = clampf(I.progress(s,job),0.,1.)
		text = "%s   •   %d teeth   •   %d%%"%[I.MATERIAL[I.material(n,job.pin)],I.TEETH[job.head],floori(100*progress)]
		if job.get("coarse",false): text += "   •   1.5× feed"
		help = "Drag another blank to queue the next cut" if not full and n%6!=5 else "Three idle turns fill an oil cup"
		if oil:
			help = "Drag a teal cup to the active hub now   •   −45% load"
			if not aiming and held<0:
				var k := I.fast_idle(job)
				var cup := point(game,cups[k])
				var hub := point(game,feed[job.head])
				game.north.arrow(h,cup.move_toward(hub,19),cup.move_toward(hub,51),h.MINT,false)
		if job.has("oiled"):
			help = "Oiled   •   Cutting load reduced by 45%"
			if n>=6 and not full and not waiting and n%6!=5: help = "Queue the same cutter to reuse oil" if n<12 else "Queue the same cutter or alloy to reuse oil"
			if n>=12 and not dragging and not aiming and held not in range(6,9):
				if I.adjustable(s):
					var now := I.seconds(s,job,1.)
					var alt := I.seconds(s,job,I.factor(job))
					var pos := point(game,feed[job.head])
					var tint: Color = h.MINT if alt<now else h.GOLD
					var mode := "Fine" if job.get("coarse",false) else "Coarse"
					var next_time := "stall" if is_inf(alt) else "~%.0f s"%alt
					var this_time := "Stalled" if is_inf(now) else "~%.0f s left"%now
					h.ring(pos,39,tint)
					var badge := pos+Vector2(162.,0.) if job.head!=2 else pos+Vector2(0.,-154.)
					h.draw_line(pos+pos.direction_to(badge)*43.,badge,tint,1.5,true)
					h.panel(badge.x-76,badge.y-25,152,50,h.INK,tint,10)
					h.label(badge.x-76,badge.y-4,this_time,15,h.FAINT,false,152)
					h.label(badge.x-76,badge.y+16,"%s  %s"%[mode,next_time],16,tint,true,152)
					help = "Tap hub for %s feed   •   %.1f → %.1f N·m"%[mode.to_lower(),job.load,job.load*I.factor(job)]
					if is_inf(alt): help = "Coarse feed would stall   •   Try Reduction"
				else: help = "At 25% depth, tap the cutting hub to change feed"
		if chips:
			var src := point(game,feed[job.head])
			h.ring(src,33,h.WHITE)
			help = "Drag steel hub to teal for less load or gold for brass"
			if dragging:
				var dst: Vector2 = game.north.pointer
				if src.distance_to(dst)>12: game.north.arrow(h,src,dst,h.WHITE)
				for i in 12:
					var a := Vector2.from_angle(i*TAU/12.)
					h.draw_line(dst+a*9.,dst+a*16.+a.orthogonal()*6.,h.INK,6,true)
					h.draw_line(dst+a*9.,dst+a*16.+a.orthogonal()*6.,BLANKS[2],3,true)
		elif job.has("chips") and not aiming:
			help = "Flutes clear   •   35% less load" if job.chips==I.fast_idle(job) else "Shavings pressed   •   +50k brass"
			if I.adjustable(s): help += "   •   Tap hub to shift"
		if rpm<.01 and (not job.get("coarse",false) or not s.couplings[4]): help = "Stalled   •   Press 1 for Reduction or A for the governor"
	if aiming and not full and s.brass<I.COST[I.material(n,tip)]:
		help = "Need %s more brass for this blank"%h.amount(ceili(I.COST[I.material(n,tip)]-s.brass))
	h.label(815,510,text,20,h.GOLD,true)
	h.draw_rect(Rect2(815,528,385,6),h.EDGE)
	h.draw_rect(Rect2(815,528,385*progress,6),h.MINT)
	h.label(815,572,"Line   %.1f N·m used   /   %.1f available"%[N.cam_load(s),N.forecast(s,maxi(1,s.couplings[4])).x],17,h.WHITE)
	if waiting:
		h.panel(813,599,388,55,h.PANEL,h.MINT,13)
		for j in waiting:
			var next: Dictionary = s.index_cuts[n+1+j]
			var desc := "%d.   %s → %d"%[j+1,I.MATERIAL[I.material(n,next.pin)],I.TEETH[next.head]]
			if next.has("oiled"): desc += "   •   Oiled"
			h.label(828,633 if waiting==1 else 621+23*j,desc,16,h.MINT,true)
		var tail: Dictionary = s.index_cuts.back()
		var refund: int = I.COST[I.material(n,tail.pin)]/1000
		h.panel(UNDO.position.x,UNDO.position.y,UNDO.size.x,UNDO.size.y,h.INK,h.GOLD,12)
		h.label(1062,622,"Undo last",16,h.GOLD,true,139)
		h.label(1062,643,"+%dk brass"%refund,15,h.WHITE,false,139)
	else:
		var prompt := "Queue empty" if n%6!=5 else "Last blank on this plate"
		if n>=18 and n%6<=3: prompt = "Two waiting slots unlocked"
		h.label(815,634,prompt,18,h.FAINT)
	if aiming and not full and waiting and s.index_cuts.back().has("oiled") and s.brass>=I.COST[I.material(n,tip)]:
		help = "Match the last cutter or alloy to carry oil forward"
	if aiming and full and waiting: help = "Queue full   •   Undo last to refund the waiting blank"
	elif aiming and not s.couplings[4]: help = "Press 1 to reconnect the drive"
	return [title,help]
