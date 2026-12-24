extends RefCounted
## Compare interventions on a paid lift, including any second cam.
## A running motor may still stop before it reaches that cam.
const BOTH := Rect2(399,652,236,58)
const CAM := Rect2(643,652,238,58)
var brass := 0.
var trade := 0
var stamp := []
var until := 0
var paths := {}
var current
var site := 0

func active(s) -> int:
	var connected := 0
	for id in s.jobs:
		if id<4: continue
		if connected or not s.couplings[id-4]: return 0
		connected = id-3
	return connected

func warning(s,tool) -> int:
	var target := active(s)
	if not target or s.overloaded(): return -1
	if not s.can_set_cam(target) and not s.reserve and not s.queued_winds: return -1
	refresh(s,tool,true)
	return current.stop_percent if is_inf(current.finish) else -1

func refresh(s,tool,preview := false):
	site = active(s)
	if not site: return
	var id := site+3
	var key := [s.get_instance_id(),site,s.projects[site-1],s.couplings[site-1],s.drive,
		s.phase_index(id),s.cam_slot(site),s.spring_burst,s.queued_winds,s.wind_slots(),
		s.motor_torque(),s.gravity(),s.jobs.keys(),s.bridge_gears.duplicate(),s.brass>=s.cost(0),
		s.overloaded(),s.order,s.twin_press,s.bearing_site]
	var fresh := key==stamp and Time.get_ticks_msec()<until
	if fresh and (preview or paths): return
	until = Time.get_ticks_msec()+250
	stamp = key
	if not fresh:
		paths.clear()
		current = s.lift_path(s.simulation_copy(),id)
	if preview: return
	for i in [0,1,2,3,4,8,9]:
		var a: Array = tool.action_for_lift(s,site,i)
		if not a: continue
		var trial = s.simulation_copy()
		match a[0]:
			"hand": trial.shift(false)
			"reduce": trial.fit(site,1)
			"rig": rig(trial,a)
			"downshift": downshift(trial,site)
			"wind":
				if a[1]: trial.spring_pull(true)
				else:
					for click in trial.wind_slots(): trial.queue_wind()
			"mill":
				if not trial.buy(0): continue
			"gear":
				trade = (20 if s.precision_gear(a[1]) else 15) if a[2] else 0
				if not trial.fit_bridge_gear(a[1],3): continue
		paths[i] = trial.lift_path(trial,id)

		if i==9: brass = trial.finished_stamps.get(id,0.)-s.jobs[id].get("stamped",0.)

# Close the main clutch first, then the local pair. Replacing a cam
# never moves the shaft. The light load triggers the actual switch.
func downshift(s,target: int,pending := 0.):
	s.shift(false,pending)
	s.toggle_cam(target)

func rig(s,a: Array,pending := 0.):
	s.shift(false,pending)
	s.fit(a[1],1)
	if (s.cam_slot(a[1])==2)!=a[2]: s.toggle_cam(a[1])

func outcome(h,path) -> String:
	if is_finite(path.finish): return h.duration_text(path.finish)
	return "Stall at %d%%"%path.stop_percent if path.stop_percent>0 else "Stall"

func detail(h,i: int,original: String) -> String:
	if not paths.has(i): return original
	var result := outcome(h,paths[i])
	match i:
		0: return "Half the free rpm, twice the torque   •   "+result
		1: return "Slower gearing, more drum torque   •   "+result
		2: return "One winding   •   "+result if is_finite(paths[i].finish) else "One winding cannot finish   •   "+result
		3: return "With construction load   •   "+result
		4: return ("Give up +%d%% brass"%trade if trade else "Fit a spare for free")+"   •   "+result
	return original

func draw(h):
	var s = h.game.state
	var slot: int = s.couplings[site-1]
	var remaining: float = maxf(0.,s.shaft_capacity(s.drive)-s.other_shaft_load(site))
	var drum: float = s.drum_capacity(site,slot)
	var ratio: float = s.gearing(slot)
	var factor := "× %.1f"%(1./ratio) if ratio<1 else "÷ %.1f"%ratio
	var label := "%.2f N·m available   %s   =   %.2f N·m at drum"%[remaining,factor,drum]
	h.label(396,642,label,16,h.WHITE,false,488)
	if not paths.has(8) and not paths.has(9):
		var text := "Reduction trades drum speed for torque" if slot==1 else "Overdrive trades drum torque for speed"
		h.label(398,681,text,17,h.GOLD,false,484)
	for i in [8,9]:
		if not paths.has(i): continue
		var box := BOTH if i==8 else CAM
		var ink: Color = h.GOLD if box.has_point(h.mouse) else h.MINT
		var title := "Torque + Reduction"
		var result := outcome(h,paths[i])
		if i==9:
			var job: Dictionary = s.jobs[site+3]
			var point := roundi(100.*(1.-job.handoff/job.angle))
			if s.roller_stage(site):
				title = "Overdrive at %d%%"%point
				result += "   •   +%s brass"%h.amount(roundf(brass))
			else: title = "Reduction at %d%%"%point
		elif s.cam_slot(site)==2: title = "Hold Reduction"
		elif not s.drive: title = "Fit Reduction"
		elif slot==1: title = "Shift to Torque"
		h.panel(box.position.x,652,box.size.x,58,h.PANEL,ink,11)
		h.label(box.position.x,676,title,16,ink,true,box.size.x)
		h.label(box.position.x,698,result,16,h.WHITE,false,box.size.x)
	if paths.has(9) and not paths.has(8):
		h.label(399,676,"Holding Reduction" if slot==1 else "Holding Overdrive",16,h.GOLD,true,236)
		h.label(399,698,outcome(h,current),16,h.WHITE,false,236)
	if paths.has(8) and not paths.has(9):
		var timed: int = s.cam_slot(site)
		var caption: String = ["No brass cost","Timed Reduction","Timed Overdrive"][timed]
		h.label(643,676,caption,16,h.GOLD,true,238)
		h.label(643,698,outcome(h,current) if timed else "Both gears shift now",16,h.WHITE,false,238)
