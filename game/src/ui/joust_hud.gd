extends Control
## HUD da justa (M2), seguindo o catálogo de feedback (ADR-19) em versão placeholder:
## - vida dupla do jogador (PILOTO/MOTO) embaixo à esquerda; a do rival fica sobre ele (3D) e no topo;
## - na aproximação: postura atual (ATAQUE / ESCUDO / EMBALADO), distância e a régua de
##   linha de passagem (colisão, alcance, linha perfeita), com ✦ dourado quando o crítico está garantido;
## - no contato: resultado grande no centro, dano sofrido e câmera lenta curta;
## - seta na borda quando o rival está fora da visão (ADR-24);
## - fim: VITÓRIA ou DERROTA, com REVANCHE.

const RED := Color(1.0, 0.32, 0.28)
const ORANGE := Color(1.0, 0.7, 0.25)
const CYAN := Color(0.35, 0.95, 1.0)
const GOLD := Color(1.0, 0.82, 0.3)
const GREEN := Color(0.45, 0.95, 0.5)
const GRAY := Color(0.55, 0.55, 0.62)

const OUTCOME_COLORS := {
	EncounterResolver.Outcome.HIT: GREEN,
	EncounterResolver.Outcome.CRIT: GOLD,
	EncounterResolver.Outcome.PARRIED: CYAN,
	EncounterResolver.Outcome.TOO_FAR: GRAY,
	EncounterResolver.Outcome.WRONG_SIDE: GRAY,
	EncounterResolver.Outcome.COLLISION: ORANGE,
}

const GAUGE_RANGE := 4.5  ## m mostrados na régua (de 0 até aqui, para a esquerda)
const SLOW_MOTION_SCALE := 0.3
const SLOW_MOTION_SECONDS := 0.45  ## em tempo real

var referee: Node  ## joust_referee.gd
var camera_owner: Node3D  ## bike.gd (tem `camera`)

var _player_rider: ProgressBar
var _player_machine: ProgressBar
var _rival_rider: ProgressBar
var _rival_machine: ProgressBar
var _stance_label: Label
var _distance_label: Label
var _gauge: Control
var _gauge_marker: ColorRect
var _crit_star: Label
var _toast: Label
var _toast_detail: Label
var _toast_time := 0.0
var _flash: ColorRect
var _arrow: Polygon2D
var _rival_tag: Label
var _end_panel: VBoxContainer
var _end_label: Label
var _slow_until_ms := 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash = ColorRect.new()
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash.color = Color(1, 0.1, 0.05, 0.0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash)
	_build_health()
	_build_approach()
	_build_toast()
	_build_end()
	_arrow = Polygon2D.new()
	_arrow.polygon = PackedVector2Array([Vector2(12, 0), Vector2(-8, -8), Vector2(-4, 0), Vector2(-8, 8)])
	_arrow.color = RED
	_arrow.visible = false
	add_child(_arrow)
	_rival_tag = _label(self, "", 8, Color.WHITE)
	_rival_tag.add_theme_constant_override("outline_size", 4)
	_rival_tag.add_theme_color_override("font_outline_color", Color.BLACK)
	_rival_tag.visible = false
	referee.connect("encounter", _on_encounter)
	referee.connect("finished", _on_finished)


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _process(delta: float) -> void:
	if referee == null:
		return
	var max_health: float = referee.get("MAX_HEALTH")
	_player_rider.value = float(referee.get("player_rider")) / max_health * 100.0
	_player_machine.value = float(referee.get("player_machine")) / max_health * 100.0
	_rival_rider.value = float(referee.get("rival_rider")) / max_health * 100.0
	_rival_machine.value = float(referee.get("rival_machine")) / max_health * 100.0
	_update_approach()
	_update_arrow()
	var real_delta := delta / maxf(Engine.time_scale, 0.01)
	if _toast_time > 0.0:
		_toast_time -= real_delta
		var alpha := clampf(_toast_time / 0.4, 0.0, 1.0)
		_toast.modulate.a = alpha
		_toast_detail.modulate.a = alpha
	_flash.color.a = maxf(0.0, _flash.color.a - real_delta * 1.5)
	if _slow_until_ms > 0 and Time.get_ticks_msec() >= _slow_until_ms:
		Engine.time_scale = 1.0
		_slow_until_ms = 0


func _update_approach() -> void:
	var in_window: bool = referee.call("in_warning_window") and not bool(referee.get("over"))
	for node: Control in [_stance_label, _distance_label, _gauge, _crit_star]:
		node.visible = in_window
	if not in_window:
		return
	var stance: int = referee.call("player_stance")
	match stance:
		EncounterResolver.Stance.ATTACK:
			_stance_label.text = "ATAQUE"
			_stance_label.add_theme_color_override("font_color", RED)
		EncounterResolver.Stance.SHIELD:
			_stance_label.text = "ESCUDO"
			_stance_label.add_theme_color_override("font_color", CYAN)
		_:
			_stance_label.text = "EMBALADO"
			_stance_label.add_theme_color_override("font_color", GRAY)
	var distance: float = referee.call("approach_distance")
	_distance_label.text = "AOI a %d m  •  acelere = ataque  •  freie = escudo" % roundi(distance)
	var lateral: float = referee.call("lateral_left")
	var t := clampf(lateral / GAUGE_RANGE, -0.05, 1.05)
	# A régua cresce para a esquerda: 0 m na direita (colisão), longe na esquerda.
	_gauge_marker.position.x = _gauge.size.x * (1.0 - t) - _gauge_marker.size.x * 0.5
	var sim: BikeSim = referee.call("player_sim")
	var rules: JoustRules = referee.get("rules")
	_crit_star.visible = stance == EncounterResolver.Stance.ATTACK \
			and EncounterResolver.would_crit(sim.speed / sim.stats.max_speed, lateral, rules)


## Marcador do rival (ADR-19, ADR-24): em 640×360 a moto some de longe, então ela ganha uma
## seta por cima (na tela) ou na borda (fora da visão), com nome e distância. A cor é o
## telegraph honesto da postura dela: vermelho = ataque, ciano = escudo, branco = nada.
func _update_arrow() -> void:
	var camera: Camera3D = camera_owner.get("camera") if camera_owner != null else null
	var rival: Node3D = referee.get("rival")
	if camera == null or rival == null or bool(referee.get("over")):
		_arrow.visible = false
		_rival_tag.visible = false
		return
	var color := Color.WHITE
	match int(rival.call("stance")):
		EncounterResolver.Stance.ATTACK:
			color = RED
		EncounterResolver.Stance.SHIELD:
			color = CYAN
	_arrow.color = color
	_rival_tag.add_theme_color_override("font_color", color)
	var target := rival.global_position + Vector3.UP * 2.4
	var view := get_viewport_rect().size
	var in_front := not camera.is_position_behind(target)
	var screen := camera.unproject_position(target)
	var distance := camera.global_position.distance_to(rival.global_position)
	_arrow.visible = true
	_rival_tag.visible = true
	_rival_tag.text = "AOI %d m" % roundi(distance)
	_rival_tag.reset_size()
	if in_front and Rect2(Vector2.ZERO, view).grow(-12.0).has_point(screen):
		_arrow.position = screen
		_arrow.rotation = PI / 2.0
		_rival_tag.position = screen + Vector2(-_rival_tag.size.x * 0.5, -24.0)
		return
	var center := view * 0.5
	var dir := screen - center
	if not in_front:
		dir = -dir
	if dir.length_squared() < 1.0:
		dir = Vector2(0, 1)
	dir = dir.normalized()
	var margin := view * 0.5 - Vector2(24, 24)
	var scale_to_edge := minf(absf(margin.x / dir.x) if absf(dir.x) > 0.001 else INF, absf(margin.y / dir.y) if absf(dir.y) > 0.001 else INF)
	_arrow.position = center + dir * scale_to_edge
	_arrow.rotation = dir.angle()
	_rival_tag.position = _arrow.position - dir * 22.0 - _rival_tag.size * 0.5


func _on_encounter(player_effect: EncounterResolver.Effect, rival_effect: EncounterResolver.Effect, _lateral: float) -> void:
	var outcome := player_effect.outcome
	var text: String = EncounterResolver.LABELS.get(outcome, "")
	var color: Color = OUTCOME_COLORS.get(outcome, Color.WHITE)
	var details: PackedStringArray = []
	if outcome == EncounterResolver.Outcome.NONE:
		text = "CRUZOU"
		color = GRAY
	if rival_effect.outcome in [EncounterResolver.Outcome.HIT, EncounterResolver.Outcome.CRIT]:
		details.append("AOI acertou você" + (" em cheio!" if rival_effect.outcome == EncounterResolver.Outcome.CRIT else ""))
	elif rival_effect.outcome == EncounterResolver.Outcome.PARRIED:
		details.append("seu escudo aparou a AOI")
	if outcome == EncounterResolver.Outcome.PARRIED:
		details.append("a AOI estava de escudo")
	if player_effect.rider_damage > 0.0:
		details.append("−%d piloto" % roundi(player_effect.rider_damage))
	if player_effect.bike_damage > 0.0:
		details.append("−%d moto" % roundi(player_effect.bike_damage))
	if rival_effect.rider_damage > 0.0 or rival_effect.bike_damage > 0.0:
		details.append("AOI −%d" % roundi(rival_effect.rider_damage + rival_effect.bike_damage))
	_toast.text = text
	_toast.add_theme_color_override("font_color", color)
	_toast_detail.text = "  •  ".join(details)
	_toast_time = 2.2
	_toast.modulate.a = 1.0
	_toast_detail.modulate.a = 1.0
	if player_effect.rider_damage + player_effect.bike_damage > 0.0:
		_flash.color.a = 0.35
	# Câmera lenta curta no contato, só para leitura (ADR-17).
	Engine.time_scale = SLOW_MOTION_SCALE
	_slow_until_ms = Time.get_ticks_msec() + int(SLOW_MOTION_SECONDS * 1000.0)


func _on_finished(player_won: bool) -> void:
	_end_label.text = "VITÓRIA" if player_won else "DERROTA"
	_end_label.add_theme_color_override("font_color", GOLD if player_won else RED)
	_end_panel.visible = true


func _build_health() -> void:
	var box := VBoxContainer.new()
	_anchor(box, Vector2(0.0, 1.0), Vector2(12, -40), Vector2(170, 34))
	add_child(box)
	_player_rider = _bar(box, "PILOTO", RED)
	_player_machine = _bar(box, "MOTO", ORANGE)
	var top := VBoxContainer.new()
	_anchor(top, Vector2(0.5, 0.0), Vector2(-70, 6), Vector2(140, 34))
	add_child(top)
	var name_label := _label(top, "AOI", 10, Color(0.75, 0.8, 1.0))
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rival_rider = _bar(top, "", RED)
	_rival_machine = _bar(top, "", ORANGE)


func _bar(parent: Control, title: String, color: Color) -> ProgressBar:
	var row := HBoxContainer.new()
	parent.add_child(row)
	if title != "":
		var label := _label(row, title, 8, color)
		label.custom_minimum_size = Vector2(40, 0)
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(110 if title != "" else 140, 8)
	bar.show_percentage = false
	bar.value = 100.0
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0, 0, 0, 0.55)
	bar.add_theme_stylebox_override("fill", fill)
	bar.add_theme_stylebox_override("background", back)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(bar)
	return bar


func _build_approach() -> void:
	var box := VBoxContainer.new()
	_anchor(box, Vector2(0.5, 1.0), Vector2(-120, -92), Vector2(240, 70))
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(box)
	_stance_label = _label(box, "", 18, GRAY)
	_stance_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_distance_label = _label(box, "", 8, Color(0.85, 0.85, 0.9))
	_distance_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Régua da linha de passagem: zonas do ADR-17, crescendo para a esquerda.
	_gauge = Control.new()
	_gauge.custom_minimum_size = Vector2(240, 10)
	box.add_child(_gauge)
	var rules := JoustRules.new()
	_zone(0.0, rules.collision_distance, ORANGE)
	_zone(rules.collision_distance, rules.max_reach, Color(GREEN, 0.75))
	_zone(rules.ideal_distance - rules.crit_tolerance, rules.ideal_distance + rules.crit_tolerance, GOLD)
	_zone(rules.max_reach, GAUGE_RANGE, Color(GRAY, 0.5))
	_gauge_marker = ColorRect.new()
	_gauge_marker.color = Color.WHITE
	_gauge_marker.size = Vector2(3, 16)
	_gauge_marker.position.y = -3
	_gauge.add_child(_gauge_marker)
	_crit_star = _label(box, "✦ CRÍTICO GARANTIDO", 10, GOLD)
	_crit_star.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _zone(from_m: float, to_m: float, color: Color) -> void:
	var rect := ColorRect.new()
	rect.color = color
	rect.anchor_top = 0.0
	rect.anchor_bottom = 1.0
	rect.anchor_left = 1.0 - to_m / GAUGE_RANGE
	rect.anchor_right = 1.0 - from_m / GAUGE_RANGE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gauge.add_child(rect)


func _build_toast() -> void:
	var box := VBoxContainer.new()
	_anchor(box, Vector2(0.5, 0.5), Vector2(-160, -80), Vector2(320, 60))
	add_child(box)
	_toast = _label(box, "", 32, Color.WHITE)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.add_theme_constant_override("outline_size", 6)
	_toast.add_theme_color_override("font_outline_color", Color.BLACK)
	_toast_detail = _label(box, "", 10, Color(0.95, 0.95, 1.0))
	_toast_detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_detail.add_theme_constant_override("outline_size", 4)
	_toast_detail.add_theme_color_override("font_outline_color", Color.BLACK)
	_toast.modulate.a = 0.0
	_toast_detail.modulate.a = 0.0


func _build_end() -> void:
	_end_panel = VBoxContainer.new()
	_anchor(_end_panel, Vector2(0.5, 0.5), Vector2(-90, -40), Vector2(180, 80))
	_end_panel.visible = false
	add_child(_end_panel)
	_end_label = _label(_end_panel, "", 36, GOLD)
	_end_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_label.add_theme_constant_override("outline_size", 6)
	_end_label.add_theme_color_override("font_outline_color", Color.BLACK)
	var again := Button.new()
	again.text = "REVANCHE"
	again.pressed.connect(func() -> void:
		Engine.time_scale = 1.0
		get_tree().reload_current_scene())
	_end_panel.add_child(again)


func _label(parent: Control, text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


## Ancora `control` num ponto relativo da tela (0 a 1) com deslocamento e tamanho em pixels.
func _anchor(control: Control, anchor: Vector2, offset: Vector2, size_px: Vector2) -> void:
	control.anchor_left = anchor.x
	control.anchor_right = anchor.x
	control.anchor_top = anchor.y
	control.anchor_bottom = anchor.y
	control.offset_left = offset.x
	control.offset_top = offset.y
	control.offset_right = offset.x + size_px.x
	control.offset_bottom = offset.y + size_px.y
