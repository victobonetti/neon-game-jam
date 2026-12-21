# ADR-54: Arsenal com coldres e o rastro de fogo como arma de mão

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-21 |
| **Revisa** | ADR-46 (troca lança ↔ pistola), ADR-51 (rastro de fogo no Shift) |
| **Relacionados** | ADR-44 (campanha), ADR-47 (códigos), ADR-48 (mira) |

## 1. Contexto
Pedido do responsável pelo projeto: "Quero que [o rastro de fogo] seja uma arma separada, como a pistola. Vamos futuramente ter um set de armas enorme, e o player vai precisar escolher o que manter."

Até aqui o fogo saía do escapamento pelo Shift, sem ocupar a mão, e a troca de arma só alternava lança e pistola.

## 2. Decisão

### 2.1 Lança fixa e dois coldres
- A **lança** é a arma base. Está sempre com o piloto e não ocupa espaço. Sem ela não há aparada (ADR-17).
- O piloto tem **2 coldres** (`Loadout.MAX_SLOTS`) para as outras armas.
- Uma arma está na mão de cada vez, na mão da lança. As outras ficam no coldre.
- Catálogo em `WeaponCatalog`: id, nome, nome curto, cor e o que a arma faz. Uma arma nova é uma entrada no catálogo mais o que ela faz em `bike.gd`.

### 2.2 Troca
| Comando | Efeito |
|---|---|
| **R** / roda do mouse para cima / **Y** no gamepad | Próxima arma (lança → coldre 1 → coldre 2 → lança) |
| Roda do mouse para baixo | Arma anterior |
| **1 / 2 / 3** | Escolhe direto (1 = lança) |

Não dá para trocar no boost (sem armas, ADR-48) nem caído.

### 2.3 O rastro de fogo virou arma de mão
- É um **lança-chamas** (`torch_model.gd`): cabo igual ao da pistola, para a mão fechar igual, corpo de aço, tanque laranja com faixas de perigo e manômetro, mangueira, cano com aletas e bico. A chama-piloto azul fica acesa enquanto ele está na mão.
- **Segurar o clique** (RB no gamepad) com ele na mão solta o fogo e o bico cospe a labareda. A ação `flame` (Shift/B) saiu.
- Como a pistola, **sem aparada** com ele na mão. Também não há estocada.
- O tanque, as chamas, o dano e as contramedidas continuam como no ADR-51.
- As chamas ficam na pista logo atrás da moto, um pouco à esquerda, fora da vista. O jato aparece no bico.
- O rival **Incendiário** também empunha o lança-chamas, no lugar da lança, enquanto solta fogo.

### 2.4 Barra de armas (`weapon_bar.gd`)
- Fica no canto de baixo à direita.
- Mostra 1 LANÇA, 2 e 3 com as armas dos coldres. A arma na mão fica acesa, emoldurada na cor dela, e pisca quando troca.
- A pistola mostra a munição. O fogo mostra o tanque.
- Só aparece quando há alguma arma além da lança.

### 2.5 Coldres cheios: escolher o que manter
- `CampaignRun.receive(arma)` guarda a arma se houver coldre livre.
- Se os coldres estão cheios, a arma fica pendente e, depois da vitória, aparece a tela **ARSENAL CHEIO**:
  - uma carta "LARGAR X" para cada arma nos coldres;
  - uma carta "RECUSAR", que mantém o que você tem.
  - Teclas 1, 2, 3 ou clique.
- Depois vêm as melhorias, como antes.
- Quem entra pelos códigos (ADR-47) fica com as armas que já tinha quando os coldres enchem.
- Hoje as recompensas são a pistola (luta 4) e o rastro (luta 5). As duas cabem, então a escolha só aparece quando entrar a terceira arma.

### 2.6 Arena livre
O jogador começa com pistola e rastro nos coldres.

## 3. Alternativas descartadas
- **Fogo continuar no Shift, fora da mão:** cada arma nova pediria uma tecla nova, o que não escala para um arsenal grande.
- **Coldres ilimitados:** sem decisão. O pedido é escolher o que manter.
- **A lança ocupar um coldre:** sem lança não há aparada nem justa, que é o centro do jogo.

## 4. Consequências
- Cada arma nova precisa de: entrada no `WeaponCatalog`, modelo, uso em `bike.gd`, uma linha na barra e, se for o caso, dica.
- Os testes estão em `tests/weapons/test_loadout.gd`: troca (R, roda para baixo, 1/2/3), limite de coldres e troca no mesmo coldre, escolha na campanha (largar ou recusar), fogo no clique só com ele na mão, sem aparada, lança no coldre, chama à esquerda.
