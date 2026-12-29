# ADR-188 — A Véspera, a moto esculpida no Blender

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-29 |
| **Altera** | ADR-186 (a forma dos três chassis), ADR-187 (painel e punhos) |

## 1. Contexto

Um amigo do time esculpiu uma moto voadora no Blender, com um addon próprio (a Véspera), e mandou o arquivo: 36 objetos separados, esqueleto,
sete animações e texturas. A forma é melhor que a que o jogo montava por código. As animações dele são clipes fechados
(turbo, freio, dano), enquanto as nossas peças respondem à física: molas, tranco, batente, dano que se acumula.

O pacote traz **uma** moto, a do bico. As outras duas da foto (azul e laranja) não vieram.

## 2. Decisão

1. **A malha é dele, o movimento é o nosso.** `tools/motos/vespera.py` abre o `.blend`, dá a cada objeto uma das 32 peças do
   `BikeRig` e guarda tudo em `src/vehicle/models/vespera.res`. Tocar os clipes prontos perderia a reação à física e pediria
   esqueleto e 36 desenhos por moto; assim ela continua sendo uma malha só. Os clipes serviram de medida para os ângulos.
2. **Partes inteiras viram partes que abrem.** O conversor corta o tanque ao meio (abre como capô), a tampa do bico em três (guelras
   do freio e pálpebra), o queixo por baixo do farol e a tampa da rabeta (freio de ar). Os cortes saem fechados.
3. **Complementos por baixo:** brasa sob o tanque e os painéis, radiador, pós-queimador, retrofoguetes e o néon da quilha.
4. **Um corpo, três chassis.** O 01 é a Véspera como veio. O 03 e o 04 usam o corpo dela com as cabeças que já tinham, um motor
   grande ou três canos por lado, como na foto. Se vierem os outros dois arquivos, o mesmo conversor os lê.
5. **Quebra maior:** sete peças caem conforme o dano (eram cinco), com as duas placas laterais que o clipe de dano dele ejeta. A
   tinta risca, descasca e queima aos poucos, e a brasa aparece onde faltar chapa.
6. **O painel dele funciona:** o "120" pintado virou velocímetro de verdade, com régua de giro, ao lado das barras de vida.
7. **Cor e matéria são do jogo:** o quadrado do atlas em que a face está diz a matéria; a cor é a da equipe. As texturas dele não
   entram no jogo.

## 3. Consequências

- Guidão, tanque e para-brisa foram baixados no conversor até as mãos e os olhos do piloto; as mãos subiram 7 cm.
- Uma moto tem de 14,8 a 16,5 mil triângulos, com versões leves geradas para longe.
- Mudar a forma é mudar o `.blend` e rodar o conversor (3 s), não editar o jogo.
- O `.blend` original não fica no repositório.
