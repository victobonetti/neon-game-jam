class_name RunPage
extends Control
## Há uma corrida guardada (ADR-134): continuar de onde parou ou começar outra.

const GOLD := MenuPage.GOLD

var page: MenuPage
var resume: Button


static func open(on: Node, run: CampaignRun, on_resume: Callable, on_new: Callable) -> RunPage:
	var screen := RunPage.new()
	screen._build(run, on_resume, on_new)
	on.add_child(screen)
	return screen


func _build(run: CampaignRun, on_resume: Callable, on_new: Callable) -> void:
	z_index = 40
	var data := run.level_data()
	page = MenuPage.new("SUA CORRIDA", "Parou %s." % ("na escolha das cartas, depois da luta %d" % (run.level + 1) if not run.cards.is_empty() else "na luta %d: ela recomeça do início" % (run.level + 1)), queue_free)
	add_child(page)
	page.body.add_child(MenuPage.label("LUTA %d DE %d   •   %s" % [run.level + 1, CampaignRun.LEVEL_COUNT, CampaignRun.MAPS[CampaignRun.map_of(run.level)]], 17, TitleLogo.CREAM))
	page.body.add_child(MenuPage.label("%s%s" % [data.name, "   •   VENCIDA" if not run.cards.is_empty() else ""], 12, GOLD))
	page.body.add_child(MenuPage.label("Piloto %d/%d   •   Moto %d/%d   •   Skill: %s   •   Modelo: %s" % [roundi(run.rider), roundi(run.stats.max_rider),
			roundi(run.machine), roundi(run.stats.max_machine), SkillCatalog.name_of(run.skill), BikeCatalog.name_of(run.bike)], 11, TitleLogo.CREAM))
	page.body.add_child(LoadoutStrip.make(run, MenuPage.WIDTH))
	page.body.add_child(MenuPage.label("%d melhorias   •   Código %s" % [run.taken.size(), data.code], 11, Color(TitleLogo.CREAM, 0.7)))
	resume = MenuPage.button("CONTINUAR", 190.0, on_resume)
	MenuPage.paint(resume, true)
	page.foot.add_child(resume)
	page.foot.add_child(MenuPage.button("NOVA CORRIDA (APAGA ESTA)", 200.0, on_new))


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resume.grab_focus()


func _input(event: InputEvent) -> void:
	if not SettingsPanel.is_open(get_tree()) and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		queue_free()
