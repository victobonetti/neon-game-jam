# ADR-172 — Paredes de subir (protótipo)

| Campo | Valor |
|---|---|
| **Status** | Aceito como protótipo; revisto pelo ADR-173 (velocidade mínima, salto no freio e sinalização) |
| **Data** | 2026-12-26 |
| **Estende** | ADR-16 (parede inclinada), ADR-76 (online), ADR-164 (LINHA ZERO), ADR-166 (traçado) |

## 1. Contexto
O responsável pediu que a alta velocidade deixasse andar pelas paredes, em determinados pontos, como no Rocket League. Pediu poucos trechos e um protótipo. Uma mecânica que vira a gravidade já tinha sido tirada do Antípoda por não ser boa de jogar; esta não tira o controle de ninguém, porque só sobe quem vira para a parede.

## 2. Decisão
- **Onde.** Anel: três trechos da borda de fora, longe das pontes. LINHA ZERO: dois trechos do muro de fora, entre um portão do trem e o outro. Os demais mapas e o treino não têm.
- **Geometria.** `x` continua além da borda e vira distância parede acima. O piso curva até ficar em pé (`RingTrack.walls`, `wall_from`, `wall_radius`) e a parede cresce e some aos poucos nas pontas, sem degrau. O painel desenhado sai da mesma conta.
- **Subir.** É só virar para ela. Abaixo de 28 m/s (100 km/h) o pneu não segura e a moto escorrega de volta, com aviso.
- **Sair.** No fim do trecho a própria parede devolve a moto à pista. O freio, lá em cima, é o salto: a moto larga da parede e cai sobre a pista com o embalo, acompanhando a curva. Esse pouso não machuca.
- **Lutar.** Na parede, "para cima" é a normal dela: mira, golpes, nomes e tiros dos rivais seguem a moto. Foguetes, granadas e o disco batem no painel ou correm por ele.
- **Motivo para subir.** Em 60% das vezes em que a esfera de boost nasce num desses trechos, ela fica no alto.
- **Rivais.** Sobem por conta própria em metade das passagens e vão atrás do alvo que estiver lá, se tiverem velocidade e o encontro não estiver em cima. Blindado e Antípoda não sobem.
- **Câmera.** Acompanha 85% da inclinação da parede, com um pequeno atraso.
- **Online.** O servidor aceita `x` até o alto da parede daquele ponto. A foto da moto não muda de formato, mas a regra muda: protocolo 29.

## 3. Consequências
- Uma malha a mais por mapa. No Anel, o público e a grade somem onde a parede passa.
- Quem está na parede e quem está no meio da pista não se alcançam com arma branca. Por isso os trechos são curtos.
- Falta testar com gente: enjoo da câmera, celular e se o trecho aparece vezes o bastante numa luta.

## 4. Como desfazer
Esvaziar `walls` em `RingTrack.with_walls()` e em `MetroTrack._init()`: tudo volta ao que era.
