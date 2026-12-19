extends RefCounted
## Three synchronized, pre-rendered parts. Use audio time for playback and
## real frame time for fades. The simulation never advances the soundtrack.
const PIECES = ["lanterns","frost","wings","river","foundry","sluices","canopy","meridian","escapement","quayside","afterglow"]
const PARTS = ["keys","strings","wind"]
const LEVELS = ["Off","Soft","Full"]
const GAIN = [0.,.18,.34]
var players: Array[AudioStreamPlayer] = []
var pending: Array[String] = []
var bag: Array[int] = []
var recent: Array[int] = []
var random := RandomNumberGenerator.new()
var track := -1
var rest := 4.
var foreground := 0.
var level := 1
var enabled := false
var cycle := 0
var history_file := ""

# Music is shared across kingdoms. Store only a shuffle position, never
# playback time. Ignore stale history if the catalogue changes.
func restore_shuffle(path: String):
	history_file = path
	var cfg := ConfigFile.new()
	if cfg.load(path)!=OK or cfg.get_value("set","titles",[])!=PIECES: return
	var round_number = cfg.get_value("set","cycle")
	var left = cfg.get_value("set","remaining")
	var heard = cfg.get_value("set","recent")
	if not round_number is int or round_number<1 or round_number>1000000000: return
	var n := PIECES.size()
	if not left is Array or left.size()>=n or not heard is Array: return
	var drawn: int = n-left.size()
	if heard.size()!=mini(n/2,drawn if round_number==1 else n): return
	for items in [left,heard]:
		for i in items:
			if not i is int or i<0 or i>=n or items.count(i)!=1: return
	for i in mini(drawn,heard.size()):
		if heard[-1-i] in left: return
	cycle = round_number
	bag.assign(left)
	recent.assign(heard)
	track = recent.back()

func remember_shuffle():
	if history_file.is_empty(): return
	var cfg := ConfigFile.new()
	cfg.set_value("set","titles",PIECES)
	cfg.set_value("set","cycle",cycle)
	cfg.set_value("set","remaining",bag)
	cfg.set_value("set","recent",recent)
	if cfg.save(history_file)!=OK: history_file = ""


func setup(game):
	enabled = true
	random.randomize()
	if game.get_tree().current_scene==game: restore_shuffle("user://score.cfg")
	var cfg := ConfigFile.new()
	if cfg.load(game.display.FILE)==OK:
		level = clampi(cfg.get_value("audio","music",1),0,2)
	for part in PARTS:
		var player := AudioStreamPlayer.new()
		player.volume_linear = 0.
		game.add_child(player)
		players.append(player)
	players[0].finished.connect(pause_between_pieces)

func pause_between_pieces():
	rest = random.randf_range(24.,54.)

func select_level(game,value: int):
	level = clampi(value,0,2)
	if level==0: silence()
	elif not players.is_empty() and not players[0].playing: rest = 0.
	var cfg := ConfigFile.new()
	cfg.load(game.display.FILE)
	cfg.set_value("audio","music",level)
	if cfg.save(game.display.FILE)!=OK: game.hud.notify("Could not save music setting")

func silence():
	for player in players:
		player.stop()
		player.volume_linear = 0.

func feature():
	# Leave a little space for the last bell or pipe to decay.
	foreground = 4.

func choose() -> int:
	if bag.is_empty():
		for i in PIECES.size(): bag.append(i)
		cycle += 1
	# Leave at least half a set between repeats across a shuffle.
	# Each draw also removes a title from the previous set's history.
	var eligible := bag.filter(func(i): return i not in recent)
	var next: int = eligible.front() if track<0 else eligible[random.randi_range(0,eligible.size()-1)]
	bag.erase(next)
	recent.append(next)
	if recent.size()>PIECES.size()/2: recent.pop_front()
	return next

func request():
	track = choose()
	for part in PARTS:
		var path := "res://audio/score/%s_%s.ogg"%[PIECES[track],part]
		if ResourceLoader.load_threaded_request(path)!=OK:
			enabled = false
			push_warning("Cannot load "+path)
			return
		pending.append(path)

func start_if_ready():
	for path in pending:
		match ResourceLoader.load_threaded_get_status(path):
			ResourceLoader.THREAD_LOAD_FAILED, ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				enabled = false
				push_warning("Missing music part "+path)
				return
			ResourceLoader.THREAD_LOAD_IN_PROGRESS: return
	for i in players.size():
		players[i].stream = ResourceLoader.load_threaded_get(pending[i])
		players[i].volume_linear = 0.
	pending.clear()
	for player in players: player.play()
	remember_shuffle()

func tick(game,dt: float):
	if not enabled: return
	var s = game.state
	foreground = maxf(0.,foreground-dt)
	if s.muted or level==0:
		if players[0].playing: silence()
		return
	var quiet: bool = foreground>0 or game.carillon.open or (game.north.browsing and (
		game.north.organ.inside or game.north.choir.inside or game.north.music.showing(game.north,s)
		or (game.north.hours.inside and s.Chorus.ready(s))))
	if not players[0].playing:
		if quiet: return
		rest -= dt
		if rest>0.: return
		if pending.is_empty(): request()
		if enabled: start_if_ready()
		return
	var gain: float = GAIN[level] if not quiet else 0.
	# Leave space for all six pitches without cutting off a phrase on every click.
	if s.starting(): gain *= .21
	elif not s.levels[0]: gain *= .45  # Keep the first motor ticks audible during assembly.
	# Keep valve and feed clicks clear without pulsing the score on every cut.
	if game.north.browsing and game.north.cutter.inside: gain *= .5
	for i in players.size():
		var target := gain
		if i==1: target *= .76 if s.levels[1] else 0.
		if i==2: target *= .62 if s.complete(1) else 0.
		# Thin the orchestration on return visits to a restored city.
		if cycle>1 and (track+cycle)%4==i and s.complete(1): target *= .18
		var player := players[i]
		var fade := 16. if quiet else .75
		player.volume_linear = lerpf(player.volume_linear,target,1.-exp(-fade*dt))
