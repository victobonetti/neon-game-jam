# ADR-121 — Fim da direção pela inclinação do celular

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-24 |
| **Revisa** | ADR-18 (inclinação como direção), ADR-28 R-05 (inclinação como opção), ADR-117 (painel) |

## 1. Contexto
Virar inclinando o aparelho falhou no playtest e, desde o ADR-28, era só uma opção desligada por padrão. O responsável pediu a remoção e disse que ela nunca mais será usada.

## 2. Decisão
- No celular, a direção vem só do polegar esquerdo na tela.
- Saem o leitor do sensor, as contas de inclinação, o teste descartável do M1 (`spike/`) e os botões DIREÇÃO, CALIBRAR INCLINAÇÃO e INVERTER INCLINAÇÃO.
- **Fica** a trava da tela em paisagem com tela cheia no primeiro toque, que morava no mesmo arquivo. Agora é `ScreenLock`.

## 3. Consequências
- Quem tinha a inclinação ligada passa a virar pelo toque sem precisar fazer nada. O que ficou salvo no aparelho é ignorado.
- O jogo não pede mais permissão de sensor no iPhone nem lê o sensor a cada quadro.
