extends RefCounted
## Operate the Crown from the same projecting gear badges as tooling.
const N = preload("res://north.gd")

static func route(game, source: int, pointer: Vector2) -> bool:
	var map = game.north
	if Relay.unlocked(game.state):
		if map.crown_drop(game): return Relay.cancel(game.state,source)
		var town := dock_at(game,pointer)
		return town>=0 and Relay.begin(game.state,map.sites[town].tram,source)
	var target: int = 9 if map.crown_drop(game) else map.die_at(game,pointer)
	if N.fit_insert(game.state,source,target): return true
	if target==9: return N.cancel_cam(game.state,source)
	if source in [2,4,6,8]: return N.return_pressure(game.state,source,target)
	return N.program_cam(game.state,source,target)

static func status(s, job: Dictionary) -> Array:
	var title := "%s → %s"%[N.NAMES[job.press],N.NAMES[job.table]]
	if s.shafts[4]<job.start-1e-8:
		return [title+"   •   Queued","Drag either queued gear to the Crown for a full refund"]
	if s.shafts[4]>=job.finish-1e-8:
		return [title+"   •   Cam fitted","+%d%% base value per blank at the %s"%[N.cam_bonus(job),N.NAMES[job.table]]]
	var cutting: bool = N.cam_head(s,job)==job.press
	var progress := N.cam_fraction(s,job)
	title += "   •   %s %d / %d"%["Pressing" if cutting else "Finishing",floori(progress*job.batch),job.batch]
	var load := N.cam_load(s)
	title += "   •   +%d%%"%N.cam_bonus(job)
	var shift := N.required_shift(s,load)
	if shift!=N.Shift.NONE:
		return [title,"%.1f N·m needed   •   %.1f available   •   %s or A for auto"%[load,N.forecast(s,s.couplings[4]).x,N.ACTIONS[shift]]]
	var next := "Drag another gold gear to a teal gear to queue" if N.pending_cams(s)<2 and s.cam_orders.size()<4 else "Governor shifts at handoff" if s.governor else "A for automatic shifts"
	if N.insert_ready(s,job):
		return [title,"Drag %s → %s for +3%% value   •   → Crown for −15%% load"%[N.NAMES[job.press],N.NAMES[job.table]]]
	if cutting and job.balanced.size()==N.valves(job.press) and N.cam_seat(s,job)<3:
		next = "Next insert at %d%% press travel"%(25*(N.cam_seat(s,job)+1))
	if cutting and job.balanced.size()<N.valves(job.press):
		if N.return_charge(s,job)>=1.:
			next = "Drag %s → %s to ease load"%[N.NAMES[job.table],N.NAMES[job.press]]
		else:
			next = "Charging return   •   Visit %s to balance valves"%N.NAMES[job.press]
	return [title,"%.1f N·m load   •   "%load+next]

static func tip(h, source: int) -> Array:
	var game = h.game
	var map = game.north
	var s = game.state
	if Relay.unlocked(s): return relay_tip(h,source)
	var job := N.cam_for(s,source)
	if not job.is_empty():
		var lines := status(s,job)
		if map.die_source==job.press and N.insert_ready(s,job):
			if map.crown_drop(game):
				lines[1] = "Release to fit a roller   •   Press load %.1f → %.1f N·m"%[N.cam_load(s),N.cam_load(s)*.85]
			elif map.die_at(game,map.pointer)==job.table:
				lines[1] = "Release to refine the profile   •   %s bonus +%d%% → +%d%%"%[N.NAMES[job.table],N.cam_bonus(job),N.cam_bonus(job)+3]
		return lines
	var active := N.active_cam(s)
	if source<0 and not active.is_empty(): return status(s,active)
	if s.cam_orders.size()==4 and active.is_empty():
		return ["Crown drive   •   Four cams fitted","All four tables earn a premium   •   Inspect a gear to see its output"]
	if N.pending_cams(s)>=2:
		return ["Crown drive   •   Queue full","Drag a queued gear back to the Crown to refund it"]
	var title := "Crown drive   •   %d / 4 cams fitted"%(s.cam_orders.size()-N.pending_cams(s))
	if source in N.PRESSES and map.die_source>=0:
		var table: int = map.die_at(game,map.pointer)
		if table-1 in N.PRESSES and N.cam_for(s,table).is_empty():
			var batch := N.cam_batch(source,table)
			var price := batch*N.CAM_PRICE
			var action := "Release to start" if active.is_empty() else "Release to queue"
			if s.brass<price: action = "Need "+h.amount(price-s.brass)+" more brass"
			return ["%s → %s   •   %d blanks   •   %s brass"%[N.NAMES[source],N.NAMES[table],batch,h.amount(price)],
				action+"   •   +%d%% base value per blank   •   Uses both gears"%batch]
		return ["%s   •   %d valves"%[N.NAMES[source],N.valves(source)],"Aim at a teal table to preview its batch   •   Release elsewhere to cancel"]
	return [title,"Drag a gold press to a teal table   •   Each gear can serve one cam"]

static func draw(h, source: int):
	var game = h.game
	var map = game.north
	var s = game.state
	if s.Rounds.available(s): return
	if Relay.unlocked(s):
		relay_draw(h,source)
		return
	var dragging: bool = map.die_source in N.PRESSES and N.cam_for(s,source).is_empty() and N.pending_cams(s)<2
	if dragging:
		var p: Vector2 = map.tool_point(game,source)
		if p.distance_to(map.pointer)>48:
			map.arrow(h,p.move_toward(map.pointer,25),map.pointer,h.GOLD,false)
	var current := N.active_cam(s)
	if current and N.cam_head(s,current)==current.press and current.balanced.size()<N.valves(current.press):
		draw_return(h,current)
	var center: Vector2 = map.tool_point(game,9)
	if N.insert_ready(s,current):
		var origin: Vector2 = map.tool_point(game,current.press)
		h.ring(origin,28,h.WHITE)
		h.ring(map.tool_point(game,current.table),26,h.MINT)
		h.ring(center,34,h.GOLD)
		if map.die_source==current.press and origin.distance_to(map.pointer)>32:
			var target: int = 9 if map.crown_drop(game) else map.die_at(game,map.pointer)
			if target in [9,current.table]:
				var avoid := PackedVector2Array()
				for i in range(1,10):
					if i!=target and i!=current.press: avoid.append(map.tool_point(game,i))
				for town in Tram.ROUTES: avoid.append(map.freight_point(game,town,true))
				trace(h,bend(origin,map.tool_point(game,target),avoid,true),true)
			else:
				map.arrow(h,origin.move_toward(map.pointer,27),map.pointer,h.WHITE,false)
	for k in 4:
		var angle := PI*.5*k-PI*.5+.05
		var job := N.cam_for(s,N.PRESSES[k])
		var fitted: bool = not job.is_empty() and job.finish-s.shafts[4]<=1e-8
		h.draw_arc(center,26,angle,angle+1.47,16,h.GOLD if fitted else h.MINT,4,true)
	for i in range(1,9):
		var p: Vector2 = map.tool_point(game,i)
		var job := N.cam_for(s,i)
		var tint: Color = h.GOLD if i%2 else h.MINT
		h.draw_circle(p,20,h.INK,true,-1,true)
		if job.is_empty():
			h.cog(p,12,tint)
			h.draw_circle(p,18,tint,false,2,true)
			if dragging and i%2==0: h.ring(p,24,h.WHITE if map.pointer.distance_to(p)<=21 else tint)
			continue
		var queued: bool = s.shafts[4]<job.start-1e-8
		var done: bool = s.shafts[4]>=job.finish-1e-8
		var active := N.cam_head(s,job)==i
		var color: Color = h.FAINT if queued else tint
		h.draw_circle(p,18,color,false,2,true)
		if done:
			h.draw_polyline(PackedVector2Array([p+Vector2(-8,0),p+Vector2(-2,6),p+Vector2(8,-6)]),color,3,true)
		else:
			h.label(p.x-17,p.y+6,str(s.cam_orders.find(job)+1),18,color,false,34)
		if active: h.draw_arc(p,21,-PI/2,TAU*N.cam_fraction(s,job)-PI/2,48,h.WHITE,4,true)
		if queued and map.die_source==i: map.arrow(h,p.move_toward(center,22),center.move_toward(p,30),h.MINT,false)

static func draw_return(h,job: Dictionary):
	var game = h.game
	var map = game.north
	var p: Vector2 = map.tool_point(game,job.table)
	var dest: Vector2 = map.tool_point(game,job.press)
	var charge := N.return_charge(game.state,job)
	h.draw_arc(p,26,0,TAU,40,h.INK,7,true)
	if charge>0.: h.draw_arc(p,26,-PI/2,TAU*charge-PI/2,40,h.MINT,4,true)
	if charge<1.: return
	if map.die_source>=0 and map.die_source!=job.table: return
	var avoid := PackedVector2Array()
	for i in range(1,10):
		if i!=job.table and i!=job.press: avoid.append(map.tool_point(game,i))
	for town in Tram.ROUTES: avoid.append(map.freight_point(game,town,true))
	var curve := bend(p,dest,avoid,false)
	trace(h,curve,false)
	# The press drives a pair of travelling markers. The route pauses
	# exactly where the shaft does, including during a stall.
	var travel: float = (game.state.shafts[4]-job.start)*N.tool_ratio(job.press)
	for k in 2:
		var u := fposmod(travel/PI+.5*k,1.)*(curve.size()-1)
		var j := mini(floori(u),curve.size()-2)
		var at := curve[j].lerp(curve[j+1],u-j)
		h.draw_circle(at,6,h.INK)
		h.draw_circle(at,4,h.WHITE)
	h.ring(dest,28,h.MINT)
	if map.die_source==job.table and p.distance_to(map.pointer)>30:
		map.arrow(h,p.move_toward(map.pointer,26),map.pointer,h.MINT,false)

const Relay = preload("res://relay.gd")
const Tram = preload("res://tram.gd")

static func dock_at(game, p: Vector2) -> int:
	for town in Tram.ROUTES:
		if game.north.freight_point(game,town,true).distance_to(p)<=26: return town
	return -1

static func relay_status(s, town: int) -> Array:
	var stage := Relay.tier(s,town)
	if not Relay.open(s,town): return [N.NAMES[town]+" cable","Deliver the chart and return the carrier to enable production"]
	if stage>=3: return [N.NAMES[town]+" beacon complete","Three upgrades   •   Northern bearing drag −9%"]
	var title := "%s   •   %s"%[N.NAMES[town],Relay.STAGES[stage]]
	if not Relay.active(s,town):
		var tip := "Drag a teal table gear here"
		if stage>0: tip += "   •   Change cams after each tier"
		return [title+"   •   %dk brass"%(Relay.PRICE[stage]/1000),tip]
	var job: Dictionary = s.relays[town]
	var n := Relay.delivered(s,job)
	var action := "Visit the cable to fit a counterweight"
	if not Relay.can_balance(s,town): action = "Last carts arriving"
	if job.has("back"): action = "Counterweight engaged" if job.back-s.shafts[4]<=Relay.EPS else "Counterweight returning"
	if Relay.waiting(s,town) and not Relay.can_balance(s,town): action = "Visit the teal ring to fit a pawl"
	var load := Relay.torque(s)
	title += "   •   +%d%%"%N.cam_bonus(job)
	var shift := N.required_shift(s,load)
	if shift!=N.Shift.NONE: action = N.ACTIONS[shift]+" or A for auto"
	return [title+"   •   %s   •   %d / %d carts"%[N.NAMES[job.table],n,job.count],"%.1f N·m total   •   "%load+action]

static func relay_tip(h, source: int) -> Array:
	var game = h.game
	var map = game.north
	var s = game.state
	var town := dock_at(game,map.pointer if map.die_source>=0 else h.mouse)
	if s.Rounds.available(s) and s.movements<8:
		var score := "Musical clock   •   "+str(s.Rounds.TITLES[s.movements])
		if s.round_stop>0: return [score,"Playing   •   %.1f turns left   •   Visit any relay to listen"%((s.round_stop-s.shafts[4])/TAU)]
		var next: int = s.combs.find(-1)
		if next>=0: return [score,"Visit %s   •   Select gold dial %d to set the pins"%[N.NAMES[s.Rounds.TOWNS[next]],next+1]]
	if s.movements==8 and town<0:
		return ["Glassworks   •   %d of 16 rings fitted"%s.Glass.total(s),"Visit a terminal   •   Select the spire to open the glassworks"]
	if Relay.built(s)==12 and town<0: return ["Cable works   •   All twelve tiers fitted","Northern bearing drag −36%   •   Visit a terminal to inspect its dial"]
	if source in [2,4,6,8]:
		var dest := Relay.assigned(s,source)
		var queued := Relay.reserved(s,source)
		if queued>=0:
			return ["%s → %s   •   Reserved"%[N.NAMES[source],N.NAMES[queued]],"Drag this gear to the Crown to cancel and refund"]
		if dest>=0 and map.die_source<0:
			var tips := relay_status(s,dest)
			tips[1] = "Drag to another terminal to reserve the next run"
			return tips
		var title := "%s cam   •   %d pieces per cart"%[N.NAMES[source],N.PLAN[source][3]]
		if town>=0:
			if Relay.eligible(s,town,source):
				var stage := Relay.next_stage(s,town)
				var price: int = Relay.PRICE[stage]
				var carts := ceili(float(Relay.NEED[stage])/N.PLAN[source][3])
				var action: String = "Release to automate" if s.brass>=price else "Need "+h.amount(price-s.brass)+" more brass"
				if s.brass>=price and (dest>=0 or Relay.active(s,town)): action = "Release to reserve"
				return ["%s → %s   •   %s   •   %d carts"%[N.NAMES[source],N.NAMES[town],Relay.STAGES[stage],carts],action+"   •   "+h.amount(price)+" brass   •   −3% bearing drag"]
			if s.relay_queue.has(town): return [title,"This terminal already has a reservation"]
			if Relay.open(s,town) and Relay.next_stage(s,town)<3:
				return [title,"Use a different cam for the next tier"]
			return relay_status(s,town)
		if dest>=0: return [title,"Drag to another terminal to reserve this cam after its current run"]
		return [title,"Drag to an open cable terminal   •   One cam per working line"]
	if town>=0:
		var tips := relay_status(s,town)
		if s.relay_queue.has(town) and not Relay.active(s,town): tips[1] = "Reserved   •   "+N.NAMES[s.relay_queue[town].table]+" cam starts when both are free"
		return tips
	var built := Relay.built(s)
	var title := "Cable works   •   %d / 12 tiers   •   −%d%% bearing drag"%[built,3*built]
	for i in s.relays:
		if Relay.active(s,i) and (not s.relays[i].has("back") or N.required_shift(s,Relay.torque(s))!=N.Shift.NONE):
			return relay_status(s,i)
	for i in s.relays:
		if map.pawl_ready(s,i):
			return [title,"Visit "+N.NAMES[i]+"   •   Fit a pawl to the rotating terminal"]
	if not s.completed_returns(): return [title,"Visit the cables to return the carts before assigning cams"]
	if s.relay_queue.size()>0: return [title,"%d reserved   •   Drag a ringed gear to the Crown to refund"%s.relay_queue.size()]
	return [title,"Drag a teal table gear to an open cable terminal   •   A for auto shifts"]

static func relay_draw(h, source: int):
	var game = h.game
	var map = game.north
	var s = game.state
	var dragging: bool = map.die_source in [2,4,6,8] and Relay.reserved(s,source)<0
	for town in Tram.ROUTES:
		var dock: Vector2 = map.freight_point(game,town,true)
		if s.relay_queue.has(town):
			var reserved: int = s.relay_queue[town].table
			if reserved==source or (not Relay.active(s,town) and dock.distance_to(h.mouse)<26):
				draw_path(h,reserved,town,true)
		if dragging and Relay.eligible(s,town,source):
			h.ring(dock,26,h.WHITE if dock.distance_to(map.pointer)<=26 else h.GOLD)
		if Relay.active(s,town):
			var table: int = s.relays[town].table
			if (table==source and Relay.reserved(s,source)<0 and not dragging) or dock.distance_to(h.mouse)<26:
				draw_path(h,table,town,false)
	for table in [2,4,6,8]:
		var p: Vector2 = map.tool_point(game,table)
		var busy := Relay.assigned(s,table)>=0
		var tint: Color = h.GOLD if busy else h.MINT
		h.draw_circle(p,20,h.INK)
		h.draw_circle(p,18,tint,false,2,true)
		h.cog(p,13,tint)
		h.draw_circle(p,9,h.INK)
		h.label(p.x-15,p.y+5,str(N.PLAN[table][3]),14,h.WHITE,false,30)
		if Relay.reserved(s,table)>=0:
			h.ring(p,22,h.WHITE)
			if map.die_source==table:
				var crown: Vector2 = map.tool_point(game,9)
				map.arrow(h,p.move_toward(crown,24),crown.move_toward(p,30),h.GOLD,false)
				h.ring(crown,26,h.GOLD)
		if dragging and table==source and p.distance_to(map.pointer)>46:
			map.arrow(h,p.move_toward(map.pointer,23),map.pointer,h.MINT,false)

# Bend around the other badge hit areas. Use opposite sides of the
# chord for a reserved route and the live run sharing its origin.
static func path(game, table: int, town: int, queued: bool) -> PackedVector2Array:
	var map = game.north
	var a: Vector2 = map.tool_point(game,table)
	var b: Vector2 = map.freight_point(game,town,true)
	var avoid := PackedVector2Array()
	for other in Tram.ROUTES:
		if other!=town: avoid.append(map.freight_point(game,other,true))
	for other in [2,4,6,8,9]:
		if other!=table: avoid.append(map.tool_point(game,other))
	return bend(a,b,avoid,queued)

static func bend(a: Vector2,b: Vector2,avoid: PackedVector2Array,queued: bool) -> PackedVector2Array:
	var normal := a.direction_to(b).orthogonal()*(-1 if queued else 1)
	var result := PackedVector2Array()
	var best := -INF
	for distance in [55,88,-55,-88,140,-140,210,-210,300,-300,400,-400]:
		var mid: Vector2 = (a+b)*.5+normal*distance
		var curve := PackedVector2Array()
		var clear := 33.
		for j in 21:
			var t := j*.05
			var p := a.lerp(mid,t).lerp(mid.lerp(b,t),t)
			curve.append(p)
			clear = minf(clear,minf(p.y-96,697-p.y))
			for mark in avoid: clear = minf(clear,p.distance_to(mark))
		if clear>best:
			best = clear
			result = curve
		if clear>=33.: break
	return result

static func draw_path(h, table: int, town: int, queued: bool):
	var points := path(h.game,table,town,queued)
	trace(h,points,queued)

static func trace(h,points: PackedVector2Array,queued: bool):
	var a := points[0]
	var b := points[-1]
	while points.size()>2 and a.distance_to(points[1])<24: points.remove_at(0)
	while points.size()>2 and b.distance_to(points[-2])<28: points.remove_at(points.size()-1)
	points[0] = a.move_toward(points[1],24)
	points[-1] = b.move_toward(points[-2],28)
	var tint: Color = h.WHITE if queued else h.MINT
	h.draw_polyline(points,h.INK,7,true)
	h.draw_polyline(points,tint,2 if queued else 3,true)
	var tip := points[-1]
	var dir := tip.direction_to(b)
	var side := dir.orthogonal()*6
	h.draw_colored_polygon(PackedVector2Array([tip+dir*4,tip-dir*9+side,tip-dir*9-side]),tint)
