# ADR-68 — O Blindado: chefe final, um caminhão de aço com metralhadora e espinhos

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-22 |
| **Revisa** | ADR-64 (os chefes passam a ter um ato mínimo) |
| **Relacionados** | ADR-45 (chefes), ADR-53 (laser de aviso das pistolas), ADR-48 (choque de boost), ADR-67 (o Brejo) |

## 1. Contexto
Pedido do responsável pelo projeto: "Crie um chefe que é um carro estilo cybertruck como chefe final. Ele é um chefe mais dificil, entao so pode aparecer à partir do nivel 3 no rogue like. Ele tem uma metralhadora na parte de cima, e espinhos, ele é muito rapido e passa por cima."

## 2. Decisão
### Quando aparece
- Cada chefe tem `from_act`: Aríete e Rainha a partir do ato 1, **Blindado a partir do ato 3**.
- `pick_bosses` sorteia um chefe por ato entre os que ainda não saíram e já podem sair. Com os três de hoje, o Blindado é sempre o chefe final, e Aríete e Rainha se revezam nos atos 1 e 2.

### Corpo (`TruckModel`)
- Uma picape-cunha original de **aço escovado**, toda em planos retos (o low-poly do PS1 combina com isso).
- Vidro escuro, barra de luz branca na frente e vermelha atrás, quatro rodas grandes.
- **Espinhos** nos flancos e no para-choque.
- **Torre** com metralhadora de dois canos no teto, que gira para o alvo.
- O casco pula quando passa por cima de alguém. Destruído, a torre é arrancada e voa.

### Regras (`TruckBoss`, árbitro)
- **Rápido**: +30% de velocidade máxima e +50% de aceleração. Não inclina.
- **Sem lança**: o golpe dele é o **atropelo**. A cada passada sorteia: atropelar (70%) ou passar de lado metralhando.
  - Para atropelar, mira você de frente (`RivalBrain.pass_distance = 0`).
  - Nos **últimos 30 m trava a linha** onde você estava, para dar para sair da frente.
- **Atropelo** (`JoustReferee._crush`, sinal `crushed`):
  - 18 no piloto e 24 na moto (vezes o dano do chefe), empurrão lateral, cambaleio e perda de 65% da velocidade;
  - o caminhão não sente nada;
  - só derruba da moto quem já está abaixo de 30% de piloto;
  - de boost você leva metade.
- **Tamanho**:
  - o lutador ganha `hit_scale` (3,6 × 1,4 × 2,7): as zonas de acerto (HitZones) crescem com o casco nos golpes de lança, balas e foguetes;
  - **a zona do capacete cai na torre: acertar a torre é o crítico**;
  - `body_reach` alarga o choque e o alcance da espada.
- **Metralhadora**:
  - **laser de aviso** de 0,9 s (o mesmo das pistolas e o mesmo aviso de tiro recebido);
  - depois uma **rajada** de 1,1 s, uma bala a cada 0,09 s, com 2,2° de dispersão e mira adiantada;
  - cada bala vale **25%** de uma bala de pistola (`bullet_damage`);
  - pausa de 2,6 s entre rajadas.
- **Não perde a sela**: golpe de lança forte ou choque de boost não o derrubam. Ele cai quando zera a vida.
- **Sobrecarga** (metade da vida): +12% de velocidade, atropela em 90% das passadas, rajadas 60% mais longas e pausas menores, **espinhos em brasa**. Banner "SOBRECARGA!".
- Perfil: 380 de vida, dano ×1,4, armadura ×0,85.

## 3. Consequências
- É o chefe mais diferente dos três: não tem duelo de lança. A luta é desviar do atropelo, aguentar a rajada (aparar com a pistola ou cortar balas com a espada ajuda) e acertar a torre na passada de lado.
- `hit_scale`, `body_reach`, `crusher` e `bullet_damage` valem para qualquer veículo grande que venha depois.
- No primeiro teste no navegador o atropelo arrancava o jogador da moto e a corrida acabava em 3 s. Daí vieram a regra dos 30% e a linha travada nos últimos 30 m.
- Testes: `tests/vehicle/test_truck_boss.gd` e `tests/campaign/test_campaign_run.gd` (`test_boss_pool_respects_first_act`).
