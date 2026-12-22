extends Node3D
## Visual e som do rastro de fogo (ADR-51): as chamas do chão numa só MultiMesh (dois quads
## cruzados com o shader de chama), a chama no escape de quem está soltando fogo, o fogo em
## cima de quem está queimando e, para o jogador, a borda da tela em brasa e o marcador do tanque.

const FLAME_SHADER := preload("res://src/weapons/flame.gdshader")
const MAX_FLAMES := 700
const CRACKLE_EVERY := 0.42  ## s entre estalos enquanto solta fogo

var referee: Node  ## joust_referee.gd
var ui: CanvasLayer
var _mm: MultiMesh
var _glow: ColorRect
var _gauge: Control
var _crackle := {}
var _spray: PuffCloud  ## jato para a frente (ADR-60)
var _spray_smoke: PuffCloud
var _emit_timer := 0.0
var _spray_step := 0.0  ## m que o jato anda neste quadro
const SPRAY_SPEED := 22.0  ## m/s do jato em relação à moto
const SPRAY_LIFE := 0.5  ## s: SPRAY_SPEED × isso ≈ alcance do jato
const SPRAY_EVERY := 0.008  ## s entre baforadas


func _ready() -> void:
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_custom_data = true
	_mm.mesh = _flame_mesh()
	_mm.instance_count = MAX_FLAMES
	_mm.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.name = "Flames"
	node.multimesh = _mm
	var mat := ShaderMaterial.new()
	mat.shader = FLAME_SHADER
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin = 4000.0  # as instâncias se espalham pela pista toda
	add_child(node)
	if ui != null:
		_glow = ColorRect.new()
		_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var glow_mat := ShaderMaterial.new()
		glow_mat.shader = _glow_shader()
		_glow.material = glow_mat
		_glow.visible = false
		ui.add_child(_glow)
		_gauge = FireGauge.new()
		_gauge.set("referee", referee)
		_gauge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_gauge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ui.add_child(_gauge)
	_spray = PuffCloud.new()
	_spray.additive = true
	_spray.max_puffs = 520
	add_child(_spray)
	_spray_smoke = PuffCloud.new()
	_spray_smoke.max_puffs = 200
	add_child(_spray_smoke)
	referee.connect("burned", _on_burned)
	referee.connect("extinguished", _on_extinguished)
	referee.connect("flame_changed", _on_flame_changed)


func _process(delta: float) -> void:
	if referee == null:
		return
	var trails: FireTrails = referee.call("fires")
	var clock: float = referee.get("clock")
	var n := 0
	for f: FireTrails.Flame in trails.flames:
		if n >= MAX_FLAMES:
			break
		var power := trails.strength(f, clock)
		if power <= 0.02:
			continue
		var size := 0.7 + 0.5 * power
		var ang := float(f.owner * 7 + n) * 1.3
		_mm.set_instance_transform(n, Transform3D(Basis(Vector3.UP, ang).scaled(Vector3(size, size * 1.25, size)), f.pos))
		_mm.set_instance_custom_data(n, Color(fposmod(f.pos.x * 0.37 + f.pos.z * 0.11, 1.0), power, 0, 0))
		n += 1
	var fighters: Array = referee.get("fighters")
	# Quantas levas cabem neste quadro: o jato fica contínuo mesmo com poucos quadros por segundo.
	_emit_timer -= delta
	var batches := 0
	while _emit_timer <= 0.0 and batches < 12:
		_emit_timer += SPRAY_EVERY
		batches += 1
	var emit := batches > 0
	_spray_step = SPRAY_SPEED * delta
	for i in fighters.size():
		var fi: Object = fighters[i]
		var sim: BikeSim = fi.get("sim")
		var node: Node3D = fi.get("node")
		if n >= MAX_FLAMES - 4 or not node.is_inside_tree():
			continue
		if fi.get("flaming") and emit:
			for b in batches:
				_emit_spray(fi, sim, node)
		if fi.get("flaming"):
			# Labareda do bico do lança-chamas até o chão (ADR-54); sem lança-chamas, do escape.
			var back := sim.world_position() - sim.forward_vector() * 1.0 + Vector3.UP * 0.55
			if node.has_method("flame_ground"):
				back = (node.call("flame_ground") as Vector3) + Vector3.UP * 0.25
			# Labareda deitada saindo do escapamento para trás (ADR-72), em todos, você também.
			var exhaust := sim.world_position() - sim.forward_vector() * 1.15 + sim.surface_up() * 0.5
			var basis := Basis.looking_at(-sim.forward_vector(), Vector3.UP) * Basis(Vector3.RIGHT, -1.35)
			_mm.set_instance_transform(n, Transform3D(basis.scaled(Vector3(0.55, 1.7, 0.55)), exhaust))
			_mm.set_instance_custom_data(n, Color(0.3 + i * 0.1, 1.0, 0, 0))
			n += 1
			_crackle[i] = float(_crackle.get(i, 0.0)) - delta
			if float(_crackle[i]) <= 0.0:
				_crackle[i] = CRACKLE_EVERY
				Sfx.play_at(get_parent(), &"flame", back, -10.0 if i == 0 else -6.0, randf_range(0.9, 1.1))
		if fi.call("burning", clock) and i != 0:
			# Rival pegando fogo: chama sobre o corpo.
			var body := sim.world_position() + Vector3.UP * 0.9
			_mm.set_instance_transform(n, Transform3D(Basis.IDENTITY.scaled(Vector3(0.9, 1.3, 0.9)), body))
			_mm.set_instance_custom_data(n, Color(0.7 + i * 0.13, 1.0, 0, 0))
			n += 1
	_mm.visible_instance_count = n
	if _glow != null and fighters.size() > 0:
		var me: Object = fighters[0]
		var burning: bool = me.call("burning", clock) and not me.get("down")
		_glow.visible = burning
		if burning:
			(_glow.material as ShaderMaterial).set_shader_parameter("strength", clampf((float(me.get("burn_until")) - clock) / 1.0, 0.3, 1.0))


## Jato do pós-combustor (ADR-60, para trás no ADR-72): baforadas que saem do escapamento
## PARA TRÁS da moto e vão do branco-amarelo ao laranja e ao vermelho; fumaça escura no fim.
func _emit_spray(fi: Object, sim: BikeSim, node: Node3D) -> void:
	var origin := sim.world_position() - sim.forward_vector() * 1.15 + sim.surface_up() * 0.55
	var forward := -sim.forward_vector()  # "frente" do jato: para trás da moto
	var carry := sim.forward_vector() * sim.speed
	for k in 2:
		var dir := (forward + sim.surface_up() * -0.03 + Vector3(randf_range(-1, 1), randf_range(-0.5, 1), randf_range(-1, 1)) * 0.15).normalized()
		var hot := Color(1.0, 0.75, 0.35, 0.42).lerp(Color(1.0, 0.4, 0.1, 0.42), randf())
		# Nasce ao longo do primeiro metro e meio: o jato sai do bico como um fluxo, sem buraco.
		_spray.emit(origin + dir * randf_range(0.05, 0.6 + _spray_step), carry + dir * SPRAY_SPEED * randf_range(0.85, 1.1),
				SPRAY_LIFE * randf_range(0.85, 1.15), 0.3, randf_range(2.6, 3.8), hot, Color(0.85, 0.1, 0.05, 0.0), 0.0, 2.0)
	if randf() < 0.5:
		var dir := (forward + Vector3(randf_range(-1, 1), randf_range(0, 1), randf_range(-1, 1)) * 0.12).normalized()
		_spray_smoke.emit(origin + forward * 3.0, carry + dir * SPRAY_SPEED * 0.7, 0.9, 0.6, 2.6,
				Color(0.25, 0.18, 0.16, 0.0), Color(0.15, 0.13, 0.15, 0.45), 0.0, 2.0)


func _on_burned(_owner: int, target: int, point: Vector3) -> void:
	Sfx.play_at(get_parent(), &"sizzle", point, -2.0 if target == 0 else -4.0)
	ImpactFx.burst(get_parent(), point, Color(1.0, 0.55, 0.15), 14, 4.0)


func _on_extinguished(_index: int, point: Vector3) -> void:
	Sfx.play_at(get_parent(), &"sizzle", point, -6.0, 1.4)
	ImpactFx.burst(get_parent(), point, Color(0.85, 0.85, 0.9), 16, 2.5)


func _on_flame_changed(index: int, on: bool) -> void:
	if on:
		var node: Node3D = referee.get("fighters")[index].get("node")
		if node.is_inside_tree():
			Sfx.play_at(get_parent(), &"flame", node.global_position + Vector3.UP * 0.6, -4.0, 0.8)


static func _flame_mesh() -> ArrayMesh:
	# Dois quads cruzados de 1 × 1,6 m com a base no chão.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 2:
		var a := PI * 0.5 * k
		var side := Vector3(cos(a), 0.0, sin(a)) * 0.5
		var h := Vector3.UP * 1.6
		var quad := [[-side, Vector2(0, 1)], [side, Vector2(1, 1)], [side + h, Vector2(1, 0)], [-side + h, Vector2(0, 0)]]
		for idx: int in [0, 1, 2, 0, 2, 3]:
			st.set_uv(quad[idx][1])
			st.add_vertex(quad[idx][0])
	return st.commit()


static func _glow_shader() -> Shader:
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
uniform float strength = 1.0;
void fragment() {
	vec2 d = abs(UV - 0.5) * 2.0;
	float edge = smoothstep(0.55, 1.0, max(d.x, d.y * 1.1));
	float flick = 0.75 + 0.25 * sin(TIME * 23.0 + UV.x * 9.0) * sin(TIME * 17.0 + UV.y * 7.0);
	COLOR = vec4(1.0, 0.38, 0.05, edge * 0.55 * strength * flick);
}
"""
	return sh


## Marcador do tanque de fogo, embaixo da tela, só para quem tem o rastro.
class FireGauge extends Control:
	var referee: Node

	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		if referee == null:
			return
		var fighters: Array = referee.get("fighters")
		if fighters.is_empty() or not fighters[0].get("fire_owned") or fighters[0].get("down"):
			return
		var fuel: float = fighters[0].get("fuel")
		var rules: JoustRules = referee.get("rules")
		var view := get_viewport_rect().size
		var node: Node = fighters[0].get("node")
		var loadout: Loadout = node.get("loadout") if node != null and "loadout" in node else null
		var in_hand := loadout != null and loadout.holding(WeaponCatalog.FIRE)
		if in_hand and bool(referee.get("player_spray_hit")):
			# Alguém atrás está no fogo (ADR-72): seta para baixo, em brasa, sobre o tanque.
			var c := Vector2(view.x * 0.5, view.y - 34.0)
			var flick := 0.8 + 0.2 * sin(Time.get_ticks_msec() * 0.04)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-9, -6), c + Vector2(9, -6), c + Vector2(0, 5) * flick]), Color(1.0, 0.6, 0.2, 0.95))
			draw_string(ThemeDB.fallback_font, c + Vector2(14, 3), "QUEIMANDO ATRÁS", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(1.0, 0.75, 0.4))
		var w := 90.0 * (1.4 if in_hand else 1.0)
		var r := Rect2(view.x * 0.5 - w * 0.5, view.y - 20.0, w, 6.0 if in_hand else 4.0)
		draw_rect(r.grow(1.0), Color(0, 0, 0, 0.6))
		var low := fuel < rules.fire_min_fuel
		var col := Color(0.45, 0.3, 0.25) if low else (Color(1.0, 0.85, 0.4) if fighters[0].get("flaming") else Color(1.0, 0.45, 0.1))
		draw_rect(Rect2(r.position, Vector2(w * fuel, r.size.y)), col)
		draw_string(ThemeDB.fallback_font, Vector2(r.position.x - 44.0, r.end.y), "FOGO", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(1.0, 0.6, 0.3, 0.9))

	## Mira do lança-chamas (ADR-60): dois colchetes em chama que mostram a largura do jato.
	## Soltando fogo, se abrem e tremulam; com alguém no jato, ficam brancos e uma chama acende
	## no meio. Sem combustível, apagados.
	func _draw_cone(view: Vector2, flaming: bool, hit: bool, empty: bool) -> void:
		var c := Vector2(view.x * 0.5, view.y * 0.5)
		var t := Time.get_ticks_msec() / 1000.0
		var spread := 46.0 + (8.0 * sin(t * 30.0) if flaming else 0.0)
		var col := Color(1.0, 0.5, 0.15, 0.55)
		if empty:
			col = Color(0.5, 0.35, 0.3, 0.35)
		elif hit:
			col = Color(1.0, 0.95, 0.8, 0.95)
		elif flaming:
			col = Color(1.0, 0.65, 0.2, 0.9)
		for side: float in [-1.0, 1.0]:
			var x := c.x + side * spread
			draw_polyline(PackedVector2Array([Vector2(x - side * 10.0, c.y - 22.0), Vector2(x, c.y - 22.0), Vector2(x, c.y + 22.0),
					Vector2(x - side * 10.0, c.y + 22.0)]), col, 2.0)
			# Lambidas de chama na ponta dos colchetes.
			draw_colored_polygon(PackedVector2Array([Vector2(x, c.y - 26.0), Vector2(x + side * 4.0, c.y - 34.0), Vector2(x - side * 3.0, c.y - 26.0)]), col)
		if hit:
			var flick := 0.8 + 0.2 * sin(t * 40.0)
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -12) * flick, c + Vector2(6, 4), c + Vector2(0, 8), c + Vector2(-6, 4)]),
					Color(1.0, 0.55, 0.15, 0.95))
