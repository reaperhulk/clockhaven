extends RefCounted
## A cartographic plate from the restored kingdom. A destination always
## uses its normal camera and unlock predicate, including on mouse-up.
const PLACE := ["Clockhaven","Northreach","Crown mill","Musical clock",
	"Glassworks","East silk mill","Silk fleet","Skyway",
	"Rose lathe","Conservatory","Apiary","Lantern Arcade",
	"Star Atlas","Frostmere","Gale Reach","Windglass Hall",
	"Saltglass Delta","Prism Fjord","Heliograph","Rimeworks",
	"Emberfall","Opal Orchard","Starloom","Astrolabes",
	"Rainworks","Highlift","Crossdrive","Luminarium",
	"Confluence","Belfry","Celestial engraver","North Causeway","Crown Weir"]
const AREA := ["Clockhaven","Silk Coast","Garden quarter","Gale Reach","Saltglass Delta","Opal Orchard","Highlift","Crown Weir"]
const AIM := [Vector2(79,137),Vector2(145,220),Vector2(217,251),Vector2(282,173),Vector2(401,121),Vector2(521,146),Vector2(629,202),Vector2(814,182)]
const TITLE_X := [132,156,324,375,542,593,774,1048]
const TITLE_Y := [144,520,144,520,144,520,144,520]
const EDGE := [100,111,114,117,120,123,128,184,201,215,226,232,248,257,328,355,
	421,443,466,502,522,544,566,593,619,652,681,715,730,744,760,834,960]
const NEED := ["","Light the Eternal Sun","Finish the four Crown quadrants","Build all twelve relay tiers",
	"Play all eight movements","Finish the four windows","Weave all twelve silks","Fit twelve airship parts",
	"Build twelve Skyway spans","Mount six dials","Grow eighteen flowers","Fill all eighteen cells",
	"Light twelve lanterns","Chart twenty-four stars","Complete the eighteen North Locks lifts","Raise eighteen wind towers",
	"Play eighteen chords","Restore thirty-six Delta stations","Light twelve fjord beacons","Finish twenty-four heliograph plates",
	"Complete sixty crane lifts","Fire sixty furnaces","Grow seventy-two trees","Weave thirty-six tapestries",
	"Set seventy-two stars","Water all 180 beds","Make thirty Highlift deliveries","Finish Highlift and all ninety Crossdrive pairs",
	"Polish sixty lenses","Complete all twenty-five links","Finish fifty-five voices","Engrave fifteen curves","Raise sixty arches"]
const CLOSE := Rect2(1081,33,153,45)
const NEXT := Rect2(845,33,222,45)
const MAP := Rect2(40,129,1200,384)
var opened := false
var page := 0
var down := -1
var start := Vector2.ZERO
var art: Texture2D
var dormant: Texture2D
var note := ""
var pointer := Vector2(-1,-1)

func count(page_id: int) -> int:
	return 5 if page_id==7 else 4

func access(s) -> Array:
	return [true,s.complete(5),s.North.ring_complete(s),s.Rounds.available(s),
		s.movements==8,s.Silk.open(s),s.Air.open(s),s.Skyway.ready(s),
		s.Rose.open(s),s.Water.open(s),s.Honey.open(s),s.Honey.count(s)==18,
		s.Stars.open(s),s.Ice.open(s),s.Wind.open(s),s.Organ.open(s),
		s.Delta.open(s),s.Prism.open(s),s.Helio.open(s),s.Rime.open(s),
		s.Ember.open(s),s.Orchard.open(s),s.Weave.open(s),s.Dial.open(s),
		s.Rain.open(s),s.Ballast.open(s),s.Cross.open(s),s.Optics.open(s),
		s.Sync.open(s),s.Peal.open(s),s.Etch.open(s),s.Road.open(s),s.Weir.open(s)]

func inspected(m) -> int:
	if m.tuning: return 4 if m.glazing else 3
	for key in SECTIONS:
		if m.get(key).inside: return SECTIONS[key]
	return -1

const SECTIONS := {"cutter":2,"mill":5,"yard":6,"bridge":7,"lathe":8,"garden":9,
	"hive":10,"arcade":11,"atlas":12,"ice":13,"gale":14,"organ":15,"coast":16,
	"fjord":17,"sunpress":18,"ridge":19,"foundry":20,"opal":21,"loom":22,"dial":23,
	"rain":24,"highlift":25,"junction":26,"gallery":27,"span":28,"choir":29,
	"engraver":30,"road":31,"weir":32}

func progress(s,i: int) -> String:
	match i:
		0: return "Sun lit" if s.complete(5) else "Central city"
		1: return "%d / 10 beacons"%s.north.count(3)
		2:
			if s.North.Index.done(s)<24: return "%d / 24 blanks"%s.North.Index.done(s)
			if s.North.Relay.unlocked(s): return "%d / 12 tiers"%s.North.Relay.built(s)
			return "%d / 4 cams"%(s.cam_orders.size()-s.North.pending_cams(s))
		3: return "%d / 8 scores"%s.movements
		4: return "%d / 16 rings"%s.Glass.total(s)
		5: return "%d / 12 silks"%s.Silk.count(s)
		6: return "%d / 12 rigged"%s.Air.total(s)
		7: return "%d / 12 spans"%s.Skyway.count(s)
		8: return "%d / 24 cuts"%s.Rose.count(s)
		9: return "%d / 18 flowers"%s.Water.total(s)
		10: return "%d / 18 cells"%s.Honey.count(s)
		11: return "%d / 12 lamps"%s.Honey.lit(s)
		12: return "%d / 24 charts"%s.Stars.count(s)
		13:
			if s.Locks.open(s): return "%d / 18 lifts"%s.Locks.count(s)
			return "%d / 30 thawed"%s.Ice.count(s)
		14: return "%d / 18 towers"%s.Wind.count(s)
		15: return "%d / 18 chords"%s.Organ.count(s)
		16: return "%d / 36 stations"%s.Delta.count(s)
		17: return "%d / 12 beacons"%s.Prism.count(s)
		18: return "%d / 24 plates"%s.Helio.count(s)
		19: return "%d / 60 lifts"%s.Rime.count(s)
		20: return "%d / 60 furnaces"%s.Ember.count(s)
		21: return "%d / 72 trees"%s.Orchard.count(s)
		22: return "%d / 36 tapestries"%s.Weave.count(s)
		23: return "%d / 72 stars"%s.Dial.count(s)
		24: return "%d / 30 stations"%s.Rain.count(s)
		25: return "%d / 180 trips"%s.Ballast.count(s)
		26: return "%d / 90 pairs"%s.Cross.count(s)
		27: return "%d / 60 lenses"%s.Optics.count(s)
		28: return "%d / 25 links"%(s.Sync.count(s)/2)
		29: return "%d / 55 voices"%s.Peal.count(s)
		30: return "%d / 15 cuts"%s.Etch.count(s)
		31: return "%d / 60 arches"%(s.Road.count(s)/2)
		32: return "%d / 32 gates"%s.Weir.count(s)
	return ""

func enter(g):
	if not art:
		art = load("res://survey.png")
		var paper := art.get_image()
		paper.convert(Image.FORMAT_LA8)
		paper.generate_mipmaps()
		dormant = ImageTexture.create_from_image(paper)
	g.abort_drag()
	opened = true
	down = -1
	note = ""
	pointer = g.hud.mouse
	page = mini(7,access(g.state).rfind(true)/4)

func close(g):
	opened = false
	down = -1
	g.hud.hits.clear()
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)

func latest(g):
	if g.state.Hours.open(g.state):
		close(g)
		if not g.north.browsing or not g.north.dormant: g.north.enter(g)
		if g.state.Duet.open(g.state): g.north.sunline.duet.view(g)
		elif g.state.Score.open(g.state): g.north.sunline.score.view(g)
		elif g.state.Canopy.open(g.state): g.north.sunline.canopy.view(g)
		elif g.state.Falls.open(g.state): g.north.sunline.falls.view(g)
		elif g.state.East.open(g.state): g.north.sunline.east.view(g)
		elif g.state.Rail.open(g.state):
			g.north.view_rail(g)
			arrive(g)
		else: g.north.view_hours(g)
	else: visit(g,access(g.state).rfind(true))

func visit(g,i: int):
	if not access(g.state)[i]:
		note = "%s   •   %s to unlock"%[PLACE[i],NEED[i]]
		return
	close(g)
	var m = g.north
	if i==0:
		if m.browsing: m.action(g,"home")
		else: g.act("home")
		return
	if not m.browsing or not m.dormant: m.enter(g)
	match i:
		1: m.frame(g,false)
		2: m.action(g,"index")
		3,4:
			m.selected = 8
			m.frame(g,true,true,false,true,i==4)
		5:
			m.selected = 0
			m.frame(g,true,false,false,false,false,m.Extension.MILL)
		6: m.view_yard(g,false)
		7: m.view_bridge(g,false)
		8: m.view_lathe(g,false)
		9: m.view_garden(g,false)
		10: m.view_hive(g,false)
		11: m.view_arcade(g,false)
		12: m.view_atlas(g,false)
		13: m.view_ice(g,false)
		14: m.view_gale(g,false)
		15: m.view_organ(g,false)
		16: m.view_delta(g,false)
		17: m.view_prism(g,false)
		18: m.view_press(g)
		19: m.view_rime(g)
		20: m.view_ember(g)
		21: m.view_opal(g)
		22: m.view_loom(g)
		23: m.view_dial(g)
		24: m.view_rain(g)
		25: m.view_lift(g)
		26: m.view_cross(g)
		27: m.view_optics(g)
		28: m.view_sync(g)
		29: m.view_belfry(g)
		30: m.view_engraver(g)
		31: m.view_road(g)
		32: m.view_weir(g)
	arrive(g)

func arrive(g):
	# Crossing hundreds of world units in the ordinary close-up tween
	# flashes unrelated districts past the camera. Ease in at the destination.
	if g.flight and g.flight.is_running():
		g.flight.custom_step(2.)
		var target: float = g.zoom
		g.zoom = target*1.12
		g.update_camera()
		g.flight = g.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		g.flight.tween_property(g,"zoom",target,.28)

func title(i: int) -> Rect2:
	return Rect2(TITLE_X[i]-89,TITLE_Y[i]-21,178,42)

func anchor(i: int) -> Vector2:
	return MAP.position+AIM[i]*1.25

func card(i: int) -> Rect2:
	var width := 1190./count(page)
	return Rect2(50+i*width,630,width-10.,82)

func hit(p: Vector2) -> int:
	if CLOSE.has_point(p): return 100
	if NEXT.has_point(p): return 101
	for i in count(page):
		if card(i).has_point(p): return 8+page*4+i
	var result := -1
	var distance := 88.
	for i in AREA.size():
		if title(i).has_point(p): return i
		var d := anchor(i).distance_to(p)
		if d<distance:
			distance = d
			result = i
	return result

func input(g,e):
	if e is InputEventKey and e.pressed and not e.echo:
		down = -1
		note = ""
		match e.keycode:
			KEY_9,KEY_ESCAPE: close(g)
			KEY_LEFT: page = posmod(page-1,8)
			KEY_RIGHT: page = (page+1)%8
			KEY_ENTER,KEY_KP_ENTER: latest(g)
			KEY_1,KEY_2,KEY_3,KEY_4,KEY_5:
				var slot: int = e.keycode-KEY_1
				if slot<count(page): visit(g,page*4+slot)
	if e is InputEventMouseMotion: pointer = e.position
	if not e is InputEventMouseButton or e.button_index!=MOUSE_BUTTON_LEFT: return
	pointer = e.position
	if e.pressed:
		start = pointer
		down = hit(pointer)
		return
	var i := down
	down = -1
	if i<0 or i!=hit(pointer) or pointer.distance_to(start)>10.: return
	note = ""
	if i==100: close(g)
	elif i==101: latest(g)
	elif i>=8: visit(g,i-8)
	else: page = i

func draw(h):
	var can := access(h.game.state)
	var last := can.rfind(true)
	var hover := hit(pointer)
	h.draw_rect(Rect2(0,0,1280,800),Color("061524"))
	for j in 27:
		h.draw_line(Vector2(16+j*48,102),Vector2(16+j*48,558),Color("163142"),1)
	for j in 10:
		h.draw_line(Vector2(16,113+j*48),Vector2(1264,113+j*48),Color("163142"),1)
	h.label(46,67,"Kingdom survey",36,h.WHITE,true)
	h.label(423,62,"%d of %d destinations open"%[can.count(true),PLACE.size()],19,h.MINT)
	h.panel(845,33,222,45,h.PANEL,h.GOLD if hover==101 else h.EDGE,14)
	h.label(845,62,"Duets   •   Enter" if h.game.state.Duet.open(h.game.state) else "Rain Choir   •   Enter" if h.game.state.Score.open(h.game.state) else "Gardens   •   Enter" if h.game.state.Canopy.open(h.game.state) else "Twinfalls   •   Enter" if h.game.state.Falls.open(h.game.state) else "Eastworks   •   Enter" if h.game.state.East.open(h.game.state) else "Sunburst   •   Enter" if h.game.state.Mosaic.ready(h.game.state) else "Sunline   •   Enter" if h.game.state.Rail.open(h.game.state) else "Clocks   •   Enter" if h.game.state.Hours.open(h.game.state) else "Latest   •   Enter",18,h.GOLD,false,222)
	h.panel(1081,33,153,45,h.PANEL,h.WHITE if hover==100 else h.EDGE,14)
	h.label(1081,62,"Close   [Esc]",17,h.WHITE,false,153)
	h.draw_texture_rect(dormant,MAP,false,Color("7397ae"))
	# A short feather along the advancing front keeps shared gear rims intact.
	var x := 0.
	for j in 13:
		var next := minf(960.,EDGE[last]+(j-6)*2.)
		var from := x/960.
		var width := (next-x)/960.
		var rect := Rect2(MAP.position+Vector2.RIGHT*MAP.size.x*from,Vector2(MAP.size.x*width,MAP.size.y))
		var uv := Rect2(art.get_width()*from,0.,art.get_width()*width,art.get_height())
		h.draw_texture_rect_region(art,rect,uv,Color(1,1,1,1.-float(j)/13.))
		x = next
		if x>=960.: break
	for i in AREA.size():
		var p := anchor(i)
		var box := title(i)
		var ink: Color = h.GOLD if page==i else (h.WHITE if hover==i else h.MINT if can[i*4] else h.FAINT)
		h.draw_line(box.get_center(),p,h.INK,5,true)
		h.draw_line(box.get_center(),p,ink,1.5,true)
		h.draw_circle(p,11,h.INK)
		h.ring(p,10,ink)
		h.draw_circle(p,5,ink)
		h.panel(box.position.x,box.position.y,178,42,h.PANEL if i==page else h.INK,ink,16)
		h.label(box.position.x,box.position.y+27,AREA[i],18,ink,true,178)
	h.label(49,601,AREA[page],27,h.GOLD,true)
	h.label(868,600,"←   Browse regions   →",17,h.FAINT,false,362)
	for i in count(page):
		var site := page*4+i
		var box := card(i)
		var p := box.position
		var ink: Color = h.MINT if can[site] else h.FAINT
		h.panel(p.x,p.y,box.size.x,82,h.PANEL if hover==8+site else h.INK,h.WHITE if hover==8+site else h.EDGE,14)
		var name: String = "North Locks" if site==13 and h.game.state.Locks.open(h.game.state) else PLACE[site]
		h.label(p.x,p.y+33,name,18,h.WHITE if can[site] else h.FAINT,true,box.size.x)
		h.label(p.x,p.y+62,(progress(h.game.state,site)+"    [%d]"%(i+1)) if can[site] else "Locked",16,ink,false,box.size.x)
	var hint := note
	if hover>=8 and hover<100 and not can[hover-8]: hint = NEED[hover-8]+" to unlock "+PLACE[hover-8]
	h.label(45,761,hint if hint else "Select a region, then choose a destination   •   9 to return",18,h.GOLD if hint else h.FAINT,false,1190)
	Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if hover>=0 else Input.CURSOR_ARROW)
