extends Node2D
const INK=Color("0a0c1bf2")
const PAPER=Color("fff2d5")
const HOT=Color("ff563d")
const GOLD=Color("ffc356")
const CYAN=Color("50ffe1")
const GREY=Color("c1c8db")
var headline=SystemFont.new()
var regular=SystemFont.new()
var a
func _ready():
	a=get_parent()
	headline.font_names=PackedStringArray(["Impact","Anton","Arial Black","DejaVu Sans"])
	regular.font_names=PackedStringArray(["Bahnschrift","Segoe UI","DejaVu Sans"])
	regular.font_weight=600

func txt(x,y,msg,size,c=PAPER,w=-1,big=false):
	var font=headline if big else regular
	if w>0:
		var actual=font.get_string_size(msg,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
		if actual>w: size=int(size*w/actual)
	draw_string(font,Vector2(x,y),msg,HORIZONTAL_ALIGNMENT_CENTER if w>0 else HORIZONTAL_ALIGNMENT_LEFT,w,size,c)

func mid(y,msg,size,c=PAPER,big=false):
	txt(90,y,msg,size,c,1100,big)

func quad(x,y,w,h,c,skew=9):
	if w<=0: return
	draw_colored_polygon(PackedVector2Array([Vector2(x+skew,y),Vector2(x+w+skew,y),Vector2(x+w,y+h),Vector2(x,y+h)]),c)

func bar(x,y,w,h,ratio,c):
	quad(x,y,w,h,Color("343248"),3)
	quad(x,y,w*clampf(ratio,0,1),h,c,3)

func card(i):
	return Rect2(112+356*i,287,336,174)

func _draw():
	if not a: return
	match a.mode:
		a.OPEN:
			a.fight.hud(self)
		a.FLIP:
			quad(326,541,614,113,INK)
			mid(593,"QUEDA NA CURVA" if a.brake.scraped else "CAPOTAGEM",42,HOT,true)
			mid(629,"Inclinação extrema. Solte a direção antes de a barra encher." if a.brake.scraped else "Em alta, combine A ou D com Espaço para deslizar.",19)
		a.HOME:
			if a.showroom:
				quad(38,30,307,79,INK)
				txt(62,66,"02    /    AOI" if a.show_blue else "01    /    REN",31,CYAN if a.show_blue else HOT,-1,true)
				txt(62,93,"SOL   •   AZUL E MARFIM" if a.show_blue else "LEÃO   •   VERMELHO E OURO",16,PAPER)
				quad(304,643,662,47,INK)
				mid(674,"A / D    Girar       TAB    Piloto       V    Capacete       ESC    Voltar",19)
				return
			draw_colored_polygon(PackedVector2Array([Vector2.ZERO,Vector2(532,0),Vector2(391,720),Vector2(0,720)]),Color("0b0c1bf2"))
			quad(394,0,5,720,HOT,141)
			for i in 3: quad(60+i*20,77,13,20,HOT,7)
			txt(135,94,"VÉSPERA    /    05.1",19)
			draw_set_transform(Vector2(48,0),0,Vector2(0.96,1))
			txt(0,248,"JUSTA",153,PAPER,-1,true)
			txt(2,338,"DE NEON",94,HOT,-1,true)
			draw_set_transform(Vector2.ZERO)
			var modes=["ESPAÇO    /    JUSTA","L    /    REPRESA","U    /    CONFRONTO   •   CPU","P    /    2 JOGADORES"]
			for i in 4:
				var y=393+i*54
				quad(53,y,318,45,[GOLD,CYAN,PAPER,HOT][i],10)
				txt(57,y+31,modes[i],21,INK,311,true)
			txt(60,636,"H   Controles       G   Garagem",19)
			txt(60,678,"RECORDE     %06d"%a.best,15,CYAN)
		a.FREE:
			quad(23,23,263,58,INK)
			txt(47,50,"REPRESA    /    LIVRE",20,PAPER,-1,true)
			txt(47,70,"%.2f km    •    Volta %02d"%[a.rode/1000.0,a.circuit_lap],14,CYAN)
			if a.time<6 or a.speed<0.3:
				quad(357,23,556,42,INK)
				mid(51,"W   Acelerar    S   Ré    Q   Marcha    E   Frear    A / D   Virar    H   Ajuda",16)
			quad(20,89,268,37,INK)
			txt(37,114,"NPC  %02d    /    %d km/h    •    F2 – F5"%[a.trans.count,a.trans.pace],16,PAPER,241)
			if a.trans.info!="" or a.toast_t>0:
				quad(420,97,432,38,INK)
				mid(123,a.trans.info if a.trans.info!="" else a.toast,18,GOLD)
			gear_hint()
			if not a.cockpit:
				quad(994,589,248,103,INK,12)
				txt(1022,653,"%03d"%int(maxf(a.speed,a.gearbox.reverse)*3.6),55,PAPER,-1,true)
				txt(1122,652,"km/h",20,GOLD)
				bar(1022,669,190,6,a.speed/250.,CYAN)
			var poly=PackedVector2Array()
			var origin=Vector2(1167,115)
			for k in range(221):
				var p=a.track.sample(a.track.length*k/220.)
				poly.append(origin+Vector2(p.x,p.z)*.040)
			draw_polyline(poly,INK,9,true)
			draw_polyline(poly,PAPER,3,true)
			for npc in a.trans.riders:
				var pt=npc.node.position if npc.node.visible else a.track.sample(npc.s)
				draw_circle(origin+Vector2(pt.x,pt.z)*.040,2.9,HOT)
			var at=origin+Vector2(a.player.position.x,a.player.position.z)*.040
			draw_circle(at,8,INK)
			draw_circle(at,5.5,CYAN)
			draw_line(at,at+Vector2(-sin(a.heading),-cos(a.heading))*14,CYAN,3,true)
		a.HELP:
			if a.free_mode:
				draw_rect(Rect2(0,0,1280,720),Color("0b0e1ce8"))
				mid(95,"REPRESA    /    MODO LIVRE",47,GOLD,true)
				mid(160,"S dá ré ao parar   •   W acelera   •   Q sobe a marcha   •   E freia a frente   •   Espaço freia atrás",22)
				mid(213,"F2 / F3   Quantidade de motos     •     F4 / F5   Velocidade do trânsito",20,CYAN)
				mid(252,"T   Alternar chuva     •     R   Reposicionar     •     V   Capacete",19,CYAN)
				mid(295,"Acima de 300 km/h, use Espaço com A ou D para deslizar ao frear.",19,GREY)
				mid(353,"C troca a câmera     •     Alt + mouse olha em volta",20)
				mid(413,"B alterna o desfoque     •     M alterna o som",20)
				mid(530,"Q na faixa verde. Trocar cedo apaga o motor em 1ª ou causa desgaste. R religa.",18,CYAN)
				mid(478,"Esc pausa     •     Na pausa, R reinicia e Tab volta ao menu",19)
				mid(587,"H   /   VOLTAR",26,CYAN,true)
				return
			draw_rect(Rect2(0,0,1280,720),Color("090b19fa"))
			txt(89,88,"MANUAL DO PILOTO",48,GOLD,-1,true)
			txt(90,133,"Derrube o piloto ou destrua a moto. Mantenha o ataque para receber ajuda na mira.",22)
			var rows=[
				["W   Q   E   A / D   S","Acelere, suba a marcha, freie a dianteira e vire. S dá ré ao parar."],
				["MOUSE / SETAS","Mire no peito ou abaixe a lança para atacar a moto."],
				["CLIQUE ESQ. / J","Segure até o contato. Centro a 80 km/h ou mais dá crítico."],
				["CLIQUE DIR.","Apare com a lança logo antes do impacto para devolver dano."],
				["SHIFT","Segure para desacelerar o tempo. Consome 24 de energia/s."],
				["X  +  A ou D","A até 40 m, desvie e redirecione a lança. Custa 25."],
				["F","Segure na faixa central nos últimos 320 m a %d km/h ou mais. Custa 30."%a.fear_speed()],
				["C     ALT + MOUSE","Alterne a câmera. Segure Alt para olhar ao redor."],
				["ESC     M     B","Pause, alterne o som ou ligue e desligue o desfoque."]]
			for i in rows.size():
				var y=190+i*45
				txt(90,y,rows[i][0],18,CYAN)
				txt(365,y,rows[i][1],19)
			txt(90,578,"Q na faixa verde. Trocar cedo apaga o motor em 1ª ou causa desgaste. R religa.",18,GOLD)
			txt(90,608,"Espaço freia a traseira. Acima de 300 km/h, combine com A ou D. T alterna a chuva.",18,GREY)
			txt(90,668,"H   /   VOLTAR",24,GOLD,-1,true)
		a.LOOT:
			draw_rect(Rect2(0,0,1280,720),Color("0c0d1bec"))
			mid(139,"VITÓRIA    /    "+a.OPPONENTS[a.foe()]+" CAIU",19,CYAN)
			mid(215,"ESCOLHA UMA MELHORIA",58,PAPER,true)
			for i in 3:
				var r=card(i)
				var m=a.MODS[a.choices[i]]
				var hov=r.has_point(get_local_mouse_position())
				quad(r.position.x,r.position.y,330,174,Color("3e3342") if hov else Color("222339"))
				quad(r.position.x+9,r.position.y,330,4,GOLD if hov else CYAN,1)
				var x=r.position.x+23
				txt(x,333,str(i+1),24,GOLD,-1,true)
				txt(x,382,m[0].to_upper(),32,PAPER,-1,true)
				txt(x,424,m[1],17,GREY)
			mid(533,"Pressione 1, 2 ou 3  •  A melhoria dura até o fim desta tentativa.",18)
			mid(590,"Próximo adversário    /    "+a.OPPONENTS[a.order[a.stage+1]],20,GOLD)
		a.WON,a.LOST,a.PAUSE:
			draw_rect(Rect2(0,0,1280,720),Color("0b0e1cdb"))
			var paused=a.mode==a.PAUSE
			mid(212,"REPRESA    /    LIVRE" if a.free_mode else "VÉSPERA    /    05.1    /    %d DE 4 VITÓRIAS"%a.wins,21,CYAN)
			mid(327,"PAUSA" if paused else ("CAMPEÃO DA JUSTA" if a.mode==a.WON else "FIM DA TENTATIVA"),79,PAPER,true)
			mid(390,"%.2f km"%[a.rode/1000.0] if a.free_mode else "%06d PONTOS      /      RECORDE  %06d"%[a.score,a.best],21,GOLD)
			if a.free_mode and paused:
				mid(427,"F2 / F3     %02d motos        F4 / F5     %d km/h        T     %s"%[a.trans.count,a.trans.pace,"Chuva" if a.brake.wet else "Seco"],18,CYAN)
			mid(500,"ESPAÇO   /   CONTINUAR" if paused else "ESPAÇO   /   NOVA TENTATIVA",28,PAPER,true)
			mid(551,"H    Controles       R    Reiniciar       Tab    Menu inicial" if paused else "Esc    Menu inicial",17,GREY)
		_:
			combat()

func gear_hint():
	quad(28,473,186,36,INK)
	txt(43,497,"T   /   "+("CHUVA" if a.brake.wet else "PISTA SECA"),17,CYAN)
	if a.brake.danger:
		quad(405,437,464,69,INK)
		mid(470,"A / D + ESPAÇO AGORA",24,HOT,true)
		bar(433,483,415,8,a.brake.balance,HOT)
	elif a.brake.lean_risk>0.:
		var risk=a.brake.lean_risk
		var tint=GOLD.lerp(HOT,risk)
		quad(438,420,396,57,INK)
		mid(449,"ALIVIE A DIREÇÃO",21,tint,true)
		bar(464,458,352,7,risk,tint)
	elif a.brake.skid>.05:
		quad(30,409,158,48,INK)
		txt(66,443,"SLIDE",28,GOLD,-1,true)
	elif a.speed>83.3 and a.free_mode:
		quad(437,639,395,45,INK)
		mid(668,"A / D + ESPAÇO    /    SLIDE",19,GOLD,true)
	var x=994 if a.free_mode and not a.cockpit else 28
	var y=523 if not a.free_mode else (526 if not a.cockpit else 546)
	motor_strip(x,y,248,a.speed,a.gear,a.gearbox)

func motor_strip(x,y,w,v,g,box):
	var ratio=clampf(v/a.LIMIT[g],0.,1.)
	var green=Color("67ff8c")
	var ideal=box.perfect(v,g)
	var color=PAPER
	var msg="%dª   •   MOTOR %d%%"%[g,box.health]
	if box.retarding: msg="%dª   •   FREIO MOTOR"%g
	if box.display>0:
		msg=box.feedback
		color=HOT if msg.begins_with("TRANCO") else CYAN
	if ideal and box.wait<=0.:
		msg="%dª    Q   TROCA PERFEITA"%g
		color=green
	if box.reverse>0.:
		msg="RÉ    •    %d km/h"%roundi(box.reverse*3.6)
		color=GOLD
	if box.stalled:
		msg="MOTOR APAGOU  •  R LIGAR"
		color=HOT
		ratio=0.
	quad(x,y,w,53,INK)
	txt(x+7,y+24,msg,16,color,w-8,true)
	var length=w-26
	var left=x+14
	draw_rect(Rect2(left,y+33,length,10),Color("494958"))
	draw_rect(Rect2(left,y+33,length*ratio,10),GOLD)
	if g<6 and not box.stalled:
		draw_rect(Rect2(left+length*box.GREEN,y+32,length*(box.END-box.GREEN),12),green)
		draw_rect(Rect2(left+length*box.END,y+33,length*(1.-box.END),10),HOT)
	draw_rect(Rect2(left+length*ratio-3,y+29,6,18),INK)
	draw_rect(Rect2(left+length*ratio-1.5,y+28,3,19),PAPER)

func panel(x,name,hp,maximum,bike,c):
	quad(x,23,350,101,INK)
	txt(x+20,50,name,22,c,-1,true)
	for i in 2:
		var y=76+27*i
		var val=hp if i==0 else bike
		txt(x+18,y,"PILOTO" if i==0 else "MOTO",15,PAPER)
		bar(x+89,y-12,192,11,float(val)/(maximum if i==0 else 100),c if i==0 else GOLD)
		txt(x+294,y,"%03d"%val,16,PAPER)

func combat():
	panel(28,"VOCÊ",a.ps,a.max_ps,a.bike_hp,CYAN)
	panel(904,a.OPPONENTS[a.foe()],a.es,a.max_es,a.enemy_hp,HOT)
	quad(509,23,253,60,INK)
	mid(51,"DUELO  %d / 4"%[a.stage+1],23,PAPER,true)
	mid(73,"PASSAGEM  %02d"%a.lap,14,GREY)
	if a.mode==a.READY:
		quad(162,495,936,192,INK,24)
		mid(536,"CONTRA  "+a.OPPONENTS[a.foe()],30,GOLD,true)
		mid(571,"W   Acelerar    •    Q   Subir marcha    •    E   Freio dianteiro    •    A / D + Espaço   Slide    •    Clique esq.   Atacar",19)
		mid(603,"Shift desacelera   •   X redireciona   •   Segure F no centro   •   Clique direito apara   •   C troca a câmera",17,CYAN)
		mid(656,"ESPAÇO   /   PARTIR                     H   /   CONTROLES",24,PAPER,true)
		return
	if a.mode==a.PASS:
		quad(339,523,587,122,INK,17)
		mid(579,a.result,41,GOLD,true)
		mid(617,a.reply,17)
		return
	if a.slow:
		for i in 4:
			draw_rect(Rect2(i*4,i*4,1280-i*8,720-i*8),Color(0.15,1,0.87,0.42-i*0.1),false,4)
	gear_hint()
	var pos=a.camera.unproject_position(a.target())
	pos.x=clampf(pos.x,78,1202)
	pos.y=clampf(pos.y,210,536)
	var offset=a.error()
	if not a.swing and a.guard<=0:
		var rot=Basis.from_euler(Vector3(a.aim.y,a.aim.x,0))
		var tip=a.player.to_global(a.player.get_node("Lanca").position+rot*Vector3(0,0,-4.36))
		offset=Vector2(tip.x-a.target().x,a.target().y-tip.y)
	if a.distance<=205:
		var low=offset.y>.49
		if low:
			offset.y-=.87
			pos=a.camera.unproject_position(a.rival.to_global(Vector3(0,.66,0)))
			pos=pos.clamp(Vector2(78,210),Vector2(1202,536))
		var pip=pos+(offset*57).limit_length(128)
		var good=offset.length()<=.84 and absf(a.player.position.x-a.rival.position.x)<5.47
		var c=CYAN if good else PAPER
		if offset.length()<a.crit_radius() and a.speed>=22: c=GOLD
		draw_arc(pos,48,0,TAU,48,INK,5,true)
		draw_arc(pos,48,0,TAU,48,c,2,true)
		draw_arc(pos,a.crit_radius()*57,0,TAU,24,GOLD,1.5,true)
		draw_line(pos,pip,Color("ffffff70"),1.5,true)
		draw_circle(pip,7,INK)
		draw_circle(pip,4.6,HOT if not good else GOLD)
		quad(pos.x-71,pos.y-85,142,27,INK,6)
		txt(pos.x-71,pos.y-65,("MOTO" if low else "PILOTO")+"   %d m"%ceili(a.distance),16,PAPER,142)
	var state=("ATAQUE À MOTO" if a.enemy_strong else "ATAQUE RIVAL")
	if a.pressure>0:
		for i in 9:
			var phase=fposmod(a.real_time*2.3+i*.371,1.)
			for d in [-1,1]:
				var end=Vector2(640+d*(495.+165.*phase),60+74*i)
				draw_line(end.lerp(Vector2(640,340),.23),end,Color(1.,.15,.063,a.pressure*.42*phase),3.+phase*6.,true)
		bar(450,151,380,6,a.pressure,HOT)
	if a.fear: state="RIVAL EM PÂNICO"
	elif a.guard>0: state="PARRY ATIVO"
	elif a.distance<4.7+0.23*(a.speed+a.enemy_speed) and a.enemy_atk: state="CLIQUE DIREITO   /   APARAR"
	if a.distance>165 and not a.fear: state="APROXIMAÇÃO      %04d m"%ceili(a.distance)
	if not a.fear and a.distance<=320 and a.distance>58:
		state="SEGURE F   /   MANTENHA O CENTRO" if a.speed*3.6>=a.fear_speed() else "PRESSÃO   /   %d km/h"%a.fear_speed()
	if a.toast_t>0: state=a.toast
	if a.trans.info!="": state=a.trans.info
	quad(438,106,396,39,INK,8)
	mid(132,state,18,CYAN if a.fear or a.guard>0 else GOLD)
	quad(26,583,235,105,INK,13)
	txt(51,644,"%03d"%int(maxf(a.speed,a.gearbox.reverse)*3.6),53,PAPER,-1,true)
	txt(149,643,"km/h",19,GREY)
	bar(52,662,185,7,a.speed/250.,GOLD)
	quad(856,558,383,130,INK,16)
	txt(890,584,"ENERGIA   %d"%int(a.energy),15,CYAN)
	bar(888,594,328,7,a.energy/a.cap,CYAN)
	var cues=[["SHIFT","Tempo  24/s"],["X","Vetor  25"],["F","Pressão  30"]]
	var enabled=[a.energy>0,not a.dash_used and a.energy>=25 and a.distance<=40,not a.fear and a.energy>=30 and a.distance<=320 and a.player.position.x<=2.35 and a.speed*3.6>=a.fear_speed()]
	for i in 3:
		var x=887+i*114
		txt(x,634,cues[i][0],19,CYAN if enabled[i] else GREY,-1,true)
		txt(x,659,cues[i][1],16,PAPER if enabled[i] else GREY)
	quad(432,635,403,48,INK,10)
	var msg="SEGURE O CLIQUE ESQUERDO" if not a.swing else "LANÇA EM POSIÇÃO"
	if a.distance>165: msg="MIRE NO PILOTO OU NA MOTO"
	elif a.guard>0: msg="PARRY"
	elif a.slow: msg="TEMPO LENTO   /   "+msg
	mid(666,msg,18,CYAN if a.swing else PAPER)

