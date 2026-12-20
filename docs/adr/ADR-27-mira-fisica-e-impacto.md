# ADR-27 — Mira física da lança, impacto percebido e jogo sem texto

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-19 |
| **Revisa** | ADR-17 (mira automática e tabela de resultados), ADR-19 (feedback em texto) |
| **Relacionados** | ADR-14, ADR-18, ADR-20, ADR-24 |

## 1. Contexto
O primeiro protótipo da justa (ADR-17 §8) funcionou, mas o responsável pelo projeto apontou três problemas depois de jogar:
1. a câmera lenta ficou interessante, mas não deveria ligar sozinha em todo contato;
2. o resultado aparece em texto ("APARADO", "COLISÃO"); ele quer que **tudo seja percebido**, sem texto, com impacto físico (numa colisão, cada um vai para um lado);
3. a lança fica fixa e a mira é uma tabela: a jogabilidade ficou simples e expositiva demais.

## 2. Análise de requisitos
| ID | Tipo | Requisito | Prioridade |
|---|---|---|---|
| R-01 | Restrição | Continuar com 3 comandos: acelerar, frear e inclinar (ADR-18) | Must |
| R-02 | Funcional | O golpe depende de **onde a ponta da lança toca** o rival, não de uma tabela | Must |
| R-03 | Funcional | Mirar exige habilidade: linha, inclinação e **timing de baixar a lança** | Must |
| R-04 | Funcional | Impactos físicos: empurrão lateral, desequilíbrio, perda de controle momentânea | Must |
| R-05 | Não funcional | Nenhum texto de jogo na tela durante a luta; vida e dano percebidos no corpo, na moto e no painel | Must |
| R-06 | Funcional | Câmera lenta só quando um golpe perfeito está armado (a favor ou contra) | Must |

## 3. Opções consideradas
- **Manter a tabela e trocar só o feedback:** barato, mas não resolve o "simples demais".
- **Mira livre por um quarto comando:** fere o R-01.
- **Mira física com os comandos existentes:** a ponta da lança é um ponto no espaço controlado pela pilotagem.

## 4. Decisão
**Mira física com os comandos existentes:**
- **Acelerar baixa a lança, e ela pesa.** Solta, ela fica erguida (passa por cima do rival). Segurando o acelerador, ela desce em ~0,6 s; mantida baixa por muito tempo, a **fadiga** faz a ponta tremer e cair. Quem acelera o tempo todo chega ao encontro com a lança caída, acertando a moto ou a roda. O ritmo vira: soltar, embalar, baixar no momento certo.
- **A ponta é um ponto no espaço.** Linha (direção) define o lado; a inclinação da moto desloca e abaixa a ponta; o ângulo de descida define a altura. O braço corrige alguns graus para os lados (assistência leve), nunca a altura.
- **Zonas de acerto no corpo do rival:** capacete (crítico, desmonta o equilíbrio e quebra a lança), peito (dano no piloto, quebra a lança), braço (golpe de raspão), moto (dano na moto), roda (dano na moto e derrapagem), haste (o meio da lança bate no corpo: desvio sem dano).
- **Escudo:** frear acende a aura; qualquer golpe ricocheteia e danifica a moto de quem atacou. **Aparada perfeita:** aura acesa até 0,25 s antes do golpe devolve mais dano e desequilibra o atacante.
- **Lança quebra** em golpes sólidos (capacete e peito) e estilhaça em lascas. Uma nova fica com os **escudeiros** na borda externa do anel: passar colado no muro externo junto a um deles rearma. Sem lança, só sobra o escudo.
- **Impacto físico:** colisão empurra cada moto para um lado e tira o controle por um instante; golpes recebidos jogam o piloto para trás e balançam a moto; o tempo congela ~60 ms no impacto.
- **Câmera lenta** só quando a trajetória da ponta vai acertar o capacete nos últimos ~0,6 s, a favor ou contra. Ela substitui o "✦ CRÍTICO GARANTIDO".
- **Sem texto na luta.** Vida do piloto e da moto em **dois medidores no painel** (âmbar e ciano). Dano da moto: fumaça e faíscas; dano do piloto: a borda da visão escurece e pulsa. No rival: fumaça, faíscas e placas de armadura que caem. Rival fora da visão: luzes no painel do lado dele. Rival distante: um chevron sem texto, na cor da postura dele (vermelho = lança baixa, ciano = escudo, branco = nada), porque em 640×360 a moto some de longe. Ficam só os botões de interface (calibrar, inverter, menu, revanche).

## 5. Consequências
- **Positivas:** mais habilidade e variedade com os mesmos comandos; o anel ganha uso (escudeiros); resultado legível pela física.
- **Negativas:** mais difícil de explicar sem texto; depende de calibração fina (tempos, zonas, assistência).
- **Riscos:** frustração com a janela do capacete. **Mitigação:** câmera lenta como aviso, assistência lateral e números em `joust_rules.gd`.

## 6. Como verificar
Testes: zonas (segmento atravessa capacete, peito, moto, roda ou erra), tabela de efeitos por zona e escudo, lança (desce, fadiga derruba a ponta, erguida passa por cima), empurrão da colisão no `BikeSim`. Playtest: o jogador entende, sem texto, por que acertou o capacete, a moto ou foi aparado.

## 7. Quando revisitar
Depois do próximo playtest em celular.

## 8. Implementação e calibração (2026-12-19)
Primeira versão no protótipo da justa (M2):
- **Código:** `LanceState` (postura física da lança), `HitZones` (capacete em esfera; peito, braços, moto e rodas em caixas), `EncounterResolver.strike/collision` (efeito por zona), `BikeSim.apply_impact` (empurrão lateral que decai, balanço, perda de controle, perda de velocidade). O árbitro leva sete pontos de cada lança para o espaço da outra moto e **varre o movimento entre dois ticks**: a 60 m/s de aproximação a ponta anda 0,5 m por tick, mais que uma zona. Os pontos até 0,8 m da ponta pontuam; os outros são haste.
- **Golpes simultâneos:** os dois golpes do mesmo tick são decididos antes de aplicar efeitos, para o tranco de um não virar o golpe do outro (vimos uma lança erguida cair no peito por causa do balanço).
- **Correção do braço** usa a distância lateral medida no anel. No espaço local, um rival a 40 m na curva (raio 90 m) parece estar 9 m de lado, e a correção puxava a ponta para o braço.
- **Câmera lenta:** prevê a ponta em passos de 0,05 s até 0,6 s, com a lança continuando a descer e as motos segurando a linha (o rumo de correção é ignorado). Liga (×0,3) só quando a previsão atravessa o capacete. Hit-stop de 60 ms (×0,03) em todo golpe e choque. O fim tem 1,6 s de câmera lenta e a queda física de quem perdeu.
- **Números que mudaram no teste:** lança erguida a **20°** (12° deixava a ponta cair no capacete com a moto inclinada); dano na moto ×0,5 e na roda ×0,35 (com valores maiores, segurar o acelerador o tempo todo vencia); fadiga limitada e recuperada 6× mais rápido com a lança erguida (soltar ~0,7 s antes do encontro descansa o braço). Janela do capacete: ~0,15 s na descida, ajustada por inclinação.
- **Bot:** planos peito, capacete, cedo demais (lança cansada), escudo e nada; finta de linha; lê a lança baixada de 1,2 a 1,5 s antes do contato e responde com a aura (50%); com a lança quebrada corre ao escudeiro. Linha controlada por velocidade lateral desejada (antes oscilava e passava 0,5 m dentro da linha ideal).
- **Olho do jogador** subiu para 1,42 m, dentro do capacete das zonas; capacete da Aoi baixou para 1,55 m.
- **Visual:** lança com toco lascado ao quebrar; brilho vermelho ao baixar e dourado com o capacete na mira; painel com barras âmbar e ciano (piscam abaixo de 25%) e LEDs laterais; escudeiros com anel âmbar que pulsa quando a lança do jogador está quebrada; lascas, faíscas e fumaça em `CPUParticles3D`; vinheta com batimento.


## 9. Revisões
- **2026-12-19 — revisado pelo ADR-29.** A câmera lenta automática com o capacete na mira saiu: agora o jogador a liga com um botão e ela gasta energia, que enche acertando e aparando. O brilho dourado da lança continua avisando que o capacete está na mira.
- **2026-12-20 (ADR-31):** a correção leve do braço do jogador sobe de ±4° para ±10° e ganha altura (capacete, peito, moto) com um ímã na reta final. Os bots ficam com ±4° (`ai_lance_assist`).
- **2026-12-20 (ADR-32):** no PC e no gamepad, uma legenda de comandos no canto é a única exceção ao "nenhum texto na tela".
- **2026-12-20 (ADR-39):** números de dano, barras de vida dos rivais e palavras curtas (CRÍTICO, APARADO, DERRUBADO) voltaram à tela, a pedido do responsável pelo projeto.
