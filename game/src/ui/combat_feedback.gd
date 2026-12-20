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
## O dano vem da diferença de vida a cada quadro: pega golpes, choques e raspões no muro.

const AMBER := Color(1.0, 0.72, 0.25)
const CYAN := Color(0.35, 0.95, 1.0)
const GOLD := Color(1.0, 0.85, 0.3)
const RED := Color(1.0, 0.22, 0.18)
const BLOOD := Color(0.5, 0.0, 0.03)
const FLOAT_LIFE := 1.1  ## s (tempo real)
const BAR_RANGE := 45.0  ## m: barras sobre rivais mais perto que isso
const LABEL_RANGE := 50.0  ## m: textos de golpes entre rivais
const GHOST_DELAY := 0.45  ## s antes da parte perdida começar a escorrer
const ARROW_LIFE := 1.2

var referee: Node  ## joust_referee.gd
var camera_owner: Node3D  ## bike.gd

var _floaters: Array[Dictionary] = []
var _splats: Array[Dictionary] = []
var _last: Array[Vector2] = []  ## (piloto, moto) no quadro anterior
var _pending: Array[Vector2] = []  ## dano pequeno acumulado (raspão no muro)
var _pending_t: Array[float] = []
var _ghost: Array[Vector2] = []  ## barras brancas que escorrem
var _ghost_hold: Array[float] = []
var _rng := RandomNumberGenerator.new()
var _last_usec := 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rng.randomize()
	_last_usec = Time.get_ticks_usec()
	if referee != null:
		referee.connect("struck", _on_struck)
		referee.connect("eliminated", _on_eliminated)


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
	for s in _splats:
		s.t += dt
	_splats = _splats.filter(func(s: Dictionary) -> bool: return s.t < s.life)
	queue_redraw()


# --- Dano por diferença de vida --------------------------------------------------------------

func _track_damage(dt: float) -> void:
	var fighters: Array = referee.get("fighters")
	while _last.size() < fighters.size():
		var f: Object = fighters[_last.size()]
		_last.append(Vector2(f.get("rider"), f.get("machine")))
		_pending.append(Vector2.ZERO)
		_pending_t.append(0.0)
		_ghost.append(_last[-1])
		_ghost_hold.append(0.0)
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


func _damage_numbers(index: int, loss: Vector2) -> void:
	var player := index == 0
	var big := loss.x + loss.y >= 25.0
	if loss.x >= 1.0:
		_add_number(index, "-%d" % roundi(loss.x), AMBER, 22 if player else (16 if big else 13), -0.35)
	if loss.y >= 1.0:
		_add_number(index, "-%d" % roundi(loss.y), CYAN, 18 if player else (14 if big else 11), 0.35)
	if player and loss.x >= 1.0:
		_add_splats(clampi(int(loss.x / 8.0) + 2, 2, 7))


## Número ou palavra: preso ao rival no mundo, ou no meio da tela para o jogador.
func _add_number(index: int, text: String, color: Color, size: int, side: float) -> void:
	var fighters: Array = referee.get("fighters")
	var node: Node3D = fighters[index].get("node")
	var entry := {"text": text, "color": color, "size": size, "t": 0.0, "life": FLOAT_LIFE,
		"screen": index == 0, "node": node, "jitter": Vector2(_rng.randf_range(-4, 4) + side * (90.0 if index == 0 else 22.0), _rng.randf_range(-3, 3) + absf(side) * (8.0 if index == 0 else 0.0))}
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
	match result.attacker.outcome:
		EncounterResolver.Outcome.CRIT:
			_add_label(defender, "CRÍTICO!", GOLD, 20 if mine else 14)
		EncounterResolver.Outcome.PERFECT_PARRY:
			_add_label(defender, "APARADA PERFEITA!", CYAN, 18 if mine else 12)
		EncounterResolver.Outcome.PARRIED:
			_add_label(defender, "APARADO", CYAN, 16 if mine else 12)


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


func _draw_floaters(camera: Camera3D) -> void:
	var font := ThemeDB.fallback_font
	var view := get_viewport_rect().size
	for f in _floaters:
		var k: float = f.t / f.life
		var pop := 1.0 + 0.7 * exp(-f.t * 18.0)
		var size := int(float(f.size) * pop)
		var alpha := 1.0 - smoothstep(0.7, 1.0, k)
		var at: Vector2
		if f.screen:
			# Os seus: grandes, abaixo da mira, tremendo no começo.
			var shake := Vector2(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * 3.0 * exp(-f.t * 6.0)
			at = Vector2(view.x * 0.5, view.y * 0.62) + f.jitter + shake - Vector2(0, 26.0 * k)
		else:
			var node: Node3D = f.node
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
		var head := node.global_position + Vector3.UP * 2.05
		var distance := camera.global_position.distance_to(head)
		if distance > BAR_RANGE or camera.is_position_behind(head):
			continue
		var at := camera.unproject_position(head)
		var w := clampf(420.0 / distance, 16.0, 40.0)
		var alpha := clampf((BAR_RANGE - distance) / 10.0, 0.0, 1.0)
		var team: Color = f.get("team")
		_bar(at + Vector2(-w * 0.5, 0.0), w, maxf(0.0, f.get("rider")) / max_health, _ghost[i].x / max_health, AMBER, team, alpha)
		_bar(at + Vector2(-w * 0.5, 4.0), w, maxf(0.0, f.get("machine")) / max_health, _ghost[i].y / max_health, CYAN, team, alpha)


func _bar(origin: Vector2, width: float, value: float, ghost: float, color: Color, team: Color, alpha: float) -> void:
	draw_rect(Rect2(origin - Vector2(1, 1), Vector2(width + 2, 5)), Color(team.darkened(0.5), 0.8 * alpha))
	draw_rect(Rect2(origin, Vector2(width * ghost, 3)), Color(1, 1, 1, 0.9 * alpha))
	draw_rect(Rect2(origin, Vector2(width * value, 3)), Color(color, alpha))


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
