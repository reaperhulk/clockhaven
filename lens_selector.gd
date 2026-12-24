extends RefCounted
## Follow the front of the unloaded rim to set a downshift. No motion
## from the selector enters the pawl's hand-work accumulator.
const N = preload("res://north.gd")
const START := .46
const ARC := PI-2.*START
var shifted := false
var tracing := false
var progress := 0.
var key := []
var until := 0
var fit := INF
var keep := INF

func reset():
	shifted = false
	tracing = false
	progress = 0.

func visible(s) -> bool:
	if not s.lens_approach(): return false
	var stamp := [s.get_instance_id(),s.north_site,s.drive,s.couplings[4],s.lens_cam,s.queued_winds,s.reserve>0,s.stall_torque()]
	if key!=stamp or Time.get_ticks_msec()>=until:
		key = stamp
		until = Time.get_ticks_msec()+250
		var trial = s.simulation_copy()
		trial.set_lens_cam()
		fit = trial.north_elapsed()
		keep = fit if s.lens_cam else s.north_seconds(s.couplings[4])
	return s.lens_cam or fit+1.<keep

func angle(game,v: Vector2) -> float:
	var a := v.angle()
	return (a if game.north.assist.sense(game)>0 else PI-a)-START

func begin(game,v: Vector2):
	var s = game.state
	if s.lens_cam or not visible(s): return
	var offset := angle(game,v)
	tracing = absf(offset)<.23
	if tracing: progress = maxf(0.,offset)

func trace(game,v: Vector2):
	if not tracing: return
	var a := angle(game,v)
	# Reject chords that cut inside the handwheel. A reversal backs
	# out the same amount instead of accumulating repeated strokes.
	if absf(a-progress)>.88 or a<-.24:
		reset()
		return
	progress = maxf(a,0.)
	if progress<ARC-.10: return
	reset()
	var s = game.state
	if not visible(s) or s.lens_cam: return
	if s.drive: game.shifts += 1
	s.set_lens_cam(game.island.pending_input())
	shifted = true
	game.play_sound(game.LATCH)
	game.save()

func guide(h,path: PackedVector2Array,p: Vector2,r: float):
	var game = h.game
	var armed: bool = game.state.lens_cam
	var color: Color = h.GOLD if armed else h.MINT
	var t := 1. if armed else clampf(progress/ARC,0.,1.)
	h.draw_polyline(path,h.INK,10,true)
	h.draw_polyline(path,h.FAINT,4,true)
	var j := mini(23,int(t*24))
	var tip := path[j].lerp(path[j+1],t*24.-j)
	if t>0:
		var lit := path.slice(0,j+1)
		lit.append(tip)
		h.draw_polyline(lit,color,5,true)
	h.draw_circle(path[-1],13,h.INK,true,-1,true)
	h.cog(path[-1],10,color,0.,10)
	for k in [6,12,18]:
		if t*24>=k: continue
		var wing := path[k].direction_to(path[k+1])
		for side in [-1,1]:
			h.draw_line(path[k],path[k]-wing*8+wing.orthogonal()*side*6,color,3,true)
	h.draw_circle(tip,9,h.INK,true,-1,true)
	h.draw_circle(tip,6,color,true,-1,true)
	var text := "Shift set" if armed else ("Follow the arc" if tracing else ("Release and retry" if game.north.assist.held else "Start at the dot"))
	h.panel(p.x+r+28,p.y-18,184,37,h.INK,color,12)
	h.label(p.x+r+28,p.y+7,text,17,color,false,184)

func footer(h):
	var s = h.game.state
	var i: int = s.north_site
	var capacity := N.forecast(s,s.couplings[4]).x
	var after: float = s.stall_torque()/s.ratio(false)/s.gearing(1)
	var need := N.pickup_load(s,i)
	var action := "Reduction at 50%"
	if s.drive: action = "Torque now" + (" + Reduction at 50%" if s.couplings[4]==2 else "")
	var headline := "%s   •   Lens at 50%%   •   %.2f N·m needed"%[N.NAMES[i],need]
	var info := "%.2f → %.2f N·m"%[capacity,after]
	if s.lens_cam:
		action = "Reduction set for 50%   •   Turn the rim when the arrow appears"
		info += "   •   Lit in "+h.duration_text(fit)
	else:
		action = "Trace the rim   •   "+action
		info += "   •   "+("Stall" if is_inf(keep) else h.duration_text(keep))+" → "+h.duration_text(fit)
	h.label(321,720,headline,18,h.WHITE,true,710)
	h.label(321,741,info,16,h.GOLD,false,710)
	h.label(321,761,action,16,h.MINT,false,710)
