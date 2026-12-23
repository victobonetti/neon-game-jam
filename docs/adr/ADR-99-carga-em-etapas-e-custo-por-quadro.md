# ADR-99 — Carga em etapas e menos custo por quadro

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-23 |
| **Revisa** | ADR-75 (aquecimento), ADR-83 (qualidade automática) |
| **Relacionados** | ADR-31 (web), ADR-98 (combate) |

## 1. Contexto
Depois de escolher a skill, a tela ficava parada por muito tempo no navegador, e a luta travava. A web roda numa linha só: carregar scripts, modelos e cenário e compilar todos os shaders acontecia em poucos quadros gigantes.

## 2. Decisão
**Carga (`MatchLoader` e `LoadCover`).** Uma capa com barra e dica aparece antes de qualquer trabalho. A luta é montada em etapas de cerca de 10 ms por quadro: scripts, sons, texturas, modelos e o cenário em até 36 partes. O menu adianta sons e scripts enquanto está aberto. O cenário fica guardado para a próxima luta no mesmo mapa.

**Aquecimento.** A sessão entra escondida e os shaders compilam em lotes que se ajustam ao aparelho: um por quadro onde compilar é lento, até 16 onde é rápido. O que já compilou numa luta não repete na outra.

**Por quadro.**
- Física a 60 passos por segundo na web, no celular e em máquina lenta (120 no resto). Os golpes são varridos entre dois passos.
- Web e celular começam um degrau de qualidade abaixo, e o jogo lembra onde parou.
- Torcedor a mais de 55 m usa uma malha de 16 triângulos.
- A barra de armas e as dicas não se redesenham mais em todo quadro.

## 3. Medição
Chromium com placa de vídeo simulada pelo processador, do clique na skill até a luta. Os tempos são muito piores que num computador comum, mas a comparação vale:

| | Antes | Agora |
|---|---|---|
| Maiores paradas | 7,3 s, 4,9 s e 4,0 s | 1,7 a 1,9 s, 1,4 s e 1,0 a 1,2 s |
| Quadro médio na luta | 248 ms | 185 ms |

Sem vídeo, só a lógica: a maior parada caiu de 1.568 para 158 ms, e a próxima luta no mesmo mapa monta em 0,2 s.

## 4. Consequências
- O tempo total de carga da primeira luta é parecido com o de antes. O que muda é não congelar. As seguintes são bem mais rápidas.
- Alguns shaders sozinhos ainda custam uma parada curta onde compilar é lento: não dá para dividir um shader.
- Script ou modelo novo da luta deve entrar nas listas de `MatchLoader`; um teste confere que os caminhos existem.

## 5. Correção (2026-12-23)
O cenário guardado recebia o nome do mapa dado pela sessão, que já respondia pela próxima luta: o anel entrava na Serra e no Brejo, com a colisão do mapa novo. Agora o nome vem do próprio cenário (`MatchLoader.map_of`), e um teste cobre a troca entre os três mapas.
