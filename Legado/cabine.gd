extends Node2D
const DARK=Color("0a0c14")
const STEEL=Color("747580")
const WHITE=Color("fff0d8")
const GOLD=Color("ffb34f")
const RED=Color("b5252b")
const SCREEN=Color("101725")
var views=[]
var cameras=[]
var a
var digital=SystemFont.new()
var textface=SystemFont.new()
var clock=0.0
var texture
func _ready():
	a=get_parent()
	digital.font_names=PackedStringArray(["Bahnschrift","DejaVu Sans"])
	digital.font_weight=800
	textface.font_names=PackedStringArray(["Consolas","DejaVu Sans Mono"])
	for s in [-1,1]:
		var viewport=SubViewport.new()
		viewport.size=Vector2i(288,148)
		viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
		viewport.world_3d=get_viewport().world_3d
		add_child(viewport)
		var cam=Camera3D.new()
		cam.fov=42
		cam.far=180
		cam.near=0.07
		cam.environment=a.camera.environment
		cam.cull_mask=1
		viewport.add_child(cam)
		views.append(viewport)
		cameras.append(cam)

func sync(dt,active,heading):
	visible=active
	if not visible: return
	clock+=dt
	if clock>=0.033 or dt==0 or a.speed==0:
		clock=0
		for i in 2:
			var s=2*i-1
			var cam=cameras[i]
			cam.environment=a.camera.environment
			cam.position=a.player.position+Vector3(0.72*s,1.61,-0.62).rotated(Vector3.UP,heading)
			cam.look_at(cam.position+Vector3(0.26*s,-0.14,1).rotated(Vector3.UP,heading))
			cam.rotate_object_local(Vector3.BACK,-a.lean*0.37)
			views[i].render_target_update_mode=SubViewport.UPDATE_ONCE
	queue_redraw()

func pts(arr):
	var poly=PackedVector2Array()
	for i in range(0,arr.size(),2): poly.append(Vector2(arr[i],arr[i+1]))
	return poly
func shape(arr,c):
	draw_colored_polygon(pts(arr),c)
func line(arr,c,w=2.0):
	draw_polyline(pts(arr),c,w,true)
func rect(x,y,w,h,c):
	draw_rect(Rect2(x,y,w,h),c)
func word(x,y,t,size,c=WHITE,font=null):
	draw_string(font if font else digital,Vector2(x,y),t,HORIZONTAL_ALIGNMENT_LEFT,-1,size,c)
func bolt(x,y,r):
	var v=Vector2(x,y)
	draw_circle(v,r+2,DARK,true,-1,true)
	draw_circle(v,r,STEEL,true,-1,true)
	draw_arc(v,r,3.4,5.9,13,WHITE,1.3,true)
	draw_circle(v,r*.49,SCREEN)
	draw_line(v-Vector2(r*.35,0),v+Vector2(r*.35,0),STEEL,1.4)
func mirror(s):
	var p=pts([265,419,318,377,454,366,469,381,442,443,401,456,312,450])
	draw_polyline(pts([202,454,259,431,298,424]),DARK,19,true)
	line([205,450,268,426,302,419],STEEL,4)
	draw_colored_polygon(p,RED)
	var edge=pts([272,418,322,383,452,374,461,383,436,438,398,448,316,442])
	draw_colored_polygon(edge,DARK)
	var glass=pts([284,416,325,389,447,380,453,386,430,433,395,441,321,436])
	var uv=PackedVector2Array()
	for v in glass:
		var u=(v.x-284)/169.
		uv.append(Vector2(1-u if s==1 else u,(v.y-380)/61.0))
	draw_colored_polygon(glass,Color("d9efff"),uv,views[1 if s>0 else 0].get_texture())
	line([284,416,325,389,447,380],Color("ffe7bd"),1.65)
	shape([326,390,370,386,337,438,320,436,310,429],Color("fffaff28"))
	line([318,377,454,366],Color("ff8b5d"),2)

func hand(s):
	var armor=s<0
	var color=Color("565266") if armor else Color("9f202c")
	line([63,540,244,553,386,574],DARK,42)
	line([67,529,245,543,386,567],STEEL,8)
	line([219,524,349,512,404,520],DARK,8)
	line([220,520,349,508,404,516],Color("b4adb0"),4)
	shape([187,525,265,522,267,592,204,589,177,566],Color("161825"))
	rect(214,536,32,14,RED)
	line([217,536,242,536],GOLD)
	for j in 12:
		line([270+j*9,537+j,264+j*9,585+j],Color("3a3b43"),3)
	shape([264,523,300,502,375,517,420,560,459,607,579,674,574,870,337,668,302,618,265,585,252,548],DARK)
	shape([309,517,363,524,411,566,379,610,333,596,293,576],Color("292934"))
	for i in 4:
		var x=260+i*27
		var y=516+abs(i-1)*6
		shape([x,y+9,x+9,y-4,x+27,y+1,x+24,y+41,x+13,y+49,x,y+40],Color("393846"))
		line([x+3,y+10,x+9,y,x+24,y+4],Color("817d80"),3)
		line([x,y+26,x+24,y+29],DARK,3)
	line([354,609,406,555],Color("5c5361"),6)
	shape([351,640,429,563,487,599,655,681,661,950,467,805],color)
	for j in 3:
		var x=356+j*37
		var y=632+j*33
		line([x,y,x+19,y-34,x+76,y-68,x+102,y-62],DARK,9)
		line([x+3,y-4,x+23,y-35,x+76,y-67,x+104,y-59],GOLD if armor else WHITE,3.6)
		if armor: bolt(x+32,y-21,5)
func _draw():
	var v=clampf(a.speed/250.0,0,1)
	var shift=Vector2(640+a.look.x*630,360+a.look.y*590+a.suspension*238+v*25)
	var tilt=-a.lean*0.37
	var scale_view=Vector2.ONE*(1.0-0.095*v)
	draw_set_transform(shift,tilt,scale_view)
	var rim=PackedVector2Array()
	for i in 85:
		var u=(i-42)/42.0
		rim.append(Vector2(348*u,48-297*pow(maxf(0,1-u*u),0.78)))
	draw_colored_polygon(rim,Color("25355324"))
	draw_polyline(rim,Color("0e101cdd"),4,true)
	draw_polyline(rim,Color("ccdbedaa"),1.7,true)
	draw_polyline(rim.slice(8,31),Color("ffede077"),3.0,true)
	shape([-331,33,-285,-72,-250,-110,-302,40],Color("d7efff19"))
	for s in [-1,1]:
		draw_set_transform(shift,tilt,scale_view*Vector2(s,1))
		shape([0,59,217,38,357,42,386,101,316,122,230,83,0,92],DARK)
		shape([240,52,350,47,373,88,336,83,304,65],RED)
		shape([0,266,246,263,390,399,436,600,0,600],RED)
		line([0,296,186,272,347,411],Color("eb5e3c"),8)
		line([156,281,247,310,369,444],WHITE,8)
		draw_set_transform(shift+Vector2(0,-374).rotated(tilt)*scale_view,tilt,scale_view*Vector2(s,1))
		mirror(s)
	draw_set_transform(shift,tilt,scale_view)
	shape([-228,119,-205,62,-143,9,-97,-5,158,1,207,38,218,130,154,207,-149,206],DARK)
	line([-212,84,-189,46,-139,12,-94,-1,155,5,197,35,210,94],STEEL,4)
	var center=Vector2(-87,100)
	for r in [94,89,85,79]:
		draw_circle(center,r,STEEL if r==89 else (Color("202330") if r==79 else DARK),true,-1,true)
	var gear=a.gear
	var rpm=0. if a.gearbox.stalled else .08+.91*a.speed/a.LIMIT[gear]
	if gear<6 and not a.gearbox.stalled:
		draw_arc(center,60,-3.76+4.84*(.08+.91*a.gearbox.GREEN),-3.76+4.84*(.08+.91*a.gearbox.END),32,Color("67ff8c"),6,true)
	for j in 49:
		var u=-3.76+4.84*j/48
		var d=Vector2(cos(u),sin(u))
		draw_line(center+d*63 if j%4==0 else center+d*70,center+d*76,HOTCOLOR() if j>=38 else WHITE,2.5 if j%4==0 else 1.15,true)
		if j%8==0: word(center.x+d.x*50-6,center.y+d.y*50+5,str(int(j/4)),14)
	var needle=Vector2.RIGHT.rotated(-3.76+4.84*rpm)
	draw_line(center-needle*14,center+needle*69,Color("ff4a24"),4,true)
	bolt(-87,100,9)
	word(-116,132,"×1000",12,WHITE,textface)
	rect(0,31,188,125,STEEL)
	rect(3,34,182,119,DARK)
	rect(10,40,168,106,SCREEN)
	word(19,63,"R   LIGAR" if a.gearbox.stalled else "MOTOR %d%%"%a.gearbox.health,15,GOLD,textface)
	word(19,116,"%03d"%int(maxf(a.speed,a.gearbox.reverse)*3.6),51,WHITE)
	word(114,111,"km/h",14)
	rect(143,49,26,29,Color("363544"))
	word(149,72,"R" if a.gearbox.reverse>0. else str(gear),20,Color("7dffce"))
	for i in 20: rect(18+i*7.65,128,6,7,GOLD if i<rpm*20 else Color("414451"))
	for i in 7:
		rect(-12+i*19,14,13,7,Color("6cf6bf") if i<rpm*7 else Color("383744"))
	var bar_tilt=tilt-a.handle*0.34
	var bar_pos=shift+Vector2(-a.handle*26,0)
	draw_set_transform(bar_pos,bar_tilt,scale_view)
	shape([-204,245,-137,192,136,192,203,246,171,287,52,248,-57,248,-172,286],DARK)
	line([-186,242,-127,200,126,200,189,245],STEEL,7)
	for s in [-1,1]:
		draw_set_transform(bar_pos+Vector2(0,-320).rotated(bar_tilt)*scale_view,bar_tilt,scale_view*Vector2(s,1))
		hand(s)
		bolt(144,545,29)
		bolt(144,545,14)
		bolt(193,575,7)
	draw_set_transform(bar_pos,bar_tilt,scale_view)
	bolt(0,232,23)
	shape([-104,276,103,276,134,404,-138,404],DARK)
	line([-110,375,-91,288,89,288,110,375],STEEL,5)
	word(-69,322,"NEON   //   01",16,GOLD,textface)
	draw_set_transform(Vector2.ZERO)

func HOTCOLOR():
	return Color("ff452b")
