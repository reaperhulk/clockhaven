extends RefCounted

static func opening(t):
	var g = t.game
	var a = g.survey
	var before = g.state.brass
	assert(a.access(g.state).count(true)==1)
	if t.output:
		var survey: Vector2 = g.hud.hits.survey.get_center()
		t.pull(survey,survey)
	else: t.key(KEY_9)
	assert(a.opened and not g.north.browsing)
	await t.capture("survey-start")
	t.key(KEY_LEFT)
	assert(a.page==7)
	var p: Vector2 = a.card(4).get_center()
	t.pull(p,p)
	assert(a.opened and a.note and not g.north.browsing)
	await t.capture("survey-future")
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
	assert(a.NEED.size()==count and a.EDGE.size()==count)
	assert(a.access(s).count(true)==count)
	t.key(KEY_9)
	assert(a.opened and a.page==7)
	await t.capture("survey-restored")
	var first: Vector2 = a.card(0).get_center()
	t.pull(first,a.card(1).get_center())
	assert(a.opened)
	t.key(KEY_ENTER)
	t.settle()
	assert(not a.opened and m.sunline.inside)
	if t.output:
		await t.capture("survey-arrival")
		var again: Vector2 = g.hud.hits.survey.get_center()
		t.pull(again,again)
		assert(a.opened)
		t.key(KEY_ESCAPE)
	var samples := {}
	var views := [null,null,m.cutter,null,null,m.mill,m.yard,m.bridge,m.lathe,m.garden,
		m.hive,m.arcade,m.atlas,m.ice,m.gale,m.organ,m.coast,m.fjord,m.sunpress,m.ridge,
		m.foundry,m.opal,m.loom,m.dial,m.rain,m.highlift,m.junction,m.gallery,m.span,
		m.choir,m.engraver,m.road,m.weir]
	for i in range(count-1,-1,-1):
		t.key(KEY_9)
		assert(a.opened)
		var j := mini(7,i/4)
		var mark: Vector2 = a.anchor(j) if i%2 else a.title(j).get_center()
		t.pull(mark,mark)
		assert(a.page==j)
		var p: Vector2 = a.card(i-j*4).get_center()
		t.pull(p,p)
		t.settle()
		assert(not a.opened and m.browsing==(i>0))
		if views[i]: assert(views[i].inside,a.PLACE[i])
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
