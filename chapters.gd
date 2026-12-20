extends RefCounted

# Survey destination, fixture name, approximate elapsed time on the active route, task.
const STARTS := [
	[1,"north","16m","Drag the Sun to Dawn Gate and light the beacon."],
	[2,"indexing","31m","Drag a coloured blank to a gear to cut the first cam plate."],
	[4,"glass","53m","Drag a saved score to a teal socket to fire the first ring."],
	[12,"atlas","1h 30m","Select a moon and pull the sun to align your first chart."],
	[16,"delta","2h 29m","Drag from the teal inlet to a site, then fit a gear pair."],
	[21,"orchard","4h 08m","Match a tree to its climate and drag it to a gold socket."],
	[24,"rain","6h 10m","Fit gears between the pumps and water the first beds."],
	[25,"highlift","6h 54m","Drag a carrier to the gold tray and balance the first lift."],
	[27,"optics","8h 12m","Drag glass to a spindle to grind the first lens."],
	[33,"hours","10h 04m","Fit a gear pair and pull the hub to a departure hour."],
	[37,"eastworks","11h 10m","Drag from a turning gear through the next sockets."],
	[38,"twinfalls","11h 58m","Fit two gear pairs and pull the handle to fill a basin."],
	[39,"canopy","12h 48m","Trace a path from Pump through every Dew stop to Bloom."],
	[40,"score","13h 20m","Slide the rows to match each beat and play a score."],
	[41,"duet","13h 49m","Drag along a channel and earn a medal with two pumps."],
	[41,"charter","After Duets","Protect all 28 pumps with as few teal links as possible."],
	[40,"post","13h 58m","Pack numbered roofs on one line, then tap W or E to send."],
	[40,"skybells","After Night Post","Choose a start beat and tap ringed bells, then their winch."],
	[40,"encore","After Sky Bells","Choose Prelude, select phrases A to D and lift them to link their bells."],
	[40,"crown_line","After Sky Bells","Pull the ring left, down or right to choose gears. Match the beacon on the third shaft."],
	[40,"skybridge","15h 25m","Match the two rim speeds. Drag from the gold ring to the teal ring to haul the deck."],
	[40,"lantern_freight","15h 47m","Drag a car to the gold ring. Book the next crossing while your cargo travels."],
	[40,"banner","16h 19m","Tap keys to match the target. Pull the gold spindle to the teal one."],
	[40,"songlines","16h 59m","Trace the diamonds from left to right. Finish on the gold Play spindle."],
]

var choosing := false
var pick := 0
var active := -1
var initial := ""
var preset := ""
var press

func load_start(survey,index: int,archive := false):
	if index<0 or index>=STARTS.size(): return null
	var entry: Array = STARTS[index]
	var cfg := ConfigFile.new()
	if archive and entry[1]!="songlines": return null
	var file: String = "chorus_archive" if archive else "encore" if entry[1]=="crown_line" else entry[1]
	if cfg.load("res://playtests/%s.cfg"%file)!=OK: return null
	var s := preload("res://kingdom.gd").new()
	s.restore_config(cfg,0.)
	if not survey.access(s)[entry[0]]: return null
	return s

func sunburst_start(survey,index: int):
	if index not in range(STARTS.size()) or STARTS[index][1]!="eastworks": return null
	var s = load_start(survey,index)
	if not s or s.Mosaic.count(s)!=48 or s.Rail.active(s): return null
	# Keep the installed railway, unwind the completed glass deliveries.
	var w: Dictionary = s.fleet.rail
	for plan in s.fleet.mosaic.log: w.reward -= s.Mosaic.bonus(plan)
	w.reward -= 6*s.fleet.mosaic.get("crowns",[]).size()
	w.laps -= s.Mosaic.SIZE
	s.fleet.erase("mosaic")
	return s

func unison_start(survey,index: int):
	var s = load_start(survey,index,true)
	if not s: return null
	# Advance only the temporary chapter through real crossings. Alternate
	# direction by avenue to exercise both sides of the installed belts.
	for wave in 33:
		if s.Parade.count(s)==33: return s
		for row in s.Parade.ROWS:
			while s.Parade.ready(s,row):
				if not s.Parade.send(s,row,bool(row%2)): return null
		s.advance(120.)
	return null

func signals_start(survey,index: int):
	var s = unison_start(survey,index)
	if not s: return null
	for row in 8:
		for k in s.Parade.length_of(row):
			if not s.Beacons.start(s,row): return null
			for tick in 60:
				if s.Beacons.ready(s): break
				s.advance(1.)
			if not s.Beacons.fit(s,1+k%2): return null
			s.advance(90.)
	return s if s.Beacons.count(s)==33 else null

# Leave room for improvement on each span by waiting for the lamp
# before assigning its next colour. Use the normal simulation and payouts.
func replay_start(survey,index: int):
	var s = signals_start(survey,index)
	if not s: return null
	var signals = s.Beacons.Signals
	for row in 8:
		while signals.next(s,row)>=0:
			if not signals.begin(s,row,0): return null
			var d: Dictionary = s.fleet.beacons.relay
			for k in range(1,d.total):
				s.advance(60.)
				if not signals.pick(s,k,1 if signals.allowed(d,k,1) else 2): return null
			s.advance(60.)
	return s if signals.count(s)==signals.SIZE else null

func echo_start(survey,index: int):
	var s = replay_start(survey,index)
	if not s: return null
	var d = s.Beacons.Chimes
	for i in d.SIZE:
		if not d.edit(s,i): return null
		var tune: Array = d.score(i)
		var shift: int = d.request(i)-tune[d.anchor(i)] if i>=4 else 2
		for k in tune.size():
			if not d.put(s,i,k,tune[k]+shift): return null
		if not d.play(s,i): return null
		s.advance(60.)
	return s if d.Echo.prepare(s,0) else null

func high_start(survey,index: int):
	var s = echo_start(survey,index)
	if not s: return null
	var d = s.Beacons.Chimes
	for i in d.SIZE:
		if not d.Echo.prepare(s,i): return null
		for j in d.slots(i)/2:
			if not d.Echo.fit(s,i,j,j): return null
		if not d.play(s,i): return null
		s.advance(60.)
	return s if s.Beacons.High.enter(s,0) else null

func starfall_start(survey,index: int):
	var s = high_start(survey,index)
	if not s: return null
	var high = s.Beacons.High
	for i in high.SIZE:
		if not high.enter(s,i): return null
		var prior: int = high.level(s,i)
		for j in 6:
			var step := clampi(high.target(s,i,j|1)-prior,-1,1)
			if not high.put(s,i,j,step+1): return null
			prior += step
		if not high.engage(s,i): return null
		s.advance(60.)
	return s if high.Stars.enter(s) else null

func high_noon_start(survey,index: int):
	var s = daybreak_start(survey,index)
	if not s: return null
	var day = s.Beacons.High.Stars.Aurora.Day
	for i in day.SIZE:
		var pairs: Array = day.plan(s).pairs
		var best := INF
		var meet := 1
		for j in pairs.size():
			var turns := maxf(pairs[j].x,pairs[j].y)
			if turns<best:
				meet = j+1
				best = turns
		if not day.choose(s,meet): return null
		var plan: Dictionary = day.plan(s)
		if not day.adjust(s,plan.offset/plan.angle,.01) or not day.start(s): return null
		s.advance_offline(90.)
	return s if day.Noon.select(s,0) else null

func daybreak_start(survey,index: int):
	var s = aurora_start(survey,index)
	if not s: return null
	var a = s.Beacons.High.Stars.Aurora
	var routes := [
		[0,1],[0,1,2],[0,1,2,3],[0,1,2,3,7],
		[1,2,3,7,6],[3,2,6,5],[2,1,5,4],[2,1,5,4,8],
		[4,5,9],[6,5,4,8,9,10],[10,9,5,6,7,11],[5,1,2,6,10,11,15],
		[6,2,3,7,11,10,14],[11,15,14,10,9,13],[10,6,7,11,15,14,13,12],[5,6,2,1,0,4,8,12,16],
		[14,15,11,7,6,10,9,13,17],[13,12,8,4,5,9,10,14,18],[12,8,9,13,14,10,11,15,19],[9,8,12,13,14,15,19,18,21],
		[5,4,8,9,13,12,16,17,20],[4,8,12,16,17,18,21,20,22],[13,9,8,12,16,17,20,22,23],[23,21,18,14,13,17,20,22,24]]
	for path in routes:
		for k in path.slice(1):
			if not a.extend(s,k): return null
		if not a.start(s): return null
		s.advance(90.)
	return s if a.Day.enter(s) else null

func aurora_start(survey,index: int):
	var s = starfall_start(survey,index)
	if not s: return null
	var sky = s.Beacons.High.Stars
	for i in sky.SIZE:
		if not sky.enter(s): return null
		var d: Dictionary = s.fleet.beacons.high.sky
		var fixed: int = sky.fixed(i)
		if fixed>=0:
			for k in sky.choices(i):
				if sky.select(s,k) and sky.aligned(d,i,fixed): break
		for j in 5:
			if j!=fixed and not sky.set_hand(s,j,sky.star(i,j)-sky.travel(d,j)): return null
		if not sky.start(s): return null
		s.advance(60.)
	return s if sky.Aurora.enter(s) else null

func site() -> int:
	if preset=="sunburst": return 36
	return STARTS[active][0]

func charter() -> bool:
	return active>=0 and STARTS[active][1]=="charter"

func songlines() -> bool:
	return active>=0 and STARTS[active][1]=="songlines"

func banner() -> bool:
	return active>=0 and STARTS[active][1]=="banner"

func lantern() -> bool:
	return active>=0 and STARTS[active][1]=="lantern_freight"

func skybridge() -> bool:
	return active>=0 and STARTS[active][1]=="skybridge"

func line() -> bool:
	return active>=0 and STARTS[active][1]=="crown_line"

func postal() -> bool:
	return active>=0 and STARTS[active][1] in ["post","skybells","encore"]

func title(g) -> String:
	if songlines():
		if g.north.sunline.line.parade.watch.chimes.inside: return g.state.Beacons.Chimes.title(g.state)
		if preset=="replays": return "Signal replays"
		if preset=="signals": return "Night Signals"
		if preset=="firewatch": return "Firewatch"
		if preset=="canon": return "Canon"
		return "Unison" if g.state.Parade.count(g.state)==33 else "Songlines"
	if banner(): return "Banner Looms"
	if lantern(): return "Lantern Freight"
	if skybridge(): return "Skybridges"
	if line(): return "Crown Line"
	if postal() and STARTS[active][1]=="encore": return "Encore"
	if postal(): return "Sky Bells" if STARTS[active][1]=="skybells" else "Night Post"
	return "Crown Charter" if charter() else g.survey.PLACE[site()]

func progress(g) -> String:
	if songlines():
		if g.state.Parade.count(g.state)==33:
			if g.north.sunline.line.parade.watch.chimes.inside: return g.state.Beacons.Chimes.progress(g.state)
			if g.state.Beacons.count(g.state)==33: return "%d / 25 links"%g.state.Beacons.Signals.count(g.state)
			if preset=="firewatch": return "%d / 33 beacons"%g.state.Beacons.count(g.state)
			var won: int = g.survey.Routes.medals(g.state,false,preset=="canon")
			return "%d / 11 medals"%won
		if g.state.Parade.count(g.state)>0: return "%d / 33 streets"%g.state.Parade.count(g.state)
		return "%d / 99 voices"%g.state.Song.count(g.state)
	if banner(): return "%d / 132 bands"%g.state.Banner.count(g.state)
	if lantern(): return "%d / 99 deliveries"%g.state.Lantern.count(g.state)
	if skybridge(): return "%d / 66 hauls"%g.state.Skybridge.count(g.state)
	if line(): return "%d / 126 pairs"%g.state.Line.count(g.state)
	if postal() and STARTS[active][1]=="encore":
		var improved := 0
		for trips in g.state.fleet.post.records.values(): improved += int(trips<26)
		return "%d / 3 improved"%improved
	if postal() and STARTS[active][1]=="skybells": return "%d / 78 bells"%g.state.Post.Music.count(g.state)
	if postal(): return "%d / 78 deliveries"%g.state.Post.count(g.state)
	if charter():
		var s = g.state
		var plan := s.Duet.Charter.signed_plan(s) as Array
		if s.Duet.Charter.crowned(s): return "Crown earned"
		var matched := 0
		if plan:
			for id in s.fleet.duet.settings:
				if s.Duet.mode(s,id)==int(id not in plan): matched += 1
		return "%d / %d links"%[matched,s.Duet.count(s)]
	return g.survey.progress(g.state,site())

func draw(h):
	var survey = h.game.survey
	h.panel(184,61,912,678,h.INK,h.EDGE,22)
	h.label(184,119,"Chapter playtest",34,h.GOLD,true,912)
	h.label(184,153,"Times show when an active run reaches each place. Your own save stays safe.",16,h.FAINT,false,912)
	for i in STARTS.size():
		var entry: Array = STARTS[i]
		var x := 216+215*(i%4)
		var y := 168+66*(i/4)
		var lit := i==pick
		h.panel(x,y,203,60,h.PANEL,h.MINT if lit else h.EDGE,13,"chapter_"+str(i))
		h.label(x+13,y+24,"Songlines" if entry[1]=="songlines" else "Banner Looms" if entry[1]=="banner" else "Lantern Freight" if entry[1]=="lantern_freight" else "Skybridges" if entry[1]=="skybridge" else "Crown Line" if entry[1]=="crown_line" else "Encore" if entry[1]=="encore" else "Sky Bells" if entry[1]=="skybells" else "Night Post" if entry[1]=="post" else "Crown Charter" if entry[1]=="charter" else survey.PLACE[entry[0]],18,h.MINT if lit else h.WHITE,true)
		h.label(x+13,y+47,entry[2]+("   •   Optional" if entry[0]==41 or entry[1]=="encore" else ""),14,h.FAINT)
	h.label(184,588,STARTS[pick][3],19,h.WHITE,false,912)
	var late: bool = STARTS[pick][1]=="songlines"
	if late:
		var actions := ["archive","firewatch","signals","replays","unison","canon","echoes","high","starfall","aurora","daybreak","high_noon"]
		var names := ["Choruses","Firewatch","Signals","Replays","Unison","Canon","Echoes","High Line","Starfall","Aurora","Daybreak","High Noon"]
		for k in actions.size():
			var x := 213+120*(k%6)
			var y := 605+57*(k/6)
			var ink = h.MINT if k<3 else h.GOLD
			h.panel(x,y,114,49,h.PANEL,ink,12,actions[k])
			h.label(x,y+31,names[k],16,ink,false,114)
		h.panel(938,605,122,49,h.PANEL,h.EDGE,12,"back")
		h.label(938,636,"Back",17,h.WHITE,false,122)
	else:
		h.label(184,619,"Temporary session   •   Test progress disappears on exit",15,h.FAINT,false,912)
		h.panel(220,651,162,54,h.PANEL,h.EDGE,14,"back")
		h.label(220,685,"Back",18,h.WHITE,false,162)
	if STARTS[pick][1]=="eastworks":
		h.panel(422,651,303,54,h.PANEL,h.MINT,14,"sunburst")
		h.label(422,685,"Previous chapter   •   Sunburst",17,h.MINT,false,303)
	var start := 938 if late else 765
	h.panel(start,662 if late else 651,1060-start,49 if late else 54,h.GOLD,h.GOLD,14,"begin")
	h.label(start,693 if late else 685,"Start here",19,h.INK,false,1060-start)
