extends Control

const TITLE = preload("res://fonts/LiberationSerif-Bold.ttf")
const GOLD = Color("ffcf78")
const WHITE = Color("fff2da")
const FAINT = Color("a1c3c8")
const MINT = Color("80ead1")
const INK = Color("0b2030")
const PANEL = Color("143343")
const EDGE = Color("335769")
var game
var hits := {}
var confirm := false
var message := ""
var timer := 0.0
var mouse := Vector2.ZERO

func notify(s):
	message = s
	timer = 2.2

func tick(delta):
	timer -= delta
	mouse = get_global_mouse_position()
	queue_redraw()

func target(p):
	for id in hits:
		if hits[id].has_point(p):
			return id
	if not confirm and p.x < 850:
		var center: Vector2 = game.camera.unproject_position(Vector3(0,0.24,4.34))
		if ((p-center)*Vector2(1,1.08 if game.inspecting else 1.7)).length() < 1090/game.zoom:
			return "wind"
	return null

func label(x,y,s,px,color=WHITE,serif=false,width=-1):
	var font: Font = TITLE if serif else ThemeDB.fallback_font
	draw_string(font,Vector2(x,y),str(s),HORIZONTAL_ALIGNMENT_CENTER if width>0 else HORIZONTAL_ALIGNMENT_LEFT,width,px,color)

func panel(x,y,w,h,fill,edge,r=12,id=null):
	var rect := Rect2(x,y,w,h)
	var style := StyleBoxFlat.new()
	style.set_corner_radius_all(r)
	style.set_border_width_all(1)
	if id != null:
		hits[id] = rect
		if rect.has_point(mouse):
			fill = fill.lightened(0.13)
			edge = WHITE
	style.bg_color = fill
	style.border_color = edge
	draw_style_box(style,rect)

func amount(n):
	return str(roundi(n)) if absf(n-roundf(n)) < 0.005 else "%.2f" % n

func cog(p,r,color):
	for i in 10:
		var v := Vector2.RIGHT.rotated(i*TAU/10)
		draw_line(p+v*r*0.7,p+v*r,color,r*0.34,true)
	draw_circle(p,r*0.8,color,true,-1,true)
	draw_circle(p,r*0.34,INK,true,-1,true)

func _draw():
	var s = game.state
	hits.clear()
	if game.tour_time >= 0:
		Input.set_default_cursor_shape(Input.CURSOR_ARROW)
		draw_rect(Rect2(0,0,1280,49),Color("070e15"))
		draw_rect(Rect2(0,751,1280,49),Color("070e15"))
		label(42,782,"C L O C K H A V E N",16,GOLD)
		label(1072,782,"Click to return",16,FAINT)
		return
	for i in (65 if game.night < 0.4 else 0):
		var p := Vector2(fposmod(i*307.7,855),fposmod(i*i*13.37,762))
		if p.distance_to(Vector2(430,420)) > 374:
			draw_circle(p,1.2+0.55*sin(i+game.island.time),Color("97c7bb92"))
	if game.inspecting or game.zoom < 13.0:
		panel(21,20,326,94,Color("0b2030ee"),EDGE,18)
		panel(27,707,796,58,Color("0b2030ee"),EDGE,18)
	cog(Vector2(63,59),26,GOLD)
	label(103,71,"Clockhaven",46,WHITE,true)
	label(105,99,"E R A   %02d     /     ×%s  production" % [s.rewinds+1,amount(s.multiplier())],15,GOLD)
	panel(368,37,162,42,INK,EDGE,21,"inspect")
	label(368,64,"Kingdom   [G]" if game.inspecting else "Gearbox   [G]",16,GOLD,false,162)
	panel(545,37,138,42,INK,EDGE,21,"tour")
	label(545,64,"Tour   [T]",16,GOLD,false,138)
	panel(697,37,126,42,INK,EDGE,21,"mute")
	label(697,64,"Sound off" if s.muted else "Sound on",16,FAINT,false,126)
	for i in 3:
		if game.inspecting or s.levels[i] or not s.available(i):
			continue
		var p: Vector2 = game.camera.unproject_position(s.PLOTS[i]+Vector3.UP*0.46)
		if p.x < 60 or p.x > 790 or p.y > 660:
			continue
		var color := GOLD if s.brass >= s.cost(i) else FAINT
		panel(p.x-54,p.y-19,108,38,INK,color,19,i)
		label(p.x-54,p.y+6,"+  "+str(s.cost(i)),18,color,false,108)
	panel(45,715,116,42,INK,EDGE,21,"home")
	label(45,742,"Recenter",16,WHITE,false,116)
	label(183,742,"Drag to orbit   •   Scroll to zoom",16,WHITE)
	if game.inspecting:
		var teeth: Vector2i = s.PAIRS[int(s.drive)]
		label(480,742,"%d teeth  →  %d teeth" % [teeth.x,teeth.y],17,GOLD,false,345)
	elif s.levels[0]:
		var stage: int = game.island.districts.stage
		var hint := "Gearmill Lv. 3 opens Sunwheel"
		if stage & game.Districts.WEST:
			hint = "Brassworks Lv. 3 opens Starwatch"
			if stage & game.Districts.EAST:
				hint = "Skyport Lv. 3 opens sky lanes" if not (stage & game.Districts.CROWN) else "Sky lanes open   •   T to tour"
		label(496,742,hint,15,GOLD,false,338)
	if game.rewinding > 0:
		notify("Rewinding…")
	if timer > 0:
		panel(238,121,384,43,INK,GOLD,21)
		label(238,149,message,18,GOLD,false,384)
	panel(854,24,402,752,INK,EDGE,23)
	cog(Vector2(904,80),22,GOLD)
	label(943,62,"B R A S S",14,GOLD)
	label(942,108,int(s.brass),46,WHITE,true)
	label(1094,91,"+"+amount(s.rate())+" / sec",18,MINT,false,137)
	var dy := int(game.island.kick)
	panel(877,133+dy,356,65, GOLD,WHITE,13,"wind")
	label(877,174+dy,"Wind   +"+amount(s.wind_value()),28,INK,true,356)
	label(877,223,"Click the front gear or press Space",15,FAINT,false,356)
	label(878,267,"Restoration",28,WHITE,true)
	label(1143,265,"%d / 4" % (4-s.levels.count(0)),17,GOLD,false,90)
	for i in 4:
		var y := 285+i*84
		var level: int = s.levels[i]
		var locked: bool = i > 0 and not s.levels[i-1]
		var full: bool = not locked and not s.available(i)
		var ready: bool = s.available(i) and s.brass >= s.cost(i)
		panel(877,y,356,74,PANEL if not locked else Color("102937"),GOLD if ready else EDGE,12,i if ready else null)
		label(893,y+30,s.NAMES[i],22,FAINT if locked else WHITE,true)
		if locked:
			label(893,y+55,"Requires "+s.NAMES[i-1],15,FAINT)
		elif full:
			label(893,y+55,"Restored" if i == 3 else "Level 5",15,MINT)
		else:
			var gain = s.gain(i)
			label(893,y+55,("Lv. %d   " % level if level else "Build   ")+("+" if gain>=0 else "")+amount(gain)+" / sec",15,MINT)
		if full and i == 3:
			panel(1106,y+15,112,44,GOLD,GOLD,9,"rewind")
			label(1106,y+43,"Rewind",17,INK,false,112)
		elif not locked and not full:
			panel(1106,y+15,112,44,GOLD if ready else INK,EDGE,9)
			cog(Vector2(1127,y+37),10,Color("965028") if ready else GOLD)
			label(1141,y+43,s.cost(i),18,INK if ready else GOLD,false,69)
			draw_line(Vector2(892,y+69),Vector2(892+325*minf(1,s.brass/s.cost(i)),y+69),GOLD,2)
		else:
			label(1107,y+43,"MAX" if full else "Locked",15,FAINT,false,110)
	label(878,648,"Gearbox",25,WHITE,true)
	label(987,646,"%.1f rpm    %.2f N·m" % [s.speed*s.ratio(s.drive)*60/TAU,s.torque()],16,GOLD,false,247)
	for i in 2:
		var selected: bool = s.drive == bool(i)
		var x := 878+i*183
		panel(x,659,172,68,Color("215457") if selected else PANEL,MINT if selected else EDGE,10,["hand","drive"][i])
		label(x,685,["Torque  1:1","Speed  2:1"][i],17,MINT if selected else WHITE,false,172)
		label(x,713,"%.2f / sec" % s.forecast(bool(i)),16,WHITE,false,172)
	label(877,753,"Steady rates   •   Speed halves winding",15,FAINT,false,356)
	if confirm:
		hits.clear()
		draw_rect(Rect2(0,0,1280,800),Color("06121cd9"))
		panel(370,260,540,280,INK,GOLD,20)
		label(370,322,"The Great Rewind",37,GOLD,true,540)
		label(370,371,"Reset buildings and brass to start a new era.",18,WHITE,false,540)
		label(370,405,"Permanent production   ×%s  →  ×%s" % [amount(s.multiplier()),amount(s.multiplier()+0.5)],19,MINT,false,540)
		panel(415,448,210,54,PANEL,EDGE,12,"no")
		panel(655,448,210,54,GOLD,WHITE,12,"yes")
		label(415,482,"Keep playing",18,WHITE,false,210)
		label(655,482,"Rewind",18,INK,false,210)
	Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if target(mouse) != null else Input.CURSOR_ARROW)
