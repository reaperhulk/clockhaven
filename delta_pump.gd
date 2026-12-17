extends RefCounted
## A Scotch yoke turns the motion of the intermediate shaft into a
## double-acting piston stroke. All lengths are relative to its axis.
const M = preload("res://metalwork.gd")
const GOLD := Color("edb152")
const SEA := Color("137779")
const INK := Color("102939")
const MINT := Color("69fff3")
const U := Vector3.UP
const Z := Vector3.BACK
const Y := 1.065
const OPEN := 1.395
const CLOSED := 1.268
const STEM := 1.058
const KNOB := .247

# The intermediate shaft makes 32 / upper teeth revolutions per station
# turn. Match swept volume per station turn by scaling the crank radius.
static func radius(teeth: int) -> float:
	return .18*(64-teeth)/32.

static func crank(teeth: int):
	var m := M.new()
	m.disk(.132,.84,.135,GOLD,12,false)
	m.disk(.321,.919,.092,INK,24,false)
	m.ring(.28,.345,.948,.058,GOLD,24)
	var first := m.vertices.size()
	m.disk(.05,1.056,.192,GOLD,12,false)
	m.disk(.077,1.169,.046,INK,12,false)
	m.disk(.053,1.202,.024,MINT,12,false)
	for j in range(first,m.vertices.size()): m.vertices[j] += Z*radius(teeth)
	return m

static func crosshead():
	var m := M.new()
	# Half width .26 clears the longest throw plus the .05 pin.
	for sign in [-1,1]:
		var first := m.vertices.size()
		m.bar(PI/2,-.31,.31,.05,Y,.116,GOLD)
		for j in range(first,m.vertices.size()): m.vertices[j] += Z*sign*.079
		m.bar(sign*PI/2,.26,.31,.108,Y,.116,SEA)
	m.bar(0.,.103,1.11,.065,Y,.065,GOLD)
	return m

static func housing():
	var m := M.new()
	# The sleeve is fixed around the rotating journal, above the gear.
	m.ring(.267,.363,.696,.184,SEA,18)
	m.bar(0.,.32,1.457,.38,.69,.12,GOLD)
	m.bar(0.,.72,1.39,.278,.814,.145,INK)
	var first := m.vertices.size()
	m.ring(.065,.222,1.084,.917,SEA,16)
	for z in [.657,1.408]: m.ring(.067,.253,z,.084,GOLD,16)
	m.disk(.183,1.568,.063,INK,16,false)
	for j in range(first,m.vertices.size()):
		m.vertices[j] = m.vertices[j].rotated(Vector3.RIGHT,PI/2)+U*Y
		m.normals[j] = m.normals[j].rotated(Vector3.RIGHT,PI/2)
	first = m.vertices.size()
	m.disk(.103,1.316,.162,GOLD,12,false)
	for j in range(first,m.vertices.size()):
		m.vertices[j] += Z*STEM
	return m

static func valve():
	var m := M.new()
	m.disk(.065,.12,.24,GOLD,12,false)
	m.ring(.107,.181,KNOB,.058,MINT,16)
	m.bar(0.,-.124,.124,.061,KNOB,.054,INK)
	return m

static func build(b,c,e: Dictionary):
	var body = c.group(e.root,e.axis+U*e.y)
	body.rotation.y = e.angle
	b.part(c,body,60,housing)
	e.rod = b.part(c,body,61,crosshead)
	e.valve = b.part(c,body,62,valve)
	e.crank = b.part(c,e.pair,70+e.teeth,crank.bind(e.teeth))

static func sync(e: Dictionary,engaged: bool):
	e.rod.position.z = radius(e.teeth)*cos(e.pair.rotation.y-e.angle)
	e.valve.position = Z*STEM+U*(CLOSED if engaged else OPEN)
