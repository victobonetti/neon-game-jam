# ADR-185 — Turbo no botão da esquiva e câmera solta no sandbox

| Campo | Valor |
|---|---|
| **Status** | Aceito; a câmera solta é um teste, só no sandbox |
| **Data** | 2026-12-28 |
| **Altera** | ADR-182 e ADR-184 (o botão da esquiva) |

## 1. Contexto
Dois pedidos do responsável: segurar o espaço deve gastar a carga aos poucos, em vez de tudo de uma vez como na esquiva; e uma opção, só no sandbox, em que o mouse vira só câmera e a moto não gira para onde se atira.

## 2. Decisão
**Turbo.** O mesmo botão faz as duas coisas. Soltou em menos de 0,16 s, é a esquiva; continuou segurando, é o turbo. A esquiva passa a sair ao soltar o botão, porque antes disso não dá para saber qual das duas é. O turbo dá +38% de máxima (metade no platô da Serra) e pega velocidade 1,6 vez mais rápido, para o lado do WASD ou para a frente. Carga cheia dura 1,8 s; precisa de 15% para ligar, e quem a esgota tem de soltar o botão. Não deixa ninguém intocável, e a esquiva continua pedindo carga cheia. Vale em todos os modos e no toque. Rivais e bots não usam.

**Câmera solta.** `BikeSim.free_hull`: o casco segue só o WASD, relativo à câmera, com a mesma velocidade para todo lado; parado, fica como está. Ao atacar, quem vira é o piloto: até 97° repartidos entre bacia, cintura e peito, com as pernas no banco, e o braço da arma completa o resto. O que ele segura gira junto com o peito, então o braço nunca se torce. Fora do ataque ele pilota de frente. Liga pela tecla C ou por um botão na tela do sandbox, e fica ligada enquanto o jogo está aberto.

## 3. Consequências
- A esquiva sai alguns centésimos de segundo depois, o tempo de soltar o botão.
- Com arma de perto e a câmera solta, o golpe vale para onde se mira, mas o desenho para em 97°.
- Para levar a câmera solta aos outros modos faltam a primeira pessoa e a foto da rede, que hoje não leva a virada do corpo.
