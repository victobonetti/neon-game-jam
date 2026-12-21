# ADR-52: Salto da represa (rampa central da Serra)

| Campo | Valor |
|---|---|
| **Status** | Substituído pelo ADR-62 (desvio e represa saem; voo, pousos e modos da moto continuam) |
| **Data** | 2026-12-21 |
| **Revisa** | ADR-21 (a simulação da moto ganha modos fora da pista), ADR-50 (centro da Serra) |
| **Relacionados** | ADR-26 (queda), ADR-48 (boost), ADR-51 (fogo) |

## 1. Contexto
Pedido do responsável pelo projeto: na Serra, uma rampa no centro que permita pular e chegar ao outro lado. O pedido pedia também atenção à física e aos casos de exceção.

Até aqui a moto vivia só em coordenadas de pista (`s`, `x`). Um salto pede posição e velocidade livres no ar, pouso e falhas. Os casos de exceção levantados:
1. Rápido demais: a moto voaria por cima de tudo.
2. Devagar demais: a moto não alcança o outro lado.
3. Bater na beirada do outro lado.
4. Cair torto, ou cair em cima do parapeito.
5. Cair na água.
6. Entrar na contramão.
7. Ser eliminado dentro da água.
8. Interação com fogo, boost, colisões, queda do piloto e clima.
9. A IA usando o atalho.

## 2. Decisão

### 2.1 Geometria: um atalho pela represa
- O `SerraRamp` é uma **estrada elevada** (causeway) que atravessa a represa congelada no meio do estádio. Ela liga a reta da barragem à reta da encosta.
- Para entrar, a moto sai da **faixa interna** da reta. Há uma bifurcação que faz uma curva de raio 16 m.
- Seguem 44 m de estrada reta até o **rampão**: uma rampa de 4 m de subida, com borda a 1,2 m de altura.
- Depois da borda há um **vão de 12 m de água aberta**, bem no centro do mapa. Do outro lado, uma rampa de pouso espelhada, e a estrada desce até a outra reta.
- Funciona **nos dois sentidos**. Quem corre no sentido +1 entra pela barragem e sai na encosta. Quem corre no -1 entra pela encosta e sai na barragem.
- Entrar **na contramão** da bifurcação é impossível: a entrada só existe para a direção em que a moto está andando. Faixa externa nunca entra.

### 2.2 Física
A moto ganhou modos (`BikeSim.Mode`):

| Modo | O que é |
|---|---|
| `TRACK` | Como antes, em `s`/`x` |
| `ROUTE` | Na estrada elevada, em `u`/`w`. Guard-rails seguram a lateral, como as paredes, e a inclinação da rampa conta na energia |
| `AIR` | Posição e velocidade livres, gravidade de 9,8 m/s², sem controle de direção. O nariz segue a trajetória |
| `SUNK` | Na água |

- **Limite de velocidade na estrada: 32 m/s.** Quem entra mais rápido é freado (`scrub`, até 45 m/s²). Isso resolve o caso 1 e deixa o arco do salto previsível.
- **Velocidade mínima para cruzar: 19,5 m/s**, medida por simulação, não estimada. No teste, 18,5 m/s cai na água, e 20,5 m/s e 32 m/s cruzam.
- O ângulo de saída vem da inclinação da borda. O pouso é na rampa espelhada.

### 2.3 Pousos e falhas
| Caso | Condição | Resultado |
|---|---|---|
| Pouso limpo | Chega na superfície | Segue, só um tranco na câmera |
| Pouso duro | Impacto vertical > 8 m/s | Dano 6 na moto |
| Pega na beirada | 0,2–0,5 m abaixo da borda de pouso | Sobe "torto": 4 no piloto, 10 na moto, cambaleia |
| Bate na parede | Mais de 0,5 m abaixo da borda | Ricocheteia na parede da borda (10 na moto) e cai na água |
| Cai no parapeito | Passa por fora | Pouso torto |
| **Água** | Cai no vão | **10 no piloto, 30 na moto**. Afunda por 1,8 s e volta no fim da estrada a 6 m/s, cambaleando |

- Quem pula com boost não leva dano de pouso nem de água: o boost dá imortalidade (ADR-48). O piloto que já caiu da moto também não leva dano de pouso.
- **Eliminado dentro da água:** o rival não volta (`respawn = false`) e some depois de 1 s.
- **Quem está afundado** fica fora de colisões, de golpes de lança e do fogo. Também não pode ser alvo.
- **Fogo:** ninguém acende fogo no ar ou na água. Quem está no ar passa por cima das chamas, e a água apaga a queimadura (ADR-51).
- **Clima:** vento e gelo da Serra não agem fora da pista, e a aderência volta a 1.
- **Piloto caído** (`RiderTumble`) fora da pista rola sem projetar na pista.

### 2.4 Cenário e leitura
- Estrada com grade, rampas listradas de amarelo e preto, guard-rails vermelhos, pilares e paredes da borda em vermelho e branco descendo até a água. A borda tem luzes âmbar.
- O vão tem água escura e aberta, com placas de gelo quebrado em volta.
- Antes de cada bifurcação: uma linha tracejada amarela separando a faixa, setas no chão e uma placa amarela **"SALTO"** com seta. O meio-fio interno se abre nas entradas.
- Há sons para o salto (decolagem e pouso) e para a água (splash). As faíscas no pouso duro usam o `ImpactFx` do ADR-40.

### 2.5 IA
- Ao chegar a menos de 110 m de uma bifurcação, o rival decide uma vez se vai pegar o atalho. A chance base é 50%, e sobe se o alvo está longe.
- Quem decide pular e está acima da velocidade mínima vai para a faixa interna. Quem decide não pular se mantém fora da faixa da bifurcação nos últimos 60 m.
- Na estrada, o rival vai em aceleração total.

## 3. Alternativas descartadas
- **Rampa só cosmética, com teleporte:** não dá a sensação de salto e não tem como falhar.
- **Física rígida completa (RigidBody3D):** quebraria a simulação determinística do ADR-21 e os testes.
- **Salto sem limite de velocidade:** o arco ficaria imprevisível e a moto passaria por cima da rampa de pouso.
- **Vão sem água (chão sólido):** sem risco, o atalho seria sempre a melhor escolha.

## 4. Consequências
- A Serra ganha uma decisão de risco e recompensa: o atalho corta caminho e muda de reta, mas pede pelo menos 19,5 m/s e cobra caro na água.
- A moto agora tem modos. Qualquer sistema novo precisa checar `sim.is_off_track()`.
- Os testes estão em `tests/tracks/test_serra_ramp.gd`: geometria, ida e volta, os dois sentidos, faixa errada, velocidade mínima (abaixo e acima), splash, respawn e eliminado afundado.
