# ADR-83 — Do PS1 para um "PS2 melhorado": imagem nítida, cenário pálido, pilotos vivos

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-23 |
| **Substitui** | ADR-15 §4.1 e §4.2 (resolução baixa, pontilhado, facetado) e as cores do ADR-35 (cenário pastel) |
| **Revisa** | ADR-30 (materiais do coliseu), ADR-67 (o Brejo deixa de ser noite fechada) |
| **Relacionados** | ADR-04 (web), ADR-56 (celular), ADR-75 (aquecimento) |

## 1. Contexto
O responsável pelo projeto pediu para sair da estética de PS1 rumo a um "PS2 melhorado": tudo mais claro e mais detalhado, cenário em cores mais pálidas para diferenciar os jogadores, e o mesmo desempenho no navegador.

O que atrapalhava: 640×360 ampliado com pontilhado, faces chapadas sem textura, Brejo quase preto, rivais escuros sobre fundo escuro e nada prendendo as motos ao chão.

## 2. Decisão
### 2.1 Imagem
- `stretch/mode = canvas_items`: a interface continua desenhada em coordenadas de 640×360, mas texto e 3D usam a resolução da tela.
- Sai o pós-processo de pontilhado (`psx_post`). Luz por pixel, suavização de bordas (MSAA) e filtro anisotrópico.
- `RenderQuality`: teto de 1080 linhas de 3D (720 no celular) e 5 degraus. Se a média de 1,5 s passa de 1/48 s por quadro, desce um (dois, se estiver muito lento). Se nem o último ajuda, o limite não é a placa de vídeo (ou a tela está presa em 30 quadros), e ele volta ao degrau do meio. A suavização nunca desliga.

### 2.2 Cenário
- Um shader para os três mapas (`scenery.gdshader`). A luz continua pintada nos vértices, sem custo por luz; faces grandes agora a recebem em degradê. Por cima entram grão, manchas e escorridos de uma textura de 128 px, quinas claras nas caixas e escurecimento perto da base.
- O shader tira cor e puxa para um véu claro, com números por mapa (`LOOK`). Neon e lâmpadas ficam de fora.
- Coliseu nublado e claro, Serra num fim de tarde pálido, Brejo na hora azul. Asfalto com grão e trilhas de borracha, quase sem reflexo.

### 2.3 Motos, pilotos e armas
- Tudo em `LowPoly`, então vale para todos os modelos: curvas lisas com quina só onde o perfil dobra, caixas chanfradas, brilho de verniz, reflexo do céu e sombra pintada por baixo.
- A moto dos rivais ganha raios, disco, motor com aletas, escapamento, rabeta, retrovisores e filetes acesos. O capacete foi refeito.
- As peças de mesmo material viram uma malha só (`LowPoly.fuse`), o que paga pelos detalhes.

### 2.4 Quem é quem
- Cores de equipe mais saturadas, contorno de luz na cor da equipe (mais forte de longe) e sombra de contato com halo da mesma cor.
- Legenda dos comandos com contorno escuro, para ler sobre fundo claro.

## 3. Alternativas rejeitadas
- **Sombras em tempo real:** caras no celular; a mancha resolve a leitura.
- **Texturas pintadas à mão ou modelos prontos:** aumentariam o download, e o jogo é todo gerado em código.
- **Desligar a suavização nos degraus baixos:** testado, voltava a parecer PS1.

## 4. Consequências
- Desenhos por quadro caíram, com mais triângulos: 483 → 434 e 211 mil → 242 mil no coliseu; 702 → 616 e 59 mil → 115 mil num mapa; 757 → 671 e 77 mil → 160 mil no outro. O pacote web cresceu 19 KB.
- Montar um mapa na CPU leva até cerca de 0,27 s a mais.
- Cada ponto da tela custa mais. No pior caso possível (navegador sem placa de vídeo, tudo no processador), a sandbox foi de 7,4 para 2,9 quadros por segundo na qualidade cheia e 4,7 depois do ajuste automático. **Não foi medido em placa de vídeo de verdade nem em celular real.** Se faltar desempenho neles, os números a mexer são `STEPS`, `MAX_HEIGHT` e `SLOW` em `render_quality.gd`.
- O áudio lo-fi do ADR-15 §4.3 continua valendo.
- Corrigido junto: a lataria do Blindado tinha as faces viradas para dentro.
- Testes: `tests/fx/test_low_poly.gd`, `tests/fx/test_render_quality.gd`, `tests/test_project_config.gd`, `tests/characters/test_boss_looks.gd`.
