# ADR-133 — Teclas configuráveis no PC

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-24 |
| **Revisa** | ADR-32 (legenda), ADR-34 e ADR-35 (botões do mouse fixos), ADR-36 (M da música) |

## 1. Contexto
O responsável pediu que, no PC, dê para escolher o que cada tecla faz.

## 2. Decisão
- Configurações → **TECLAS E MOUSE**: 17 ações, dois lugares cada. Vale tecla ou botão do mouse (esquerdo, direito, roda, laterais).
- Escolher algo que já é de outra ação **troca** as duas, com aviso. Esc desiste, Delete esvazia, e há RESTAURAR PADRÃO.
- `KeyBindings` é a fonte: põe as teclas no InputMap e guarda em `user://settings.cfg`. Botões do mouse só valem com o cursor preso; antes disso o clique é da tela.
- A legenda, o tutorial e as dicas mostram a tecla escolhida.
- **Fixos:** Esc pausa, a roda girando troca de arma, 1/2/3 e Q/W/E nas cartas.
- **Recusadas:** F1 a F35 e a tecla do sistema; no navegador, também Ctrl, Alt e Tab (Ctrl + W fecharia a aba).
- N e B do tutorial cedem a vez se viraram comando.

## 3. Consequências
- O controle continua com os botões de sempre.
- Cada aparelho tem as suas teclas.
