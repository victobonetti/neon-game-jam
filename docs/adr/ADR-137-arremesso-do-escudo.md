# ADR-137 — Arremesso do escudo

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-24 |
| **Revisa** | ADR-136 (comandos do escudo), ADR-130 (gesto de aparar no celular), ADR-76 (rede: versão 11) |

## 1. Contexto
O responsável pediu para arremessar o escudo "tipo Capitão América": longo alcance, ricochete nas paredes e volta no fim. Pediu também para trocar os comandos: guarda é defesa, ataque é ataque.

## 2. Decisão
**Comandos.** Aparar segura o escudo aberto; atacar arremessa, uma vez por aperto. No celular, toque arremessa; deslizar para cima e manter o dedo na tela deixa o escudo aberto (só com esta arma).

**Voo.** 88 m/s, rente à pista, seguindo o relevo. Vai até 130 m ou 3 ricochetes, em muros e rivais, e volta para a mão. Depois de um ricochete procura outro rival a até 38 m. No platô da Serra não há muro: ele segue até virar. Passou de 6 s, reaparece na mão.

**Mira.** Com mouse, o centro da tela; sem, a frente da moto. Quem joga tem um ímã de 22°, que mira onde o rival vai estar, seguindo a curva.

**Dano.** 24 no piloto e 14 na moto, vezes a força do escudo na hora; metade na volta. Quem acabou de levar não leva de novo quando o disco vira.

**Custo.** 30% da reserva, e precisa de 35%. Enquanto voa não há defesa, batida nem recarga; na mão, 0,35 s até o próximo.

**Defesa do outro.** Aparar ou um escudo de choque aberto manda o disco de volta na hora.

**Melhorias:** DISCO AFIADO (prata: +30% de dano, 25% mais rápido); TABELA (ouro: 3 ricochetes e 90 m a mais, 25% de dano a mais por ricochete).

## 3. Consequências
- Online, quem fere é o servidor; o disco de cada tela é só desenho.
- `PvpWire.VERSION` passou a 11.
- A arma ficou forte também de longe. O contrapeso é ficar sem defesa durante o voo; os números estão em `WeaponStats`.
