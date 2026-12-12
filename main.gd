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
	zoom = overview()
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
	route = SHOTS.slice(0,5)
	var stage = island.districts.stage
	if stage & Districts.EAST:
		route.append([Vector3(7.7,3.55,-3.62),0.28,6.85,0.36])
	if stage & Districts.WEST:
		route.append([Vector3(0,2,0),0.05,14.8,0.73])
		route.append([Vector3(-7.7,3.58,-3.62),-0.44,7.25,0.39])
	route.append([HOME,0.0,overview(),0.588])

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

func update_camera(focus := HOME, angle := 0.588):
	if inspecting:
		focus = Vector3(0,0.32,2.81)
		angle = 1.18
	camera.size = zoom
	camera.position = focus + Vector3(sin(yaw)*cos(angle),sin(angle),cos(yaw)*cos(angle))*25
	camera.look_at(focus)
	camera.h_offset = 0 if tour_time >= 0 else zoom*0.255

func overview() -> float:
	return 20.5 if island.districts.stage else 14.0

func _process(delta):
	var goal := 0.0 if not island.districts.stage else (1.0 if state.levels[3] else 0.58)
	var next := move_toward(night,goal,delta*0.65)
	if next != night:
		night = next
		sun.light_energy = 0.71-night*0.21
		sky.set_shader_parameter("twilight",night)
	if automatic and tour_time < 0 and zoom != overview():
		zoom = move_toward(zoom,overview(),delta*4.7)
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
	match action:
		"wind":
			state.wind()
			island.kick = 4
			chime(440 + 55*(int(island.time*5)%4))
			return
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
			inspecting = true
			automatic = false
			yaw = 0
			zoom = 6.85
			update_camera()
			return
		"tour":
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
			inspecting = false
			if tour_time >= 0:
				island.citadel.position.y = 0
				island.citadel.rotation.y = 0
				for i in 4:
					island.sites[i].position.y = 0
					island.sites[i].rotation.y = 0 if not state.levels[i] or i == 3 else (0.32 if i == 0 else -0.34)
			tour_time = -1.0
			automatic = true
			zoom = overview()
			yaw = 0
			update_camera()
		"rewind":
			hud.confirm = true
		"no":
			hud.confirm = false
		"yes":
			if inspecting:
				inspecting = false
				automatic = true
				zoom = overview()
				yaw = 0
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
					automatic = not inspecting
					var additions := island.districts.stage ^ previous
					hud.notify("Sunwheel Foundry rises" if additions & Districts.WEST else ("Starwatch rises" if additions & Districts.EAST else "Sky lanes open"))
			else:
				return
	save()

func _input(event):
	if event is InputEventKey and event.keycode in [KEY_F3, KEY_P]:
		if event.pressed and not event.echo:
			overlay.toggle()
		return
	if event is InputEventKey and event.pressed and event.keycode == KEY_T and not event.echo:
		act("tour")
		return
	if tour_time >= 0:
		if (event is InputEventKey or event is InputEventMouseButton) and event.pressed:
			act("home")
			dragging = false
			start = Vector2(-100,-100)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_SPACE: act("wind")
			KEY_ESCAPE: act("home" if inspecting and not hud.confirm else "no")
			KEY_G: act("inspect")
			KEY_R: act("home")
			KEY_LEFT: yaw -= PI/8
			KEY_RIGHT: yaw += PI/8
		if tour_time < 0:
			update_camera()
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				start = event.position
				dragging = start.x < 856 and not hud.confirm
			else:
				dragging = false
				if event.position.distance_to(start) < 9:
					act(hud.target(event.position))
		elif event.pressed and event.position.x < 856:
			if event.button_index in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_UP]:
				automatic = false
				zoom = clampf(zoom+(1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1),4.6 if inspecting else 10.0,9.0 if inspecting else 24.0)
				update_camera()
	elif event is InputEventMouseMotion and dragging and event.position.distance_to(start) >= 9:
		yaw -= event.relative.x*0.008
		update_camera()
	elif event is InputEventMagnifyGesture:
		automatic = false
		zoom = clampf(zoom/event.factor,4.6 if inspecting else 10.0,9.0 if inspecting else 24.0)
		update_camera()
