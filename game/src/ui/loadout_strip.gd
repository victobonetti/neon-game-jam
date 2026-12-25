class_name LoadoutStrip
extends Control
## O que está com você agora (ADR-101): os três coldres com a miniatura da arma e quantas melhorias dela
## valem, e a skill. Apontar uma carta de arma acende o coldre que vai trocar.

const HIGH := 32.0
const GAP := 6.0

var run: CampaignRun
var _leaving: StringName


static func make(p_run: CampaignRun, wide: float) -> LoadoutStrip:
	var strip := LoadoutStrip.new()
	strip.run = p_run
	strip.custom_minimum_size = Vector2(wide, HIGH)
	strip.size = strip.custom_minimum_size
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in WeaponCatalog.CATEGORIES.size():
		var id := p_run.weapon_in(WeaponCatalog.CATEGORIES[i])
		if id == &"":
			continue
		var mini := WeaponShowcase.make(id, true)
		mini.parts = p_run.drone_parts()
		mini.flash_level = p_run.flash_level()
		mini.wait = 4 + i  # depois das três cartas
		mini.position = strip._cell(i).position + Vector2(3, 1)
		mini.size = Vector2(46, HIGH - 2)
		strip.add_child(mini)
	return strip


func set_leaving(slot: StringName) -> void:
	_leaving = slot
	queue_redraw()


func _cell(i: int) -> Rect2:
	var w := (custom_minimum_size.x - GAP * 3.0) / 4.0
	return Rect2((w + GAP) * i, 0, w, HIGH)


func _draw() -> void:
	var font := ThemeDB.fallback_font
	for i in 4:
		var cell := _cell(i)
		var a := cell.position
		var skill := i == 3
		var slot: StringName = &"" if skill else WeaponCatalog.CATEGORIES[i]
		var id := &"" if skill else run.weapon_in(slot)
		var ink: Color = SkillCatalog.DATA[run.skill].color if skill else (WeaponCatalog.color_of(id) if id != &"" else Color(TitleLogo.CREAM, 0.35))
		var out := not skill and slot == _leaving
		draw_colored_polygon(PackedVector2Array([a + Vector2(6, 0), a + Vector2(cell.size.x, 0), a + Vector2(cell.size.x, HIGH - 6), a + Vector2(cell.size.x - 6, HIGH), a + Vector2(0, HIGH), a + Vector2(0, 6)]),
				TitleFrame.PANEL.lerp(TitleFrame.RED if out else ink, 0.35 if out else 0.1))
		draw_line(a + Vector2(0, HIGH), a + Vector2(cell.size.x - 6, HIGH), TitleFrame.RED if out else ink, 1.5)
		var x := 52.0
		if skill:
			SkillIcon.paint(self, run.skill, a + Vector2(26, HIGH * 0.5), 11.0, ink)
		var head := "SKILL" if skill else WeaponCatalog.category_name(slot)
		if out:
			head = "SAI DAQUI" if id != &"" else "ENTRA AQUI"
		draw_string(font, a + Vector2(x, 11), head, HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color(TitleLogo.CREAM, 1.0 if out else 0.6))
		var title: String = SkillCatalog.DATA[run.skill].short if skill else (WeaponCatalog.short_of(id) if id != &"" else "VAZIA")
		draw_string(font, a + Vector2(x, 21), title, HORIZONTAL_ALIGNMENT_LEFT, cell.size.x - x - 2, 10, ink.lerp(Color.WHITE, 0.3))
		var k := 0
		for u: StringName in run.taken:  # um losango por melhoria desta arma ou skill
			var data := UpgradeCatalog.find(u)
			if (data.has("skill") if skill else data.get("weapon", &"-") == id or data.get("slot", &"-") == slot):
				var c := a + Vector2(x + 3 + k * 8, 26.5)
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, -3), c + Vector2(3, 0), c + Vector2(0, 3), c + Vector2(-3, 0)]), UpgradeCatalog.TIER_COLORS[data.tier])
				k += 1
