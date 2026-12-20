extends SceneTree
## Regenerate the scalar samples used for both scales of brushed metal.
## Filtering and mip selection happen on the GPU, in part coordinates.
func _initialize():
	var rng := RandomNumberGenerator.new()
	rng.seed = 498
	var values := PackedByteArray()
	values.resize(256*256)
	for i in values.size(): values[i] = rng.randi()&255
	var image := Image.create_from_data(256,256,false,Image.FORMAT_L8,values)
	quit(image.save_png("res://grain.png"))
