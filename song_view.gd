extends RefCounted
const S = preload("res://songlines.gd")
const NOTES = preload("res://skybells_view.gd").NOTES
const ENTRY := Rect2(472,582,336,66)
const BACK := Rect2(64,126,174,47)
const CANCEL := Rect2(1040,126,178,47)
const PITCH := ["E","D","B","A"]
const INK := Color("11273d")
const REGISTER := CANCEL
var revise := -1
var targets := PackedInt32Array()
var bass := false
var inside := false
var held := -1
var seen := -1
var heard := 0
var editing := -1
var draft := []
var note := ""
var dragging := false
var preview_at := 0

func index(s) -> int:
	return revise/3 if revise>=0 else mini(S.B.LINKS-1,S.count(s)/3)

func street(i: int) -> Rect2:
	return Rect2(66+385*(i/11),209+42*(i%11),378,39)

func cache_targets(s):
	if targets.is_empty():
		for i in S.B.LINKS: targets.append(S.ceiling(s,3*i+2))

func select_street(g,n: int):
	revise = n
	editing = n
	var best: Dictionary = g.state.fleet.songlines.parts[n]
	cache_targets(g.state)
	draft = best.notes.duplicate()
	bass = best.get("bass",false)
	note = ""
	held = -1
	travel(g)

func archive(h,title: String) -> Array:
	var g = h.game
	var data: Dictionary = g.state.fleet.songlines
	cache_targets(g.state)
	h.panel(1040,126,178,47,h.INK,h.MINT,12)
	h.label(1040,157,"Street map   [V]",16,h.MINT,true,178)
	h.label(250,174,"Choose a chorus   •   Best / possible score   •   Bells struck",17,h.WHITE,false,780)
	var full := 0
	for i in S.B.LINKS:
		var box := street(i)
		var job: Dictionary = data.parts[3*i+2]
		var hits := S.M.bits(job.accents)
		if job.bonus==targets[i]: full += 1
		var pair := S.B.ends(i)
		var ink = h.MINT if job.bonus==targets[i] else h.GOLD
		h.panel(box.position.x,box.position.y,box.size.x,box.size.y,h.INK,h.WHITE if box.has_point(h.mouse) else h.EDGE,9)
		h.label(box.position.x+9,box.position.y+25,"%s → %s"%[g.survey.PLACE[pair.x],g.survey.PLACE[pair.y]],14,h.WHITE,false,244)
		h.label(box.position.x+258,box.position.y+25,"%d/%d    %d/3"%[job.bonus,targets[i],hits],14,ink,false,113)
	return [title,"%d / 33 perfect choruses   •   Only improvements pay trade"%full]

func entry(g,street_id := -1):
	if not S.open(g.state): return
	inside = true
	targets.clear()
	seen = S.current(g.state)
	revise = seen if S.count(g.state)==S.SIZE and S.active(g.state) else -1
	heard = S.strikes(g.state)
	held = -1
	editing = -1
	prepare(g.state)
	if street_id>=0 and not S.active(g.state): select_street(g,street_id*3+2)
	else: travel(g)

func travel(g):
	g.north.view_rail(g,-13)
	g.survey.arrive(g)

func prepare(s):
	var next := S.editing(s)
	if next==editing: return
	editing = next
	bass = false
	draft.clear()
	held = -1
	note = ""

func available(s) -> bool:
	return editing<S.SIZE and (not S.active(s) or S.can_queue(s))

func tick(g):
	var s = g.state
	var n := S.current(s)
	if revise>=0 and seen==revise and not S.active(s):
		seen = S.SIZE
		heard = S.strikes(s)
		select_street(g,revise)
		g.play_sound(g.FINISH if s.fleet.songlines.last_take.gain else g.SEAT,-10.)
		return
	var beats := S.strikes(s)
	if beats>heard:
		var voice := (beats-1)/7
		var k := S.column(voice,(beats-1)%7)
		var played := 0
		# Coalesce unisons and late frames so pausing never produces a burst.
		for layer in range(voice,voice-voice%3-1,-1):
			var row: int = S.part(s,layer)[k]
			var deep := S.low(s,layer)
			var key := 1<<(row+4*int(deep))
			if played&key: continue
			g.play_chime(layer%3,NOTES[4-row],-5. if layer==voice else -10.,deep)
			played |= key
	heard = beats
	if n==seen: return
	seen = n
	prepare(s)
	if n%3==0:
		g.play_sound(g.SEAT,-13.)
		if n<S.SIZE: g.north.sunline.line.bridge.handoff(g,n/3-1,n/3)

func point(d,line,v,g,k: int,row: int) -> Vector2:
	var pair := S.B.ends(index(g.state))
	var local: Vector3 = d.origin(line,v,pair.x)+Vector3(S.note_x(k),d.loom.row_y(row),.11)
	return g.screen_point(v.root.to_global(local))

func hub(d,line,v,g) -> Vector2:
	var pair := S.B.ends(index(g.state))
	var side := 0 if S.reverse(editing) else 1
	var y: float = 14.+.67*(line.street(pair.x)%2)
	return g.screen_point(v.root.to_global(d.origin(line,v,pair[side])+Vector3.UP*y))

func notes() -> Array:
	var a := draft.duplicate()
	if S.reverse(editing): a.reverse()
	return a

func sweep(d,line,v,g,p: Vector2):
	if held!=1 or not available(g.state): return
	var nearest := 30.
	var beat := -1
	var row := -1
	for j in 7:
		var k := S.column(editing,j)
		for r in 4:
			var dist := p.distance_to(point(d,line,v,g,k,r))
			if dist<nearest:
				nearest = dist
				beat = j
				row = r
	if beat<0: return
	if beat>draft.size():
		# A fast stroke may skip pointer samples. Fill only the gaps
		# within this drag, never between independent taps.
		var steps := beat-draft.size()+1
		if not dragging or draft.is_empty() or absi(row-draft.back())>steps:
			note = "Trace from the ring through each column"
			return
		var from: int = draft.back()
		for j in range(1,steps):
			draft.append(roundi(lerpf(from,row,float(j)/steps)))
	if beat>0 and absi(row-draft[beat-1])>1:
		note = "Stay level or move one row"
		return
	if beat<draft.size() and draft[beat]==row:
		dragging = true
		return
	draft.resize(beat)
	draft.append(row)
	dragging = true
	if not S.active(g.state) and Time.get_ticks_msec()>=preview_at:
		g.play_chime(editing%3,NOTES[4-row],-15.,bass)
		preview_at = Time.get_ticks_msec()+130
	note = ""

func bell(d,line,v,g,k: int) -> Vector2:
	var pair := S.B.ends(index(g.state))
	var local: Vector3 = d.origin(line,v,pair.x)+Vector3(S.note_x(k),S.Loom.TOP-4.*S.Loom.BAND-.22,0.)
	return g.screen_point(v.root.to_global(local))

func press(d,line,v,g,p: Vector2):
	dragging = false
	held = -1
	if BACK.has_point(p): held = 2
	elif S.count(g.state)==S.SIZE and revise<0:
		if REGISTER.has_point(p): held = 5
		for i in S.B.LINKS:
			if street(i).has_point(p): held = 10+i
	elif REGISTER.has_point(p) and available(g.state):
		if S.bass_free(g.state,editing): held = 4
	elif CANCEL.has_point(p): held = 3
	elif S.active(g.state) and S.current(g.state)%3==2:
		for k in S.ACCENTS:
			if p.distance_to(bell(d,line,v,g,k))<40. and S.accent(g.state,k):
				g.play_chime(3,NOTES[0],-4.)
				g.save()
				return
	elif available(g.state):
		held = 1
		sweep(d,line,v,g,p)

func release(d,line,v,g,p: Vector2):
	var pick := held
	if pick==1: sweep(d,line,v,g,p)
	held = -1
	var s = g.state
	if pick==5 and REGISTER.has_point(p):
		line.enter(v,g,true)
	elif pick>=10 and street(pick-10).has_point(p):
		select_street(g,(pick-10)*3+2)
	elif pick==2 and BACK.has_point(p) and revise>=0 and not S.active(s):
		revise = -1
		prepare(s)
		travel(g)
	elif pick==2 and BACK.has_point(p):
		inside = false
		travel(g)
	elif pick==4 and REGISTER.has_point(p) and available(s) and S.bass_free(s,editing):
		bass = not bass
		if not S.active(s): g.play_chime(editing%3,NOTES[4-(draft.back() if draft else 2)],-12.,bass)
	elif pick==3 and CANCEL.has_point(p):
		if S.cancel(s):
			g.play_sound(g.LATCH,-13.)
			g.save()
	elif pick==1 and available(s) and p.distance_to(hub(d,line,v,g))<64.:
		if draft.size()!=7: note = "Choose one diamond in every column"
		elif S.send(s,notes(),bass,revise):
			if revise>=0:
				seen = revise
				heard = S.strikes(s)
			draft.clear()
			bass = false
			prepare(s)
			note = ""
			g.play_sound(g.SEAT,-12.)
			g.save()
		else: note = "Need 400M brass" if s.brass<S.COST else "Finish the other job first"

func show_voice(d,line,v,h,voice: int,playing: bool):
	var g = h.game
	var part := S.part(g.state,voice)
	var last := Vector2.ZERO
	var color := Color("ffd063") if playing else Color("bdabf5")
	for k in 7:
		var p := point(d,line,v,g,k,part[k])
		if k:
			h.draw_line(last,p,INK,5.,true)
			h.draw_line(last,p,color,2.5 if playing else 1.5,true)
		h.draw_circle(p,4.5,color,true,-1.,true)
		last = p

func overlay(d,line,v,h) -> Array:
	var g = h.game
	var s = g.state
	var n := revise if revise>=0 else S.count(s)
	var pair := S.B.ends(index(s))
	var title := "Songlines   •   %d / 99 voices   •   +%d trade"%[S.count(s),S.reward(s)]
	h.panel(64,126,174,47,h.INK,h.EDGE,12)
	h.label(64,157,"All streets" if revise>=0 and not S.active(s) else "Banner Looms",16,h.WHITE,true,174)
	h.panel(250,110,780,85,h.INK,h.EDGE,14)
	if n==S.SIZE:
		h.label(250,144,"All 33 streets are ringing",21,h.GOLD,true,780)
		return archive(h,title)
	h.label(250,144,"%s    ↔    %s"%[g.survey.PLACE[pair.x],g.survey.PLACE[pair.y]],21,h.GOLD,true,780)
	var live := S.active(s)
	var booked: bool = live and not s.fleet.songlines.queue.is_empty()
	var writing := available(s)
	for prior in range(n-n%3,n+int(live)):
		show_voice(d,line,v,h,prior,prior==n)
	if writing:
		var free := S.bass_free(s,editing)
		var ink = h.GOLD if bass else h.MINT if free else h.FAINT
		h.panel(1040,126,178,47,h.INK,ink,12)
		h.label(1040,157,("Bass  →  Treble" if bass else "Treble  →  Bass") if free else "Bass in use",16,ink,true,178)
	var info := "Trace seven diamonds   •   Finish at the gold spindle"
	if revise>=0 and not live:
		var last: Dictionary = s.fleet.songlines.get("last_take",{})
		info = "Best %d / %d   •   "%[s.fleet.songlines.parts[n].bonus,targets[n/3]]
		info += "Last %d   •   +%d trade   •   Redraw to retry"%[last.score,last.gain] if last.get("voice",-1)==n else "Redraw the white line or replay it and strike the bells"
	if live:
		var rate: float = s.Honey.rpm(s)*TAU/60.*s.fleet.songlines.live.rate
		info = "%s   •   %d / 7 notes   •   %.2f m/s   •   %.1f N·m on line"%[S.VOICES[n%3],S.strikes(s)-n*7,rate,s.North.cam_load(s)]
		if rate<=.001: info = "Drive stopped   •   Try Reduction"
		if booked:
			h.panel(1040,126,178,47,h.INK,h.MINT,12)
			h.label(1040,157,"Cancel queue",16,h.MINT,true,178)
		var x := S.x(s)
		var left := point(d,line,v,g,0,0)
		var right := point(d,line,v,g,6,0)
		var p := left.lerp(right,(x-S.note_x(0))/(S.Loom.WIDTH*6.))
		var bottom := point(d,line,v,g,0,3)-left
		h.draw_line(p-Vector2(0,13),p+bottom+Vector2(0,13),h.GOLD,3.,true)
		for voice in range(n-n%3,n+1):
			var k := S.column(n,clampi(S.strikes(s)-n*7-1,0,6))
			if S.strikes(s)>n*7 and absf(x-S.note_x(k))<.95:
				h.draw_circle(point(d,line,v,g,k,S.part(s,voice)[k]),13.,h.WHITE,false,2.,true)
	h.label(250,174,info,17,h.WHITE,false,780)
	var tip := "One row per step   •   +2 for moving   •   400M brass"
	var voice := editing if writing or booked else n
	var path: Array = notes() if writing else s.fleet.songlines.queue.notes if booked else S.part(s,n)
	var pattern: String = ["Seek gold","Seek teal   •   Use different rows","Alternate gold and teal   •   Use different rows"][voice%3]
	if live: tip = "Gold plays   •   Trace in white   •   400M brass"
	if not writing:
		pattern = "Queued" if booked else "Playing all three voices"
		tip = "Gold plays   •   White starts next" if booked else "The next street opens after this pass"
		if not booked:
			var hits: int = S.M.bits(s.fleet.songlines.live.accents)
			tip = "Tap each bell as the line crosses   •   %d / 3   •   +%d trade"%[hits,12*hits]
			for k in S.ACCENTS:
				var p := bell(d,line,v,g,k)
				var done: bool = s.fleet.songlines.live.accents&(1<<k)!=0
				var hot := S.ready(s,k)
				var tint = h.MINT if done else h.GOLD if hot else h.WHITE
				h.draw_circle(p,22. if hot else 16.,INK,false,7.,true)
				h.draw_circle(p,22. if hot else 16.,tint,false,3.,true)
				if done: h.label(p.x-32,p.y+40,"+12",16,h.MINT,true,64)
	elif note: tip = note
	elif draft.size()==7:
		var job := S.program(s,editing,path,bass)
		var f := S.forecast(s,job)
		var time := "~%.1f s"%f.z if is_finite(f.z) else "Stall"
		pattern = "Next load %.1f N·m   •   Capacity %.1f N·m   •   %s"%[f.x,f.y,time]
		if revise>=0:
			tip = "Score %d   •   Up to %d with bells   •   400M brass"%[job.bonus,job.bonus+36]
		else:
			tip = "Finish at gold  •  400M brass  •  +%d trade  •  %s in Overdrive"%[job.bonus,h.trade_yield(s.North.overdrive_unit(s),job.bonus)]
	elif bass: tip = "Bass   •   +18 trade and +6 per repeated note   •   +5 N"
	var direction := -1 if S.reverse(voice) else 1
	var prev := Vector2.ZERO
	var deep: bool = bass if writing else s.fleet.songlines.queue.get("bass",false) if booked else S.low(s,n)
	var message := "%s   •   %s   •   %s"%[S.VOICES[voice%3]+(" (bass)" if deep else ""),pattern,"←" if direction<0 else "→"]
	h.panel(200,517,880,51,h.INK,h.EDGE,12)
	h.label(200,550,message,18,h.WHITE,false,880)
	for j in 7:
		var k := S.column(voice,j)
		var filled := j<path.size()
		var row: int = draft[j] if filled and writing else path[k] if filled else -1
		var tint = h.GOLD if S.wanted(voice,k) else h.MINT
		var x := 204+125*k
		h.panel(x,580,119,76,h.INK,tint,12)
		h.label(x,610,PITCH[row] if filled else "·",19,h.WHITE,true,119)
		var detail := "Gold" if S.wanted(voice,k) else "Teal"
		if filled:
			var bonus := S.value(s,voice,k,row)
			if j:
				var previous: int = draft[j-1] if writing else path[S.column(voice,j-1)]
				bonus += S.step_bonus(row,previous)
				if deep and row==previous: bonus += 6
			elif deep: bonus += 18
			detail = "+%d pts"%bonus if revise>=0 else "+%d trade"%bonus
		h.label(x,639,detail,15,tint,false,119)
		if filled:
			var p := point(d,line,v,g,k,row)
			if j and (writing or booked): h.draw_line(prev,p,h.INK,6.,true)
			if j and (writing or booked): h.draw_line(prev,p,h.WHITE,2.,true)
			h.draw_circle(p,10.,h.WHITE,false,2.,true)
			prev = p
		elif writing and j==path.size():
			for r in 4:
				if j and absi(r-draft.back())>1: continue
				h.draw_circle(point(d,line,v,g,k,r),11.,h.WHITE,false,1.8,true)
	if writing:
		var p := hub(d,line,v,g)
		h.draw_circle(p,46.,INK,false,10.,true)
		h.draw_circle(p,46.,h.GOLD,false,4.,true)
		h.panel(p.x-35,p.y-15,70,30,h.GOLD,INK,9)
		h.label(p.x-35,p.y+6,"Queue" if live else "Play",15,INK,true,70)
		if held==1 and draft: h.draw_line(prev,h.mouse,h.GOLD,2.,true)
	return [title,tip]
