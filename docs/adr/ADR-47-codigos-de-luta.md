# ADR-47 — Códigos de luta para pular níveis da campanha

| Campo | Valor |
|---|---|
| **Status** | Aceito (revisado pelo ADR-64) |
| **Data** | 2026-12-20 |
| **Relacionados** | ADR-45, ADR-46 |

## 1. Contexto
O responsável pelo projeto pediu códigos para pular direto para um nível, sem jogar a campanha toda de novo. Isso serve para testar e para retomar uma corrida.

## 2. Decisão
- Cada uma das 8 lutas tem um **código**, como as senhas de fase dos jogos antigos. O cartão de abertura da luta mostra o código dela ("CÓDIGO DESTA LUTA: …").
- O menu ganha um campo **"código da luta"**, com o botão IR (ou Enter). O campo ignora maiúsculas, espaços e acentos. Um código inválido mostra "código inválido".
- Começar por um código conta cada luta pulada como vencida:
  - dá a arma de recompensa (a pistola, se o Aríete ficou para trás);
  - dá **uma melhoria sorteada** entre as três que seriam oferecidas.
  - A vida começa cheia.
- Códigos:

| Luta | Nome | Código |
|---|---|---|
| 1 | Aquecimento | NEON |
| 2 | Dupla | FAISCA |
| 3 | Escudeiros | MURALHA |
| 4 | O Aríete (chefe) | CHIFRE |
| 5 | Pólvora | GATILHO |
| 6 | Veteranos | CICATRIZ |
| 7 | Elite | CROMO |
| 8 | A Rainha do Anel (chefe) | COROA |

## 3. Consequências
- Não há salvamento: o código é a forma de voltar a um ponto da campanha.
- As melhorias de quem pula são sorteadas, não escolhidas. Isso é proposital, para manter o espírito roguelite.
