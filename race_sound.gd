extends RefCounted
## One voice follows the 18-tooth deck pinion or the nearest connected
## 32-tooth Northreach hub, or one mesh on the High Line.
const ROLL = preload("res://audio/race.wav")
const ARBOR = preload("res://audio/arbor.wav")
const GAIN = [0.,.026,.052]
var hub := -1
var phase := 0.
var level := 1
var player: AudioStreamPlayer
# Only the continuously repeating machinery recedes. A completed job,
# a shift or a stall must still be audible after a long wait.
var idle_seconds := 0.

func ambient_db() -> float:
	return -9.*smoothstep(12.,36.,idle_seconds)

func listening(game) -> bool:
	return game.chamber.browsing or (game.effects_level>0 and (game.carillon.open or game.chamber.foreground>0))

func setup(game):
	var cfg := ConfigFile.new()
	if cfg.load(game.display.FILE)==OK:
		level = clampi(cfg.get_value("audio","gears",1),0,2)
	player = AudioStreamPlayer.new()
	player.stream = ROLL
	player.volume_linear = 0.
	game.add_child(player)

func select_level(game, value: int):
	level = clampi(value,0,2)
	if not level: stop()
	var cfg := ConfigFile.new()
	cfg.load(game.display.FILE)
	cfg.set_value("audio","gears",level)
	if cfg.save(game.display.FILE)!=OK: game.hud.notify("Could not save gear sound setting")

func stop():
	hub = -1
	quiet()

func quiet():
	if player and player.playing:
		player.stop()
		player.volume_linear = 0.

func tick(game, travel: float, dt: float):
	if not player: return
	var s = game.state
	if not level or s.muted or not game.island.deck_engaged(s) or listening(game):
		stop()
		return
	# Discard catch-up frames and stop at a locked shaft. Never let a
	# free-running audio loop imply that a stalled lift is advancing.
	if dt<=0 or dt>.25 or s.speed<=0:
		stop()
		return
	var proximity := 1.-.82*smoothstep(4.,21.,game.zoom)
	var load := .64+.36*minf(1.,(s.levels[1]+s.levels[2]+s.levels[3])/5.)
	var start: float = game.island.motion-travel
	var sample := ROLL
	if game.north.browsing and s.Beacons.High.inside(s):
		var view = game.north.sunline.line.parade.watch.chimes.high
		var h: Dictionary = s.fleet.beacons.high
		var source: int = h.at
		var remote: bool = s.Beacons.High.Stars.Aurora.inside(s)
		if remote:
			if not s.Beacons.High.active(s) or view.shutters.size()!=s.Beacons.High.SIZE:
				stop()
				return
			var route: Array = s.fleet.beacons.aurora.path
			var a = s.Beacons.High.Stars.Aurora
			if a.Day.inside(s) and s.Honey.travel(s)-s.fleet.beacons.proof.start<s.fleet.beacons.proof.stops[0]:
				source = route[-1-floori(a.position(s,true))]
			else: source = route[mini(route.size()-2,floori(a.position(s)))]
		var draft: Array = h.built[source].parts if s.Beacons.High.Stars.inside(s) else h.drafts[h.at]
		var j: int = 3 if remote else view.slot(game,game.north.pointer)
		var gap := draft.find(-1)
		if gap<0: gap = draft.size()
		if j<0: j = gap-1
		if j<0 or j>=gap:
			stop()
			return
		# One arbor loop has 32 contacts. Use the unwrapped driver pose
		# so the envelope crosses one peak per tooth, in either direction.
		var teeth: int = s.Beacons.High.TEETH[draft[j]]
		var now: float = ((view.shutters[source] if remote else view.drivers[j])-PI/2)*teeth/32.*(-1 if j%2==0 else 1)
		var key: int = -2-(source*6+j)*3-draft[j]
		if hub!=key:
			hub = key
			phase = now
			quiet()
			return
		start = phase
		travel = absf(now-phase)
		phase = now
		sample = ARBOR
		proximity = 1.
		load = .6 if remote else 1.2
	elif game.north.browsing:
		# Sample the posed hub after Northreach sync. Each mesh reverses
		# its parent, so adjacent streets can have opposite handedness.
		var nearest := -1
		var distance := 13.
		for i in game.north.sites.size():
			if s.north[i]<1: continue
			var site: Dictionary = game.north.sites[i]
			var d: float = game.focus.distance_to(site.hub.global_position)
			if d<distance:
				nearest = i
				distance = d
		if nearest<0:
			stop()
			return
		var now: float = game.north.sites[nearest].phase
		if hub!=nearest:
			hub = nearest
			phase = now
			quiet()
			return
		travel = absf(now-phase)
		start = phase*game.north.N.direction_at(hub)
		phase = now
		sample = ARBOR
		load = .65*(1.-smoothstep(3.,13.,distance))
	else:
		hub = -1
	var rate := travel/dt*sample.get_length()/TAU
	if rate<.05:
		quiet()
		return
	if player.stream!=sample:
		quiet()
		player.stream = sample
	player.pitch_scale = rate
	if not player.playing:
		player.play(fposmod(start,TAU)*sample.get_length()/TAU)
	var gain: float = GAIN[level]*proximity*load*smoothstep(.05,.85,rate)*db_to_linear(ambient_db())
	player.volume_linear = lerpf(player.volume_linear,gain,1.-exp(-dt*6.))
