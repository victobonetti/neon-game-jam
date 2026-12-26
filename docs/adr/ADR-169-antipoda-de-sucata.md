# ADR-169 — O Antípoda de sucata: sem gravidade, com arremesso, puxão e núcleo exposto

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-26 |
| **Substitui** | a virada de gravidade e o visual azul do ADR-115; o sorteio raro do Sahur no ADR-71 |
| **Estende** | ADR-131 (como ele persegue), ADR-78 (Caçada), ADR-167 (`BossHazards`) |

## 1. Contexto
O responsável pediu para tirar a gravidade, deixá-lo mais rápido e feroz, trocar o visual futurista por um enferrujado e detalhado, e manter a parte de expor o núcleo. Com O AVESSO no fim da corrida (ADR-168), ele passa para os dois primeiros atos.

## 2. Decisão

**Visual.** Chapas com tinta velha e ferrugem escorrida (material `RUST` em `paint.gdshader`), rebites, mangueiras, chaminés com fumaça, remendos e correntes. No peito, uma fornalha atrás de uma grade. O machado tem duas chapas serradas com o gume em brasa.

| Golpe | Aviso | Como escapar |
|---|---|---|
| Série de 2 ou 3 machadadas | machado erguido por 0,5 s | aparar: a série acaba e ele cambaleia, levando 60% a mais |
| Arremesso, que vai e volta | erguido atrás da cabeça por 0,6 s | sair da linha, na ida e na volta, ou aparar |
| Puxão da fornalha | peito aceso por 0,5 s | abrir 9 m a mais de distância, ou aparar o golpe |

**Metade da vida.** Ele arremessa a própria moto (círculo no chão) e segue a pé, patinando com propulsores. Fica 12% mais rápido, as séries são sempre de três e a última machadada faz uma onda no chão. A grade abre: o núcleo exposto leva 25% a mais.

**Perseguição.** Entre uma investida e outra ele recua 24 m, por 2,4 s (1,4 s a pé), e volta a bater sem dar meia-volta.

**Sorteio.** Os chefes dos atos 1 e 2 saem de quatro: Aríete, Rainha, Antípoda e Tung Tung Tung Sahur, sem repetir na mesma corrida. O Sahur deixa de ser raro.

**Caçada.** Ele entra no sorteio. São três dos quatro chefes menores por partida, para ela não ficar mais longa. O servidor avisa cada truque (`robot`) e cada jogador puxa a própria moto. O protocolo passa para a versão 28.

## 3. Consequências
- Ele bate de 11 a 22 vezes por minuto em quem não se defende, contra 3 a 6 antes de ajustar a perseguição. Por isso o dano por golpe caiu pela metade.
- Na Caçada simulada, com bots, ele tira 66 a 68 de vida por minuto de cada um. O Blindado tira de 78 a 82.
- Corridas guardadas e códigos antigos podem trazer outros chefes nos atos 1 e 2.
