# ADR-96 — Tela de início em preto e vermelho, com o piloto em 3D

| Campo | Valor |
|---|---|
| **Status** | Aceito (itens do menu revisados pelo ADR-123) |
| **Data** | 2026-12-23 |
| **Revisa** | ADR-09 (cena de entrada provisória) |
| **Relacionados** | ADR-75 (aquecimento), ADR-83 (qualidade), ADR-87 (O Brejo), ADR-88 (campo de texto) |

## 1. Contexto
O responsável pelo projeto mandou um conceito: painel preto de corte inclinado à esquerda e uma ilustração vermelha à direita. Pediu para manter os menus que já existem e trocar a ilustração por um 3D do jogador ao lado da moto, num dos mapas, no melhor ângulo.

## 2. Decisão
- **Cena** (`title_stage.gd`): O Brejo de verdade, no ponto da volta em que a lua cheia fica inteira atrás do piloto, com a torre e as lanternas. Câmera baixa, pela frente. O piloto está em pé à frente da moto (`RiderBody.stand`). A câmera balança devagar e acompanha um pouco o mouse.
- **Duas tintas** (`title_mono.gdshader`): o 3D vira preto, vermelho e salmão pela luz.
- **Moldura** (`title_frame.gd`): painel, riscos dos cantos e uma barra vermelha que escorrega até o item apontado.
- **Nome** (`title_logo.gd`): letras desenhadas em polígonos, sem fonte nova. O nome continua JUSTA DE NEON.
- **Menu**: os mesmos quatro modos e o código da luta, agora também pelas setas e pelo controle. O roguelike passou a ser o primeiro.
- **Sem travar**: `BrejoArena.build_steps` monta o mapa uma parte por quadro; depois as peças aparecem uma a uma por trás do vermelho liso, para o navegador não compilar todos os materiais no mesmo quadro. O menu responde desde o começo.
- **Versão 0.2.0**, a pedido do responsável.

**Pose** (segundo pedido do responsável, no espírito do anime Berserk, com a lança a 45° para o solo): pernas abertas, peso numa só, tronco torcido, cabeça baixa de lado e a lança solta atrás do quadril, com a ponta rente ao chão. A lança desta tela tem 1,4 m da mão à ponta: a de corrida, de 4,5 m, entraria no asfalto nesse ângulo (`LanceModel.shaft_end`).

## 3. Consequências
- O mapa é montado de novo a cada volta ao menu.
- No Chromium com placa gráfica simulada, a maior travada caiu de 12,7 s para cerca de 1 s (a carga inicial, de 2 s, já existia).
- `RenderQuality` vale também aqui: em aparelho lento o 3D perde resolução, e o menu continua nítido.
