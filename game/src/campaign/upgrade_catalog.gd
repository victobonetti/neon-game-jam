class_name UpgradeCatalog
extends RefCounted
## Todas as melhorias do roguelike (ADR-73), no estilo dos aprimoramentos do TFT: PRATA, OURO e
## PRISMÁTICA. Cada uma sai no máximo uma vez por corrida.
##
## Campos: id, name, desc, tier e, quando for de uma arma, `weapon` (só aparece com ela no
## coldre e só vale enquanto ela estiver lá). O efeito é um ou mais de:
## `skill`: só para quem escolheu aquela skill (vazio = qualquer uma, ADR-97).
## - `mods`: números daquela arma, [[campo de WeaponStats.TABLE, op, valor], …] (ver rules_for);
## - `stats`: números do piloto em CampaignRun.stats, mesma forma;
## - `bike`: números da moto (BikeStats), mesma forma;
## - `perk`: comportamento novo; o código dele procura pelo id (Fighter.has_perk);
## - `instant`: acontece na hora da escolha (CampaignRun._instant).
## `alter`: ALTERAÇÃO (ADR-141), muda o jeito da arma, da skill ou da moto e sempre cobra um preço. Só cabe uma
## em cada. `needs`: só entra no sorteio depois de tantas cartas da mesma arma. `not_with`: melhorias que não saem junto com esta.
## Melhoria nova = uma linha aqui; só `perk` e `instant` pedem código.

const SILVER := 0
const GOLD := 1
const PRISMATIC := 2
const TIER_NAMES := ["PRATA", "OURO", "PRISMÁTICA"]
const TIER_COLORS := [Color(0.78, 0.84, 0.92), Color(1.0, 0.8, 0.3), Color(0.95, 0.55, 1.0)]

## Melhoram só a aura de aparar: quem está de escudo não tem aura (ADR-136).
const AURA_ONLY: Array[StringName] = [&"recarga", &"aura_longa", &"reflexo_total"]

const ALL: Array[Dictionary] = [
	# --- Piloto e moto: PRATA ---
	{"id": &"couraca", "tier": 0, "name": "COURAÇA", "desc": "+25 de vida máxima do piloto", "stats": [["max_rider", "+", 25.0]]},
	{"id": &"chassi", "tier": 0, "name": "CHASSI BLINDADO", "desc": "+25 de vida máxima da moto", "stats": [["max_machine", "+", 25.0]]},
	{"id": &"remendo", "tier": 0, "name": "REMENDO", "desc": "Recupera 60 de piloto e de moto agora", "instant": true},
	{"id": &"kit", "tier": 0, "name": "KIT DE CAMPANHA", "desc": "+20 de cura (piloto e moto) depois de cada luta", "stats": [["heal_bonus", "+", 20.0]]},
	{"id": &"recarga", "tier": 0, "name": "AURA LIGEIRA", "desc": "A aura de aparar recarrega 40% mais rápido", "stats": [["cooldown_scale", "*", 0.6]]},
	{"id": &"reflexo", "tier": 0, "name": "REFLEXO", "desc": "Aparada perfeita: janela +0,05 s", "stats": [["parry_bonus", "+", 0.05]]},
	{"id": &"aura_longa", "tier": 0, "name": "AURA LONGA", "desc": "A aura fica acesa 0,25 s a mais", "stats": [["shield_bonus", "+", 0.25]]},
	{"id": &"celula", "tier": 0, "skill": &"", "name": "CÉLULA EXTRA", "desc": "Sua skill custa 25% menos carga", "stats": [["skill_cost", "*", 0.75]]},
	{"id": &"motor", "tier": 0, "name": "MOTOR ENVENENADO", "desc": "+8% de velocidade máxima, +20% de aceleração", "bike": [["max_speed", "*", 1.08], ["acceleration", "*", 1.2]]},
	{"id": &"pneus", "tier": 0, "name": "PNEUS DE PISTA", "desc": "Perde menos velocidade no cavalo de pau e sai dele com o dobro de tração", "bike": [["slide_speed", "*", 1.5], ["regrip_accel", "*", 2.0], ["regrip_time", "*", 0.5]]},
	{"id": &"parachoque", "tier": 0, "name": "PARA-CHOQUE", "desc": "Choques entre motos doem metade", "stats": [["in_collision", "*", 0.5]]},
	{"id": &"ferro_velho", "tier": 0, "name": "FERRO-VELHO", "desc": "Cada rival que você derruba conserta 25 da moto", "perk": true},
	{"id": &"folego", "tier": 0, "name": "SEGUNDO FÔLEGO", "desc": "Cada rival que você derruba cura 15 do piloto", "perk": true},
	{"id": &"colete", "tier": 0, "name": "COLETE À PROVA", "desc": "Balas causam 40% menos dano em você", "stats": [["in_bullet", "*", 0.6]]},
	{"id": &"amianto", "tier": 0, "name": "JAQUETA DE AMIANTO", "desc": "Fogo e explosões causam 60% menos dano em você", "stats": [["in_fire", "*", 0.4], ["in_blast", "*", 0.4]]},
	{"id": &"botas", "tier": 0, "name": "BOTAS DE ÍMÃ", "desc": "40% mais difícil ser arrancado da moto", "stats": [["unseat", "*", 0.6]]},
	{"id": &"reforco", "tier": 0, "name": "REFORÇO", "desc": "+15 de vida máxima do piloto e da moto", "stats": [["max_rider", "+", 15.0], ["max_machine", "+", 15.0]]},
	{"id": &"mao_pesada", "tier": 0, "name": "MÃO PESADA", "desc": "+10% de dano com qualquer arma", "stats": [["dmg_bonus", "+", 0.1]]},
	# --- Piloto e moto: OURO ---
	{"id": &"placas", "tier": 1, "name": "PLACAS REATIVAS", "desc": "-20% de dano recebido", "stats": [["dmg_in", "*", 0.8]]},
	{"id": &"espinhos", "tier": 1, "name": "AURA ESPINHOSA", "desc": "Aparar causa 20 de dano em quem bateu", "stats": [["thorns", "+", 20.0]]},
	{"id": &"contragolpe", "tier": 1, "name": "CONTRAGOLPE", "desc": "Após aparada perfeita: dano dobrado por 3 s", "stats": [["counter_time", "=", 3.0]]},
	{"id": &"faminto", "tier": 1, "skill": &"", "name": "REFLUXO", "desc": "Cada golpe certeiro com a skill valendo devolve 15% da carga", "stats": [["skill_refill", "+", 0.15]]},
	{"id": &"bateria", "tier": 1, "skill": &"", "name": "BATERIA CHEIA", "desc": "Começa cada luta com a skill carregada e recarrega 20% mais rápido", "stats": [["skill_recharge", "*", 0.8]], "perk": true},
	{"id": &"adrenalina", "tier": 1, "name": "ADRENALINA", "desc": "+30% de dano com menos de 30% de vida", "stats": [["adrenaline", "=", true]]},
	{"id": &"vampiro", "tier": 1, "name": "VAMPIRO DE NEON", "desc": "Cura 10% de todo o dano que você causa", "perk": true},
	{"id": &"gelo", "tier": 1, "name": "GELO NAS VEIAS", "desc": "Aparada perfeita enche metade da skill e cura 8 do piloto", "perk": true},
	{"id": &"largada", "tier": 1, "name": "LARGADA QUEIMADA", "desc": "Começa toda luta com boost: imortal e atropelando", "perk": true},
	{"id": &"ima", "tier": 1, "name": "ÍMÃ DE ESFERAS", "desc": "Esferas de boost em dobro, alcance maior e +2 s de boost", "perk": true},
	{"id": &"chifres", "tier": 1, "name": "CHIFRES DE NEON", "desc": "Atropelar no boost causa 80% mais dano", "perk": true},
	{"id": &"executor", "tier": 1, "name": "EXECUTOR", "desc": "+40% de dano em rival com menos de 35% de vida", "perk": true},
	{"id": &"primeiro_sangue", "tier": 1, "name": "PRIMEIRO SANGUE", "desc": "O primeiro golpe em cada rival causa +40%", "perk": true},
	{"id": &"cercado", "tier": 1, "name": "CERCADO", "desc": "+15% de dano por rival de pé além do primeiro", "perk": true},
	{"id": &"caca_chefes", "tier": 1, "name": "CAÇA-CHEFES", "desc": "+25% de dano contra chefes", "perk": true},
	{"id": &"frenesi", "tier": 1, "name": "FRENESI", "desc": "Derrubou um rival: +40% de dano por 6 s", "perk": true},
	{"id": &"troca_rapida", "tier": 1, "name": "TROCA RÁPIDA", "desc": "Trocar de arma: +35% de dano por 3 s", "perk": true},
	{"id": &"sobrevivente", "tier": 1, "name": "SOBREVIVENTE", "desc": "Nunca começa uma luta com menos de 70% de vida", "perk": true},
	{"id": &"pacto", "tier": 1, "name": "PACTO DE NEON", "desc": "-20 de vida máxima. Ganha uma PRISMÁTICA geral sorteada", "stats": [["max_rider", "+", -20.0]], "instant": true},
	{"id": &"intendente", "tier": 1, "name": "INTENDENTE", "desc": "Caixas de munição em dobro; cada uma conserta 10 da moto", "slot": &"pesada", "mods": [["crate_every", "*", 0.5], ["crate_max", "+", 1]], "perk": true},
	{"id": &"coracao_aco", "tier": 1, "name": "CORAÇÃO DE AÇO", "desc": "+45 de vida máxima do piloto", "stats": [["max_rider", "+", 45.0]]},
	{"id": &"tanque_guerra", "tier": 1, "name": "CASCO DE GUERRA", "desc": "+45 de vida máxima da moto", "stats": [["max_machine", "+", 45.0]]},
	{"id": &"peso_pena", "tier": 1, "alter": true, "name": "PESO PENA", "desc": "+14% de velocidade e +30% de aceleração, mas -30 de vida máxima da moto", "stats": [["max_machine", "+", -30.0]], "bike": [["max_speed", "*", 1.14], ["acceleration", "*", 1.3]]},
	{"id": &"lastro", "tier": 1, "alter": true, "name": "LASTRO", "desc": "-25% de dano recebido e difícil de arrancar da moto, mas -8% de velocidade", "stats": [["dmg_in", "*", 0.75], ["unseat", "*", 0.7]], "bike": [["max_speed", "*", 0.92]]},
	# --- Piloto e moto: PRISMÁTICA ---
	{"id": &"fenix", "tier": 2, "name": "FÊNIX", "desc": "Uma vez por luta: cair de vez vira levantar com 40% de vida, explodindo", "perk": true},
	{"id": &"canhao", "tier": 2, "name": "CANHÃO DE VIDRO", "desc": "+50% de dano, -30 de vida máxima (piloto e moto)", "stats": [["dmg_bonus", "+", 0.5], ["max_rider", "+", -30.0], ["max_machine", "+", -30.0]]},
	{"id": &"fortaleza", "tier": 2, "name": "FORTALEZA", "desc": "+70 de vida máxima (piloto e moto), -6% de velocidade", "stats": [["max_rider", "+", 70.0], ["max_machine", "+", 70.0]], "bike": [["max_speed", "*", 0.94]]},
	{"id": &"reflexo_total", "tier": 2, "name": "REFLEXO TOTAL", "desc": "Toda aparada é perfeita", "perk": true},
	{"id": &"reacao", "tier": 2, "name": "REAÇÃO EM CADEIA", "desc": "Rival derrubado por você explode e leva os vizinhos", "perk": true},
	{"id": &"pilhagem", "tier": 2, "name": "PILHAGEM", "desc": "Ganha agora duas melhorias gerais de OURO sorteadas", "instant": true},
	# --- Bastonete medieval ---
	{"id": &"serrilhada", "tier": 0, "weapon": &"lanca", "name": "PONTA SERRILHADA", "desc": "+25% de dano do bastonete", "mods": [["hit_base", "*", 1.25], ["hit_speed_bonus", "*", 1.25]]},
	{"id": &"braco", "tier": 0, "weapon": &"lanca", "name": "BRAÇO DE FERRO", "desc": "Aguenta o dobro do tempo nivelado e treme metade", "mods": [["lance_fatigue_start", "*", 2.0], ["lance_wobble", "*", 0.5]]},
	{"id": &"ponta_ima", "tier": 0, "weapon": &"lanca", "name": "PONTA MAGNÉTICA", "desc": "A ponta acerta 20 cm mais longe do alvo; estocada +60 cm", "mods": [["thrust_reach", "+", 0.6]], "perk": true},
	{"id": &"titanio", "tier": 1, "weapon": &"lanca", "name": "HASTE DE TITÂNIO", "desc": "O bastonete quebra metade das vezes", "stats": [["titanium", "=", true]]},
	{"id": &"descartavel", "tier": 1, "weapon": &"lanca", "name": "HASTE RESERVA", "desc": "Quebrou? Outro bastonete na mão em 1,5 s, em vez de 4", "perk": true},
	{"id": &"cavalaria", "tier": 1, "weapon": &"lanca", "name": "CARGA DE CAVALARIA", "desc": "O bônus de velocidade do golpe quase dobra", "mods": [["hit_speed_bonus", "*", 1.9]]},
	{"id": &"quebra_elmo", "tier": 1, "weapon": &"lanca", "name": "QUEBRA-ELMO", "desc": "Capacete: dano ×2,5 em vez de ×1,8", "mods": [["crit_multiplier", "+", 0.7]]},
	{"id": &"perfurante", "tier": 1, "weapon": &"lanca", "name": "PERFURA-AURA", "desc": "Aparado, o golpe ainda passa com 50% do dano", "perk": true},
	{"id": &"explosiva", "tier": 2, "weapon": &"lanca", "name": "PONTA EXPLOSIVA", "desc": "Cada acerto do bastonete explode: 25 em área e todo mundo voa", "perk": true},
	{"id": &"haste_longa", "tier": 0, "weapon": &"lanca", "alter": true, "name": "VARA DE JUSTA", "desc": "Estocada 1,6 m mais longa, mas -15% de dano", "mods": [["thrust_reach", "+", 1.6], ["hit_base", "*", 0.85], ["hit_speed_bonus", "*", 0.85]]},
	# --- Bastão tung tung ---
	{"id": &"pregos", "tier": 0, "weapon": &"bastao", "name": "PREGOS ENFERRUJADOS", "desc": "+25% de dano do bastão", "mods": [["sword_helmet_rider", "*", 1.25], ["sword_chest_rider", "*", 1.25], ["sword_chest_machine", "*", 1.25], ["sword_bike_machine", "*", 1.25]]},
	{"id": &"madeira", "tier": 0, "weapon": &"bastao", "name": "MADEIRA DE LEI", "desc": "Carrega em metade do tempo", "mods": [["sword_charge_time", "*", 0.5]]},
	{"id": &"nocaute", "tier": 1, "weapon": &"bastao", "name": "NOCAUTE", "desc": "Com carga cheia, derruba na hora rival com menos de 30% de vida", "perk": true},
	{"id": &"homerun", "tier": 1, "weapon": &"bastao", "name": "HOME RUN", "desc": "Bastonada no ar rebate balas de volta em quem atirou", "perk": true},
	{"id": &"tungtung", "tier": 2, "weapon": &"bastao", "name": "TUNG TUNG TUNG", "desc": "A cada 3 acertos, o terceiro causa ×2,5 e atordoa", "perk": true},
	{"id": &"cabo_longo", "tier": 0, "weapon": &"bastao", "name": "CABO LONGO", "desc": "+80 cm de alcance", "mods": [["sword_reach_out", "+", 0.8], ["sword_reach_front", "+", 0.8]]},
	{"id": &"braco_arena", "tier": 0, "weapon": &"bastao", "name": "BRAÇO DE ARENA", "desc": "O giro aguenta 3 voltas a mais", "mods": [["sword_spin_turns", "+", 3]]},
	{"id": &"tacada", "tier": 0, "weapon": &"bastao", "name": "TACADA", "desc": "+80% de empurrão e +15% de dano", "mods": [["sword_push", "*", 1.8], ["sword_helmet_rider", "*", 1.15], ["sword_chest_rider", "*", 1.15], ["sword_chest_machine", "*", 1.15], ["sword_bike_machine", "*", 1.15]]},
	{"id": &"taco_oco", "tier": 1, "weapon": &"bastao", "alter": true, "name": "TACO OCO", "desc": "Golpes bem mais rápidos, mas -25% de dano e metade do empurrão", "mods": [["sword_windup", "*", 0.6], ["sword_recover", "*", 0.6], ["sword_cooldown", "*", 0.6], ["sword_push", "*", 0.5], ["sword_helmet_rider", "*", 0.75], ["sword_chest_rider", "*", 0.75], ["sword_chest_machine", "*", 0.75], ["sword_bike_machine", "*", 0.75]]},
	{"id": &"demolidor", "tier": 1, "weapon": &"bastao", "alter": true, "name": "DEMOLIDOR", "desc": "+60% de dano na moto, mas -25% no piloto", "mods": [["sword_helmet_rider", "*", 0.75], ["sword_chest_rider", "*", 0.75], ["sword_chest_machine", "*", 1.6], ["sword_bike_machine", "*", 1.6]]},
	# --- Espada de luz ---
	{"id": &"plasma", "tier": 0, "weapon": &"espada", "name": "FIO DE PLASMA", "desc": "+25% de dano da espada", "mods": [["sword_helmet_rider", "*", 1.25], ["sword_chest_rider", "*", 1.25], ["sword_chest_machine", "*", 1.25], ["sword_bike_machine", "*", 1.25]]},
	{"id": &"lamina", "tier": 0, "weapon": &"espada", "name": "LÂMINA FAMINTA", "desc": "Carrega 2x mais rápido raspando", "mods": [["sword_charge_time", "*", 0.5]]},
	{"id": &"lamina_longa", "tier": 0, "weapon": &"espada", "name": "LÂMINA LONGA", "desc": "+80 cm de alcance", "mods": [["sword_length", "+", 0.5], ["sword_reach_out", "+", 0.8], ["sword_reach_front", "+", 0.8]]},
	{"id": &"corte_duplo", "tier": 1, "weapon": &"espada", "name": "PUNHO SOLTO", "desc": "Volta do golpe em metade do tempo; giro 25% mais rápido", "mods": [["sword_spin_time", "*", 0.8], ["sword_recover", "*", 0.5], ["sword_cooldown", "*", 0.3]]},
	{"id": &"ladrao_luz", "tier": 1, "weapon": &"espada", "name": "LADRÃO DE LUZ", "desc": "Cada corte cura 7 do piloto", "perk": true},
	{"id": &"eletrica", "tier": 1, "weapon": &"espada", "name": "LÂMINA ELÉTRICA", "desc": "O corte atordoa por 1 s e freia o rival", "perk": true},
	{"id": &"onda", "tier": 2, "weapon": &"espada", "name": "ONDA CORTANTE", "desc": "Golpe com carga cheia lança um leque de luz à frente", "perk": true},
	{"id": &"montante", "tier": 1, "weapon": &"espada", "alter": true, "name": "MONTANTE", "desc": "+40% de dano e +40 cm, mas o golpe fica bem mais lento", "mods": [["sword_windup", "*", 1.6], ["sword_recover", "*", 1.6], ["sword_cooldown", "*", 2.0], ["sword_length", "+", 0.3], ["sword_reach_out", "+", 0.4], ["sword_helmet_rider", "*", 1.4], ["sword_chest_rider", "*", 1.4], ["sword_chest_machine", "*", 1.4], ["sword_bike_machine", "*", 1.4]]},
	{"id": &"bailarina", "tier": 1, "weapon": &"espada", "alter": true, "name": "BAILARINA", "desc": "O giro dá 5 voltas a mais e roda mais rápido, mas o golpe carregado perde 25%", "mods": [["sword_spin_turns", "+", 5], ["sword_spin_time", "*", 0.85], ["sword_charge_max_mult", "*", 0.75]]},
	# --- Machado do vazio (ADR-89) ---
	{"id": &"fio_nada", "tier": 0, "weapon": &"machado", "name": "FIO DO NADA", "desc": "+25% de dano do machado", "mods": [["sword_helmet_rider", "*", 1.25], ["sword_chest_rider", "*", 1.25], ["sword_chest_machine", "*", 1.25], ["sword_bike_machine", "*", 1.25]]},
	{"id": &"nucleo", "tier": 0, "weapon": &"machado", "name": "NÚCLEO INSTÁVEL", "desc": "Carrega em metade do tempo", "mods": [["sword_charge_time", "*", 0.5]]},
	{"id": &"abismo", "tier": 0, "weapon": &"machado", "name": "ABISMO FUNDO", "desc": "A energia cresce: +90 cm de alcance", "mods": [["sword_reach_out", "+", 0.9]]},
	{"id": &"fenda", "tier": 1, "weapon": &"machado", "name": "FENDA", "desc": "Aparado, 75% do dano atravessa a aura", "mods": [["sword_pierce", "=", 0.75]]},
	{"id": &"fome", "tier": 1, "weapon": &"machado", "name": "FOME DO VAZIO", "desc": "Cada golpe arranca mais 12% da vida atual do rival (6% girando)", "perk": true},
	{"id": &"horizonte", "tier": 1, "weapon": &"machado", "name": "HORIZONTE DE EVENTOS", "desc": "Com o machado na mão, ele engole balas: 20% da carga cada", "perk": true},
	{"id": &"eco", "tier": 2, "weapon": &"machado", "name": "ECO DO VAZIO", "desc": "Todo golpe se repete sozinho 0,6 s depois, com 60% do dano (30% girando)", "perk": true},
	{"id": &"colapso", "tier": 2, "weapon": &"machado", "name": "COLAPSO", "desc": "Golpe com carga cheia implode: fere 18 e puxa todos a 9 m", "perk": true},
	{"id": &"machadinha", "tier": 1, "weapon": &"machado", "alter": true, "name": "LUA MINGUANTE", "desc": "Golpes bem mais rápidos, mas -25% de dano", "mods": [["sword_windup", "*", 0.6], ["sword_recover", "*", 0.6], ["sword_cooldown", "*", 0.6], ["sword_helmet_rider", "*", 0.75], ["sword_chest_rider", "*", 0.75], ["sword_chest_machine", "*", 0.75], ["sword_bike_machine", "*", 0.75]]},
	# --- Escudo de choque (ADR-136) ---
	{"id": &"luz_densa", "tier": 0, "weapon": &"escudo", "name": "LUZ DENSA", "desc": "O escudo dura 1 s a mais aberto", "mods": [["holo_time", "+", 1.0]]},
	{"id": &"celula_fria", "tier": 0, "weapon": &"escudo", "name": "CÉLULA FRIA", "desc": "A força volta em metade do tempo", "mods": [["holo_regen", "*", 0.5]]},
	{"id": &"ariete", "tier": 0, "weapon": &"escudo", "name": "ARÍETE", "desc": "+25% de dano da batida", "mods": [["bash_rider", "*", 1.25], ["bash_bike", "*", 1.25]]},
	{"id": &"temperado", "tier": 1, "weapon": &"escudo", "name": "VIDRO TEMPERADO", "desc": "Segurar dano gasta metade da força. Um foguete já não zera", "mods": [["holo_soak", "*", 2.0]]},
	{"id": &"muralha", "tier": 1, "weapon": &"escudo", "name": "MURALHA", "desc": "Protege também os lados (200°) e a batida pega 60 cm mais longe", "mods": [["holo_arc", "=", 200.0], ["bash_reach", "+", 0.6]]},
	{"id": &"embalo", "tier": 1, "weapon": &"escudo", "name": "EMBALO", "desc": "Bater devolve metade da força e quase não freia", "mods": [["holo_refund", "+", 0.5], ["bash_keep", "=", 0.92]]},
	{"id": &"disco_leve", "tier": 0, "weapon": &"escudo", "name": "DISCO AFIADO", "desc": "+30% de dano do arremesso", "mods": [["disc_rider", "*", 1.3], ["disc_bike", "*", 1.3]]},
	{"id": &"tabela", "tier": 1, "weapon": &"escudo", "name": "TABELA", "desc": "O disco ricocheteia 3 vezes a mais e ganha 25% de dano a cada uma", "mods": [["disc_bounces", "+", 3], ["disc_gain", "+", 0.25], ["disc_range", "+", 90.0]]},
	{"id": &"espelho", "tier": 2, "weapon": &"escudo", "name": "ESPELHO", "desc": "Com a força cheia, as balas voltam para quem atirou, sem gastar nada", "perk": true},
	{"id": &"estilhaco", "tier": 2, "weapon": &"escudo", "name": "ESTILHAÇO", "desc": "Quando um golpe zera o escudo, ele estoura e fere todos a 10 m", "perk": true},
	{"id": &"lancador", "tier": 1, "weapon": &"escudo", "alter": true, "name": "LANÇADOR", "desc": "Arremesso 60% mais forte e mais rápido, mas a batida perde 40%", "mods": [["disc_rider", "*", 1.6], ["disc_bike", "*", 1.6], ["disc_speed", "*", 1.2], ["bash_rider", "*", 0.6], ["bash_bike", "*", 0.6]]},
	{"id": &"broquel", "tier": 1, "weapon": &"escudo", "alter": true, "name": "BROQUEL", "desc": "+35% na batida e força de volta mais rápido, mas o escudo cobre só 72°", "mods": [["holo_arc", "*", 0.6], ["holo_regen", "*", 0.7], ["bash_rider", "*", 1.35], ["bash_bike", "*", 1.35]], "not_with": [&"muralha"]},
	# --- Pistola ---
	{"id": &"pente", "tier": 0, "weapon": &"pistola", "name": "PENTE ESTENDIDO", "desc": "+4 balas no pente", "mods": [["gun_ammo", "+", 4]]},
	{"id": &"saque", "tier": 0, "weapon": &"pistola", "name": "MÃO LEVE", "desc": "Recarrega 45% mais rápido", "mods": [["gun_reload", "*", 0.55]]},
	{"id": &"calibre", "tier": 0, "weapon": &"pistola", "name": "CALIBRE .50", "desc": "+45% de dano, cadência 15% menor", "mods": [["gun_damage_rider", "*", 1.45], ["gun_damage_bike", "*", 1.45], ["gun_cooldown", "*", 1.18]]},
	{"id": &"gatilho_leve", "tier": 1, "weapon": &"pistola", "name": "GATILHO LEVE", "desc": "+60% de cadência", "mods": [["gun_cooldown", "*", 0.625]]},
	{"id": &"tiro_testa", "tier": 1, "weapon": &"pistola", "name": "TIRO NA TESTA", "desc": "Capacete: dano ×3,2 em vez de ×1,8", "mods": [["gun_helmet_multiplier", "=", 3.2]]},
	{"id": &"ultima_bala", "tier": 1, "weapon": &"pistola", "name": "ÚLTIMA BALA", "desc": "A última do pente causa ×3", "perk": true},
	{"id": &"ricochete", "tier": 1, "weapon": &"pistola", "name": "RICOCHETE", "desc": "A bala que acerta salta para outro rival com 80% do dano", "perk": true},
	{"id": &"incendiaria", "tier": 1, "weapon": &"pistola", "name": "BALA INCENDIÁRIA", "desc": "Quem leva tiro pega fogo por 3 s", "perk": true},
	{"id": &"tiro_duplo", "tier": 2, "weapon": &"pistola", "name": "CANO DUPLO", "desc": "Cada disparo solta mais uma bala, com metade do dano, de graça", "perk": true},
	{"id": &"tiro_unico", "tier": 1, "weapon": &"pistola", "alter": true, "name": "TIRO ÚNICO", "desc": "+80% de dano por bala, mas metade do pente e cadência bem menor", "mods": [["gun_damage_rider", "*", 1.8], ["gun_damage_bike", "*", 1.8], ["gun_ammo", "*", 0.5], ["gun_cooldown", "*", 1.6]], "not_with": [&"ultima_bala"]},
	{"id": &"rajada", "tier": 1, "weapon": &"pistola", "alter": true, "name": "RAJADA", "desc": "O dobro de balas e de cadência, mas cada uma fere 45% menos e erra mais", "mods": [["gun_damage_rider", "*", 0.55], ["gun_damage_bike", "*", 0.55], ["gun_ammo", "*", 2.0], ["gun_cooldown", "*", 0.5], ["player_gun_spread", "*", 4.0]], "not_with": [&"gatilho_leve"]},
	# --- Escopeta remendada (ADR-91) ---
	{"id": &"chumbo_grosso", "tier": 0, "weapon": &"escopeta", "name": "CHUMBO GROSSO", "desc": "+3 chumbos por tiro", "mods": [["sg_pellets", "+", 3]]},
	{"id": &"estrangulador", "tier": 0, "weapon": &"escopeta", "name": "ESTRANGULADOR", "desc": "Cone 45% mais fechado e +40% de alcance", "mods": [["sg_spread", "*", 0.55], ["sg_range", "*", 1.4], ["sg_near", "*", 1.4]]},
	{"id": &"malabarista", "tier": 0, "weapon": &"escopeta", "name": "MALABARISTA", "desc": "O malabarismo da recarga é 40% mais rápido", "mods": [["sg_reload", "*", 0.6]]},
	{"id": &"coice_mula", "tier": 1, "weapon": &"escopeta", "name": "COICE DE MULA", "desc": "Tiro a menos de 15 m joga o rival longe e o atordoa", "perk": true},
	{"id": &"cartucho_fogo", "tier": 1, "weapon": &"escopeta", "name": "CARTUCHO DRAGÃO", "desc": "Os chumbos põem fogo por 3 s", "perk": true},
	{"id": &"segunda_dose", "tier": 1, "weapon": &"escopeta", "name": "SEGUNDA DOSE", "desc": "O segundo tiro seguido no mesmo rival causa +60%", "perk": true},
	{"id": &"quatro_canos", "tier": 2, "weapon": &"escopeta", "name": "QUATRO CANOS", "desc": "Quatro tiros antes de recarregar, um a cada 0,3 s", "mods": [["sg_ammo", "+", 2], ["sg_cooldown", "=", 0.3]]},
	{"id": &"disparo_ar", "tier": 2, "weapon": &"escopeta", "name": "DISPARO NO AR", "desc": "Girando no ar, a escopeta atira sozinha no rival mais perto", "perk": true},
	{"id": &"cano_serrado", "tier": 1, "weapon": &"escopeta", "alter": true, "name": "CANO SERRADO", "desc": "+4 chumbos, mas o cone dobra e o alcance cai 40%", "mods": [["sg_pellets", "+", 4], ["sg_spread", "*", 2.0], ["sg_range", "*", 0.6], ["sg_near", "*", 0.6]], "not_with": [&"estrangulador"]},
	{"id": &"balote", "tier": 1, "weapon": &"escopeta", "alter": true, "name": "BALOTE", "desc": "Só 3 chumbos, retos e longe, mas -15% de dano no total", "mods": [["sg_pellets", "+", -6], ["sg_damage", "*", 2.55], ["sg_spread", "*", 0.25], ["sg_range", "*", 1.8], ["sg_near", "*", 1.8]], "not_with": [&"chumbo_grosso"]},
	# --- Chamas ---
	{"id": &"tanque", "tier": 0, "weapon": &"rastro", "name": "TANQUE RESERVA", "desc": "+60% de tanque e enche 50% mais rápido", "mods": [["fire_fuel_time", "*", 1.6], ["fire_regen", "*", 1.5]]},
	{"id": &"mistura", "tier": 0, "weapon": &"rastro", "name": "MISTURA RICA", "desc": "+40% de dano do jato e do rastro", "mods": [["fire_spray_rider", "*", 1.4], ["fire_spray_machine", "*", 1.4], ["fire_touch_rider", "*", 1.4], ["fire_touch_machine", "*", 1.4]]},
	{"id": &"brasa", "tier": 0, "weapon": &"rastro", "name": "ASFALTO EM BRASA", "desc": "O rastro dura 80% mais", "mods": [["fire_life", "*", 1.8]]},
	{"id": &"jato_largo", "tier": 0, "weapon": &"rastro", "name": "BOCAL ABERTO", "desc": "Jato 50% mais longo e mais largo", "mods": [["fire_spray_range", "*", 1.5], ["fire_spray_angle", "*", 1.5], ["fire_radius", "*", 1.2]]},
	{"id": &"napalm", "tier": 1, "weapon": &"rastro", "name": "NAPALM", "desc": "Queimadura dura o dobro e dói 60% mais", "mods": [["fire_burn_time", "*", 2.0], ["fire_burn_rider", "*", 1.6], ["fire_burn_machine", "*", 1.6]]},
	{"id": &"nitro", "tier": 1, "weapon": &"rastro", "name": "NITRO", "desc": "Soltando fogo: +18% de velocidade e aceleração dobrada", "perk": true},
	{"id": &"dragao", "tier": 2, "weapon": &"rastro", "name": "SANGUE DE DRAGÃO", "desc": "Soltando fogo você se cura 5 por segundo", "perk": true},
	{"id": &"combustao", "tier": 0, "weapon": &"rastro", "name": "COMBUSTÃO LENTA", "desc": "A queimadura dura 2 s a mais", "mods": [["fire_burn_time", "+", 2.0]]},
	{"id": &"macarico", "tier": 1, "weapon": &"rastro", "alter": true, "name": "MAÇARICO", "desc": "Jato 60% mais forte, mas 40% mais curto, e o rastro some logo", "mods": [["fire_spray_rider", "*", 1.6], ["fire_spray_machine", "*", 1.6], ["fire_spray_range", "*", 0.6], ["fire_life", "*", 0.4]]},
	{"id": &"trilha", "tier": 1, "weapon": &"rastro", "alter": true, "name": "TRILHA DE FOGO", "desc": "O rastro fere 80% mais e dura mais, mas o jato perde metade do dano", "mods": [["fire_touch_rider", "*", 1.8], ["fire_touch_machine", "*", 1.8], ["fire_life", "*", 1.4], ["fire_spray_rider", "*", 0.5], ["fire_spray_machine", "*", 0.5]]},
	# --- Metralhadora ---
	{"id": &"tambor", "tier": 0, "weapon": &"metralhadora", "name": "TAMBOR DUPLO", "desc": "+30 balas por pente", "mods": [["mg_ammo", "+", 30]]},
	{"id": &"maos", "tier": 0, "weapon": &"metralhadora", "name": "MÃOS LIGEIRAS", "desc": "Recarrega 45% mais rápido", "mods": [["mg_reload", "*", 0.55]]},
	{"id": &"tungstenio", "tier": 0, "weapon": &"metralhadora", "name": "CANO DE TUNGSTÊNIO", "desc": "Metade do erro e quase não abre com o calor", "mods": [["mg_spread", "*", 0.5], ["mg_heat_spread", "*", 0.2]]},
	{"id": &"cinto", "tier": 1, "weapon": &"metralhadora", "name": "CINTO DE MUNIÇÃO", "desc": "Caixa vale 2 pentes; +1 no começo e +2 de reserva", "mods": [["mg_crate_mags", "+", 1], ["mg_reserve_start", "+", 1], ["mg_reserve_max", "+", 2]]},
	{"id": &"polvora", "tier": 1, "weapon": &"metralhadora", "name": "PÓLVORA QUENTE", "desc": "+35% de dano por bala", "mods": [["mg_damage", "*", 1.35]]},
	{"id": &"giro", "tier": 1, "weapon": &"metralhadora", "name": "GIRO RÁPIDO", "desc": "+40% de cadência", "mods": [["mg_rate", "*", 1.4]]},
	{"id": &"atravessa", "tier": 1, "weapon": &"metralhadora", "name": "BALA PERFURANTE", "desc": "As balas atravessam o rival e acertam quem vem atrás", "perk": true},
	{"id": &"moedor", "tier": 2, "weapon": &"metralhadora", "name": "MOEDOR", "desc": "Quanto mais quente o cano, mais dano: até ×2", "perk": true},
	{"id": &"fuzil", "tier": 1, "weapon": &"metralhadora", "alter": true, "name": "FUZIL", "desc": "+80% de dano por bala e mira firme, mas metade da cadência", "mods": [["mg_damage", "*", 1.8], ["mg_rate", "*", 0.5], ["mg_spread", "*", 0.35], ["mg_heat_spread", "*", 0.35]]},
	{"id": &"picotador", "tier": 1, "weapon": &"metralhadora", "alter": true, "name": "PICOTADOR", "desc": "+60% de cadência e +30 balas, mas -20% de dano e o dobro do erro", "mods": [["mg_rate", "*", 1.6], ["mg_ammo", "+", 30], ["mg_damage", "*", 0.8], ["mg_spread", "*", 2.0]]},
	# --- Bazuca ---
	{"id": &"porta_foguetes", "tier": 0, "weapon": &"bazuca", "name": "PORTA-FOGUETES", "desc": "Começa com +1 foguete de reserva; cabe +1", "mods": [["bazooka_reserve_start", "+", 1], ["bazooka_reserve_max", "+", 1]]},
	{"id": &"carregador", "tier": 0, "weapon": &"bazuca", "name": "CARREGADOR VELOZ", "desc": "Recarrega 45% mais rápido", "mods": [["bazooka_reload", "*", 0.55]]},
	{"id": &"ogiva", "tier": 1, "weapon": &"bazuca", "name": "OGIVA GORDA", "desc": "+45% de raio da explosão", "mods": [["blast_radius", "*", 1.45]]},
	{"id": &"carga_oca", "tier": 1, "weapon": &"bazuca", "name": "CARGA OCA", "desc": "+35% de dano da explosão", "mods": [["blast_rider", "*", 1.35], ["blast_machine", "*", 1.35]]},
	{"id": &"terra_arrasada", "tier": 1, "weapon": &"bazuca", "name": "TERRA ARRASADA", "desc": "A explosão deixa um círculo de fogo na pista", "perk": true},
	{"id": &"teleguiado", "tier": 2, "weapon": &"bazuca", "name": "FOGUETE TELEGUIADO", "desc": "O foguete persegue o rival mais próximo do rumo dele", "perk": true},
	{"id": &"cacho", "tier": 2, "weapon": &"bazuca", "name": "FOGUETE DE CACHO", "desc": "A explosão solta mais 4 explosões menores em volta", "perk": true},
	{"id": &"granadas", "tier": 1, "weapon": &"bazuca", "alter": true, "name": "LANÇA-GRANADAS", "desc": "Recarga veloz e +2 foguetes, mas a explosão é bem menor", "mods": [["bazooka_reload", "*", 0.45], ["bazooka_reserve_start", "+", 2], ["bazooka_reserve_max", "+", 2], ["blast_rider", "*", 0.6], ["blast_machine", "*", 0.6], ["blast_radius", "*", 0.7]]},
	# --- Nuke (ADR-92) ---
	{"id": &"paiol", "tier": 0, "weapon": &"nuke", "name": "PAIOL", "desc": "Começa com +1 bomba; cabe +1", "mods": [["nuke_start", "+", 1], ["nuke_max", "+", 1]]},
	{"id": &"gravidade", "tier": 0, "weapon": &"nuke", "name": "GRAVIDADE DOBRADA", "desc": "A bomba cai em metade do tempo", "mods": [["nuke_delay", "*", 0.5]]},
	{"id": &"uranio", "tier": 0, "weapon": &"nuke", "name": "URÂNIO RICO", "desc": "+30% de dano da bomba", "mods": [["blast_rider", "*", 1.3], ["blast_machine", "*", 1.3]]},
	{"id": &"cratera", "tier": 1, "weapon": &"nuke", "name": "CRATERA LARGA", "desc": "+35% de raio", "mods": [["blast_radius", "*", 1.35]]},
	{"id": &"inverno", "tier": 1, "weapon": &"nuke", "name": "CHÃO RADIOATIVO", "desc": "A cratera fica em chamas depois da explosão", "perk": true},
	{"id": &"bomba_viva", "tier": 1, "weapon": &"nuke", "name": "BOMBA VIVA", "desc": "Caindo, o círculo persegue o rival mais perto dele", "perk": true},
	{"id": &"mirv", "tier": 2, "weapon": &"nuke", "name": "OGIVA MÚLTIPLA", "desc": "Depois da grande, mais 5 explosões em volta", "perk": true},
	{"id": &"tatica", "tier": 1, "weapon": &"nuke", "alter": true, "name": "OGIVA TÁTICA", "desc": "Mais bombas e mais rápidas, mas -45% de dano e raio", "mods": [["nuke_start", "+", 1], ["nuke_max", "+", 1], ["nuke_delay", "*", 0.7], ["crate_every", "*", 0.7], ["blast_rider", "*", 0.55], ["blast_machine", "*", 0.55], ["blast_radius", "*", 0.55]]},
	# --- Granada de luz (ADR-142) ---
	{"id": &"bolsa", "tier": 0, "weapon": &"granada", "name": "CINTO CHEIO", "desc": "+1 granada no cinto", "mods": [["flash_ammo", "+", 1]]},
	{"id": &"pavio_curto", "tier": 0, "weapon": &"granada", "name": "FÁBRICA DE LUZ", "desc": "As granadas voltam 35% mais rápido", "mods": [["flash_regen", "*", 0.65]]},
	{"id": &"sugador", "tier": 0, "weapon": &"granada", "name": "SUGADOR DE LUZ", "desc": "Cada rival que você cega cura 8 do piloto e da moto", "perk": true},
	{"id": &"magnesio", "tier": 1, "weapon": &"granada", "name": "MAGNÉSIO PURO", "desc": "Cega 35% mais tempo e 30% mais longe", "mods": [["flash_time", "*", 1.35], ["flash_radius", "*", 1.3]]},
	{"id": &"presa_facil", "tier": 1, "weapon": &"granada", "name": "PRESA FÁCIL", "desc": "Rival cego leva +60% de dano em vez de +30%", "mods": [["flash_bonus", "+", 0.3]]},
	{"id": &"curto", "tier": 2, "weapon": &"granada", "name": "CURTO-CIRCUITO", "desc": "O clarão também trava o motor: o rival cego perde quase metade da velocidade", "perk": true},
	{"id": &"poco", "tier": 1, "weapon": &"granada", "name": "GRAVIDADE", "desc": "Depois do clarão, puxa os rivais a até 26 m para o ponto do estouro", "perk": true},
	{"id": &"antimateria", "tier": 2, "weapon": &"granada", "needs": 1, "name": "ANTIMATÉRIA", "desc": "A 1ª granada de cada luta abre um buraco negro: arrasta todos, até você, e destrói quem cair nele. O boost escapa", "perk": true},
	{"id": &"estrondo", "tier": 1, "weapon": &"granada", "alter": true, "name": "ESTRONDO", "desc": "Fere bem mais quem está perto, mas cega metade do tempo", "mods": [["flash_damage", "+", 20.0], ["flash_time", "*", 0.5]]},
	# --- Besta de neon (ADR-142) ---
	{"id": &"corda_tensa", "tier": 0, "weapon": &"besta", "name": "CORDA TENSA", "desc": "Carrega 35% mais rápido", "mods": [["xb_charge", "*", 0.65]]},
	{"id": &"trilho_longo", "tier": 0, "weapon": &"besta", "name": "TRILHO LONGO", "desc": "O virote voa 45% mais rápido e quase não cai", "mods": [["xb_speed", "*", 1.45], ["xb_drop", "*", 0.4]]},
	{"id": &"rearme", "tier": 0, "weapon": &"besta", "name": "REARME ELÉTRICO", "desc": "Rearma em metade do tempo", "mods": [["xb_reload", "*", 0.5]]},
	{"id": &"ponta_dura", "tier": 1, "weapon": &"besta", "name": "PONTA DE CARBETO", "desc": "+30% de dano", "mods": [["gun_damage_rider", "*", 1.3], ["gun_damage_bike", "*", 1.3]]},
	{"id": &"arpeu", "tier": 1, "weapon": &"besta", "name": "CRAVADO", "desc": "O virote trava a roda: o rival perde metade da velocidade por 1,6 s", "perk": true},
	{"id": &"empala", "tier": 1, "weapon": &"besta", "name": "EMPALADOR", "desc": "O virote atravessa o rival e acerta quem vem atrás", "perk": true},
	{"id": &"ponta_viva", "tier": 2, "weapon": &"besta", "name": "PONTA EXPLOSIVA", "desc": "O virote explode ao acertar", "perk": true},
	{"id": &"repeticao", "tier": 1, "weapon": &"besta", "alter": true, "name": "REPETIÇÃO", "desc": "Carrega e rearma em metade do tempo, mas -45% de dano", "mods": [["xb_charge", "*", 0.5], ["xb_reload", "*", 0.5], ["gun_damage_rider", "*", 0.55], ["gun_damage_bike", "*", 0.55]]},
	# --- Drone caçador (ADR-142) ---
	{"id": &"bateria_extra", "tier": 0, "weapon": &"drone", "name": "BATERIA EXTRA", "desc": "Atira por mais 1,2 s", "mods": [["drone_time", "+", 1.2]]},
	{"id": &"casco_duro", "tier": 0, "weapon": &"drone", "name": "CASCO REFORÇADO", "desc": "Aguenta 2,5 vezes mais tiros", "mods": [["drone_health", "*", 2.5]]},
	{"id": &"faro", "tier": 0, "weapon": &"drone", "name": "FARO LONGO", "desc": "Gruda em rivais 70% mais longe e procura por mais 3 s", "mods": [["drone_find", "*", 1.7], ["drone_search", "+", 3.0]]},
	{"id": &"bala_pesada", "tier": 1, "weapon": &"drone", "name": "CALIBRE DO DRONE", "desc": "+30% de dano por tiro", "mods": [["drone_rider", "*", 1.3], ["drone_machine", "*", 1.3]]},
	{"id": &"rancor", "tier": 1, "weapon": &"drone", "name": "ÚLTIMO ABRAÇO", "desc": "Ao cair ou acabar a bateria, o drone explode no alvo", "perk": true},
	{"id": &"cacador", "tier": 1, "weapon": &"drone", "name": "FAREJADOR", "desc": "O alvo caiu? Ele procura outro com a bateria que sobrou", "perk": true},
	{"id": &"doca", "tier": 1, "weapon": &"drone", "name": "DOCA DUPLA", "desc": "Começa a luta com um drone a mais, e cabe mais um", "mods": [["drone_start", "+", 1], ["drone_max", "+", 1]]},
	{"id": &"elo_vital", "tier": 2, "weapon": &"drone", "name": "ELO VITAL", "desc": "Cada tiro certo do drone cura 0,5 do piloto e da moto", "perk": true},
	{"id": &"nucleo_guerra", "tier": 2, "weapon": &"drone", "name": "NÚCLEO DE GUERRA", "desc": "+25% de dano e +1 s de fogo", "mods": [["drone_rider", "*", 1.25], ["drone_machine", "*", 1.25], ["drone_time", "+", 1.0]]},
	{"id": &"dupla", "tier": 2, "weapon": &"drone", "name": "DUPLA", "desc": "Cada lançamento solta dois drones, cada um com 70% do dano", "mods": [["drone_count", "+", 1], ["drone_rider", "*", 0.7], ["drone_machine", "*", 0.7]]},
	{"id": &"fogo_cerrado", "tier": 1, "weapon": &"drone", "alter": true, "not_with": [&"dupla"], "name": "FOGO CERRADO", "desc": "Atira duas vezes mais rápido, mas por metade do tempo", "mods": [["drone_rate", "*", 0.5], ["drone_time", "*", 0.55]]},
	# --- Skills (ADR-97): só aparecem para quem escolheu aquela ---
	{"id": &"ampulheta", "tier": 0, "skill": &"tempo", "name": "AMPULHETA", "desc": "A parada de tempo dura 35% mais", "perk": true},
	{"id": &"tempo_roubado", "tier": 1, "skill": &"tempo", "name": "TEMPO ROUBADO", "desc": "Cada golpe certeiro com o tempo parado cura 8 do piloto e da moto", "perk": true},
	{"id": &"senhor_tempo", "tier": 2, "skill": &"tempo", "name": "SENHOR DO TEMPO", "desc": "A parada de tempo custa 40% menos e dá +30% de dano", "stats": [["skill_cost", "*", 0.6]], "perk": true},
	{"id": &"vulto", "tier": 0, "skill": &"fantasma", "name": "VULTO", "desc": "O Fantasma dura 1 s a mais", "perk": true},
	{"id": &"mundo_pesado", "tier": 1, "skill": &"fantasma", "name": "EMBOSCADA", "desc": "O Fantasma dá mais 20% de dano, e o bônus vale 4 s depois dele em vez de 2", "perk": true},
	{"id": &"assombracao", "tier": 2, "skill": &"fantasma", "name": "ASSOMBRAÇÃO", "desc": "Atravessar um rival causa 18 no piloto e na moto; de Fantasma, +25% de dano", "perk": true},
	{"id": &"onda_larga", "tier": 0, "skill": &"pulso", "name": "ONDA LARGA", "desc": "O Pulso alcança 40% mais longe", "perk": true},
	{"id": &"descarga", "tier": 1, "skill": &"pulso", "name": "DESCARGA", "desc": "O Pulso também causa 15 no piloto e na moto de quem ele pega", "perk": true},
	{"id": &"ponto_fraco", "tier": 2, "skill": &"pulso", "name": "PONTO FRACO", "desc": "Quem o Pulso pega fica 5 s sem guarda e recebe +50% de dano", "perk": true},
	{"id": &"tempo_picado", "tier": 1, "skill": &"tempo", "alter": true, "name": "TEMPO PICADO", "desc": "A parada custa metade da carga, mas dura metade", "stats": [["skill_cost", "*", 0.5]], "perk": true},
	{"id": &"estouro", "tier": 1, "skill": &"fantasma", "alter": true, "name": "VOLTA EXPLOSIVA", "desc": "Quando o Fantasma acaba, você explode e joga longe quem está perto. Ele dura 1 s a menos", "perk": true},
	{"id": &"buraco_negro", "tier": 1, "skill": &"pulso", "alter": true, "name": "BURACO NEGRO", "desc": "O Pulso puxa os rivais para perto de você, em vez de deixar as motos lentas", "perk": true},
]


static func find(id: StringName) -> Dictionary:
	for u: Dictionary in ALL:
		if u.id == id:
			return u
	return {}


## Categoria da carta: nome da arma, "PESADAS", a skill ou "PILOTO E MOTO".
static func scope_name(u: Dictionary) -> String:
	if u.has("skill"):
		return "SKILL" if u.skill == &"" else "SKILL " + str(SkillCatalog.DATA[u.skill].short)
	if u.has("weapon"):
		return WeaponCatalog.name_of(u.weapon)
	if u.has("slot"):
		return "ARMA %s" % WeaponCatalog.category_name(u.slot)
	return "PILOTO E MOTO"


## Assunto da carta: primaria, secundaria, pesada, skill ou piloto.
static func group(u: Dictionary) -> StringName:
	if u.has("skill"):
		return &"skill"
	if u.has("weapon"):
		return WeaponCatalog.slot_of(u.weapon)
	return u.get("slot", &"piloto")


## `u` briga com alguma das que o jogador já tem? Duas alterações no mesmo assunto, ou um par que não combina.
static func clashes(u: Dictionary, taken: Array) -> bool:
	for id: StringName in taken:
		var had := find(id)
		if had.is_empty():
			continue
		if u.get("alter", false) and had.get("alter", false) and scope_name(u) == scope_name(had):
			return true
		if (u.get("not_with", []) as Array).has(id) or (had.get("not_with", []) as Array).has(u.id):
			return true
	return false


## Já dá para sortear? Algumas pedem outras cartas da mesma arma antes (ADR-152).
static func ready(u: Dictionary, taken: Array) -> bool:
	return taken.filter(func(id: StringName) -> bool: return find(id).get("weapon", &"") == u.get("weapon", &"-")).size() >= int(u.get("needs", 0))


static func is_for_weapon(u: Dictionary) -> bool:
	return u.has("weapon") or u.has("slot")


## Vale com estas armas nos coldres e esta skill?
static func fits(u: Dictionary, weapons: Array, skill: StringName = SkillCatalog.TEMPO) -> bool:
	if AURA_ONLY.has(u.id) and weapons.has(WeaponCatalog.SHIELD):
		return false
	if u.has("skill"):
		return u.skill == &"" or u.skill == skill
	if u.has("weapon"):
		return weapons.has(u.weapon)
	if u.has("slot"):
		return weapons.any(func(w: StringName) -> bool: return WeaponCatalog.slot_of(w) == u.slot)
	return true
