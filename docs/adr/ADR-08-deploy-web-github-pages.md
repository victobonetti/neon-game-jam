# ADR-08 — Build web automático e deploy no GitHub Pages

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-19 |
| **Relacionados** | ADR-03, ADR-04, `.github/workflows/deploy-web.yml`, docs/guias/deploy.md |

## 1. Contexto
O legado só gera um executável Windows, montado à mão. Para playtests frequentes com amigos e testers, um link no navegador elimina instalação e fricção. O repositório é público, então o GitHub Pages está disponível sem custo.

## 2. Análise de requisitos
| ID | Tipo | Requisito | Prioridade |
|---|---|---|---|
| R-01 | Funcional | Todo push em `main` publica o build web automaticamente | Must |
| R-02 | Funcional | PRs geram o build (validação) sem publicar | Should |
| R-03 | Restrição | O GitHub Pages **não permite configurar cabeçalhos HTTP** (COOP/COEP), necessários para `SharedArrayBuffer` | Must |
| R-04 | Não funcional | Build reproduzível com versão fixa da engine | Must |
| R-05 | Não funcional | CI rápido: evitar baixar ~1,3 GB de templates a cada execução | Should |
| R-06 | Funcional | Disparo manual possível | Could |

## 3. Opções consideradas
**Hospedagem:**
- **GitHub Pages:** gratuito, integrado; sem cabeçalhos customizados (R-03).
- **itch.io:** suporta `SharedArrayBuffer`, mas exige conta, API key (butler) e fica fora do GitHub.
- **Netlify / Cloudflare Pages:** permitem cabeçalhos, mas são mais uma conta e mais um segredo.

**Threads no export web:**
- **Com threads:** melhor desempenho de áudio e física, mas exige COOP/COEP. No Pages, só com um service worker de contorno (`coi-serviceworker`), que é frágil e recarrega a página.
- **Sem threads (`thread_support=false`):** funciona em qualquer hospedagem estática. É o padrão recomendado pelo Godot 4.3+ para hospedagem genérica.

**Ferramenta de build:**
- **Download oficial do Godot + templates no workflow:** sem dependência de actions de terceiros. A versão fica explícita.
- **Actions/containers da comunidade** (por exemplo, imagens Docker com Godot): mais simples, mas dependem de manutenção externa.

## 4. Decisão
- **GitHub Pages**, publicado via **GitHub Actions** (`actions/upload-pages-artifact` + `actions/deploy-pages`).
- **Export web sem threads** (`variant/thread_support=false`) e sem extensões.
- Workflow `.github/workflows/deploy-web.yml`:
  1. dispara em push para `main` e em PR (com filtro de caminho `game/**` e o próprio workflow), além de `workflow_dispatch`;
  2. baixa o editor Linux e o pacote de templates oficiais de `godotengine/godot-builds`, **extraindo só os templates web sem threads** (cerca de 20 MB dos 1,3 GB);
  3. guarda em cache o editor e os templates por versão (`actions/cache`);
  4. `--import` e depois `--export-release "Web"` para `build/web/index.html`;
  5. publica como artefato do Pages. O job `deploy` só roda em `main`.
- O preset de export fica versionado em `game/export_presets.cfg` (sem credenciais; `export_credentials.cfg` está no `.gitignore`).

**Configuração única no repositório (manual):** *Settings → Pages → Build and deployment → Source: GitHub Actions*.

## 5. Consequências
- **Positivas:** link sempre atualizado, zero segredos, build verificado em todo PR.
- **Negativas:** sem threads, áudio e física concorrem com a renderização na thread principal. Isso exige vigiar o desempenho (ADR-05).
- **Risco:** a URL dos assets do Godot mudar. **Mitigação:** a versão e a URL estão centralizadas em `env` no workflow.

## 6. Como verificar
- Em 2026-12-19 o pipeline foi reproduzido localmente (mesmos comandos, Godot 4.8): o export gerou `index.html`, `.wasm` (~32 MB) e `.pck`, e a página abriu no Chromium headless com "WebGL 2.0, single-threaded".
- Em `main`, o job `deploy` publica em `https://<usuario>.github.io/<repositorio>/`.

## 7. Quando revisitar
Se o desempenho sem threads ficar insuficiente: avaliar `coi-serviceworker` ou migrar a hospedagem para itch.io ou Cloudflare com cabeçalhos COOP/COEP. Revisitar também quando houver builds desktop (Windows, Linux, macOS) como artefatos de release.
