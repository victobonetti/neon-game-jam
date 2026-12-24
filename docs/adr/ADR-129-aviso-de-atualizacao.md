# ADR-129 — O aviso de atualização fala sempre

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-24 |
| **Revisa** | ADR-126 (quando procura e o que mostra) |

## 1. Contexto
O jogo só procurava versão nova ao abrir o menu e, se falhasse, não dizia nada: parado na 0.3.0, não dava para saber por quê.

## 2. Decisão
- Com o menu aberto, pergunta ao site a cada 60 s, com o horário no endereço para não receber a resposta guardada.
- A primeira busca mostra PROCURANDO ATUALIZAÇÃO e, sem novidade, VERSÃO EM DIA por 5 s. As de rotina só falam se acharem versão nova.
- Falhou na primeira busca ou na descarga: o aviso diz, e clicar tenta de novo.
- O botão diz para qual versão vai.

## 3. Consequências
- Quem joga sem internet vê o aviso de falha no canto do menu.
- Durante a luta continua sem procurar nem mostrar nada; só a descarga já começada segue.
