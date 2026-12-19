extends "res://oficina.gd"
const INK="111222"
const RUBBER="1d1c29"
const RIM="dad9ef"
const BRASS="ffbb55"
const IVORY="ffe9c4"
const STEEL2="9291aa"
const VISOR="211e3c"
const BLUE="193783"
const WINE="b51e31"
const LAMP="!ffdb7a"
var paint
var jacket
var stripe
var blue=false
var badge=ShaderMaterial.new()
var sphere=SphereMesh.new()

func ball(o,r,col):
	part(sphere,o,r*2.,col)

func loft(sections,col,sides=28,power=.75):
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(sections.size()-1):
		for j in sides:
			for id in [0,2,1,1,2,3]:
				var k=i+int(id/2)
				var sec=sections[k]
				var t=TAU*(j+id%2)/sides
				var ca=cos(t)
				var sa=sin(t)
				var x=sign(ca)*pow(abs(ca),power)
				var y=sign(sa)*pow(abs(sa),power)
				var l=sections[maxi(0,k-1)]
				var r=sections[mini(sections.size()-1,k+1)]
				var n=Vector3(sign(ca)*pow(abs(ca),2.-power)/sec[2],sign(sa)*pow(abs(sa),2.-power)/sec[3],0).normalized()
				n.z=-(n.x*x*(r[2]-l[2])+n.y*(r[1]-l[1]+y*(r[3]-l[3])))/maxf(.001,r[0]-l[0])
				st.set_normal(n.normalized())
				st.add_vertex(Vector3(x*sec[2],sec[1]+y*sec[3],sec[0]))
	st.index()
	part(st.commit(),Vector3.ZERO,Vector3.ONE,col)

func panel(x,path,col):
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var p=PackedVector2Array()
	for i in range(0,path.size(),2): p.append(Vector2(path[i],path[i+1]))
	for j in Geometry2D.triangulate_polygon(p):
		st.set_normal(Vector3(sign(x),0,0))
		st.add_vertex(Vector3(x,p[j].y,p[j].x))
	st.index()
	part(st.commit(),Vector3.ZERO,Vector3.ONE,col)

func seal(parent,o,size,turn,tip=0.):
	var m=MeshInstance3D.new()
	m.mesh=QuadMesh.new()
	m.mesh.size=size
	m.material_override=badge
	m.position=o
	m.rotation=Vector3(tip,turn,0)
	parent.add_child(m)

func rim(a,b,r,col,steps=32):
	rod(a,b,r,col,1.,steps)

func wheel(b,z):
	var w=Node3D.new()
	w.name="Frente" if z<0 else "Tras"
	w.position=Vector3(0,.48,z)
	b.add_child(w)
	var wide=.096 if z<0 else .142
	rim(Vector3(-wide,0,0),Vector3(wide,0,0),.476,INK,48)
	for d in [-1,1]:
		var x=wide*d
		rod(Vector3(x,0,0),Vector3(x*1.2,0,0),.475,RUBBER,.94,48)
		rod(Vector3(x*1.2,0,0),Vector3(x*1.27,0,0),.445,INK,.80,48)
		rim(Vector3(x*1.27,0,0),Vector3(x*1.30,0,0),.36,RIM,48)
		rim(Vector3(x*1.30,0,0),Vector3(x*1.32,0,0),.343,IVORY if blue else "393746",48)
		rim(Vector3(x*1.32,0,0),Vector3(x*1.33,0,0),.309,INK,40)
		for j in (3 if blue else 6):
			var t=TAU*j/(3 if blue else 6)
			rod(Vector3(x*1.34,0,0),Vector3(x*1.34,.317*cos(t),.317*sin(t)),.051,IVORY if blue else STEEL2,1.17,6)
		rim(Vector3(x*1.35,0,0),Vector3(x*1.4,0,0),.205 if z<0 else .154,STEEL2)
		rim(Vector3(x*1.4,0,0),Vector3(x*1.45,0,0),.116,INK)
		rim(Vector3(x*1.45,0,0),Vector3(x*1.48,0,0),.062,BRASS,8)
		for j in 24:
			var t=j*PI/12.
			var v=Vector3(0,cos(t),sin(t))
			var u=Vector3(0,cos(t+.13),sin(t+.13))
			rim(v*.475,Vector3(x,0,0)+u*.473,.008,"33303c",4)
			if z<0: rim(Vector3(x*1.40,0,0)+v*.178,Vector3(x*1.42,0,0)+v*.178,.011,INK,6)
	flush(w,"Roda")

func hull(ch):
	for k in 13:
		var angle=-1.14+k*.148
		var pos=Vector3(0,.48+.525*cos(angle),-1.08+.525*sin(angle))
		box(pos,Vector3(.401,.033,.088),paint,angle)
		for d in [-1,1]:
			box(pos+Vector3(.192*d,-.019,0),Vector3(.018,.046,.088),stripe,angle)
	box(Vector3(0,.247,-.291),Vector3(1.023,.079,.994),paint)
	loft([[-1.66,1.115,.19,.07],[-1.6,1.14,.394,.18],[-1.39,1.17,.469,.235],[-1.14,1.17,.514,.285],[-.94,1.01,.515,.431],[-.71,.78,.511,.528],[-.3,.716,.47,.481],[.09,.766,.438,.376],[.4,.863,.388,.203],[.68,.931,.28,.089]],paint,32,.57)
	loft([[-1.495,1.339,.26,.025],[-1.266,1.411,.385,.111],[-1.02,1.449,.381,.19],[-.814,1.439,.32,.254],[-.784,1.456,.291,.202]],VISOR,26)
	loft([[-.77,1.036,.248,.076],[-.53,1.152,.361,.224],[-.28,1.155,.392,.196],[-.027,1.055,.253,.108],[.133,.975,.146,.046]],paint)
	loft([[-.08,.999,.211,.059],[.25,.98,.335,.086],[.604,1.046,.33,.141],[.937,1.128,.32,.161],[1.29,1.192,.28,.07]],RUBBER)
	loft([[.48,.935,.29,.06],[.786,1.018,.39,.128],[1.175,1.112,.443,.209],[1.478,1.172,.427,.224],[1.637,1.189,.391,.18],[1.664,1.19,.346,.137]],paint,28,.47)
	for k in 6:
		rim(Vector3(-.281,1.057+.025*k,.24+.104*k),Vector3(.281,1.057+.025*k,.24+.104*k),.027,"38303f",8)
	box(Vector3(0,1.202,1.658),Vector3(.73,.224,.058),INK)
	box(Vector3(0,1.204,1.696),Vector3(.632,.143,.025),"!ff4227")
	for i in 15: box(Vector3(-.287+i*.041,1.204,1.711),Vector3(.009,.147,.004),"861124")
	box(Vector3(0,1.204,1.712),Vector3(.646,.012,.005),"861124")
	rim(Vector3(-.62,1.241,-.791),Vector3(.62,1.241,-.791),.033,STEEL2)
	for s in [-1,1]:
		rim(Vector3(s*.24,.48,-1.08),Vector3(s*.27,1.236,-.759),.057,RIM)
		rim(Vector3(s*.24,.48,-1.08),Vector3(s*.253,.884,-.907),.072,paint)
		rim(Vector3(s*.296,.48,1.04),Vector3(s*.303,.626,.091),.082,STEEL2)
		rim(Vector3(s*.298,.48,1.04),Vector3(s*.298,.48,1.064),.053,INK)
		rim(Vector3(s*.36,1.333,-1.199),Vector3(s*.646,1.501,-1.02),.024,INK)
		ball(Vector3(s*.711,1.496,-1.039),Vector3(.136,.071,.055),paint)
		ball(Vector3(s*.711,1.498,-1.009),Vector3(.119,.052,.031),STEEL2)
		for k in 2:
			var x=s*(.159+k*.083)
			rim(Vector3(x,1.383,1.574),Vector3(x,1.272,1.062),.023,stripe,6)
			rim(Vector3(x,1.348,1.642),Vector3(x,1.385,1.558),.022,stripe,6)
			var a=Vector3(.46*s,.443,.163)
			var b=Vector3(.535*s,.719+k*.178,1.445)
			rim(a,b,.093,STEEL2,16)
			rod(b,b+Vector3(0,.032,.14),.102,RIM,.93,20)
			rim(b+Vector3(0,.032,.14),b+Vector3(0,.039,.169),.079,INK,18)
			rim(b+Vector3(0,.039,.17),b+Vector3(0,.04,.174),.05,"632234",16)
		for j in 6:
			rim(Vector3(.44*s,.6+j*.04,-.091),Vector3(.44*s,.6+j*.04,.215),.014,STEEL2)
		panel(s*.515,[-1.45,1.2,-1.20,1.328,-.728,1.193,-.334,1.211,.131,1.,.023,.382,.20,.207,-.762,.207,-.58,.609,-.954,1.047,-1.38,1.10],paint)
		panel(s*.521,[-.733,.244,.148,.244,.2,.207,-.76,.207],INK)
		panel(s*.521,[-.579,.266,.097,.266,.123,.246,-.62,.246],stripe)
		panel(s*.519,[-1.276,1.133,-.656,1.145,.083,.999,.05,.907,-.515,1.054,-1.32,1.09],stripe)
		for j in 2:
			var z=-.631+j*.099
			panel(s*.524,[z,.993,z+.067,.982,z-.015,.244,z-.079,.244],stripe)
		for j in 3:
			var z=-.134+j*.076
			panel(s*.523,[z,.444,z+.034,.444,z+.071,.287,z+.02,.287],INK)
			panel(s*.526,[-1.063,.981-j*.056,-.814,.981-j*.056,-.835,.942-j*.056,-1.085,.942-j*.056],INK)
		seal(ch,Vector3(s*.531,.538,-.388),Vector2(.282,.327),s*PI/2)
		panel(s*.439,[.631,1.006,1.31,1.32,1.574,1.319,1.599,1.065,.97,.908],paint)
		for i in 2:
			var z=1.193+.112*i
			panel(s*.443,[z,1.274+i*.044,z+.054,1.296+i*.019,z+.163,1.015+i*.025,z+.101,1.003+i*.026],stripe)
		for k in 3:
			var z=-.92-k*.155
			rim(Vector3(.529*s,1.087,z),Vector3(.539*s,1.087,z),.009,BRASS,8)
		for k in 3:
			var z=.86+.077*k
			rim(Vector3(s*.445,1.02,z),Vector3(s*.446,1.062,z+.026),.009,INK,6)
		var num=Label3D.new()
		num.text="02" if blue else "01"
		num.font_size=72
		num.outline_size=3
		num.pixel_size=.0034
		num.modulate=Color(stripe)
		num.position=Vector3(s*.452,1.109,1.071)
		num.rotation.y=s*PI/2
		num.rotation.z=.18*s
		ch.add_child(num)
		box(Vector3(s*.417,1.117,-1.445),Vector3(.038,.063,.163),"!ff8522")
		for z in [-.707,-.139]:
			rim(Vector3(.521*s,.52,z),Vector3(.54*s,.52,z),.019,RIM,8)
	if blue:
		for s in [-1,1]:
			rim(Vector3(s*.177,1.16,-1.514),Vector3(s*.177,1.16,-1.671),.17,INK)
			rim(Vector3(s*.177,1.16,-1.67),Vector3(s*.177,1.16,-1.685),.146,RIM)
			rim(Vector3(s*.177,1.16,-1.68),Vector3(s*.177,1.16,-1.7),.136,LAMP)
	else:
		box(Vector3(0,1.16,-1.623),Vector3(.737,.201,.127),INK)
		box(Vector3(0,1.16,-1.69),Vector3(.657,.15,.026),LAMP)
		for j in 13: box(Vector3(-.3+j*.05,1.16,-1.71),Vector3(.008,.163,.009),"b26136")
		box(Vector3(0,1.16,-1.708),Vector3(.67,.011,.01),"b26136")
	for d in [-1,1]:
		rim(Vector3(d*.36,.455,.173),Vector3(d*.648,.455,.173),.034,STEEL2,8)
		rim(Vector3(d*.582,.455,.173),Vector3(d*.648,.455,.173),.039,BRASS,8)
	flush(ch,"Carenagem")

func suit(torso,helmet):
	var cloth=IVORY if blue else WINE
	var armor=RIM if blue else "aaa2b6"
	rod(Vector3(0,1.098,.194),Vector3(0,1.692,-.214),.266,jacket,1.43,24)
	ball(Vector3(0,1.487,-.045),Vector3(.383,.33,.322),jacket)
	for i in 4:
		var o=Vector3(0,1.244+.106*i,.11-.074*i)
		var ext=.303+.025*i
		rod(o,o+Vector3(0,.147,-.125),ext,armor,1.12,24)
		rod(o,o+Vector3(0,.016,-.013),ext+.009,BRASS,1,24)
	rod(Vector3(0,1.28,.167),Vector3(0,1.678,-.122),.31,jacket,1.31,20)
	rod(Vector3(0,1.12,.161),Vector3(0,1.196,.123),.316,INK,1.08,20)
	for i in range(-3,4):
		ball(Vector3(.307*sin(i*.37),1.143,.139+.33*cos(i*.37)),Vector3(.02,.022,.013),BRASS)
	seal(torso,Vector3(0,1.483,.442),Vector2(.433,.413),0,-.464)
	rod(Vector3(0,1.72,-.242),Vector3(0,1.894,-.274),.211,INK,.83,20)
	for s in [-1,1]:
		rod(Vector3(s*.127,1.716,-.128),Vector3(s*.299,1.90,-.125),.164,cloth,.28,8)
		rim(Vector3(s*.092,1.704,.041),Vector3(s*.29,1.906,-.088),.017,BRASS)
		rim(Vector3(s*.16,1.13,.269),Vector3(s*.385,1.039,.873),.117,jacket,10)
		for j in 2:
			rim(Vector3(s*(.155+j*.057),1.239,.257),Vector3(s*(.362+j*.06),1.146,.89),.014,stripe,6)
			rim(Vector3(s*(.284+j*.042),1.665,.157),Vector3(s*(.212+j*.052),1.234,.397),.015,stripe,6)
		var tag="E" if s<0 else "D"
		flush(torso,"Casaco"+tag)
		var knee=Vector3(.509*s,.862,-.308)
		
		rod(Vector3(.254*s,1.124,.19),knee,.158,"343047" if not blue else "212746",.82,16)
		ball(knee,Vector3(.129,.136,.139),jacket)
		flush(torso,"Coxa"+tag)
		var elbow=Vector3(.563*s,1.373,-.343)
		var wrist=Vector3(.512*s,1.247,-.791)
		var shoulder=Vector3(.345*s,1.67,-.174)
		if s==1:
			rod(shoulder,elbow,.147,cloth,.85,18)
			ball(elbow,Vector3(.126,.122,.119),cloth)
			
			for j in 2:
				var o=Vector3(.112,.071,.026+j*.048)
				rim(shoulder+o,elbow+o*.91,.018,stripe if not blue else BLUE)
			flush(torso,"Braco"+tag)
			rod(elbow,wrist,.122,cloth,.68,16)
			for i in 3:
				var e=elbow.lerp(wrist,.21+.216*i)
				rod(e,e+Vector3(-.01,-.012,-.032),.124-.009*i,jacket,.91,16)
		else:
			ball(Vector3(-.401,1.709,-.194),Vector3(.231,.217,.249),armor)
			ball(Vector3(-.448,1.75,-.171),Vector3(.222,.212,.245),jacket)
			
			for i in 4:
				var start=shoulder.lerp(elbow,.055+.216*i)
				var end=shoulder.lerp(elbow,.39+.199*i)
				var radius=.251-.029*i
				rod(start,end,radius,jacket if i==0 else armor,1.012,24)
				rod(end,end+Vector3(-.018,-.013,-.008),radius+.008,BRASS,1,24)
				for j in 3:
					ball(end+Vector3(-radius*.77*cos(j*.6),radius*.38,radius*.95*sin(j*.6)),Vector3.ONE*.014,BRASS)
			ball(elbow,Vector3(.207,.207,.197),STEEL2)
			var plate=flush(torso,"Braco"+tag)
			seal(plate,Vector3(-.454,1.763,.114),Vector2(.247,.237),-.32)
			for i in 4:
				var pt=elbow.lerp(wrist,i*.24)
				var end=elbow.lerp(wrist,.26+i*.24)
				rod(pt,end,.16-.012*i,armor,.89,22)
				rod(pt,pt+Vector3(.004,-.004,-.02),.167-.012*i,BRASS,1,24)
		ball(wrist,Vector3(.13,.096,.106),INK)
		for k in 4: ball(wrist+Vector3(s*(k*.046-.067),.046,-.053),Vector3(.026,.059,.064),armor if s<0 else RUBBER)
		flush(torso,"Luva"+tag)
	for j in 4:
		var y=1.725+j*.029
		rod(Vector3(0,y,-.169),Vector3(0,y+.047,-.171),.255,WINE if blue else "942333",1.08,21)
	flush(torso,"Piloto")
	for s in [-1,1]: boot_pair(torso,s)
	var ribbon=Node3D.new()
	ribbon.name="Lenco"
	torso.add_child(ribbon)
	ribbon.position=Vector3(.112,1.811,.052)
	for s in [-1,1]:
		var o=Vector3.ZERO
		for j in 6:
			var p=Vector3((.064+.019*s)*j+.056*sin(j),sin(j*.97+s*.49)*.065,.151*j+.028*s*j)
			rod(o,p,.069-j*.009,IVORY if blue else WINE,.84,5)
			o=p
	flush(ribbon,"Tecido")
	manga(helmet)
	var casque=Node3D.new()
	casque.name="Integral"
	helmet.add_child(casque)
	casque.hide()
	loft([[-.743,1.932,.071,.069],[-.704,1.963,.159,.131],[-.592,2.019,.24,.201],[-.435,2.043,.269,.247],[-.294,2.053,.265,.241],[-.157,2.044,.215,.205],[-.079,2.045,.112,.126],[-.055,2.04,.018,.036]],cloth,36,.91)
	loft([[-.754,2.027,.061,.044],[-.699,2.036,.191,.094],[-.602,2.045,.251,.124],[-.463,2.05,.281,.109],[-.343,2.059,.27,.062]],VISOR,36,.8)
	loft([[-.753,1.909,.123,.047],[-.698,1.913,.195,.062],[-.51,1.884,.214,.063],[-.253,1.865,.165,.033]],cloth,26)
	for k in 3: box(Vector3(0,1.881+k*.024,-.757),Vector3(.125,.009,.01),INK)
	for s in [-1,1]:
		rim(Vector3(.254*s,2.048,-.387),Vector3(.288*s,2.048,-.387),.057,INK,24)
		rim(Vector3(.289*s,2.048,-.387),Vector3(.293*s,2.048,-.387),.037,BRASS,18)
		for i in 2:
			var x=s*(.067+i*.043)
			var last=Vector3.ZERO
			for k in 19:
				var t=-.34+k*.144
				var next=Vector3(x,2.052+(.249-.018*i)*sin(t),-.376+(.322-.015*i)*cos(t))
				if k: rim(last,next,.017,BLUE if blue else stripe,8)
				last=next
		for k in 3:
			var v=Vector3(s*.251,1.984-.02*k,-.413)
			rim(v,v+Vector3(-s*.033,-.017,.187),.009,BRASS,6)
	flush(casque,"Casco")

func upgrade(b,enemy):
	blue=enemy
	paint=IVORY if blue else WINE
	jacket=BLUE if blue else WINE
	stripe=BLUE if blue else IVORY
	sphere.radial_segments=16
	sphere.rings=9
	badge=ShaderMaterial.new()
	badge.shader=preload("res://selo.gdshader")
	badge.set_shader_parameter("art",preload("res://ren.webp"))
	badge.set_shader_parameter("sun",blue)
	hull(b.get_node("Moto"))
	b.get_node("Moto").scale=Vector3(.665,.956,1.012)
	b.get_node("Corpo").scale=Vector3(.806,1.,1.)
	b.get_node("Lanca").position.x=-.422
	wheel(b,-1.08)
	wheel(b,1.04)
	suit(b.get_node("Corpo"),b.get_node("Elmo"))
	var shaders={}
	for col in mats:
		if col.begins_with("!"): continue
		var sm=ShaderMaterial.new()
		sm.shader=preload("res://esmalte.gdshader")
		sm.set_shader_parameter("tinta",Color(col))
		var chrome=col in [STEEL2,BRASS,RIM,"aaa2b6"]
		sm.set_shader_parameter("metal",.89 if chrome else 0.)
		sm.set_shader_parameter("verniz",.84 if chrome or col==VISOR else (.33 if col in [WINE,BLUE,IVORY] else .05))
		shaders[mats[col]]=sm
	for n in b.find_children("*","GeometryInstance3D",true,false):
		if n.material_override in shaders: n.material_override=shaders[n.material_override]
		if not enemy: n.layers=2

func manga(head):
	var skin="edaf82" if not blue else "ffca96"
	var dark="231a29" if not blue else "a55c34"
	var base="372233" if not blue else "f6b849"
	var highlight="644052" if not blue else "ffe18b"
	var hair=Node3D.new()
	hair.name="Cabelo"
	head.add_child(hair)
	var rng=RandomNumberGenerator.new()
	rng.seed=27 if blue else 41
	# Perfil em cunha, orelhas, mechas e sobrancelhas independentes.
	loft([[-.661,1.965,.034,.036],[-.632,1.979,.102,.126],[-.587,1.982,.167,.193],[-.498,2.012,.193,.208],[-.40,2.061,.209,.227],[-.258,2.067,.163,.191],[-.201,2.072,.045,.08]],skin,28,.91)
	ball(Vector3(0,2.053,-.582),Vector3(.167,.11,.081),skin)
	for s in [-1,1]:
		ball(Vector3(s*.196,1.98,-.398),Vector3(.035,.065,.049),skin)
		rim(Vector3(s*.217,1.93,-.39),Vector3(s*.219,1.883,-.387),.012,BRASS)
		var v=Vector3(.091*s,2.022,-.648)
		ball(v,Vector3(.059,.026,.015),"fff3dc")
		ball(v+Vector3(0,-.002,-.014),Vector3(.021,.025,.009),INK)
		rim(v+Vector3(-.046*s,.013,-.012),v+Vector3(.064*s,.039,.001),.008,INK,5)
		rod(v+Vector3(-.045*s,.044,-.001),v+Vector3(.079*s,.078,.014),.014,dark,.38,5)
		ball(v+Vector3(.006*s,.006,-.025),Vector3.ONE*.005,IVORY)
		rim(Vector3(0,1.914,-.654),Vector3(.051*s,1.916,-.644),.005,"783841",6)
		rod(Vector3(s*.163,2.025,-.493),Vector3(s*.186,1.939,-.492),.043,dark,.03,6)
	rod(Vector3(0,2.036,-.647),Vector3(0,1.975,-.687),.016,skin,.19,5)
	flush(head,"Rosto")
	ball(Vector3(0,2.117,-.398),Vector3(.243,.232,.263),base)
	ball(Vector3(0,2.029,-.289),Vector3(.224,.201,.222),dark)
	for j in 45:
		var theta=j*2.4
		var root=Vector3(cos(theta)*.185,2.097+sin(theta)*.162,-.37-rng.randf_range(.01,.171))
		var up=sin(theta)
		var side=cos(theta)
		var mid=root+Vector3(side*.071,up*.077,.18)
		var tip=mid+Vector3(rng.randf_range(-.073,.073)+side*.056,up*.08+rng.randf_range(-.056,.117),rng.randf_range(.118,.315) if not blue else rng.randf_range(.067,.14))
		if tip.y<1.817: tip.y=1.843
		var col=base if j%4 else dark
		rod(root,mid,.087,col,.81,6)
		rod(mid,tip,.072,col,.015,6)
		if j%3==0:
			var v=Vector3(side*.063,up*.064,0)
			rod(root+v,mid+v,.011,highlight,.74,4)
			rod(mid+v,tip,.008,highlight,.01,4)
	for j in 9:
		var side=(j-4)/4.
		var p=Vector3(side*.154,2.23-absf(side)*.068,-.495)
		var mid=Vector3(side*.183-.025,2.161-absf(side)*.047,-.637+side*side*.063)
		var end=Vector3(side*.211+.014,2.136-.062*absf(side)-rng.randf_range(.012,.096),-.686+side*side*.114)
		rod(p,mid,.061,base,.92,6)
		rod(mid,end,.058,base,.016,6)
		rod(p+Vector3(0,.045,-.027),mid+Vector3(0,.025,-.042),.011,highlight,.25,4)
	flush(hair,"Mechas")

func boot_pair(torso,s):
	var joint=Node3D.new()
	joint.name="BotaE" if s<0 else "BotaD"
	torso.add_child(joint)
	joint.position=Vector3(.509*s,.862,-.308)
	var toe=Vector3(.002*s,-.405,.493)
	rod(Vector3.ZERO,toe,.112,INK,.706,14)
	rod(toe*.39,toe,.122,RUBBER,.737,16)
	for j in 3:
		var k=toe*(.44+j*.189)
		rod(k,k+toe*.057,.114-j*.008,BRASS if j==0 else STEEL2,.99,12)
	ball(toe+Vector3(0,-.026,-.098),Vector3(.098,.084,.217),RUBBER)
	box(toe+Vector3(0,-.091,-.103),Vector3(.171,.042,.389),INK)
	flush(joint,"Couro")

