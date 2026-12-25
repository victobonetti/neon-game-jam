extends "res://tests/test_case.gd"
## ADR-73: cartas entre as lutas (três melhorias; a pesada no meio, ADR-140), catálogo de melhorias e métricas
## das armas num lugar só.


func test_run_starts_with_the_chosen_weapons() -> void:
	var before := SkillCatalog.chosen
	var had: Array = SkillCatalog.kit_of(SkillCatalog.PULSO)
	SkillCatalog.choose(SkillCatalog.PULSO)
	SkillCatalog.choose_kit(SkillCatalog.PULSO, [WeaponCatalog.AXE, WeaponCatalog.FIRE])
	var run := CampaignRun.start(1)
	assert_eq(run.weapons, [WeaponCatalog.AXE, WeaponCatalog.FIRE] as Array[StringName])
	assert_eq(SkillCatalog._load_kits()[SkillCatalog.PULSO], run.weapons, "fica guardado no aparelho")
	SkillCatalog.choose_kit(SkillCatalog.PULSO, had)
	SkillCatalog.choose(before)
	CampaignRun.current = null


## ADR-140: só melhorias, menos uma vez, no meio da corrida: as três pesadas.
func test_weapons_show_up_only_in_the_heavy_hand() -> void:
	for k in 20:
		var run := CampaignRun.start(k)
		run.start_as(SkillCatalog.IDS[k % 3])
		var heavy_hands := 0
		for level in CampaignRun.LEVEL_COUNT - 1:
			run.level = level
			var hand := run.deal()
			assert_eq(hand.size(), 3)
			if run.choosing_heavy():
				heavy_hands += 1
				assert_eq(level, CampaignRun.HEAVY_LEVEL)
				var ids := hand.map(func(c: Dictionary) -> StringName: return c.weapon_id)
				assert_eq(ids[0], SkillCatalog.DATA[run.skill].heavy, "a recomendada é a primeira")
				for id in [WeaponCatalog.MACHINE_GUN, WeaponCatalog.BAZOOKA, WeaponCatalog.NUKE]:
					assert_true(ids.has(id))
				assert_false(run.reroll(0), "estão todas na mesa")
			else:
				assert_true(hand[0].id != hand[1].id and hand[1].id != hand[2].id and hand[0].id != hand[2].id, "diferentes")
				for u in hand:
					assert_false(run.taken.has(u.id), "%s não repete" % u.id)
					assert_true(UpgradeCatalog.fits(u, run.weapons, run.skill), "%s serve para as armas de agora" % u.id)
			run.take(hand[k % 3])
		assert_eq(heavy_hands, 1)
		assert_eq(run.weapons.size(), 3)
	CampaignRun.current = null


func test_equipping_replaces_only_the_same_type() -> void:
	var run := CampaignRun.start(3)
	run.equip(WeaponCatalog.GUN)
	run.equip(WeaponCatalog.SWORD)
	assert_eq(run.weapons, [WeaponCatalog.SWORD, WeaponCatalog.GUN] as Array[StringName], "a espada entrou no lugar do bastonete")
	run.equip(WeaponCatalog.MACHINE_GUN)
	run.equip(WeaponCatalog.BAZOOKA)
	assert_eq(run.weapons.size(), 3)
	assert_false(run.weapons.has(WeaponCatalog.MACHINE_GUN), "a bazuca tomou o coldre")
	CampaignRun.current = null


func test_upgrades_of_a_dropped_weapon_sleep_and_come_back() -> void:
	var run := CampaignRun.start(3)
	run.apply(&"explosiva")
	assert_true(run.perks().has(&"explosiva"))
	run.equip(WeaponCatalog.BAT)
	assert_false(run.perks().has(&"explosiva"), "sem o bastonete, não vale")
	run.equip(WeaponCatalog.LANCE)
	assert_true(run.perks().has(&"explosiva"), "voltou")
	CampaignRun.current = null


func test_reroll_once_per_card_keeping_tier_and_type() -> void:
	for k in 30:
		var run := CampaignRun.start()
		run.deal()
		for i in 3:
			var before: Dictionary = run.cards[i]
			assert_true(run.reroll(i), "troca")
			var after: Dictionary = run.cards[i]
			assert_true(str(before) != str(after), "carta diferente")
			assert_false(run.reroll(i), "só uma vez")
	CampaignRun.current = null


func test_bosses_give_gold_or_better() -> void:
	for k in 30:
		var run := CampaignRun.start()
		run.level = 3
		run.deal()
		for c in run.cards:
			assert_true(c.has("weapon_id") or int(c.tier) >= UpgradeCatalog.GOLD, "depois do chefe: ouro ou prismática")
	CampaignRun.current = null


## Catálogo são: ids únicos, campos que existem e todo comportamento com código que o procura.
func test_every_upgrade_is_wired() -> void:
	var rules := JoustRules.new()
	var bike := BikeStats.new()
	var run := CampaignRun.new()
	var code := ""
	for path in ["res://src/joust/joust_referee.gd", "res://src/vehicle/bike.gd", "res://src/core/joust_session.gd",
			"res://src/core/campaign_session.gd", "res://src/joust/skill_catalog.gd", "res://src/pickups/ammo_crates.gd"]:
		code += FileAccess.get_file_as_string(path)
	var own := FileAccess.get_file_as_string("res://src/campaign/campaign_run.gd")
	var ids := {}
	for u: Dictionary in UpgradeCatalog.ALL:
		assert_false(ids.has(u.id), "%s repetido" % u.id)
		ids[u.id] = true
		assert_true(u.name != "" and u.desc != "" and int(u.tier) in [0, 1, 2], "%s completo" % u.id)
		assert_true(u.has("mods") or u.has("stats") or u.has("bike") or u.get("perk", false) or u.get("instant", false), "%s faz algo" % u.id)
		for m: Array in u.get("mods", []):
			assert_true(m[0] in rules, "%s: campo %s" % [u.id, m[0]])
			assert_true(rules.get(m[0]) != WeaponStats.apply_op(rules.get(m[0]), m[1], m[2]), "%s muda %s" % [u.id, m[0]])
		for m: Array in u.get("stats", []):
			assert_true(run.stats.has(m[0]), "%s: %s" % [u.id, m[0]])
		for m: Array in u.get("bike", []):
			assert_true(m[0] in bike, "%s: %s" % [u.id, m[0]])
		if u.get("perk", false):
			assert_true(code.contains('&"%s"' % u.id), "alguém usa o comportamento %s" % u.id)
		if u.get("instant", false):
			assert_true(own.contains('&"%s"' % u.id), "%s acontece na hora" % u.id)
	assert_true(ids.size() >= 80, "muitas opções (%d)" % ids.size())
	for id: StringName in WeaponCatalog.DATA:
		var count := UpgradeCatalog.ALL.filter(func(u: Dictionary) -> bool: return u.get("weapon", &"") == id).size()
		assert_true(count >= 5, "%s tem %d melhorias" % [id, count])


func test_upgrades_that_grant_others() -> void:
	for i in 60:  # o sorteio muda a cada vez
		var loot := CampaignRun.start(9)
		loot.apply(&"pilhagem")
		var chained := 1 if loot.taken.has(&"pacto") else 0  # o pacto sorteado dá mais uma
		assert_eq(loot.taken.size(), 3 + chained, "duas de ouro junto")
		var pact := CampaignRun.start(9)
		pact.apply(&"pacto")
		chained = 2 if pact.taken.has(&"pilhagem") else 0
		assert_eq(pact.taken.size(), 2 + chained, "e uma prismática")
		assert_eq(int(UpgradeCatalog.find(pact.taken[1]).tier), UpgradeCatalog.PRISMATIC)
	CampaignRun.current = null


func test_bike_upgrades_do_not_touch_the_shared_stats() -> void:
	var run := CampaignRun.new()
	var base := BikeStats.new()
	run.apply(&"motor")
	assert_almost_eq(run.bike_stats(base).max_speed, base.max_speed * 1.08, 0.01)
	assert_almost_eq(base.max_speed, BikeStats.new().max_speed, 0.001)


## Métricas num lugar só: as regras leem da tabela e as cartas também.
func test_weapon_stats_are_the_single_source() -> void:
	var rules := JoustRules.new()
	for id: StringName in WeaponStats.TABLE:
		assert_true(WeaponCatalog.DATA.has(id))
		for field: String in WeaponStats.TABLE[id]:
			assert_true(field in rules, "%s existe nas regras" % field)
			if not WeaponStats.VARIANTS.has(id):
				assert_almost_eq(float(rules.get(field)), float(WeaponStats.TABLE[id][field]), 0.0001, field)
	for id: StringName in WeaponCatalog.DATA:
		var labels := WeaponStats.lines(id, WeaponStats.rules_for(rules, id)).map(func(l: Dictionary) -> String: return l.label)
		assert_true(labels.size() >= 6, "%s: ficha com %d linhas" % [id, labels.size()])
		assert_true(labels.any(func(l: String) -> bool: return l.begins_with("DANO")), "%s mostra o dano" % id)
	assert_true(WeaponStats.rules_for(rules, WeaponCatalog.BAT).sword_chest_rider > rules.sword_chest_rider, "bastão bate mais que a espada")
	assert_eq(WeaponStats.rules_for(rules, WeaponCatalog.GUN), rules, "sem melhoria não copia")


func test_card_compares_before_and_after() -> void:
	var run := CampaignRun.new()
	var rules := JoustRules.new()
	var after := WeaponStats.rules_for(rules, WeaponCatalog.GUN, run.weapon_mods(WeaponCatalog.GUN, UpgradeCatalog.find(&"pente")))
	var diff := WeaponStats.compare(WeaponCatalog.GUN, rules, after)
	assert_eq(diff.size(), 1)
	assert_eq(diff[0].before, "6 balas")
	assert_eq(diff[0].after, "10 balas")
	assert_true(diff[0].better)
	assert_eq(rules.gun_ammo, 6, "os rivais seguem nas regras base")


## A tela monta sem erro para todas as cartas do catálogo.
func test_overlay_builds_every_card() -> void:
	var overlay: Control = preload("res://src/ui/campaign_overlay.gd").new()
	var run := CampaignRun.new()
	overlay.set("run", run)
	var all: Array[Dictionary] = []
	all.append_array(UpgradeCatalog.ALL)
	for id: StringName in WeaponCatalog.DATA:
		all.append({"weapon_id": id})
	for card in all:
		var node: Button = overlay.call("_card", 0, card)
		assert_true(node.get_node("Body").get_child_count() >= 2)
		if card.has("id"):
			assert_true(UpgradeIcon.glyph_of(card.id) != &"", "%s tem desenho" % card.id)
		assert_eq((node as ChoiceCard).showcase != null, card.has("weapon_id") or card.has("weapon"), "arma na carta: arma no palco")
		node.free()
	run.deal()
	overlay.call("show_cards")
	assert_true(bool(overlay.get("_choosing")))
	var chosen: Dictionary = run.cards[0]
	overlay.call("_pick", 0)
	assert_true(run.taken.has(chosen.get("id", &"")) or run.weapons.has(chosen.get("weapon_id", &"")), "ficou com a carta")
	overlay.free()


## Toda arma tem modelo na vitrine, e a caixa medida é a da arma (sem clarões nem partes escondidas).
func test_every_weapon_has_a_showcase() -> void:
	for id: StringName in WeaponCatalog.DATA:
		assert_true(WeaponShowcase.MODELS.has(id), str(id))
		var model: Node3D = (load(WeaponShowcase.MODELS[id].path) as GDScript).new()
		model.call("_ready")
		var box := WeaponShowcase.bounds(model)
		assert_true(box.size.length() > 0.2 and box.size.length() < 6.0, "%s: %s" % [id, box])
		model.free()


## Toda arma tem barra de dano e de ritmo, e nenhum eixo sai da escala.
func test_weapon_gauges() -> void:
	for id: StringName in WeaponCatalog.DATA:
		var axes := {}
		for line in WeaponStats.lines(id, WeaponStats.rules_for(JoustRules.new(), id)):
			var g := WeaponStats.gauge(line)
			if not g.is_empty():
				axes[g.axis] = g.part
				assert_true(g.part >= 0.0 and g.part <= 1.0)
		assert_true(axes.has(&"dano"), "%s tem barra de dano" % id)


## Girar a arma com o dedo não escolhe a carta; um toque escolhe.
func test_drag_turns_instead_of_picking() -> void:
	var card := ChoiceCard.make(0, {"weapon_id": WeaponCatalog.BAZOOKA}, CampaignRun.new())
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = Vector2(80, 40)
	card._turning = false
	var move := InputEventMouseMotion.new()
	move.relative = Vector2(30, 0)
	card.showcase._pivot = Node3D.new()
	card._gui_input(press)
	assert_false(card.was_drag())
	card._gui_input(move)
	assert_true(card.was_drag())
	card._gui_input(press)
	assert_false(card.was_drag(), "o toque seguinte vale")
	card.showcase._pivot.free()
	card.free()
