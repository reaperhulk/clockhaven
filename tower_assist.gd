extends RefCounted
## Push a copper idler or the lens handwheel. Backward travel
## disengages the hand and must be retraced before the next push.
const N = preload("res://north.gd")
var held := false
var previous := Vector2.ZERO
var slack := 0.0
var sweep := 0.0
var shaft := 0.0

func available(game) -> bool:
	return in_view(game) and N.can_push(game.state) and not game.controls_open

func in_view(game) -> bool:
	var map = game.north
	return map.browsing and map.detail and map.selected==game.state.north_site and map.selected>=0 and not (game.flight and game.flight.is_running())

func lens(game) -> bool:
	return game.state.north[game.north.selected]==2

# Meridian covers the inboard idler. Its brass mate has the same
# radius but reverses both the grip and the transmitted torque.
func brass(game) -> bool:
	return game.north.selected==0 and game.state.north[0]==0

func center(game) -> Vector2:
	if lens(game):
		var rim: Node3D = game.north.sites[game.north.selected].rim
		return game.screen_point(rim.global_position+Vector3.UP*.086)
	var i: int = game.north.selected
	var wheel: Node3D = game.north.sites[i].chain[1 if brass(game) else (0 if game.state.north[i]==0 else 2)]
	return game.screen_point(wheel.to_global(Vector3.UP*0.075))

func radius(game) -> float:
	return (game.north.RIM_RADIUS if lens(game) else .8)*800/game.zoom

func local(game,p: Vector2) -> Vector2:
	return (p-center(game))/Vector2(1,game.view_sine)/radius(game)

func release():
	held = false
	sweep = 0
	slack = 0

func can_grip(game,p: Vector2) -> bool:
	var v := local(game,p)
	# The front arc is the part of the wheel clear of the lens.
	if lens(game): return v.y>=0 and absf(v.length()-1)<=.18
	var r := v.length()
	return r>=.35 and r<=1.12

func press(game,p: Vector2) -> bool:
	release()
	if not available(game) or not can_grip(game,p): return false
	shaft = game.state.shafts[4]
	previous = local(game,p)
	held = true
	return held

# The two copper idlers and hub all turn in the same direction.
# A positive world Y rotation projects counterclockwise on screen.
func sense(game) -> float:
	return N.direction_at(game.north.selected) if brass(game) else -N.direction_at(game.north.selected)

func direction(game) -> String:
	return "clockwise" if sense(game)>0 else "counterclockwise"

func instruction(game) -> String:
	if brass(game): return "Turn brass "+direction(game)
	return ("Turn the rim " if lens(game) else "Turn copper ")+direction(game)

func move(game,p: Vector2):
	var v := local(game,p)
	var a := previous
	previous = v
	var angle := a.angle_to(v)*sense(game)
	if maxf(a.length(),v.length())>1.45 or absf(angle)>PI/2 or Geometry2D.get_closest_point_to_segment(Vector2.ZERO,a,v).length()<0.28:
		return
	sweep += maxf(0,angle-slack)
	slack = maxf(0,slack-angle)

func consume(game) -> float:
	if not held: return 0
	if not available(game):
		release()
		return 0
	shaft = game.state.shafts[4]
	var turn := sweep
	sweep = 0
	return turn

# Average actual hand work over hub travel, including any part of the
# tick after the pawl ran out of arc. No torque credit for a reversal.
func torque(s) -> float:
	var travel: float = s.shafts[4]-shaft
	return s.hand_work/travel if held and travel>1e-8 else 0.

func guide(h):
	var game = h.game
	var p := center(game)
	var r := radius(game)
	if held:
		var push := torque(game.state)
		var tint: Color = h.GOLD if push>0 else h.FAINT
		var x := p.x+r+28 if lens(game) else p.x-92
		var y := p.y-18 if lens(game) else p.y-r-56
		h.panel(x,y,184,37,h.INK,tint,12)
		h.label(x,y+25,"Hand   +%.1f N·m"%push,18,tint,false,184)
		if lens(game):
			var grip := p+previous.normalized()*Vector2(1,game.view_sine)*r
			h.draw_circle(grip,9,h.INK,false,5,true)
			h.draw_circle(grip,9,tint,false,3,true)
			return
		h.draw_circle(p,r*0.19,h.INK,false,5,true)
		h.draw_circle(p,r*0.19,tint,false,2,true)
		return
	var path := PackedVector2Array()
	var forward := sense(game)>0
	var front := lens(game)
	var reach := r if front else r*.78
	for j in 25:
		var t := (j if forward else 24-j)/24.0
		var angle := lerpf(.46,PI-.46,t) if front else lerpf(-2.65,-.5,t)
		path.append(p+Vector2.from_angle(angle)*reach*Vector2(1,game.view_sine))
	var tint: Color = h.MINT
	h.draw_polyline(path,h.INK,8,true)
	h.draw_polyline(path,tint,4,true)
	h.draw_circle(path[0],7,h.INK,true,-1,true)
	h.draw_circle(path[0],5,tint,true,-1,true)
	var end := path[-1]
	var dir := path[-3].direction_to(end)
	var wing := dir.orthogonal()*8
	h.draw_colored_polygon(PackedVector2Array([end+dir*5,end-dir*7-wing,end-dir*7+wing]),tint)
