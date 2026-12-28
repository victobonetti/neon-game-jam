extends Control
## Camada de tela da justa (ADR-19 revisado pelo ADR-27). Números e palavras de dano ficam em
## combat_feedback.gd (ADR-39); aqui ficam os sinais sem texto:
## - chevron colorido sobre cada rival distante (vermelho = lança baixando, ciano = aura, branco = nada);
## - borda dourada enquanto a câmera lenta do jogador está ligada (ADR-29);
## - vinheta vermelho-escura que pulsa como um coração conforme o dano no piloto;
## - clarão curto na borda: branco quando o golpe é seu, vermelho quando sofre, ciano na aparada;
## - losango de alvo no rival de frente (ADR-31): cheio onde a ponta vai bater (dourado no
##   capacete, vermelho no peito/braço, branco na moto); vazado e tremendo se não vai acertar;
## - fim: só o botão de revanche, depois de a queda acontecer na pista.

const REGEN_CELLS := 10
const RED := Color(1.0, 0.32, 0.28)
const CYAN := Color(0.35, 0.95, 1.0)
const GOLD := Color(1.0, 0.82, 0.3)
const CHEVRON_MIN_DISTANCE := 22.0  ## m: mais perto que isso o próprio rival se lê

const VIGNETTE_SHADER := """
shader_type canvas_item;
uniform float amount = 0.0;
uniform vec4 tint : source_color = vec4(0.45, 0.0, 0.02, 1.0);
void fragment() {
	vec2 d = UV - 0.5;
	d.x *= 1.5;
	float edge = smoothstep(0.32, 0.8, length(d));
	COLOR = vec4(tint.rgb, clamp(edge * amount, 0.0, 0.92));
}
"""

var referee: Node  ## joust_referee.gd
## Botão de revanche no fim; a campanha usa a própria tela entre lutas (ADR-45).
var end_button_enabled := true
var camera_owner: Node3D  ## bike.gd (tem `camera`)

var _vignette: ColorRect
var _vignette_mat: ShaderMaterial
var _flash: ColorRect
var _flash_mat: ShaderMaterial
var _flash_level := 0.0
var _chevrons: Array[Polygon2D] = []
var _focus_mat: ShaderMaterial
var _was_charged := false
var _ready_pop := 0.0  ## 1 → 0 quando a skill acaba de carregar
var _end_button: Button
var _beat := 0.0
var _wait := 0.0  ## s até a skill carregar, mostrado quando se aperta cedo
var _wait_until := 0
var _end_delay := -1.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette_mat = _edge_material(Color(0.45, 0.0, 0.02))
	_vignette = _full_rect(_vignette_mat)
	_focus_mat = _edge_material(GOLD)
	_full_rect(_focus_mat)
	_flash_mat = _edge_material(Color.WHITE)
	_flash = _full_rect(_flash_mat)
	_end_button = Button.new()
	_end_button.text = "↻  REVANCHE"
	_end_button.focus_mode = Control.FOCUS_NONE
	_end_button.add_theme_font_size_override("font_size", 16)
	_end_button.anchor_left = 0.5
	_end_button.anchor_right = 0.5
	_end_button.anchor_top = 0.5
	_end_button.anchor_bottom = 0.5
	_end_button.offset_left = -80
	_end_button.offset_right = 80
	_end_button.offset_top = 40
	_end_button.offset_bottom = 76
	_end_button.visible = false
	_end_button.pressed.connect(func() -> void:
		Engine.time_scale = 1.0
		get_tree().reload_current_scene())
	add_child(_end_button)
	referee.connect("struck", _on_struck)
	referee.connect("skill_denied", func(wait: float) -> void:
		_wait = wait
		_wait_until = Time.get_ticks_msec() + 1400)
	referee.connect("guard_opened", func(index: int, _until: float, _mult: float) -> void:
		if index == 0:
			_flash_now(RED, 0.9))
	referee.connect("skill_used", func(index: int, id: StringName, _until: float) -> void:
		if index == 0:
			_flash_now(SkillCatalog.color_of(id), 1.0))
	if referee.has_signal("slashed"):
		referee.connect("slashed", _on_struck)  # mesmo clarão do golpe de lança (ADR-63)
	referee.connect("collided", func(a: int, b: int, _p: Vector3) -> void:
		if a == 0 or b == 0:
			_flash_now(Color(1.0, 0.55, 0.2), 0.8))
	referee.connect("finished", func(_won: bool) -> void: _end_delay = 2.2)


func _process(delta: float) -> void:
	if referee == null:
		return
	var real_delta := delta / maxf(Engine.time_scale, 0.01)
	_update_vignette(real_delta)
	_flash_level = maxf(0.0, _flash_level - real_delta * 4.0)
	_flash_mat.set_shader_parameter("amount", _flash_level)
	_focus_mat.set_shader_parameter("amount", 0.55 if bool(referee.get("slow_active")) else 0.0)
	_ready_pop = maxf(0.0, _ready_pop - real_delta * 1.6)
	var charged := float(referee.get("energy")) >= float(referee.call("player").skill_cost) - 0.001
	if charged and not _was_charged and is_inside_tree() and not bool(referee.get("over")):
		_ready_pop = 1.0
		Sfx.play(self, &"pickup", -12.0, 1.5)
	_was_charged = charged
	_update_chevrons()
	queue_redraw()
	if _end_delay > 0.0:
		_end_delay -= real_delta
		if _end_delay <= 0.0:
			_end_button.visible = end_button_enabled
			# Modo mouse (ADR-34): solta o cursor para clicar na revanche.
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Coração: quanto mais dano no piloto, mais forte e mais rápido o pulso nas bordas.
func _update_vignette(real_delta: float) -> void:
	var health: float = maxf(0.0, referee.call("player").rider) / float(referee.call("player").max_rider)
	var loss := 1.0 - health
	_beat += real_delta * lerpf(1.1, 2.6, loss)
	var phase := fmod(_beat, 1.0)
	var pulse := exp(-phase * 9.0) + 0.6 * exp(-absf(phase - 0.22) * 14.0)
	var amount := loss * (0.55 + 0.45 * pulse) * 1.3 if loss > 0.05 else 0.0
	_vignette_mat.set_shader_parameter("amount", amount)


func _update_chevrons() -> void:
	var camera: Camera3D = camera_owner.get("camera") if camera_owner != null else null
	var fighters: Array = referee.get("fighters")
	while _chevrons.size() < fighters.size() - 1:
		var chevron := Polygon2D.new()
		chevron.polygon = PackedVector2Array([Vector2(-9, -6), Vector2(0, 3), Vector2(9, -6), Vector2(9, -1), Vector2(0, 8), Vector2(-9, -1)])
		chevron.visible = false
		add_child(chevron)
		_chevrons.append(chevron)
	for i in _chevrons.size():
		_update_chevron(_chevrons[i], fighters[i + 1], camera)


func _update_chevron(chevron: Polygon2D, fighter: Object, camera: Camera3D) -> void:
	var rival: Node3D = fighter.get("node")
	if camera == null or bool(referee.get("over")) or bool(fighter.get("down")):
		chevron.visible = false
		return
	var target := rival.global_position + (fighter.get("sim") as BikeSim).world_up() * 2.3
	var distance := camera.global_position.distance_to(rival.global_position)
	var screen := camera.unproject_position(target)
	var on_screen := not camera.is_position_behind(target) and Rect2(Vector2.ZERO, get_viewport_rect().size).grow(-8.0).has_point(screen)
	chevron.visible = on_screen and distance > CHEVRON_MIN_DISTANCE
	if not chevron.visible:
		return
	match int(rival.call("stance")):
		EncounterResolver.Stance.ATTACK:
			chevron.color = RED
		EncounterResolver.Stance.SHIELD:
			chevron.color = CYAN
		_:
			chevron.color = Color.WHITE
	chevron.position = screen
	chevron.scale = Vector2.ONE * clampf(60.0 / distance, 0.6, 1.2)


## Losango de alvo (ADR-31).
func _draw() -> void:
	var camera: Camera3D = camera_owner.get("camera") if camera_owner != null else null
	_draw_lance_sight(camera)
	_draw_shield_state()
	_draw_gun_state()
	_draw_mg_sight(camera)
	_draw_shotgun_sight(camera)
	_draw_gadget_sight(camera)
	_draw_boost()
	_draw_lance_regen()
	_draw_skill()
	_draw_dash()
	_draw_lock(camera)
	_draw_outside_panel()
	var target: Object = referee.get("player_aim_target")
	if camera == null or target == null:
		return
	var point: Vector3 = referee.get("player_aim_point")
	if camera.is_position_behind(point):
		return
	var distance := camera.global_position.distance_to(point)
	if distance < 3.0:
		return
	var zone: int = referee.get("player_aim_zone")
	var screen := camera.unproject_position(point)
	var r := clampf(140.0 / distance, 4.0, 11.0)
	var t := Time.get_ticks_msec() / 1000.0
	var color := Color.WHITE
	match zone:
		HitZones.Zone.HELMET:
			color = GOLD
		HitZones.Zone.CHEST, HitZones.Zone.ARM:
			color = RED
	var pts := PackedVector2Array([Vector2(0, -r), Vector2(r, 0), Vector2(0, r), Vector2(-r, 0)])
	if zone == HitZones.Zone.NONE:
		# Não vai acertar: só o contorno, tremendo.
		screen += Vector2(sin(t * 31.0), cos(t * 27.0)) * 1.5
		for i in 4:
			draw_line(screen + pts[i], screen + pts[(i + 1) % 4], Color(1, 1, 1, 0.55), 1.5)
		return
	var grow := 1.0 + 0.15 * sin(t * 12.0)
	var filled := PackedVector2Array()
	for p in pts:
		filled.append(screen + p * grow)
	draw_colored_polygon(filled, color)
	for i in 4:
		draw_line(filled[i], filled[(i + 1) % 4], Color(0, 0, 0, 0.6), 1.0)


## Pistola na mão (ADR-46): mira em cruz no centro (modo mouse) e as balas do pente em
## risquinhos abaixo; recarregando, um arco que se fecha.
func _draw_gun_state() -> void:
	if camera_owner == null:
		return
	var gun: GunState = camera_owner.get("gun")
	if gun == null or not gun.drawn:
		return
	var rules: JoustRules = camera_owner.call("rules_of", WeaponCatalog.GUN)
	var center := get_viewport_rect().size * 0.5
	var ink := Color(1.0, 0.95, 0.85, 0.85)
	var aiming := bool(camera_owner.get("aiming"))
	if aiming:
		pass  # mirando, a alça e a massa da pistola são a mira (ADR-49): nada por cima
	elif bool(camera_owner.get("free_aim")):
		# Mirando (ADR-48): a cruz fecha e ganha um ponto no meio.
		var gap := 2.0 if aiming else 4.0
		var arm := 6.0 if aiming else 9.0
		for d: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			draw_line(center + d * gap, center + d * arm, Color(0, 0, 0, 0.6), 3.0)
			draw_line(center + d * gap, center + d * arm, ink, 1.0)
		if aiming:
			draw_rect(Rect2(center - Vector2(0.5, 0.5), Vector2(1, 1)), Color(1.0, 0.3, 0.2))
	var max_ammo := rules.gun_ammo
	var origin := center + Vector2(-max_ammo * 2.5, 40.0)
	if gun.reload_left > 0.0:
		var k := gun.reload_progress(rules)
		draw_arc(center + Vector2(0, 44), 6.0, -PI * 0.5, -PI * 0.5 + TAU * k, 16, Color(1.0, 0.75, 0.3, 0.9), 2.0)
		return
	for i in max_ammo:
		var color := Color(1.0, 0.75, 0.3, 0.95) if i < gun.ammo else Color(1, 1, 1, 0.2)
		draw_rect(Rect2(origin + Vector2(i * 5.0, 0), Vector2(3, 8)), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(origin + Vector2(i * 5.0 + 0.5, 0.5), Vector2(2, 7)), color)


## Metralhadora (ADR-80). O vão do retículo é o erro de verdade do próximo tiro: abre com o cano
## quente e fecha mirando. Vermelho = há um adversário na linha de tiro. Recarregando, um arco.
func _draw_mg_sight(camera: Camera3D) -> void:
	if camera == null or camera_owner == null:
		return
	var loadout: Loadout = camera_owner.get("loadout")
	if loadout == null or not loadout.holding(WeaponCatalog.MACHINE_GUN) or bool(camera_owner.get("boosting")):
		return
	var aim: Vector3 = camera_owner.call("mg_aim_point")
	if camera.is_position_behind(aim):
		return
	var center := get_viewport_rect().size * 0.5 if bool(camera_owner.get("free_aim")) else camera.unproject_position(aim)
	var mg: MachineGunState = camera_owner.get("machine_gun")
	if mg.reload_left > 0.0:
		var k := mg.reload_progress(camera_owner.call("rules_of", WeaponCatalog.MACHINE_GUN))
		draw_arc(center, 11.0, 0.0, TAU, 24, Color(0, 0, 0, 0.5), 3.5)
		draw_arc(center, 11.0, -PI * 0.5, -PI * 0.5 + TAU * k, 24, GOLD, 2.0)
		return
	var gap := maxf(2.5, tan(float(camera_owner.call("mg_spread_now"))) / tan(deg_to_rad(camera.fov) * 0.5) * get_viewport_rect().size.y * 0.5)
	var color := RED if _on_target(camera.global_position, aim) else (Color(1.0, 0.95, 0.85) if mg.ammo > 0 else Color(0.6, 0.6, 0.6))
	if bool(camera_owner.get("aiming")):
		# Dentro da janela da mira holográfica: ponto e anel.
		draw_arc(center, gap + 5.0, 0.0, TAU, 28, Color(0, 0, 0, 0.45), 2.5)
		draw_arc(center, gap + 5.0, 0.0, TAU, 28, Color(color, 0.95), 1.0)
		draw_rect(Rect2(center - Vector2(2, 2), Vector2(4, 4)), Color(0, 0, 0, 0.45))
		draw_rect(Rect2(center - Vector2(1.5, 1.5), Vector2(3, 3)), Color(1.0, 0.15, 0.1))
		return
	for d: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		draw_line(center + d * (gap - 1.0), center + d * (gap + 8.0), Color(0, 0, 0, 0.6), 3.5)
		draw_line(center + d * gap, center + d * (gap + 7.0), Color(color, 0.95), 1.5)
	draw_rect(Rect2(center - Vector2.ONE, Vector2(2, 2)), color)


## Escopeta (ADR-91): o círculo é o cone dos chumbos. Vermelho = tem alguém no alcance, e os
## cartuchos que restam ficam embaixo.
func _draw_shotgun_sight(camera: Camera3D) -> void:
	if camera == null or camera_owner == null:
		return
	var loadout: Loadout = camera_owner.get("loadout")
	if loadout == null or not loadout.holding(WeaponCatalog.SHOTGUN) or bool(camera_owner.get("boosting")):
		return
	var center := get_viewport_rect().size * 0.5
	var aim := camera.global_position - camera.global_basis.z * 40.0
	if not bool(camera_owner.get("free_aim")):
		aim = camera_owner.call("_aim_point", camera.global_position)
		if camera.is_position_behind(aim):
			return
		center = camera.unproject_position(aim)
	var rules: JoustRules = camera_owner.call("rules_of", WeaponCatalog.SHOTGUN)
	var sg: ShotgunState = camera_owner.get("shotgun")
	var radius := tan(deg_to_rad(rules.sg_spread)) / tan(deg_to_rad(camera.fov) * 0.5) * get_viewport_rect().size.y * 0.5
	if sg.reload_left > 0.0:
		draw_arc(center, 11.0, 0.0, TAU, 24, Color(0, 0, 0, 0.5), 3.5)
		draw_arc(center, 11.0, -PI * 0.5, -PI * 0.5 + TAU * sg.reload_progress(rules), 24, GOLD, 2.0)
		return
	var color := RED if _on_target(camera.global_position, aim, rules.sg_range) else Color(1.0, 0.95, 0.85)
	for k in 4:
		var a := PI * 0.5 * k + PI * 0.25
		draw_arc(center, radius, a - 0.5, a + 0.5, 12, Color(0, 0, 0, 0.5), 3.5)
		draw_arc(center, radius, a - 0.5, a + 0.5, 12, Color(color, 0.95), 1.5)
	draw_rect(Rect2(center - Vector2.ONE, Vector2(2, 2)), color)
	for k in rules.sg_ammo:
		var at := center + Vector2(-rules.sg_ammo * 3.5 + k * 7.0, radius + 8.0)
		draw_rect(Rect2(at, Vector2(5, 9)), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(at + Vector2(0.5, 0.5), Vector2(4, 8)), Color(0.95, 0.25, 0.18) if k < sg.ammo else Color(1, 1, 1, 0.2))


## Besta, granada e drone (ADR-142). Besta: dois braços que fecham com a carga, um arco enquanto rearma e a
## marca de baixo é onde o virote cai a 100 m. Granada e drone: um ponto com um aro.
func _draw_gadget_sight(camera: Camera3D) -> void:
	if camera == null or camera_owner == null:
		return
	var loadout: Loadout = camera_owner.get("loadout")
	if loadout == null or bool(camera_owner.get("boosting")) or not [WeaponCatalog.CROSSBOW, WeaponCatalog.FLASH, WeaponCatalog.DRONE].has(loadout.active):
		return
	var center := get_viewport_rect().size * 0.5
	var aim := camera.global_position - camera.global_basis.z * 60.0
	if not bool(camera_owner.get("free_aim")):
		aim = camera_owner.call("_aim_point", camera.global_position)
		if camera.is_position_behind(aim):
			return
		center = camera.unproject_position(aim)
	var rules: JoustRules = camera_owner.call("rules_of", loadout.active)
	var ink := Color(1.0, 0.95, 0.85)
	if loadout.active != WeaponCatalog.CROSSBOW:
		var ready: bool = (camera_owner.get("flash") as FlashState).ammo > 0 if loadout.active == WeaponCatalog.FLASH else (camera_owner.get("drone") as DroneState).charges > 0
		var tint := Color(WeaponCatalog.color_of(loadout.active), 0.95 if ready else 0.3)
		for k in 3:
			var a := TAU * k / 3.0 - PI * 0.5
			draw_arc(center, 9.0, a - 0.7, a + 0.7, 10, Color(0, 0, 0, 0.5), 3.5)
			draw_arc(center, 9.0, a - 0.7, a + 0.7, 10, tint, 1.5)
		draw_rect(Rect2(center - Vector2.ONE, Vector2(2, 2)), tint)
		return
	var xb: CrossbowState = camera_owner.get("crossbow")
	if xb.cooldown > 0.0:
		draw_arc(center, 11.0, 0.0, TAU, 24, Color(0, 0, 0, 0.5), 3.5)
		draw_arc(center, 11.0, -PI * 0.5, -PI * 0.5 + TAU * xb.progress(rules), 24, GOLD, 2.0)
		return
	var color := RED if _on_target(camera.global_position, aim) else ink
	var gap := lerpf(17.0, 6.0, smoothstep(0.0, 1.0, xb.charge))
	for side: float in [-1.0, 1.0]:
		var arm := PackedVector2Array([center + Vector2(side * (gap + 7.0), -7), center + Vector2(side * gap, 0), center + Vector2(side * (gap + 7.0), 7)])
		draw_polyline(arm, Color(0, 0, 0, 0.55), 3.5)
		draw_polyline(arm, CrossbowModel.PINK.lightened(0.25) if xb.charge >= 1.0 else color, 1.5)
	draw_rect(Rect2(center - Vector2.ONE, Vector2(2, 2)), color)
	var flight := 100.0 / rules.xb_speed
	var fall := 0.5 * rules.xb_drop * flight * flight / 100.0 / tan(deg_to_rad(camera.fov) * 0.5) * get_viewport_rect().size.y * 0.5
	draw_line(center + Vector2(-3, fall + 3.0), center + Vector2(3, fall + 3.0), Color(color, 0.7), 1.0)
	if xb.charge > 0.0 and xb.charge < 1.0:
		draw_arc(center, 24.0, PI * 0.5 - 0.7, PI * 0.5 - 0.7 + 1.4 * xb.charge, 12, CrossbowModel.PINK, 2.0)


## Há um adversário de pé na linha do olho até a mira? `reach` < 0 = o alcance das balas.
func _on_target(from: Vector3, aim: Vector3, reach: float = -1.0) -> bool:
	var to := from + (aim - from).normalized() * (reach if reach > 0.0 else float((referee.get("rules") as JoustRules).bullet_range))
	var fighters: Array = referee.get("fighters")
	for i in range(1, fighters.size()):
		var f: Object = fighters[i]
		if f.get("down") or referee.call("allied", 0, i):
			continue
		var inv := (f.get("sim") as BikeSim).pose().affine_inverse()
		if HitZones.first_hit(f.call("zone_space", inv * from), f.call("zone_space", inv * to), 0.15)[0] != HitZones.Zone.NONE:
			return true
	return false


## De fora o painel da moto não aparece (ADR-95): piloto, moto e foco vão para o pé da tela, e as setas
## dos lados fazem o papel dos LEDs (rival fora da vista).
func _draw_outside_panel() -> void:
	if camera_owner == null or not camera_owner.has_method("seen_from_outside") or not camera_owner.call("seen_from_outside"):
		return
	var f: Object = referee.call("player")
	if f.get("down"):
		return
	var view := get_viewport_rect().size
	const W := 116.0
	var origin := Vector2(view.x * 0.5 + 46.0, view.y - 57.0)  # ao lado da moto, sem cobrir a legenda nem o tanque de fogo
	if MobileMode.active():
		origin.x = minf(origin.x, view.x - 392.0)  # antes dos botões do polegar direito (ADR-160)
	else:
		origin.x = minf(origin.x, view.x - (310.0 if bool(referee.get("skills_allowed")) else 270.0))  # antes do selo da esquiva (ADR-182)
	# No ombro esquerdo (rente ao muro, ADR-122) a moto passa para a direita da tela, e as barras saem dali: para cima
	# das armas ou, no celular (sem legenda dos comandos), para a esquerda.
	var arm: Variant = camera_owner.get("_arm")
	if arm is Vector3:
		var aside := Vector2(origin.x - 152.0, origin.y) if MobileMode.active() else Vector2(view.x - W - 8.0, view.y - 116.0)
		origin = origin.lerp(aside, smoothstep(0.1, 0.6, -(arm as Vector3).x))
	var with_skill := bool(referee.get("skills_allowed"))
	draw_rect(Rect2(origin - Vector2(16, 5), Vector2(W + 22, 38 if with_skill else 27)), Color(0.02, 0.02, 0.06, 0.55))
	var rows := [[&"vida", float(f.get("rider")) / float(f.get("max_rider")), Color(1.0, 0.85, 0.3)],
			[&"moto", float(f.get("machine")) / float(f.get("max_machine")), Color(1.0, 0.55, 0.3)]]
	if with_skill:
		rows.append([&"", float(referee.get("energy")), SkillCatalog.color_of(f.get("skill"))])
	for i in rows.size():
		var at := origin + Vector2(0, i * 11.0)
		var ratio := clampf(rows[i][1], 0.0, 1.0)
		var ink: Color = RED if i < 2 and ratio < 0.3 else rows[i][2]
		if rows[i][0] == &"":
			SkillIcon.paint(self, f.get("skill"), at + Vector2(-9, 3), 4.5, ink)
		else:
			UpgradeIcon.paint(self, rows[i][0], at + Vector2(-9, 3), 4.5, ink)
		draw_rect(Rect2(at, Vector2(W, 6)), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(at, Vector2(W * ratio, 6)), ink)
	var leds: Array = camera_owner.get("rival_leds")
	for side: int in [0, 1]:
		if leds[side]:
			var way := -1.0 if side == 0 else 1.0
			var c := Vector2(view.x * 0.5 + way * view.x * 0.4, view.y * 0.5)
			draw_colored_polygon(PackedVector2Array([c + Vector2(way * 9, 0), c + Vector2(-way * 5, -9), c + Vector2(-way * 5, 9)]), Color(leds[2], 0.85))


## A carga da esquiva (ADR-182), ao lado do selo da skill. No toque, o botão já mostra.
func _draw_dash() -> void:
	if camera_owner == null or MobileMode.active() or bool(referee.call("player").down):
		return
	var sim: BikeSim = camera_owner.get("sim")
	var k := sim.dash_ready()
	var view := get_viewport_rect().size
	var c := Vector2(view.x - (166.0 if bool(referee.get("skills_allowed")) else 126.0), view.y - 26.0)
	draw_circle(c, 15.0, Color(0.02, 0.02, 0.06, 0.6))
	draw_arc(c, 13.5, 0.0, TAU, 28, Color(1, 1, 1, 0.12), 2.5)
	draw_arc(c, 13.5, -PI * 0.5, -PI * 0.5 + TAU * k, 28, Color(1, 1, 1, 0.95 if k >= 1.0 or sim.bursting else 0.5), 2.5)
	paint_dash(self, c, 7.0, Color(1, 1, 1, 0.95 if k >= 1.0 or sim.bursting else 0.35))
	if sim.dodge > 0.0:
		_flash_now(Color.WHITE, 0.22 * sim.dodge / sim.stats.dash_safe)


## Duas pontas para a direita: o impulso.
static func paint_dash(on: CanvasItem, c: Vector2, r: float, color: Color) -> void:
	for x: float in [-0.75, 0.15]:
		on.draw_polyline(PackedVector2Array([c + Vector2(x, -0.75) * r, c + Vector2(x + 0.65, 0.0) * r, c + Vector2(x, 0.75) * r]), color, maxf(1.5, r * 0.28))


## Quatro cantos em volta de um ponto: a mira travada.
static func paint_lock(on: CanvasItem, c: Vector2, r: float, color: Color, width: float) -> void:
	for k in 4:
		var d := Vector2(1 if k % 2 == 0 else -1, 1 if k < 2 else -1)
		on.draw_polyline(PackedVector2Array([c + Vector2(d.x * r * 0.4, d.y * r), c + d * r, c + Vector2(d.x * r, d.y * r * 0.4)]), color, width)
	on.draw_circle(c, maxf(1.0, r * 0.14), color)


func _draw_lock(camera: Camera3D) -> void:
	if camera == null:
		return
	var at: Variant = camera_owner.get("lock_at")
	if not at is Vector3 or camera.is_position_behind(at):
		return
	var r := clampf(330.0 / camera.global_position.distance_to(at), 9.0, 34.0)
	var c := camera.unproject_position(at)
	paint_lock(self, c, r, Color(0, 0, 0, 0.55), 3.5)
	paint_lock(self, c, r, RED, 1.5)


## Skill (ADR-97): o selo com a carga em volta e, no alto, o que está valendo em você.
func _draw_skill() -> void:
	var f: Object = referee.call("player")
	if f.get("down"):
		return
	var id: StringName = f.get("skill")
	var color := SkillCatalog.color_of(id)
	var view := get_viewport_rect().size
	var font := ThemeDB.fallback_font
	var clock: float = referee.get("clock")
	if not MobileMode.active() and bool(referee.get("skills_allowed")):  # no toque o botão já mostra
		var c := Vector2(view.x - 126.0, view.y - 26.0)  # ao lado da coluna de armas
		var charge := clampf(float(referee.get("energy")) / float(f.get("skill_cost")), 0.0, 1.0)
		var on := charge >= 1.0 or bool(referee.call("skill_active", 0))
		var r := 15.0 + 7.0 * _ready_pop
		draw_circle(c, r + 3.0, Color(0.02, 0.02, 0.06, 0.6))
		draw_arc(c, r + 1.5, 0.0, TAU, 32, Color(1, 1, 1, 0.12), 2.5)
		draw_arc(c, r + 1.5, -PI * 0.5, -PI * 0.5 + TAU * charge, 32, Color(color, 1.0 if on else 0.6), 2.5)
		SkillIcon.paint(self, id, c, r * 0.72, Color(color.lerp(Color.WHITE, _ready_pop), 1.0 if on else 0.35))
	var bars: Array[Array] = []
	if f.call("ghosted", clock):
		bars.append(["FANTASMA", float(f.get("ghost_until")) - clock, SkillCatalog.GHOST_TIME, SkillCatalog.color_of(SkillCatalog.FANTASMA)])
	elif clock < float(f.get("edge_until")):
		bars.append(["GOLPE FORTE", float(f.get("edge_until")) - clock, SkillCatalog.ghost_linger(f.get("perks")), SkillCatalog.color_of(SkillCatalog.FANTASMA)])
	if clock < float(f.get("drag_until")):
		bars.append(["LENTO", float(f.get("drag_until")) - clock, SkillCatalog.PULSE_TIME, RED])
	if f.call("opened", clock):
		bars.append(["SEM GUARDA", float(f.get("open_until")) - clock, SkillCatalog.PULSE_TIME, RED])
	var y := 56.0  # no alto: a mira e as barras dos rivais ficam livres
	for b in bars:
		var at := Vector2(view.x * 0.5 - 60.0, y)
		draw_string_outline(font, at + Vector2(0, -3), b[0], HORIZONTAL_ALIGNMENT_CENTER, 120, 11, 4, Color(0, 0, 0, 0.8))
		draw_string(font, at + Vector2(0, -3), b[0], HORIZONTAL_ALIGNMENT_CENTER, 120, 11, b[3])
		draw_rect(Rect2(at, Vector2(120, 4)), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(at, Vector2(120.0 * clampf(b[1] / b[2], 0.0, 1.0), 4)), b[3])
		y += 19.0
	if Time.get_ticks_msec() < _wait_until:
		var text := "%s EM %d s" % [SkillCatalog.DATA[id].short, ceili(_wait)]
		draw_string_outline(font, Vector2(0, view.y * 0.5 + 66.0), text, HORIZONTAL_ALIGNMENT_CENTER, view.x, 12, 4, Color(0, 0, 0, 0.8))
		draw_string(font, Vector2(0, view.y * 0.5 + 66.0), text, HORIZONTAL_ALIGNMENT_CENTER, view.x, 12, color)


## Boost (ADR-48): barra dourada que esvazia, embaixo da mira.
func _draw_boost() -> void:
	var f: Object = referee.call("player")
	var clock: float = referee.get("clock")
	var until: float = f.get("boost_until")
	if until <= clock:
		return
	var rules: JoustRules = referee.get("rules")
	var k := clampf((until - clock) / rules.boost_time, 0.0, 1.0)
	var view := get_viewport_rect().size
	var w := 120.0
	var origin := Vector2(view.x * 0.5 - w * 0.5, view.y * 0.5 - 46.0)
	var font := ThemeDB.fallback_font
	var flash := 0.75 + 0.25 * sin(Time.get_ticks_msec() / 60.0)
	draw_string(font, origin + Vector2(0, -3), "BOOST", HORIZONTAL_ALIGNMENT_CENTER, w, 12, Color(1.0, 0.75, 0.25, flash))
	draw_rect(Rect2(origin, Vector2(w, 4)), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(origin, Vector2(w * k, 4)), Color(1.0, 0.75, 0.25, 0.95))


## Bastonete quebrado na mão (ADR-102): a barra enche até ele se refazer; quase pronta, clareia.
func _draw_lance_regen() -> void:
	if camera_owner == null:
		return
	var loadout: Loadout = camera_owner.get("loadout")
	var lance: LanceState = camera_owner.get("lance_state")
	if loadout == null or lance == null or not lance.broken or not loadout.holding(WeaponCatalog.LANCE):
		return
	var part: float = referee.call("lance_regen_part", 0)
	var left: float = referee.call("lance_regen_left", 0)
	var view := get_viewport_rect().size
	var w := 130.0
	var at := Vector2(view.x * 0.5 - w * 0.5, view.y * 0.5 + 62.0)
	var font := ThemeDB.fallback_font
	var ink := WeaponCatalog.color_of(WeaponCatalog.LANCE).lerp(Color.WHITE, 0.6 * smoothstep(0.8, 1.0, part))
	draw_string_outline(font, at + Vector2(0, -3), "BASTONETE QUEBRADO", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, 3, Color(0, 0, 0, 0.8))
	draw_string(font, at + Vector2(0, -3), "BASTONETE QUEBRADO", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, ink)
	draw_string_outline(font, at + Vector2(0, -3), "%d s" % ceili(left), HORIZONTAL_ALIGNMENT_RIGHT, w, 9, 3, Color(0, 0, 0, 0.8))
	draw_string(font, at + Vector2(0, -3), "%d s" % ceili(left), HORIZONTAL_ALIGNMENT_RIGHT, w, 9, Color.WHITE)
	# Dez gomos inclinados, como energia voltando; o gomo em curso enche aos poucos.
	for k in REGEN_CELLS:
		var x := at.x + k * w / REGEN_CELLS
		var wide := w / REGEN_CELLS - 2.0
		var fill := clampf(part * REGEN_CELLS - k, 0.0, 1.0)
		_slant(x, at.y, wide, Color(0, 0, 0, 0.6))
		if fill > 0.0:
			_slant(x, at.y, wide * fill, Color(ink, 0.95 if fill >= 1.0 else 0.6))


func _slant(x: float, y: float, w: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([Vector2(x + 2, y), Vector2(x + w + 2, y), Vector2(x + w, y + 6), Vector2(x, y + 6)]), color)


## Aura em pulso (ADR-42): anel ciano em volta da mira. Acesa: o anel se esvazia com o tempo que
## resta. Recarregando: um anel fino e apagado vai se fechando até ficar pronta.
func _draw_shield_state() -> void:
	if camera_owner == null:
		return
	var lance: LanceState = camera_owner.get("lance_state")
	var rules: JoustRules = camera_owner.get("rules")
	if lance == null or rules == null:
		return
	var center := get_viewport_rect().size * 0.5
	var radius := 30.0
	if lance.shielding:
		var left := 1.0 - lance.shield_time / rules.shield_duration
		draw_arc(center, radius, -PI * 0.5, -PI * 0.5 + TAU * left, 32, Color(0, 0, 0, 0.5), 5.0)
		draw_arc(center, radius, -PI * 0.5, -PI * 0.5 + TAU * left, 32, Color(0.35, 0.95, 1.0, 0.9), 3.0)
	elif lance.shield_cooldown > 0.0:
		var ready := 1.0 - lance.shield_recharge(rules)
		draw_arc(center, radius, -PI * 0.5, -PI * 0.5 + TAU * ready, 32, Color(0.35, 0.95, 1.0, 0.5), 2.0)


## Mira de golpe (ADR-34, revista no ADR-145): o centro da tela é para onde a arma vai. A lança tem um aro, que
## espera no centro enquanto ela está erguida e, baixando, passa a mostrar onde a ponta está de verdade
## (cansada, ela cai). Com outra arma na mão, nada de aro.
func _draw_lance_sight(camera: Camera3D) -> void:
	if camera == null or not bool(camera_owner.get("free_aim")):
		return
	var center := get_viewport_rect().size * 0.5
	var loadout: Loadout = camera_owner.get("loadout")
	if loadout != null and loadout.holding_primary():
		draw_rect(Rect2(center - Vector2(2, 2), Vector2(4, 4)), Color(0, 0, 0, 0.55))
		draw_rect(Rect2(center - Vector2(1, 1), Vector2(2, 2)), Color.WHITE)
	else:
		draw_rect(Rect2(center - Vector2(1, 1), Vector2(2, 2)), Color(1, 1, 1, 0.7))
	var lance: LanceState = camera_owner.get("lance_state")
	if lance.broken or loadout == null or not loadout.holding(WeaponCatalog.LANCE) or bool(camera_owner.get("boosting")):
		return
	var tip: Vector3 = (camera_owner as Node3D).global_transform * lance.sample_points(camera_owner.get("rules"), 0.0)[0]
	var at := center if camera.is_position_behind(tip) else lance_sight_at(center, camera.unproject_position(tip), lance.lowered)
	var color := RED.lerp(Color.WHITE, 1.0 - lance.lowered)
	color.a = 0.75 + 0.2 * lance.lowered
	var r := 5.0 + 3.0 * (1.0 - lance.lowered)
	draw_arc(at, r, 0.0, TAU, 20, Color(0, 0, 0, color.a * 0.6), 2.5)
	draw_arc(at, r, 0.0, TAU, 20, color, 1.0)


## Onde fica o aro: no centro com a lança erguida, na ponta com ela quase baixa.
static func lance_sight_at(center: Vector2, tip: Vector2, lowered: float) -> Vector2:
	return center.lerp(tip, smoothstep(0.75, 1.0, lowered))


func _on_struck(attacker: int, defender: int, result: EncounterResolver.Result, _point: Vector3) -> void:
	if attacker != 0 and defender != 0:
		return  # golpe entre rivais: só o mundo mostra
	var attacker_is_player := attacker == 0
	match result.attacker.outcome:
		EncounterResolver.Outcome.PARRIED, EncounterResolver.Outcome.PERFECT_PARRY:
			_flash_now(CYAN, 0.9 if result.attacker.outcome == EncounterResolver.Outcome.PERFECT_PARRY else 0.5)
		EncounterResolver.Outcome.SHAFT:
			_flash_now(Color.WHITE, 0.25)
		EncounterResolver.Outcome.CRIT:
			_flash_now(GOLD if attacker_is_player else RED, 1.0)
		_:
			_flash_now(Color.WHITE if attacker_is_player else RED, 0.6)


func _flash_now(color: Color, strength: float) -> void:
	_flash_mat.set_shader_parameter("tint", color)
	_flash_level = maxf(_flash_level, strength)


func _edge_material(tint: Color) -> ShaderMaterial:
	var shader := ShaderCache.from_code(VIGNETTE_SHADER)
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("tint", tint)
	mat.set_shader_parameter("amount", 0.0)
	return mat


func _full_rect(mat: ShaderMaterial) -> ColorRect:
	var rect := ColorRect.new()
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.material = mat
	add_child(rect)
	return rect
