extends Control
## Retorno de combate explícito (ADR-39, revisa o "nenhum texto" do ADR-27):
## - números de dano que saltam e sobem: âmbar = piloto, ciano = moto. Nos rivais ficam presos a
##   eles no mundo; os seus aparecem grandes no meio da tela, tremendo;
## - palavras curtas nos golpes que decidem: CRÍTICO, APARADO, DERRUBADO (a lança quebra em quase
##   todo golpe firme, então "quebrou" fica só nas lascas);
## - barras de vida sobre os rivais por perto (piloto e moto), com a parte perdida em branco
##   escorrendo devagar;
## - seta vermelha na borda de um anel mostrando de onde veio o golpe que você levou;
## - respingos de sangue nas bordas da tela quando o golpe pega você.
## O dano vem da diferença de vida a cada quadro: pega golpes, choques e a zona do online.
## ADR-41: o dano que VOCÊ causa ganha destaque: número grande logo acima da mira com a divisão
## piloto/moto, números maiores e mais demorados sobre o rival, vida em número na barra de quem
## você acabou de acertar e o total causado na batalha no alto da tela.

const AMBER := Color(1.0, 0.72, 0.25)
const CYAN := Color(0.35, 0.95, 1.0)
const GOLD := Color(1.0, 0.85, 0.3)
const RED := Color(1.0, 0.22, 0.18)
const BLOOD := Color(0.5, 0.0, 0.03)
const FLOAT_LIFE := 1.1  ## s (tempo real)
var bar_range := 45.0  ## m: barras sobre rivais mais perto que isso (no online, mais longe)
const LABEL_RANGE := 50.0  ## m: textos de golpes entre rivais
const GHOST_DELAY := 0.45  ## s antes da parte perdida começar a escorrer
const ARROW_LIFE := 1.2
const MARK_TIME := 0.35  ## s depois do seu golpe/choque em que a perda do rival conta como sua
const FOCUS_TIME := 3.0  ## s com a vida em número na barra do rival que você acertou
const TOTAL_FLASH := 0.6
const WHITE := Color(1.0, 0.97, 0.9)

var referee: Node  ## joust_referee.gd
var camera_owner: Node3D  ## bike.gd

var _floaters: Array[Dictionary] = []
var _splats: Array[Dictionary] = []
var _last: Array[Vector2] = []  ## (piloto, moto) no quadro anterior
var _pending: Array[Vector2] = []  ## dano pequeno acumulado (fogo, zona)
var _pending_t: Array[float] = []
var _ghost: Array[Vector2] = []  ## barras brancas que escorrem
var _ghost_hold: Array[float] = []
var _rng := RandomNumberGenerator.new()
var _mark_until: Array[float] = []  ## s (tempo real): até quando a perda deste rival é sua
var _focus_until: Array[float] = []
## Dano total que você causou nesta batalha (piloto + moto).
var dealt_total := 0.0
var _total_flash := 0.0
var _last_usec := 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rng.randomize()
	_last_usec = Time.get_ticks_usec()
	if referee != null:
		referee.connect("struck", _on_struck)
		referee.connect("eliminated", _on_eliminated)
		referee.connect("collided", _on_collided)
		if referee.has_signal("shot_hit"):
			referee.connect("shot_hit", _on_shot_hit)
			referee.connect("shot_parried", _on_shot_parried)
		if referee.has_signal("burned"):
			referee.connect("burned", _on_burned)
		if referee.has_signal("blasted"):
			referee.connect("blasted", _on_blasted)
		if referee.has_signal("slashed"):
			referee.connect("slashed", _on_slashed)
			referee.connect("slash_parried", _on_slash_parried)
		if referee.has_signal("slid"):
			referee.connect("slid", _on_slid)
		if referee.has_signal("disc_hit"):
			referee.connect("disc_hit", func(a: int, b: int, _k: float, _p: Vector3) -> void:
				if a == 0:
					_mark(b)
				elif b == 0:
					_mark(a))
		if referee.has_signal("bashed"):
			referee.connect("bashed", func(a: int, b: int, power: float, _p: Vector3) -> void:
				if a == 0:
					_mark(b)
					_add_label(b, "NA CARA!" if power > 0.75 else ("BATIDA!" if power > 0.25 else "FRACO: ACELERE"), GOLD if power > 0.75 else CYAN, 18 if power > 0.75 else 14)
				elif b == 0:
					_mark(a)
					_add_label(0, "BATIDA DE ESCUDO!", RED, 16))
			referee.connect("shield_perfect", func(i: int, o: int, _p: Vector3) -> void:
				if i == 0:
					_mark(o)
					_add_label(0, "DEFESA PERFEITA!", CYAN, 18))
			referee.connect("shielded", func(i: int, _o: int, left: float, _p: Vector3) -> void:
				if i == 0 and left <= 0.0:
					_add_label(0, "ESCUDO ZERADO!", RED, 16))
		if referee.has_signal("rammed"):
			referee.connect("rammed", func(a: int, b: int, _p: Vector3) -> void:
				if a == 0:
					_add_label(b, "ATROPELADO!", GOLD, 16)
				elif b == 0:
					_add_label(0, "ATROPELADO!", GOLD, 18)
					_mark(a))


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var dt := clampf((now - _last_usec) / 1e6, 0.0, 0.1)
	_last_usec = now
	if referee == null:
		return
	_track_damage(dt)
	for f in _floaters:
		f.t += dt
	_floaters = _floaters.filter(func(f: Dictionary) -> bool: return f.t < f.life)
	_total_flash = maxf(0.0, _total_flash - dt)
	for s in _splats:
		s.t += dt
	_splats = _splats.filter(func(s: Dictionary) -> bool: return s.t < s.life)
	queue_redraw()


# --- Dano por diferença de vida --------------------------------------------------------------

func _track_damage(dt: float) -> void:
	var fighters: Array = referee.get("fighters")
	var clock_v: Variant = referee.get("clock")
	for i in range(1, mini(fighters.size(), _mark_until.size())):
		var fb: Object = fighters[i]
		var owner_v: Variant = fb.get("burn_owner")
		if clock_v != null and owner_v != null and int(owner_v) == 0 and float(fb.get("burn_until")) > float(clock_v):
			_mark(i)
	while _last.size() < fighters.size():
		var f: Object = fighters[_last.size()]
		_last.append(Vector2(f.get("rider"), f.get("machine")))
		_pending.append(Vector2.ZERO)
		_pending_t.append(0.0)
		_ghost.append(_last[-1])
		_ghost_hold.append(0.0)
		_mark_until.append(-1.0)
		_focus_until.append(-1.0)
	for i in fighters.size():
		var f: Object = fighters[i]
		var now := Vector2(maxf(0.0, f.get("rider")), maxf(0.0, f.get("machine")))
		var loss := (_last[i] - now).max(Vector2.ZERO)
		_last[i] = now
		if loss.x + loss.y > 0.0:
			_pending[i] += loss
			_ghost_hold[i] = GHOST_DELAY
		_pending_t[i] += dt
		# Golpe grande sai na hora; raspões pequenos se juntam até valer um número.
		if _pending[i].x + _pending[i].y >= 3.0 or (_pending_t[i] > 0.3 and _pending[i].x + _pending[i].y >= 1.0):
			_damage_numbers(i, _pending[i])
			_pending[i] = Vector2.ZERO
			_pending_t[i] = 0.0
		elif _pending[i] == Vector2.ZERO:
			_pending_t[i] = 0.0
		_ghost_hold[i] -= dt
		if _ghost_hold[i] <= 0.0:
			_ghost[i] = _ghost[i].move_toward(now, 60.0 * dt)
		_ghost[i] = _ghost[i].max(now)


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


## A perda deste rival veio de você? (golpe da sua lança ou choque com a sua moto há pouco)
func is_marked(index: int) -> bool:
	return index > 0 and index < _mark_until.size() and _now() <= _mark_until[index]


func _mark(index: int) -> void:
	if index > 0 and index < _mark_until.size():
		_mark_until[index] = _now() + MARK_TIME
		_focus_until[index] = _now() + FOCUS_TIME


func _damage_numbers(index: int, loss: Vector2) -> void:
	var player := index == 0
	if is_marked(index):
		_dealt_numbers(index, loss)
		return
	var big := loss.x + loss.y >= 25.0
	if loss.x >= 1.0:
		_add_number(index, "-%d" % roundi(loss.x), AMBER, 22 if player else (16 if big else 13), -0.35)
	if loss.y >= 1.0:
		_add_number(index, "-%d" % roundi(loss.y), CYAN, 18 if player else (14 if big else 11), 0.35)
	if player and loss.x >= 1.0:
		_add_splats(clampi(int(loss.x / 8.0) + 2, 2, 7))


## O dano que você causou: grande sobre o rival e logo acima da mira, com o total da batalha.
func _dealt_numbers(index: int, loss: Vector2) -> void:
	var total := loss.x + loss.y
	dealt_total += total
	_total_flash = TOTAL_FLASH
	_focus_until[index] = _now() + FOCUS_TIME
	var big := total >= 25.0
	if loss.x >= 1.0:
		_add_number(index, "-%d" % roundi(loss.x), AMBER, 22 if big else 19, -0.35)
		_floaters[-1]["life"] = 1.6
	if loss.y >= 1.0:
		_add_number(index, "-%d" % roundi(loss.y), CYAN, 19 if big else 16, 0.35)
		_floaters[-1]["life"] = 1.6
	# Confirmação no centro: total do golpe e, embaixo, a divisão piloto / moto.
	var parts: Array[String] = []
	if loss.x >= 1.0:
		parts.append("PILOTO %d" % roundi(loss.x))
	if loss.y >= 1.0:
		parts.append("MOTO %d" % roundi(loss.y))
	_floaters.append({"text": "%d" % roundi(total), "color": GOLD if big else WHITE, "size": 34 if big else 28,
		"t": 0.0, "life": 1.3, "screen": true, "anchor": Vector2(0.5, 0.34), "jitter": Vector2.ZERO, "node": null})
	_floaters.append({"text": "  ".join(parts), "color": Color(1, 1, 1, 0.9), "size": 12,
		"t": 0.0, "life": 1.3, "screen": true, "anchor": Vector2(0.5, 0.34), "jitter": Vector2(0, 16), "node": null, "still": true})


## Número ou palavra: preso ao rival no mundo, ou no meio da tela para o jogador.
func _add_number(index: int, text: String, color: Color, size: int, side: float) -> void:
	var fighters: Array = referee.get("fighters")
	var node: Node3D = fighters[index].get("node")
	var entry := {"text": text, "color": color, "size": size, "t": 0.0, "life": FLOAT_LIFE,
		"screen": index == 0, "node": node, "jitter": Vector2(_rng.randf_range(-4, 4) + side * (90.0 if index == 0 else 80.0), _rng.randf_range(-3, 3) + absf(side) * (8.0 if index == 0 else 0.0))}
	if index != 0:
		entry["offset"] = Vector3(side * 0.5, 2.15, 0.0)
		entry["pos"] = node.global_position if node.is_inside_tree() else node.position
	_floaters.append(entry)


func _add_label(index: int, text: String, color: Color, size: int) -> void:
	if index != 0 and _distance_to(index) > LABEL_RANGE:
		return
	_add_number(index, text, color, size, 0.0)
	_floaters[-1]["jitter"] = Vector2(0, -18)
	_floaters[-1]["life"] = 1.4


func _distance_to(index: int) -> float:
	var camera: Camera3D = camera_owner.get("camera") if camera_owner != null else null
	var node: Node3D = referee.get("fighters")[index].get("node")
	if camera == null or not camera.is_inside_tree() or not node.is_inside_tree():
		return INF
	return camera.global_position.distance_to(node.global_position)


func _on_struck(attacker: int, defender: int, result: EncounterResolver.Result, _point: Vector3) -> void:
	var mine := attacker == 0 or defender == 0
	if attacker == 0:
		_mark(defender)
	match result.attacker.outcome:
		EncounterResolver.Outcome.CRIT:
			_add_label(defender, "CRÍTICO!", GOLD, 20 if mine else 14)
		EncounterResolver.Outcome.PERFECT_PARRY:
			_add_label(defender, "APARADA PERFEITA!", CYAN, 18 if mine else 12)
		EncounterResolver.Outcome.PARRIED:
			_add_label(defender, "APARADO", CYAN, 16 if mine else 12)


## Balas (ADR-46): o seu tiro marca o rival (o dano conta como seu); na cabeça, rótulo.
func _on_shot_hit(owner: int, target: int, result: EncounterResolver.Result, _point: Vector3) -> void:
	if owner == 0:
		_mark(target)
	if result.attacker.outcome == EncounterResolver.Outcome.CRIT and (owner == 0 or target == 0):
		_add_label(target, "NA CABEÇA!", GOLD, 16 if owner == 0 else 14)


## Fogo (ADR-51): o dano da queimadura de quem pegou o SEU fogo conta como seu enquanto arde.
func _on_burned(owner: int, target: int, _point: Vector3) -> void:
	if owner == 0:
		_mark(target)
	if target == 0 or owner == 0:
		_add_label(target, "QUEIMANDO", Color(1.0, 0.5, 0.15), 13 if target != 0 else 15)


## Bazuca (ADR-55): quem voou com o seu foguete conta como dano seu.
func _on_blasted(owner: int, target: int, strength: float, _point: Vector3) -> void:
	if owner == 0:
		_mark(target)
		_add_label(target, "PELOS ARES!" if strength >= 1.0 else "BOOM!", Color(1.0, 0.6, 0.2), 18 if strength >= 1.0 else 15)
	elif target == 0:
		_add_label(0, "BOOM!", Color(1.0, 0.6, 0.2), 18)


## Espada (ADR-63): o corte conta como dano seu; o nome diz onde pegou.
func _on_slashed(owner: int, target: int, result: EncounterResolver.Result, _point: Vector3) -> void:
	if owner == 0:
		_mark(target)
	if owner != 0 and target != 0:
		return
	var text := "CORTE!"
	match result.attacker.outcome:
		EncounterResolver.Outcome.CRIT:
			text = "NA CABEÇA!"
		EncounterResolver.Outcome.BIKE:
			text = "CORTE NA MOTO"
	# Rápido o bastante para contar (ADR-118): mostra quanto o choque somou.
	var extra := roundi(float(referee.call("impact_bonus", owner, target)) * 100.0) if referee.has_method("impact_bonus") else 0
	if extra >= 5:
		if owner == 0:  # quem você acertou já passou para trás: vai no centro, com o dano
			_floaters.append({"text": "VELOCIDADE +%d%%" % extra, "color": GOLD, "size": 14,
				"t": 0.0, "life": 1.3, "screen": true, "anchor": Vector2(0.5, 0.34), "jitter": Vector2(0, 34), "node": null, "still": true})
		else:
			text += "  VELOCIDADE +%d%%" % extra
	_add_label(target, text, GOLD if extra >= 20 else Color(0.4, 1.0, 0.95), 17 if owner == 0 else 15)


func _on_slash_parried(owner: int, target: int, perfect: bool, _point: Vector3) -> void:
	if target == 0:
		_add_label(0, "APARADA!" if not perfect else "PERFEITA!", CYAN, 16)
	elif owner == 0:
		_add_label(0, "APARARAM!" if not perfect else "TRAVADA!", CYAN, 16)


func _on_shot_parried(owner: int, target: int, perfect: bool, _point: Vector3) -> void:
	if target == 0:
		_add_label(0, "DEVOLVIDA!" if perfect else "DESVIADA", CYAN, 18 if perfect else 14)
		if perfect:
			_mark(owner)
	elif owner == 0:
		_add_label(target, "DEVOLVIDA!" if perfect else "DESVIADA", CYAN, 13)


## Derrapagem que ataca (ADR-120): o rótulo vai no centro, com o dano.
func _on_slid(a: int, b: int, precise: bool, _point: Vector3) -> void:
	if a == 0:
		_mark(b)
		_floaters.append({"text": "DERRAPADA PERFEITA!" if precise else "DERRAPADA!", "color": GOLD if precise else WHITE, "size": 14,
			"t": 0.0, "life": 1.3, "screen": true, "anchor": Vector2(0.5, 0.34), "jitter": Vector2(0, 34), "node": null, "still": true})
	elif b == 0:
		_add_label(0, "DERRAPADA!", RED, 17)


func _on_collided(a: int, b: int, _point: Vector3) -> void:
	if a == 0:
		_mark(b)
	elif b == 0:
		_mark(a)


func _on_eliminated(index: int) -> void:
	if index != 0:
		_add_label(index, "DERRUBADO!", Color(1.0, 0.95, 0.85), 20)


func _add_splats(count: int) -> void:
	var view := get_viewport_rect().size if is_inside_tree() else Vector2(640, 360)
	for i in count:
		# Perto das bordas, onde não cobre a mira.
		var edge := _rng.randi_range(0, 3)
		var p := Vector2(_rng.randf_range(0.0, view.x), _rng.randf_range(0.0, view.y))
		match edge:
			0: p.x = _rng.randf_range(0.0, view.x * 0.18)
			1: p.x = _rng.randf_range(view.x * 0.82, view.x)
			2: p.y = _rng.randf_range(0.0, view.y * 0.2)
			_: p.y = _rng.randf_range(view.y * 0.8, view.y)
		var blobs: Array[Vector3] = []
		for k in _rng.randi_range(4, 9):
			blobs.append(Vector3(_rng.randf_range(-14, 14), _rng.randf_range(-10, 10), _rng.randf_range(2.0, 7.0)))
		_splats.append({"pos": p, "blobs": blobs, "t": 0.0, "life": _rng.randf_range(1.4, 2.2)})


# --- Desenho -----------------------------------------------------------------------------------

func _draw() -> void:
	var camera: Camera3D = camera_owner.get("camera") if camera_owner != null else null
	if camera == null or not camera.is_inside_tree():
		return
	_draw_splats()
	_draw_bars(camera)
	_draw_hit_arrow(camera)
	_draw_floaters(camera)
	_draw_total()


var show_total := true  ## no tutorial (ADR-114) o alto da tela é da lição


## Total que você causou na batalha, no alto da tela; pulsa a cada dano novo.
func _draw_total() -> void:
	if dealt_total < 1.0 or not show_total:
		return
	var font := ThemeDB.fallback_font
	var view := get_viewport_rect().size
	var pulse := _total_flash / TOTAL_FLASH
	var size := int((13.0 + 5.0 * pulse) * MobileMode.ui_scale())
	var text := "DANO CAUSADO  %d" % roundi(dealt_total)
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var origin := Vector2(view.x * 0.5 - width * 0.5, 22.0)
	draw_string_outline(font, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, Color(0, 0, 0, 0.85))
	draw_string(font, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, WHITE.lerp(GOLD, pulse))


func _draw_floaters(camera: Camera3D) -> void:
	var font := ThemeDB.fallback_font
	var view := get_viewport_rect().size
	for f in _floaters:
		var k: float = f.t / f.life
		var pop := 1.0 + 0.7 * exp(-f.t * 18.0)
		var size := int(float(f.size) * pop * MobileMode.ui_scale())
		var alpha := 1.0 - smoothstep(0.7, 1.0, k)
		var at: Vector2
		if f.screen:
			# Os seus: grandes, abaixo da mira, tremendo no começo.
			var shake := Vector2(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * 3.0 * exp(-f.t * 6.0)
			var anchor: Vector2 = f.get("anchor", Vector2(0.5, 0.62))
			var rise := 0.0 if f.get("still", false) else 26.0 * k
			at = Vector2(view.x * anchor.x, view.y * anchor.y) + f.jitter + shake - Vector2(0, rise)
		else:
			var node: Variant = f.node  # pode ter sido liberado (sandbox: o boneco renasce)
			if is_instance_valid(node) and node.is_inside_tree() and node.visible:
				f.pos = node.global_position
			var world: Vector3 = f.pos + f.offset + Vector3.UP * 1.1 * k
			if camera.is_position_behind(world):
				continue
			at = camera.unproject_position(world) + f.jitter
		var width := font.get_string_size(f.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		var origin := at - Vector2(width * 0.5, 0.0)
		draw_string_outline(font, origin, f.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, maxi(3, size / 5), Color(0, 0, 0, 0.85 * alpha))
		draw_string(font, origin, f.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(f.color, alpha))


## Barras de piloto e moto sobre cada rival vivo por perto, com a perda recente em branco.
func _draw_bars(camera: Camera3D) -> void:
	var fighters: Array = referee.get("fighters")
	var max_health: float = referee.get("MAX_HEALTH")
	for i in range(1, fighters.size()):
		var f: Object = fighters[i]
		if f.get("down") or i >= _ghost.size():
			continue
		var node: Node3D = f.get("node")
		if not node.is_inside_tree():
			continue
		var head := node.global_position + (f.get("sim") as BikeSim).world_up() * 2.05
		var distance := camera.global_position.distance_to(head)
		if distance > bar_range or camera.is_position_behind(head):
			continue
		var at := camera.unproject_position(head)
		var ui := MobileMode.ui_scale()
		var w := clampf(420.0 / distance, 16.0, 40.0) * ui
		var alpha := clampf((bar_range - distance) / 10.0, 0.0, 1.0)
		var team: Color = f.get("team")
		var max_r: float = float(f.get("max_rider")) if f.get("max_rider") != null else max_health
		var max_m: float = float(f.get("max_machine")) if f.get("max_machine") != null else max_health
		_bar(at + Vector2(-w * 0.5, 0.0), w, maxf(0.0, f.get("rider")) / max_r, _ghost[i].x / max_r, AMBER, team, alpha)
		_bar(at + Vector2(-w * 0.5, 4.0 * ui), w, maxf(0.0, f.get("machine")) / max_m, _ghost[i].y / max_m, CYAN, team, alpha)
		# O que uma skill fez com ele (ADR-97).
		var clock := float(referee.get("clock")) if referee.get("clock") != null else 0.0
		var state := "SEM GUARDA" if f.get("open_until") != null and float(f.get("open_until")) > clock else ("LENTO" if f.get("drag_until") != null and float(f.get("drag_until")) > clock else "")
		if state != "":
			var tint := SkillCatalog.color_of(SkillCatalog.PULSO if state != "LENTO" else SkillCatalog.FANTASMA)
			var wide := ThemeDB.fallback_font.get_string_size(state, HORIZONTAL_ALIGNMENT_LEFT, -1, int(10.0 * ui)).x
			_hp_text(ThemeDB.fallback_font, at + Vector2(-wide * 0.5, -14.0 * ui), state, tint, alpha)
		if i < _focus_until.size() and _now() <= _focus_until[i]:
			# Quem você acabou de acertar: quanto resta, em número, ao lado das barras.
			var font := ThemeDB.fallback_font
			var left := Vector2(at.x + w * 0.5 + 4.0, at.y + 3.0)
			_hp_text(font, left, "%d" % ceili(maxf(0.0, f.get("rider"))), AMBER, alpha)
			_hp_text(font, left + Vector2(0, 9.0 * ui), "%d" % ceili(maxf(0.0, f.get("machine"))), CYAN, alpha)


func _hp_text(font: Font, origin: Vector2, text: String, color: Color, alpha: float) -> void:
	var fs := int(10.0 * MobileMode.ui_scale())
	draw_string_outline(font, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 3, Color(0, 0, 0, 0.85 * alpha))
	draw_string(font, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(color, alpha))


func _bar(origin: Vector2, width: float, value: float, ghost: float, color: Color, team: Color, alpha: float) -> void:
	var h := 3.0 * MobileMode.ui_scale()  # mais grossa no celular (ADR-56)
	draw_rect(Rect2(origin - Vector2(1, 1), Vector2(width + 2, h + 2.0)), Color(team.darkened(0.5), 0.8 * alpha))
	draw_rect(Rect2(origin, Vector2(width * ghost, h)), Color(1, 1, 1, 0.9 * alpha))
	draw_rect(Rect2(origin, Vector2(width * value, h)), Color(color, alpha))


## Seta vermelha na borda de um anel apontando de onde veio o golpe que você levou.
func _draw_hit_arrow(camera: Camera3D) -> void:
	var since := Time.get_ticks_msec() / 1000.0 - float(camera_owner.get("hit_time"))
	var from: Vector3 = camera_owner.get("hit_from")
	if since > ARROW_LIFE or from == Vector3.ZERO:
		return
	var local := camera.global_transform.affine_inverse() * from
	var angle := atan2(local.x, -local.z)  # 0 = à frente, positivo = à direita
	var center := get_viewport_rect().size * 0.5
	var alpha := 1.0 - since / ARROW_LIFE
	var dir := Vector2(sin(angle), -cos(angle))
	var radius := 62.0
	var tip := center + dir * (radius + 14.0)
	var side := Vector2(-dir.y, dir.x)
	draw_arc(center, radius, angle - PI * 0.5 - 0.45, angle - PI * 0.5 + 0.45, 14, Color(RED, 0.8 * alpha), 4.0)
	draw_colored_polygon(PackedVector2Array([tip, center + dir * (radius + 2.0) + side * 8.0, center + dir * (radius + 2.0) - side * 8.0]), Color(RED, alpha))


func _draw_splats() -> void:
	for s in _splats:
		var k: float = s.t / s.life
		var alpha := (1.0 - k) * 0.85
		var drip := Vector2(0.0, 14.0 * k)
		for b: Vector3 in s.blobs:
			var p: Vector2 = s.pos + Vector2(b.x, b.y)
			draw_circle(p, b.z, Color(BLOOD, alpha))
			draw_circle(p + drip * (b.z / 7.0), b.z * 0.45, Color(BLOOD, alpha * 0.8))
