extends SceneTree

const State = preload("res://kingdom.gd")
const Island = preload("res://island.gd")
const Metal = preload("res://metalwork.gd")

const Detail = Metal.Detail

func strips(n: int, detail: int) -> int:
	if detail==Detail.FULL: return 11
	if detail==Detail.DISTANT and n<20: return 9
	return 7

# A closed surface has one matching reverse edge for each directed
# edge. Check by position because the caps and walls split normals.
func check_rim(n: int, involute: bool, detail := Detail.FULL):
	var m := Metal.new()
	m.rim(n,n,0.15,Color.WHITE,involute,detail)
	assert(m.indices.size()==3*n*(8+4*strips(n,detail) if involute else 28))
	if involute:
		var contacts := 0
		var base := n*cos(deg_to_rad(25.0))
		for i in m.vertices.size():
			var normal: Vector3 = m.normals[i]
			var point: Vector3 = m.vertices[i].slide(Vector3.UP)
			var r := point.length()
			if absf(normal.y)>0.5 or r<n-2.499 or r>n+1.999: continue
			assert(normal.is_normalized())
			assert(absf(point.cross(normal).length()-minf(r,base))<0.00004)
			if absf(r-n)<0.0001:
				assert(absf(point.normalized().dot(normal)-sin(deg_to_rad(25.0)))<0.00001)
				contacts += 1
		assert(contacts==n*4,"Each flank shares both pitch vertices")
	var edges := {}
	for i in range(0,m.indices.size(),3):
		var a: Vector3 = m.vertices[m.indices[i]]
		var b: Vector3 = m.vertices[m.indices[i+1]]
		var c: Vector3 = m.vertices[m.indices[i+2]]
		assert((c-a).cross(b-a).dot(m.normals[m.indices[i]])>0)
		for edge in [[a,b],[b,c],[c,a]]:
			assert(not edges.has(edge))
			edges[edge] = true
	for edge in edges:
		assert(edges.has([edge[1],edge[0]]),"Open rim at "+str(edge))

# Even an inscribed chord on a compact clock casting must cover
# the bore. Only the buried wall can disappear in the shipping mesh.
func check_seat(n: int, detail: int, segments: int):
	var apothem := (n-3.5)*cos(PI/segments)
	var m := Metal.new()
	m.rim(n,n,0.15,Color.WHITE,true,detail,apothem)
	var bore_vertices := 0
	for point in m.vertices:
		var r := point.slide(Vector3.UP).length()
		if r>n-2.51: continue
		assert(r<apothem and r>(n-3.5)*0.9)
		bore_vertices += 1
	assert(bore_vertices>=4*n)
	assert(m.indices.size()==3*n*(4+4*strips(n,detail)))

# Compare every corner in submission order. The indexed version must
# retain the exact geometry, lighting normals and pigment at each one.
func check_shared_caps():
	for n in [12,16,20,38,144]:
		for detail in [Detail.FULL,Detail.DISTANT]:
			var pieces := []
			for reference in [true,false]:
				Metal.full_castings = reference
				var m := Metal.new()
				m.ring(0,0.12,0.14,0.06,Color.ORANGE,n)
				m.ring(0,0.15,0.19,0.04,Color.BLUE,n,Metal.SEATED)
				m.rim(n,n,0.12,Color.GOLD,true,detail)
				pieces.append(m)
			var original: Metal = pieces[0]
			var shared: Metal = pieces[1]
			assert(original.vertices.size()-shared.vertices.size()==3*n+4*(n-1))
			assert(shared.indices.size()==original.indices.size())
			for i in shared.indices.size():
				var a := original.indices[i]
				var b := shared.indices[i]
				assert(original.vertices[a]==shared.vertices[b])
				assert(original.normals[a]==shared.normals[b])
				assert(original.colors[a]==shared.colors[b])
	print("Shared caps | identical indexed corners across 10 profiles")

# Compare a burst of taps with advancing to each physical click by hand.
# Include slack, a partly wound tooth and both spring gear ratios.
func check_powered_taps():
	for restored in [false,true]:
		var s = State.new()
		s.levels = [3,2,1,0]
		if restored: s.projects[0] = 3
		s.turn_crank(0.37)
		s.turn_crank(-0.19)
		var reference = s.simulation_copy()
		var count := 3 if restored else 6
		for i in count:
			assert(s.queue_wind())
			var travel: float = reference.crank_slack+reference.CLICK-reference.stroke
			reference.advance(travel/reference.TAP_SPEED)
			assert(reference.turn_crank(travel)==1)
		assert(not s.queue_wind() and s.reserve==0)
		var duration: float = (count*s.CLICK+0.19-0.37)/s.TAP_SPEED
		reference.advance(1.0-duration)
		for fps in [1,24,30,60,144]:
			var trial = s.simulation_copy()
			for frame in fps: trial.advance(1.0/fps)
			assert(trial.wind_ticks==count and not trial.queued_winds)
			for key in ["input_angle","output_angle","speed","reserve","crank","brass"]:
				assert(absf(trial.get(key)-reference.get(key))<0.000001,"%s at %d Hz"%[key,fps])
		s.advance(0.25,0,true)
		assert(s.queued_winds==count and s.stroke==0.37 and s.reserve==0)
		assert(s.turn_crank(s.crank_slack+s.CLICK-s.stroke)==1)
		assert(s.queued_winds==count-1 and s.reserve==s.winding_charge())
	# A tap still moves the handle with the motor stalled. The restart
	# must occur on the click even when one update straddles that instant.
	var stalled = State.new()
	stalled.levels = [3,2,3,1]
	stalled.projects = [3,3,2,3,0]
	stalled.brass = 100000
	assert(stalled.invest(3,2,2))
	stalled.shift(true)
	stalled.advance(120)
	assert(stalled.overloaded() and stalled.speed==0 and stalled.queue_wind())
	var resumed = stalled.simulation_copy()
	stalled.advance(0.1)
	assert(stalled.overloaded() and stalled.reserve==0 and stalled.speed==0)
	stalled.advance(0.9)
	resumed.advance_offline(1)
	assert(stalled.speed>0 and is_equal_approx(resumed.speed,stalled.speed))
	assert(is_equal_approx(resumed.reserve,stalled.reserve))
	assert(is_equal_approx(resumed.output_angle,stalled.output_angle))

# Reusing the ring topology keeps the shaft clear at all detail levels.
func check_bushings():
	for sides in [8,12,24]:
		for flags in [0,Metal.SEATED,Metal.SHAFT]:
			var ring := Metal.new()
			var hub := Metal.new()
			var tint := Color(.7,.4,.1,.79)
			ring.ring(.07,.28,.08,.16,tint,sides,flags)
			hub.bushing(.07,.28,.08,.16,tint,sides,flags)
			assert(hub.vertices==ring.vertices and hub.indices==ring.indices)
			for i in hub.vertices.size():
				var n := hub.normals[i]
				assert(n.is_normalized() and n.dot(ring.normals[i])>.8)
				assert(hub.colors[i].a==ring.colors[i].a)
				if ring.normals[i]!=Vector3.UP: continue
				var radial := hub.vertices[i].slide(Vector3.UP)
				var inner := radial.length()<.1
				assert((radial.dot(n)<0)==inner)
				assert((hub.colors[i].r<tint.r)==inner)

func _initialize():
	check_bushings()
	check_planets()
	check_powered_taps()
	check_shared_caps()
	var train = State.Train.build(false,1)
	var drum: float = train.speeds[State.Train.DRUM]
	assert(drum!=0 and train.speeds[State.Train.TIDE_PIN]==drum)
	assert(train.speeds[State.Train.PADDLES]==-drum/2)
	assert(train.speeds[State.Train.SOLAR_SPINDLE]==-drum/2)
	train.clutch(State.Train.DRUM,false)
	assert(train.speeds[State.Train.SOLAR_SPINDLE]==0)
	train.clutch(State.Train.DRUM,true)
	train.clutch(State.Train.TIDE_CRANK,false)
	assert(train.speeds[State.Train.TIDE_PIN]==0 and train.speeds[State.Train.DRUM]==drum)
	train.clutch(State.Train.TIDE_CRANK,true)
	assert(train.speeds[State.Train.TIDE_PIN]==drum)
	for n in [12,15,16,18,20,24,28,32,36,38,40,44,48,52,60,64,72,144]:
		check_seat(n,Detail.FULL,n*2)
		check_seat(n,Detail.DISTANT,mini(n*2,32))
		if n in [12,36,48]: check_seat(n,Detail.DIAL,14)
		check_rim(n,true)
		check_rim(n,true,Detail.DISTANT)
		if n in [12,36,48]: check_rim(n,true,Detail.DIAL)
		check_error(n)
		check_rim(n,false)
	# For each external mesh a tooth center must meet a gap, even when
	# direction changes and the line of centers is oblique.
	for teeth in State.PAIRS + State.LOCAL + [Vector2i(12,24),Vector2i(16,24),Vector2i(144,18),Vector2i(32,12),Vector2i(12,64),Vector2i(12,60),Vector2i(18,40),Vector2i(40,15),Vector2i(15,38),Vector2i(40,12),Vector2i(12,38),Vector2i(28,14), Vector2i(28,16), Vector2i(16,16),Vector2i(16,20),Vector2i(12,18),Vector2i(12,52),Vector2i(12,72),Vector2i(12,36),Vector2i(12,48)]:
		# The small wheel crosses its pixel threshold first. Test
		# independent detail levels on either side of every mesh.
		for a in [Detail.FULL,Detail.DISTANT]:
			for b in [Detail.FULL,Detail.DISTANT]: check_clearance(teeth,a,b)
		if teeth in [Vector2i(12,36),Vector2i(12,48)]: check_clearance(teeth,Detail.DIAL,Detail.DIAL)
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
func outline(n: int, detail: int) -> PackedVector2Array:
	var m := Metal.new()
	m.rim(n,n,0.15,Color.WHITE,true,detail)
	var points := PackedVector2Array()
	for i in range(0,m.indices.size(),3):
		var a: Vector3 = m.vertices[m.indices[i]]
		var b: Vector3 = m.vertices[m.indices[i+1]]
		var c: Vector3 = m.vertices[m.indices[i+2]]
		assert((b-a).cross(c-a).length_squared()>1e-18)
		if a.y>0 and b.y>0 and c.y<0:
			points.append(Vector2(b.x,b.z))
	assert(points.size()==strips(n,detail)*n)
	return points

func check_clearance(pair: Vector2i, first: int, second: int):
	var a := outline(pair.x,first)
	var b := outline(pair.y,second)
	for i in 48:
		var angle := TAU*i/(48*pair.x)
		var phase := Island.mesh_phase(0.0,angle,pair.x,pair.y)
		var driver := Transform2D(-angle,Vector2.ZERO)*a
		var follower := Transform2D(-phase,Vector2(0,pair.x+pair.y))*b
		var overlap := Geometry2D.intersect_polygons(driver,follower)
		assert(overlap.is_empty(), "Tooth collision %s at sample %d detail %s/%s" % [pair,i,first,second])

# Check the actual polygonal profiles in pixel space at the transition.
# Every simplified flank is a chord between retained full-detail points.
func check_error(n: int):
	var fine := outline(n,Detail.FULL)
	var distant := outline(n,Detail.DISTANT)
	var race := n in [38,52,60,64,72,144]
	var scale_px := Island.RACE_UNIT_PX if race else Island.SMALL_RADIUS/n
	var worst := 0.0
	for i in strips(n,Detail.FULL):
		var p := fine[i]
		var distance := INF
		for j in strips(n,Detail.DISTANT):
			var q := Geometry2D.get_closest_point_to_segment(p,distant[j],distant[j+1])
			distance = minf(distance,p.distance_to(q))
		worst = maxf(worst,distance*scale_px)
	assert(worst<(0.075 if race else 0.16),"Tooth shifts %.3f px on %d teeth" % [worst,n])

func check_planets():
	const Yard = preload("res://planetary.gd")
	const Air = preload("res://aerostat.gd")
	var opening := PackedVector2Array()
	for p in Yard.profile(): opening.append(Vector2(p.x,p.z)*20.)
	var planet := outline(Air.PLANET,Detail.DISTANT)
	for j in 96:
		# In the frame of the carrier, ring and planet roll in the same
		# direction. The sun turns opposite the ring.
		var beta := TAU*j/(96*Air.RING)
		var angle := Island.mesh_phase(0.,-beta*Air.RING/Air.SUN,Air.SUN,Air.PLANET)
		var bore := Transform2D(-beta,Vector2.ZERO)*opening
		var pinion := Transform2D(-angle,Vector2(0,Air.SUN+Air.PLANET))*planet
		var contact := Geometry2D.clip_polygons(pinion,bore)
		assert(contact.is_empty(),"Planet cuts through the annulus at %d"%j)
	check_clearance(Vector2i(Air.SUN,Air.PLANET),Detail.DISTANT,Detail.DISTANT)
