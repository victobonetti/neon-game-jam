# ADR-86 — Personagens esculpidos e animação com peso

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-23 |
| **Revisa** | ADR-49 (corpo em peças), ADR-48 e ADR-72 (recarga com uma mão), ADR-69 (capa em tiras), ADR-85 §2.2 (mãos e capacete em peças) |
| **Relacionados** | ADR-35 (queda), ADR-46 (pistola), ADR-71 (Sahur), ADR-75 (aquecimento), ADR-04 (web) |

## 1. Contexto
O responsável pelo projeto pediu personagens com alto detalhe, no nível de um PS4, respeitando a arte original, e animações mais fluidas e realistas, com os jogos de tiro em primeira pessoa como referência. O desempenho no navegador continua valendo.

Os corpos eram tubos e caixas presos uns aos outros. O piloto rival era uma peça rígida que só balançava; a arma do jogador ficava parada na mão, trocava num quadro e recarregava com uma mão só.

## 2. Decisão
### 2.1 Escultura feita por programa
- `tools/personagens/` esculpe cada corpo com funções de distância (dobras de pano, lâminas de armadura, rebites, dedos), vira malha, reduz, abre a textura e grava os relevos finos nela. Sai um `.glb` com esqueleto e três ou quatro imagens. Nada é baixado de fora.
- Cinco corpos: piloto rival (da arte da Aoi), Aríete, Rainha, Sahur e a Ren em primeira pessoa (com 30 ossos só nas mãos).
- A textura guarda **onde** vai cada cor, não a cor: um modelo só serve a todas as equipes.
- `character.gdshader` usa a mesma luz de mangá das motos (`manga_light.gdshaderinc`). Placas perdidas, clarão de golpe e brilho da equipe são parâmetros dele.

### 2.2 Quem se vê de fora (`rider_body.gd`)
- Tronco em três ossos numa mola, levado por curva, aceleração, golpe e coice.
- A cabeça acompanha o alvo; o braço esquerdo vai até a arma que estiver na mão; o direito não larga o guidão.
- Na curva o joelho de dentro abre, e no cavalo de pau o pé sai da pedaleira.
- Derrubado, o corpo solta braços e pernas, que arrastam no chão. A lança escapa e cai à parte.
- A capa da Rainha é um pano simulado.

### 2.3 Primeira pessoa (`weapon_motion.gd`, `reload_anim.gd`)
- A arma atrasa em relação ao olhar e às curvas e passa um pouco do ponto ao parar.
- Coice em mola na arma e, menor, na cabeça. Mirando, tudo encolhe e a mira volta ao centro.
- Trocar de arma: a velha desce, a nova sobe. Atirar corta a animação: a arma responde na hora, como antes.
- Pistola e metralhadora recarregam com as duas mãos: a direita larga o guidão, traz o pente ou o tambor, encaixa e puxa o ferrolho.
- Golpe recebido, pouso e golpe de lâmina levam a cabeça junto.

### 2.4 O que não muda
Regras, tempos de recarga, erro dos tiros e protocolo online são os mesmos. As balas seguem o olhar, não a animação. O servidor não carrega nada disto.

## 3. Medidas
| Cena (1280×720) | Desenhos antes → depois | Triângulos antes → depois |
|---|---|---|
| Coliseu (Aríete de perto) | 263 → 214 | 356 mil → 463 mil |
| Serra | 329 → 262 | 256 mil → 351 mil |
| Brejo | 350 → 283 | 295 mil → 390 mil |

- Arquivo do jogo (`index.pck`): 3,4 MB → 14,8 MB. O primeiro carregamento fica mais longo; o motor sozinho já são 32 MB.
- Processador por quadro, nesta máquina, fora do navegador: 0,04 ms por rival, 0,05 ms no corpo do jogador e 0,12 ms na capa.
- No Chromium sem placa de vídeo, 640×360, os quadros por segundo ficaram na mesma faixa (4 a 6) antes e depois, com muita variação. Não foi medido em placa de vídeo nem em celular de verdade.

## 4. Consequências
- Para mudar um corpo, muda-se a receita e roda-se `tools/personagens/forjar.py`. As medidas das juntas existem nos dois lados (receita e GDScript) e precisam andar juntas.
- As imagens novas precisam de `fix_alpha_border=false` e `mipmaps=true` no `.import`; as de relevo usam compressão com perda.
- O teste da câmera lenta online falhava em cerca de 10% das vezes, já antes deste trabalho, por causa da carta sorteada no início. Agora ele fixa as cartas.
