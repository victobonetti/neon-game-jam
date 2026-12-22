# Servidor do duelo online

O jogo no GitHub Pages precisa de um servidor à parte para o duelo (ADR-76). Sem ele, só o DUELO
ONLINE fica indisponível.

**No ar em** `wss://justa-de-neon-pvp.onrender.com` (Render, plano gratuito). É o endereço padrão do jogo,
em `game/project.godot` (`neon/pvp/server_url`).

## Colocar no ar com o Render

1. Entre em <https://dashboard.render.com> com a sua conta do GitHub.
2. **New → Blueprint**, escolha o repositório `neon-game-jam` e confirme. O Render lê o
   `render.yaml` e constrói a imagem.
3. Copie o endereço do serviço, algo como `https://justa-de-neon-pvp.onrender.com`.
4. Teste já: abra o jogo com `?servidor=ENDEREÇO` no fim do link, ou cole no campo SERVIDOR do lobby.
5. Para valer para todo mundo, troque o endereço em `game/project.godot`. Ou, sem mexer no código: no GitHub, **Settings → Secrets and variables → Actions → Variables
   → New repository variable**, nome `PVP_SERVER_URL`, valor `wss://justa-de-neon-pvp.onrender.com`.
   Depois rode **Actions → Deploy Web → Run workflow**.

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

No jogo aberto pelo editor, use `localhost:9080` no campo SERVIDOR.

## Conferir se está de pé

```bash
godot --headless --path game --script res://tests/net/server_smoke.gd -- --url=wss://ENDEREÇO
```

O servidor e a página saem do mesmo commit da `main`. Se as versões divergirem por um instante
durante uma publicação, o lobby pede para recarregar.
