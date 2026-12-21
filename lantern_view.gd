extends RefCounted
const L = preload("res://lantern.gd")
const ENTRY := Rect2(472,588,336,66)
const NEXT := Rect2(1041,126,180,47)
const COLORS := [Color("6aefdf"),Color("ffb556"),Color("fa899b"),Color("b8abff")]
const NAMES := ["Jade","Amber","Rose","Iris"]
var inside := false
var banner := preload("res://banner_view.gd").new()
const CAM := Rect2(328,577,624,82)
var fitting := false
var sealed := false
var planning := false
var held := -1
var grab_point := Vector2.INF
var selected := -1
var seen := -1
var aboard := false
var note := ""
var preview_key := []
var loads := []
var empty_rate := 0.
var loaded_rates := []

func number(s) -> int:
	return mini(L.SIZE-1,L.count(s)+int(planning and L.can_book(s)))

func plate(k: int) -> Rect2:
	return Rect2(170+k*238,568,226,105)

func dock(d,line,v,g) -> Vector2:
	var n := number(g.state)
	var ends := L.B.ends(L.link(n))
	return g.screen_point(v.root.to_global(d.origin(line,v,ends[int(L.west(n))])+Vector3.UP*d.height(line,ends.x)))

func pose(d,map,b,trip,h: float,s,i: int):
	if not b.has("cars"):
		var c = map.city
		b.cars = [b.car]
		for k in range(1,4):
			var car = c.group(b.rig,Vector3.ZERO)
			d.shoe(c,car)
			c.drum(car,Vector3.UP*.50,.215,.30,COLORS[k],-1,10)
			for j in k:
				c.drum(car,Vector3.UP*(.39+.09*j),.23,.025,c.LIT,-1,10)
			c.drum(car,Vector3.UP*.72,.325,.14,COLORS[k],.06,10)
			map.Batch.bake_upright(car,c.metal)
			b.cars.append(car)
	for k in range(1,4):
		d.ride(b,b.cars[k],L.phase(b,trip,k,h))

	var job: Dictionary = s.fleet.lantern.live if L.active(s) else {}
	var loaded: bool = not job.is_empty() and job.aboard and L.link(job.n)==i
	if loaded and not b.has("parcel"):
		var c = map.city
		b.parcel = c.group(b.rig,Vector3.ZERO)
		c.box(b.parcel,Vector3.UP*.883,Vector3(.37,.16,.32),d.INK)
		c.box(b.parcel,Vector3.UP*.883,Vector3(.086,.167,.33),d.GOLD)
		c.box(b.parcel,Vector3.UP*.883,Vector3(.38,.168,.06),c.LIT)
		map.Batch.bake_upright(b.parcel,c.metal)
		# Separate from the parcel batch so the seal arrives on the stamp beat.
		b.seal = c.group(b.parcel,Vector3.UP*.967)
		c.drum(b.seal,Vector3.UP*.018,.136,.036,d.GOLD,.128,10)
		c.drum(b.seal,Vector3.UP*.045,.098,.018,Color("ce4138"),-1,10)
		map.Batch.bake_upright(b.seal,c.metal)
	if b.has("parcel"):
		b.parcel.visible = loaded
		if loaded:
			b.parcel.transform = b.cars[job.car].transform
			b.seal.visible = job.sealed

func gate(d,line,v,g) -> Vector2:
	var i := L.link(L.count(g.state))
	var n := L.B.ends(i).x
	var center: Vector3 = d.origin(line,v,n)+Vector3.RIGHT*L.B.SPAN*.5+Vector3.UP*d.height(line,n)
	return g.screen_point(v.root.to_global(center))+Vector2(0.,-99.)

func travel(g):
	g.north.view_rail(g,-13)
	g.survey.arrive(g)

func enter(g):
	if not L.open(g.state): return
	inside = true
	banner.inside = false
	planning = false
	held = -1
	selected = -1
	seen = L.count(g.state)
	fitting = false
	sealed = false
	aboard = false
	note = ""
	travel(g)

func tick(g):
	if banner.inside: return banner.tick(g)
	var s = g.state
	var now := L.count(s)
	if now!=seen:
		seen = now
		fitting = false
		sealed = false
		g.play_sound(g.FINISH,-10.)
		if not planning:
			selected = -1
			held = -1
			if now<L.SIZE and now>0: g.north.sunline.line.bridge.handoff(g,L.link(now-1),L.link(now))
		planning = false
		note = ""
	var loaded: bool = L.active(s) and s.fleet.lantern.live.aboard
	if loaded and not aboard: g.play_sound(g.SEAT,-11.)
	aboard = loaded
	var stamped: bool = loaded and s.fleet.lantern.live.sealed
	if stamped and not sealed and L.fitted(s,s.fleet.lantern.live.car): g.play_sound(g.SEAT,-8.)
	sealed = stamped

func hit_stamp(d,line,v,g,p: Vector2) -> bool:
	var s = g.state
	var job: Dictionary = s.fleet.lantern.live
	var link := L.link(job.n)
	if link<d.links.size() and d.links[link].has("parcel"):
		var box: Node3D = d.links[link].parcel
		if box.visible and p.distance_to(g.screen_point(box.global_position+Vector3.UP*.88))<48.: return true
	return Rect2(gate(d,line,v,g)-Vector2(96,31),Vector2(192,62)).has_point(p)

func car_point(g,car: Node3D) -> Vector2:
	return g.screen_point(car.global_position+Vector3.UP*.80)

# The shoe faces out along the belt normal. Follow it around the end
# pulleys so the badge never jumps between sides of the car.
func marker(g,car: Node3D,hub: Vector2) -> Vector2:
	var p := car_point(g,car)
	var normal := car.global_basis.x
	var projected: Vector2 = g.screen_point(car.global_position+Vector3.UP*.80+normal)-p
	var q := p+projected.normalized()*68.
	if q.distance_to(hub)<88.: q = hub+(q-hub).normalized()*88.
	return q

func pick_car(d,g,p: Vector2,hub: Vector2) -> int:
	var i := L.link(number(g.state))
	if i>=d.links.size() or not d.links[i].has("cars"): return -1
	var best := 30.
	var hit := -1
	for k in 4:
		var car: Node3D = d.links[i].cars[k]
		var distance := minf(p.distance_to(car_point(g,car)),p.distance_to(marker(g,car,hub)))
		if distance<best:
			hit = k
			best = distance
	return hit

func press(d,line,v,g,p: Vector2):
	if banner.inside: return banner.press(d,line,v,g,p)
	held = -1
	grab_point = Vector2.INF
	note = ""
	if not planning and CAM.has_point(p) and L.can_fit(g.state):
		held = 9
		return
	if d.BACK.has_point(p): held = 4
	elif banner.M.open(g.state) and banner.ENTRY.has_point(p): held = 8
	elif NEXT.has_point(p): held = 5
	elif L.active(g.state) and not planning:
		if hit_stamp(d,line,v,g,p): held = 7
	elif planning or not L.active(g.state):
		for k in 4:
			if plate(k).has_point(p): held = k
		if held>=0: return
		var hub := dock(d,line,v,g)
		var distance := p.distance_to(hub)
		if distance<48. or (selected>=0 and distance<74.):
			held = 6
			return
		held = pick_car(d,g,p,hub)
		if held>=0: grab_point = p
		elif distance<74.: held = 6

func release(d,line,v,g,p: Vector2):
	if banner.inside: return banner.release(d,line,v,g,p)
	var pick := held
	var tapped_car := grab_point.is_finite() and p.distance_to(grab_point)<10.
	grab_point = Vector2.INF
	held = -1
	var s = g.state
	if pick==9 or fitting:
		var armed := fitting
		fitting = false
		if L.can_fit(s) and not planning:
			if pick==9 and CAM.has_point(p):
				fitting = not armed
				return
			if (pick==9 or pick==7) and hit_stamp(d,line,v,g,p) and L.fit(s):
				g.play_sound(g.LATCH,-7.)
				g.save()
				return
		if pick==9: return
	if pick==4 and d.BACK.has_point(p):
		inside = false
		d.enter(line,v,g)
		return
	if pick==8 and banner.ENTRY.has_point(p): return banner.enter(g)
	if L.count(s)>=L.SIZE: return
	if pick==5 and NEXT.has_point(p) and L.active(s):
		if L.can_book(s):
			planning = not planning
			selected = -1
			travel(g)
		elif L.cancel(s):
			g.play_sound(g.LATCH,-13.)
			g.save()
		return
	if L.active(s) and not planning:
		if pick==7 and hit_stamp(d,line,v,g,p) and L.stamp(s):
			g.play_sound(g.SEAT,-8.)
			g.save()
		return
	if pick in range(4): selected = pick
	elif pick!=6: return
	if tapped_car or selected<0 or p.distance_to(dock(d,line,v,g))>=74.: return
	if L.send(s,selected):
		g.play_sound(g.LATCH,-9.)
		if planning: travel(g)
		planning = false
		selected = -1
		g.save()
	else: note = "Need 200M brass" if s.brass<L.COST else "Finish the current job first"

# The car phase changes every frame. Only recompute the gearbox forecast
# when the line changes, or at four Hz while the spring is winding down.
func preview(s,n: int):
	var key := [n,s.couplings[4],s.drive,s.governor,s.Honey.gear(s),s.Honey.shifting(s),
		s.North.cam_load(s),Time.get_ticks_msec()/250]
	if preview_key==key: return
	preview_key = key
	loads.clear()
	loaded_rates.clear()
	empty_rate = L.velocity(s,0.)
	for k in 4:
		var job := L.offer(s,n,k)
		if k>0 and n>=L.B.LINKS:
			# Mail and express use a common payload on all four cars.
			loads.append(loads[0])
			loaded_rates.append(loaded_rates[0])
		else:
			loads.append(L.line_load(s,job))
			loaded_rates.append(L.velocity(s,L.tension_load(job)))

func cam_panel(h,s,job: Dictionary,pad: Vector2):
	var car: int = job.car
	var mark := L.next_mark(s)
	var ready := L.can_fit(s)
	var ink: Color = h.GOLD if ready else h.MINT if L.fitted(s,car) else h.EDGE
	h.panel(CAM.position.x,CAM.position.y,CAM.size.x,CAM.size.y,h.INK,ink,14)
	for k in 4:
		var p := Vector2(366+43*k,618)
		h.draw_circle(p,18.,COLORS[k],false,2.,true)
		if L.fitted(s,k):
			h.cog(p,14.,COLORS[k])
			if k==car:
				h.draw_arc(p,21.,-PI*.5,TAU*L.progress(s)-PI*.5,40,h.GOLD,2.,true)
		else: h.label(p.x-18,p.y+6,str(k+1),16,COLORS[k],true,36)
		if k==car: h.draw_line(p+Vector2(-12,25),p+Vector2(12,25),h.GOLD,3.,true)
	var title := "Stamp cam   •   %d / %d trade"%[L.reward(s),mark]
	var tip := "Automate one car with each cam"
	if L.available(s):
		title = "Stamp cam ready"
		tip = "Hand stamp a car to fit its cam"
	if L.fitted(s,car):
		title = NAMES[car]+"   •   Cam fitted" if job.sealed else NAMES[car]+"   •   Auto stamp at centre"
		tip = "All four cams fitted" if not mark else "Spare cam ready for another car" if L.available(s) else "Next cam   •   %d / %d trade"%[L.reward(s),mark]
	elif ready:
		title = "Automate "+NAMES[car]+"   •   Keep all trade"
		tip = "Tap the stamp above to fit" if fitting else "Drag this panel to the stamp or tap both"
		if held==9 or fitting:
			h.panel(pad.x-102,pad.y-37,204,74,Color.TRANSPARENT,h.GOLD,16)
			if held==9: h.cog(h.mouse,22.,h.GOLD)
	elif L.available(s) and L.progress(s)>.65:
		tip = "Try a hand stamp on the next delivery"
	h.label(525,611,title,18,h.GOLD if ready else h.WHITE,true,418)
	h.label(525,637,tip,16,h.MINT,false,418)

func overlay(d,line,v,h) -> Array:
	if banner.inside: return banner.overlay(d,line,v,h)
	var g = h.game
	var s = g.state
	var n := number(s)
	var i := L.link(n)
	var pair := L.B.ends(i)
	var side := int(L.west(n))
	var live := L.active(s)
	var finished := L.count(s)==L.SIZE
	var earned := L.cards(s) if n>=L.EXPRESS else 0
	var cards := "1 card" if earned==1 else "%d cards"%earned
	var omega: float = s.Honey.rpm(s)*TAU/60.
	var title := "%s   •   %d / 99   •   +%d trade"%[L.SERVICES[n/33],L.count(s),L.reward(s)]
	h.panel(89,126,151,47,h.INK,h.EDGE,12)
	h.label(89,157,"Skybridges",17,h.WHITE,true,151)
	h.panel(250,110,780,85,h.INK,h.EDGE,14)
	var route := "%s    →    %s"%[g.survey.PLACE[pair[side]],g.survey.PLACE[pair[1-side]]]
	h.label(250,144,"All three services restored" if finished else ("Reserve   •   " if planning else "")+route,22,h.GOLD,true,780)
	if finished:
		h.panel(472,582,336,66,h.GOLD,d.INK,14)
		h.label(472,624,"Banner Looms   •   %d / 33"%(banner.M.count(s)/4),20,d.INK,true,336)
		h.label(250,174,"%s earned   •   Each sets bands 2–4 on one loom"%cards if earned else "Try a new pattern on each of the 33 looms",17,h.WHITE,false,780)
		return [title,"V   •   See the whole line"]
	var unit: float = s.North.overdrive_unit(s)
	var task := "Heavier cargo earns more trade"
	if side: task = "Mail request   •   %s   •   +45 trade"%NAMES[L.requested(n)]
	elif n>=L.EXPRESS: task = "Three different cars earn a pattern card and +90 trade"
	var tip := "Drag a car or number to gold   •   200M brass"
	var job: Dictionary = s.fleet.lantern.live if live else {}
	if live:
		var remain: float = (job.drop if job.aboard else job.pickup)-s.Honey.travel(s)
		var eta := "%s in %.1f s"%["Delivery" if job.aboard else "Pickup",maxf(0.,remain)/omega] if omega>.001 else "Drive stopped   •   Try Reduction"
		if planning: tip = eta+"   •   Drag to gold to reserve"
		else:
			var payout := L.payout(s,job)
			task = "%s   •   %s   •   +%d trade   •   %s"%[NAMES[job.car],eta,payout,h.trade_yield(unit,payout)]
			tip = "%.2f m/s   •   %.1f N·m on line"%[omega*job.rate,s.North.cam_load(s)]
		var booked: bool = not s.fleet.lantern.queue.is_empty()
		if booked: tip += "   •   %s reserved"%NAMES[s.fleet.lantern.queue.car]
		if booked or L.can_book(s):
			h.panel(1041,126,180,47,h.INK,h.MINT,12)
			h.label(1041,157,"Cancel booking" if booked else "Watch current" if planning else "Next crossing",17,h.MINT,true,180)
	var loading := not live or planning
	if loading:
		preview(s,n)
		if n>=L.EXPRESS: task = "3 different cars   •   Pattern card +90 trade   •   %.1f N·m"%loads[0]
	task += "   •   Yield in Overdrive" if loading else " in Overdrive"
	h.label(250,174,task,17,h.WHITE,false,780)
	var hub := dock(d,line,v,g) if loading else Vector2.ZERO
	if loading:
		if L.available(s):
			title = "%s   •   %d / 99   •   Stamp cam ready"%[L.SERVICES[n/33],L.count(s)]
		elif L.next_mark(s)>0:
			title = "%s   •   %d / 99   •   Next cam  %d / %d trade"%[L.SERVICES[n/33],L.count(s),L.reward(s),L.next_mark(s)]
		if selected>=0:
			tip = "Tap gold to %s %s   •   200M brass"%["reserve" if planning else "load",NAMES[selected]]
		h.draw_circle(hub,57.,d.INK,false,11.,true)
		h.draw_circle(hub,57.,h.GOLD,false,5.,true)
		h.panel(hub.x-41,hub.y-18,82,36,h.GOLD,d.INK,11)
		h.label(hub.x-41,hub.y+6,"Book" if planning else "Load",17,d.INK,true,82)
		for k in 4:
			var offer := L.offer(s,n,k)
			var r := plate(k)
			var tint: Color = h.GOLD if selected==k or held==k else COLORS[k]
			h.panel(r.position.x,r.position.y,r.size.x,r.size.y,h.INK,tint,14)
			var payout := L.payout(s,offer)
			var nameplate := "%d  %s  +%d trade"%[k+1,NAMES[k],payout]
			if L.fitted(s,k): nameplate = "%d  %s  Auto +%d"%[k+1,NAMES[k],payout]
			h.label(r.position.x,593,nameplate,18,COLORS[k],true,226)
			var span := L.times(s,offer,empty_rate,loaded_rates[k])
			var label := ("Transfer" if planning else "Pickup")+" ~%.1f s"%span.x if is_finite(span.x) else "Stopped"
			if not is_finite(span.y): label = "Stall   •   Check drive"
			elif n>=L.EXPRESS: label = "Pickup %.1fs  •  End %.1fs"%[span.x,span.y]
			h.label(r.position.x,616,h.trade_yield(unit,payout),16,h.MINT,false,226)
			h.label(r.position.x,639,label,16,h.WHITE,false,226)
			var detail := "%.1f N·m on line"%loads[k]
			var ink: Color = h.FAINT
			if n>=L.EXPRESS:
				var prev := L.previous(s,n)
				if L.completes(s,n,k):
					detail = "Card   •   +90 included"
					ink = h.GOLD
				elif prev.size()==2 and prev[0]==prev[1]: detail = "New relay next"
				elif prev.has(k): detail = "Repeat   •   No card"
				elif prev.size()==1: detail = "Keeps relay open"
				else: detail = "First +24   •   Booked +32" if planning else "First pickup +24"
			h.label(r.position.x,661,detail,16,ink,false,226)
		if held in range(4): h.draw_circle(h.mouse,19.,COLORS[held],false,4.,true)
	else:
		var pad := gate(d,line,v,g)
		var ready := L.aligned(s) and not L.fitted(s,job.car)
		var tint: Color = h.MINT if job.sealed else h.GOLD if ready else h.EDGE
		var caption := "Sealed  +25 trade" if job.sealed else "Stamp  +25 trade" if ready else "Passed" if L.progress(s)>.65 else "Stamp at centre"
		if L.automatic(s,job): caption = "Auto  +25 trade"
		if fitting or held==9: caption = "Fit "+NAMES[job.car]+" cam"
		h.panel(pad.x-96,pad.y-31,192,62,h.GOLD if ready and not job.sealed else h.INK,tint,13)
		h.label(pad.x-96,pad.y+1,caption,17,d.INK if ready and not job.sealed else h.WHITE,true,192)
		var a := pad+Vector2(-76,17)
		h.draw_line(a,a+Vector2(152,0),d.INK,9.,true)
		h.draw_line(a+Vector2(53.2,0),a+Vector2(98.8,0),h.MINT,6.,true)
		h.draw_circle(a+Vector2(152.*(1.-L.progress(s) if side else L.progress(s)),0),6.,h.WHITE,true,-1.,true)
		cam_panel(h,s,job,pad)
	if n>=L.EXPRESS:
		var prev := L.previous(s,n)
		var path := PackedStringArray()
		for k in prev: path.append(NAMES[k])
		var pick := (held if held in range(4) else selected) if loading else int(job.car)
		if pick>=0: path.append(NAMES[pick])
		while path.size()<3: path.append("…")
		title = "Relay %d/11   •   %s   •   %s"%[1+(n-L.EXPRESS)/3," → ".join(path),cards]
		if not loading and L.completes(s,n,job.car):
			tip = "Pattern card on delivery   •   Sets bands 2–4 on one loom"
		elif loading and pick>=0:
			tip = "Tap gold   •   200M brass   •   %.1f N·m   •   First +24   •   Booked +32"%loads[pick]
	if i<d.links.size() and d.links[i].has("cars"):
		for k in 4:
			if not loading and job.car!=k: continue
			var car = d.links[i].cars[k]
			var p := car_point(g,car)
			var q := marker(g,car,hub) if loading else p+Vector2(0,64)
			if loading and (held==k or selected==k):
				h.draw_circle(p,21.,h.GOLD,false,3.,true)
				h.draw_circle(q,23.,h.GOLD,false,3.,true)
				if held==k: h.draw_line(p,h.mouse,h.GOLD,2.,true)
			h.draw_line(p,q,COLORS[k],2.,true)
			h.draw_circle(q,18.,COLORS[k],true,-1.,true)
			h.label(q.x-18,q.y+6,str(k+1),17,d.INK,true,36)
	return [title,note if note else tip]
