extends Control

const HISTORY := 240
const REFRESH_US := 200000
const CREAM := Color("fff2da")
const MUTED := Color("a1c3c8")
const MINT := Color("80ead1")
const GOLD := Color("ffcf78")
const GRAPH := Rect2(510, 13, 216, 60)

var intervals: Array[float] = []
var last_us := 0
var refresh_us := 0
var latest_ms := 0.0
var fps := 0.0
var median_ms := 0.0
var p95_ms := 0.0
var worst_ms := 0.0
var spikes := 0
var draws := 0
var primitives := 0

func _ready():
	get_window().size_changed.connect(reset_history)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	position = Vector2(25, 617)
	size = Vector2(800, 86)
	hide()

func toggle():
	if visible:
		RenderingServer.frame_post_draw.disconnect(sample)
		hide()
	else:
		reset_history()
		RenderingServer.frame_post_draw.connect(sample)
		show()

func reset_history():
	intervals.clear()
	last_us = 0
	refresh_us = 0
	queue_redraw()

func sample():
	# Frame intervals include presentation waits and stalls, even if Godot
	# clamps the gameplay delta. Ignore the partial frame on activation.
	var now := Time.get_ticks_usec()
	if last_us and now > last_us:
		record((now-last_us)/1000.0)
		if now >= refresh_us:
			summarize()
			refresh_us = now + REFRESH_US
			queue_redraw()
	last_us = now

func record(ms: float):
	if intervals.size() == HISTORY:
		intervals.remove_at(0)
	intervals.append(ms)

func summarize():
	var sorted := intervals.duplicate()
	sorted.sort()
	var n := sorted.size()
	var total := 0.0
	for ms in sorted:
		total += ms
	latest_ms = intervals.back()
	fps = 1000.0*n/total
	median_ms = (sorted[(n-1)/2]+sorted[n/2])*0.5
	p95_ms = sorted[ceili(n*0.95)-1]
	worst_ms = sorted.back()
	spikes = 0
	for value in sorted:
		if value>=2*median_ms: spikes += 1
	draws = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	primitives = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))

func label(x: float, y: float, value: String, color: Color, px := 14):
	draw_string(ThemeDB.fallback_font,Vector2(x,y),value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func duration(ms: float) -> String:
	if ms>=1000.0: return "%.0f" % ms
	return ("%.1f" if ms>=100 else "%.2f") % ms

func _draw():
	var style := StyleBoxFlat.new()
	style.bg_color = Color("071925f7")
	style.border_color = Color("426073")
	style.set_border_width_all(1)
	style.set_corner_radius_all(12)
	draw_style_box(style,Rect2(Vector2.ZERO,size))
	if intervals.is_empty():
		label(18,49,"Measuring frame times…",MUTED)
		return
	var sync := ["off","on","adaptive","mailbox"][DisplayServer.window_get_vsync_mode()] as String
	label(16,24,"FPS",MUTED)
	label(16,49,"%.1f" % fps,MINT,19)
	label(94,24,"Median ms",MUTED)
	label(94,49,duration(median_ms),CREAM,17)
	label(185,24,"p95 ms",MUTED)
	label(185,49,duration(p95_ms),CREAM,17)
	label(263,24,"Max ms",MUTED)
	label(263,49,duration(worst_ms),GOLD if spikes else CREAM,17)
	label(344,24,"Draws",MUTED)
	label(344,49,str(draws),CREAM,17)
	label(408,24,"Primitives",MUTED)
	label(408,49,str(primitives),CREAM,17)
	var window := get_window()
	var aa: String = ["off","2×","4×","8×"][window.msaa_3d]
	label(16,72,"%d×%d   •   MSAA %s   •   VSync %s   •   Last %.2f ms   •   %d frames" % [
		window.size.x,window.size.y,aa,sync,latest_ms,intervals.size()],MUTED,13)
	draw_rect(GRAPH,Color("112d3c"))
	var limit := maxf(20.0,worst_ms*1.1)
	for hz in [60,120]:
		var y: float = GRAPH.end.y-GRAPH.size.y*1000.0/hz/limit
		draw_dashed_line(Vector2(GRAPH.position.x,y),Vector2(GRAPH.end.x,y),Color("74979c"),1,4)
		if limit < 30.0:
			label(733,y+4,"%.2f" % (1000.0/hz),MUTED,12)
	if limit >= 30.0:
		label(733,25,"%.0f" % limit,MUTED,12)
	label(733,73,"ms",MUTED,12)
	var points := PackedVector2Array()
	for i in intervals.size():
		var x := GRAPH.end.x-GRAPH.size.x*(intervals.size()-1-i)/maxi(30,intervals.size()-1)
		points.append(Vector2(x,GRAPH.end.y-GRAPH.size.y*intervals[i]/limit))
	if points.size() > 1:
		draw_polyline(points,GOLD,1.6,true)
	if spikes:
		for i in intervals.size():
			if intervals[i]>=median_ms*2:
				draw_circle(points[i],2.7,Color("ff9077"),true,-1,true)
