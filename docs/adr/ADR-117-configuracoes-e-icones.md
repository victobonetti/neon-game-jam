# ADR-117 — Painel de configurações e armas em ícones

| Campo | Valor |
|---|---|
| **Status** | Aceito (painel revisado pelo ADR-123) |
| **Data** | 2026-12-24 |
| **Revisa** | ADR-107 (painel VÍDEO), ADR-95 (botão VISÃO), ADR-32 (legenda dos comandos), ADR-54 e ADR-56 (barra de armas) |

## 1. Contexto
O responsável pelo projeto pediu uma tela limpa durante a luta: poder desligar a legenda dos comandos, levar a terceira pessoa para o menu de configurações e trocar o texto da seleção de armas por ícones. Havia até seis botões de texto no alto da tela.

## 2. Decisão
- **Um botão só** na luta: a engrenagem (`gear_button.gd`). Ela abre **CONFIGURAÇÕES** (`settings_panel.gd`, antes VÍDEO), também na tela de início: visão, ajuda dos comandos, direção do celular (com calibrar e inverter), qualidade, tela cheia, FPS e a saída da partida.
- **Ajuda dos comandos** ligada por padrão; a escolha fica no aparelho (`ViewMode.hints`).
- **Esc abre o painel**, com o jogo parado, em vez de encerrar a corrida na hora. No online o jogo não para, e sair continua pedindo confirmação.
- A tecla **V** segue trocando a visão.
- **Armas em ícones** (`weapon_icon.gd`): dez silhuetas desenhadas em traço. Junto delas, só a tecla, a munição (número ou pontos) e a barra de carga ou recarga. O escudo ao lado diz se há couraça, sem palavra. No celular os botões têm o mesmo desenho e o mesmo lugar.
- Vida, moto e energia, na terceira pessoa, também com ícone. O tanque de fogo só aparece embaixo com a arma na mão; guardada, está no ícone dela.

## 3. Consequências
- Quem joga pela primeira vez perde o nome da arma na luta; ele continua na escolha de armas, com o modelo em 3D.
