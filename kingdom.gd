extends RefCounted

const NAMES = ["Gearmill", "Brassworks", "Skyport", "Great Bell"]
const COSTS = [12, 85, 440, 2200]
const YIELDS = [1, 5, 24, 80]
const PLOTS = [Vector3(-3.7,0,1.3), Vector3(3.6,0,1.6), Vector3(3.9,0,-2.6), Vector3(0,0,-1.4)]
const SAVE = "user://kingdom.cfg"
var brass := 0.0
var levels := [0, 0, 0, 0]
var rewinds := 0
var drive := false
var muted := false

func multiplier() -> float:
	return 1.0 + rewinds * 0.5

func wind_value() -> float:
	return (2 + levels[0] + levels[1]*2 + levels[2]*4) * multiplier() * (0.5 if drive else 1.0)

func rate() -> float:
	var base := 0
	for i in levels.size():
		base += levels[i] * YIELDS[i]
	return base * multiplier() * (2.0 if drive else 1.0)

func cost(i: int) -> int:
	return roundi(COSTS[i] * pow(1.85, levels[i]))

func available(i: int) -> bool:
	return (i == 0 or levels[i-1] > 0) and levels[i] < (1 if i == 3 else 5)

func buy(i: int) -> bool:
	if not available(i) or brass < cost(i):
		return false
	brass -= cost(i)
	levels[i] += 1
	return true

func rewind() -> void:
	if levels[3]:
		rewinds += 1
		brass = 0
		levels.fill(0)
		drive = false

func save_game() -> Error:
	var cfg := ConfigFile.new()
	for key in ["brass","levels","rewinds","drive","muted"]:
		cfg.set_value("town",key,get(key))
	cfg.set_value("town","time",Time.get_unix_time_from_system())
	var err := cfg.save(SAVE + ".tmp")
	if err != OK:
		return err
	return DirAccess.rename_absolute(SAVE + ".tmp", SAVE)

func restore() -> float:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE) != OK:
		return 0
	for key in ["brass","levels","rewinds","drive","muted"]:
		set(key,cfg.get_value("town",key,get(key)))
	var now := Time.get_unix_time_from_system()
	var gain := clampf(now - cfg.get_value("town","time",now),0,28800) * rate()
	brass += gain
	return gain
