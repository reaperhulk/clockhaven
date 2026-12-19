extends RefCounted
const B = preload("res://beacons.gd")
const M = preload("res://metalwork.gd")
const TAB := Rect2(259,188,162,47)
const GOLD := Color("ffc568")
const INK := Color("11273d")
const COLORS := [Color("fff1c4"),Color("56ffdd"),Color("ff9440")]
var chimes = preload("res://dawn_carillon_view.gd").new()
var signals = preload("res://night_signals_view.gd").new()
var inside := false
var selected := -1
var held := -1
var seen := -1
var message := ""
var towers := {}
var housing: Mesh
var glass: Mesh
var pearl: StandardMaterial3D
var shaft: Mesh
var sleeves: Array[Mesh] = []
var waiting := -1

# A telescoping spindle extends the gold cap of each loom mast (15.4).
# The four vanes rotate on the same shaft as the receiving drum.
func cast():
	if housing: return
	var m := M.new()
	m.disk(.18,.5,1.,GOLD,12,false)
	for j in 5:
		m.ring(.18,.25,(j+.5)/5.,.045,INK,12)
	shaft = m.bake()
	m = M.new()
	m.disk(.66,1.24,1.44,Color.WHITE,12,false)
	m.disk(.18,3.12,.48,Color.WHITE,12,false)
	glass = m.bake()
	pearl = StandardMaterial3D.new()
	pearl.albedo_color = COLORS[B.CLEAR]
	pearl.emission_enabled = true
	pearl.emission = Color("aaa688")
	m = M.new()
	m.disk(.48,.075,.15,INK,12,false)
	m.disk(.85,.225,.15,GOLD,16,false)
	m.disk(1.12,.37,.14,INK,16,false)
	m.disk(1.18,.48,.08,GOLD,16,false)
	for k in 8:
		var a := TAU*k/8.
		m.bar(a,.81,.96,.11,1.24,1.44,GOLD)
		if k%2==0:
			m.bar(a,.96,1.32,.12,.98,.92,INK)
			m.bar(a,1.32,1.38,.13,.98,.92,GOLD)
			for y in [.68,.94,1.2]: m.bar(a,.96,1.32,.13,y,.055,GOLD)
	m.ring(.67,.81,.72,.06,GOLD,32)
	# The five sleeves nest between the glass and the upper brass rim.
	m.ring(.79,.81,1.845,.13,INK,32)
	for y in [1.755,1.935]: m.ring(.79,.81,y,.05,GOLD,32)
	m.disk(1.12,2.02,.12,GOLD,16,false)
	# Copper roof panels meet at the upper collar.
	for k in 16:
		var a := m.radial(k*TAU/16.,1.)
		var b := m.radial((k+1)*TAU/16.,1.)
		var base := Vector3.UP*2.08
		var tip := Vector3.UP*2.80
		m.quad(base+a,tip+a*.32,tip+b*.32,base+b,Color("9f4227") if k%2 else Color("ce6730"))
	m.disk(.37,2.84,.08,GOLD,16,false)
	m.disk(.24,3.43,.14,GOLD,12,false)
	housing = m.bake()
	for k in 5:
		m = M.new()
		var radius := .67+.024*k
		m.ring(radius,radius+.012,.105,.21,Color("1c5059"),32)
		m.ring(radius+.012,radius+.018,.022,.044,GOLD,32)
		sleeves.append(m.bake())

func shutters(map,t: Dictionary,u: float):
	# One sliding band picks up the next every .196 units. Remove them
	# inside the collar before the completed tower enters the distant batch.
	if u>=B.OPEN:
		for band in t.bands: band.free()
		t.bands.clear()
		return
	if t.bands.is_empty():
		for mesh in sleeves: t.bands.append(map.highlift.part(map.city,t.head,mesh))
	var lift := .98*clampf(inverse_lerp(.16,B.OPEN,u),0.,1.)
	for k in 5:
		t.bands[k].position.y = .75+maxf(lift,.196*k)

func sync(line,v,map,s):
	if not s.fleet.has("beacons"):
		if towers:
			signals.reset()
			chimes.reset()
			for t in towers.values():
				if is_instance_valid(t.mount): t.mount.queue_free()
			for key in line.bridge.batches.keys():
				if key.begins_with("watch"):
					line.bridge.batches[key].draw.queue_free()
					line.bridge.batches.erase(key)
			towers.clear()
		return
	var d: Dictionary = s.fleet.beacons
	for record in d.built:
		var i: int = record[0]
		if towers.has(i) and is_instance_valid(towers[i].rod) and towers[i].grouped:
			var t: Dictionary = towers[i]
			t.head.rotation.y = line.bays[t.hub].stack[2].rotation.y
			continue
		pose(line,v,map,s,i,record[1],1.)
		var tower: Dictionary = towers[i]
		if record[1]==B.CLEAR: tower.lamp.material_override = pearl
		line.bridge.collect(tower.mount,"watch",true)
		line.bridge.collect(tower.head,"watch-lens"+str(record[1]),true)
		tower.grouped = true
		if line.distant(v): line.bridge.far = false
	if B.count(s)==33: signals.sync(self,line,map,s)
	if B.Chimes.open(s): chimes.sync(self,line,map,s)
	if d.has("jack"): pose(line,v,map,s,d.jack.id,d.jack.lens,B.progress(s))

func pose(line,v,map,s,i: int,lens: int,u: float):
	var hub := B.hub(s,i)
	if not towers.has(i) or not is_instance_valid(towers[i].rod):
		cast()
		var mount = map.city.group(line.bridge.root,Vector3.ZERO)
		var head = map.highlift.part(map.city,mount,housing)
		var lamp = map.city.part(head,glass,Vector3.ZERO,map.city.LIT)
		var rod = map.highlift.part(map.city,mount,shaft)
		rod.position = line.axis(v,hub,3)+Vector3.UP*15.4
		towers[i] = {"bands":[],"mount":mount,"rod":rod,"head":head,"lamp":lamp,"lens":-1,"grouped":false,"hub":hub}
	var t: Dictionary = towers[i]
	var rise := B.LEAD*B.turns(s,i)*u
	t.rod.scale.y = maxf(.0001,rise)
	t.head.position = t.rod.position+Vector3.UP*rise
	t.head.rotation.y = line.bays[hub].stack[2].rotation.y
	t.head.scale = Vector3.ONE*clampf(u*4.,.001,1.)
	shutters(map,t,u)
	if t.lens!=lens:
		t.lens = lens
		t.lamp.material_override = map.city.finish_for(["a6bdcb","54ebed",map.city.LIT][lens])

func point(line,v,g,i: int,dest: bool) -> Vector2:
	var s = g.state
	var back: bool = s.Parade.track(s,s.Parade.row_of(i)).back
	return line.parade.pin(line,v,g,i,back!=dest)

func socket(g,i: int) -> Vector2:
	# Aim at the near wall of the glass. The roof hides part of the
	# cylinder when looking down the spindle from the overhead camera.
	var lamp: Node3D = towers[i].lamp
	var view: Vector3 = g.camera.global_basis.z
	var face := Vector3(view.x,0,view.z).normalized()
	return g.screen_point(lamp.to_global(Vector3.UP*1.24)+face*.66)

func tray(k: int) -> Rect2:
	return Rect2(45,386+(k-1)*96,183,86)

func hit(line,v,g,p: Vector2) -> int:
	var s = g.state
	if B.active(s):
		if B.ready(s):
			for k in [1,2]:
				if tray(k).has_point(p): return 8+k
		return -1
	var nearest := 19.
	var row := -1
	for r in 8:
		var i := B.next(s,r)
		if i<0: continue
		var gap := point(line,v,g,i,false).distance_to(p)
		if gap<nearest:
			nearest = gap
			row = r
	return row

func press(line,v,g,p: Vector2):
	message = ""
	if B.Chimes.open(g.state) and not B.Signals.active(g.state) and signals.selected<0 and chimes.ENTRY.has_point(p):
		return chimes.press(self,g,p)
	if B.count(g.state)==33: return signals.press(self,g,p)
	held = hit(line,v,g,p)
	selected = B.next(g.state,held) if held in range(8) else (g.state.fleet.beacons.jack.id if held>8 else -1)

func release(line,v,g,p: Vector2):
	if chimes.held==20: return chimes.release(self,g,p)
	if B.count(g.state)==33: return signals.release(self,g,p)
	var k := held
	held = -1
	var i := selected
	selected = -1
	if k<0 or i<0: return
	if k>8:
		if socket(g,i).distance_to(p)>54.: return
	elif point(line,v,g,i,true).distance_to(p)>28.: return
	var s = g.state
	if k>8:
		if not B.active(s) or s.fleet.beacons.jack.id!=i or not B.fit(s,k-8): return
		g.play_sound(g.LATCH,-6.)
	else:
		if B.next(s,k)!=i or not B.start(s,k):
			message = "Need 6B brass" if s.brass<B.COST else "Finish the current job first"
			return
		waiting = i
		g.play_sound(g.SEAT,-6.)
		g.north.view_rail(g,-13)
	g.save()

func tick(g):
	var s = g.state
	if chimes.inside: return chimes.tick(g)
	if B.active(s) and B.progress(s)<B.OPEN:
		waiting = s.fleet.beacons.jack.id
	else:
		if waiting>=0 and B.ready(s) and waiting==s.fleet.beacons.jack.id:
			g.play_sound(g.STARTER_NOTES[4],-9.)
		waiting = -1
	var n := B.count(s)
	if seen>=0 and n==seen+1:
		g.play_sound(g.BELL,-8.)
		g.north.view_rail(g,-13)
		g.save()
	seen = n
	if n==33: signals.tick(g)

func overlay(line,v,h) -> Array:
	var g = h.game
	var s = g.state
	var title := "Firewatch   •   %d / 33 beacons   •   +%d trade"%[B.count(s),B.reward(s)]
	if B.Chimes.open(s) and not B.Signals.active(s) and signals.selected<0:
		chimes.button(h,chimes.ENTRY,B.Chimes.title(s),true)
	if B.count(s)==33: return signals.overlay(self,h)
	var d: Dictionary = s.fleet.get("beacons",{})
	var help := "Drag a gold hub to its mint socket   •   6B brass"
	var live := B.active(s)
	var u := B.progress(s)
	var i: int = d.jack.id if live else selected
	for r in 8:
		if live: break
		var j := B.next(s,r)
		if j<0 or (i>=0 and j!=i): continue
		var a := point(line,v,g,j,false)
		var b := point(line,v,g,j,true)
		h.draw_line(a,b,h.INK,6.,true)
		h.draw_line(a,b,h.GOLD,2.,true)
		h.draw_circle(a,12.,h.INK)
		h.draw_circle(a,8.,h.GOLD)
		h.draw_circle(b,12.,h.INK,false,5.,true)
		h.draw_circle(b,11.,h.MINT,false,2.,true)
		g.north.arrow(h,a.lerp(b,.4),a.lerp(b,.6),h.GOLD,false)
	if held>=0:
		var start := tray(held-8).get_center() if held>8 else point(line,v,g,i,false)
		if start.distance_to(h.mouse)>5.: g.north.arrow(h,start,h.mouse,h.MINT,false)
	h.panel(45,249,183,124,h.INK,h.EDGE,12)
	h.label(45,278,"Jack load   −%d%%"%d.jade if d.get("jade",0) else "Beacon jack",17,h.MINT,true,183)
	if live:
		var rpm: float = s.Honey.rpm(s)*B.ratio(s,i)
		h.label(45,306,"%.1f rpm   •   %d%%"%[rpm,u*100.],16,h.WHITE,false,183)
		h.draw_rect(Rect2(60,319,153,7),h.EDGE)
		h.draw_rect(Rect2(60,319,153*u,7),h.MINT)
		h.draw_rect(Rect2(60+153*B.OPEN-1.5,316,3,13),h.GOLD)
		h.label(45,353,"+%d trade"%B.bonus(s,d.jack.lens),16,h.GOLD,true,183)
		help = "At 35% drag a lens to the lantern"
		if d.jack.lens:
			help = "Amber fitted   •   Higher trade" if d.jack.lens==2 else "Jade fitted   •   Future jacks take 1% less load"
		else:
			if B.ready(s):
				var target := socket(g,i)
				h.draw_circle(target,42.,h.INK,false,6.,true)
				h.draw_circle(target,42.,COLORS[held-8] if held>8 else h.MINT,false,2.,true)
				help = "Drag a lens to the ring   •   Alternate colours in a row for +30"
			for k in [1,2]:
				var y := tray(k).position.y
				var ink = COLORS[k] if B.ready(s) else h.FAINT
				h.panel(45,y,183,86,h.INK,ink,10)
				h.label(45,y+24,["","Jade   •   −1%","Amber   •   Trade"][k],16,ink,true,183)
				var plan: Vector3 = s.Rain.forecast(s,B.load_for(s,k)-B.load_at(s))
				var rate: float = plan.z*B.ratio(s,i)
				h.label(45,y+49,"%.1f N·m   •   %s"%[plan.x,"%.1f rpm"%rate if rate>.01 else "Stall"],14,h.WHITE,false,183)
				h.label(45,y+72,"+%d trade"%B.bonus(s,k),15,h.GOLD,false,183)
		if rpm<.001: help = "Stalled   •   Press 1 for Reduction"
	else:
		h.label(45,307,"Jade eases later lifts",15,COLORS[1],false,183)
		h.label(45,332,"Amber earns trade",15,COLORS[2],false,183)
		h.label(45,356,"Alternate for +30",15,h.WHITE,false,183)
	return [title,message if message else help]
