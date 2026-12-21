extends RefCounted
## A six-position index advances with each completed span. The striking
## gear can be reversed, or geared up on the north-south runs.
const TITLES := ["Prelude","Mirror","Counterpoint"]
const RULES := ["+1 per span","−1 per span","+1 across, +2 vertically"]
const SIZE := 78
const Score = preload("res://bell_score.gd")

static func ready(s) -> bool:
	return s.Post.count(s)==s.Post.SIZE

static func playing(s) -> bool:
	return ready(s) and s.Post.active(s) and s.fleet.post.has("music")

static func count(s) -> int:
	return s.fleet.post.get("bells",{}).size() if ready(s) else 0

static func movement(s) -> int:
	if playing(s): return s.fleet.post.music
	if Score.editing(s): return s.fleet.post.encore
	return mini(2,count(s)/26)

static func done(s,n: int) -> bool:
	if Score.editing(s):
		var w: Dictionary = s.fleet.post
		if playing(s) and n in w.performance and n not in w.stops: return true
		return Score.find(Score.sheet(s,w.encore),n)>=0
	return ready(s) and s.fleet.post.get("bells",{}).has(28*movement(s)+n)

static func target(m: int,n: int) -> int:
	# Six notes of the starter box, arranged in staggered rows.
	var row := n/7
	var col := n%7
	return [(col+row*2)%6,posmod(row-col-col/3,6),(row*2+col+n%3)%6][m]

static func step(m: int,a: int,b: int) -> int:
	if m==1: return -1
	return 2 if m==2 and absi(b-a)==7 else 1

static func advance(m: int,path: Array) -> int:
	var beats := 0
	for i in path.size()-1: beats += step(m,path[i],path[i+1])
	return beats

# Starting beat required to strike the final requested bell. Ignore the
# return journey, including any later crossing of the same address.
static func setting(s,stops: Array) -> int:
	var path: Array = s.Post.route(s.Wire.tree(s),stops)
	if not path: return -1
	var m := movement(s)
	return posmod(target(m,stops.back())-advance(m,path.slice(0,path.rfind(stops.back())+1)),6)

static func can_compose(s) -> bool:
	if not playing(s) or Score.editing(s): return false
	# Reaching the last note changes the movement only on returning home.
	return count(s)+s.fleet.post.stops.size() < (movement(s)+1)*26

static func queued(s) -> Array:
	return s.fleet.post.get("next_phrase",[]) if playing(s) else []

static func reserve(s,stops: Array,beat: int) -> bool:
	if not can_compose(s) or queued(s) or problem(s,stops,beat,true): return false
	s.fleet.post.next_phrase = [stops.duplicate(),beat]
	return true

static func problem(s,stops: Array,beat: int,planning := false) -> String:
	if not ready(s) or not stops: return "Choose a bell"
	if playing(s) and not (planning and can_compose(s)): return "Wait for the car to return"
	if stops.size()>4: return "The rack holds four bells"
	var prefix := []
	for n in stops:
		if planning and s.Post.pending(s,n): return "That bell is on the car"
		if not s.Wire.tree(s).has(n) or n in prefix or done(s,n): return "Choose an unplayed bell"
		prefix.append(n)
		var required := setting(s,prefix)
		if required<0: return "Use one winch per phrase"
		if beat!=required: return "Start on %d for that bell"%[required+1] if prefix.size()==1 else "Choose a ringed bell or send this phrase"
	return ""

static func send(s,stops: Array,beat: int,fast: bool) -> bool:
	if problem(s,stops,beat) or s.Post.busy(s): return false
	var w: Dictionary = s.fleet.post
	w.music = movement(s)
	w.beat = beat
	w.performance = stops.duplicate()
	if not w.has("bells"):
		w.bells = {}
		w.harmony = 0
		w.phrases = 0
	s.Post.launch(s,stops,fast,stops.size())
	return true

static func finish_span(s,n: int):
	var w: Dictionary = s.fleet.post
	w.beat = posmod(w.beat+step(w.music,w.path[w.leg],w.path[w.leg+1]),6)
	if n<0: return
	assert(w.beat==target(w.music,n))
	w.stops.pop_front()
	w.cargo -= 1
	w.last_note = w.beat
	if Score.editing(s):
		w.replayed = w.get("replayed",0)+1
		return
	w.bells[28*w.music+n] = w.beat
	w.harmony += int(w.cargo>0)

static func strikes(s) -> int:
	return count(s)+s.fleet.post.get("replayed",0) if ready(s) else 0

static func reward(s) -> int:
	return 18*count(s)+8*s.fleet.post.harmony if count(s) else 0
