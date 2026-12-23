extends RefCounted
const B = preload("res://skybridge.gd")
const U := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const INK := Color("11273d")
const GOLD := Color("ffc568")
const MINT := Color("6aefdf")
const ENTRY := Rect2(472,588,336,66)
const BACK := Rect2(89,126,151,47)
const EMPTY := Vector2i(-1,-1)
const HUES := [Color("177D80"),Color("B95135"),Color("4D63AA"),Color("A33C60"),Color("187550")]
var inside := false
var preparing := false
var transfer: Tween
var departure := -1
var destination := -1
var reader := preload("res://song_reader.gd").new()
var loom := preload("res://banner_loom.gd").new()
var freight := preload("res://lantern_view.gd").new()
var root: Node3D
var supports := {}
var links := []
var draft := EMPTY
var selected := -1
var held := -1
var seen := -1
var locks := -1
var note := ""
var sections := preload("res://bridge_sections.gd").new()
var batches := {}
var grouped := 0
var far := false

func height(line,n: int) -> float:
	return 8.35+1.15*(line.street(n)%2)

func origin(line,v,n: int) -> Vector3:
	return line.axis(v,n,3)

func focus(line,v,s) -> Vector3:
	if freight.banner.inside:
		var left := B.ends(freight.banner.index(s)).x
		return origin(line,v,left)+X*B.SPAN*.5+U*12.35
	var n := B.ends(freight.L.link(freight.number(s)) if freight.inside else B.index(s)).x
	return origin(line,v,n)+X*B.SPAN*.5+U*(height(line,n)-1.0)

func point(line,v,g,k: int) -> Vector2:
	var ends := B.ends(B.index(g.state))
	return g.screen_point(v.root.to_global(origin(line,v,ends[k])+U*height(line,ends.x)))

func plate(k: int) -> Rect2:
	return Rect2(241+270*k,577,258,93)

func support(line,v,map,n: int):
	if supports.has(n): return
	var c = map.city
	var foot := origin(line,v,n)
	var node = c.group(root,foot)
	var base := 5.38+.19*(n%4)
	# The centre rod continues the rotating spindle. The landing and
	# bronze bearings surround it and serve both adjacent bridges.
	c.drum(node,U*((base+9.75)*.5),.082,9.75-base,GOLD,-1,12)
	c.drum(node,U*6.36,.88,.25,INK,.99,20)
	c.drum(node,U*6.53,1.01,.09,GOLD,-1,20)
	c.drum(node,U*6.62,.96,.09,HUES[line.street(n)%5],-1,20)
	c.drum(node,U*6.85,.30,.37,INK,.18,16)
	c.drum(node,U*9.80,.135,.10,GOLD,-1,12)
	c.drum(node,U*10.03,.12,.36,c.LIT,.02,12)
	map.Batch.bake_upright(node,c.metal)
	supports[n] = node

func build(line,v,map,i: int):
	var ends := B.ends(i)
	var c = map.city
	for n in [ends.x,ends.y]: support(line,v,map,n)
	var node = c.group(root,origin(line,v,ends.x))
	var style: int = line.street(ends.x)
	var spans := sections.build(map,node,style,HUES[style])
	var deck = spans[0]
	var roof = spans[1]
	links.append({"ends":ends,"node":node,"street":line.street(ends.x),"deck":deck,"roof":roof,"drums":EMPTY,
		"rig":null,"height":height(line,ends.x),"wheels":[],"car":null})

# An outboard shoe hooks over the flanges. The indicator studs rise to
# 0.285 m and the next belt sits 1.15 m above the lower one.
func shoe(c,node):
	c.box(node,X*.057,Vector3(.114,.050,.083),GOLD)
	c.box(node,X*.100+U*.159,Vector3(.038,.280,.083),GOLD)
	c.drum(node,U*.323,.28,.054,INK,-1,12)

func ride(b: Dictionary,car: Node3D,distance: float):
	var u := fposmod(distance,b.loop)
	car.position = path(b,u)
	var a: float = b.angle
	if u<b.run: car.rotation.y = a
	elif u<b.back: car.rotation.y = a-(u-b.run)/B.RADII[b.drums.y]
	elif u<b.back+b.run: car.rotation.y = -a
	else: car.rotation.y = -a-(u-b.back-b.run)/B.RADII[b.drums.x]

func rig(map,b: Dictionary,drums: Vector2i):
	if b.rig:
		b.rig.visible = false
		b.rig.queue_free()
	var c = map.city
	b.rig = c.group(b.node,U*b.height)
	b.drums = drums
	b.wheels = [null,null]
	b.car = null
	b.erase("cars")
	b.erase("parcel")
	b.erase("seal")
	for side in 2:
		if drums[side]<0: continue
		var r: float = B.RADII[drums[side]]
		var drum = c.group(b.rig,X*B.SPAN*side)
		c.drum(drum,Vector3.ZERO,r-.035,.19,INK,-1,32)
		for sign in [-1.,1.]:
			c.drum(drum,U*sign*.13,r+.055,.07,GOLD,-1,32)
		c.drum(drum,U*.19,r*.92,.05,HUES[drums[side]],-1,32)
		# Index both floors of the shared spindle on the same radius.
		c.box(drum,U*.224+Z*r*.42,Vector3(.068,.018,.32*r),MINT)
		for j in 8:
			c.drum(drum,Z.rotated(U,TAU*j/8.)*r*.73+U*.25,.058,.07,MINT if not j else c.LIT,-1,8)
		map.Batch.bake_upright(drum,c.metal)
		b.wheels[side] = drum
	if not B.match_pair(b.ends,drums): return
	var r0: float = B.RADII[drums.x]
	var r1: float = B.RADII[drums.y]
	b.merge(freight.L.loop_for(drums),true)
	var angle: float = b.angle
	for sign in [-1.,1.]:
		var normal: Vector3 = X*cos(angle)+Z*sign*sin(angle)
		var cable = c.box(b.rig,(X*B.SPAN+normal*(r0+r1))*.5,Vector3(b.run,.075,.07),GOLD)
		cable.rotation.y = sign*(PI*.5-angle)
	b.car = c.group(b.rig,Vector3.ZERO)
	shoe(c,b.car)
	c.drum(b.car,U*.50,.25,.30,c.LIT,-1,10)
	c.drum(b.car,U*.725,.37,.15,MINT,.08,10)
	map.Batch.bake_upright(b.car,c.metal)
	# The travelling yoke folds away before either drum. Keep it off
	# the finished lantern circuit and clear of the raised glazing.
	b.yoke = c.group(b.rig,Vector3.ZERO)
	c.box(b.yoke,-U*.136,Vector3(.165,.095,2.52),GOLD)
	map.Batch.bake_upright(b.yoke,c.metal)
	b.forks = c.group(b.rig,Vector3.ZERO)
	for side in [-1.,1.]:
		c.box(b.forks,Z*side*1.26-U*.47,Vector3(.165,.77,.12),INK)
		c.drum(b.forks,Z*side*1.26-U*.89,.13,.134,MINT,-1,8)
	map.Batch.bake_upright(b.forks,c.metal)
	b.hook = c.group(b.rig,Vector3.ZERO)
	c.drum(b.hook,-U*.049,.052,.098,GOLD,-1,10)
	map.Batch.bake_upright(b.hook,c.metal)

# External tangents and the two wrap arcs, measured at the belt centre.
func path(b: Dictionary,travel: float) -> Vector3:
	var u := fposmod(travel,b.loop)
	var a: float = b.angle
	var r: float = B.RADII[b.drums.x]
	var t: float = B.RADII[b.drums.y]
	if u<b.run: return (X*cos(a)-Z*sin(a))*r+(X*sin(a)+Z*cos(a))*u
	u -= b.run
	if u<2.*a*t: return X*B.SPAN+X.rotated(U,a-u/t)*t
	u -= 2.*a*t
	if u<b.run: return X*B.SPAN+(X*cos(a)+Z*sin(a))*t+(-X*sin(a)+Z*cos(a))*u
	return X.rotated(U,-a-(u-b.run)/r)*r

# Only completed spans enter the distant batches. Keep each moving
# spindle and lantern as a joint so the close and wide poses agree.
func collect(node: Node3D,key: String,moving: bool,proxy: Mesh = null):
	for j in node.get_child_count():
		var part := node.get_child(j) as MeshInstance3D
		if not part: continue
		var id := key+"-"+str(j)
		if not batches.has(id):
			var mesh := MultiMesh.new()
			mesh.transform_format = MultiMesh.TRANSFORM_3D
			mesh.mesh = proxy if proxy else part.mesh
			var draw := MultiMeshInstance3D.new()
			draw.multimesh = mesh
			draw.material_override = part.material_override
			draw.cast_shadow = part.cast_shadow
			root.add_child(draw)
			batches[id] = {"nodes":[],"draw":draw,"moving":moving}
		batches[id].nodes.append(part)

func present(wide: bool,complete: int):
	if not wide and not far: return
	var changed := far!=wide or grouped!=complete
	if wide:
		while grouped<complete:
			var b: Dictionary = links[grouped]
			collect(b.deck,"deck"+str(b.street),false)
			collect(b.roof,"roof"+str(b.street),false,sections.distant[b.street])
			# The two straight runs have equal length. Their transforms
			# encode the external tangents, including the signed slope.
			collect(b.rig,"cable"+str(absi(b.drums.x-b.drums.y))+":"+str(b.drums.x+b.drums.y),false)
			for side in 2:
				var n: int = b.ends[side]
				var post: Node3D = supports[n]
				if not post.has_meta("instanced"):
					var style: int = (b.street+side)%HUES.size()
					collect(post,"post"+str(style)+":"+str(n%4),false)
					post.set_meta("instanced",true)
				collect(b.wheels[side],"wheel"+str(b.drums[side]),true)
			collect(b.car,"lamp",true)
			if b.has("cars"):
				for k in range(1,4): collect(b.cars[k],"freight"+str(k),true)
			grouped += 1
	var local := root.global_transform.affine_inverse()
	for batch in batches.values():
		var nodes: Array = batch.nodes
		var mesh: MultiMesh = batch.draw.multimesh
		if changed:
			batch.draw.visible = wide
			for node in nodes: node.visible = not wide
			if wide: mesh.instance_count = nodes.size()
		if wide and (changed or batch.moving):
			for i in nodes.size():
				mesh.set_instance_transform(i,local*nodes[i].global_transform)
	far = wide

func sync(line,v,map,s):
	if not B.open(s) or not inside or v.close!=-13 or not v.inside: freight.inside = false
	if not freight.inside: freight.banner.inside = false
	if not freight.banner.inside: freight.banner.song.inside = false
	if not B.open(s) and not B.L.last_beacon(s):
		preparing = false
		if root:
			loom = preload("res://banner_loom.gd").new()
			reader = preload("res://song_reader.gd").new()
			root.queue_free()
			root = null
			links.clear()
			batches.clear()
			grouped = 0
			far = false
			supports.clear()
			sections = preload("res://bridge_sections.gd").new()
		inside = false
		return
	if not v.inside or v.close!=-13: inside = false
	if not root: root = map.city.group(line.root,Vector3.ZERO)
	root.visible = not (v.inside and v.close==-13 and not inside and not line.wide)
	if not root.visible: return
	var count := B.count(s)
	var live := B.active(s)
	var amount := mini(B.LINKS,count/2+int(live or count%2==1 or inside))
	while links.size()<amount: build(line,v,map,links.size())
	var h: float = s.Honey.travel(s)
	var data: Dictionary = s.fleet.get("skybridge",{})
	for i in links.size():
		var b: Dictionary = links[i]
		var stage := clampi(count-2*i,0,2)
		var hauling := live and i==count/2
		var building := inside and i==count/2 and count<66
		var trip: Dictionary = data if hauling else data.journeys[i*2+stage-1] if stage else {}
		var distance := sections.stroke(trip.drums,B.distance(s),stage) if hauling else 0.
		sections.update(map,b,i,stage,distance,HUES[b.street])
		var drums: Vector2i = trip.get("drums",EMPTY)
		if building and not hauling and seen==count: drums = draft
		if b.drums!=drums: rig(map,b,drums)
		if not b.rig: continue
		for side in 2:
			if b.wheels[side]:
				b.wheels[side].rotation.y = line.bays[b.ends[side]].stack[2].rotation.y
		if b.car:
			b.forks.visible = false
			b.yoke.visible = false
			b.hook.visible = false
			b.car.visible = hauling or stage==2
			if b.car.visible:
				var offset: float = b.run+2.*b.angle*B.RADII[drums.y] if stage==2 or (stage==1 and hauling) else 0.
				ride(b,b.car,offset+(h-trip.start)*trip.rate)
				if stage==2: freight.pose(self,map,b,trip,h,s,i)
				if hauling:
					var p: Vector3 = b.car.position
					var end_distance := minf(p.x,B.SPAN-p.x)
					var reach := smoothstep(1.16,1.54,end_distance)
					if reach>.0001:
						b.yoke.visible = true
						b.hook.visible = true
						b.hook.position = p
						b.yoke.position = X*p.x+Z*p.z*(1.-reach)
						b.yoke.scale.z = reach
					# Lower the guides only after clearing the edges of the roof.
					var drop := smoothstep(1.54,1.87,end_distance)
					if drop>.0001:
						b.forks.visible = true
						b.forks.position = X*p.x-U*.14*(1.-drop)
						b.forks.scale.y = drop

	if s.Banner.open(s):
		var amount_woven: int = s.Banner.count(s)
		var through := mini(B.LINKS,(amount_woven+3)/4)
		if freight.banner.inside or s.Banner.active(s): through = mini(B.LINKS,1+amount_woven/4)
		# Keep a previewed spindle coupled when the player steps out before weaving.
		if through<B.LINKS and links[through].has("loom"): through += 1
		for i in through: loom.update(self,map,links[i],s,i)
		var wide: bool = line.distant(v)
		if wide:
			while loom.wide_count<amount_woven/4:
				loom.overview(self,links[loom.wide_count],s.fleet.banner.rows,loom.wide_count)
				loom.wide_count += 1
				far = false
		if loom.cloth: loom.cloth.visible = wide
		for i in loom.wide_count:
			var a: Dictionary = links[i].loom
			if a.rows[0].visible!=wide: continue
			for row in a.rows: row.visible = not wide
		reader.sync(self,map,s,wide)
		line.parade.watch.sync(line,v,map,s)
	present(line.distant(v),count/2)

func fitted(s) -> Vector2i:
	return s.fleet.skybridge.journeys.back().drums if B.count(s)%2 else EMPTY

func enter(line,v,g):
	if not B.open(g.state) and not B.L.last_beacon(g.state): return
	inside = true
	freight.inside = false
	freight.banner.inside = false
	line.wide = false
	line.tuning = -1
	draft = B.first_drums(g.state) if not B.count(g.state) else fitted(g.state)
	preparing = B.L.last_beacon(g.state)
	seen = B.count(g.state)
	locks = -1
	selected = -1
	note = ""
	g.north.view_rail(g,-13)
	g.survey.arrive(g)

func handoff(g,from: int,to: int):
	if from==to: return
	departure = from
	destination = to
	g.north.view_rail(g,-13,true)
	transfer = g.flight

func crossing(g) -> bool:
	return transfer and transfer==g.flight and transfer.is_running()

func transit(line,v,h) -> Array:
	var g = h.game
	var a := B.ends(departure)
	var b := B.ends(destination)
	var site := b.x if a.y==b.x else b.y if a.x==b.y else -1
	var text := "Next row   •   "+str(g.survey.PLACE[b.x]) if site<0 else "Shared shaft   •   "+str(g.survey.PLACE[site])
	h.panel(370,112,540,55,h.INK,h.EDGE,14)
	h.label(370,147,text,19,h.GOLD,true,540)
	var pin := site if site>=0 else b.x
	var y: float = 14.+.67*(line.street(pin)%2) if freight.banner.inside else height(line,pin)
	var p: Vector2 = g.screen_point(v.root.to_global(origin(line,v,pin)+U*y))
	if Rect2(30,200,1220,458).has_point(p):
		h.draw_circle(p,28.,INK,false,6.,true)
		h.draw_circle(p,28.,MINT,false,2.5,true)
	return ["%s   ↔   %s"%[g.survey.PLACE[b.x],g.survey.PLACE[b.y]],"Street %d of 33   •   Tap to arrive"%(destination+1)]

func tick(v,g):
	if not inside: return
	if freight.inside: return freight.tick(g)
	if preparing and B.open(g.state):
		g.play_sound(g.FINISH,-8.)
		note = ""
		preparing = false
	var now := B.count(g.state)
	if now==seen:
		if B.active(g.state):
			var distance := sections.stroke(g.state.fleet.skybridge.drums,B.distance(g.state),now%2)
			var passed := sections.locked(distance,now%2)
			if locks>=0 and passed>locks: g.play_sound(g.SEAT if now%2 else g.LATCH,-19.)
			locks = passed
		return
	locks = -1
	draft = fitted(g.state)
	selected = -1
	seen = now
	note = ""
	g.play_sound(g.FINISH if now%2==0 else g.LATCH,-9.)
	if now%2==0 and now<66:
		handoff(g,now/2-1,now/2)

func hit(line,v,g,p: Vector2) -> int:
	for i in 2:
		if p.distance_to(point(line,v,g,i))<73.: return i
	return -1

const SET := 7
const LOOP := 11
const REFUND := 12
const SWITCH := 13
const CAM := Rect2(1040,126,156,47)
var press_trip := -1

func option(i: int,total: int) -> Rect2:
	return Rect2(640-100*total+200*i+3,204,194,86)

func loop_label(p: Vector2) -> Rect2:
	return Rect2(p.x-55,p.y+49,110,33)

func radius(k: int) -> int:
	return roundi(B.RADII[k]*100.)

func correction(pair: Vector2i) -> String:
	for drums in B.options(pair):
		if drums.x==draft.x: return "Keep left   •   Fit %d cm on the right"%radius(drums.y)
		if drums.y==draft.y: return "Fit %d cm on the left   •   Keep right"%radius(drums.x)
	var match_drums := B.options(pair)[0]
	return "Fit %d cm left and %d cm right"%[radius(match_drums.x),radius(match_drums.y)]

func press(line,v,g,p: Vector2):
	if crossing(g):
		transfer.custom_step(3.)
		g.update_camera()
		held = 99
		return
	if freight.inside: return freight.press(self,line,v,g,p)
	held = -1
	note = ""
	if freight.L.open(g.state) and freight.ENTRY.has_point(p): held = 6
	press_trip = B.count(g.state)
	if BACK.has_point(p): held = 5
	elif B.trained(g.state) and press_trip<66 and CAM.has_point(p): held = SWITCH
	elif B.can_book(g.state) and (hit(line,v,g,p)==1 or loop_label(point(line,v,g,1)).has_point(p)):
		held = REFUND if B.booked(g.state) else LOOP
	elif not B.active(g.state) and B.count(g.state)<66:
		var pair := B.ends(B.index(g.state))
		var learned := B.learned(g.state,pair)
		if learned or (draft.x>=0 and draft.y>=0):
			var plans := B.options(pair)
			for j in plans.size():
				if option(j,plans.size()).has_point(p):
					if learned:
						held = SET+j
					else:
						selected = -1
						note = "Fit individual drums for the first haul   •   Then drag pairs for this ratio"
					return
		for k in 3:
			if plate(k).has_point(p): held = k
		var side := hit(line,v,g,p)
		if side>=0: held = 3+side

func release(line,v,g,p: Vector2):
	if held==99:
		held = -1
		return
	if freight.inside: return freight.release(self,line,v,g,p)
	var pick := held
	held = -1
	if pick==6 and freight.ENTRY.has_point(p): return freight.enter(g)
	if pick==5 and BACK.has_point(p):
		line.enter(v,g)
		return
	var s = g.state
	if pick in [LOOP,REFUND,SWITCH]:
		g.hud.queue_redraw()
		if press_trip!=B.count(s): return
		if pick==SWITCH:
			if not CAM.has_point(p) or not B.toggle(s): return
		else:
			var refund := pick==REFUND
			if hit(line,v,g,p)!=int(refund) and not (refund and loop_label(point(line,v,g,1)).has_point(p)): return
			if not B.book(s,press_trip,pick==LOOP):
				note = "Need 160M brass to reserve the return"
				return
		g.play_sound(g.SEAT,-9.)
		g.save()
		return
	if B.active(s) or B.count(s)==66: return
	var side := hit(line,v,g,p)
	var pair := B.ends(B.index(s))
	if pick in range(3) or pick>=SET:
		var on_card := plate(pick).has_point(p) if pick<SET else option(pick-SET,B.options(pair).size()).has_point(p)
		if on_card:
			selected = -1 if selected==pick else pick
			return
		selected = pick if side>=0 else -1
	if side<0: return
	if selected>=0:
		if selected>=SET:
			draft = B.options(pair)[selected-SET]
		else: draft[side] = selected
		if B.stage_first(s,draft): g.save()
		selected = -1
		g.play_sound(g.SEAT,-10.)
		return
	if pick not in [3,4] or pick==side+3: return
	if not B.match_pair(pair,draft):
		note = correction(pair)
	elif side==B.count(s)%2:
		note = "Pull from the gold ring to the teal ring"
	elif not B.open(s):
		note = "Ready   •   Wait for the final beacon to seat"
	elif B.launch(s,draft):
		g.play_sound(g.LATCH,-8.)
		g.save()
	else: note = "Finish the current job first" if s.Post.busy(s) else "Need 160M brass"

func overlay(line,v,h) -> Array:
	if crossing(h.game): return transit(line,v,h)
	if freight.inside: return freight.overlay(self,line,v,h)
	var g = h.game
	var s = g.state
	var count := B.count(s)
	var i := B.index(s)
	var pair := B.ends(i)
	var live := B.active(s)
	var back := count%2
	var title := "%s   •   %d / 33 spans   •   +%d trade"%[sections.STYLES[line.street(pair.x)],count/2,B.reward(s)]
	h.panel(89,126,151,47,h.INK,h.EDGE,12)
	h.label(89,157,"Crown Line",17,h.WHITE,true,151)
	h.panel(250,110,780,85,h.INK,h.EDGE,14)
	h.label(250,144,"%s    ↔    %s"%[g.survey.PLACE[pair.x],g.survey.PLACE[pair.y]],22,GOLD,true,780)
	if B.trained(s) and count<66:
		var cam: Color = MINT if B.automatic(s) else h.WHITE
		h.panel(CAM.position.x,CAM.position.y,CAM.size.x,CAM.size.y,h.INK,cam,12)
		h.label(CAM.position.x,157,"Auto loop   "+("On" if B.automatic(s) else "Off"),16,cam,true,CAM.size.x)
	var learned := B.learned(s,pair)
	var task := "Return canopy   •   Larger drums earn more trade" if back else "Haul deck   •   Smaller drums earn more trade"
	if not live and (learned or (draft.x>=0 and draft.y>=0)):
		task = "Canopy  •  Large drums pay more" if back else "Deck  •  Small drums pay more"
		task += "  •  Yield in Overdrive"
		if learned: task += "  •  Drag a pair to either ring"
	if not B.open(s):
		task = "First span   •   Yield in Overdrive   •   Final beacon %d%%"%roundi(100.*B.L.progress(s))
	if B.can_book(s):
		task = "Drag right to left for a continuous return   •   160M brass" if not B.booked(s) else "Return reserved   •   Tap the right drum before arrival to refund 160M"
	elif live and s.fleet.skybridge.has("through"):
		task = "Continuous canopy   •   +12 trade   •   Auto unlocks on arrival" if not B.trained(s) else "Continuous canopy   •   +12 trade included"
	elif B.trained(s) and count<66 and not live and not back and B.automatic(s):
		task = "Auto loop   •   Widest pair reserves both hauls for 320M when affordable"
	h.label(250,174,"The six streets are joined" if count==66 else task,17,h.WHITE,false,780)
	if count==66:
		h.panel(472,588,336,66,h.GOLD,h.GOLD,14)
		h.label(472,630,"Lantern Freight   •   %d / 99"%freight.L.count(s),20,INK,true,336)
		return [title,"All 33 crossings in service"]
	var chosen: Vector2i = s.fleet.skybridge.drums if live else draft
	var ready := B.match_pair(pair,chosen)
	var omega: float = s.Honey.rpm(s)*s.Rime.ratio(s)*TAU/60.
	var help := "Drag a drum to each ring   •   Match belt speeds   •   160M brass"
	if live:
		var metres := B.distance(s)
		var ratio := metres/B.run(chosen)
		var wrap := B.wrapping(s)
		var payout := B.bonus(chosen,back==1)+(B.THROUGH if s.fleet.skybridge.has("through") else 0)
		help = "%.1f m   •   %.2f m/s   •   %.2f N·m at hive"%[metres,omega*B.speed(pair,chosen),B.load_at(s)]
		help = "%d / 10 bays   •   "%maxi(0,locks)+help
		if omega>.001:
			title = "%d / 33 spans   •   ~%.0f s left   •   +%d trade on arrival"%[count/2,(B.run(chosen)+wrap-metres)/(omega*B.speed(pair,chosen)),payout]
		if wrap>0.: help = "Rounding the drum   •   %.2f m to the first canopy bay"%wrap
		if B.can_book(s):
			var from := point(line,v,g,1)
			var to := point(line,v,g,0)
			var booked := B.booked(s)
			h.ring(from,56.,MINT if booked else GOLD)
			var ink: Color = MINT if booked else GOLD
			var tag := loop_label(from)
			h.panel(tag.position.x,tag.position.y,tag.size.x,tag.size.y,h.INK,ink,12)
			h.label(tag.position.x,tag.position.y+23,"Refund" if booked else "Loop  ←",16,ink,true,tag.size.x)
			if not booked:
				h.ring(to,56.,MINT)
				var dest: Vector2 = g.north.pointer if held==LOOP else to.move_toward(from,64.)
				if dest.distance_to(from)>65.: g.north.arrow(h,from.move_toward(dest,61.),dest,MINT,false)
			var through := B.bonus(chosen,true)+B.THROUGH
			var widest := B.bonus(B.options(pair).back(),true)
			h.panel(316,204,648,61,h.INK,MINT if booked else h.EDGE,12)
			h.label(316,228,"Loop   +%d trade   •   Stop and fit widest   +%d trade"%[through,widest],18,MINT,true,648)
			var tip := "+12 included for keeping your drums   •   First loop unlocks Auto"
			if B.trained(s): tip = "+12 included   •   Auto reserves future returns on the widest pair"
			h.label(316,251,note if note else tip,15,h.WHITE,false,648)
		if omega<=.001: help = "Drive stopped   •   Try Reduction"
		h.panel(300,605,680,44,h.INK,h.EDGE,14)
		h.draw_line(Vector2(325,627),Vector2(955,627),h.EDGE,7.,true)
		var x := 325.+630.*(1.-ratio if back else ratio)
		h.draw_line(Vector2(955 if back else 325,627),Vector2(x,627),MINT,7.,true)
		h.draw_circle(Vector2(x,627),8.,GOLD)
		return [title,help]
	var plans := B.options(pair)
	var choice := held if held in range(3) or held in range(SET,SET+3) else selected
	var loaded := Vector4.ZERO
	if learned or (chosen.x>=0 and chosen.y>=0):
		var unit: float = s.North.overdrive_unit(s)
		for j in plans.size():
			var drums := plans[j]
			var forecast := B.forecast(s,pair,drums)
			var r := option(j,plans.size())
			var ink: Color = GOLD if choice==SET+j or (choice<SET and drums==chosen) else MINT if learned else h.WHITE
			h.panel(r.position.x,r.position.y,r.size.x,r.size.y,h.INK,ink,13)
			h.label(r.position.x,230,"L %d   •   R %d cm"%[radius(drums.x),radius(drums.y)],16,ink,true,194)
			var duration := "~%.1f s"%forecast.w if is_finite(forecast.w) else "Stall"
			var payout := B.bonus(drums,back==1)
			h.label(r.position.x,253,"%s   •   +%d trade"%[duration,payout],16,h.WHITE,false,194)
			h.label(r.position.x,276,h.trade_yield(unit,payout),15,h.MINT,false,194)
			if drums==chosen: loaded = forecast
	for side in 2:
		var p := point(line,v,g,side)
		var tint: Color = GOLD if side==back else MINT
		var rate: float = omega*B.factor(pair[side])
		var info := "%.1f rpm"%[rate*60./TAU]
		if chosen[side]>=0: info = "%d cm   •   "%radius(chosen[side])+info
		if chosen[side]>=0: info += "   •   %.2f m/s"%(rate*B.RADII[chosen[side]])
		h.draw_circle(p,58.,tint,false,3.,true)
		h.panel(p.x-115,p.y-107,230,38,h.INK,tint,11)
		h.label(p.x-115,p.y-81,info,15,h.WHITE,false,230)
	if ready and not B.open(s):
		help = "Speeds matched   •   The final beacon releases the haul"
	elif ready:
		var a := point(line,v,g,back)
		var b := point(line,v,g,1-back)
		var center := a.lerp(b,.50)
		var direction := (b-a).normalized()
		var perp := direction.orthogonal()
		h.panel(center.x-80,center.y-23,160,46,INK,h.EDGE,13)
		h.draw_line(center-direction*56.,center+direction*55.,GOLD,4.,true)
		for sign in [-1.,1.]:
			h.draw_line(center+direction*55.,center+direction*39.+perp*sign*12.,GOLD,4.,true)
		title = "Pull gold → teal   •   160M brass   •   +%d trade"%B.bonus(chosen,back==1)
		if B.repeat(s,chosen):
			title = "Loop both ways   •   320M brass   •   +%d trade"%(B.bonus(chosen,false)+B.bonus(chosen,true)+B.THROUGH)
		var mode := "Reduction" if is_equal_approx(loaded.y,s.North.forecast(s,1,loaded.x).x) else "Overdrive"
		help = "On pull   •   %s   •   %.2f of %.2f N·m   •   %.2f m/s"%[mode,loaded.x,loaded.y,loaded.z]
		if not is_finite(loaded.w): help = "Stall   •   Try Reduction" if s.couplings[4] else "Reconnect the drive"
	elif chosen!=EMPTY:
		help = correction(pair)
		if chosen.x>=0 and chosen.y>=0: title = "Rim speeds differ   •   Smaller drum on the faster shaft"
	if choice>=SET:
		help = "Fit this pair at either ring   •   Tap again to cancel"
	elif choice>=0:
		help = "Fit the %d cm drum on a ring   •   Tap again to cancel"%radius(choice)
	for k in 3:
		var r := plate(k)
		var color: Color = GOLD if k==selected or k==held else MINT
		h.panel(r.position.x,577,258,93,h.INK,color,14)
		h.label(r.position.x,605,"%d cm radius"%radius(k),18,color,true,258)
		h.label(r.position.x,631,"Left %.2f   •   Right %.2f m/s"%[omega*B.factor(pair.x)*B.RADII[k],omega*B.factor(pair.y)*B.RADII[k]],16,h.WHITE,false,258)
		var fitted_here := "Both rings" if chosen==Vector2i(k,k) else "Left ring" if chosen.x==k else "Right ring" if chosen.y==k else ""
		h.label(r.position.x,656,fitted_here,15,GOLD,false,258)
	if held in [3,4]:
		h.draw_line(point(line,v,g,held-3),g.north.pointer,GOLD,4.,true)
	elif held in range(3): h.draw_circle(g.north.pointer,20.+18.*B.RADII[held],GOLD,false,4.,true)
	elif held in range(SET,SET+3):
		for side in 2:
			h.draw_circle(g.north.pointer+Vector2.RIGHT*(side*46.-23.),16.+10.*B.RADII[plans[held-SET][side]],GOLD,false,3.,true)
	return [title,note if note else help]
