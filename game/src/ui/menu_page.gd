class_name MenuPage
extends Control
## A moldura de todo submenu (ADR-123): título, conteúdo e rodapé sempre no mesmo lugar, na mesma coluna
## do menu inicial. O botão de voltar é o primeiro do rodapé; a engrenagem fica no canto de cima.

## As cores que não são do menu inicial (TitleLogo e TitleFrame), num lugar só (ADR-163).
const GOLD := Color(1.0, 0.82, 0.32)  ## destaque, valor mudado
const GOOD := Color(0.5, 0.95, 0.6)  ## vitória
const ALERT := Color(1.0, 0.4, 0.35)  ## erro, aviso
const FIELD := Color(0.09, 0.08, 0.09)  ## dentro de botões e caixas
const EDGE := Color(0.3, 0.25, 0.25)  ## borda parada

const WIDTH := 512.0
const TOP := 74.0
const FOOT := 46.0
const ON_FRAME := 40.0  ## a coluna, quando a página fica sobre o TitleBackdrop

var title: Label
var subtitle: Label
var body: VBoxContainer
var foot: HBoxContainer
var back: Button
var _shade: Color
var _framed := false


func _init(text: String, under: String, on_back: Callable, shade: Color = TitleFrame.PANEL, framed: bool = false) -> void:
	_shade = shade
	_framed = framed
	mouse_filter = Control.MOUSE_FILTER_IGNORE if framed else Control.MOUSE_FILTER_STOP
	title = _line(text, 26, TitleLogo.CREAM, 16.0)
	subtitle = _line(under, 10, Color(TitleLogo.CREAM, 0.7), 52.0)
	body = VBoxContainer.new()
	body.add_theme_constant_override("separation", 7)
	_column(body)
	body.anchor_bottom = 1.0
	body.offset_top = TOP
	body.offset_bottom = -FOOT - 4.0
	foot = HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	_column(foot)
	foot.anchor_top = 1.0
	foot.anchor_bottom = 1.0
	var low := FOOT + (8.0 if framed else 0.0)
	foot.offset_top = -low
	foot.offset_bottom = -low + 26.0
	back = button("VOLTAR", 100.0, on_back)
	foot.add_child(back)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Põe a engrenagem no canto (o próprio painel de configurações não tem).
func with_gear() -> MenuPage:
	add_child(GearButton.make(func() -> void:
		if not SettingsPanel.is_open(get_tree()):
			SettingsPanel.open(self)))
	return self


static func label(text: String, font: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", font)
	l.add_theme_color_override("font_color", color)
	return l


static func button(text: String, width: float, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(width, 26)
	b.add_theme_font_size_override("font_size", 11)
	paint(b, false)
	b.pressed.connect(action)
	return b


## Caixa de texto: cheia por dentro, com a mesma borda dos botões.
static func paint_edit(e: LineEdit) -> void:
	for state: StringName in [&"normal", &"focus"]:
		var s := StyleBoxFlat.new()
		s.bg_color = FIELD
		s.draw_center = state == &"normal"
		s.set_border_width_all(1)
		s.border_color = EDGE if state == &"normal" else TitleLogo.CREAM
		s.content_margin_left = 7.0
		s.content_margin_right = 7.0
		e.add_theme_stylebox_override(state, s)
	e.add_theme_color_override(&"font_color", TitleLogo.CREAM)


## Botão escuro de borda fina; `on` = escolhido.
static func paint(b: Button, on: bool) -> void:
	for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled", &"focus"]:
		var s := StyleBoxFlat.new()
		var hot := state == &"focus" or state == &"hover" or state == &"hover_pressed"
		s.bg_color = TitleLogo.RED if on else FIELD
		s.set_border_width_all(1)
		s.border_color = TitleLogo.CREAM if hot else (TitleLogo.RED if on else EDGE)
		if state == &"focus":
			s.draw_center = false
		b.add_theme_stylebox_override(state, s)
	for c: StringName in [&"font_color", &"font_hover_color", &"font_focus_color", &"font_pressed_color", &"font_hover_pressed_color"]:
		b.add_theme_color_override(c, TitleLogo.CREAM)


func _line(text: String, font: int, color: Color, y: float) -> Label:
	var l := label(text, font, color)
	_column(l)
	l.offset_top = y
	return l


func _column(c: Control) -> void:
	c.anchor_left = 0.0 if _framed else 0.5
	c.anchor_right = c.anchor_left
	c.offset_left = ON_FRAME if _framed else -WIDTH * 0.5
	c.offset_right = c.offset_left + WIDTH
	add_child(c)


func _draw() -> void:
	if _framed:
		return
	draw_rect(Rect2(Vector2.ZERO, size), _shade)
	for y: float in [11.0, size.y - 9.0]:
		for i in 3:
			var x := 6.0 + i * 11.0
			draw_colored_polygon(PackedVector2Array([Vector2(x + 5, y - 4), Vector2(x + 12, y - 4), Vector2(x + 7, y + 4), Vector2(x, y + 4)]), TitleFrame.RED)
		draw_line(Vector2(46, y), Vector2(size.x - 46.0, y), TitleFrame.LINE, 1.0)
