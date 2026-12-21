extends "res://tests/starter.gd"
## Run in the Clockhaven project after recording tests/starter.gd at 1280x800.
## Pass the frame directory after --. Use --delay to test one frame of lag.
## Reads %03d.jpg, or lossless PNG frames decoded from the shared film.
var readings := [[],[],[],[],[]]
var directory := ""
var extension := ""
var delay := 0
var missing := false

func run():
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		printerr("Pass a frame directory after --")
		quit(1)
		return
	directory = args[0]
	delay = int("--delay" in args)
	extension = "png" if FileAccess.file_exists(directory.path_join("000.png")) else "jpg"
	# Replay the same input sequence without touching the recording.
	path = ""
	await super.run()
	check_readings()

func sample(_p: Vector2, _down: bool):
	game._process(1.0/24)
	var city = game.island
	if game.state.jobs.has(0) and not missing:
		var file := directory.path_join("%03d.%s"%[frame-delay,extension])
		var image := Image.load_from_file(file)
		if not image or image.get_size()!=Vector2i(1280,800):
			printerr("Missing or incorrectly sized frame ",file)
			missing = true
			frame += 1
			return
		for j in 5:
			var wheel: Node3D = city.handwheel if j==0 else city.flank_wheels[j-1]
			if not wheel.is_visible_in_tree() or (j and extension_of(wheel)<0.99): continue
			var face := wheel.global_position+Vector3.UP*0.15*1.13
			var angle := preload("res://tests/motion.gd").enamel_angle(game,image,face,
				0.76 if j==0 else 0.366,1.12 if j==0 else 0.588,true)
			var error := absf(rad_to_deg(angle_difference(angle,-wheel.rotation.y))) if is_finite(angle) else 180.0
			readings[j].append(error)
	frame += 1

func check_readings():
	var ok := not missing
	for j in readings.size():
		var row: Array = readings[j]
		if row.size()<50:
			printerr("Too few full-size views of wheel ",j)
			ok = false
			continue
		row.sort()
		var p95: float = row[ceili(row.size()*0.95)-1]
		print("Wheel %d | n %d | median %.3f | p95 %.3f | peak %.3f degrees"%[
			j,row.size(),row[row.size()/2],p95,row.back()])
		if p95>2.0 or row.back()>3.0: ok = false
	if not ok:
		printerr("The rendered winding train has drifted from the simulated shafts")
		quit(1)
		return
	print("PASS: visible winding train follows simulated shafts")
