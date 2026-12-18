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
]

var choosing := false
var pick := 0
var active := -1
var initial := ""
var press

func load_start(survey,index: int):
	if index<0 or index>=STARTS.size(): return null
	var entry: Array = STARTS[index]
	var cfg := ConfigFile.new()
	if cfg.load("res://playtests/%s.cfg"%entry[1])!=OK: return null
	var s := preload("res://kingdom.gd").new()
	s.restore_config(cfg,0.)
	if not survey.access(s)[entry[0]]: return null
	return s

func site() -> int:
	return STARTS[active][0]

func progress(g) -> String:
	return g.survey.progress(g.state,site())

func draw(h):
	var survey = h.game.survey
	h.panel(184,61,912,678,h.INK,h.EDGE,22)
	h.label(184,119,"Chapter playtest",34,h.GOLD,true,912)
	h.label(184,153,"Times show when an active run reaches each place. Your own save stays safe.",16,h.FAINT,false,912)
	for i in STARTS.size():
		var entry: Array = STARTS[i]
		var x := 220+284*(i%3)
		var y := 174+75*(i/3)
		var lit := i==pick
		h.panel(x,y,272,66,h.PANEL,h.MINT if lit else h.EDGE,13,"chapter_"+str(i))
		h.label(x+18,y+28,survey.PLACE[entry[0]],21,h.MINT if lit else h.WHITE,true)
		h.label(x+18,y+52,entry[2]+("   •   Optional" if entry[0]==41 else ""),16,h.FAINT)
	h.label(184,588,STARTS[pick][3],19,h.WHITE,false,912)
	h.label(184,619,"Temporary session   •   Test progress disappears on exit",15,h.FAINT,false,912)
	h.panel(220,651,162,54,h.PANEL,h.EDGE,14,"back")
	h.label(220,685,"Back",18,h.WHITE,false,162)
	h.panel(765,651,295,54,h.GOLD,h.GOLD,14,"begin")
	h.label(765,685,"Start here",19,h.INK,false,295)
