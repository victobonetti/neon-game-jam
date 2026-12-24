# ADR-110: pose inspirada em Akira, pano sem gomos e braço que vai com a arma

Status: aceita. Completa as ADR-86, 95 e 106. Só visual: dano, alcance e tempo dos golpes não mudam.

## Contexto

Em terceira pessoa, de perfil, o piloto parecia torto: a lombar quebrava, a barriga fazia um degrau e os ombros
caíam. As mangas eram uma onda repetida (anéis iguais). E as armas giravam sozinhas: a mão ficava parada perto do
guidão enquanto só a arma virava para o alvo, ou só a lâmina rodava no golpe.

## Decisão

- **Pose:** a coluna é um arco só, da bacia à nuca, deitada para a frente. Bacia mais atrás, cintura mais fina, ombros
  mais largos e à frente. No cavalo de pau, a perna de dentro sai esticada. Vale para todos os pilotos e chefes.
- **Pano (`drape`, em `sdf.py`):** cada dobra é desenhada uma a uma, com lugar, inclinação, largura e altura próprios.
  Leque no cotovelo, pregas de tensão no braço, sobra em cima do punho. Nada se repete. Vale também para a manga da
  primeira pessoa.
- **Mira:** a mão gira em volta do ombro na direção do alvo (`RiderBody.aim_hand`, `HeldArms.aimed` e
  `RiderArmsModel.aim_hand`), com um esticado por arma. O coice sobe pelo braço.
- **Golpe vertical:** a mão dá a volta com a lâmina (`SwordState.hand_at`), um pouco à frente dela no corte. O cotovelo
  aponta para fora (`SwordState.elbow`), para nunca virar do avesso. Na primeira pessoa a volta é puxada para a frente,
  senão sairia da tela.
- **Tronco:** acompanha a mão: ombro à frente quando ela vai à frente, peito aberto quando ela sobe.

## Consequências

- As medidas de descanso estão em dois lugares: `receitas.py` (`seated`) e `rider_body.gd`. Mudou uma, muda a outra e
  roda `forjar.py`, um personagem por vez (dois juntos estouram 16 GB).
- Mesmo número de triângulos e de ossos de antes, a menos de 3%.
- Em terceira pessoa, o tiro do jogador sai da boca da arma, agora mais alta. O ponto mirado é o mesmo.
