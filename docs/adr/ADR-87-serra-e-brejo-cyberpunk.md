# ADR-87 — Serra e Brejo com as peças do Coliseu, e o Brejo à noite

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-23 |
| **Revisa** | ADR-50 (cenário da Serra), ADR-67 e ADR-70 (cenário do Brejo), ADR-83 (Brejo na hora azul: volta a ser noite) |
| **Relacionados** | ADR-15 (luz pintada), ADR-30 (Coliseu), ADR-75 (aquecimento), ADR-04 (web) |

## 1. Contexto
O responsável pelo projeto pediu os mapas 2 e 3 com a estética cyberpunk, mais detalhados e compatíveis com o primeiro, que é a referência. O último mapa tem de ser noturno, com lanternas. O desempenho no navegador continua valendo.

O Coliseu tinha público, letreiros, arcos e lojas; a Serra e o Brejo tinham natureza e quase nada de cidade. As peças do Coliseu estavam presas ao código dele.

## 2. Decisão
### 2.1 Um kit de peças para qualquer pista
- `street_kit.gd` constrói arquibancada, público, passarela com relógio, arco de ferro, sobrado com loja, letreiro, telão, estandarte, cordão de lanternas, encanamento, torre e trânsito aéreo, sempre em coordenadas da pista `(s, x, altura)`.
- Cada lanterna, letreiro e vitrine registra uma luz. Ela é pintada nos vértices de tudo o que está perto, inclusive o asfalto. Não há luz em tempo real no cenário.
- Os letreiros, vitrines, estandartes e relógios ganharam mais resolução, nos três mapas. O público ganhou braços, que levanta quando vibra.
- `street_reflection.gdshaderinc` faz o reflexo riscado de neon no asfalto molhado: um cálculo no próprio chão, sem câmera extra.
- `dusk_sky.gdshader` é um céu pintado, com sol ou lua, nuvens e o clarão da cidade.

### 2.2 O dia avança com a campanha
Coliseu nublado de tarde, Serra ao pôr do sol, Brejo à noite.

### 2.3 Serra
Arquibancadas na barragem, vila de sobrados na encosta, mirante, túnel com neon e costelas de aço, casa de controle vermelha da arte original, teleférico, chalés acesos entre os pinheiros e a cidade no horizonte. As placas de gelo têm rachaduras e reflexo, com a beira branca para continuarem legíveis.

### 2.4 Brejo
Um bairro flutuante: passarelas e sobrados sobre estacas, arcos de ferro com cordões de lanternas sobre a pista, público de lanterna na mão, sampanas, lanternas boiando e subindo ao céu, a cidade acesa em volta. Sucata, faróis e vaga-lumes ficam. A aurora boreal foi desligada por enquanto, a pedido do responsável pelo projeto; volta com `SHOW_AURORA` em `brejo_arena.gd`. As poças viraram espelho das lanternas, com a beira clara.

### 2.5 O que não muda
Traçado, poças, gelo, vento e demais regras são os mesmos. O servidor não monta cenário.

## 3. Medidas
| Cena (1280×720) | Desenhos antes → depois | Triângulos antes → depois | Carga antes → depois |
|---|---|---|---|
| Coliseu | 214 → 214 | 463 mil → 497 mil | 3,4 s → 3,0 s |
| Serra | 262 → 286 | 351 mil → 448 mil | 3,2 s → 3,3 s |
| Brejo | 283 → 303 | 417 mil → 515 mil | 3,4 a 5,7 s → 4,0 s |

- Chromium sem placa de vídeo, 640×360, tempo mediano por quadro, uma rodada de cada: Brejo 139 → 149 ms; Coliseu 221 → 240 ms. Medidas ruidosas, boas só para comparar.
- Não foi medido em placa de vídeo nem em celular de verdade. No celular, público e lanternas são mais espaçados.
- `index.pck` cresce menos de 0,1 MB: tudo é desenhado em código.

## 4. Consequências
- O limite de malhas nos testes subiu (Serra 30, Brejo 34). A rua é dividida em oito pedaços para a câmera descartar os que não vê; numa malha só, tudo seria desenhado sempre.
- `test_street_kit.gd` confere que nada da rua fica sobre o asfalto. Ele pegou um cordão de lanternas que cortava as curvas na altura da cabeça.
- Um material que expande vértices no shader (os halos) precisa respeitar a escala do objeto. Sem isso, a cópia minúscula do aquecimento (ADR-75) cobria a tela e a luta demorava uns 8 s a mais para começar no teste.
