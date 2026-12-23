extends "res://tests/industrial_route.gd"
## Run the campaign's actual gestures against one shipped chapter save.
## The opening view and the entry gesture are part of each test.
const FOCUSED_SUITES := {
	"frostmere": preload("res://tests/frostmere.gd"),
	"atlas": preload("res://tests/atlas.gd"),
	"apiary": preload("res://tests/apiary.gd"),
	"arcade": preload("res://tests/arcade.gd"),
	"skybells": preload("res://tests/skybells.gd"),
	"post": preload("res://tests/post.gd"),
	"score": preload("res://tests/score.gd"),
	"duet": preload("res://tests/duet.gd"),
	"silk": preload("res://tests/silk.gd"),
	"organ": preload("res://tests/organ.gd"),
	"skyway": preload("res://tests/skyway.gd"),
	"locks": preload("res://tests/locks.gd"),
	"fleet": preload("res://tests/fleet.gd"),
	"garden": preload("res://tests/garden.gd"),
	"gale": preload("res://tests/gale.gd"),
	"delta": preload("res://tests/delta.gd"),
	"rime": preload("res://tests/rime.gd"),
	"heliograph": preload("res://tests/heliograph.gd"),
	"prism": preload("res://tests/prism.gd"),
	"indexing": preload("res://tests/indexing.gd"),
	"dials": preload("res://tests/dials.gd"),
	"loom": preload("res://tests/loom.gd"),
	"ember": preload("res://tests/ember.gd"),
	"orchard": preload("res://tests/orchard.gd"),
	"rain": preload("res://tests/rain.gd"),
	"crossdrive": preload("res://tests/crossdrive.gd"),
	"highlift": preload("res://tests/highlift.gd"),
	"hours": preload("res://tests/hours.gd"),
}
var section := ""

func run():
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not FOCUSED_SUITES.has(args[0]):
		printerr("Choose a chapter after -- from ",FOCUSED_SUITES.keys())
		quit(2)
		return
	section = args[0]
	if audit_frames and section in ["delta","prism"]:
		var lagoon: Shader = preload("res://lagoon.gdshader")
		lagoon.code = lagoon.code.replace("TIME","1.0")
	if output:
		if DisplayServer.get_name()=="headless":
			printerr("NORTH_SHOTS needs a rendered session")
			quit(2)
			return
		DirAccess.make_dir_recursive_absolute(output)
	game = load("res://main.tscn").instantiate()
	var fixture: String = {"frostmere":"delta","apiary":"atlas","arcade":"atlas","silk":"atlas","organ":"delta","prism":"delta","heliograph":"orchard","rime":"orchard","skyway":"atlas","locks":"delta","fleet":"atlas","garden":"atlas","gale":"delta","loom":"orchard","ember":"orchard","dials":"rain","crossdrive":"highlift"}.get(section,section)
	var carry := section=="highlift" and "--carry-water" in args
	if carry: fixture = "rain"
	var index: int = game.chapters.STARTS.find_custom(func(entry): return entry[1]==fixture)
	var s = game.chapters.load_start(game.survey,index)
	assert(s!=null)
	if section=="silk": s.silk.clear()
	if section in ["silk","fleet","skyway"]:
		s.fleet.clear()
		s.North.govern(s)
		if section=="silk": assert(s.Silk.open(s))
		else: assert(s.Air.open(s))
	if section in ["frostmere","locks","gale","organ"]:
		for subsystem in ["delta","organ","wind"]: s.fleet.erase(subsystem)
	if section=="frostmere":
		s.fleet.erase("ice")
		s.Honey.tune(s)
		assert(s.Ice.open(s) and not s.Ice.count(s))
	if section=="locks":
		for key in ["locks","valves"]: s.fleet.ice.erase(key)
		s.Honey.tune(s)
		assert(s.Locks.open(s) and not s.Locks.count(s))
	if section in ["gale","organ"]:
		assert(s.Wind.open(s))
	if section=="atlas": s.fleet.erase("atlas")
	if section in ["apiary","arcade"]:
		s.fleet.erase("atlas")
		s.fleet.erase("hive")
		s.North.govern(s)
	if section=="garden":
		for subsystem in ["atlas","hive","water"]: s.fleet.erase(subsystem)
		assert(s.Water.open(s))
		s.fleet.mounts = [0,0,1,1,1,1]
		s.North.govern(s)
	if section=="rime":
		for subsystem in ["orchard","ember","rime"]: s.fleet.erase(subsystem)
		s.Honey.tune(s)
		assert(s.Rime.open(s) and not s.Rime.count(s))
	if section=="heliograph":
		# Preserve the powered Iris bed and rewind just the press and its outputs.
		for subsystem in ["orchard","ember","rime","helio"]: s.fleet.erase(subsystem)
		s.Honey.tune(s)
		assert(s.Helio.open(s) and not s.Helio.count(s))
	if section=="ember":
		# Fast UI iteration with the completed ridge, before the Orchard.
		for subsystem in ["orchard","ember"]: s.fleet.erase(subsystem)
		s.Honey.tune(s)
		assert(s.Ember.open(s) and not s.Ember.count(s))
	if section=="loom":
		# Grow the actual feeder trains from the orchard checkpoint.
		for i in 72:
			assert(s.Orchard.plant(s,s.Orchard.climate(i)))
			s.advance_offline(120.)
			assert(s.Orchard.count(s)==i+1)
		if "--catalogue" in args:
			for i in range(66,72):
				for j in range(66,72):
					if i!=j: s.Orchard.graft(s,i,j)
			assert(s.Orchard.varieties(s)==9)
	if section=="crossdrive":
		# Leave the last freight moving under the first three pairs.
		for n in 36:
			for k in [4,3,2,1,0]:
				assert(s.Ballast.assign(s,k))
				if n<35 or k>0: s.advance_offline(180.)
		assert(s.Ballast.count(s)==179 and s.Ballast.active(s))
	if section=="dials":
		# Keep the feeder rows and all 36 woven tapestries.
		for subsystem in ["rain","dials"]: s.fleet.erase(subsystem)
		assert(s.Dial.open(s))
	s.muted = true
	set_meta("chapter",[-1 if section!=fixture and not carry and section!="prism" else index,s,""])
	set_meta("playtest",true)
	root.add_child(game)
	game.set_process(false)
	map = game.north
	if section=="locks": game.survey.visit(game,13)
	if section in ["gale","organ"]: game.survey.visit(game,14)
	if section=="crossdrive": game.survey.visit(game,25)
	if section=="dials": game.survey.visit(game,22)
	if section=="loom": game.survey.visit(game,21)
	if section=="rime": game.survey.visit(game,18)
	if section=="heliograph": game.survey.visit(game,17)
	if section=="ember": game.survey.visit(game,19)
	if section in ["frostmere","atlas","apiary","arcade","garden"]: game.survey.visit(game,8)
	if section=="silk": game.survey.visit(game,5)
	if section in ["fleet","skyway"]: game.survey.visit(game,6)
	settle()
	var heat := section=="frostmere" and ("--heat" in args or "--steam-recovery" in args or "--steam-valve" in args)
	var orbits := section=="atlas" and ("--orbit" in args or "--atlas-carry" in args)
	decision = 4. if "--explore" in args or heat or orbits else 1.
	key(KEY_ESCAPE)
	settle()
	# Replay the prerequisite so ship roles and tower ratios match the policy.
	var prerequisite := {"arcade":"apiary","skyway":"fleet","organ":"gale","prism":"delta"}
	if carry:
		prerequisite.highlift = "rain"
		decision = 4.
	if section in prerequisite:
		var requested := section
		section = prerequisite[requested]
		await chapter(FOCUSED_SUITES[section])
		section = requested
		if carry:
			key(KEY_ESCAPE)
			settle()
			decision = 1.
	await chapter(FOCUSED_SUITES[section])
	if section=="ember" and "--orchard" in args:
		section = "orchard"
		await chapter(FOCUSED_SUITES[section])
	if section=="prism" and "--press" in args:
		section = "heliograph"
		await chapter(preload("res://tests/heliograph.gd"))
		if "--rime" in args:
			section = "rime"
			await chapter(preload("res://tests/rime.gd"))
			if "--ember" in args:
				section = "ember"
				await chapter(preload("res://tests/ember.gd"))
	report_captures()
	game.free()
	await process_frame
	quit()

func click(point: Vector2,down: bool,shift := true):
	if down and section=="orchard" and OS.get_environment("ORCHARD_TRACE"):
		var s = game.state
		var n: int = s.Orchard.count(s)
		if n<72 and s.Orchard.active(s):
			print("Tree %d gap %.2f at %.2f | %.2f growth | climate %d graft %d weight %d | ripe %s | donor %d"%[n,elapsed-released,elapsed,s.Orchard.progress(s),s.Orchard.climate(n),s.fleet.orchard.grafts[n],s.Orchard.weight(s,n),s.Orchard.ripe(s),s.Orchard.donor(s)])
	if down and section=="loom" and OS.get_environment("LOOM_TRACE"):
		var s = game.state
		var L = s.Weave
		var n = L.count(s)
		if n<36: print("Gesture %d gap %.2f at %.2f | %.2f %.2f | link %s pass %d inlay %d | %s"%[n,elapsed-released,elapsed,L.progress(s,0),L.progress(s,1),L.ready(s),L.shuttle(s),L.inlay_slot(s),point])
	if down and elapsed-released>20.:
		var s = game.state
		var completed: int
		match section:
			"score": completed = s.Score.count(s)
			"duet": completed = s.Duet.badges(s)
			"silk": completed = s.Silk.count(s)
			"organ": completed = s.Organ.count(s)
			"locks": completed = s.Locks.count(s)
			"skyway": completed = s.Skyway.count(s)
			"fleet": completed = s.Air.total(s)
			"garden": completed = s.Water.total(s)
			"gale": completed = s.Wind.count(s)
			"prism": completed = s.Prism.count(s)
			"heliograph": completed = s.Helio.count(s)
			"rime": completed = s.Rime.count(s)
			"ember": completed = s.Ember.count(s)
			"delta": completed = s.fleet.delta.order.size()
			"indexing": completed = N.Index.done(s)
			"dials": completed = s.Dial.count(s)
			"loom": completed = preload("res://weaving.gd").count(s)
			"orchard": completed = s.Orchard.count(s)
			"rain": completed = s.Rain.count(s)
			"crossdrive": completed = s.Cross.count(s)
			"highlift": completed = s.Ballast.count(s)
			"hours": completed = s.Hours.count(s)
		print("Pause %.2fs ending at %.2fs | %s | %d complete | clutch %d"%[
			elapsed-released,elapsed,section,completed,s.couplings[4]])
	super.click(point,down,shift)
