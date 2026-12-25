# ADR-155 — Bots que jogam como jogadores no online

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-25 |
| **Relacionados** | ADR-76 (servidor), ADR-78 (caçada), ADR-104 (regras da sala), ADR-134 (histórico) |

## 1. Contexto
O responsável pediu duelo contra bot, um ou mais, para testar o modo online, com bots que agem como jogadores.

## 2. Decisão
- **Onde:** no menu online, CONTRA BOTS abre uma sala fechada já cheia deles (duelo 1, arena e caçada 3). O dono muda as regras
  e começa. Em qualquer sala fechada, tocar num lugar vazio põe um bot e tocar num bot o tira. Quem entra com o código toma o lugar de um.
- **Como jogam:** `PvpBot` ocupa um lugar da sala como qualquer conexão. Pilota a própria moto e manda as mesmas fotos e
  tiros. O servidor confere pente, cadência e carga dele com o mesmo código. Vida e dano são iguais aos de todos.
- **O que fazem:** sorteiam classe e armas, escolhem cartas, usam a skill, pegam esfera e caixas e voltam para a zona.
- **Mira:** segue o alvo com erro de 1,3°, maior ao começar a mirar. Sem a ajuda de mira que os jogadores têm.
- **Partida rápida** não tem bots. **Histórico:** partida com bot não conta.

## 3. Consequências
- A direção é a do `RivalBrain`, da campanha. Eles não desviam da nuke nem do buraco negro.
- As cartas são escolhidas ao acaso.
- Há uma dificuldade só. A força deles ainda não foi medida contra gente.
- Eles rodam no servidor e gastam processador lá.
- `PvpWire.VERSION` = 22.
