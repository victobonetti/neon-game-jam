# ADR-21 — Modelo de pilotagem cinemático em coordenadas do anel

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-19 |
| **Relacionados** | ADR-05, ADR-12, ADR-16, ADR-17, ADR-18, plano de implementação (M1) |

## 1. Contexto
O legado tem três modelos de pilotagem diferentes, cinemáticos, com centenas de constantes calibradas à mão e velocidades até 900 km/h. O projeto definitivo roda num **anel** (ADR-16), com **3 comandos** (ADR-18), até **5 motos** na web (ADR-16 R-07), e precisa de um encontro resolvido de forma **testável e determinística** (ADR-10, ADR-17).

## 2. Análise de requisitos
| ID | Tipo | Requisito | Prioridade |
|---|---|---|---|
| R-01 | Funcional | Pilotar com `throttle`, `brake` e `steer` (de −1 a 1) | Must |
| R-02 | Funcional | Correr nos dois sentidos do anel e dar meia-volta (freio forte + direção toda) | Must |
| R-03 | Funcional | Parede externa inclinada: subir guarda velocidade, descer dá impulso | Must |
| R-04 | Não funcional | **Um único modelo** para jogador, bots e testes (ADR-12) | Must |
| R-05 | Não funcional | Determinístico e testável sem renderização | Must |
| R-06 | Não funcional | Barato o bastante para 5 motos na web single-thread | Must |
| R-07 | Não funcional | "Peso" e sensação de velocidade (aceleração, frenagem e inclinação legíveis), sem simulação realista | Should |
| R-08 | Funcional | Facilita calcular distância lateral, lado e alinhamento no encontro (ADR-17) | Must |

## 3. Opções consideradas
- **A. Corpo rígido (Jolt) com forças de roda:** realista e emergente, mas difícil de calibrar, não determinístico entre plataformas e caro. Moto em corpo rígido exige estabilização artificial.
- **B. Cinemático livre no plano (x, z):** simples, mas encontros e "ficar no anel" viram geometria em toda parte.
- **C. Cinemático em coordenadas do anel `(s, x)`:** a moto vive na superfície do anel.
  - `s` = distância percorrida ao longo da linha central (envolve o comprimento do anel);
  - `x` = posição lateral, do interior para o exterior; a parte externa sobe pela parede inclinada;
  - estado: `s`, `x`, velocidade escalar `v ≥ 0`, sentido `dir ∈ {+1, −1}`, ângulo de rumo relativo `heading` (pequeno, para trocar de faixa e para a meia-volta).

## 4. Decisão
**Opção C.**
- A simulação fica numa **classe pura** (sem nós), que recebe `intent` e `dt` e atualiza o estado. Uma cena `Bike` só converte `(s, x)` em transformação 3D via `RingTrack` e anima.
- **Parede inclinada:** a altura `h(x)` da faixa externa entra como energia (`v² ≈ v₀² − 2·g·Δh`, com fator de jogo). Descer converte altura em velocidade.
- **Meia-volta:** freio forte + direção toda acima de uma velocidade mínima gira o `heading` 180° numa derrapagem curta e inverte `dir`.
- **Escala inicial:** velocidade máxima entre 200 e 250 km/h, raio do anel entre 80 e 120 m. São valores **de calibração** em `bike_stats.tres`/`ring_track`, sem mudar a decisão.
- **Física Jolt** só para queda e ragdoll (ADR-05); o encontro é resolvido pelo `encounter_resolver` (ADR-17) com o estado `(s, x)` dos dois pilotos.
- Integração em `_physics_process` a 120 Hz (ADR-05). A câmera e o visual são interpolados em `_process`.

## 5. Consequências
- **Positivas:** testes simples ("dá a volta", "inverte o sentido", "parede devolve velocidade"); encontros triviais de calcular (`Δs` e `Δx`); custo mínimo por moto.
- **Negativas:** sem física emergente (saltos, colisões complexas). Colisões entre motos são **regras** (empurrão lateral, dano à moto), não física.
- **Risco:** sensação "sobre trilhos". **Mitigação:** inércia lateral, inclinação visual proporcional à curva, derrapagem, tremor e FOV (catálogo A1 a A5).

## 6. Como verificar
Testes do M1: aceleração e frenagem atingem os alvos de `bike_stats`, `s` envolve o comprimento, a meia-volta inverte `dir`, a parede converte altura em velocidade, e o mesmo `intent` + seed produz o mesmo estado.

## 7. Quando revisitar
Se o playtest do M1 apontar que a pilotagem parece trilho, ou se a arena deixar de ser um anel.

## 8. Revisões
- **2026-12-19 — direção e inclinação dependentes da velocidade.** No playtest em celular, virar ficou brusco: o rumo mudava até 34° em qualquer velocidade e a inclinação seguia o celular na hora. Foram adotadas as curvas do legado (`freios.gd`: `control`, `bank_max`, `yaw_rate`; `arena.gd::dynamics`), adaptadas para m/s e para o anel, com `pace` = velocidade / máxima:
  - **guidão com tempo de resposta:** o guidão (`steering`) persegue o intent a 9,8/s parado e 2,65/s na máxima (curva em √pace); volta a 6/s ao soltar;
  - **taxa de curva:** limitada pela geometria em baixa (`v·tan 35° / entre-eixos 2,12 m`) e por 1,63 → 0,3 rad/s com a velocidade (curva em pace^0,52);
  - **rumo máximo:** 0,6 rad devagar → 0,18 rad na máxima (deriva lateral de ~11 m/s); ao soltar, volta ao rumo do anel de forma exponencial;
  - **inclinação:** alvo = guidão × inclinação máxima da velocidade (quase zero parada, 40° na máxima, curva em pace^0,68), seguida de forma exponencial (12,5/s devagar, 6/s na máxima). O visual tem mais uma suavização de 10/s.
  - Números em `bike_stats.gd`; testes em `tests/vehicle/test_bike_sim.gd` (inclinação cresce com a velocidade, guidão suave em alta, curva mais fechada devagar, volta ao rumo ao soltar).
- **2026-12-19 — o muro limita a inclinação.** No playtest, inclinada contra o muro interno, a cabeça do piloto (e a câmera) atravessava a parede: o muro parava a moto, mas não o corpo. Agora a simulação calcula onde fica o capacete (`head_height` 1,35 m, inclinação da moto + da parede) e não deixa ele chegar a menos de `head_margin` (0,3 m) do muro: perto dele, a moto só inclina o que cabe e é empurrada de volta para a vertical, como faria uma parede de verdade. Teste: `test_rider_head_never_goes_through_the_walls`.
