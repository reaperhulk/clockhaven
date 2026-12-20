extends SceneTree
## Check both pointer states and each possible partial workshop at one
## and two physical pixels per map unit. No city or font draws in the sample.
class Sheet extends "res://hud.gd":
	var rings := preload("res://workshop_ring.gd").new()
	func center(count: Vector2i,hover: bool) -> Vector2:
		return Vector2(32+count.x*52+(480 if hover else 0),32+(count.y-2)*52)

	func _draw():
		for total in range(2,10):
			for done in total:
				var count := Vector2i(done,total)
				for hover in [false,true]:
					draw_mesh(rings.mesh(self,count,hover),null,Transform2D(0.,center(count,hover)))

func _initialize(): call_deferred("run")

func sample(image: Image,p: Vector2,color: Color):
	var pixel := image.get_pixelv(Vector2i(p))
	assert(Vector3(pixel.r-color.r,pixel.g-color.g,pixel.b-color.b).length()<.09,str(p,pixel,color))

func run():
	var sheet := Sheet.new()
	var folder := OS.get_environment("NORTH_SHOTS")
	if folder: DirAccess.make_dir_recursive_absolute(folder)
	var viewport := SubViewport.new()
	viewport.disable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	viewport.add_child(sheet)
	for density in [1,2]:
		viewport.size = Vector2i(960,428)*density
		sheet.scale = Vector2.ONE*density
		sheet.queue_redraw()
		for frame in 3: await RenderingServer.frame_post_draw
		var image := viewport.get_texture().get_image()
		if folder: assert(image.save_png(folder.path_join("workshop-%dx.png"%density))==OK)
		assert(sheet.rings.cache.size()==88)
		var calls := viewport.get_render_info(Viewport.RENDER_INFO_TYPE_CANVAS,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
		assert(calls>0 and calls<=88,str(calls))
		for total in range(2,10):
			for done in total:
				var count := Vector2i(done,total)
				for hover in [false,true]:
					var p := sheet.center(count,hover)
					for j in total:
						var a := TAU*j/total
						var axis := Vector2.UP.rotated(a+PI/total)
						sample(image,(p+15.*axis)*density,sheet.MINT if j<done else sheet.GOLD)
						sample(image,(p+15.*Vector2.UP.rotated(a))*density,sheet.INK)
					if hover:
						var border := image.get_pixelv(Vector2i((p+20.*Vector2.RIGHT)*density))
						assert(border.r>.6 and border.b>.5)
		print(density,"x | 88 workshop rings | ",calls," draws")
	print("PASS: workshop progress rings")
	quit()
