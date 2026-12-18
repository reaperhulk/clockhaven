extends RefCounted
const S = preload("res://night_signals.gd")
const COLORS := [Color("fff1c4"),Color("56ffdd"),Color("ffad51")]
const NAMES := ["Proof","Jade","Amber"]
var held := -1
var step := -1
var seen := -1
var last := -1
var selected := -1
var pressed := -1
var targets := []
var perfect := 0
var result := ""
var rays := []
var runner: MeshInstance3D
var trail: MeshInstance3D
var pool := []
var origin: Node3D

func tip(w,i: int) -> Vector3:
	return w.towers[i].head.position+Vector3.UP*3.12

func screen(w,g,i: int) -> Vector2:
	return g.screen_point(origin.to_global(tip(w,i)))

func sync(w,line,map,s):
	if origin!=line.bridge.root:
		origin = line.bridge.root
		last = -1
		rays.clear()
		pool.clear()
		runner = null
	if pool.is_empty():
		pool = [w.pearl,map.city.finish_for("54ebed"),map.city.finish_for(map.city.LIT)]
		var sphere := SphereMesh.new()
		sphere.radius = .36
		sphere.height = .72
		sphere.radial_segments = 16
		sphere.rings = 8
		runner = map.city.part(origin,sphere,Vector3.ZERO,map.city.LIT)
		var beam := BoxMesh.new()
		beam.size = Vector3(1.,.14,.14)
		trail = map.city.part(origin,beam,Vector3.ZERO,map.city.LIT)
		for node in [runner,trail]: node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for k in [1,2]:
			var ray := MultiMeshInstance3D.new()
			var mesh := BoxMesh.new()
			mesh.size = Vector3(1.,.205,.205)
			ray.multimesh = MultiMesh.new()
			ray.multimesh.mesh = mesh
			ray.multimesh.transform_format = MultiMesh.TRANSFORM_3D
			ray.multimesh.instance_count = S.SIZE
			ray.material_override = pool[k]
			ray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			origin.add_child(ray)
			rays.append(ray)
	var key := S.count(s)
	var moving := -1
	if S.active(s) and s.fleet.beacons.relay.has("record"):
		moving = s.fleet.beacons.relay.id
		key += moving+1
	if last!=key:
		var totals := [0,0]
		for pair in s.fleet.beacons.get("rays",[]):
			var i: int = pair[0]
			if i==moving: continue
			var k: int = pair[1]-1
			var a := tip(w,i)
			var b := tip(w,i+1)
			rays[k].multimesh.set_instance_transform(totals[k],span(a,b))
			totals[k] += 1
		for k in 2: rays[k].multimesh.visible_instance_count = totals[k]
		last = key
		if S.count(s)==S.SIZE and (moving<0 or targets.is_empty()):
			targets.clear()
			perfect = 0
			for record in S.SIZE:
				var goal := S.target(s,record)
				targets.append(goal)
				if S.best(s.fleet.beacons.rays[record])==goal: perfect += 1
	trail.visible = false
	runner.visible = S.active(s)
	if runner.visible:
		var d: Dictionary = s.fleet.beacons.relay
		var i := S.sender(d,d.step)
		var j := S.sender(d,d.step+1)
		runner.position = tip(w,i).lerp(tip(w,j),S.progress(s))
		runner.material_override = pool[maxi(0,d.color)]
		var a := tip(w,i)
		if a.distance_squared_to(runner.position)>.01:
			trail.visible = true
			trail.transform = span(a,runner.position)
			trail.material_override = runner.material_override

func span(a: Vector3,b: Vector3) -> Transform3D:
	var x := b-a
	var basis := Basis(x,Vector3.BACK.cross(x).normalized(),Vector3.BACK)
	return Transform3D(basis,(a+b)*.5)

func reset():
	if is_instance_valid(runner): runner.queue_free()
	if is_instance_valid(trail): trail.queue_free()
	for r in rays:
		if is_instance_valid(r): r.queue_free()
	rays.clear()
	pool.clear()
	origin = null
	last = -1
	selected = -1
	result = ""
	pressed = -1
	seen = -1
	held = -1

func tick(g):
	var s = g.state
	if not S.active(s):
		if seen>=0:
			if s.fleet.beacons.has("result"):
				var r: Dictionary = s.fleet.beacons.result
				var difference: int = r.score-r.previous
				result = "Link %d   •   %d points   •   "%[r.index+1,r.score]
				if difference<=0: result += "Best kept"
				elif S.archived(s.fleet.beacons.rays[r.index]): result += "New record"
				else: result += "+%d trade"%difference
			g.play_sound(g.BELL,-7.)
			g.north.view_rail(g,-13)
			g.save()
		seen = -1
		held = -1
		return
	var d: Dictionary = s.fleet.beacons.relay
	if seen>=0 and seen!=d.step:
		g.play_sound(g.STARTER_NOTES[[0,2,4][d.get("heard",0)]],-8.)
		g.save()
	seen = d.step

func tray(k: int) -> Rect2:
	return Rect2(431+218*(k-1),540,200,90)

func midpoint(w,g,record: int) -> Vector2:
	var i: int = g.state.fleet.beacons.rays[record][0]
	return (screen(w,g,i)+screen(w,g,i+1))*.5

func marker(w,g,p: Vector2) -> int:
	var index := -1
	var gap := 21.
	for record in S.SIZE:
		var dist := midpoint(w,g,record).distance_to(p)
		if dist<gap:
			gap = dist
			index = record
	return index

func link(s,row: int) -> int:
	if selected<0: return S.next(s,row)
	var i: int = s.fleet.beacons.rays[selected][0]
	return i if s.Parade.row_of(i)==row else -1

func press(w,g,p: Vector2):
	result = ""
	pressed = -1
	held = -1
	var s = g.state
	if S.active(s):
		var d: Dictionary = s.fleet.beacons.relay
		step = d.step+int(d.color>=0)
		for k in [1,2]:
			if tray(k).has_point(p) and S.allowed(d,step,k): held = k
		return
	step = -1
	held = nearest(w,g,p)
	if held<0 and S.count(s)==S.SIZE:
		pressed = marker(w,g,p)
		if selected>=0 and selected!=pressed: pressed = -1

func nearest(w,g,p: Vector2) -> int:
	var s = g.state
	var pick := -1
	var best := 21.
	for row in 8:
		var i := link(s,row)
		if i<0: continue
		for side in 2:
			var dist := p.distance_to(screen(w,g,i+side))
			if dist<best:
				best = dist
				pick = 2*row+side
	return pick

func release(w,g,p: Vector2):
	var pick := held
	held = -1
	var s = g.state
	if pick<0:
		if pressed>=0 and not S.active(s) and marker(w,g,p)==pressed:
			selected = -1 if selected==pressed else pressed
			g.play_sound(g.LATCH,-13.)
		pressed = -1
		return
	if step<0:
		var i := link(s,pick/2)
		if i<0 or p.distance_to(screen(w,g,i+1-pick%2))>25.: return
		if selected>=0:
			if not S.replay(s,selected,pick%2): return
			selected = -1
		elif not S.begin(s,pick/2,pick%2): return
		seen = 0
		g.north.view_rail(g,-13)
	else:
		if not S.active(s): return
		var d: Dictionary = s.fleet.beacons.relay
		if p.distance_to(screen(w,g,S.sender(d,step)))>56. or not S.pick(s,step,pick): return
	g.play_sound(g.LATCH,-8.)
	g.save()

func duration(plan: Vector2) -> String:
	return "%.1f s"%(120./plan.y) if plan.y>.01 else "Stall"

func compare(w,h,pick: int):
	var g = h.game
	var s = g.state
	var row: int = g.state.Parade.row_of(g.state.fleet.beacons.rays[selected][0]) if selected>=0 else pick/2
	var i := link(s,row)
	if i<0: return
	var a := screen(w,g,i)
	var b := screen(w,g,i+1)
	var y := 513 if maxf(a.y,b.y)<480 else 255
	var vertical := absf(a.y-b.y)>absf(a.x-b.x)
	var reverse := a.y>b.y if vertical else a.x>b.x
	h.panel(327,y,626,136,h.INK,h.EDGE,16)
	var order := S.message(s,row,i,0,selected)
	h.label(327,y+29,"Message   •   %d jade   +   %d amber"%[order.total-1-order.amber,order.amber],18,h.WHITE,true,626)
	for slot in 2:
		var side := 1-slot if reverse else slot
		var x := 340+slot*306
		var d := S.message(s,row,i,side,selected)
		var plan := S.forecast(s,d,0,0)
		var ink = h.GOLD if pick>=0 and side==pick%2 else h.WHITE
		h.panel(x,y+41,294,83,h.PANEL,ink,11)
		var end: String = ["Top","Bottom"][slot] if vertical else ["Left","Right"][slot]
		var lens: String = ["Clear","Jade","Amber"][S.lens(s,i+side)]
		h.label(x,y+66,"%s lamp   •   %s"%[end,lens],17,ink,true,294)
		h.label(x,y+90,"First pass   %s   •   %.1f N·m"%[duration(plan),plan.x],15,h.WHITE,false,294)
		var cap := S.ceiling(s,d)
		var offer := "Up to +%d trade"%cap
		if selected>=0:
			var pair: Array = s.fleet.beacons.rays[selected]
			offer = "%d points   •   "%cap+("Record only" if S.archived(pair) else "+%d trade"%maxi(0,cap-S.best(pair)))
		h.label(x,y+112,offer,16,h.MINT,false,294)

func overlay(w,h) -> Array:
	var g = h.game
	var s = g.state
	var title := "Night Signals   •   %d / 25 links   •   +%d trade"%[S.count(s),s.Beacons.reward(s)]
	if not S.active(s):
		if S.count(s)==S.SIZE:
			var hot := marker(w,g,h.mouse)
			title = "Night Signals   •   All 25 links perfect" if perfect==S.SIZE else "Night Signals   •   %d / 25 perfect"%perfect
			for record in S.SIZE:
				if selected>=0: break
				var at := midpoint(w,g,record)
				var done: bool = S.best(s.fleet.beacons.rays[record])==targets[record]
				var tint = h.WHITE if hot==record else h.MINT if done else h.GOLD
				h.draw_circle(at,12.,h.INK)
				h.draw_circle(at,10.,tint,false,2.,true)
				if done: h.draw_circle(at,5.,tint)
			var index := selected if selected>=0 else hot
			if index<0:
				return [title,result if result else "Select a beam to replay   •   Mint marks a perfect score"]
			var pair: Array = s.fleet.beacons.rays[index]
			title = "Link %d   •   Best %d / %d   •   %d perfect"%[index+1,S.best(pair),targets[index],perfect]
			if selected<0: return [title,"Select the beam   •   Your best score is safe"]
		var pick := held if held>=0 else nearest(w,g,h.mouse)
		for row in 8:
			var i := link(s,row)
			if i<0 or (held>=0 and row!=held/2): continue
			var a := screen(w,g,i)
			var b := screen(w,g,i+1)
			h.draw_line(a,b,h.INK,6.,true)
			h.draw_line(a,b,h.GOLD,2.,true)
			for j in 2:
				var at := a if j==0 else b
				h.draw_circle(at,14.,h.INK)
				h.draw_circle(at,11.,h.GOLD if held<0 or held==row*2+j else h.MINT,false,2.,true)
				h.draw_circle(at,5.,COLORS[S.lens(s,i+j)])
				if pick==row*2+j:
					h.draw_circle(at,18.,h.GOLD,false,2.,true)
					var dest := b if j==0 else a
					if at.distance_to(dest)>60.:
						g.north.arrow(h,at.lerp(dest,.38),at.lerp(dest,.62),h.MINT,false)
		if selected>=0:
			if pick<0:
				var centre := midpoint(w,g,selected)
				h.draw_circle(centre,13.,h.INK)
				for side in [-1,1]:
					var line := Vector2(5.,side*5.)
					h.draw_line(centre-line,centre+line,h.WHITE,2.,true)
			compare(w,h,pick)
			return [title,"Drag between lamps to replay   •   Tap the centre to close"]
		if pick>=0:
			compare(w,h,pick)
			return [title,"Drag to the other ring   •   Match lenses and queue early"]
		return [title,"Hold a gold ring to compare   •   Drag to the other ring to send"]
	var d: Dictionary = s.fleet.beacons.relay
	var next: int = d.step+int(d.color>=0)
	var i := S.sender(d,next)
	var at := screen(w,g,i)
	var replay := d.has("record")
	if replay:
		var pair: Array = s.fleet.beacons.rays[d.record]
		title = "Replay   •   Best %d / %d   •   %s"%[S.best(pair),targets[d.record],"Record only" if S.archived(pair) else "Earn the difference"]
	var waiting: bool = d.color<0
	var amber: int = d.amber-d.sent
	var help := "Drag a colour to the ring   •   Includes +10 for queuing early"
	var rpm: float = s.Honey.rpm(s)*s.Beacons.ratio(s,S.sender(d,d.step))
	var status := "Ready for the next colour" if waiting else "%s   •   %.1f rpm   •   %d%%"%[NAMES[d.color],rpm,100*S.progress(s)]
	if not waiting:
		var pos: Vector2 = g.screen_point(runner.global_position)
		var dir := pos.direction_to(at)
		h.draw_circle(pos,17.,h.INK,false,5.,true)
		h.draw_circle(pos,17.,COLORS[d.color],false,2.,true)
		if pos.distance_to(at)>95.:
			g.north.arrow(h,pos+dir*22.,pos+dir*42.,COLORS[d.color],false)
	if next<d.total:
		h.draw_circle(at,46.,h.INK,false,6.,true)
		h.draw_circle(at,46.,COLORS[d.queued] if d.queued else h.MINT,false,3.,true)
		if held>=1: h.draw_line(tray(held).get_center(),h.mouse,COLORS[held],3.,true)
		for k in [1,2]:
			var box := tray(k)
			var left: int = amber if k==2 else d.total-next-amber
			var tint = COLORS[k] if left else h.FAINT
			var x := box.position.x
			h.panel(x,540,200,90,h.INK,tint,14)
			h.label(x,568,"%s   × %d"%[NAMES[k],left],19,tint,true,200)
			if left:
				var plan := S.forecast(s,d,next,k)
				var time := duration(plan)
				h.label(x,593,"%.1f N·m   •   %s"%[plan.x,time],15,tint,false,200)
				var hint := "Queued" if d.queued==k else "Lens match" if S.lens(s,i)==k else "Send"
				h.label(x,616,"%s   •   +%d %s"%[hint,S.offer(s,d,next,k),"pts" if replay else "trade"],14,h.WHITE,false,200)
			else: h.label(x,606,"All sent",15,h.FAINT,false,200)
		if waiting: help = "Signal held   •   Drag a colour to the ring to continue"
		elif d.queued: help = NAMES[d.queued]+" queued   •   Includes +10 for queuing early"
	else: help = "Final signal   •   A new best replaces the beam" if replay else "Final signal   •   The last colour sets the permanent beam"
	if not waiting and rpm<.001: help = "Stalled   •   Press 1 for Reduction"
	h.panel(433,144,414,76,h.INK,h.EDGE,14)
	h.label(433,175,"Pass %d / %d   •   %d %s"%[d.step+1,d.total,d.gain,"points" if replay else "trade"],20,h.GOLD,true,414)
	h.label(433,204,status,17,h.WHITE,false,414)
	return [title,help]
