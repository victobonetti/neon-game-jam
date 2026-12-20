# ADR-50: Segundo mapa, A SERRA (estrada da barragem)

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-20 |
| **Revisa** | ADR-16 (o anel deixa de ser o único formato de arena), ADR-45 (mapa por luta) |
| **Relacionados** | ADR-15, ADR-21, ADR-30, ADR-35, ADR-48 |

## 1. Contexto
Pedido do responsável pelo projeto: criar outro mapa a partir das concept arts, para depois das 4 primeiras lutas. Ele não pode ser um anel e precisa ter peculiaridades próprias.

Concept arts usadas:
- `Legado/serra.webp`: estrada de barragem na montanha ao pôr do sol, com pinheiros nevados, galeria de aço vermelho, túnel de pedra em arco, mar de nuvens, casinha de controle, biruta e estandartes.
- `Legado/arena.webp`: estandartes do leão (Ren) e do sol (Aoi).

## 2. Decisão

### 2.1 Formato: estádio, não anel
O `SerraTrack` (subclasse do `RingTrack`) é um circuito fechado em estádio: duas retas de 170 m ligadas por dois grampos de 180° com raio de 44 m. O comprimento total é de cerca de 616 m. A pista tem 24 m de largura, mais estreita que os 28 m do anel, e um parapeito em rampa do lado de fora.
- A interface é a mesma (`s`, `x`, `to_world`, `tangent`, `outward`, `surface_normal`, `wrap_s`). A simulação (ADR-21), os rivais, o árbitro, as esferas e os escudeiros funcionam sem mudança.
- Entrou `project(mundo) → (s, x)` no `RingTrack` e no `SerraTrack`. O piloto caído (`RiderTumble`) deixou de supor um círculo.
- Efeito no jogo: as retas longas viram raias de justa de verdade, de frente e com tempo para mirar. Os grampos espremem o pelotão e provocam choques.

### 2.2 Trechos e cenário (`serra_arena.gd`)
| Trecho | O que tem |
|---|---|
| Reta da **barragem** | Parapeito, face da barragem com contrafortes descendo até as nuvens, postes de luz, casinha de controle azul, biruta, e a represa congelada no meio do estádio |
| Grampo **norte** | Galeria de aço vermelho aberta para a represa, túnel de pedra com abóbada, pórticos em arco e lâmpadas laranja. Por dentro é escuro, com luz pintada pelas lâmpadas |
| Reta da **encosta** | Morro nevado subindo com cerca de 250 pinheiros, rochas e as placas de gelo |
| Grampo **sul** | Promontório com neve, estandartes do leão e do sol, pinheiros e penhasco para as nuvens |
| Fundo | Mar de nuvens rosa (mais quente do lado do sol), rolos de nuvem, 24 picos nevados, céu de pôr do sol com o sol baixo |

O cenário é todo gerado em código, em 4 malhas mais o chão. A luz é pintada nos vértices (sol, céu e túnel) e o tom é pastel (ADR-35). A neve cai em `CPUParticles3D` e segue o jogador.

### 2.3 Peculiaridades
1. **Vento na barragem** (`SerraWeather`): a primeira rajada vem aos 8 s de luta e depois uma a cada 11 s.
   - Aviso de 1,6 s antes de cada rajada: as birutas esticam, a neve corre de lado e o vento assobia (som `wind`).
   - A rajada dura 2,8 s e empurra para o abismo (+x) quem está na reta da barragem, com pico de 7 m/s² (cerca de 2 a 3 m de deriva).
   - Quem segura o guidão contra o vento passa. Quem não segura raspa no parapeito e perde velocidade.
   - Vale para todos os pilotos, rivais também.
2. **Gelo na encosta**: três placas azul-claras com brilho pintado no asfalto, bem visíveis. Em cima delas a aderência cai a 0,3 (`BikeSim.grip`): a moto quase não vira nem freia, e a meia-volta não sai. Dá para usar o gelo de propósito, para cruzar reto e escapar.
3. **Túnel**: o grampo norte é escuro e coberto. O rival some da vista, e o LED do painel (ADR-41) passa a ser o aviso.

### 2.4 Lugar na campanha
- As lutas 5, 6 e 7 (PÓLVORA, VETERANOS e ELITE) são na Serra.
- A final, A RAINHA DO ANEL, volta ao coliseu: o nome dela é o anel, e a volta fecha a campanha onde ela começou.
- `CampaignRun.LEVELS[i].map` e `CampaignRun.map_of(i)` definem o mapa de cada luta. O cartão de abertura mostra o mapa ("LUTA 5 / 8 • A SERRA").
- Na primeira luta da Serra, uma faixa explica o mapa ("Vento na barragem empurra para o abismo. Gelo na encosta.").
- O código GATILHO (ADR-47) leva direto à primeira luta da Serra.
- O modo arena rápido continua no anel.

## 3. Alternativas consideradas
- **Reta única com ida e volta** (a justa clássica do legado): exigiria uma meia-volta forçada nas pontas e uma simulação diferente. O estádio mantém o "a luta não para" do ADR-16.
- **Oito com cruzamento**: tem um cruzamento interessante, mas o lado de fora troca de lado a cada laço e quebraria o `x` (+ = fora) que a simulação, a IA e o parapeito usam.
- **Rua coberta de `arena.webp`**: esse visual já é a identidade do anel (ADR-30). A Serra traz o dia, a neve e a altura, um contraste forte.

## 4. Consequências
- A sessão escolhe o mapa por `_make_track()` e `_make_arena()` (`ride_session`), e a campanha os sobrescreve.
- Para um novo mapa basta uma subclasse do `RingTrack` e um construtor de cenário.
- Testes em `tests/tracks/test_serra.gd`: a pista é contínua e não é um círculo, `project` inverte `to_world`, os trechos estão certos, o vento avisa antes e só empurra na barragem, o gelo tira a direção, o cenário monta em poucas malhas, e a campanha usa a Serra nas lutas 5 a 7.
