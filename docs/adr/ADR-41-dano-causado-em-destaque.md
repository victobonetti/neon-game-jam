# ADR-41 — Dano que você causa em destaque

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-20 |
| **Revisa** | ADR-39 (números de dano dos rivais) |
| **Relacionados** | ADR-19, ADR-27 |

## 1. Contexto
Depois do ADR-39, o responsável pelo projeto disse que ainda não estava claro o dano causado nos adversários e que queria ver os números na tela. Os números dos rivais eram pequenos (11–16 px numa tela de 640×360), ficavam presos ao rival lá longe, sumiam em 1,1 s e não separavam o seu golpe do dano que os rivais causam entre si.

## 2. Análise de requisitos
| ID | Tipo | Requisito | Prioridade |
|---|---|---|---|
| R-01 | Funcional | Ver, logo após acertar, quanto dano o golpe causou | Must |
| R-02 | Funcional | Saber se o dano foi no piloto ou na moto | Must |
| R-03 | Funcional | Saber quanto falta para derrubar quem você acertou | Should |
| R-04 | Funcional | Sentir o progresso na batalha | Could |
| R-05 | Não funcional | Não cobrir a mira nem o alvo | Must |

## 3. Opções consideradas
- **Só aumentar os números no mundo:** de longe continuam pequenos e se misturam com o dano entre rivais.
- **Confirmação no centro da tela + marca do autor (escolhida):** o olho já está na mira.

## 4. Decisão
- **Autoria:** um golpe da sua lança (`struck` com atacante 0) ou um choque com a sua moto (`collided`) marca o rival por 0,35 s. A perda de vida dele nesse intervalo conta como sua.
- **Confirmação acima da mira** (34% da altura): o total do golpe em número grande (28 px; 34 px e dourado a partir de 25), com a divisão logo abaixo, por exemplo `PILOTO 14  MOTO 6`. Dura 1,3 s.
- **Números no rival maiores e mais demorados:** 16–22 px, 1,6 s, separados para os lados (piloto à esquerda em âmbar, moto à direita em ciano).
- **Vida em número na barra:** durante 3 s depois do seu golpe, o rival mostra a vida restante de piloto e de moto ao lado das barras.
- **Total da batalha** no alto da tela (`DANO CAUSADO 40`), que cresce e fica dourado por um instante a cada dano novo.
- O dano que os rivais causam entre si continua como no ADR-39: pequeno e só sobre eles.

## 5. Consequências
- Cada acerto tem uma resposta numérica imediata, no lugar para onde você já está olhando.
- A posição do total (topo, no centro) fica reservada para ele; outros elementos não devem ocupá-la.
- Um rival que bate no muro logo depois do seu golpe tem esse raspão somado ao seu dano (janela curta, efeito pequeno).

## 6. Como verificar
- `tests/ui/test_combat_feedback.gd`: o seu golpe gera número no centro e a divisão piloto/moto, e soma no total; dano entre rivais não soma.
- Jogar: acertar um rival mostra o número acima da mira, os números sobre ele, a vida restante e o total no alto.

## 7. Quando revisitar
- Se os números poluírem a tela nas batalhas com 3 rivais.
- Ao criar uma tela de fim de batalha com estatísticas (o total já existe em `dealt_total`).
