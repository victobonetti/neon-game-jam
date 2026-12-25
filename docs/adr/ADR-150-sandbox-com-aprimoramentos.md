# ADR-150 — Sandbox com aprimoramentos à vontade, no mapa do tutorial

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-25 |
| **Revisa** | ADR-66 (o sandbox era no anel e sem melhorias) |
| **Relacionados** | ADR-114 (mapa do tutorial), ADR-141 (cartas) |

## 1. Contexto
O responsável quer ligar quantos aprimoramentos quiser no sandbox, e que ele seja no mapa do tutorial.

## 2. Decisão
- O sandbox usa o mapa do tutorial (`treino`): limpo e leve, bom para ver a arma.
- O botão no alto da tela, a tecla **U** ou SELECT no controle abrem os **aprimoramentos**. O jogo para enquanto o painel está aberto e tudo vale ao fechar.
- Os assuntos ficam à esquerda (piloto e moto, skill e cada arma) e as cartas de cada um à direita. Clicar liga e desliga. Há botões para ligar os do assunto, ligar tudo e limpar tudo.
- **Sem limite e sem par proibido:** valem juntas até as que a corrida não deixa sair com outra.
- Ficam de fora só as de efeito imediato (REMENDO, PACTO DE NEON e PILHAGEM) e as de outra skill.
- A escolha continua guardada até fechar o jogo.

## 3. Consequências
- `SandboxRun` refaz os números do zero a cada mudança: desligar desfaz por inteiro.
- Combinações do sandbox podem ser mais fortes que qualquer corrida possível: não servem de medida de balanceamento.
