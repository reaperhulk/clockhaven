extends RefCounted
## Mesh data alone is immutable. Each wheel still owns its bearing, phase
## and drive joint. Missing profiles fall back to the same parametric tools.
const DIR := "res://wheel_cache/"
const PATH := DIR+"wheels.res"
# WHEELS is the previous wheel-only baseline for the asset comparison.
const CITY := "res://city_castings.res"
const NORTH := "res://north_castings.res"
enum Mode { GENERATE, LIBRARY, INDIVIDUAL, RECORD, WHEELS, STAGED, PACKED_WHEELS }
static var mode := Mode.STAGED
static var north_loaded := false
static var inventory := {}
static var opened := false
static var hits := 0
static var misses := 0
static var part_requests := 0

static func needs_north() -> bool:
	return mode in [Mode.STAGED,Mode.PACKED_WHEELS] and not north_loaded and ResourceLoader.exists(NORTH)

static func receive_north(pack: Resource):
	north_loaded = true
	if pack: inventory.merge(pack.get_meta("profiles"))

static func lookup(key: String, make: Callable) -> ArrayMesh:
	var part := key.begins_with("part_")
	if part: part_requests += 1
	if mode==Mode.GENERATE or (mode==Mode.PACKED_WHEELS and part) or preload("res://metalwork.gd").full_castings:
		misses += 1
		return make.call()
	if not opened:
		opened = true
		if mode==Mode.LIBRARY and ResourceLoader.exists(PATH):
			inventory = load(PATH).get_meta("profiles")
		if mode in [Mode.STAGED,Mode.PACKED_WHEELS] and ResourceLoader.exists(CITY):
			inventory = load(CITY).get_meta("profiles")
	if not inventory.has(key) and needs_north():
		receive_north(load(NORTH))
	if inventory.has(key):
		hits += 1
		return inventory[key]
	if mode==Mode.INDIVIDUAL or (mode==Mode.WHEELS and not part):
		var path := DIR+key+".res"
		if ResourceLoader.exists(path):
			hits += 1
			inventory[key] = load(path)
			return inventory[key]
	misses += 1
	var mesh: ArrayMesh = make.call()
	if mode==Mode.RECORD: inventory[key] = mesh
	return mesh

static func save_pack(path: String, profiles: Dictionary) -> Error:
	var library := Resource.new()
	library.set_meta("profiles",profiles)
	return ResourceSaver.save(library,path,ResourceSaver.FLAG_COMPRESS)

static func write(city: Dictionary, compare: bool) -> Error:
	var north := {}
	for key in inventory:
		if not city.has(key): north[key] = inventory[key]
	print("Castings: ",city.size()," at open, ",north.size()," on the map")
	var status := save_pack(CITY,city)
	if status!=OK: return status
	status = save_pack(NORTH,north)
	if status!=OK or not compare: return status
	var err := DirAccess.make_dir_recursive_absolute(DIR)
	if err!=OK: return err
	print("Wheel library: ",inventory.size()," meshes")
	for key in inventory:
		err = ResourceSaver.save(inventory[key],DIR+key+".res",ResourceSaver.FLAG_COMPRESS)
		if err!=OK: return err
	return save_pack(PATH,inventory)
