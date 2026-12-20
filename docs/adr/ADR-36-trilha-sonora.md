# ADR-36 — Trilha sonora: faixa synthwave em loop, abafada na câmera lenta

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-20 |
| **Relacionados** | ADR-11 (assets e créditos), ADR-15 (sons condizentes com o PS1 lo-fi), ADR-29 (câmera lenta) |

## 1. Contexto
O responsável pelo projeto enviou uma faixa synthwave (`synthtrack.mp3`, 56 s, 320 kbps, produzida no FL Studio) e pediu para adicioná-la como trilha sonora. O jogo ainda não tinha som.

## 2. Análise de requisitos
| ID | Tipo | Requisito | Prioridade |
|---|---|---|---|
| R-01 | Funcional | A faixa toca em loop durante o jogo | Must |
| R-02 | Funcional | A música não reinicia ao trocar de cena (menu → justa → revanche) | Must |
| R-03 | Funcional | Desligar a música | Should |
| R-04 | Não funcional | A câmera lenta (ADR-29) se ouve, não só se vê | Should |
| R-05 | Restrição | Crédito e licença registrados (ADR-11 R-03) | Must |

## 3. Opções consideradas
- **Player em cada cena:** reinicia a faixa a cada revanche. Rejeitada.
- **Autoload `Music` (escolhida):** um nó que vive entre as cenas.
- **Converter para OGG:** menor, mas a faixa já tem 2,2 MB e o MP3 toca na web. Fica o MP3 original.

## 4. Decisão
- `assets/audio/music/synthtrack.mp3`, importada com loop, tocada pelo autoload `Music` (`src/audio/music.gd`) num bus próprio "Music", a −6 dB.
- **Câmera lenta:** a música desce de tom (pitch até 0,78) e fica abafada (passa-baixa de 20 kHz até 900 Hz), seguindo a escala de tempo com suavização. O hit-stop, curto, quase não mexe.
- **M** liga e desliga a música; aparece na legenda de comandos (ADR-32).
- Na web, o áudio começa no primeiro clique ou tecla (regra dos navegadores).
- Crédito em `assets/CREDITS.md`. Autor e licença **a confirmar** com o responsável pelo projeto antes de uma release pública.

## 5. Consequências
- **Positivas:** clima; a câmera lenta ganha peso sonoro.
- **Negativas:** +2,2 MB no download web.
- **Riscos:** licença da faixa. **Mitigação:** registrada como pendente em `CREDITS.md`.

## 6. Como verificar
`tests/test_music.gd`: a faixa carrega inteira; a câmera lenta leva o filtro ao máximo e o tempo normal o abre; `Music` é autoload. Build web sem erros no console.

## 7. Quando revisitar
Quando entrarem efeitos sonoros (motor, impacto, torcida): mixagem entre música e efeitos.

## 8. Revisões
- **2026-12-20 (ADR-37):** a música só abafa com a câmera lenta ligada pelo jogador; hit-stop e fim de batalha não mexem nela. Pitch até 0,7.
