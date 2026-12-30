class_name SandboxRun
extends CampaignRun
## As melhorias do sandbox (ADR-150): qualquer uma, quantas quiser, sem raridade nem par proibido. A lista fica
## guardada enquanto o jogo está aberto: sair e voltar ao sandbox não a perde.

static var kept: Array[StringName] = []
static var free_camera := false  ## CÂMERA SOLTA (ADR-185): o mouse só olha e aponta, e a moto segue o WASD
static var map := &"treino"  ## um de `maps()`; também fica enquanto o jogo está aberto


## Onde dá para treinar: o mapa do tutorial e todos os do jogo (ADR-165).
static func maps() -> Array[StringName]:
	var out: Array[StringName] = [&"treino"]
	out.append_array(CampaignRun.MAPS.keys())
	return out


## Tudo o que dá para ligar aqui: as da skill escolhida e todas as outras. As que só fazem algo na hora da
## escolha (cura, cartas a mais) ficam de fora.
static func options(p_skill: StringName) -> Array[Dictionary]:
	return UpgradeCatalog.ALL.filter(func(u: Dictionary) -> bool:
		return not u.get("instant", false) and (not u.has("skill") or u.skill == &"" or u.skill == p_skill))


func set_taken(ids: Array) -> void:
	stats = fresh_stats()
	BikeCatalog.toughen(stats, bike)
	taken.clear()
	for u: Dictionary in options(skill):
		if not ids.has(u.id):
			continue
		taken.append(u.id)
		for m: Array in u.get("stats", []):
			stats[m[0]] = WeaponStats.apply_op(stats[m[0]], m[1], m[2])


## Aqui tudo vale junto, até o que na corrida não combina.
func active_upgrades() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id in taken:
		out.append(UpgradeCatalog.find(id))
	return out
