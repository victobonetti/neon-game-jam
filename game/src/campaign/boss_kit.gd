class_name BossKit
extends RefCounted
## Põe num bot a vida, os golpes e o jeito de lutar de um perfil de `CampaignRun.RIVALS`. Usado
## pelo roguelike e pelo servidor da Caçada (ADR-78), para o chefe ser o mesmo nos dois.


static func configure(f: Object, p: Dictionary, health: float) -> void:
	for key: String in ["max_rider", "max_machine", "rider", "machine"]:
		f.set(key, health)
	f.set("dmg_out", p.dmg)
	f.set("dmg_in", p.get("armor", 1.0))
	var node: Node3D = f.get("node")
	var brain: RivalBrain = node.get("brain")
	brain.read_chance = p.read
	brain.feint_chance = p.feint
	brain.dodge_chance = 0.12 + 0.4 * float(p.read)  # quem lê melhor esquiva mais (ADR-182)
	brain.line_error = p.line
	brain.cruise_ratio = p.cruise
	brain.shield_timing = p.get("shield_timing", brain.shield_timing)
	if p.has("fire"):
		give_fire(f, p.fire)
	if p.has("sword"):
		node.set("bat", p.has("bat"))
		node.call("arm_sword", p.sword)
		f.set("sword", node.get("sword"))
	if p.has("gun"):
		var g: Dictionary = p.gun
		if g.has("kind"):
			node.set("gun_kind", g.kind)
		node.call("arm_gun", g.spread, g.lead, g.telegraph)
	if p.has("weights"):
		var w: Dictionary = p.weights
		brain.weights = {RivalBrain.Plan.CHEST: w.chest, RivalBrain.Plan.HELMET: w.helmet, RivalBrain.Plan.EARLY: w.early,
				RivalBrain.Plan.SHIELD: w.shield, RivalBrain.Plan.NONE: w.none}


static func give_fire(f: Object, chance: float) -> void:
	f.set("fire_owned", true)
	var brain: RivalBrain = f.get("node").get("brain")
	brain.fire_owned = true
	brain.fire_chance = chance
