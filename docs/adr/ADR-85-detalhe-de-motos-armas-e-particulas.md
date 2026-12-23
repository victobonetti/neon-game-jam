# ADR-85 — Motos, armas e partículas: matéria realista com traço de mangá

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-23 |
| **Revisa** | ADR-83 §2.3 (brilho de verniz liso), ADR-59 e ADR-60 (explosão e fogo), ADR-39 (impacto), ADR-15 §4 (partículas em cubinhos) |
| **Relacionados** | ADR-49, ADR-55, ADR-63, ADR-71, ADR-72 (armas), ADR-69 (chefes), ADR-75 (aquecimento), ADR-04 (web) |

## 1. Contexto
O responsável pelo projeto pediu mais detalhes nas motos, armas e partículas, perto do realismo de um PS4, mantendo a estética mangá da arte original (`Legado/ren.webp`, `aoi.webp`). O desempenho no navegador continua valendo.

O que atrapalhava: motos lisas e de cor chapada, armas feitas de caixas, partículas em cubos e uma explosão branca estourada.

## 2. Decisão
### 2.1 Um acabamento só
- `paint.gdshader` faz a matéria: verniz lascado nas quinas, aço escovado com reflexo em faixas, borracha, couro, pano, madeira com veio e pneu com sulcos. A textura sai da posição do ponto na peça, então nenhuma malha precisa de UV.
- O mangá está no mesmo shader: sombra em degrau, hachura no lado escuro, brilho recortado.
- `ink.gdshader` desenha o contorno de nanquim. De perto é preto e fino; de longe ganha a cor da equipe, o que ajuda a achar o rival.
- Cada equipe tem uma pintura: sol 02, raio 03, lua 04, chama 05. O tanque do jogador tem o leão da Ren, tirado da própria arte.

### 2.2 Geometria
- `LowPoly` ganhou peça torneada (`lathe`), chapa recortada (`plate`), parafuso e mola.
- `BikeParts`: roda de três raios com disco perfurado e pinça, garfo, para-lama, motor aletado, corrente, balança, mola e radiador. As rodas giram com o caminho andado, com um teto para os raios não parecerem parados.
- Refeitos: pistola, metralhadora, bazuca, espada, bastão, lança, maçarico, painel e guidão do jogador, mãos e mangas, carenagem dos rivais, capacete, rodas e blindagem do Blindado.

### 2.3 Partículas
- `sprite.gdshader`: faísca em risco, centelha, anel de choque em pincelada e mancha no chão (sangue, fuligem).
- `puff.gdshader`: fumaça com volume em três tons e fogo que esfria do branco ao vermelho, ambos roídos por ruído conforme envelhecem.
- `MuzzleFlash`: clarão em estrela, usado nos canos e no ponto do golpe.
- Lascas e destroços são cacos que recebem luz; sangue é gota comprida e poça irregular.

### 2.4 O que paga a conta
- `LowPoly.fuse` assa todas as pinturas de um nó numa malha só. Contorno é mais um desenho.
- Peças menores que 6 cm vão para uma malha que some a 32 m.
- Malhas com mais de 700 triângulos ganham versões mais leves, trocadas pelo motor conforme a distância (`ImporterMesh.generate_lods`).
- O aquecimento do ADR-75 desenha também os efeitos novos.

## 3. Medidas
| Cena (1280×720) | Desenhos antes → depois | Triângulos antes → depois |
|---|---|---|
| Coliseu | 434 → 263 | 242 mil → 356 mil |
| Serra | 616 → 329 | 115 mil → 257 mil |
| Brejo | 671 → 350 | 160 mil → 295 mil |

No Chromium sem placa de vídeo (desenho por software), a mesma cena foi de cerca de 4,65 para 4,35 quadros por segundo. Não foi medido em placa de vídeo nem em celular de verdade.

## 4. Consequências
- Quem usava `LowPoly.material` esperando `StandardMaterial3D` recebe agora um `ShaderMaterial` quando a cor é opaca e sem brilho. Peça que esquenta usa `LowPoly.hot` e `LowPoly.glow`.
- Peça que se move sozinha precisa ficar em outro nó ou na lista `keep` de `fuse`.
- Chapa virada do avesso aparece como buraco preto, por causa do contorno: há teste para isso.
- Mais triângulos por quadro: um aparelho muito fraco em vértices pode sentir. `RenderQuality` só ajusta a resolução.
