# Deploy web (GitHub Pages)

A decisão completa está em [ADR-08](../adr/ADR-08-deploy-web-github-pages.md).

## Como funciona
O workflow `.github/workflows/deploy-web.yml`:

| Evento | O que acontece |
|---|---|
| Push em `main` (mudanças em `game/**` ou no workflow) | exporta e **publica** no Pages |
| Pull request | exporta (valida que o build não quebrou), **não publica** |
| *Run workflow* manual (aba Actions) | exporta; publica se for em `main` |

O Godot e os templates web ficam em cache entre execuções. A primeira execução baixa cerca de 1,4 GB; as seguintes usam o cache.

## Ativação (uma vez só)
1. No GitHub: **Settings → Pages → Build and deployment → Source: GitHub Actions**.
2. Faça merge na `main` (ou rode o workflow manualmente a partir dela).
3. A URL aparece no job `deploy` e em *Settings → Pages*: `https://<usuario>.github.io/<repositorio>/`.

## Limitações conhecidas
- **Sem threads:** o GitHub Pages não envia os cabeçalhos COOP/COEP, então o build usa a variante single-thread.
- **Navegadores:** é preciso WebGL 2. Navegadores desktop atuais funcionam; no mobile, o desempenho varia.
- **Primeiro carregamento:** cerca de 32 MB de `.wasm` (comprimido pelo servidor do Pages).

## Jogar no celular

**PC com mouse (ADR-34):** clique no jogo para prender o cursor. O mouse gira a câmera e a lança aponta para onde você olha (o anel mostra a ponta). A lança só baixa no clique: segure o esquerdo para baixar; um toque rápido dá a estocada (no gamepad, RB). Golpe forte derruba o piloto da moto. Clique direito acende a aura. W/S aceleram e freiam, A/D viram, Espaço usa a skill escolhida antes da partida (ADR-97). Esc solta o mouse. M liga e desliga a música.

Deite o aparelho em paisagem. **Polegar esquerdo:** toque na metade esquerda e arraste para os lados para virar; para cima mira a lança no capacete, para baixo na moto (no meio, peito). O losango no rival mostra onde a ponta vai bater: dourado = capacete, vermelho = peito, branco = moto; vazado = vai errar. **Polegar direito:** o círculo vermelho (▲) acelera e baixa a lança; o ciano (anel) freia e acende a aura (ADR-28). O botão redondo acima do acelerar usa a **skill** escolhida antes da partida (ADR-97); o anel em volta dele (e a barra dourada do meio no painel) é a energia, que enche quando você acerta ou apara um golpe (ADR-29). No teclado: **Espaço**; no gamepad: **A**. Lança: **↑/↓** escolhem a altura e **Q/E** movem para os lados; no gamepad, o analógico direito faz os dois (ADR-31, ADR-33). No PC, a legenda no canto inferior esquerdo lembra todas as teclas; a da skill fica dourada quando está carregada (ADR-32).

### Se ligar a direção por inclinação (botão DIREÇÃO), a tela pode girar

A direção por inclinação faz o sistema achar que o aparelho mudou de orientação (ADR-18).

- **Android (Chrome):** toque uma vez na tela do jogo. O jogo entra em tela cheia e trava em paisagem; o HUD mostra `tela: travada`. Se mostrar `indisponível`, use a rotação automática como abaixo.
- **iPhone (Safari):** a web não pode travar a orientação. Vire o aparelho em paisagem e depois ative o **Bloqueio de Rotação** na Central de Controle. Num iPhone esse bloqueio só segura o retrato; se o jogo voltar para retrato, deixe a rotação ligada e incline menos (a direção máxima chega com 30°, longe dos ~45° em que o sistema gira).
- **Android sem tela cheia:** desligue a **Rotação automática** nas configurações rápidas; com o aparelho deitado, toque no ícone de girar que aparece no canto da barra de navegação para fixar em paisagem.

## Trocar a versão do Godot
1. Escreva um ADR (ADR-03 exige).
2. Atualize `GODOT_VERSION` no workflow e `config/features` em `game/project.godot`.
3. A chave do cache muda sozinha com a versão.
