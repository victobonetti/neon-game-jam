class_name MobilityPanel
extends Control
## AJUSTE DA MOTO (ADR-179): os perfis no alto, os números por assunto, os testes do guia e o código para
## mandar o ajuste a alguém. Tudo vale na hora; o campo fica parado enquanto está aberto.

signal closed
signal left

const LEFT := 128.0
const TESTS := "TESTES"
const CODE := "CÓDIGO"

var tune: MobilityTune
var page: MenuPage
var _profiles: Array[Button] = []
var _scheme: Button
var _tabs := {}
var _at := ""
var _list: VBoxContainer
var _scroll: ScrollContainer
var _back_to: Button


func _init(p_tune: MobilityTune) -> void:
	tune = p_tune
	process_mode = PROCESS_MODE_ALWAYS
	page = MenuPage.new("AJUSTE DA MOTO", "", close)
	add_child(page)
	page.back.text = "PILOTAR"
	_back_to = MenuPage.button("", 150.0, func() -> void:
		tune.use(tune.base)
		show_group(_at))
	page.foot.add_child(_back_to)
	page.foot.add_child(MenuPage.button("MENU INICIAL", 104.0, func() -> void: left.emit()))
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	page.body.add_child(top)
	for i in MobilityTune.NAMES.size():
		var b := MenuPage.button(MobilityTune.NAMES[i], 74.0, func() -> void:
			tune.use(i)
			show_group(_at))
		_profiles.append(b)
		top.add_child(b)
	_scheme = MenuPage.button("", 180.0, func() -> void:
		tune.scheme = (tune.scheme + 1) % MobilityTune.SCHEMES.size()
		show_group(_at))
	top.add_child(_scheme)
	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 10)
	page.body.add_child(columns)
	var side := VBoxContainer.new()
	side.custom_minimum_size.x = LEFT
	side.add_theme_constant_override("separation", 2)
	columns.add_child(side)
	var groups: Array[String] = []
	for row in MobilityTune.ROWS:
		if not groups.has(row[0]):
			groups.append(row[0])
	for name: String in groups + ([TESTS, CODE] as Array[String]):
		var b := MenuPage.button(name, LEFT, show_group.bind(name))
		b.add_theme_font_size_override("font_size", 10)
		_tabs[name] = b
		side.add_child(b)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	columns.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 4)
	_scroll.add_child(_list)
	show_group("PLANADOR" if tune.scheme == MobilityTune.HOVER else "DIREÇÃO")


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.back.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func close() -> void:
	if is_queued_for_deletion():
		return
	closed.emit()
	queue_free()


func show_group(name: String) -> void:
	if name != _at:
		_scroll.scroll_vertical = 0
	_at = name
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	match name:
		TESTS:
			_show_tests()
		CODE:
			_show_code()
		_:
			for row in MobilityTune.ROWS:
				if row[0] == name:
					_list.add_child(_row(row))
	_refresh()


func _refresh() -> void:
	page.subtitle.text = MobilityTune.ABOUT[tune.base]
	for i in _profiles.size():
		MenuPage.paint(_profiles[i], i == tune.base)
	for name: String in _tabs:
		MenuPage.paint(_tabs[name], name == _at)
	_scheme.text = ["DIREÇÃO: WASD PELA CÂMERA", "DIREÇÃO: PELO GUIDÃO", "DIREÇÃO: DESLIZA DE LADO"][tune.scheme]
	_scheme.add_theme_font_size_override("font_size", 9)
	_back_to.text = "VOLTAR AO %s" % MobilityTune.NAMES[tune.base]
	_back_to.disabled = not tune.is_changed()


func _row(row: Array) -> Control:
	var key: StringName = row[1]
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	var line := HBoxContainer.new()
	box.add_child(line)
	var name := MenuPage.label(row[2], 10, TitleLogo.CREAM)
	name.custom_minimum_size.x = 150.0
	line.add_child(name)
	var slider := HSlider.new()
	slider.min_value = row[4]
	slider.max_value = row[5]
	slider.step = row[6]
	slider.value = tune.num(key)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size.y = 20.0
	_dress(slider)
	line.add_child(slider)
	var value := MenuPage.label("", 10, TitleLogo.CREAM)
	value.custom_minimum_size.x = 66.0
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	line.add_child(value)
	var write := func() -> void:
		value.text = "%s %s" % [String.num(tune.num(key), 3).trim_suffix(".0").replace(".", ","), row[3]]
		value.add_theme_color_override("font_color", MenuPage.GOLD if tune.changed(key) else TitleLogo.CREAM)
	write.call()
	slider.value_changed.connect(func(v: float) -> void:
		tune.put(key, v)
		write.call()
		_refresh())
	if row[7] != "":
		box.add_child(MenuPage.label(row[7], 8, Color(TitleLogo.CREAM, 0.6)))
	return box


func _dress(slider: HSlider) -> void:
	var rail := StyleBoxFlat.new()
	rail.bg_color = MenuPage.EDGE
	rail.content_margin_top = 2.0
	rail.content_margin_bottom = 2.0
	slider.add_theme_stylebox_override("slider", rail)
	var full := StyleBoxFlat.new()
	full.bg_color = TitleLogo.RED
	slider.add_theme_stylebox_override("grabber_area", full)
	slider.add_theme_stylebox_override("grabber_area_highlight", full)
	var knob := Image.create(7, 15, false, Image.FORMAT_RGBA8)
	knob.fill(TitleLogo.CREAM)
	for icon: StringName in [&"grabber", &"grabber_highlight", &"grabber_disabled"]:
		slider.add_theme_icon_override(icon, ImageTexture.create_from_image(knob))


func _show_tests() -> void:
	_line(["TESTE", "ATUAL" if tune.scheme == MobilityTune.HOVER else "GUIA", "ESTE AJUSTE"], 9, Color(TitleLogo.CREAM, 0.6))
	for r in MobilityTrials.run(tune):
		_line([r.name, r.guide, r.got], 10, TitleLogo.CREAM)
	var why := MenuPage.label("O jogo faz estes testes na conta, sem você pilotar.\nMude um número por vez e volte aqui.", 9, Color(TitleLogo.CREAM, 0.6))
	_list.add_child(why)


func _line(words: Array, big: int, color: Color) -> void:
	var line := HBoxContainer.new()
	for i in 3:
		var l := MenuPage.label(words[i], big, MenuPage.GOLD if i == 2 and big > 9 else color)
		l.custom_minimum_size.x = [156.0, 102.0, 100.0][i]
		line.add_child(l)
	_list.add_child(line)


func _show_code() -> void:
	_list.add_child(MenuPage.label("Este texto é o seu ajuste inteiro. Copie e mande para comparar,\nou cole aqui o de outra pessoa.", 10, TitleLogo.CREAM))
	var edit := LineEdit.new()
	edit.text = tune.code()
	edit.select_all_on_focus = true
	edit.custom_minimum_size.y = 28.0
	edit.add_theme_font_size_override("font_size", 10)
	MenuPage.paint_edit(edit)
	_list.add_child(edit)
	TouchTextField.attach(edit)
	var said := MenuPage.label("", 10, MenuPage.GOLD)
	var use := func(text: String) -> void:
		if tune.read(text):
			show_group(CODE)
		else:
			said.text = "Esse código não vale. Ele começa com %s" % MobilityTune.PREFIX
			said.add_theme_color_override("font_color", MenuPage.ALERT)
	edit.text_submitted.connect(use)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.add_child(MenuPage.button("COPIAR", 100.0, func() -> void:
		DisplayServer.clipboard_set(tune.code())
		said.text = "Copiado."
		said.add_theme_color_override("font_color", MenuPage.GOOD)))
	row.add_child(MenuPage.button("USAR O COLADO", 130.0, func() -> void: use.call(edit.text)))
	_list.add_child(row)
	_list.add_child(said)
