extends RefCounted
## Mesh data alone is immutable. Each wheel still owns its bearing, phase
## and drive joint. Missing profiles fall back to the same parametric tools.
const DIR := "res://wheel_cache/"
const PATH := DIR+"wheels.res"
enum Mode { GENERATE, LIBRARY, INDIVIDUAL, RECORD }
static var mode := Mode.INDIVIDUAL
static var inventory := {}
static var opened := false
static var hits := 0
static var misses := 0

static func lookup(key: String, make: Callable) -> ArrayMesh:
	if mode==Mode.GENERATE or preload("res://metalwork.gd").full_castings:
		misses += 1
		return make.call()
	if not opened:
		opened = true
		if mode==Mode.LIBRARY and ResourceLoader.exists(PATH):
			inventory = load(PATH).get_meta("profiles")
	if inventory.has(key):
		hits += 1
		return inventory[key]
	if mode==Mode.INDIVIDUAL:
		var path := DIR+key+".res"
		if ResourceLoader.exists(path):
			hits += 1
			inventory[key] = load(path)
			return inventory[key]
	misses += 1
	var mesh: ArrayMesh = make.call()
	if mode==Mode.RECORD: inventory[key] = mesh
	return mesh

static func write(compare: bool) -> Error:
	var err := DirAccess.make_dir_recursive_absolute(DIR)
	if err!=OK: return err
	print("Wheel library: ",inventory.size()," meshes")
	for key in inventory:
		err = ResourceSaver.save(inventory[key],DIR+key+".res",ResourceSaver.FLAG_COMPRESS)
		if err!=OK: return err
	if not compare: return OK
	var library := Resource.new()
	library.set_meta("profiles",inventory)
	return ResourceSaver.save(library,PATH,ResourceSaver.FLAG_COMPRESS)
