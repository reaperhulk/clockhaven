extends "res://tests/bench.gd"

const Outer = preload("res://outer.gd")
var recording := "--record" in OS.get_cmdline_user_args()
var frame_number := 0

func record_frame():
	if not recording: return
	game.hud.queue_redraw()
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_jpg(output.path_join("%03d.jpg"%frame_number),0.98)==OK)
	frame_number += 1

# Aim integer mouse positions at the center of the gold stop from
# eight off-center pickups and one centered pickup. Exercise the same
# input budget as a real stroke without advancing the city 172k times.
func pixel_strokes(mark: Vector2, span: float):
	var grip = game.orbit_grip
	for hz in [30,60,120]:
		var frames := ceili(span*hz)
		for j in 9:
			var offset := Vector2.ZERO if j==8 else Vector2.from_angle(j*PI/4)*9
			var press := (mark+offset).round()
			grip.press(press,span)
			assert(grip.pull(press)==0)
			var budget := 0.0
			var left := span
			var spent := false
			for f in range(1,frames+1):
				var t := float(f)/frames
				var p: Vector2 = grip.point(span*(1-t))+(press-mark)*(1-t)
				budget = grip.refill(budget,spent,1.0/hz)
				var step: float = grip.pull(p.round())
				spent = step>0
				left -= minf(step,budget)
				budget = maxf(0,budget-step)
			assert(absf(left)<0.00001,"missed stop at %d Hz, pickup %d, remaining %f"%[hz,j,left])

func run():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	s.levels = [3,2,3,1]
	s.projects = [3,3,4,4,2]
	s.brass = 61100
	game.island.populate(s)
	game.fly_to(5)
	settle()
	var d = game.island.districts
	var line = d.lines[5]
	drag(line.origin,line.ports[0])
	assert(s.jobs.has(8))
	var ring: Node3D = d.celestial_axis.get_child(0)
	while s.progress(8)<State.RING_START: game._process(0.02)
	var coat = d.finishes[d.lifts[5][2][0]]
	assert(coat.originals.size()>3)
	for mesh in coat.originals: assert(mesh.material_overlay==null and mesh.material_override==coat.paints[coat.originals[mesh]])
	var yaw: float = game.yaw
	var pitch: float = game.pitch
	for j in 3:
		game.pitch = 0.4+j*0.4
		for i in 16:
			game.yaw = i*TAU/16
			game.update_camera()
			var mark: Vector2 = game.dial_mark()
			var grip := Vector3.BACK.rotated(Vector3.UP,game.orbit_grip.key*TAU/Outer.OUTER_STUDS)*Outer.RING_RADIUS
			assert(mark.distance_to(game.screen_point(ring.to_global(grip)))<0.01)
			var left: float = s.dial_remaining(5)*State.RING_RATIO
			pixel_strokes(mark,left)
			game.orbit_grip.press(mark,left)
			for step in range(1,21):
				assert(absf(game.orbit_grip.pull(game.dial_mark(left*step/20))-left/20)<0.001)
	game.pitch = pitch
	game.yaw = yaw
	game.update_camera()
	assert(s.uncouple(5))
	print("1296 pixel strokes reached the stop at 30, 60 and 120 Hz")
	var p: Vector2 = game.dial_mark()
	# A flick to the end cannot bank work for a stationary mouse.
	var goal: Vector2 = game.dial_mark(s.dial_remaining(5)*State.RING_RATIO)
	var before: float = s.shafts[4]
	button(p,true)
	game._process(1.0/24)
	move(goal)
	var slipped: float = s.shafts[4]
	assert(slipped>before and slipped-before<=0.14/State.RING_RATIO+1e-6)
	assert(game.turning_dial and game.orbit_grip.least==0)
	game._process(1.0/24)
	await photo("ring-slip")
	move(goal)
	button(goal,false)
	assert(s.shafts[4]==slipped and not s.couplings[4])
	p = game.dial_mark()
	button(p,true)
	game._process(1.0/24)
	var previous: float = s.shafts[4]
	move(game.dial_mark(0.03))
	button(p,false)
	assert(not game.turning_dial and not s.couplings[4])
	assert(absf(s.shafts[4]-previous-0.09)<0.001)
	game._process(0)
	p = game.dial_mark()
	var span: float = s.dial_remaining(5)*State.RING_RATIO
	var stop: Vector2 = game.dial_mark(span)
	var gear := 2
	var shaft: float = s.shafts[4]
	var stud := Vector3.BACK.rotated(Vector3.UP,game.orbit_grip.key*TAU/Outer.OUTER_STUDS)*Outer.RING_RADIUS
	var cursor = preload("res://tests/pointer.gd").new()
	game.hud.add_child(cursor)
	cursor.show_at(p,false)
	await photo("ring-ready")
	for i in 18:
		game._process(1.0/24)
		cursor.show_at(p+Vector2(-80,60)*(1-smoothstep(0,16,i)),false)
		await record_frame()
	print("span ",span," start ",p," stop ",stop," ratio ",gear)
	assert(s.fit(5,gear) and game.on_dial(p))
	button(p,true)
	assert(game.turning_dial and s.couplings[4]==0)
	move(p+Vector2(200,200))
	move(game.dial_mark(-0.1))
	move(p)
	assert(is_equal_approx(shaft,s.shafts[4]))
	var frames := ceili(span*36)
	var error := 0.0
	for i in frames:
		game._process(1.0/24)
		assert(game.turning_dial)
		assert(stop.distance_to(game.dial_mark(s.dial_remaining(5)*State.RING_RATIO))<0.01)
		p = game.dial_mark(span/frames)
		move(p)
		game._process(0)
		assert(is_equal_approx(coat.travel,s.progress(8)))
		error = maxf(error,p.distance_to(game.screen_point(ring.to_global(stud))))
		cursor.show_at(p,game.turning_dial)
		await record_frame()
		if i in [0,frames/2,frames-2,frames-1]: await photo("ring-drag%d"%i)
	print("Worst projection error ",error," final ",s.progress(8))
	assert(error<0.01 and not game.turning_dial and s.couplings[4]==gear)
	assert(is_equal_approx(s.progress(8),State.RING_STOP))
	assert(absf(s.shafts[4]-shaft-span/State.RING_RATIO)<0.001)
	button(p,false)
	for i in 30:
		game._process(1.0/24)
		cursor.show_at(p+Vector2(75,50)*smoothstep(0,24,i),false)
		await record_frame()
	print("PASS: Celestial ring grip tracks the expanding stud and restores drive")
	quit()
