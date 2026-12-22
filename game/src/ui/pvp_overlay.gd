extends "res://src/ui/campaign_overlay.gd"
## Telas da partida online (ADR-77), por cima do lobby e da luta: cartas (as mesmas do roguelike,
## mas quem embaralha é o servidor), placar, contagem para largar, resultado e revanche.

const RIVAL := Color(1.0, 0.45, 0.35)
const REASONS := {"queda": "O rival caiu da conexão", "parou": "Sem sinal de um dos lados", "luta": ""}

var client: Node  ## PvpClient
var in_fight := false  ## há uma luta na tela: mostra placar e contagem
var _clock_label: Label
var _deadline := 0.0  ## s locais em que as cartas vencem
var _last_count := 0
var _note := ""
var _asked_leave := false


func clear() -> void:
	close_panel()
	in_fight = false
	_note = ""


func close_panel() -> void:
	_choosing = false
	_asked_leave = false
	_clock_label = null
	if _panel != null:
		_panel.queue_free()
		_panel = null


## Texto pequeno no alto até a próxima tela.
func note(text: String) -> void:
	_note = text


func _seconds() -> float:
	return Time.get_ticks_msec() / 1000.0


func _free_mouse() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


# --- Cartas -------------------------------------------------------------------------------------

func show_cards() -> void:
	in_fight = false
	_free_mouse()
	run = client.get("run")
	_asked_leave = false
	var data: Dictionary = client.get("cards_data")
	_deadline = _seconds() + float(data.left)
	if int(data.picks) > 0 and not run.cards.is_empty():
		super()
	else:
		_choosing = false
		_open_panel("CARTA ESCOLHIDA", "Esperando %s escolher..." % client.get("rival_nick"), GOLD, 20)
	var box: VBoxContainer = _panel.get_child(0).get_child(0)
	var them: PvpRun = client.get("rival_run")
	var arms := ", ".join(them.weapons.map(func(w: StringName) -> String: return WeaponCatalog.name_of(w)))
	var ups := ", ".join(them.taken.map(func(u: StringName) -> String: return UpgradeCatalog.find(u).name))
	var theirs := _label("%s TEM: %s%s" % [client.get("rival_nick"), arms, "   •   " + ups if ups != "" else ""], 8, RIVAL)
	theirs.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	theirs.custom_minimum_size = Vector2(CARD_SIZE.x * 3.0, 0)
	box.add_child(theirs)
	# Relógio e saída nos cantos: a altura da tela é das cartas.
	_clock_label = _label("", 18, GOLD)
	_panel.add_child(_clock_label)
	_clock_label.position = Vector2(12, 6)
	var out := _button("DESISTIR", _confirm_leave)
	out.custom_minimum_size = Vector2(70, 18)
	out.add_theme_font_size_override("font_size", 9)
	_panel.add_child(out)
	out.position = Vector2(get_viewport_rect().size.x - 82.0, 8.0)


func _open_panel(title: String, subtitle: String, color: Color, size: int = 28) -> VBoxContainer:
	var box := super(title, subtitle, color, size)
	(_panel as ColorRect).color.a = 0.9 if not in_fight else 0.72
	return box


func _cards_title() -> String:
	var data: Dictionary = client.get("cards_data")
	if int(data.round) == 0:
		return "ARSENAL INICIAL: ESCOLHA %d" % int(data.picks) if int(data.picks) > 1 else "MAIS UMA CARTA"
	return "ESCOLHA UMA CARTA"


func _cards_help() -> String:
	var data: Dictionary = client.get("cards_data")
	var times := "duas vezes cada: você perdeu o último" if bool(data.bonus) else "uma vez cada"
	return "1, 2, 3 escolhem   •   Q, W, E trocam a carta (%s)" % times


func _cards_note() -> String:
	var data: Dictionary = client.get("cards_data")
	return "%s   •   ROUND %d em %s%s" % [_score_text(), int(data.round) + 1, CampaignRun.MAPS.get(StringName(str(data.map)), "?"),
			"   •   PONTO DA PARTIDA" if bool(data.match_point) else ""]


func _score_text() -> String:
	var s: Array[int] = client.get("scores")
	return "%s %d x %d %s" % [client.get("nick"), s[0], s[1], client.get("rival_nick")]


## Quem dá as cartas é o servidor: aqui só vai o pedido, e a mesa nova chega de lá.
func _pick(i: int) -> void:
	if not _choosing or i >= run.cards.size():
		return
	_choosing = false
	client.call("send", {"m": "pick", "i": i})


func _reroll(i: int) -> void:
	if _choosing and i < run.rerolled.size() and not run.rerolled[i]:
		client.call("send", {"m": "reroll", "i": i})


# --- Fim de round e de partida ------------------------------------------------------------------

func show_round_end(winner: int, reason: String) -> void:
	_free_mouse()
	if _asked_leave:
		close_panel()
	in_fight = false  # o placar vai no aviso
	var title: String = "EMPATE" if winner < 0 else ("ROUND SEU!" if winner == 0 else "ROUND DE %s" % client.get("rival_nick"))
	var why: String = REASONS.get(reason, "")
	banner(title, why if why != "" else _score_text())


func show_match_end(won: bool, reason: String) -> void:
	in_fight = false
	_free_mouse()
	_note = ""
	var why: String = _score_text()
	if reason == "sumiu" or reason == "desistiu":
		why += "   •   %s saiu da partida" % client.get("rival_nick")
	var box := _open_panel("VITÓRIA!" if won else "DERROTA", why, GOLD if won else RED)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	if reason == "placar":
		var again := _button("↻  REVANCHE", func() -> void: pass)
		again.name = "Rematch"
		again.pressed.connect(func() -> void:
			again.disabled = true
			again.text = "ESPERANDO..."
			client.call("send", {"m": "rematch"}))
		row.add_child(again)
	row.add_child(_button("SAIR", _leave))


## O rival saiu da tela de resultado: não há com quem fazer revanche.
func rival_left() -> void:
	_note = "%s SAIU" % client.get("rival_nick")
	if _panel != null:
		var again := _panel.find_child("Rematch", true, false) as Button
		if again != null:
			again.disabled = true
			again.text = "SEM RIVAL"


## Esc no meio da luta: pergunta antes de entregar a partida. A luta não para.
func ask_leave() -> void:
	if _asked_leave:
		close_panel()
	elif _panel == null:
		_confirm_leave()


func _confirm_leave() -> void:
	_free_mouse()
	var from_cards := _clock_label != null
	var box := _open_panel("DESISTIR DA PARTIDA?", "A luta não para enquanto você decide.", RED, 20)
	_choosing = false
	_clock_label = null
	_asked_leave = true
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	row.add_child(_button("VOLTAR", func() -> void:
		if from_cards:
			show_cards_again()
		else:
			close_panel()))
	row.add_child(_button("DESISTIR", _leave))


func show_cards_again() -> void:
	var left := _deadline - _seconds()
	show_cards()
	_deadline = _seconds() + left


func _leave() -> void:
	client.call("leave")
	get_tree().paused = false
	get_tree().change_scene_to_file("res://src/ui/pvp_lobby.tscn")


# --- Desenho ------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	super(delta)
	if _clock_label != null and is_instance_valid(_clock_label):
		_clock_label.text = "%d s" % ceili(maxf(0.0, _deadline - _seconds()))


func _draw() -> void:
	super()
	if client == null:
		return
	var font := ThemeDB.fallback_font
	var view := get_viewport_rect().size
	if in_fight:
		_draw_score(font, view)
		var left: float = float(client.get("t0")) - float(client.call("now"))
		if left == INF:
			_center(font, "ESPERANDO %s..." % client.get("rival_nick"), view.y * 0.36, 16, GOLD)
		elif left > -0.8:
			var n := mini(3, ceili(left))
			if n != _last_count:
				_last_count = n
				if is_inside_tree():
					Sfx.play(self, &"locked" if n > 0 else &"boost", -6.0)
			var part := left - floorf(left)
			_center(font, str(n) if n > 0 else "JÁ!", view.y * 0.4, int(44 + 24 * part), Color(GOLD, 1.0 if n > 0 else clampf((left + 0.8) / 0.4, 0.0, 1.0)))
	var warn := _note
	if bool(client.call("lost")):
		warn = "CONEXÃO CAIU: VOLTANDO..."
	elif not bool(client.get("rival_online")):
		warn = "%s CAIU DA CONEXÃO: ESPERANDO VOLTAR..." % client.get("rival_nick")
	if warn != "":
		_center(font, warn, 40, 11, RED)


## Placar: nomes e uma bolinha por round para ganhar.
func _draw_score(font: Font, view: Vector2) -> void:
	var s: Array[int] = client.get("scores")
	var need := int(client.get("best_of")) / 2 + 1
	var mid := view.x * 0.5
	for side in 2:
		var color := CYAN if side == 0 else RIVAL
		var dir := -1.0 if side == 0 else 1.0
		for k in need:
			var at := Vector2(mid + dir * (10.0 + k * 11.0), 12.0)
			draw_circle(at, 4.5, Color(0, 0, 0, 0.7))
			draw_circle(at, 3.2, color if k < s[side] else Color(color, 0.25))
		var text := str(client.get("nick") if side == 0 else client.get("rival_nick"))
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		var x := mid + dir * (16.0 + need * 11.0) - (w if side == 0 else 0.0)
		draw_string_outline(font, Vector2(x, 16), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, 4, Color(0, 0, 0, 0.85))
		draw_string(font, Vector2(x, 16), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, color)
