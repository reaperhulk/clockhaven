extends RefCounted
## Three synchronized, pre-rendered parts. Use audio time for playback and
## real frame time for fades. The simulation never advances the soundtrack.
const PIECES = ["lanterns","frost","wings","river","foundry","sluices","canopy","meridian","escapement","quayside","afterglow"]
const SECONDS = [43,52,36,47,70,57,58,93,85,90,133]
const SPACING := 8
const PARTS = ["keys","strings","wind"]
const LEVELS = ["Off","Soft","Full"]
const GAIN = [0.,.18,.34]
var players: Array[AudioStreamPlayer] = []
var pending: Array[String] = []
var bag: Array[int] = []
var recent: Array[int] = []
var random := RandomNumberGenerator.new()
var track := -1
const BREAKS := [Vector2(2,5),Vector2(24,54),Vector2(120,240)]
const BREAK_LABELS := ["2–5 sec","24–54 sec","2–4 min"]
var spacing := 1
var rest := 4.
var break_length := 0.
var break_draw := 0.
var foreground := 0.
var level := 1
var enabled := false
var cycle := 0
var history_file := ""
var browsing := false
var manual := false
var queued := -1
var discard_pending := false
var switching := 0.
var yielding_to_solo := false

func play_once(index: int):
	if not enabled or level==0 or index not in range(PIECES.size()): return
	queued = index
	rest = 0.
	if players[0].stream_paused:
		for player in players:
			player.stop()
			player.stream_paused = false
	elif players[0].playing and switching<=0.: switching = .22

func caption(muted: bool) -> String:
	if muted: return "Sound muted"
	if level==0: return "Music off"
	if not enabled: return "Music unavailable"
	if queued>=0: return "Next   •   "+PIECES[queued].capitalize()
	if not pending.is_empty(): return "Loading   •   "+PIECES[track].capitalize()
	if yielding_to_solo: return "Listening to the city"
	if not players[0].playing:
		var left := maxi(0,ceili(rest))
		return "Next piece in %d:%02d"%[left/60,left%60]
	return PIECES[track].capitalize()

func has_piece() -> bool:
	return not players.is_empty() and (players[0].playing or players[0].stream_paused)

func elapsed() -> float:
	if not has_piece(): return 0.
	return players[0].get_playback_position()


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
	# Earlier saves kept five titles. Let them grow to the new spacing
	# one draw at a time without starting their current set over.
	var available := drawn if round_number==1 else n
	if heard.size()<mini(5,available) or heard.size()>mini(SPACING,available): return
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
		var saved = cfg.get_value("audio","music_spacing",1)
		if saved is int and saved in range(BREAKS.size()): spacing = saved
	for part in PARTS:
		var player := AudioStreamPlayer.new()
		player.volume_linear = 0.
		game.add_child(player)
		players.append(player)
	players[0].finished.connect(pause_between_pieces)

func pause_between_pieces():
	if queued>=0:
		rest = 0.
		return
	break_draw = random.randf()
	break_length = duration()
	rest = break_length

func duration() -> float:
	var bounds: Vector2 = BREAKS[spacing]
	return lerpf(bounds.x,bounds.y,break_draw)

func select_spacing(game,value: int):
	if value==spacing or value not in range(BREAKS.size()): return
	spacing = value
	# Preserve time already spent waiting and the original random draw.
	# Leave the initial four seconds and a queued manual selection alone.
	if break_length>0. and rest>0.:
		var elapsed_break := break_length-rest
		break_length = duration()
		rest = maxf(0.,break_length-elapsed_break)
	save_setting(game,"music_spacing",spacing)

func select_level(game,value: int):
	var was_off := level==0
	level = clampi(value,0,2)
	if level==0: silence()
	elif was_off or break_length==0.: rest = 0.
	save_setting(game,"music",level)

func save_setting(game,key: String,value: int):
	var cfg := ConfigFile.new()
	cfg.load(game.display.FILE)
	cfg.set_value("audio",key,value)
	if cfg.save(game.display.FILE)!=OK: game.hud.notify("Could not save music setting")

func silence():
	discard_pending = not pending.is_empty()
	queued = -1
	switching = 0.
	for player in players:
		player.stop()
		player.stream_paused = false
		player.volume_linear = 0.

func feature():
	# Leave a little space for the last bell or pipe to decay.
	foreground = 4.

func choose(commit := true) -> int:
	if bag.is_empty():
		for i in PIECES.size(): bag.append(i)
		cycle += 1
	# Keep the last eight titles out of the draw across set boundaries.
	# Each draw also removes a title from the previous set's history.
	var eligible := bag.filter(func(i): return i not in recent)
	var next: int = eligible.front() if recent.is_empty() else eligible[random.randi_range(0,eligible.size()-1)]
	if commit: advance_shuffle(next)
	return next

func advance_shuffle(next: int):
	bag.erase(next)
	recent.append(next)
	if recent.size()>SPACING: recent.pop_front()

func request():
	manual = queued>=0
	track = queued if manual else choose(false)
	queued = -1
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
	# Always collect threaded requests. A newer selection or mute can
	# supersede an unheard piece without using up its shuffle position.
	if queued>=0 or discard_pending:
		discard_pending = false
		rest = 0.
		return
	for player in players: player.play()
	if not manual:
		advance_shuffle(track)
		remember_shuffle()

# Shared with the press and gear loops even when music is switched off.
func solo(game) -> bool:
	if not game.effects_level: return false
	if foreground>0.: return true
	if browsing: return false
	var map = game.north
	return game.carillon.open or (map.browsing and (
		map.organ.inside or map.choir.inside or map.music.showing(map,game.state)
		or (map.hours.inside and game.state.Chorus.ready(game.state))))

func tick(game,dt: float):
	if not enabled: return
	var s = game.state
	foreground = maxf(0.,foreground-dt)
	if s.muted or level==0:
		if has_piece(): silence()
		return
	var quiet := solo(game)
	yielding_to_solo = quiet
	if switching>0.:
		var fraction := maxf(0.,1.-dt/switching)
		switching = maxf(0.,switching-dt)
		for player in players:
			player.volume_linear *= fraction
			if switching<=0.: player.stop()
		if switching>0.: return
	# Hold all parts on the same audio frame throughout a solo. A long
	# performance should never consume a song the player cannot hear.
	if players[0].stream_paused:
		if quiet: return
		for player in players: player.stream_paused = false
	if not players[0].playing:
		if quiet: return
		rest -= dt
		if rest>0.: return
		if pending.is_empty(): request()
		if enabled: start_if_ready()
		return
	var gain: float = GAIN[level] if not quiet else 0.
	# Leave space for all six pitches without cutting off a phrase on every click.
	# The browser previews the full arrangement even in a new kingdom.
	if not browsing:
		if s.starting(): gain *= .21
		elif not s.levels[0]: gain *= .45
		if game.north.browsing and game.north.cutter.inside: gain *= .5
	for i in players.size():
		var target := gain
		if i==1: target *= .76 if browsing or s.levels[1] else 0.
		if i==2: target *= .62 if browsing or s.complete(1) else 0.
		# Thin the orchestration on return visits to a restored city.
		if not browsing and cycle>1 and (track+cycle)%4==i and s.complete(1): target *= .18
		var player := players[i]
		var fade := 16. if quiet else .75
		player.volume_linear = lerpf(player.volume_linear,target,1.-exp(-fade*dt))
	if quiet and players.all(func(part): return part.volume_linear<.0001):
		for player in players: player.stream_paused = true
