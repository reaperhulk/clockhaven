extends RefCounted

const FILE = "user://display.cfg"
const SIZES = [Vector2i(960,600), Vector2i(1280,800), Vector2i(1600,1000),
	Vector2i(1920,1200), Vector2i(2560,1600), Vector2i(3200,2000)]
const SAMPLES = [Viewport.MSAA_DISABLED,Viewport.MSAA_2X,Viewport.MSAA_4X]
const SHADOW_SIZES = [0,2048,4096,8192]
var shadows := 1
var opened := false
var window: Window

func setup(root: Window):
	window = root
	var cfg := ConfigFile.new()
	if cfg.load(FILE) == OK and cfg.has_section_key("display","samples"):
		smooth_edges(cfg.get_value("display","samples"),false)
	shadow_quality(cfg.get_value("display","shadows",1),false)
	if DisplayServer.get_name() == "headless":
		return
	window.min_size = Vector2i(800,500)
	if cfg.has_section_key("display","choice"):
		select(cfg.get_value("display","choice"),false)

func store(key: String,value: int):
	var cfg := ConfigFile.new()
	cfg.load(FILE)
	cfg.set_value("display",key,value)
	cfg.save(FILE)

func smooth_edges(index: int, persist := true):
	if index<0 or index>=SAMPLES.size(): return
	window.msaa_3d = SAMPLES[index]
	if persist: store("samples",index)

func shadow_quality(index: int, persist := true):
	if index<0 or index>=SHADOW_SIZES.size(): return
	shadows = index
	if index and DisplayServer.get_name()!="headless":
		RenderingServer.directional_shadow_atlas_set_size(SHADOW_SIZES[index],false)
	if persist: store("shadows",index)

func fits(size: Vector2i) -> bool:
	var area := DisplayServer.screen_get_usable_rect(window.current_screen)
	return size.x <= area.size.x and size.y+40 <= area.size.y

func select(choice: int, persist := true):
	if choice == SIZES.size():
		window.mode = Window.MODE_FULLSCREEN
	elif choice >= 0 and choice < SIZES.size() and fits(SIZES[choice]):
		window.mode = Window.MODE_WINDOWED
		window.size = SIZES[choice]
		window.move_to_center()
	else:
		return
	if persist: store("choice",choice)
