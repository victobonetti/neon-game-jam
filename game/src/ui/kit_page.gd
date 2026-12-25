class_name KitPage
extends Control
## Primária e secundária antes da partida (ADR-140). A última escolha de cada classe já vem marcada; na
## primeira vez, a recomendada. PRONTO nasce com o foco: quem não quer mudar nada só confirma.

signal picked(kit: Array[StringName])

const TILE := Vector2(96, 62)
const TITLES: Array[String] = ["PRIMÁRIA", "SECUNDÁRIA"]

var skill: StringName
var kit: Array[StringName]
var tiles: Array[Tile] = []
var _about: Label


func _init(p_skill: StringName, on_back: Callable) -> void:
	skill = p_skill
	kit = SkillCatalog.kit_of(skill)
	var page := MenuPage.new("ESCOLHA SUAS ARMAS", "%s   •   Ficam com você até o fim. A pesada você escolhe no meio da partida." % SkillCatalog.name_of(skill), on_back).with_gear()
	add_child(page)
	for k in SkillCatalog.KIT_SLOTS.size():
		page.body.add_child(MenuPage.label(TITLES[k], 10, Color(TitleLogo.CREAM, 0.7)))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		page.body.add_child(row)
		for id: StringName in WeaponCatalog.DATA:
			if WeaponCatalog.slot_of(id) != SkillCatalog.KIT_SLOTS[k]:
				continue
			var tile := Tile.new()
			tile.weapon = id
			tile.tint = SkillCatalog.color_of(skill)
			tile.best = SkillCatalog.recommends(skill, id)
			tile.pressed.connect(choose.bind(k, id))
			tile.mouse_entered.connect(_tell.bind(id))
			tile.focus_entered.connect(_tell.bind(id))
			tiles.append(tile)
			row.add_child(tile)
	_about = MenuPage.label("", 10, TitleLogo.CREAM)
	_about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_about.custom_minimum_size = Vector2(MenuPage.WIDTH, 30)
	page.body.add_child(_about)
	var ready_button := MenuPage.button("PRONTO", 0.0, func() -> void: picked.emit(kit))
	ready_button.name = "Ready"
	ready_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	MenuPage.paint(ready_button, true)
	page.foot.add_child(ready_button)
	ready.connect(ready_button.grab_focus)
	_mark()
	_tell(kit[0])


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func choose(k: int, id: StringName) -> void:
	kit[k] = id
	_mark()
	_tell(id)


func _mark() -> void:
	for tile in tiles:
		tile.on = kit.has(tile.weapon)
		tile.queue_redraw()


func _tell(id: StringName) -> void:
	_about.text = "%s: %s" % [WeaponCatalog.name_of(id), WeaponCatalog.desc_of(id)]
	if SkillCatalog.recommends(skill, id):
		_about.text += " Recomendada: " + str(SkillCatalog.DATA[skill].why)


class Tile extends Button:
	var weapon: StringName
	var tint := Color.WHITE
	var best := false
	var on := false

	func _init() -> void:
		custom_minimum_size = TILE
		for state in ["normal", "hover", "pressed", "focus", "disabled"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())
		for s: Signal in [mouse_entered, mouse_exited, focus_entered, focus_exited]:
			s.connect(queue_redraw)

	func _draw() -> void:
		var hot := has_focus() or is_hovered()
		draw_rect(Rect2(Vector2.ZERO, size), TitleFrame.PANEL.lerp(tint, 0.24 if on else 0.05))
		var edge := TitleLogo.CREAM if hot else (tint if on else Color(tint, 0.35))
		draw_rect(Rect2(Vector2.ONE, size - Vector2.ONE * 2.0), edge, false, 2.0 if on or hot else 1.0)
		var font := ThemeDB.fallback_font
		if best:
			draw_string(font, Vector2(0, 11), "RECOMENDADA", HORIZONTAL_ALIGNMENT_CENTER, size.x, 7, tint)
		WeaponIcon.paint(self, weapon, Vector2(size.x * 0.5, 30.0), 46.0, WeaponCatalog.color_of(weapon) if on or hot else Color(WeaponCatalog.color_of(weapon), 0.6))
		draw_string(font, Vector2(0, size.y - 7.0), WeaponCatalog.short_of(weapon), HORIZONTAL_ALIGNMENT_CENTER, size.x, 9, Color(TitleLogo.CREAM, 1.0 if on or hot else 0.65))
