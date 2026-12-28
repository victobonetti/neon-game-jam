class_name TutorialCourse
extends RefCounted
## O tutorial (ADR-114), sem cena: as lições, a prova e o que falta para passar de cada uma.
##
## Ninguém passa lendo: a sessão conta o que o piloto FEZ (`report`) e a lição só fecha com a meta cumprida.
## Depois vem a prova: o jogo pede sem dizer a tecla. Quem não consegue a tempo vê a resposta, faz com ela na
## tela e a pergunta volta no fim da fila. O último passo é um duelo de verdade, sem dica nenhuma.

signal stepped  ## entrou um passo novo
signal scored  ## contou para a meta
signal passed(step: Dictionary)
signal failed(step: Dictionary)  ## acabou o tempo de uma pergunta da prova
signal finished

const CHEER := 1.5  ## s de comemoração antes do próximo passo
const TIP_AFTER := 25.0  ## s sem contar nada: aparece a dica
const SETTINGS := "user://settings.cfg"

const LANCE := WeaponCatalog.LANCE
const GUN := WeaponCatalog.GUN
const SWORD := WeaponCatalog.SWORD
const FIRE := WeaponCatalog.FIRE
const BAZOOKA := WeaponCatalog.BAZOOKA

## `on`: o que conta; `goal`: quanto; `do`: o que fazer ({ação} vira a tecla do aparelho); `touch`: no celular;
## `why`: para que serve; `tip`: ajuda a quem travou; `foe`: rival (alvo parado de guarda, lança); `arms`: armas
## (a primeira começa na mão).
const LESSONS: Array[Dictionary] = [
	{"id": &"acelerar", "title": "ANDAR", "on": &"fast", "goal": 1, "arms": [LANCE],
		"do": "Segure {accelerate} até passar de 120 km/h. A moto vai para onde você olha.", "touch": "Polegar esquerdo na tela, empurre PARA CIMA e segure até passar de 120 km/h.",
		"why": "Quem chega mais rápido bate mais forte."},
	{"id": &"frear", "title": "PARAR", "on": &"stopped", "goal": 1, "arms": [LANCE],
		"do": "Pegue velocidade e solte tudo: ela para sozinha. Com {brake}, para antes e dá ré.", "touch": "Correndo, solte o polegar esquerdo: ela para sozinha. Puxando PARA BAIXO, para antes e dá ré.",
		"why": "Só conta se você vier rápido: acima de 90 km/h."},
	{"id": &"virar", "title": "IR DE LADO", "on": &"gate", "goal": 4, "arms": [LANCE],
		"do": "Com {steer_left} e {steer_right} a moto desliza de lado. Passe por dentro dos portões.", "touch": "Leve o polegar esquerdo na diagonal: a moto desliza de lado. Passe por dentro dos portões.",
		"why": "A moto fica virada para a mira: dá para rodear o rival sem perder ele de vista."},
	{"id": &"drift", "title": "ESQUIVA", "on": &"dash", "goal": 3, "arms": [LANCE],
		"do": "Aperte {dash}: a moto salta para o lado em que você anda. Parado, salta para a frente.", "touch": "Toque no botão das SETAS: a moto salta para o lado do polegar esquerdo.",
		"why": "No começo dela você fica branco e nada te acerta.", "tip": "Segurar o botão liga o TURBO, que gasta a mesma carga aos poucos. Cheia de novo em 3 segundos: o anel branco mostra."},
	{"id": &"travar", "title": "TRAVAR A MIRA", "on": &"locked", "goal": 3, "unit": "s", "arms": [LANCE], "foe": &"alvo",
		"do": "Olhe para o rival e aperte {lock}. Fique 3 segundos com ele preso na mira.", "touch": "Olhe para o rival e toque no botão dos QUATRO CANTOS. Fique 3 segundos com ele preso na mira.",
		"why": "Ande em volta dele: a mira vai junto. Aperte de novo para soltar.", "tip": "Ele precisa estar perto do meio da tela na hora de travar."},
	{"id": &"lanca", "title": "LANÇA", "on": &"lance_hit", "goal": 2, "arms": [LANCE], "foe": &"alvo",
		"do": "Segure {attack} para baixar a lança e acerte com a ponta. Deixe o rival passar à sua esquerda.", "touch": "Arraste o polegar direito para mirar e segure o botão VERMELHO para baixar a lança. Deixe o rival passar à sua esquerda.",
		"why": "Para depois: no CAPACETE dói mais, mas a lança quebra por 4 s. Um TOQUE rápido é a ESTOCADA: alcança mais.", "tip": "Baixe a lança uns 2 segundos antes de cruzar."},
	{"id": &"aparar", "title": "APARAR", "on": &"parry", "goal": 2, "arms": [LANCE], "foe": &"lanca",
		"do": "Agora ele ataca. Aperte {parry} logo antes do golpe.", "touch": "Agora ele ataca. Toque no botão CIANO logo antes do golpe.",
		"why": "Em cima da hora é APARADA PERFEITA: ele fica de guarda aberta.", "tip": "A aura dura pouco. Espere ele chegar perto."},
	{"id": &"trocar", "title": "TROCAR DE ARMA", "on": &"swap", "goal": 3, "arms": [LANCE, GUN],
		"do": "Troque de arma com {swap_weapon}, com a roda do mouse ou com {weapon_1}, {weapon_2} e {weapon_3}.", "pad": "Troque de arma com {swap_weapon}.", "touch": "Toque no nome das armas, à direita, para trocar.",
		"why": "Arma de perto na mão FECHA A COURAÇA: tiro machuca bem menos. Arma de tiro abre."},
	{"id": &"pistola", "title": "ATIRAR", "on": &"shot", "goal": 3, "arms": [GUN, LANCE], "foe": &"alvo",
		"do": "Um toque em {attack} atira. Segure {parry} para mirar. Acerte 3 tiros.", "touch": "Arraste para mirar e toque no botão VERMELHO para atirar. Segure o CIANO para mirar melhor. Acerte 3 tiros.",
		"why": "Quem atira fica de couraça aberta."},
	{"id": &"espada", "title": "GOLPE CORPO A CORPO", "on": &"slash", "goal": 2, "arms": [SWORD, GUN], "foe": &"alvo",
		"do": "Com a ESPADA, um toque em {attack} corta. Acerte o rival de passagem.", "touch": "Com a ESPADA, um toque no botão VERMELHO corta. Acerte o rival de passagem.",
		"why": "O bastão e o machado são iguais: um toque, um golpe.", "tip": "Passe bem perto, a menos de um corpo de distância."},
	{"id": &"giro", "title": "GIRAR A ARMA", "on": &"spin", "goal": 3, "unit": "s", "arms": [SWORD, GUN],
		"do": "Segure {attack}: a lâmina gira até o braço cansar. Gire por 3 segundos ao todo.", "touch": "Segure o botão VERMELHO: a lâmina gira até o braço cansar. Gire por 3 segundos ao todo.",
		"why": "Pega qualquer um que encostar, mas cada volta dói menos que um golpe."},
	{"id": &"chamas", "title": "RASTRO DE FOGO", "on": &"flame", "goal": 2, "unit": "s", "arms": [FIRE, LANCE],
		"do": "Com as CHAMAS na mão, segure {attack}: o escape cospe fogo para trás.", "touch": "Com as CHAMAS na mão, segure o botão VERMELHO: o escape cospe fogo para trás.",
		"why": "O fogo fica na pista e queima quem vier atrás. O tanque enche sozinho."},
	{"id": &"caixa", "title": "MUNIÇÃO PESADA", "on": &"crate", "goal": 1, "arms": [BAZOOKA, LANCE],
		"do": "Passe pela caixa com o facho verde.", "touch": "Passe pela caixa com o facho verde.",
		"why": "Metralhadora, bazuca e nuke só têm a munição que você acha na pista."},
	{"id": &"bazuca", "title": "ARMA PESADA", "on": &"blast", "goal": 1, "arms": [BAZOOKA, LANCE], "foe": &"alvo",
		"do": "{attack} dispara a BAZUCA. Pegue o rival na explosão.", "touch": "Mire e toque no botão VERMELHO para disparar a BAZUCA. Pegue o rival na explosão.",
		"why": "Recarrega devagar. No tutorial os foguetes não acabam.", "tip": "Não precisa acertar em cheio: atire no chão perto dele."},
	{"id": &"skill", "title": "SKILL", "on": &"skill", "goal": 1, "arms": [LANCE, GUN], "foe": &"alvo",
		"do": "O anel dourado está cheio. Use a skill com {slow_motion}.", "touch": "O botão dourado está cheio. Toque nele.",
		"why": "Esta é a PARADA DE TEMPO. Antes de cada partida você escolhe a sua. Acertar e aparar enchem o anel."},
	{"id": &"boost", "title": "BOOST", "on": &"boost", "goal": 1, "arms": [LANCE],
		"do": "Pegue a esfera dourada.", "touch": "Pegue a esfera dourada.",
		"why": "Por uns segundos você voa baixo e nada te derruba."},
	{"id": &"atropelar", "title": "ATROPELAR", "on": &"ram", "goal": 1, "arms": [LANCE], "foe": &"alvo",
		"do": "Você está de BOOST. Jogue a moto em cima do rival.", "touch": "Você está de BOOST. Jogue a moto em cima do rival.",
		"why": "Rival também pega a esfera. Se ele vier dourado, saia da frente."},
]

## A prova: `ask` não diz a tecla. A resposta é a da lição `of`.
const EXAM: Array[Dictionary] = [
	{"id": &"p_drift", "of": &"drift", "ask": "Esquive!", "goal": 1, "time": 12.0},
	{"id": &"p_lanca", "of": &"lanca", "ask": "Acerte o rival com a lança!", "goal": 1, "time": 30.0},
	{"id": &"p_aparar", "of": &"aparar", "ask": "Ele vai atacar. Defenda-se!", "goal": 1, "time": 30.0},
	{"id": &"p_couraca", "of": &"trocar", "ask": "Vem tiro! Feche a couraça!", "goal": 1, "time": 12.0, "on": &"plate", "arms": [GUN, LANCE], "foe": &"tiro",
		"do": "Couraça fecha com arma de PERTO na mão: troque para a lança com {swap_weapon}.", "touch": "Couraça fecha com arma de PERTO na mão: toque em BASTONETE, à direita."},
	{"id": &"p_pistola", "of": &"pistola", "ask": "Acerte 2 tiros!", "goal": 2, "time": 30.0},
	{"id": &"p_skill", "of": &"skill", "ask": "Use a sua skill!", "goal": 1, "time": 12.0},
]
const DUEL := {"id": &"duelo", "title": "DUELO FINAL", "on": &"win", "goal": 1, "arms": [LANCE, GUN], "foe": &"duelo",
	"do": "Agora é de verdade. Derrube o rival como quiser.", "touch": "Agora é de verdade. Derrube o rival como quiser.", "why": ""}

var steps: Array[Dictionary] = []
var index := 0
var count := 0.0
var time_left := INF  ## s da pergunta da prova; INF nas lições
var told := false  ## a resposta da pergunta está na tela
var cheer := 0.0  ## > 0: acabou de passar
var idle := 0.0  ## s sem contar nada
var over := false
var jumped := 0  ## passos pulados


func _init(from: int = 0) -> void:
	for l in LESSONS:
		steps.append(l)
	for q in EXAM:
		steps.append(_question(q))
	steps.append(DUEL)
	index = clampi(from, 0, steps.size() - 1)
	_enter()


static func _question(q: Dictionary) -> Dictionary:
	for l in LESSONS:
		if l.id == q.of:
			var out := l.duplicate()
			out.merge({"title": "PROVA", "why": ""}, true)
			out.merge(q, true)
			return out
	return q


func step() -> Dictionary:
	return steps[index]


func is_exam() -> bool:
	return step().has("ask")


## Número do passo entre as lições (ou as perguntas) e o total delas.
func place() -> Vector2i:
	if index < LESSONS.size():
		return Vector2i(index + 1, LESSONS.size())
	if is_exam():
		return Vector2i(index - LESSONS.size() + 1, steps.size() - LESSONS.size() - 1)
	return Vector2i(1, 1)


func wants_tip() -> bool:
	return idle > TIP_AFTER and step().has("tip") and not (is_exam() and not told)


## O piloto fez `what` (`amount`: segundos, nas metas de tempo). Verdadeiro se contou.
func report(what: StringName, amount: float = 1.0) -> bool:
	if over or cheer > 0.0 or step().on != what:
		return false
	var whole := floori(count + 0.001)
	count = minf(count + amount, float(step().goal))
	idle = 0.0
	if floori(count + 0.001) > whole:
		scored.emit()
	if count >= float(step().goal) - 0.001:
		_pass()
	return true


func _pass() -> void:
	if is_exam() and told:
		steps.insert(steps.size() - 1, _question(EXAM.filter(func(q: Dictionary) -> bool: return q.id == step().id)[0]))  # de novo, sem a resposta
	cheer = CHEER
	passed.emit(step())


func tick(dt: float) -> void:
	if over:
		return
	if cheer > 0.0:
		cheer -= dt
		if cheer <= 0.0:
			_next()
		return
	idle += dt
	if time_left < INF:
		time_left -= dt
		if time_left <= 0.0:
			time_left = INF
			told = true
			count = 0.0
			idle = 0.0
			failed.emit(step())


## Pula este passo, ou volta um.
func skip(by: int = 1) -> void:
	if over:
		return
	cheer = 0.0
	jumped = maxi(0, jumped + by)
	index = maxi(index + by - 1, -1)
	_next()


func _next() -> void:
	if index + 1 >= steps.size():
		over = true
		cheer = 0.0
		save(0, true)
		finished.emit()
		return
	index += 1
	_enter()
	if index <= LESSONS.size():
		save(index, is_done())
	stepped.emit()


func _enter() -> void:
	count = 0.0
	idle = 0.0
	told = false
	time_left = float(step().get("time", INF))


# --- Guardado no aparelho ------------------------------------------------------------------------

static func save(at: int, done: bool) -> void:
	var config := ConfigFile.new()
	config.load(SETTINGS)
	config.set_value("tutorial", "step", at)
	config.set_value("tutorial", "done", done)
	config.save(SETTINGS)


static func saved_step() -> int:
	var config := ConfigFile.new()
	return int(config.get_value("tutorial", "step", 0)) if config.load(SETTINGS) == OK else 0


static func is_done() -> bool:
	var config := ConfigFile.new()
	return config.load(SETTINGS) == OK and bool(config.get_value("tutorial", "done", false))
