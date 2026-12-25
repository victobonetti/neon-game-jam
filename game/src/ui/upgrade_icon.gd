class_name UpgradeIcon
extends Control
## O desenho de cada melhoria (ADR-101): um sinal por tipo de efeito, em traços simples e nítido em
## qualquer tamanho. As de skill usam o desenho da própria skill (SkillIcon).

## Sinal → melhorias que o usam. Melhoria nova entra numa destas listas (há teste).
const GLYPHS := {
	&"golpe": [&"serrilhada", &"pregos", &"plasma", &"fio_nada", &"canhao", &"corte_duplo", &"cavalaria", &"primeiro_sangue", &"contragolpe", &"mao_pesada", &"montante", &"presa_facil", &"nucleo_guerra"],
	&"mira": [&"tiro_testa", &"quebra_elmo", &"tungstenio", &"estrangulador", &"disco_leve", &"teleguiado", &"bomba_viva", &"ponto_fraco", &"balote", &"haste_longa", &"faro", &"trilho_longo"],
	&"balas": [&"pente", &"tambor", &"cinto", &"chumbo_grosso", &"quatro_canos", &"ultima_bala", &"tiro_duplo", &"calibre", &"polvora", &"atravessa", &"tiro_unico", &"cano_serrado", &"fuzil", &"bala_pesada", &"empala", &"dupla"],
	&"recarga": [&"recarga", &"saque", &"maos", &"malabarista", &"carregador", &"troca_rapida", &"descartavel", &"eco", &"segunda_dose", &"rearme", &"pavio_curto"],
	&"alcance": [&"ponta_ima", &"lamina_longa", &"abismo", &"onda", &"jato_largo", &"onda_larga", &"cabo_longo", &"magnesio"],
	&"ritmo": [&"gatilho_leve", &"giro", &"lamina", &"madeira", &"nucleo", &"motor", &"nitro", &"largada", &"gravidade", &"rajada", &"taco_oco", &"bailarina", &"machadinha", &"picotador", &"peso_pena", &"corda_tensa", &"repeticao", &"fogo_cerrado"],
	&"fogo": [&"incendiaria", &"cartucho_fogo", &"mistura", &"brasa", &"napalm", &"terra_arrasada", &"inverno", &"tanque", &"moedor", &"fenix", &"dragao", &"combustao", &"macarico", &"trilha"],
	&"explosao": [&"explosiva", &"ogiva", &"carga_oca", &"cacho", &"mirv", &"cratera", &"uranio", &"reacao", &"estilhaco", &"granadas", &"tatica", &"estouro", &"ponta_viva", &"rancor", &"estrondo"],
	&"vida": [&"couraca", &"remendo", &"kit", &"folego", &"ladrao_luz", &"vampiro", &"sobrevivente", &"adrenalina", &"coracao_aco", &"reforco", &"sugador", &"elo_vital"],
	&"escudo": [&"reflexo", &"aura_longa", &"placas", &"reflexo_total", &"colete", &"amianto", &"fortaleza", &"botas", &"luz_densa", &"temperado", &"muralha", &"espelho", &"casco_duro"],
	&"moto": [&"chassi", &"pneus", &"parachoque", &"ferro_velho", &"tanque_guerra", &"lastro"],
	&"raio": [&"celula", &"bateria", &"faminto", &"celula_fria", &"eletrica", &"gelo", &"descarga", &"bateria_extra", &"curto"],
	&"caveira": [&"executor", &"nocaute", &"caca_chefes", &"frenesi", &"assombracao", &"cercado", &"cacador"],
	&"espinhos": [&"espinhos", &"perfurante", &"fenda", &"chifres", &"ponta_dura", &"arpeu"],
	&"impacto": [&"coice_mula", &"homerun", &"tungtung", &"braco", &"titanio", &"ariete", &"embalo", &"tacada", &"braco_arena", &"demolidor", &"broquel"],
	&"vazio": [&"fome", &"horizonte", &"colapso", &"buraco_negro", &"antimateria"],
	&"ricochete": [&"ricochete", &"tabela", &"disparo_ar", &"lancador"],
	&"ima": [&"ima", &"poco"],
	&"caixa": [&"porta_foguetes", &"paiol", &"intendente", &"pilhagem", &"bolsa", &"doca"],
	&"pacto": [&"pacto"],
	&"tempo": [&"ampulheta", &"tempo_roubado", &"senhor_tempo", &"tempo_picado"],
	&"fantasma": [&"vulto", &"mundo_pesado"],
}

var id: StringName
var color := Color.WHITE


static func make(upgrade: StringName, ink: Color, side: float) -> UpgradeIcon:
	var icon := UpgradeIcon.new()
	icon.id = upgrade
	icon.color = ink
	icon.custom_minimum_size = Vector2(side, side)
	icon.size = icon.custom_minimum_size
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon


static func glyph_of(upgrade: StringName) -> StringName:
	for glyph: StringName in GLYPHS:
		if (GLYPHS[glyph] as Array).has(upgrade):
			return glyph
	return &""


func _draw() -> void:
	badge(self, glyph_of(id), size * 0.5, minf(size.x, size.y) * 0.5, color)


## O sinal dentro de um hexágono escuro com a borda acesa.
static func badge(on: CanvasItem, glyph: StringName, c: Vector2, r: float, ink: Color) -> void:
	var hex := PackedVector2Array()
	for k in 7:
		hex.append(c + Vector2.from_angle(PI / 6.0 + TAU * k / 6.0) * r * 0.96)
	on.draw_colored_polygon(hex.slice(0, 6), Color(TitleFrame.PANEL.lerp(ink, 0.14), 0.94))
	on.draw_polyline(hex, ink, maxf(1.0, r * 0.07), true)
	paint(on, glyph, c, r * 0.56, ink)


static func paint(on: CanvasItem, glyph: StringName, c: Vector2, r: float, ink: Color) -> void:
	var w := maxf(1.0, r * 0.17)
	var dark := TitleFrame.PANEL
	match glyph:
		&"golpe":  # lâmina em diagonal com o corte
			_poly(on, c, r, [-0.55, 0.35, 0.75, -0.95, 0.95, -0.75, -0.35, 0.55], ink)
			_line(on, c, r, [-0.75, 0.05, -0.05, 0.75], ink, w)
			_line(on, c, r, [-0.5, 0.5, -0.9, 0.9], ink, w * 1.3)
		&"mira":
			on.draw_arc(c, r * 0.66, 0, TAU, 28, ink, w, true)
			on.draw_circle(c, r * 0.16, ink)
			for k in 4:
				var d := Vector2.from_angle(TAU * k / 4.0)
				on.draw_line(c + d * r * 0.42, c + d * r, ink, w)
		&"balas":
			for k in 3:
				var x := -0.66 + k * 0.66
				_poly(on, c, r, [x - 0.22, 0.85, x - 0.22, -0.3, x - 0.12, -0.7, x, -0.9, x + 0.12, -0.7, x + 0.22, -0.3, x + 0.22, 0.85], ink)
				_line(on, c, r, [x - 0.24, 0.45, x + 0.24, 0.45], dark, w * 0.6)
		&"recarga":
			on.draw_arc(c, r * 0.7, -0.5, 4.2, 24, ink, w * 1.2, true)
			_poly(on, c, r, [0.25, -0.42, 0.98, -0.5, 0.75, 0.15], ink)
		&"alcance":
			_line(on, c, r, [-0.95, 0.0, 0.6, 0.0], ink, w)
			_poly(on, c, r, [0.4, -0.42, 1.0, 0.0, 0.4, 0.42], ink)
			for x: float in [-0.95, -0.5, -0.05]:
				_line(on, c, r, [x, -0.32, x, 0.32], ink, w * 0.7)
		&"ritmo":
			for x: float in [-0.85, -0.25, 0.35]:
				_poly(on, c, r, [x, -0.7, x + 0.24, -0.7, x + 0.62, 0.0, x + 0.24, 0.7, x, 0.7, x + 0.36, 0.0], ink)
		&"fogo":
			_poly(on, c, r, [0.05, -1.0, 0.42, -0.45, 0.62, -0.62, 0.8, 0.1, 0.6, 0.65, 0.0, 0.95, -0.6, 0.65, -0.78, 0.1, -0.5, -0.4, -0.28, -0.1], ink)
			_poly(on, c, r, [0.05, -0.05, 0.34, 0.35, 0.2, 0.72, -0.2, 0.72, -0.32, 0.38], dark)
		&"explosao":
			var star := PackedVector2Array()
			for k in 18:
				star.append(c + Vector2.from_angle(TAU * k / 18.0 - PI * 0.5) * r * (1.0 if k % 4 == 0 else (0.8 if k % 2 == 0 else 0.46)))
			on.draw_colored_polygon(star, ink)
			on.draw_circle(c, r * 0.22, dark)
		&"vida":
			_poly(on, c, r, [-0.28, -0.85, 0.28, -0.85, 0.28, -0.28, 0.85, -0.28, 0.85, 0.28, 0.28, 0.28, 0.28, 0.85, -0.28, 0.85, -0.28, 0.28, -0.85, 0.28, -0.85, -0.28, -0.28, -0.28], ink)
		&"escudo":
			_poly(on, c, r, [0.0, -0.95, 0.78, -0.65, 0.7, 0.2, 0.0, 0.95, -0.7, 0.2, -0.78, -0.65], ink)
			_poly(on, c, r, [0.0, -0.6, 0.0, 0.52, -0.42, 0.06, -0.48, -0.42], dark)
		&"moto":  # duas rodas e o quadro
			for x: float in [-0.6, 0.6]:
				on.draw_arc(c + Vector2(x, 0.35) * r, r * 0.34, 0, TAU, 20, ink, w, true)
			_poly(on, c, r, [-0.7, -0.2, -0.1, -0.28, 0.3, -0.5, 0.52, -0.1, 0.1, 0.3, -0.35, 0.22], ink)
			_line(on, c, r, [0.6, 0.35, 0.28, -0.65, 0.02, -0.7], ink, w)
		&"raio":
			_poly(on, c, r, [0.3, -1.0, -0.6, 0.12, -0.08, 0.12, -0.3, 1.0, 0.6, -0.22, 0.08, -0.22], ink)
		&"caveira":
			on.draw_circle(c + Vector2(0, -0.2) * r, r * 0.68, ink)
			_poly(on, c, r, [-0.36, 0.3, 0.36, 0.3, 0.32, 0.9, -0.32, 0.9], ink)
			for x: float in [-0.28, 0.28]:
				on.draw_circle(c + Vector2(x, -0.15) * r, r * 0.19, dark)
			for x: float in [-0.12, 0.12]:
				_line(on, c, r, [x, 0.55, x, 0.9], dark, w * 0.6)
		&"espinhos":
			for k in 8:
				var d := Vector2.from_angle(TAU * k / 8.0 + PI / 8.0)
				var n := d.orthogonal() * r * 0.2
				on.draw_colored_polygon(PackedVector2Array([c + d * r, c + d * r * 0.42 + n, c + d * r * 0.42 - n]), ink)
			on.draw_arc(c, r * 0.38, 0, TAU, 20, ink, w, true)
		&"impacto":  # punho/taco e as linhas da pancada
			_poly(on, c, r, [-0.95, -0.35, -0.05, -0.5, 0.2, 0.0, -0.05, 0.5, -0.95, 0.35], ink)
			for y: float in [-0.75, 0.0, 0.75]:
				_line(on, c, r, [0.42, y * 0.55, 0.98, y], ink, w)
		&"vazio":
			for k in 3:
				var a := TAU * k / 3.0
				on.draw_arc(c + Vector2.from_angle(a) * r * 0.2, r * 0.68, a, a + 2.3, 14, ink, w * 1.1, true)
			on.draw_circle(c, r * 0.24, ink)
		&"ricochete":
			_line(on, c, r, [-0.95, 0.7, -0.3, -0.6, 0.25, 0.45, 0.75, -0.5], ink, w)
			_poly(on, c, r, [0.42, -0.5, 0.9, -0.95, 0.98, -0.28], ink)
		&"ima":
			on.draw_arc(c + Vector2(0, 0.15) * r, r * 0.6, 0, PI, 18, ink, w * 2.2)
			for x: float in [-0.6, 0.6]:
				_line(on, c, r, [x, 0.17, x, -0.35], ink, w * 2.2)
				_line(on, c, r, [x, -0.55, x, -0.9], ink, w * 2.2)
		&"caixa":
			_poly(on, c, r, [-0.85, -0.3, 0.85, -0.3, 0.85, 0.8, -0.85, 0.8], ink)
			_poly(on, c, r, [-0.7, -0.8, 0.7, -0.8, 0.9, -0.42, -0.9, -0.42], ink)
			_poly(on, c, r, [-0.18, -0.05, 0.18, -0.05, 0.18, 0.35, -0.18, 0.35], dark)
		&"pacto":  # losango partido: dá e tira
			_poly(on, c, r, [-0.08, -0.95, -0.08, 0.95, -0.8, 0.0], ink)
			on.draw_polyline(PackedVector2Array([c + Vector2(0.12, -0.9) * r, c + Vector2(0.8, 0) * r, c + Vector2(0.12, 0.9) * r, c + Vector2(0.12, -0.9) * r]), ink, w * 0.8)
		&"tempo":
			SkillIcon.paint(on, SkillCatalog.TEMPO, c, r, ink)
		&"fantasma":
			SkillIcon.paint(on, SkillCatalog.FANTASMA, c, r, ink)


static func _points(c: Vector2, r: float, flat: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in range(0, flat.size(), 2):
		out.append(c + Vector2(flat[k], flat[k + 1]) * r)
	return out


static func _poly(on: CanvasItem, c: Vector2, r: float, flat: Array, ink: Color) -> void:
	on.draw_colored_polygon(_points(c, r, flat), ink)


static func _line(on: CanvasItem, c: Vector2, r: float, flat: Array, ink: Color, w: float) -> void:
	on.draw_polyline(_points(c, r, flat), ink, w, true)
