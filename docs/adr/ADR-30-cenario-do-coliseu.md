# ADR-30 — Cenário do coliseu fiel à concept art, gerado em código

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-20 |
| **Complementa** | ADR-15 (estética PS1), ADR-16 (coliseu em anel) |
| **Relacionados** | ADR-11, ADR-18, ADR-27 |

## 1. Contexto
O responsável pelo projeto pediu: **"upgrade nos visuais; deixe o cenário melhor e similar às concept arts"**. O anel ainda era o greybox do M1 (chão listrado, muro, pilares com lâmpadas, torre central). A referência é `Legado/arena.webp`: um coliseu urbano coberto, à noite e na chuva, com:
- arcos de ferro rebitados;
- teto com painéis laranja acesos e canos azul-petróleo;
- ponte vermelha com relógio sobre a pista;
- estandartes do leão (vermelho) e do sol (azul);
- letreiros em katakana e barracas de comida com toldos e lanternas;
- público atrás de grade e alambrado, com panos azuis;
- cabine de narração com monitores CRT;
- asfalto molhado refletindo tudo e a cidade ao fundo, entre os arcos.

## 2. Análise de requisitos
| ID | Tipo | Requisito | Prioridade |
|---|---|---|---|
| R-01 | Funcional | Reconhecível como o coliseu da concept art | Must |
| R-02 | Não funcional | Roda no celular pela web (GL Compatibility, uma thread) | Must |
| R-03 | Restrição | Lo-fi de PS1 (ADR-15): poucos polígonos, texturas pequenas e nearest, luz pintada | Must |
| R-04 | Restrição | Não atrapalhar a justa: ver o rival do outro lado do anel, nada na pista | Must |
| R-05 | Não funcional | Sem arte externa por enquanto (ADR-11): tudo deve ser regerável | Should |

## 3. Opções consideradas
- **Modelar no Blender e importar:** melhor controle, mas exige artista e pipeline; atrasa.
- **Cenário gerado em código com luz em tempo real:** muitas luzes pontuais no GL Compatibility ficam caras e limitadas por objeto.
- **Cenário gerado em código com luz pintada nos vértices (escolhida):** fiel ao PS1, barato e regerável. Vira referência de proporções para a arte final.

## 4. Decisão
**Cenário em código (`ring_arena.gd`), com a luz calculada uma vez na geração (`arena_light.gd`):**
- **Estrutura:** 30 arcos elípticos duplos com montantes e diagonais, sobre pernas com base de pedra; terças e cruzes entre os arcos; três canos azul-petróleo ao longo do anel.
- **Teto:** faixa de painéis laranja acesos sobre a pista (3 × 4 por vão, alguns queimados), com forro escuro e vigas.
- **Lado de fora:** parapeito no alto da parede inclinada, alambrado com panos azuis e vermelhos, público em pé, arquibancada em 6 degraus e fachada de 3 andares. A fachada tem vitrines acesas, toldos listrados, sacadas com público, lanternas vermelhas e caixas d'água.
- **Lado de dentro:** meio-fio baixo com corrimão vazado e duas fileiras ralas de público. Assim o rival continua visível do outro lado do anel até ~100 m (ADR-16, M2). Também há arandelas nas pernas, postes na praça, cabines de narração com CRTs e um anel de barracas a ~55 m do centro.
- **Centro do anel:** bloco de torres com janelas e faixas de neon (a "cidade entre os arcos"). Em volta, um horizonte de ~110 prédios.
- **Ponte do relógio:** duas pontes vermelhas sobre a pista, com treliça, público, lâmpadas e relógio dourado nas duas faces.
- **Heráldica e letreiros:** estandartes do leão (Ren) e do sol (Aoi) desenhados pixel a pixel. Nove letreiros em katakana (ヤキトリ, メシ, サカバ, オデン, ラーメン, ギョーザ, カレー, ヤキソバ, サケ), de traços numa grade 4×4, em caixa de luz ou neon com halo aditivo. São cenário, não texto de jogo (ADR-27 trata da interface).
- **Público:** ~7 mil bonecos de caixas num `MultiMesh` por setor. A cor da roupa vem da instância, já com a luz. Cada um pula no seu ritmo, no shader.
- **Chão molhado (`wet_asphalt.gdshader`):**
  - pintura da pista em coordenadas do anel (faixas tracejadas, linha amarela, faixa zebrada no alto da parede);
  - poças;
  - reflexo de espelho falso: o raio refletido é cruzado com o plano do teto (painéis cortados pelos arcos) e com o cilindro da fachada. Só contas, sem textura de reflexo.
- **Luz pintada:** ambiente azulado, a faixa do teto como fonte em linha, brilho frio da cidade e ~650 luzes pontuais (lâmpadas, vitrines, neon) em baldes por ângulo. Gravada por face no cenário e por vértice no chão. Motos e pilotos continuam com luz em tempo real: uma direcional quente (o teto) e uma fria (a cidade).
- **Desempenho:** o cenário fica em 8 setores (culling) e ~15 malhas, ~90 mil triângulos, gerados em ~0,4 s.
- **Pós-processo de PS1 (`psx_post.gd`):** cor reduzida a ~15 bits com pontilhado ordenado 4×4, sobre o 3D e abaixo da interface (ADR-15 §4.1).
- **Névoa** azul-petróleo; câmera com alcance de 900 m para o horizonte.

## 5. Consequências
- **Positivas:** o jogo fica com a cara da concept art. Tudo é regerável e ajustável por constantes, com poucos draw calls.
- **Negativas:** o público e os prédios são blocos; o reflexo é aproximado (não reflete motos nem a ponte). O arquivo da arena cresceu.
- **Riscos:** desempenho em celulares fracos. **Mitigação:** número de público, setores e segmentos em constantes no topo de `ring_arena.gd`; o pós-processo pode virar opção.

## 6. Como verificar
`tests/tracks/test_ring_arena.gd`:
- luz pintada só nas faces acesas;
- teto quente e cidade fria;
- atlas de letreiros e ponta em V dos estandartes;
- arena com poucas malhas e público dentro do orçamento.

No navegador, emulando um Pixel 7 em paisagem: comparar com `arena.webp`.

## 7. Quando revisitar
Quando entrar a arte feita à mão (ADR-11), quando houver a Serra (`serra.webp`) como segunda arena e no próximo playtest em celular (desempenho).

## 8. Revisões
- **2026-12-20 (ADR-32):** chão menos espelhado: reflexo 0,8 → 0,35, fresnel limitado a 0,6.
- **2026-12-20 (ADR-35):** cenário em pastel (menos saturação, véu lilás claro); céu e névoa lilás acinzentados.
