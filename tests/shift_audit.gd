extends SceneTree

const State = preload("res://kingdom.gd")
const N = State.North
var cases := 0
var saved := 0
var slow := 0
var csv: FileAccess

func audit(s,i: int):
	for fast in [false,true]:
		for slot in [1,2]:
			var trial = s.simulation_copy()
			trial.shift(fast)
			trial.couplings[4] = slot
			trial.speed = trial.steady_speed(fast)
			var times := []
			for drive in [false,true]:
				for drum in [1,2]:
					var option = trial.simulation_copy()
					option.shift(drive)
					times.append(option.north_seconds(drum))
			var current: float = times[int(fast)*2+slot-1]
			var best: float = times.min()
			if csv:
				csv.store_csv_line([N.NAMES[i],s.north[i],N.fraction(s,i),s.governor,s.primed,N.balanced(s,i),int(fast)*2+slot-1,current,best,times.find(best),times[0],times[1],times[2],times[3]])
			cases += 1
			var plan = trial.north_timing()
			assert(plan.current==current and plan.best==best and best<45.)
			assert(trial.drive==fast and trial.couplings[4]==slot and trial.north_left==s.north_left)
			if not plan.worth_shifting():
				assert(current<=best+2.)
				continue
			saved += 1
			var step := .25
			if is_finite(current) and current>90.:
				slow += 1
				step = 1./30
			trial.shift(plan.fast)
			trial.couplings[4] = plan.slot
			var elapsed := 0.
			while trial.north_site>=0 and elapsed<45.:
				trial.advance(step)
				elapsed += step
			assert(trial.north[i]==s.north[i]+1 and absf(elapsed-best)<=step+.00001)

func route(order: Array, automatic: bool, prime: bool):
	var s := State.new()
	s.levels = [3,2,3,1]
	s.projects = [3,3,4,4,4]
	s.couplings.fill(1)
	s.brass = 10000000
	for i in order:
		s.governor = automatic and (s.north[3]==3 or s.north[4]==3)
		for level in 3:
			s.north[i] = level
			for weight in [false,true]:
				if weight and not N.can_balance(s,i): continue
				for fraction in [.08,.63]:
					var trial = s.simulation_copy()
					assert(N.start(trial,i,weight))
					trial.north_left = (1.-fraction)*N.work(trial,i)
					audit(trial,i)
		s.north[i] = 3
		if prime and i in N.PRESSES:
			for j in N.valves(i): s.primed |= N.valve_bit(i,j)

func _initialize():
	var out := OS.get_environment("CAPTURE_DIR")
	if out:
		csv = FileAccess.open(out.path_join("shifts.csv"),FileAccess.WRITE)
		csv.store_csv_line(["site","stage","progress","governor","valves","weight","gear","current","best","choice","T1","T2","S1","S2"])
	for order in [[0,1,3,5,7,2,4,6,8,9],[0,2,4,6,8,1,3,5,7,9]]:
		for automatic in [false,true]:
			for prime in [false,true]: route(order,automatic,prime)
	assert(cases==2208 and saved>0 and slow>0)
	print("PASS: northern gear audit | ",cases," shifts | ",saved," alternatives replayed | ",slow," slow lifts")
	quit()
