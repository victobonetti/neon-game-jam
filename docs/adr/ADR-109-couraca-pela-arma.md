# ADR-109 — Couraça pela arma na mão, tiros que perdem força e bazuca abaixo da nuke

| Campo | Valor |
|---|---|
| **Status** | Aceito (números pelo ADR-124) |
| **Data** | 2026-12-24 |
| **Revisa** | ADR-98 (dano das armas de fogo), ADR-59 (bazuca), ADR-92 (nuke) |

## 1. Contexto
O responsável pelo projeto relatou, no PvP e na história, que as armas a distância causam dano demais e não expõem quem atira, e que a bazuca está forte demais perto da nuke. A ideia da armadura conforme a arma empunhada é dele. Medido: numa passagem de frente a metralhadora tirava 63 e a escopeta 50 sem chegar perto; a espada girando tira 34 e exige passar colado. Um foguete em cheio fazia 88 no piloto e 109 na moto: derrubava qualquer um inteiro, com caixa nova a cada 8 s.

## 2. Decisão
**Couraça (`Armor`), para todos: jogador, rivais e online**

| Na mão | Bala | Escopeta | Foguete | Golpe |
|---|---|---|---|---|
| Primária | −40% | −20% | −25% | igual |
| Secundária | igual | igual | igual | igual |
| Pesada | +20% | +20% | +20% | +20% |

- Fecha em 0,7 s com a primária na mão e cai na hora em que ela sai: trocar no susto não salva.
- A nuke fura a couraça. Fogo e choque entre motos não mudam.
- A placa própria do Aríete quase não soma com ela (−10% no máximo), e o Blindado não tem.
- Na tela: escudo que enche em cima da lista de armas, ou rachado com a pesada. As cartas de arma também dizem.

**Distância.** Pistola e metralhadora têm dano cheio até 25 m e caem até 40% a 90 m. A escopeta já caía.

**Armas**

| | Antes | Agora |
|---|---|---|
| Metralhadora, por bala | 7 | 5,9 |
| Bazuca em cheio (piloto / moto) | 88 / 109 | 60 / 70 |
| Bazuca, raio | 10 m | 8 m |
| Caixas de munição pesada | 8 s | 11 s |
| Nuke no centro (piloto / moto) | 95 / 110 | 125 / 140 |

Dois foguetes em cheio derrubam alguém inteiro, um não. A nuke derruba quem estiver a até uns 5 m do centro. As explosões de melhorias da lança e da FÊNIX usavam a base da bazuca e foram compensadas para ficar iguais.

## 3. Medição
Dano por passagem de frente (piloto + moto), 80 passagens por caso, com erro humano de mira de até 3°:

| Arma | Antes | Contra primária | Contra secundária | Contra pesada |
|---|---|---|---|---|
| Pistola | 41 | 18 | 31 | 38 |
| Metralhadora | 63 | 25 | 42 | 50 |
| Escopeta | 50 | 40 | 50 | 60 |

## 4. Consequências
- A simulação não mede perseguição nem erro de rede: falta gente jogando.
- Na história os rivais de lança e espada também têm couraça, então jogar só de tiro ficou mais lento.
- O servidor decide o dano online: vale depois do deploy dele.
