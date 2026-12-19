# ADR-11 — Política de assets: arte importada, fontes embutidas, licenças rastreadas

| Campo | Valor |
|---|---|
| **Status** | Proposto |
| **Data** | 2026-12-19 |
| **Relacionados** | ADR-04, ADR-13 |

## 1. Contexto
O legado gera toda a geometria por código (`oficina.gd`, `detalhe.gd`) e usa `SystemFont`, que depende das fontes instaladas no computador. As ilustrações de referência (`ren.webp`, `aoi.webp`, `arena.webp`) mostram uma ambição visual que a modelagem procedural não alcança.

## 2. Análise de requisitos
| ID | Tipo | Requisito | Prioridade |
|---|---|---|---|
| R-01 | Funcional | Personagens e motos com modelos 3D editáveis em ferramenta de arte (por exemplo, Blender) | Must |
| R-02 | Não funcional | Tipografia idêntica em todas as plataformas, web incluída | Must |
| R-03 | Restrição | Toda arte e todo som de terceiros com licença compatível com distribuição pública, registrada | Must |
| R-04 | Não funcional | Tamanho do download web controlado (meta inicial: < 60 MB) | Should |
| R-05 | Não funcional | Repositório saudável com binários grandes | Should |

## 3. Opções consideradas
- **Formato 3D:** glTF 2.0 (`.glb`), o padrão do Godot, contra `.blend` direto (exige Blender no CI).
- **Binários grandes:** Git LFS contra repositório normal. O LFS tem cota no GitHub e complica o checkout no CI.

## 4. Decisão (proposta)
- Modelos em **`.glb`**, exportados de fontes `.blend` guardadas fora de `game/` (pasta `art-source/` com LFS, a decidir).
- **Fontes embutidas** em `assets/fonts/` (OFL ou equivalente). `SystemFont` é proibido.
- Arquivo `assets/CREDITS.md` com autor, fonte e licença de cada asset de terceiros.
- Texturas com compressão VRAM habilitada para desktop e mobile (já configurado no preset web).
- Geometria procedural continua permitida para elementos repetitivos de cenário (trilhos, postes), via ferramentas de editor, e não em runtime no `_ready`.
- Git LFS: **decisão adiada** até o primeiro asset acima de 10 MB.

## 5. Consequências
- Exige pipeline de arte (modelagem, rig, animação). É um custo de produção relevante e precisa de planejamento de quem faz a arte.

## 6. Como verificar
Nenhum `SystemFont` em `game/`. Todo asset de terceiros aparece em `CREDITS.md`.

## 7. Quando revisitar
Na entrada do primeiro modelo 3D ou quando o repositório passar de 500 MB.

## 8. Revisões
- **2026-12-19:** enquanto não há modelos feitos à mão, os placeholders 3D do M1 são malhas procedurais em código (`src/fx/low_poly.gd`), sem arquivos de asset. Ver ADR-20 §8.
