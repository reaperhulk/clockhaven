extends Node3D

var state := preload("res://kingdom.gd").new()
var island := preload("res://island.gd").new()
var hud := preload("res://hud.gd").new()
var camera := Camera3D.new()
var yaw := 0.0
var zoom := 14.0
var sky := ShaderMaterial.new()
var night := 0.0
var sun := DirectionalLight3D.new()
var route := []
const Districts = preload("res://archipelago.gd")
var automatic := true
var inspecting := false
var countdown := 5.0
var rewinding := 0.0
var dragging := false
var start := Vector2.ZERO
var sound := AudioStreamPlayer.new()

var overlay := preload("res://performance_overlay.gd").new()
var benchmarking := false

func _ready():
	var run_benchmark := "--benchmark" in OS.get_cmdline_user_args()
	benchmarking = benchmarking or run_benchmark
	var gain := 0.0 if benchmarking else state.restore()
	add_child(island)
	island.build(state)
	reset_view()
	if not benchmarking: display.setup(get_window())
	add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	update_camera()
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("cbd8ff")
	env.ambient_light_energy = 0.39
	camera.environment = env
	add_child(sun)
	sun.rotation_degrees = Vector3(-53,-38,0)
	sun.light_color = Color("ffdfad")
	sun.light_energy = 0.71
	var rim := DirectionalLight3D.new()
	add_child(rim)
	rim.rotation_degrees = Vector3(-24,138,0)
	rim.light_color = Color("a3dfff")
	rim.light_energy = 0.39
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 48
	var bg := MeshInstance3D.new()
	bg.mesh = QuadMesh.new()
	bg.mesh.size = Vector2(52,26)
	bg.position.z = -55
	sky.shader = preload("res://dusk.gdshader")
	bg.material_override = sky
	bg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	camera.add_child(bg)
	add_child(sound)
	add_child(hud)
	add_child(overlay)
	hud.game = self
	if run_benchmark:
		set_process(false)
		set_process_input(false)
		preload("res://benchmark.gd").measure.call_deferred(self)
	if gain > 1:
		hud.notify("Welcome back!   +%d brass" % gain)

const HOME = Vector3(0,1.2,0)
var tour_time := -1.0
const SHOTS = [
	[Vector3(0,0.22,3.72), -0.36, 5.3, 1.08],
	[Vector3(-2.85,1.0,1.9), -0.08, 6.4, 0.62],
	[Vector3(-2.08,1.83,-1.35), -0.79, 7.0, 0.42],
	[Vector3(0,3.76,-0.3), 0.16, 5.9, 0.24],
	[Vector3(2.55,2.31,0.23), 0.83, 8.7, 0.58],
	[HOME, 0.0, 14.0, 0.588]
]

func plan_route():
	route = [SHOTS[0]]
	if state.levels[0]: route.append(SHOTS[1])
	if state.levels[1]: route.append(SHOTS[2])
	if island.upper.visible: route.append(SHOTS[3])
	if state.levels[1]: route.append(SHOTS[4])
	var stage = island.districts.stage
	if stage & Districts.EAST:
		route.append([Vector3(7.7,3.55,-3.62),0.28,6.85,0.36])
	if stage & Districts.WEST:
		route.append([Vector3(0,2,0),0.05,14.8,0.73])
		route.append([Vector3(-7.7,3.58,-3.62),-0.44,7.25,0.39])
	route.append([center_point(),0.0,overview(),0.588])

func tour(delta):
	tour_time += delta
	# The tower telescopes up as the camera travels from the winding key.
	var lift := smoothstep(1.6,5.1,tour_time)
	island.citadel.position.y = -7.8*(1.0-lift)
	island.citadel.rotation.y = (lift-1.0)*PI*0.5
	island.sites[3].position.y = island.citadel.position.y
	for i in 3:
		var start_time: float = [0.2,6.2,5.2][i]
		var t := smoothstep(start_time,start_time+1.6,tour_time)
		island.sites[i].position.y = -(1.0-t)*6.4
		island.sites[i].rotation.y = (0.32 if i == 0 else -0.34) + (t-1)*PI/2
	var step := tour_time / 2.25
	if step >= route.size()-1:
		act("home")
		return
	var a := maxi(0,int(step)-1)
	var b := int(step)
	var c := b+1
	var d := mini(c+1,route.size()-1)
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
var pitch := 0.588
var flight: Tween
var winding := false
var wheel_angle := 0.0
var winding_distance := 0.0
var moved := false

func overview() -> float:
	if not state.levels[0]: return 8.1
	if not island.districts.stage: return 12.0 if not state.levels[1] else 13.7
	return 19.5 if ledger else 16.5

func center_point() -> Vector3:
	if not state.levels[0]: return Vector3(0,0.1,3.1)
	return HOME if state.levels[2] else Vector3(0,0.2,0)

func region_point(index: int) -> Vector3:
	var anchor := Districts.ANCHOR
	return Vector3(-anchor.x if index==1 else anchor.x,2.74,anchor.z)

func reset_view():
	zoom = overview()
	focus = center_point()
	pitch = 0.86 if not state.levels[0] else 0.588
	yaw = 0.0
	region = 0

func stop_flight():
	if flight and flight.is_valid():
		flight.kill()
	automatic = false

func fly_to(index: int):
	if index: ledger = false
	stop_flight()
	inspecting = false
	region = index
	flight = create_tween()
	flight.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	flight.tween_property(self,"zoom",overview(),0.85)
	flight.parallel().tween_property(self,"focus",center_point(),0.85)
	flight.parallel().tween_property(self,"pitch",0.588,0.85)
	flight.parallel().tween_property(self,"yaw",0.0,0.85)
	if index:
		flight.tween_interval(0.42)
		flight.tween_property(self,"focus",region_point(index),1.1)
		flight.parallel().tween_property(self,"zoom",8.2,1.1)
		flight.parallel().tween_property(self,"pitch",0.51,1.1)
	flight.tween_callback(update_camera)

func update_camera(target := Vector3.INF, angle := -1.0):
	if target == Vector3.INF:
		target = focus
		angle = pitch
	camera.size = zoom
	camera.position = target + Vector3(sin(yaw)*cos(angle),sin(angle),cos(yaw)*cos(angle))*32
	camera.look_at(target)
	camera.h_offset = zoom*0.255 if ledger and tour_time < 0 else 0.0

func screen_point(world: Vector3) -> Vector2:
	return camera.unproject_position(world)

func wheel_vector(p: Vector2) -> Vector2:
	var center := screen_point(Vector3(0,0.24,4.34))
	return (p-center)/Vector2(1.0,sin(pitch))

func change_zoom(factor: float, point := Vector2(-1,-1)):
	stop_flight()
	var old := zoom
	zoom = clampf(zoom*factor,3.2,24.0)
	if point.x >= 0 and zoom < old:
		var d := point-Vector2(436 if ledger else 640,400)
		focus += (camera.basis.x*d.x-camera.basis.y*d.y)*(old-zoom)/800.0
	elif zoom > old:
		var target := center_point() if not inspecting else Vector3(0,0.32,2.81)
		focus = focus.lerp(target,clampf((zoom-old)/maxf(overview()-old,0.1),0,1))
	update_camera()

func build_project(step: int):
	if not state.invest(region,step):
		if step < 3 and region:
			hud.notify("Need %d more brass" % ceili(state.PROJECT_COSTS[region-1][step]-state.brass))
		return
	island.refresh_plots(state)
	island.districts.refresh(state,true)
	island.raise_section(island.upper,state.projects[1]>=3,true)
	hud.notify(state.PROJECTS[region-1][step]+" restored")
	chime(654,0.8)
	if step == 2:
		fly_to(0)
	else:
		focus = region_point(region)
		zoom = 8.2
		update_camera()
	save()

func _process(delta):
	var goal := 0.0 if not island.districts.stage else (1.0 if state.levels[3] else 0.58)
	var next := move_toward(night,goal,delta*0.65)
	if next != night:
		night = next
		sun.light_energy = 0.71-night*0.21
		sky.set_shader_parameter("twilight",night)
	if flight and flight.is_running(): update_camera()
	if automatic and (zoom != overview() or focus != center_point()):
		reset_view()
		update_camera()
	if tour_time >= 0:
		tour(delta)
	if rewinding > 0:
		rewinding = maxf(0,rewinding-delta)
		island.tick(-delta*6,state)
		for site in island.sites:
			site.scale.y = maxf(0.01,rewinding/1.2)
		if rewinding == 0:
			automatic = true
			state.rewind()
			island.populate(state)
			hud.notify("A new era begins")
			save()
		hud.tick(delta)
		return
	state.advance(delta)
	island.tick(delta,state)
	countdown -= delta
	if countdown < 0:
		save()
	hud.tick(delta)

func save():
	if benchmarking:
		return
	countdown = 5.0
	if state.save_game() != OK:
		hud.notify("Save failed. Check disk space.")

func _notification(what):
	if what in [NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_FOCUS_OUT] and is_node_ready():
		save()

func chime(hz: float, duration := 0.22):
	if state.muted:
		return
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = 22050
	var bytes := PackedByteArray()
	bytes.resize(2*int(clip.mix_rate*duration))
	for i in bytes.size()/2:
		var t := float(i)/clip.mix_rate
		var phase := hz*TAU*t
		var amplitude := minf(t*200,1)*exp(-6*t/duration)
		bytes.encode_s16(i*2,int(5300*amplitude*(sin(phase)+0.35*sin(phase*1.5))))
	clip.data = bytes
	sound.stream = clip
	sound.play()

func act(action):
	if rewinding > 0 or (hud.confirm and action not in ["yes","no"]):
		return
	if display.opened:
		if action is String and action.begins_with("size"):
			if action == "size_off": return
			display.select(int(action.substr(4)))
		display.opened = false
		return
	if action is String and action.begins_with("visit"):
		var index := int(action.substr(5))
		if state.region_open(index):
			ledger = false
			fly_to(index)
		return
	if action is String and action.begins_with("project"):
		build_project(int(action.substr(7)))
		return
	match action:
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
		"wind":
			state.wind()
			island.kick = 4
			chime(440 + 55*(int(island.time*5)%4))
			return
		"shift":
			state.shift(not state.drive)
			hud.notify("Speed   2:1" if state.drive else "Torque   1:1")
			chime(392)
		"drive","hand":
			state.shift(action == "drive")
			chime(392)
		"mute":
			state.muted = not state.muted
			chime(440)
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
				for tween in island.rising.values():
					if tween.is_running():
						tween.custom_step(2.0)
				plan_route()
				tour_time = 0
				tour(0)
			return
		"home":
			stop_flight()
			inspecting = false
			if tour_time >= 0:
				island.citadel.position.y = 0
				island.citadel.rotation.y = 0
				for i in 4:
					island.sites[i].position.y = 0
					island.sites[i].rotation.y = 0 if not state.levels[i] or i == 3 else (0.32 if i == 0 else -0.34)
			tour_time = -1.0
			automatic = true
			reset_view()
			update_camera()
		"rewind":
			hud.confirm = true
		"no":
			hud.confirm = false
		"yes":
			stop_flight()
			inspecting = false
			reset_view()
			update_camera()
			for tween in island.rising.values():
				tween.kill()
			hud.confirm = false
			rewinding = 1.2
			chime(294,1.1)
		_:
			if action is int and state.buy(action):
				var previous := island.districts.stage
				island.populate(state,action)
				chime(523+action*132,1.1)
				hud.notify("Clockhaven awakens!" if action == 3 else state.NAMES[action]+"  •  Level "+str(state.levels[action]))
				if island.districts.stage != previous:
					var additions := island.districts.stage ^ previous
					fly_to(1 if additions & Districts.WEST else (2 if additions & Districts.EAST else 0))
					hud.notify("Sunwheel Foundry rises" if additions & Districts.WEST else ("Starwatch rises" if additions & Districts.EAST else "Sky lanes open"))
				elif state.levels[action] == 1:
					fly_to(0)
			elif action is int and state.available(action):
				hud.notify("Need %d more brass" % ceili(state.cost(action)-state.brass))
				return
			else:
				return
	save()

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_F3, KEY_P]:
			overlay.toggle()
			return
		if event.keycode == KEY_ESCAPE and display.opened:
			display.opened = false
			return
		if event.keycode == KEY_F11:
			display.select(1 if get_window().mode == Window.MODE_FULLSCREEN else display.SIZES.size())
			return
	if tour_time >= 0:
		if (event is InputEventKey or event is InputEventMouseButton) and event.pressed:
			act("home")
			start = Vector2(-100,-100)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if display.opened: return
		if hud.confirm and event.keycode != KEY_ESCAPE: return
		match event.keycode:
			KEY_SPACE: act("wind")
			KEY_ESCAPE: act("no" if hud.confirm else "home")
			KEY_T: act("tour")
			KEY_G: act("inspect")
			KEY_R: act("home")
			KEY_TAB: act("ledger")
			KEY_MINUS, KEY_KP_SUBTRACT: change_zoom(1.2)
			KEY_EQUAL, KEY_PLUS, KEY_KP_ADD: change_zoom(1.0/1.2)
			KEY_LEFT, KEY_RIGHT:
				stop_flight()
				yaw += PI/8 if event.keycode == KEY_RIGHT else -PI/8
				update_camera()
	var blocked := display.opened or hud.confirm
	if event is InputEventMouseMotion and not blocked and event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
		stop_flight()
		focus -= (camera.basis.x*event.relative.x-camera.basis.y*event.relative.y)*zoom/800.0
		update_camera()
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				start = event.position
				moved = false
				dragging = not blocked and (not ledger or start.x < 850)
				var hit = hud.target(start)
				winding = dragging and hit is String and hit == "wind" and wheel_vector(start).length() < 1100/zoom
				wheel_angle = wheel_vector(start).angle()
				winding_distance = 0
			else:
				dragging = false
				winding = false
				if not moved and event.position.distance_to(start) < 9:
					act(hud.target(event.position))
		elif event.pressed and not blocked and event.button_index in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_UP]:
			var direction := 1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1
			change_zoom(pow(1.13,direction*(event.factor if event.factor else 1.0)),event.position)
	elif not blocked and event is InputEventMouseMotion and dragging and (moved or event.position.distance_to(start) >= 9):
		moved = true
		if winding:
			var angle := wheel_vector(event.position).angle()
			winding_distance += wrapf(angle-wheel_angle,-PI,PI)
			wheel_angle = angle
			while absf(winding_distance) >= TAU/6:
				winding_distance -= signf(winding_distance)*TAU/6
				act("wind")
		else:
			stop_flight()
			yaw -= event.relative.x*0.008
			pitch = clampf(pitch+event.relative.y*0.004,0.28,1.4)
			update_camera()
	elif not blocked and event is InputEventMagnifyGesture and event.factor > 0:
		change_zoom(1.0/event.factor,event.position)
	elif not blocked and event is InputEventPanGesture:
		change_zoom(exp(clampf(event.delta.y*0.055,-0.4,0.4)),event.position)
