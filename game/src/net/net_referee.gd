extends "res://src/joust/joust_referee.gd"
## O árbitro do cliente no PvP (ADR-76): um espelho. Quem decide golpe, dano e fim é o servidor;
## aqui os acontecimentos que ele manda viram os mesmos sinais de sempre, então a HUD, os sons e os
## efeitos não sabem que a luta é online. O lutador 0 é quem joga aqui e o 1 é o rival.
## Balas, foguetes e chamas são simulados só para desenhar. O tempo nunca muda de velocidade.

signal pickup(event: Array)  ## esfera e caixas de munição
signal sudden_death
signal stepped  ## a moto daqui já andou neste passo

var client: PvpClient
var started := false


func _process(_delta: float) -> void:
	pass  # sem câmera lenta nem hit-stop: o relógio é de duas pessoas


func toggle_slow() -> void:
	pass


func _hit_stop() -> void:
	pass


func _hurt(_index: int, _owner: int, _rider: float, _machine: float, _kind: StringName) -> void:
	pass  # a vida chega pronta do servidor


func step(delta: float) -> void:
	if not started or fighters.size() < 2:
		return
	_dt = delta
	clock += delta
	var gap := client.now() - client.t0 - clock
	clock = maxf(0.0, clock + (gap if absf(gap) > 0.25 else gap * minf(1.0, delta * 2.0)))
	_predict_player()
	_step_bullets(delta)
	_step_rockets(delta)
	_step_jump_events()
	_step_fire(delta)
	_step_boosts()
	_push_health()
	stepped.emit()


func _step_bullets(delta: float) -> void:
	var alive: Array[Dictionary] = []
	for b in bullets:
		var from: Vector3 = b.pos
		var to: Vector3 = from + (b.vel as Vector3) * delta
		var f := fighters[1 - int(b.owner)]
		var inv := f.sim.pose().affine_inverse()
		b.pos = to
		b.traveled += (to - from).length()
		if b.traveled < rules.bullet_range and (f.down or HitZones.first_hit(inv * from, inv * to, 0.0)[0] == HitZones.Zone.NONE):
			alive.append(b)
	bullets = alive


func _step_rockets(delta: float) -> void:
	var alive: Array[Dictionary] = []
	for r in rockets:
		if fighters[int(r.owner)].has_perk(&"teleguiado"):
			_home(r, delta)
		var from: Vector3 = r.pos
		var to: Vector3 = from + (r.vel as Vector3) * delta
		r.pos = to
		r.traveled = float(r.traveled) + (to - from).length()
		# Bateu na tela: some e espera a explosão, que vem do servidor.
		if float(r.traveled) < rules.rocket_range and _rocket_hit(from, to, int(r.owner)).is_empty():
			alive.append(r)
	rockets = alive


func apply_snapshot(snap: Dictionary) -> void:
	for i in 2:
		var f := fighters[i]
		var s: Dictionary = snap.fighters[i]
		f.rider = s.rider
		f.machine = s.machine
		if i == 1 or absf(f.fuel - float(s.fuel)) > 0.2:
			f.fuel = s.fuel
		if s.burning:
			f.burn_until = maxf(f.burn_until, clock + 0.15)
		if s.broken and not f.lance.broken:
			f.lance.break_lance()
		elif not s.broken and f.lance.broken:
			f.lance.rearm()
	_push_health()


func apply_events(list: Array) -> void:
	for e: Array in list:
		_apply_event(e)


func _apply_event(e: Array) -> void:
	match StringName(str(e[0])):
		&"struck":
			struck.emit(int(e[1]), int(e[2]), PvpWire.result(e[3]), PvpWire.vector(e[4]))
		&"slashed":
			slashed.emit(int(e[1]), int(e[2]), PvpWire.result(e[3]), PvpWire.vector(e[4]))
		&"slash_parried":
			var f := fighters[int(e[1])]
			if f.sword != null:
				f.sword.parry(f.rules_for(f.melee_id(), rules))
			slash_parried.emit(int(e[1]), int(e[2]), bool(e[3]), PvpWire.vector(e[4]))
		&"shot_hit":
			shot_hit.emit(int(e[1]), int(e[2]), PvpWire.result(e[3]), PvpWire.vector(e[4]))
		&"shot_parried":
			var at := PvpWire.vector(e[4])
			if bool(e[3]):
				bullets.append(_send_back({"owner": int(e[1])}, int(e[2]), at))
			shot_parried.emit(int(e[1]), int(e[2]), bool(e[3]), at)
		&"bullet_cut":
			var cutter := fighters[int(e[1])]
			if cutter.has_perk(&"homerun") and cutter.melee_id() == WeaponCatalog.BAT:
				bullets.append(_send_back({"owner": 1 - int(e[1])}, int(e[1]), PvpWire.vector(e[2])))
			bullet_cut.emit(int(e[1]), PvpWire.vector(e[2]))
		&"collided":
			collided.emit(int(e[1]), int(e[2]), PvpWire.vector(e[3]))
		&"rammed":
			rammed.emit(int(e[1]), int(e[2]), PvpWire.vector(e[3]))
		&"rearmed":
			fighters[int(e[1])].lance.rearm()
			rearmed.emit(int(e[1]), PvpWire.vector(e[2]))
		&"exploded":
			_on_blast(int(e[1]), PvpWire.vector(e[2]), float(e[3]))
		&"blasted":
			blasted.emit(int(e[1]), int(e[2]), float(e[3]), PvpWire.vector(e[4]))
		&"perk_fired":
			perk_fired.emit(StringName(str(e[1])), PvpWire.vector(e[2]))
		&"impact":
			var node := fighters[int(e[1])].node
			if node.has_method("on_impact"):
				node.call("on_impact", PvpWire.effect(e[2]), PvpWire.vector(e[3]))
		&"kick":
			var k: Array = e[2]
			if str(k[0]) == "b":
				fighters[0].sim.blast(Vector3(k[1], k[2], k[3]))
			else:
				fighters[0].sim.apply_impact(k[1], k[2], k[3], k[4])
		&"boost":
			grant_boost(int(e[1]))
			fighters[int(e[1])].boost_until = clock + float(e[2])
		&"shot":
			_rival_shot(int(e[2]), PvpWire.vector(e[3]), PvpWire.vector(e[4]).normalized(), float(e[5]))
		&"down":
			_on_down(int(e[1]), PvpWire.vector(e[2]))
		&"sudden":
			sudden_death.emit()
		&"orb", &"orb_taken", &"crate", &"crate_taken":
			pickup.emit(e)


## Tiro do rival: aparece já onde está agora, não de onde saiu há um instante.
func _rival_shot(kind: int, origin: Vector3, dir: Vector3, at: float) -> void:
	var age := clampf(clock - at, 0.0, 0.3)
	match kind:
		BikeSample.Shot.ROCKET:
			fire_rocket(1, origin, dir)
			if not rockets.is_empty():
				rockets.back().pos = origin + (rockets.back().vel as Vector3) * age
		BikeSample.Shot.WAVE:
			for d in PvpRoom.wave_fan(dir, fighters[1].sim.surface_up()):
				fire(1, origin, d, 1.0, WeaponCatalog.SWORD, true)
		_:
			fire(1, origin, dir)
	fighters[1].node.call("show_shot", kind, dir)


func _on_blast(owner: int, point: Vector3, radius: float) -> void:
	var best := -1
	for i in rockets.size():
		if int(rockets[i].owner) == owner and (best < 0 or (rockets[i].pos as Vector3).distance_to(point) < (rockets[best].pos as Vector3).distance_to(point)):
			best = i
	if best >= 0 and (rockets[best].pos as Vector3).distance_to(point) < 60.0:
		rockets.remove_at(best)
	last_blast_radius = radius
	var atk := fighters[owner]
	if atk.has_perk(&"terra_arrasada") and radius >= atk.rules_for(WeaponCatalog.BAZOOKA, rules).blast_radius - 0.2:
		fires().scatter(owner, point, radius, clock, atk.sim.track, atk.rules_for(WeaponCatalog.FIRE, rules))
	exploded.emit(owner, point)


func _on_down(i: int, push: Vector3) -> void:
	var f := fighters[i]
	if f.down:
		return
	f.down = true
	f.fall_push = push
	if i == 0:
		f.node.call("fall", push)
	else:
		f.node.call("throw_rider", push)
	eliminated.emit(i)


func finish(won: bool) -> void:
	if over:
		return
	over = true
	player_won = won
	finished.emit(won)
