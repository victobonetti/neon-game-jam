class_name History
extends RefCounted
## Histórico e recordes, guardados no aparelho (ADR-134): partidas online e corridas do roguelike.
## Os recordes somam tudo; a lista guarda só as últimas `KEEP` de cada um.

const KEEP := 50
const ONLINE := "online"
const RUNS := "corridas"

static var path := "user://historico.cfg"


static func entries(kind: String) -> Array:
	var list: Variant = _file().get_value(kind, "list", [])
	return (list as Array).filter(func(e: Variant) -> bool: return e is Dictionary) if list is Array else []


static func totals(kind: String) -> Dictionary:
	var sums: Variant = _file().get_value(kind, "totals", {})
	return sums if sums is Dictionary else {}


## Fim de uma partida online. `end`: a mensagem `match_end`, ou vazia se você saiu ou a conexão caiu.
static func add_match(mode: StringName, nicks: Array, scores: Array, end: Dictionary = {}) -> void:
	var e := {"mode": str(mode), "nicks": nicks.duplicate(), "scores": scores.duplicate(), "left": end.is_empty()}
	if not end.is_empty():
		e.won = int(end.winner) == 0
		e.draw = int(end.winner) < 0 and mode != PvpMatch.HUNT  # na Caçada, −1 é a equipe caída
		e.place = (end.ranks as Array).map(func(v: Variant) -> int: return int(v)).find(0) + 1
		e.scores = (end.scores as Array).map(func(v: Variant) -> int: return int(v))
		e.kills = int(end.kills[0])
		e.damage = int(end.damage[0])
		e.stage = int(end.get("stage", 0))
	var sums := totals(ONLINE)
	sums.count = int(sums.get("count", 0)) + 1
	sums.wins = int(sums.get("wins", 0)) + int(e.get("won", false))
	sums.streak = int(sums.get("streak", 0)) + 1 if e.get("won", false) else 0
	sums.best_streak = maxi(int(sums.get("best_streak", 0)), sums.streak)
	sums.kills = int(sums.get("kills", 0)) + int(e.get("kills", 0))
	_add(ONLINE, e, sums)


## Fim de uma corrida: caiu na luta `run.level` ou venceu todas.
static func add_run(run: CampaignRun, won: bool) -> void:
	var data := run.level_data()
	var e := {"won": won, "level": run.level, "fight": data.name, "code": data.code, "skill": str(run.skill),
		"dealt": roundi(run.dealt), "weapons": run.weapons.map(func(w: StringName) -> String: return str(w))}
	var sums := totals(RUNS)
	sums.count = int(sums.get("count", 0)) + 1
	sums.wins = int(sums.get("wins", 0)) + int(won)
	sums.best = maxi(int(sums.get("best", 0)), run.level + 1)
	sums.dealt = int(sums.get("dealt", 0)) + roundi(run.dealt)
	_add(RUNS, e, sums)


static func _add(kind: String, entry: Dictionary, sums: Dictionary) -> void:
	entry.at = int(Time.get_unix_time_from_system())
	var list := entries(kind)
	list.push_front(entry)
	var file := _file()
	file.set_value(kind, "list", list.slice(0, KEEP))
	file.set_value(kind, "totals", sums)
	file.save(path)


static func _file() -> ConfigFile:
	var file := ConfigFile.new()
	file.load(path)
	return file


## "24/12 18:05", na hora do aparelho.
static func when(at: int) -> String:
	var d := Time.get_datetime_dict_from_unix_time(at + int(Time.get_time_zone_from_system().bias) * 60)
	return "%02d/%02d %02d:%02d" % [d.day, d.month, d.hour, d.minute]
