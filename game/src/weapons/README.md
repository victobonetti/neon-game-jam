# weapons

**Os números de todas as armas ficam em `weapon_stats.gd`** (`WeaponStats.TABLE`, ADR-73): dano, cadência, pente, recarga, alcance. As regras da luta e as cartas do roguelike leem dali.

Armas além da lança (ADR-46).

- `gun_model.gd`: pistola low-poly, com clarão de disparo e coice. Serve para o jogador e para os rivais.
- `bullet_fx.gd`: rastros das balas (âmbar; ciano quando devolvidas) e laser vermelho de aviso dos rivais pistoleiros.

A lógica (munição, balas, dano) fica em `src/joust/` (`gun_state.gd`, `joust_referee.gd`).
- `falling_part.gd`: peça solta que cai e some (pente vazio da recarga, ADR-48).
- `fire_wall.gd` + `flame.gdshader` + `fire_bed.gdshader`: a trilha de fogo contínua, piso em brasa e labaredas (ADR-100).
- `fire_fx.gd`: usa a trilha; fogo no escapamento e em quem queima, moldura laranja, barra FOGO e sons (ADR-51); jato para a frente e mira de colchetes do lança-chamas (ADR-60).
- `weapon_catalog.gd`, `loadout.gd`: catálogo das armas e o arsenal do piloto: um coldre por categoria (primária, secundária, pesada), arma na mão e troca (ADR-54, ADR-73).
- `torch_model.gd`: lança-chamas de mão do rastro de fogo, com chama-piloto, bico em brasa e faixa de combustível no tanque (ADR-54, ADR-60).
- `bazooka_state.gd`, `bazooka_model.gd`, `rocket_fx.gd`: bazuca, com munição e recarga, modelo detalhado com luz de estado e o foguete entrando na recarga, foguetes com rastro e explosões em camadas com onda de choque e tremor (ADR-55, ADR-59).
- `shotgun_model.gd`, `shotgun_anim.gd`: escopeta remendada com o pano da cor do piloto e o malabarismo da recarga: joga para o alto, pega de ponta-cabeça, dois cartuchos, fecha (ADR-91). Estado e chumbos em `src/joust/shotgun_state.gd`.
- `nuke_state.gd`, `nuke_box_model.gd`, `nuke_fx.gd`: NUKE. O botão, o círculo da mira no chão, a bomba caindo e o cogumelo (ADR-92). O dano sai de `joust_referee.gd` (`call_nuke`).
- `void_axe_model.gd` + `void_core.gdshader` + `void_energy.gdshader`: Machado do Vazio (ADR-89, ADR-94), bastão que acende na mão; a lâmina é uma meia-lua de luz com o contorno instável, e o golpe varre 180° à frente.
- `sword_state.gd`, `sword_model.gd`: espada de neon. O estado cuida da carga raspando no chão, das fases do golpe (preparo, corte, volta), da faixa de alcance à esquerda e da pose da lâmina. O modelo desenha o cabo, a lâmina de luz que acende com a carga, o rastro largo do golpe, o risco no chão e as faíscas (ADR-63). O corte, a aparada e as balas cortadas ficam em `joust_referee.gd` (`_step_swords`).
