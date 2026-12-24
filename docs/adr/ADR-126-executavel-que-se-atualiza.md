# ADR-126 — Executável do Windows que se atualiza sozinho

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-24 |
| **Revisa** | ADR-08 (publicação), ADR-20 e índice (releases desktop) |

## 1. Contexto
O .exe era exportado à mão e baixado de novo a cada versão. O responsável pediu atualização automática.

## 2. Decisão
- **Publicação.** Cada merge na main exporta também o .exe e o publica no mesmo GitHub Pages, em `desktop/JustaDeNeon.zip`, com um `latest.json`: número (o da execução do CI), versão, arquivo e SHA-256.
- **No jogo.** O menu consulta o `latest.json`. Se houver número maior, baixa em segundo plano, confere o hash e guarda. O jogador clica em ATUALIZAR E REINICIAR ou, sem clicar, a versão nova entra na próxima abertura.
- **Troca.** O Windows não deixa escrever num programa aberto, mas deixa renomeá-lo: o atual vira `.old`, o novo toma o nome dele e abre. Se algo falhar no meio, o atual volta. O `.old` é apagado depois.
- **Quem não se atualiza:** a web (já é a última), o editor e exportações manuais, que não têm número.

**Descartados:** abrir um pacote novo com `--main-pack` (os executáveis de release do Godot 4.8 recusam); `.pck` separado ao lado do .exe (dois arquivos para o jogador, e o motor não se atualiza); GitHub Releases (exigiria dar escrita no repositório ao CI).

## 3. Teste
O CI abre num Windows de verdade uma versão antiga apontada para a nova e só publica se ela virar a nova. O mesmo ciclo foi testado no Linux.

## 4. Consequências
- **Quem já tem um .exe precisa baixar uma última vez**: os antigos não sabem se atualizar.
- Cada atualização baixa cerca de 53 MB.
- O .exe não é assinado: o SmartScreen pode avisar no primeiro download.
- A segurança é a do HTTPS e da conta do GitHub: o hash pega arquivo corrompido, não um site invadido.
- Numa pasta sem permissão de escrita (como Arquivos de Programas), o botão leva ao download.
