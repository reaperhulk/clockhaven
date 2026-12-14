extends Node2D
## Recording overlay only. Reproduce pointer travel between real button
## events, including the approach and release, without obscuring teeth.
var held := false

func show_at(p: Vector2, down: bool):
	show()
	position = p
	held = down
	queue_redraw()

func _draw():
	var ink := Color("0a1421")
	var accent := Color("ffbe52") if held else Color.WHITE
	draw_circle(Vector2.ZERO,5,ink)
	draw_circle(Vector2.ZERO,3,accent)
	draw_arc(Vector2.ZERO,11,0,TAU,32,ink,4,true)
	draw_arc(Vector2.ZERO,11,0,TAU,32,accent,2,true)
