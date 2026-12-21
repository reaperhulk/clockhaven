extends RefCounted

static func opening(t):
	var g = t.game
	var a = g.survey
	var before = g.state.brass
	assert(a.access(g.state).count(true)==1)
	assert(a.goal(g.state,0,-1)[0].contains("clockwise"))
	var funded = g.state.simulation_copy()
	funded.brass = funded.cost(0)
	assert(a.goal(funded,0,-1)[0].contains("socket"))
	if t.output:
		var survey: Vector2 = g.hud.hits.survey.get_center()
		g.hud.mouse = survey
		await t.capture("goal-preview")
		g.hud.mouse = Vector2.ZERO
		t.pull(survey,survey)
	else: t.key(KEY_9)
	assert(a.opened and not g.north.browsing)
	await t.capture("survey-start")
	t.key(KEY_LEFT)
	assert(a.page==a.Routes.PAGE)
	for i in 14:
		var dst: Vector2 = a.Routes.box(i).get_center()
		t.pull(dst,dst)
		assert(a.opened and not g.north.browsing and a.note==a.Routes.NEED[a.Routes.required(i)])
	await t.capture("survey-locked-routes")
	t.key(KEY_LEFT)
	assert(a.page==9)
	var p: Vector2 = a.card(4).get_center()
	t.pull(p,p)
	assert(a.opened and a.note and not g.north.browsing)
	await t.capture("survey-future")
	for i in range(a.SKY,a.PLACE.size()):
		var marker: Vector2 = a.hub(i)
		t.pull(marker,marker)
		assert(a.opened and a.NEED[i] in a.note and not g.north.browsing)
	var arrow: Vector2 = a.PREV.get_center()
	t.pull(arrow,arrow)
	assert(a.page==8)
	arrow = a.FORWARD.get_center()
	t.pull(arrow,arrow)
	assert(a.page==9)
	t.key(KEY_RIGHT)
	t.key(KEY_RIGHT)
	t.key(KEY_2)
	assert(a.page==0 and a.opened and not g.north.browsing)
	t.key(KEY_ESCAPE)
	assert(not a.opened and g.state.brass==before)

static func complete(t):
	var g = t.game
	var a = g.survey
	var m = g.north
	var s = g.state
	var count: int = a.PLACE.size()
	assert(a.NEED.size()==count and a.EDGE.size()==a.SKY and count==42)
	assert(a.access(s).count(true)==count)
	t.key(KEY_9)
	assert(a.opened and a.page==a.Routes.PAGE)
	await t.capture("survey-routes")
	t.key(KEY_ENTER)
	t.settle()
	assert(not a.opened and m.sunline.line.parade.inside and s.Parade.count(s)==33)
	t.key(KEY_9)
	t.key(KEY_LEFT)
	assert(a.page==9)
	await t.capture("survey-restored")
	var first: Vector2 = a.card(0).get_center()
	t.pull(first,a.card(1).get_center())
	assert(a.opened)
	t.key(KEY_5)
	t.settle()
	assert(not a.opened and m.sunline.inside and m.sunline.close==-11)
	if t.output:
		await t.capture("survey-arrival")
		var again: Vector2 = g.hud.hits.survey.get_center()
		t.pull(again,again)
		assert(a.opened)
		t.key(KEY_ESCAPE)
	var d = m.sunline.duet
	var id: int = s.Duet.next_channel(s,d.links)
	var prior: int = s.Duet.badges(s)
	if id>=0:
		t.pull(d.FIND.get_center(),d.FIND.get_center())
		t.settle()
		assert(m.sunline.close==-12 and s.Duet.key(d.a,d.b)==id)
		assert(s.Duet.demand(s,d.a)<=s.Duet.demand(s,d.b))
		assert(s.Duet.badges(s)==prior and not s.Duet.active(s))
		await t.capture("survey-medal")
	else:
		assert(prior==2*d.links.size())
	t.key(KEY_9)
	var region: Vector2 = a.TABS[0].get_center()
	t.pull(region,region)
	assert(a.page==7)
	await t.capture("survey-land")
	t.key(KEY_ESCAPE)
	var samples := {}
	var views := [null,null,m.cutter,null,null,m.mill,m.yard,m.bridge,m.lathe,m.garden,
		m.hive,m.arcade,m.atlas,m.ice,m.gale,m.organ,m.coast,m.fjord,m.sunpress,m.ridge,
		m.foundry,m.opal,m.loom,m.dial,m.rain,m.highlift,m.junction,m.gallery,m.span,
		m.choir,m.engraver,m.road,m.weir]
	for i in range(count-1,-1,-1):
		t.key(KEY_9)
		assert(a.opened)
		var j: int = a.page_for(i)
		if j<8:
			t.pull(region,region)
		var mark: Vector2 = a.TABS[j-7].get_center() if j>=8 else a.anchor(j) if i%2 else a.title(j).get_center()
		t.pull(mark,mark)
		assert(a.page==j)
		var p: Vector2 = a.hub(i) if j>=8 and i%2 else a.card(i-a.FIRST[j]).get_center()
		t.pull(p,p)
		t.settle()
		assert(not a.opened and m.browsing==(i>0))
		if i>=35: assert(m.sunline.inside and m.sunline.close==[0,-1,-3,-5,-7,-9,-11][i-35],a.PLACE[i])
		elif i>=33: assert(m.hours.inside and m.hours.focus==(0 if i==34 else 2))
		elif views[i]: assert(views[i].inside,a.PLACE[i])
		elif i==1: assert(not m.detail)
		elif i>=3: assert(m.tuning and m.glazing==(i==4))
		if t.output and i in [32,31,27,25,14,1]:
			samples[a.PLACE[i]] = costs(g,a.PLACE[i])
		for k in m.gallery.stations.size():
			assert(m.gallery.stations[k].last==s.Optics.phase(s,k))
	if t.output:
		var file := FileAccess.open(t.output.path_join("survey-updates-us.json"),FileAccess.WRITE)
		assert(file)
		file.store_string(JSON.stringify(samples))
	print("PASS: survey travel | ",count," destinations")

# Exclude presentation and GPU waits. These samples are taken after the
# campaign clock closes so profiling never contributes to the timing splits.
static func costs(g,label: String) -> PackedInt64Array:
	var samples := PackedInt64Array()
	for i in 80:
		var start := Time.get_ticks_usec()
		g._process(1./60.)
		if i>=16: samples.append(Time.get_ticks_usec()-start)
	var sorted := samples.duplicate()
	sorted.sort()
	print("Survey ",label," update us | median ",sorted[32]," | p95 ",sorted[60])
	return samples
