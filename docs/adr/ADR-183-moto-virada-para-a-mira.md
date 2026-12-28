# ADR-183 — A moto fica virada para a mira

| Campo | Valor |
|---|---|
| **Status** | Substituído pelo ADR-184: a moto volta a virar, agora com o piloto junto |
| **Data** | 2026-12-27 |
| **Altera** | ADR-182 (o casco girava para o rumo do WASD) |

## 1. Contexto
O ADR-182 fez o casco apontar para onde a moto anda, a pedido do responsável. Jogando, o resultado ficou estranho, e o pedido foi reverter só isso.

## 2. Decisão
A moto aponta sempre para a mira, e WASD só desliza e a inclina. Vale para quem joga, rivais, bots, online, primeira pessoa e celular. Saíram o ângulo do casco, a torção das pernas e do tronco do piloto e o painel que virava por dentro. Esquiva, trava de mira, teclas e IA não mudam.

## 3. Consequências
- A área em que um golpe acerta volta a acompanhar a mira de quem é atingido, não o rumo dele.
- O fogo do pós-combustor sai por trás da mira, mesmo andando de lado.
- Protocolo online 33: a foto da moto ficou 4 bytes menor. É preciso recarregar a página.
