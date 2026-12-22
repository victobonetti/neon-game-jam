# ADR-64 — Modo roguelike substitui a campanha: 8 lutas sorteadas, chefe na 4ª de cada mapa

| Campo | Valor |
|---|---|
| **Status** | Aceito (revisado pelos ADR-65, ADR-67 e ADR-68) |
| **Data** | 2026-12-21 |
| **Revisa** | ADR-45 (as 8 lutas fixas saem), ADR-47 (o código passa a levar a semente), ADR-50 (ordem dos mapas) |
| **Relacionados** | ADR-16 (máximo de rivais), ADR-54 (coldres), ADR-63 (espada) |

## 1. Contexto
Pedido do responsável pelo projeto: "Modo Rogue like, que vai substituir a campanha. Os níveis gerados passam a ser aleatórios, com os 4 primeiros sendo no mapa 1, os próximos 4 no mapa 2. O quarto nível sempre é um chefão."

A campanha do ADR-45 tinha 8 lutas escritas à mão. A partir da segunda corrida o jogador já sabia tudo o que vinha.

## 2. Decisão
O botão do menu vira **ROGUELIKE: 8 LUTAS**. A corrida continua em `CampaignRun`, mas as lutas são **geradas** a cada corrida, a partir de uma semente (0 a 9999).

### 2.1 Estrutura
- Lutas 1 a 4 no **Anel**; lutas 5 a 8 na **Serra** (`CampaignRun.map_of`).
- As lutas **4 e 8** são sempre chefes. Os dois chefes que existem (O ARÍETE e A RAINHA) saem em ordem sorteada, um em cada mapa.
- O chefe da luta 8 vem mais forte: vida e dano ×1,25 (`SECOND_BOSS_SCALE`).
- Cair continua encerrando a corrida. Melhorias e cura entre lutas seguem como no ADR-45.

### 2.2 Lutas comuns: orçamento de ameaça
Cada perfil de rival tem um **custo** e uma faixa de lutas em que pode aparecer (`POOL`):

| Perfil | Custo | A partir da luta |
|---|---|---|
| novato | 1 | 1 (só até a 3) |
| lacaio | 1 | 1 |
| comum | 2 | 2 |
| muralha, pistoleiro | 3 | 3 |
| veterano | 3 | 5 |
| incendiário, espadachim | 4 | 5 |
| elite | 5 | 6 |
| elite atirador | 6 | 7 |

Cada luta comum tem um orçamento: 2, 4, 6 (luta 4 é chefe), 7, 9, 11 (luta 8 é chefe). O gerador gasta o orçamento escolhendo, entre os 3 perfis mais caros que ainda cabem, um ao acaso. Vai até 3 rivais (ADR-16 permite 4 na pista, contando o jogador). Assim a dificuldade sobe sempre, mas a composição varia.

O nome da luta sai sem repetir de uma lista. A dica da abertura é a do rival mais caro.

### 2.3 Armas
As lutas 2, 4 e 6 dão uma arma nova, sorteada entre as que ainda não caíram na corrida: pistola, lança-chamas, bazuca e espada (ADR-63). Com os coldres cheios vale a tela ARSENAL CHEIO (ADR-54).

### 2.4 Códigos (revisa o ADR-47)
O código agora é `PALAVRA-SEMENTE`, por exemplo `CHIFRE-1234` (luta 4 da corrida 1234). A palavra diz a luta e o número diz a semente, então o mesmo código recria as mesmas lutas. Uma palavra sem número continua funcionando: abre aquela luta numa corrida nova. Pular para uma luta dá as armas e melhorias das lutas puladas (`start_at`).

## 3. Consequências
- Cada corrida é diferente, e a semente deixa repetir uma corrida para testar ou mostrar a alguém.
- Novos perfis entram só com uma linha em `POOL` (custo e faixa).
- Os chefes ainda são só dois. O responsável vai pensar em como melhorá-los; outro chefe entra em `BOSSES` e em `campaign_session.gd`.
- Testes: `tests/campaign/test_campaign_run.gd` (estrutura, reprodutibilidade, dificuldade crescente, armas sem repetir, códigos).
