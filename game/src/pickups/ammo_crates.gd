extends Node3D
## Caixas de munição pesada (ADR-55, metralhadora no ADR-73). Só aparecem com uma arma PESADA no
## arsenal do jogador: até `crate_max` na pista, uma nova a cada `crate_every` s, sempre à frente
## dele. Cada uma dá um foguete à bazuca e um pente cheio à metralhadora (o que couber). Caixa
## verde-oliva com faixas amarelas e a munição pintada, girando no ar, com um facho de luz.

const BEAM := Color(0.75, 0.9, 0.3)

var track: RingTrack
var bike: Node3D  ## bike.gd (loadout, bazooka, sim)
var rules: JoustRules  ## base da luta; as da arma pesada vêm da moto (melhorias)
var referee: Node
var crates: Array[Node3D] = []
var _timer := 3.0
var _rng := RandomNumberGenerator.new()
var _t := 0.0


func _ready() -> void:
	_rng.randomize()
	top_level = true


func _physics_process(delta: float) -> void:
	_t += delta
	for c in crates:
		c.rotation.y = _t * 1.6
		(c.get_child(0) as Node3D).position.y = 0.15 * sin(_t * 2.5 + c.get_index())
	if bike == null or track == null or rules == null or (referee != null and bool(referee.get("over"))):
		return
	var loadout: Loadout = bike.get("loadout")
	var heavy := loadout.in_slot(WeaponCatalog.HEAVY) if loadout != null else ([] as Array[StringName])
	if heavy.is_empty():
		return
	var own: JoustRules = bike.call("rules_of", heavy[0])
	_timer -= delta
	if _timer <= 0.0 and crates.size() < own.crate_max:
		_timer = own.crate_every
		_spawn(heavy)
	var sim: BikeSim = bike.get("sim")
	var me := sim.world_position() + sim.world_up() * 0.9
	for c in crates.duplicate():
		if c.global_position.distance_to(me) < rules.crate_radius and _give(heavy):
			Sfx.play_at(get_parent(), &"crate", c.global_position, -2.0)
			ImpactFx.light_flash(get_parent(), c.global_position, BEAM, 5.0, 8.0, 0.2)
			ImpactFx.burst(get_parent(), c.global_position, BEAM, 18, 4.0)
			crates.erase(c)
			c.queue_free()


## Entrega a munição. Falso se não coube nada (a caixa fica na pista).
func _give(heavy: Array[StringName]) -> bool:
	var took := false
	if heavy.has(WeaponCatalog.BAZOOKA):
		took = (bike.get("bazooka") as BazookaState).add_rocket(bike.call("rules_of", WeaponCatalog.BAZOOKA)) or took
	if heavy.has(WeaponCatalog.MACHINE_GUN):
		took = (bike.get("machine_gun") as MachineGunState).add_mags(bike.call("rules_of", WeaponCatalog.MACHINE_GUN)) or took
	if heavy.has(WeaponCatalog.NUKE):
		took = (bike.get("nuke") as NukeState).add_bomb(bike.call("rules_of", WeaponCatalog.NUKE)) or took
	if heavy.has(WeaponCatalog.DRONE):
		took = (bike.get("drone") as DroneState).add(bike.call("rules_of", WeaponCatalog.DRONE)) or took
	if took and referee != null and referee.get("fighters")[0].has_perk(&"intendente"):
		referee.get("fighters")[0].heal(0.0, 10.0)
	return took


## Uma caixa entre 60 e 200 m à frente do jogador, numa faixa qualquer da pista.
func _spawn(heavy: Array[StringName]) -> void:
	var sim: BikeSim = bike.get("sim")
	var ahead := _rng.randf_range(60.0, 200.0) * float(sim.direction)
	var s_at := track.wrap_s(sim.s + ahead)
	var x_at := _rng.randf_range(-track.half_width * 0.6, track.half_width * 0.5)
	var crate := _make_crate(heavy.has(WeaponCatalog.MACHINE_GUN) and not heavy.has(WeaponCatalog.BAZOOKA))
	add_child(crate)
	crate.global_position = track.to_world(s_at, x_at) + track.surface_normal(s_at, x_at) * 1.0
	NukeFx.stand(crate, track, s_at)
	crates.append(crate)


## `bullets`: pinta uma fileira de balas no lugar do foguete.
func _make_crate(bullets: bool = false) -> Node3D:
	var root := Node3D.new()
	var body := Node3D.new()
	root.add_child(body)
	var olive := LowPoly.material(Color(0.32, 0.36, 0.2), 0.1, 0.3)
	var stripe := LowPoly.material(Color(0.95, 0.78, 0.15), 0.0, 1.5)
	var red := LowPoly.material(Color(0.95, 0.2, 0.12), 0.0, 1.5)
	LowPoly.part(body, LowPoly.box(Vector3.ZERO, Vector3(1.0, 0.6, 0.6)), olive)
	for x: float in [-0.4, 0.4]:
		LowPoly.part(body, LowPoly.box(Vector3(x, 0, 0), Vector3(0.08, 0.62, 0.62)), stripe)
	for z: float in [-0.305, 0.305]:
		if bullets:
			for k in 5:
				var x := -0.24 + k * 0.12
				LowPoly.part(body, LowPoly.box(Vector3(x, -0.05, z), Vector3(0.05, 0.22, 0.01)), stripe)
				LowPoly.part(body, LowPoly.box(Vector3(x, 0.09, z), Vector3(0.035, 0.08, 0.01)), red)
			continue
		# Foguete pintado dos dois lados.
		LowPoly.part(body, LowPoly.box(Vector3(-0.05, 0, z), Vector3(0.45, 0.1, 0.01)), red)
		LowPoly.part(body, LowPoly.box(Vector3(0.22, 0, z), Vector3(0.1, 0.06, 0.01)), stripe)
	var beam := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.12
	cyl.bottom_radius = 0.25
	cyl.height = 14.0
	cyl.radial_segments = 6
	beam.mesh = cyl
	var beam_mat := LowPoly.material(BEAM, 0.0, 2.0)
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_mat.albedo_color = Color(BEAM, 0.25)
	beam.material_override = beam_mat
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.position = Vector3(0, 7.0, 0)
	root.add_child(beam)
	return root


func clear() -> void:
	for c in crates:
		c.queue_free()
	crates.clear()
