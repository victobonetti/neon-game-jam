# ADR-122 — Câmera de ombro e derrapagem com a traseira solta

| Campo | Valor |
|---|---|
| **Status** | Aceito; virou padrão e as opções antigas saíram (ADR-123): a seção 3 não vale mais |
| **Data** | 2026-12-24 |
| **Revisa** | ADR-95 (terceira pessoa), ADR-74 e ADR-82 (cavalo de pau), ADR-120 (pilotagem nova) |

## 1. Contexto
O responsável gostou da terceira pessoa da edição Véspera (ADR-120) e pediu a virada com derrapagem dela, mas achou-a lenta demais: "vamos chegar em um meio-termo". Na nossa, a meia-volta levava cerca de 0,95 s em qualquer velocidade, sem a traseira sair, e terminava sempre a 10 m/s. Na dela, só com freio e direção a volta não se completa: é preciso acelerar no meio, e o giro leva mais 0,64 s.

## 2. Decisão
**Câmera.** A terceira pessoa fica por cima do ombro direito, mais perto e baixa, com lente mais fechada (69° a 82°). Rente ao muro passa para o outro ombro e nunca atravessa a parede. Mirar continua voltando ao olho. A tecla V e o painel passam por três visões: 1ª pessoa, 3ª no ombro e 3ª no centro (a de antes).

**Derrapagem (pilotagem NOVA).**
- A traseira sai até 46° e o corpo aponta para dentro da curva antes de a moto virar. É só desenho: golpes e zonas de acerto não mudam. No online todos veem.
- Segurando freio e direção, a meia-volta se completa sozinha:

| Entrada | Clássica | Nova, segurando | Nova, com o toque no acelerador |
|---|---|---|---|
| 15 m/s | 0,88 s, sai a 10 | 1,02 s, sai a 10 | 0,80 s, sai a 10 |
| 25 m/s | 0,90 s, sai a 10 | 1,03 s, sai a 11 | 0,82 s, sai a 10 |
| 45 m/s | 1,02 s, sai a 10 | 1,20 s, sai a 20 | 0,82 s, sai a 20 |
| 58 m/s | 1,10 s, sai a 10 | 1,37 s, sai a 25 | 0,82 s, sai a 29 |

- **Toque no acelerador** no meio da derrapada: a moto completa a meia-volta e sai reta. Virar para o outro lado cancela. No celular a moto acelera sozinha, então vale só segurar.
- Atravessada na pista, o pneu patina e a moto anda menos no chão: a velocidade guardada não a joga no muro.
- A tração continua voltando aos poucos na saída (ADR-82).

## 3. Como voltar atrás
- PILOTAGEM: CLÁSSICA desliga a derrapagem nova inteira; VISÃO: 3ª PESSOA, CENTRO traz a câmera de antes.
- Números em `BikeStats` (`drift_*`, `flip_time`) e em `bike.gd` (`SHOULDER_*`).

## 4. Consequências
- Tudo é do aparelho de quem joga: vale no online sem mexer no servidor.
- Os rivais controlados pelo jogo continuam com a derrapagem clássica.
