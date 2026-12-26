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
	"Confluence","Belfry","Celestial engraver","North Causeway","Crown Weir",
	"Kingdom Clocks","Grand Chime","Sunline","Sunburst","Eastworks",
	"Twinfalls","Hanging Gardens","Rain Choir","Duets"]
const AREA := ["Clockhaven","Silk Coast","Garden quarter","Gale Reach","Saltglass Delta","Opal Orchard","Highlift","Crown Weir","Clocks & rail","Upper city"]
const FIRST := [0,4,8,12,16,20,24,28,33,37]
const SKY := 33
const Routes = preload("res://route_survey.gd")
const TABS := [Rect2(448,562,208,47),Rect2(666,562,209,47),Rect2(885,562,208,47)]
const TABS_TEXT := ["Kingdom map","Clocks & rail","Upper city"]
const PREV := Rect2(1117,562,52,47)
const FORWARD := Rect2(1179,562,52,47)
const AIM := [Vector2(79,137),Vector2(145,220),Vector2(217,251),Vector2(282,173),Vector2(401,121),Vector2(521,146),Vector2(629,202),Vector2(814,182)]
const TITLE_X := [132,156,324,375,542,593,774,1048]
const TITLE_Y := [144,520,144,520,144,520,144,520]
const EDGE := [100,111,114,117,120,123,128,184,201,215,226,232,248,257,328,355,
	421,443,466,502,522,544,566,593,619,652,681,715,730,744,760,834,960]
const NEED := ["","Light the Eternal Sun","Finish the four Crown quadrants","Build all twelve relay tiers",
	"Play all eight movements","Assign all sixteen rings","Weave all twelve silks","Fit twelve airship parts",
	"Build twelve Skyway spans","Mount six dials","Grow eighteen flowers","Fill all eighteen cells",
	"Light twelve lanterns","Chart twenty-four stars","Complete the eighteen North Locks lifts","Raise eighteen wind towers",
	"Play eighteen chords","Restore thirty-six Delta stations","Light twelve fjord beacons","Finish twenty-four heliograph plates",
	"Complete sixty crane lifts","Fire sixty furnaces","Grow seventy-two trees","Weave thirty-six tapestries",
	"Set seventy-two stars","Water all 180 beds","Make thirty Highlift deliveries","Finish Highlift and all ninety Crossdrive pairs",
	"Polish sixty lenses","Complete all twenty-five links","Finish fifty-five voices","Engrave fifteen curves","Raise sixty arches",
	"Finish all thirty-two floodgates","Set all thirty-six clock signals","Play all twenty-four chimes",
	"Deliver all ninety-six floors","Complete all forty-eight rays","Connect all forty streets",
	"Fill all 140 basins","Plant all 112 gardens","Play all 112 Rain Choir scores"]
const CLOSE := Rect2(1081,33,153,45)
const NEXT := Rect2(845,33,222,45)
const MAP := Rect2(40,129,1200,384)
var opened := false
var page := 0
var region := 0
var medal_total := 0

var down := -1
var start := Vector2.ZERO
var art: Texture2D
var dormant: Texture2D
var note := ""
var pointer := Vector2(-1,-1)

func medals(s) -> int:
	# Once Rain Choir is complete the set of aqueducts is immutable.
	# Opening the map resets this cache for a different era or save.
	if medal_total==0 and s.Duet.open(s):
		medal_total = 2*s.Duet.links(s).size()
	return medal_total

func count(page_id: int) -> int:
	return (FIRST[page_id+1] if page_id+1<FIRST.size() else PLACE.size())-FIRST[page_id]

func page_for(i: int) -> int:
	return FIRST.bsearch(i,false)-1

func browse(to: int):
	page = posmod(to,FIRST.size()+1)
	if page<8: region = page
	note = ""

func access(s) -> Array:
	return [true,s.complete(5),s.North.ring_complete(s),s.Rounds.available(s),
		s.movements==8,s.Silk.accessible(s),s.Air.open(s),s.Skyway.ready(s),
		s.Rose.open(s),s.Water.open(s),s.Honey.open(s),s.Honey.count(s)==18,
		s.Stars.open(s),s.Ice.open(s),s.Wind.open(s),s.Organ.open(s),
		s.Delta.open(s),s.Prism.open(s),s.Helio.open(s),s.Rime.open(s),
		s.Ember.visitable(s),s.Orchard.open(s),s.Weave.open(s),s.Dial.open(s),
		s.Rain.open(s),s.Ballast.open(s),s.Cross.open(s),s.Optics.open(s),
		s.Sync.open(s),s.Peal.open(s),s.Etch.open(s),s.Road.open(s),s.Weir.open(s),
		s.Hours.open(s),s.Chorus.open(s),s.Rail.open(s),s.Rail.count(s)==s.Rail.SIZE,
		s.East.open(s),s.Falls.open(s),s.Canopy.open(s),s.Score.open(s),s.Duet.open(s)]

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
		5: return "Fit the first pairs" if s.Silk.accessible(s) and not s.Silk.open(s) else "%d / 12 silks"%s.Silk.count(s)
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
		33: return "%d / 36 signals"%s.Hours.count(s)
		34: return "%d / 24 scores"%s.Chorus.count(s)
		35: return "%d / 96 floors"%s.Rail.count(s)
		36: return "%d / 48 rays"%s.Mosaic.count(s)
		37: return "%d / 40 streets"%s.East.count(s)
		38: return "%d / 140 basins"%s.Falls.count(s)
		39: return "%d / 112 gardens"%s.Canopy.count(s)
		40: return "%d / 112 scores"%s.Score.count(s)
		41: return "%d / %d medals"%[s.Duet.badges(s),medals(s)]
	return ""

# The latest unlocked workshop can just be a preview. Follow the
# prerequisite that still needs the player, leaving both cards usable.
func recommended(s,can: Array) -> int:
	var site := can.rfind(true)
	if site==5 and not s.Silk.open(s): return 4
	if site==26:
		var action: String = s.Ballast.next_action(s)
		if action in ["Restart drive","Start tower","Resume lift","Stage ore"]: return 25
		if s.Cross.active(s) and action in ["Send ahead","Pour water","Reserve water"]: return 25
		if not s.Cross.ready(s) and action!="Delivered": return 25
	if site==27 and s.Optics.preparing(s) and not s.Ballast.active(s): return 25
	return site

const WORK := [
	"", "", "Hold a coloured blank on a cutter", "Set the voices on the musical clock",
	"Drag a saved score to a teal socket", "Fit pairs to the three numbered shafts",
	"Drag a spool to a dock", "Fit wheels to raise the next span",
	"Match the dial’s petals and throw", "Connect a numbered pump to a bed",
	"Trace a flight through the marked flowers", "Match the flower counts on each cell",
	"Drag a moon to a numbered stop", "Start at the outlined mill and route heat",
	"Fit the gear pairs to the tower", "Drag a stop to a lit instrument wheel",
	"Route the inlet to a site and fit a pair", "Fit glass to the matching port",
	"Turn mirrors to aim the beam", "Balance the crane and raise a load",
	"Drag a gear pair to the gold socket", "Match a tree to its climate",
	"Thread the bobbins and weave the bands", "Seat the next star on its dial",
	"Connect the pumps and water the beds", "Drag a carrier to the gold tray",
	"Match the ratio with three gear pairs", "Drag a lens to a spindle",
	"Link the galleries at the gold hubs", "Match the gallery drive at 1×",
	"Match the curve and engrave a plate", "Fit a pair to the gold hub",
	"Join a lane to the centre and fit the weight", "Fit a pair and turn to the departure hour",
	"Swap gears between the clocks", "Deliver materials to matching stations",
	"Complete the rays of the Sunburst", "Trace a path from a turning gear",
	"Fit two pairs and pull the pump handle", "Trace Pump through Dew to Bloom",
	"Slide the rows to match all eight beats", "Match the pins on the paired cylinders"]
const ROUTE_WORK := [
	"Drag a winch to a neighbouring roof", "Pack roofs on a line and send it",
	"Choose a beat and ring the marked bells", "Set the gears to match the beacon",
	"Match rim speeds and haul the deck", "Drag a car to the gold ring",
	"Match the pattern and pull the spindle", "Trace the diamonds to the Play spindle",
	"Join the streets in procession", "Raise the watch and light the beacons"]

var organ_rates := {}
var delta_guild := -1
var delta_routes := {}

func delta_link(s) -> Dictionary:
	if s.Delta.active(s) and not s.Delta.ready_to_queue(s):
		# Once the gates run on their own, use the approach to the first
		# inlet for planning. Leave a queued mould ready for twin flow.
		if not s.Delta.gates(s) or s.Delta.trained(s)<3 or s.Delta.progress(s)>=.15 or s.fleet.delta.queue.size()!=1: return {}
	return s.Delta.branch(s,delta_guild,delta_routes)

func link_advice(s,link: Dictionary) -> Array:
	var rank: int = link.rank
	var perk: String = ["−11% pump load","−10% turns","+1 queue slot"][rank]
	var reward := "%d/3 for %s"%[link.step,perk] if link.level<3 else "Guild fully staffed"
	if link.step==3 and link.level<3: reward = "Train crew for "+perk
	if s.Delta.level(s,rank)>0:
		return ["Drag the "+s.Delta.WORKS[rank]+" card to gold",reward]
	return ["Drag teal to gold for a "+s.Delta.WORKS[rank],reward]

# Title, explanation and camera target. Connections need both endpoints in
# view, so only single-machine work takes the player into close-up.
const North = preload("res://north.gd")
const CITY_LIFT := -2

func north_task(s) -> Array:
	var i := North.resume_site(s)
	var first := "Enter, then " if opened else ""
	if s.north[9]==3: return crown_task(s)
	if s.north_site>=0:
		var stage: String = North.STAGES[s.north[i]].to_lower()
		var job: String = North.NAMES[i]+" "+stage
		if not s.couplings[4]: return [first+"1 to reconnect the drive",job+"   •   Disconnected",i]
		var shift := North.recovery(s)
		if shift!=North.Shift.NONE:
			var capacity: float = s.shaft_capacity(s.drive)/s.gearing(s.couplings[4])
			return [first+North.ACTIONS[shift],"%s   •   %.1f N·m available, %.1f needed"%[job,capacity,North.force(s,i)],i]
		if s.north_left<=0:
			if s.north_delivery>=0 and not s.delivered(s.north_delivery):
				return [job+" queued","Waiting for freight from "+North.NAMES[s.north_delivery],i]
			return [job+" queued","Starts automatically   •   %d more brass"%maxi(0,ceili(North.price(s,i)-s.brass)),i]
		var help := "The drive is aligning the teeth"
		if North.can_push(s):
			var rim: bool = s.north[i]==2
			var brass: bool = i==0 and s.north[i]==0
			var direction := North.direction_at(i) if brass else -North.direction_at(i)
			help = ("Turn the rim " if rim else "Turn brass " if brass else "Turn copper ")+("clockwise" if direction>0 else "counterclockwise")
		if s.latched_slot: help = "Next stroke queued"
		return [job+"   •   %d%%"%int(100*North.fraction(s,i)),help,i]
	if not s.jobs.is_empty() or s.planned_job()>=0:
		return ["Finish the city lift first","Return to Clockhaven to free the drive",CITY_LIFT]
	if i<0:
		if s.north.count(3)==1: return ["Drag Dawn Gate to the Forge or Mint","Forge adds torque   •   Mint earns more brass per turn",-1]
		var paths := PackedStringArray()
		for child in range(1,9):
			if North.ready(s,child): paths.append(North.NAMES[North.PARENT[child]]+" → "+North.NAMES[child])
		return ["Drag from a lit beacon   •   %d / 9 lit"%s.north.count(3),"   •   ".join(paths.slice(0,2)),-1]
	var cost := "%d brass"%North.price(s,i)
	if s.north[i]==0:
		if i==0: return ["Drag the Sun to Dawn Gate",cost+"   •   Connect Northreach to the city",-1]
		return ["Drag Dawn Gate to the Crown",cost+"   •   Complete the tenth beacon",-1]
	if s.north[i]==1: return ["Slide right to raise "+North.NAMES[i],cost+"   •   Mount the beacon next",i]
	return ["Pull up to light "+North.NAMES[i],cost+"   •   "+North.reward(s,i),i]

func crown_task(s) -> Array:
	if not s.couplings[4]: return [("Enter, then " if opened else "")+"1 to reconnect the drive","The Crown needs the Sun shaft",9]
	var pending := []
	var cutting := -1
	var saving := -1
	for press in North.PRESSES:
		if s.quadrants.has(press): continue
		if not s.die_orders.has(press):
			pending.append(press)
			continue
		var target: int = 2*press+1-s.die_orders[press].source
		if not North.can_route(s,target):
			cutting = press
			continue
		var cost: int = North.QUADRANT_COST[North.PRESSES.find(press)]
		if s.brass>=cost:
			return ["Drag the %s gear to the Crown"%North.NAMES[target],"%d brass   •   Keep both tools and fit six leaves"%cost,-1]
		if saving<0: saving = press
	for press in pending:
		if North.paired(s,press):
			return ["Drag between %s and %s gears"%[North.NAMES[press],North.NAMES[press+1]],"The second gear will feed the Crown",-1]
	for press in pending:
		var count := North.primed(s,press)
		if count<North.valves(press):
			return [North.NAMES[press]+"   •   Drag crank to valve","Release on teal   •   %d / %d primed   •   +%.2f N·m at hub"%[count,North.valves(press),North.valve_gain(s)],press]
		var table: int = press+1
		return [North.NAMES[table]+"   •   Follow a gold blank","%d / %d polished   •   +%.2f brass per turn"%[North.finished(s,table),North.PLAN[table][3],North.station_gain(s,table)],table]
	if saving>=0:
		var cost: int = North.QUADRANT_COST[North.PRESSES.find(saving)]
		return ["Save %d more brass for the Crown"%ceili(cost-s.brass),"Route the double-ringed gear when ready",-1]
	if cutting>=0:
		return ["Cutting tools   •   %d%%"%int(100*North.die_progress(s,cutting)),"The second gear will feed the Crown",-1]
	for press in North.PRESSES:
		if North.ready_leaf(s,press)>=0: return ["Drag the gold pin to the teal reader","Fit a leaf by hand to speed up the Crown",9]
	return ["Fit the Crown ring","Watch for a gold pin   •   Opens the Crown mill",9]

func mill_task(s) -> Array:
	var n := North.Index.done(s)
	var plate := "Plate %d   •   %d / 6   •   "%[1+n/6,n%6]
	var job := North.Index.active(s)
	var action := "Enter, then " if opened else ""
	if not s.couplings[4]: return [action+"1 to reconnect the mill",plate+"The shaft is disconnected"]
	if job:
		if North.Index.swarf(s):
			return ["Drag steel to teal or gold",plate+"Clear 35% load or sell chips for 50k"]
		if North.Index.ready(s,North.Index.fast_idle(job)):
			return ["Drag a teal cup to the cutting hub",plate+"Oil cuts the load by 45%"]
		var shift := North.required_shift(s,job.load)
		if shift!=North.Shift.NONE: return [action+North.ACTIONS[shift],plate+"Cutting load exceeds steady torque"]
		if North.Index.adjustable(s) and North.Index.seconds(s,job,North.Index.factor(job))<North.Index.seconds(s,job,1.):
			return ["Tap the hub for "+("fine" if job.get("coarse",false) else "coarse")+" feed",plate+"Finish this cut sooner"]
	var reward: String = ["Reuse oil on the same cutter","Share oil across the same alloy","Queue two blanks behind a cut","Pair presses with tables for automatic cams"][n/6]
	if not North.Index.room(s):
		return ["Cutting %s   •   %d%%"%[North.Index.MATERIAL[North.Index.material(n,job.pin)],int(North.Index.progress(s,job)*100)],plate+reward]
	var cheapest: int = North.Index.COST.max()
	for pin in 6:
		if not North.Index.used(s,pin): cheapest = mini(cheapest,North.Index.COST[North.Index.material(n,pin)])
	if s.brass<cheapest: return ["Save %d more brass for a blank"%ceili(cheapest-s.brass),plate+reward]
	return ["Drag another blank to queue a cut" if job else "Drag a coloured blank to a numbered cutter",plate+reward]

func goal(s,site: int,route: int) -> Array:
	if route>=0:
		if route==4 and s.Skybridge.can_book(s):
			if s.Skybridge.booked(s): return ["Return reserved   •   +12 trade","Tap the right drum to cancel before arrival"]
			if s.brass>=s.Skybridge.COST: return ["Pull the right drum to the left","160M to loop back with the same pair"]
		if route>=13: return [Routes.HINT[route-10],"Optional   •   Earn a gold medal"]
		if route==9 and s.Beacons.count(s)==33:
			if s.Beacons.Chimes.open(s) and not s.Beacons.Signals.active(s):
				return [s.Beacons.Chimes.title(s),s.Beacons.Chimes.progress(s)]
			return ["Link the night signals","Open the Dawn Carillon"]
		var next: String = Routes.TITLES[route+1] if route<9 else "Night Signals"
		return [ROUTE_WORK[route],"%d / %d %s   •   Opens %s"%[Routes.progress(s)[route],Routes.TOTAL[route],Routes.UNITS[route],next]]
	if site==0:
		if not s.levels[0]:
			if s.jobs.has(0): return ["Help the Gearmill rise","Finish the lift for automatic power"]
			if s.brass>=s.cost(0): return ["Drag copper into the toothed socket","The Gearmill earns brass automatically"]
			return ["Turn the brass wheel clockwise","Earn %d brass for your first Gearmill"%s.cost(0)]
		return [s.next_goal(),"Light the Eternal Sun to reach Northreach"]
	if site==1: return north_task(s).slice(0,2)
	if site==41: return [WORK[site],progress(s,site)+"   •   Optional Duet medals"]
	var work: String = WORK[site]
	var next: String = PLACE[site+1]
	if site==2:
		if s.North.Index.done(s)<24: return mill_task(s)
		elif not s.North.Relay.unlocked(s):
			work = "Pair a gold press with a teal table"
			next = "Freight relays"
		else: work = "Fit the freight relays"
	if site==5 and s.Silk.can_balance(s):
		return ["Drag the weight to the fastest reel","Halve its tension until handoff"]
	if site==5 and s.Silk.can_thread(s):
		var when := "now" if s.Silk.can_lace(s) else "after one wrap"
		return ["Drag through the top reels 1, 2 and 3","Release on 3 for 60% less tension "+when]
	if site==5 and s.Silk.open(s) and s.Silk.editable(s) and not s.Silk.fault(s.silk.size(),s.Silk.speed(s.shuttle)):
		return ["Clutch → shaft 1 → reels 1–3","Cut tension by 60% after one wrap"]
	if site==6:
		if not s.Air.automatic(s) and s.Air.auto_unlocked(s):
			for dock in 3:
				if s.Air.trained(s,dock) and s.Air.count(s,dock)<4:
					return ["Drag the gold clutch to Auto","Trained docks will tie their own springs"]
		var loose := 0
		for dock in 3:
			if s.Air.can_tie(s,dock): loose += 1
		if loose>1:
			return ["Pull a ship to the center","Tie %d springs and unlock Auto"%loose if not s.Air.auto_unlocked(s) else "Tie %d springs and train their crews"%loose]
		for dock in 3:
			if s.Air.can_tie(s,dock):
				var reward := "Take 70% off this load and unlock Auto" if not s.Air.auto_unlocked(s) else "Train the crew for 70% total support in Auto"
				return ["Pull ship %d to its matching pin"%(dock+1),reward]
		for dock in 3:
			if s.Air.can_stage(s,dock):
				return ["Drag silk to moving dock %d"%(dock+1),"Queue the next part while this one rises"]
	if site==7 and s.Skyway.ready(s) and s.Skyway.count(s)<12:
		if s.Skyway.can_link(s):
			return ["Drag across all three balloons","Learn the harness for future lifts" if s.Skyway.moored(s) else "Cut the towing load by 58%"]
		if s.Skyway.working(s):
			if s.Skyway.spans(s).back().mask!=7:
				return ["Sweep numbered rings to the pier","Call the trained harness" if s.Skyway.prepared(s) else "Gather ships, then link their beacons"]
			else: work = "Fit the output wheel when the pier seats"
		elif s.Skyway.spans(s).size()>s.Skyway.count(s):
			if s.Skyway.count(s)<11:
				return ["Drag an output onto the pier","Ease the next lift or earn brass every turn"]
			return ["Drag the output wheel onto the pier","Connect the next axle to the drive"]
		else:
			if s.Skyway.docked(s) and s.brass<s.Skyway.price(s,2) and s.fleet.roles.has(0):
				return ["Hold a Lift ship to preview Trade","Lower gear prices or keep a stronger tow"]
			var grip := "Linked" if s.Skyway.prepared(s) else "Tow 3"
			return ["Drag %s onto the bearing"%grip,"Launch three ships for the price of the wheel"]
	if site==9 and s.Water.open(s):
		var pair: Vector2i = s.Water.spare(s)
		if pair.x>=0:
			return ["Drag pump %d to %s"%[pair.x+1,s.Water.NAMES[pair.y]],"Share a bed for %.0f water/min total"%s.Water.tandem(s,pair.x,pair.y).z]
		for j in 3:
			if s.Water.can_bleed(s,j): return ["Vent the "+s.Water.NAMES[j]+" line","Pull the gold valve down for 54% less load"]
		var pump: int = s.Water.power_dial(s)
		if pump>=0: return ["Tap Auto on pump %d"%(pump+1),"Power the last bud with 2 more N·m"]
	if site==14 and s.Wind.active(s):
		if not s.fleet.wind.trim:
			if s.Wind.rigged(s): return ["Sail set for 10%","Wind will take 65% of the lift load"]
			return ["Drag the gold grip to the teal mark","Trim the sail to cut lift torque by 65%" if s.Wind.progress(s)>=s.Wind.SAIL_AT else "Set the sail now to catch wind at 10%"]
		if s.Wind.unlocked(s) and not s.Wind.automatic(s) and not s.Wind.can_shift(s):
			return ["Fit the hoist cam","After trimming, shift at 45% when faster"]
		if s.Wind.can_shift(s):
			var times: Vector2i = s.Wind.times(s)
			if times.y>0 and (times.x<0 or times.y<times.x):
				return ["Pull the gold grip "+("down to 1×" if s.Wind.high(s) else "up to 2×"),
					"Restart the lift" if times.x<0 else "Finish in about %ds instead of %ds"%[times.y,times.x]]
		if s.Wind.preparing(s):
			var stops: Array = s.fleet.wind.get("stops",[])
			if stops.size()<2:
				return ["Press V and drag a rotor to "+("Reed" if stops else "Bass"),"Prepare Windglass Hall while the towers rise"]
			return ["Bass and Reed ready","The final lift starts the first pump"]
		if s.fleet.wind.orders.size()>=3: return ["Three lifts engaged","Prepare pairs for the next tower"]
		work = "Fit the next train while the sail rises"
	if site==15 and s.fleet.has("organ") and s.Organ.count(s)<s.Organ.SIZE:
		var pick: Dictionary = s.Organ.suggest(s,s.Organ.waiting(s),organ_rates)
		if pick: return [pick.action,pick.effect]
	if site==15 and s.Organ.active(s):
		if not s.Honey.forecast(s,s.Honey.gear(s)).z: return ["Release a stop or choose reduction","Restore drive torque to the pumps"]
		var missing: int = s.Organ.waiting(s)
		if missing>=0: return ["Route a stop to "+s.Organ.RANK[missing],"The number gives air per turn"]
		for j in 3:
			if s.Organ.can_seat(s,j): return ["Drag the "+s.Organ.RANK[j]+" wheel to a teal pipe","Increase load relief from 18% to 30%"]
		var hint: Dictionary = s.Organ.guide(s)
		if hint: return [hint.action,hint.effect]
		var key: int = s.Organ.best_chord(s)
		if key>=0: return ["Press V and play chord %d"%(key+1),"Tune matching ranks for 18% less load"]
		for j in 3:
			if s.Organ.audible(s,j): return ["Tap the gold "+s.Organ.RANK[j]+" wheel","Reduce pump load by 18%"]
		for j in 3:
			if s.Organ.upcoming(s,j): return ["Drag a free stop to Next "+s.Organ.RANK[j],"Queue the next chord"]
		work = "Tap a gold wheel or pipe to ease the load"
	if site==16:
		var cue: Dictionary = s.Delta.cue(s)
		if cue: return [cue.action,cue.effect]
		var link := delta_link(s)
		if link: return link_advice(s,link)
	if site==16 and s.Delta.active(s):
		var hint: Array = s.Delta.cast_guide(s)
		if hint: return hint
		if s.Delta.progress(s)<.15:
			if s.Delta.gates(s) or s.fleet.delta.queue[0].has("pipe"): return ["Watch the gate on the inlet shaft","It diverts at 15% and drains at 55%"]
			return ["At 15% drag a teal hub to gold","Finish three drained sites to earn auto gates"]
		if s.Delta.salvage(s)>0: return ["Drag the gold hub to the full ring","Recover 20% and finish at half flow"]
	if site==20 and s.Ember.visitable(s) and s.Ember.count(s)<s.Ember.TOTAL: return s.Ember.advice(s)
	if site==19 and s.Rime.open(s) and s.Rime.count(s)<s.Rime.TOTAL: return s.Rime.advice(s)
	if site==18 and s.Helio.open(s) and s.Helio.count(s)<s.Helio.TOTAL: return s.Helio.advice(s)
	if site==17 and s.Prism.open(s) and s.Prism.count(s)<s.Prism.TOTAL:
		var advice: Array = s.Prism.advice(s)
		if advice: return advice
		var bed: int = s.Prism.powered_bed(s)
		if bed>=0 and not s.Prism.active(s):
			return ["Try another colour on "+s.Prism.GLASS[bed],"25% fewer turns, 35% more load"]
		if not s.Prism.active(s): return ["Drag glass to a matching bed","Hold to compare all three finish times"]
		return ["At 20% drag a beacon to glass","Sweep the rim at 45% to choose a finish"]
	if site==13:
		if s.Locks.pressure(s)>0:
			return ["Drag the gold gear to Load or Turns","Spend pressure to ease or shorten the lift"]
		if s.Locks.socket(s)>=0:
			return ["Drag the gold cam through numbered rings","Save turns now. Each lift trains its outlets"]
		if s.Locks.active(s):
			var job: Dictionary = s.fleet.ice.raising
			return ["Raising "+s.Locks.NAME[job.gate],"Route another gate while the cam turns" if not s.fleet.ice.has("waiting") and s.Locks.levels(s).count(6)<2 else "Watch trained valves shorten the lift"]
		if s.Locks.count(s)==18: return ["Open Gale Reach","All three gates are up. Fit wind towers to power the organ"]
		if s.Locks.open(s): return ["Show pipe and drag from Go to the gate","Set the cam to open new valves early"]
		next = "North Locks"
	if site==21 and s.fleet.has("orchard") and s.Orchard.graft_hint(s).x<0:
		var length: int = s.Orchard.guide(s)
		if length:
			var first: int = s.fleet.orchard.trees.size()
			return ["Pull the shaft to socket %d"%(first%6+length),"Plant %d for %dM   •   21%% fewer turns"%[length,s.Orchard.cost(first,length)/1000000]]
	if site==21 and s.Orchard.active(s):
		var n: int = s.Orchard.count(s)
		var gesture: Vector2i = s.Orchard.graft_hint(s)
		var donor: int = gesture.x if gesture.y>=n else -1
		var target: int = s.Orchard.bloom_target(s)
		if target>=0: return ["Drag the opal to socket %d"%(target%6+1),"Matching the graft saves %d%% of turns"%s.Orchard.BLOOM]
		target = s.Orchard.opal_target(s)
		if target>=0: return ["Drag the opal to socket %d"%(target%6+1),"%d%% less load "%s.Orchard.reduction(target,s.Orchard.fruit(s,n))+("now" if target<n else "when it grows")]
		if donor>=0:
			var kind: String = s.Orchard.TREE[s.fleet.orchard.trees[donor]]
			if s.fleet.orchard.grafts[n]>=0: return ["Graft "+kind+" onto the sprout","Improve load relief from 25% to 43%"]
			if gesture.y>n: return ["Drag "+kind+" to socket %d"%(gesture.y%6+1),"Graft several trees at once"]
			return ["Drag "+kind+" to the sprout","Every three new varieties add a queue slot"]
		var silk: Vector2i = s.Orchard.silk_hint(s)
		if silk.x>=0: return ["Prepare Starloom cloth %d"%(s.Orchard.cloth(s)+1),"Drag %s onto a tree at 30%% growth"%("Twist" if silk.x==0 else "Wax")]
		var planned: int = s.Orchard.planned_pair(s)
		if planned>=0 and s.Orchard.early(s):
			var dest: int = s.fleet.orchard.get("reserved",-1)
			if dest>=0: return ["Polished opal set for %d"%(dest%6+1),"Delivery at 60% saves half the turns"]
			return ["Drag the growing gear to %d"%(planned%6+1),"Polish before 60% to save half the turns"]
		if planned>=0: return ["Keep this pollen until 60%","Send the opal to %d for 35%% fewer turns"%(planned%6+1)]
		if s.Orchard.fits(s): return ["Queue the next tree","Match its climate for 21% fewer turns"]
		if s.Orchard.varieties(s)<9 and s.Orchard.missing_pair(s).x>=0:
			return ["Follow the numbered graft arrow","All nine unlock earlier Starloom copies"]
	if site==23 and s.fleet.has("dials") and s.Dial.count(s)<s.Dial.SIZE:
		var dial: Dictionary = s.fleet.dials
		if not s.couplings[4]: return ["Press 1 to engage reduction","Reconnect the drive to the dial"]
		if s.Dial.inlet_ready(s) and not s.Dial.inlet_open(s,s.Dial.bay(s)) and not s.Dial.active(s):
			return ["Drag the center to the inlet gear","Store one drop per bank for Rainworks"]
		if s.Dial.active(s):
			if not s.Honey.forecast(s,s.Honey.gear(s)).z: return ["Shift to 24 → 40 and press 1","Restore torque to the pointer"]
			if s.Dial.pair_lift(s) and not s.Dial.balanced(s):
				return ["Drag the opposite star to gold","60% less lift torque on this axis across dials"]
			if s.Dial.last_lift(s) and not s.Dial.inlet_open(s,s.Dial.bay(s)):
				return ["Drag the center to the inlet gear","Store one drop per bank for Rainworks"]
			if s.Dial.can_plan(s):
				if s.Dial.planned(s)>=0: return ["Tap teal to cancel or drag to replace","Pay 24M only when the next drive starts"]
				return ["Drag Sun or Ring to the teal socket","Queue the next star on this dial"]
			if dial.trim or dial.armed: return ["Watch the pointer set the star","Each star earns more brass per turn"]
			if dial.done>=24: return ["Drag between drives while aiming","Queue fine motion before the stop"]
			return ["Wait for the pointer to stop","Then drag between drives to set the star"]
		if dial.trim: return ["Drag from Sun to Ring","Engage both drives to set the star"]
		if s.Dial.can_link(s): return ["Drag through gold to the other drive","Aim and queue fine motion in one stroke"]
		if dial.done<12:
			return ["Drag the faster drive to gold","%d / 3 fast stars to link both drives"%s.Dial.practice(s)]
		return ["Drag the faster drive to gold","Fine motion runs automatically"]
	if site==22 and s.fleet.has("weaving") and s.Weave.count(s)<s.Weave.SIZE:
		var missing: int = s.Weave.missing(s)
		if missing>=0:
			return ["Drag %s to the unfinished rosette"%s.Weave.YARN[missing],"Finish the card before threading   •   Double rows"]
		if s.Weave.card_available(s) and s.Weave.count(s)<s.Weave.AUTO_AT:
			return ["Drag the card onto either bobbin","Double rows now   •   Auto inlays in bay 3"]
		if s.Weave.card_available(s): return ["Drag the card to the diamond","Auto inlays   •   Bobbins keep manual control"]
		if s.Weave.shuttle(s)>=0: return ["Draw the shuttle from teal to gold","Embroider the cloth to cut tension"]
		var slot: int = s.Weave.inlay_slot(s)
		if slot>=0:
			var dye: int = s.Weave.suggested_inlay(s,slot)
			var source: String = "Upper bobbin" if dye==s.Weave.spool(s,1)[slot] else s.Weave.YARN[dye]
			return [source+" to diamond", "Match for trade or contrast for speed" if s.Weave.count(s)==s.Weave.SIZE-1 else "3 colours unlock double rows next cloth"]
		if s.Weave.ready(s): return ["Drag between the two bobbins","Link the tensioners to unlock inlays"]
		if s.fleet.weaving.park>=0: return ["Tap the braked bobbin","Resume weaving on both sides"]
		if s.Weave.count(s)>=s.Weave.copy_at(s) and s.brass>=18000000 and (s.Weave.spool(s,0).is_empty() or s.Weave.spool(s,1).is_empty()):
			return ["Drag a Copy strip to its empty bobbin","Repeat three colours for 18M brass"]
		var yarn: int = s.Weave.suggested_yarn(s)
		if yarn>=0: return ["Drag %s across both bobbins"%s.Weave.YARN[yarn],"%dM brass   •   Matching saves 24%% load"%(2*s.Weave.PRICE[yarn]/1000000)]
		if s.Weave.fits(s,0) or s.Weave.fits(s,1): return ["Drag yarn onto a gold ring","Match colours to cut load by 24%"]
		work = "Watch both bands advance"
	if site==24 and s.fleet.has("rain") and s.Rain.count(s)<s.Rain.SIZE:
		var rain: Dictionary = s.fleet.rain
		if not s.Rain.active(s) and s.Rain.gold_available(s):
			return ["Tap one bed per bank to compare","Pair at %s for 36M at bloom"%s.Rain.gold_label(rain.done)]
		if not s.Rain.fitted(s): return ["Drag a gear set to the gold socket","Tap beds to compare times before fitting"]
		var bank: int = s.Rain.lesson_bank(s)
		if bank>=0 and not s.Rain.active(s):
			return ["Drag a drop to a %s bed"%("lower" if bank==0 else "upper"),"Prime both banks for automatic runoff"]
		if not s.Rain.active(s): return ["Drag between opposite beds for 24M","Or pull a pump to one bed for 12M"]
		if not s.Honey.forecast(s,s.Honey.gear(s)).z and -1 not in rain.pump: return ["Tap a pump to brake it","Free torque for the other bank"]
		if s.Rain.blocked(s): return ["Tap a queued bed to clear the pair","Too much load for the fitted gears"]
		if rain.has("single"): return ["Tap the queued bed to cancel","12M when both pumps stop"]
		if rain.has("pair"): return ["Tap a queued bed to cancel the pair","Both start when the pumps are free"]
		var back: int = s.Rain.return_bank(s)
		if back>=0 and s.Rain.donor_bank(s)<0:
			return ["Return the %s flower to its pump"%("upper" if back else "lower"),"Use its water for 32% less load"]
		var lesson: Vector2i = s.Rain.lesson(s)
		if lesson.x>=0:
			return ["Connect both %s beds"%s.Rain.FLOWER[s.Rain.kind(rain.done,lesson.x)],"Queue for 24M to unlock all pairs"]
		if s.Rain.valve(s)>=0: return ["Valve opens at 30% growth","Tap × to cancel and keep the water"]
		var donor: int = s.Rain.donor_bank(s)
		if donor>=0:
			var flower: String = s.Rain.FLOWER[s.Rain.kind(rain.done,rain.pump[donor])]
			return ["Send %s to the %s pump"%[flower,"upper" if donor==0 else "lower"],"Crossflow at 30% reduces load by 38%"]
		if s.Rain.queue_open(s) and not rain.beds[rain.done]: return ["Drag between opposite empty beds","Queue the next pair while water flows"]
		return ["Return a flower to its pump at 50%","Cut remaining load by 32% or save runoff"]
	if site==25:
		if s.Ballast.stalled(s): return ["Tap the gold reduction panel","Restart the shared drive"]
		if s.Cross.open(s):
			var action: String = s.Ballast.next_action(s)
			if s.Ballast.bay(s)>=12 and s.Ballast.free_water(s)>0 and action in ["Stage ore","Start tower","Resume lift"]:
				var progress: int = s.Ballast.training(s)
				if progress==5: return ["Drag ore to the cistern for water","Use the tray to save the fill for later"]
				return ["Load ore and water a new carrier","Ridge crew %d/5   •   Unlock cistern loading"%progress]
			match action:
				"Start tower","Resume lift":
					var target := "Tower %d   •   Start the next delivery"%(s.Ballast.bay(s)+1)
					if not s.Cross.ready(s) and s.Cross.count(s)<s.Cross.SIZE:
						target = "Supply tower %d to fit more pairs"%(s.Cross.tower(s)+1)
					return ["Drag ore to the gold tray",target]
				"Stage ore": return ["Drag ore to the descending tray","Queue freight before fitting pairs"]
				"Send ahead": return ["Drag a used carrier to the roof ring","Start tower %d on arrival"%(s.Ballast.bay(s)+2)]
				"Reserve water": return ["Tap a staged carrier for water","Choose the largest time saving"]
				"Lifting":
					if s.Cross.count(s)==s.Cross.SIZE: return ["Freight is moving","Finish the last tower for the Luminarium"]
					return ["Freight is moving","Tower %d opens the next gear train"%(s.Cross.tower(s)+1)]
		if s.Ballast.can_fill(s):
			return ["Drag the tank to the descending tray","Water offsets %d N·m on this trip"%s.Ballast.current_relief(s)]
		if not s.Cross.open(s):
			if s.Ballast.count(s)<25 and s.Ballast.depth(s)<3: work = "Meet the tower plan for an extra shelf"
			elif s.Ballast.depth(s)==3: work = "Stage two loads or swap them on the rack"
			return [work,"%d / 30 deliveries   •   Opens Crossdrive"%s.Ballast.count(s)]
		if s.Cross.count(s)==s.Cross.SIZE: next = "Luminarium"
		else: return [work,"Raise tower %d to fit its Crossdrive pairs"%(s.Cross.tower(s)+1)]
	if site==26 and s.Cross.active(s):
		if not s.couplings[4] or s.Honey.forecast(s,s.Honey.gear(s)).z<=0.:
			return ["Tap the gold drive panel","Restart the stalled gears"]
		return ["Fitting pair %d of 3   •   %d%%"%[s.Cross.count(s)%3+1,100*s.Cross.fraction(s)],"Tower %d   •   Watch the bearing fill"%(s.Cross.tower(s)+1)]
	if site==26 and s.Cross.ready(s):
		return ["Drag a pair to the gold bearing","Tower %d   •   Pair %d of 3   •   Target %.2f×"%[s.Cross.tower(s)+1,s.Cross.count(s)%3+1,s.Cross.factor(s.Cross.target(s.Cross.tower(s)))]]
	if site==26 and s.Ballast.count(s)<180:
		return [work,"%d / 90 pairs   •   %d / 180 deliveries for the Luminarium"%[s.Cross.count(s),s.Ballast.count(s)]]
	if site==39 and s.Canopy.open(s): return s.Canopy.lesson(s)
	if site==38 and s.Falls.open(s): return s.Falls.lesson(s)
	if site==37 and s.East.open(s): return s.East.lesson(s)
	if site==36 and s.Rail.open(s) and s.Rail.count(s)==s.Rail.SIZE: return s.Mosaic.lesson(s)
	if site==35 and s.Rail.open(s): return s.Rail.lesson(s)
	if site==34 and s.Chorus.open(s): return s.Chorus.lesson(s)
	if site==33 and s.Hours.open(s): return s.Hours.lesson(s)
	if site==32 and s.Weir.open(s): return s.Weir.lesson(s)
	if site==31 and s.Road.open(s): return s.Road.lesson(s)
	if site==30 and s.Etch.open(s): return s.Etch.lesson(s)
	if site==29 and s.Peal.open(s): return s.Peal.lesson(s)
	if site==28 and s.Sync.open(s): return s.Sync.lesson(s)
	if site==27:
		var lesson: Array = s.Optics.lesson(s)
		if lesson: return lesson
	if site==40:
		var training: int = s.Score.training(s)
		if s.Score.quick(s):
			if s.Score.struck(s): return ["Bass struck   •   +6 on completion","Prepare the next score when its grid opens"]
			if s.fleet.score.has("reed"): return ["Bass on beat %d"%(s.fleet.score.reed[1]%8+1),"Tap the same reader to cancel before it sounds"]
			return ["Tap a ring on the cylinder","The next pin adds 6 trade at completion"]
		if training<3:
			if s.Score.can_echo(s): return ["Tap a gold beat for harmony","%d / 3 harmonies train a quartet"%training]
			return [work,"%d / 3 harmonies train a quartet   •   112 scores open Skywire"%training]
		next = "Skywire + Duets"
	return [work,progress(s,site)+"   •   Opens "+next]

func preview(h):
	if not h.hits.has("survey") or not h.hits.survey.has_point(h.mouse): return
	var s = h.game.state
	var task := goal(s,recommended(s,access(s)),Routes.current(s))
	h.panel(650,95,590,78,h.INK,h.GOLD,14)
	h.label(661,126,task[0],19,h.GOLD,true,568)
	h.label(661,153,task[1],16,h.MINT,false,568)

func enter(g):
	medal_total = 0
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
	var target := page_for(recommended(g.state,access(g.state)))
	region = mini(7,target)
	browse(Routes.PAGE if g.state.Wire.active(g.state) or g.state.Wire.tree(g.state) else target)

func close(g):
	opened = false
	down = -1
	g.hud.hits.clear()
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)

func latest(g):
	var route := Routes.current(g.state)
	if route>=0: Routes.visit(g,route)
	else:
		var dest := recommended(g.state,access(g.state))
		var focus: int = north_task(g.state)[2] if dest==1 else -1
		if focus==CITY_LIFT: dest = 0
		# Cam and relay assignments take place on the Northreach map.
		if dest==2 and g.state.North.Index.done(g.state)==24: dest = 1
		visit(g,dest,false,focus)

func visit(g,i: int,wire := false,focus := -1):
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
		1:
			if focus>=0: m.selected = focus
			m.frame(g,focus>=0)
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
		33:
			m.view_hours(g)
			return
		34:
			if g.state.Chorus.begin(g.state): g.save()
			m.view_hours(g,0)
			return
		35: m.view_rail(g,0 if g.state.Mosaic.ready(g.state) else -1)
		36:
			if g.state.Mosaic.begin(g.state): g.save()
			m.view_rail(g)
		37:
			m.sunline.east.view(g)
			return
		38:
			m.sunline.falls.view(g)
			return
		39:
			m.sunline.canopy.view(g)
			return
		40:
			m.sunline.score.view(g,wire)
			return
		41:
			m.sunline.duet.view(g)
			return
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
	if PREV.has_point(p): return 102
	if FORWARD.has_point(p): return 103
	for j in TABS.size():
		if TABS[j].has_point(p): return 104+j
	if Routes.TAB.has_point(p): return 121
	if page==Routes.PAGE: return Routes.hit(p)
	for i in count(page):
		if card(i).has_point(p): return 8+FIRST[page]+i
	if page>=8:
		if Rect2(409,266,462,48).has_point(p): return 120
		for i in range(SKY,PLACE.size()):
			if plate(i).has_point(p): return 8+i
		return -1
	var result := -1
	var distance := 88.
	for i in AIM.size():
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
			KEY_COMMA:
				if g.state.Duet.open(g.state): visit(g,40,true)
			KEY_R: browse(Routes.PAGE)
			KEY_LEFT: browse(page-1)
			KEY_RIGHT: browse(page+1)
			KEY_ENTER,KEY_KP_ENTER: latest(g)
			KEY_1,KEY_2,KEY_3,KEY_4,KEY_5:
				var slot: int = e.keycode-KEY_1
				if page==Routes.PAGE:
					if slot<Routes.EXTRAS.size(): Routes.visit(g,10+slot)
				elif slot<count(page): visit(g,FIRST[page]+slot)
	if e is InputEventMouseMotion:
		if note and hit(e.position)!=hit(pointer): note = ""
		pointer = e.position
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
	elif i==102: browse(page-1)
	elif i==103: browse(page+1)
	elif i==104: browse(region)
	elif i==120:
		if g.state.Duet.open(g.state): visit(g,40,true)
	elif i==121: browse(Routes.PAGE)
	elif i>=Routes.BASE: Routes.visit(g,i-Routes.BASE)
	elif i>=105: browse(8+i-105)
	elif i>=8: visit(g,i-8)
	else: browse(i)

func draw(h):
	var can := access(h.game.state)
	var last := can.rfind(true)
	var hover := hit(pointer)
	h.draw_rect(Rect2(0,0,1280,800),Color("061524"))
	for j in 27:
		h.draw_line(Vector2(16+j*48,102),Vector2(16+j*48,558),Color("163142"),1)
	for j in 10:
		h.draw_line(Vector2(16,113+j*48),Vector2(1264,113+j*48),Color("163142"),1)
	h.label(46,49,"Kingdom goals",28,h.WHITE,true)
	h.label(46,76,"%d / 42 places   •   %d / 10 routes"%[can.count(true),Routes.unlocked(h.game.state).count(true)],15,h.FAINT)
	var route := Routes.current(h.game.state)
	var site_id := recommended(h.game.state,can)
	var task := goal(h.game.state,site_id,route)
	h.label(302,46,task[0],19,h.GOLD,true,530)
	h.label(302,75,task[1],16,h.MINT,false,530)
	h.panel(845,33,222,45,h.PANEL,h.GOLD if hover==101 else h.EDGE,14)
	var resume: String = "North Locks" if site_id==13 and h.game.state.Locks.open(h.game.state) else PLACE[site_id]
	if site_id==1:
		var focus: int = north_task(h.game.state)[2]
		if focus==CITY_LIFT: resume = PLACE[0]
		elif focus>=0: resume = North.NAMES[focus]
	if site_id==2 and h.game.state.North.Index.done(h.game.state)==24:
		resume = "Freight relays" if h.game.state.North.Relay.unlocked(h.game.state) else "Automatic cams"
	if route>=0: resume = h.game.state.Beacons.Chimes.title(h.game.state) if route==9 and h.game.state.Beacons.Chimes.open(h.game.state) and not h.game.state.Beacons.Signals.active(h.game.state) else "Night Signals" if route==9 and h.game.state.Beacons.count(h.game.state)==33 else Routes.resume_title(route)
	h.label(845,62,resume+"   •   Enter",16,h.GOLD,false,222)
	h.panel(1081,33,153,45,h.PANEL,h.WHITE if hover==100 else h.EDGE,14)
	h.label(1081,62,"Close   [Esc]",17,h.WHITE,false,153)
	var extra := page==Routes.PAGE
	if not extra:
		if page<8: draw_land(h,can,mini(last,SKY-1),hover)
		else: draw_sky(h,can,hover)
	h.label(49,596,"Challenges" if extra else AREA[page],26,h.GOLD,true)
	button(h,Routes.TAB,"Routes   [R]",extra,hover==121)
	for i in TABS.size():
		var active := page<8 if i==0 else i==page-7
		button(h,TABS[i],TABS_TEXT[i],active,hover==104+i)
	button(h,PREV,"←",false,hover==102)
	button(h,FORWARD,"→",false,hover==103)
	if extra:
		var text := Routes.draw(h,hover)
		h.label(45,761,note if note else text,18,h.GOLD if note or hover>=Routes.BASE else h.FAINT,false,1190)
		Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if hover>=0 else Input.CURSOR_ARROW)
		return
	for i in count(page):
		var site: int = FIRST[page]+i
		var box := card(i)
		var p := box.position
		var ink: Color = h.MINT if can[site] else h.FAINT
		h.panel(p.x,p.y,box.size.x,82,h.PANEL if hover==8+site else h.INK,h.GOLD if site==site_id and route<0 else h.WHITE if hover==8+site else h.EDGE,14)
		var name: String = "North Locks" if site==13 and h.game.state.Locks.open(h.game.state) else PLACE[site]
		h.label(p.x,p.y+33,name,18,h.WHITE if can[site] else h.FAINT,true,box.size.x)
		h.label(p.x,p.y+62,(progress(h.game.state,site)+"    [%d]"%(i+1)) if can[site] else "Locked",16,ink,false,box.size.x)
	var hint := note
	if hover>=8 and hover<100 and not can[hover-8]: hint = NEED[hover-8]+" to unlock "+PLACE[hover-8]
	var guide := "Select a destination   •   ← / → browse regions   •   9 to return"
	if last>=2:
		var gain: float = h.game.state.North.trade_gain(h.game.state,1)
		guide = "1 trade adds %s brass per shaft turn at current gearing   •   9 to return"%h.amount(gain) if gain>0 else "Reconnect Northreach to earn brass from trade"
	h.label(45,761,hint if hint else guide,18,h.GOLD if hint else h.FAINT,false,1190)
	Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if hover>=0 else Input.CURSOR_ARROW)


func button(h,box: Rect2,text: String,active: bool,hover: bool):
	var ink: Color = h.GOLD if active else h.WHITE if hover else h.MINT
	h.panel(box.position.x,box.position.y,box.size.x,box.size.y,h.PANEL if active or hover else h.INK,ink,12)
	h.label(box.position.x,box.position.y+30,text,17,ink,false,box.size.x)

func draw_land(h,can: Array,last: int,hover: int):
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
	for i in AIM.size():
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

func hub(i: int) -> Vector2:
	if i<37: return Vector2(172+(i-SKY)*277,186)
	return Vector2(1112-(i-37)*236,389)

func plate(i: int) -> Rect2:
	return Rect2(hub(i)-Vector2(109,71),Vector2(218,151))

func draw_sky(h,can: Array,hover: int):
	var s = h.game.state
	var gold: Color = h.GOLD
	var dim := Color("597281")
	var night := Color("0a2133")
	var totals := [36,24,96,48,40,140,112,112,medals(s)]
	var done := [s.Hours.count(s),s.Chorus.count(s),s.Rail.count(s),s.Mosaic.count(s),
		s.East.count(s),s.Falls.count(s),s.Canopy.count(s),s.Score.count(s),s.Duet.badges(s)]
	var last := can.rfind(true)
	for i in range(SKY,PLACE.size()):
		var p := hub(i)
		var prev := hub(i-1) if i>SKY else Vector2(46,p.y)
		var path := PackedVector2Array([prev,p])
		if i==37:
			path = PackedVector2Array([prev,Vector2(1141,186)])
			for j in 25:
				var angle := PI*j/24.
				path.append(Vector2(1141+64*sin(angle),250-64*cos(angle)))
			path.append(Vector2(p.x,314))
			path.append(p)
		h.draw_polyline(path,dim,14.,true)
		h.draw_polyline(path,night,11.,true)
		h.draw_polyline(path,h.MINT if can[i] else dim,3.,true)
		if i!=37:
			var mid := prev.lerp(p,.5)
			h.cog(mid,14,gold if can[i] else dim)
	for i in range(SKY,PLACE.size()):
		var p := hub(i)
		var ink: Color = gold if can[i] else dim
		var selected := hover==8+i
		var color: Color = h.WHITE if selected else ink
		h.draw_circle(p,58,night,true,-1,true)
		h.draw_arc(p,56,0.,TAU,72,color,1.5,true)
		for j in 24:
			var ray := Vector2.RIGHT.rotated(j*TAU/24.)
			h.draw_line(p+ray*49,p+ray*54,ink,2. if j%3==0 else 1.,true)
		h.draw_arc(p,44,0.,TAU,64,dim,3.,true)
		var k := i-SKY
		if done[k]>0:
			h.draw_arc(p,44,-PI*.5,TAU*done[k]/float(totals[k])-PI*.5,64,h.MINT,5.,true)
		symbol(h,p,i,color)
		h.label(p.x-108,p.y+81,PLACE[i],18,h.WHITE if can[i] or selected else h.FAINT,true,216)
		if last==i and not s.Duet.open(s):
			h.panel(p.x-43,p.y-71,86,23,h.INK,gold,8)
			h.label(p.x-43,p.y-54,"Latest",14,gold,false,86)
	var status := "Finish the Crown Weir to reach the Kingdom Clocks"
	if last==41:
		var text := "All duet medals earned" if done[8]==totals[8] else "Optional duets"
		status = "%s   •   %s"%[text,progress(s,41)]
		h.panel(409,266,462,48,h.INK,h.WHITE if hover==120 else h.MINT,14)
		h.label(409,297,"Skywire   [ , ]   •   %d / 26 cables"%s.Wire.tree(s).size(),19,h.MINT,true,462)
		if s.Duet.count(s)>0:
			var balance: int = s.fleet.duet.settings.values().count(s.Duet.BALANCE)
			if s.Duet.Charter.crowned(s):
				status += "   •   Crown earned"
				balance = 0
				for medal in s.fleet.duet.medals:
					if medal%2==0: balance += 1
			if balance: status += "   •   %d balanced channel%s"%[balance,"" if balance==1 else "s"]
			if s.Duet.reward(s): status += "   •   +%d trade"%s.Duet.reward(s)
	elif last==40:
		status = "Complete Rain Choir for Skywire   •   Duet medals are optional"
	elif last>=SKY:
		status = "%s   •   %s   •   Next   %s"%[PLACE[last],progress(s,last),PLACE[last+1]]
	h.panel(128,497,1024,44,h.INK,h.EDGE,12)
	h.label(128,526,status,17,h.MINT if last>=SKY else h.FAINT,false,1024)

func symbol(h,p: Vector2,i: int,ink: Color):
	match i:
		33:
			h.draw_arc(p,28,0.,TAU,48,ink,3.,true)
			h.draw_line(p,p+Vector2(0,-20),ink,4.,true)
			h.draw_line(p,p+Vector2(14,7),ink,4.,true)
			h.draw_circle(p,5,ink)
		34:
			h.draw_circle(p+Vector2(0,-24),5,ink)
			h.draw_circle(p+Vector2(0,19),7,ink)
			h.draw_colored_polygon(PackedVector2Array([p+Vector2(-23,14),p+Vector2(-17,6),
				p+Vector2(-15,-13),p+Vector2(-9,-20),p+Vector2(9,-20),p+Vector2(15,-13),
				p+Vector2(17,6),p+Vector2(23,14)]),ink)
		35:
			h.draw_line(p+Vector2(-29,-16),p+Vector2(26,-26),ink,3.,true)
			h.draw_line(p+Vector2(0,-21),p,ink,5.)
			h.draw_rect(Rect2(p+Vector2(-22,-8),Vector2(44,31)),ink,false,4.)
			for j in 3: h.draw_rect(Rect2(p+Vector2(-16+12*j,-2),Vector2(8,12)),ink)
		36:
			h.draw_circle(p,14,ink,true,-1,true)
			for j in 12:
				var ray := Vector2.RIGHT.rotated(j*TAU/12.)
				h.draw_line(p+ray*19,p+ray*(32 if j%2 else 27),ink,3.,true)
		37:
			h.cog(p-Vector2(11,7),21,ink)
			h.cog(p+Vector2(16,12),15,ink)
		38:
			for j in 2:
				var x := -12+j*24
				h.draw_line(p+Vector2(x,-22),p+Vector2(x,13),ink,5.,true)
				h.draw_arc(p+Vector2(x,13),9,0.,PI,18,ink,4.,true)
			h.draw_line(p+Vector2(-23,-22),p+Vector2(23,-22),ink,4.)
		39:
			h.draw_line(p,p+Vector2(0,30),ink,4.)
			for j in 5:
				var ray := Vector2.UP.rotated(j*TAU/5.)
				h.draw_circle(p+Vector2.UP*6+ray*15,9,ink,true,-1,true)
			h.draw_circle(p+Vector2.UP*6,5,ink)
		40,41:
			var span := 16 if i==41 else 0
			for x in [-span,span] if span else [0]:
				h.draw_circle(p+Vector2(x-6,17),9,ink,true,-1,true)
				h.draw_line(p+Vector2(x+1,17),p+Vector2(x+1,-20),ink,4.)
			h.draw_line(p+Vector2(-span,-19),p+Vector2(span if span else 19,-23),ink,7.,true)
