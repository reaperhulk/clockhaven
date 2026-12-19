extends RefCounted
const G = preload("res://glass.gd")
const R = preload("res://rounds.gd")
const N = preload("res://north.gd")
const CLOCK := Rect2(772,640,222,46)
const HARBOR := Rect2(1006,640,222,46)
const SWITCH := Rect2(772,640,456,46)
var page := -1
var pressed := -1
var weight := -1

func cancel():
	page = -1
	weight = -1
	pressed = -1

func tab(i: int) -> Rect2:
	return Rect2(774+i*114,190,108,49)

func strip(i: int) -> Rect2:
	return Rect2(775,253+i*40,449,36)

func point(game,j: int) -> Vector2:
	var map = game.north
	return game.screen_point(map.sites[map.selected].tram.socket(j,2.58))

func target(game,p: Vector2) -> int:
	for j in 8:
		if point(game,j).distance_to(p)<56: return j
	return -1

func clock_button(game) -> Rect2:
	return CLOCK if game.north.glazing and game.state.Silk.accessible(game.state) else SWITCH

func press(game,p: Vector2) -> bool:
	var map = game.north
	var s = game.state
	if not map.tuning or s.movements<8: return false
	if map.glazing and s.Silk.accessible(s) and HARBOR.has_point(p):
		pressed = 5
		return true
	if clock_button(game).has_point(p):
		pressed = 4
		return true
	if not map.glazing: return false
	var job := G.active(s,map.selected)
	if G.ready(s,job) and p.distance_to(point(game,job.offset))<41:
		weight = job.page
		return true
	for i in 4:
		if tab(i).has_point(p):
			pressed = i
			return true
	for i in 8:
		if strip(i).has_point(p) and G.available(s,map.selected,i):
			page = i
			return true
	return true

func place(s,town: int,slot: int) -> bool:
	if weight>=0:
		return G.balance(s,town,weight,slot) or G.recover(s,town,weight,slot)
	return page>=0 and G.program(s,town,page,slot)

func release(game,p: Vector2):
	var map = game.north
	if pressed==5 and HARBOR.has_point(p) and game.state.Silk.accessible(game.state):
		map.mill.return_town = map.selected
		map.selected = 0
		map.frame(game,true,false,false,false,false,map.Extension.MILL)
	elif pressed==4 and clock_button(game).has_point(p):
		map.frame(game,true,true,false,true,not map.glazing)
	elif pressed in range(4) and tab(pressed).has_point(p):
		map.selected = R.TOWNS[pressed]
		map.frame(game,true,true,false,true,true)
	elif (weight>=0 or page>=0) and place(game.state,map.selected,target(game,p)):
		game.play_sound(game.SEAT,-6.)
		game.save()
	cancel()

func switch_label(h):
	var active: bool = h.game.north.glazing
	if active and h.game.state.Silk.accessible(h.game.state):
		h.panel(772,640,222,46,h.INK,h.MINT,13)
		h.label(772,669,"Musical clock",18,h.MINT,true,222)
		h.panel(1006,640,222,46,h.INK,h.GOLD,13)
		h.label(1006,669,"East silk mill →" if h.game.state.Silk.open(h.game.state) else "Fit silk gears →",18,h.GOLD,true,222)
		return
	h.panel(SWITCH.position.x,SWITCH.position.y,SWITCH.size.x,46,h.INK,h.MINT,13)
	h.label(772,669,"Return to the musical clock" if active else "Open the glassworks   →",19,h.MINT,true,456)

func overlay(h) -> Array:
	var game = h.game
	var s = game.state
	var map = game.north
	var town: int = map.selected
	var line: Array = s.windows.get(town,[])
	var active := G.active(s,town)
	var level := line.size()
	var done := G.finished(s,town)
	var full := level-done>=2 or level==4
	var focus := target(game,map.pointer) if page>=0 else -1
	var ink: Color = h.INK
	h.panel(755,112,492,516,h.PANEL,h.EDGE,21)
	h.label(777,151,"Glassworks",27,h.GOLD,true)
	h.label(982,148,"+4% base trade per ring",16,h.MINT,false,244)
	var waiting := 0
	for i in 4:
		var box := tab(i)
		var id: int = R.TOWNS[i]
		var job := G.active(s,id)
		var tint: Color = h.GOLD if id==town else h.FAINT
		var ready := G.ready(s,job)
		if ready:
			waiting += 1
			tint = h.GOLD
		h.panel(box.position.x,box.position.y,108,49,h.PANEL.lightened(.12) if id==town else ink,tint,11)
		h.label(box.position.x,212,N.NAMES[id],16,tint,true,108)
		var label := "%d / 4"%G.finished(s,id)
		if job:
			label = "%d / 8 panes"%G.panes(s,job)
			if ready: label = "Weight ready"
			elif job.has("heat"): label = "Heat   %d / 8"%G.panes(s,job)
			var progress := G.progress(s,job)
			var a := box.position+Vector2(10,47)
			h.draw_line(a,a+Vector2.RIGHT*88*progress,h.GOLD if ready else h.MINT,3,true)
		h.label(box.position.x,231,label,14,h.GOLD if ready else (h.MINT if job else h.WHITE),false,108)
	var hint := "Select a terminal to manage its queue"
	if waiting: hint = "Gold tabs have weights ready   •   Select a terminal"
	h.label(772,177,hint,15,h.FAINT,false,456)
	var used := []
	for job in line: used.append(job.page)
	for i in 8:
		var box := strip(i)
		var enabled := G.available(s,town,i)
		var cells := G.tape(s,i)
		var tint: Color = h.WHITE if enabled else h.FAINT
		h.panel(box.position.x,box.position.y,449,36,ink,h.GOLD if page==i else (h.MINT if enabled and box.has_point(h.mouse) else h.EDGE),9)
		h.label(786,box.position.y+24,R.TITLES[i],16,tint)
		for j in 8:
			var color: Color = G.COLORS[cells[j]]
			h.draw_circle(Vector2(927+25*j,box.position.y+18),8,color if enabled else color.darkened(.48),true,-1,true)
		var index := used.find(i)
		var status := "Drag" if enabled else ""
		if index>=0: status = "Fitted" if index<done else ("Firing" if index==done else "Queued")
		h.label(1120,box.position.y+23,status,15,h.MINT if index==done else tint,false,100)
	var price := G.PRICE*(1+level)
	var title := "%s   •   %d of 4 rings fitted"%[N.NAMES[town],done]
	var help := "Drag a score to the rim   •   Matching colours add load"
	var compare := false
	var action := "Ring %d   •   %dk brass   •   %.1f N·m before matches"%[level+1,price/1000,G.pressure(level,0)]
	if active:
		title = "%s   •   Ring %d   •   %d / 8 panes"%[N.NAMES[town],done+1,G.panes(s,active)]
		help = "Queue another score or select a different terminal"
	if full:
		action = "Queue full   •   Select another terminal"
		help = "Each shaft pass advances the firing cycle"
		if level==4: action = "All four patterns assigned"
		if done==4:
			action = "Window complete   •   +16% base trade"
			help = "Select another terminal" if G.total(s)<16 else "Four windows complete   •   +64% base northern trade"
	elif s.brass<price: action = "Next ring needs %dk brass"%(price/1000)
	if page<0 and G.ready(s,active):
		var a := point(game,active.offset)
		var b := point(game,(active.offset+4)%8)
		for p in [a,b]:
			h.draw_circle(p,21,ink)
			h.ring(p,21,h.GOLD if p==a else h.MINT)
		h.cog(a,15,h.GOLD)
		h.draw_circle(b,11,h.MINT,false,2,true)
		if weight>=0: map.arrow(h,a,map.pointer)
		help = "Drag gold to teal to balance this ring   •   %.1f → %.1f N·m"%[active.load,active.load*G.BALANCE]
		if G.can_recover(s,active):
			var port := point(game,(active.offset+1)%8)
			h.draw_circle(port,22,ink)
			h.ring(port,22,h.CORAL)
			for dx in [-7,0,7]:
				var base := port+Vector2(dx,8)
				h.draw_polyline(PackedVector2Array([base,base+Vector2(-2,-6),base+Vector2(2,-11),base+Vector2(0,-17)]),h.CORAL,2,true)
			compare = true
			var drive := G.curves(s)
			for option in 2:
				var guess := G.forecast(s,town,option==1,drive)
				var eta := "stall" if is_inf(guess.y) else "~%.0f s"%guess.y
				var mode := "Balance" if option==0 else "Heat"
				h.label(767+option*230,591,"%s  %.1f rpm  %s"%[mode,guess.x,eta],16,h.MINT if not option else h.CORAL,true,230)
			var turns := 7-G.panes(s,active)
			help = "Gold → teal −55%% load   •   Red −25%% and %d fewer %s"%[turns,"turn" if turns==1 else "turns"]
	elif active and page<0 and active.has("heat"):
		help = "Heat recovery   •   25% less load and shorter firing cycles"
	elif active and page<0 and active.balanced:
		help = "Balanced   •   Select another terminal to check its load"
	if page>=0:
		var cells := G.tape(s,page)
		help = "Teal sockets fit   •   At most two matches   •   Each adds 2 N·m"
		for j in 8:
			var p := point(game,j)
			var cost := G.clashes(line,cells,j)
			var ok := cost<=2
			var tint: Color = h.MINT if ok else h.CORAL
			h.draw_circle(p,20,ink)
			h.ring(p,20,tint)
			h.label(p.x-20,p.y+6,str(cost),17,tint,false,40)
			if focus>=0:
				h.draw_circle(p+Vector2.RIGHT*13+Vector2.DOWN*14,8,G.COLORS[cells[posmod(j-focus,8)]])
			if j==focus:
				h.ring(p,26,tint)
				action = "Ring %d   •   %dk brass   •   %.1f N·m"%[level+1,price/1000,G.pressure(level,cost)] if ok else "Too many matches   •   Choose a teal socket"
		h.draw_line(strip(page).get_center(),map.pointer,h.GOLD,2,true)
	var load := N.cam_load(s)
	var cap := N.forecast(s,s.couplings[4]).x
	if load>=cap and load>0: help = "Drive overloaded   •   "+N.ACTIONS[N.required_shift(s,load)]
	if not compare: h.label(768,591,action,17,h.GOLD,false,460)
	var summary := "Shared load %.1f / %.1f N·m"%[load,cap]
	if compare: summary += "   •   Times for all queues"
	h.label(768,615,summary,16,h.MINT if cap>load else h.CORAL,false,460)
	switch_label(h)
	return [title,help]
