# ADR-128 — Servidor online atualizado pelo CI

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-24 |
| **Revisa** | ADR-76 (publicação do servidor) |

## 1. Contexto
O auto-deploy do Render está ligado, mas nunca disparou: cada mudança no servidor pedia um deploy à mão. A causa provável é o serviço ler o repositório pelo endereço público, caso em que o Render não recebe aviso dos commits.

## 2. Decisão
- Na main, depois dos testes do jogo e da imagem do servidor, o CI chama o **Deploy Hook** do Render.
- Só chama se algo do servidor mudou (`game/`, menos os testes, ou o Dockerfile): cada deploy derruba as partidas em curso. Rodando o workflow à mão, chama sempre.
- O endereço do hook é secreto: fica em `RENDER_DEPLOY_HOOK`, nos segredos do GitHub Actions. Sem ele, o job avisa e o resto publica normalmente.

## 3. Consequências
- O CI sabe que o Render aceitou o pedido, não que o deploy terminou: isso aparece em **Events**, no painel.
- Se um dia o GitHub for conectado ao Render, desligar um dos dois, para não haver dois deploys por merge.
