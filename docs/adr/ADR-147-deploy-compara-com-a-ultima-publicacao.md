# ADR-147 — O deploy do servidor compara com a última publicação que deu certo

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-25 |
| **Revisa** | ADR-128 (Deploy Hook do Render) |

## 1. Contexto
O CI só pede deploy ao Render quando o servidor muda, e olhava apenas o último merge. Uma publicação que mudava o servidor falhou nos testes, e a seguinte só mexia em testes: o site foi para a versão nova e o servidor ficou na antiga. Como as versões da rede não se misturam, o online parou.

## 2. Decisão
- A comparação passa a ser entre o commit atual e o da última execução do Deploy Web na `main` que terminou bem.
- Sem essa informação (API fora do ar, histórico perdido), pede o deploy: reiniciar à toa é melhor que deixar o online parado.
- Rodar o workflow à mão continua pedindo sempre.
