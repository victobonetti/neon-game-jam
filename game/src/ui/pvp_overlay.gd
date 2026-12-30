extends "res://src/ui/campaign_overlay.gd"
## Telas da partida online (ADR-77), por cima do lobby e da luta: cartas (as mesmas do roguelike,
## mas quem embaralha é o servidor), placar, contagem para largar, resultado e revanche.

const RIVAL := Color(1.0, 0.45, 0.35)
const REASONS := {"queda": "Conexão perdida", "parou": "Sem sinal de um dos lados", "luta": ""}
const RIVAL_NAMES := 4  ## melhorias do rival que cabem na linha dele
const FALL_NOTE := 3.0  ## s do aviso de quem caiu

var client: Node  ## PvpClient
var in_fight := false  ## há uma luta na tela: mostra placar e contagem
var fight: Node3D  ## a sessão da luta, para a vida dos chefes e quem está de pé
var _table := {}  ## tabela de pontos do fim do round
var _falls := {}  ## jogador → até quando mostrar que caiu
var _clock_label: Label
var _deadline := 0.0  ## s locais em que as cartas vencem
var _last_count := 0
var _note := ""
var _flash_text := ""  ## aviso curto na luta: câmera lenta
var _flash_until := 0.0
var _asked_leave := false


var _garage: BikePage  ## a troca de moto antes da revanche (ADR-189)


func clear() -> void:
	close_panel()
	in_fight = false
	_table = {}
	_note = ""


func close_panel() -> void:
	if is_instance_valid(_garage):
		_garage.queue_free()  # a revanche começou com a escolha aberta
	_choosing = false
	_asked_leave = false
	_clock_label = null
	if _panel != null:
		_panel.queue_free()
		_panel = null


## Texto pequeno no alto até a próxima tela.
func note(text: String) -> void:
	_note = text


func flash_note(text: String) -> void:
	_flash_text = text
	_flash_until = _seconds() + 1.6


func _mode() -> StringName:
	return client.get("mode")


func _nicks() -> Array[String]:
	return client.get("nicks")


func _color_of(i: int) -> Color:
	var palettes: Array = load("res://src/core/pvp_session.gd").PLAYER_PALETTES
	return CYAN if i == 0 else (palettes[client.get("slots")[i] % palettes.size()].blue as Color).lerp(Color.WHITE, 0.4)


## Voltou para a partida no meio de um round.
func show_wait() -> void:
	if fight == null:
		_open_panel("ROUND EM ANDAMENTO", "Você volta no próximo.", GOLD, 20)


func note_fall(i: int) -> void:
	_falls[i] = _seconds() + FALL_NOTE


func _seconds() -> float:
	return Time.get_ticks_msec() / 1000.0


func _free_mouse() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


# --- Cartas -------------------------------------------------------------------------------------

func show_cards() -> void:
	in_fight = false
	_table = {}
	_free_mouse()
	run = client.get("run")
	_asked_leave = false
	var data: Dictionary = client.get("cards_data")
	_deadline = _seconds() + float(data.left)
	if int(data.picks[0]) > 0 and not run.cards.is_empty():
		super()
	else:
		_choosing = false
		var late: Array[String] = []
		for i in range(1, _nicks().size()):
			if int(data.picks[i]) > 0:
				late.append(_nicks()[i])
		_open_panel("CARTA ESCOLHIDA", "Esperando %s escolher..." % " e ".join(late) if not late.is_empty() else "Tudo pronto.", GOLD, 20)
	var box: VBoxContainer = _panel.get_child(0).get_child(0)
	var runs: Array[PvpRun] = client.get("runs")
	var lines: Array[String] = []
	for i in range(1, runs.size()):
		var held: Array = runs[i].weapons.map(func(w: StringName) -> String: return WeaponCatalog.short_of(w))
		held.append(SkillCatalog.DATA[runs[i].skill].short)
		held.append("moto %s" % BikeCatalog.name_of(runs[i].bike))
		var text := ", ".join(held)
		if runs.size() == 2 and not runs[i].taken.is_empty():  # com mais gente não cabe a lista toda
			var names := runs[i].taken.map(func(u: StringName) -> String: return UpgradeCatalog.find(u).name)
			text += "   •   " + ", ".join(names.slice(-RIVAL_NAMES))
			if names.size() > RIVAL_NAMES:
				text += " e mais %d" % (names.size() - RIVAL_NAMES)
		lines.append("%s: %s" % [_nicks()[i], text])
	if not lines.is_empty():
		var theirs := _label("   •   ".join(lines), 8, CYAN if _mode() == PvpMatch.HUNT else RIVAL)
		theirs.add_theme_constant_override("outline_size", 0)
		theirs.clip_text = true
		theirs.custom_minimum_size = Vector2(ChoiceCard.SIZE.x * 3.0, 0)
		box.add_child(theirs)
	box.add_theme_constant_override("separation", 3)
	# Relógio e saída nos cantos: a altura da tela é das cartas.
	_clock_label = _label("", 18, GOLD)
	_panel.add_child(_clock_label)
	_clock_label.position = Vector2(12, 6)
	var out := _button("DESISTIR", _confirm_leave)
	out.custom_minimum_size = Vector2(70, 18)
	out.add_theme_font_size_override("font_size", 9)
	_panel.add_child(out)
	out.position = Vector2(get_viewport_rect().size.x - (122.0 if MobileMode.active() else 112.0), 8.0)  # ao lado da engrenagem


func _open_panel(title: String, subtitle: String, color: Color, size: int = 28) -> VBoxContainer:
	var box := super(title, subtitle, color, size)
	(_panel as ColorRect).color.a = 0.9 if not in_fight else 0.72
	_panel.add_child(GearButton.make(open_settings))
	return box


func _cards_title() -> String:
	return super()


func _cards_help() -> String:
	var data: Dictionary = client.get("cards_data")
	var extra := int(data.bonus)
	var times: String = ["uma vez cada", "duas vezes cada: ajuda para quem está atrás", "três vezes cada: ajuda para quem está atrás"][clampi(extra, 0, 2)]
	if run.choosing_heavy():
		return super()
	return "1, 2, 3 escolhem   •   Q, W, E trocam (%s)" % times


func _cards_note() -> String:
	var data: Dictionary = client.get("cards_data")
	var map: String = CampaignRun.MAPS.get(StringName(str(data.map)), "?")
	match _mode():
		PvpMatch.HUNT:
			return "ETAPA %d DE 5: %s em %s   •   %s" % [int(data.stage) + 1, _boss_names(data.bosses), map, _lives_text()]
		PvpMatch.ARENA:
			return "%s   •   ROUND %d DE %d em %s%s" % [_score_text(), int(data.round) + 1, int(client.get("best_of")), map,
					"   •   VALE O DOBRO" if bool(data.match_point) else ""]
	return "%s   •   ROUND %d em %s%s" % [_score_text(), int(data.round) + 1, map, "   •   PONTO DA PARTIDA" if bool(data.match_point) else ""]


func _boss_names(list: Array) -> String:
	return " e ".join(list.map(func(b: Variant) -> String: return CampaignRun.BOSSES[StringName(str(b))].name))


func _lives_text() -> String:
	var n := int(client.get("lives"))
	return "ÚLTIMA VIDA DA EQUIPE" if n == 1 else "%d VIDAS DA EQUIPE" % n


func _score_text() -> String:
	var s: Array[int] = client.get("scores")
	var names := _nicks()
	if _mode() == PvpMatch.DUEL:
		return "%s %d x %d %s" % [names[0], s[0], s[1], names[1]]
	return "   ".join(range(names.size()).map(func(i: int) -> String: return "%s %d" % [names[i], s[i]]))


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

func show_round_end(msg: Dictionary) -> void:
	_free_mouse()
	if _asked_leave:
		close_panel()
	in_fight = false  # o placar vai no aviso
	var winner := int(msg.winner)
	var why: String = REASONS.get(str(msg.reason), "")
	match _mode():
		PvpMatch.HUNT:
			if winner == 0:
				banner("CHEFE DERROTADO!", "Dano da equipe neste round")
			else:
				banner("A EQUIPE CAIU", _lives_text() if int(client.get("lives")) > 0 else "Acabaram as vidas")
		PvpMatch.ARENA:
			banner("EMPATE" if winner < 0 else ("ROUND SEU!" if winner == 0 else "ROUND DE %s" % _nicks()[winner]), why)
		_:
			var title: String = "EMPATE" if winner < 0 else ("ROUND SEU!" if winner == 0 else "ROUND DE %s" % _nicks()[winner])
			banner(title, why if why != "" else _score_text())
			return
	_table = {"gain": msg.gain, "since": _seconds()}


func show_match_end(msg: Dictionary) -> void:
	in_fight = false
	_table = {}
	_free_mouse()
	_note = ""
	var mode := _mode()
	var won := int(msg.winner) == 0
	var place := (msg.ranks as Array).map(func(v: Variant) -> int: return int(v)).find(0) + 1
	var title := "VITÓRIA!" if won else ("%dº LUGAR" % place if mode == PvpMatch.ARENA else "DERROTA")
	var why := _score_text() if mode == PvpMatch.DUEL else ""
	if mode == PvpMatch.HUNT:
		why = "Todos os chefes caíram." if won else "A equipe chegou à etapa %d de 5." % (int(msg.stage) + 1)
	if str(msg.reason) != "placar":
		why += "   •   Os outros saíram da partida"
	var box := _open_panel(title, why, GOLD if won else RED)
	if mode != PvpMatch.DUEL:
		box.add_child(_rank_table(msg))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	if str(msg.reason) == "placar":
		var again := _button("↻  REVANCHE" if mode != PvpMatch.HUNT else "↻  DE NOVO", func() -> void: pass)
		again.name = "Rematch"
		again.pressed.connect(func() -> void:
			again.disabled = true
			again.text = "ESPERANDO..."
			client.call("send", {"m": "rematch"}))
		row.add_child(again)
		var swap := _button("MOTO: %s" % BikeCatalog.name_of(BikeCatalog.chosen), func() -> void: pass)
		swap.name = "Swap"
		swap.pressed.connect(func() -> void:
			var sample := PvpRun.new()
			sample.health = (client.get("run") as PvpRun).health
			_garage = BikePage.open(self, SkillCatalog.chosen, sample, func() -> void:
				swap.text = "MOTO: %s" % BikeCatalog.name_of(BikeCatalog.chosen)
				var pick := SkillCatalog.wish()
				pick["m"] = "skill"
				client.call("send", pick)))
		row.add_child(swap)
	if bool(msg.get("host", false)):
		row.add_child(_button("MUDAR REGRAS", func() -> void: client.call("send", {"m": "lobby"})))
	row.add_child(_button("SAIR", _leave))


func _rank_table(msg: Dictionary) -> GridContainer:
	var grid := GridContainer.new()
	var arena := _mode() == PvpMatch.ARENA
	grid.columns = 5 if arena else 4
	grid.add_theme_constant_override("h_separation", 22)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	for head: String in (["", "", "PONTOS", "DERRUBOU", "DANO"] if arena else ["", "", "DERRUBOU", "DANO"]):
		grid.add_child(_label(head, 9, Color(INK, 0.6)))
	var place := 0
	for v: Variant in msg.ranks:
		var i := int(v)
		place += 1
		var color := _color_of(i)
		grid.add_child(_label("%dº" % place, 13, color))
		grid.add_child(_label(_nicks()[i], 13, color))
		if arena:
			grid.add_child(_label(str(int(msg.scores[i])), 13, GOLD))
		grid.add_child(_label(str(int(msg.kills[i])), 13, INK))
		grid.add_child(_label(str(int(msg.damage[i])), 13, INK))
	return grid


## Alguém saiu de vez. Sem gente bastante não há revanche.
func rival_left(who: String) -> void:
	_note = "%s SAIU" % who
	if _panel != null and _nicks().size() <= 2 and _mode() != PvpMatch.HUNT:
		var again := _panel.find_child("Rematch", true, false) as Button
		if again != null:
			again.disabled = true
			again.text = "SEM RIVAL"


## As configurações também entre os rounds (ADR-123): cartas, espera e resultado.
func open_settings() -> void:
	if not SettingsPanel.is_open(get_tree()):
		SettingsPanel.open(self, false, _confirm_leave if _clock_label != null else Callable())


## Fecha a pergunta de sair, se ela está na tela.
func cancel_leave() -> bool:
	if not _asked_leave:
		return false
	close_panel()
	return true


## Sair no meio da luta: pergunta antes de entregar a partida. A luta não para.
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
	MatchLoader.cancel()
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
		match _mode():
			PvpMatch.DUEL:
				_draw_score(font, view)
			_:
				_draw_list(font)
				_draw_bosses(font, view)
		var left: float = float(client.get("t0")) - float(client.call("now"))
		if left == INF:
			_center(font, "ESPERANDO OS OUTROS..." if _nicks().size() > 1 else "PREPARANDO...", view.y * 0.36, 16, GOLD)
		elif left > -0.8:
			var n := mini(3, ceili(left))
			if n != _last_count:
				_last_count = n
				if is_inside_tree():
					Sfx.play(self, &"locked" if n > 0 else &"boost", -6.0)
			var part := left - floorf(left)
			_center(font, str(n) if n > 0 else "JÁ!", view.y * 0.4, int(44 + 24 * part), Color(GOLD, 1.0 if n > 0 else clampf((left + 0.8) / 0.4, 0.0, 1.0)))
	if in_fight and _seconds() < _flash_until:
		_center(font, _flash_text, view.y * 0.24, 12, Color(GOLD, clampf((_flash_until - _seconds()) * 3.0, 0.0, 1.0)))
	var warn := _note
	if bool(client.call("lost")):
		warn = "CONEXÃO CAIU: VOLTANDO..."
	else:
		var flags: Array[bool] = client.get("online_flags")
		var off := flags.find(false)
		if off > 0 and off < _nicks().size():
			warn = "%s CAIU DA CONEXÃO: ESPERANDO VOLTAR..." % _nicks()[off]
	if not _table.is_empty():
		_draw_table(font, view)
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
		var text := _nicks()[side]
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		var x := mid + dir * (16.0 + need * 11.0) - (w if side == 0 else 0.0)
		draw_string_outline(font, Vector2(x, 16), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, 4, Color(0, 0, 0, 0.85))
		draw_string(font, Vector2(x, 16), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, color)


func _text_at(font: Font, at: Vector2, text: String, size: int, color: Color) -> void:
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, Color(0, 0, 0, 0.85 * color.a))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


## Arena e caçada: um nome por linha no canto, com pontos; quem caiu fica apagado, quem lidera
## sozinho leva a coroa (vale um ponto a mais).
func _draw_list(font: Font) -> void:
	var names := _nicks()
	var s: Array[int] = client.get("scores")
	var arena := _mode() == PvpMatch.ARENA
	var fighters: Array = fight.get("referee").get("fighters") if fight != null and is_instance_valid(fight) else []
	var data: Dictionary = client.get("round_data")
	var y := 16.0
	var head := "ROUND %d DE %d%s" % [int(data.get("n", 0)) + 1, int(client.get("best_of")), "  VALE O DOBRO" if bool(data.get("match_point", false)) else ""] \
			if arena else "ETAPA %d DE 5   %s" % [int(client.get("stage")) + 1, _lives_text()]
	_text_at(font, Vector2(8, y), head, 9, GOLD)
	for i in names.size():
		y += 13.0
		var down: bool = i < fighters.size() and fighters[i].get("down")
		var color := _color_of(i)
		if down:
			color = Color(color.lerp(Color(0.4, 0.4, 0.4), 0.6), 0.75)
		var text := names[i] + ("  %d" % s[i] if arena else "") + ("  CAIU" if down else "")
		_text_at(font, Vector2(20, y), text, 10, color)
		if arena and int(data.get("crown", -1)) == i:
			var c := Vector2(12, y - 4)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-5, 3), c + Vector2(-5, -3), c + Vector2(-2, 0), c + Vector2(0, -5), c + Vector2(2, 0),
					c + Vector2(5, -3), c + Vector2(5, 3)]), GOLD)
		elif not arena and not down and i < fighters.size():
			var life := minf(float(fighters[i].get("rider")) / float(fighters[i].get("max_rider")), float(fighters[i].get("machine")) / float(fighters[i].get("max_machine")))
			draw_rect(Rect2(8, y - 8, 8, 8), Color(0, 0, 0, 0.7))
			draw_rect(Rect2(9, y - 1 - 6 * clampf(life, 0, 1), 6, 6 * clampf(life, 0, 1)), color if life > 0.35 else RED)
	for i: int in _falls.keys():
		if _seconds() > float(_falls[i]):
			_falls.erase(i)
	if not _falls.is_empty() and _banner_t < 0.0:
		var who := _falls.keys().map(func(i: int) -> String: return "VOCÊ" if i == 0 else names[i] if i < names.size() else "?")
		_center(font, " E ".join(who) + (" CAIU" if who.size() == 1 else " CAÍRAM"), 78, 13, RED)
	if fight != null and is_instance_valid(fight) and fight.get("spectator") != null:
		var watching := int(fight.get("spectator").get("watching"))
		if watching > 0 and watching < names.size():
			_center(font, "ASSISTINDO %s   •   clique ou espaço troca" % names[watching], get_viewport_rect().size.y - 14.0, 10, INK)


## Barras dos chefes no alto: piloto em cima, moto embaixo.
func _draw_bosses(font: Font, view: Vector2) -> void:
	if fight == null or not is_instance_valid(fight):
		return
	var fighters: Array = fight.get("referee").get("fighters")
	var list := fighters.filter(func(f: Object) -> bool: return f.get("is_boss") and not f.get("down"))
	var w := 150.0
	for k in list.size():
		var f: Object = list[k]
		var x := view.x * 0.5 - (w + 12.0) * list.size() * 0.5 + (w + 12.0) * k + 6.0
		var name: String = f.get("node").get("title")
		_text_at(font, Vector2(x, 38), name, 9, INK)
		for row in 2:
			var ratio := clampf(float(f.get("rider" if row == 0 else "machine")) / float(f.get("max_rider" if row == 0 else "max_machine")), 0.0, 1.0)
			draw_rect(Rect2(x, 42 + row * 6, w, 5), Color(0, 0, 0, 0.7))
			draw_rect(Rect2(x + 1, 43 + row * 6, (w - 2) * ratio, 3), Color(1.0, 0.7, 0.25) if row == 0 else CYAN)


## Fim de round: quanto cada um ganhou e o total, do primeiro ao último.
func _draw_table(font: Font, view: Vector2) -> void:
	var names := _nicks()
	var s: Array[int] = client.get("scores")
	var arena := _mode() == PvpMatch.ARENA
	var order := range(names.size())
	order.sort_custom(func(a: int, b: int) -> bool: return s[a] > s[b] if s[a] != s[b] else a < b)
	var top := view.y * 0.36
	draw_rect(Rect2(view.x * 0.5 - 130, top - 6, 260, 22.0 * names.size() + 10.0), Color(0.02, 0.02, 0.06, 0.8))
	for row in order.size():
		var i: int = order[row]
		var y := top + 14.0 + 22.0 * row
		_text_at(font, Vector2(view.x * 0.5 - 116, y), "%dº  %s" % [row + 1, names[i]], 14, _color_of(i))
		var gain := int(_table.gain[i])
		_text_at(font, Vector2(view.x * 0.5 + 40, y), "+%d" % gain, 14, GOLD if gain > 0 else Color(INK, 0.5))
		if arena:
			_text_at(font, Vector2(view.x * 0.5 + 90, y), str(s[i]), 14, INK)
