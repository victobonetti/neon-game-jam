# audio

Som do jogo.

- `music.gd`: autoload `Music` (ADR-36). Trilha em loop em todas as cenas, num bus próprio; a câmera lenta ligada pelo jogador deixa a música grave e abafada. Tecla M liga e desliga a música.
- `sfx.gd`: efeitos sonoros sintetizados em código (ADR-37): golpe, crítico, aparada, lança partindo, choque, moto caindo, corpo no chão, estocada, câmera lenta. Barramento `Sfx` a −18 dB, bem abaixo da música (ADR-40).
