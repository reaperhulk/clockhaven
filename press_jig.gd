extends RefCounted
## A punch on the primary ram closes on the top of the indexed blank.
## Local Z points out from the press. A sector is four of twelve teeth.
const Metal = preload("res://metalwork.gd")
const CENTER := Vector3(-.063,.650,.449)
const PITCH := TAU/12.
const STEP := 4.*PITCH
const TIP := .105
# Both workshop shafts and the press mandrel accept the same bore.
const BORE := .048
var bed: Node3D
var punch: MeshInstance3D
var sectors := []
var blank: MeshInstance3D
var shims := []

func sector(finished: bool) -> ArrayMesh:
	var m := Metal.new()
	teeth(m,finished,4,0.)
	return m.bake()

func teeth(m: Metal,finished: bool,count: int,y: float):
	var tint := Color("f9b84e") if finished else Color("b76541")
	var radii := [.078,.078,.091,TIP,TIP,.091,.078,.078]
	var steps := [-.5,-.30,-.22,-.14,.14,.22,.30,.5]
	for tooth in count:
		for j in 7:
			var a: float = (tooth+steps[j])*PITCH
			var b: float = (tooth+steps[j+1])*PITCH
			if count==4 and not tooth and not j: a += .009
			if count==4 and tooth==count-1 and j==6: b -= .009
			var p := m.radial(a,radii[j] if finished else TIP)
			var q := m.radial(b,radii[j+1] if finished else TIP)
			if j==3:
				var tip := m.radial(tooth*PITCH,TIP)
				m.strip(p,tip,BORE,y,.028,tint)
				m.strip(tip,q,BORE,y,.028,tint)
			else: m.strip(p,q,BORE,y,.028,tint)
			if count==4 and ((not tooth and not j) or (tooth==count-1 and j==6)):
				var first := not tooth
				var edge := p if first else q
				var inner := edge.normalized()*BORE
				var up := Vector3.UP*.014
				var left := edge if first else inner
				var right := inner if first else edge
				m.quad(left+up,right+up,right-up,left-up,tint)

# The twelve stamped teeth engage twelve matching dogs. A raised
# enamel pointer marks the phase of the keyed assembly.
func coupling(on_pickup := false, upright := true) -> ArrayMesh:
	var m := Metal.new(upright)
	add_coupling(m,on_pickup)
	return m.bake()

func add_coupling(m: Metal,on_pickup: bool,top := true,precision := false):
	var brass := Color("f6ad4e")
	var dark := Color("113c49")
	var mint := Color("50f8e4")
	if on_pickup:
		m.ring(0,.047,.037,.074,brass,32)
		if top: m.ring(0,.058,.080,.012,mint,12)
		else: m.ring(BORE,.074,.067,.014,brass,32)
	m.ring(BORE,.079,.010,.020,brass,32)
	m.ring(BORE,.257,.026,.012,dark,48)
	teeth(m,true,12,.046)
	m.ring(.115,.258,.042,.020,brass,48,Metal.SEATED)
	m.ring(.129,.244,.054,.004,dark,48,Metal.SEATED)
	for j in 12:
		var a := PITCH*(j+.5)
		# Keep each dog entirely within the valley of the mating gear.
		for k in 3:
			var u := a+PITCH*(k-1.5)*.075
			var v := u+PITCH*.075
			m.strip(m.radial(u,.114),m.radial(v,.114),.082,.042,.020,brass,Metal.SEATED)
		m.bar(a,.145,.228,.032,.062,.004,mint if j==0 else brass)
	m.ring(.139,.235,.058,.004,mint,48,Metal.SEATED)
	if precision:
		m.ring(.246,.256,.058,.012,mint,48,Metal.SEATED)
		m.ring(.117,.127,.058,.012,mint,48,Metal.SEATED)

# One keyed spindle per hub. The spacers run from the tooth face at
# .060 to the next sleeve at .074, clear of the winding ring below.
const PITCH_Y := .074
func bridge_stack(count: int, fine: int) -> ArrayMesh:
	var m := Metal.new(true)
	for i in count:
		var start := m.vertices.size()
		add_coupling(m,true,i==count-1,bool(fine & (1<<i)))
		for k in range(start,m.vertices.size()):
			m.vertices[k] += Vector3.UP*(i*PITCH_Y)
	return m.bake()


func build(city,press):
	sectors.clear()
	bed = city.joint(press.frame,CENTER)
	var hub := Metal.new()
	hub.ring(0.,.051,-.040,.018,Color(city.BRONZE),32)
	hub.ring(0.,.078,-.0225,.017,Color(city.DARK),48)
	hub.ring(0.,.046,.003,.034,Color(city.GOLD),24)
	hub.ring(0.,.015,.023,.006,city.EDGE,12)
	hub.attach(bed,city.metal).rotation.x = PI/2
	var mesh := sector(true)
	for i in 3:
		var piece = city.mount_casting(bed,mesh)
		piece.rotation.x = -PI/2
		sectors.append(piece)
	blank = city.mount_casting(bed,sector(false))
	blank.rotation.x = -PI/2
	shims.clear()
	for i in 3:
		var sheet = city.mount_casting(bed,blank.mesh)
		sheet.rotation.x = -PI/2
		sheet.scale.y = 1./3.
		sheet.visible = false
		shims.append(sheet)
	# The fixed guide meets the front of the anvil at Z=.400.
	# The driven punch spans the ram stem to the front of the blank.
	punch = city.box(press.ram,Vector3(CENTER.x,-.254,.090),Vector3(.074,.042,.096),city.GOLD)
	bed.visible = false
	punch.visible = false

func sample(s):
	var show: bool = s.early_press() and not s.sun_pair() and (not s.bridge_gears or not s.bridge_gears[0])
	if bed.visible!=show:
		bed.visible = show
		punch.visible = show
	if not show: return
	var n: int = s.sectors()
	# Index only while the ram rises. Stop on the next detent even
	# after a long frame or reload, with no idle spinning.
	var index := smoothstep(.04,.25,(s.output_angle-s.last_strike)/TAU) if n else 1.
	for i in 3:
		var piece: MeshInstance3D = sectors[i]
		piece.visible = i<n
		if i<n: piece.basis = Basis(Vector3.BACK,-STEP*(n-i-1+index))*Basis(Vector3.RIGHT,-PI/2)
	# Stack three thin offcuts in front of the punch. The incoming
	# sheet clears the previous one before advancing down the guide.
	# At .62 turns the three sheets occupy exactly the blank envelope.
	var left: float = (s.strike_at-s.output_angle)/TAU
	var stacking: bool = s.milling_scrap and left>=.62
	for i in 3:
		var sheet: MeshInstance3D = shims[i]
		sheet.visible = stacking
		if not stacking: continue
		var t := smoothstep(0.,1.,(3.25-left)*3./(3.25-.62)-i)
		sheet.position = Vector3(0,.055*(1.-t),.12+(i-1)*.028/3.+.055*(1.-t))
	var feed := 1.-smoothstep(.25,.62,left)
	blank.visible = s.strike_at>0 and feed>0.
	if blank.visible: blank.position.z = .12*(1.-feed)
