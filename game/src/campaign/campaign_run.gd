class_name CampaignRun
extends RefCounted
## Uma corrida da campanha roguelite (ADR-45): 8 lutas seguidas no coliseu, 2 delas contra
## chefes. Entre as lutas o jogador escolhe 1 de 3 melhorias e recupera parte da vida. Cair
## encerra a corrida. O estado vive aqui (estático) e atravessa as trocas de cena.

const BASE_HEALTH := 100.0
const HEAL_RIDER := 30.0  ## cura entre lutas (como no legado)
const HEAL_MACHINE := 25.0
const BOSS_HEAL := 50.0  ## depois de um chefe

## Lutas. `rivals`: lista de perfis (ver `RIVALS`). `boss`: id do chefe, se houver.
const LEVELS: Array[Dictionary] = [
	{"name": "AQUECIMENTO", "code": "NEON", "hint": "Baixe a lança no clique e acerte o rival.", "rivals": [&"novato"]},
	{"name": "DUPLA", "code": "FAISCA", "hint": "Eles vão atacar: F ou clique direito apara.", "rivals": [&"comum", &"comum"]},
	{"name": "ESCUDEIROS", "code": "MURALHA", "hint": "A Muralha apara bem: finte e mude a altura.", "rivals": [&"muralha", &"comum"]},
	{"name": "O ARÍETE", "code": "CHIFRE", "hint": "Blindado. Apare a carga para abrir a guarda.", "rivals": [], "boss": &"ariete", "reward": &"pistola"},
	{"name": "PÓLVORA", "code": "GATILHO", "hint": "Mira vermelha fechando = tiro em você. Corte de lado ou apare.", "rivals": [&"pistoleiro", &"comum", &"comum"], "map": &"serra", "reward": &"rastro"},
	{"name": "VETERANOS", "code": "CICATRIZ", "hint": "Tecla 3: lança-chamas. Segure o clique para soltar fogo. O Incendiário também usa.", "rivals": [&"veterano", &"incendiario", &"muralha"], "map": &"serra", "reward": &"bazuca"},
	{"name": "ELITE", "code": "CROMO", "hint": "Dois campeões: um deles atira.", "rivals": [&"elite_atirador", &"elite"], "map": &"serra"},
	{"name": "A RAINHA DO ANEL", "code": "COROA", "hint": "Ela apara quase tudo. Na metade, saca a pistola.", "rivals": [], "boss": &"rainha"},
]

## Mapas (ADR-50). Lutas sem "map" são no anel; a final volta ao anel da Rainha.
const MAPS := {&"anel": "O ANEL", &"serra": "A SERRA"}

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
	&"lacaio": {"health": 50.0, "dmg": 0.7, "read": 0.2, "feint": 0.1, "line": 0.5, "cruise": 0.8},
	&"ariete": {"health": 240.0, "dmg": 1.5, "armor": 0.5, "read": 0.25, "feint": 0.0, "line": 0.2, "cruise": 0.9,
		"weights": {"chest": 0.65, "helmet": 0.0, "early": 0.3, "shield": 0.0, "none": 0.05}},
	&"rainha": {"health": 200.0, "dmg": 1.3, "read": 0.95, "feint": 0.55, "line": 0.12, "cruise": 0.9,
		"shield_timing": Vector2(0.04, 0.16), "weights": {"chest": 0.25, "helmet": 0.4, "early": 0.0, "shield": 0.3, "none": 0.05}},
}

## Melhorias (ADR-45). `rare`: só aparecem com mais frequência depois dos chefes.
## `once`: não repete. Os efeitos ficam em `stats` e são aplicados no começo de cada luta.
const UPGRADES: Array[Dictionary] = [
	{"id": &"serrilhada", "name": "PONTA SERRILHADA", "desc": "+25% de dano no piloto", "rare": false},
	{"id": &"couraca", "name": "COURAÇA", "desc": "+25 de vida máxima do piloto", "rare": false},
	{"id": &"chassi", "name": "CHASSI BLINDADO", "desc": "+25 de vida máxima da moto", "rare": false},
	{"id": &"reflexo", "name": "REFLEXO", "desc": "Aparada perfeita: janela +0,05 s", "rare": false},
	{"id": &"recarga", "name": "RECARGA CURTA", "desc": "A aura recarrega 30% mais rápido", "rare": false},
	{"id": &"celula", "name": "CÉLULA EXTRA", "desc": "A câmera lenta gasta 30% menos energia", "rare": false},
	{"id": &"remendo", "name": "REMENDO", "desc": "Recupera 50 de piloto e de moto agora", "rare": false},
	{"id": &"espinhos", "name": "AURA ESPINHOSA", "desc": "Aparar causa 15 de dano no piloto que bateu", "rare": true},
	{"id": &"contragolpe", "name": "CONTRAGOLPE", "desc": "Após aparada perfeita: dano dobrado por 3 s", "rare": true, "once": true},
	{"id": &"faminto", "name": "TEMPO FAMINTO", "desc": "Acertar na câmera lenta devolve 25% de energia", "rare": true},
	{"id": &"adrenalina", "name": "ADRENALINA", "desc": "+30% de dano com menos de 30% de vida", "rare": true, "once": true},
	{"id": &"titanio", "name": "LANÇA DE TITÂNIO", "desc": "A lança quebra metade das vezes", "rare": true, "once": true},
	{"id": &"placas", "name": "PLACAS REATIVAS", "desc": "-20% de dano recebido", "rare": true},
	{"id": &"pente", "name": "PENTE ESTENDIDO", "desc": "+3 balas na pistola", "rare": false, "requires": &"pistola"},
]
const WEAPON_NAMES := {&"pistola": "PISTOLA", &"rastro": "RASTRO DE FOGO", &"bazuca": "BAZUCA"}  ## legado; use WeaponCatalog

static var current: CampaignRun


static func map_of(index: int) -> StringName:
	return LEVELS[clampi(index, 0, LEVELS.size() - 1)].get("map", &"anel")

var level := 0  ## índice em LEVELS
var rider := BASE_HEALTH
var machine := BASE_HEALTH
var taken: Array[StringName] = []
var weapons: Array[StringName] = []  ## armas nos coldres (ADR-46, ADR-54): no máximo Loadout.MAX_SLOTS
var last_reward: StringName = &""  ## arma ganha na última vitória (para a tela)
## Arma ganha com os coldres cheios (ADR-54): espera o jogador escolher o que largar.
var pending_weapon: StringName = &""
var dealt := 0.0  ## dano total causado na corrida
var stats := {
	"max_rider": BASE_HEALTH, "max_machine": BASE_HEALTH, "rider_dmg_out": 1.0, "dmg_in": 1.0,
	"parry_bonus": 0.0, "cooldown_scale": 1.0, "focus_drain_scale": 1.0, "thorns": 0.0,
	"counter_time": 0.0, "focus_hit_refill": 0.0, "adrenaline": false, "titanium": false,
	"gun_ammo": 6,
}
var rng := RandomNumberGenerator.new()


static func start() -> CampaignRun:
	current = CampaignRun.new()
	current.rng.randomize()
	return current


func level_data() -> Dictionary:
	return LEVELS[level]


func is_boss() -> bool:
	return level_data().has("boss")


func is_last() -> bool:
	return level >= LEVELS.size() - 1


## Código de uma luta (ADR-47): aceita minúsculas, espaços e acentos. -1 se não existe.
static func level_for_code(text: String) -> int:
	var clean := text.strip_edges().to_upper().replace(" ", "")
	for pair in [["Á", "A"], ["À", "A"], ["Ã", "A"], ["Â", "A"], ["É", "E"], ["Ê", "E"], ["Í", "I"], ["Ó", "O"], ["Õ", "O"], ["Ô", "O"], ["Ú", "U"], ["Ç", "C"]]:
		clean = clean.replace(pair[0], pair[1])
	for i in LEVELS.size():
		if LEVELS[i].code == clean:
			return i
	return -1


## Começa uma corrida já na luta `target` (ADR-47). Cada luta pulada conta como vencida: dá a
## arma de recompensa e uma melhoria sorteada entre as oferecidas, como se o jogador tivesse
## escolhido. A vida começa cheia.
static func start_at(target: int) -> CampaignRun:
	var run := start()
	target = clampi(target, 0, LEVELS.size() - 1)
	while run.level < target:
		var reward: StringName = run.level_data().get("reward", &"")
		if run.receive(reward) == &"full":
			run.keep_weapon(run.weapons[0])  # pulando lutas: a arma mais nova entra no lugar da mais velha
		var choices := run.offer()
		if not choices.is_empty():
			run.apply(choices[run.rng.randi() % choices.size()].id)
		run.level += 1
	run.last_reward = &""
	run.rider = run.stats.max_rider
	run.machine = run.stats.max_machine
	return run


static func upgrade(id: StringName) -> Dictionary:
	for u: Dictionary in UPGRADES:
		if u.id == id:
			return u
	return {}


## Três melhorias diferentes para escolher. Depois de chefe, as raras pesam mais.
func offer(count: int = 3) -> Array[Dictionary]:
	var pool: Array[Dictionary] = []
	for u: Dictionary in UPGRADES:
		if u.get("once", false) and taken.has(u.id):
			continue
		if u.has("requires") and not weapons.has(u.requires):
			continue
		pool.append(u)
	var out: Array[Dictionary] = []
	var rare_weight := 3.0 if is_boss() else 0.5
	while out.size() < count and not pool.is_empty():
		var total := 0.0
		for u in pool:
			total += rare_weight if u.rare else 1.0
		var roll := rng.randf() * total
		for i in pool.size():
			roll -= rare_weight if pool[i].rare else 1.0
			if roll <= 0.0 or i == pool.size() - 1:
				out.append(pool[i])
				pool.remove_at(i)
				break
	return out


func apply(id: StringName) -> void:
	taken.append(id)
	match id:
		&"serrilhada":
			stats.rider_dmg_out += 0.25
		&"couraca":
			stats.max_rider += 25.0
			rider += 25.0
		&"chassi":
			stats.max_machine += 25.0
			machine += 25.0
		&"reflexo":
			stats.parry_bonus += 0.05
		&"recarga":
			stats.cooldown_scale *= 0.7
		&"celula":
			stats.focus_drain_scale *= 0.7
		&"remendo":
			heal(50.0, 50.0)
		&"espinhos":
			stats.thorns += 15.0
		&"contragolpe":
			stats.counter_time = 3.0
		&"faminto":
			stats.focus_hit_refill += 0.25
		&"adrenalina":
			stats.adrenaline = true
		&"titanio":
			stats.titanium = true
		&"placas":
			stats.dmg_in *= 0.8
		&"pente":
			stats.gun_ammo += 3


## Recebe uma arma (ADR-54): "added" se coube num coldre, "full" se os coldres estão cheios
## (fica em `pending_weapon` até `keep_weapon`), "" se não há arma ou já tem.
func receive(id: StringName) -> StringName:
	if id == &"" or weapons.has(id):
		return &""
	if weapons.size() < Loadout.MAX_SLOTS:
		weapons.append(id)
		return &"added"
	pending_weapon = id
	return &"full"


## Resolve a arma pendente: larga `drop` e fica com a nova, ou recusa a nova (`drop` vazio).
func keep_weapon(drop: StringName) -> void:
	if pending_weapon == &"":
		return
	var i := weapons.find(drop)
	if i >= 0:
		weapons[i] = pending_weapon
		last_reward = pending_weapon
	pending_weapon = &""


func heal(r: float, m: float) -> void:
	rider = minf(stats.max_rider, rider + r)
	machine = minf(stats.max_machine, machine + m)


## Fim de luta vencida: guarda a vida que sobrou, cura e avança.
func win(rider_left: float, machine_left: float, dealt_in_fight: float) -> void:
	rider = maxf(1.0, rider_left)
	machine = maxf(1.0, machine_left)
	dealt += dealt_in_fight
	var boss := is_boss()
	last_reward = level_data().get("reward", &"")
	if receive(last_reward) != &"added":
		last_reward = &""  # repetida ou esperando a escolha (pending_weapon)
	heal(BOSS_HEAL if boss else HEAL_RIDER, BOSS_HEAL if boss else HEAL_MACHINE)


func advance() -> void:
	level += 1
