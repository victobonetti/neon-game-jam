# ADR-04 — Renderer GL Compatibility (web-first)

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-19 |
| **Relacionados** | ADR-08, ADR-13 |

## 1. Contexto
O Godot 4 tem três renderers: Forward+, Mobile (os dois sobre Vulkan, D3D12 ou Metal) e Compatibility (OpenGL 3.3, GLES 3 ou **WebGL 2**). O deploy web pedido pelo projeto (ADR-08) **só é suportado com o renderer Compatibility**. O legado já usava Compatibility.

Ao mesmo tempo, o diagnóstico do legado aponta os **gráficos** como ponto fraco, e a arte de referência pede neon, reflexos molhados e atmosfera.

## 2. Análise de requisitos
| ID | Tipo | Requisito | Prioridade |
|---|---|---|---|
| R-01 | Restrição | Rodar no navegador (WebGL 2) | Must |
| R-02 | Não funcional | 60 fps em notebook médio no navegador | Must |
| R-03 | Funcional | Neon com brilho (glow), asfalto molhado, chuva e névoa | Must |
| R-04 | Não funcional | Mesma aparência na web e no desktop | Should |

## 3. Opções consideradas
- **A. Compatibility em todas as plataformas:** um só conjunto de shaders e materiais, aparência idêntica. Sem SSR, SDFGI, volumetric fog e outros recursos do Forward+.
- **B. Forward+ no desktop e Compatibility na web:** visual melhor no desktop, mas duas configurações de iluminação para manter e divergência visual.
- **C. Forward+ só desktop, sem web:** viola R-01.

## 4. Decisão
**Opção A: Compatibility em todas as plataformas.**
A qualidade visual vem de **direção de arte e shaders próprios**, e não de features de renderer:
- glow e tonemap (disponíveis no Compatibility);
- reflexos molhados por shader (técnica já validada no legado, a refinar), *reflection probes* e *decals*;
- iluminação de neon com emissivos + glow + luzes pontuais com orçamento;
- MSAA 2x (configurado), com opção de qualidade no menu.

## 5. Consequências
- **Positivas:** um pipeline, paridade web/desktop, alcance máximo.
- **Negativas:** teto técnico menor (sem GI dinâmica nem SSR). Orçamento de luzes por objeto mais restrito.
- **Risco:** o visual ficar aquém da referência. **Mitigação:** ADR-13 define um estilo (anime/cel, cores chapadas com rim light) que depende pouco de fotorrealismo, e um protótipo visual de "fatia da arena" antes da produção de conteúdo.

## 6. Como verificar
- `rendering/renderer/rendering_method="gl_compatibility"` no `project.godot`.
- O build web roda no CI e abre no Chromium (verificado em 2026-12-19: WebGL 2, single-thread).

## 7. Quando revisitar
Se o Godot passar a suportar Forward+ ou um renderer WebGPU estável na web, ou se o projeto abandonar a web como alvo.
