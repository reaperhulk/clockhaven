extends "res://tests/industrial_route.gd"
## Point XDG_DATA_HOME to the industrial route's six-silk checkpoint.
## Reuse the normal pointer, drive and inspection code at 24 fps.
const Silk = preload("res://silk.gd")
var folder := OS.get_environment("SILK_FILM")
var hand
var cursor_position := Vector2(203,561)
var frame_no := 0
var inspector := preload("res://tests/silk.gd").new()

func record(p: Vector2,down: bool):
	cursor_position = p
	move_to(p)
	game.hud.mouse = p
	hand.show_at(p,down)
	wait_for_drive(1./24)
	inspector.check(self)
	game.hud.queue_redraw()
	if folder:
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_jpg(folder.path_join("%04d.jpg"%frame_no),.97)==OK)
	frame_no += 1

func slide(to: Vector2,n: int,down := false):
	var a := cursor_position
	for i in n:
		await record(a.lerp(to,smoothstep(0,n,i+1)),down)

func drag(a: Vector2,b: Vector2):
	await slide(a,13)
	click(a,true,false)
	await slide(b,16,true)
	click(b,false,false)
	await slide(b,5)

func run():
	if folder: DirAccess.make_dir_recursive_absolute(folder)
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	map = game.north
	chart = map.chart
	var s = game.state
	s.restore(0.)
	assert(s.silk.size()==6)
	s.advance_offline(400.)
	s.muted = true
	game.island.populate(s)
	map.enter(game)
	settle()
	var m = map.mill
	visit(m.mark(game).get_center())
	hand = preload("res://tests/pointer.gd").new()
	game.hud.add_child(hand)
	for i in 3:
		await drag(m.tray([3,1,3][i]).get_center(),m.center(game,i))
	await drag(m.clutch(game),m.center(game,0))
	assert(s.silk.size()==7)
	await slide(Vector2(436,345),16)
	for k in 100:
		if Silk.can_lace(s): break
		await record(cursor_position,false)
	assert(Silk.can_lace(s))
	m.pattern = 6
	for i in 3:
		var from := cursor_position
		for k in 18:
			await record(from.lerp(m.eye(game,i),smoothstep(0,18,k+1)),i>0)
		if i==0: click(cursor_position,true,false)
	click(cursor_position,false,false)
	assert(s.silk[6].laced)
	await slide(Vector2(1020,400),20)
	await slide(cursor_position,48)
	print("PASS: silk film | ",frame_no," frames")
	quit()
