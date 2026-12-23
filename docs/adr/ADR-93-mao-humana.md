# ADR-93 — Mão direita humana

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-23 |
| **Revisa** | ADR-86 §2.1 e §2.3 (mão direita e recargas) |
| **Relacionados** | ADR-49 (corpo), ADR-91 (escopeta), ADR-92 (NUKE) |

## 1. Contexto
O responsável pelo projeto achou a mão direita parecida com a de um robô: pequenas formas juntadas. Nas recargas ela ficava estranha às vezes. O braço esquerdo é de armadura e pode ser assim; o direito é de carne.

As causas:
- dedos feitos de tubos retos, com dobra dura entre um e outro; palma em caixa; polegar de duas juntas, curto e quase parado;
- couro brilhante como metal, com placa rígida nos nós;
- **o punho dobrava até 157° na recarga da escopeta** (medido); o de uma pessoa vai a uns 70°.

## 2. Decisão
**Escultura** (`tools/personagens/mao.py`):
- Nós em arco, cada dedo com o próprio comprimento e grossura, almofadas, rugas nas juntas, vincos, unhas, tendões e a pele entre o polegar e o indicador.
- Luva de couro preta **sem pontas**: bainha costurada, protetor macio nos nós, janela oval no dorso, tira do punho com botão. A arte original mostra a luva inteira; os dedos à mostra são a mudança, porque é a pele que faz a mão parecer de gente.
- Polegar de três juntas, que gira ao fechar e abraça o que segura.
- Os pesos dos ossos se espalham pela malha: a pele dobra, não quebra.

**Pele no material:** onde a textura marca metal e pano ao mesmo tempo, que não existe em outra peça, `character.gdshader` pinta pele: rosado nas juntas e nas pontas, unha clara, vincos quentes. Sem textura nem desenho a mais.

**Movimento** (`rider_arms_model.gd`):
- O punho tem limite para a frente, para trás e para os lados. O que passaria dele vira giro da mão em volta do objeto que ela segura, e o braço se ajeita. Vale para toda animação da mão direita, as de hoje e as próximas.
- Um osso novo liga a mão à manga: o punho dobra sem torcer e não aparece cortado.
- Na escopeta, a mão segura os cartuchos por cima, com o polegar do lado da base.

## 3. Medidas
- Dobra do punho nas poses fotografadas das cinco animações: de até 157° para no máximo 44°. Um teste segura o limite em 68° nas recargas de pistola, metralhadora e escopeta.
- Corpo da Ren: 38,7 mil triângulos, ainda numa malha só. A mão direita tem 10 mil.

## 4. Consequências
- As constantes do polegar existem em `mao.py` e na classe `Hand`; um teste compara as duas.
- Os outros personagens continuam com as mãos de antes: são vistos de longe.
