# ADR-154 — Duas escolhas por round (arma e geral) e ajuste das armas novas

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-25 |
| **Revisa** | ADR-141 (a troca virava qualquer assunto), ADR-142, ADR-149 (metade das cartas era do drone), ADR-152 |
| **Relacionados** | ADR-77, ADR-104 (regra CARTAS), ADR-138 (sem regra global de dano), ADR-140 (pesada no meio) |

## 1. Contexto
O responsável achou as armas novas fortes demais. A análise do PvP mostrou que o excesso vinha de empilhar cartas na
mesma arma. Ele propôs separar as rodadas em arma e gerais e, depois, dar mais de uma escolha por vez.

## 2. Decisão
**Online:** cada round dá uma carta de arma e uma geral (piloto, moto e skill). A de arma gira. Melhor de 5: primária,
secundária, escolha da pesada, pesada, livre. Na mão livre há uma carta de cada arma. Melhor de 3: primária, escolha da
pesada, livre. Melhor de 1: escolha da pesada.
- Uma arma tem no máximo 2 cartas por partida (4 com CARTAS EM DOBRO).
- A troca fica no assunto. Se a arma da vez não tem outra carta da mesma raridade, vem a de outra arma.
- A raridade de cada mão sai uma vez para todos. Antes, a 2ª escolha da abertura era sorteada por jogador.
- Tempo: 15 s por carta, 35 s no primeiro round.

**Roguelike:** uma por luta, arma e geral se alternando; vencido um chefe, as duas. Sem limite por arma.
**Caçada:** as duas por etapa vencida; repetir a etapa dá só a geral. PACTO e PILHAGEM sorteiam só gerais.

**Números**

| | Antes → agora |
|---|---|
| Granada: cegueira, volta | 4 s, 7 s → 2,5 s, 9 s |
| Voltar a enxergar | 3 s sem poder ser cegado; a segunda granada não estica |
| ANTIMATÉRIA: pede, aviso, aberta, alcance | 2 cartas, 1 s, 3 s, 24 m → 1 carta, 1,3 s, 2 s, 16 m |
| CANO DUPLO: segunda bala | dano cheio → metade |
| QUATRO CANOS: entre tiros | 0,12 s → 0,3 s |
| Drone: tempo de fogo | 8 s → 6 s |
| BATERIA EXTRA, CALIBRE | +3 s, +50% → +1,2 s, +30% |
| NÚCLEO DE GUERRA | +30% e +2 s → +25% e +1 s |
| DUPLA: dano de cada drone | 80% → 70% |
| ELO VITAL: cura por tiro | 1 → 0,5 |

A besta não mudou: é das que mais demoram para derrubar.

## 3. Consequências
- Simulado: reto na faixa, o buraco negro pega quem está a até 4 m do centro (a 6 m escapa). Virando 0,4 s depois do
  aviso, todos os casos testados escaparam.
- São 8 escolhas por jogador numa melhor de 5, contra 6. As cartas gerais de dano, como CANHÃO DE VIDRO, seguem iguais.
- Os números saem de contas e sorteios, não de partidas reais. `PvpWire.VERSION` = 21.
