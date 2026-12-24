class_name HistoryPage
extends Control
## HISTÓRICO (ADR-134): os recordes em cima e as últimas partidas embaixo, do online e do roguelike.

const GOLD := Color(1.0, 0.82, 0.32)
const GREEN := Color(0.5, 0.95, 0.6)
const DIM := Color(0.98, 0.9, 0.84, 0.6)

var page: MenuPage
var _tabs := {}
var _records: HBoxContainer
var _list: VBoxContainer
var _scroll: ScrollContainer


static func open(on: Node) -> HistoryPage:
	var screen := HistoryPage.new()
	on.add_child(screen)
	return screen


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 50
	page = MenuPage.new("HISTÓRICO", "Fica guardado só neste aparelho.", queue_free)
	add_child(page)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	page.body.add_child(row)
	for tab: Array in [[History.ONLINE, "ONLINE"], [History.RUNS, "ROGUELIKE"]]:
		var b := MenuPage.button(tab[1], 110.0, show_kind.bind(tab[0]))
		_tabs[tab[0]] = b
		row.add_child(b)
	_records = HBoxContainer.new()
	_records.add_theme_constant_override("separation", 26)
	page.body.add_child(_records)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.body.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 1)
	_scroll.add_child(_list)
	show_kind(History.ONLINE if not History.entries(History.ONLINE).is_empty() else History.RUNS)
	if is_inside_tree():
		page.back.grab_focus()


func show_kind(kind: String) -> void:
	for k: String in _tabs:
		MenuPage.paint(_tabs[k], k == kind)
	for box: Control in [_records, _list]:
		for c in box.get_children():
			box.remove_child(c)
			c.queue_free()
	_scroll.scroll_vertical = 0
	var t := History.totals(kind)
	var online := kind == History.ONLINE
	var records := [["PARTIDAS", "count"], ["VITÓRIAS", "wins"], ["EM SEGUIDA", "streak"], ["MELHOR SEQUÊNCIA", "best_streak"], ["DERRUBADOS", "kills"]] if online \
			else [["CORRIDAS", "count"], ["VENCIDAS", "wins"], ["LUTA MAIS LONGE", "best"], ["DANO TOTAL", "dealt"]]
	for r: Array in records:
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", -2)
		box.add_child(MenuPage.label(str(int(t.get(r[1], 0))), 17, GOLD))
		box.add_child(MenuPage.label(r[0], 8, DIM))
		_records.add_child(box)
	var list := History.entries(kind)
	if list.is_empty():
		_list.add_child(MenuPage.label("Nenhuma partida ainda." if online else "Nenhuma corrida terminada ainda.", 11, DIM))
	for i in list.size():
		_list.add_child(_line(match_cells(list[i]) if online else run_cells(list[i]), int(list[i].get("at", 0)), i % 2 == 0))


## [resultado, cor, modo, detalhe] de uma partida online.
static func match_cells(e: Dictionary) -> Array:
	var mode := StringName(str(e.get("mode", "")))
	var nicks: Array = e.get("nicks", [])
	var others := ", ".join(nicks.slice(1).map(func(n: Variant) -> String: return str(n)))
	var result := ["DERROTA", TitleLogo.RED.lightened(0.25)]
	if e.get("left", false):
		result = ["SAIU", DIM]
	elif e.get("won", false):
		result = ["VITÓRIA", GREEN]
	elif e.get("draw", false):
		result = ["EMPATE", GOLD]
	elif mode == PvpMatch.ARENA:
		result = ["%dº LUGAR" % int(e.get("place", 0)), GOLD]
	var scores: Array = e.get("scores", [])
	var detail := ""
	match mode:
		PvpMatch.HUNT:
			detail = "com %s" % others if others != "" else "sozinho"
			if not e.get("won", false) and not e.get("left", false):
				detail = "etapa %d de 5, %s" % [int(e.get("stage", 0)) + 1, detail]
		PvpMatch.ARENA:
			detail = "%d pontos contra %s" % [int(scores[0]) if not scores.is_empty() else 0, others]
		_:
			detail = "%d x %d contra %s" % [int(scores[0]), int(scores[1]), others] if scores.size() > 1 else "contra %s" % others
	return result + [str(PvpMatch.MODES.get(mode, {}).get("name", "")), detail]


## [resultado, cor, luta, detalhe] de uma corrida.
static func run_cells(e: Dictionary) -> Array:
	var won: bool = e.get("won", false)
	var arms := " + ".join((e.get("weapons", []) as Array).map(func(w: Variant) -> String: return WeaponCatalog.short_of(StringName(str(w)))))
	return ["CAMPEÃO" if won else "CAIU", GREEN if won else TitleLogo.RED.lightened(0.25), "LUTA %d" % (int(e.get("level", 0)) + 1),
			"%s   •   %s" % [e.get("fight", ""), arms]]


func _line(cells: Array, at: int, shaded: bool) -> Control:
	var back := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(TitleLogo.CREAM, 0.05 if shaded else 0.0)
	style.set_content_margin_all(3.0)
	back.add_theme_stylebox_override("panel", style)
	back.mouse_filter = Control.MOUSE_FILTER_PASS
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	back.add_child(row)
	for c: Array in [[History.when(at), DIM, 70.0], [cells[0], cells[1], 64.0], [cells[2], TitleLogo.CREAM, 56.0], [cells[3], TitleLogo.CREAM, 0.0]]:
		var l := MenuPage.label(c[0], 10, c[1])
		l.clip_text = true
		l.custom_minimum_size.x = c[2]
		if c[2] == 0.0:
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		row.add_child(l)
	return back


func _input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		queue_free()
	elif event.is_action_pressed(&"ui_down", true) or event.is_action_pressed(&"ui_up", true):  # sem mouse, as setas rolam a lista
		if _list.size.y > _scroll.size.y:
			get_viewport().set_input_as_handled()
			_scroll.scroll_vertical += 36 if event.is_action(&"ui_down") else -36
