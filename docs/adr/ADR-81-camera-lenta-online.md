# ADR-81 — Câmera lenta nos modos online

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-22 |
| **Relacionados** | ADR-29 e ADR-35 (câmera lenta), ADR-76 (servidor), ADR-77 (duelo), ADR-78 (arena e caçada) |
| **Revisto por** | ADR-97 (recarga, escolha entre três skills) |

## 1. Contexto
A câmera lenta é uma mecânica fundamental do jogo, mas tinha ficado fora do online porque o relógio é de todos. O responsável pelo projeto pediu que ela exista em todos os modos multiplayer, com recarga maior.

## 2. Decisão
1. **Vale para a partida toda.** Quando alguém liga, o tempo desacelera para todos, chefes e balas incluídos. A tela diz de quem foi ("CÂMERA LENTA DE ANA").
2. **Um uso dura 2,85 s de verdade**, com o tempo a 15% (no roguelike é 7%), e não dá para desligar antes.
3. **Recarga de 20 s por jogador** (no roguelike são uns 3 s). O round começa com meia carga. Golpes e aparadas não enchem, menos com as melhorias.
4. **Pausa de 6 s entre dois usos**, de quem for: numa arena de quatro, a luta não vira câmera lenta sem fim. Quem aperta antes da hora vê quantos segundos faltam.
5. **Quem caiu não liga.**
6. **As melhorias voltam às cartas:** CÉLULA EXTRA gasta 35% menos carga e SENHOR DO TEMPO, 60% menos (dá para usar de novo mais cedo); os +30% de dano do SENHOR DO TEMPO e a carga do TEMPO FAMINTO só valem na câmera lenta que a própria pessoa ligou; GELO NAS VEIAS enche a carga.
7. **A lança não ganha velocidade extra** na câmera lenta online: o servidor a move no relógio de todos.

### Como funciona
`SlowClock` (`src/net/slow_clock.gd`) transforma o tempo de verdade no tempo da luta a partir da lista de usos. O servidor decide se o pedido vale e avisa o instante exato, um pouco no futuro (60 a 200 ms). Servidor e clientes fazem a mesma conta, então não é preciso sincronizar a cada quadro. No cliente, `Engine.time_scale` segue o mesmo ritmo. Fotos e fotos dos chefes continuam saindo no ritmo de verdade.

O protocolo passou para a versão 3: página e servidor precisam ser publicados juntos.

## 3. Alternativas consideradas
- **Só quem liga vê em câmera lenta:** os relógios se separam, e ou a pessoa fica no passado ou os outros travam.
- **Só um "foco" pessoal (mira melhor, sem mexer no tempo):** justo, mas não é a mecânica pedida.
- **7% como no roguelike:** quem não ligou ficaria quase parado.

## 4. Consequências
- Todos podem aproveitar a câmera lenta de quem ligou; a vantagem é escolher a hora.
- Testes: `tests/net/test_slow_clock.gd` e `tests/net/test_pvp_crowd.gd`.
- Os números ficam em `pvp_room.gd` (`FOCUS_*`) e `slow_clock.gd`, e podem precisar de ajuste depois de jogar com gente.
