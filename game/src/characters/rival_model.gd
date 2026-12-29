extends Node3D
## Rival visto de fora (M2): moto e piloto na paleta da Aoi (Legado/aoi.webp): branco e azul,
## sol dourado, faróis duplos amarelos, braço de armadura com a lança na mão esquerda.
## A lança segue o LanceState (ADR-27): erguida, baixando, cansada, quebrada. Aura ciano = escudo.
## Dano sem texto: placas de armadura caem com o dano no piloto; fumaça e faíscas na moto.
## O piloto fica num pivô no quadril: golpes o jogam para trás; derrotado, cai.
## Coordenadas da moto: origem no chão, −Z à frente.

const LanceModel := preload("res://src/joust/lance_model.gd")
const ShieldAura := preload("res://src/fx/shield_aura.gd")
const GunModel := preload("res://src/weapons/gun_model.gd")
const RiderArms := preload("res://src/characters/rider_arms_model.gd")
const TorchModel := preload("res://src/weapons/torch_model.gd")

## Paletas das equipes (ADR-29): "white" = carenagem e capacete, "blue" = cor da equipe
## (faixa, roupa, lança), "navy" = calça, "gold" = emblema. A primeira é a da Aoi.
const PALETTES: Array[Dictionary] = [
	{"frame": MechBike.Frame.ESTRELA, "white": Color(0.88, 0.85, 0.76), "blue": Color(0.05, 0.22, 0.9), "navy": Color(0.08, 0.12, 0.34), "gold": Color(0.88, 0.7, 0.25)},
	{"frame": MechBike.Frame.LEAO, "white": Color(0.16, 0.17, 0.18), "blue": Color(0.03, 0.66, 0.24), "navy": Color(0.06, 0.16, 0.1), "gold": Color(0.75, 0.78, 0.8)},
	{"frame": MechBike.Frame.JAVALI, "white": Color(0.85, 0.75, 0.3), "blue": Color(0.5, 0.08, 0.78), "navy": Color(0.2, 0.07, 0.3), "gold": Color(0.95, 0.95, 0.9)},
]
const RUBBER := Color(0.06, 0.06, 0.08)
const STEEL := Color(0.68, 0.7, 0.76)

const LANCE_GRIP := LanceState.HAND
const HIPS := RiderBody.PELVIS

const BOB := 0.025  ## m
const REST := 0.24  ## m do chão, para a moto sem simulação (tela de início)
const LIVERIES: Array[Texture2D] = [preload("res://src/vehicle/livery/side_leao.png"), preload("res://src/vehicle/livery/side_estrela.png"), preload("res://src/vehicle/livery/side_javali.png")]
const TOPS: Array[Texture2D] = [preload("res://src/vehicle/livery/top_leao.png"), preload("res://src/vehicle/livery/top_estrela.png"), preload("res://src/vehicle/livery/top_javali.png")]
const CROWN_AT := Vector3(0, 1.81, -0.167)
const SPIN_MAX := 26.0  ## rad/s: acima disso os raios pareceriam parados na tela

var sim: BikeSim  ## de quem é esta moto; sem ela (tela de início) a moto fica parada
var gas := NAN  ## 0 a 1: o acelerador, para quem o tem na mão; sem ele, sai do que a moto anda
var ride := BikeMotion.new()
var hull: Node3D  ## tudo que é da moto
var mech: MechBike  ## a moto de peças que reagem (ADR-186)
var led := false  ## as peças já são mexidas por outro (`share`): aqui só se desenha
var _side_speed := 0.0
var _side_accel := 0.0
var _dodged := false
var _owed := 0.0  ## s que as peças ainda não andaram
var _size := 1.0
var _shadow: Node3D
var _sash: Sash
var _glance := 0.0
var _glance_wait := 1.0
var _last_at := Vector3.INF

var palette: Dictionary = PALETTES[0]
## Visual de chefe (ADR-69): &"ariete" ou &"rainha" acrescentam peças próprias; vazio = rival comum.
var style: StringName = &""
var _boss_plates: Array[Node3D] = []  ## placas do Aríete que caem na fase 2
var _crown: Node3D  ## coroa de neon da Rainha (gira sobre o capacete)
var _crown_mat: StandardMaterial3D
var _mask: Node3D  ## cara e cabelo de palhaço (ADR-170): vão com a cabeça
var _ruff: Node3D  ## a gola: vai com o peito
var _cape: Cape  ## capa de pano da Rainha
var _furnace_mat: StandardMaterial3D  ## brasa da fornalha do Aríete
var _boss_light: OmniLight3D
var _phase := 1
var _time := 0.0
var lance_pivot: Node3D
var lance: Node3D
var aura: Node3D
var _gun_pivot: Node3D
var _gun: Node3D
var _gun_id := WeaponCatalog.GUN
var _torch_pivot: Node3D
var _torch: Node3D
var rider_pivot: Node3D  ## no quadril
var _rider_body: RiderBody  ## o corpo com esqueleto (ADR-86); as armas de mão são filhas dele
var _look_at: Variant = null  ## ponto do mundo que o piloto acompanha com a cabeça
var _elbow := RiderBody.ELBOW
var twist := 0.0  ## rad: o corpo virado sobre o banco, + = esquerda (ADR-185)
var _gun_dir := Vector3.FORWARD
var _gun_kick := 0.0
var _right := []
var _hold: Variant = null  ## punho da arma pedido por quem a segura (espada, bastão, metralhadora)
var _last_heading := NAN
var _speed := 0.0
var _accel := 0.0
var _yaw_rate := 0.0
var _smoke: CPUParticles3D
var _sparks: CPUParticles3D
var _hit_amp := 0.0
var _hit_side := 0.0
var _hit_t := 10.0
var _fall := 0.0
var _fallen := false


func _ready() -> void:
	var white := LowPoly.material(palette.white)
	var blue := LowPoly.material(palette.blue)
	var gold := LowPoly.material(palette.gold, 0.6)
	var rubber := LowPoly.material(RUBBER)
	var steel := LowPoly.material(STEEL, 0.85)
	_bike()
	rider_pivot = Node3D.new()
	rider_pivot.position = HIPS
	add_child(rider_pivot)
	_rider_body = RiderBody.new()
	_rider_body.position = -HIPS
	rider_pivot.add_child(_rider_body)
	_dress()
	if style == &"":
		_sash = Sash.make(palette.blue, palette.gold)
		_rider_body.add_child(_sash)
	lance_pivot = Node3D.new()
	lance_pivot.position = LANCE_GRIP
	_rider_body.add_child(lance_pivot)
	lance = LanceModel.new()
	lance.set("primary", palette.blue)
	lance.set("secondary", palette.white)
	lance_pivot.add_child(lance)
	_gun_pivot = Node3D.new()
	_gun_pivot.position = LANCE_GRIP
	_gun_pivot.visible = false
	_rider_body.add_child(_gun_pivot)
	_gun = GunModel.new()
	_gun.set("accent", palette.gold)
	_gun.scale = Vector3.ONE * 1.4  # maior que na mão do jogador: precisa ser lida de longe
	_gun_pivot.add_child(_gun)
	# Lança-chamas do Incendiário (ADR-54): baixo, bico para o chão do lado esquerdo.
	_torch_pivot = Node3D.new()
	_torch_pivot.position = LANCE_GRIP + Vector3(-0.1, -0.15, 0.1)
	_torch_pivot.basis = Basis.looking_at(Vector3(-0.3, -0.62, -0.72).normalized(), Vector3.UP)
	_torch_pivot.visible = false
	_rider_body.add_child(_torch_pivot)
	_torch = TorchModel.new()
	_torch.scale = Vector3.ONE * 1.4
	_torch_pivot.add_child(_torch)
	aura = ShieldAura.new()
	add_child(aura)
	_smoke = ImpactFx.smoke(self, Vector3(0, 0.9, -0.6))
	_sparks = ImpactFx.sparks(self, Vector3(0, 0.6, 0.5))
	match style:
		&"ariete":
			_build_ariete(gold, steel, rubber)
		&"rainha":
			_build_rainha(white, blue, gold)
		&"palhaco":
			_mask = ClownLook.head(palette, int(palette.get("look", 0)), ink_color())
			_ruff = ClownLook.collar(palette, ink_color())
			_rider_body.add_child(_mask)
			_rider_body.add_child(_ruff)
			ClownLook.bike(hull, palette)
	for node: Node3D in [self, hull]:
		LowPoly.fuse(node, [], ink_color(), livery())
	_size = scale.x
	_add_flash_overlay(self)
	_shadow = GroundShadow.attach(self, Vector2(1.5, 2.9), team_glow(palette.blue))


## A escultura de cada piloto e as cores dela.
func _dress() -> void:
	var colors := palette
	var body := &"rider"
	match style:
		&"ariete", &"rainha":
			body = style
		&"sahur":
			body = style
			colors = {"white": Color(0.97, 0.96, 0.92), "blue": Color(0.78, 0.55, 0.32), "navy": Color(0.07, 0.05, 0.045), "gold": Color(0.52, 0.32, 0.16)}
	_rider_body.setup(body, colors, ink_color())
	var m := _rider_body.skin.material
	m.set_shader_parameter("glow_team", team_glow(palette.blue))
	m.set_shader_parameter("lamp", team_glow(palette.blue))
	match style:
		&"sahur":
			m.set_shader_parameter("gold_metal", 0.0)
			m.set_shader_parameter("wood", 1.0)
		&"ariete":
			m.set_shader_parameter("steel", Color(0.2, 0.2, 0.22))
			m.set_shader_parameter("lamp", Color(1.0, 0.42, 0.08))
			m.set_shader_parameter("lamp_energy", 3.0)
		&"rainha":
			m.set_shader_parameter("steel", Color(0.78, 0.77, 0.84))
		_:
			m.set_shader_parameter("emblem_on", _emblem())


## Contorno de nanquim: preto de perto, na cor da equipe (escura) de longe (ADR-85).
func ink_color() -> Color:
	return ink_of(palette)


## Emblema no peito do piloto, pela cor da equipe: sol, raio, lua ou chama.
func _emblem() -> Vector4:
	var hue := (palette.blue as Color).h
	if hue > 0.25 and hue < 0.5:
		return Vector4(0, 1, 0, 0)
	if hue > 0.7 and hue < 0.92:
		return Vector4(0, 0, 1, 0)
	return Vector4(0, 0, 0, 1) if hue < 0.15 else Vector4(1, 0, 0, 0)


## A moto do jogador é uma só: a de fora usa as peças e a suspensão que a primeira pessoa já mexe (ADR-187).
func share(rig: BikeRig, motion: BikeMotion) -> void:
	mech.rig = rig
	ride = motion
	led = true


## A moto de uma paleta, sem piloto: a da primeira pessoa.
static func build_bike(colors: Dictionary) -> MechBike:
	var bike := MechBike.new()
	bike.setup(colors.frame, colors, team_glow(colors.blue), ink_of(colors), livery_of(colors, colors.frame))
	return bike


static func ink_of(colors: Dictionary) -> Color:
	return (colors.blue as Color).lerp(Color.BLACK, 0.45)


## O chassi desta moto: o da paleta, ou o que combina com o chefe.
func frame() -> int:
	if palette.has("frame"):
		return palette.frame
	return {&"ariete": MechBike.Frame.JAVALI, &"antipoda": MechBike.Frame.JAVALI, &"sahur": MechBike.Frame.JAVALI, &"rainha": MechBike.Frame.ESTRELA, &"palhaco": int(palette.get("look", 0))}.get(style, MechBike.Frame.LEAO)


## Pintura da moto (ADR-85, ADR-186): cada chassi tem o seu bicho, o seu número e as suas faixas, nas cores da equipe.
func livery() -> Dictionary:
	return livery_of(palette, frame())


static func livery_of(colors: Dictionary, chassis: int) -> Dictionary:
	return {"livery": 1, "livery_tex": LIVERIES[chassis], "livery_top": TOPS[chassis], "emblem": colors.gold, "team": colors.blue, "pale": colors.white if (colors.white as Color).get_luminance() > 0.3 else Color(0.85, 0.83, 0.76)}


## Pisca de golpe (ADR-39): uma camada sem luz por cima de toda a malha (menos a aura).
## Parada, ela é só o contorno de luz na cor da equipe (ADR-83), mais forte de longe.
const FLASH_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back;
//RIG
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 team : source_color = vec4(1.0);
uniform float amount = 0.0;
void fragment() {
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	float far = smoothstep(6.0, 45.0, -VERTEX.z);
	float rim = clamp(edge * mix(0.6, 1.0, far) + far * 0.18, 0.0, 0.85);
	ALBEDO = mix(team.rgb, tint.rgb, clamp(amount * 1.5, 0.0, 1.0));
	ALPHA = max(rim, amount);
}
"""
const FLASH_RIG := """#include "res://src/fx/rig.gdshaderinc"
void vertex() {
	VERTEX = rig_point(UV2.y, VERTEX);
	NORMAL = rig_way(UV2.y, NORMAL);
}
"""
var _flash_mat: ShaderMaterial
var _flash_rig: ShaderMaterial  ## o mesmo, para a moto de peças soltas
var _flash := 0.0
var _flash_color := Color.WHITE


## A cor da equipe acesa: mesmo tom, clara e viva, para o contorno e o brilho no chão.
static func team_glow(color: Color) -> Color:
	return Color.from_hsv(color.h, clampf(color.s, 0.0, 0.8), 1.0)


func _add_flash_overlay(node: Node) -> void:
	if _flash_mat == null:
		var shader := ShaderCache.from_code(FLASH_SHADER)
		_flash_mat = ShaderMaterial.new()
		_flash_mat.shader = shader
		_flash_mat.set_shader_parameter("team", team_glow(palette.blue))
		if mech != null:
			_flash_rig = ShaderMaterial.new()
			_flash_rig.shader = ShaderCache.from_code(FLASH_SHADER.replace("//RIG", FLASH_RIG))
			_flash_rig.set_shader_parameter("team", team_glow(palette.blue))
			mech.flash_with(_flash_rig)
	for child in node.get_children():
		if child == aura or child is MuzzleFlash or child.has_meta(&"ink"):
			continue
		if child is MeshInstance3D and not child.has_meta(&"rig"):
			(child as MeshInstance3D).material_overlay = _flash_mat
		_add_flash_overlay(child)


## Golpe recebido: pisca na cor (vermelho no piloto, branco na moto, ciano na aparada).
func flash(color: Color, strength: float = 1.0) -> void:
	if _flash_mat == null:
		return
	for m: ShaderMaterial in [_flash_mat, _flash_rig]:
		if m != null:
			m.set_shader_parameter("tint", color)
	_flash_color = color
	_flash = maxf(_flash, strength)


## Lança e aura a partir do estado físico (o mesmo que o árbitro usa para o golpe).
func show_lance(state: LanceState, rules: JoustRules, speed_ratio: float) -> void:
	if rider_pivot == null:
		return
	# A lança é a da física: não sobe nem desce com a suspensão.
	lance_pivot.transform = _level() * RiderBody.twist_frame(twist) * Transform3D(state.basis(rules, speed_ratio) * state.parry_basis(), LANCE_GRIP)
	lance.call("extend", state.thrust)
	lance.call("set_broken", state.broken)
	lance.call("set_glow", Color(1.0, 0.15, 0.1, 0.45 * state.lowered) if state.lowered > 0.3 and not state.broken else Color(0, 0, 0, 0))
	aura.call("set_active", state.shielding)


## Troca a pistola pela escopeta remendada (ADR-91), com o pano na cor dele.
func carry_shotgun() -> void:
	_gun_id = WeaponCatalog.SHOTGUN
	_gun_pivot.remove_child(_gun)
	_gun.free()
	_gun = ShotgunModel.new()
	_gun.set("cloth", palette.blue)
	_gun.scale = Vector3.ONE * 1.4
	_gun_pivot.add_child(_gun)


## Pistola na mão da lança (ADR-46): `dir` no espaço da moto, para onde ela aponta.
func show_gun(drawn: bool, dir: Vector3) -> void:
	if _gun_pivot == null:
		return
	_gun_pivot.visible = drawn and not _fallen
	lance_pivot.visible = not drawn
	if drawn and dir.length() > 0.01:
		# O braço inteiro aponta (ADR-110): a mão gira em volta do ombro, a arma não roda sozinha.
		_gun_dir = dir.normalized()
		_aim_gun()


func _aim_gun() -> void:
	var pose := HeldArms.aimed(_gun_dir, _gun_id, _gun_kick)
	_gun_pivot.transform = _level() * RiderBody.twist_frame(twist) * pose


## Lança-chamas na mão no lugar da lança (ADR-54); `firing` acende a labareda do bico.
func show_torch(held: bool, firing: bool) -> void:
	if _torch_pivot == null:
		return
	_torch_pivot.visible = held and not _fallen
	if held:
		lance_pivot.visible = false
	_torch.set("firing", firing and held and not _fallen)


## Bico do lança-chamas no mundo (de onde sai a labareda).
func torch_nozzle() -> Vector3:
	if _torch != null and _torch.is_inside_tree():
		return _torch.to_global(TorchModel.NOZZLE)
	return global_position + Vector3.UP


func gun_kick() -> void:
	if _gun != null:
		_gun.call("kick")
	_gun_kick = 1.0
	kick_body(1.0)


## Coice no corpo de quem atira.
func kick_body(amount: float) -> void:
	if rider_pivot != null:
		_rider_body.recoil(amount)


## A cabeça e o tronco acompanham este ponto do mundo (nulo = olha a pista).
## O capacete na pista, com o corpo inclinado como está.
func helmet_at() -> Vector3:
	if not is_instance_valid(_rider_body) or not _rider_body.is_inside_tree():
		return global_transform * HitZones.HELMET_CENTER
	return _rider_body.global_transform * (_rider_body.head * HitZones.HELMET_CENTER)


func look_toward(point: Variant) -> void:
	_look_at = point


## A mão esquerda segura a arma que está em `weapon` (espaço da moto). Vale por um quadro.
func hold(weapon: Transform3D, size: float = 1.0, elbow: Vector3 = RiderBody.ELBOW) -> void:
	_hold = _level() * _grip_on(weapon, size)
	_elbow = elbow


## A mão direita fora do guidão neste quadro: `wrist` no espaço da moto, `blend` 0 a 1.
func reach_right(wrist: Transform3D, blend: float) -> void:
	_right = [_level() * wrist, blend]


static func _grip_on(weapon: Transform3D, size: float) -> Transform3D:
	var grip := RiderArms.gun_hand_frame()
	return weapon.orthonormalized() * Transform3D(grip.basis, grip.origin * size)


## Golpe recebido: o piloto é jogado para trás (0 a 1) e torce para o lado do golpe
## (`side`: +1 golpe vindo da direita dele, −1 da esquerda), balançando como mola (ADR-39).
func knock(amount: float, side: float = 0.0) -> void:
	if rider_pivot != null:
		_rider_body.hit(amount, side)
	if mech != null and not led:
		mech.rig.hit(amount, side)
	_hit_amp = maxf(amount, 0.25)
	_hit_side = side
	_hit_t = 0.0


## Dano acumulado (0 a 1) no piloto e na moto.
func set_damage(rider_loss: float, bike_loss: float) -> void:
	if is_instance_valid(_rider_body):  # o corpo pode já ter voado da moto e sumido (ADR-35)
		var plates := _rider_body.plate_count
		_rider_body.skin.set_lost(clampi(floori(rider_loss * (plates + 1)), 0, plates))
	_smoke.emitting = bike_loss > 0.3
	_sparks.emitting = bike_loss > 0.6
	wear_out(bike_loss)


## Derrota: o piloto tomba para trás e a moto deita.
func fall() -> void:
	_fallen = true


## Arrancado da moto (ADR-35): entrega o corpo para voar sozinho; a lança voa à parte; a moto fica.
func detach_rider() -> Node3D:
	var body := rider_pivot
	rider_pivot = null
	if is_inside_tree():
		_rider_body.let_go()
		if lance_pivot.visible and get_parent() != null and get_parent().get_parent() != null:
			# A lança escapa da mão e voa para o lado.
			var push := global_transform.basis * Vector3(-2.5, 4.5, -_speed * 0.7)
			var sim: Variant = get_parent().get("sim")
			var up: Vector3 = (sim as BikeSim).world_up() if sim is BikeSim else Vector3.UP
			WeaponDrop.let_go(lance_pivot, get_parent().get_parent(), push, global_transform.basis * Vector3(3.0, 5.0, 1.0), global_position.dot(up) + 0.1, up)
	if aura != null:
		aura.call("set_active", false)
	return body


func _process(delta: float) -> void:
	_time += delta
	_measure(delta)
	_move_bike(delta)
	_flash = maxf(0.0, _flash - delta * 4.0)
	if _flash_mat != null:
		_flash_mat.set_shader_parameter("amount", _flash * 0.85)
		if _flash_rig != null:
			_flash_rig.set_shader_parameter("amount", _flash * 0.85)
		if is_instance_valid(_rider_body):
			_rider_body.skin.set_flash(_flash_color, _flash * 0.85)
	_hit_t += delta
	if _fallen:
		_fall = minf(1.0, _fall + delta * 1.5)
	if rider_pivot != null:
		_ride(delta)
		# A moto sacode junto com o golpe.
		var jolt := Vector3.UP * absf(_hit_amp * exp(-5.0 * _hit_t) * cos(17.0 * _hit_t)) * 0.06
		if sim == null:
			position.y = jolt.y + REST + BOB * sin(_time * 2.3)
			rotation.z = _fall * 1.2
		else:
			var at := Transform3D(Basis(Vector3.BACK, _fall * 1.2), jolt + Vector3.UP * BOB * sin(_time * 2.3) * (1.0 - _fall)) * ride.body()
			transform = Transform3D(at.basis * _size, at.origin * _size)
			_shadow.transform = transform.affine_inverse() * Transform3D(Basis.IDENTITY * _size, Vector3.UP * (0.06 - sim.lift))  # fica no chão
	_animate_boss(delta)


## Suspensão, guidão e as peças que reagem (ADR-112, ADR-186).
func _move_bike(delta: float) -> void:
	if mech == null or delta <= 0.0:
		return
	if led:
		if is_visible_in_tree():
			mech.push()
		return
	var p := {"speed": 0.0}
	if sim != null:
		var air := sim.mode == BikeSim.Mode.AIR
		var fall := -sim.air_vel.dot(sim.world_up()) if air else 0.0
		ride.step(delta, {"speed": _speed, "accel": _accel, "yaw_rate": _yaw_rate, "lean": sim.lean, "slide": sim.slide,
				"air": air, "fall": fall, "boost": sim.boost_speed > 0.0})
		mech.rig.bars = ride.bars()
		var fast := Vector2(_speed, _side_speed).length()
		p = {"speed": fast, "top": sim.stats.max_speed, "accel": _accel, "side": _side_accel, "yaw_rate": _yaw_rate, "air": air, "fall": fall,
				"turbo": sim.bursting or sim.boost_speed > 0.0 or sim.surge > 0.35 or fast > sim.stats.max_speed * 1.2}
		if not is_nan(gas):
			p.gas = gas
		if sim.dodge > 0.0 and not _dodged:
			mech.rig.dash(_base().basis.orthonormalized().inverse() * sim.dash_way())
		_dodged = sim.dodge > 0.0
	# De longe ninguém vê a chapa tremer: um quadro em cada três basta.
	_owed += delta
	var eye := get_viewport().get_camera_3d() if is_inside_tree() else null
	if eye != null and _owed < 0.045 and eye.global_position.distance_squared_to(global_position) > 2500.0:
		return
	mech.rig.step(_owed, p)
	_owed = 0.0
	if is_visible_in_tree():
		mech.push()


## Leva do espaço da simulação para o do quadro, que a suspensão tirou do lugar.
func _level() -> Transform3D:
	return Transform3D.IDENTITY if sim == null or rider_pivot == null else ride.body().affine_inverse()


## Moto batida (0 a 1 perdido): o guidão balança, as chapas ficam frouxas e se soltam uma a uma (ADR-186).
func wear_out(loss: float) -> void:
	if led:
		return
	ride.wear = smoothstep(0.4, 0.9, loss)
	if mech == null:
		return
	mech.shed(loss, _speed)


## Onde a moto está sem o balanço do quadro.
func _base() -> Transform3D:
	if not is_inside_tree():
		return transform
	return (get_parent() as Node3D).global_transform if sim != null and get_parent() is Node3D else global_transform


## Velocidade, aceleração e giro, tirados do próprio movimento: serve para bots e para a rede.
func _measure(delta: float) -> void:
	if delta <= 0.0 or not is_inside_tree():
		return
	var base := _base()
	var ahead := -base.basis.z.normalized()
	var heading := atan2(-ahead.x, -ahead.z)
	if _last_at != Vector3.INF and not is_nan(_last_heading):
		var moved := base.origin - _last_at
		if moved.length() < 5.0:  # salto de posição (volta à pista) não é velocidade
			var k := 1.0 - exp(-9.0 * delta)
			var now := moved.dot(ahead) / delta
			_accel = lerpf(_accel, clampf((now - _speed) / delta, -30.0, 30.0), k * 0.4)
			_speed = lerpf(_speed, now, k)
			var aside := moved.dot(base.basis.x.normalized()) / delta
			_side_accel = lerpf(_side_accel, clampf((aside - _side_speed) / delta, -40.0, 40.0), k * 0.5)
			_side_speed = lerpf(_side_speed, aside, k)
			_yaw_rate = lerpf(_yaw_rate, clampf(wrapf(heading - _last_heading, -PI, PI) / delta, -4.0, 4.0), k)
	_last_heading = heading
	_last_at = base.origin


## O corpo montado: para onde a mão vai e para onde ele olha.
func _ride(delta: float) -> void:
	var p := {"speed": _speed, "accel": _accel, "yaw_rate": _yaw_rate, "twist": twist}
	if sim != null:
		p.merge({"bars": mech.rig.bars if led else ride.bars(), "air": sim.mode == BikeSim.Mode.AIR, "dip": ride.front + ride.rear})
	_gun_kick = move_toward(_gun_kick, 0.0, delta * 5.0)
	if _hold is Transform3D:
		p.grip = _hold
		p.elbow = _elbow
	elif _gun_pivot.visible:
		_aim_gun()
		p.grip = _grip_on(_gun_pivot.transform, _gun.scale.x)
	elif lance_pivot.visible:
		p.grip = lance_pivot.transform * RiderArms.lance_hand_frame()
	_hold = null
	if not _right.is_empty():
		p.right = _right[0]
		p.right_blend = _right[1]
		_right = []
	if _look_at is Vector3 and is_inside_tree():
		var to := global_transform.affine_inverse() * (_look_at as Vector3) - RiderBody.HEAD
		if to.length() > 0.5 and (to.z < to.length() * 0.35 or absf(twist) > 0.5):  # quem ficou para trás não é seguido
			p.look = to
		_glance_wait -= delta
		if to.z > 2.0 and to.length() < 18.0 and _glance_wait <= 0.0:  # alguém colado atrás: olha por cima do ombro
			_glance = 0.7
			_glance_wait = randf_range(2.2, 4.0)
		if _glance > 0.0:
			_glance -= delta
			p.look = Vector3(signf(to.x) * 2.6, 0.0, 1.0)
	rider_pivot.rotation = Vector3(_fall * 1.3, 0.0, -_fall * 0.4)
	_rider_body.animate(delta, p)
	if _sash != null:
		_sash.blow(delta, clampf(_speed / 45.0, 0.0, 1.0), clampf(_yaw_rate * 0.5, -0.8, 0.8), _rider_body.hips)


func _bike() -> void:
	hull = _group(self)
	mech = MechBike.new()
	hull.add_child(mech)
	mech.low_seat = style == &"rainha"
	mech.setup(frame(), palette, team_glow(palette.blue), ink_color(), livery())


func _group(parent: Node3D) -> Node3D:
	var node := Node3D.new()
	parent.add_child(node)
	return node


# --- Visual dos chefes (ADR-69) -----------------------------------------------------------------

## O ARÍETE: um aríete de cerco sobre rodas. Cabeça de carneiro de bronze com chifres enrolados
## na frente, placas pretas rebitadas nos flancos (caem na fase 2), fornalha acesa atrás,
## capacete com chifres e ombreiras enormes. Tudo 15% maior que uma moto comum.
func _build_ariete(gold: Material, steel: Material, rubber: Material) -> void:
	scale = Vector3.ONE * 1.15
	var bronze := LowPoly.material(palette.blue.lightened(0.15), 0.7)
	var iron := LowPoly.material(Color(0.1, 0.1, 0.11), 0.6)
	# Cabeça do aríete: cunha de bronze à frente do garfo, com testa reforçada.
	LowPoly.part(hull, LowPoly.tube(PackedVector3Array([Vector3(0, 0.78, -0.95), Vector3(0, 0.74, -1.35), Vector3(0, 0.66, -1.62)]),
			PackedVector2Array([Vector2(0.24, 0.26), Vector2(0.22, 0.22), Vector2(0.12, 0.14)]), 8, 1.4), bronze)
	LowPoly.part(hull, LowPoly.box(Vector3(0, 0.66, -1.66), Vector3(0.3, 0.22, 0.08)), iron)
	# Chifres enrolados para os lados e para trás.
	for side: float in [-1.0, 1.0]:
		var pts := PackedVector3Array()
		var radii := PackedVector2Array()
		for k in 9:
			var t := k / 8.0
			var a := t * 4.2
			pts.append(Vector3(side * (0.18 + 0.16 * sin(a) + 0.12 * t), 0.86 + 0.18 * cos(a) - 0.1 * t, -1.3 + 0.2 * t - 0.12 * sin(a)))
			radii.append(Vector2.ONE * lerpf(0.075, 0.02, t))
		LowPoly.part(hull, LowPoly.tube(pts, radii, 6, 2.0), gold)
	# Placas pretas rebitadas nos flancos: caem na fase 2.
	for side: float in [-1.0, 1.0]:
		for k in 3:
			var plate := Node3D.new()
			plate.position = Vector3(side * 0.31, 0.72, -0.55 + 0.45 * k)
			hull.add_child(plate)
			LowPoly.part(plate, LowPoly.box(Vector3.ZERO, Vector3(0.05, 0.36, 0.42), Basis(Vector3.FORWARD, side * 0.12)), iron)
			for r in 2:
				LowPoly.part(plate, LowPoly.box(Vector3(side * 0.03, 0.1 - 0.2 * r, 0.0), Vector3(0.03, 0.04, 0.04)), gold)
			_boss_plates.append(plate)
	# Fornalha atrás: grade de ferro e brasa.
	LowPoly.part(hull, LowPoly.box(Vector3(0, 0.75, 1.0), Vector3(0.34, 0.3, 0.22)), iron)
	_furnace_mat = LowPoly.material(Color(1.0, 0.45, 0.1), 0.0, 3.0)
	LowPoly.part(hull, LowPoly.box(Vector3(0, 0.75, 1.115), Vector3(0.24, 0.18, 0.02)), _furnace_mat)
	for k in 3:
		LowPoly.part(hull, LowPoly.box(Vector3(-0.08 + 0.08 * k, 0.75, 1.125), Vector3(0.02, 0.22, 0.02)), iron)
	_boss_light = _make_boss_light(Color(1.0, 0.55, 0.2), Vector3(0, 1.1, 1.3))


## A RAINHA: realeza de corrida. Coroa de neon magenta flutuando sobre o capacete (gira),
## capa longa que tremula atrás, asas brancas com filete dourado na carenagem e um brilho magenta.
func _build_rainha(white: Material, blue: Material, gold: Material) -> void:
	_crown_mat = LowPoly.material(Color(1.0, 0.3, 0.75), 0.0, 1.4)
	_crown = Node3D.new()
	_crown.position = CROWN_AT
	_rider_body.add_child(_crown)
	for k in 7:
		var a := TAU * k / 7.0
		var base := Vector3(cos(a) * 0.17, 0.0, sin(a) * 0.17)
		LowPoly.part(_crown, LowPoly.frustum(base, base + Vector3(0, 0.12 + 0.06 * (k % 2), 0), 0.03, 0.005, 4), _crown_mat)
	LowPoly.part(_crown, LowPoly.tube(PackedVector3Array([Vector3(0, -0.02, 0), Vector3(0, 0.02, 0)]),
			PackedVector2Array([Vector2(0.19, 0.19), Vector2(0.19, 0.19)]), 14, 2.0, Vector3.FORWARD), _crown_mat)
	_cape = Cape.make(palette.blue, palette.navy, palette.gold)
	add_child(_cape)
	# Asas na carenagem.
	for side: float in [-1.0, 1.0]:
		LowPoly.part(hull, LowPoly.box(Vector3(side * 0.42, 0.86, -0.25), Vector3(0.36, 0.03, 0.7),
				Basis(Vector3.FORWARD, side * 0.35) * Basis(Vector3.UP, side * 0.35)), white)
		LowPoly.part(hull, LowPoly.box(Vector3(side * 0.56, 0.93, -0.38), Vector3(0.12, 0.035, 0.6),
				Basis(Vector3.FORWARD, side * 0.35) * Basis(Vector3.UP, side * 0.35)), gold)
	_boss_light = _make_boss_light(Color(1.0, 0.3, 0.75), Vector3(0, 1.9, 0.0))


func _make_boss_light(color: Color, at: Vector3) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = 1.4
	l.omni_range = 6.0
	l.position = at
	l.shadow_enabled = false
	add_child(l)
	return l


## Fase 2 (ADR-69): o Aríete perde as placas (voam para os lados) e a fornalha ruge; a coroa
## da Rainha fica vermelha e gira mais rápido.
func set_phase(phase: int) -> void:
	if phase == _phase:
		return
	_phase = phase
	if style == &"ariete" and phase >= 2:
		var falling := preload("res://src/weapons/falling_part.gd")
		for plate in _boss_plates:
			if not is_instance_valid(plate) or not plate.is_inside_tree():
				continue
			var xf := plate.global_transform
			var part: Node3D = falling.new()
			plate.get_parent().remove_child(plate)
			for child in plate.get_children():
				child.owner = null
			part.add_child(plate)
			plate.transform = Transform3D.IDENTITY
			get_tree().current_scene.add_child(part)
			part.global_transform = xf
			part.set("velocity", global_transform.basis.x * signf(plate.position.x) * 4.0 + Vector3.UP * 4.0)
			part.set("life", 2.5)
		_boss_plates.clear()
		if _furnace_mat != null:
			_furnace_mat.albedo_color = Color(1.0, 0.25, 0.05)
			_furnace_mat.emission_energy_multiplier = 6.0
		if _boss_light != null:
			_boss_light.light_energy = 2.5
	elif style == &"rainha" and phase >= 2:
		if _crown_mat != null:
			_crown_mat.albedo_color = Color(1.0, 0.12, 0.12)
			_crown_mat.emission = Color(1.0, 0.12, 0.12)
		if _boss_light != null:
			_boss_light.light_color = Color(1.0, 0.15, 0.2)
			_boss_light.light_energy = 2.2


func _animate_boss(delta: float) -> void:
	# A coroa e a capa vão com o corpo quando a Rainha cai.
	if is_instance_valid(_crown) and is_instance_valid(_rider_body):
		var spin := Basis(Vector3.UP, _time * (1.2 if _phase == 1 else 4.0))
		_crown.transform = _rider_body.head * Transform3D(spin, CROWN_AT + Vector3.UP * sin(_time * 2.5) * 0.02)
	if is_instance_valid(_mask) and is_instance_valid(_rider_body):
		_mask.transform = _rider_body.head * Transform3D(Basis.IDENTITY, ClownLook.HEAD)
		_ruff.transform = _rider_body.chest
	if is_instance_valid(_cape) and _cape.is_inside_tree():
		if is_instance_valid(_rider_body) and _rider_body.is_inside_tree():
			_cape.anchor = _rider_body.chest
			var tumble := _rider_body.get_parent().get_parent() as RiderTumble
			_cape.wind = tumble.velocity if tumble != null else -global_transform.basis.z.normalized() * _speed
			_cape.step(delta, _rider_body.global_transform.orthonormalized())
			_cape.visible = is_visible_in_tree() or tumble != null
		else:
			_cape.visible = false
	if _furnace_mat != null:
		_furnace_mat.emission_energy_multiplier = (3.0 if _phase == 1 else 6.0) * (0.75 + 0.25 * sin(_time * 13.0))
