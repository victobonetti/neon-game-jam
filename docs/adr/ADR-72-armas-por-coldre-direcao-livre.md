# ADR-72 — Metralhadora, coldres por categoria, pós-combustor, bazuca com mira e direção livre

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-22 |
| **Relacionados** | ADR-21 (física da moto), ADR-54 (coldres), ADR-55/59 (bazuca), ADR-60 (lança-chamas), ADR-63 (espada), ADR-68 (Blindado), ADR-71 (bastão do Sahur) |

## 1. Contexto
Pedido do responsável pelo projeto, em seis pontos:
1. Nova arma, a metralhadora: fogo contínuo, muitos projéteis, bastante dano, recarga um pouco demorada. As cápsulas usadas caem e ficam no chão.
2. A bazuca deve poder mirar. A animação de recarga precisa melhorar: o míssil entrava sozinho, aparecendo em cima do tubo.
3. A virada da moto (frear e girar 180°) não faz mais sentido com mapas que não são anéis. A direção deve ser livre e a virada deve acontecer naturalmente.
4. Três coldres: arma física (bastão, espada), arma leve (pistola, lança-chamas) e arma pesada (metralhadora, bazuca).
5. Trocar o lança-chamas por algo que deixe o rastro de fogo e mostre que o fogo vai para trás do piloto. O atual parecia jogar o fogo para a frente.
6. Balancear o Blindado, que estava forte demais.

## 2. Decisão

### 2.1 Coldres por categoria
- **A lança continua sempre na mão**, como arma base da justa e sem ocupar coldre.
- Cada arma tem uma categoria em `WeaponCatalog.DATA.slot`, e há **um coldre por categoria**:
  - **FÍSICA:** bastão, espada;
  - **LEVE:** pistola, pós-combustor;
  - **PESADA:** metralhadora, bazuca.
- **Teclas fixas:** 1 lança, 2 física, 3 leve, 4 pesada. R e a roda do mouse passam por todas. A barra mostra a tecla da categoria de cada arma.
- **Roguelike:** uma arma nova só disputa a vaga com a do mesmo coldre. A tela "COLDRE ... OCUPADO" oferece largar a antiga ou recusar a nova.
  - As seis armas entram no sorteio.
  - Há armas de recompensa nas lutas 2, 4, 6, 7, 9 e 10.
  - Pulando lutas por código, a arma nova substitui a do mesmo coldre.
- **Arena livre:** leva o arsenal inteiro, duas armas por coldre (`Loadout.per_slot`). Apertar de novo a tecla do coldre alterna entre as duas.
- **Celular:** os botões escolhem pela posição na barra (`BikeIntent.select_pos`).

### 2.2 Metralhadora (PESADA)
- **Disparo:** segurando o clique, dispara 13 balas/s até esvaziar o pente de 45 (`MachineGunState`).
- **Dano:** cada bala vale 0,55 de uma de pistola (`referee.fire(..., damage)`), cerca de 2,5× o dano por segundo da pistola.
- **Recarga:** 3,4 s. O tambor cai e volta cheio, com sons de pente saindo, entrando e do ferrolho.
- **Cano:** esquenta com a rajada. Fica em brasa e o erro cresce (`mg_heat_spread`).
- **Mirar (F):** a alça de transporte vem para o olho, o erro cai para ¼ e aparece um retículo que abre com o calor.
- **Cápsulas (`CasingFx`):** a cada tiro sai uma cápsula de latão pela janela da direita.
  - Ela leva a velocidade da moto, gira, quica duas ou três vezes e fica deitada na pista.
  - Tudo é desenhado numa MultiMesh com até 700 cápsulas; as mais antigas somem primeiro.
- **Modelo:** culatra, cano com luva perfurada, freio de boca, alça de transporte com mira, coronha, tambor com a fita de balas e clarão girando. O som `mg` é curto e grave, feito para repetir.

### 2.3 Bastão (FÍSICA)
- Usa o mesmo taco do Sahur (`BatModel`) e a mecânica da espada: golpe vertical pela esquerda, aparável.
- Não raspa no chão. **Carrega sozinho** na mão, 1,6× mais devagar que a espada raspando.

### 2.4 Bazuca: mira e recarga com a mão
- **Mirar (F):**
  - a luneta vem para baixo do olho, com o tubo embaixo à esquerda;
  - o FOV fecha e aparece um retículo vermelho com marcas de queda;
  - o foguete vai **exatamente para o centro da tela**, com o erro × 0,25.
- **Recarga, em fração do tempo:**
  1. **0–0,18:** o tubo vem em pé para a frente do peito, com a boca para cima.
  2. **0,05–0,25:** a **mão direita solta o guidão** e vai ao **suporte de foguetes no lado direito do tanque**. O suporte mostra a reserva, até 3.
  3. **0,25:** pega um foguete, que sai do suporte.
  4. **0,25–0,55:** leva o foguete para cima da boca, alinhado com o tubo.
  5. **0,55–0,8:** desce o foguete pela boca.
  6. **0,8:** o foguete encaixa, com um tranco.
  7. **0,8–1:** a mão volta ao guidão e o tubo volta ao ombro.
- O foguete solto acompanha a mão real (`RiderArmsModel.right_xf`). O braço direito ganhou um alvo opcional (`right`, `right_blend`, `right_grip`).
- O foguete que surgia sozinho (`_loose` do `BazookaModel`) fica só para os rivais (`hand_loading`).

### 2.5 Pós-combustor no lugar do lança-chamas (LEVE)
- O id continua `rastro`, para os códigos e as melhorias. O nome passa a ser **PÓS-COMBUSTOR**.
- **Sem arma na mão:** as **duas mãos ficam no guidão**. Segurar o clique faz o **escapamento cuspir fogo para trás**.
- **No mundo:**
  - uma labareda deitada sai da traseira para trás;
  - o jato de baforadas vai para trás da moto;
  - as chamas ficam na pista atrás da roda de trás.
- **Na primeira pessoa:**
  - um **clarão laranja tremulando atrás** acende o piloto, o guidão e o asfalto à frente;
  - os **retrovisores mostram o fogo**, com um shader de chama no vidro;
  - o guidão treme um pouco.
- **O jato agora queima quem vem ATRÁS** (`_spray` com a direção para trás). A mira de colchetes no centro saiu. Quando o jato pega alguém, aparece o aviso **"QUEIMANDO ATRÁS"** sobre o tanque de fogo.
- Os rivais que usam fogo também soltam pelo escapamento, sem lança-chamas na mão.

### 2.6 Direção livre (`BikeSim`)
- **Sem limite de rumo.** O antigo `max_heading` agora só define a faixa em que a moto, solta, se realinha sozinha com a pista, como antes. Fora dessa faixa, ela fica para onde o piloto a deixou.
- **Inversão natural de sentido:** quando o rumo passa de 90° da pista, o sentido inverte sozinho (`direction`, `heading − π`) e a curva continua, com a mesma direção no mundo.
- **Fim da meia-volta automática** no freio + direção toda. **Freio + direção fecha a curva** (`drift_rate`): até 3,4 rad/s devagar e 0,9 na máxima. Assim se volta numa pista estreita, em cerca de 1 s, sem estalo.
- Abaixo de 4 m/s (`min_turn_speed`) a curva não fecha mais: dá para manobrar quase parado.
- **Muro:** de raspão, a moto alinha com ele. De bico, raspa e segue virando.
- **IA:** os rivais voltam para outro encontro com uma curva de verdade. Freiam até caber na pista, viram para o lado com mais espaço e soltam quando já estão alinhados no outro sentido.

### 2.7 Blindado mais fraco

| Número | Antes | Agora |
|---|---|---|
| Vida | 380 | 300 |
| Dano | ×1,4 | ×1,0 |
| Blindagem extra | ×0,85 | nenhuma |
| Velocidade | ×1,3 | ×1,15 |
| Aceleração | ×1,5 | ×1,2 |
| Chance de atropelar | 0,7 (0,9 na fase 2) | 0,55 (0,75 na fase 2) |
| Atropelo no piloto / na moto | 18 / 24 | 12 / 16 |
| Atordoamento do atropelo | 1,4 s | 0,9 s |
| Rajada / pausa | 1,1 s / 2,6 s | 0,85 s / 3,4 s |
| Dano por bala | 0,25 | 0,16 |
| Trava da mira do atropelo | 30 m | 40 m (mais tempo para desviar) |

A direção livre também ajuda a sair da frente dele.

## 3. Consequências
- O arsenal ganha forma: cada categoria tem um papel, e a escolha no roguelike passa a ser entre armas parecidas.
- A moto é pilotada como uma moto. Voltar custa velocidade e espaço, e isso pesa nos mapas abertos.
- O fogo do pós-combustor pune quem persegue, e não quem vem de frente: é uma arma de fuga.
- Testes:
  - `tests/vehicle/test_bike_sim.gd`: curva livre e inversão natural;
  - `tests/weapons/test_loadout.gd`: coldres, teclas e arena;
  - `tests/weapons/test_machine_gun.gd`: rajada, recarga, dano e cápsulas;
  - `tests/joust/test_fire_trail.gd`: o jato queima atrás;
  - `tests/vehicle/test_truck_boss.gd`: o equilíbrio do Blindado.
