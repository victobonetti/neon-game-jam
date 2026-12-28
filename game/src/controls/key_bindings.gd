class_name KeyBindings
extends RefCounted
## Teclas e botões do mouse de cada ação (ADR-133), à escolha do jogador e guardados no aparelho.
## Cada ação tem dois lugares. Um código positivo é tecla física; negativo, botão do mouse.
## As teclas vão para o InputMap; os botões do mouse, o `player_input` traduz com o cursor preso
## (antes disso o clique é da tela). O controle fica como está.

const SECTION := "keys"
const NAMES_SECTION := "key_names"
const SLOTS := 2
## [ação, nome na tela, códigos de fábrica]
const ACTIONS := [
	[&"accelerate", "ANDAR PARA A FRENTE", [KEY_W, KEY_UP]],
	[&"brake", "RECUAR", [KEY_S, KEY_DOWN]],
	[&"steer_left", "IR PARA A ESQUERDA", [KEY_A, KEY_LEFT]],
	[&"steer_right", "IR PARA A DIREITA", [KEY_D, KEY_RIGHT]],
	[&"dash", "ESQUIVA E TURBO", [KEY_SPACE]],
	[&"lock", "TRAVAR A MIRA", [KEY_F]],
	[&"attack", "ATACAR", [-MOUSE_BUTTON_LEFT]],
	[&"parry", "APARAR / MIRAR", [-MOUSE_BUTTON_RIGHT, KEY_Q]],
	[&"slow_motion", "SKILL", [KEY_E]],
	[&"swap_weapon", "TROCAR DE ARMA", [KEY_R]],
	[&"weapon_1", "ARMA PRIMÁRIA", [KEY_1]],
	[&"weapon_2", "ARMA SECUNDÁRIA", [KEY_2]],
	[&"weapon_3", "ARMA PESADA", [KEY_3]],
	[&"change_view", "1ª / 3ª PESSOA", [KEY_V]],
	[&"mute_music", "MÚSICA", [KEY_M]],
	[&"aim_up", "LANÇA PARA CIMA", [KEY_I]],
	[&"aim_down", "LANÇA PARA BAIXO", [KEY_K]],
	[&"aim_left", "LANÇA À ESQUERDA", [KEY_J]],
	[&"aim_right", "LANÇA À DIREITA", [KEY_L]],
]
## As de fábrica até a 0.7.33 (ADR-182): num arquivo antigo, a ação que ficou como veio passa para as novas.
const VERSION := 2
const VERSION_KEY := "_version"
const OLD := {&"accelerate": [KEY_W, 0], &"brake": [KEY_S, 0], &"steer_left": [KEY_A, 0], &"steer_right": [KEY_D, 0],
		&"parry": [-MOUSE_BUTTON_RIGHT, KEY_F], &"slow_motion": [KEY_SPACE, 0],
		&"aim_up": [KEY_UP, 0], &"aim_down": [KEY_DOWN, 0], &"aim_left": [KEY_Q, 0], &"aim_right": [KEY_E, 0]}
const MOUSE_NAMES := {MOUSE_BUTTON_LEFT: "CLIQUE", MOUSE_BUTTON_RIGHT: "CLIQUE DIR.", MOUSE_BUTTON_MIDDLE: "RODA",
		MOUSE_BUTTON_XBUTTON1: "MOUSE 4", MOUSE_BUTTON_XBUTTON2: "MOUSE 5"}
const KEY_NAMES := {KEY_SPACE: "ESPAÇO", KEY_UP: "↑", KEY_DOWN: "↓", KEY_LEFT: "←", KEY_RIGHT: "→", KEY_ENTER: "ENTER",
		KEY_KP_ENTER: "ENTER NUM.", KEY_PAGEUP: "PÁG. ↑", KEY_PAGEDOWN: "PÁG. ↓", KEY_CAPSLOCK: "CAPS"}

static var path := "user://settings.cfg"
static var _bound := {}  ## ação -> Array de SLOTS códigos (0 = vazio); só depois de `load_saved`
static var _names := {}  ## tecla física -> a letra que está impressa nela no teclado de quem joga


static func load_saved() -> void:
	var file := ConfigFile.new()
	var ok := file.load(path) == OK
	_names = {}
	if ok and file.has_section(NAMES_SECTION):
		for key in file.get_section_keys(NAMES_SECTION):
			_names[int(key)] = str(file.get_value(NAMES_SECTION, key))
	_bound = {}
	var used := {}
	var old := ok and int(file.get_value(SECTION, VERSION_KEY, 1)) < VERSION
	var chosen := {}
	for a: Array in ACTIONS:
		var saved: Variant = file.get_value(SECTION, a[0]) if ok and file.has_section_key(SECTION, a[0]) else null
		if saved is Array and not (old and _two(saved) == OLD.get(a[0], [])):
			chosen[a[0]] = saved
	# O que o jogador escolheu vem antes: numa tecla disputada, quem cede é a de fábrica.
	for a: Array in ACTIONS.filter(func(x: Array) -> bool: return chosen.has(x[0])) + ACTIONS.filter(func(x: Array) -> bool: return not chosen.has(x[0])):
		var list := _two(chosen.get(a[0], a[2]))
		for i in SLOTS:  # um arquivo mexido à mão não deixa a mesma tecla em duas ações
			if used.has(list[i]):
				list[i] = 0
			elif list[i] != 0:
				used[list[i]] = true
		_bound[a[0]] = list
	_apply()


static func codes(action: StringName) -> Array:
	if _bound.is_empty():
		load_saved()
	return _bound.get(action, [0, 0])


## Põe `code` no lugar `slot` da ação. Se ele já era de outra, as duas trocam: devolve essa outra.
static func assign(action: StringName, slot: int, code: int, printed: String = "") -> StringName:
	var mine := codes(action)
	var old: int = mine[slot]
	var other := action_of(code)
	if other == action:
		mine[mine.find(code)] = old
	elif other != &"":
		_bound[other][_bound[other].find(code)] = old
	mine[slot] = code
	if printed != "":
		_names[code] = printed
	_apply()
	_save()
	return other if other != action else &""


static func clear(action: StringName, slot: int) -> void:
	codes(action)[slot] = 0
	_apply()
	_save()


static func reset() -> void:
	var file := ConfigFile.new()
	file.load(path)
	for section: String in [SECTION, NAMES_SECTION]:
		if file.has_section(section):
			file.erase_section(section)
	file.save(path)
	load_saved()


static func action_of(code: int) -> StringName:
	if code != 0:
		for a: Array in ACTIONS:
			if codes(a[0]).has(code):
				return a[0]
	return &""


static func title_of(action: StringName) -> String:
	for a: Array in ACTIONS:
		if a[0] == action:
			return a[1]
	return ""


## O código de um evento que pode virar comando; 0 = não serve.
static func code_of(event: InputEvent) -> int:
	if event is InputEventKey:
		return (event as InputEventKey).physical_keycode
	if event is InputEventMouseButton and MOUSE_NAMES.has((event as InputEventMouseButton).button_index):
		return -(event as InputEventMouseButton).button_index
	return 0


## Por que a tecla não pode ser usada; vazio = pode.
static func refusal(code: int, web: bool) -> String:
	if code >= KEY_F1 and code <= KEY_F35 or code == KEY_META or code == KEY_PRINT:
		return "ESSA TECLA É DO SISTEMA. ESCOLHA OUTRA."
	if web and code in [KEY_CTRL, KEY_ALT, KEY_TAB]:
		return "O NAVEGADOR USA ESSA TECLA. ESCOLHA OUTRA."  # Ctrl + W fecharia o jogo
	return ""


static func code_name(code: int) -> String:
	if code < 0:
		return MOUSE_NAMES.get(-code, "MOUSE")
	return KEY_NAMES.get(code, _names.get(code, OS.get_keycode_string(code).to_upper()))


## Nomes do que aciona a ação, na ordem dos lugares. Sem `with_mouse`, só as teclas.
static func labels(action: StringName, with_mouse: bool = true) -> Array[String]:
	var out: Array[String] = []
	for code: int in codes(action):
		if code > 0 or (code < 0 and with_mouse):
			out.append(code_name(code))
	return out


## "F ou CLIQUE DIR.", para frases.
static func spoken(action: StringName) -> String:
	var list := labels(action)
	return " ou ".join(list) if not list.is_empty() else "(SEM TECLA)"


## A primeira das teclas que nenhuma ação usa: os atalhos fixos do tutorial cedem a vez.
static func first_free(keys: Array) -> int:
	for key: int in keys:
		if action_of(key) == &"":
			return key
	return keys.back()


static func _two(from: Array) -> Array:
	var out := []
	for i in SLOTS:
		var code: Variant = from[i] if i < from.size() else 0
		out.append(int(code) if code is int else 0)
	return out


static func _apply() -> void:
	for action: StringName in _bound:
		if not InputMap.has_action(action):
			continue
		for event in InputMap.action_get_events(action):
			if event is InputEventKey:
				InputMap.action_erase_event(action, event)
		for code: int in _bound[action]:
			if code > 0:
				var key := InputEventKey.new()
				key.device = -1
				key.physical_keycode = code as Key
				InputMap.action_add_event(action, key)


static func _save() -> void:
	var file := ConfigFile.new()
	file.load(path)
	file.set_value(SECTION, VERSION_KEY, VERSION)
	for a: Array in ACTIONS:
		file.set_value(SECTION, a[0], _bound[a[0]])
	for code: int in _names:
		file.set_value(NAMES_SECTION, str(code), _names[code])
	file.save(path)
