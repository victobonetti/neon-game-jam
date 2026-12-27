# controls

Leitura de comandos do jogador: teclado, gamepad e toque (ADR-07 e ADR-28). A direção pela inclinação do aparelho foi removida (ADR-121).
Converte tudo num *intent* único (`throttle`, `brake`, `steer`, `aim`) para os controladores (ADR-12 e ADR-21).

- `screen_lock.gd`: tela cheia e paisagem travada no navegador do celular.
- `touch_controls.gd`: controles na tela (ADR-28, refeitos nos ADR-56 e 182): direcional flutuante de duas dimensões no polegar esquerdo; o polegar direito mira arrastando e ataca, apara, esquiva, trava a mira e usa a habilidade nos botões.
- `mobile_mode.gd`: liga o modo celular (ADR-56) num aparelho de toque ou no primeiro toque; teclado e mouse preso desligam. Escala da interface.
- `player_input.gd`: junta teclado, gamepad e toque num `BikeIntent`. Modo mouse (ADR-34): clicar prende o cursor; o mouse olha, o clique esquerdo baixa a lança ou estoca, o direito acende a aura; Esc solta.
