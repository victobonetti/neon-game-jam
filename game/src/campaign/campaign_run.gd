class_name CampaignRun
extends RefCounted
## Uma corrida do modo ROGUELIKE (ADR-64; substitui as 8 lutas fixas da campanha do ADR-45):
## 20 lutas GERADAS a cada corrida, 4 por mapa (`MAP_ORDER`, ADR-170). A 4ª de cada mapa é sempre um chefe: sorteado nos
## dois primeiros atos (`DRAWN`), certo nos outros (`FIXED`). Entre as lutas o
## jogador escolhe 1 de 3 cartas (duas melhorias e uma arma, ADR-73) e recupera parte da vida.
## Cair encerra a corrida. O estado vive aqui (estático) e atravessa as trocas de cena.

const BASE_HEALTH := 120.0  ## ADR-184: era 100
const RIVAL_LIFE := 1.2  ## os pilotos rivais subiram junto; os chefes, não
const HEAL_RIDER := 30.0  ## cura entre lutas (como no legado)
const HEAL_MACHINE := 25.0
const BOSS_HEAL := 50.0  ## depois de um chefe

const LEVEL_COUNT := 20
const PER_MAP := 4  ## lutas por mapa; a última de cada mapa é o chefe
const MAX_RIVALS := 3
## Vida dos rivais por luta (ADR-65): sobe ao longo da corrida. O primeiro chefe vem enfraquecido
## (×0,75) e o segundo reforçado (×1,3), seja ele a Rainha ou o Aríete.
const HEALTH_SCALE := [0.8, 0.85, 0.95, 0.75, 1.0, 1.1, 1.2, 1.3, 1.25, 1.35, 1.45, 1.0, 1.4, 1.5, 1.55, 1.2, 1.5, 1.6, 1.7, 1.75]
## Dano dos chefes por luta (ADR-65): o primeiro bate menos, o segundo mais.
const BOSS_DAMAGE_SCALE := {3: 0.85, 7: 1.15, 11: 1.0, 15: 1.0, 19: 1.0}

## Mapas (ADR-50, ADR-67, ADR-103, ADR-170): lutas 1–4 no Anel, 5–8 na Serra, 9–12 no Brejo, 13–16 na LINHA ZERO e
## 17–20 no Universo Torcido.
const MAPS := {&"anel": "O ANEL", &"serra": "A SERRA", &"brejo": "O BREJO", &"torcido": "UNIVERSO TORCIDO", &"metro": "LINHA ZERO"}
const MAP_ORDER: Array[StringName] = [&"anel", &"serra", &"brejo", &"metro", &"torcido"]

## Códigos de luta (ADR-47, revisado pelo ADR-64): a palavra diz a luta; o número, a semente
## da corrida (o mesmo código gera as mesmas lutas). "CHIFRE-1234" = luta 4 da corrida 1234.
const CODES: Array[String] = ["NEON", "FAISCA", "MURALHA", "CHIFRE", "GATILHO", "CICATRIZ", "CROMO", "COROA", "BREJO", "AURORA", "FAROL", "SUCATA",
	"TRILHO", "VAGAO", "BUEIRO", "PICADEIRO", "VERTIGEM", "ABISMO", "ECLIPSE", "ZENITE"]

## Chefes: nome, dica e a fala da segunda fase ficam aqui; o que eles fazem, em campaign_session.
const BOSSES := {
	&"ariete": {"name": "O ARÍETE", "hint": "Blindado. Apare a carga para abrir a guarda."},
	&"rainha": {"name": "A RAINHA", "hint": "Ela apara quase tudo. Na metade, saca a pistola."},
	## Chefe do 3º ato (ADR-68).
	&"blindado": {"name": "O BLINDADO", "hint": "Saia dos círculos e da linha da turbina. Quebre as três partes dele."},
	## Dos dois primeiros atos (ADR-169).
	&"antipoda": {"name": "O ANTÍPODA", "hint": "O machado vai e volta, e ele puxa você. Apare para ele cambalear."},
	## Chefe do 4º ato (ADR-170): não é um, são os seis de `GANG`.
	&"palhacos": {"name": "OS SEM GRAÇA", "hint": "São seis, três de cada vez. Apare o bastão deles. Derrube todos; o trem também serve."},
	## Chefe final (ADR-168): só na última luta.
	&"avesso": {"name": "O AVESSO", "hint": "O rasgo vermelho mostra onde ele vai sair. Apare: ele cai sem guarda."},
	## Luta igual a um lacaio, com o bastão (ADR-71). Era raro; hoje é sorteado como os outros (ADR-169).
	&"sahur": {"name": "TUNG TUNG TUNG SAHUR", "hint": "Tung tung tung. Ele bate com o bastão pela esquerda: apare na hora."},
}
const DRAWN: Array[StringName] = [&"ariete", &"rainha", &"antipoda", &"sahur"]  ## chefes dos atos 1 e 2, sorteados
const FIXED: Array[StringName] = [&"blindado", &"palhacos", &"avesso"]  ## do 3º ato em diante

## A gangue de palhaços punk ciborgues (ADR-170), na ordem em que entram; `GANG_AT_ONCE` na pista de cada vez.
## Todos levam o bastão; dois também atiram, de longe, e dois deixam rastro de fogo.
const GANG: Array[StringName] = [&"palhaco_bastao", &"palhaco_pistola", &"palhaco_fogo", &"palhaco_escopeta", &"palhaco_bastao", &"palhaco_fogo"]
const GANG_AT_ONCE := 3

## Quanto cada rival "custa" no orçamento de uma luta, de que luta em diante pode aparecer e a
## dica que ele dá na abertura (a do rival mais caro da luta).
const POOL := {
	&"novato": {"cost": 1, "from": 0, "until": 2, "hint": "Baixe a lança no clique e acerte o rival."},
	&"lacaio": {"cost": 1, "from": 0, "until": 19, "hint": "Fracos, mas em bando. Aparar: {parry}."},
	&"comum": {"cost": 2, "from": 1, "until": 19, "hint": "Eles atacam de volta. Aparar: {parry}."},
	&"muralha": {"cost": 3, "from": 2, "until": 19, "hint": "A Muralha apara bem: finte e mude a altura."},
	&"pistoleiro": {"cost": 3, "from": 2, "until": 19, "hint": "Mira vermelha fechando = tiro em você. Corte de lado ou apare."},
	&"veterano": {"cost": 3, "from": 4, "until": 19, "hint": "Veteranos fintam: espere a lança baixar antes de aparar."},
	&"incendiario": {"cost": 4, "from": 4, "until": 19, "hint": "O Incendiário fecha a linha com fogo: desvie do rastro."},
	&"espadachim": {"cost": 4, "from": 4, "until": 19, "hint": "Espadachim: golpe enorme pela esquerda. Apare na hora do corte."},
	&"elite": {"cost": 5, "from": 5, "until": 19, "hint": "Campeão: lê suas aparadas. Varie a altura."},
	&"elite_atirador": {"cost": 6, "from": 6, "until": 19, "hint": "Campeão atirador: corte de lado quando a mira fechar."},
}
## Orçamento de cada luta comum (índice da luta). A última de cada mapa é o chefe.
const BUDGET := [2, 4, 6, 0, 7, 9, 11, 0, 12, 14, 16, 0, 14, 15, 17, 0, 16, 17, 18, 0]
## Cartas de cada rodada (ADR-73): 2 melhorias + 1 arma. A raridade é a mesma nas duas
## melhorias e sai destes pesos [PRATA, OURO, PRISMÁTICA], por ato; depois de chefe, a última linha.
const HEAVY_LEVEL := 6  ## índice da luta: vencida a 7ª, escolhe-se a pesada e a estreia é no 2º chefe
const CARDS := 3
const TIER_WEIGHTS := [[70.0, 27.0, 3.0], [46.0, 42.0, 12.0], [29.0, 49.0, 22.0], [19.0, 49.0, 32.0], [12.0, 48.0, 40.0]]
const BOSS_TIER_WEIGHTS := [0.0, 60.0, 40.0]
## Nomes das lutas comuns, sorteados sem repetir.
const NAMES := ["AQUECIMENTO", "DUPLA", "ESCUDEIROS", "PÓLVORA", "VETERANOS", "ELITE", "BECO SEM SAÍDA", "FAÍSCAS",
	"NEBLINA", "CROMO E OSSO", "MATILHA", "CONTRAMÃO", "LUZ BAIXA", "ÚLTIMA VOLTA", "FERRUGEM", "CURTO-CIRCUITO",
	"LAMA", "VAGA-LUMES", "RAIZ PODRE", "NÉVOA VERDE", "FAROL BAIXO", "CHARCO", "ÚLTIMO TREM", "TERCEIRO TRILHO", "VÃO DA PLATAFORMA"]

## Perfis de rival: vida, dano e cérebro (pesos de plano, leitura, finta, tempo da aura).
const RIVALS := {
	&"novato": {"health": 60.0, "dmg": 0.7, "read": 0.1, "feint": 0.0, "line": 0.6, "cruise": 0.7,
		"weights": {"chest": 0.55, "helmet": 0.05, "early": 0.2, "shield": 0.1, "none": 0.1}},
	&"comum": {"health": 80.0, "dmg": 0.9, "read": 0.4, "feint": 0.15, "line": 0.4, "cruise": 0.8},
	&"muralha": {"health": 90.0, "dmg": 0.8, "read": 0.9, "feint": 0.1, "line": 0.3, "cruise": 0.75,
		"shield_timing": Vector2(0.05, 0.3), "weights": {"chest": 0.3, "helmet": 0.05, "early": 0.0, "shield": 0.6, "none": 0.05}},
	&"veterano": {"health": 100.0, "dmg": 1.0, "read": 0.6, "feint": 0.45, "line": 0.25, "cruise": 0.85},
	&"elite": {"health": 130.0, "dmg": 1.25, "read": 0.8, "feint": 0.4, "line": 0.15, "cruise": 0.9,
		"shield_timing": Vector2(0.05, 0.35), "weights": {"chest": 0.35, "helmet": 0.3, "early": 0.0, "shield": 0.3, "none": 0.05}},
	&"pistoleiro": {"health": 70.0, "dmg": 0.9, "read": 0.3, "feint": 0.1, "line": 0.4, "cruise": 0.8,
		"gun": {"spread": 3.0, "lead": 0.6, "telegraph": 1.0}},
	&"elite_atirador": {"health": 120.0, "dmg": 1.2, "read": 0.7, "feint": 0.35, "line": 0.2, "cruise": 0.9,
		"gun": {"spread": 1.8, "lead": 0.85, "telegraph": 0.85}},
	&"incendiario": {"health": 95.0, "dmg": 0.95, "read": 0.45, "feint": 0.25, "line": 0.3, "cruise": 0.85, "fire": 0.75},
	&"espadachim": {"health": 95.0, "dmg": 1.0, "read": 0.5, "feint": 0.3, "line": 0.25, "cruise": 0.85, "sword": 0.6},
	&"lacaio": {"health": 50.0, "dmg": 0.7, "read": 0.2, "feint": 0.1, "line": 0.5, "cruise": 0.8},
	## Cérebro de lacaio, mais vida (é chefe) e o bastão no lugar da lança (mecânica da espada).
	&"sahur": {"health": 170.0, "dmg": 0.8, "read": 0.2, "feint": 0.1, "line": 0.5, "cruise": 0.8, "sword": 0.9},
	&"ariete": {"health": 240.0, "dmg": 1.5, "armor": 0.5, "read": 0.25, "feint": 0.0, "line": 0.2, "cruise": 0.9,
		"weights": {"chest": 0.65, "helmet": 0.0, "early": 0.3, "shield": 0.0, "none": 0.05}},
	&"blindado": {"health": 520.0, "dmg": 1.25, "armor": 1.0, "read": 0.0, "feint": 0.0, "line": 0.0, "cruise": 1.0, "truck": true,
		"weights": {"chest": 1.0, "helmet": 0.0, "early": 0.0, "shield": 0.0, "none": 0.0}},
	## Sem lança: nunca apara. Os números do machado e dos truques estão em `robot_boss.gd`.
	&"antipoda": {"health": 290.0, "dmg": 0.42, "read": 0.0, "feint": 0.0, "line": 0.2, "cruise": 1.0, "sword": 1.0,
		"weights": {"chest": 1.0, "helmet": 0.0, "early": 0.0, "shield": 0.0, "none": 0.0}},
	## O reflexo: os números da lâmina, dos tiros e do mergulho estão em `avesso_boss.gd`.
	&"avesso": {"health": 300.0, "dmg": 0.85, "read": 0.0, "feint": 0.0, "line": 0.1, "cruise": 1.0, "sword": 1.0,
		"weights": {"chest": 0.6, "helmet": 0.4, "early": 0.0, "shield": 0.0, "none": 0.0}},
	&"palhaco_bastao": {"health": 85.0, "dmg": 0.8, "read": 0.35, "feint": 0.2, "line": 0.25, "cruise": 0.95, "sword": 0.9, "bat": true},
	&"palhaco_fogo": {"health": 85.0, "dmg": 0.8, "read": 0.35, "feint": 0.2, "line": 0.25, "cruise": 0.95, "sword": 0.85, "bat": true, "fire": 0.8},
	&"palhaco_pistola": {"health": 75.0, "dmg": 0.8, "read": 0.35, "feint": 0.2, "line": 0.25, "cruise": 0.92, "sword": 0.8, "bat": true,
		"gun": {"spread": 2.2, "lead": 0.75, "telegraph": 0.95}},
	&"palhaco_escopeta": {"health": 80.0, "dmg": 0.8, "read": 0.35, "feint": 0.2, "line": 0.25, "cruise": 0.95, "sword": 0.8, "bat": true,
		"gun": {"kind": WeaponCatalog.SHOTGUN, "spread": 2.0, "lead": 0.8, "telegraph": 0.75}},
	&"rainha": {"health": 200.0, "dmg": 1.3, "read": 0.95, "feint": 0.55, "line": 0.12, "cruise": 0.9,
		"shield_timing": Vector2(0.04, 0.16), "weights": {"chest": 0.25, "helmet": 0.4, "early": 0.0, "shield": 0.3, "none": 0.05}},
}

enum Want { WEAPON, SELF, ANY }  ## carta de arma equipada; de skill, piloto ou moto; qualquer uma
## Assunto de uma mão (ADR-154): a primária, a secundária ou a pesada (`WeaponCatalog.CATEGORIES`), ou um destes.
const ARMS := &"arma"  ## uma carta de cada arma do coldre
const GENERAL := &"geral"  ## piloto, moto e skill
const CHOICE := &"escolha"  ## qual vai ser a pesada
const SKILL_CARD_CHANCE := 0.35  ## a carta que não é de arma sair da skill escolhida (ADR-97)

static var current: CampaignRun


## Multiplicador da vida dos rivais na luta `index` (ADR-65).
static func health_scale(index: int) -> float:
	return HEALTH_SCALE[clampi(index, 0, HEALTH_SCALE.size() - 1)]


static func map_of(index: int) -> StringName:
	return MAP_ORDER[clampi(index / PER_MAP, 0, MAP_ORDER.size() - 1)]

var skill := SkillCatalog.TEMPO  ## escolhida antes da partida (ADR-97)
var bike := BikeCatalog.LEAO  ## a moto, também de antes da partida (ADR-189)
var level := 0  ## índice em `levels`
var seed_value := 0  ## semente das lutas (0–9999): vai no código de cada luta
var levels: Array[Dictionary] = []  ## as 20 lutas geradas desta corrida
var rider := BASE_HEALTH
var machine := BASE_HEALTH
var taken: Array[StringName] = []
## Armas nos coldres, uma por categoria. A primária e a secundária são escolhidas antes de começar (`start_as`).
var weapons: Array[StringName] = [WeaponCatalog.LANCE]
## Cartas da rodada atual e quais já foram trocadas (cada carta troca uma vez, como no TFT).
var cards: Array[Dictionary] = []
var rerolled: Array[bool] = []
var hands: Array[StringName] = []  ## assunto da mão na mesa e das que ainda vêm nesta rodada
var hands_total := 0
var weapon_cap := 0  ## máximo de cartas por arma; 0 = sem limite
var shown: Array[StringName] = []  ## tudo que esta mão já mostrou: carta trocada não volta em outro lugar (ADR-141)
var dealt := 0.0  ## dano total causado na corrida
var stats := {
	"max_rider": BASE_HEALTH, "max_machine": BASE_HEALTH, "dmg_out": 1.0, "dmg_bonus": 0.0, "dmg_in": 1.0,
	"in_bullet": 1.0, "in_fire": 1.0, "in_blast": 1.0, "in_collision": 1.0, "unseat": 1.0,
	"parry_bonus": 0.0, "cooldown_scale": 1.0, "shield_bonus": 0.0, "skill_cost": 1.0, "skill_recharge": 1.0, "thorns": 0.0,
	"counter_time": 0.0, "skill_refill": 0.0, "adrenaline": false, "titanium": false, "heal_bonus": 0.0,
}
var rng := RandomNumberGenerator.new()
var banned: Array[StringName] = []  ## melhorias fora do sorteio (PvP, ADR-77)
var banned_weapons: Array[StringName] = []  ## armas fora das cartas (regras da sala, ADR-104)


## A classe, as armas e a moto da partida. As armas valem até o fim; só a pesada vem depois (ADR-140).
func start_as(id: StringName, kit: Array = [], p_bike: StringName = BikeCatalog.LEAO) -> void:
	skill = SkillCatalog.clean(id)
	weapons = SkillCatalog.clean_kit(skill, kit, banned_weapons)
	bike = BikeCatalog.clean(p_bike)
	BikeCatalog.toughen(stats, bike)
	rider = stats.max_rider
	machine = stats.max_machine


## Os números de quem começa este modo, sem moto nem melhorias.
func fresh_stats() -> Dictionary:
	return CampaignRun.new().stats


static func start(p_seed: int = -1) -> CampaignRun:
	current = CampaignRun.new()
	current.start_as(SkillCatalog.chosen, SkillCatalog.kit_of(SkillCatalog.chosen), BikeCatalog.chosen)
	current.rng.randomize()
	current.seed_value = p_seed if p_seed >= 0 else current.rng.randi() % 10000
	current.levels = generate(current.seed_value)
	return current


## As 20 lutas de uma corrida, a partir da semente: sempre as mesmas para a mesma semente.
static func generate(p_seed: int) -> Array[Dictionary]:
	var r := RandomNumberGenerator.new()
	r.seed = hash(p_seed)
	var bosses := pick_bosses(r)
	var names: Array = NAMES.duplicate()
	var out: Array[Dictionary] = []
	for i in LEVEL_COUNT:
		var data := {"code": "%s-%d" % [CODES[i], p_seed], "map": map_of(i)}
		if i % PER_MAP == PER_MAP - 1:
			var boss: StringName = bosses[i / PER_MAP]
			data.boss = boss
			data.rivals = [] as Array[StringName]
			data.name = BOSSES[boss].name
			data.hint = BOSSES[boss].hint
			data.dmg_scale = BOSS_DAMAGE_SCALE.get(i, 1.0)
		else:
			data.rivals = _pick_rivals(r, i)
			data.name = names.pop_at(r.randi() % names.size())
			data.hint = _hint_for(data.rivals)
		data.health_scale = health_scale(i)
		if i in [1, 3, 5, 6, 8, 9]:
			r.randi()  # aqui saía a arma da luta: o sorteio fica para os códigos antigos darem as mesmas lutas
		out.append(data)
	return out


## Um chefe por ato, sem repetir: os dois primeiros atos sorteiam entre `DRAWN` (ADR-169); os outros têm o seu.
static func pick_bosses(r: RandomNumberGenerator) -> Array[StringName]:
	var options := DRAWN.duplicate()
	var out: Array[StringName] = []
	for act in 2:
		out.append(options.pop_at(r.randi() % options.size()))
	out.append_array(FIXED)
	return out


## Rivais de uma luta comum: gasta o orçamento com perfis liberados naquela altura, até 3.
static func _pick_rivals(r: RandomNumberGenerator, index: int) -> Array[StringName]:
	var budget: int = BUDGET[index]
	var picked: Array[StringName] = []
	while picked.size() < MAX_RIVALS:
		var options: Array[StringName] = []
		for id: StringName in POOL:
			var p: Dictionary = POOL[id]
			if index >= p.from and index <= p.until and int(p.cost) <= budget:
				options.append(id)
		if options.is_empty():
			break
		# Prefere quem gasta mais do que sobra (lutas com cara, não um bando de novatos).
		options.sort_custom(func(a: StringName, b: StringName) -> bool: return POOL[a].cost > POOL[b].cost)
		var top := options.slice(0, mini(3, options.size()))
		var id: StringName = top[r.randi() % top.size()]
		picked.append(id)
		budget -= int(POOL[id].cost)
	if picked.is_empty():
		picked.append(&"novato")
	return picked


static func _hint_for(rivals: Array[StringName]) -> String:
	var best: StringName = rivals[0]
	for id in rivals:
		if POOL[id].cost > POOL[best].cost:
			best = id
	return POOL[best].hint


## Regras em que as fichas das cartas se baseiam.
func card_rules() -> JoustRules:
	return JoustRules.new()


func level_data() -> Dictionary:
	if levels.is_empty():
		levels = generate(seed_value)  # corrida montada à mão (testes)
	return levels[clampi(level, 0, levels.size() - 1)]


func is_boss() -> bool:
	return level_data().has("boss")


func is_last() -> bool:
	return level >= LEVEL_COUNT - 1


## Código de uma luta (ADR-47/64): {"level", "seed"} ou {} se não existe. Aceita minúsculas,
## espaços e acentos; sem número, a corrida é nova (seed −1).
static func parse_code(text: String) -> Dictionary:
	var clean := text.strip_edges().to_upper().replace(" ", "")
	for pair in [["Á", "A"], ["À", "A"], ["Ã", "A"], ["Â", "A"], ["É", "E"], ["Ê", "E"], ["Í", "I"], ["Ó", "O"], ["Õ", "O"], ["Ô", "O"], ["Ú", "U"], ["Ç", "C"]]:
		clean = clean.replace(pair[0], pair[1])
	var word := clean
	var number := -1
	var dash := clean.find("-")
	if dash >= 0:
		word = clean.substr(0, dash)
		var digits := clean.substr(dash + 1)
		if not digits.is_valid_int():
			return {}
		number = int(digits) % 10000
	if word == "SAHUR":  # tung tung tung: direto no chefe raro (ADR-71)
		return {"level": PER_MAP - 1, "seed": number, "sahur": true}
	var i := CODES.find(word)
	if i < 0:
		return {}
	return {"level": i, "seed": number}


static func level_for_code(text: String) -> int:
	return int(parse_code(text).get("level", -1))


## Começa uma corrida já na luta `target` (ADR-47). Cada luta pulada conta como vencida e dá uma
## ou duas escolhas, como na corrida de verdade.
static func start_at(target: int, p_seed: int = -1) -> CampaignRun:
	var run := start(p_seed)
	target = clampi(target, 0, LEVEL_COUNT - 1)
	while run.level < target:
		run.deal()
		run.take(run.cards[run.rng.randi() % run.cards.size()])
		while not run.hands.is_empty():
			run.deal()
			run.take(run.cards[run.rng.randi() % run.cards.size()])
		run.level += 1
	run.rider = run.stats.max_rider
	run.machine = run.stats.max_machine
	return run


## Troca o chefe da luta `index` pelo Tung Tung Tung Sahur (código SAHUR, ADR-71).
func make_sahur(index: int) -> void:
	var data: Dictionary = levels[index]
	if not data.has("boss"):
		return
	for other in levels:  # sem repetir na corrida: o que estava aqui troca de lugar com ele
		if other.get("boss", &"") == &"sahur" and other != data:
			other.boss = data.boss
			other.name = data.name
			other.hint = data.hint
	data.boss = &"sahur"
	data.code = "SAHUR-%d" % seed_value
	data.name = BOSSES[&"sahur"].name
	data.hint = BOSSES[&"sahur"].hint


# --- Cartas da rodada (ADR-73) ------------------------------------------------------------------

## Já dá para escolher a pesada? No roguelike, vencida a luta antes do chefe do meio (ADR-140).
func heavy_open() -> bool:
	return level >= HEAVY_LEVEL


## As mãos depois da luta de agora (ADR-154): uma por luta, arma e geral se alternando; vencido um chefe, as duas.
## No lugar de uma delas, uma vez por corrida, a escolha da pesada.
func plan() -> Array[StringName]:
	if heavy_open() and weapon_in(WeaponCatalog.HEAVY) == &"" and not weapon_options(WeaponCatalog.HEAVY).is_empty():
		return [CHOICE]
	if is_boss():
		return [ARMS, GENERAL]
	if (level - level / PER_MAP) % 2 == 0:
		return [ARMS]
	return [GENERAL]


## Dá a próxima mão da fila (`hands`): três melhorias do assunto dela, ou as armas pesadas. Uma carta de arma é
## {"weapon_id": id}; uma de melhoria é a entrada do UpgradeCatalog.
func deal() -> Array[Dictionary]:
	if hands.is_empty():
		hands = plan()
		hands_total = hands.size()
	cards = []
	shown = []
	if theme() == CHOICE:
		for id in SkillCatalog.best_first(skill, weapon_options(WeaponCatalog.HEAVY)):
			cards.append({"weapon_id": id})
	else:
		var tier := _roll_tier()
		# Na mão de arma, uma carta para cada arma do coldre; a que sobra é de qualquer uma delas.
		var slots: Array[StringName] = []
		if theme() == ARMS:
			for w in weapons:
				slots.append(WeaponCatalog.slot_of(w))
			_shuffle(slots)
		while cards.size() < CARDS:
			var slot := theme() if theme() != ARMS else (slots[cards.size()] if cards.size() < slots.size() else &"")
			var next := pick_upgrade(tier, Want.SELF if theme() == GENERAL else Want.WEAPON, slot if theme() != GENERAL else &"")
			if next.is_empty():
				break
			cards.append(next)
			shown.append(next.id)
		_shuffle(cards)
	rerolled = []
	for c in cards:
		rerolled.append(c.has("weapon_id"))
	return cards


func _shuffle(list: Array) -> void:
	for i in range(list.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var c: Variant = list[i]
		list[i] = list[j]
		list[j] = c


## O assunto da mão na mesa.
func theme() -> StringName:
	return hands[0] if not hands.is_empty() else GENERAL


## A mão de agora é a da pesada?
func choosing_heavy() -> bool:
	return cards.any(func(c: Dictionary) -> bool: return c.has("weapon_id"))


## Troca a carta `i` por outra da mesma raridade e do mesmo assunto (uma vez por carta). Se a arma da vez não tem
## mais nenhuma, vem a de outra arma (ADR-154). As armas não trocam: estão todas na mesa.
func reroll(i: int) -> bool:
	if i < 0 or i >= cards.size() or rerolled[i] or cards[i].has("weapon_id"):
		return false
	var tier := int(cards[i].tier)
	var fresh := {}
	if UpgradeCatalog.is_for_weapon(cards[i]):
		fresh = _draw(tier, Want.WEAPON, theme() if theme() in WeaponCatalog.CATEGORIES else &"")
		if fresh.is_empty():
			fresh = _draw(tier, Want.WEAPON)
	if fresh.is_empty():
		fresh = _draw(tier, Want.SELF)
	if fresh.is_empty():
		fresh = _draw(tier, Want.ANY)
	if fresh.is_empty():
		return false
	shown.append(cards[i].id)
	cards[i] = fresh
	shown.append(fresh.id)
	rerolled[i] = true
	return true


## O jogador ficou com a carta.
func take(card: Dictionary) -> void:
	if card.has("weapon_id"):
		equip(card.weapon_id)
	else:
		apply(card.id)
	cards = []
	hands.pop_front()


func _roll_tier() -> int:
	var weights: Array = BOSS_TIER_WEIGHTS if is_boss() else TIER_WEIGHTS[clampi(level / PER_MAP, 0, TIER_WEIGHTS.size() - 1)]
	var roll := rng.randf() * 100.0
	for t in weights.size():
		roll -= weights[t]
		if roll < 0.0:
			return t
	return UpgradeCatalog.GOLD


## Uma melhoria que ainda não saiu e serve para as armas de agora, de arma (`slot` diz qual) ou geral. Sem nenhuma
## da raridade pedida, procura nas vizinhas; sem nenhuma do assunto, em qualquer um.
func pick_upgrade(tier: int, want: Want, slot: StringName = &"") -> Dictionary:
	for t: int in [[0, 1, 2], [1, 0, 2], [2, 1, 0]][clampi(tier, 0, 2)]:
		var u := _draw(t, want, slot)
		if not u.is_empty():
			return u
	if slot != &"":
		return pick_upgrade(tier, want)
	return pick_upgrade(tier, Want.ANY) if want != Want.ANY else {}


## Uma carta exatamente dessa raridade e desse assunto; {} se não há.
func _draw(tier: int, want: Want, slot: StringName = &"") -> Dictionary:
	var pool := UpgradeCatalog.ALL.filter(func(u: Dictionary) -> bool:
		if u.tier != tier or (want != Want.ANY and UpgradeCatalog.is_for_weapon(u) != (want == Want.WEAPON)) or (slot != &"" and UpgradeCatalog.group(u) != slot):
			return false
		return not banned.has(u.id) and not taken.has(u.id) and not cards.has(u) and not shown.has(u.id) and UpgradeCatalog.fits(u, weapons, skill) \
				and not UpgradeCatalog.clashes(u, taken) and not _full(u))
	if want == Want.SELF and rng.randf() < SKILL_CARD_CHANCE:
		var own := pool.filter(func(u: Dictionary) -> bool: return u.has("skill"))
		if not own.is_empty():
			pool = own
	return pool[rng.randi() % pool.size()] if not pool.is_empty() else {}


## A arma desta carta já tem todas as que pode ter nesta partida?
func _full(u: Dictionary) -> bool:
	if weapon_cap <= 0 or not UpgradeCatalog.is_for_weapon(u):
		return false
	var g := UpgradeCatalog.group(u)
	return taken.filter(func(id: StringName) -> bool: return UpgradeCatalog.group(UpgradeCatalog.find(id)) == g).size() >= weapon_cap


## Armas não equipadas da categoria (vazia = todas).
func weapon_options(slot: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in WeaponCatalog.DATA:
		if not weapons.has(id) and not banned_weapons.has(id) and (slot == &"" or WeaponCatalog.slot_of(id) == slot):
			out.append(id)
	return out


## A arma que ocupa a categoria; vazio se o coldre está livre.
func weapon_in(slot: StringName) -> StringName:
	for w in weapons:
		if WeaponCatalog.slot_of(w) == slot:
			return w
	return &""


## Põe a arma no coldre dela, no lugar da que estava. As melhorias da antiga ficam guardadas e
## voltam a valer se ela voltar.
func equip(id: StringName) -> void:
	var i := weapons.find(weapon_in(WeaponCatalog.slot_of(id)))
	if i >= 0:
		weapons[i] = id
	else:
		weapons.append(id)


# --- Melhorias ----------------------------------------------------------------------------------

func apply(id: StringName) -> void:
	var u := UpgradeCatalog.find(id)
	if u.is_empty() or taken.has(id):
		return
	taken.append(id)
	var before := Vector2(stats.max_rider, stats.max_machine)
	for m: Array in u.get("stats", []):
		stats[m[0]] = WeaponStats.apply_op(stats[m[0]], m[1], m[2])
	# Vida máxima a mais já vem cheia; a menos corta o que passar.
	rider = clampf(rider + maxf(0.0, stats.max_rider - before.x), 1.0, stats.max_rider)
	machine = clampf(machine + maxf(0.0, stats.max_machine - before.y), 1.0, stats.max_machine)
	if u.get("instant", false):
		_instant(id)


func _instant(id: StringName) -> void:
	match id:
		&"remendo":
			heal(60.0, 60.0)
		&"pacto":
			_grant(UpgradeCatalog.PRISMATIC)
		&"pilhagem":
			_grant(UpgradeCatalog.GOLD)
			_grant(UpgradeCatalog.GOLD)


func _grant(tier: int) -> void:
	var u := pick_upgrade(tier, Want.SELF)
	if not u.is_empty():
		apply(u.id)


## Melhorias que valem com as armas de agora.
func active_upgrades() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id in taken:
		var u := UpgradeCatalog.find(id)
		if UpgradeCatalog.fits(u, weapons, skill):
			out.append(u)
	return out


## Mudanças nos números da arma `id` pelas melhorias; `extra`: uma melhoria a mais (para as cartas).
func weapon_mods(id: StringName, extra: Dictionary = {}) -> Array:
	var out := []
	var list: Array = taken.map(UpgradeCatalog.find)
	if not extra.is_empty():
		list.append(extra)
	for u: Dictionary in list:
		if u.get("weapon", &"") == id or (u.has("slot") and u.slot == WeaponCatalog.slot_of(id)):
			out.append_array(u.get("mods", []))
	if id == WeaponCatalog.DRONE:
		out.append(["drone_parts", "=", drone_parts(extra)])
	elif id == WeaponCatalog.FLASH:
		var rest := flash_kind(extra, false)
		out.append(["flash_kind", "=", flash_kind(extra)])
		out.append(["flash_rest", "=", rest])
		out.append(["hole_power", "=", FlashKind.hole_power(taken + [extra.get("id", &"")])])
		out.append_array(FlashKind.LIST[rest].get("mods", []))
	return out


## O tipo da granada (ADR-158). `dark` falso: o das que não são a da antimatéria.
func flash_kind(extra: Dictionary = {}, dark: bool = true) -> int:
	return FlashKind.of(taken + [extra.get("id", &"")], dark)


## As cartas do drone que já saíram (ADR-146).
func drone_parts(extra: Dictionary = {}) -> int:
	return DroneForm.parts_of(taken) | DroneForm.bit(extra.get("id", &""))


func perks() -> Array[StringName]:
	var out: Array[StringName] = []
	for u in active_upgrades():
		if u.get("perk", false):
			out.append(u.id)
	return out


## Números da moto escolhida com as melhorias (cópia; `base` fica como está).
func bike_stats(base: BikeStats) -> BikeStats:
	var out: BikeStats = base.duplicate()
	BikeCatalog.tune(out, bike)
	for u in active_upgrades():
		for m: Array in u.get("bike", []):
			out.set(m[0], WeaponStats.apply_op(out.get(m[0]), m[1], m[2]))
	return out


## Põe os números e comportamentos das melhorias no lutador do árbitro (JoustReferee.Fighter).
## A vida atual fica com quem chama. Usado na corrida e nos dois lados do PvP.
func apply_to_fighter(f: Object) -> void:
	f.set("max_rider", stats.max_rider)
	f.set("max_machine", stats.max_machine)
	f.set("perks", perks())
	f.set("dmg_out", stats.dmg_out)
	f.set("dmg_bonus", stats.dmg_bonus)
	f.set("dmg_in", stats.dmg_in)
	f.set("in_kind", {&"bullet": stats.in_bullet, &"fire": stats.in_fire, &"blast": stats.in_blast, &"collision": stats.in_collision})
	f.set("unseat_scale", stats.unseat)
	f.set("skill", skill)
	f.set("skill_cost", stats.skill_cost)
	f.set("skill_recharge", stats.skill_recharge)
	f.set("skill_refill", stats.skill_refill)
	f.set("parry_bonus", stats.parry_bonus)
	f.set("thorns", stats.thorns)
	f.set("counter_time", stats.counter_time)
	f.set("adrenaline", stats.adrenaline)
	f.set("titanium", stats.titanium)
	var lance: LanceState = f.get("lance")
	lance.shield_cooldown_scale = stats.cooldown_scale
	lance.shield_bonus = stats.shield_bonus


func heal(r: float, m: float) -> void:
	rider = minf(stats.max_rider, rider + r)
	machine = minf(stats.max_machine, machine + m)


## Fim de luta vencida: guarda a vida que sobrou, cura e avança.
func win(rider_left: float, machine_left: float, dealt_in_fight: float) -> void:
	rider = maxf(1.0, rider_left)
	machine = maxf(1.0, machine_left)
	dealt += dealt_in_fight
	var boss := is_boss()
	heal((BOSS_HEAL if boss else HEAL_RIDER) + stats.heal_bonus, (BOSS_HEAL if boss else HEAL_MACHINE) + stats.heal_bonus)


func advance() -> void:
	level += 1
