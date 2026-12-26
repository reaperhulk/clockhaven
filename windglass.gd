extends RefCounted
const B = preload("res://bellows.gd")
const W = preload("res://wind.gd")
const M = preload("res://metalwork.gd")
const UP := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const OFFSET := Vector3(0,0,-76.8)
const LINK := Rect2(804,411,417,95)
const GOLD := Color("eeb357")
const DARK := Color("122938")
const BRASS := Color("a15c2b")
const COLORS := [Color("e97341"),Color("259c99"),Color("9662bf")]
const TONES := [preload("res://audio/pipe0.wav"),preload("res://audio/pipe1.wav"),preload("res://audio/pipe2.wav")]
const NOTES := B.NOTES
var root: Node3D
var line := []
var banks := []
var stop_cache := {}
var refit_cache := {}
var pipes := []
# Each physical pipe owns one chord in its rank. The two pipes in
# each column are neighbours in pitch, with the shorter one in front.
var chords := []
var lengths := []
const LIP := 1.422
const MOUTHS := 37
const SEAT := 38
const PIN := 41
var finger := Vector2.ZERO
var last_pipe := -1
var pressed_pipe := -1
var matched := -1
var phrase := {}
var voiced := 0
var saved_load := 0.
var recalled := -1
var receipt := ""
var echo_left := 0.

static func note(n: int,j: int) -> String:
	var midi: int = 57+NOTES[n][j]
	return ["C","C♯","D","D♯","E","F","F♯","G","G♯","A","A♯","B"][midi%12]+str(midi/12-1)

static func pitches(j: int) -> Array:
	var order := []
	for n in B.SIZE:
		if B.SCORE[n][j]>0: order.append(n)
	order.sort_custom(func(a,b): return NOTES[a][j]>NOTES[b][j] or (NOTES[a][j]==NOTES[b][j] and a<b))
	return order

var stops := []
var voices: Array[AudioStreamPlayer] = []
var voice := [0,0,0]
var played := [-1,-1,-1]
var ringing := [0.,0.,0.]
var glows := []
var inside := false
var side := false
var held := -1
var stage := -1
var previous := -1
var preparing := -1
const SWITCH := Rect2(805,467,415,43)

func position(i: int) -> Vector3:
	return X*((i%9-4)*2.09)+Z*(4.03+2.18*(i/9))

func bank(j: int) -> Vector3:
	return X*(j-1)*6.4

func pipe(c,j: int,k: int,n: int):
	var tone: Color = COLORS[j]
	var m := M.new()
	# Open pipes speak an octave higher for half the air column.
	var h := LIP+4.48*pow(2.,(-9.-NOTES[n][j])/12.)
	chords.append(n)
	lengths.append(h)
	var bright := GOLD.lerp(tone,.33)
	m.shell([[.27,0.,DARK],[.31,.12,BRASS],[.29,.36,GOLD],[.19,.48,DARK],
		[.19,.69,BRASS],[.305,.82,bright],[.303,h-.48,bright],
		[.321,h-.4,tone],[.321,h-.25,tone],[.345,h-.19,GOLD],[.357,h,GOLD],
		[.262,h,GOLD],[.262,h-.26,DARK],[0.,h-.26,DARK]],16)
	m.ring(.292,.329,1.04,.076,GOLD,16)
	m.ring(.296,.313,h-.6,.045,BRASS,16)
	m.ring(.298,.316,h-.73,.06,GOLD,16)
	m.bar(0.,.292,.315,.21,1.28,.21,DARK)
	m.bar(0.,.294,.332,.242,1.402,.04,GOLD)
	var part = m.attach(root,c.metal)
	part.position = bank(j)+X*(k%7-3)*.786-Z*(2.58+k/7*1.07)+UP*.47
	var light := M.new()
	light.ring(.304,.328,h-.41,.176,Color.WHITE,16)
	var lamp = light.attach(part,c.metal)
	lamp.material_override = c.finish_for("54ebed")
	glows.append(lamp)
	pipes.append(part)

const CRANK := .39
const HEAD := 1.421
const CAP := .185
const PLATE := .184
const THICKNESS := .044
const END := HEAD-CAP*.5
const SEAL := PLATE+THICKNESS*.5
const YOKE := .63
var pumps := []

func hub(i: int) -> Vector3:
	return X*(i*6.4-3.2)

func pump(map,base,i: int):
	var c = map.city
	var pos := hub(i)
	var axle = c.group(root,pos)
	c.drum(axle,UP*.223,.168,.194,GOLD)
	c.box(axle,UP*.284+Z*CRANK*.5,Vector3(.183,.083,CRANK),DARK)
	c.drum(axle,UP*.53+Z*CRANK,.067,.53,GOLD)
	c.drum(axle,UP*.82+Z*CRANK,.11,.08,"70ffff")
	map.Batch.bake_upright(axle,c.metal)
	var yoke = c.group(root,pos+UP*YOKE)
	var outlets := []
	for side in [-1,1]:
		c.box(yoke,Z*.126*side,Vector3(1.31,.152,.087),GOLD)
		c.box(yoke,X*.565*side,Vector3(.18,.16,.238),DARK)
		var plate = c.drum(yoke,Z*PLATE*side,.215,THICKNESS,GOLD)
		plate.rotation.x = PI*.5
		var mount: Vector3 = pos-Z*1.61+X*side*.95
		c.drum(base,mount-UP*.047,.091,1.47,BRASS)
		c.box(base,mount+UP*YOKE+Z*.1,Vector3(.137,.154,.31),GOLD)
		c.box(base,pos+UP*YOKE+X*side*.598,Vector3(.055,.061,2.84),BRASS)
		# Both discharge checks feed a common manifold. A brass
		# elbow enters each adjacent wind chest above the gear tips.
		var origin := pos+UP*YOKE-Z*HEAD
		var elbow: Vector3 = origin+X*side*1.57
		var tube = c.drum(base,(origin+elbow)*.5,.068,1.57,GOLD)
		tube.rotation.z = PI*.5
		c.drum(base,elbow-UP*.22,.106,.61,BRASS)
		var tail = c.drum(base,elbow-UP*.466-Z*.261,.083,.54,GOLD)
		tail.rotation.x = PI*.5
		var seat: Vector3 = origin+X*side*1.24
		c.drum(base,seat,.144,.233,DARK)
		c.drum(base,seat+UP*.101,.177,.053,GOLD)
		outlets.append(c.drum(root,seat+UP*.145,.125,.06,BRASS))
	var channel = c.drum(base,pos+UP*YOKE+X*.836,.049,2.*HEAD,GOLD)
	channel.rotation.x = PI*.5
	c.box(base,pos+Z*HEAD+UP*YOKE+X*.746,Vector3(.224,.126,.13),DARK)
	map.Batch.bake_upright(yoke,c.metal)
	var chambers := []
	for side in [-1,1]:
		var fixed: Vector3 = pos+Z*side*HEAD+UP*YOKE
		c.box(base,fixed,Vector3(1.99 if side==-1 else 1.345,.153,.122),DARK)
		var seat = c.drum(base,fixed,.303,CAP,GOLD)
		seat.rotation.x = PI*.5
		var m := M.new()
		var folds := []
		for k in 8:
			folds.append([.169,k/8.,DARK])
			folds.append([.254,(k+.4)/8.,BRASS])
			folds.append([.254,(k+.6)/8.,GOLD])
		folds.append([.169,1.,BRASS])
		m.shell(folds,16)
		var fold = m.attach(root,c.metal)
		fold.rotation.x = side*PI*.5
		chambers.append(fold)
	pumps.append({"axle":axle,"yoke":yoke,"folds":chambers,"outlets":outlets})

func pump_motion(map,s,i: int):
	var unit: Dictionary = pumps[i]
	var angle := B.phase(s.Honey.travel(s),i)
	unit.axle.rotation.y = fmod(-angle,TAU)
	var shift := CRANK*cos(angle)
	unit.yoke.position.z = shift
	for k in 2:
		var side := 2*k-1
		var fold = unit.folds[k]
		fold.position = unit.yoke.position+Z*side*SEAL
		fold.scale.y = END-shift*side-SEAL
		var open := B.outlet(s.fleet.organ,i)==i+k
		unit.outlets[k].material_override = map.city.finish_for("54ebed" if open else BRASS)

func valve(game,i: int) -> Vector2:
	return game.screen_point(root.global_position+hub(i)+UP*YOKE)

func build(map):
	var c = map.city
	root = c.group(map,Vector3.ZERO)
	var base = c.group(root,Vector3.ZERO)
	# Pumps connect below the ridge, clear of the swept gear envelopes.
	var end: float = -OFFSET.z
	c.box(base,Z*end*.5-UP*2.84,Vector3(.71,.55,end),BRASS)
	for i in 18:
		var q: Vector3 = map.gale.shaft(i,W.PLAN[i][0])-OFFSET
		c.box(base,X*q.x*.5+Z*q.z-UP*2.84,Vector3(absf(q.x),.33,.37),GOLD)
		c.drum(base,q-UP*2.52,.213,.72,BRASS)
		c.drum(base,q-UP*2.85,.331,.38,GOLD)
	for i in 7:
		var p := Z*(6-i)*3.2
		line.append(map.wheel(root,p,32,c.BRASS if i%2 else c.COPPER))
		c.drum(base,p-UP*1.42,.206,2.75,GOLD)
		c.drum(base,p-UP*.54,.44,.54,DARK)
		c.box(base,p+Z*1.6-UP*.96,Vector3(.71,.24,3.22),DARK)
	c.box(base,-Z*1.47-UP*.98,Vector3(20.12,.51,7.11),DARK)
	c.box(base,-Z*1.47-UP*1.26,Vector3(20.15,.083,7.15),GOLD)
	for j in 3:
		c.drum(base,bank(j)-Z*.8-UP*1.72,2.48,.95,DARK,2.9,12)
		c.drum(base,bank(j)-Z*.8-UP*2.23,2.41,.1,GOLD,2.49,12)
	# The keyboard sits on cantilever rails, leaving the drive exposed.
	for edge in [-1,1]:
		var at: Vector3 = X*edge*8.38
		c.box(base,at+Z*3.38-UP*1.22,Vector3(.74,.26,6.36),DARK)
		c.box(base,at+Z*3.38-UP*1.067,Vector3(.77,.055,6.38),GOLD)
		for k in 5:
			var mount := at+Z*(.54+k*1.42)
			c.drum(base,mount-UP*1.486,.29,.31,BRASS,.35,8)
			c.drum(base,mount-UP*1.91,.09,.55,GOLD,.29,8)
		for k in 2:
			var mount := at+Z*(4.03+2.18*k)
			for h in [-.95,-.74,.24,.33]:
				c.drum(base,mount+UP*h,.47,.077,BRASS)
	c.box(base,-Z*4.91-UP*.85,Vector3(20.2,.32,.33),GOLD)
	for j in 3:
		var p := bank(j)
		if j!=1:
			for k in [1,2]:
				var q: Vector3 = p*(k*.5)
				banks.append(map.wheel(root,q,32,c.BRASS if k==1 else c.COPPER))
				c.drum(base,q-UP*.49,.33,.84,GOLD)
		c.drum(base,p-UP*.43,1.44,.17,BRASS)
		c.box(base,p-Z*3.16-UP*.18,Vector3(6.3,1.29,2.46),DARK)
		c.box(base,p-Z*3.16+UP*.431,Vector3(6.34,.113,2.5),GOLD)
		c.box(base,p-Z*1.91,Vector3(6.1,.55,.09),COLORS[j])
		var order := pitches(j)
		for k in 14:
			var column := absi(k%7-3)*2-int(k%7>3)
			pipe(c,j,k,order[column*2+k/7])
		for k in 9:
			var q := p+X*(k-4)*.65-Z*1.8
			c.drum(base,q+UP*.02,.103,.61,GOLD,.075,8)
	for k in 4:
		var col := X*(k*6.4-9.6)-Z*4.18
		c.drum(base,col+UP*2.63,.49,6.87,DARK,.32,12)
		for y in [1.,4.74,5.51,5.88]:
			c.drum(base,col+UP*y,.478,.112,GOLD,.49,12)
		for ray in 8:
			var p := col+Vector3(sin(TAU*ray/8),0.,cos(TAU*ray/8))*.412
			c.drum(base,p+UP*2.85,.045,3.64,GOLD,.023,6)
		c.drum(base,col+UP*6.57,.56,1.42,COLORS[k%3],.032,8)
		c.drum(base,col+UP*7.32,.084,.29,GOLD)
	# Two manuals clear the central transfer wheels underneath.
	for j in 2:
		c.box(base,Z*(4.03+2.18*j)+UP*.57,Vector3(19.11,.4,2.16),DARK)
		for k in [-1,1]:
			c.drum(base,Z*(4.03+2.18*j)+X*8.38*k-UP*.49,.38,1.73,GOLD)
			c.box(base,Z*(4.03+2.18*j)+X*9.57*k+UP*.63,Vector3(.156,.49,2.2),GOLD)
		c.box(base,Z*(5.+2.18*j)+UP*.68,Vector3(19.13,.3,.125),GOLD)
	for i in 18:
		var p := position(i)
		c.drum(base,p+UP*.81,.877,.127,GOLD,.84,16)
		c.drum(base,p+UP*.9,.79,.11,DARK,.78,16)
		stops.append(c.drum(root,p+UP*1.06,.706,.22,BRASS,.642,16))
	for i in 2: pump(map,base,i)
	map.Batch.bake_upright(base,c.metal)

func sync(map,s):
	if not B.open(s):
		if root: root.hide()
		previous = -1
		echo_left = 0.
		last_pipe = -1
		pressed_pipe = -1
		preparing = -1
		return
	if not root: build(map)
	B.init(s)
	root.position = map.gale.root.position+OFFSET
	root.show()
	var a: float = map.gale.spine.back().rotation.y
	for part in line:
		a = map.city.mesh_phase(PI,a,32,32)
		part.rotation.y = fmod(a,TAU)
	for k in 4:
		var beta := -PI/2 if k<2 else PI/2
		var from: float = a if k%2==0 else banks[k-1].rotation.y
		banks[k].rotation.y = fmod(map.city.mesh_phase(beta,from,32,32),TAU)
	for i in 2: pump_motion(map,s,i)
	var o: Dictionary = s.fleet.organ
	for i in 18:
		var j: int = o.next[i] if preparing==o.stage else o.to[i]
		var paint: Color = COLORS[j] if j>=0 else (DARK if unavailable(o,i) else BRASS)
		var down := false
		for k in 3:
			if o.stage==B.SIZE and played[k]==i and ringing[k]>0.: down = true
		if inside and side and o.stage<B.SIZE:
			paint = BRASS if i<o.stage else DARK
			j = -1
			down = i==held or (i==recalled and echo_left>1.65)
		stops[i].material_override = map.city.finish_for("54ebed") if down else map.city.finish_for(paint)
		stops[i].position.y = 1.18 if j>=0 else (.996 if down else 1.06)
	for j in 3:
		var u := 1.-B.remaining(s,j)/B.need(s,j) if B.need(s,j)>0 else 0.
		for k in 14:
			var id := j*14+k
			var chord: int = chords[id]
			glows[id].visible = (chord<=o.stage and played[j]==chord and ringing[j]>0.) or (chord==o.stage and o.flow[j]>0 and u>.08)
			pipes[id].scale.y = 1. if chord<o.stage else (.042+.958*u if chord==o.stage else .042)

func sound(game,n: int,j: int,level := 0.):
	last_pipe = -1
	matched = -1
	played[j] = n
	ringing[j] = .55
	if game.state.muted: return
	game.chamber.feature()
	while voices.size()<9:
		var v := AudioStreamPlayer.new()
		v.bus = game.effects_bus
		v.stream = TONES[voices.size()%3]
		game.add_child(v)
		voices.append(v)
	var v := voices[j+voice[j]*3]
	voice[j] = (voice[j]+1)%3
	v.volume_db = level
	v.pitch_scale = pow(2.,NOTES[n][j]/12.)
	v.play()

var aim := -1
var dwell := 0.
var heard := false
var after_drop
var source_rank := -1
var spare := -1
var before_drop
var refresh := 0.
var arrangement := {}
var preview_row := -1
var preview_lead := -1

# Forecast at most a few times a second while the governor settles.
# Moving between rows or choosing another lead refreshes immediately.
func preview_pin(game,delta: float):
	var s = game.state
	if preparing==stage or not B.can_arrange(s):
		arrangement.clear()
		return
	var p: Vector2 = game.north.pointer
	var row := rack_at(p)
	var lead := wheel_at(game,p)
	if row>=0: lead = B.waiting(s)
	elif lead>=0: row = held-PIN
	refresh -= delta
	if row==preview_row and lead==preview_lead and refresh>0.: return
	preview_row = row
	preview_lead = lead
	refresh = .2
	arrangement = B.arrange(s,row,lead,held-PIN)


func wheel_at(game,p: Vector2) -> int:
	for j in 3:
		if p.distance_to(target(game,j))<=62: return j
	return -1

func audition(game,delta: float):
	var s = game.state
	var hit := chord_at(game,game.north.pointer) if source_rank>=0 else -1
	if hit==held: hit = -1
	if spare!=hit:
		spare = hit
		refresh = 0.
		after_drop = null
	if spare>=0:
		aim = -1
		refresh -= delta
		if refresh<=0.:
			refresh = .15
			var trial = s.simulation_copy()
			after_drop = null
			if B.exchange(trial,held,spare,source_rank):
				after_drop = trial.advance_chord()
				before_drop = s.chord_forecast()
		return
	var j := wheel_at(game,game.north.pointer)
	if aim!=j:
		aim = j
		dwell = 0.
		heard = false
		refresh = 0.
	if aim<0: return
	refresh -= delta
	var future := preparing==stage or B.direct(s,held,j)
	if future:
		if not B.can_queue(s,held,j): return
	else:
		if refresh<=0.:
			refresh = .15
			after_drop = s.chord_forecast(held,j)
			before_drop = s.chord_forecast() if after_drop.valid and B.active(s) else null
		if not after_drop.valid: return
	dwell += delta
	if not heard and dwell>=.18:
		sound(game,stage+int(future),j,-6.)
		heard = true

func confirm_note(game,n: int,j: int):
	if aim!=j or not heard: sound(game,n,j)
	else: game.play_sound(game.SEAT,-16.)

func listen(game,delta: float):
	echo_left = maxf(0.,echo_left-delta)
	for j in 3: ringing[j] = maxf(0.,ringing[j]-delta)
	if inside and not side and held in range(18) and stage<B.SIZE and stage==B.count(game.state):
		audition(game,delta)
	if inside and not side and held in range(PIN,PIN+3) and stage==B.count(game.state):
		preview_pin(game,delta)
	var n := B.count(game.state)
	if previous!=n: echo_left = 0.
	var ridge: bool = game.north.gale.inside and n<=2
	if (inside or ridge) and previous>=0 and n==previous+1:
		for j in 3:
			if B.SCORE[previous][j]: sound(game,previous,j)
	previous = n

func unavailable(o: Dictionary,i: int) -> bool:
	if preparing==o.stage: return o.to[i]>=0 or o.used[i]>0
	return i in o.rest or o.next[i]>=0

func key(game,i: int) -> Vector2:
	return game.screen_point(root.global_position+position(i)+UP*1.19)

func target(game,j: int) -> Vector2:
	return game.screen_point(root.global_position+bank(j)+UP*.22)

func rack_row(row: int) -> Rect2:
	return Rect2(805,316+row*49,417,44)

func rack_at(p: Vector2) -> int:
	for row in 3:
		if rack_row(row).has_point(p): return row
	return -1

func pin_head(row: int,index: int) -> Vector2:
	return Vector2(1038+index*40,rack_row(row).get_center().y)

func draw_rack(h,s) -> String:
	var n := B.count(s)
	if n==B.SIZE:
		h.label(805,359,"All 42 pipes voiced",22,h.GOLD,true,417)
		h.label(805,400,"Tap a stop to replay its chord",17,h.WHITE,false,417)
		h.label(805,433,"Sweep the pipes to play your own melody",16,h.MINT,false,417)
		return ""
	if not B.pins(s):
		var lesson: Array = [
			["Air from Gale Reach","Each stop draws air from one tower.","Its number is the air per turn."],
			["Shared drive","More air takes more torque.","Hold over a wheel to compare times."],
			["This chord earns your first pin","You’ll also gain a third stop.","Drag pins between rows to change perks."]][n]
		var o: Dictionary = s.fleet.organ
		if B.active(s) and preparing!=n:
			var rank := n
			var first: int = o.to.find(rank)
			var supply := "Tower %d powers %s"%[first+1,B.RANK[rank]] if B.connected(s)==1 else "%d towers power %s"%[B.connected(s),B.RANK[rank]]
			var action := "Tap %s when the wheel turns gold."%B.RANK[rank]
			if B.audible(s,rank): action = "Tap gold to cut pump load by 18%."
			if B.tuned(s,rank): action = "Tuned   •   Pump load reduced by 18%"
			var next := "Finish three chords to earn a pin."
			if n==2: next = "Finish for a third stop and your first pin."
			elif B.upcoming(s,n+1): next = "Prepare "+B.RANK[n+1]+" while "+B.RANK[rank]+" plays."
			elif n+1 in o.next: next = B.RANK[n+1]+" starts when "+B.RANK[n]+" fills."
			if spare_pump(s,0,rank) or spare_pump(s,1,rank):
				next = "Or drag gold to a teal crank for more air."
			lesson = [supply,action,next]
		elif preparing==n:
			lesson = ["Queue chord %d"%(n+2),"Drag a free stop to a lit wheel.","Tap a queued stop to release it."]
		h.label(805,345,lesson[0],19,h.GOLD,true,417)
		for j in 2: h.label(805,381+25*j,lesson[j+1],17,h.WHITE,false,417)
		for j in 3: h.panel(812+j*136,429,129,7,h.GOLD if j<n else h.EDGE,h.EDGE,3)
		return "First pin   •   %d / 3 chords"%n
	var layout := B.rack(s)
	var source := held-PIN
	var dest := rack_at(h.game.north.pointer)
	var dragging := source in range(3) and stage==n
	var valid := dragging and B.can_move_pin(s,source,dest)
	if valid:
		layout[source] -= 1
		layout[dest] += 1
	var o: Dictionary = s.fleet.organ
	var relief := "Relief   −%d%% load"%(layout.x*B.RELIEF_PERCENT) if layout.x else "Relief   0%"
	var rows := [relief,"Stops   %d total"%(3+layout.y),"Returns   %d / %d"%[maxi(0,layout.z-o.spent),layout.z]]
	for row in 3:
		var rect := rack_row(row)
		var tint: Color = h.GOLD if layout[row] else h.FAINT
		if dragging:
			if row==dest and dest!=source: tint = h.MINT if valid else h.CORAL
			elif B.can_move_pin(s,source,row): tint = h.MINT
		h.panel(rect.position.x,rect.position.y,rect.size.x,rect.size.y,h.INK,tint if dragging else h.EDGE,10)
		h.label(rect.position.x+13,rect.position.y+28,rows[row],16,tint,true)
		for index in (5 if row==0 else 3):
			var p := pin_head(row,index)
			h.ring(p,14,h.EDGE)
			if index>=layout[row]: continue
			var color: Color = h.MINT if valid and row==dest and index==layout[row]-1 else h.GOLD
			if row==2 and index<o.spent: color = h.FAINT
			h.cog(p,12,color)
			h.draw_circle(p,4,h.INK)
			h.draw_circle(p,2,color)
	if dragging and arrangement:
		for i in 18:
			var j: int = arrangement.to[i]
			if j>=0: h.ring(key(h.game,i),27,COLORS[j].lightened(.35))
			if i in arrangement.rest: h.draw_circle(key(h.game,i)+Vector2(0,16),4,h.GOLD)
		h.ring(target(h.game,arrangement.lead),53,h.GOLD)
	elif dragging and not B.active(s) and dest<0:
		h.cog(h.game.north.pointer,11,h.GOLD)
	if preparing!=n and B.can_arrange(s):
		if dragging and arrangement:
			return ["One pump per pipe","Fill all available stops","Reuse pumps as pipes fill"][arrangement.row]
		return "Drag gold to a wheel to play or a row to refit"
	if n<15 and not B.active(s): return "Drag pins to refit   •   Next pin at chord %d"%((B.pins(s)+1)*3)
	return "Release all stops to move pins" if B.active(s) else "Drag a gold pin to another row to refit"

func pin_advice(s,p: Vector2) -> Array:
	var source := held-PIN
	var dest := rack_at(p)
	if stage!=B.count(s): return ["Chord complete","Release and pick up a pin again"]
	if B.active(s): return ["Pins locked while pumping","Release all stops or wait for the chord to finish"]
	if preparing!=stage and B.can_arrange(s):
		if arrangement:
			var rank: String = B.RANK[arrangement.lead]
			var label := "Fastest → %s   •   %d %s   •   %.2f N·m"%[rank,arrangement.pumps,"pump" if arrangement.pumps==1 else "pumps",arrangement.load]
			var eta := "~%.1f s"%arrangement.seconds if is_finite(arrangement.seconds) else "Would stall"
			if dest<0:
				return [label,eta+"   •   "+("Release to play   •   Pull away to cancel" if is_finite(arrangement.seconds) else "Choose a lighter arrangement")]
			if dest==source: return [label,eta+"   •   Drag to a lit wheel to give it the fastest tower"]
			return [label,eta+"   •   Release to refit   •   Drag the fitted pin to a wheel to play"]
		if dest<0: return ["Choose a lit wheel","Fastest tower feeds that wheel   •   Release here to cancel"]
	if dest<0 or dest==source: return ["Move a pin between rows","Release on a teal row to fit   •   Release outside to cancel"]
	if not B.can_move_pin(s,source,dest):
		if dest!=B.Rack.RELIEF and B.rack(s)[dest]>=3: return ["Row full","Up to three pins fit here"]
		return ["The next chord needs those stops","Unqueue a stop before moving its pin"]
	var effect: String = ["Ease pump load","Feed one more stop at once","Reroute a freed stop each chord"][dest]
	var layout := B.rack(s)
	return [pin_change(layout,source,-1)+"   •   "+pin_change(layout,dest,1),effect+"   •   Release to fit"]

func pin_change(layout: Vector3i,row: int,delta: int) -> String:
	var value := layout[row]
	if row==B.Rack.RELIEF: return "Relief %d%% → %d%%"%[B.RELIEF_PERCENT*value,B.RELIEF_PERCENT*(value+delta)]
	if row==B.Rack.STOPS: return "Stops %d → %d"%[3+value,3+value+delta]
	return "Returns %d → %d"%[value,value+delta]

func button(i: int) -> Rect2:
	return Rect2(808+105*(i-4),597,97,46)

func available(s,i: int) -> bool:
	return B.active(s) and (s.fleet.organ.flow[i]>0. or s.fleet.organ.flow[i+1]>0.)

func destination(game,i: int,p: Vector2) -> int:
	for j in [i,i+1]:
		if target(game,j).distance_to(p)<58: return j
	return -1 if valve(game,i).distance_to(p)<36 else -2

# Reverse the usual crank gesture to tune and connect in one stroke.
# Never borrow an occupied crank from another rank.
func spare_pump(s,i: int,j: int) -> bool:
	return B.audible(s,j) and B.outlet(s.fleet.organ,i)<0 and B.accepts(s,i,j)

func pump_at(game,j: int,p: Vector2) -> int:
	for i in 2:
		if spare_pump(game.state,i,j) and p.distance_to(valve(game,i))<36: return i
	return -1

var pump_key := []
var pump_until := 0
var pump_before
var pump_after

# Compare the same starting phase through valve closures and automatic
# returns. For a wheel drag the alternative is releasing on the wheel.
func pump_times(s,i: int,j: int,tune: bool):
	var o: Dictionary = s.fleet.organ
	var key := [i,j,tune,o.stage,o.load,o.to.duplicate(),o.get("boost",[]).duplicate(),s.Honey.gear(s),s.drive]
	if key==pump_key and Time.get_ticks_msec()<pump_until: return
	pump_key = key
	pump_until = Time.get_ticks_msec()+200
	var trial = s.simulation_copy()
	if tune: B.voice(trial,j)
	pump_before = trial.chord_forecast()
	if i>=0: B.divert(trial,i,j)
	pump_after = trial.advance_chord()

func pump_line(h,tune: bool,disconnect := false) -> String:
	if not is_finite(pump_after.seconds): return "Would stall   •   Pull away to cancel"
	var before: String = h.duration_text(pump_before.seconds) if is_finite(pump_before.seconds) else "stalled"
	var after: String = h.duration_text(pump_after.seconds)
	var job := "Chord" if is_finite(pump_after.finish) else "Pumping"
	var times := job+"   "+before+" → "+after
	if tune: return job+"   •   Tune alone   "+before+"   •   With crank   "+after+("   •   Slower" if pump_after.seconds>pump_before.seconds+.05 else "")
	if pump_after.seconds>pump_before.seconds+.05: return times+"   •   Slower"
	return times+("   •   Release to disconnect" if disconnect else "   •   Release to fit")

func tune_preview(h,j: int) -> Array:
	var game = h.game
	var s = game.state
	var p: Vector2 = game.north.pointer
	var wheel := target(game,j)
	var pump := pump_at(game,j,p)
	var nearby := false
	for i in 2:
		if not spare_pump(s,i,j): continue
		nearby = true
		var crank := valve(game,i)
		var tint: Color = h.GOLD if pump==i else h.MINT
		h.ring(crank,32,tint)
		game.north.arrow(h,wheel.move_toward(crank,50),crank.move_toward(wheel,34),tint,false)
	pump_times(s,pump,j,true)
	var base: float = pump_before.start_torque if pump>=0 else s.fleet.organ.load
	var title := "Tune %s   •   Pumps %.2f → %.2f N·m"%[B.RANK[j],base,pump_after.start_torque]
	if pump>=0: return [title,pump_line(h,true)]
	if p.distance_to(wheel)>47: return [title,"Release here to cancel"]
	return [title,"Release to tune   •   Drag to a teal crank for more air" if nearby else "Release to tune   •   Slide away to cancel"]

func mouth(game,id: int) -> Vector2:
	return game.screen_point(pipes[id].to_global(UP*lengths[id]))

func pipe_at(game,p: Vector2) -> int:
	var nearest := -1
	var radius := 15.
	for id in pipes.size():
		if chords[id]>=stage: continue
		var distance := mouth(game,id).distance_to(p)
		if distance<radius:
			nearest = id
			radius = distance
	return nearest

func play_pipe(game,id: int):
	if pressed_pipe!=id: pressed_pipe = -1
	sound(game,chords[id],id/14)
	last_pipe = id

func add_note(game,id: int):
	var rank := id/14
	if phrase.has(rank) or not B.matches(game.state,rank,chords[id]): return
	phrase[rank] = id
	play_pipe(game,id)

func phrase_refs(s) -> Dictionary:
	var refs := {}
	for rank in phrase:
		var ref: int = chords[phrase[rank]]
		if B.matches(s,rank,ref): refs[rank] = ref
	return refs

func tune_phrase(game,p: Vector2):
	var s = game.state
	var id := pipe_at(game,p)
	if id<0 or not B.matches(s,id/14,chords[id]): return
	add_note(game,id)
	var refs := phrase_refs(s)
	var load: float = s.fleet.organ.load
	if B.voice_together(s,refs):
		matched = stage
		voiced = refs.size()
		saved_load = load-s.fleet.organ.load
		for rank in refs:
			if ringing[rank]<.15: ringing[rank] = .35
		game.save()

# Sweep the whole pointer segment in order so a quick glissando still
# catches intervening notes when the OS coalesces motion events.
func sweep(game,p: Vector2):
	if stage!=B.count(game.state): return
	var delta := p-finger
	if delta.length_squared()<.01: return
	var crossed := []
	for id in pipes.size():
		if chords[id]>=stage: continue
		var center := mouth(game,id)
		var t := clampf((center-finger).dot(delta)/delta.length_squared(),0.,1.)
		if center.distance_to(finger+delta*t)<12.: crossed.append(Vector2(t,id))
	crossed.sort()
	for hit in crossed:
		if phrase: add_note(game,int(hit.y))
		elif int(hit.y)!=last_pipe: play_pipe(game,int(hit.y))
	finger = p

func score(h,s,n: int) -> String:
	var advice := ""
	var o: Dictionary = s.fleet.organ
	var selection := B.references(s,held) if held in range(n) else {}
	for j in 3:
		var need := B.need(s,j)
		if not need: continue
		var left := B.remaining(s,j)
		var x := 44+220*j
		var ink: Color = COLORS[j].lightened(.4)
		var state := "Filling" if o.flow[j] else "No air"
		if left<.0000001: state = "Ready"
		elif B.seated(s,j): state = "−30%"
		elif B.can_seat(s,j):
			state = "Seat valve"
			ink = h.MINT
			if not advice: advice = "V to return   •   Drag the %s wheel to a teal pipe for 30%% relief"%B.RANK[j]
		elif B.tuned(s,j): state = "−18%"
		elif selection.has(j):
			state = "Match"
			ink = h.MINT
		elif B.audible(s,j):
			state = "Tune"
			ink = h.GOLD
		h.panel(x,108,208,47,h.INK,h.EDGE,10)
		h.label(x+12,135,B.RANK[j]+" "+note(n,j),16,h.WHITE,true)
		h.label(x+105,135,state,15,ink,false,98)
		h.draw_rect(Rect2(x+12,144,184,3),h.EDGE)
		h.draw_rect(Rect2(x+12,144,184*(1.-left/need),3),ink)
	return advice

func chord_at(game,p: Vector2) -> int:
	var distance := 27.
	var found := -1
	for i in B.SIZE:
		var d := key(game,i).distance_to(p)
		if d<distance:
			found = i
			distance = d
	return found

func chord_name(i: int) -> String:
	var names := PackedStringArray()
	for j in 3:
		if B.SCORE[i][j]: names.append(note(i,j))
	return "Chord %d   •   "%(i+1)+"   ".join(names)

func recall(game,i: int):
	var s = game.state
	for j in 3:
		if B.SCORE[i][j]: sound(game,i,j)
	recalled = i
	echo_left = 2.2
	receipt = ""
	var refs := B.references(s,i)
	var old: float = s.fleet.organ.load
	if B.voice_together(s,refs):
		var names := PackedStringArray()
		for j in refs: names.append(B.RANK[j])
		receipt = "%s tuned   •   −%.2f N·m"%[" + ".join(names),old-s.fleet.organ.load]
		game.save()

func press(game,p: Vector2) -> bool:
	if not inside: return false
	held = -1
	aim = -1
	heard = false
	after_drop = null
	pump_key.clear()
	source_rank = -1
	spare = -1
	phrase.clear()
	voiced = 0
	stage = B.count(game.state)
	if side:
		var i := chord_at(game,p)
		if i>=0 and i<stage:
			held = i
			return true
		held = 30
		return true
	if preparing!=stage and stage>0:
		var nearest := pipe_at(game,p)
		if nearest>=0:
			held = MOUTHS
			finger = p
			pressed_pipe = nearest
			var rank := nearest/14
			if B.matches(game.state,rank,chords[nearest]):
				for id in chords.size():
					if id/14!=rank and B.matches(game.state,id/14,chords[id]):
						phrase[rank] = nearest
						break
			play_pipe(game,nearest)
			return true
	if stage<B.SIZE-1 and (B.active(game.state) or preparing==stage or game.state.fleet.organ.next.count(-1)<18) and SWITCH.has_point(p):
		held = 31
		return true
	if preparing!=stage:
		for i in 2:
			if p.distance_to(valve(game,i))<36 and available(game.state,i):
				held = 35+i
				return true
		for j in 3:
			if B.can_seat(game.state,j) and p.distance_to(target(game,j))<=47:
				held = SEAT+j
				return true
			if B.audible(game.state,j) and p.distance_to(target(game,j))<=47:
				held = 32+j
				return true
	if stage<B.SIZE and B.pins(game.state)>0:
		var row := rack_at(p)
		if row>=0 and B.rack(game.state)[row]>0:
			held = PIN+row
			refresh = 0.
			preview_pin(game,0.)
			return true
	for k in range(4,8):
		if button(k).has_point(p):
			held = 18+k
			return true
	for i in 18:
		if key(game,i).distance_to(p)<35:
			held = i
			if preparing!=stage and stage<B.SIZE: source_rank = game.state.fleet.organ.to[i]
			return true
	return true

func release(game,p: Vector2):
	var k := held
	held = -1
	var s = game.state
	if k==30:
		game.north.view_organ(game,false)
		return
	if k<0 or stage!=B.count(s): return
	if side and k in range(stage):
		if chord_at(game,p)==k: recall(game,k)
		return
	if k in range(PIN,PIN+3):
		var lead := wheel_at(game,p)
		if preparing!=stage and lead>=0 and B.play_arrangement(s,k-PIN,lead):
			game.play_sound(game.LATCH,-6.,p.x)
			game.save()
		elif B.move_pin(s,k-PIN,rack_at(p)):
			game.play_sound(game.SEAT,-7.,p.x)
			game.save()
		arrangement.clear()
		return
	if k==MOUTHS:
		sweep(game,p)
		if phrase:
			tune_phrase(game,p)
			phrase.clear()
		elif pressed_pipe>=0 and pipe_at(game,p)==pressed_pipe:
			if B.voice(s,pressed_pipe/14,chords[pressed_pipe]):
				matched = stage
				game.save()
		return
	if k in [35,36]:
		var j := destination(game,k-35,p)
		if B.divert(s,k-35,j):
			game.play_sound(game.SEAT,-9.)
			game.save()
		return
	if k in range(SEAT,SEAT+3):
		var rank := k-SEAT
		var id := pipe_at(game,p)
		if id>=0 and id/14==rank and B.seat(s,rank,chords[id]):
			sound(game,stage,rank)
			game.save()
		return
	if k in range(32,35):
		var rank := k-32
		var pump := pump_at(game,rank,p)
		if pump>=0:
			pump_key.clear()
			pump_times(s,pump,rank,true)
			if not is_finite(pump_after.seconds): return
		if (pump>=0 or p.distance_to(target(game,rank))<=47) and B.voice(s,rank):
			if pump>=0: B.divert(s,pump,rank)
			sound(game,stage,rank)
			game.save()
		return
	if k==31:
		if SWITCH.has_point(p): preparing = -1 if preparing==stage else stage
		return
	if preparing==stage and k<18:
		var dest := wheel_at(game,p)
		if dest==-1 and p.distance_to(key(game,k))>=35: return
		if B.queue(s,k,dest):
			if dest>=0: confirm_note(game,stage+1,dest)
			else: game.play_sound(game.SEAT,-9.)
			game.save()
		return
	if k>=18:
		k -= 18
		if not button(k).has_point(p): return
		if k==7: s.Honey.allocate(s,0)
		else:
			if s.Honey.shifting(s): s.Honey.allocate(s,0)
			s.Honey.shift(s,k-4)
		game.play_sound(game.SHIFT,-9.)
	elif stage==B.SIZE:
		if key(game,k).distance_to(p)>35: return
		for j in 3:
			if B.SCORE[k][j]: sound(game,k,j)
		return
	elif p.distance_to(key(game,k))<35:
		if s.fleet.organ.next[k]>=0:
			if not B.queue(s,k,-1): return
		elif not B.route(s,k,-1): return
		game.play_sound(game.SEAT,-9.)
	else:
		var hit := chord_at(game,p) if source_rank>=0 else -1
		if hit>=0:
			if B.exchange(s,k,hit,source_rank):
				game.play_sound(game.SHIFT,-9.)
				game.save()
			return
		var j := wheel_at(game,p)
		var future := B.direct(s,k,j)
		if j>=0 and (B.queue(s,k,j) if future else B.route(s,k,j)):
			confirm_note(game,stage+int(future),j)
			game.save()
		return
	game.save()

func overlay(h) -> Array:
	var game = h.game
	var s = game.state
	var o: Dictionary = s.fleet.organ
	var n: int = o.stage
	var title := "Windglass Hall   •   %d / 18 chords"%n
	if side:
		if n==B.SIZE: game.north.ridge_link(h,"Saltglass Delta   [D]","Route water to revive the delta")
		var help := "Play a numbered chord   •   V to return to the stops" if n else "Finish the first chord to play it here   •   V to return"
		if n<B.SIZE:
			var advice := score(h,s,n) if B.active(s) else ""
			if advice: help = advice
			elif n and not B.active(s): help = "Play a numbered chord   •   V to route air for chord %d"%(n+1)
			var pick := -1
			var most := 0
			for i in n:
				var p := key(game,i)
				var hits := B.references(s,i).size()
				if hits>most:
					pick = i
					most = hits
				var tint: Color = h.MINT if hits else h.GOLD
				h.draw_circle(p,14,h.INK)
				h.ring(p,14,tint)
				h.label(p.x-16,p.y+5,str(i+1),14,tint,true,32)
			if pick>=0: help = "Play teal key %d to tune matching notes   •   V to return"%(pick+1)
		else: help = "Play the keyboard   •   V to return"
		if held in range(n):
			title = chord_name(held)
			var hits := B.references(s,held).size()
			help = "Release to play   •   Slide away to cancel"
			if hits: help = "Release to tune %d %s   •   18%% less load per match"%[hits,"rank" if hits==1 else "ranks"]
		elif echo_left>0.:
			title = chord_name(recalled)
			if receipt: help = receipt+"   •   V to return"
		return [title,help]
	var help := "Drag a numbered stop to a lit wheel   •   Higher flow draws more torque"
	var complete := n==B.SIZE
	var busy := B.active(s)
	var planned: int = 18-o.next.count(-1)
	var preview := preparing==n
	var routes: Array = o.next if preview else o.to
	var assigned: int = 18-routes.count(-1)
	var can_tune := false
	var valve_rank := -1
	var swap := B.refit(s,refit_cache) if busy and not preview and (held<0 or source_rank>=0 and held in range(18)) else {}
	if swap and held>=0 and held!=swap.old: swap = {}
	var hint := B.guide(s) if not swap and busy and not preview and held<0 else {}
	var suggestion := B.suggest(s,B.waiting(s),stop_cache) if not preview and not complete and held<0 and not hint else {}
	if suggestion.has("crank"): hint = suggestion
	var reference := -1
	var matches := {}
	var full := assigned==B.capacity(s)
	if not busy and not complete:
		title = "Chord %d / 18   •   +%s brass / turn"%[n+1,h.amount(s.North.trade_gain(s,.12))]
		if n==1: title += "   •   Play key 1 [V]"
		elif n==3 and o.air==[0.,0.,0.]:
			title = "Third stop unlocked   •   First pin fitted"
		elif n<15 and n%3==2: title += "   •   +1 pin"
		elif n==17: title += "   •   Saltglass Delta"
	if busy: help = "Drag a stop to reroute   •   Tap to release   •   V to inspect"
	if full: help = "All stops in use   •   Drag to reroute or tap to release"
	if preview:
		title = "Preparing chord %d   •   %d stops"%[n+2,planned]
		help = "Drag unused stops now   •   They engage when the current chord ends"
	if complete: help = "Slide across pipe mouths for notes   •   Tap a stop for a chord"
	if s.Honey.pending(s): help = "The bee is using the drive"
	h.panel(782,111,466,552,h.PANEL,h.EDGE,19)
	h.label(804,150,"Next chord" if preview else "Windglass Hall",25,h.WHITE,true)
	var status := "%d / %d stops"%[assigned,B.capacity(s)] if not complete else "Fully voiced"
	if held in range(PIN,PIN+3) and stage==n:
		preview_pin(game,0.)
		if arrangement or B.can_move_pin(s,held-PIN,rack_at(game.north.pointer)):
			status = "Pin preview"
	var showing_pin := held in range(PIN,PIN+3) and stage==n and not arrangement.is_empty()
	h.label(1021,148,status,18,h.MINT,false,207)
	for j in 3:
		var p := target(game,j)
		var y := 181+50*j
		var left: float = B.SCORE[n+1][j] if preview else B.remaining(s,j)
		var flow := 0.
		for i in 18:
			if routes[i]!=j: continue
			flow += o.rates[i]
			var q := key(game,i)
			var ink: Color = COLORS[j].lightened(.36)
			var elbow := Vector2(q.x,510.+j*8)
			for pts in [[q,elbow],[elbow,p]]:
				h.draw_line(pts[0],pts[1],h.INK,7,true)
				h.draw_line(pts[0],pts[1],ink,3,true)
			var dot := fposmod(s.Honey.travel(s)*o.rates[i]/TAU,1.)
			if not preview: h.draw_circle(elbow.lerp(p,dot),4,ink)
		var lit := left>.0000001
		var upcoming := not preview and B.upcoming(s,j)
		var queued: bool = not preview and not lit and j in o.next
		var ink: Color = COLORS[j].lightened(.36) if lit else h.FAINT
		var name: String = B.RANK[j]
		if lit: name += "  "+note(n+int(preview),j)
		elif queued or upcoming:
			ink = h.MINT
			name += "  "+note(n+1,j)
		elif complete and ringing[j]>0.: name += "  "+note(played[j],j)
		h.label(807,y+11,name,17,ink,true)
		var readout := "Ready" if not preview and (B.need(s,j)>0 or complete) else "Rest"
		if lit:
			if showing_pin: flow = arrangement.flow[j]
			elif not preview: flow += B.extra(o,j)
			readout = "%.1f left   •   %.2f / turn"%[left,flow]
			if not flow and (is_finite(arrangement.seconds) if showing_pin else suggestion.get("automatic",false)):
				readout = "%.1f left   •   Auto return"%left
				ink = h.MINT
		if lit and not preview and B.tuned(s,j): readout += "   −30%" if B.seated(s,j) else "   −18%"
		elif queued:
			var first: int = o.next.find(j)
			readout = "Next   •   Tower %d   •   %.2f / turn"%[first+1,o.rates[first]] if o.next.count(j)==1 else "Next   •   %d towers"%o.next.count(j)
		elif upcoming:
			readout = "Chord %d   •   %d air needed"%[n+2,B.SCORE[n+1][j]]
			h.draw_circle(p,44,h.INK,false,7,true)
			h.draw_circle(p,44,h.MINT,false,3,true)
			h.panel(p.x-38,p.y-15,76,30,h.INK,h.MINT,10)
			h.label(p.x-38,p.y+5,"Next "+B.RANK[j],14,h.MINT,true,76)
		h.label(925,y+11,readout,17,ink,false,298)
		h.draw_rect(Rect2(807,y+21,414,5),h.EDGE)
		if not preview and B.need(s,j)>0:
			h.draw_rect(Rect2(807,y+21,414*(1.-left/B.need(s,j)),5),ink)
			if lit and (not B.tuned(s,j) or (o.get("harmony",0)&(1<<j) and not B.seated(s,j))): h.draw_rect(Rect2(1012,y+18,3,11),h.GOLD)
		if lit:
			var ready := not preview and B.audible(s,j)
			var seating := not preview and B.can_seat(s,j)
			if seating:
				if valve_rank<0 or held==SEAT+j: valve_rank = j
				ink = h.MINT
			if ready:
				can_tune = true
				ink = h.GOLD
				help = "Tap a gold wheel to tune its pipe   •   18% less load on that rank"
			h.draw_circle(p,47,h.INK,false,9,true)
			h.draw_circle(p,47,ink,false,4,true)
			h.panel(p.x-42,p.y-15,84,30,h.INK,ink,10)
			var caption: String = B.RANK[j]
			if ready or seating: caption = ("Seat " if seating else "Tune ")+note(n,j)
			h.label(p.x-42,p.y+6,caption,15 if ready or seating else 17,ink,true,84)
	if not preview and busy:
		for j in 3:
			for id in range(j*14,j*14+14):
				if not B.matches(s,j,chords[id]): continue
				var p := mouth(game,id)
				h.draw_circle(p,14,h.INK)
				h.draw_circle(p,11,h.GOLD)
				h.draw_circle(p,5,h.INK)
				if not matches.has(j) or p.distance_to(game.north.pointer)<15.: matches[j] = id
				if p.distance_to(game.north.pointer)<15.: reference = id
				if reference<0 or id==pressed_pipe: reference = id
				can_tune = true
		if matches.size()>1: hint = {}
		if reference>=0 and held in [-1,MOUTHS]:
			var rank := reference/14
			var relief: float = (o.flow[rank]+B.extra(o,rank))*B.pressure(s,rank)*.18
			var prior := Vector2.ZERO
			if held==MOUTHS:
				for j in phrase:
					if not matches.has(j): continue
					matches[j] = phrase[j]
					var point := mouth(game,phrase[j])
					if prior!=Vector2.ZERO:
						h.draw_line(prior,point,h.INK,6,true)
						h.draw_line(prior,point,h.MINT,3,true)
					prior = point
			for j in matches:
				var p := mouth(game,matches[j])
				h.draw_circle(p,15,h.INK)
				h.draw_circle(p,13,h.MINT if held==MOUTHS and phrase.has(j) else h.GOLD)
				h.label(p.x-15,p.y+4,note(n,j),11,h.INK,true,30)
			help = "Tap a gold pipe to tune %s %s   •   Save %.2f N·m at the pump"%[B.RANK[rank],note(n,rank),relief]
		for i in 2:
			if not available(s,i): continue
			var v := valve(game,i)
			var rank := B.outlet(o,i)
			var tint: Color = h.MINT if rank<0 else COLORS[rank].lightened(.4)
			if rank>=0:
				var end := target(game,rank)
				h.draw_line(v,end.move_toward(v,53),h.INK,8,true)
				h.draw_line(v,end.move_toward(v,53),tint,4,true)
			elif hint.get("crank",-1)==i:
				var end := target(game,hint.rank)
				game.north.arrow(h,v.move_toward(end,28),end.move_toward(v,55),h.MINT,false)
				h.ring(v,31,h.MINT)
			h.ring(v,25,tint)
			if held==35+i:
				var dest := destination(game,i,game.north.pointer)
				help = "Aim at a working neighbor   •   Tap the crank to disconnect"
				if B.accepts(s,i,dest):
					var f := B.preview(s,i,dest)
					title = "%s   •   %.1f / %.1f N·m   •   %.1f rpm"%[B.RANK[dest] if dest>=0 else "Disconnect",f.x,f.y,f.z]
					pump_times(s,i,dest,false)
					help = pump_line(h,false,dest<0)
				if game.north.pointer.distance_to(v)>22:
					var tip: Vector2 = target(game,dest).move_toward(v,52) if dest>=0 else game.north.pointer
					game.north.arrow(h,v,tip,tint)
	# Keep the numbers legible when a swap crosses the entire stop bank.
	var exchanging := held in range(18) and source_rank>=0 and not complete and stage==n
	var replacement := chord_at(game,game.north.pointer) if exchanging else -1
	if replacement==held: replacement = -1
	if replacement>=0:
		var start := key(game,held)
		var end := key(game,replacement)
		game.north.arrow(h,start.move_toward(end,28.),end.move_toward(start,30.),h.MINT,false)
	for i in 18:
		var p := key(game,i)
		var j: int = routes[i]
		var idle := unavailable(o,i)
		var ink: Color = COLORS[j].lightened(.4) if j>=0 else (h.FAINT if idle else h.WHITE)
		h.draw_circle(p,24,h.INK)
		if swap and i in [swap.old,swap.spare]:
			var mark: Color = h.GOLD if i==swap.old else h.MINT
			h.ring(p,30,mark)
			h.draw_circle(p,23,mark)
			ink = h.INK
		if suggestion.get("stop",-1)==i:
			h.ring(p,27,h.MINT)
			ink = h.MINT
		if j>=0 or i==held: h.draw_circle(p,26,COLORS[j].lightened(.4) if j>=0 else ink,false,3,true)
		var word := str(i+1) if complete else ("Rest" if idle else "%.2f"%o.rates[i])
		if not preview and o.next[i]>=0:
			ink = h.MINT
			h.ring(p,25,ink)
			word = B.RANK[o.next[i]]
		h.label(p.x-32,p.y+6,word,16,ink,true,64)
	if held in range(18) and not complete and stage==n:
		var dest := wheel_at(game,game.north.pointer)
		var end: Vector2 = game.north.pointer
		var tint: Color = h.MINT
		title = "Gale tower %d   •   %.2f air / turn"%[held+1,o.rates[held]]
		help = "Hold over a lit wheel to hear its note   •   Release away to cancel"
		if source_rank>=0 and dest<0:
			help = "Drag onto a spare stop to compare   •   Smaller numbers use less torque"
			var hit := replacement
			if hit>=0:
				if routes[held]!=source_rank or routes[hit]>=0 or unavailable(o,hit):
					tint = h.CORAL
					help = "Stop unavailable   •   Choose a spare"
				elif spare==hit:
					if after_drop==null:
						tint = h.CORAL
						help = "Cannot engage   •   Try a smaller stop or press 1 for reduction"
					else:
						title = "%s   •   Pumps %.2f → %.2f N·m"%[B.RANK[source_rank],o.load,after_drop.start_torque]
						if not is_finite(after_drop.seconds):
							help = "Still stalled   •   Press 1 and select 24 → 40"
							tint = h.CORAL
						else:
							var was: String = h.duration_text(before_drop.seconds) if is_finite(before_drop.seconds) else "stalled"
							var job := "Chord" if is_finite(after_drop.finish) else "Pumping"
							help = job+"   "+was+" → "+h.duration_text(after_drop.seconds)+"   •   Release to swap"
							if after_drop.seconds>before_drop.seconds: tint = h.GOLD
				h.ring(key(game,hit),28,tint)
		elif unavailable(o,held):
			help = "This tower is resting for one chord" if held in o.rest else ("Already working on this chord" if preview else "Queued for "+B.RANK[o.next[held]]+"   •   Tap to cancel")
			tint = h.CORAL
		elif not preview and B.upcoming(s,dest):
			title += "   →   "+B.RANK[dest]+" "+note(n+1,dest)
			var hit := target(game,dest)
			end = hit.move_toward(key(game,held),53.)
			if B.direct(s,held,dest):
				help = "Queue for chord %d   •   %.2f turns with this stop alone"%[n+2,B.SCORE[n+1][dest]/o.rates[held]]
			else:
				tint = h.CORAL
				help = "Choose an unused stop for the next chord"
			h.ring(hit,52,tint)
		elif dest>=0:
			title += "   →   "+B.RANK[dest]+" "+note(n+int(preview),dest)
			var hit := target(game,dest)
			end = hit.move_toward(key(game,held),53.)
			if routes[held]==dest:
				help = "Already connected   •   Tap the stop to release"
			elif full and routes[held]<0:
				tint = h.CORAL
				help = "All stops in use   •   Drag a connected stop to reroute it"
			elif (B.SCORE[n+1][dest]<=0 if preview else B.remaining(s,dest)<=.0000001):
				tint = h.CORAL
				help = "No air needed here   •   Aim at a lit wheel"
			elif not preview and s.Honey.pending(s):
				help = "The bee is using the drive"
				tint = h.CORAL
			elif preview:
				help = "Release to queue for chord %d"%(n+2)
			elif aim==dest and after_drop!=null and after_drop.valid:
				title += "   •   Pump load → %.2f N·m"%after_drop.start_torque
				if not is_finite(after_drop.seconds):
					tint = h.CORAL
					help = "Would stall   •   Move away to cancel"
				elif after_drop.missing>=0:
					help = "Pumps run "+h.duration_text(after_drop.seconds)+"   •   Still needs "+B.RANK[after_drop.missing]
				elif before_drop!=null and is_finite(before_drop.finish):
					var slower: bool = after_drop.finish>before_drop.finish+.1
					tint = h.GOLD if slower else h.MINT
					help = "Chord   "+h.duration_text(before_drop.finish)+" → "+h.duration_text(after_drop.finish)+("   •   Slower" if slower else "   •   Release to fit")
				else: help = "Chord in "+h.duration_text(after_drop.finish)+"   •   Release to fit"
			h.ring(hit,52,tint)
		var start := key(game,held)
		if replacement<0 and start.distance_to(end)>36:
			game.north.arrow(h,start.move_toward(end,28.),end,tint,false)
	var tip := draw_rack(h,s)
	if complete:
		h.panel(802,464,423,49,h.INK,h.GOLD,11)
		h.label(802,495,"Saltglass Delta   [D]",19,h.GOLD,true,423)
	elif n<B.SIZE-1 and (busy or preview or planned):
		h.panel(805,467,415,43,h.INK,h.MINT,11)
		var caption := "Prepare next chord   •   %d queued"%planned if not preview else "Return to current chord"
		h.label(805,495,caption,17,h.MINT,true,415)
	else: h.label(797,496,tip,16,h.FAINT,false,437)
	var v: Vector3 = s.Honey.forecast(s,s.Honey.gear(s))
	if showing_pin:
		v = arrangement.clutch
		var rest := "Final chord" if is_finite(arrangement.seconds) else "Drive stalled"
		if arrangement.rest: rest = "Towers with gold dots rest next chord"
		h.label(797,537,rest,17,h.WHITE,true,437)
	elif complete and not s.Delta.count(s) and not s.Delta.active(s):
		h.label(797,537,"Follow the organ shaft to the first pump",17,h.WHITE,true,437)
	else:
		h.label(797,537,"Pumps   %.2f N·m   •   %.1f rpm now"%[o.load,s.Honey.rpm(s)],17,h.WHITE,true,437)
	h.label(797,573,"Clutch   %.1f / %.1f N·m   •   %.1f rpm steady"%[v.x,v.y,v.z],16,h.MINT if v.z>0 else h.CORAL,false,437)
	for k in range(4,8):
		var r := button(k)
		var on: bool = s.Honey.shifting(s) if k==7 else k==s.Honey.gear(s)+4
		var ink: Color = h.GOLD if on else h.WHITE
		h.panel(r.position.x,r.position.y,r.size.x,r.size.y,h.INK,ink if on else h.EDGE,10)
		h.label(r.position.x,r.position.y+29,["24 → 40","32 → 32","40 → 24","Auto"][k-4],16,ink,false,r.size.x)
	if not preview:
		for j in 3:
			if ringing[j]<=0. or played[j]>=n: continue
			var id := chords.find(played[j],j*14)
			if id>=0 and id<j*14+14: h.ring(mouth(game,id),13,h.MINT)
		if last_pipe>=0 and (held==MOUTHS or (held<0 and ringing[last_pipe/14]>0. and played[last_pipe/14]==chords[last_pipe])):
			var rank := last_pipe/14
			title = "%s   •   %s"%[B.RANK[rank],note(chords[last_pipe],rank)]
			if matched==n and voiced>1: title = "%d ranks tuned   •   Pump load down %.2f N·m"%[voiced,saved_load]
			elif matched==n: title += " tuned   •   18% less load"
			elif complete: title += "   •   Chord %d"%(chords[last_pipe]+1)
	if not preview and held<0 and not complete and not s.Honey.pending(s):
		var missing := B.waiting(s)
		if suggestion:
			if suggestion.get("automatic",false) and can_tune and not hint:
				help = "Returns cover the other pipes   •   Tap gold to tune"
			else: help = suggestion.action+"   •   "+suggestion.effect
		elif missing>=0 and not full:
			help = "Drag a stop → %s   •   Hold to listen   •   Number = air per turn"%B.RANK[missing]
		elif missing>=0:
			help = "Move a stop to %s when a wheel finishes"%B.RANK[missing]
		elif hint:
			help = hint.action+"   •   "+hint.effect
		elif n==1 and B.upcoming(s,2) and not can_tune:
			help = "Drag an unused stop to Next Flute   •   Hold to hear the note"
		elif busy and not can_tune:
			help = "Tap a wheel when it turns gold   •   18% less pump load"
			var tuned := true
			for j in 3:
				if o.flow[j]>0. and not B.tuned(s,j): tuned = false
			if tuned:
				help = "Prepare next chord   •   Queue unused stops while the pumps run" if n<B.SIZE-1 else "Final chord tuned   •   Finish pumping to open Saltglass Delta"
				for j in 3:
					if B.upcoming(s,j):
						help = "Drag an unused stop to Next "+B.RANK[j]+"   •   Queue chord %d"%(n+2)
						break
				if planned and n<2: help = B.RANK[n+1]+" queued   •   Tap its reserved stop to cancel"
	if not preview and held<0 and not hint and not can_tune and B.waiting(s)<0 and (int(o.get("harmony",0)) & ~int(o.get("seated",0))):
		help = "At half air   •   Drag a teal wheel to its matching pipe"
	if not preview and held<0 and matches and B.waiting(s)<0:
		var pick := B.best_chord(s)
		if matches.size()>1: help = "Sweep across gold pipes   •   Tune several ranks in one stroke"
		if pick>=0 and (matches.size()==1 or B.references(s,pick).size()>1):
			help = "Tap gold or press V and play chord %d to tune matching notes"%(pick+1)
	if valve_rank>=0 and (held<0 or held==SEAT+valve_rank):
		var j := valve_rank
		var src := target(game,j)
		var nearest := Vector2.ZERO
		var dragging := held==SEAT+j
		var aim_at: Vector2 = game.north.pointer if dragging else src
		for id in range(j*14,j*14+14):
			var ref: int = chords[id]
			if ref>=n or NOTES[ref][j]!=NOTES[n][j]: continue
			var p := mouth(game,id)
			h.draw_circle(p,15,h.INK)
			h.draw_circle(p,13,h.MINT)
			h.label(p.x-15,p.y+4,note(n,j),11,h.INK,true,30)
			if nearest==Vector2.ZERO or p.distance_to(aim_at)<nearest.distance_to(aim_at): nearest = p
		var end := nearest if not dragging or nearest.distance_to(aim_at)<15 else aim_at
		if src.distance_to(end)>64:
			game.north.arrow(h,src.move_toward(end,49),end.move_toward(src,16),h.MINT,false)
		help = "Drag %s wheel to teal %s   •   Load relief 18%% → 30%%"%[B.RANK[j],note(n,j)]
		if dragging:
			help = "Release to seat valve   •   30% less load on this rank" if nearest.distance_to(aim_at)<15 else "End on a teal pipe   •   Release elsewhere to cancel"
	if held==MOUTHS and phrase and stage==n:
		var refs := phrase_refs(s)
		var saved := 0.
		var notes := PackedStringArray()
		for j in refs:
			saved += (o.flow[j]+B.extra(o,j))*B.pressure(s,j)*.18
			notes.append(note(n,j))
		title = "   +   ".join(notes)+"   •   Save %.2f N·m"%saved
		var hit := pipe_at(game,game.north.pointer)
		if hit>=0 and B.matches(s,hit/14,chords[hit]):
			help = "Release to tune   •   Sweep to another gold pipe" if refs.size()<matches.size() else "Release to tune all selected ranks"
		else: help = "End on gold to tune   •   Release here to cancel"
	if busy and not preview and held<0 and v.z>0 and v.x>.8*v.y and not can_tune and not hint and not suggestion:
		help = "High load   •   Drag a working stop onto a smaller spare to free torque"
	if swap and held<0:
		var gain := "~%.0fs faster"%swap.saved if is_finite(swap.saved) else "Resume pumping"
		title = "%s   •   Pump load %+.2f N·m   •   %s"%[B.RANK[swap.rank],swap.change,gain]
		help = "Drag gold %.2f to teal %.2f   •   Keep the air already pumped"%[o.rates[swap.old],o.rates[swap.spare]]
		if v.z<=0: help = "Stalled   •   Drag gold %.2f to teal %.2f to ease the load"%[o.rates[swap.old],o.rates[swap.spare]]
	if held in range(32,35) and stage==n and B.audible(s,held-32): return tune_preview(h,held-32)
	if held in range(PIN,PIN+3): return pin_advice(s,game.north.pointer)
	if not swap and busy and v.z<=0 and held not in [35,36,MOUTHS] and held not in range(18): help = "Stalled   •   Release a stop or select 24 → 40 and press 1"
	return [title,help]
