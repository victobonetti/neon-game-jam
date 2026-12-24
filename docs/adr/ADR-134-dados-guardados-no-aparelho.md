# ADR-134 — Corrida e histórico guardados no aparelho

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-24 |
| **Revisa** | ADR-64 (a corrida só vivia na memória), ADR-123 (quinto item no menu) |

## 1. Contexto
O responsável pediu para guardar dados: continuar a corrida do roguelike, histórico do online. Perguntou se haveria banco de dados.

## 2. Decisão
**Sem banco por enquanto: arquivos no aparelho** (`user://`; no navegador, IndexedDB). Sem login nem custo, e funciona sem internet.

### Corrida (`RunSave`, `corrida.cfg`)
- Grava no começo de cada luta, com as cartas na mesa e a cada troca de carta. Guarda também o estado do sorteio: sair e voltar não muda as cartas.
- ROGUELIKE com corrida guardada pergunta: CONTINUAR ou NOVA CORRIDA.
- Sair no meio de uma luta volta ao começo dela. Cair apaga na hora da queda.
- Melhorias e armas são guardadas pelo nome. O que saiu do jogo numa atualização é ignorado; arquivo ilegível conta como nenhum.

### Histórico (`History`, `historico.cfg`)
- Item HISTÓRICO no menu, com abas ONLINE e ROGUELIKE: recordes e as últimas 50 de cada.
- Online: resultado, modo, placar e rivais. Sair ou cair no meio entra como SAIU e zera a sequência.
- Roguelike: até que luta foi e com que armas.

## 3. Consequências
- O save não passa de um aparelho para outro, nem do navegador para o .exe. Limpar os dados do site apaga tudo.
- Fechar o jogo logo antes de cair permite repetir a luta. Aceito: sem servidor não há como impedir.
- Conta, ranking global ou save em vários aparelhos pedem banco e login. Os registros já são dicionários simples, prontos para enviar.
