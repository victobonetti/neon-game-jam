# ADR-143 — Besta a duas mãos, granada em esfera e drone em cunha

| Campo | Valor |
|---|---|
| **Status** | Aceito, com o visual do drone revisto pelo ADR-144 |
| **Data** | 2026-12-25 |
| **Revisa** | ADR-142 (visual das três armas, animação da besta, regras da granada), ADR-76 (rede: versão 17) |

## 1. Contexto
Depois de jogar a 0.7.0, o responsável achou ruim a animação da besta e pediu as duas mãos esticando a corda, com visual mais neon. Quis a granada como uma esfera com duas linhas que se cruzam e acendem quando a mão aperta; achou-a fraca (2 s é pouco) e injusta, por cegar quem joga. Para o drone, algo "futurista e minimalista", com "vibe cybertruck Akira".

## 2. Decisão

**Besta.** A mão direita larga o guidão, pega um puxador em T e estica a corda conforme a carga, com a besta vindo para o centro do peito. No fim da corda os braços tremem. No rearme ela busca um virote aceso no cinto, pousa no trilho e empurra até a corda. `CrossbowAnim` faz as poses para a primeira e a terceira pessoa; só usa a carga e o rearme que já existiam, então tempos e dano não mudaram.

**Néon.** `AkiraKit.neon_lines` desenha um tubo claro e, em volta, uma casca somada à cor de trás (`neon_halo.gdshader`). Dá o brilho sem pós-processamento, que pesaria no navegador.

**Granada.** Esfera vermelha com uma linha deitada e outra em pé, apagadas. Ao pegar, a mão aperta, soa um clique e as linhas acendem; a próxima sobe do cinto e passa pelo mesmo. O aperto é só visual: dá para jogar antes.

| Regra | Antes | Agora |
|---|---|---|
| Quem joga | fica cego se olhar | nunca fica cego |
| Cegueira de frente | 2 s | 4 s |
| De lado | 25% | 40% |
| A menos de 6 m, de costas | nada | metade |
| Dano em cego | +40% no primeiro golpe | +30% em todos, drone incluído |
| Entre dois arremessos | 0,45 s | 0,9 s (a mão busca a outra) |

Chefes continuam cegos por metade do tempo. VISOR DE SOLDA perdeu o sentido e deu lugar a SUGADOR DE LUZ (cada rival cegado cura 8 do piloto e da moto). PRESA FÁCIL passa a +60% em vez de +30%.

**Drone.** Uma cunha de aço de faces planas, sem hélices: vidro preto, barra de luz de ponta a ponta no nariz (ciano = seu, vermelho = contra você), uma faixa vermelha com a pílula e duas placas acesas embaixo. Na mão, paira sobre um disco. Regras iguais.

## 3. Consequências
- A mão direita fora do guidão é só pose: a moto continua respondendo igual.
- Quatro segundos de cegueira podem ser demais no online; se for, mexer primeiro em `flash_time`.
- Versões 16 e 17 da rede não se misturam; o jogo antigo pede atualização.
