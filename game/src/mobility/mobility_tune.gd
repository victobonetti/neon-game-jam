class_name MobilityTune
extends RefCounted
## Os números da moto do NOVA MOBILIDADE TEST (ADR-179) e os três perfis prontos. Nada daqui chega à moto do
## jogo (`BikeStats`): é um banco de provas à parte.

const PATH := "user://mobilidade.cfg"
const PREFIX := "NM1:"
const CAMERA := 0  ## WASD aponta para onde ir, a partir da câmera
const BARS := 1  ## A e D viram o guidão, W acelera, S freia
const HOVER := 2  ## o nariz segue a mira; WASD desliza para os lados, sem virar (ADR-181)
const SCHEMES: Array[String] = ["camera", "guidao", "planador"]  ## no código
const HOVERING := 0
const NOW := 1
const HEAVY := 2
const VESPERA := 3

## Uma linha por número: grupo, chave, nome, unidade, menor, maior, passo, e o que muda ao subir.
const ROWS: Array[Array] = [
	["MOTOR", &"top", "VELOCIDADE MÁXIMA", "km/h", 80.0, 420.0, 1.0, "O teto na reta"],
	["MOTOR", &"push", "ACELERAÇÃO", "m/s²", 5.0, 120.0, 0.5, "A força da arrancada"],
	["MOTOR", &"coast", "PERDA AO SOLTAR", "/s", 0.0, 2.0, 0.005, "Quanto ela freia sozinha sem acelerar"],
	["MOTOR", &"brake", "FREIO", "m/s²", 5.0, 120.0, 0.5, "Só na direção pelo guidão"],
	["DIREÇÃO", &"turn_slow", "GIRO DEVAGAR", "°/s", 30.0, 360.0, 1.0, "Quanto o nariz gira por segundo em baixa"],
	["DIREÇÃO", &"turn_fast", "GIRO NA MÁXIMA", "°/s", 15.0, 360.0, 1.0, "O mesmo na velocidade máxima"],
	["DIREÇÃO", &"response", "RESPOSTA DO CHASSI", "/s", 1.0, 40.0, 0.5, "Alto: o nariz obedece na hora. Baixo: a moto pesa"],
	["DIREÇÃO", &"grip", "ADERÊNCIA", "/s", 0.5, 40.0, 0.1, "Alto: anda para onde o nariz aponta. Baixo: a trajetória abre"],
	["DIREÇÃO", &"scrub", "PERDA NA CURVA", "/s", 0.0, 4.0, 0.05, "Velocidade que o pneu gasta quando anda de lado"],
	["PLANADOR", &"strafe", "VELOCIDADE DE LADO", "km/h", 20.0, 300.0, 1.0, "O teto com A ou D"],
	["PLANADOR", &"back", "VELOCIDADE DE RÉ", "km/h", 0.0, 300.0, 1.0, "O teto com S"],
	["PLANADOR", &"agility", "AGILIDADE", "/s", 0.5, 20.0, 0.1, "Alto: obedece na hora. Baixo: ganha embalo aos poucos"],
	["PLANADOR", &"halt", "FREIO AO SOLTAR", "/s", 0.1, 20.0, 0.1, "Alto: para seco. Baixo: continua deslizando"],
	["PLANADOR", &"aim", "NARIZ SEGUE A MIRA", "/s", 2.0, 40.0, 0.5, "Alto: aponta junto com o mouse"],
	["MANOBRAS", &"dash", "IMPULSO: DISTÂNCIA", "m", 0.0, 20.0, 0.5, "Zero desliga o impulso"],
	["MANOBRAS", &"dash_time", "IMPULSO: DURAÇÃO", "s", 0.08, 0.6, 0.005, ""],
	["MANOBRAS", &"dash_cost", "IMPULSO: ENERGIA", "EN", 0.0, 100.0, 1.0, "De 100. Volta 25 por segundo"],
	["MANOBRAS", &"slide_time", "TOQUE: DURAÇÃO", "s", 0.12, 1.2, 0.01, "Power slide"],
	["MANOBRAS", &"slide_angle", "TOQUE: TRASEIRA", "°", 0.0, 80.0, 1.0, "Quanto a traseira escapa"],
	["MANOBRAS", &"slide_shift", "TOQUE: DESVIO", "°", 0.0, 60.0, 1.0, "Quanto a trajetória abre durante o slide"],
	["MANOBRAS", &"slide_keep", "TOQUE: VELOCIDADE", "%", 20.0, 110.0, 1.0, "O que sobra no fim"],
	["MANOBRAS", &"hold_at", "SEGURAR: DECIDE EM", "s", 0.06, 0.5, 0.01, "Segurou mais que isso, vira cavalo de pau"],
	["MANOBRAS", &"spin_time", "SEGURAR: DURAÇÃO", "s", 0.2, 1.6, 0.01, "Cavalo de pau inteiro"],
	["MANOBRAS", &"spin_keep", "SEGURAR: VELOCIDADE", "%", 10.0, 110.0, 1.0, "O que sobra na saída"],
	["CORPO E CÂMERA", &"lean", "INCLINAÇÃO MÁXIMA", "°", 0.0, 60.0, 0.5, "Só desenho"],
	["CORPO E CÂMERA", &"lean_rate", "RITMO DA INCLINAÇÃO", "/s", 1.0, 25.0, 0.5, "Só desenho"],
	["CORPO E CÂMERA", &"wheelie", "FRENTE SOBE", "°", 0.0, 20.0, 0.5, "Na arrancada, por um instante"],
	["CORPO E CÂMERA", &"cam_back", "CÂMERA: DISTÂNCIA", "m", 2.5, 9.0, 0.1, "Parada"],
	["CORPO E CÂMERA", &"cam_pull", "CÂMERA: RECUO", "m", 0.0, 4.0, 0.1, "Quanto ela se afasta na máxima"],
	["CORPO E CÂMERA", &"fov", "CAMPO DE VISÃO", "°", 50.0, 95.0, 1.0, "Parada"],
	["CORPO E CÂMERA", &"fov_open", "ABERTURA NA MÁXIMA", "°", 0.0, 30.0, 1.0, "Quanto o campo de visão abre"],
]

const NAMES: Array[String] = ["PLANADOR", "ATUAL", "PESADA", "VÉSPERA"]
const ABOUT: Array[String] = [
	"Sem rodas: o nariz segue a mira, e A e D deslizam de lado sem virar.",
	"Imita a moto do jogo: vai sempre para onde o nariz aponta.",
	"Meio-termo: a trajetória atrasa e a derrapagem guarda mais velocidade.",
	"Os números do guia. Onde ele não diz, é estimativa: máxima, distância do impulso e aderência.",
]
const PROFILES: Array[Dictionary] = [
	{"scheme": HOVER, "top": 190.0, "push": 28.0, "coast": 0.22, "brake": 47.5, "turn_slow": 190.0, "turn_fast": 75.0, "response": 7.0, "grip": 6.0, "scrub": 0.3,
		"dash": 8.0, "dash_time": 0.22, "dash_cost": 25.0, "slide_time": 0.36, "slide_angle": 42.0, "slide_shift": 18.0, "slide_keep": 92.0, "hold_at": 0.16, "spin_time": 0.62, "spin_keep": 65.0,
		"lean": 26.0, "lean_rate": 9.0, "wheelie": 4.0, "cam_back": 4.8, "cam_pull": 1.0, "fov": 70.0, "fov_open": 10.0, "strafe": 120.0, "back": 90.0, "agility": 3.5, "halt": 4.0, "aim": 18.0},
	{"scheme": BARS, "top": 209.0, "push": 15.0, "coast": 0.12, "brake": 47.5, "turn_slow": 190.0, "turn_fast": 46.0, "response": 9.0, "grip": 40.0, "scrub": 0.0,
		"dash": 0.0, "dash_time": 0.205, "dash_cost": 20.0, "slide_time": 0.4, "slide_angle": 46.0, "slide_shift": 0.0, "slide_keep": 75.0, "hold_at": 0.16, "spin_time": 0.82, "spin_keep": 45.0,
		"lean": 40.0, "lean_rate": 11.0, "wheelie": 0.0, "cam_back": 4.4, "cam_pull": 0.8, "fov": 69.0, "fov_open": 13.0, "strafe": 120.0, "back": 90.0, "agility": 3.5, "halt": 4.0, "aim": 18.0},
	{"scheme": BARS, "top": 230.0, "push": 28.0, "coast": 0.22, "brake": 47.5, "turn_slow": 190.0, "turn_fast": 75.0, "response": 7.0, "grip": 6.0, "scrub": 0.3,
		"dash": 4.5, "dash_time": 0.205, "dash_cost": 25.0, "slide_time": 0.36, "slide_angle": 42.0, "slide_shift": 18.0, "slide_keep": 92.0, "hold_at": 0.16, "spin_time": 0.62, "spin_keep": 65.0,
		"lean": 40.0, "lean_rate": 8.0, "wheelie": 5.0, "cam_back": 4.6, "cam_pull": 1.2, "fov": 69.0, "fov_open": 14.0, "strafe": 120.0, "back": 90.0, "agility": 3.5, "halt": 4.0, "aim": 18.0},
	{"scheme": CAMERA, "top": 361.0, "push": 77.5, "coast": 0.385, "brake": 60.0, "turn_slow": 170.0, "turn_fast": 140.0, "response": 10.0, "grip": 4.0, "scrub": 0.2,
		"dash": 7.0, "dash_time": 0.205, "dash_cost": 20.0, "slide_time": 0.32, "slide_angle": 45.0, "slide_shift": 30.0, "slide_keep": 94.0, "hold_at": 0.16, "spin_time": 0.48, "spin_keep": 78.0,
		"lean": 37.5, "lean_rate": 8.0, "wheelie": 7.0, "cam_back": 4.8, "cam_pull": 1.8, "fov": 68.0, "fov_open": 16.0, "strafe": 120.0, "back": 90.0, "agility": 3.5, "halt": 4.0, "aim": 18.0},
]

var scheme := HOVER
var values := {}  ## chave → número, na unidade da tabela
var base := HOVERING  ## o perfil de onde ele saiu


static func profile(i: int) -> MobilityTune:
	var t := MobilityTune.new()
	t.use(i)
	return t


func use(i: int) -> void:
	base = clampi(i, 0, PROFILES.size() - 1)
	scheme = PROFILES[base].scheme
	for row in ROWS:
		values[row[1]] = float(PROFILES[base][String(row[1])])


func num(key: StringName) -> float:
	return values[key]


func put(key: StringName, value: float) -> void:
	for row in ROWS:
		if row[1] == key and is_finite(value):
			values[key] = clampf(snappedf(value, row[6]), row[4], row[5])


## Mudou em relação ao perfil de origem?
func changed(key: StringName) -> bool:
	return absf(num(key) - float(PROFILES[base][String(key)])) > 0.0001


func is_changed() -> bool:
	return scheme != int(PROFILES[base].scheme) or ROWS.any(func(row: Array) -> bool: return changed(row[1]))


func title() -> String:
	return NAMES[base] + ("*" if is_changed() else "")


## O ajuste num texto curto: o perfil e só o que mudou nele.
func code() -> String:
	var parts: PackedStringArray = [NAMES[base], SCHEMES[scheme]]
	for row in ROWS:
		if changed(row[1]):
			parts.append("%s=%s" % [row[1], String.num(num(row[1]), 4)])
	return PREFIX + ";".join(parts)


## Lê um texto de `code()`. Falso (e nada muda) se não for um.
func read(text: String) -> bool:
	text = text.strip_edges()
	if not text.begins_with(PREFIX):
		return false
	var parts := text.trim_prefix(PREFIX).split(";")
	var from := NAMES.find(parts[0])
	if from < 0 or parts.size() < 2 or not SCHEMES.has(parts[1]):
		return false
	var next := MobilityTune.profile(from)
	next.scheme = SCHEMES.find(parts[1])
	for part in parts.slice(2):
		var pair := part.split("=")
		if pair.size() != 2 or not next.values.has(StringName(pair[0])) or not pair[1].is_valid_float():
			return false
		next.put(StringName(pair[0]), pair[1].to_float())
	base = from
	scheme = next.scheme
	values = next.values
	return true


func store() -> void:
	var file := ConfigFile.new()
	file.set_value("moto", "codigo", code())
	file.set_value("moto", "planador", true)
	file.save(PATH)


## O último ajuste usado. Na primeira vez com o PLANADOR ele abre na frente, a menos que haja um ajuste próprio.
static func stored() -> MobilityTune:
	var t := MobilityTune.profile(HOVERING)
	var file := ConfigFile.new()
	if file.load(PATH) == OK and t.read(str(file.get_value("moto", "codigo", ""))):
		if not t.is_changed() and not file.get_value("moto", "planador", false):
			t.use(HOVERING)
	return t
