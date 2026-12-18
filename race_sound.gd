extends RefCounted
## A fixed-cost rolling layer on the main race. Each revolution of its
## driver passes eighteen teeth, independent of the selected reduction.
const ROLL = preload("res://audio/race.wav")
const GAIN = [0.,.026,.052]
var level := 1
var player: AudioStreamPlayer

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
	if player and player.playing:
		player.stop()
		player.volume_linear = 0.

func tick(game, travel: float, dt: float):
	if not player: return
	var s = game.state
	if not level or s.muted or not s.levels[0] or game.north.browsing or game.carillon.open or game.chamber.foreground>0:
		stop()
		return
	# Discard catch-up frames and stop at a locked shaft. Never let a
	# free-running audio loop imply that a stalled lift is advancing.
	if dt<=0 or dt>.25 or travel<=0 or s.speed<=0:
		stop()
		return
	var rate := travel/dt*ROLL.get_length()/TAU
	if rate<.05:
		stop()
		return
	player.pitch_scale = rate
	if not player.playing:
		player.play(fposmod(game.island.motion-travel,TAU)*ROLL.get_length()/TAU)
	var proximity := 1.-.82*smoothstep(4.,21.,game.zoom)
	var load := .64+.36*minf(1.,(s.levels[1]+s.levels[2]+s.levels[3])/5.)
	var gain: float = GAIN[level]*proximity*load*smoothstep(.05,.85,rate)
	player.volume_linear = lerpf(player.volume_linear,gain,1.-exp(-dt*6.))
