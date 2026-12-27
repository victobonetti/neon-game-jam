# ADR-178 — O drone aparece para quem ele persegue

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-27 |
| **Complementa** | ADR-142 (drone caçador), ADR-148 (drone minimalista) |

## 1. Contexto
O responsável pediu drones mais visíveis para quem é atacado conseguir derrubar. Eles tinham poucos pixels, eram escuros e passavam metade da volta fora da tela, sem aviso.

## 2. Decisão
Só na tela de quem o drone persegue:

- **Maior:** 1,6 vez o tamanho. A área que a bala pega já era maior que o desenho e não mudou.
- **Clarão vermelho** atrás dele, que recorta o casco em qualquer mapa.
- **Quatro cantos** em volta, do tamanho da área que a bala pega (`Gadgets.HIT_SIZE`). Piscam em branco no acerto.
- **Seta na borda** quando ele está fora da tela.
- Zumbido um pouco mais alto.

Sem texto na tela. Para os outros jogadores o drone continua minimalista.

## 3. Consequências
- Nenhuma regra mudou: dano, vida, bateria e órbita são os mesmos, e o protocolo continua 31.
- Na prática o drone fica mais fraco, porque cai mais. Se cair demais, o ajuste é na vida dele.
