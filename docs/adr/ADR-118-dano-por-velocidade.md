# ADR-118 — Golpe em alta velocidade bate mais forte

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-24 |
| **Revisa** | ADR-63, ADR-89, ADR-106 (dano da espada, do bastão e do machado) |

## 1. Contexto
O responsável pelo projeto pediu dano adicional por velocidade nas armas manuais. Só o bastonete tinha: 26 no peito parado, até 54 na velocidade máxima. Espada, bastão e machado batiam igual a qualquer velocidade.

## 2. Decisão
- Conta a **velocidade do choque**, não só a de quem ataca: de frente as duas somam; correndo lado a lado, quase nada; contra um rival parado, vale a sua.
- Até 40 m/s, o dano de sempre. Daí a 100 m/s cresce em linha reta até o bônus da arma, que vale para dano e empurrão, no golpe e no giro:

| Arma | Bônus máximo | Peito com carga cheia | Capacete com carga cheia |
|---|---|---|---|
| Espada | +30% | 55 → 71 | 70 → 91 |
| Machado | +35% | 57 → 77 | 83 → 112 |
| Bastão | +40% | 62 → 87 | 81 → 113 |

- O **bastonete não muda**: a conta dele já mais que dobra o dano.
- Os **bots recebem metade** do bônus, para a campanha não ficar mais difícil na mesma medida. O Antípoda não recebe: os números dele já foram feitos para a corrida.
- Quem luta vê: "VELOCIDADE +N%" aparece junto do dano, no centro da tela (o rival já passou para trás), com mais faísca e mais tranco. A ficha da arma mostra o bônus máximo.

## 3. Consequências
- Acelerar antes do encontro passa a valer para toda arma de golpe; frear para acertar melhor custa dano.
- Online o dano é do servidor: precisa de deploy manual no Render. Antes dele, a tela pode mostrar o bônus sem o servidor aplicá-lo.
- Números em `WeaponStats.TABLE` (`sword_impact_bonus`) e `JoustRules` (`impact_speed`, `impact_rival_share`).
