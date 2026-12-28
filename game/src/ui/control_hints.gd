extends Control
## Legenda dos comandos no PC e no gamepad (ADR-32); desliga nas configurações (ADR-117). No celular os botões já estão na tela, então
## a legenda some ao primeiro toque. Fica clara no começo da batalha e depois esmaece; a tecla da
## skill acende dourada quando dá para usar e pulsa quando o capacete está na mira.

const GOLD := Color(1.0, 0.82, 0.3)
const INK := Color(0.93, 0.92, 0.88)
const FONT_SIZE := 9
const BRIGHT_TIME := 12.0  ## s de legenda forte no começo
const DIM := 0.25
const LABEL_X := 66.0  ## coluna dos rótulos, alinhada depois da tecla mais larga

enum Device { KEYBOARD, GAMEPAD }

## [ação ou ações, rótulo]. As teclas vêm de `KeyBindings` (ADR-133).
const ROWS := [
	[[&"accelerate", &"steer_left", &"brake", &"steer_right"], "andar para qualquer lado"],
	[[&"dash"], "toque: esquiva · segure: turbo"],
	[[&"lock"], "travar a mira no rival"],
	[[&"aim_up", &"aim_down"], "lança: capacete / moto"],
	[[&"aim_left", &"aim_right"], "lança: esquerda / direita"],
	[[&"slow_motion"], "skill"],
	[[&"attack"], "lança (segurar) · estocada (toque)"],
	[[&"parry"], "aparar (arma de tiro: mirar)"],
]
## Modo mouse (ADR-34). String comum é rótulo fixo; StringName é ação do InputMap.
const MOUSE_ROWS := [
	[["MOUSE"], "olhar · apontar a lança"],
	[[&"attack"], "segurar: lança · toque: estocada"],
	[[&"parry"], "aparar · arma de tiro: mirar"],
	[[&"accelerate", &"steer_left", &"brake", &"steer_right"], "andar para qualquer lado"],
	[[&"dash"], "toque: esquiva · segure: turbo"],
	[[&"lock"], "travar a mira no rival"],
	[[&"slow_motion"], "skill"],
]
const CLICK_ROW := [["CLIQUE"], "mirar com o mouse"]
const VIEW_ROW := [[&"change_view"], "primeira ou terceira pessoa"]  ## ADR-95
const MUSIC_ROW := [[&"mute_music"], "música"]  ## ADR-36
const GUN_ROW := [[&"swap_weapon"], "trocar arma (também na roda do mouse)"]  ## ADR-46, ADR-54
const FIRE_ROW := [[&"attack"], "com as chamas: segurar solta fogo para trás"]  ## ADR-51, ADR-54
const BAZOOKA_ROW := [[&"attack"], "arma pesada: munição nas caixas da pista"]  ## ADR-55
const SWORD_ROW := [[&"attack"], "corpo a corpo: toque dá um golpe · segurar gira até cansar"]  ## ADR-63, ADR-106
const GAMEPAD_KEYS := {
	&"accelerate": "L↑", &"brake": "L↓", &"steer_left": "L←", &"steer_right": "L→", &"dash": "B", &"lock": "R3",
	&"aim_up": "R↑", &"aim_down": "R↓", &"aim_left": "R←", &"aim_right": "R→", &"slow_motion": "A", &"attack": "RB", &"parry": "LB", &"swap_weapon": "Y", &"change_view": "L3",
}
const ARROWS := {"↑": Vector2.UP, "↓": Vector2.DOWN, "←": Vector2.LEFT, "→": Vector2.RIGHT}
const WEAPONS_ROW := [[&"weapon_1", &"weapon_2", &"weapon_3"], "primária · secundária · pesada"]  ## ADR-54

var referee: Node  ## joust_referee.gd (energia e brilho do capacete); opcional
var gun_available := false  ## mostra a troca de arma (ADR-46): qualquer arma além da lança
var fire_available := false  ## mostra o rastro de fogo (ADR-51)
var bazooka_available := false  ## mostra a bazuca (ADR-55)
var sword_available := false  ## mostra a espada (ADR-63)
var device := Device.KEYBOARD
var _time := 0.0
var _touched := false

var _until_draw := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_touched = MobileMode.active()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_touched = true
	elif event is InputEventKey:
		_touched = false
		device = Device.KEYBOARD
	elif event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.5):
		_touched = false
		device = Device.GAMEPAD


func _process(delta: float) -> void:
	_time += delta / maxf(Engine.time_scale, 0.01)
	visible = ViewMode.hints and not _touched
	_until_draw -= delta / maxf(Engine.time_scale, 0.01)
	if visible and _until_draw <= 0.0:
		_until_draw = 0.1  # é texto: dez vezes por segundo bastam (ADR-99)
		queue_redraw()


## Rótulo de uma ação: o que está no primeiro lugar dela (ADR-133).
static func key_label(action: StringName, on_gamepad: bool) -> String:
	if on_gamepad:
		return GAMEPAD_KEYS.get(action, "?")
	var list := KeyBindings.labels(action)
	return list[0] if not list.is_empty() else "?"


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var alpha := 1.0 if _time < BRIGHT_TIME else lerpf(1.0, DIM, clampf(_time - BRIGHT_TIME, 0.0, 1.5) / 1.5)
	var view := get_viewport_rect().size
	var line := 14.0
	var rows: Array = ROWS
	if device == Device.KEYBOARD:
		# Sem o mouse preso a lança não baixa (só no clique, ADR-35): mostra só pilotar e o convite.
		rows = MOUSE_ROWS if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else [CLICK_ROW] + ROWS.slice(0, 3) + [ROWS[5], ROWS[7]]
		if gun_available:
			rows = rows + [GUN_ROW]
		if fire_available:
			rows = rows + [FIRE_ROW]
		if bazooka_available:
			rows = rows + [BAZOOKA_ROW]
		if sword_available:
			rows = rows + [SWORD_ROW]
		if gun_available:
			rows = rows + [WEAPONS_ROW]
		rows = rows + [VIEW_ROW, MUSIC_ROW]
	else:
		if gun_available:
			rows = rows + [GUN_ROW]
		if fire_available:
			rows = rows + [FIRE_ROW]
		if bazooka_available:
			rows = rows + [BAZOOKA_ROW]
		if sword_available:
			rows = rows + [SWORD_ROW]
		rows = rows + [VIEW_ROW]
	if referee != null and not bool(referee.get("skills_allowed")):
		rows = rows.filter(func(r: Array) -> bool: return not (r[0][0] is StringName and r[0][0] == &"slow_motion"))
	var y := view.y - 10.0 - line * rows.size()
	for row: Array in rows:
		var x := 10.0
		var tint := INK
		var row_alpha := alpha
		if row == CLICK_ROW:
			tint = Color(1.0, 0.45, 0.4)
			row_alpha = maxf(alpha, 0.7 + 0.3 * sin(_time * 5.0))
		if row[0][0] is StringName and row[0][0] == &"slow_motion" and referee != null:
			var ready: bool = float(referee.get("energy")) >= float(referee.call("player").skill_cost) - 0.001
			row = [row[0], str(SkillCatalog.name_of(referee.call("player").skill)).to_lower()]
			if ready and not referee.call("skill_active", 0):
				tint = GOLD
				if referee.get("player_helmet_line"):
					row_alpha = 0.6 + 0.4 * sin(_time * 14.0)
		for label: String in _row_keys(row[0]):
			x = _keycap(font, x, y, label, tint, row_alpha) + 3.0
		draw_string_outline(font, Vector2(maxf(x + 3.0, LABEL_X), y + 9.0), row[1], HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, 3, Color(0.0, 0.0, 0.05, 0.7 * row_alpha))
		draw_string(font, Vector2(maxf(x + 3.0, LABEL_X), y + 9.0), row[1], HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE,
				Color(tint, 0.85 * row_alpha))
		y += line


## As teclas de uma linha. Linha de uma ação só mostra os dois lugares dela; o mouse, só preso.
func _row_keys(keys: Array) -> Array[String]:
	var out: Array[String] = []
	for key: Variant in keys:
		if not key is StringName:
			out.append(str(key))
		elif device == Device.GAMEPAD:
			out.append(key_label(key, true))
		else:
			var list := KeyBindings.labels(key, Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)
			if list.is_empty():
				list = KeyBindings.labels(key)
			out.append_array(list if keys.size() == 1 else list.slice(0, 1))
	return out


## Desenha uma tecla e devolve onde ela termina. Setas viram triângulos: a fonte da web não
## tem esses glifos.
func _keycap(font: Font, x: float, y: float, text: String, tint: Color, alpha: float) -> float:
	var arrow := ""
	if text.length() > 0 and ARROWS.has(text[-1]):
		arrow = text[-1]
		text = text.left(-1)
	var text_w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x if text != "" else 0.0
	var w := maxf(12.0, text_w + (7.0 if arrow != "" else 0.0) + 6.0)
	var rect := Rect2(x, y, w, 12.0)
	var color := Color(tint, alpha)
	draw_rect(rect, Color(0.0, 0.0, 0.0, 0.55 * alpha))
	draw_rect(rect, color, false, 1.0)
	if text != "":
		draw_string(font, Vector2(x + 3.0, y + 9.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, color)
	if arrow != "":
		var c := Vector2(x + w - 3.0 - 3.5, y + 6.0)
		var d: Vector2 = ARROWS[arrow]
		var side := Vector2(-d.y, d.x)
		draw_colored_polygon(PackedVector2Array([c + d * 3.0, c - d * 2.5 + side * 3.0, c - d * 2.5 - side * 3.0]), color)
	return x + w
