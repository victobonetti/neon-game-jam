# mobility

NOVA MOBILIDADE TEST (ADR-179): campo de provas da moto, aberto pelo menu. **Separado do jogo**: não usa a `BikeSim`, a sessão, as cartas nem a rede, e nada do jogo usa esta pasta (há teste para isso).

- `mobility_tune.gd`: os números, os três perfis (ATUAL, PESADA, VÉSPERA) e o código de compartilhar.
- `mobility_sim.gd`: a conta da moto, sem tela. Nariz e trajetória são separados.
- `mobility_trials.gd`: os testes do guia, rodados na conta.
- `mobility_field.gd`, `mobility_test.gd`: o cenário e a cena (câmera, comandos, som, desenho).
- `mobility_hud.gd`, `mobility_panel.gd`, `mobility_touch.gd`: a tela, os ajustes e o celular.
