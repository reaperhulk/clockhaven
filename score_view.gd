extends RefCounted
const S = preload("res://score.gd")
const U := Vector3.UP
const Z := Vector3.BACK
const DARK := Color("112b42")
const GOLD := Color("ffc76c")
const TONES := [Color("69efdc"),Color("ff9d80"),Color("c9a6ff")]
const ECHO_HEIGHT := 4.93
const READER_RADIUS := .15
const READER_AXIS := 1.60
const TIP := READER_AXIS-READER_RADIUS
const ENTRY := Rect2(465,632,350,48)
const HINT := Rect2(1030,140,145,44)
const ONCE := Rect2(667,564,236,63)
const TWICE := Rect2(929,564,246,63)
const CONDUCT := Rect2(91,534,447,70)
const OVER := Rect2(175,624,232,51)
const STEP := 58.
var root
var drums := {}
var castings := {}
var batches := []

func shared(map,body,key: String):
	map.Batch.bake_upright(body,map.city.metal)
	var part = body.get_child(0)
	if not castings.has(key): castings[key] = part.mesh
	else: part.mesh = castings[key]

func ungroup():
	for batch in batches:
		batch.enable(false)
		batch.free()
	batches.clear()

var built := -1
var current := -1
var origin := Vector2.ZERO
var hint := ""
var tip_row := -1
var tip_shift := 0
var last := -1
var heard := -1
var echo_score := -1
var voices := []
var pressed_row := -1
var accent_note := -1

func tower(v,map,n: int):
	var c = map.city
	var group = c.group(root,v.canopy.center(v,n))
	var frame = c.group(group,Vector3.ZERO)
	c.drum(frame,U*.99,.44,.52,GOLD,1.19,16)
	c.drum(frame,U*1.41,1.28,.39,DARK,1.58,16)
	c.drum(frame,U*1.66,1.76,.12,GOLD,-1,24)
	c.drum(frame,U*1.85,1.49,.28,Color("158982"),1.32,24)
	c.drum(frame,U*3.61,.23,3.36,GOLD)
	for j in 8:
		var p := Z.rotated(U,j*TAU/8.)
		c.drum(frame,p*1.28+U*1.99,.09,.14,GOLD,-1,6)
		if j in [2,4,6]:
			c.drum(frame,p*1.63+U*3.5,.092,3.68,GOLD,-1,8)
			for k in 3: c.drum(frame,p*1.63+U*(2.62+k),.105,.17,TONES[k],-1,8)
	c.drum(frame,U*5.38,1.76,.21,GOLD,-1,24)
	c.drum(frame,U*5.61,1.64,.28,DARK,1.34,16)
	c.drum(frame,U*5.84,1.36,.18,GOLD,-1,16)
	var rotor = c.group(group,Vector3.ZERO)
	var shell = c.group(rotor,Vector3.ZERO)
	for k in 3:
		var p := U*(2.62+k)
		c.drum(shell,p,1.21,.88,[Color("116574"),Color("9c4140"),Color("603a80")][k],-1,32)
		for side in [-1,1]: c.drum(shell,p+U*side*.44,1.24,.095,GOLD,-1,32)
		for j in 8:
			var d := Z.rotated(U,j*TAU/8.)
			c.drum(shell,p+d*1.197,.039,.62,GOLD,-1,6)
	# A fixed read head lines up with the front of each rotating band.
	c.drum(frame,Z*READER_AXIS+U*3.5,.07,3.68,GOLD,-1,8)
	for j in 3:
		c.drum(frame,Z*READER_AXIS+U*(2.62+j),READER_RADIUS,.26,TONES[j],-1,8)
	c.drum(frame,Z*READER_AXIS+U*ECHO_HEIGHT,READER_RADIUS,.16,GOLD,-1,8)
	shared(map,frame,"base")
	shared(map,shell,"shell")
	drums[n] = {"body":group,"rotor":rotor,"pins":null,"tiers":0,"key":[]}

# Only the pole reaches the reader. Flat-ended studs sweep a larger
# radius at their corners and cut into the reader either side of a beat.
func stud(c,parent,dir: Vector3,y: float,radius: float,color: Color):
	const BASE := 1.19
	var cap := SphereMesh.new()
	cap.is_hemisphere = true
	cap.radius = radius
	cap.height = TIP-BASE
	cap.radial_segments = 8
	cap.rings = 3
	var peg = c.part(parent,cap,dir*BASE+U*y,color)
	peg.quaternion = Quaternion(U,dir)

func install(v,map,s,i: int,job: Array):
	var n := S.site(s,i)
	if not drums.has(n): tower(v,map,n)
	var c = map.city
	var drum: Dictionary = drums[n]
	while drum.tiers<=i/28:
		var tier: int = drum.tiers
		var top = c.group(drum.body,U*(5.93+tier*.6))
		var radius := 1.3-.27*tier
		c.drum(top,U*.25,radius,.5,[Color("108684"),Color("c25246"),Color("80559e"),GOLD][tier],radius-.3,12)
		c.drum(top,U*.55,radius-.23,.1,GOLD,-1,12)
		if tier==3:
			c.drum(top,U*.98,.21,.78,GOLD,.02,8)
		shared(map,top,"roof%d"%tier)
		drum.tiers += 1
	var echo: int = job[4] if job.size()==5 and (i<S.count(s) or S.revolutions(s)>=1.) else -1
	var key := [i,echo]+job.slice(0,3)
	if drum.key==key: return
	drum.key = key
	if drum.pins: drum.pins.queue_free()
	drum.pins = c.group(drum.rotor,Vector3.ZERO)
	var p := S.sheet(s,i)
	for k in p.bands.size():
		for pin in p.bands[k]:
			var dir := Z.rotated(U,-TAU*(pin+job[k]+.5)/8.)
			stud(c,drum.pins,dir,2.62+k,.15,TONES[k])
	if echo>=0:
		var dir := Z.rotated(U,-TAU*(echo+.5)/8.)
		stud(c,drum.pins,dir,ECHO_HEIGHT,.086,GOLD)
	map.Batch.bake_upright(drum.pins,c.metal)

# The final roof has a .26 radius cap at 8.33 and a .21 radius spire.
# The crown rises from its lip, with open space around the spire.
func crown(map,drum):
	var c = map.city
	var top = c.group(drum.body,U*8.33)
	drum.crown = top
	if castings.has("crown"):
		var body := MeshInstance3D.new()
		body.mesh = castings.crown
		body.material_override = map.Batch.painted
		top.add_child(body)
		return
	for j in 8:
		var ray := Z.rotated(U,TAU*j/8.)
		var stem = c.group(top,ray*.235)
		stem.quaternion = Quaternion(U,(ray*.42+U*.34).normalized())
		c.drum(stem,U*.27,.025,.54,GOLD,.084,6)
		var p := ray*.655
		c.drum(top,p+U*.53,.094,.39,GOLD,.045,8)
		c.drum(top,p+U*.79,.09,.14,TONES[j%3],.012,8)
		var edge = c.box(top,ray.rotated(U,PI/8.)*.605+U*.39,Vector3(.501,.17,.07),GOLD)
		edge.rotation.y = TAU*(j+.5)/8.
	shared(map,top,"crown")

func sync(v,map,s):
	var done := S.count(s)
	var wide: bool = v.inside and v.close in [-7,-10,-11] and done==S.SIZE
	if batches and not wide: ungroup()
	if root and (not S.open(s) or done<built):
		root.queue_free()
		root = null
		drums.clear()
		built = -1
	if not s.Duet.open(s) and v.duet.links: v.duet.sync(v,map,s)
	if not S.open(s) or (not root and not done and not S.active(s) and v.close not in [-9,-10]): return
	if not root: root = map.city.group(v.root,Vector3.ZERO)
	root.visible = not v.inside or v.close<=-9 or v.close==-7
	if built<done:
		for i in range(maxi(built,0),done):
			install(v,map,s,i,s.fleet.score.log[i])
			drums[S.site(s,i)].rotor.rotation.y = 0.
		built = done
	if done==S.SIZE:
		v.duet.sync(v,map,s)
		if s.Duet.Charter.crowned(s) and not drums[0].has("crown"):
			if batches: ungroup()
			for drum in drums.values(): crown(map,drum)
	if wide:
		if not batches: batches = map.Instances.districts(map,[root],true)
		for batch in batches: batch.sync_group(true)
	if done==S.SIZE: return
	var running := S.active(s)
	install(v,map,s,done,s.fleet.score.live if running else S.draft(s))
	drums[S.site(s,done)].rotor.rotation.y = TAU*S.revolutions(s)

func view(g,wide := false):
	g.north.sunline.wire.post.opened = false
	g.north.sunline.wire.post.riding = false
	g.north.sunline.wire.selected = -1
	g.north.sunline.wire.detail = []
	if not S.open(g.state): return
	current = S.count(g.state)
	last = current
	tip_row = -1
	heard = floori(S.revolutions(g.state)*8.-.5)
	hint = ""
	g.north.view_rail(g,-10 if wide else -9)
	g.survey.arrive(g)

func tick(v,g):
	if not v.inside or v.close not in [-9,-10]: return
	var s = g.state
	var i := S.count(s)
	if current!=i and v.close==-9 and i<S.SIZE and v.held<0:
		current = i
		g.north.view_rail(g,-9)
		g.survey.arrive(g)
	if last!=i:
		last = i
		heard = -1
		accent_note = -1
	if not S.active(s): return
	var beat := floori(S.revolutions(s)*8.-.5)
	if beat<=heard: return
	var previous := heard
	heard = beat
	accent_note = -1
	var job: Array = s.fleet.score.live
	voices.clear()
	if job.size()==5 and beat==8+job[4]: voices.append(5-(i/28)%2)
	var sheet := S.sheet(s,i)
	for k in sheet.bands.size():
		if posmod(beat-s.fleet.score.live[k],8) in sheet.bands[k]:
			voices.append(k*2+(i/28)%2)
	# Keep the pin voices independent of latches, ratchets and the
	# octave below. A sample can ring through the next contact.
	for note in voices: g.play_chime(note,g.STARTER_NOTES[note],-5.)
	if s.fleet.score.has("reed"):
		var reed: Array = s.fleet.score.reed
		if previous<reed[1] and beat>=reed[1]:
			accent_note = reed[0]*2+(i/28)%2
			g.play_chime(6+reed[0],g.STARTER_NOTES[accent_note],-5.,true)

static func slot(k: int,j: int) -> Vector2:
	return Vector2(717+j*STEP,319+72*k)

static func beat_point(j: int) -> Vector2:
	return Vector2(147+48*j,151)

func reader(g,k: int) -> Vector2:
	var s = g.state
	var drum: Dictionary = drums[S.site(s,S.count(s))]
	return g.screen_point(drum.body.to_global(Z*READER_AXIS+U*(2.62+k)))

const READER_AREA := Rect2(25,311,551,196)

func row_at(g,p: Vector2) -> int:
	var s = g.state
	if not S.quick(s) or S.struck(s): return -1
	for k in S.sheet(s,S.count(s)).bands.size():
		var point := reader(g,k)
		if READER_AREA.has_point(point) and point.distance_to(p)<24. and S.next_pin(s,k)>=0: return k
	return -1

func press(v,g,p: Vector2):
	pressed_row = row_at(g,p) if v.close==-9 else -1
	if v.close==-10 or OVER.has_point(p): v.held = 54
	elif pressed_row>=0:
		echo_score = S.count(g.state)
		v.held = 49
	elif CONDUCT.has_point(p) and (S.can_arrange(g.state) or S.booked(g.state)):
		echo_score = S.count(g.state)
		v.held = 59
	elif S.can_echo(g.state) and Rect2(123,130,384,43).has_point(p):
		echo_score = S.count(g.state)
		v.held = 58
	elif S.editable(g.state):
		origin = p
		if HINT.has_point(p): v.held = 53
		elif ONCE.has_point(p): v.held = 55
		elif TWICE.has_point(p): v.held = 56
		else:
			for k in S.sheet(g.state,S.index(g.state)).bands.size():
				if Rect2(slot(k,0)-Vector2(30,32),Vector2(466,64)).has_point(p): v.held = 50+k
	return true

func release(v,g,k: int,p: Vector2):
	var s = g.state
	if k==57: view(g)
	elif k==54: view(g,v.close==-9)
	elif k==49:
		if echo_score==S.count(s) and pressed_row==row_at(g,p) and S.accent(s,echo_score,pressed_row):
			g.play_sound(g.LATCH,-14.,p.x)
			g.save()
	elif k==59:
		if not CONDUCT.has_point(p) or echo_score!=S.count(s): return
		if S.dismiss(s) or S.arrange(s):
			tip_row = -1
			hint = ""
			g.play_sound(g.LATCH,-10.)
			g.save()
		else: hint = "Need 3.5B brass for four scores" if s.brass<S.PRICE*S.SET_SIZE else "Match the first score to lead the quartet"
	elif k==58:
		if echo_score!=S.count(s): return
		for j in 8:
			if beat_point(j).distance_to(p)<24. and S.echo(s,j):
				g.play_sound(g.SEAT,-11.)
				g.save()
				break
	elif S.editable(s):
		hint = ""
		tip_row = -1
		if k==53:
			var draft := S.draft(s)
			var solution := S.solve(S.sheet(s,S.index(s)),draft)
			for j in 3:
				var d := posmod(solution[j]-draft[j]+4,8)-4
				if d:
					tip_row = j
					tip_shift = d
					hint = "Slide row %d   •   %d places %s"%[j+1,absi(d),"right" if d>0 else "left"]
					break
		elif k>=55:
			if not (ONCE if k==55 else TWICE).has_point(p): return
			if S.send(s,k-54):
				g.play_sound(g.LATCH,-10.)
				g.save()
			else: hint = "Need 875M brass" if s.brass<S.PRICE else "Match all eight beat counts first"
		elif k in [50,51,52]:
			var delta := roundi((p.x-origin.x)/STEP)
			if delta==0:
				var note := (k-50)*2+(S.index(s)/28)%2
				g.play_chime(note,g.STARTER_NOTES[note],-7.)
			elif S.shift(s,k-50,delta):
				g.play_sound(g.SEAT,-13.)
				g.save()

func readers(h):
	var g = h.game
	var s = g.state
	var i := S.count(s)
	var job: Dictionary = s.fleet.score
	var reed: Array = job.get("reed",[])
	var struck := S.struck(s)
	var any := false
	for k in S.sheet(s,i).bands.size():
		var p := reader(g,k)
		if not READER_AREA.has_point(p): continue
		var selected: bool = reed and reed[0]==k
		if not selected and (struck or S.next_pin(s,k)<0): continue
		any = true
		var tint: Color = GOLD if selected else TONES[k]
		h.draw_arc(p,19,0.,TAU,40,DARK,7.,true)
		h.draw_arc(p,19,0.,TAU,40,tint,3.,true)
		if selected:
			var left: float = reed[1]+.5-S.revolutions(s)*8.
			if left>0.: h.draw_arc(p,23,-PI/2,-PI/2+TAU*minf(1.,left/8.),48,GOLD,3.,true)
			else: h.draw_circle(p,7,GOLD)
	if not any: return
	var text := "Tap a ring on the drum   +6"
	if struck: text = "Bass struck   •   +6 at finish"
	elif reed: text = "Bass on %d   •   Tap to undo"%(1+reed[1]%8)
	h.panel(70,240,252,46,h.INK,GOLD if reed else h.MINT,12)
	h.label(70,269,text,16,GOLD if reed else h.MINT,true,252)

func duration(seconds: float) -> String:
	return "Stall" if is_inf(seconds) else "≈%d s"%ceili(seconds)

func overlay(v,h) -> Array:
	var g = h.game
	var s = g.state
	var done := S.count(s)
	var title := "Rain Choir   •   %d / 112   •   +%d trade"%[done,S.reward(s)]
	if v.close==-10: return [title,"V or tap to return to the cylinder"]
	h.panel(175,624,232,51,h.INK,GOLD,12)
	h.label(175,656,"Skywire   [V]" if done==S.SIZE else "Survey   [V]",18,GOLD,true,232)
	if done==S.SIZE: return [title,"Light Skywire [V]   •   Optional Duets [.]"]
	var booked := S.booked(s)
	var learned := S.training(s)
	var card := CONDUCT
	var available := S.can_arrange(s)
	var edge: Color = GOLD if booked or available else h.EDGE
	h.panel(card.position.x,card.position.y,card.size.x,card.size.y,h.PANEL if (booked or available) and card.has_point(h.mouse) else h.INK,edge,13)
	var heading := "Conduct a quartet   •   %d / 3 harmonies"%learned
	var detail := "Tap a gold beat during play to teach the choir"
	if booked:
		heading = "Cancel %d queued   •   Refund %s brass"%[booked,h.amount(booked*S.PRICE)]
		detail = "The current cylinder keeps playing"
	elif available:
		heading = "Arrange 4 scores   •   3.5B brass   •   +36 trade"
		detail = "Auto-fit three   •   2× gearing   •   Tap readers for bass"
	elif learned==S.TRAINING:
		heading = "Quartet trained"
		detail = "Finish this terrace for a fresh set" if S.index(s)%28>24 else "Available when the queue clears"
		if S.index(s)>=S.SIZE-3: detail = "Finish the last scores to light Skywire"
	h.label(card.position.x,563,heading,17,GOLD if booked or available else h.MINT,true,card.size.x)
	h.label(card.position.x,588,detail,15,h.WHITE,false,card.size.x)
	var msg := "Finish the performance to seat the cylinder"
	if S.active(s):
		if S.quick(s): readers(h)
		var rev := S.revolutions(s)
		var job: Array = s.fleet.score.live
		var offer := S.can_echo(s)
		h.panel(67,103,495,119 if offer else 104 if job.size()==5 else 70,h.INK,GOLD,12)
		var turn := S.seconds_per_turn(s,done)
		var playing := "Score %d   •   2×"%[done+1] if S.quick(s) else "Playing %d"%(done+1)
		var left := "Stall" if is_inf(turn) else duration((job[3]-rev)*turn)+" left"
		h.label(67,129,"%s   •   %.1f rpm   •   %.1f N·m   •   %s"%[playing,s.Honey.rpm(s)*s.Rime.ratio(s)/S.turns(s,done),S.load_at(s),left],17,h.WHITE,true,495)
		var goals: Array = S.sheet(s,done).goal
		for j in 8:
			var tint: Color = GOLD if job.size()==5 and job[4]==j else TONES[0] if j==floori(rev*8)%8 else h.EDGE
			h.draw_circle(beat_point(j),8,tint)
			if offer and goals[j]==goals.min(): h.draw_arc(beat_point(j),16,0.,TAU,32,GOLD,2.,true)
		if offer or job.size()==5:
			var payout := 28+S.ACCENT if S.struck(s) else 28
			var echo := "Echo on beat %d   •   %d trade total"%[job[4]+1,payout] if not offer else "Tap a gold ring for +4 trade"
			if job[3]==1:
				echo = "Tap gold for encore   •   +19 trade   •   "+("Stall" if is_inf(turn) else "+%d s"%ceili(turn))
			h.label(67,193,echo,16,GOLD,true,495)
			if offer:
				h.draw_rect(Rect2(123,205,384,5),h.EDGE)
				h.draw_rect(Rect2(123,205,384*(1.-rev),5),GOLD)
		if s.fleet.score.queue: msg = "Score %d queued   •   Automatic changeover"%(done+2)
		if booked: msg = "Next %d scores reserved   •   Tap gold to add a harmony"%booked if offer else "%d queued   •   Changeover follows the cylinder"%booked
		if not S.editable(s):
			h.panel(684,166,473,96,h.INK,h.EDGE,12)
			h.label(684,202,"Performance %d of %d"%[1+int(rev),job[3]],21,GOLD,true,473)
			h.draw_rect(Rect2(710,225,420*rev/job[3],7),TONES[0])
			return [title,msg]
	var i := S.index(s)
	var sheet := S.sheet(s,i)
	var offsets := S.draft(s).duplicate()
	if v.held in [50,51,52]:
		var k: int = v.held-50
		offsets[k] = posmod(offsets[k]+roundi((g.north.pointer.x-origin.x)/STEP),8)
	var beats := S.notes(sheet,offsets)
	var ready: bool = beats==sheet.goal
	h.panel(612,115,600,552,h.INK,h.EDGE,18)
	h.label(646,170,"Score %d   •   Terrace %d"%[i+1,i/28+1],22,GOLD,true,342)
	h.panel(1030,140,145,44,DARK,GOLD,10)
	h.label(1030,168,"Hint",17,GOLD,true,145)
	h.label(619,225,"Need",16,h.WHITE,true,65)
	h.label(619,264,"Have",16,h.WHITE,true,65)
	for j in 8:
		var x := slot(0,j).x
		if beats[j]!=sheet.goal[j]:
			h.panel(x-23,201,46,71,DARK,GOLD if beats[j]<sheet.goal[j] else TONES[1],10)
		h.label(x-24,225,str(sheet.goal[j]),22,GOLD,true,48)
		h.label(x-24,264,str(beats[j]),20,h.MINT if beats[j]==sheet.goal[j] else TONES[1],true,48)
	for k in sheet.bands.size():
		var y := slot(k,0).y
		h.label(619,y+6,str(k+1),18,TONES[k],true,65)
		h.panel(687,y-30,468,60,DARK,TONES[k],13)
		for j in 8:
			h.draw_circle(slot(k,j),15 if posmod(j-offsets[k],8) in sheet.bands[k] else 5,TONES[k] if posmod(j-offsets[k],8) in sheet.bands[k] else h.EDGE)
	# Pick a pin that can move the hinted distance within the band.
	# If all such pins wrap, the empty slots can also be dragged.
	if not ready and (i==0 or tip_row>=0) and v.held not in [50,51,52]:
		var row := 0 if i==0 else tip_row
		var shift := tip_shift
		if i==0: shift = sheet.goal.find(1)-beats.find(1)
		var start := 0 if shift>0 else 7
		for pin in sheet.bands[row]:
			var col := posmod(pin+offsets[row],8)
			if col+shift in range(8):
				start = col
				break
		var dest := slot(row,start+shift)
		h.ring(dest,20,GOLD)
		g.north.arrow(h,slot(row,start)+Vector2(signi(shift)*16,0),dest-Vector2(signi(shift)*13,0),GOLD,false)
	if sheet.bands.size()==1:
		h.label(644,399,"Counts matched   •   Tap the band to hear it" if ready else "Slide the pin to the gold column   •   Tap the band to hear it",16,h.MINT,false,548)
		h.label(644,434,"Match all eight counts, then choose one turn or two.",16,h.WHITE,false,548)
	var seconds := S.seconds_per_turn(s,i)
	var action := "Queue" if S.active(s) else "Start"
	h.label(632,534,hint if hint else "%s   •   875M brass   •   %.1f N·m   •   %.1f pump turns per play"%[action,S.demand(s,i),S.turns(s,i)],17,h.WHITE,false,560)
	for j in 2:
		var r := ONCE if j==0 else TWICE
		h.panel(r.position.x,r.position.y,r.size.x,r.size.y,DARK,GOLD if ready else h.EDGE,12)
		var color: Color = GOLD if ready else h.FAINT
		h.label(r.position.x,590,["Play   •   +9 trade","Encore   •   +24 trade"][j],18,color,true,r.size.x)
		h.label(r.position.x,613,["1 turn","2 turns"][j]+"   •   "+duration(seconds*(j+1)),16,h.WHITE,false,r.size.x)
	msg = "Slide each row left or right so the pin count matches Need on every beat"
	if ready:
		var unit: float = s.North.trade_gain(s,1)
		msg = "Brass per shaft turn   •   Play +%s   •   Encore +%s   •   Harmony +%s"%[h.amount(9*unit),h.amount(24*unit),h.amount(28*unit)] if unit>0 else "Reconnect Northreach to earn brass from trade"
	return [title,msg]
