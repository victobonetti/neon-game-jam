class_name Sfx
extends RefCounted
## Efeitos sonoros sintetizados em código (ADR-37): ruído e osciladores a 22 kHz, 16 bits, mono.
## Combinam com o PS1 lo-fi (ADR-15) e não pesam no download. Cada som é gerado uma vez e fica
## em cache. Tocar: `Sfx.play_at(nó, &"crash", posição)` (3D) ou `Sfx.play(nó, &"slow_in")` (2D).

const RATE := 22050
const BUS := &"Sfx"
## Volume do barramento (ADR-40). A música toca a −6 dB de uma faixa com média de −21 dBFS
## (≈ −27 dB no ouvido); os efeitos sintetizados saem quase em 0 dBFS. −18 dB deixa os maiores
## impactos com pico ≈ −18 dBFS, abaixo dos picos da música (≈ −12,5): soam, mas não a cobrem.
const BUS_DB := -18.0
## Teto por som 3D: perto da fonte a atenuação inversa passaria de 0 dB (o padrão do Godot é +3).
const MAX_DB := 0.0
const NAMES: Array[StringName] = [&"clang", &"crit", &"crack", &"thud", &"crash", &"crunch", &"zap", &"whoosh", &"slow_in", &"slow_out", &"shot", &"ricochet", &"mag_out", &"mag_in", &"pickup", &"boost", &"wind", &"flame", &"sizzle", &"fall", &"warp", &"lock", &"locked", &"rocket", &"boom", &"crate", &"slash", &"hum", &"sever", &"void_on", &"tung", &"mg", &"skid", &"shotgun", &"siren", &"bomb_fall", &"nuke", &"button", &"flash", &"hole", &"hole_shut", &"flash_grip", &"flash_on", &"xb_charge", &"xb_shot", &"drone_up", &"drone_shot", &"drone_down", &"train_horn", &"train_run", &"rail", &"horn"]

static var _cache := {}
static var muted := false  ## o aquecimento cria efeitos sem querer o som deles (ADR-75)


## Quantos sons ainda faltam gerar.
static func missing() -> int:
	return NAMES.filter(func(n: StringName) -> bool: return not _cache.has(n)).size()


## Gera o próximo som que ainda não existe e já o entrega ao navegador (ADR-75). Falso quando
## não falta nenhum. Um por quadro no menu: gerar na hora do golpe travava a tela.
static func warm_next() -> bool:
	for sound in NAMES:
		if not _cache.has(sound):
			var wav := stream(sound)
			if OS.has_feature("web"):
				AudioServer.register_stream_as_sample(wav)
			return true
	return false


static func stream(sound: StringName) -> AudioStreamWAV:
	if not _cache.has(sound):
		_cache[sound] = _to_wav(generate(sound))
	return _cache[sound]


## Amostras (−1 a 1) de um som. Separado para os testes.
static func generate(sound: StringName) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(sound)
	match sound:
		&"tung":  # Tung Tung Tung Sahur (ADR-71): três batidas ocas de bastão em madeira
			var knock := _mix([_thump(170.0, 0.16, 26.0, 0.9), _bell([410.0, 1080.0], 0.12, 34.0), _noise(rng, 0.03, 90.0, 0.3)])
			return _mix([knock, _delay(knock, 0.2), _delay(knock, 0.4)])
		&"clang":  # lança acertando armadura: metal inarmônico curto
			return _mix([_bell([620.0, 1310.0, 2050.0], 0.45, 9.0), _noise(rng, 0.06, 60.0, 0.5)])
		&"crit":  # capacete: pancada grave + metal mais longo
			return _mix([_thump(70.0, 0.35, 9.0, 1.0), _bell([480.0, 990.0, 1720.0, 2600.0], 0.8, 5.0), _noise(rng, 0.1, 40.0, 0.7)])
		&"crack":  # lança partindo: estalos secos
			return _crackle(rng, 0.35)
		&"thud":  # corpo batendo no chão
			return _mix([_thump(55.0, 0.25, 14.0, 1.0), _lowpass(_noise(rng, 0.15, 25.0, 0.6), 0.15)])
		&"crash":  # moto caindo e arrastando: pancada e raspão de metal
			return _mix([_thump(48.0, 0.4, 7.0, 1.0), _scrape(rng, 1.3)])
		&"crunch":  # choque entre motos
			return _mix([_thump(90.0, 0.3, 10.0, 0.9), _lowpass(_noise(rng, 0.4, 9.0, 0.9), 0.35), _bell([340.0, 760.0], 0.3, 12.0)])
		&"zap":  # aura aparando: zumbido subindo, picotado
			return _crush(_sweep(380.0, 1700.0, 0.28, 10.0, true), 6)
		&"whoosh":  # estocada: sopro curto
			return _lowpass(_noise(rng, 0.16, 0.0, 0.8, true), 0.25)
		&"slow_in":  # câmera lenta liga: tudo desce
			return _mix([_sweep(700.0, 90.0, 0.7, 2.5, false), _lowpass(_noise(rng, 0.7, 3.0, 0.4, true), 0.08)])
		&"slow_out":  # desliga: sobe de volta
			return _mix([_sweep(110.0, 600.0, 0.45, 4.0, false), _lowpass(_noise(rng, 0.45, 5.0, 0.35, true), 0.12)])
		&"shot":  # pistola (ADR-46): estalo seco, rabo grave curto, picotado
			return _crush(_mix([_noise(rng, 0.18, 30.0, 1.0), _thump(110.0, 0.16, 18.0, 0.8)]), 4)
		&"mg":  # metralhadora (ADR-72): tiro curtíssimo e mais grave, feito para repetir rápido
			return _crush(_mix([_noise(rng, 0.07, 55.0, 1.0), _thump(85.0, 0.11, 30.0, 0.9)]), 3)
		&"ricochet":  # bala desviada pela aura: assobio metálico descendo
			return _mix([_sweep(2600.0, 900.0, 0.32, 9.0, false), _bell([1900.0, 3100.0], 0.25, 14.0), _noise(rng, 0.04, 80.0, 0.4)])
		&"mag_out":  # pente saindo (ADR-48): clique metálico curto e agudo
			return _mix([_bell([2300.0, 3400.0], 0.14, 40.0), _noise(rng, 0.04, 90.0, 0.4)])
		&"mag_in":  # pente entrando e ferrolho batendo: dois estalos
			return _mix([_thump(160.0, 0.08, 30.0, 0.7), _bell([1500.0, 2600.0], 0.12, 30.0), _noise(rng, 0.05, 70.0, 0.5)])
		&"pickup":  # esfera de boost pega: arpejo subindo
			return _mix([_sweep(300.0, 1400.0, 0.35, 5.0, true), _bell([880.0, 1320.0, 1760.0], 0.5, 6.0)])
		&"boost":  # boost ligando: rugido grave subindo
			return _mix([_crush(_sweep(70.0, 260.0, 1.2, 1.5, true), 5), _lowpass(_noise(rng, 1.0, 2.5, 0.5, true), 0.2)])
		&"wind":  # rajada chegando na Serra (ADR-50): sopro longo que cresce, com assobio
			return _mix([_lowpass(_noise(rng, 1.8, 0.8, 0.8, true), 0.06), _sweep(500.0, 900.0, 1.7, 1.6, false)])
		&"flame":  # rastro de fogo (ADR-51): rugido abafado com estalos
			return _mix([_lowpass(_noise(rng, 0.5, 3.0, 0.9, true), 0.12), _crush(_crackle(rng, 0.45), 5)])
		&"sizzle":  # pegou fogo / apagou: chiado agudo curto
			return _mix([_noise(rng, 0.35, 9.0, 0.7), _sweep(2400.0, 1600.0, 0.3, 8.0, false)])
		&"fall":  # caiu do mapa (ADR-62): assobio descendo para o abismo e o vento passando
			return _mix([_sweep(1400.0, 160.0, 1.1, 2.2, false), _lowpass(_noise(rng, 1.2, 1.8, 0.8, true), 0.1)])
		&"warp":  # volta à pista: brilho subindo, picotado, com um baque leve no fim
			return _mix([_crush(_sweep(220.0, 1900.0, 0.55, 4.0, true), 5), _bell([1320.0, 1980.0, 2640.0], 0.6, 6.0), _thump(90.0, 0.2, 14.0, 0.5)])
		&"lock":  # rival mirando em você (ADR-53): bipe curto de radar
			return _crush(_sweep(1250.0, 1250.0, 0.12, 22.0, true), 5)
		&"locked":  # mira travou: dois bipes agudos colados, sobe
			return _crush(_mix([_sweep(1700.0, 1700.0, 0.12, 6.0, true), _sweep(2300.0, 2500.0, 0.26, 9.0, true)]), 5)
		&"rocket":  # bazuca disparando (ADR-55): baque grave e o chiado do foguete saindo
			return _mix([_thump(70.0, 0.3, 9.0, 1.0), _lowpass(_noise(rng, 0.7, 3.5, 0.8, true), 0.3), _sweep(900.0, 500.0, 0.6, 4.0, false)])
		&"boom":  # explosão do foguete: estrondo grave, estalo e rabo de ruído longo
			return _crush(_mix([_thump(42.0, 1.2, 3.0, 1.0), _noise(rng, 0.12, 25.0, 1.0), _lowpass(_noise(rng, 1.4, 2.2, 0.9), 0.12)]), 5)
		&"crate":  # caixa de foguete pega: trava metálica e bipe
			return _mix([_bell([900.0, 1500.0], 0.2, 18.0), _thump(130.0, 0.12, 25.0, 0.6), _sweep(700.0, 1400.0, 0.2, 10.0, true)])
		&"slash":  # espada de neon (ADR-63): zumbido elétrico que sobe e corta o ar
			return _mix([_crush(_sweep(160.0, 900.0, 0.32, 6.0, true), 5), _lowpass(_noise(rng, 0.3, 0.0, 0.8, true), 0.35)])
		&"void_on":  # machado do vazio acendendo (ADR-89): sucção que sobe, baque oco e estalos de energia
			return _mix([_crush(_sweep(60.0, 420.0, 0.34, 4.0, true), 4), _delay(_mix([_thump(52.0, 0.35, 9.0, 0.9), _crackle(rng, 0.3)]), 0.2), _lowpass(_noise(rng, 0.35, 0.0, 0.5, true), 0.2)])
		&"hum":  # lâmina carregada raspando: zumbido grave com chiado de faísca
			return _mix([_crush(_sweep(95.0, 120.0, 0.6, 2.0, true), 4), _scrape(rng, 0.6)])
		&"shotgun":  # escopeta (ADR-91): estouro largo, soco grave e o rabo que rola
			return _crush(_mix([_noise(rng, 0.09, 30.0, 1.0), _thump(62.0, 0.45, 8.0, 1.0), _lowpass(_noise(rng, 0.7, 6.0, 0.9), 0.2)]), 5)
		&"siren":  # alguém apertou o botão (ADR-92): sirene de ataque aéreo subindo
			return _mix([_lowpass(_sweep(260.0, 620.0, 1.5, 0.5, true), 0.3), _lowpass(_sweep(268.0, 640.0, 1.5, 0.5, true), 0.3)])
		&"train_horn":  # buzina do trem (ADR-164): três cornetas em acorde fechado
			return _mix([_lowpass(_sweep(311.0, 308.0, 1.7, 0.7, true), 0.32), _lowpass(_sweep(370.0, 366.0, 1.7, 0.7, true), 0.32), _lowpass(_sweep(466.0, 462.0, 1.7, 0.7, true), 0.26)])
		&"train_run":  # passando: o vento, o trovão do túnel e as rodas nas emendas
			var parts := [_lowpass(_noise(rng, 1.95, 0.5, 1.3, false), 0.1), _thump(38.0, 1.95, 1.0, 0.7), _noise(rng, 1.0, 5.0, 0.35)]
			for k in 6:
				parts.append(_delay(_bell([410.0, 633.0], 0.12, 34.0), 0.15 + 0.29 * k))
				parts.append(_delay(_thump(62.0, 0.16, 20.0, 0.55), 0.17 + 0.29 * k))
			return _mix(parts)
		&"horn":  # buzina de palhaço (ADR-170): fom, fom
			var honk := _lowpass(_mix([_sweep(196.0, 176.0, 0.19, 1.2, true), _sweep(247.0, 222.0, 0.19, 1.2, true), _sweep(588.0, 530.0, 0.17, 5.0, true)]), 0.45)
			return _mix([honk, _delay(honk, 0.24)])
		&"rail":  # o trilho canta antes de ele chegar
			return _mix([_lowpass(_noise(rng, 1.95, 0.0, 0.7, true), 0.05), _bell([1310.0, 1975.0], 1.95, 1.4), _thump(33.0, 1.9, 0.9, 0.35)])
		&"bomb_fall":  # assobio da bomba: o tom despenca
			return _mix([_sweep(1900.0, 420.0, 1.6, 0.25, false), _lowpass(_noise(rng, 1.6, 0.0, 0.35, true), 0.15)])
		&"nuke":  # o clarão, o soco e o trovão que não acaba
			return _crush(_mix([_noise(rng, 0.2, 14.0, 1.0), _thump(30.0, 1.9, 1.8, 1.0), _thump(47.0, 1.2, 3.5, 0.7), _lowpass(_noise(rng, 1.95, 1.5, 1.0), 0.09)]), 6)
		&"button":  # um cliquinho de plástico, inocente
			return _mix([_bell([1200.0, 1900.0], 0.08, 45.0), _noise(rng, 0.02, 120.0, 0.5), _delay(_bell([900.0], 0.06, 60.0), 0.07)])
		&"flash":  # granada de luz (ADR-142): estalo seco e o apito que fica no ouvido
			return _mix([_noise(rng, 0.12, 26.0, 1.0), _thump(95.0, 0.3, 10.0, 0.9), _bell([3150.0, 3172.0], 1.5, 2.2)])
		&"hole":  # o buraco negro abre (ADR-152): sucção de 1,3 s que sobe e um ronco grave
			return _mix([_lowpass(_noise(rng, 1.3, 0.2, 1.0, true), 0.16), _crush(_sweep(60.0, 420.0, 1.3, 0.4, true), 5), _delay(_mix([_thump(38.0, 0.65, 1.9, 1.0), _thump(57.0, 0.65, 2.2, 0.5), _lowpass(_noise(rng, 0.65, 1.2, 0.7), 0.06)]), 1.3)])
		&"hole_shut":  # fecha para dentro: tudo desce e um estalo
			return _mix([_sweep(900.0, 45.0, 0.35, 3.0, false), _delay(_mix([_thump(60.0, 0.4, 9.0, 1.0), _noise(rng, 0.05, 60.0, 0.7)]), 0.3)])
		&"flash_grip":  # a mão aperta a granada (ADR-151): três dentes de catraca, cada um mais fechado
			return _mix([_bell([780.0, 2140.0], 0.05, 60.0), _delay(_bell([900.0, 2460.0], 0.05, 60.0), 0.045), _delay(_bell([1040.0, 2850.0], 0.06, 55.0), 0.085), _lowpass(_noise(rng, 0.13, 12.0, 0.5, true), 0.2)])
		&"flash_on":  # as metades travam: baque de metal, a energia sobe com estalos e fica um zumbido
			return _mix([_thump(150.0, 0.12, 26.0, 0.9), _bell([620.0, 1730.0, 2960.0], 0.3, 14.0), _delay(_mix([_crush(_sweep(180.0, 1560.0, 0.3, 5.0, true), 5), _crackle(rng, 0.22), _bell([1560.0, 2340.0], 0.55, 6.0)]), 0.02)])
		&"xb_charge":  # besta carregando: capacitor que sobe
			return _mix([_crush(_sweep(120.0, 980.0, 0.85, 1.2, true), 5), _lowpass(_noise(rng, 0.8, 0.5, 0.25, true), 0.2)])
		&"xb_shot":  # solta: a corda estala e o trilho canta
			return _mix([_thump(120.0, 0.14, 20.0, 0.9), _crush(_sweep(1500.0, 260.0, 0.3, 9.0, true), 4), _bell([1180.0, 1770.0], 0.35, 13.0), _noise(rng, 0.04, 70.0, 0.7)])
		&"drone_up":  # rotores pegando giro
			return _mix([_crush(_sweep(110.0, 460.0, 0.9, 1.6, true), 4), _lowpass(_noise(rng, 0.9, 1.6, 0.5, true), 0.3), _bell([1760.0, 2640.0], 0.2, 20.0)])
		&"drone_shot":  # pulso curto e agudo
			return _crush(_mix([_sweep(2100.0, 700.0, 0.13, 24.0, true), _noise(rng, 0.04, 80.0, 0.6)]), 4)
		&"drone_down":  # perde o giro e quebra
			return _mix([_crush(_sweep(520.0, 90.0, 0.7, 2.6, true), 4), _delay(_mix([_crackle(rng, 0.35), _bell([540.0, 1130.0], 0.3, 14.0)]), 0.25)])
		&"skid":  # pneu cantando na derrapada (ADR-74): guincho trêmulo com chiado
			return _mix([_crush(_sweep(980.0, 840.0, 0.4, 3.0, false), 4), _scrape(rng, 0.4)])
		&"sever":  # a espada acertou: chiado de plasma, metal e baque
			return _mix([_thump(80.0, 0.3, 10.0, 0.9), _bell([740.0, 1480.0, 2210.0], 0.5, 8.0), _crush(_noise(rng, 0.25, 12.0, 0.8), 4)])
	return PackedFloat32Array()


## Toca um som 3D no mundo e se descarta ao fim. `pitch` < 1 deixa mais grave.
static func play_at(parent: Node, sound: StringName, where: Vector3, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	if muted or parent == null or not parent.is_inside_tree():
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = stream(sound)
	p.bus = _bus()
	p.volume_db = volume_db
	p.pitch_scale = pitch * _slow_pitch()
	p.unit_size = 8.0
	p.max_distance = 140.0
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	p.max_db = MAX_DB
	parent.add_child(p)
	p.global_position = where
	p.finished.connect(p.queue_free)
	p.play()


## Toca um som sem posição (interface, câmera lenta).
static func play(parent: Node, sound: StringName, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	if muted or parent == null or not parent.is_inside_tree():
		return
	var p := AudioStreamPlayer.new()
	p.stream = stream(sound)
	p.bus = _bus()
	p.volume_db = volume_db
	p.pitch_scale = pitch
	parent.add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


## Na câmera lenta os golpes soam mais graves.
static func _slow_pitch() -> float:
	return lerpf(1.0, 0.7, clampf((1.0 - Engine.time_scale) / 0.85, 0.0, 1.0))


static func _bus() -> StringName:
	if AudioServer.get_bus_index(BUS) == -1:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, BUS)
		AudioServer.set_bus_send(AudioServer.bus_count - 1, &"Master")
		AudioServer.set_bus_volume_db(AudioServer.bus_count - 1, BUS_DB)
	return BUS


# --- Síntese -------------------------------------------------------------------------------------

static func _len(seconds: float) -> int:
	return int(seconds * RATE)


## Ruído branco com envelope exponencial (`decay` 1/s; 0 = envelope em sino se `swell`).
static func _noise(rng: RandomNumberGenerator, seconds: float, decay: float, amp: float, swell: bool = false) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(_len(seconds))
	for i in out.size():
		var t := float(i) / RATE
		var env := sin(PI * t / seconds) if swell else exp(-decay * t)
		out[i] = rng.randf_range(-1.0, 1.0) * env * amp
	return out


## Pancada grave: seno que cai de frequência.
static func _thump(freq: float, seconds: float, decay: float, amp: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(_len(seconds))
	var phase := 0.0
	for i in out.size():
		var t := float(i) / RATE
		phase += TAU * freq * (1.0 + 1.5 * exp(-30.0 * t)) / RATE
		out[i] = sin(phase) * exp(-decay * t) * amp
	return out


## Metal: senos inarmônicos que somem em tempos diferentes.
static func _bell(freqs: Array, seconds: float, decay: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(_len(seconds))
	for i in out.size():
		var t := float(i) / RATE
		var v := 0.0
		for k in freqs.size():
			v += sin(TAU * float(freqs[k]) * t) * exp(-decay * (1.0 + k * 0.6) * t) / (1.0 + k * 0.5)
		out[i] = v * 0.5
	return out


## Varredura de frequência (zumbido ou queda de tom).
static func _sweep(from_hz: float, to_hz: float, seconds: float, decay: float, square: bool) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(_len(seconds))
	var phase := 0.0
	for i in out.size():
		var t := float(i) / RATE
		var f := lerpf(from_hz, to_hz, t / seconds)
		phase += TAU * f / RATE
		var v := sin(phase)
		if square:
			v = signf(v) * 0.6
		out[i] = v * exp(-decay * t) * minf(1.0, t * 60.0) * 0.6
	return out


## Estalos de madeira partindo: rajadas curtas de ruído.
static func _crackle(rng: RandomNumberGenerator, seconds: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(_len(seconds))
	var burst := 0.0
	for i in out.size():
		var t := float(i) / RATE
		if rng.randf() < 0.004 * exp(-6.0 * t) + (0.08 if i < 200 else 0.0):
			burst = 1.0
		burst *= 0.993
		out[i] = rng.randf_range(-1.0, 1.0) * burst * 0.9
	return out


## Raspão de metal no asfalto: ruído com tremido irregular que vai sumindo.
static func _scrape(rng: RandomNumberGenerator, seconds: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(_len(seconds))
	var grit := 0.0
	var lp := 0.0
	for i in out.size():
		var t := float(i) / RATE
		if i % 220 == 0:
			grit = rng.randf_range(0.3, 1.0)
		var n := rng.randf_range(-1.0, 1.0) * grit
		lp += (n - lp) * 0.35
		out[i] = (lp + sin(TAU * 1900.0 * t) * 0.08 * grit) * exp(-2.2 * t) * 0.8
	return out


## Passa-baixa de um polo (`k` 0 a 1: menor = mais abafado).
static func _lowpass(src: PackedFloat32Array, k: float) -> PackedFloat32Array:
	var out := src.duplicate()
	var y := 0.0
	for i in out.size():
		y += (out[i] - y) * k
		out[i] = y * (1.0 + (1.0 - k) * 2.0)
	return out


## Bitcrush: menos bits, mais lo-fi.
static func _crush(src: PackedFloat32Array, bits: int) -> PackedFloat32Array:
	var steps := float(1 << bits)
	var out := src.duplicate()
	for i in out.size():
		out[i] = round(out[i] * steps) / steps
	return out


static func _delay(src: PackedFloat32Array, seconds: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(seconds * RATE))
	out.append_array(src)
	return out


static func _mix(parts: Array) -> PackedFloat32Array:
	var size := 0
	for p: PackedFloat32Array in parts:
		size = maxi(size, p.size())
	var out := PackedFloat32Array()
	out.resize(size)
	for p: PackedFloat32Array in parts:
		for i in p.size():
			out[i] += p[i]
	return out


static func _to_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	return wav
