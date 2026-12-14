extends "res://tests/zoom.gd"
## Rehearse the opening camera gestures with the real input handler.
## Set CAMERA_FILM to save 24 fps frames with a recording-only pointer.
var folder := OS.get_environment("CAMERA_FILM")
var cursor
var frame := 0
var caption: Label

func sample(p: Vector2, held: bool):
	game._process(1.0/24)
	if folder:
		cursor.show_at(p,held)
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_jpg(folder.path_join("%03d.jpg"%frame),0.97)==OK)
	frame += 1

func drag(p: Vector2, span: Vector2, shift: bool, anchor: Vector3):
	var center: Vector2 = game.screen_point(anchor)
	click(p,true,shift)
	assert(game.panning if shift else game.dragging and not game.winding)
	for i in 36:
		var motion := InputEventMouseMotion.new()
		motion.position = p+span*smoothstep(0,35,i)
		motion.relative = motion.position-game.pointer
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		motion.shift_pressed = shift
		game._input(motion)
		await sample(motion.position,true)
		if not shift: check_anchor(anchor,center)
	click(p+span,false)
	if shift: center += span
	check_anchor(anchor,center)
	await sample(p+span,false)

func run():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	game.state.muted = true
	if folder:
		DirAccess.make_dir_recursive_absolute(folder)
		caption = Label.new()
		caption.position = Vector2(332,110)
		caption.size = Vector2(616,40)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.add_theme_font_size_override("font_size",22)
		caption.add_theme_color_override("font_color",Color("7affdf"))
		caption.add_theme_constant_override("outline_size",7)
		game.hud.add_child(caption)
		cursor = preload("res://tests/pointer.gd").new()
		game.hud.add_child(cursor)
	game._process(1)
	if folder: caption.text = "Drag empty space to orbit"
	var sky := Vector2(276,345)
	for i in 10: await sample(sky,false)
	await drag(sky,Vector2(-87,32),false,game.focus)
	assert(game.orbit_hint>3)
	if folder: caption.text = "Shift + click the handle to set the pivot"
	var grip: Vector2 = game.screen_point(game.island.handle.to_global(game.island.GRIP))
	for i in 44:
		await sample((sky+Vector2(-87,32)).lerp(grip,smoothstep(11,42,i)),false)
	click(grip,true)
	for i in 23: await sample(grip,true)
	click(grip,false)
	if folder: caption.text = "Drag again to orbit around the handle"
	var pivot: Vector3 = game.focus
	assert(game.pivot_learned and pivot.distance_to(game.island.handle.to_global(game.island.GRIP))<0.15)
	var center: Vector2 = game.screen_point(pivot)
	for i in 25: await sample(center.lerp(sky,smoothstep(3,24,i)),false)
	var turn := Vector2(165,12)
	await drag(sky,turn,false,pivot)
	assert(game.orbit_hint==0)
	if folder: caption.text = "Shift + drag to pan"
	for i in 16: await sample((sky+turn).lerp(center,smoothstep(0,15,i)),false)
	var pan := Vector2(-145,74)
	await drag(center,pan,true,pivot)
	for i in 17: await sample(center+pan,false)
	assert(game.state.brass==0 and not game.winding and peak<0.01)
	print("PASS: camera guide | ",frame," frames, drift ",peak," px")
	quit()
