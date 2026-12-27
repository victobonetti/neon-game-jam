# ADR-175 — A moto segue reto; acompanhar a pista é opção

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-27 |
| **Revê** | ADR-125 (direção fluida), ADR-166 (`BEND_SHARE`) |

## 1. Contexto
Jogadores reclamaram que a moto "cola" na pista. A simulação anda em coordenadas da pista: rumo zero significa "ao longo da curva". Sem mexer no guidão, a moto fazia a curva sozinha e ainda se realinhava. O responsável pediu a correção e que ela fique configurável, porque pode voltar atrás.

## 2. Decisão
`BikeSim.follow` diz quanto a moto acompanha a pista sozinha. A escolha fica em CONFIGURAÇÕES > CURVA DA PISTA, guardada no aparelho:

| Opção | `follow` | Solta |
|---|---|---|
| LIVRE (padrão) | 0 | segue reto no mundo, sem se realinhar |
| COM AJUDA | 0,5 | faz metade da curva |
| AUTOMÁTICA | 1 | como antes |

- **Virar para dentro não custa mais.** A curva da pista é descontada conforme o guidão, então ele rende o mesmo que rendia. Sem isso, a 200 km/h quase não sobrava direção no Anel.
- **Parede de subir.** Num cilindro em pé, o caminho reto dá a volta nele. A curva é descontada pelo cosseno da inclinação.
- Os rivais, os bots e o servidor continuam com `follow` 1.

## 3. Consequências
- Quem não vira raspa no muro de fora. Num piloto simulado que vira, a volta fica igual à de antes em quatro mapas; na LINHA ZERO ele raspa um pouco mais.
- Voltar atrás é trocar o padrão em `ViewMode.curve`.
