# Mapa de features do legado

> **Fonte:** pasta `Legado/` (versão 0.5.1, "Justa | Viaduto Rubro"), cerca de 3.600 linhas de GDScript, 7 shaders, 4 sons e 4 imagens de referência.
> **Método:** leitura integral do código e execução dos testes headless do legado no Godot 4.8 (`testes/pilotagem.gd` e `testes/combate.gd`: **0 falhas**).
> **Limitação:** o jogo não foi jogado com teclado e tela. As observações de jogabilidade vêm do código e do manual (`LEIA-ME.txt`), não de playtest.

Este documento é **descritivo**. O que será mantido, refeito ou descartado é decidido nos ADRs (ver ADR-02 e ADR-13).

---

## 1. Visão geral

| Item | Legado |
|---|---|
| Engine | Godot 4.4+ (o manual cita 4.8), GDScript sem tipagem |
| Renderer | GL Compatibility, MSAA 2x, 1280×720 fixo |
| Física | Jolt (usada só nas quedas e destroços; a pilotagem é cinemática) |
| Plataforma | Só Windows x64 |
| Assets 3D | **Nenhum modelo importado.** Toda a geometria é gerada por código (caixas, cilindros e lofts agrupados por cor) |
| Entrada | Teclas fixas no código (`KEY_W`, `KEY_Q`...). Sem InputMap e sem gamepad |
| HUD | Desenhado à mão em `_draw()` com coordenadas absolutas em pixels |
| Testes | 2 scripts headless (pilotagem e combate) |

### Arquivos e responsabilidades

| Arquivo | Linhas | Papel |
|---|---:|---|
| `arena.gd` | 988 | **Objeto central.** Máquina de estados, campanha, combate, câmera, input, pilotagem da campanha e da Represa |
| `freios.gd` | 145 | Freios dianteiro e traseiro, slide, capotagem, risco de inclinação, pose do piloto |
| `cambio.gd` | 101 | Câmbio de 6 marchas, troca perfeita, motor apagado, tranco, dano ao motor, ré |
| `desafio.gd` | 253 | Modo Confronto Livre (CPU ou 2 jogadores em tela dividida) |
| `pista.gd` | 167 | Circuito "Represa" procedural (12,3 km, túneis, postes, cidade) |
| `vespera.gd` | 185 | Arena da campanha "Véspera" (arquibancadas, pórtico com relógio, cidade) |
| `transito.gd` | 85 | Motos NPC na Represa |
| `oficina.gd` | 78 | Utilitário de geometria agrupada por material + lança |
| `detalhe.gd` | 393 | Modelagem procedural das motos e pilotos (Ren e Aoi) |
| `impacto.gd` | 163 | Sons, faíscas, ejeção do piloto com juntas físicas |
| `clima.gd` | 54 | Chuva em tela e spray das rodas |
| `painel.gd` | 315 | HUD e menus |
| `cabine.gd` | 189 | Arte 2D do cockpit (painel, mãos, retrovisores com SubViewport) |
| Shaders | 170 | `asfalto` (reflexo molhado falso), `chuva`, `velocidade` (blur), `esmalte` (pintura toon e cromo), `pendao` (estandartes), `selo` (brasões), `cume` (céu com serras) |

---

## 2. Modos de jogo

### 2.1 Menu e Garagem
- Menu com atalhos de teclado (L, Espaço, U, P, G, H) e áreas clicáveis com retângulos fixos.
- **Garagem (showroom):** câmera orbital ao redor da moto, com Tab alternando entre Ren e Aoi, num estúdio circular iluminado.
- Recorde de pontuação salvo em `user://records.cfg`.

### 2.2 Represa (pilotagem livre)
- Circuito fechado de **12,288 km**, com 32 m de largura e 4 túneis, gerado por soma de senoides (1.536 segmentos de 8 m).
- Muretas: encostar reduz a velocidade e mostra o aviso para reposicionar.
- **Trânsito NPC:** de 0 a 24 motos e de 30 a 150 km/h, ajustáveis com F2 a F5 e salvos em `user://trafego04.cfg`. O contato com uma moto corta 32% da velocidade.
- Céu "alpino" com shader de serras. Iluminação própria.
- A queda não encerra o modo. Há reposicionamento.

### 2.3 Campanha "Véspera" (justa roguelite)
- Reta de **2,29 km** (uma seção de 229 m repetida 10 vezes) com arquibancadas, estandartes heráldicos, pórtico com relógio e skyline.
- **4 rivais:** VESPA, SENTINELA, CORVO e REGENTE. Os três primeiros vêm em ordem aleatória e o REGENTE é sempre o último.
  - VESPA: um pouco mais rápida.
  - SENTINELA: +15 de vida.
  - CORVO: oscila mais de faixa.
  - Escala por fase: vida, velocidade e dano crescem com `stage`.
  - A cada 3ª passagem o rival faz um "golpe forte", focado na moto.
- **Passagens:** os pilotos largam a ±1.000 m em sentidos opostos, cada um no seu lado da linha central. A passagem se repete até alguém cair.
- **Vida dupla:** P (piloto) e M (moto). Zerar qualquer uma derruba. Entre duelos o jogador recupera 30 de P e 25 de M.
- **Melhorias (roguelite):** depois de cada vitória o jogador escolhe 1 entre 3 de 6:
  Sobrecarga (+22 de dano), Célula extra (+40 de energia), Reflexo (parry +0,15 s), Fôlego (+35 de vida e cura), Precisão (crítico 65% maior) e Pulso (Pressão a partir de 230 km/h).
- Pontuação: dano causado + 250 por vitória. Uma queda encerra a tentativa.

### 2.4 Confronto Livre (U contra a CPU, P para 2 jogadores locais)
- Pista inteira, largada a 1.440 m de distância, **lança automática**. A vitória se decide em uma passagem.
- Regras de resolução:
  - distância lateral ≤ 1,14 m: **colisão frontal**, os dois caem;
  - um só piloto fez esquiva válida (slide na janela final): **vence quem esquivou**;
  - os dois esquivaram: empate;
  - distância entre 1,14 e 3,45 m: vence **o mais rápido**. Diferença < 1,4 m/s é golpe duplo;
  - distância > 3,45 m: fora de alcance, empate.
- CPU com 4 planos. O plano 3 tenta esquivar com slide.
- **2 jogadores:** tela dividida com SubViewports. Aoi usa as setas e tem câmbio automático.

---

## 3. Pilotagem (modelo da moto)

O modelo é **cinemático e arcade**, com muitas constantes calibradas à mão. Não usa corpos rígidos.

### 3.1 Motor e câmbio (`cambio.gd`)
- 6 marchas com limites de 27, 55, 92, 136, 183 e 250 m/s. **Velocidade máxima de 900 km/h**, alcançada em cerca de 18 s.
- Troca manual para cima (Q) e redução automática com freio motor.
- **Minigame de troca:** a janela verde vai de 80% a 96% do giro. A troca perfeita reduz o corte de potência.
- **Erros:**
  - 1ª para 2ª abaixo de 64%: o **motor apaga** e é preciso religar com R;
  - 2ª a 5ª abaixo de 72%: **tranco** (pulso de força de 0,46 s) e −12 de saúde do motor.
- A saúde do motor reduz a aceleração e a velocidade final. O dano persiste durante a tentativa.
- Ré a partir da moto parada (até cerca de 15 km/h).

### 3.2 Freios, inclinação e slide (`freios.gd`)
- **Freio dianteiro (E)** e **traseiro (Espaço)** separados. O dianteiro joga o peso para a frente (arfagem) e reduz a direção, principalmente na chuva.
- **Direção dependente da velocidade:** em baixa, o guidão vira mais; em alta, a moto inclina mais e o raio mínimo cresce.
- **Slide controlado:** traseiro + direção a partir de 180 km/h. Tem tempo de graça e protege contra queda por inclinação.
- **Capotagem:** frear a 300 km/h ou mais sem slide enche uma barra de equilíbrio (0,56 s na chuva e 0,76 s no seco).
- **Risco de inclinação:** inclinar mais de 50° enquanto continua virando enche a barra (1 s no seco e 0,85 s na chuva). Soltar a direção zera.
- **Piso molhado e seco** (tecla T): muda a aderência, o deslizamento lateral e o visual do asfalto.

### 3.3 Quedas (`impacto.gd`)
- Ejeção do piloto como ragdoll simplificado (corpos rígidos com juntas, "nove articulações e dois eixos"), com destroços e faíscas.
- Câmera dedicada à queda.

### 3.4 Câmera
- **Cockpit** (com arte 2D de painel, mãos e retrovisores renderizados por SubViewport) e **câmera externa**.
- FOV dinâmico pela velocidade, rolagem com a inclinação, tremor, "kick" na troca de marcha e olhar livre com Alt + mouse.

---

## 4. Combate da justa (campanha)

| Mecânica | Entrada | Regra no legado |
|---|---|---|
| **Mira da lança** | mouse ou setas | Mira em 2D (yaw/pitch da lança). Peito = piloto, baixo = moto |
| **Ataque** | segurar clique esquerdo ou J | Precisa estar segurando no contato |
| **Assistência de mira** | automática | Nos últimos 205 m, puxa a mira quando o erro é pequeno |
| **Crítico** | — | Acertar o centro a 80 km/h ou mais. Raio de 0,245 (0,39 com Precisão). Dano ×1,73 |
| **Dano** | — | `24 + min(v, 68)·0,9` (+22 com Sobrecarga) |
| **Aparar (parry)** | clique direito | Janela de 0,245 s e recarga de 1,12 s. Devolve 52+ de dano e +28 de energia |
| **Câmera lenta** | Shift | Consome energia (24/s). Também ativa sozinha perto do contato (<130 m) |
| **Vetorização** | X + A/D | Desvio lateral de até 40 m com mira automática. Custa 25 de energia, uma vez por passagem |
| **Pressão** | segurar F | Nos últimos 320 m, a 300 km/h ou mais, colado na linha central e sem frear. Enche uma barra; aos 105 m o rival entra em pânico (freia, cancela o ataque, perde 22 de M). Custa 30 de energia |
| **Energia** | — | 100 base. Recupera 32 entre passagens |

A IA do rival na campanha é **trilho**: velocidade fixa por fase, oscilação senoidal de faixa e mira travada na posição do jogador até 16 m.

---

## 5. Visual, áudio e direção de arte

### 5.1 Referências de arte (`ren.webp`, `aoi.webp`, `arena.webp`, `serra.webp`)
Esse é o **ponto mais forte do legado**. A estética é anime dos anos 90, cyberpunk com heráldica medieval:
- **Ren (01):** sobretudo vermelho com listras, armadura de placas no ombro e no braço, **leão dourado rampante**, capacete integral vermelho e moto vermelha carenada de pneus largos.
- **Aoi (02):** azul, emblema de **sol nascente**.
- **Arena:** viaduto de ferro com arcos góticos, luminárias laranja, passarela vermelha com **relógio**, multidão nas arquibancadas, barracas de comida com neon em japonês, **asfalto molhado refletindo neon** e estandartes de leão e de sol.

### 5.2 O que o jogo de fato renderiza
- Primitivas sólidas com cor chapada, a maioria *unshaded*. Sombras só até 30 m.
- Multidão e estandartes como recortes das ilustrações em quads.
- Reflexo molhado simulado no shader do asfalto (sem SSR, que nem existe no Compatibility).
- Sem pós-processamento (glow e tonemap), sem iluminação dinâmica dos neons e sem LOD.
- **A distância entre a arte de referência e o que aparece na tela é grande.**

### 5.3 Áudio
- 4 arquivos WAV: `motor` (loop com pitch pela rotação), `hit`, `hack` e `block`. Sem música e sem mixagem por barramentos.

---

## 6. Diagnóstico

### 6.1 Conceitos fortes (candidatos a manter)
1. **Premissa:** justa medieval com motos cyberpunk e heráldica. É original e tem identidade visual imediata.
2. **Vida dupla, piloto × moto,** com escolha de mira (peito ou baixo). Cria decisão tática.
3. **Pressão / intimidação:** uma mecânica de "coragem" (ficar colado no centro em alta velocidade) recompensada.
4. **Aparar e câmera lenta** como ferramentas de leitura no momento do contato.
5. **Slide como esquiva** no Confronto Livre: risco contra recompensa, legível.
6. **Regra simples do Confronto Livre:** velocidade + distância decidem. Fácil de explicar.
7. **Estrutura roguelite** com 4 rivais e melhorias entre duelos.
8. **Câmbio como minigame de ritmo** (janela verde, tranco, motor apagado).
9. **Clima** (chuva e seco) mudando a física e o visual.
10. **2 jogadores locais** em tela dividida.
11. **Testes automatizados headless** já existiam. É uma prática a manter.

### 6.2 Problemas de jogabilidade (pelo código e pelo manual)
- **Excesso de comandos:** mais de 25 teclas distintas entre pilotagem, combate e utilidades. A carga cognitiva é alta para um momento de contato que dura frações de segundo.
- **Três modelos de pilotagem diferentes** (`drive`, `ride_step` e `desafio.go`). O comportamento muda entre os modos e o ajuste fino se perde.
- **Campanha em 1D:** o jogador só se move no eixo X, numa reta, contra um rival em trilho. Há pouca agência na aproximação de 2 km.
- **Regras opacas:** janelas numéricas (2,35 m, 320 m, 105 m, 300 km/h) que o jogador precisa ler no manual. O feedback na tela é textual.
- **Punição alta:** uma queda encerra a campanha, e há várias formas de queda (capotagem, inclinação, dano).
- **Velocidades irreais** (900 km/h) somadas a câmera lenta forçada: a sensação de velocidade fica artificial.
- **Sem gamepad.** Um jogo de moto pede gatilhos analógicos.

### 6.3 Problemas técnicos
- **Objeto central (`arena.gd`)** com cerca de 120 variáveis globais. Os módulos acessam tudo por `a.` (acoplamento total).
- **Estados como inteiros** num único `match`, misturando fluxo de menu e simulação.
- **Números mágicos** espalhados, sem Resources de dados para afinar.
- **Geometria toda procedural:** não escala para a arte pretendida e é impossível de iterar por artistas.
- **HUD em `_draw()`** com pixels fixos: não se adapta a outras resoluções e não é localizável.
- **SystemFont:** a tipografia depende das fontes instaladas na máquina do jogador.
- **Só Windows**, sem pipeline de build.

---

## 7. Tabela de rastreabilidade

Usada para garantir que nenhum conceito se perca. A coluna "Destino" é preenchida pelos ADRs e pelo backlog.

| ID | Feature do legado | Origem | Destino no novo projeto |
|---|---|---|---|
| L-01 | Campanha roguelite com 4 rivais | `arena.gd` | Mantida como sequência de coliseus (ADR-16); progressão a definir |
| L-02 | Vida dupla piloto/moto | `arena.gd::resolve` | mantida (ADR-17) |
| L-03 | Mira da lança peito/baixo + crítico | `arena.gd` | acelerar = alto, frear = baixo (ADR-17) |
| L-04 | Aparar (parry) | `arena.gd::parry` | frear no tempo certo (ADR-17) |
| L-05 | Câmera lenta com energia | `arena.gd::drive` | automática no contato, sem energia (ADR-17) |
| L-06 | Vetorização | `arena.gd::redirect` | Orgânica, sem botão (ADR-14) |
| L-07 | Pressão / pânico do rival | `arena.gd::intimidate` | Orgânica, sem botão (ADR-14) |
| L-08 | Melhorias entre duelos | `arena.gd::MODS` | a definir |
| L-09 | Confronto Livre (CPU / 2P) | `desafio.gd` | Absorvido pelo Coliseu (1v1 como caso particular, ADR-16); 2P a definir |
| L-10 | Câmbio manual com minigame | `cambio.gd` | removido, câmbio automático (ADR-17, ADR-18) |
| L-11 | Freios separados, slide, capotagem | `freios.gd` | Um freio só (ADR-18); slide vira meia-volta (ADR-17) |
| L-12 | Risco de inclinação | `freios.gd::ground` | a definir |
| L-13 | Chuva e seco afetando a física | `freios.gd`, `clima.gd` | a definir |
| L-14 | Quedas com ragdoll | `impacto.gd` | a definir |
| L-15 | Represa (pilotagem livre + trânsito) | `pista.gd`, `transito.gd` | Perde o papel central (ADR-16); backlog |
| L-16 | Arena Véspera | `vespera.gd` | Substituída pelo Coliseu em anel (ADR-16); estética reaproveitada |
| L-17 | Garagem / showroom | `arena.gd` | a definir |
| L-18 | Cockpit com retrovisores | `cabine.gd` | Primeira pessoa enxuta em 3D, sem cockpit 2D; retrovisores a avaliar no M3 (ADR-24) |
| L-19 | Personagens Ren e Aoi + heráldica | `detalhe.gd`, `*.webp` | Mantidos, lo-fi PS1 fiel aos esboços (ADR-15) |
| L-20 | Capacete opcional (rosto anime) | `arena.gd` (tecla V) | a definir |
| L-21 | Testes headless | `testes/` | ADR-10 |
