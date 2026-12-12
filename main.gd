extends Node3D

var state := preload("res://kingdom.gd").new()
var island := preload("res://island.gd").new()
var hud := preload("res://hud.gd").new()
var camera := Camera3D.new()
var yaw := 0.0
var zoom := 14.0
var countdown := 5.0
var rewinding := 0.0
var dragging := false
var start := Vector2.ZERO
var sound := AudioStreamPlayer.new()

func _ready():
	var gain := state.restore()
	add_child(island)
	island.build(state)
	add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	update_camera()
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("ffeada")
	env.ambient_light_energy = 0.43
	camera.environment = env
	var sun := DirectionalLight3D.new()
	add_child(sun)
	sun.rotation_degrees = Vector3(-53,-38,0)
	sun.light_energy = 0.77
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 48
	var bg := MeshInstance3D.new()
	bg.mesh = QuadMesh.new()
	bg.mesh.size = Vector2(34,17)
	bg.position.z = -55
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var gradient := GradientTexture2D.new()
	gradient.gradient = Gradient.new()
	gradient.gradient.colors = PackedColorArray([Color("0b1d33"),Color("28707a")])
	gradient.fill_from = Vector2(0.5,0)
	gradient.fill_to = Vector2(0.5,1)
	mat.albedo_texture = gradient
	bg.material_override = mat
	camera.add_child(bg)
	add_child(sound)
	add_child(hud)
	hud.game = self
	if gain > 1:
		hud.notify("Welcome back!   +%d brass" % gain)

func update_camera():
	camera.size = zoom
	camera.position = Vector3(sin(yaw)*21,14,cos(yaw)*21) + Vector3.UP*1.2
	camera.look_at(Vector3.UP*1.2)
	camera.h_offset = zoom*0.255

func _process(delta):
	if rewinding > 0:
		rewinding = maxf(0,rewinding-delta)
		island.tick(-delta*6,state)
		for site in island.sites:
			site.scale.y = maxf(0.01,rewinding/1.2)
		if rewinding == 0:
			state.rewind()
			island.populate(state)
			hud.notify("A new era begins")
			save()
		hud.tick(delta)
		return
	island.tick(delta,state)
	state.brass += delta*state.rate()
	countdown -= delta
	if countdown < 0:
		save()
	hud.tick(delta)

func save():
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
			state.brass += state.wind_value()
			island.kick = 4
			chime(440 + 55*(int(island.time*5)%4))
			return
		"drive","hand":
			state.drive = action == "drive"
			chime(392)
		"mute":
			state.muted = not state.muted
			chime(440)
		"home":
			zoom = 14
			yaw = 0
			update_camera()
		"rewind":
			hud.confirm = true
		"no":
			hud.confirm = false
		"yes":
			hud.confirm = false
			rewinding = 1.2
			chime(294,1.1)
		_:
			if action is int and state.buy(action):
				island.populate(state)
				chime(523+action*132,1.1)
				hud.notify("Clockhaven awakens!" if action == 3 else state.NAMES[action]+"  •  Level "+str(state.levels[action]))
			else:
				return
	save()

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_SPACE: act("wind")
			KEY_ESCAPE: act("no")
			KEY_R: act("home")
			KEY_LEFT: yaw -= PI/8
			KEY_RIGHT: yaw += PI/8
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
				zoom = clampf(zoom+(1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1),10,17)
				update_camera()
	elif event is InputEventMouseMotion and dragging and event.position.distance_to(start) >= 9:
		yaw -= event.relative.x*0.008
		update_camera()
	elif event is InputEventMagnifyGesture:
		zoom = clampf(zoom/event.factor,10,17)
		update_camera()
