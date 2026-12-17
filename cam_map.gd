extends RefCounted
## Operate the Crown from the same projecting gear badges as tooling.
const N = preload("res://north.gd")

static func route(game, source: int, pointer: Vector2) -> bool:
	var map = game.north
	if map.crown_drop(game): return N.cancel_cam(game.state,source)
	return N.program_cam(game.state,source,map.die_at(game,pointer))

static func status(s, job: Dictionary) -> Array:
	var title := "%s → %s"%[N.NAMES[job.press],N.NAMES[job.table]]
	if s.shafts[4]<job.start-1e-8:
		return [title+"   •   Queued","Drag either queued gear to the Crown for a full refund"]
	if s.shafts[4]>=job.finish-1e-8:
		return [title+"   •   Cam fitted","+%d%% base value per blank at the %s"%[job.batch,N.NAMES[job.table]]]
	var cutting: bool = N.cam_head(s,job)==job.press
	var progress := N.cam_fraction(s,job)
	title += "   •   %s %d / %d"%["Pressing" if cutting else "Finishing",floori(progress*job.batch),job.batch]
	var load := N.cam_load(s)
	var shift := N.required_shift(s,load)
	if shift!=N.Shift.NONE:
		return [title,"%.1f N·m needed   •   %.1f available   •   %s or A for auto"%[load,N.forecast(s,s.couplings[4]).x,N.ACTIONS[shift]]]
	var next := "Drag another gold gear to a teal gear to queue" if N.pending_cams(s)<2 and s.cam_orders.size()<4 else "Governor shifts at handoff" if s.governor else "A for automatic shifts"
	if cutting and job.balanced.size()<N.valves(job.press):
		next = "Visit "+N.NAMES[job.press]+" to balance valves"
		if N.pending_cams(s)<2 and s.cam_orders.size()<4: next += "   •   Or queue another pair"
	return [title,"%.1f N·m load   •   "%load+next]

static func tip(h, source: int) -> Array:
	var game = h.game
	var map = game.north
	var s = game.state
	var job := N.cam_for(s,source)
	if not job.is_empty(): return status(s,job)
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
	var dragging: bool = map.die_source in N.PRESSES and N.cam_for(s,source).is_empty() and N.pending_cams(s)<2
	if dragging:
		var p: Vector2 = map.tool_point(game,source)
		if p.distance_to(map.pointer)>48:
			map.arrow(h,p.move_toward(map.pointer,25),map.pointer,h.GOLD,false)
	var center: Vector2 = map.tool_point(game,9)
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
