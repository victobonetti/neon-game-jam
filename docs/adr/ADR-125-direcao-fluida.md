# ADR-125 — Direção fluida, sensibilidade e arrancada mais lenta

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-24 |
| **Revisa** | ADR-84 (guidão gradual), ADR-120 (pilotagem nova), ADR-122 (câmera de ombro), ADR-21 e ADR-82 (aceleração) |

## 1. Contexto
O responsável sente a moto "dura" e com baixa sensibilidade, e acha que ela acelera rápido demais. A medição mostrou as causas:
- o guidão andava num ritmo fixo e só pedia 45% da curva no começo do curso;
- o giro fácil de baixa velocidade sumia aos 28 m/s: dali para cima a direção endurecia de repente;
- a inclinação passava por dois filtros lentos em sequência, e o corpo da moto atrasava do comando;
- solta, a moto levava 1 s para endireitar.

## 2. Decisão
**Direção** (só a moto de quem joga; rivais ficam como estavam):
- O guidão persegue o comando: sai na hora e assenta macio. Soltar e trocar de lado são mais rápidos que entrar.
- Curva na máxima 0,475 → 0,8 rad/s, e o giro de baixa some aos poucos até 38 m/s.
- A moto deita junto com o comando. O nariz entra um pouco na curva e a câmera de ombro abre para fora: só desenho, sem mexer na mira.
- **DIREÇÃO** nas configurações: SUAVE (× 0,75), NORMAL e ÁGIL (× 1,35).

| Medida | Antes | Agora |
|---|---|---|
| Apontar 15° a 30 / 45 / 57 m/s | 0,48 / 0,60 / 0,74 s | 0,25 / 0,40 / 0,43 s |
| Endireitar depois de 0,4 s de curva a 57 m/s | 1,02 s | 0,62 s |
| Desvio de um toque de 0,1 s a 57 m/s | 0,23 m | 0,87 m |
| Trocar de lado a 57 m/s | 0,44 s | 0,49 s, partindo do dobro do ângulo |

**Aceleração** de todas as motos: 21 → 15 m/s². De 0 a 52 m/s (90% da máxima) passa de 4,0 para 5,6 s. A máxima não muda. Na saída da derrapada a fração de tração sobe de 28 para 40%, para ela não ficar mais lenta por causa disso.

## 3. Consequências
- A direção vale no online sem mexer no servidor. A aceleração dos chefes da caçada só muda com o deploy do Render.
- Números em `BikeStats` (`flow_*`, `acceleration`, `carve_nose`) e `ViewMode.AGILITY`.
