extends SceneTree

const State = preload("res://kingdom.gd")
const Island = preload("res://island.gd")
const Metal = preload("res://metalwork.gd")

func _initialize():
	# For each external mesh a tooth center must meet a gap, even when
	# direction changes and the line of centers is oblique.
	for teeth in State.PAIRS + State.LOCAL + [Vector2i(144,18),Vector2i(32,12),Vector2i(18,40),Vector2i(28,14), Vector2i(28,16), Vector2i(16,16),Vector2i(12,18)]:
		check_clearance(teeth)
		for angle in [PI,1.78,-1.72]:
			var initial := 0.73
			var phase := Island.mesh_phase(angle,initial,teeth.x,teeth.y)
			for delta in [-159.0,-0.1,0.0,1.84,68.0]:
				var driver: float = initial+delta
				var follower: float = phase-delta*teeth.x/teeth.y
				var contact: float = (angle-driver)*teeth.x+(angle+PI-follower)*teeth.y
				assert(absf(wrapf(contact-PI,-PI,PI)) < 0.00001)
			for n in [teeth.x,teeth.y]:
				assert(Metal.half_width(n,n,n+2) > 0.0)
				assert(Metal.half_width(n,n,n)*n < PI/2)
	var model := State.new()
	model.levels = [1,0,0,0]
	assert(model.forecast(true) > model.forecast(false))
	model.advance(10)
	var old_speed := model.speed
	model.levels = [5,5,5,1]
	assert(model.forecast(true) < model.forecast(false))
	model.advance(10)
	assert(model.speed < old_speed)
	var power := model.torque()*model.speed
	assert(is_equal_approx(power,model.stall_torque()*(1-model.speed/model.FREE_SPEED)*model.speed))
	var one := State.new()
	one.levels = model.levels.duplicate()
	var many := State.new()
	many.levels = one.levels.duplicate()
	for mode in [true,false,true]:
		for state in [one,many]:
			state.shift(mode)
			state.wind()
		one.advance(4)
		for i in 240:
			many.advance(1.0/60)
		assert(absf(one.brass-many.brass) < 1e-7)
		assert(absf(one.speed-many.speed) < 1e-7)
		assert(absf(one.output_angle-many.output_angle) < 1e-7)
	print("PASS: mesh phase, involute tips, torque, power, frame independence")
	quit()

# The first face of each strip is the outside wall. Read its leading
# vertex so this test checks the actual discretized geometry, not just ratios.
func outline(n: int) -> PackedVector2Array:
	var m := Metal.new()
	m.rim(n,n,0.15,Color.WHITE,true)
	var points := PackedVector2Array()
	for i in range(0,m.indices.size(),3):
		var a: Vector3 = m.vertices[m.indices[i]]
		var b: Vector3 = m.vertices[m.indices[i+1]]
		var c: Vector3 = m.vertices[m.indices[i+2]]
		assert((b-a).cross(c-a).length_squared()>1e-18)
		if a.y>0 and b.y>0 and c.y<0:
			points.append(Vector2(b.x,b.z))
	assert(points.size()==11*n)
	return points

func check_clearance(pair: Vector2i):
	var a := outline(pair.x)
	var b := outline(pair.y)
	for i in 48:
		var angle := TAU*i/(48*pair.x)
		var phase := Island.mesh_phase(0.0,angle,pair.x,pair.y)
		var driver := Transform2D(-angle,Vector2.ZERO)*a
		var follower := Transform2D(-phase,Vector2(0,pair.x+pair.y))*b
		var overlap := Geometry2D.intersect_polygons(driver,follower)
		assert(overlap.is_empty(), "Tooth collision %s at sample %d" % [pair,i])
