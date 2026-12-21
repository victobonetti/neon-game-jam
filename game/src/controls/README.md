# controls

Leitura de comandos do jogador: teclado, gamepad, toque e inclinação do aparelho (ADR-07 e ADR-18).
Converte tudo num *intent* único (`throttle`, `brake`, `steer`, `aim`) para os controladores (ADR-12 e ADR-21).

- `tilt_steering.gd`: matemática pura de inclinação → direção (testada em `tests/controls/`).
- `tilt_reader.gd`: lê a inclinação (Godot ou `devicemotion` do navegador), com calibração e inversão.
- `touch_controls.gd`: controles na tela (ADR-28, refeitos no ADR-56): volante flutuante no polegar esquerdo (para os lados vira; para cima e para baixo escolhe a altura da lança, ADR-31); a moto acelera sozinha; o polegar direito luta por gestos (toque = estocada/tiro, segurar = lança baixada/fogo, deslizar para cima = aparar); coluna da direita com botões de arma, câmera lenta (ADR-29) e freio pequeno.
- `mobile_mode.gd`: liga o modo celular (ADR-56) num aparelho de toque ou no primeiro toque; teclado e mouse preso desligam. Escala da interface.
- `player_input.gd`: junta teclado, gamepad, toque e inclinação (opcional) num `BikeIntent`. Modo mouse (ADR-34): clicar prende o cursor; o mouse olha, o clique esquerdo baixa a lança ou estoca, o direito acende a aura; Esc solta.
- `spike/`: **descartável**. Teste de sensor no navegador do M1 (plano de implementação). Sai assim que o resultado for registrado no ADR-18.
