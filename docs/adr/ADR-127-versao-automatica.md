# ADR-127 — Versão que sobe sozinha a cada publicação

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-24 |
| **Revisa** | ADR-126 (número da versão) |

## 1. Contexto
O jogo ficou em 0.2.0 por muitas publicações. O responsável pediu para sempre subir a versão, de preferência sozinha.

## 2. Decisão
- **Último número: automático.** A cada publicação o CI conta os merges na main desde o que mudou a linha `config/version`: 0.3.0, 0.3.1, 0.3.2.
- **Maior e menor: à mão**, em `project.godot`, quando entra novidade grande. Mudar para 0.4.0 recomeça a contagem.
- **Build:** o número da execução do CI continua sendo o que o jogo compara para se atualizar.
- O rodapé do menu mostra os dois, no navegador e no .exe: `v0.3.1 (202)`.
- O CI escreve a versão só na cópia que exporta. Nada volta para o repositório: sem commit automático nem permissão de escrita.

## 3. Consequências
- Rodando pelo editor, aparece a versão do arquivo, sem build.
- Um merge só de documentação não publica, mas conta: a versão pode pular um número.
- A regra está em `tools/desktop/stamp.sh`.
- Toda versão tem notas para quem joga (ADR-157).
