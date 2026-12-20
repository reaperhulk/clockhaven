extends "res://tests/bench.gd"
## Use a fresh user directory. Verify both the menu selection and reload.
func run():
	if FileAccess.file_exists("user://display.cfg"):
		quit(1)
		return
	if output: DirAccess.make_dir_recursive_absolute(output)
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	game.display.setup(root)
	var s = game.state
	s.levels = [3,2,0,0]
	s.muted = true
	game.island.populate(s)
	game._process(3)
	game.automatic = false
	game.focus = s.PLOTS[1]+Vector3.UP*1.6
	game.pitch = 0.72
	game.yaw = -0.22
	game.zoom = 6.1
	game.update_camera()
	for i in [0,1,2,3,1]:
		game.act("display")
		if output:
			await photo("menu")
			var action := "shadow"+str(i)
			var box: Rect2 = game.hud.hits[action]
			assert(game.hud.target(box.get_center())==action)
			for prefix in ["effects_level","gear_level","music_level"]:
				for j in 3:
					var key: String = prefix+str(j)
					var button: Rect2 = game.hud.hits[key]
					assert(game.hud.target(button.get_center())==key)
		game.act("shadow"+str(i))
		assert(game.display.opened and game.display.shadows==i)
		game.act("close")
		assert(game.sun.shadow_enabled==(i!=0))
		await photo("works"+str(i))
		game.zoom = 25
		game.update_camera()
		assert(game.sun.shadow_enabled==(i>=2))
		var fresh = preload("res://display_settings.gd").new()
		fresh.setup(root)
		assert(fresh.shadows==i)
		game.zoom = 6.1
		game.update_camera()
	print("PASS: shadow levels, zoom and saved preference")
	quit()
