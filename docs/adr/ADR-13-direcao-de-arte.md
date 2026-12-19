# ADR-13 — Direção de arte: anime dos anos 90, cyberpunk e heráldica medieval, com chuva neon

| Campo | Valor |
|---|---|
| **Status** | Substituído por ADR-15 |
| **Data** | 2026-12-19 |
| **Relacionados** | ADR-04, ADR-11, docs/visao/visao-do-jogo.md |

## 1. Contexto
As ilustrações do legado (`Legado/ren.webp`, `aoi.webp`, `arena.webp`) definem uma identidade forte: traço de anime dos anos 90, motos carenadas, armaduras de placas sobre roupas urbanas, heráldica (leão dourado de Ren, sol de Aoi), arena-viaduto de ferro com arcos góticos, multidão, barracas com neon e asfalto molhado refletindo luz laranja e ciano. O que o jogo renderiza hoje (primitivas de cor chapada) fica longe disso.

## 2. Análise de requisitos
| ID | Tipo | Requisito | Prioridade |
|---|---|---|---|
| R-01 | Funcional | Reconhecer à primeira vista que é "o jogo das ilustrações" | Must |
| R-02 | Restrição | Alcançável no renderer Compatibility (ADR-04) | Must |
| R-03 | Funcional | Legibilidade do combate: rival, lança e ponto de impacto claros em alta velocidade | Must |
| R-04 | Não funcional | Escopo de produção viável para um time pequeno | Must |

## 3. Opções consideradas
- **Cel shading / toon** com contorno e paleta controlada: combina com a referência, depende pouco de GI e encaixa no Compatibility.
- **Realismo estilizado (PBR):** sofre sem GI nem SSR no Compatibility e se afasta da referência.
- **Low-poly com cor chapada** (como o legado): barato, mas não atende R-01.

## 4. Decisão (proposta)
- **Toon/cel shading** com rim light, contornos (pós-processo ou casco invertido) e glow nos emissivos.
- **Paleta-base** extraída das referências: vermelho de Ren `#af2025`, azul de Aoi `#233b89`, laranja das luminárias `#ff9059`, ciano de neon `#50ffe1`, dourado heráldico `#ffc356` e noite `#0a0c1b`.
- **Asfalto molhado** como assinatura visual, evoluindo o shader `asfalto.gdshader` do legado.
- **Heráldica** como linguagem de UI e de identidade dos rivais: cada rival tem brasão, cor e moto distintos.
- **Primeiro marco visual:** uma "fatia da arena" (50 m de viaduto + uma moto + chuva) para validar o estilo antes de produzir conteúdo.

## 5. Consequências
- Exige shaders próprios e pipeline de modelos (ADR-11).

## 6. Como verificar
Comparação lado a lado entre capturas da fatia da arena e `arena.webp`, revisada pelo time.

## 7. Quando revisitar
Depois da fatia da arena: aceitar, ajustar ou substituir.
