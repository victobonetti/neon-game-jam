# ADR-102 — O bastonete quebrado se refaz, com barra

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-23 |
| **Revisa** | ADR-27 (escudeiros), ADR-73 (HASTE RESERVA) |

## 1. Contexto
O responsável pelo projeto pediu uma barra de energia que mostre quando o bastonete quebrado vai se regenerar. Só que ele não se regenerava: sem a melhoria HASTE RESERVA, era preciso passar rente a um escudeiro, e nada na tela dizia isso.

## 2. Decisão
- **Ele volta sozinho em 10 s**, para jogador e rivais. Com HASTE RESERVA, em 3 s. O escudeiro continua valendo como atalho: devolve na hora.
- **A barra.** Com o bastonete quebrado na mão, dez gomos embaixo da mira enchem até ele voltar, com os segundos ao lado. Com outra arma na mão, a linha dele na barra de armas mostra o mesmo.

## 3. Consequências
- A regra nova roda no servidor: o online precisa de um deploy do Render. O protocolo não muda. Até lá as partidas funcionam, mas a barra enche e o bastonete só volta no escudeiro ou com HASTE RESERVA.
