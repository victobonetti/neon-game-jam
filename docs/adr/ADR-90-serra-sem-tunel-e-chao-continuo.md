# ADR-90 — Serra: chão contínuo no platô e grampo norte sem túnel

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-23 |
| **Revisa** | ADR-62 (platô e fenda), ADR-50 e ADR-87 (túnel do grampo norte) |

## 1. Contexto
Relato: "O chão está meio bugado na segunda pista (na parte central, com eventuais teletransportes)" e "devemos remover o túnel, pois sempre que um player vai pelo meio com alta velocidade, bate na parede".

Um simulador solto pelo mapa (60 corridas de 40 s) mediu cerca de 470 saltos de posição ou rumo e 157 viradas bruscas do piso. As causas:
- a emenda entre platô e pista era curta (6 m): a velocidade a moto decolava nela, e o pouso reposicionava e realinhava a moto;
- voltar à pista cortava o rumo para o limite antigo, de antes da direção livre (ADR-72);
- no ar, o nariz seguia a velocidade na hora: quicar numa parede virava a moto 180°;
- a mureta corrigia a posição de uma vez, até para quem já tinha passado por cima dela;
- a altura da crista caía a zero dentro da fenda, então o piso "virava" a um palmo da beirada.

## 2. Decisão
**Chão.** A emenda passa a 14 m, as ondulações caem à metade e a moto só decola na fenda (ou por explosão). Posição, rumo e deriva passam intactos entre pista, platô e ar. A mureta empurra aos poucos.

**Fenda.** Fica mais estreita (6 a 9 m) e o salto fica confiável: chegando com 12 m/s ou mais, a crista dá o impulso que falta para cruzar. Abaixo disso ainda cai. Quem cai volta no trecho de pista mais perto da queda, não em onde saiu dela.

**Ritmo.** A neve deixa andar a 38 m/s (era 32) e a moto vira mais em velocidade.

**Túnel.** Sai. O grampo norte vira curva aberta, como a do sul: do platô se entra nela em qualquer ponto. No lugar da pedra, a vila continua em volta da curva, com público, arquibancadas, lojas e um telão no fundo.

## 3. Consequências
- Mureta na borda de dentro, só na boca da fenda.
- Um teste anda solto pelo mapa e falha se a moto saltar de lugar ou girar de uma vez.
- O protocolo online passa para a versão 5: recarregar a página.
