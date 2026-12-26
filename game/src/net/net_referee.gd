extends "res://src/joust/joust_referee.gd"
## O árbitro do cliente no PvP (ADR-76): um espelho. Quem decide golpe, dano e fim é o servidor;
## aqui os acontecimentos que ele manda viram os mesmos sinais de sempre, então a HUD, os sons e os
## efeitos não sabem que a luta é online. O lutador 0 é quem joga aqui; os outros jogadores vêm depois, e no fim os
## chefes (ADR-78).
## Balas, foguetes e chamas são simulados só para desenhar. A câmera lenta é da partida toda (ADR-81): o tempo daqui segue
## o relógio que todos têm igual.

signal pickup(event: Array)  ## esfera e caixas de munição
signal boss_event(event: Array)  ## reforços, segunda fase, guarda aberta, foguete travado
signal stepped  ## a moto daqui já andou neste passo

var client: PvpClient
var started := false


func _init() -> void:
	_mirror = true


func _process(_delta: float) -> void:
	var running := started and not over
	Engine.time_scale = client.slow.rate(client.real()) if running else 1.0
	slow_active = running and client.slow.active(client.real())
	energy = client.focus() if client.skills_on() else 0.0


## Só pede: quem confere a carga e liga é o servidor. A parada de tempo não desliga antes da hora: o
## tempo é de todos.
func use_skill() -> void:
	if not started or over or not client.skills_on() or fighters[0].down or fighters[0].ghosted(clock) or clock < fighters[0].pulse_until:
		return
	if client.skill_wait() > 0.0:
		skill_denied.emit(client.skill_wait())
	else:
		client.send({"m": "skill"})


func _hit_stop() -> void:
	pass


func _hurt(_index: int, _owner: int, _rider: float, _machine: float, _kind: StringName, _by: StringName = &"", _from: Vector3 = Vector3.INF) -> void:
	pass  # a vida chega pronta do servidor


func _ghost_burst(_index: int) -> void:
	pass


func step(delta: float) -> void:
	if not started or fighters.size() < 2:
		return
	_dt = delta
	clock += delta
	var gap := client.clock() - clock
	clock = maxf(0.0, clock + (gap if absf(gap) > 0.25 else gap * minf(1.0, delta * 2.0)))
	for f: Fighter in fighters:
		f.plate = 0.0 if f.immune(clock) or f.down else Armor.step(f.plate, f.held(), delta)  # só para as faíscas
	_predict_player()
	_count_broken(delta)
	_step_bullets(delta)
	_step_rockets(delta)
	_step_discs(delta)
	_step_nukes(delta)
	gadgets().step(delta)
	_step_jump_events()
	_step_fire(delta)
	_step_boosts()
	_step_skills()
	_push_health()
	stepped.emit()


## O servidor é quem devolve o bastonete; aqui só conta o tempo, para a barra (ADR-102).
func _count_broken(delta: float) -> void:
	for f in fighters:
		f.broken_for = f.broken_for + delta if f.lance.broken else 0.0


func _step_bullets(delta: float) -> void:
	var alive: Array[Dictionary] = []
	for b in bullets:
		var from: Vector3 = b.pos
		var to := _bullet_to(b, delta)
		b.pos = to
		b.traveled += (to - from).length()
		if b.traveled < float(b.get("reach", rules.bullet_range)) and not fighters[0].sim.track.blocks(from, to) and not _touches(from, to, int(b.owner)):
			alive.append(b)
	bullets = alive


func _touches(from: Vector3, to: Vector3, owner: int) -> bool:
	for i in fighters.size():
		var f := fighters[i]
		if f.down or allied(i, owner):
			continue
		var inv := f.sim.pose().affine_inverse()
		if HitZones.first_hit(f.zone_space(inv * from), f.zone_space(inv * to), 0.0)[0] != HitZones.Zone.NONE:
			return true
	return false


## De quem era a bala mais perto de `point` (o servidor não repete isso no aviso).
func _shooter_near(point: Vector3, but: int) -> int:
	var best := -1
	var best_d := 25.0
	for b in bullets:
		var d := (b.pos as Vector3).distance_to(point)
		if int(b.owner) != but and d < best_d:
			best_d = d
			best = int(b.owner)
	return best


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


## A bomba cai aqui só na tela; quem explode é o servidor. Passou da hora e nada veio: some.
func _step_nukes(delta: float) -> void:
	_drop_nukes(delta)
	nukes = nukes.filter(func(n: Dictionary) -> bool: return float(n.left) > -1.0)


## O disco daqui é só desenho: quem fere e avisa é o servidor.
func _disc_strike(_d: Dictionary, i: int, _point: Vector3) -> bool:
	return fighters[i].immune(clock) or fighters[i].shield_now() > 0.0 or _blocked(i, int(_d.owner), &"bullet") > 0.0


func apply_snapshot(snap: Dictionary) -> void:
	for i in mini(fighters.size(), (snap.fighters as Array).size()):
		var f := fighters[i]
		var s: Dictionary = snap.fighters[i]
		f.rider = s.rider
		f.machine = s.machine
		if i > 0 or absf(f.fuel - float(s.fuel)) > 0.2:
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
			var hit := PvpWire.result(e[3])
			if hit.attacker.outcome == EncounterResolver.Outcome.CHEST and not hit.attacker.lance_breaks:
				fighters[int(e[1])].lance.cracks += 1
			struck.emit(int(e[1]), int(e[2]), hit, PvpWire.vector(e[4]))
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
				var by := _shooter_near(PvpWire.vector(e[2]), int(e[1]))
				if by >= 0:
					bullets.append(_send_back({"owner": by}, int(e[1]), PvpWire.vector(e[2])))
			elif cutter.swallows() and not cutter.sword.is_active():
				cutter.sword.charge -= SWALLOW
			bullet_cut.emit(int(e[1]), PvpWire.vector(e[2]))
		&"collided":
			collided.emit(int(e[1]), int(e[2]), PvpWire.vector(e[3]))
		&"bashed":
			var basher := fighters[int(e[1])]
			if basher.guard != null:
				basher.guard.reserve = minf(1.0, basher.guard.reserve + basher.rules_for(WeaponCatalog.SHIELD, rules).holo_refund)
			bashed.emit(int(e[1]), int(e[2]), float(e[3]), PvpWire.vector(e[4]))
		&"shielded":
			var kept := fighters[int(e[1])].guard
			if kept != null:  # a reserva de verdade é a do servidor
				kept.spend(maxf(0.0, kept.reserve - float(e[3])))
			shielded.emit(int(e[1]), int(e[2]), float(e[3]), PvpWire.vector(e[4]))
		&"disc_hit":
			disc_hit.emit(int(e[1]), int(e[2]), float(e[3]), PvpWire.vector(e[4]))
		&"shield_perfect":
			shield_perfect.emit(int(e[1]), int(e[2]), PvpWire.vector(e[3]))
		&"run_over":
			run_over.emit(int(e[1]), PvpWire.vector(e[2]))
		&"rammed":
			rammed.emit(int(e[1]), int(e[2]), PvpWire.vector(e[3]))
		&"slid":
			slid.emit(int(e[1]), int(e[2]), bool(e[3]), PvpWire.vector(e[4]))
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
		&"skill":
			var who := int(e[1])
			if StringName(str(e[2])) == SkillCatalog.FANTASMA:
				_start_ghost(who, float(e[3]))
			else:
				fighters[who].pulse_until = float(e[3])
				skill_used.emit(who, SkillCatalog.PULSO, float(e[3]))
		&"drag":
			_drag(int(e[1]), float(e[2]), float(e[3]))
		&"open":
			_open_guard(int(e[1]), float(e[2]), float(e[3]))
		&"flash_burst":
			gadgets().burst_at(int(e[1]), PvpWire.vector(e[2]))
		&"hole_opened":
			gadgets().hole_at(int(e[1]), PvpWire.vector(e[2]), clampf(clock - float(e[3]), 0.0, 0.6))
		&"blinded":
			gadgets().blind(int(e[1]), int(e[2]), float(e[3]))
		&"drone":
			gadgets().launch_at(int(e[1]), int(e[2]), float(e[3]), float(e[4]), float(e[5]), int(e[6]), clampf(clock - float(e[7]), 0.0, 0.6))
		&"drone_locked":
			gadgets().lock(int(e[2]), int(e[1]))
		&"drone_shot":
			drone_shot.emit(int(e[1]), int(e[2]), bool(e[3]))
		&"drone_struck":
			drone_struck.emit(int(e[1]), PvpWire.vector(e[2]))
		&"drone_down":
			gadgets().fall(int(e[2]), bool(e[4]))
		&"shot":
			_rival_shot(int(e[1]), int(e[2]), PvpWire.vector(e[3]), PvpWire.vector(e[4]).normalized(), float(e[5]), float(e[6]) if e.size() > 6 else 1.0)
		&"down":
			_on_down(int(e[1]), PvpWire.vector(e[2]))
		&"spawn", &"phase", &"guard", &"hazard", &"hazard_gone", &"cue", &"part", &"robot":
			boss_event.emit(e)
		&"quake":  # só o desenho: quem fere é o servidor
			quakes.append({"owner": int(e[1]), "s": float(e[2]), "x": float(e[3]), "r": 0.0, "reach": float(e[4]), "done": range(fighters.size())})
			quake_started.emit(int(e[1]), fighters[int(e[1])].sim.track.to_world(float(e[2]), float(e[3])))
		&"quake_hit":
			quake_hit.emit(int(e[1]), int(e[2]), PvpWire.vector(e[3]))
		&"quake_parried":
			quake_parried.emit(int(e[1]), bool(e[2]), PvpWire.vector(e[3]))
		&"orb", &"orb_taken", &"crate", &"crate_taken":
			pickup.emit(e)


## Tiro do rival: aparece já onde está agora, não de onde saiu há um instante.
func _rival_shot(owner: int, kind: int, origin: Vector3, dir: Vector3, at: float, power: float = 1.0) -> void:
	var age := clampf(clock - at, 0.0, 0.3)
	match kind:
		BikeSample.Shot.ROCKET:
			fire_rocket(owner, origin, dir)
			if not rockets.is_empty():
				rockets.back().pos = origin + (rockets.back().vel as Vector3) * age
		BikeSample.Shot.SHOTGUN, BikeSample.Shot.SHOTGUN_AIR:
			fire_volley(owner, origin, dir)
		BikeSample.Shot.SHIELD:
			throw_shield(owner, origin, dir, 1.0)
		BikeSample.Shot.FLASH:
			gadgets().throw_flash(owner, origin, dir)
		BikeSample.Shot.BOLT:
			fire(owner, origin, dir, power, WeaponCatalog.CROSSBOW)
		BikeSample.Shot.DRONE:
			pass  # ele chega no aviso "drone"
		BikeSample.Shot.NUKE:
			call_nuke(owner, origin, clampf(clock - at, 0.0, 0.5))
		BikeSample.Shot.WAVE:
			for d in PvpRoom.wave_fan(dir, fighters[owner].sim.surface_up()):
				fire(owner, origin, d, 1.0, WeaponCatalog.SWORD, true)
		_:
			fire(owner, origin, dir)
	fighters[owner].node.call("show_shot", kind, dir)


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
	var big := atk.rules_for(WeaponCatalog.NUKE, rules).blast_radius
	for n in nukes:
		if int(n.owner) == owner and radius >= big - 0.2 and (n.point as Vector3).distance_to(point) < 45.0:
			nukes.erase(n)
			nuked.emit(owner, point)
			if atk.has_perk(&"inverno"):
				fires().scatter(owner, point, radius, clock, atk.sim.track, atk.rules_for(WeaponCatalog.FIRE, rules))
			break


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


## Quem decide o fim é o servidor.
func _is_over() -> bool:
	return false


func finish(won: bool) -> void:
	if over:
		return
	over = true
	player_won = won
	finished.emit(won)
