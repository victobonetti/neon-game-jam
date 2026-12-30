# ADR-189 — A moto escolhida antes da partida

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-30 |
| **Altera** | ADR-97 e ADR-140 (o que se escolhe antes de jogar), ADR-188 (os chassis viram escolha) |

## 1. Contexto
A ADR-188 deixou três chassis prontos, mas quem jogava sozinho só pilotava a LEÃO e, no online, o modelo vinha do lugar na sala. O responsável pediu para escolher a moto antes de cada partida, com atributos levemente diferentes de velocidade, vida, aceleração etc.

## 2. Decisão
1. **Uma tela a mais, ESCOLHA SUA MOTO**, entre a classe e as armas, no roguelike, no online e no sandbox. O tutorial continua com a LEÃO. No roguelike a moto vale a corrida inteira e fica guardada com ela.
2. **LEÃO é a moto de antes, sem mudar um número.** As outras ganham num ponto e pagam em outro:

| | LEÃO | ESTRELA | JAVALI |
|---|---|---|---|
| Velocidade máxima | 209 km/h | +7% | −6% |
| Aceleração | — | −7% | +12% |
| Duração do turbo | 1,8 s | +25% | — |
| Recarga da esquiva | 3 s | — | +20% (pior) |
| Vida da moto | — | −10% | +20% |
| Vida do piloto | — | −5% | +5% |

3. **Os números moram em `BikeCatalog`** e multiplicam os do modo, antes das melhorias: a vida de partida é 120 no roguelike e 180 no online.
4. **A recomendada da classe vem primeiro, em destaque:** TEMPO com LEÃO, FANTASMA com ESTRELA, PULSO com JAVALI. A última escolha leva uma etiqueta.
5. **No online quem manda é o servidor:** a escolha viaja com a classe, o que não existe vira LEÃO, e todos veem o modelo certo na cor do lugar. Os bots sorteiam a deles. No fim da partida dá para trocar antes da revanche. O protocolo passa a 35.
6. **Os rivais do roguelike não mudam:** o modelo deles é só aparência, para não mexer na dificuldade.

## 3. Consequências
- Equilíbrio medido com bots em duelo, mesma classe e kit dos dois lados: LEÃO × ESTRELA 165 a 164 rounds, LEÃO × JAVALI 88 a 86, ESTRELA × JAVALI 74 a 84. Os bots não usam o turbo, então a vantagem da ESTRELA com gente deve ser um pouco maior.
- Moto nova = uma linha no `BikeCatalog` e um chassi.
- A carta e o palco em 3D são os das armas, com o que muda separado (`BikeCard`, `BikeShowcase`).
