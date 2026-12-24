# Servidor do jogo online

O jogo no GitHub Pages precisa de um servidor à parte para os modos online: duelo, arena e
caçada (ADR-76, ADR-78). Sem ele, só esses ficam indisponíveis.

**No ar em** `wss://justa-de-neon-pvp.onrender.com` (Render, plano gratuito). O jogo já sai apontando
para ele: quem joga não configura nada (ADR-79).

## Colocar no ar com o Render

1. Entre em <https://dashboard.render.com> com a sua conta do GitHub.
2. **New → Blueprint**, escolha o repositório `neon-game-jam` e confirme. O Render lê o
   `render.yaml` e constrói a imagem.
3. Copie o endereço do serviço, algo como `https://justa-de-neon-pvp.onrender.com`.
4. Teste: abra o jogo com `?servidor=ENDEREÇO` no fim do link.
5. Para valer para todo mundo, troque `pvp/server_url` em `game/project.godot`. É o único lugar.

O plano gratuito dorme depois de 15 minutos sem ninguém e leva cerca de um minuto para acordar; o
lobby espera e avisa. A máquina dele é fraca: serve para jogar com amigos. Para muita gente ao mesmo
tempo, troque `plan: free` por um pago.

## Em qualquer lugar com Docker

```bash
docker build -f server.Dockerfile -t neon-pvp . && docker run -d -p 9080:9080 neon-pvp
```

A página do jogo é `https`, então o navegador só aceita `wss://`: ponha um proxy com certificado na
frente (Caddy, nginx, Cloudflare Tunnel). A porta vem da variável `PORT`.

## Na sua máquina

```bash
godot --headless --path game res://src/net/pvp_server.tscn
```

E, em `game/project.godot`, `pvp/server_url="ws://localhost:9080"` enquanto testa (não envie essa troca).
No navegador, basta `?servidor=ws://localhost:9080` no link do jogo servido por `http`.

## Atualização automática no Render (ADR-128)

O CI pede o deploy depois dos testes, a cada merge na `main` que mude o servidor. Configurar uma vez:

1. No Render, em **Settings → Deploy → Deploy Hook**, copie o endereço (ou gere outro com **Regenerate hook**).
2. No GitHub, em **Settings → Secrets and variables → Actions**, crie o segredo `RENDER_DEPLOY_HOOK` com ele.
3. Em **Actions → Deploy Web → Run workflow**, rode na `main` para testar.

O endereço é uma senha: não vai em commit, issue nem conversa. Se vazar, gere outro e troque o segredo.

## Conferir se está de pé

```bash
godot --headless --path game --script res://tests/net/server_smoke.gd -- --url=wss://ENDEREÇO
```

Com `--mode=arena --players=4` ou `--mode=cacada --players=3`, testa os outros modos.

O servidor e a página saem do mesmo commit da `main`. Se as versões divergirem por um instante
durante uma publicação, o lobby pede para recarregar.

Se o aviso continuar minutos depois de recarregar, foi o servidor que ficou para trás: no painel do
Render, abra o serviço, veja em **Events** por que a última publicação não saiu e use
**Manual Deploy → Deploy latest commit**.
