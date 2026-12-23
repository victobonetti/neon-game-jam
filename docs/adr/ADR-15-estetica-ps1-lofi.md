# ADR-15 — Estética lo-fi de PS1, fiel aos esboços, com áudio condizente

| Campo | Valor |
|---|---|
| **Status** | Imagem (§4.1) e modelos (§4.2) substituídos pelo ADR-83; áudio e fidelidade aos esboços continuam valendo |
| **Data** | 2026-12-19 |
| **Substitui** | ADR-13 (toon/cel shading, proposto) e a seção de resolução do ADR-09 |
| **Relacionados** | ADR-04, ADR-09, ADR-11 |

## 1. Contexto
O visual do legado parece "plástico", "como Roblox": primitivas lisas, cor chapada, sem textura e sem atmosfera. Ao mesmo tempo, os esboços (`Legado/ren.webp`, `aoi.webp`, `arena.webp`) têm um desenho forte: heráldica, listras, números 01 e 02, armaduras, viaduto de ferro, neon na chuva.

Decisão do responsável pelo projeto: **gráficos simplificados no estilo PS1, com fidelidade ao desenho dos esboços, apesar de lo-fi, e sons condizentes com a época.** O estilo PS1 também reduz o custo de produção e de execução, o que é bom para a web (ADR-04 e ADR-08).

## 2. Análise de requisitos
| ID | Tipo | Requisito | Prioridade |
|---|---|---|---|
| R-01 | Funcional | O visual se lê imediatamente como "jogo de PS1" (baixa resolução, texturas pixeladas, geometria simples) | Must |
| R-02 | Funcional | **Fidelidade aos esboços:** silhuetas, cores, heráldica e detalhes identitários de Ren, Aoi e da arena reconhecíveis | Must |
| R-03 | Não funcional | Nada de aparência "plástica": superfícies sempre texturizadas, iluminação com caráter | Must |
| R-04 | Funcional | Áudio com sonoridade da era (samples de baixa taxa, reverb de "SPU", música eletrônica dos anos 90) | Must |
| R-05 | Não funcional | 60 fps na web com vários oponentes em cena | Must |
| R-06 | Não funcional | Legibilidade do combate em alta velocidade, apesar da baixa resolução | Must |
| R-07 | Não funcional | Os efeitos de época (tremor de vértices, distorção de textura) não podem causar enjoo | Should |

## 3. Opções consideradas
- **A. Toon/cel shading (ADR-13):** estilizado, mas tende ao "limpo" e não resolve a sensação plástica.
- **B. Low-poly com cor chapada (legado):** é exatamente o problema atual.
- **C. Lo-fi de PS1:** baixa resolução, texturas pequenas pintadas a partir dos esboços, iluminação por vértice, névoa e pontilhado de cor.

## 4. Decisão
**Opção C.**

### 4.1 Imagem
- **Resolução interna baixa:** viewport base de **640×360**, `stretch/mode="viewport"`, `aspect="expand"`, escala **fracionária** (padrão do Godot). A escala inteira (`scale_mode="integer"`) foi testada e **rejeitada como padrão**: num celular em paisagem (Pixel 7 emulado) ela deixou bordas pretas largas, o que viola o ADR-18. A escala inteira pode virar opção de vídeo no desktop. Um modo "240p" (renderização 3D ainda mais baixa) fica como opção a avaliar no protótipo.
- **Filtro nearest** em texturas, sem MSAA.
- **Shader-base de material "PSX"**, compartilhado:
  - *vertex snapping* (tremor de vértices) quantizando a posição em tela, com intensidade configurável;
  - *mapeamento afim* opcional e sutil, com intensidade configurável (R-07);
  - iluminação por vértice;
  - névoa de distância forte (a noite chuvosa justifica e esconde o horizonte).
- **Pós-processo de cor:** redução para cerca de 15 bits por pixel com pontilhado ordenado (*dithering*).
- **Neon sem bloom:** texturas *unshaded* + halos em billboard aditivo, como se fazia na época.
- **Sombras em mancha** (*blob shadow*) sob motos e pilotos, sem shadow maps.

### 4.2 Modelos e texturas (complementa ADR-11)
- **Orçamento de polígonos indicativo:** moto + piloto entre 600 e 1.500 triângulos; módulos de cenário baixos e repetíveis.
- **Texturas de 64 a 256 px**, pintadas à mão **a partir dos esboços**, com paleta reduzida e luz pintada na própria textura.
- **Rostos e detalhes heráldicos na textura** (leão, sol, listras, 01 e 02), não na geometria. A fidelidade vem da textura e da silhueta, não do número de polígonos.
- **Ilustrações originais** podem aparecer em menus e telas de versus como retratos pontilhados, no estilo dos menus de RPG de PS1.

### 4.3 Áudio
- Samples de efeitos em **22.050 Hz** (ou menos, por intenção).
- Motor por **sample em loop com variação de pitch** (técnica já usada no legado, coerente com a época).
- Barramentos do Godot com **reverb no estilo "SPU"**, passa-baixa e leve *bitcrush* no barramento de efeitos.
- Música eletrônica dos anos 90 (drum and bass, techno, breakbeat), com timbres sampleados e mixagem seca.
- Locução e narração curtas com tratamento lo-fi.

## 5. Consequências
- **Positivas:** identidade forte e coerente; produção de arte mais barata; desempenho folgado na web; a baixa resolução esconde a falta de detalhe.
- **Negativas:** a UI precisa de uma fonte bitmap e de layout pensado para 640×360. O texto tem pouco espaço.
- **Riscos:**
  - legibilidade (R-06). **Mitigação:** cores de time fortes, contornos e indicadores grandes para "quem vem de frente";
  - enjoo com o tremor de vértices e a distorção de textura em alta velocidade (R-07). **Mitigação:** intensidade configurável, com padrão moderado.
- O ADR-13 passa a **Substituído**. A paleta-base dele continua valendo como referência de cores.
- A resolução base do ADR-09 (1920×1080, `canvas_items`) é **substituída**. A cena de boot foi ajustada para a nova base.

## 6. Como verificar
- `project.godot`: viewport 640×360, `stretch/mode="viewport"`, `aspect="expand"`, MSAA desligado, filtro de textura nearest, iluminação por vértice forçada.
- **Protótipo visual (primeiro marco de arte):** a moto de Ren num trecho do coliseu, com chuva, lado a lado com `ren.webp` e `arena.webp`. O time julga dois pontos: "parece PS1?" e "é reconhecível?".

## 7. Quando revisitar
Depois do protótipo visual: ajustar a resolução, a intensidade dos efeitos e os orçamentos.

## 8. Revisões
- **2026-12-20 — ADR-30.** Primeiro cenário fiel à concept art: luz pintada nos vértices, texturas pequenas desenhadas em código, halos aditivos no neon e pós-processo de cor com pontilhado. O tremor de vértices e o mapeamento afim continuam pendentes.
