# ADR-167 — O Blindado em três partes, com mísseis, minas e turbina

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-26 |
| **Estende** | ADR-68, ADR-116 (o caminhão), ADR-78 (Caçada), ADR-131 |
| **Substitui** | o visual do ADR-116: aríete listrado, espinhos, correntes, chaminés e foguete da Caçada |

## 1. Contexto
O responsável achou o caminhão fraco e o desenho cru. A proposta abaixo foi aprovada por ele.

## 2. Decisão

**Visual.** Poucos planos grandes de aço, luz de ponta a ponta na frente e atrás, rodas fechadas. As armas ficam escondidas: a tampa abre para os mísseis, a traseira acende a turbina.

**Vida** 350 → 520, dano 1,1 → 1,25, zonzo por 1,0 s (era 1,5 s). As partes quebram com a vida perdida:

| Parte | Cai com | O que muda |
|---|---|---|
| Limpa-trilho | 30% | acaba a couraça (antes ele leva 20% menos) |
| Blindagem | 60% | o núcleo vermelho fica à mostra: leva 25% a mais |
| Torre | 85% | acaba a metralhadora; os mísseis saem em salvas de 7 |

**Ataques novos**

| Ataque | Aviso | Como escapar |
|---|---|---|
| Mísseis (3 a 7 por salva) | tampa aberta e círculo no chão por 1,35 s | mudar de linha ou de ritmo |
| Minas, para quem o segue | luz piscando no asfalto; armam em 0,7 s e apagam em 14 s | desviar, ou não ficar na traseira |
| Turbina (82 m/s) | jatos acesos por 0,75 s; a linha trava ali | sair da linha |

- A metralhadora agora atira durante as manobras; só para quando ele está zonzo.
- `BossHazards` conta o tempo e explode, na campanha e no servidor. `HazardFx` só desenha. Outros chefes podem usar os dois.
- Na Caçada ele fica com 80% dessa vida, e o foguete teleguiado sai. O protocolo online passa para a versão 27.

## 3. Consequências
- As manobras do ADR-116 (fechar a pista, espremer, cavalo de pau) continuam, com meia-volta mais rápida.
- A simulação usa bots, que não fogem dos círculos nem das minas. A dificuldade para gente ainda precisa ser sentida jogando.
