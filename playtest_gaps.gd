extends RefCounted
## Temporary session only. Keep an aggregate per activity, never an input log.
var activity := ""
var since := 0
var longest := {}
var first := ""
var first_at := 0
var copied_until := 0

func task(s, id: int) -> String:
	if id>=4: return s.job_name(id)
	return "%s %d" % [s.NAMES[id],s.levels[id]+1]

func context(s) -> String:
	var parts := PackedStringArray()
	if s.north_site>=0:
		var site: int = s.north_site
		var stage: String = s.North.NAMES[site]+" "+s.North.STAGES[s.north[site]]
		if s.north_left<=0: return "Saving for "+stage
		if not s.couplings[4]: return "Disconnected "+stage
		if s.North.stalled(s):
			var main := "Speed" if s.drive else "Torque"
			var local := "Reduction" if s.couplings[4]==1 else "Overdrive"
			return "Stalled %s (%s + %s)" % [stage,main,local]
		return "Building "+stage
	var order: int = s.planned_job()
	if order>=0: parts.append("Saving for "+task(s,order))
	if not s.jobs.is_empty():
		var stalled: bool = s.overloaded() and s.speed<0.001
		for id in s.jobs:
			var status := "Stalled " if stalled else "Building "
			if id>=4 and not s.couplings[id-4]: status = "Disconnected "
			parts.append(status+task(s,id))
	if parts.is_empty(): return "Next goal — "+s.next_goal()
	return " + ".join(parts)

func sample(now: int, current: String):
	if current!=activity:
		interrupt(now)
		activity = current
	else:
		record(now)

func record(now: int):
	if activity.is_empty(): return
	var duration := now-since
	if duration<10000: return
	if first.is_empty():
		first = activity
		first_at = since
	if duration>longest.get(activity,0): longest[activity] = duration

func interrupt(now: int):
	record(now)
	activity = ""
	since = now

func summary() -> String:
	if first.is_empty(): return "No input gaps of 10 s or longer"
	return "First gap at %02d:%02d — %s" % [first_at/60000,(first_at/1000)%60,first]

func report(game) -> String:
	var rows := PackedStringArray(["Clockhaven %s   Playtest %s" % [ProjectSettings.get_setting("application/config/version"),game.elapsed()],
		"%d winding assists, %d main shifts" % [game.assists,game.shifts]])
	if game.chapters.active>=0:
		rows.append("%s   %s → %s"%[game.survey.PLACE[game.chapters.site()],game.chapters.initial,game.chapters.progress(game)])
	for title in game.splits: rows.append(game.splits[title]+"  "+title)
	rows.append(summary())
	if longest:
		rows.append("Longest input gaps by activity (10 s or more)")
		var ordered := longest.keys()
		ordered.sort_custom(func(a,b): return longest[a]>longest[b])
		for title in ordered: rows.append("%.1f s  %s" % [longest[title]/1000.0,title])
	return "\n".join(rows)
