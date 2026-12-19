# controls

Leitura de comandos do jogador: teclado, gamepad, toque e inclinação do aparelho (ADR-07 e ADR-18).
Converte tudo num *intent* único (`throttle`, `brake`, `steer`) para os controladores (ADR-12 e ADR-21).

- `tilt_steering.gd`: matemática pura de inclinação → direção (testada em `tests/controls/`).
- `tilt_reader.gd`: lê a inclinação (Godot ou `devicemotion` do navegador), com calibração e inversão.
- `touch_pads.gd`: botões de toque de acelerar e frear (só em tela de toque).
- `player_input.gd`: junta teclado, gamepad, toque e inclinação num `BikeIntent`.
- `spike/`: **descartável**. Teste de sensor no navegador do M1 (plano de implementação). Sai assim que o resultado for registrado no ADR-18.
