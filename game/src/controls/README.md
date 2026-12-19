# controls

Leitura de comandos do jogador: teclado, gamepad, toque e inclinação do aparelho (ADR-07 e ADR-18).
Converte tudo num *intent* único (`throttle`, `brake`, `steer`) para os controladores (ADR-12 e ADR-21).

- `tilt_steering.gd`: matemática pura de inclinação → direção (testada em `tests/controls/`).
- `spike/`: **descartável**. Teste de sensor no navegador do M1 (plano de implementação). Sai assim que o resultado for registrado no ADR-18.
