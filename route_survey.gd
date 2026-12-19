extends RefCounted
## The last ten routes share the upper city. Keep the 42 physical
## destinations indexed separately because they also index the gears.
const SYMBOLS = preload("res://survey_routes.svg")
const PAGE := 10
const TAB := Rect2(285,562,153,47)
const BASE := 130
const TITLES := ["Skywire","Night Post","Sky Bells","Crown Line","Skybridges",
	"Lantern Freight","Banner Looms","Songlines","Procession","Firewatch"]
const UNITS := ["cables","deliveries","bells","pairs","hauls","deliveries","bands","voices","streets","beacons"]
const TOTAL := [26,78,78,126,66,99,132,99,33,33]
const NEED := ["Play all 112 Rain Choir scores","Connect 26 Skywire cables","Finish 78 postal deliveries",
	"Ring all 78 Sky Bells","Fit 126 Crown Line pairs","Complete 66 bridge hauls","Deliver 99 lantern loads",
	"Weave 132 bands","Play all 99 voices","Join all 33 streets"]
const EXTRAS := ["Duet medals","Gallery seals","Perfect choruses","Unison gold","Canon gold"]
const REQUIRE := [0,3,8,9,9]
const HINT := ["Conduct each channel in both directions","Refit a missed gallery for 60 trade",
	"Replay a chorus to improve its score","Bring three readers home within 0.10 shaft turns",
	"Ring three bells in sequence within 0.10 shaft turns of the target rhythm"]

static func unlocked(s) -> Array:
	var bells: bool = s.Post.Music.ready(s) and (not s.Post.active(s) or s.Post.Music.playing(s))
	return [s.Duet.open(s),s.Post.open(s),bells,s.Line.open(s),s.Skybridge.open(s),
		s.Lantern.open(s),s.Banner.open(s),s.Song.open(s),s.Parade.open(s),s.Parade.count(s)==33]

static func current(s) -> int:
	# Give an active job priority, including a replay on a completed street.
	if s.Duet.active(s): return -1
	if s.Wire.active(s): return 0
	if s.Post.active(s): return 2 if s.Post.Music.playing(s) else 1
	if s.Line.active(s): return 3
	if s.Skybridge.active(s): return 4
	if s.Lantern.active(s): return 5
	if s.Banner.active(s): return 6
	if s.Song.active(s): return 7
	if s.Parade.trial(s): return 14 if s.fleet.procession.trial.get("canon",false) else 13
	return unlocked(s).rfind(true)

static func resume_title(i: int) -> String:
	if i==13: return "Unison"
	if i==14: return "Canon"
	return TITLES[i]

static func medals(s,gold := false,canon := false) -> int:
	if s.Parade.count(s)!=33: return 0
	var won := 0
	for gap in s.fleet.procession.get("canon_records" if canon else "records",[]):
		if gap>=0. and s.Parade.medal(gap)>=(3 if gold else 1): won += 1
	return won

static func progress(s) -> Array:
	return [s.Wire.tree(s).size(),s.Post.count(s),s.Post.Music.count(s),s.Line.count(s),
		s.Skybridge.count(s),s.Lantern.count(s),s.Banner.count(s),s.Song.count(s),s.Parade.count(s),s.Beacons.count(s)]

static func unfinished(g) -> Array:
	var s = g.state
	if not s.Parade.open(s): return []
	var song = g.north.sunline.line.bridge.freight.banner.song
	song.cache_targets(s)
	var missing := []
	for i in 33:
		if s.fleet.songlines.parts[3*i+2].bonus<song.targets[i]: missing.append(i)
	return missing

static func box(i: int) -> Rect2:
	if i>=10: return Rect2(58+237*(i-10),630,215,82)
	return Rect2(58+237*(i if i<5 else 9-i),130+211*(i/5),215,158)

static func hit(p: Vector2) -> int:
	for i in TITLES.size()+EXTRAS.size():
		if box(i).has_point(p): return BASE+i
	return -1

static func required(i: int) -> int:
	return i if i<10 else REQUIRE[i-10]

static func reason(s,i: int) -> String:
	if i==2 and s.Post.Music.ready(s): return "Wait for the last courier to return"
	return NEED[i]

static func visit(g,i: int):
	var s = g.state
	var map = g.survey
	var route := required(i)
	if not unlocked(s)[route]:
		map.note = reason(s,route)
		return
	if i>=13 and (s.Beacons.active(s) or s.Beacons.Signals.active(s) or s.Beacons.Chimes.active(s) or s.Beacons.High.active(s)):
		map.note = "Finish Firewatch work before starting a trial   •   Enter to resume"
		return
	if route==9 and s.Parade.trial(s) and i!=current(s):
		map.note = "Finish or end the active "+resume_title(current(s))+" trial first"
		return
	if i==10:
		map.visit(g,41)
		return
	map.visit(g,40,true)
	var v = g.north.sunline
	var line = v.line
	if route==0: return
	if route<=2:
		v.wire.post.enter(g)
		if route==1 and not s.Post.Music.playing(s): v.wire.post.bells.opened = false
		return
	if route==3:
		line.enter(v,g,i==11)
		line.scores = false
		return
	var d = line.bridge
	d.enter(line,v,g)
	if route>=5: d.freight.enter(g)
	if route>=6: d.freight.banner.enter(g)
	if route>=7:
		var missing := unfinished(g) if i==12 else []
		d.freight.banner.song.entry(g,missing[0] if missing else -1)
	if route>=8 and i!=12:
		line.enter(v,g,true)
		line.parade.enter()
		if i==9:
			line.parade.watch.inside = true
			if s.Beacons.Chimes.open(s) and not s.Beacons.Signals.active(s):
				line.parade.watch.chimes.visit(g,s.fleet.beacons.get("dial",0))
			elif s.Beacons.active(s) or s.Beacons.Signals.active(s): g.north.view_rail(g,-13)
		elif i>=13 and not s.Parade.trial(s):
			var canon := i==14
			line.parade.canon = canon
			var records: Array = s.fleet.procession.get("canon_records" if canon else "records",[])
			for n in s.Parade.TRIOS:
				if records.is_empty() or records[n]<0. or s.Parade.medal(records[n])<3:
					line.parade.trio = n
					break

static func draw(h,hover: int) -> String:
	var g = h.game
	var s = g.state
	var can := unlocked(s)
	var done := progress(s)
	var target := current(s)
	var ink := Color("435e70")
	for i in range(1,10):
		var a := box(i-1).get_center()
		var b := box(i).get_center()
		h.draw_line(a,b,ink,8.,true)
		var shade: Color = h.MINT if can[i] else ink
		h.draw_line(a,b,h.INK,3.,true)
		var arrow := a.lerp(b,.5)
		var dir := a.direction_to(b)
		var edge := dir.orthogonal()*5.
		h.draw_polyline(PackedVector2Array([arrow-dir*3.+edge,arrow+dir*3.,arrow-dir*3.-edge]),shade,3.,true)
	for i in 10:
		var p := box(i).position
		var active: bool = hover==BASE+i
		var color: Color = h.GOLD if target==i else h.MINT if can[i] else h.FAINT
		h.panel(p.x,p.y,215,158,h.PANEL if active else h.INK,h.WHITE if active else color if can[i] else ink,16)
		var center := p+Vector2(107,49)
		h.draw_arc(center,32.,0.,TAU,56,ink,3.,true)
		var signals_open: bool = i==9 and s.Beacons.count(s)==33
		var chimes: bool = signals_open and s.Beacons.Chimes.open(s) and not s.Beacons.Signals.active(s)
		var fraction: float = s.Beacons.Signals.count(s)/25. if signals_open else float(done[i])/TOTAL[i]
		if chimes and s.Beacons.High.Stars.Aurora.Day.inside(s): fraction = s.Beacons.High.Stars.Aurora.Day.count(s)/23.
		elif chimes and s.Beacons.High.Stars.Aurora.inside(s): fraction = (s.Beacons.High.Stars.Aurora.count(s)+1)/25.
		elif chimes and s.Beacons.High.Stars.inside(s): fraction = s.Beacons.High.Stars.count(s)/25.
		elif chimes and s.Beacons.High.inside(s): fraction = s.Beacons.High.count(s)/25.
		elif chimes: fraction = (s.Beacons.Chimes.Echo.count(s) if s.Beacons.Chimes.Echo.enabled(s) else s.Beacons.Chimes.count(s))/33.
		if fraction>0: h.draw_arc(center,32.,-PI*.5,TAU*fraction-PI*.5,56,color,4.,true)
		h.draw_texture_rect_region(SYMBOLS,Rect2(center-Vector2(23,23),Vector2(46,46)),Rect2(i*96,0,96,96),color if can[i] else h.FAINT)
		h.label(p.x,p.y+108,s.Beacons.Chimes.title(s) if chimes else "Night Signals" if signals_open else TITLES[i],19,h.WHITE if can[i] or active else h.FAINT,true,215)
		var text := "%d / %d %s"%[done[i],TOTAL[i],UNITS[i]] if can[i] else "Locked"
		if chimes: text = s.Beacons.Chimes.progress(s)
		elif signals_open:
			text = "%d / 25 links"%s.Beacons.Signals.count(s)
		if i==9 and s.Beacons.active(s):
			text = "%d lit   •   %d%% raised"%[done[i],s.Beacons.progress(s)*100.]
		h.label(p.x,p.y+137,text,16,color,false,215)
	var earned := [s.Duet.badges(s),s.Line.stars(s),33-unfinished(g).size(),medals(s,true),medals(s,true,true)]
	var totals := [g.survey.medals(s),42,33,11,11]
	for k in EXTRAS.size():
		var p := box(10+k).position
		var active: bool = hover==BASE+10+k
		var ready: bool = can[REQUIRE[k]]
		var playing := target==10+k
		h.panel(p.x,p.y,215,82,h.PANEL if active else h.INK,h.WHITE if active else h.GOLD if playing else h.EDGE,14)
		h.label(p.x,p.y+33,EXTRAS[k],18,h.WHITE if ready else h.FAINT,true,215)
		h.label(p.x,p.y+62,"%d / %d    [%d]"%[earned[k],totals[k],k+1] if ready else "Locked",16,h.MINT if ready else h.FAINT,false,215)
	if hover>=BASE:
		var i := hover-BASE
		if not can[required(i)]: return reason(s,required(i))
		if i==9 and s.Beacons.Chimes.open(s) and not s.Beacons.Signals.active(s): return "Visit "+s.Beacons.Chimes.title(s)
		if i==9 and s.Beacons.count(s)==33: return "Visit Night Signals"
		if i==9 and s.Beacons.active(s): return "Resume beacon %d   •   %d%% raised"%[done[i]+1,s.Beacons.progress(s)*100.]
		if i>=10: return HINT[i-10]
		return "Visit "+TITLES[i]
	if target<0 and not can[0]: return "Play all 112 Rain Choir scores to open Skywire   •   Duets are optional"
	if target>=13: return "Press Enter to resume "+resume_title(target)+"   •   The drive keeps turning"
	if s.Beacons.Signals.active(s):
		var d: Dictionary = s.fleet.beacons.relay
		return "Night Signals   •   Pass %d / %d   •   %s   •   Enter to resume"%[d.step+1,d.total,"Waiting for colour" if d.color<0 else "%d%% across"%(s.Beacons.Signals.progress(s)*100.)]
	if s.Beacons.active(s):
		var lens: int = s.fleet.beacons.jack.lens
		var status: String = ["Fit a lens at 35%","Jade fitted","Amber fitted"][lens]
		if s.Beacons.ready(s): status = "Ready for a lens"
		return "Beacon %d   •   %d%% raised   •   %s   •   Enter to resume"%[done[9]+1,s.Beacons.progress(s)*100.,status]
	return "Select a route   •   Optional challenges below   •   9 to return"
