# ADR-40 — Volume dos efeitos sonoros abaixo da música

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-20 |
| **Revisa** | ADR-37 (volumes dos efeitos) |
| **Relacionados** | ADR-36 |

## 1. Contexto
O responsável pelo projeto achou os efeitos sonoros altos demais e pediu que fossem bem mais baixos, tomando como base os dB da música.

## 2. Análise de requisitos
| ID | Tipo | Requisito | Prioridade |
|---|---|---|---|
| R-01 | Funcional | Os efeitos não cobrem a trilha | Must |
| R-02 | Funcional | Os impactos grandes continuam se destacando dos pequenos | Must |
| R-03 | Não funcional | Um ajuste só, fácil de mexer depois | Should |

## 3. Medições (ffmpeg `volumedetect` / `ebur128`)
| Fonte | Média | Pico | Observação |
|---|---|---|---|
| `synthtrack.mp3` (arquivo) | −21,0 dB | −6,5 dB | −18,7 LUFS |
| Música no jogo (`VOLUME_DB` −6) | ≈ −27 dB | ≈ −12,5 dB | |
| Efeitos sintetizados (arquivo) | −10,5 a −17,5 dB | ≈ −0,2 dB | normalizados quase em 0 dBFS |
| Efeitos no jogo antes deste ADR | até ≈ −1,5 dB | estourando | chamadas a +6 dB e até +3 dB a mais de perto (`max_db` padrão do Godot) |

Ou seja, os impactos soavam uns 25 dB acima da música.

## 4. Decisão
- **Barramento `Sfx` a −18 dB** (`Sfx.BUS_DB`): o único ajuste geral de volume dos efeitos.
- **Teto de 0 dB por som 3D** (`Sfx.MAX_DB`, em `max_db`): de perto a atenuação inversa não passa mais do volume da chamada.
- **Nenhuma chamada acima de 0 dB.** Escala relativa mantida:

| Som | Antes | Agora |
|---|---|---|
| crit, crunch, crash | +6 | 0 |
| zap (aparada) | +2 | 0 (o som já é baixo no arquivo) |
| crack (lança partindo) | +4 | −2 |
| clang (golpe) | +2 | −3 |
| clang no cabo | −4 | −8 |
| whoosh (estocada) | −2 | −8 (repete a cada golpe) |
| slow_in / slow_out | −4 | −6 |
| thud (corpo no chão) | −8 a +6 conforme a queda | −14 a 0 |

Resultado: os maiores impactos ficam com pico ≈ −18 dBFS e média ≈ −28 dB, abaixo dos picos da música e no nível médio dela. Somam-se à trilha sem cobri-la.

## 5. Consequências
- A música passa a ser o elemento mais alto do mix; os efeitos marcam o contato sem cansar.
- Para subir ou descer todos os efeitos, basta mudar `BUS_DB`.
- Ainda não existe controle de volume para o jogador (ver §7).

## 6. Como verificar
- `tests/test_sfx.gd::test_effects_sit_well_below_the_music`: barramento ao menos 10 dB abaixo da música, teto 3D ≤ 0 dB.
- Jogar com som: os golpes aparecem por cima da trilha sem abafá-la.

## 7. Quando revisitar
- Se o responsável pelo projeto achar os efeitos baixos ou altos demais (mexer em `BUS_DB`).
- Ao criar um menu de opções com volume de música e efeitos separados.
