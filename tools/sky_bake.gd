extends SceneTree
## Trace the permanent streets separately from the removable skyline.
## Its vertex alpha is free, so no UV atlas, extra draw or sampler is needed.
func _initialize():
	var args := OS.get_cmdline_user_args()
	var export_geometry := args[0]=="geometry"
	var streets := args.size()>2 and args[2]=="streets"
	var cache := preload("res://streets.gd").CACHE if streets else preload("res://dormant.gd").CACHE
	var scene: PackedScene = load(cache)
	var layers: Node = scene.instantiate()
	var stream := FileAccess.open(args[1],FileAccess.WRITE if export_geometry else FileAccess.READ)
	assert(stream)
	var count := 0
	for layer in layers.find_children("*","MeshInstance3D",true,false):
		if streets and layer.material_override.get_shader_parameter("lantern"): continue
		var arrays: Array = layer.mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		count += vertices.size()
		if export_geometry:
			assert(layer.transform==Transform3D.IDENTITY)
			assert(layer.get_parent()==layers or layer.get_parent().transform==Transform3D.IDENTITY)
			assert(indices.size()>0)
			stream.store_32(vertices.size())
			stream.store_32(indices.size())
			stream.store_buffer(vertices.to_byte_array())
			stream.store_buffer(arrays[Mesh.ARRAY_NORMAL].to_byte_array())
			stream.store_buffer(indices.to_byte_array())
		else:
			var weights := stream.get_buffer(vertices.size())
			assert(weights.size()==vertices.size())
			var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
			for i in weights.size(): colors[i].a = weights[i]/255.0
			arrays[Mesh.ARRAY_COLOR] = colors
			var model := ArrayMesh.new()
			model.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
			layer.mesh = model
	if not export_geometry:
		assert(stream.get_position()==stream.get_length())
		var baked := PackedScene.new()
		assert(baked.pack(layers)==OK)
		assert(ResourceSaver.save(baked,cache,ResourceSaver.FLAG_COMPRESS)==OK)
	stream.close()
	layers.free()
	print("PASS: sky ",args[0]," ",count," vertices")
	quit()
