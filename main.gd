extends Node3D

var state := preload("res://kingdom.gd").new()
var island := preload("res://island.gd").new()
var polar := 0.0
var race_sound := preload("res://race_sound.gd").new()
var chamber := preload("res://chamber.gd").new()
var carillon := preload("res://carillon.gd").new()
var survey := preload("res://survey.gd").new()
var north := preload("res://northreach.gd").new()
const Streets = preload("res://streets.gd")
var streets: Node3D
var hud := preload("res://hud.gd").new()
var camera := Camera3D.new()
var yaw := 0.0
var zoom := 14.0
var backdrop := preload("res://sky.gd").new()
var night := 0.0
var sun := DirectionalLight3D.new()
var map_light := DirectionalLight3D.new()
var route := []
const Outer = preload("res://outer.gd")
const Districts = preload("res://archipelago.gd")
var automatic := true
var inspecting := false
var countdown := 5.0
const REWIND_TIME := 1.2
const REVEAL := 0.4
var rewinding := 0.0
var rewind_press = null
var bezel := ColorRect.new()
var dragging := false
var linking_dawn := false
var dawn = preload("res://dawn_cam.gd").new()
var panning := false
var controls_open := false
var pivot_time := 0.0
var orbit_hint := 0.0
var pivot_learned := false
var start := Vector2.ZERO
var sounds := []
var effects_bus: StringName
var effects_level := 2
var panners: Array[AudioEffectPanner] = []
var lift_audio := preload("res://lift_sound.gd").new()
const STARTER_NOTES = [
	preload("res://audio/starter0.wav"),
	preload("res://audio/starter1.wav"),
	preload("res://audio/starter2.wav"),
	preload("res://audio/starter3.wav"),
	preload("res://audio/starter4.wav"),
	preload("res://audio/starter5.wav"),
]
const PAWLS = [preload("res://audio/pawl0.wav"),preload("res://audio/pawl1.wav"),preload("res://audio/pawl2.wav")]
const COUPLING = preload("res://audio/coupling.wav")
const SEAT = preload("res://audio/seat.wav")
const PRESS_HIT = preload("res://audio/press.wav")
const SHIFT = preload("res://audio/shift.wav")
const LATCH = preload("res://audio/latch.wav")
const LIGHTER = preload("res://audio/lighter.wav")
const HEAVIER = preload("res://audio/heavier.wav")
const FINISH = preload("res://audio/finish.wav")
const BELL = preload("res://audio/bell.wav")
var ratchet := 0
var pawl_cooldown := 0.0
var voice := 0
const CONTACT_PITCH := [1.,.957,1.032,.981,1.014]
var contact_index := 0

var overlay := preload("res://performance_overlay.gd").new()
var benchmarking := false

var chapters := preload("res://chapters.gd").new()
var playtest := false
var started_at := -1
var splits := {}
var gaps := preload("res://playtest_gaps.gd").new()
var test_focused := true
var assists := 0
var shifts := 0

func elapsed() -> String:
	var seconds := 0
	if started_at >= 0: seconds = int((Time.get_ticks_msec()-started_at)/1000.0)
	return "%02d:%02d" % [floori(seconds/60.0),seconds%60]

func record_splits():
	if not playtest or chapters.active>=0: return
	var milestones := {"Gearmill":state.levels[0]>0,"Sunwheel":state.complete(1),
		"Starwatch":state.complete(2),"Great Bell":state.levels[3]>0,
		"Tideforge":state.complete(3),"Cloudspire":state.complete(4),"Eternal sun":state.complete(5),"Dawn Gate":state.north[0]==3,"Northreach":state.north[9]==3}
	for title in milestones:
		if milestones[title] and not splits.has(title):
			splits[title] = elapsed()

func _ready():
	var started := Time.get_ticks_usec()
	var asset_trial := "--asset-trial" in OS.get_cmdline_user_args()
	if asset_trial:
		benchmarking = true
		if "--generate-wheels" in OS.get_cmdline_user_args():
			island.Library.mode = island.Library.Mode.GENERATE
		elif "--generate-parts" in OS.get_cmdline_user_args():
			island.Library.mode = island.Library.Mode.PACKED_WHEELS
	island.strike.connect(sound_bell)
	playtest = get_tree().get_meta("playtest",false)
	if playtest and get_tree().has_meta("chapter"):
		var entry: Array = get_tree().get_meta("chapter")
		get_tree().remove_meta("chapter")
		chapters.active = entry[0]
		if entry.size()>2: chapters.preset = entry[2]
		state = entry[1]
	var run_benchmark := "--benchmark" in OS.get_cmdline_user_args()
	benchmarking = benchmarking or run_benchmark
	var gain := 0.0 if benchmarking or playtest else state.restore()
	add_child(island)
	island.build(state)
	if not has_meta("bake") and ResourceLoader.exists(Streets.CACHE):
		streets = load(Streets.CACHE).instantiate()
	else:
		streets = Streets.new()
		streets.build(island)
	# A packed @Node3D@N name can collide with the live node counter.
	# Give the baked subtree a stable key before adding any siblings.
	streets.name = "Streets"
	add_child(streets)
	streets.sync(state,island.districts)
	north.hide()
	add_child(north)
	if "--verify-castings" in OS.get_cmdline_user_args():
		# Visit the normally deferred rail and tram castings during the export smoke test.
		north.build(island)
		for i in chapters.STARTS.size():
			if not chapters.load_start(survey,i): push_error("Missing chapter ",i)
		if island.Library.hits>0 and island.Library.misses==0:
			print("PASS: shipped castings ",island.Library.hits)
		else:
			push_error("Missing shipped castings: ",island.Library.misses)
	build_drive_guide()
	reset_view()
	if not benchmarking: display.setup(get_window())
	add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	# The star field sits 67 units from the camera. Keep depth
	# precision for tightly fitted moving parts across the kingdom.
	camera.far = 72.0
	update_camera()
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("cbd8ff")
	env.ambient_light_energy = 0.39
	camera.environment = env
	add_child(sun)
	sun.rotation_degrees = Vector3(-53,-38,0)
	sun.light_color = Color("ffdfad")
	sun.light_specular = 0.68
	add_child(map_light)
	map_light.rotation = sun.rotation
	map_light.light_color = sun.light_color
	map_light.light_specular = sun.light_specular
	update_light()
	var rim := DirectionalLight3D.new()
	add_child(rim)
	rim.rotation_degrees = Vector3(-24,138,0)
	rim.light_color = Color("a3dfff")
	rim.light_energy = 0.39
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 48
	camera.add_child(backdrop)
	if "--verify-castings" in OS.get_cmdline_user_args() and not backdrop.baked:
		push_error("Missing baked night sky")
	# Start at the restored light level. Later unlocks still fade in.
	update_sky(INF)
	# Sends run from higher bus indices to lower ones. Keep this city's
	# effects after the master and before the individual impact panners.
	var mix := AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(mix,"City_%d"%get_instance_id())
	effects_bus = AudioServer.get_bus_name(mix)
	var audio_cfg := ConfigFile.new()
	if audio_cfg.load(display.FILE)==OK:
		var value = audio_cfg.get_value("audio","effects",2)
		if value is int: set_effects(value,false)
	# Six effects, six street and bell voices, and six slower bass tails.
	for i in 18:
		var sound := AudioStreamPlayer.new()
		sound.bus = effects_bus
		add_child(sound)
		sounds.append(sound)
		# Give each short impact its own pan so overlapping mechanisms
		# can strike on opposite sides without moving a previous tail.
		if i<3:
			var index := AudioServer.bus_count
			AudioServer.add_bus()
			AudioServer.set_bus_name(index,"Impact_%d_%d"%[get_instance_id(),i])
			AudioServer.set_bus_send(index,effects_bus)
			sound.bus = AudioServer.get_bus_name(index)
			var effect := AudioEffectPanner.new()
			AudioServer.add_bus_effect(index,effect)
			panners.append(effect)
	add_child(hud)
	if not benchmarking and get_tree().current_scene==self:
		chamber.setup(self)
		race_sound.setup(self)
	bezel.size = Vector2(1280,800)
	bezel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bezel.material = ShaderMaterial.new()
	bezel.material.shader = preload("res://rewind.gdshader")
	bezel.hide()
	add_child(bezel)
	add_child(overlay)
	hud.game = self
	resume_starter_view()
	if chapters.active>=0:
		chapters.initial = chapters.progress(self)
		survey.visit(self,chapters.site(),chapters.postal())
		if chapters.skybridge() or chapters.lantern() or chapters.banner() or chapters.songlines(): north.sunline.line.bridge.enter(north.sunline.line,north.sunline,self)
		if chapters.lantern() or chapters.banner() or chapters.songlines(): north.sunline.line.bridge.freight.enter(self)
		if chapters.banner() or chapters.songlines(): north.sunline.line.bridge.freight.banner.enter(self)
		if chapters.songlines():
			north.sunline.line.bridge.freight.banner.song.entry(self)
			if state.Parade.count(state)==33:
				north.sunline.line.enter(north.sunline,self,true)
				north.sunline.line.parade.enter()
				north.sunline.line.parade.watch.inside = chapters.preset in ["firewatch","signals","replays","echoes","high","starfall","aurora","daybreak","high_noon"]
				north.sunline.line.parade.canon = chapters.preset=="canon"
				if chapters.preset in ["echoes","high","starfall","aurora","daybreak","high_noon"]:
					north.sunline.line.parade.watch.chimes.visit(self,0,true)
					chapters.initial = chapters.progress(self)
				# Position the selected span before the first pointer event.
				if chapters.preset in ["high","starfall","aurora","daybreak","high_noon"]: north.sunline.sync(north,state)
				# A temporary challenge opens on the playable view.
				if flight and flight.is_running(): flight.custom_step(2.)
				update_camera()
		elif chapters.line(): north.sunline.line.enter(north.sunline,self)
		elif chapters.postal(): north.sunline.wire.post.enter(self)
		if chapters.charter(): north.sunline.duet.open_plan(state)
		started_at = Time.get_ticks_msec()
	if asset_trial:
		var ready_at := Time.get_ticks_usec()
		print("CASTINGS ",JSON.stringify({"ready_us":ready_at-started,"engine_us":ready_at,
			"static_bytes":OS.get_static_memory_usage(),"assets":island.Library.hits,
			"generated":island.Library.misses}))
	if asset_trial and "--asset-flight" in OS.get_cmdline_user_args():
		set_process(false)
		set_process_input(false)
		preload("res://benchmark.gd").asset_flight.call_deferred(self)
	elif run_benchmark:
		set_process(false)
		set_process_input(false)
		if "--quality-sweep" in OS.get_cmdline_user_args():
			preload("res://quality_sweep.gd").run.call_deferred(self)
		else:
			preload("res://benchmark.gd").measure.call_deferred(self)
	if gain > 1:
		hud.notify("Welcome back!   +%d brass" % gain)

const HOME = Vector3(0,1.2,0)
var tour_time := -1.0
var tour_sites := []
var tour_tower := false
const SHOTS = [
	[Vector3(0,0.22,3.72), -0.36, 5.3, 1.08],
	[Vector3(-2.85,1.0,1.9), -0.08, 6.4, 0.62],
	[Vector3(-2.08,1.83,-1.35), -0.79, 7.0, 0.42],
	[Vector3(0,3.76,-0.3), 0.16, 5.9, 0.24],
	[Vector3(2.55,2.31,0.23), 0.83, 8.7, 0.58],
	[HOME, 0.0, 14.0, 0.68]
]

func plan_route():
	route = [SHOTS[0]]
	if state.levels[0]: route.append(SHOTS[1])
	if state.levels[1]: route.append(SHOTS[2])
	if island.upper.visible: route.append(SHOTS[3])
	if state.levels[1]: route.append(SHOTS[4])
	var stage = island.districts.stage
	if stage & Districts.EAST:
		route.append([region_point(2)+Vector3.UP*0.8,0.28,6.85,0.36])
	if stage & Districts.WEST:
		route.append([Vector3(0,2,0),0.05,14.8,0.73])
		route.append([region_point(1)+Vector3.UP*0.8,-0.44,7.25,0.39])
	for i in range(3,6):
		if state.region_open(i): route.append([region_point(i),-0.37 if i == 3 else 0.26,9.4,0.42])
	route.append([center_point(),overview_yaw(),overview(),overview_pitch()])

func tour(delta):
	tour_time += delta
	# The tower telescopes up as the camera travels from the winding key.
	if tour_tower:
		island.raise_tower(smoothstep(1.2,3.35,tour_time),
			smoothstep(3.35,5.65,tour_time) if state.complete(2) else 0.0,
			smoothstep(5.65,7.35,tour_time) if state.levels[3] else 0.0)
	for i in tour_sites:
		var start_time: float = [0.2,6.2,5.2][i]
		island.lift_workshop(i,smoothstep(start_time,start_time+1.6,tour_time))
	var step := tour_time / 2.25
	if step >= route.size()-1:
		# The kingdom keeps building during a tour. If the overview
		# changed, fly from the planned landing to the new framing.
		var landing: Array = route.back()
		act("home")
		if landing[0]!=focus or landing[1]!=yaw or landing[2]!=zoom or landing[3]!=pitch:
			focus = landing[0]
			yaw = landing[1]
			zoom = landing[2]
			pitch = landing[3]
			update_camera()
			fly_to(0)
			flight.tween_callback(func(): automatic = true)
		return
	var a := maxi(0,int(step)-1)
	var b := int(step)
	var c := b+1
	# The final tangent is (d-b)/2. Bring it to rest at the overview.
	var d := c+1 if c+1<route.size() else b
	var t := fmod(step,1.0)
	var focus: Vector3 = route[b][0].cubic_interpolate(route[c][0],route[a][0],route[d][0],t)
	var values := []
	for i in range(1,4):
		values.append(cubic_interpolate(route[b][i],route[c][i],route[a][i],route[d][i],t))
	yaw = values[0]
	zoom = values[1]
	update_camera(focus,values[2])

var display := preload("res://display_settings.gd").new()
var ledger := false
var region := 0
var focus := Vector3.ZERO
var pitch := 0.68
var view_sine := sin(pitch)
var flight: Tween
var map_origin := {}
var roof_focused := false
var focused_workshop := -1
var returning_from_map := false
var district_framed := false
const OVERVIEW_PULL := 0.85
const SKYLINE_START := 14.6
var starter_flight := false
var opening_origin := -1.0
var opening_angle := 0.0
const CRANK_SLOP := 3.0
var winding := false
var winding_hub := 0
var wheel_sample := Vector2.ZERO
var connected_drag := 0
var priority_drag := false
var shared_spare := false
var map_project := -1
var swap_step := -1
var releasing := false
var spare_pair := 0
var cam_project := -1
var restart_pick := 0
var drum_pick := []
var rescue_pick := []
var compound_pick := []
var sail_pick := []
var rescue_label := ""
var cam_pick := Vector2i.ZERO
var payment_pick := Vector3i.ZERO
var payment_label := false
var punch_pick := ""
var district_pick := ""
var shared_pick := false
var torque_pick := -1
var torque_pair := false
var clutch_action := []
var clutch_source := ""
var mill_pick := -1
var opening_pick := -1
var pair_pan := Vector2.ZERO
var pair_progress := 0.0
var pair_shift := Vector2.ZERO
var pointer := Vector2.ZERO
var holding_knob := false
var crank_offset := Vector2.ZERO
var crank_dot := Vector2.ZERO
var placing := false
var restart_drag_site := 0
var restart_torque := false
var restart_times := Vector2(INF,INF)
var roof_handoff := false
var fit_shift := false
var supplier_step := -1
var dock_via := -1
var bell_via := 0
var bell_mill := false
var first_socket := -1
var reverse_opening := false
var fit_passed := false
var hidden_drive := MeshInstance3D.new()
var hidden_nut := MeshInstance3D.new()
var rest_point := Vector2.ZERO
var rest_time := 0.0
var rest_site := -1
var rest_target := Vector3.ZERO
var rest_roof := -1
var rest_lift := 0.0
var seating := -1
var turning_band := false
var band_target := 0.0
var cap_grip := false
var shutter_grip := false
var pushing_roof := false
var pushing_gold := false
var roof_target := 0.0
var roof_budget := 0.0
var roof_idle := 0.0
var roof_pushed := false
var roof_pointer := Vector2.ZERO
var roof_resolution := 0.0
# Display the accepted forward stroke separately from actual lead.
var roof_motion := 0.0
var roof_interval := 0.0
var roof_rate := 0.0
var roof_previous_work := 0.0
var roof_wheel_rpm := 0.0
var roof_help_time := 0.0
const ROOF_HAND_SPEED := 6.0
const ROOF_SAMPLE_WINDOW := 1.0/15
var turning_rim := 0
var rim_takeover := false
var rim_budget := 0.0
var rim_spent := false
var turning_dial := false
var ellipse_grip := false
var stripe_grip := false
var orbit_grip := preload("res://orbit_grip.gd").new()
var turning_pinion := false
var socket_pin := -1
var crank_row := 0
var crank_pending := 0.0
var crank_sample := Vector2.ZERO
var ratchet_slack := 0.0
var dial_slip := 0.0
var pulling_paddle := false
var paddle_slip := 0.0
var rim_angle := 0.0
var rim_pickup := INF
var orrery_handoff := false
var rim_valid := false

var overview_rim := preload("res://overview_rim.gd").new()

func rim_site() -> int:
	return turning_rim if turning_rim else region

func rim_center(site := rim_site()) -> Vector2:
	var dock: Node3D = island.districts.docks[site]
	return screen_point(dock.position+Vector3.UP*island.rim_height(site+3)*dock.scale.x)

func rim_radius(site := rim_site()) -> float:
	return island.RADII[site+3]*island.districts.docks[site].scale.x*800.0/zoom

func rim_vector(p: Vector2) -> Vector2:
	return (p-rim_center())/Vector2(1.0,view_sine)

func rim_ready() -> bool:
	return state.hand_remaining(rim_site(),true)>1e-7

func on_rim(p: Vector2) -> bool:
	return rim_ready() and rim_radius()>30 and absf(rim_vector(p).length()-rim_radius())<=maxf(18.0,rim_radius()*0.13)

func viaduct() -> bool:
	return region==5 and state.projects[4]==0

func dial_ready(copper := false) -> bool:
	return state.dial_remaining(region,copper)>1e-7

# Match the face casting's radial blend and the vertical lift cam.
# Project the end of the stroke at its future height so it stays put.
func dial_scale_at(travel: float) -> float:
	if region!=5 or state.projects[4]!=1 or (state.order!=5 and not state.jobs.has(8)): return 1.0
	var angle: float = state.jobs[8].angle if state.jobs.has(8) else state.hand_stop(5)/state.HAND_LIMIT
	var progress: float = state.progress(8)+travel/(state.ZODIAC_RATIO*angle)
	return smoothstep(0.0,state.DIAL_STOP,progress)

# Pick the inlay or mast passing nearest the camera at mid-stroke.
# The shaft angle at the stop stays constant through pauses and shifts.
func quay_offset() -> float:
	return Outer.RAIL_OFFSET if state.projects[3]==3 else 0.0

func quay_key() -> int:
	var final_angle: float = state.shafts[3]+state.dial_remaining(4)
	var half: float
	if state.seating_quay():
		var angle: float = state.jobs[7].angle if state.jobs.has(7) else state.hand_stop(4)/state.HAND_LIMIT
		half = angle*(state.tooling_stop(4)-state.HAND_LIMIT)*0.5
	elif state.projects[3]==3:
		half = state.jobs[7].angle*(state.RAIL_STOP-state.RAIL_START)*0.5
	else:
		half = state.jobs[7].angle*(state.QUAY_STOP-state.QUAY_START)*0.5
	var sector := TAU/Outer.Dock.QUAY_KEYS
	return posmod(roundi((yaw+(final_angle-half)*state.dial_ratio(4))/sector-quay_offset()),Outer.Dock.QUAY_KEYS)

func tow_mast() -> int:
	if not state.jobs.has(7): return 0
	var halfway: float = state.shafts[3]+state.dial_remaining(4)-state.jobs[7].angle*(state.TOW_STOP-state.TOW_START)*0.5
	# In a steep view the first balloon grows over its grip.
	var angle: float = yaw+halfway*state.dial_ratio(4)
	if view_sine>sin(1.1): return 1 if sin(angle)>0 else 2
	return posmod(roundi(angle*3/TAU),3)

# Choose the key that crosses the front of the tower halfway through
# this stroke. Its destination stays fixed as the motor turns.
func windlass_key() -> int:
	if not state.jobs.has(4) and not state.tooling_price(1): return 0
	var finish: float = state.shafts[0]+state.dial_remaining(1)
	var angle: float = state.jobs[4].angle if state.jobs.has(4) else state.hand_stop(1)/state.HAND_LIMIT
	var span: float = angle*(state.tooling_stop(1)-state.HAND_LIMIT)
	var middle: float = (finish-span*0.5)*state.WINDLASS_RATIO
	return posmod(roundi((yaw+middle)*Districts.WINDLASS_KEYS/TAU),Districts.WINDLASS_KEYS)

# All three 12-tooth pinions mesh with the same 32-tooth center.
# Hold one axle through the drag even if the cursor crosses another.
func socket_pin_center(index: int) -> Vector2:
	var teeth := Districts.SOCKET_PAIR.y
	var face := island.wheel_index(teeth*Districts.SOCKET_PITCH,teeth)
	var center := island.ring_point(index*TAU/3,Districts.PIN_DISTANCE,Districts.SOCKET_Y+face.y)
	return screen_point(island.districts.docks[region].to_global(center))

func socket_pin_radius() -> float:
	return Districts.SOCKET_PAIR.y*Districts.SOCKET_PITCH*800/zoom

func socket_pin_vector(p: Vector2, index: int) -> Vector2:
	return (p-socket_pin_center(index))/Vector2(1,-view_sine)

func socket_pin_at(p: Vector2) -> int:
	if not state.socket_drive(region) or not dial_ready(true) or on_dial_handle(p): return -1
	var radius := socket_pin_radius()
	for i in 3:
		var distance := socket_pin_vector(p,i).length()
		if distance<=radius*1.08: return i
	return -1

func socket_index() -> Vector3:
	var teeth := Districts.SOCKET_PAIR.x
	return island.wheel_index(teeth*Districts.SOCKET_PITCH,teeth)

# Select the nearest key at mid-stroke. Motor travel and the
# remaining angle cancel, so a regrip selects the same physical key.
func dome_key() -> float:
	var span: float
	var left: float = state.dial_remaining(2)
	if state.projects[1]==2:
		var angle: float = state.jobs[5].angle if state.jobs.has(5) else state.hand_stop(2)/state.HAND_LIMIT
		span = angle*(state.DIAL_STOP-state.HAND_LIMIT)
		# Use the full roof stroke even at the intermediate stop.
		# Unlocking the next stroke must preserve the physical key.
		if state.order==2: left = angle*(state.DIAL_STOP-state.progress(5))
	else:
		span = state.jobs[5].angle*(state.DOME_STOP-state.DOME_START)
	var mid: float = (state.shafts[1]+left-span/2)*state.DOME_RATIO
	return roundf((yaw+mid)*Districts.DOME_KEYS/TAU)*TAU/Districts.DOME_KEYS

# Keep one brass hour division facing the camera through the ring
# and spire strokes. Remove completed drum travel before projecting the midpoint
# so payment, a pause or a gear change cannot move the pickup.
func zodiac_hour() -> int:
	if region!=5 or state.projects[4] not in [2,3] or state.solar_cage(5) or state.ring_drive(5): return 0
	var angle: float = state.jobs[8].angle if state.jobs.has(8) else state.hand_stop(5)/state.HAND_LIMIT
	var stop: float = state.DIAL_STOP if state.projects[4]==2 else state.SPIRE_STOP
	var mid: float = (state.HAND_LIMIT+stop)*0.5
	var drum: float = state.shafts[4]+(mid-state.progress(8))*angle
	return posmod(roundi((yaw+drum*state.ZODIAC_RATIO)*12/TAU),12)

func dial_height(travel := 0.0) -> float:
	if state.dome_drive(region):
		var progress: float = state.progress(5)+travel/(state.jobs[5].angle*state.DOME_RATIO)
		var rise: float = state.dome_rise(progress)
		return lerpf(Districts.DOME_BASE,Districts.DOME_GRIP.y,rise)
	if state.finial_drive(region): return Districts.TERRACE_Y+Districts.KEY_FACE
	if state.socket_drive(region): return Districts.SOCKET_Y+socket_index().y
	if state.solar_cage(region): return Outer.SOLAR_CENTER
	if region==5 and zodiac_hour(): return 1.82 # Brass ticks sit 0.04 below the blue index.
	if viaduct(): return Outer.VIADUCT_FACE
	if region==3: return Outer.CRANK_FACE
	if region==1: return Districts.WINDLASS_FACE
	if state.quay_drive(region): return Outer.RAIL_FACE if state.projects[3]==3 else Outer.Dock.QUAY_FACE
	if region==4: return island.districts.outer.mast_height(tow_mast())-island.districts.outer.GRIP_DROP
	return 1.535+0.325*dial_scale_at(travel) if region==5 else Districts.DOME_GRIP.y

func crank_clear(row: int) -> bool:
	var dock: Node3D = island.districts.docks[3]
	# Test the raised pin itself. At the end of the stroke the tower
	# can hide the bearing while leaving the handle in clear view.
	var arm := Vector3.BACK.rotated(Vector3.UP,-state.shafts[2]*state.TOWER_RATIO)*Outer.CRANK_ARM
	var grip := dock.to_global(Vector3(0,Outer.CRANK_FACE,Outer.CRANK_Z*row)+arm)
	return tide_clear(grip,true)

func tide_clear(grip: Vector3, towers: bool, tip := false) -> bool:
	var dock: Node3D = island.districts.docks[3]
	var ray := camera.basis.z
	var center: Vector3 = state.PLOTS[3]
	var along := Vector2(ray.x,ray.z)
	var offset := Vector2(center.x-grip.x,center.z-grip.z)
	var depth := offset.dot(along)/along.length_squared()
	if depth>0 and (offset-depth*along).length()<2.27 and grip.y+ray.y*depth<center.y+9.95:
		return false
	# Sample the same four lift cams as the model. A growing tower
	# can hide the nearer handle before the crank hands off to power.
	if towers:
		var progress: float = state.progress(6)
		for row in [-1,1]:
			for side in [-1,1]:
				if tip and side==-1 and row==1: continue
				var start := Outer.tower_start(side,row)
				if progress<=start: continue
				var rise := smoothstep(start,start+Outer.TOWER_TRAVEL,progress)
				var height := Outer.TIDE_AXIS+0.154+3.53*rise
				var tower := dock.to_global(Vector3(Outer.TOWER_X*side,height,Outer.TOWER_Z*row))
				offset = Vector2(tower.x-grip.x,tower.z-grip.z)
				depth = offset.dot(along)/along.length_squared()
				if depth>0 and (offset-depth*along).length()<0.53 and grip.y+ray.y*depth<tower.y+0.3:
					return false
	# Use the swept disc so the guide never flickers between passing blades.
	if ray.z < -0.001:
		var mill: Node3D = island.districts.docks[1]
		var rotor := mill.to_global(Vector3(0,Districts.SAIL_HEIGHT,1.145))
		var distance := (rotor.z-grip.z)/ray.z
		if distance>0 and (grip+distance*ray).distance_to(rotor)<2.33:
			return false
	return true

func visible_crank() -> int:
	var near_row := 1 if cos(yaw)>=0 else -1
	return near_row if crank_clear(near_row) else -near_row

func crank_blocked() -> bool:
	return region==3 and not crank_row and not crank_clear(-1) and not crank_clear(1)

func dial_axis(travel := 0.0, row := 0) -> Vector3:
	var p := Vector3.UP*dial_height(travel)
	if region==3:
		if not row: row = crank_row if crank_row else visible_crank()
		p.z = Outer.CRANK_Z*row
	return p

func dial_center(travel := 0.0) -> Vector2:
	return screen_point(island.districts.docks[region].to_global(dial_axis(travel)))

func dial_arm(travel := 0.0) -> float:
	if state.finial_drive(region): return Districts.KEY_ARM
	if state.socket_drive(region): return socket_index().z
	if state.solar_cage(region): return Outer.spoke_radius(orbit_grip.spoke(self))
	if viaduct(): return Outer.VIADUCT_ARM
	if region==3: return Outer.CRANK_ARM
	if region==1: return Districts.WINDLASS_ARM
	if state.quay_drive(region): return Outer.RAIL_ARM if state.projects[3]==3 else Outer.Dock.QUAY_ARM
	if region==4: return Outer.RAIL_ARM
	# The folded corners of the 0.16-wide index lie on a 1.93 radius.
	return lerpf(1.9283,1.91,dial_scale_at(travel)) if region==5 else Districts.DOME_GRIP.z

func dial_radius() -> float:
	return dial_arm()*island.districts.docks[region].scale.x*800.0/zoom

func dial_mark(travel := 0.0, row := 0) -> Vector2:
	if state.ring_drive(region):
		orbit_grip.prepare(self)
		return orbit_grip.point(state.dial_remaining(5)*state.RING_RATIO-travel)
	var angle: float = -state.shafts[region-1]*state.dial_ratio(region)-travel
	if state.dome_drive(region) or (region==2 and state.projects[1]==2): angle += dome_key()
	if state.solar_cage(region): angle += orbit_grip.spoke(self)*TAU/12
	elif region==5: angle += zodiac_hour()*TAU/12
	if region==1 and not state.socket_drive(region): angle+=windlass_key()*TAU/Districts.WINDLASS_KEYS
	if state.quay_drive(region): angle+=(quay_key()+quay_offset())*TAU/Outer.Dock.QUAY_KEYS
	elif region==4: angle+=tow_mast()*TAU/3
	var arm := Vector3.BACK.rotated(Vector3.UP,angle)*dial_arm(travel)
	return screen_point(island.districts.docks[region].to_global(dial_axis(travel,row)+arm))

func pinion_radius() -> float:
	if region==5: return Outer.DIAL_UNIT*state.Train.DIAL_PAIR.x*800.0/zoom
	var pitch := Districts.MILL_PITCH if region==1 else Districts.DOME_PITCH
	return pitch*state.dial_ratio(region)*800.0/zoom

func pinion_center(offset := Vector3.ZERO, travel := 0.0) -> Vector2:
	var wheel: Node3D = island.districts.roof_pins[region]
	var height := Outer.INLAY_INDEX.y if region==5 else (0.035 if region==1 else 0.053)
	var point := wheel.to_global(offset+Vector3.UP*height)
	if state.dial_pinion_stage(region) and state.projects[4]==1:
		# Both gears rise on the same pivot. Read the cam from shaft
		# travel even between input events in the same rendered frame.
		var lift := dial_scale_at(travel*state.ZODIAC_RATIO)
		point.y = wheel.get_parent().global_position.y+(0.115+height)*lift
	return screen_point(point)

func pinion_vector(p: Vector2) -> Vector2:
	# The small wheel turns counterclockwise as the roof turns clockwise.
	return (p-pinion_center())/Vector2(1.0,-view_sine)

func early_pinion() -> bool:
	return state.pinion_remaining(region)>1e-7

func on_roof_pinion(p: Vector2) -> bool:
	if state.dome_drive(region): return false
	if early_pinion(): return over_roof_pinion(p)
	return region in [1,2] and dial_ready() and p.distance_to(dial_mark())>=10 and over_roof_pinion(p)

# Reserve the full copper pickup disk for the duration of a stroke.
# The tower and axle can still be rising while the player turns it.
func pinion_clear() -> bool:
	var eye := camera.basis.z
	if region==5 or eye.z>=0: return true
	if region==2:
		# Bound the dome and the partially raised globe while copper
		# is available. Test the entire wheel along the viewing ray.
		var reach := Districts.DOME_PITCH*(1+state.Train.ROOF_RATIO)
		var hub := Vector2(0,reach)
		var end := hub+Vector2(eye.x,eye.z)*(1.5/eye.y)
		var clearance := 0.66+Districts.DOME_PITCH*state.Train.ROOF_RATIO*1.1
		return Geometry2D.get_closest_point_to_segment(Vector2.ZERO,hub,end).length()>clearance
	if region!=1: return false
	var radius := Districts.MILL_PITCH*state.Train.ROOF_RATIO*1.1
	var center := Vector2(0,Districts.MILL_REACH)
	var rise := Districts.MILL_CAP-Districts.MILL_FACE
	var top := center+Vector2(eye.x,eye.z)*(rise/eye.y)
	if Geometry2D.get_closest_point_to_segment(Vector2.ZERO,center,top).length()<Districts.MILL_HOUSING_RADIUS+radius:
		return false
	# The spindle projects beyond the roof toward the front-right.
	# Test its full length, even when it is only partly extended.
	var map = island.districts
	var nose: Vector3 = map.docks[1].to_local(map.sail_hub.global_position)
	var rear := Vector3.UP*Districts.SAIL_HEIGHT-nose.slide(Vector3.UP).normalized()*Districts.MILL_REACH
	var pickup := Vector3(0,Districts.MILL_SEAT+Districts.MILL_FACE,Districts.MILL_REACH)
	var nearest := Geometry3D.get_closest_points_between_segments(pickup,pickup+eye*(rise/eye.y),rear,nose)
	return nearest[0].distance_to(nearest[1])>radius+Districts.SLEEVE_RADIUS

func over_roof_pinion(p: Vector2) -> bool:
	if region not in [1,2,5]: return false
	var wheel: Node3D = island.districts.roof_pins[region]
	if not wheel.is_visible_in_tree(): return false
	if not pinion_clear(): return false
	var r := pinion_vector(p).length()/pinion_radius()
	return r>0.23 and r<1.1

func dial_vector(p: Vector2) -> Vector2:
	if socket_pin>=0: return socket_pin_vector(p,socket_pin)
	if turning_pinion: return pinion_vector(p)
	return (p-dial_center())/Vector2(1.0,view_sine)

# The visible handle sits in front of the gearbox in some camera views.
func crank_at(p: Vector2) -> int:
	for row in [-1,1]:
		if p.distance_to(dial_mark(0,row))<=18 and crank_clear(row): return row
	return 0

func indexed_drive() -> bool:
	return state.dome_drive(region) or state.ring_drive(region) or state.quay_drive(region) or state.sun_lift(region) or state.socket_drive(region) or state.finial_drive(region) or (region==5 and (state.projects[4] in [1,2] or state.tooling_price(5)>0))

func roof_rounding() -> float:
	return minf(.07,1.5/maxf(1,dial_radius()*view_sine))

func roof_key() -> bool:
	return region in [1,2] and state.projects[region-1]==2

func on_dial_handle(p: Vector2) -> bool:
	if not dial_ready(): return false
	if region not in [1,2,3,4] and not viaduct() and not indexed_drive(): return false
	if region==3: return crank_at(p)!=0
	var radius := minf(12,dial_radius()*0.3) if region==1 else 14.0
	return p.distance_to(dial_mark())<=radius

func on_dial(p: Vector2) -> bool:
	if not dial_ready(): return false
	if region==3: return crank_at(p)!=0
	if state.dome_drive(region) or state.finial_drive(region) or state.ring_drive(region): return on_dial_handle(p)
	if region==4: return p.distance_to(dial_mark())<=maxf(26.0,200/zoom)
	var radius := dial_radius()
	var distance := dial_vector(p).length()
	if state.socket_drive(region): return distance>radius*0.32 and distance<radius*1.4
	if state.solar_cage(region): return absf(distance-radius*0.87)<maxf(13.0,radius*0.21)
	if region==1: return distance>radius*0.65 and distance<radius*1.13+8
	if region==5: return distance>radius*0.62 and distance<radius*1.25
	return distance>radius*0.33 and distance<radius+10.0

# The orthographic silhouette is a strip parallel to the axle. The
# perpendicular distance is R sin(theta) on the visible half cylinder.
const PADDLE_CENTER := Vector3(0,1.99,0)
const PADDLE_RADIUS := Outer.BLADE_RADIUS
var blade_start := 0.0
var blade_work := 0.0
var blade_travel := 0.0
var blade_span := 0.0
var blade_offset := Vector2.ZERO
var blade_tangent := Vector2.ZERO

var pulling_sail := false

func sail_ready() -> bool:
	if region!=1 or state.sail_remaining()<=1e-7: return false
	var hub: Node3D = island.districts.sail_hub
	return hub.is_visible_in_tree() and hub.global_basis.y.normalized().dot(camera.basis.z)>0.26

# Project the two axes of the inclined rotor. Work in the unscaled
# plane so the tip can extend along the arc as the hand turns it.
func sail_plane() -> Transform2D:
	var hub: Node3D = island.districts.sail_hub
	var origin := hub.to_global(Vector3.UP*Districts.SAIL_TIP.y)
	var center := screen_point(origin)
	return Transform2D(screen_point(origin+hub.global_basis.z.normalized())-center,
		screen_point(origin-hub.global_basis.x.normalized())-center,center)

func sail_mark(travel := 0.0) -> Vector2:
	var work: float = state.progress(4)+travel/state.jobs[4].angle
	var radius := lerpf(Districts.SAIL_ROOT,Districts.SAIL_TIP.z,smoothstep(state.SAIL_SEAT,1,work))
	return sail_plane()*(Vector2.from_angle(state.shafts[0]+travel)*radius)

func on_sail(p: Vector2) -> bool:
	return sail_ready() and p.distance_to(sail_mark())<=18

func paddle_ready() -> bool:
	return region==3 and state.paddle_remaining()>1e-7 and absf(camera.basis.z.x)<0.80

# The casting unfolds radially around a fixed spindle. The leading
# edge follows the same cam as the blend shape in the assembly.
func blade_radius(work: float) -> float:
	return lerpf(Outer.FOLDED_RADIUS,PADDLE_RADIUS,smoothstep(state.LIFTS[2][2][2],1.0,work))

# R sin(angle) must increase throughout a pull. After many rewinds,
# the cam opens faster. Bound the negative arc by the maximum slope
# of the radial cam (under 4 units per lift) at a radius of at least 1.
func paddle_limit() -> float:
	if not axle_mode(): return 1.35
	return atan(state.jobs[6].angle*state.PADDLE_RATIO/4.0)

# Size a powered coupling stroke from the whole cam. Recounting
# strokes as the motor turns would move the pickup under the cursor.
func paddle_span() -> float:
	var work: float = state.paddle_remaining()*state.PADDLE_RATIO
	if not axle_mode() and state.jobs.has(6):
		var phase: float = state.PADDLE_STOP-state.HAND_LIMIT
		if state.sliding_pinions(): phase = state.COUPLING_STOP-state.PINION_SLIDE
		work = state.jobs[6].angle*phase*state.PADDLE_RATIO
	var reach := 0.83+minf(0.83,paddle_limit()*0.75)
	return work/maxi(1,ceili(work/reach))

# Reserve a short extension for the rounding error of prior releases.
# Check this entire sweep for obstructions before trimming its free end.
func paddle_sweep(span: float) -> float:
	if axle_mode() or not state.jobs.has(6): return span
	return minf(1.66,span+0.12)

func paddle_reach(span: float) -> float:
	var left: float = state.paddle_remaining()*state.PADDLE_RATIO
	return minf(left,minf(paddle_sweep(span),span+maxf(0,2*span-left)))

func begin_paddle():
	var preview: PackedVector2Array = hud.paddle_path()
	pulling_paddle = true
	blade_start = rim_angle
	blade_work = state.progress(6)
	blade_offset = start-paddle_mark(rim_angle)
	blade_tangent = (paddle_mark(PI/2)-paddle_mark(-PI/2)).normalized()
	blade_travel = 0
	var span := paddle_span()
	blade_span = minf(1.35-rim_angle,paddle_reach(span))
	# The bridge can obscure either end of the proposed sweep. Preserve
	# the visible length when the player takes the highlighted grip.
	if not preview.is_empty() and start.distance_to(preview[0])<=9:
		blade_span = minf(blade_span,paddle_sweep(span)*(preview.size()-1)/hud.PADDLE_STEPS)
	state.grip_rim(3)

func paddle_mark(angle: float, travel := 0.0) -> Vector2:
	var radius := PADDLE_RADIUS
	if state.projects[2]==2 and state.jobs.has(6):
		var work: float = state.progress(6)+travel/(state.jobs[6].angle*state.PADDLE_RATIO)
		radius = blade_radius(minf(work,state.BLADE_STOP))
	var facing := Vector3(0,camera.basis.z.y,camera.basis.z.z).normalized()
	var local := PADDLE_CENTER+facing.rotated(Vector3.RIGHT,angle)*radius
	return screen_point(island.districts.docks[3].to_global(local))

func paddle_angle(p: Vector2) -> float:
	var center := paddle_mark(0)
	var extent := paddle_mark(PI/2)-paddle_mark(-PI/2)
	return asin(clampf(2.0*(p-center).dot(extent)/extent.length_squared(),-1,1))

# Project onto the tangent to remove any offset along the blade. Solve
# against the pickup pose so a stationary pointer never pumps the wheel.
func blade_angle(p: Vector2) -> float:
	var motion := (p-start).dot(blade_tangent)*zoom/800
	if motion<=0: return blade_start
	var distance := blade_radius(blade_work)*sin(blade_start)+motion
	var span: float = state.jobs[6].angle*state.PADDLE_RATIO
	var lo := blade_start
	var hi := minf(1.35,lo+(state.BLADE_STOP-blade_work)*span)
	for i in 22:
		var mid := (lo+hi)*0.5
		var radius := blade_radius(blade_work+(mid-blade_start)/span)
		if sin(mid)*radius<distance: lo = mid
		else: hi = mid
	return hi

func on_paddle(p: Vector2) -> bool:
	if not paddle_ready(): return false
	var angle := paddle_angle(p)
	var dock: Node3D = island.districts.docks[3]
	var axis := screen_point(dock.to_global(PADDLE_CENTER+Vector3.RIGHT*0.72))-screen_point(dock.to_global(PADDLE_CENTER))
	return angle>-paddle_limit() and angle<1.35 and p.distance_to(paddle_mark(angle))<=axis.length()+3

var axle_side := 0
var gate_start := -1.0
var globe_grip := Vector2.ZERO
var gate_axis := Vector2.ZERO
var gate_target := 0.0
var gate_budget := 0.0

# Share one travel allowance across all input packets before a draw.
# A quick flick cannot spin the whole fork a revolution in one frame.
func follow_gate():
	if gate_start<0 or gate_budget<=0 or not gate_ready(): return
	var progress: float = state.progress(region+3)
	# The finial and crank drive the same shaft. A regrip in one
	# frame must not replenish the four-radian-per-second allowance.
	var tower: bool = state.tower_pull(region)
	if tower: gate_budget = minf(gate_budget,rim_budget*state.HAND_LIMIT/state.hand_stop(3))
	var target := minf(gate_target,progress+gate_budget)
	var load := pending_load()
	var travel: float
	if region==1: travel = state.raise_pier(target)
	elif region==2: travel = state.lift_globe(target)
	elif axle_side: travel = state.slide_axle(target)
	else: travel = state.pull_gate(target)
	if travel>0:
		if tower:
			rim_budget = maxf(0,rim_budget-travel)
			rim_spent = true
		gate_budget -= state.progress(region+3)-progress
		hud.timer = 0
		hud.quote_age = INF
		if not gate_ready():
			if not sound_load_change(load): play_sound(LATCH)
			# A completed savings stroke must not disengage the motor
			# at payment if the player is still holding the button.
			if tower or (state.order==region and (not axle_mode() or gate_limit()<gate_stop())):
				abort_drag()

func axle_mode() -> bool:
	return region==3 and state.projects[2]==2

func axle_clear(side: int) -> bool:
	if axle_side: return side==axle_side
	if absf(camera.basis.z.x)>0.8: return false
	var tip := gate_pin(state.progress(6),side)
	var hub := gate_pin(gate_stop(),side)
	# Sweep the entire stroke against both rows, including the front
	# towers that rise after the last crank stroke. Allow for the grip.
	var dock: Node3D = island.districts.docks[3]
	var origin := dock.to_local(tip)
	var ray := dock.global_basis.inverse()*camera.basis.z
	for row in [-1,1]:
		for column in [-1,1]:
			var tower := Vector3(column*Outer.TOWER_X,0,row*Outer.TOWER_Z)
			var box := AABB(tower-Vector3(0.65,0,0.65),Vector3(1.3,3.4,1.3))
			box.position.x += minf(0,origin.x)
			box.size.x += absf(origin.x)
			if box.intersects_ray(origin,ray)!=null: return false
	for i in 5:
		if not tide_clear(tip.lerp(hub,i*0.25),false): return false
	return true

func axle_at(p: Vector2) -> int:
	var closest := 22.0
	var grip := 0
	for side in [-1,1]:
		var distance := p.distance_to(gate_mark(state.progress(6),side))
		if distance<closest and axle_clear(side):
			closest = distance
			grip = side
	return grip

# Use one pointer travel scale through payment. Only the visible
# stop moves when the motor frees the second part of the stroke.
func gate_limit() -> float:
	if axle_mode(): return state.axle_stop()
	if state.globe_stage(region): return state.GLOBE_SEAT
	if region==1 and state.order==1: return state.PIER_SEAT
	return gate_stop()

func gate_stop() -> float:
	if state.tower_pull(region): return state.LAST_TIP_STOP if state.jobs.has(6) else state.FIRST_TOWER
	if region==2: return state.GLOBE_STOP
	if axle_mode() or (region==3 and state.order==3): return state.tooling_stop(3)
	return state.PIER_STOP if region==1 else state.GATE_STOP

func gate_pin(progress: float, side := 0) -> Vector3:
	if state.tower_pull(region): return island.districts.docks[3].to_global(Outer.tower_tip(progress,state.jobs.has(6)))
	if region==2:
		var rise := Districts.GLOBE_RISE*smoothstep(Districts.GLOBE_START,1,progress)
		return island.districts.docks[2].to_global(Vector3.UP*(Districts.GLOBE_FOOT+rise))
	if axle_mode():
		var extension := smoothstep(Outer.SPINDLE_CAM,1,progress/gate_stop())
		var x := 1.51*(side if side else axle_side)*(1-extension)
		return island.districts.docks[3].to_global(Vector3(x,1.99,0))
	if region==1:
		var height := lerpf(Districts.TERRACE_Y,2.05,smoothstep(state.PIER_START,1,progress))
		return island.districts.docks[1].to_global(Vector3.UP*height)
	var fraction := inverse_lerp(state.HAND_LIMIT,Outer.GATE_END,progress)
	return island.districts.docks[3].to_global(Outer.GATE_ORIGIN+Outer.GATE_GRIP+fraction*Outer.GATE_TRAVEL)

func gate_mark(progress: float, side := 0) -> Vector2:
	return screen_point(gate_pin(progress,side))

func gate_blocked() -> bool:
	if gate_start>=0: return false
	if region==2:
		# The projected vertical stroke vanishes when viewed from above.
		return pitch>1.2
	if state.tower_pull(region):
		if pitch>1.2: return true
		# The three earlier towers can hide the last finial.
		for i in 5:
			var work := lerpf(state.progress(6),gate_stop(),i*.25)
			if not tide_clear(gate_pin(work),state.jobs.has(6),true): return true
		return false
	if axle_mode(): return not (axle_clear(-1) or axle_clear(1))
	if region==1:
		var dock: Node3D = island.districts.docks[1]
		var ray := camera.basis.z
		var eye := Vector2(ray.x,ray.z).normalized()
		var height := dock.to_local(gate_pin(state.progress(4))).y
		for i in range(1,Districts.HOUSES+1):
			var house: Vector3 = island.districts.house(i,-1)
			var offset := Vector2(house.x,house.z)
			if offset.dot(eye)<=0 or absf(offset.cross(eye))>0.4: continue
			var top := house.y+(Districts.steeple_height(i) if i%2 else 0.47)
			if height+1.28*tan(pitch)<top: return true
		return false
	var start := gate_pin(state.progress(6))
	var finish := gate_pin(state.GATE_STOP)
	# A shallow view can look past the sails and straight through the
	# rear miter. Sweep the full stroke against its rotating tooth tips.
	var mill: Node3D = island.districts.docks[1]
	var apex := mill.to_global(Vector3(0,Districts.SAIL_HEIGHT,-Districts.MILL_REACH))
	var clearance := Geometry3D.get_closest_points_between_segments(start,finish,apex,apex-camera.basis.z*32)
	if clearance[0].distance_to(clearance[1])<.36+.174: return true
	for i in 5:
		if not tide_clear(start.lerp(finish,i*0.25),false): return true
	return false

func gate_ready() -> bool:
	if region==1: return state.pier_remaining()>1e-7
	if region==2: return state.globe_remaining()>1e-7
	return region==3 and (state.gate_remaining()>1e-7 or state.axle_remaining()>1e-7)

func globe_radius(progress: float) -> float:
	return Districts.GLOBE_RADIUS*smoothstep(Districts.GLOBE_START,1,progress)*800/zoom

# The cam moves the globe center vertically. Keep the same pixel offset
# through the stroke, even as the sphere expands around the pickup.
func globe_offset() -> Vector2:
	return globe_grip if gate_start>=0 else Vector2.ZERO

func on_gate(p: Vector2) -> bool:
	if axle_mode(): return gate_ready() and axle_at(p)!=0
	if not gate_ready() or gate_blocked(): return false
	var progress: float = state.progress(region+3)
	var radius := maxf(22,globe_radius(progress)+3) if region==2 else 22.0
	return p.distance_to(gate_mark(progress))<radius

func drag_rim(p: Vector2):
	if gate_start>=0:
		var fraction := (p-start).dot(gate_axis)
		if region in [1,2] or axle_side or state.tower_pull(region):
			# Invert the extension cam to follow linear pointer travel.
			var first := state.PIER_START if region==1 else Districts.GLOBE_START
			if axle_side: first = Outer.SPINDLE_CAM*gate_stop()
			var last := gate_stop() if axle_side else 1.0
			if state.tower_pull(region):
				first = state.TOWER_STOP if state.jobs.has(6) else state.HAND_LIMIT
				last = first+Outer.TOWER_TRAVEL
			var a := smoothstep(first,last,gate_start)
			var b := smoothstep(first,last,gate_stop())
			var t := clampf(lerpf(a,b,fraction),0,1)
			gate_target = lerpf(first,last,0.5-sin(asin(1-2*t)/3))
			if fraction>=0.99998 or gate_target>gate_limit()-0.00001: gate_target = gate_limit()
		else:
			gate_target = gate_start+fraction*(Outer.GATE_END-gate_start)
			# A mouse can land on the gold ring but fall short by a pixel
			# when both endpoints were rounded. Keep the travel governor.
			var stop := gate_limit()
			if fraction>0 and (absf(gate_target-stop)<.00001 or (p==p.round() and p.distance_to(gate_mark(stop))<1.5)):
				gate_target = stop
		follow_gate()
		return
	if pulling_paddle:
		if not paddle_ready(): return
		var angle := blade_angle(p) if axle_mode() else clampf(paddle_angle(p),-1.35,1.35)
		# Keep the high-water mark until release. Reversing and retracing
		# the same pixels cannot pump the lift.
		if angle<=rim_angle: return
		# Measure only the motion lost at the clutch, up to the cam stop.
		var left: float = state.paddle_remaining()*state.PADDLE_RATIO
		var requested := minf(angle-rim_angle,left)
		paddle_slip += maxf(0,requested-rim_budget)
		var step := minf(requested,rim_budget)
		# A rounded sample can land just short of the end of the cam.
		# Seat only inside the frame allowance and on a forward pull.
		if step>0 and left-step<0.00001: step = left
		elif step>0 and left<=rim_budget and left>step:
			var tip := paddle_mark(blade_start+blade_travel+left,left)+blade_offset
			if p==tip.round() or p*2==(tip*2).round(): step = left
		rim_angle = angle
		var travel: float = state.pull_paddle(step)
		blade_travel += travel
		if travel>0:
			rim_budget = maxf(0,rim_budget-travel)
			rim_spent = true
			hud.timer = 0
			hud.quote_age = INF
			if not paddle_ready():
				play_sound(LATCH)
				moved = true
				abort_drag()
				save()
		return
	if region and turning_rim!=region: return
	if pulling_sail:
		if not sail_ready(): return
	elif not (turning_pinion and early_pinion()) and not (dial_ready(socket_pin>=0) if turning_dial else rim_ready()): return
	if stripe_grip:
		var step := orbit_grip.pull(p)
		var left: float = state.pinion_remaining(region)
		var rounding := minf(0.24,1.5/maxf(1,pinion_radius()*view_sine))
		# One pixel can cover several frames of travel on the far edge.
		# Recover that rounding error within the shaft's speed budget.
		var at_stop := p.distance_squared_to(orbit_grip.point(0))<=0.51
		if step>0 or (at_stop and orbit_grip.least==0 and left<=rounding):
			if region==5 and at_stop and orbit_grip.least<rounding:
				orbit_grip.least = 0
			advance_rim(p,minf(step+rounding,left-orbit_grip.least))
		return
	if turning_dial and (ellipse_grip or state.ring_drive(region) or state.dome_drive(region)):
		if ellipse_grip and region!=1 and not state.solar_cage(region):
			orbit_grip.extend_dial(self)
		var step := orbit_grip.pull(p)
		if step>0:
			if ellipse_grip or state.dome_drive(region):
				# Integer pointer samples can straddle a frame budget.
				# Recover at most one small rounding error on a new
				# forward sample, still within the same shaft-speed cap.
				var left: float = state.dial_remaining(region)*state.dial_ratio(region)
				var tolerance := roof_rounding() if roof_key() else .015
				step = minf(step+tolerance,left-orbit_grip.least)
			advance_rim(p,step)
		return
	var v := dial_vector(p) if turning_dial else rim_vector(p)
	var minimum := dial_radius()*0.3 if turning_dial else rim_radius()*0.45
	if pulling_sail:
		v = sail_plane().affine_inverse()*p
		minimum = 0.16
	if turning_pinion: minimum = pinion_radius()*0.23
	if socket_pin>=0: minimum = socket_pin_radius()*.24
	if v.length()<minimum:
		crank_pending = 0
		ratchet_slack = 0.0
		rim_valid = false
		return
	var prior := rim_angle
	var delta := wrapf(v.angle()-rim_angle,-PI,PI)
	# Keep the dial index under the pointer after a reversal. The
	# player must cross the old angle before the ratchet advances.
	rim_angle = v.angle()
	if rim_valid and absf(delta)<PI*0.5:
		# The Zodiac spindle rises during the turn. Solve the pointer
		# angle around the new center, keeping reverse travel on the pawl.
		if turning_dial and not turning_pinion and region==5 and state.projects[4]==1 and delta>ratchet_slack:
			var limit: float = state.dial_remaining(5)*state.ZODIAC_RATIO
			for i in 5:
				var travel := clampf(delta-ratchet_slack,0,limit)
				var next := (p-dial_center(travel))/Vector2(1,view_sine)
				delta = wrapf(next.angle()-prior,-PI,PI)
		elif turning_pinion and state.dial_pinion_stage(region) and state.projects[4]==1 and delta>ratchet_slack:
			var limit: float = state.pinion_remaining(5)
			for i in 5:
				var travel := clampf(delta-ratchet_slack,0,limit)
				var next := (p-pinion_center(Vector3.ZERO,travel))/Vector2(1,-view_sine)
				delta = wrapf(next.angle()-prior,-PI,PI)
		if crank_pending>0 and delta<0:
			crank_sample = p
			var undo := minf(-delta,crank_pending)
			crank_pending -= undo
			delta += undo
		delta -= ratchet_slack
		ratchet_slack = maxf(0,-delta)
		if delta<=0: return
		# The motor may have advanced while the pointer was stationary.
		if is_finite(rim_pickup) and state.couplings[turning_rim-1]:
			rim_pickup = rim_angle-delta-state.shafts[turning_rim-1]
		advance_rim(p,delta)
	else:
		crank_pending = 0
		rim_valid = true

func advance_rim(p: Vector2, delta: float):
	# The winch limits the whole frame, even across payment and regrips.
	# Overspeed input slips away. Crank quantization is handled below.
	var governed := not turning_dial or viaduct() or indexed_drive() or region in [1,2,3,4]
	if turning_pinion or governed:
		# Share a shaft-speed limit between both Orrery grips.
		var ratio: float = state.dial_ratio(2) if region==2 and (state.projects[1]==2 or state.dome_drive(region)) and turning_dial and not turning_pinion else 1.0
		if ellipse_grip and roof_key():
			# A rounded endpoint can span two frames on a shallow roof.
			# Carry only that final pixel. New pulls already measure
			# distance from the actual gear and include any shortfall.
			crank_sample = p
			if delta==0: delta = crank_pending
			var excess := maxf(0,delta-rim_budget*ratio)
			crank_pending = excess if orbit_grip.least==0 and excess<=roof_rounding() else 0.
		elif turning_dial and state.socket_drive(region):
			# A whole pixel on the shallow side of a socket gear
			# can span several frames of travel. Carry only rounding
			# error, in hand radians, before the mesh reduction.
			crank_sample = p
			delta += crank_pending
			var radius := socket_pin_radius() if socket_pin>=0 else dial_radius()
			var tolerance := minf(.14,1.5/maxf(1,radius*view_sine))
			var left: float = state.dial_remaining(region,socket_pin>=0)
			if socket_pin>=0:
				left *= absf(state.drum_step(state.Train.SOCKET_PIN))
				# Two rounded pointer samples can miss the copper stop by
				# one pixel. Charge the correction to the same governor.
				if delta>0 and absf(left-delta)<tolerance and state.first_roof_remaining(region)>0:
					delta = left
			else:
				# Both the initial grip and the last sample may be rounded.
				# Seat only at the actual gold target, still under the governor.
				if absf(left-delta)<=tolerance and p.distance_squared_to(dial_mark(left))<=.51:
					delta = left
			var excess := maxf(0,minf(delta,left)-rim_budget)
			crank_pending = excess if excess<=tolerance else 0.
			dial_slip += excess-crank_pending
		elif not turning_dial and not pulling_sail:
			# Carry at most the error from two rounded pointer samples.
			# The next frame still spends governor travel to deliver it.
			crank_sample = p
			delta += crank_pending
			var tolerance := minf(.04,1.5/maxf(1,rim_radius()*view_sine))
			var left: float = state.hand_remaining(rim_site(),true)
			# Two rounded endpoints can miss a marked stop by a pixel.
			# Seating still spends the current frame's allowance.
			if (region==1 or state.footing_stage(region) or state.open_orrery(region)) and delta>0 and absf(left-delta)<minf(.02,tolerance):
				delta = left
			var requested := minf(delta,left)
			var excess := maxf(0,requested-rim_budget)
			crank_pending = excess if excess<=tolerance else 0.
			dial_slip += excess-crank_pending
		elif turning_dial and region in [3,4]:
			# Both Lift handles share one reduced shaft, as do the mast and rails.
			ratio = state.dial_ratio(region)
			if crank_row:
				crank_sample = p
				delta += crank_pending
			# Count only lost travel up to the stop, never a reversal
			# or the overshoot of a successful stroke.
			var requested := minf(delta,state.dial_remaining(region)*ratio)
			var excess := maxf(0,requested-rim_budget*ratio)
			if crank_row:
				# At shallow angles a single pixel can span several frames.
				# Keep only a rounding-sized step while the pin is held.
				var tolerance := minf(0.34,1.5/maxf(1,dial_radius()*view_sine))
				crank_pending = excess if excess<=tolerance else 0.0
			dial_slip += excess-crank_pending
		delta = minf(delta,rim_budget*ratio)
		rim_budget = maxf(0,rim_budget-delta/ratio)
		rim_spent = true
	# The governor caps hand travel at the gripped wheel. Let the
	# actual train convert it to dial radians after applying that cap.
	if socket_pin>=0: delta *= state.dial_ratio(region)/absf(state.drum_step(state.Train.SOCKET_PIN))
	var priming := turning_pinion and early_pinion()
	if turning_pinion and not priming: delta *= state.dial_ratio(region)
	var load := pending_load()
	var seating_rail := turning_dial and region==4 and state.seating_quay()
	var moved_by: float
	if pulling_sail:
		# A screen-space round trip can leave a subpixel remainder.
		var left: float = state.sail_remaining()
		moved_by = state.turn_sail(left if absf(left-delta)<0.00001 else delta)
	elif priming: moved_by = state.turn_pinion(delta,region)
	elif turning_dial:
		# Projecting the exact stop through the camera can leave a
		# subpixel gap. Seat it before waiting for another event.
		var left: float = state.dial_remaining(region,socket_pin>=0)*state.dial_ratio(region)
		var before: float = state.brass
		moved_by = state.turn_dial(left if delta>0 and absf(left-delta)<0.00001 else delta,region,socket_pin>=0)
		if socket_pin>=0 and state.brass>before: hud.stamp_roof(state.brass-before)
	else:
		moved_by = state.turn_rim(turning_rim,delta,rim_takeover)
		if not region: overview_rim.travel += moved_by
		# The first forward stroke holds the clutch through payment.
		if moved_by>0 and state.parked_rim(region) and state.progress(region+3)<state.HAND_LIMIT-1e-8:
			rim_takeover = true
	if moved_by>0:
		if turning_dial: rim_angle = dial_vector(p).angle()
		hud.timer = 0
		hud.quote_age = INF
		var ready := sail_ready() if pulling_sail else (dial_ready(socket_pin>=0) if turning_dial else rim_ready())
		if priming: ready = early_pinion()
		# A fresh grip is required on the mast above the rail.
		if seating_rail and not state.seating_quay(): ready = false
		if not sound_load_change(load) and not ready:
			play_sound(LATCH)
		# A held Zodiac drag must never pick up the cage when it
		# becomes available on the other spindle later in the lift.
		var seated: bool = turning_dial and region==2 and state.order==2 and state.projects[1]==2
		if not ready and (not turning_dial or seated or priming or pulling_sail or state.footing_stage(region) or indexed_drive() or viaduct() or region in [3,4]):
			var offer: bool = not turning_dial and state.open_orrery(region) and not rim_ready()
			moved = true
			abort_drag()
			if offer:
				# The stop seats the rim. A separate pull
				# away from the ring can now select a drive without regripping.
				orrery_handoff = true
				connected_drag = region
				start = p
				pointer = p
			save()
			return
	rim_valid = true


func socket_face(id: int) -> Vector3:
	if id in [0,1,2] and state.levels[id]: return island.roof_socket(id,state.levels[id])+Vector3.UP*(island.SOCKET_FACE-island.SEATED_Y)
	var height := island.SOCKET_FACE
	if id==3: height += island.BELL_SEAT-island.SEATED_Y
	return state.PLOTS[id]+Vector3.UP*height

func band_site() -> int:
	if turning_band: return seating
	if state.follower_ready(): return state.workshop_order
	var id: int = state.workshop_order
	return id if state.bearing_ready(id) or state.shutter_ready(id) else 3

func gripping_shutter(id: int) -> bool:
	return shutter_grip if turning_band else state.shutter_ready(id)

func follower_wheel() -> MeshInstance3D:
	if band_site()==2: return island.jack_nut
	return island.works_pairs[state.levels[1]-1][1]

func follower_radius(id: int) -> float:
	return island.WORKS_PITCH*(state.Train.JACK_TEETH.y if id==2 else state.WORKS_TEETH.y)

func band_center() -> Vector2:
	var id := band_site()
	if id==0: return screen_point(island.mill_socket(state.levels[0])+Vector3.UP*island.LOCK_GRIP.y)
	if state.has_follower(id):
		var radius := follower_radius(id)
		return screen_point(follower_wheel().global_position+Vector3.UP*radius*0.21*1.13)
	if gripping_shutter(id): return screen_point(state.PLOTS[id]+Vector3.UP*island.SHUTTER_FACE)
	if id!=3: return screen_point(state.PLOTS[id]+Vector3.UP*island.LOCK_FACE)
	return screen_point(island.bell_ring.global_position+Vector3.UP*island.BELL_RING_FACE)

func band_radius() -> float:
	var id := band_site()
	if id==0: return island.LOCK_GRIP.x*800/zoom
	if state.has_follower(id):
		var radius := sky_grip().x if id==2 else 0.91
		return maxf(36,radius*800/zoom)
	if gripping_shutter(id): return island.SHUTTER_RADIUS*800/zoom
	if id!=3: return island.LOCK_RADIUS*800/zoom
	return island.BELL_RING_RADIUS*800/zoom

# Radius and screen angle for an arc on the exposed side of the jack.
# As copper swings in front, widen the arc around both wheels. Finish
# the blend before the angle wraps so the handle never flips sides.
func sky_grip() -> Vector2:
	var away: Vector3 = island.jack_nut.global_position-island.jack_driver.global_position
	var delta := wrapf(yaw-atan2(away.x,away.z),-PI,PI)
	var front := smoothstep(1.2,2.9,absf(delta))
	var side := delta-clampf(delta,-1.58,1.58)
	var grip := Vector2(1.12+0.77*front,PI/2+side*(1-front))
	# Before the first extension the cabin sits low over the nut.
	# Tuck the handle in and sweep left as the bow crosses the arc.
	if state.levels[2]==1:
		var low := 1.-smoothstep(.48,.66,pitch)
		var bow := low*smoothstep(1.3,1.8,delta)*(1.-smoothstep(2.35,2.65,delta))
		grip.x -= .29*bow
		grip.y += .41*bow*smoothstep(1.8,2.28,delta)
		grip.y -= .17*low*smoothstep(2.4,2.65,delta)*(1.-smoothstep(2.65,2.95,delta))
	return grip

# Center the entire stroke once. As the player turns the gear only
# the starting handle moves, keeping it under the pointer.
func follower_stop_angle() -> float:
	var id := band_site()
	var stroke := (state.FOLLOWER_STOP/state.SEAT_LIMIT-1)*state.seat_limit(id)*state.follower_ratio(id)
	return gold_grip(id).y-stroke/2

func band_ready() -> bool:
	if region or ledger or inspecting or placing or (flight and flight.is_running()): return false
	var id := band_site()
	if state.has_follower(id): return state.follower_ready()
	if id==3: return state.bell_ring_ready()
	return state.shutter_ready(id) if gripping_shutter(id) else state.bearing_ready(id)

# The mint handle rotates with the wheel. Its visible stem must accept
# the same drag as either endpoint, even when zoomed in.
func follower_handle() -> PackedVector2Array:
	var angle := follower_stop_angle()+state.follower_remaining()
	var radial := Vector2(cos(angle),sin(angle)*view_sine)
	var center := band_center()
	return PackedVector2Array([center+radial*follower_radius(band_site())*800/zoom,center+radial*band_radius()])

# The Bell has twelve enamel indices. Keep the large one under the
# pointer until it leaves the playfield, then offer another visible
# index with room for a clockwise stroke. The raised cage obscures the
# back of the ring, so start the roof gesture on the near arc.
const BAND_VIEW := Rect2(24,130,1232,550)

# Trace from the actual index towards the orthographic camera. In
# ship coordinates the silk envelope is an ellipsoid above a box.
func ship_covers_index(angle: float) -> bool:
	if not is_instance_valid(island.ship) or not island.ship.is_visible_in_tree(): return false
	var offset := Vector3.BACK.rotated(Vector3.UP,PI/2+yaw-angle)*island.BELL_RING_RADIUS
	var origin: Vector3 = island.ship.to_local(island.bell_ring.global_position+offset+Vector3.UP*island.BELL_RING_FACE)
	var ray: Vector3 = island.ship.global_basis.inverse()*camera.basis.z
	if origin.dot(ray)>2: return false
	const CABIN := AABB(Vector3(-0.8,-1.41,-0.38),Vector3(1.6,0.58,0.76))
	if CABIN.intersects_ray(origin,ray)!=null: return true
	const RADII := Vector3(1.92,1,1)
	var axis := (ray/RADII).normalized()
	var p := origin/RADII
	return (p-axis*minf(0,p.dot(axis))).length_squared()<=1

func band_grip_angle(center: Vector2, radius: float) -> float:
	var id := band_site()
	if id==0: return yaw+state.seated[0]
	if id!=3: return PI/2+yaw-island.mounts[id][3].rotation.y
	var roof := state.cap_ready()
	var primary: float = PI/3 if roof else PI/2+yaw-island.bell_ring.rotation.y
	var axes := Vector2(1,view_sine)*radius
	var fallback := INF
	var best := -1
	for j in 12:
		var angle := primary-j*TAU/12
		if not BAND_VIEW.has_point(center+Vector2.from_angle(angle)*axes): continue
		var rank := 0
		if not ship_covers_index(angle) and (not roof or sin(angle)>=0):
			if j==0: return primary
			rank = 1
			if BAND_VIEW.has_point(center+Vector2.from_angle(angle+0.7)*axes) and BAND_VIEW.has_point(center+Vector2.from_angle(angle+1.14)*axes):
				return angle
		if rank>best:
			best = rank
			fallback = angle
	return fallback

# At city zoom the mill tab and its stop can be less than 15 px apart.
# Extend only the marked spoke, preserving the physical ring as a target.
func band_guide_radius() -> float:
	var radius := band_radius()
	return maxf(62,radius) if band_site()==0 else radius

func mill_tab(angle: float, radius: float) -> Vector2:
	return band_center()+Vector2.from_angle(angle)*Vector2(1,view_sine)*radius

func mill_stop() -> float:
	return state.seat_limit(0)*state.BEARING_STOP/state.SEAT_LIMIT

func mill_guide_visible() -> bool:
	var r := band_guide_radius()
	return BAND_VIEW.has_point(mill_tab(yaw+state.seated[0],r)) and BAND_VIEW.has_point(mill_tab(yaw+mill_stop(),r))

func on_band(p: Vector2) -> bool:
	if not band_ready(): return false
	var center := band_center()
	var v := (p-center)/Vector2(1,view_sine)
	if state.has_follower(band_site()):
		if v.length()<95/zoom: return false
		if v.length()<=(follower_radius(band_site())+2*island.WORKS_PITCH)*800/zoom: return true
		var handle := follower_handle()
		if Geometry2D.get_closest_point_to_segment(p,handle[0],handle[1]).distance_to(p)<7: return true
		var stop := follower_stop_angle()
		var gap := wrapf(v.angle()-stop,-PI,PI)
		var nearest := stop+clampf(gap,0,state.follower_remaining())
		return ((Vector2.from_angle(nearest)*band_radius()-v)*Vector2(1,view_sine)).length()<13
	var radius := band_radius()
	if band_site()==0 and radius<band_guide_radius() and mill_guide_visible():
		var a := band_grip_angle(center,radius)
		var tip := mill_tab(a,band_guide_radius())
		if p.distance_to(tip)<=13: return true
		if p.distance_to(Geometry2D.get_closest_point_to_segment(p,mill_tab(a,radius),tip))<=7: return true
	if v.length()>radius*0.5 and ((v.normalized()*radius-v)*Vector2(1,view_sine)).length()<15: return true
	# On a foreshortened ellipse a radial test misses the edges of
	# the circular handle. Test its outline directly in screen pixels.
	if absf(p.x-center.x)>radius+13 or absf(p.y-center.y)>radius*view_sine+13: return false
	var angle := band_grip_angle(center,radius)
	return is_finite(angle) and p.distance_to(center+Vector2.from_angle(angle)*Vector2(1,view_sine)*radius)<=13

func carriage_center(id: int) -> Vector2:
	return screen_point(island.cranks[id].global_position)

func carriage_radius(id: int) -> float:
	return island.RADII[id]*800.0/zoom

# Pick a real graduation whose complete stroke faces the camera.
# The ring advances by the same radians the job has left to travel,
# so this endpoint stays fixed through hand input and motor takeover.
func carriage_arc(id: int) -> Vector2:
	var job: Dictionary = state.jobs[id]
	var left: float = job.left-job.angle*(1-state.ROOF_STOP)
	var span: float = job.angle*(state.ROOF_STOP-state.CARRIAGE_START)
	var stop: float = PI/2+yaw-island.cranks[id].rotation.y-left
	var pitch_angle: float = TAU/island.HOOP_MARKS
	stop -= roundf((stop-PI/2+span/2)/pitch_angle)*pitch_angle
	return Vector2(stop+left,stop)

func gold_center(id: int) -> Vector2:
	var wheel: Node3D = island.jack_nut if id==2 else island.works_pairs[state.levels[1]-1][1]
	return screen_point(wheel.global_position+Vector3.UP*follower_radius(id)*.21*1.13)

func gold_grip(id: int) -> Vector2:
	if id==2: return sky_grip()
	var pair: Array = island.works_pairs[state.levels[1]-1]
	var away: Vector3 = pair[1].global_position-pair[0].global_position
	return Vector2(.91,PI/2+yaw-atan2(away.x,away.z))

# Use the same exposed face as the pre-payment gold stroke. The
# handle can extend past the teeth to clear the cabin and copper wheel.
const GOLD_ARC := .78

func gold_radius(id: int) -> float:
	return gold_grip(id).x*800/zoom

func gold_point(id: int, angle: float, rim := false) -> Vector2:
	var r := follower_radius(id)*800/zoom if rim else gold_radius(id)
	return gold_center(id)+Vector2.from_angle(angle)*Vector2(1,view_sine)*r

# On the open Brassworks roof the whole stroke fits beside the pair.
# The airship needs a shorter grip clear of the cabin.
func gold_arc(id: int) -> Vector2:
	var middle := gold_grip(id).y
	if id==2: return Vector2(middle+GOLD_ARC,middle-GOLD_ARC)
	var travel: float = state.jobs[id].angle*state.follower_ratio(id)
	var end: float = middle-travel*(state.GOLD_STOP-state.ROOF_STOP)/2
	return Vector2(end+travel*maxf(0,state.GOLD_STOP-state.progress(id)),end)

func on_gold(id: int, p: Vector2) -> bool:
	if gold_radius(id)<28: return false
	var v := (p-gold_center(id))/Vector2(1,view_sine)
	var arc := gold_arc(id)
	var middle := (arc.x+arc.y)/2
	var gap := angle_difference(middle,v.angle())
	var sweep := (arc.x-arc.y)/2
	var nearest := middle+clampf(gap,-sweep,sweep)
	if p.distance_to(gold_point(id,nearest))<=14: return true
	if absf(gap)<=sweep+.12 and absf(v.length()*zoom/800-follower_radius(id))<=.19: return true
	var a := arc.x
	return Geometry2D.get_closest_point_to_segment(p,gold_point(id,a,true),gold_point(id,a)).distance_to(p)<8

func socket_vector(p: Vector2, id: int) -> Vector2:
	if pushing_gold and id==seating: return (p-gold_center(id))/Vector2(1,view_sine)
	if pushing_roof and state.can_push_carriage(id):
		return (p-carriage_center(id))/Vector2(1,view_sine)
	var center := band_center() if turning_band else screen_point(socket_face(id))
	return (p-center)/Vector2(1.0,view_sine)

func guide_radius() -> float:
	return 644/zoom

# The free wheel always ends at the same mark, including after a regrip.
func winch_end_angle() -> float:
	var away: Vector3 = island.jack_driver.global_position-island.jack_nut.global_position
	return PI/2+yaw-atan2(away.x,away.z)+state.seat_limit(2)*.5

func guide_hit(p: Vector2, id: int) -> bool:
	var v := socket_vector(p,id)
	var limit := guide_radius()
	if v.length()<=maxf(28,limit): return true
	# Keep the eight-pixel handle grabbable even at a grazing angle.
	return ((v-v.limit_length(limit))*Vector2(1,view_sine)).length()<=8

func socket_contains(p: Vector2, id: int) -> bool:
	return state.hand_socket(id) and guide_hit(p,id)

# The free Skyport wheel and the pickup can project to the same pixel.
# Reserve the hub for lifting, leaving the outer teeth for turning.
func pickup_core() -> float:
	return maxf(10,165/zoom)

func on_socket(p: Vector2) -> bool:
	if region or inspecting or ledger: return false
	var id := state.grip_site()
	if not socket_contains(p,id): return false
	if id==2 and state.workshop_order<0 and p.distance_to(screen_point(bench_source()))<=pickup_core():
		return false
	return true

func roof_at(p: Vector2) -> int:
	if region or inspecting or ledger or placing or not (state.jobs.has(0) or state.jobs.has(1) or state.jobs.has(2)): return -1
	if p.distance_to(screen_point(bench_source()))<=pickup_radius() or on_knob(p): return -1
	var nearest := -1
	var best := INF
	for id in 3:
		if state.can_push_carriage(id):
			var v := (p-carriage_center(id))/Vector2(1,view_sine)
			var radius := carriage_radius(id)
			if radius>=32 and v.length()>radius*0.6 and ((v.normalized()*radius-v)*Vector2(1,view_sine)).length()<=15:
				return id
			continue
		if state.can_push_gold(id):
			if on_gold(id,p): return id
			continue
		if not state.can_push_roof(id): continue
		var gap := socket_vector(p,id).length()
		if gap<best and guide_hit(p,id):
			nearest = id
			best = gap
	return nearest

# A mouse can deliver whole pixels or half pixels on a scaled viewport.
# Higher precision samples need no rounding allowance.
func pointer_grid(p: Vector2) -> float:
	if p==p.round(): return 1.
	var transform := get_viewport().get_final_transform()
	var pixel := transform*p
	if pixel.distance_squared_to(pixel.round())<.000001:
		return 1./transform.x.length()
	if p*2==(p*2).round(): return .5
	return 0.

func grip_roof(id: int, p: Vector2):
	seating = id
	pushing_roof = true
	pushing_gold = state.can_push_gold(id)
	roof_motion = 0
	roof_interval = 0
	roof_rate = 0
	roof_help_time = 0
	roof_idle = 0.0
	roof_pushed = false
	roof_target = state.jobs[id].angle-state.jobs[id].left
	roof_previous_work = roof_target
	roof_wheel_rpm = state.lift_rpm(id)
	roof_pointer = p
	roof_resolution = pointer_grid(p)
	wheel_sample = socket_vector(p,id)
	dragging = false

func sample_roof_input(delta: float):
	# A running Bell can pass a resting hand. Keep at most one input
	# window of motor travel to catch up after the player pauses.
	if turning_band and seating==3 and state.jobs.has(3):
		var travel := state.speed*state.ratio(state.drive)*state.local_ratio(3)
		band_target = maxf(band_target,state.bell_work()-travel*maxf(0,ROOF_SAMPLE_WINDOW-delta))
	# All mouse events delivered in one frame use the same starting
	# angle. Catch up to the motor just once, after the full stroke.
	if pushing_roof:
		# Average over multiple pointer packets so a 30 Hz mouse on a
		# 120 Hz display doesn't alternate between zero and fourfold RPM.
		var job: Dictionary = state.jobs[seating]
		roof_interval += delta
		if roof_interval>=0.1-1e-8:
			roof_rate = minf(ROOF_HAND_SPEED,roof_motion/roof_interval)
			# The screw follows the faster input. Sample the actual travel
			# so a slow hand or a stalled shaft cannot inflate the dial.
			var work: float = job.angle-job.left
			roof_wheel_rpm = (work-roof_previous_work)*60/(TAU*roof_interval)
			roof_previous_work = work
			roof_motion = 0
			roof_interval = 0
		roof_help_time = maxf(0,roof_help_time-delta)
		if roof_pushed:
			# Do not forgive a slow hand at each rounded mouse step.
			# Otherwise pixel jumps repeatedly overtake a faster arbor.
			if not roof_resolution: roof_target = job.angle-job.left
			roof_pushed = false
			roof_idle = 0.0
		roof_idle += delta
		# A resting hand need only overtake the most recent shaft motion.
		# Preserve the lead requirement across gaps in pointer delivery.
		var rate := state.speed*state.ratio(state.drive)*state.local_ratio(seating)
		roof_target = maxf(roof_target,job.angle-job.left-rate*maxf(0,ROOF_SAMPLE_WINDOW-delta))
	# Regrips share a single allowance. A held wheel can accumulate up
	# to one slow display frame of travel for coalesced pointer input.
	var window := ROOF_SAMPLE_WINDOW if pushing_roof else 0.04
	roof_budget = minf(window*ROOF_HAND_SPEED,roof_budget+delta*ROOF_HAND_SPEED)

func seat_motion(p: Vector2):
	if pushing_roof and not state.can_assist(seating,pushing_gold): return
	var v := socket_vector(p,seating)
	# Measure both ends relative to the roof at their own sample time.
	# A pause lets the shaft move under the hand, so rebase the grip.
	var prior := wheel_sample
	wheel_sample = v
	if pushing_roof:
		if p.is_equal_approx(roof_pointer): return
		if roof_idle>ROOF_SAMPLE_WINDOW: prior = socket_vector(roof_pointer,seating)
		roof_pointer = p
		roof_resolution = minf(roof_resolution,pointer_grid(p))
	if Geometry2D.get_closest_point_to_segment(Vector2.ZERO,prior,v).length()<95/zoom: return
	var travel := prior.angle_to(v)
	if pushing_gold or (turning_band and state.has_follower(seating)) or (pushing_roof and state.can_push_carriage(seating)): travel = -travel
	if absf(travel)>PI/2+0.0001: return
	travel -= ratchet_slack
	ratchet_slack = maxf(0,-travel)
	if travel<=0: return
	lift_audio.begin_grip(state,seating)
	if turning_band:
		# A rounded pickup and release can differ by two half-pixel
		# diagonals. Seat a hit on the mark within this frame's budget.
		if seating==0 and state.bearing_ready(0) and p==p.round():
			var stop := mill_stop()
			var left: float = stop-state.seated[0]
			if left<=roof_budget and p.distance_to(mill_tab(yaw+stop,band_guide_radius()))<=1.5:
				travel = left
		var step := minf(travel,roof_budget)
		roof_budget -= step
		if state.has_follower(seating):
			if state.turn_follower(step)>0:
				if seating==2: island.drive_jack(state)
				else: island.drive_works(state)
				hud.timer = 0
				if not state.follower_ready(): play_sound(LATCH)
			return
		if seating!=3:
			var advanced: float = state.close_shutter(seating,step) if shutter_grip else state.turn_bearing(seating,step)
			if advanced>0:
				if seating==0: island.drive_mill(state)
				island.update_bearings(state)
				island.drive_feeds(state)
				hud.timer = 0
				if not band_ready(): play_sound(LATCH)
			return
		# A held base stroke cannot wind the roof during the yoke lift.
		if cap_grip!=state.cap_ready(): return
		band_target += step
		if state.turn_bell_ring(band_target)>0:
			island.tower_progress(state)
			hud.timer = 0
			if not state.bell_ring_ready(): play_sound(LATCH)
		return
	if pushing_roof:
		# Express both travel and the speed cap at the copper arbor.
		if pushing_gold: travel /= state.follower_ratio(seating)
		roof_pushed = true
		var step := minf(travel,roof_budget)
		roof_budget -= step
		roof_motion += step
		roof_target += step
		if roof_resolution and roof_help_time<=0:
			# Require a lead larger than the combined rounding of both
			# ends of the stroke, measured at the same arbor as the cap.
			var error := 1.5*roof_resolution/maxf(1,v.length()*view_sine)
			if pushing_gold: error /= state.follower_ratio(seating)
			var job: Dictionary = state.jobs[seating]
			var work: float = job.angle-job.left
			if roof_target-work<=error: return
			# Deferred motion still shares the current input budget.
			roof_target = minf(roof_target,work+step+roof_budget)
			roof_budget = maxf(0,roof_budget-maxf(0,roof_target-work-step))
		var advance: float = state.push_roof(seating,roof_target,pushing_gold)
		if advance>0:
			roof_help_time = 0.12
			hud.timer = 0
			hud.quote_age = INF
			if not state.levels[seating]:
				island.drive_carriage(state,seating)
			else:
				island.drive_roofs(state)
			if not state.can_assist(seating,pushing_gold): play_sound(LATCH)
		return
	# Round only the final marked pixel. A short stroke holds the airship
	# without committing the player to a purchase.
	if seating==2 and state.workshop_order<0:
		var stop: float = state.seat_limit(2)
		var left: float = stop-state.seated[2]
		var screen := get_viewport().get_screen_transform()
		var radius := guide_radius()*view_sine*screen.x.length()
		if absf(left-travel)*radius<=1.5:
			var tip := screen_point(socket_face(2))+Vector2.from_angle(winch_end_angle())*Vector2(1,view_sine)*guide_radius()
			if (screen*p).distance_squared_to((screen*tip).round())<.00001:
				travel = left
	if state.seat(seating,travel)>0:
		hud.timer = 0
		island.update_bell(state)
		island.drive_roofs(state)
		island.update_bearings(state)
		island.drive_feeds(state)
		if seating==2 and state.workshop_order<0 and not state.can_seat(2):
			abort_drag()
			act(2)
		elif not state.can_seat(seating): play_sound(LATCH)

func roof_choice() -> bool:
	return roof_focused and focused_workshop in [0,1] and not region and not ledger and not inspecting and not (flight and flight.is_running()) and state.levels[1]==1 and state.sunwheel_choice()

func roof_hub() -> Vector2:
	return screen_point(mount_point(focused_workshop))

# A tap reveals the whole bench. Carry a fresh gear only if still
# holding once the camera settles. Require a new stroke in that view.
func pull_from_roof():
	fly_to(0)
	roof_handoff = true
	dragging = true
	hud.timer = 0.
	flight.tween_callback(func():
		if not roof_handoff: return
		if not state.sunwheel_choice() or state.levels[1]!=1:
			abort_drag()
			return
		start = pointer
		placing = true
		hud.pins.clear()
		island.loose.show()
		update_drag(pointer)
	)

# The central drive is shared by manual and automatic lifts. Keep
# simultaneous industrial branches on their own priority controls.
func restart_site() -> int:
	if region or state.speed!=0: return 0
	for site in [1,2]:
		if state.can_tap_reduction(site) and not island.districts.deploying.has(site): return site
	return 0

const RESTART_RADIUS := 36.

func restart_hub() -> Vector2:
	var site := restart_site()
	if not site or (restart_drag_site and restart_drag_site!=site): return Vector2.INF
	var line = island.districts.lines[site]
	var hub := screen_point(line.origin+Vector3.UP*line.GRIP_Y)
	if not Rect2(42,142,1196,492).has_point(hub) or hub.distance_to(screen_point(bench_source()))<pickup_radius()+RESTART_RADIUS: return Vector2.INF
	return hub

# Leave a straight drag to the hub unambiguous at every camera angle.
func restart_selector() -> Vector2:
	if not restart_drag_site or not state.drive: return Vector2.INF
	var hub := restart_hub()
	var center := hud.selector_center()
	if not hub.is_finite() or not Rect2(34,138,1212,502).has_point(center): return Vector2.INF
	if center.distance_to(start)<pickup_radius()+12 or center.distance_to(hub)<RESTART_RADIUS+30: return Vector2.INF
	if center.distance_to(Geometry2D.get_closest_point_to_segment(center,start,hub))<31: return Vector2.INF
	return center

func begin_hub_restart():
	restart_drag_site = restart_site()
	if not restart_drag_site: return
	for i in 2:
		var trial = state.simulation_copy()
		if i: trial.shift(false)
		trial.fit(restart_drag_site,1)
		restart_times[i] = trial.lift_path(trial,restart_drag_site+3).finish

func finish_hub_restart(engage: bool):
	var site := restart_drag_site
	var torque := restart_torque
	abort_drag()
	if not engage or not site or site!=restart_site(): return
	if torque:
		if not state.drive: return
		state.shift(false,island.pending_input())
		shifts += 1
	fit_pair(site,1)
	hud.notify("Torque + Reduction   •   Restarted" if torque else state.REGIONS[site]+" restarted   •   Free Reduction")

func offer_driver() -> bool:
	if region or placing or inspecting or ledger or tour_time>=0 or (flight and flight.is_running()): return false
	if restart_site() or state.sunwheel_partner()>=0 or state.star_supplier(1) or state.star_supplier(0): return true
	var plan := not state.starting() and state.planned_job()<0 and state.jobs.is_empty()
	for i in 4:
		if state.available(i) and (plan or state.brass>=state.cost(i)): return true
	return false

func bench_source() -> Vector3:
	if state.starting(): return island.START_SPARE
	return Vector3(0,island.belt.HEIGHT+0.123,0.926)

func mount_point(i: int) -> Vector3:
	if state.starting(): return island.START_SOCKET
	if open_bearing(i): return state.PLOTS[i]+Vector3.UP*island.SEATED_Y
	if i in [0,1,2] and state.levels[i]: return island.roof_socket(i,state.levels[i])
	if i==3: return socket_face(i)
	return state.PLOTS[i]+Vector3.UP*(1.6 if state.levels[i] else 0.26)

# Both the live quote and release use the same projected sockets.
func starter_target_limit() -> float:
	return 0.30*screen_point(island.START_SPARE).distance_to(screen_point(island.START_SOCKET))

func pickup_radius() -> float:
	var radius := maxf(24,495/zoom)+1
	return minf(radius,starter_target_limit()) if state.starting() else radius

func starter_radius() -> float:
	return maxf(26,0.71*800/zoom)

func bell_radius() -> float:
	return maxf(38,1040/zoom)

func placement_axes(id: int) -> Vector2:
	if id==3: return Vector2.ONE*minf(bell_radius(),51)
	# Frame the incoming pinion inside the wider bearing housing.
	var axes := Vector2(1,view_sine)*(0.71*800/zoom)
	if not state.starting(): return axes
	# At shallow angles the two arbors can be closer than the usual
	# minimum touch diameters. Leave room to lift and cross between them.
	var limit := starter_target_limit()-1.0
	return axes.max(Vector2(26,26)).min(Vector2(limit,limit))

# Include the line itself and allow for whole-pixel rounding.
func starter_gap(p: Vector2) -> float:
	var delta := p-screen_point(island.START_SOCKET)
	return (delta/(placement_axes(0)+Vector2.ONE)).length()


func open_bearing(id: int) -> bool:
	return id in [1,2] and not state.levels[id]

func bearing_radius() -> float:
	return maxf(26.0,0.56*800/zoom)

# Retain the circular touch target at shallow angles. Along the long
# axis the painted rim can extend beyond it. Include rounded pixels.
func drop_radius(id: int, offset: Vector2) -> float:
	if id==3: return bell_radius()+1
	if offset.is_zero_approx(): return bearing_radius()
	var axes := placement_axes(id)+Vector2.ONE
	return maxf(bearing_radius(),offset.length()/(offset/axes).length())

# At the edge of the magnetic zone, the bores coincide.
func socket_weight(gap: float, radius: float) -> float:
	var offset := radius*(1.0-smoothstep(radius,3.0*radius,gap))
	return 1.0-offset/maxf(gap,radius)

func mount_at(p: Vector2) -> int:
	if state.starting():
		return 0 if starter_gap(p)<=1 else -1
	# A projected wall can run straight across another workshop's
	# bearing. Give a direct hit on the hardware first refusal.
	var nearest := -1
	var distance := INF
	var wall := -1
	var wall_gap := bearing_radius()
	for i in 4:
		if not state.available(i): continue
		var target := screen_point(mount_point(i))
		var gap := p.distance_to(target)
		var radius := drop_radius(i,p-target)
		if gap<=radius and gap<distance:
			nearest = i
			distance = gap
		if i<3 and state.levels[i]:
			var body := screen_point(state.PLOTS[i]+Vector3.UP*1.1)
			var d := p.distance_to(Geometry2D.get_closest_point_to_segment(p,body,target))
			if d<wall_gap:
				wall = i
				wall_gap = d
	return nearest if nearest>=0 else wall

# The deployment cam keeps turning if the player leaves the guided
# camera. Use the physical crossing for both key and pointer input.
func bridge_connecting() -> bool:
	return region>0 and island.districts.deploying.has(region)

func port_radius() -> float:
	return maxf(30.0,520.0/zoom)

func port_at(p: Vector2) -> int:
	var nearest := 0
	var distance := port_radius()
	for slot in [1,2]:
		var d := p.distance_to(pair_center(p,slot))
		if d<distance:
			nearest = slot
			distance = d
	return nearest

# At wide zoom a wheel and its hub can be only 43 pixels apart.
# Split overlapping hit areas at the nearer visible center.
func pair_center(p: Vector2, slot: int) -> Vector2:
	var wheels = island.districts.lines[region].wheels[slot-1]
	var a := screen_point(wheels[0].global_position)
	var b := screen_point(wheels[1].global_position)
	return a if p.distance_squared_to(a)<p.distance_squared_to(b) else b

func hub_hit(p: Vector2, slot: int, drop := false) -> bool:
	var hub := screen_point(island.districts.lines[region].origin)
	var radius := maxf(32,445/zoom) if drop else maxf(30,405/zoom)
	return p.distance_to(hub)<radius and (not slot or p.distance_to(hub)<p.distance_to(pair_center(p,slot)))

# A shallow view can compress the entire stroke to 13 px. Leave
# room for rounding at both ends without accepting a 10 px slip.
func clutch_travel(a: Vector2, b: Vector2) -> float:
	return clampf(a.distance_to(b)-1.5,11,14)

func hub_drop(p: Vector2) -> bool:
	if not (releasing or spare_pair) or not hub_hit(p,port_at(p),true): return false
	# Measure hand travel in the original view, even when the camera
	# follows a pull from a gear toward an offscreen hub.
	var hub := screen_point(island.districts.lines[region].origin)-pair_shift
	return p.distance_to(start)>=clutch_travel(start,hub) and (p-start).dot(start.direction_to(hub))>=8

# Only a seated free-spinning input can select the other main ratio.
# Keep the original drive running until release. A narrow track keeps
# a pull back toward the spare gears available for cancellation.
const FORK_GRIP := 24.
func test_shift_end() -> Vector2:
	if region!=1 or connected_drag!=1 or releasing or not spare_pair or state.test_input()!=spare_pair: return Vector2.INF
	if not state.can_test_clutch(): return Vector2.INF
	# Compare through funding and spring expiry. An idle shaft can turn
	# a free gear that would stall as soon as the drum takes the load.
	if state.projects[0]==2:
		hud.lift_times(state,1)
		if not is_finite(hud.lift_paths[1][spare_pair-1].finish): return Vector2.INF
	var line = island.districts.lines[1]
	var hub := screen_point(line.origin)
	var side := -1 if state.drive else 1
	var end := hub+Vector2(side*(maxf(32,445/zoom)+74),0)
	# The Windmill camera puts the small Reduction wheel just left of
	# the hub. Keep the same direction but let the track slope below it.
	for y in [hub.y,minf(662.,hub.y+60.),maxf(142.,hub.y-60.)]:
		end.y = y
		var zone := test_shift_zone(end)
		if not Rect2(12,108,1256,588).encloses(zone) or zone.intersects(hud.torque_panel()): continue
		if shift_track_clear(line,hub,end,zone): return end
	return Vector2.INF

func shift_track_clear(line,hub: Vector2,end: Vector2,zone: Rect2) -> bool:
	var margin := port_radius()
	for pair in line.wheels:
		for i in 2:
			var wheel := screen_point(pair[i].global_position)
			if zone.grow(margin).has_point(wheel): return false
			if Geometry2D.get_closest_point_to_segment(wheel,hub,end).distance_to(wheel)<margin+8: return false
	return true

func test_shift_zone(end: Vector2) -> Rect2:
	var zone := Rect2(end-Vector2(FORK_GRIP,32),Vector2(224,64))
	if state.drive: zone.position.x = end.x+FORK_GRIP-zone.size.x
	return zone

func test_shift_track(p: Vector2) -> bool:
	var end := test_shift_end()
	if not end.is_finite(): return false
	var hub := screen_point(island.districts.lines[1].origin)
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p,hub,end))<=FORK_GRIP

func test_shift_drop(p: Vector2) -> bool:
	var end := test_shift_end()
	return end.is_finite() and end.distance_to(p)<=FORK_GRIP

func cam_drop(p: Vector2) -> bool:
	if cam_project<0 or not spare_pair or connected_drag!=region or not state.can_pair_cam(region): return false
	if state.projects[4]!=cam_project or p.distance_to(start)<16 or not Rect2(0,105,1280,599).has_point(p): return false
	return port_at(p)==3-spare_pair and not hub_hit(p,3-spare_pair,true)

# At low camera angles the center of a pair can project onto
# the release-safe rim. Mark a reachable tooth on the same pair.
func orrery_target(slot: int) -> Vector2:
	if not orrery_handoff: return Vector2.INF
	var line = island.districts.lines[2]
	var center := screen_point(line.ports[slot-1])
	var picks := [center]
	var panel := hud.torque_panel().grow(13)
	for i in 2:
		var p := screen_point(line.wheels[slot-1][i].global_position)
		picks.append(p)
		picks.append(p+rim_center().direction_to(p)*10.)
	for p: Vector2 in picks:
		if not Rect2(18,124,1244,560).has_point(p) or panel.has_point(p): continue
		var clear := true
		for offset in [Vector2.ZERO,Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
			if pair_drop(p.round()+offset*6)!=slot:
				clear = false
				break
		if clear: return p.round()
	return Vector2.INF

func pair_drop(p: Vector2) -> int:
	if p.distance_to(start)<11: return 0
	var slot := port_at(p)
	if not slot or hub_hit(p,slot): return 0
	if orrery_handoff:
		if not state.open_orrery(region) or state.hand_remaining(2,true)>1e-7: return 0
		if not Rect2(0,105,1280,599).has_point(p) or p.distance_to(start)<32: return 0
		# Leave the rim before fitting a pair, even in an oblique view.
		if absf(rim_vector(p).length()-rim_radius())<=maxf(18.,rim_radius()*.13): return 0
		return slot
	var hub := screen_point(island.districts.lines[region].origin)
	var gear := pair_center(p,slot)
	if p.distance_to(start)<clutch_travel(hub,gear) or (p-start).dot(hub.direction_to(gear))<8: return 0
	return slot

var hauling := false
var haul_start := 0.0
var haul_limit := 1.0
var haul_span := 0.0
var haul_origin := Vector2.ZERO
const MIN_HAUL_SPAN := 80.0

func yoke_point(height: float) -> Vector2:
	return screen_point(island.yoke_center(height))

func yoke_height() -> float:
	return state.frame_extension(state.bell_fraction())

# At a steep pitch the final lift can project to just three pixels.
# Attach an extended pull to the casting only when necessary. The
# pickup always starts on the actual handle, including after a regrip.
func yoke_span() -> float:
	return maxf(MIN_HAUL_SPAN,yoke_point(0).y-yoke_point(1).y)

func haul_point(height: float) -> Vector2:
	if hauling: return haul_origin+Vector2.UP*(height*haul_span)
	var current := yoke_height()
	return yoke_point(current)+Vector2.UP*((height-current)*yoke_span())

func can_haul() -> bool:
	return state.raising_bell() and not region and not ledger and not inspecting and not placing and not (flight and flight.is_running())

func haul(p: Vector2):
	# Freeze the scale at pickup so a window resize cannot add travel.
	lift_audio.begin_grip(state,3)
	# Keep the first detent when the pointer overshoots it, even if
	# payment happens before the button comes up.
	var height := haul_start+(start.y-p.y)/haul_span
	if state.workshop_order==3 and height>=haul_limit:
		haul_start = haul_limit
		start.y = p.y
	if state.raise_yoke(height)>0:
		island.tower_progress(state)
		if not state.raising_bell(): play_sound(LATCH)

# Only pick up the engaged pair or its hub once the shaft stops.
# The spare pair can be moved while the other one works.
func map_reduction(id: int) -> bool:
	return state.jobs.has(id+3) and state.couplings[id-1]==2 and state.speed==0 \
		and state.overloaded() and state.lift_weight(id+3)>0 \
		and not island.districts.deploying.has(id)

# Fresh placements from Overview must never displace an existing order.
func map_buildable(id: int) -> bool:
	if id<=0 or not state.region_open(id) or state.complete(id): return false
	if state.planned_job()>=0 or island.districts.deploying.has(id): return false
	if state.jobs.is_empty(): return true
	# Only the two Bell branches can share a live drive here. A plan
	# that funds after the other lift finishes is safe to place too.
	var other := 7-id
	return id in [3,4] and state.jobs.size()==1 and state.jobs.has(other+3) \
		and state.couplings[other-1]!=0 and not (state.speed==0 and state.overloaded())

# A stalled single lift still accepts the spare at the main selector.
# Shared stalls and pulls from the hub keep their local recovery path.
func stalled_swap(id: int) -> bool:
	return state.drive and map_reduction(id) and id==state.live_district()

func map_ready(id: int) -> bool:
	if shared_spare: return id==connected_drag and state.shared_drive() and spare_pair!=state.couplings[id-1]
	if swap_step>=0:
		return id==state.live_district() and state.projects[id-1]==swap_step and state.jobs.has(id+3) and spare_pair!=state.couplings[id-1]
	if priority_drag: return state.shared_drive() and id==connected_drag
	if map_project>=0: return map_buildable(id) and state.projects[id-1]==map_project
	return id>0 and state.jobs.has(id+3) and (not state.couplings[id-1] or map_reduction(id))

# Keep the camera and the clutch still until the pointer reaches the
# opposite end. A short tap retains the normal district visit.
func map_pickup(hit, p: Vector2) -> bool:
	if region or not (hit is String and hit.begins_with("visit")): return false
	var id := int(hit.substr(5))
	var fresh := map_buildable(id)
	if island.districts.deploying.has(id) or hud.pins.get(hit,Rect2()).has_point(p): return false
	var part := hud.bridge_part(p,id)
	if part<0: return false
	var shared: bool = id in [3,4] and part==0 and state.shared_drive()
	# Only the spare is draggable under power. Leave the engaged gears
	# and hub free for camera motion, and keep stalled recovery intact.
	if part>0 and id in [3,4] and state.shared_drive() and part!=state.couplings[id-1]:
		shared_spare = true
	elif not shared and not fresh and (not map_ready(id) or (part==1 and stalled_swap(id))):
		if not part or id!=state.live_district() or not state.jobs.has(id+3) or part==state.couplings[id-1]: return false
		swap_step = state.projects[id-1]
	priority_drag = shared
	# Pulling from the engaged pair is like pulling from its hub.
	if fresh: map_project = state.projects[id-1]
	spare_pair = 0 if map_project<0 and part==state.couplings[id-1] else part
	connected_drag = id
	pointer = p
	return true

func map_drop(p: Vector2) -> int:
	if region or not connected_drag or p.distance_to(start)<9: return 0
	if not map_ready(connected_drag): return 0
	if priority_drag and not map_reduction(connected_drag): return 0
	if not Rect2(0,105,1280,599).has_point(p): return 0
	var part := hud.bridge_part(p,connected_drag)
	var slot := maxi(0,part)
	if spare_pair: slot = spare_pair if part==0 else 0
	return 0 if map_project<0 and slot==state.couplings[connected_drag-1] else slot

# The central selector changes the main drive as well as the pair.
# A local hub wins when the two targets overlap in the camera.
func swap_at_selector(p: Vector2) -> bool:
	if swap_step<0 or not map_ready(connected_drag) or p.distance_to(start)<9: return false
	return hud.on_selector(p) and hud.bridge_part(p,connected_drag)<0 and hud.selector_visible()

func queue_bridge() -> int:
	if region or map_project<0 or not spare_pair or connected_drag not in [3,4]: return 0
	var active := 7-connected_drag
	if not state.jobs.has(active+3) or not map_ready(connected_drag): return 0
	return active

func queue_drop(p: Vector2) -> bool:
	var active := queue_bridge()
	if not active or p.distance_to(start)<9 or not Rect2(0,105,1280,599).has_point(p): return false
	# Keep the local fitting in charge when a shallow view overlaps hubs.
	return hud.bridge_part(p,connected_drag)<0 and hud.bridge_part(p,active)==0

func prioritize(first: int):
	if not state.shared_drive(): return
	var route: Dictionary = state.bridge_finish(first)
	if not is_finite(route.finish):
		hud.notify("This route stalls   •   Tap the bar under Wind for torque")
		return
	if not state.give_priority(first): return
	hud.quote_age = INF
	hud.production.stamp.clear()
	hud.notify(state.REGIONS[first]+" first   •   "+state.REGIONS[7-first]+" waits")
	play_sound(LATCH)
	save()

func release_map_pair(p: Vector2):
	var id := connected_drag
	var tap := not moved and start.distance_to(p)<9
	var slot := map_drop(p)
	var project := map_project
	if shared_spare and not tap:
		var target: int = hud.production.torque.priority.destination(self,p)
		var pair := spare_pair
		abort_drag()
		if target<0: return
		var path := state.shared_pair_path(id,pair,target)
		if not is_finite(path.get("finish",INF)):
			hud.notify("Would stall   •   Gears unchanged")
			return
		if state.fit_shared(id,pair,target,island.pending_input()):
			if not target: shifts += 1
			hud.quote_age = INF
			hud.notify("%s   •   Drum max %.1f N·m"%[state.REGIONS[id],path.capacity])
			play_sound(SHIFT)
			save()
		return
	if swap_step>=0 and (slot or swap_at_selector(p)):
		var choice := spare_pair+2*int(state.drive if slot else not state.drive)
		abort_drag()
		change_district_pair(choice)
		return
	if priority_drag and not tap and not slot:
		var send: bool = hud.production.torque.priority.aimed(self,p)
		abort_drag()
		if send: prioritize(7-id)
		return
	if not tap and hud.cut_cam.district_menu:
		var limit := hud.cut_cam.limit_at(self,p)
		if not limit:
			abort_drag()
			return
		var supply := hud.cut_cam.supply_at(self,p)
		var quote := state.district_path(id,spare_pair,limit,supply)
		var armed := is_finite(quote.get("finish",INF)) and state.start_district(id,spare_pair,limit,supply)
		abort_drag()
		if armed:
			island.sample_builds(state)
			hud.notify(state.REGIONS[id]+"   •   Orders through "+state.PROJECTS[id-1][limit-1])
			play_sound(LATCH)
			save()
		else: hud.notify("Drive would stall   •   No orders placed")
		return
	var route: int = -1 if tap else hud.cut_cam.target(self,p)
	if route>=0 and hud.cut_cam.opening(self):
		var plan := state.pair_route(id,spare_pair,route)
		var valid: bool = is_finite(plan.get("finish",INF)) and (route!=1 or plan.get("fine",false))
		var armed := valid and state.plan_pair(id,spare_pair,route)
		abort_drag()
		if armed:
			island.sample_builds(state)
			hud.notify(hud.cut_cam.TITLES[route]+"   •   Both lifts planned")
			play_sound(LATCH)
			save()
		else: hud.notify("Route unavailable   •   No brass spent")
		return
	if route==0: slot = spare_pair
	if route==1:
		# Recompute on release. A moving drum can pass the last viable
		# tooth while the player is dragging. Never buy a different plan.
		var result := state.bridge_route(id,spare_pair,1)
		var latched: bool = result.get("fine",false) and state.stage_cut(id,spare_pair)
		abort_drag()
		if latched:
			island.sample_builds(state)
			hud.notify("Windmill set   •   Pay at engagement")
			play_sound(LATCH)
			save()
		else: hud.notify("Missed the cut   •   No brass spent")
		return
	var queued := not tap and (route==2 or (route<0 and queue_drop(p))) and state.stage_after(id,spare_pair)
	abort_drag()
	if queued:
		island.sample_builds(state)
		hud.notify(state.job_name(id+3)+" queued   •   No brass spent yet")
		play_sound(LATCH)
		save()
	elif tap: fly_to(id)
	elif slot and project>=0: fit_project(id,project,slot)
	elif slot: fit_pair(id,slot)

# Aim between the bearing and the sleeping tower so both accept the drop.
func dawn_target() -> Vector2:
	return screen_point(state.North.center(0)+Vector3.UP*1.15)

func dawn_radius() -> float:
	return maxf(27,2.35*800/zoom)

func dawn_visible() -> bool:
	if region or inspecting or ledger or north.browsing or not north.visible or not north.dormant: return false
	if not state.complete(5) or state.north_site>=0 or state.north[0] or not state.jobs.is_empty() or state.planned_job()>=0: return false
	if not north.dormant.visible or (flight and flight.is_running()): return false
	var area := Rect2(0,105,1280,599)
	var gate_radius := dawn_radius()
	var sun_margin: float = hud.sun_radius()+5
	# A close-up can be wider than the usable viewport. Shrinking the
	# picking rectangle past zero would give an invalid hit test.
	if 2*maxf(gate_radius,sun_margin)>=area.size.y: return false
	var gate := dawn_target()
	var sun := sun_point()
	return area.grow(-gate_radius).has_point(gate) and area.grow(-sun_margin).has_point(sun) and gate.distance_to(sun)>gate_radius+hud.sun_radius()+32

func dawn_drop(p: Vector2) -> bool:
	return dawn_visible() and p.distance_to(dawn_target())<=dawn_radius()

func abort_drag():
	hud.production.rollers.cross_from = -1
	hud.production.pressed = -1
	hud.production.torque.close()
	hud.production.spring_fork.held = false
	hud.production.spring_fork.moving = false
	hud.production.rollers.held = false
	hud.production.gears.slot = -1
	hud.production.press_view.grip = -1
	if state.test_slot: state.test_clutch(0)
	linking_dawn = false
	north.held = -1
	north.die_source = -1
	north.freight_drag = false
	north.pawl_index = -1
	north.relay_down = -1
	north.fitting = false
	north.chart.cancel()
	north.music.cancel()
	north.works_ui.cancel()
	north.mill.holding = 0
	north.yard.held = -1
	north.bridge.held = -1
	north.lathe.held = -1
	north.garden.held = -1
	north.hive.held = -1
	north.arcade.held = -1
	north.atlas.held = -1
	north.ice.held = -1
	north.gale.held = -1
	north.cutter.held = -1
	north.coast.held = -1
	north.fjord.held = -1
	north.sunpress.held = -1
	north.ridge.held = -1
	north.foundry.held = -1
	north.opal.held = -1
	north.loom.held = -1
	north.dial.held = -1
	north.rain.held = -1
	north.highlift.held = -1
	north.junction.held = -1
	north.sunline.held = -1
	north.hours.held = -1
	north.weir.held = -1
	north.road.held = -1
	north.engraver.held = -1
	north.choir.held = -1
	north.span.held = -1
	north.gallery.held = -1
	north.organ.held = -1
	# A release after losing focus still belongs to the workshop stroke.
	if north.polish.down or north.primer.down: north.hand_down = true
	north.polish.cancel()
	north.primer.cancel()
	north.assist.release()
	if not region and connected_drag: moved = true
	panning = false
	hauling = false
	if seating>=0: moved = true
	seating = -1
	turning_band = false
	pushing_roof = false
	pushing_gold = false
	if turning_rim: state.release_rim(turning_rim)
	turning_rim = 0
	rim_takeover = false
	rim_pickup = INF
	orrery_handoff = false
	gate_start = -1
	axle_side = 0
	turning_dial = false
	ellipse_grip = false
	stripe_grip = false
	turning_pinion = false
	socket_pin = -1
	crank_row = 0
	crank_pending = 0
	ratchet_slack = 0.0
	dial_slip = 0.0
	paddle_slip = 0.0
	pulling_paddle = false
	pulling_sail = false
	releasing = false
	pair_pan = Vector2.ZERO
	pair_progress = 0.0
	pair_shift = Vector2.ZERO
	spare_pair = 0
	hud.production.torque.pull = {}
	hud.production.torque.lift.held = []
	hud.production.torque.lift.press_pick = []
	hud.production.torque.lift.via_hub = false
	cam_project = -1
	restart_pick = 0
	drum_pick = []
	rescue_pick = []
	compound_pick = []
	sail_pick = []
	rescue_label = ""
	cam_pick = Vector2i.ZERO
	punch_pick = ""
	district_pick = ""
	payment_pick = Vector3i.ZERO
	payment_label = false
	shared_pick = false
	torque_pick = -1
	clutch_action = []
	mill_pick = -1
	opening_pick = -1
	hud.cut_cam.district_menu = false
	connected_drag = 0
	priority_drag = false
	shared_spare = false
	map_project = -1
	swap_step = -1
	if placing: island.preview_roof(0,0)
	placing = false
	restart_drag_site = 0
	restart_torque = false
	roof_handoff = false
	first_socket = -1
	reverse_opening = false
	fit_shift = false
	supplier_step = -1
	dock_via = -1
	bell_via = 0
	bell_mill = false
	fit_passed = false
	rest_time = 0.0
	rest_site = -1
	rest_roof = -1
	rest_lift = 0.0
	hidden_drive.hide()
	island.loose.hide()
	island.spare.visible = not state.levels[0]
	winding = false
	winding_hub = 0
	holding_knob = false
	crank_offset = Vector2.ZERO
	dragging = false

func fit_hub() -> Vector2:
	# The transfer from a roof starts next to the selector. Route the
	# loose pinion over the exposed winding arbor farther out instead.
	if sunwheel_fit(): return screen_point(island.handle.global_position+Vector3.UP*.17)
	return screen_point(island.pairs[int(state.drive)][1].global_position+Vector3.UP*.245)

func first_roof_fit() -> bool:
	return placing and state.bench_choice() and state.available(0) and state.available(1)

func sunwheel_fit() -> bool:
	return placing and state.levels[1]==1 and state.sunwheel_choice()

# A straight throw to any part of either roof or its wall should
# never count as a shift. Project the hub onto each possible corridor.
func roof_shift_radius(hub: Vector2) -> float:
	var reach := minf(270./zoom,hub.distance_to(start)-pickup_radius())
	for i in 2:
		var top := screen_point(mount_point(i))
		var foot := screen_point(state.PLOTS[i]+Vector3.UP*1.1)
		var triangle := PackedVector2Array([start,top,foot])
		if Geometry2D.is_point_in_polygon(hub,triangle): return 0.
		var pad := maxf(bearing_radius(),placement_axes(i).x+1.)+6.
		for edge in 3:
			var point := Geometry2D.get_closest_point_to_segment(hub,triangle[edge],triangle[(edge+1)%3])
			reach = minf(reach,hub.distance_to(point)-pad)
	return reach if reach>=14. else 0.

func fit_shift_radius() -> float:
	if not placing or not (state.starting() or first_roof_fit() or sunwheel_fit()): return 0.
	var hub := fit_hub()
	if not Rect2(40,145,1200,510).has_point(hub): return 0.
	if sunwheel_fit(): return roof_shift_radius(hub)
	if not state.starting():
		# A straight throw stays inside the convex hull of the grip and
		# both drop discs. Separate the hub from all three by one line.
		var roof := screen_point(mount_point(0))
		var wall := screen_point(state.PLOTS[0]+Vector3.UP*1.1)
		var direction := start.direction_to(roof.lerp(wall,.5))
		var normal := direction.orthogonal()
		if normal.dot(hub-start)<0: normal = -normal
		var space := 0.
		for slope in [0.,.25,.5,1.,2.]:
			var n := (normal-direction*float(slope)).normalized()
			space = maxf(space,minf(n.dot(hub-start),minf(
				n.dot(hub-roof)-maxf(bearing_radius(),placement_axes(0).x+1.),
				n.dot(hub-wall)-bearing_radius())))
		var reach := minf(230./zoom,minf(space-6.,hub.distance_to(start)-pickup_radius()))
		# The spare can now go directly to the first press as well.
		# Every straight drop lies inside this capsule around its axis.
		var press := screen_point(mount_point(1))
		var near := Geometry2D.get_closest_point_to_segment(hub,start,press)
		reach = minf(reach,hub.distance_to(near)-maxf(bearing_radius(),placement_axes(1).x+1.)-6.)
		return reach if reach>=14. else 0.
	# Protect every straight throw, even to the edge of the socket.
	# The tangent to its bounding circle cuts off the optional detour.
	var axis := screen_point(island.START_SOCKET)-start
	var offset := hub-start
	var sine := (placement_axes(0).x+1.)/maxf(1.,axis.length())
	if sine>=1.: return 0.
	axis = axis.normalized()
	var room := absf(offset.cross(axis))*sqrt(1.-sine*sine)-offset.dot(axis)*sine
	var radius := minf(230./zoom,room-5.)
	if radius<14. or offset.length()<pickup_radius()+radius: return 0.
	if hub.distance_to(screen_point(island.START_SOCKET))<starter_radius()+radius: return 0.
	return radius

func plan_fit_shift():
	fit_passed = true
	fit_shift = not fit_shift
	play_sound(SEAT)

# Lift the bore clear before sliding, then center it over the
# receiving arbor before lowering. Reversing traces the same path.
func carry_starter(p: Vector2):
	var origin := island.START_SPARE
	var socket := island.START_SOCKET
	var center := screen_point(socket)
	var axes := placement_axes(0)+Vector2.ONE
	var gap := ((p-center)/axes).length()
	var radius := starter_radius()
	var travel := p.distance_to(start)/radius
	island.loose.show()
	if travel==0:
		island.loose.position = origin
		return
	if gap<=1:
		island.loose.position = socket
		return
	# Scale both clearance zones to fit the free screen distance from
	# the actual grab to the socket edge. Leave most of it for sliding.
	var room := start.distance_to(center)-maxf(axes.x,axes.y)
	var scale := clampf(room/(radius*2.8),0.01,1.0)
	var edge := 0.28*scale
	var distance := p.distance_to(center)/radius
	var left := distance*(1.0-1.0/gap)
	# A low view foreshortens the deck. Where there is room to slide,
	# keep the wheel above the shaft longer and delay socket alignment.
	var delay := 2.0*maxf(0,0.75-view_sine)*smoothstep(1.5,3.5,room/radius)
	var lift := smoothstep(0,0.67*scale,minf(travel,left/(1.0-0.14*delay)))
	var away := maxf(0,travel-edge)
	var approach := maxf(0,left-edge)
	var from := screen_point(origin)+(p-start)*(away/travel)
	var to := center+(p-center)*(approach/distance)
	# Delay the pull toward the socket. Compensate for the lift sooner
	# on short throws, but limit parallax over the raised shaft.
	var projected := from.lerp(to,pow(away/maxf(0.001,away+approach),1.55+delay))
	var follow := minf(1.0,minf(away,approach)/clampf(room/(radius*2.3),1.10,1.36))
	# Over the selector, keep the lifted bore under the pointer. Blend
	# only after the spare has cleared both attachment posts.
	if placing and lift>=1.:
		var reach := fit_shift_radius()
		if reach>0:
			var blend := 1.-smoothstep(0.,2.*reach,p.distance_to(fit_hub()))
			projected = projected.lerp(p,blend*smoothstep(.55,1.64,minf(away,approach)))
	var ray := camera.project_ray_origin(projected)
	var direction := camera.project_ray_normal(projected)
	# The upper shaft ends at 0.865. At full travel the gear underside
	# clears it by 0.028, even when the pointer crosses the shaft center.
	var height := 0.77*lift
	var plane := ray+direction*((origin.y+height*follow-ray.y)/direction.y)
	island.loose.position = plane+Vector3.UP*(height*(1-follow))

# A wall hit or a straight throw past a foreshortened workshop
# must never order both. Start a route only in the bore itself.
func trace_socket(p: Vector2) -> int:
	if not first_roof_fit(): return -1
	var site := mount_at(p)
	if site not in [0,1]: return -1
	var center := screen_point(mount_point(site))
	if center.distance_to(p)>bearing_radius()*.72: return -1
	var other := screen_point(mount_point(1-site))
	if center.distance_to(Geometry2D.get_closest_point_to_segment(center,start,other))<=bearing_radius()+placement_axes(0).x: return -1
	return site

func opening_first(p: Vector2) -> int:
	if not opening_drop(p): return -1
	return 1-first_socket if reverse_opening else first_socket

func opening_drop(p: Vector2) -> bool:
	if first_socket<0 or not first_roof_fit(): return false
	var other := 1-first_socket
	var delta := p-screen_point(mount_point(other))
	return delta.length()<=drop_radius(other,delta) and mount_at(p)==other

# A roof alone buys one level. Only a second, distinct contact on the
# Bell can authorize the remaining supplier levels and the tower.
func bell_mill_grip() -> Vector2:
	if not placing or bell_via or not state.bell_routes() or not state.available(0): return Vector2.INF
	var mill := screen_point(mount_point(0))
	if not Rect2(36,144,1208,494).has_point(mill) or mount_at(mill)!=0: return Vector2.INF
	for supplier in [1,2]:
		var roof := screen_point(mount_point(supplier))
		if mill.distance_to(Geometry2D.get_closest_point_to_segment(mill,start,roof))<bearing_radius()*1.4: return Vector2.INF
	return mill

func dock_target() -> Vector2:
	if not placing or dock_via<0 or not state.dock_routes(): return Vector2.INF
	var center := screen_point(mount_point(2))
	var r := bearing_radius()
	if not Rect2(12,107,1256,586).grow(-r).has_point(center): return Vector2.INF
	if center.distance_to(start)<r+pickup_radius() or mount_at(center)>=0: return Vector2.INF
	# A straight throw at the dormant dock must not silently authorize
	# a roof that happens to project across the path.
	var roof := screen_point(mount_point(dock_via))
	if roof.distance_to(Geometry2D.get_closest_point_to_segment(roof,start,center))<=1.85*r: return Vector2.INF
	return center

func dock_drop(p: Vector2) -> bool:
	return dock_via>=0 and p.distance_to(dock_target())<=bearing_radius() and mount_at(p)<0

func bell_target() -> Vector2:
	if not placing or not bell_via or not state.bell_routes(): return Vector2.INF
	var center := screen_point(mount_point(3))
	if not Rect2(48,151,1184,501).has_point(center): return Vector2.INF
	if mount_at(center)>=0 or center.distance_to(start)<bell_radius()+pickup_radius(): return Vector2.INF
	return center

func bell_drop(p: Vector2) -> bool:
	return bell_via!=0 and p.distance_to(bell_target())<=bell_radius() and mount_at(p)<0

func update_drag(p: Vector2):
	if restart_drag_site and not restart_torque and p!=pointer:
		var selector := restart_selector()
		if selector.is_finite() and selector.distance_to(Geometry2D.get_closest_point_to_segment(selector,pointer,p))<=21:
			restart_torque = true
			play_sound(LATCH)
	if placing and not fit_passed and p!=pointer:
		var radius := fit_shift_radius()
		if radius>0:
			var hub := fit_hub()
			if Geometry2D.get_closest_point_to_segment(hub,pointer,p).distance_to(hub)<=radius:
				plan_fit_shift()
	if connected_drag==1 and p!=pointer: hud.production.rollers.trace_feed(self,p)
	if region and spare_pair and connected_drag: hud.production.torque.lift.trace_hub(self,p)
	pointer = p
	if connected_drag and hud.cut_cam.district_drop(self,p): hud.cut_cam.district_menu = true
	if connected_drag and start.distance_to(p)>=(8 if region else 9): moved = true
	if placing:
		if restart_drag_site:
			carry_gear(-1,p,0.)
			return
		var site := mount_at(p)
		if first_socket<0 and site>=0: first_socket = trace_socket(p)
		if reverse_opening and not opening_drop(p): reverse_opening = false
		if site in [0,1] and state.dock_routes() and p.distance_to(screen_point(mount_point(site)))<=bearing_radius()*.85:
			if dock_via!=site: play_sound(LATCH)
			dock_via = site
		if site==0 and p.distance_to(bell_mill_grip())<=bearing_radius()*.72 and not bell_mill:
			bell_mill = true
			play_sound(LATCH)
		if site in [1,2] and state.bell_routes() and p.distance_to(screen_point(mount_point(site)))<=bearing_radius()*.85:
			bell_via = site
		if bell_drop(p): site = 3
		if state.starting():
			carry_starter(p)
		elif site==3:
			island.preview_roof(0,0)
			island.loose.visible = not island.bell_insert.is_visible_in_tree()
			island.loose.position = state.PLOTS[3]+Vector3.UP*island.BELL_SEAT
		else:
			carry_gear(site,p,0.0)

# Sample both during pointer events and between events. Crossing a wall
# keeps the gear in hand. Holding on one guides it up to the spindle.
func carry_gear(site: int, p: Vector2, delta: float):
	var radius := bearing_radius()
	var travel := p.distance_to(start)
	var grip := Vector2.ZERO if roof_handoff else screen_point(bench_source())-start
	var projected := p+grip*(1-smoothstep(0,1.5*radius,travel))
	var free := camera.project_position(projected,23.0)
	if restart_drag_site:
		island.loose.position = free
		return
	var roof: bool = site in [0,1,2] and state.levels[site]>0
	var occupied: bool = site>=0 and (state.seated[site]>0 or state.workshop_order==site or (site==2 and roof))
	var pose := free
	for i in [1,2]:
		if not open_bearing(i) or not (state.available(i) or (i==2 and dock_target().is_finite())): continue
		var socket := mount_point(i)
		var center := screen_point(socket)
		# This is a reservation. Keep the loose gear above the dormant
		# buildings until the supplier actually delivers the screw.
		if i==2 and not state.available(i): socket = camera.project_position(center,23.)
		var gap := p.distance_to(center)
		# Fade the pull sooner when a roof projects across the bed.
		# Keep the full drop radius, even in a shallow view.
		var reach := drop_radius(i,p-center)
		for j in 3:
			if j!=i and state.available(j):
				reach = minf(reach,center.distance_to(screen_point(mount_point(j)))/4)
		var pull := 1-socket_weight(gap,maxf(0.01,reach))
		pull *= smoothstep(0,clampf(start.distance_to(center),0.01,1.5*radius),travel)
		pose = free.lerp(socket,pull)
	# Small detents on roof arbors leave room for the neighboring
	# bearing. Avoid switching attraction abruptly at a shared edge.
	for i in 3:
		if not state.levels[i] or not state.available(i): continue
		var center := screen_point(mount_point(i))
		var r := minf(radius*0.36,center.distance_to(start)/4)
		for j in 3:
			if j!=i and state.available(j):
				r = minf(r,center.distance_to(screen_point(mount_point(j)))/6)
		var gap := p.distance_to(center)
		if r>0 and gap<3*r:
			var target: Vector3 = island.roof_socket(i,state.levels[i])
			pose = target.lerp(pose,socket_weight(gap,r))
			break
	if rest_site!=site or p.distance_to(rest_point)>3.0:
		rest_point = p
		rest_site = site
		rest_time = 0.0
	rest_time += delta
	if roof and travel>5 and rest_time>0.12:
		if rest_roof!=site: rest_lift = 0.0
		rest_target = mount_point(site)
		rest_roof = site
		rest_lift = minf(rest_lift+minf(delta,rest_time-0.12),0.18)
	else:
		rest_lift = move_toward(rest_lift,0,delta)
	var rest_mix := smoothstep(0,0.18,rest_lift)
	# A wall is also a valid drop, but a drag heading for the Skyport
	# can cross it. Open the follower only at the shaft or on a hold.
	var approach := 0.0
	if state.levels[1] and state.available(1) and state.seated[1]==0 and state.workshop_order!=1:
		var dest := screen_point(mount_point(1))
		# Foreshorten the approach on the roof plane, keeping the
		# full circular drop target in screen space.
		var offset := p-dest
		var edge := (offset-offset.limit_length(radius))/Vector2(1,view_sine)
		var reach := clampf(start.distance_to(dest)-radius,1,3*radius)
		if site==1 or site<0:
			approach = (1-smoothstep(0,reach,edge.length()))*smoothstep(0,CRANK_SLOP,travel)
		if rest_roof==1: approach = maxf(approach,rest_mix)
	island.preview_roof(state.levels[1],approach,roof and site==0)
	pose = pose.lerp(rest_target,rest_mix)
	if roof and site in [0,1] and not occupied:
		# Lower along the arbor for the last part of the stroke. Keep
		# the faces apart while the driver is still moving sideways.
		var target := mount_point(site)
		var gap := pose.distance_to(target)
		if gap<0.45:
			var entry := target+Vector3.UP*gap
			pose = entry.lerp(pose,smoothstep(0.17,0.45,gap))
		if gap>0.17:
			# A low orbit can put the teeth or the taller central boss in
			# the approach path. Slide toward the eye on the same pixel.
			var clearance := lerpf(0.155,0.21,smoothstep(0.20,0.45,gap))
			pose += camera.basis.z*(maxf(0,target.y+clearance-pose.y)/view_sine)
	island.loose.position = pose
	island.loose.visible = not occupied or (roof and island.loose.position.distance_to(mount_point(site))>0.01)

func build_drive_guide():
	var guide := StandardMaterial3D.new()
	guide.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	guide.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	guide.albedo_color = Color("80ead1bc")
	guide.depth_test = BaseMaterial3D.DEPTH_TEST_INVERTED
	guide.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	hidden_drive.material_override = guide
	# A shallow cross section keeps the spaces between spokes open
	# even when the far face of the casting would occlude them.
	var profile := preload("res://metalwork.gd").new(true)
	profile.rim(0.46,16,0.012,Color.WHITE)
	profile.ring(0.05,0.12,0.0,0.012,Color.WHITE,16)
	for i in 5:
		profile.bar(i*TAU/5,0.12,0.355,0.046,0.0,0.012,Color.WHITE)
	hidden_drive.mesh = profile.bake()
	hidden_drive.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hidden_drive.hide()
	add_child(hidden_drive)
	# The lifting screw is directly under the airship. Trace only the
	# parts hidden by its cabin or another building, preserving the bore.
	var nut := preload("res://metalwork.gd").new(true)
	var teeth: int = state.Train.JACK_TEETH.y
	var radius: float = island.WORKS_PITCH*teeth
	nut.rim(radius,teeth,0.012,Color.WHITE,true)
	nut.ring(island.Skyport.BORE,radius*0.28,0,0.012,Color.WHITE,teeth)
	for i in 8:
		nut.bar(i*TAU/8,radius*0.28,radius*0.86,0.048,0,0.012,Color.WHITE)
	hidden_nut.mesh = nut.bake()
	hidden_nut.material_override = guide
	hidden_nut.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hidden_nut.hide()
	add_child(hidden_nut)

# In an orthographic view this offset leaves screen coordinates
# unchanged. Clear the gear's own depth so only intervening buildings
# reveal the mint silhouette. The guide follows the fitted arbor.
func reveal_drive():
	hidden_nut.visible = state.workshop_order==2 and state.follower_ready() and band_ready()
	if hidden_nut.visible:
		hidden_nut.global_transform = island.jack_nut.global_transform.translated(camera.basis.z*1.15)
	var part: Node3D = null
	if placing and island.loose.visible and not state.starting():
		part = island.loose
	elif not region and not inspecting and open_bearing(state.workshop_order):
		part = island.mounts[state.workshop_order][1]
	elif state.levels[0] and offer_driver():
		# Match the loose part the player will pick up. The turquoise ring
		# otherwise looks like a socket on whichever roof covers the tray.
		hidden_drive.global_transform = Transform3D(Basis.IDENTITY,bench_source()+camera.basis.z*1.15)
		hidden_drive.show()
		return
	hidden_drive.visible = part!=null and part.is_visible_in_tree()
	if hidden_drive.visible:
		hidden_drive.global_transform = part.global_transform.translated(camera.basis.z*1.15)

var moved := false

func overview_yaw() -> float:
	# Reveal the northern bridge to the left of the Bell tower.
	return -0.60 if state.region_open(5) else 0.0

func overview() -> float:
	if state.region_open(5): return 32.0 if ledger else 30.0
	if state.region_open(3): return 27.0 if ledger else 21.2
	if not state.levels[0] and not state.jobs.has(0): return 8.1
	if not island.districts.stage: return 13.35 if not state.levels[1] else 13.7
	return 24.5 if ledger else (21.2 if state.levels[2] else 18.9)

func fitting_skyport() -> bool:
	# The Brassworks roof sits directly between the usual camera and
	# the rear socket. Rise above it on the return from the windmill.
	return not state.levels[2] and state.complete(1)

func overview_pitch() -> float:
	if fitting_skyport(): return 1.09
	return 0.86 if not state.levels[0] and not state.jobs.has(0) else 0.68

func center_point() -> Vector3:
	if fitting_skyport(): return Vector3(0,0.2,-1.55)
	if state.region_open(5): return Vector3(0,1.38,-1.95)
	if not state.levels[0] and not state.jobs.has(0): return Vector3(0,0.1,3.1)
	return Vector3(0,1.95,0) if state.region_open(1) else Vector3(0,0.2,0)

# The northern drive starts at the same visible core in both views.
func sun_point() -> Vector2:
	return screen_point(Districts.location(5)+Vector3.UP*Outer.SOLAR_CENTER)

func region_point(index: int) -> Vector3:
	return Districts.location(index) + Vector3.UP*(1.38 if index<=2 else 2.0)

func reset_view():
	zoom = overview()
	focus = center_point()
	pitch = overview_pitch()
	yaw = overview_yaw()
	region = 0

func begin_starter_view():
	fly_to(0)
	starter_flight = true
	opening_angle = 0.0
	flight.set_speed_scale(0)
	# Store the start of the move, so offline turns can advance the
	# camera on the same cam as an uninterrupted lift.
	state.jobs[0].camera_origin = [focus,Vector3(zoom,pitch,yaw)]

func resume_starter_view():
	if state.levels[0] or not state.jobs.has(0): return
	var origin = state.jobs[0].get("camera_origin")
	if not origin is Array or origin.size()!=2: return
	if not origin[0] is Vector3 or not origin[1] is Vector3: return
	if state.progress(0)>=island.STARTER_DEPLOYED: return
	var view: Vector3 = origin[1]
	if not view.is_finite() or not origin[0].is_finite() or view.x<=0: return
	focus = origin[0]
	zoom = view.x
	pitch = view.y
	yaw = view.z
	begin_starter_view()
	update_camera()
	follow_opening()

# A new bridge carries the camera on the same cam as the mechanism.
# Normal travel still uses elapsed seconds. Interrupting either kind of
# flight leaves the shaft and its deployment running independently.
func follow_opening():
	if starter_flight:
		if not flight or not flight.is_valid():
			starter_flight = false
			return
		# Follow the starter deck as it extends under the winding plate.
		var next := clampf(state.progress(0)/island.STARTER_DEPLOYED,0,1)*OVERVIEW_PULL
		if next<=opening_angle: return
		flight.set_speed_scale(1)
		flight.custom_step(next-opening_angle+(0.01 if next>=OVERVIEW_PULL else 0.0))
		opening_angle = next
		starter_flight = next<OVERVIEW_PULL and flight.is_running()
		if starter_flight:
			flight.set_speed_scale(0)
			# Follow the descending plate, returning to the overview
			# as the lift brings it back up to the winding train.
			focus.y -= 0.98*pow(sin(PI*next/OVERVIEW_PULL),2)
		update_camera()
		return
	if opening_origin<0 or not flight.is_running(): return
	var angle := (state.output_angle-opening_origin)*Districts.CAM_RATIO
	if angle<=opening_angle: return
	flight.set_speed_scale(1)
	if angle>=Districts.DOCK_SEATED:
		# Step past the callback even at an exact floating-point boundary.
		flight.custom_step(Districts.DOCK_SEATED+0.01)
		opening_origin = -1
	else:
		flight.custom_step(angle-opening_angle)
		opening_angle = angle
		flight.set_speed_scale(0)
	update_camera()

func remember_view():
	# Reopening mid-return must not replace the pivot with a point in transit.
	if returning_from_map: return
	map_origin = current_view()

func current_view() -> Dictionary:
	return {"focus":focus,"zoom":zoom,"pitch":pitch,"yaw":yaw,
		"region":region,"framed":district_framed,"auto":automatic,
		"inspecting":inspecting,"ledger":ledger}

func resume_view():
	stop_flight()
	region = map_origin.region
	inspecting = map_origin.inspecting
	ledger = map_origin.ledger
	returning_from_map = true
	flight = create_tween()
	flight.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	# The kingdom may have expanded while the player was inspecting it.
	if map_origin.auto:
		visit_district(center_point(),overview(),overview_pitch(),overview_yaw())
	else:
		visit_district(map_origin.focus,map_origin.zoom,map_origin.pitch,map_origin.yaw)
	flight.tween_callback(func():
		automatic = map_origin.auto
		district_framed = map_origin.framed
		returning_from_map = false
		update_camera()
	)

# Prefer the same plan the workshop forecast names. Hold the pivot
# still once the trip ends so an advancing lift cannot turn the cursor.
func roof_subject() -> int:
	if region or ledger or inspecting or north.browsing or tour_time>=0: return -1
	if state.paired_workshops(): return 0
	var id: int = state.workshop_order
	if id<0 and not state.jobs.is_empty(): id = state.jobs.keys()[0]
	if id<0: id = state.grip_site()
	return id if id in [0,1,2] and state.levels[id]>0 else -1

const SAIL_VIEW := 6.35

func sail_view() -> bool:
	if region==1 and (state.clutch_available(0) or state.can_forge_auto()): return true
	return region==1 and state.projects[0]==2 and state.jobs.has(4) and state.progress(4)>=state.SAIL_SEAT-1e-8

func frame_sails():
	if state.complete(1):
		visit_district(island.districts.sail_hub.to_global(Vector3.UP*.216),SAIL_VIEW,.36,.32)
		return
	var dock: Node3D = island.districts.docks[1]
	visit_district(dock.to_global(Vector3(0,Districts.SAIL_HEIGHT+.13,1.1)),SAIL_VIEW,.36,.32)

func globe_view() -> bool:
	return region==2 and state.projects[1]==2 and state.assembling(5) and state.progress(5)>=state.DIAL_STOP-1e-8

func district_roof_subject() -> bool:
	if ledger or inspecting or north.browsing or tour_time>=0: return false
	if region==5: return state.solar_cage(5) or early_pinion() or (state.dial_pinion_stage(5) and state.progress(8)<state.CRADLE_STOP-1e-8)
	if region not in [1,2,3]: return false
	if region==3:
		if state.projects[2] in [0,2,3]: return true
		return state.projects[2]==1 and state.assembling(6) and state.progress(6)>=state.HAND_LIMIT-1e-8
	if region==1 and state.socket_drive(1): return dial_ready(true) or (state.jobs.has(4) and state.progress(4)>=state.DIAL_STOP)
	if globe_view() or sail_view(): return true
	if region==2 and state.socket_drive(2): return true
	if early_pinion(): return true
	if region!=2 or state.order!=2 or state.projects[1]!=2: return false
	return dial_ready() or (state.progress(5)>=state.FINIAL_STOP-1e-8 and state.progress(5)<state.DIAL_STOP-1e-8)

func focus_roof():
	if dragging or panning or winding or placing or connected_drag or seating>=0 or turning_rim or hauling: return
	if ledger or inspecting or (flight and flight.is_running()): return
	if roof_focused:
		resume_view()
		return
	var id := roof_subject()
	if id<0 and not district_roof_subject(): return
	remember_view()
	stop_flight()
	roof_focused = true
	focused_workshop = id
	if region:
		flight = create_tween()
		flight.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		if state.solar_cage(region):
			visit_district(Districts.location(5)+Vector3.UP*Outer.SOLAR_CENTER,6.4,0.76,0.36)
		elif region==5:
			# Keep the hub clear of the torque table while leaving room
			# for the entire copper gear and its guide on the right.
			var pin: Node3D = island.districts.roof_pins[5]
			var center: Vector3 = island.districts.docks[5].global_position
			center.y = pin.global_position.y
			visit_district(center.lerp(pin.global_position,0.235),4.1,1.02,Outer.Dock.DIRECTIONS[4]-PI/2+0.22)
		elif region==3:
			frame_tide(tide_tool())
		elif sail_view():
			frame_sails()
		elif globe_view():
			frame_globe()
		elif region==1 and state.socket_drive(1):
			visit_district(island.districts.docks[1].global_position+Vector3.UP*.36,5.6,1.21,yaw)
		elif region==2 and state.socket_drive(2):
			var dock: Node3D = island.districts.docks[2]
			var line = island.districts.lines[2]
			var center := dock.global_position+Vector3.UP*.54
			visit_district(center.lerp(line.origin,.54),8.75,1.16,atan2(-line.axis.x,-line.axis.z)+PI/2)
		else:
			var pin: Node3D = island.districts.roof_pins[region]
			if region==1:
				var dock: Node3D = island.districts.docks[1]
				var apex := dock.to_global(Vector3(0,Districts.SAIL_HEIGHT,-Districts.MILL_REACH))
				# Leave the rear miter clear of the torque panel.
				var bearing := -.74
				var center: Vector3 = pin.global_position.lerp(apex,.45)-Vector3.RIGHT.rotated(Vector3.UP,bearing)*.34
				visit_district(center,4.85,.63,bearing)
			elif early_pinion():
				visit_district(pin.global_position+Vector3.FORWARD*.74,4.2,1.02,.24)
			else:
				visit_district(pin.global_position+Vector3.FORWARD*1.3+Vector3.UP*.38,3.85,.69,.30)
		flight.tween_callback(update_camera)
		return
	var target := socket_face(id)
	if id==1:
		var pair: Array = island.works_pairs[state.levels[id]-1]
		target += (pair[1].global_position-pair[0].global_position)*0.5
	flight = create_tween()
	flight.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if state.paired_workshops():
		# Keep the two handwheels on either side of the same drive.
		# Offset the framing to clear the forecast at the upper left.
		var center: Vector3 = state.PLOTS[0].lerp(state.PLOTS[1],.5)
		visit_district(center+Vector3(-1.30,.24,0),9.6,.92,0.)
	elif id==2:
		# Look across the pair so the mast stays clear of the driver.
		target += (island.jack_nut.global_position-island.jack_driver.global_position)*0.5
		visit_district(target+Vector3.UP*1.86,7.95,.65,island.sites[id].rotation.y+island.JACK_AXIS-0.93)
	else:
		visit_district(target,4.4,1.05,island.sites[id].rotation.y)
	flight.tween_callback(update_camera)

# The growing armillary eventually leaves the roof close-up. Pull
# back only after the key seats and preserve the player's return view.
const ORRERY_VIEW := 6.2

enum TideView {GATES, TOWERS, AXLE, WHEEL}
var tide_view := TideView.TOWERS

func tide_tool() -> TideView:
	if state.projects[2]==0: return TideView.GATES
	if state.projects[2]==1:
		if not state.assembling(6) or state.progress(6)<state.HAND_LIMIT-1e-8: return TideView.GATES
		return TideView.TOWERS
	if state.projects[2]==2:
		# Keep the whole rim accessible until the second ratchet seats.
		if not state.jobs.has(6) or state.progress(6)<.75-1e-8: return TideView.AXLE
	return TideView.WHEEL

func frame_tide(tool: TideView):
	tide_view = tool
	var dock: Node3D = island.districts.docks[3]
	match tool:
		TideView.GATES: visit_district(dock.global_position+Vector3(.50,.67,0),8.8,1.23,.25)
		TideView.TOWERS: visit_district(dock.global_position+Vector3.UP*1.93,7.45,.77,.42)
		TideView.AXLE: visit_district(dock.global_position+Vector3(.42,1.15,-.08),8.8,1.34,.25)
		TideView.WHEEL: visit_district(dock.global_position+Vector3(.64,1.48,-.22),8.65,.8,.52)

func frame_globe():
	var dock: Node3D = island.districts.docks[2]
	visit_district(dock.global_position+Vector3.UP*3.69,ORRERY_VIEW,.31,-.56)

func follow_focus():
	if dragging or panning or turning_rim or connected_drag or winding or (flight and flight.is_running()): return
	if region==3:
		var tool := tide_tool()
		if tool==tide_view: return
		flight = create_tween()
		flight.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		frame_tide(tool)
		flight.tween_callback(update_camera)
		return
	var sails := sail_view()
	if sails:
		if zoom>=SAIL_VIEW: return
	elif not globe_view() or zoom>=ORRERY_VIEW: return
	flight = create_tween()
	flight.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if sails: frame_sails()
	else: frame_globe()
	flight.tween_callback(update_camera)

func stop_flight():
	hud.production.press_view.close()
	roof_focused = false
	focused_workshop = -1
	returning_from_map = false
	orbit_hint = 0
	pivot_time = 0
	if starter_flight and state.jobs.has(0): state.jobs[0].erase("camera_origin")
	starter_flight = false
	district_framed = false
	opening_origin = -1
	if connected_drag or placing or roof_handoff or winding or turning_rim or seating>=0 or hauling: abort_drag()
	if flight and flight.is_valid():
		flight.kill()
	automatic = false

# Manual district visits start from the player's current camera. Scale
# the remaining distance with the lens to keep the destination moving
# into frame as the view closes in. Long trips arc over the central tower.
func visit_district(view: Vector3, size: float, tilt: float, heading: float):
	var origin := focus
	var lens := zoom
	var elevation := pitch
	var turn := angle_difference(yaw,heading)
	# Arrive at a canonical yaw even after several manual revolutions.
	# A later Orrery reframe can then use its small local offset.
	var bearing := heading-turn
	var distance := origin.distance_to(view)
	var span := maxf(distance,absf(lens-size)*0.6)
	var duration := clampf(0.42+span*0.032+absf(turn)*0.14,0.42,1.6)
	var lift := smoothstep(0.45,1.65,distance/lens)
	var extra := lift*maxf(0,overview()-maxf(lens,size))*0.72
	var average := (lens+size)*0.5+extra*2.0/3.0
	flight.tween_method(func(t: float):
		var arc := 4*t*(1-t)
		zoom = lerpf(lens,size,t)+arc*extra
		pitch = lerpf(elevation,tilt,t)+arc*lift*0.15
		yaw = lerpf(bearing,heading,t)
		# Integrate the visible height so the camera covers more ground
		# while pulled back and decelerates during the close approach.
		var progress := t*(lerpf(lens,size,t*0.5)+2*extra*t*(1-2*t/3))/average
		focus = view if t>=1 else origin.lerp(view,progress)
	,0.0,1.0,duration)

func fly_to(index: int, hold := 0.0, opening := false, reframe := false):
	if index: ledger = false
	stop_flight()
	inspecting = false
	region = index
	district_framed = index>0
	flight = create_tween()
	flight.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if hold > 0: flight.tween_interval(hold)
	var pull := 0.55 if opening else OVERVIEW_PULL
	# Keep the northern drive in view over the Bell tower.
	var northern := opening and index==5
	var bearing := 0.0 if northern else overview_yaw()
	var bench_crossing := opening and index in [1,2]
	if not reframe and (not index or opening) and not bench_crossing:
		flight.tween_property(self,"zoom",overview(),pull)
		flight.parallel().tween_property(self,"focus",center_point(),pull)
		flight.parallel().tween_property(self,"pitch",1.27 if northern else overview_pitch(),pull)
		yaw = bearing+angle_difference(bearing,yaw)
		flight.parallel().tween_property(self,"yaw",bearing,pull)
	if index:
		var line = island.districts.lines[index]
		var view: Vector3 = region_point(index).lerp(line.origin,0.26 if index==4 else 0.29)
		# Keep Tideforge on the left and Cloudspire on the right as on
		# the map. Either district can be the starting view for Meridian.
		var heading: float = atan2(-line.axis.x,-line.axis.z)+[0,0,PI/2,-PI/2,PI/2,0][index]
		heading = bearing+angle_difference(bearing,heading)
		var approach := 1.1
		if opening:
			opening_origin = island.districts.deploying[index]
			opening_angle = 0
			flight.set_speed_scale(0)
			# Durations on this path are cam radians. Hold on the fork
			# until the shaft starts carrying the camera onto the dock.
			var pickup := 1.55
			var sweep := pickup if bench_crossing else pickup-pull
			var dwell := 0.30
			approach = Districts.DOCK_SEATED-pickup-dwell
			var fork: Vector3 = line.origin.lerp(line.cradle,0.35)
			if bench_crossing:
				# Spread the turn across the entire pickup. An overview
				# detour here briefly flashes the sleeping skyline.
				yaw = heading+angle_difference(heading,yaw)
			flight.tween_property(self,"focus",fork,sweep)
			if bench_crossing:
				# Give long trips from a roof enough room to show the
				# pickup as it rises, without pulling beyond the skyline.
				var lens := zoom
				var span := focus.distance_to(fork)/lens
				var extra := maxf(0,SKYLINE_START-maxf(lens,9.5))*smoothstep(0.45,1.5,span)
				flight.parallel().tween_method(func(t: float):
					zoom = lerpf(lens,9.5,t)+4*t*(1-t)*extra
				,0.0,1.0,sweep)
			else:
				flight.parallel().tween_property(self,"zoom",9.5,sweep)
			flight.parallel().tween_property(self,"pitch",1.15,sweep)
			flight.parallel().tween_property(self,"yaw",heading,sweep)
			flight.tween_interval(dwell)
		# Frame both ends of the Starwatch drive when the Orrery opens.
		var clock_view: bool = index==2 and state.projects[1]==2
		if clock_view:
			view = view.lerp(state.PLOTS[3]+Vector3.UP*3.0,0.10)
			heading -= 0.25
		var size: float = 13.0 if clock_view else [0,12.9,10.2,10.4,11.8,14.6][index]
		var tilt: float = 0.65 if clock_view else [0,1.05,0.85,0.85,0.87,1.14][index]
		# Look across the inclined sail plane while retaining the fork,
		# both gear labels and the wind-up hub in the same frame.
		if index==1 and state.projects[0]==2:
			view += Vector3.UP*0.45
			heading = bearing+angle_difference(bearing,0.67)
			size = 12.2
			tilt = 0.60
		if index==3 and state.projects[2]==2:
			heading = bearing+angle_difference(bearing,0.45)
			tilt = 1.27
		if index==3 and state.projects[2]==3:
			# Look down the spindle between the towers. The near bank
			# stays below the paddle stroke and above the selector.
			heading = bearing+angle_difference(bearing,1.5)
			view = region_point(3).lerp(line.origin,0.30)
			tilt = 0.68
			size = 10.85
		if not opening and not reframe:
			visit_district(view,size,tilt,heading)
		else:
			flight.tween_property(self,"focus",view,approach)
			flight.parallel().tween_property(self,"zoom",size,approach)
			flight.parallel().tween_property(self,"pitch",tilt,approach)
			flight.parallel().tween_property(self,"yaw",heading,approach)
	flight.tween_callback(update_camera)

# Lift the line of sight over foreground buildings at Meridian. Blend
# out laterally so the same drag returns to the requested elevation.
func clear_foreground(target: Vector3, angle: float, top: Vector3, radius: float) -> float:
	var offset := top-target
	var forward := Vector3(sin(yaw),0,cos(yaw))
	var distance := offset.dot(forward)
	if distance<=radius: return angle
	var lateral := absf(offset.dot(forward.cross(Vector3.UP)))
	var edge := radius+0.55
	var blend := (1.0-smoothstep(edge,edge+5.5,lateral))*smoothstep(radius,radius+1.0,distance)
	var elevation := atan2(offset.y+0.9,distance-radius)
	return lerpf(angle,maxf(angle,elevation),blend)

# The raised lanterns and Skyport can cover the near edge from
# behind. Ease above them between the rim release and key pickup.
func dome_pitch(target: Vector3, angle: float) -> float:
	if region!=2 or state.projects[1]!=1 or not state.jobs.has(5): return angle
	var progress: float = state.progress(5)
	var blend := smoothstep(0.75,state.DOME_START,progress)*(1-smoothstep(state.DOME_STOP,1,progress))
	blend *= 1-smoothstep(3,6,target.distance_to(region_point(2)))
	blend *= 1-smoothstep(0.30,0.85,cos(yaw))
	return lerpf(angle,maxf(angle,1.09+0.22*(angle-0.28)),blend)

func cloudspire_pitch(target: Vector3, angle: float) -> float:
	var anchor := Districts.location(4)
	var blend := 1.0-smoothstep(4.5,7.0,target.distance_to(anchor))
	if blend==0: return angle
	# Keep the tow rail clear of the central tower and Starwatch.
	var safe := clear_foreground(anchor,0.28,Vector3(0,8,0),3.0)
	safe = clear_foreground(anchor,safe,Districts.location(2)+Vector3.UP*5.6,2.65)
	return lerpf(angle,maxf(angle,safe+0.22*(angle-0.28)),blend)

# Ease in and out on motor-only travel. A held grip must not move
# the camera, even when payment engages the main drive.
func cradle_clearance() -> float:
	if state.projects[4]==1 and state.jobs.has(8):
		return smoothstep(0.82,1.0,state.progress(8))
	if state.projects[4]==2:
		return 1.0-smoothstep(0.50,0.63,state.progress(8)) if state.jobs.has(8) else 1.0
	return 0.0

func meridian_pitch(target: Vector3, angle: float) -> float:
	if not state.levels[3] or not is_instance_valid(island.ship): return angle
	var blend := 1.0-smoothstep(4.5,7.0,target.distance_to(region_point(5)))
	if blend==0: return angle
	# A fixed reference preserves the point under the cursor on zoom.
	var anchor := region_point(5)+Vector3.BACK*0.75
	var safe := clear_foreground(anchor,0.28,island.ship.global_position+Vector3.UP,1.96)
	safe = clear_foreground(anchor,safe,island.finial.global_position+Vector3.UP*1.28,1.45)
	# Looking across the cradle toward the 12-tooth input, the
	# raised bands can cross the blue stripe. Use a fixed envelope
	# so the view stays still while the player turns the pinion.
	var across := -cos(yaw-Outer.Dock.DIRECTIONS[4])
	if across>0.7:
		safe = maxf(safe,lerpf(0.28,0.86,smoothstep(0.70,0.92,across)*cradle_clearance()))
	# Retain vertical control even when the requested pitch is too low.
	return lerpf(angle,maxf(angle,safe+0.22*(angle-0.28)),blend)

# Respect the playable 16:10 rectangle in a letterboxed window. Keep
# at least the design resolution for small screens, where a single
# aliased tooth occupies a larger fraction of the image.
func wheel_density() -> float:
	var size := get_window().size
	return maxf(800.0,minf(size.y,size.x*0.625))/zoom

func update_camera(target := Vector3.INF, angle := -1.0):
	if target == Vector3.INF:
		target = focus
		angle = dome_pitch(target,cloudspire_pitch(target,meridian_pitch(target,pitch)))
	camera.size = zoom
	island.wheel_detail(wheel_density(),island.force_fine)
	update_light()
	# Large orthographic views need depth on both sides of the focus.
	var distance := 32.
	if north.visible and (north.road.inside or north.weir.inside or (north.sunline.inside and north.sunline.close in [-4,-6,-7,-10,-11,-13])):
		distance = maxf(distance,zoom*.64)
	camera.far = distance*2.+8.
	camera.position = target + Vector3(sin(yaw)*cos(angle),sin(angle),cos(yaw)*cos(angle))*distance
	camera.look_at(target)
	view_sine = sin(angle)
	for clock in island.clocks: clock.visibility(camera.basis.z,sun.shadow_enabled)
	island.districts.overview_mode((automatic or north.browsing) and zoom>=20 and not ledger)
	camera.h_offset = zoom*0.255 if ledger and tour_time < 0 else 0.0

func update_light():
	# Compatibility shades the shadow light in an additive pass. Fade
	# to an aligned unshadowed source before dropping the extra pass.
	var blend := 1.0 if display.shadows==0 else (smoothstep(13.8,19.5,zoom) if display.shadows==1 else 0.0)
	var energy := 0.71-night*0.21
	sun.shadow_enabled = blend<1
	sun.visible = sun.shadow_enabled
	# The additive contribution is gamma encoded independently. A
	# linear energy fade produces a visible bright band at mid zoom.
	sun.light_energy = energy*pow(1.0-blend,2.2)
	map_light.visible = blend>0
	map_light.light_energy = energy*2.85*blend

func screen_point(world: Vector3) -> Vector2:
	return camera.unproject_position(world)

func on_knob(p: Vector2) -> bool:
	var pos := island.handle.to_global(island.GRIP)
	return p.distance_to(screen_point(pos)) < maxf(10,145/zoom)

func key_vector(p: Vector2) -> Vector2:
	var line = island.districts.lines[region]
	var center := screen_point(line.origin+Vector3.UP*line.GRIP_Y)
	return (p-center)/Vector2(1.0,view_sine)

func on_key(p: Vector2) -> bool:
	if not region or ledger or inspecting or state.complete(region) or bridge_connecting(): return false
	var radius := key_vector(p).length()*zoom/800
	return radius>=0.48 and radius<=0.74

func wheel_vector(p: Vector2) -> Vector2:
	if winding_hub: return key_vector(p)
	var hub := island.handle.global_position
	hub.y = hub.y+island.GRIP.y if holding_knob else 0.24
	var center := screen_point(hub)
	return (p-center)/Vector2(1.0,view_sine)

func wind_feedback(clicks: int, starter := false):
	if not clicks: return
	if not state.jobs.is_empty(): assists += clicks
	island.kick = 4
	# Follow the visible pawl, including taps that have been paid in
	# advance. Always resolve the final note even on a fast stroke.
	var note := -1
	if starter:
		var fraction: float = island.starter_clicks(state)*state.starter_value()/state.cost(0)
		note = clampi(floori(fraction*6+0.00001)-1,0,5)
	if pawl_cooldown<=0 or note==5:
		play_sound(STARTER_NOTES[note] if starter else PAWLS[ratchet%3])
		pawl_cooldown = 0.06
	ratchet += clicks

# A knob grab drives the ratchet from the first sample. Keep the tap
# tolerance on the broad wheel face and ignore stationary mouse events.
func crank_dragged(p: Vector2) -> bool:
	if moved: return true
	return p!=start if holding_knob else p.distance_to(start)>=CRANK_SLOP

# Track the actual knob from an off-center pickup. Taper the screen
# offset towards the first gold dot, so both endpoints are exact even
# when the player is looking almost edge-on at the handle.
func grab_crank():
	crank_offset = Vector2.ZERO
	if not holding_knob or not state.starting() or island.taps_pending(): return
	var mark := screen_point(island.handle.to_global(island.GRIP))
	var turn: float = state.next_click_travel()
	crank_dot = screen_point(island.handle.global_position+island.GRIP.rotated(Vector3.UP,-(state.crank+turn)))
	# Leave near-center pixel rounding and very short regrips alone.
	if start.distance_to(crank_dot)<6 or start.distance_to(mark)<0.71: return
	crank_offset = start-mark
	wheel_sample = wheel_vector(mark)

func drag_crank(p: Vector2):
	var previous := wheel_sample
	var raw := wheel_vector(p)
	var v := raw
	if crank_offset!=Vector2.ZERO and not winding_hub:
		var left := p.distance_to(crank_dot)
		var at_dot := p==crank_dot.round()
		var sample := crank_dot if at_dot else p-crank_offset*(left/(left+p.distance_to(start)))
		v = wheel_vector(sample)
		# A sample that passes the dot starts the next stroke at its
		# real angle. A repeated event there must add no more travel.
		var next: float = state.next_click_travel()-0.00001
		if previous.angle_to(v)>=next and (at_dot or previous.angle_to(raw)>=next):
			crank_offset = Vector2.ZERO
			if not at_dot: v = raw
	wheel_sample = raw if crank_offset==Vector2.ZERO else v
	# A chord crossing the hub has no reliable direction. Reject the
	# jump even when the device did not send a sample inside the hub.
	if previous.is_equal_approx(v): return
	# Pixel rounding can put a quarter turn just past 90 degrees.
	# Scale the exclusion zone with the orbit so dragging far outside
	# the wheel cannot turn an almost diametrical jump into a stroke.
	var clearance := maxf(250/zoom,0.42*maxf(previous.length(),v.length()))
	if Geometry2D.get_closest_point_to_segment(Vector2.ZERO,previous,v).length()<clearance: return
	var travel := previous.angle_to(v)
	if is_zero_approx(travel): return
	if playtest and started_at<0 and travel>0: started_at = Time.get_ticks_msec()
	if island.taps_pending():
		var prior := island.starter_clicks(state)
		travel = island.take_taps(state,travel)
		wind_feedback(island.starter_clicks(state)-prior,true)
		if not island.taps_pending(): island.tap_target = -INF
		if travel<=0: return
	var funding := state.starting() and not state.priming_spring()
	# Compare the same instant on both sides of the detent. Time
	# spent dragging and ordinary shaft travel earn no hand credit.
	var compare := winding_hub>0 and travel>=state.next_click_travel()-.00001 and state.accepts_wind()
	var before := state.winding_finish(winding_hub) if compare else INF
	var clicks := state.turn_crank(travel)
	if compare and clicks: hud.key_click(state,winding_hub,clicks,before)
	wind_feedback(clicks,funding)
	island.pawl_contact = -INF
	island.crank_angle = state.crank

# The mouse lands on pixels, but a payout is measured in radians.
# Seat only the last fraction of a forward stroke on the marked stop.
const CLICK_DOT := 3.5
func seat_starter(p: Vector2):
	if not holding_knob or winding_hub or not state.starting(): return
	if not state.accepts_wind() and not state.can_charge(): return
	if island.taps_pending() or state.crank_slack>0: return
	var travel: float = state.next_click_travel()
	if travel>deg_to_rad(2.0): return
	var target: Vector3 = island.handle.global_position+island.GRIP.rotated(Vector3.UP,-(state.crank+travel))
	if p.distance_to(screen_point(target))>CLICK_DOT: return
	var funding := not state.priming_spring()
	wind_feedback(state.turn_crank(travel),funding)
	island.crank_angle = state.crank

func pivot_area(point: Vector2) -> bool:
	return point.y>105 and point.y<705 and (not ledger or point.x<850)

func orbiting() -> bool:
	return dragging and moved and not linking_dawn and not winding and not placing and not connected_drag

func orbit_feedback():
	pivot_time = 0.85
	if not pivot_learned: orbit_hint = 3.5

# Sample the final position on release too. Some trackpads coalesce
# the last motion into mouse-up, even across the drag threshold.
func camera_motion(point: Vector2):
	if not moved and point.distance_to(start)<(4 if panning else 9): return
	var delta := point-pointer
	if delta==Vector2.ZERO: return
	pointer = point
	moved = true
	if panning:
		pan(delta)
	else:
		stop_flight()
		orbit_feedback()
		yaw -= delta.x*0.008
		pitch = clampf(pitch+delta.y*0.004,0.28,1.4)
		update_camera()

# The marker and the final drop share a point, including at the corners.
func pair_target(hub: Vector2) -> Vector2:
	var inset := clampf(350/zoom+10,38,120)
	return hub.clamp(Vector2(inset,106+inset),Vector2(1280-inset,704-inset))

func preview_clutch(delta: float):
	if shared_spare:
		var target: int = hud.production.torque.priority.destination(self,pointer)
		if target>=0:
			island.districts.lines[connected_drag].approach(spare_pair,1.)
			if target==7-connected_drag: island.districts.lines[target].approach(spare_pair,1.)
		return
	if priority_drag and not map_drop(pointer): return
	if region and (releasing or spare_pair): follow_pair(delta)
	if releasing: return
	var line = island.districts.lines[connected_drag]
	var origin := start+pair_shift
	if spare_pair:
		var hub := screen_point(line.origin if region else line.origin+Vector3.UP*line.GRIP_Y)
		var travel := 1.0-pointer.distance_to(hub)/maxf(origin.distance_to(hub),1.0)
		var tool = hud.production.torque
		if tool.pull.get("reduce",false) and tool.pull==tool.drum_offer(self):
			# The same idle clutch closes as the hand approaches a spring
			# socket. The shaft stays on its old pair until release.
			var left: float = tool.MILL_SOCKET.position.x
			var right: float = tool.SPRING_SOCKET.end.x
			var edge: float = tool.MILL_SOCKET.end.y
			var rise := smoothstep(edge,origin.y,pointer.y)
			var side := absf(pointer.x-clampf(pointer.x,left,right))
			travel = maxf(travel,(1.-rise)*(1.-smoothstep(0.,120.,side)))
		line.approach(spare_pair,1.0 if swap_at_selector(pointer) or test_shift_track(pointer) else travel)
		return
	# Either wheel is a valid destination. Prefer an actual drop target
	# over a shorter projected stroke on the other fork.
	var target := port_at(pointer) if region else map_drop(pointer)
	var slot := 0
	var pull := 0.0
	for j in 2:
		if target and target!=j+1: continue
		var first := screen_point(line.wheels[j][0].global_position)
		var last := screen_point(line.wheels[j][1].global_position)
		var tip := Geometry2D.get_closest_point_to_segment(pointer,first,last)
		var reach := 1.0-pointer.distance_to(tip)/maxf(origin.distance_to(tip),1.0)
		if reach>pull:
			slot = j+1
			pull = reach
	line.approach(slot,pull)

# A pair can still be picked up when the bridge hub is under a HUD bar.
# Nudge only after a deliberate pull toward that edge. Keep the grip
# tethered to its casting as the camera moves under the pointer.
func follow_pair(delta: float):
	var hub := screen_point(island.districts.lines[region].origin)
	if pair_progress>=1.0: return
	if pair_pan==Vector2.ZERO:
		if hud.hub_in_view(): return
		if (pointer-start).dot(start.direction_to(hub))<12: return
		var edge := pointer-pointer.clamp(Vector2(55,166),Vector2(1225,644))
		var target := pair_target(hub)
		if pointer.distance_to(target)>32 and edge.dot(start.direction_to(hub))<=0: return
		pair_pan = target-hub
		district_framed = false
	var duration := maxf(0.28,pair_pan.length()/780.0)
	pair_progress = minf(1.0,pair_progress+delta/duration)
	var shift := pair_pan*smoothstep(0,1,pair_progress)
	shift_focus(shift-pair_shift)
	pair_shift = shift

func shift_focus(delta: Vector2):
	focus -= (camera.basis.x*delta.x-camera.basis.y*delta.y)*zoom/800.0
	update_camera()

func pan(delta: Vector2):
	stop_flight()
	pivot_time = 0.7
	shift_focus(delta)

# Frame a workshop drive between the two HUD bars at full magnification.
const CLOSE_ZOOM := 1.45

func change_zoom(factor: float, point := Vector2(-1,-1)):
	if zoom>=32 and factor>1 and not ledger and not inspecting:
		north.open_map(self)
		return
	stop_flight()
	var old := zoom
	# An interrupted map return can still be above the normal zoom limit.
	# A small inward pinch should not jump all the way to that limit.
	zoom = clampf(zoom*factor,CLOSE_ZOOM,maxf(old,32.0))
	# Match the projection on both halves of a wheel or pinch gesture.
	# Buttons keep the current focus. Overview explicitly recentres.
	if point.x >= 0 and zoom != old:
		var d := point-screen_point(focus)
		focus += (camera.basis.x*d.x-camera.basis.y*d.y)*(old-zoom)/800.0
	update_camera()

func quote_shortfall(price: int):
	var need := ceili(price-state.brass)
	var rate := state.forecast(state.drive)
	var hint := "Mill starting"
	if rate > 0: hint = "about %d s" % ceili(need/rate)
	elif state.starting(): hint = "%d winds" % ceili(need/state.wind_value())
	hud.notify("Need %d more brass   •   %s" % [need,hint])

func uncouple():
	if not region and state.dock_after>=0 and state.jobs.has(state.dock_after):
		state.dock_after = -1
		hud.notify("Skyport removed   •   Current roof continues")
		save()
		return
	if not region and state.bell_after_mill and state.jobs.has(0):
		state.bell_after_mill = 0
		hud.notify("Queue cleared   •   Gearmill continues")
		save()
		return
	if not region and state.bell_chain and state.jobs.has(state.bell_chain):
		state.bell_chain = 0
		hud.notify("Queue cleared   •   Current roof continues")
		save()
		return
	if not region and state.supplier_after_star:
		state.supplier_after_star = 0
		hud.notify("Roof removed   •   Starwatch first")
		save()
		return
	if state.windmill_next and region in [0,1]:
		var paid: bool = state.jobs.has(0)
		state.cancel_order()
		island.sample_builds(state)
		hud.notify("Windmill removed   •   Gearmill continues" if paid else "Both removed   •   No brass spent")
		save()
		return
	if not region and state.district_run and not state.order:
		state.stop_district()
		hud.notify("Last order   •   Current lift continues")
		save()
		return
	if (region and state.order == region) or (not region and state.planned_job()>=0):
		if seating>=0: abort_drag()
		state.cancel_order()
		island.sample_builds(state)
		hud.notify("Plan removed   •   No brass spent")
		save()
	elif region and state.uncouple(region):
		play_sound(LATCH)
		hud.notify("Clutch open   •   Turn the rim clockwise" if rim_ready() else "Lift paused   •   Load released",region)
		save()

# A held tap must never cross payment and operate the next load cam.
# Snapshot both the selected pair and whether the catch was already set.
func payment_target() -> Vector3i:
	if not region or state.order!=region: return Vector3i.ZERO
	hud.lift_times(state,region)
	if not hud.payment_offer(state,region): return Vector3i.ZERO
	return Vector3i(region,state.ordered_slot,int(state.payment_shift))

func set_workshop_catch():
	var fast: bool = state.drive
	if not state.toggle_workshop_catch(): return
	if state.drive!=fast: shifts += 1
	play_sound(SHIFT if state.drive!=fast else LATCH)
	hud.notify("Speed now   •   Torque at payment" if state.payment_shift else "Automatic shift cancelled")
	hud.workshop_age = INF
	hud.production.stamp.clear()
	save()

func set_cam():
	if region and state.order==region:
		hud.lift_times(state,region)
		if hud.payment_offer(state,region) and state.toggle_payment(region):
			shifts += 1
			play_sound(SHIFT)
			save()
		return
	if not state.toggle_cam(region): return
	var slot: int = state.cam_slot(region)
	hud.notify(["Timed shift cancelled","Reduction at the chime","Overdrive at the chime"][slot],region)
	play_sound(LATCH)
	save()

func holding_drum() -> bool:
	if moved or drum_pick.is_empty() or not state.drive or not state.jobs.has(region+3): return false
	return drum_pick==[state.get_instance_id(),region,state.projects[region-1],state.phase_index(region+3)]

func torque_target(p: Vector2) -> Array:
	if not region or not state.jobs.has(region+3) or not state.drive: return []
	var center: Vector2 = hud.torque_hub(state,region)
	if not center.is_finite() or center.distance_to(p)>19 or not is_same(hud.target(p),"hub"): return []
	return [state.get_instance_id(),region,state.projects[region-1],state.phase_index(region+3)]

func shift_at_hub(p: Vector2,offer: Array):
	if not region or not state.jobs.has(region+3): return
	hud.quote_age = INF
	hud.lift_times(state,region)
	if offer!=torque_target(p): return
	var before: float = state.drum_capacity(region,1)
	act("hand")
	hud.production.torque.confirm_shift(self,before)
	save()

func apply_sail_shift(offer: Array):
	if not offer or region!=1 or not state.jobs.has(4): return
	hud.quote_age = INF
	hud.lift_times(state,1)
	if offer!=hud.sails.offer(hud): return
	if not state.fit(1,2): return
	act("hand")
	hud.quote_age = INF
	save()

func compound_drop(p: Vector2) -> bool:
	if not compound_pick or connected_drag!=region or spare_pair!=1: return false
	if not Rect2(0,105,1280,599).has_point(p) or p.distance_to(start)<16: return false
	return port_at(p)==2 and not hub_hit(p,2,true)

func apply_rescue(offer: Array, compound := false, twin := false):
	if not offer or region!=offer[0] or not state.jobs.has(region+3): return
	hud.quote_age = INF
	hud.lift_times(state,region)
	if offer!=(hud.compound_shift(state,region) if compound else hud.rescue_shift(state,region)): return
	var before: float = state.drum_capacity(region,2)
	if not state.fit(region,1): return
	if offer[3]:
		state.shift(false,island.pending_input())
		shifts += 1
	var mode := "Torque + Reduction" if offer[3] else "Reduction"
	if twin and state.swap_dome_press(): mode += " + Twin"
	hud.notify("%s   •   %.2f → %.2f N·m"%[mode,before,state.drum_capacity(region,1)])
	play_sound(SHIFT)
	save()

func tap_spare(slot: int):
	if not state.changing_load(region+3) or state.couplings[region-1]==slot: return
	if state.can_set_cam(region):
		set_cam()
	else:
		hud.quote_age = INF
		hud.lift_times(state,region)
		if hud.tap_after_cam(state,region)==slot: fit_pair(region,slot)
		else: hud.notify("Drag the pair to the hub to shift")

# Both gear choices are tied to the displayed project and original
# drive. Reject an old tap if the lift ended or X swapped the columns.
func apply_stamp_setting(pick: String):
	var tag: String = hud.stamp_target(state)
	if not tag: return
	if tag==pick:
		fit_pair(1,3-state.couplings[0])
		return
	for slot in [1,2]:
		for shift in [false,true]:
			if pick!=hud.stamp_setting(state,slot,shift): continue
			if shift:
				state.shift(not state.drive,island.pending_input())
				shifts += 1
			if slot!=state.couplings[0]: state.fit(1,slot)
			play_sound(SHIFT)
			var mode := "Speed" if state.drive else "Torque"
			hud.notify("%s + %s   •   Drum %.1f N·m"%[mode,hud.PAIRS[slot-1],state.drum_capacity(1,slot)])
			save()
			return

func change_district_pair(choice: int):
	if not hud.cut_cam.live(self): return
	var site: int = state.live_district()
	if choice>4:
		if not state.can_set_cam(site): return
		var start_nm: float = state.drum_capacity(site,state.output_slot(site))
		var cancel := choice==9
		if cancel!=(state.cam_slot(site)!=0): return
		if not cancel:
			var pair := (choice-5)%2+1
			var speed_mode := choice>6
			if not is_finite(state.district_alternative(pair,speed_mode).timed): return
			if speed_mode!=state.drive:
				shifts += 1
				state.shift(speed_mode,island.pending_input())
			if pair!=state.output_slot(site): state.fit(site,pair)
		if state.toggle_cam(site):
			var note: String = ["Timed shift cancelled","Reduction at the chime","Overdrive at the chime"][state.cam_slot(site)]
			var engaged: float = state.drum_capacity(site,state.output_slot(site))
			if not is_equal_approx(start_nm,engaged):
				note = "%.1f → %.1f N·m   •   "%[start_nm,engaged]+note
			hud.notify(note)
			play_sound(LATCH)
			save()
		return
	var slot := (choice-1)%2+1
	var fast := choice>2
	var before: float = state.drum_capacity(site,state.output_slot(site))
	if state.output_slot(site)==slot:
		if fast==state.drive: return
		act("shift")
	else:
		if fast!=state.drive:
			shifts += 1
			state.shift(fast,island.pending_input())
		if state.order: fit_project(site,state.projects[site-1],slot)
		else: fit_pair(site,slot)
	hud.notify("Drum max   •   %.1f → %.1f N·m"%[before,state.drum_capacity(site,slot)])

func fit_pair(id: int, slot: int):
	if state.couplings[id-1]==slot or not state.fit(id,slot): return
	hud.notify("Reduction engaged" if slot==1 else "Overdrive engaged")
	play_sound(SHIFT)
	save()

func build_project(step: int, slot := 1):
	if not region or state.complete(region): return
	if state.jobs.has(region+3):
		fit_pair(region,slot)
		return
	fit_project(region,step,slot)

func lift_notice(id: int) -> String:
	if state.airlift_cost(id-3):
		return state.job_name(id)+"   •   Drag a counterweight"
	return state.job_name(id)+" engaged"

func fit_project(district: int, step: int, slot: int, timed := false):
	if state.order==district and state.live_district()==district and step==state.projects[district-1] and slot in [1,2]:
		state.ordered_slot = slot
		hud.quote_age = INF
		play_sound(SHIFT)
		save()
		return
	if not state.invest(district,step,slot):
		var cost: int = state.PROJECT_COSTS[district-1][state.projects[district-1]]
		if state.brass < cost and step == state.projects[district-1]:
			var replaced: bool = state.planned_job()>=0 and state.order!=district
			if state.stage(district,slot):
				island.sample_builds(state)
				hud.notify("Previous plan replaced" if replaced else "Fitted   •   Starts automatically when funded")
				save()
		return
	island.sync_sections(state)
	if timed and state.toggle_cam(district):
		hud.notify(state.job_name(district+3)+"   •   "+hud.PAIRS[2-slot]+" at 50%")
	else:
		hud.notify(lift_notice(district+3))
	play_sound(SEAT)
	save()

# Hand travel can trip the cam between motor updates. Compare the same
# physical change on either path, so revisiting a lift stays quiet.
func pending_load() -> float:
	var id := region+3
	if region and state.changing_load(id) and state.phase_index(id)==0:
		return state.jobs[id].drag
	return -1.0

func sound_load_change(before: float) -> bool:
	if before<0 or state.phase_index(region+3)!=1: return false
	play_sound(LIGHTER if state.jobs[region+3].drag<before else HEAVIER)
	return true

func sound_bell():
	play_sound(BELL)

func finish_builds(before: Array,star_advanced := false,run := 0):
	record_splits()
	var previous := island.districts.stage
	island.districts.refresh(state,true)
	island.sync_sections(state)
	var additions := island.districts.stage ^ previous
	var bell_complete: bool = before.has(3) and not state.jobs.has(3)
	var destination := -1
	for id in before:
		if state.jobs.has(id):
			if (id==5 and star_advanced) or (run and id==run+3):
				if connected_drag==id-3 or winding_hub==id-3:
					abort_drag()
					moved = true
				if id==5: hud.notify("Starwatch   •   "+state.job_name(5)+" engaged")
			continue
		if id < 4:
			hud.notify(hud.workshop_notice(state,id))
		else:
			if connected_drag==id-3 or winding_hub==id-3:
				# The release belongs to this lift, even if the next one
				# is already affordable by the time the pointer comes up.
				abort_drag()
				moved = true
			var receipt: String = state.PROJECTS[id-4][state.projects[id-4]-1]+" complete"
			if id in [6,7]: receipt += "   •   "+hud.branch_bonus(state,id-3)
			var stamped: float = state.finished_stamps.get(id,0.)
			if stamped>=.005: receipt += "   •   Roller +%s brass"%hud.amount(stamped)
			if id==4 and state.clutch_available(0): receipt = "Windmill complete   •   Drag the gear to Auto"
			hud.notify(receipt)
			if region == id-3 and state.complete(region): destination = 0
	if before.has(6) and before.has(7) and not state.jobs.has(6) and not state.jobs.has(7):
		hud.notify("%s and %s complete"%[state.PROJECTS[2][state.projects[2]-1],state.PROJECTS[3][state.projects[3]-1]])
	if additions & Districts.WEST: destination = 1
	elif additions & Districts.EAST: destination = 2
	elif additions & 32: destination = 5
	elif additions & 24:
		destination = 0
		hud.notify("Great Bell restored")
	elif additions & Districts.CROWN: hud.notify("Skyport  •  Sky lanes unlocked")
	if north.browsing or carillon.open: destination = -1
	if destination >= 0 and tour_time < 0 and not hud.confirm:
		var opening := destination>0 and island.districts.deploying.has(destination)
		fly_to(destination,1.15 if (region or bell_complete) and not opening else 0.0,opening)
	elif district_framed and region in [1,2,3] and before.has(region+3) and not state.jobs.has(region+3) and (state.projects[region-1]==2 or (region==3 and state.projects[2]==3)) and tour_time<0 and not hud.confirm:
		fly_to(region,0,false,true)
	if bell_complete or (before.has(8) and state.complete(5)):
		island.toll_age = 0
	else:
		play_sound(FINISH)
	save()

func rewind_step(delta: float):
	var previous := rewinding
	rewinding = maxf(0,previous-delta)
	var elapsed := REWIND_TIME-rewinding
	var duration := REWIND_TIME-REVEAL
	var closure := smoothstep(0.18,duration-0.04,elapsed)*smoothstep(0,REVEAL-0.04,rewinding)
	bezel.material.set_shader_parameter("closure",closure)
	hud.modulate.a = 1.0-smoothstep(0,0.18,minf(elapsed,rewinding))
	if rewinding>REVEAL:
		# Hermite travel starts at the current output speed, brakes,
		# reverses exactly one turn and stops with the aperture closed.
		var t := elapsed/duration
		var velocity := state.speed*state.ratio(state.drive)
		var travel := velocity*elapsed*(1-t)*(1-t)-TAU*smoothstep(0,1,t)
		island.tick(-delta,state,travel)
	elif previous>REVEAL:
		# Keep the Crown in view until the iris is fully shut.
		if north.browsing:
			north.trace(-1,state.north)
			north.browsing = false
			north.chart.chosen = -1
		carillon.select(0)
		state.rewind(hud.next_star)
		island.engaged = -1
		island.crank_angle = state.crank
		island.populate(state)
		island.tick(0,state)
		# The normal world sync is suspended throughout the reveal.
		streets.sync(state,island.districts)
		north.hide()
		polar = 0.
		backdrop.sky.set_shader_parameter("polar",polar)
		night = 0
		backdrop.set_twilight(night)
		automatic = true
		reset_view()
		update_camera()
		save()
	if rewinding==0:
		bezel.hide()
		hud.notify("Era %d   •   ×%s production   •   %d%% lift travel" % [state.rewinds+1,hud.amount(state.permanent()),roundi(100*state.work_factor())])
	hud.tick(delta)

func update_sky(delta: float):
	var light := state.north.count(3)*0.06 + (0.4 if state.north[9]==3 else 0.0)
	if polar!=light:
		polar = move_toward(polar,light,delta*0.24)
		backdrop.sky.set_shader_parameter("polar",polar)
	var goal := 0.0 if not island.districts.stage else (1.0 if state.levels[3] else 0.58)
	var next := move_toward(night,goal,delta*0.65)
	if next != night:
		night = next
		update_light()
		backdrop.set_twilight(night)

func refill_rim(delta: float):
	if crank_pending>0 and rim_budget>0:
		advance_rim(crank_sample,0)

	if turning_dial and (state.socket_drive(region) or region==3 or ellipse_grip or state.dome_drive(region) or stripe_grip):
		rim_budget = minf(0.14,rim_budget+delta*state.rim_speed_limit(region))
	elif pulling_paddle or (turning_dial and state.ring_drive(region)):
		rim_budget = orbit_grip.refill(rim_budget,rim_spent,delta)
	else:
		if not turning_rim or rim_spent: rim_budget = 0
		var rate: float = state.rim_speed_limit(region)
		rim_budget = minf(0.14,rim_budget+delta*rate)
	rim_spent = false
	# An endpoint rounded onto the last pixel must spend the new
	# frame's budget before a mouse release can end the gesture.
	if crank_pending>0 and ellipse_grip and roof_key() and rim_budget>0:
		advance_rim(crank_sample,0)

func audible_workshop() -> int:
	if region or state.muted or ledger or inspecting or north.browsing or tour_time>=0: return -1
	if hauling: return 3
	if lift_audio.grip>=0: return lift_audio.grip
	var id := seating
	if id<0:
		for site in state.jobs:
			if site<4:
				id = site
				break
	if id<0: id = state.workshop_order
	if id<0: return -1
	if roof_focused or seating>=0: return id
	var point := screen_point(state.PLOTS[id]+Vector3.UP*0.5)
	return id if get_viewport().get_visible_rect().has_point(point) else -1

func update_world_layer():
	# The channel chart projects the actual pump centres, but has its own
	# symbols for every station. Keep all joints live for the return flight.
	var line = north.sunline
	var grid: bool = line.close==-10 and state.Duet.open(state) and not line.wire.detail and not line.wire.post.riding
	if flight and flight.is_running(): grid = false
	var show_city: bool = not (north.browsing and line.inside and (line.close==-11 or grid))
	if camera.get_cull_mask_value(1)!=show_city: camera.set_cull_mask_value(1,show_city)

func _process(delta):
	race_sound.idle_seconds = minf(36.,race_sound.idle_seconds+delta)
	chamber.tick(self,delta)
	update_world_layer()
	pawl_cooldown = maxf(0,pawl_cooldown-delta)
	if playtest and started_at>=0:
		if chapters.active>=0 and splits.is_empty() and chapters.progress(self)!=chapters.initial:
			splits["First progress"] = elapsed()
		var hidden := not test_focused or survey.opened or display.opened or controls_open or hud.confirm or rewinding>0 or tour_time>=0
		gaps.sample(Time.get_ticks_msec()-started_at,"" if hidden else (chapters.title(self) if chapters.active>=0 else gaps.context(state)))
	if orbiting():
		orbit_feedback()
	else:
		pivot_time = maxf(0,pivot_time-delta)
		orbit_hint = maxf(0,orbit_hint-delta)
	island.wheel_detail(wheel_density(),island.force_fine)
	update_sky(delta)
	if not starter_flight and opening_origin<0 and flight and flight.is_running(): update_camera()
	overlay.position.y = 6 if display.opened else 617
	if automatic and (not is_equal_approx(zoom,overview()) or not focus.is_equal_approx(center_point())):
		reset_view()
		update_camera()
	if rewinding > 0:
		race_sound.stop()
		rewind_step(delta)
		return
	follow_gate()
	gate_budget = minf(0.009,delta*0.2) if region==2 else minf(0.018,delta*0.55)
	sample_roof_input(delta)
	# A held pinion may get fewer pointer updates than draws. Accrue
	# only until the next push. An idle tick or a release cannot store
	# an unlimited flick, and multiple packets still share one budget.
	refill_rim(delta)
	var before := state.jobs.keys()
	var star_step: int = state.projects[1]
	var run: int = state.district_run
	var run_step: int = state.projects[run-1] if run else 0
	var paired := state.pair_mode>=0
	var planned := state.planned_job()
	var dock := state.dock_after
	var mill_route := state.bell_after_mill
	var chain := mill_route if mill_route else state.bell_chain
	var supplier_level: int = state.levels[chain] if chain else 0
	var second := state.opening_next
	var linked_mill := state.windmill_next
	# A partial fitting may become powered in the middle of a stroke.
	# Keep the pointer on it unless the player already hit the hand stop.
	var carrying := not turning_band and seating in [0,1,2] and seating==planned and state.can_seat(seating)
	var load := pending_load()
	var workshop := audible_workshop()
	var shaft: float = state.shafts[region-1] if region else 0.0
	# A completion can advance the level before its roof has been built.
	# Remember the driver that is actually turning on this frame.
	var driver := Vector3.ZERO
	if workshop>=0:
		shaft = lift_audio.workshop_angle(state,workshop)
		driver = island.START_SOCKET if state.starting() else socket_face(workshop)
	var previous_angle := state.output_angle
	# The upper shaft can turn while the lower pinion waits for its seat.
	var approaching_seat: bool = not island.deck_engaged(state) and state.jobs.has(0)
	var prior_motion := island.deck_angle(state) if approaching_seat else island.motion
	var press_running: bool = state.levels[1]>0
	var unlock: int = state.next_tool_price(region)
	if unlock>0 and state.brass>=unlock and state.pinion_stage(region): unlock = state.tooling_price(region)
	var approaching: bool = unlock>0 and state.brass<unlock
	var motor_time: float = delta
	if island.taps_pending():
		var prior := island.starter_clicks(state)
		motor_time = 0.0 if winding else island.sample_taps(delta)
		wind_feedback(island.starter_clicks(state)-prior,true)
	var ticks := state.wind_ticks
	var watching_dome: bool = region==2 and state.projects[1]==1 and before.has(5) and tour_time<0 and cos(yaw)<0.85
	var watching_cradle: bool = region==5 and before.has(8) and pitch<1.03 and tour_time<0
	var prior_clearance := cradle_clearance() if watching_cradle else 0.0
	var prior_pitch := dome_pitch(focus,pitch) if watching_dome else pitch
	var prior_meridian: float = state.shafts[4]
	var payment: bool = state.payment_shift
	# The first tip releases at payment. The last tip holds the clutch.
	var pulling_tower: bool = gate_start>=0 and state.order==3 and state.tower_pull(region)
	var held := turning_dial or (gate_start>=0 and not pulling_tower) or pulling_paddle
	if turning_rim and state.parked_rim(turning_rim) and rim_takeover: held = true
	var rim_start: float = state.hand_start(turning_rim) if is_finite(rim_pickup) else -1.
	if region==1 and connected_drag==1 and not releasing:
		var fork := spare_pair if spare_pair and (hub_drop(pointer) or test_shift_track(pointer)) else pair_drop(pointer) if not spare_pair else 0
		state.test_clutch(fork)
	elif state.test_slot: state.test_clutch(0)
	var spinning := state.test_input()
	var prior_lift: int = state.north_site
	var queued: int = state.latched_slot
	var arc: float = north.assist.consume(self,motor_time)
	var parked: int = state.parked_bridge()
	var blanks: int = state.bridge_gears.size()
	var hoist: float = north.bridge.consume_hand(self,motor_time)
	north.assist.timing.measure(state,arc+hoist)
	state.advance(motor_time,turning_rim if held else 0,winding,arc,north.assist.at_hub,hoist)
	north.assist.timing.record(state,motor_time)
	if queued and not state.latched_slot and state.north_site==prior_lift and prior_lift>=0:
		north.handoff(self,prior_lift)
	if not spinning and state.test_input(): play_sound(SEAT,-15.,pointer.x)
	# A stationary press leaves the motor running. Never let that old
	# press catch a second pawl, even across a long frame.
	if state.round_stop>0: north.music.listen(self,prior_meridian)
	if rim_start>=0 and (not rim_ready() or state.hand_start(turning_rim)!=rim_start):
		moved = true
		abort_drag()
	if pulling_tower and not state.order: abort_drag()
	if payment and not state.drive:
		shifts += 1
		play_sound(SHIFT)
	if (watching_dome and prior_pitch!=dome_pitch(focus,pitch)) or (watching_cradle and prior_clearance!=cradle_clearance()):
		update_camera()
	wind_feedback(state.wind_ticks-ticks)
	if approaching and state.order==region and state.brass>=unlock and state.tool_ready(region):
		play_sound(LATCH,-5)
		hud.notify(hud.tool_name(state,region)+" ready",region)
	if pushing_roof and not state.can_assist(seating,pushing_gold): abort_drag()
	# A wind or main shift can restart the shaft during a preview.
	if connected_drag and not region and not map_ready(connected_drag): abort_drag()
	if press_running and not state.muted and not region and zoom<12:
		var ratio: float = state.trains[0][0].speeds[island.Train.PRESS]
		if island.press.strikes(previous_angle*ratio,state.output_angle*ratio,delta):
			sound_press((state.output_angle-previous_angle)*ratio/delta)
	var hit := lift_audio.sample(state,region,shaft,delta) if region else lift_audio.workshop(state,workshop,shaft,delta)
	if hit:
		if region: driver = island.districts.lines[region].origin
		play_sound(hit,lift_audio.gain,screen_point(driver).x,lift_audio.pitch)
	if sound_load_change(load) and connected_drag==region and spare_pair==1:
		var lift = hud.production.torque.lift
		# A live chime retires the timed cam. Preserve the player's
		# intended final settings only for this same downshift.
		if lift.held==["downshift",region,state.projects[region-1],true,2]:
			hud.quote_age = INF
			hud.lift_times(state,region)
			if lift.via_hub and region!=2 and hub_drop(pointer):
				# The hub still takes an immediate local fit.
				lift.held = []
				lift.via_hub = false
			elif not lift.via_hub or region==2:
				compound_pick = hud.compound_shift(state,region,true)
			if compound_pick:
				lift.held = []
			elif lift.held:
				var twin: bool = lift.via_hub
				abort_drag()
				hud.notify("Chime passed   •   Twin canceled" if twin else "Load changed   •   Pull again")
	# The spire clutch changes direction when the final pawl unlocks.
	# A held copper gear must not start turning the dial under the cursor.
	if turning_pinion and turning_rim==5 and state.order==5 and state.projects[4]==3 and not early_pinion():
		abort_drag()
		moved = true
	var funded := planned>=0 and state.planned_job()!=planned
	if funded:
		before.append(planned)
		if paired and state.planned_job()<0: before.append(13-planned)
		# The cradle pinion and the powered Zodiac have opposite
		# directions and different ratios. Require a fresh dial grip.
		var shaft_held := turning_pinion and state.sail_shaft_stage(region) and early_pinion()
		if turning_dial and planned==turning_rim+3 and not shaft_held and (not dial_ready() or (turning_pinion and planned==8)):
			abort_drag()
		if is_finite(rim_pickup) and planned==turning_rim+3:
			rim_takeover = true
		if carrying and state.can_push_roof(planned):
			var center := screen_point(socket_face(planned))
			grip_roof(planned,center+wheel_sample*Vector2(1,view_sine))
		elif seating>=0 and not pushing_roof and not (turning_band and seating==3):
			abort_drag()
		if state.jobs.has(planned):
			hud.notify(lift_notice(planned) if state.airlift_cost(planned-3) else "Funded   •   "+state.job_name(planned)+" engaged")
			play_sound(SEAT)
		save()
	# The first can finish and a fully funded second can start in
	# one frame. The job count alone would miss the handoff.
	var mill_done: bool = mill_route and not state.bell_after_mill
	var supplier_done: bool = chain and state.levels[chain]!=supplier_level
	if supplier_done:
		if not before.has(chain): before.append(chain)
		if state.jobs.has(3) or state.levels[3]: before.append(3)
	var dock_started: bool = dock>=0 and (state.jobs.has(2) or state.levels[2])
	if dock_started:
		if not before.has(dock): before.append(dock)
		before.append(2)
	var passed := second>=0 and state.opening_next<0 and state.jobs.has(second)
	if passed: before.append(second)
	# With brass on hand the Windmill can replace the mill within a
	# single tick. Count both completions even on a long frame.
	if linked_mill and (state.jobs.has(4) or state.complete(1)): before.append(4)
	var run_advanced: bool = run and state.projects[run-1]!=run_step
	if run_advanced and not before.has(run+3): before.append(run+3)
	var star_advanced: bool = state.projects[1]!=star_step
	if star_advanced and not before.has(5): before.append(5)
	if before.size() != state.jobs.size() or star_advanced or run_advanced or supplier_done or mill_done:
		finish_builds(before,star_advanced,run if run_advanced else 0)
		if parked and state.jobs.has(parked+3) and state.couplings[parked-1]:
			hud.notify(state.REGIONS[parked]+" resumed   •   "+hud.PAIRS[state.couplings[parked-1]-1])
	if run_advanced:
		var restored: String = state.PROJECTS[run-1][state.projects[run-1]-1]
		hud.notify(restored+" complete   •   "+hud.branch_bonus(state,run))
	if state.bridge_gears.size()>blanks and state.precision_gear(blanks):
		hud.notify("Precision gear   •   Drag the gold rim" if hud.production.gears.reward_ready(self) else "Precision gear   •   Open brass to fit")
	elif state.bridge_gears.size()>blanks and not blanks and state.early_press() and state.bridge_gears[0] in [3,4,state.WINDMILL_CLUTCH]:
		hud.production.gears.fitted(self,state.bridge_gears[0])
		save()
	elif state.bridge_gears.size()>blanks:
		var visible_gear: bool = state.early_press() or hud.production.gears.reward_ready(self)
		hud.notify("Bridge gear ready   •   Drag the gold cog" if visible_gear else "Bridge gear ready   •   Open brass to fit")
	if funded:
		if planned<4: island.populate(state,planned)
		elif state.jobs.has(planned): island.sync_sections(state)
	if mill_done and state.jobs.has(chain) and not supplier_done: island.populate(state,chain)
	if supplier_done:
		# The same supplier can finish and re-engage in a single frame.
		if not funded and (state.jobs.has(chain) or planned==chain or state.levels[chain]>supplier_level+1):
			island.populate(state,chain)
		if state.jobs.has(3) or state.levels[3]: island.populate(state,3)
	if dock_started: island.populate(state,2)
	if passed: island.populate(state,second)
	# Pose the sliding faces before the overview copies their transforms.
	if connected_drag: preview_clutch(delta)
	island.tick(delta,state)
	if hud.production.spring_fork.moving: hud.production.spring_fork.carry(hud.production,self)
	if hud.production.press_view.active: hud.production.press_view.pose(self)
	north.sunline.mosaic.sync_sun(island,state)
	if roof_focused: follow_focus()
	streets.sync(state,island.districts)
	# Leave the northern streets in place when backing out of the map.
	if not north.browsing:
		# Picking a destination changes region before the camera moves.
		# Keep the skyline tied to the lens, clearing the widest dock (Meridian).
		var reveal := smoothstep(SKYLINE_START,19.4,zoom)*smoothstep(0.54,0.62,view_sine)
		var shown := north.visible and north.dormant!=null and north.dormant.visible
		var wide := reveal>0 or (view_sine>0.62 and (zoom>=17 or focus.z < -7.0))
		# Cancelling a map flight must not block the return on the same load.
		# Headless save/reload tools rebuild whole scenes without rendering
		# a frame. Keep automatic loading synchronous there.
		var stream := not north.dormant and not benchmarking and DisplayServer.get_name()!="headless"
		if wide and stream: north.request_skyline()
		north.visible = wide and not north.waiting()
		if north.visible:
			if not north.dormant: north.build(island)
			north.dormant.visible = reveal>0
			if reveal>0:
				north.dormant.focus_lifts(region,delta if shown else north.dormant.CUTAWAY_TIME)
				north.dormant.set_reveal(reveal)
			north.sync(state)
		elif stream:
			north.prepare_step(island)
	var trace := 0
	if north.browsing and north.dormant and not controls_open and not (flight and flight.is_running()):
		trace = north.lift_at(self,hud.mouse)
	island.districts.trace_bridge(trace,state)
	if north.browsing: north.tick(self,delta)
	elif north.before>=0 and state.north_site<0:
		north.before = -1
		record_splits()
		play_sound(FINISH)
		hud.notify("Northreach   •   Lift complete   [K]")
		save()
	if queued>2 and prior_lift>=0 and state.north_site<0 and not state.North.balanced(state,prior_lift):
		var missed: String = state.North.NAMES[prior_lift]+"   •   Weight skipped   •   Check brass and refit"
		if north.browsing:
			north.hint = missed
			north.hint_age = 4.
		else: hud.notify(missed)
	if approaching_seat and delta<=0.25 and not state.levels[0] and island.deck_engaged(state):
		play_sound(COUPLING,-7.,screen_point(island.deck_pinion.global_position).x)
	race_sound.tick(self,island.motion-prior_motion,delta)
	if not state.freight.is_empty(): north.receipt(self,prior_meridian)
	if roof_handoff and not placing:
		# The working wheel stays keyed to the mill. Lift the new part
		# from the drive tray once the pullback has exposed it.
		var t := smoothstep(.45,.95,flight.get_total_elapsed_time()/OVERVIEW_PULL)
		if t>0.:
			var source := screen_point(bench_source())
			island.loose.position = camera.project_position(source.lerp(pointer,t),23.)
			island.loose.show()
	if placing and not state.starting():
		var site := mount_at(pointer)
		if site!=3 and not bell_drop(pointer): carry_gear(site,pointer,delta)
	# Purchases and completions can rebuild the scenery mid-shot.
	# Apply the cinematic pose after the real construction updates.
	if tour_time >= 0: tour(delta)
	follow_opening()
	reveal_drive()
	countdown -= delta
	if countdown < 0:
		save()
	if carillon.armed or carillon.last_strike>0: carillon.tick(self,delta)
	hud.tick(delta)

func save():
	countdown = 5.0
	if benchmarking or playtest:
		return
	if state.save_game(island.districts.deployment_origins()) != OK:
		hud.notify("Save failed. Check disk space.")

func _notification(what):
	if what in [NOTIFICATION_APPLICATION_FOCUS_IN,NOTIFICATION_APPLICATION_FOCUS_OUT] and is_node_ready():
		test_focused = what==NOTIFICATION_APPLICATION_FOCUS_IN
		if playtest and started_at>=0: gaps.interrupt(Time.get_ticks_msec()-started_at)
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready(): abort_drag()
	if what in [NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_FOCUS_OUT] and is_node_ready():
		save()

func _exit_tree():
	north.yard.finish_request()
	north.bridge.finish_request()
	north.ice.yard.finish_request()
	north.fjord.finish_request()
	north.sunpress.finish_request()
	north.ridge.finish_request()
	north.foundry.finish_request()
	north.opal.finish_request()
	north.loom.finish_request()
	for i in panners.size():
		var index := AudioServer.get_bus_index(sounds[i].bus)
		if index>0: AudioServer.remove_bus(index)
	panners.clear()
	var mix := AudioServer.get_bus_index(effects_bus)
	if mix>0: AudioServer.remove_bus(mix)

func set_effects(value: int,persist := true):
	effects_level = clampi(value,0,2)
	var mix := AudioServer.get_bus_index(effects_bus)
	AudioServer.set_bus_volume_db(mix,-9. if effects_level==1 else 0.)
	AudioServer.set_bus_mute(mix,effects_level==0)
	if not persist: return
	var cfg := ConfigFile.new()
	cfg.load(display.FILE)
	cfg.set_value("audio","effects",effects_level)
	if cfg.save(display.FILE)!=OK: hud.notify("Could not save effects setting")

# Slight differences in successive blanks, indexed by the real stroke
# so moving the camera cannot restart the pattern.
const PRESS_HITS := [PRESS_HIT,preload("res://audio/press_edge.wav"),preload("res://audio/press_bed.wav")]
const PRESS_PITCH := [1.,.987,1.019,1.006,.979,1.013,.994]
func sound_press(speed: float):
	if race_sound.listening(self): return
	var frame := island.press.frame
	if not is_instance_valid(frame) or not frame.is_visible_in_tree(): return
	var bed := frame.to_global(Vector3(0,island.press.BED,0.325))
	var point := screen_point(bed)
	if not get_viewport().get_visible_rect().has_point(point): return
	var facing := frame.global_basis.z.dot(camera.global_basis.z)
	var gain := smoothstep(0.05,0.65,facing)*(1.0-smoothstep(3,12,zoom))
	gain *= clampf(speed/3,0.15,1.0)
	if gain>0.04:
		var stroke := floori(state.output_angle/TAU)
		# Three strikes and seven tunings give 21 combinations without
		# advancing a separate sound clock during stalls or camera cuts.
		var hit: AudioStreamWAV = PRESS_HITS[posmod(stroke,PRESS_HITS.size())]
		play_sound(hit,linear_to_db(gain)+race_sound.ambient_db(),point.x,PRESS_PITCH[posmod(stroke,PRESS_PITCH.size())])

# Keep the three sustained parts and the player's strikes independent.
func play_chime(part: int,sample: AudioStreamWAV,gain: float,bass := false):
	if state.muted: return
	chamber.feature()
	var channel: AudioStreamPlayer = sounds[6+part]
	channel.pitch_scale = .5 if bass else 1.
	channel.volume_db = gain
	channel.stream = sample
	channel.play()

func play_sound(sample: AudioStreamWAV, gain := 0.0, source_x := 640.0, pitch := 0.):
	if state.muted: return
	if sample.resource_path.contains("sky_bell"): chamber.feature()
	# Keep bell decay separate from the ratchet. Bound simultaneous
	# short impacts so repeated winds never swamp the mechanism.
	var slot := 4 if sample==BELL else 3
	if sample==LIGHTER or sample==HEAVIER:
		slot = 5
	elif sample!=BELL and sample!=FINISH:
		slot = voice
		voice = (voice+1)%3
		# Keep both ears in the mix. Center non-spatial sounds on reuse.
		panners[slot].pan = clampf((source_x-640.)/1280.,-.5,.5)
	var sound: AudioStreamPlayer = sounds[slot]
	# Keep repeated contacts distinct. Reset pooled voices before playing
	# a tuned sample, especially the six notes of the starter ring.
	# Only vary untuned contacts. Explicit unison is a gear setting too.
	sound.pitch_scale = pitch if pitch>0. else 1.
	if pitch==0. and (sample==SEAT or sample==LATCH):
		sound.pitch_scale = CONTACT_PITCH[contact_index]
		contact_index = (contact_index+1)%CONTACT_PITCH.size()
	sound.volume_db = gain
	sound.stream = sample
	sound.play()

func act(action, hand_fitted := false, both := false):
	if rewinding > 0: return
	if hud.confirm and action not in ["yes","no"]:
		if action is String and action in ["star0","star1","star2","star3"]:
			hud.next_star = state.next_guide(int(action.right(1)))
			play_sound(SEAT)
		return
	if controls_open:
		if action=="close" or action=="controls": controls_open = false
		return
	if display.opened and action!="mute":
		if action is String and action.begins_with("effects_level"):
			set_effects(int(action.trim_prefix("effects_level")))
			return
		if action is String and action.begins_with("gear_level"):
			race_sound.select_level(self,int(action.substr(10)))
			return
		if action is String and action.begins_with("music_level"):
			chamber.select_level(self,int(action.substr(11)))
			return
		if action=="soundtrack":
			chamber.browsing = true
			return
		if chamber.browsing:
			if action=="score_back": chamber.browsing = false
			elif action=="score_resume": chamber.rest = 0.
			elif action is String and action.begins_with("music_spacing"):
				chamber.select_spacing(self,int(action.trim_prefix("music_spacing")))
			elif action is String and action.begins_with("piece_") and not state.muted:
				chamber.play_once(int(action.trim_prefix("piece_")))
			return
		if playtest and action=="copy_test":
			DisplayServer.clipboard_set(gaps.report(self))
			gaps.copied_until = Time.get_ticks_msec()+1800
			return
		if action is String and action.begins_with("shadow"):
			display.shadow_quality(int(action.substr(6)))
			update_camera()
			overlay.reset_history()
			return
		if action is String and action.begins_with("aa"):
			display.smooth_edges(int(action.substr(2)))
			overlay.reset_history()
			return
		if action=="chapters" and not playtest:
			chapters.choosing = true
			return
		var trial
		if chapters.choosing:
			if action=="back":
				chapters.choosing = false
				return
			if action is String and action.begins_with("chapter_"):
				chapters.pick = int(action.substr(8))
				return
			if action not in ["begin","sunburst","archive","unison","canon","firewatch","signals","replays","echoes","high","starfall","aurora","daybreak","high_noon"]: return
			chapters.choosing = false
			if action=="sunburst": trial = chapters.sunburst_start(survey,chapters.pick)
			elif action=="high_noon": trial = chapters.high_noon_start(survey,chapters.pick)
			elif action=="daybreak": trial = chapters.daybreak_start(survey,chapters.pick)
			elif action=="aurora": trial = chapters.aurora_start(survey,chapters.pick)
			elif action=="starfall": trial = chapters.starfall_start(survey,chapters.pick)
			elif action=="high": trial = chapters.high_start(survey,chapters.pick)
			elif action=="echoes": trial = chapters.echo_start(survey,chapters.pick)
			elif action=="replays": trial = chapters.replay_start(survey,chapters.pick)
			elif action=="signals": trial = chapters.signals_start(survey,chapters.pick)
			elif action in ["unison","canon","firewatch"]: trial = chapters.unison_start(survey,chapters.pick)
			else: trial = chapters.load_start(survey,chapters.pick,action=="archive")
			if trial==null:
				display.opened = false
				hud.notify("Could not open that chapter")
				return
			trial.muted = state.muted
		if trial or action=="playtest":
			if not playtest and state.save_game(island.districts.deployment_origins()) != OK:
				display.opened = false
				hud.notify("Could not save your kingdom")
				return
			if trial: get_tree().set_meta("chapter",[chapters.pick,trial,action])
			get_tree().set_meta("playtest",not playtest)
			get_tree().reload_current_scene.call_deferred()
		elif action is String and action.begins_with("size"):
			if action == "size_off": return
			display.select(int(action.substr(4)))
			overlay.reset_history()
		display.opened = false
		return
	if action is String and action.begins_with("visit"):
		var index := int(action.substr(5))
		if state.region_open(index):
			# A second tap must not restart the trip or hide the gear guides.
			# Manual changes clear district_framed, allowing a recenter.
			if index==region and district_framed and not ledger: return
			ledger = false
			fly_to(index)
		return
	match action:
		"sun":
			if state.complete(5): north.enter(self,state.North.resume_site(state)>=0)
			return
		"cancel_mill":
			if state.windmill_next: uncouple()
			return
		"mill_detour":
			if hud.mill_option(state,region):
				fly_to(0)
				flight.tween_callback(func(): hud.mill_visit = 6.0)
			return
		"payment":
			set_cam()
			return
		"carillon":
			carillon.enter(self)
			return
		"survey":
			survey.enter(self)
			return
		"kingdom":
			north.open_map(self)
			return
		"controls":
			abort_drag()
			controls_open = true
			return
		"display":
			display.opened = true
			return
		"ledger":
			ledger = not ledger
			update_camera()
			return
		"closer","wider":
			change_zoom(0.8 if action=="closer" else 1.25)
			return
		"cancel_second":
			if state.opening_next<0: return
			state.opening_next = -1
			hud.notify("Second site removed   •   First order unchanged")
		"cancel_plan":
			uncouple()
			return
		"wind":
			if playtest and started_at < 0: started_at = Time.get_ticks_msec()
			if not state.starting() or state.priming_spring():
				state.queue_wind()
				return
			var slack: float = state.crank_slack
			var contact: float = state.crank+slack
			if state.wind():
				if slack>0: island.pawl_contact = contact
				island.tap_target = state.crank
			return
		"shift":
			shifts += 1
			state.shift(not state.drive,island.pending_input())
			if not state.drive and not region and (state.paired_workshops() or (state.jobs.size()==1 and state.jobs.keys()[0]<4)):
				hud.notify("Torque   •   Shaft max %.1f → %.1f N·m"%[state.shaft_capacity(true),state.shaft_capacity(false)])
			else: hud.notify("Speed   2:1" if state.drive else "Torque   1:1")
			play_sound(SHIFT)
		"drive","hand":
			if state.drive == (action == "drive"): return
			shifts += 1
			state.shift(action == "drive",island.pending_input())
			play_sound(SHIFT)
		"mute":
			lift_audio.reset()
			state.muted = not state.muted
			chamber.silence()
			race_sound.stop()
			for sound in sounds: sound.stop()
			for player in carillon.voices: player.stop()
			for player in north.music.voices: player.stop()
			for player in north.organ.voices: player.stop()
			for player in north.choir.players: player.stop()
			for player in north.hours.chorus.voices: player.stop()
			play_sound(LATCH)
		"focus_roof":
			focus_roof()
			return
		"inspect":
			if inspecting:
				act("home")
				return
			stop_flight()
			region = 0
			focus = Vector3(0,0.32,2.81)
			pitch = 1.18
			inspecting = true
			automatic = false
			yaw = 0
			zoom = 6.85
			update_camera()
			return
		"tour":
			stop_flight()
			inspecting = false
			if tour_time >= 0:
				act("home")
			else:
				tour_sites = island.workshop_lifts.keys()
				tour_sites.erase(state.workshop_order)
				tour_tower = state.levels[2]>0 and not state.jobs.has(3) and not state.jobs.has(5) and state.planned_job() not in [3,5]
				plan_route()
				tour_time = 0
				tour(0)
			return
		"home":
			stop_flight()
			inspecting = false
			if tour_time >= 0:
				if tour_tower:
					island.tower_progress(state)
					tour_tower = false
				for i in tour_sites: island.lift_workshop(i,1.0)
				tour_sites.clear()
			tour_time = -1.0
			automatic = true
			reset_view()
			update_camera()
		"rewind":
			rewind_press = null
			hud.confirm = state.levels[3] > 0
			hud.next_star = state.next_guide(-1)
		"no":
			hud.confirm = false
		"yes":
			if not hud.confirm: return
			stop_flight()
			inspecting = false
			hud.confirm = false
			abort_drag()
			ledger = false
			rewinding = REWIND_TIME
			bezel.material.set_shader_parameter("closure",0.0)
			bezel.show()
			play_sound(FINISH)
		_:
			if action is int and action==0 and state.indexing_star() and state.brass<state.cost(0) and state.supplier_after_star:
				hud.notify("Supplier queued   •   Remove with [0] to order the mill first")
				return
			if action is int and state.star_supplier(action) and state.brass<state.cost(action):
				if not state.supply_star(action): return
				island.sample_builds(state)
				hud.notify(state.NAMES[action]+" first   •   Starwatch keeps its gear")
				play_sound(LATCH)
			elif action is int and state.buy(action,hand_fitted):
				island.populate(state,action)
				play_sound(SEAT)
				if state.levels[action] == 0:
					if action==0: begin_starter_view()
					elif not both: fly_to(0)
			elif action is int and state.jobs.has(action):
				hud.notify("Turn the crank to charge the spring")
				return
			elif action is int and state.available(action):
				var replacing: bool = state.planned_job()>=0 and state.workshop_order!=action
				if not state.plan_workshop(action):
					quote_shortfall(state.cost(action))
					return
				island.sample_builds(state)
				hud.notify("Previous plan replaced" if replacing else "Fitted   •   Starts automatically when funded")
				play_sound(LATCH)
			else:
				return
	if both and (state.jobs.has(action) or state.workshop_order==action):
		state.opening_next = 1-action
		hud.notify("%s → %s   •   Pay as each starts"%[state.NAMES[action],state.NAMES[1-action]])
	save()

func _input(event):
	if (event is InputEventMouseButton or event is InputEventGesture
			or (event is InputEventKey and not event.echo)
			or (event is InputEventMouseMotion and event.button_mask)
			or event is InputEventScreenTouch or event is InputEventScreenDrag):
		race_sound.idle_seconds = 0.
		if playtest and started_at>=0: gaps.interrupt(Time.get_ticks_msec()-started_at)
	if rewinding>0: return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_M and event.shift_pressed and not event.ctrl_pressed and not event.meta_pressed:
			chamber.select_level(self,(chamber.level+1)%3)
			hud.notify("Music   •   "+chamber.LEVELS[chamber.level]+("   •   Sound muted" if state.muted else ""))
			return
		if event.keycode in [KEY_F3, KEY_P]:
			overlay.toggle()
			return
		if event.keycode==KEY_M and display.opened:
			act("mute")
			return
		if event.keycode == KEY_ESCAPE and display.opened:
			if chamber.browsing: chamber.browsing = false
			elif chapters.choosing: chapters.choosing = false
			else: display.opened = false
			return
		if event.keycode == KEY_F11:
			overlay.reset_history()
			display.select(1 if get_window().mode == Window.MODE_FULLSCREEN else display.SIZES.size())
			return
	if hud.production.input(self,event): return
	if display.opened and north.browsing:
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
			var target = hud.target(event.position)
			if event.pressed:
				chapters.press = target
			else:
				var down = chapters.press
				chapters.press = null
				if target!=null and is_same(target,down): act(target)
		return
	if survey.opened:
		survey.input(self,event)
		return
	if linking_dawn:
		if event is InputEventMouseMotion:
			pointer = event.position
			if pointer.distance_to(start)>=9: moved = true
			if moved: dawn.trace(self,pointer)
		elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
			var tap := not moved and start.distance_to(event.position)<9
			abort_drag()
			if tap: act("sun")
			elif dawn.ready(self,event.position): dawn.connect_gate(self)
		elif event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:
			abort_drag()
			moved = true
		return
	if carillon.open:
		carillon.input(self,event)
		return
	if hud.confirm:
		# The last pin can unlock a guide and move the confirmation buttons
		# during a click. Require the same target on both edges.
		if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:
			act("no")
		elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
			var hit = hud.target(event.position)
			if event.pressed:
				start = event.position
				rewind_press = hit
			else:
				var pressed = rewind_press
				rewind_press = null
				if hit!=null and is_same(pressed,hit) and start.distance_to(event.position)<9: act(hit)
		return
	if north.browsing:
		if playtest and event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
			if event.pressed and hud.target(event.position)=="display":
				chapters.press = "display"
				return
			if not event.pressed and chapters.press=="display":
				chapters.press = null
				if hud.target(event.position)=="display": act("display")
				return
		if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_QUESTION,KEY_SLASH,KEY_F1]:
			act("controls")
		elif controls_open:
			if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE: act("close")
			if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
				if event.pressed: start = event.position
				elif hud.target(start)=="close" and hud.target(event.position)=="close": act("close")
		else: north.input(self,event)
		return
	if tour_time >= 0:
		if (event is InputEventKey or event is InputEventMouseButton) and event.pressed:
			act("home")
			start = Vector2(-100,-100)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if display.opened: return
		if event.keycode==KEY_ESCAPE and (orrery_handoff or state.test_slot or rescue_label!="" or not drum_pick.is_empty() or not sail_pick.is_empty() or not rescue_pick.is_empty() or not compound_pick.is_empty() or roof_handoff or dock_via>=0 or torque_pick>=0 or mill_pick>=0 or opening_pick>=0 or hud.production.torque.lift.held or hud.production.torque.pull or priority_drag or shared_spare or hud.production.rollers.cross_from>=0 or first_roof_fit() or sunwheel_fit()):
			abort_drag()
			moved = true
			return
		if event.keycode in [KEY_QUESTION,KEY_SLASH,KEY_F1]:
			act("controls")
			return
		if controls_open:
			if event.keycode==KEY_ESCAPE: act("close")
			return
		# Moving the projection mid-stroke would count camera motion as work.
		if (turning_rim or hauling or seating>=0) and event.keycode in [KEY_LEFT,KEY_RIGHT,KEY_MINUS,KEY_KP_SUBTRACT,KEY_EQUAL,KEY_PLUS,KEY_KP_ADD]: return
		# A keyboard choice supersedes a held pair. Its later mouse-up
		# must not fit the old pair back onto the running motor.
		if (turning_rim or hauling or (region and connected_drag)) and event.keycode in [KEY_0,KEY_1,KEY_2]:
			abort_drag()
			moved = true
		if event.keycode in [KEY_ESCAPE,KEY_T,KEY_R,KEY_TAB,KEY_G]: abort_drag()
		match event.keycode:
			KEY_9: act("survey")
			KEY_K: act("kingdom")
			KEY_B: act("carillon")
			KEY_M:
				if not event.meta_pressed and not event.ctrl_pressed:
					act("mute")
					hud.notify("Sound off" if state.muted else "Sound on")
			KEY_SPACE:
				if event.shift_pressed and state.levels[0]:
					for stroke in state.wind_slots(): act("wind")
				else: act("wind")
			KEY_0: uncouple()
			KEY_Q:
				if opening_drop(pointer):
					reverse_opening = not reverse_opening
					play_sound(LATCH)
				elif placing and (supplier_step>=0 or (state.order==2 and state.star_supplier(1) and mount_at(pointer)!=0)):
					supplier_step = -1 if supplier_step>=0 else state.projects[1]
					play_sound(LATCH)
			KEY_C:
				if hud.production.rollers.toggle_feed(self): return
				if not region and not ledger and not placing and not inspecting and not dragging: set_workshop_catch()
				elif region and not ledger and not turning_rim and not connected_drag and not bridge_connecting(): set_cam()
			KEY_1, KEY_2:
				if restart_drag_site and event.keycode==KEY_1:
					finish_hub_restart(true)
					return
				if hud.cut_cam.district_menu and hud.cut_cam.district_offer(self):
					spare_pair = 1 if event.keycode==KEY_1 else 2
				elif hud.cut_cam.live(self):
					district_pick = ""
					change_district_pair((1 if event.keycode==KEY_1 else 2)+2*int(state.drive))
				elif region and not ledger and not bridge_connecting():
					build_project(state.projects[region-1],1 if event.keycode==KEY_1 else 2)
			KEY_X:
				if compound_pick: abort_drag()
				district_pick = ""
				if placing and (state.starting() or first_roof_fit() or sunwheel_fit()): plan_fit_shift()
				else:
					var tool = hud.production.torque
					var held_fork: bool = tool.pull.has("long") and tool.pull==tool.drum_offer(self)
					act("shift")
					if held_fork: tool.pull = tool.drum_offer(self)
			KEY_ESCAPE: act("home")
			KEY_T: act("tour")
			KEY_G: act("inspect")
			KEY_F: act("focus_roof")
			KEY_R: act("home")
			KEY_TAB: act("ledger")
			KEY_MINUS, KEY_KP_SUBTRACT: change_zoom(1.2)
			KEY_EQUAL, KEY_PLUS, KEY_KP_ADD: change_zoom(1.0/1.2)
			KEY_LEFT, KEY_RIGHT:
				stop_flight()
				yaw += PI/8 if event.keycode == KEY_RIGHT else -PI/8
				orbit_feedback()
				update_camera()
	if controls_open:
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
			if event.pressed: start = event.position
			elif hud.target(start)=="close" and hud.target(event.position)=="close": act("close")
		return
	if hauling:
		if event is InputEventMouseMotion: haul(event.position)
		elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
			haul(event.position)
			abort_drag()
			save()
		return
	if seating>=0:
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
			seat_motion(event.position)
			abort_drag()
			save()
		elif event is InputEventMouseMotion:
			seat_motion(event.position)
		return
	if turning_rim:
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
			drag_rim(event.position)
			abort_drag()
			save()
			return
		if event is InputEventMouseMotion:
			drag_rim(event.position)
		# Keep a trackpad scroll from cancelling the held rim.
		return
	var blocked := display.opened
	if roof_handoff and not placing:
		if event is InputEventMouseMotion: pointer = event.position
		if event is InputEventMouseButton and not event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
			abort_drag()
		if event is InputEventMouseButton or event is InputEventMouseMotion: return
	if event is InputEventMouseMotion and (opening_pick>=0 or mill_pick>=0 or torque_pick>=0):
		pointer = event.position
		if start.distance_to(pointer)>=8: moved = true
		return
	if event is InputEventMouseMotion and (payment_label or district_pick!="" or punch_pick!="" or rescue_label!=""):
		if start.distance_to(event.position)>=8: moved = true
		return
	if event is InputEventMouseMotion and (connected_drag or placing):
		update_drag(event.position)
		return
	if panning:
		# Latch the modifier at press, even if Shift is released first.
		if event is InputEventMouseMotion:
			camera_motion(event.position)
		elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
			camera_motion(event.position)
			panning = false
			if not moved:
				pivot_learned = true
				stop_flight()
				focus = preload("res://orbit_pick.gd").new().pick(island,camera,event.position)
				pivot_time = 1.1
				update_camera()
		return
	if event is InputEventMouseMotion and not blocked and not dragging and event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
		pan(event.relative)
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				start = event.position
				pointer = start
				moved = false
				orbit_hint = 0
				pivot_time = 0
				if event.shift_pressed and not blocked and pivot_area(start):
					panning = true
					return
				dragging = not blocked and (not ledger or start.x < 850)
				var hit = hud.target(start)
				if is_same(hit,"dome_die") and not blocked and not ledger and not inspecting:
					dragging = false
					hud.production.torque.lift.press_pick = hud.production.torque.lift.press_target(self,start)
					return
				if is_same(hit,"roof_choice") and not blocked:
					pull_from_roof()
					return
				if is_same(hit,"cancel_second") and not blocked and state.can_reorder_opening(state.opening_next):
					dragging = false
					opening_pick = state.opening_next
					hud.swap_due = 0
					return
				if is_same(hit,"mill_torque") and not blocked:
					dragging = false
					if hud.mill_offer(state):
						mill_pick = int(state.brass>=state.cost(0))
						hud.mill_due = 0
					return
				if not blocked and (is_same(hit,"lift_torque") or is_same(hit,"shift")):
					clutch_action = hud.clutch_offer(state)
					if clutch_action or is_same(hit,"lift_torque"):
						dragging = false
						clutch_source = hit
						torque_pick = hud.torque_lift(state)
						torque_pair = state.paired_workshops()
						return
				if not region and is_same(hit,"shift") and not blocked and not ledger and not inspecting and state.shared_restart():
					shared_pick = true
					return
				if is_same(hit,"sail_shift") and not blocked and not ledger and not inspecting:
					dragging = false
					rescue_label = hit
					sail_pick = hud.sails.offer(hud)
					return
				if hit is String and hit in ["gear_rescue","drum_rescue"] and not blocked and not ledger and not inspecting:
					dragging = false
					rescue_label = hit
					rescue_pick = hud.rescue_shift(state,region)
					return
				if hit is String and hit.begins_with("district_") and not blocked:
					dragging = false
					if hit=="district_panel": moved = true
					else: district_pick = hit
					return
				if hit is String and hit.begins_with("punch_") and not blocked and not ledger and not inspecting:
					dragging = false
					punch_pick = hit
					return
				if is_same(hit,"payment_pair") and not blocked and not ledger and not inspecting:
					dragging = false
					payment_pick = payment_target()
					payment_label = true
					return
				if region and hit is String and hit in ["cam1","cam2"] and not blocked and not ledger and not inspecting:
					dragging = false
					cam_pick = Vector2i(region,1 if hit=="cam1" else 2)
					return
				if is_same(hit,"restart") and not blocked and not ledger and not inspecting:
					dragging = false
					if state.can_tap_reduction(region): restart_pick = region
					return
				if is_same(hit,"connecting"):
					# Consume this stroke even if the dock seats before release.
					dragging = false
					moved = true
					return
				if not blocked and not ledger and not inspecting and start.y>105 and start.y<705 and not (flight and flight.is_running()):
					if hit is String and hit in ["sun","dawn_gate"] and dawn_visible():
						linking_dawn = true
						dawn.pickup(self,hit=="dawn_gate")
						return
					if is_same(hit,"hoist_rim"):
						overview_rim.grab(self)
						return
					if map_pickup(hit,start): return
					if hit is String and hit=="haul":
						hauling = true
						moved = true
						dragging = false
						haul_start = yoke_height()
						haul_limit = state.frame_extension(state.yoke_stop())
						haul_span = yoke_span()
						haul_origin = yoke_point(haul_start)+Vector2.DOWN*(haul_start*haul_span)
						return
					if hit is String and hit=="roof":
						grip_roof(roof_at(start),start)
						return
					if hit is String and hit=="band":
						seating = band_site()
						shutter_grip = state.shutter_ready(seating)
						turning_band = true
						if seating==3:
							cap_grip = state.cap_ready()
							band_target = state.bell_work()
						wheel_sample = socket_vector(start,seating)
						dragging = false
						return
					if hit is String and hit=="seat":
						seating = state.grip_site()
						wheel_sample = socket_vector(start,seating)
						dragging = false
						return
					if region and not state.complete(region) and not bridge_connecting():
						var hub := screen_point(island.districts.lines[region].origin)
						if on_sail(start):
							pulling_sail = true
							turning_rim = region
							state.grip_rim(region)
							rim_angle = (sail_plane().affine_inverse()*start).angle()
							rim_valid = true
							dragging = false
							return
						if on_gate(start):
							gate_start = state.progress(region+3)
							gate_target = gate_start
							if region==2: globe_grip = start-gate_mark(gate_start)
							if axle_mode(): axle_side = axle_at(start)
							var end := gate_stop() if region in [1,2] or axle_side or state.tower_pull(region) else Outer.GATE_END
							var span := gate_mark(end)-gate_mark(gate_start)
							gate_axis = span/maxf(0.000001,span.length_squared())
							if region in [1,2] or axle_side or state.tower_pull(region): state.grip_rim(region)
							turning_rim = region
							dragging = false
							return
						var handle := on_dial_handle(start)
						var pin := not handle and on_roof_pinion(start)
						handle = handle or pin
						if on_key(start) and not handle:
							winding_hub = region
							hud.reset_key()
							# The ring has no tap action. Follow subpixel motion
							# immediately, even at the smallest projected radius.
							moved = true
							winding = true
							wheel_sample = key_vector(start)
							return
						var slot := port_at(start)
						var at_hub := hub_hit(start,slot)
						if at_hub: slot = 0
						var fine := socket_pin_at(start) if not handle and not slot and not at_hub else -1
						var dial := handle or fine>=0 or on_dial(start)
						var paddle := on_paddle(start)
						if handle or ((paddle or dial or on_rim(start)) and slot==0 and start.distance_to(hub)>32):
							if pin and (state.sail_shaft_stage(region) or (state.dial_pinion_stage(region) and state.projects[4]==1)):
								if region==1: orbit_grip.prepare_shaft(self)
								else: orbit_grip.prepare_pinion(self)
								var left: float = state.pinion_remaining(region)
								stripe_grip = start.distance_to(orbit_grip.point(left))<=6
								if stripe_grip: orbit_grip.press(start,left)
							elif handle and not pin and (roof_key() or (region==5 and state.projects[4]>=2 and not state.ring_drive(5))):
								ellipse_grip = true
								orbit_grip.prepare_ellipse(self)
								orbit_grip.press(start,state.dial_remaining(region)*state.dial_ratio(region))
							elif dial and state.dome_drive(region):
								orbit_grip.prepare_dome(self)
								orbit_grip.press(start,state.dial_remaining(2)*state.DOME_RATIO)
							elif dial and state.ring_drive(region):
								orbit_grip.press(start,state.dial_remaining(5)*state.RING_RATIO)
							if dial: state.grip_rim(region)
							turning_dial = dial
							turning_pinion = pin
							socket_pin = fine
							if region==3 and dial: crank_row = crank_at(start)
							turning_rim = region
							rim_takeover = state.can_take_over(region) or state.open_orrery(region)
							rim_angle = paddle_angle(start) if paddle else (dial_vector(start).angle() if dial else rim_vector(start).angle())
							if paddle: begin_paddle()
							elif not dial:
								rim_pickup = rim_angle-state.shafts[region-1]
							# A grab at the axle has no reliable starting angle.
							# Establish it on the first sample clear of the hub.
							rim_valid = fine<0 or socket_pin_vector(start,fine).length()>=socket_pin_radius()*.24
							dragging = false
							return
						releasing = slot!=0 and ((state.jobs.has(region+3) and slot==state.couplings[region-1]) or (state.order==region and slot==state.ordered_slot))
						if releasing and state.order==region and is_same(hit,"pair"):
							payment_pick = payment_target()
						spare_pair = slot if not releasing else 0
						if spare_pair==2: sail_pick = hud.sails.offer(hud)
						if spare_pair==1:
							rescue_pick = hud.rescue_shift(state,region)
							compound_pick = hud.compound_shift(state,region)
						hud.production.torque.lift.pickup(self)
						if spare_pair and state.can_pair_cam(region): cam_project = state.projects[4]
						restart_pick = region if spare_pair==1 and state.can_tap_reduction(region) else 0
						if slot or at_hub:
							if at_hub:
								hud.production.torque.lift.press_pick = hud.production.torque.lift.press_target(self,start)
								drum_pick = torque_target(start)
							if at_hub or (spare_pair==1 and state.levels[0]==5):
								hud.production.torque.pull = hud.production.torque.drum_offer(self)
							connected_drag = region
							if slot==2 and region==1: hud.production.rollers.grip_pair(self,start)
							update_drag(start)
							return
					if not region and not (state.starting() and state.brass<state.cost(0)) and start.distance_to(screen_point(bench_source()))<=pickup_radius():
						placing = true
						begin_hub_restart()
						# Placement hides all clickable site pins. A drop and
						# the next roof grab can arrive before the HUD redraws.
						hud.pins = {}
						if first_roof_fit() or state.bell_routes(): hud.timer = 0
						if state.starting():
							hud.timer = 0
							island.spare.hide()
							island.preview_roof(0,0,true)
						island.loose.show()
						update_drag(start)
						return
				holding_knob = on_knob(start)
				winding = dragging and hit is String and hit == "wind" and wheel_vector(start).length() < 1100/zoom
				wheel_sample = wheel_vector(start)
				if winding: grab_crank()
			else:
				if opening_pick>=0:
					var next := opening_pick
					opening_pick = -1
					if not state.can_reorder_opening(next): return
					var hit = hud.target(event.position)
					if is_same(hit,"cancel_plan") and state.reorder_opening(next):
						hud.workshop_age = INF
						island.sample_builds(state)
						hud.notify("%s first   •   "%state.NAMES[next]+hud.order_benefit(state,next))
						play_sound(SHIFT)
						save()
					elif not moved and start.distance_to(event.position)<8 and is_same(hit,"cancel_second"):
						act("cancel_second")
					return
				if not connected_drag and hud.production.torque.lift.press_pick:
					var pick: Array = hud.production.torque.lift.press_pick
					hud.production.torque.lift.press_pick = []
					if start.distance_to(event.position)<8 and is_same(hud.target(event.position),"dome_die"):
						hud.production.torque.lift.apply_press(self,pick,event.position)
					return
				if mill_pick>=0:
					var funded := mill_pick
					mill_pick = -1
					if not hud.mill_offer(state): return
					if moved:
						var drop: int = hud.mill_target(event.position)
						if drop==1 and state.defer_mill():
							hud.notify("Gearmill 2 queued   •   Brassworks finishes first")
							play_sound(LATCH)
							save()
						elif drop==0: act(0)
					elif start.distance_to(event.position)<8 and is_same(hud.target(event.position),"mill_torque") and funded==int(state.brass>=state.cost(0)):
						act(0)
					return
				if torque_pick>=0:
					var lift := torque_pick
					torque_pick = -1
					var assist := clutch_action
					var on_wheel := hud.clutch_drop(event.position)
					clutch_action = []
					if blocked or torque_pair!=state.paired_workshops() or lift!=hud.torque_lift(state): return
					if on_wheel and assist==hud.clutch_offer(state):
						hud.production.torque.apply(self,assist)
					elif not moved and start.distance_to(event.position)<8 and is_same(hud.target(event.position),clutch_source):
						act("shift")
					return
				if rescue_label:
					var label := rescue_label
					var sail_offer := sail_pick
					sail_pick = []
					var offer := rescue_pick
					rescue_label = ""
					rescue_pick = []
					if not moved and start.distance_to(event.position)<8 and is_same(hud.target(event.position),label):
						if label=="sail_shift": apply_sail_shift(sail_offer)
						else: apply_rescue(offer)
					return
				if district_pick:
					var pick := district_pick
					district_pick = ""
					if not moved and start.distance_to(event.position)<8 and is_same(hud.target(event.position),pick) and hud.cut_cam.live(self):
						var choice := int(pick.right(1))
						if pick==hud.cut_cam.live_key(state,choice): change_district_pair(choice)
					return
				if punch_pick:
					var pick := punch_pick
					punch_pick = ""
					if not moved and start.distance_to(event.position)<8 and is_same(hud.target(event.position),pick):
						apply_stamp_setting(pick)
					return
				if payment_label:
					payment_label = false
					var payment := payment_pick
					payment_pick = Vector3i.ZERO
					if payment.x and not moved and start.distance_to(event.position)<8 and is_same(hud.target(event.position),"payment_pair") and payment==payment_target():
						set_cam()
					return
				if cam_pick.x:
					var picked := cam_pick
					cam_pick = Vector2i.ZERO
					if region==picked.x and start.distance_to(event.position)<8 and is_same(hud.target(event.position),"cam"+str(picked.y)):
						tap_spare(picked.y)
					return
				if restart_pick and not connected_drag:
					var site := restart_pick
					restart_pick = 0
					if site==region and start.distance_to(event.position)<8 and is_same(hud.target(event.position),"restart") and state.can_tap_reduction(site):
						fit_pair(site,1)
					return
				if winding and crank_dragged(event.position):
					drag_crank(event.position)
					seat_starter(event.position)
					moved = true
				if winding_hub:
					abort_drag()
					save()
					return
				if connected_drag and not region:
					release_map_pair(event.position)
					return
				if connected_drag:
					if orrery_handoff:
						var chosen := pair_drop(event.position)
						abort_drag()
						if chosen: build_project(2,chosen)
						return
					if hud.production.torque.pull_target(self,event.position)>=0:
						var chosen: Array = hud.production.torque.pull_action(self,event.position)
						abort_drag()
						if chosen: hud.production.torque.apply(self,chosen)
						return
					if compound_drop(event.position):
						var held := compound_pick
						var twin: bool = hud.production.torque.lift.via_hub
						if twin:
							hud.quote_age = INF
							hud.lift_times(state,region)
							if not hud.production.torque.lift.recovery_twin(self):
								abort_drag()
								hud.notify("Twin unavailable   •   Shift canceled")
								return
						abort_drag()
						apply_rescue(held,true,twin)
						return
					if test_shift_drop(event.position):
						var pair := spare_pair
						var step: int = state.projects[0]
						if step==2:
							hud.quote_age = INF
							hud.lift_times(state,1)
							if not is_finite(hud.lift_paths[1][pair-1].finish):
								abort_drag()
								hud.notify("Load changed   •   Shift canceled")
								return
						abort_drag()
						act("hand" if state.drive else "drive")
						build_project(step,pair)
						return
					if hud.mill_drop(event.position):
						abort_drag()
						if state.link_mill():
							if state.jobs.has(0): island.populate(state,0)
							else: island.sample_builds(state)
							play_sound(LATCH)
							hud.notify("Gearmill first   •   Windmill queued")
							save()
						return
					var slot := pair_drop(event.position)
					var docked := hub_drop(event.position)
					var lift = hud.production.torque.lift
					var rig: Array = lift.held if lift.aimed(self,event.position) and lift.valid(self) else []
					var borrow: bool = lift.via_hub
					var timed := cam_drop(event.position)
					var detach: bool = releasing and docked
					var cross: int = hud.production.rollers.cross_drop(self,event.position)
					var payment := payment_pick
					var spare := spare_pair
					var downshift := drum_pick
					var restart := restart_pick
					var rescue := rescue_pick
					var sail_offer := sail_pick
					var press_pick: Array = lift.press_pick
					var tap: bool = not moved and event.position.distance_to(start) < 8
					abort_drag()
					if rig:
						if borrow and not state.borrow_die(region): return
						hud.production.torque.apply(self,rig)
						if borrow: hud.notify("Twin until "+state.job_name(region+3)+" finishes")
					elif timed: fit_project(region,state.projects[region-1],spare,true)
					elif cross>=0: hud.production.rollers.cross_release(self,cross)
					elif detach and not tap: uncouple()
					elif tap and press_pick:
						lift.apply_press(self,press_pick,event.position)
					elif tap and downshift:
						shift_at_hub(event.position,downshift)
					elif tap and payment.x:
						if port_at(event.position)==payment.y and payment==payment_target(): set_cam()
					elif tap and sail_offer:
						if port_at(event.position)==2: apply_sail_shift(sail_offer)
					elif tap and rescue:
						if port_at(event.position)==1: apply_rescue(rescue)
					elif tap and restart:
						# Do not arm a cam if the drive restarted during the gesture.
						if restart==region and port_at(event.position)==1 and state.can_tap_reduction(region):
							fit_pair(region,1)
					elif tap and spare and spare==port_at(event.position) and state.changing_load(region+3):
						tap_spare(spare)
					elif tap and is_same(hud.world_hit(start),"visit0"): fly_to(0)
					elif tap: hud.notify("Drag between the gear pair and the glowing hub")
					elif spare:
						if docked: build_project(state.projects[region-1],spare)
					elif slot: build_project(state.projects[region-1],slot)
					elif not hud.first_pair(state): hud.notify("Drag the glowing hub to a gear pair")
					return
				if placing:
					if restart_drag_site:
						finish_hub_restart(event.position.distance_to(restart_hub())<=RESTART_RADIUS)
						return
					if state.starting() or first_roof_fit() or sunwheel_fit(): update_drag(event.position)
					if roof_handoff and (not state.sunwheel_choice() or state.levels[1]!=1):
						abort_drag()
						return
					var dock := dock_via if dock_drop(event.position) else -1
					var supplier := bell_via if bell_drop(event.position) else 0
					var mill_first := bell_mill
					var queued_step := supplier_step
					var shift_on_fit := fit_shift
					var first := opening_first(event.position)
					abort_drag()
					# A building may project across the pickup in a side view.
					# A tap on the drive alone should never spend brass.
					if start.distance_to(event.position)<CRANK_SLOP: return
					if dock>=0:
						if state.link_dock(dock):
							if state.jobs.has(dock): island.populate(state,dock)
							else: island.sample_builds(state)
							play_sound(SEAT)
							hud.notify(state.NAMES[dock]+" → Skyport   •   Pay at each start")
							save()
						return
					var nearest := first if first>=0 else mount_at(event.position)
					if supplier:
						if state.link_bell(supplier,mill_first):
							var first_job := 0 if mill_first else supplier
							if state.jobs.has(first_job): island.populate(state,first_job)
							else: island.sample_builds(state)
							play_sound(SEAT)
							hud.notify("Mill → "+state.NAMES[supplier]+" → Bell" if mill_first else state.NAMES[supplier]+" → Great Bell queued")
							save()
						return
					if queued_step>=0:
						if state.projects[1]==queued_step and state.defer_supplier(nearest):
							hud.notify(state.job_name(5)+" first   •   "+state.NAMES[nearest]+" queued")
							play_sound(LATCH)
							save()
						else: hud.notify("Roof not queued   •   Drag again")
						return
					if nearest >= 0:
						if shift_on_fit: act("hand" if state.drive else "drive")
						act(nearest,open_bearing(nearest),first>=0)
						return
					if state.starting(): hud.notify("Drop the copper gear in the gold ring")
					elif state.bench_choice(): hud.notify("Drop on the Gearmill or Brassworks")
					else: hud.notify("Drop the gear on a marked site")
					return
				if dragging and not winding: camera_motion(event.position)
				var restart_both := shared_pick
				abort_drag()
				if not moved and event.position.distance_to(start) < 9:
					var hit = hud.target(event.position)
					# X or a queued spring click can restart the shaft during a tap.
					if restart_both:
						if not region and is_same(hit,"shift") and state.shared_restart(): act("shift")
					elif not ledger and hit is int and state.available(hit):
						hud.notify("Drag the drive gear here to build")
					elif hit is String and hit in ["hub","pair"]:
						hud.notify("Drag from the glowing bridge hub")
					else:
						act(hit)
		elif event.pressed and not blocked and not dragging and event.button_index in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_UP]:
			var direction := 1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1
			change_zoom(pow(1.13,direction*(event.factor if event.factor else 1.0)),event.position)
	elif not blocked and event is InputEventMouseMotion and dragging:
		if not winding:
			camera_motion(event.position)
		elif crank_dragged(event.position):
			moved = true
			drag_crank(event.position)
	elif not blocked and not dragging and event is InputEventMagnifyGesture and event.factor > 0:
		change_zoom(1.0/event.factor,event.position)
	elif not blocked and not dragging and event is InputEventPanGesture:
		change_zoom(exp(clampf(event.delta.y*0.055,-0.4,0.4)),event.position)
