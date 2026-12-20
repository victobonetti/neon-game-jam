# ADR-09 — Resolução base 1920×1080 com stretch "expand" e cena inicial provisória

| Campo | Valor |
|---|---|
| **Status** | Aceito; resolução e stretch substituídos por ADR-15 |
| **Data** | 2026-12-19 |
| **Relacionados** | ADR-04, ADR-08 |

## 1. Contexto
O legado é fixo em 1280×720, com `aspect="keep"` (tarjas pretas fora de 16:9) e HUD em pixels absolutos. Na web, o canvas assume o tamanho da janela do navegador, com proporções variadas.

## 2. Análise de requisitos
| ID | Tipo | Requisito | Prioridade |
|---|---|---|---|
| R-01 | Funcional | Ocupar a tela inteira em 16:9, 16:10, 21:9 e janelas de navegador arbitrárias | Must |
| R-02 | Não funcional | UI nítida em 1080p e 1440p | Should |
| R-03 | Funcional | O build publicado mostra algo verificável antes do jogo existir | Must |

## 3. Opções consideradas
- 1280×720 / `keep` (legado): tarjas e UI borrada em telas maiores.
- **1920×1080 / `canvas_items` / `expand`:** a UI é desenhada para 1080p e usa âncoras para se adaptar; a área 3D se estende.

## 4. Decisão
- `viewport` de 1920×1080, `stretch/mode="canvas_items"`, `stretch/aspect="expand"`.
- Janela de desktop inicial de 1280×720 (override), redimensionável.
- No web, `canvas_resize_policy=2` (adapta à janela).
- **Cena inicial provisória** `src/boot/boot.tscn`: título e versão, sem lógica. Serve só para provar que o pipeline (ADR-08) funciona. Será substituída pelo fluxo de menus.

## 5. Consequências
- **Positivas:** sem tarjas; a UI é construída com containers e âncoras desde o início.
- **Negativas:** layouts de UI precisam ser testados em várias proporções.

## 6. Como verificar
Abrir o build web em janelas de proporções diferentes. Não deve aparecer tarja nem elemento cortado.

## 7. Quando revisitar
Quando a cena de menu real for implementada (atualizar a seção da cena inicial).

## 8. Revisões
- **2026-12-20 (ADR-38):** o menu ficou só com o botão da arena de vários rivais.
