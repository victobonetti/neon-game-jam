# ADR-174 — Dificuldade nas cartas de arma

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-26 |
| **Estende** | ADR-101 (cartas), ADR-140 (escolha do kit) |

## 1. Contexto
O responsável pediu um indicador de dificuldade nas armas. As cartas mostram dano, ritmo e alcance, mas não quanto a arma exige de quem joga.

## 2. Decisão
Três níveis, escritos à mão no `WeaponCatalog` (`level`). Contam a mira, o tempo certo e o custo de errar. Não contam a força.

| Nível | Primária | Secundária | Pesada |
|---|---|---|---|
| Fácil | bastão, machado | chamas | drone |
| Média | bastonete, espada | pistola, escopeta | metralhadora, bazuca |
| Difícil | escudo | granada, besta | nuke |

- Aparece no alto do palco da carta: a palavra e três traços inclinados. A palavra dispensa distinguir as cores.
- Vale para a primária, a secundária e a pesada. As cartas de melhoria não mostram.
- Ordem das cartas (0.7.28): a recomendada da classe primeiro, como já era; as outras, da mais fácil para a mais difícil.

## 3. Consequências
- Arma nova precisa de um nível; um teste cobra, e cobra também uma fácil em cada escolha.
- É julgamento de projeto, não medida: muda se quem joga discordar.
