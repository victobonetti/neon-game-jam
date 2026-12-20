# ADR-37 — Golpe rápido, braço em tempo real na câmera lenta, música só no Espaço, efeitos sonoros

| Campo | Valor |
|---|---|
| **Status** | Aceito (volumes dos efeitos revistos pelo ADR-40; escala da câmera lenta pelo ADR-42) |
| **Data** | 2026-12-20 |
| **Revisa** | ADR-34 (tempos da lança no mouse), ADR-29 (escala da câmera lenta), ADR-36 (quando a música abafa) |
| **Relacionados** | ADR-15, ADR-35 |

## 1. Contexto
O responsável pelo projeto pediu:
1. Desacelerar a música **só** quando o jogador liga a câmera lenta de propósito (Espaço).
2. Golpe **bem mais rápido**, para dar o golpe **durante** a câmera lenta; e a câmera lenta **mais lenta**.
3. Efeitos sonoros: motos caindo etc.

## 2. Análise de requisitos
| ID | Tipo | Requisito | Prioridade |
|---|---|---|---|
| R-01 | Funcional | Hit-stop e fim de batalha não mexem na música | Must |
| R-02 | Funcional | Baixar, apontar e estocar quase instantâneos | Must |
| R-03 | Funcional | Na câmera lenta o jogador golpeia mais rápido que o mundo | Must |
| R-04 | Funcional | Sons de golpe, crítico, aparada, lança partindo, choque, moto caindo, corpo batendo, estocada, câmera lenta | Must |
| R-05 | Restrição | Sem assets de terceiros novos (licenças, ADR-11) e download leve | Should |

## 3. Opções consideradas
- **Sons gravados ou de bancos:** mais ricos, mas exigem licença e peso. Rejeitada por agora.
- **Sons sintetizados em código (escolhida):** ruído e osciladores, lo-fi como o PS1 (ADR-15), zero bytes no download.
- **Câmera lenta que desacelera também o braço:** era o comportamento anterior; o golpe ficava lento demais. Rejeitada.

## 4. Decisão
**Música (R-01)**
- O autoload `Music` abafa e desce o tom só com `slow_wanted`, que a sessão liga com a câmera lenta do jogador. Pitch até **0,7**.

**Golpe (R-02, R-03)**
- Modo mouse: baixar em **0,06 s** (antes 0,2), erguer em 0,12 s, braço seguindo o olhar a 45/s (antes 14/s).
- Estocada: avança em 0,035 s, segura 0,08 s, volta em 0,12 s (antes 0,08 + 0,12 + 0,25).
- **Na câmera lenta o braço do jogador anda em tempo real**: a lança recebe o passo de tempo dividido pela escala de tempo. Os rivais e as motos continuam lentos. Só vale para a câmera lenta do jogador, não para o hit-stop.
- Câmera lenta a **×0,15** (antes ×0,3).

**Efeitos sonoros (R-04, R-05)** — `src/audio/sfx.gd`, sintetizados a 22 kHz, 16 bits, gerados uma vez e guardados:
| Som | Quando | Como soa |
|---|---|---|
| `clang` | golpe comum (haste mais grave e baixa) | metal inarmônico curto |
| `crit` | crítico no capacete | pancada grave + metal longo |
| `zap` | aura aparando | zumbido subindo, picotado |
| `crack` | lança partindo | estalos secos |
| `crunch` | choque entre motos | pancada + ruído + metal |
| `crash` | moto caindo (rival ou jogador) | pancada + raspão de metal no asfalto |
| `thud` | corpo quicando no chão | baque grave |
| `whoosh` | estocada | sopro curto |
| `slow_in` / `slow_out` | liga / desliga a câmera lenta | tudo desce / sobe |
- Sons 3D no ponto do golpe (somem com a distância), num bus próprio "Sfx". Na câmera lenta os golpes soam mais graves.

## 5. Consequências
- **Positivas:** a câmera lenta vira janela de golpe; impacto audível; nada a licenciar.
- **Negativas:** sons sintetizados são simples; motor e torcida ainda faltam.
- **Riscos:** golpe na câmera lenta forte demais. **Mitigação:** a energia dura ~3,3 s e os tempos estão em `joust_rules.gd`.

## 6. Como verificar
`tests/test_sfx.gd` (todos os sons gerados, audíveis, em cache; tempos do golpe e escala da câmera lenta) e `tests/test_music.gd` (só a câmera lenta do jogador abafa). Smoke sem tela de 40 s sem erros. Prévia dos efeitos gerada em WAV para o responsável pelo projeto ouvir.

## 7. Quando revisitar
Ao adicionar motor, vento e torcida, ou se o golpe em tempo real deixar a câmera lenta forte demais.
