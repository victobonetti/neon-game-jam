# ADR-06 — Estrutura de pastas por feature e convenções de código

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-19 |
| **Relacionados** | ADR-02, ADR-12, docs/guias/convencoes.md |

## 1. Contexto
No legado, todos os scripts, shaders e assets ficam soltos na raiz do projeto, com nomes em português poético (`vespera`, `oficina`, `cume`, `selo`) que não revelam a função. Encontrar onde fica o "freio" ou a "HUD" exige ler o código.

## 2. Análise de requisitos
| ID | Tipo | Requisito | Prioridade |
|---|---|---|---|
| R-01 | Não funcional | Achar o código de uma feature pelo nome da pasta | Must |
| R-02 | Não funcional | Separar o projeto Godot da documentação e do CI | Must |
| R-03 | Não funcional | Nomes compatíveis com as convenções oficiais do Godot | Should |
| R-04 | Não funcional | A documentação fica acessível ao time e ao amigo autor do legado (falantes de português) | Must |

## 3. Opções consideradas
- **Por tipo** (`scripts/`, `scenes/`, `materials/`): comum, mas espalha uma feature em várias pastas.
- **Por feature** (`src/vehicle/` com cena, script e recursos juntos): coesão alta.
- **Idioma do código:** português (como no legado) ou inglês (padrão da engine, das APIs e da comunidade).

## 4. Decisão
**Estrutura do repositório**
```
/                     raiz do repositório
├─ game/              projeto Godot (abrir game/project.godot)
│  ├─ src/<feature>/  cenas + scripts + recursos de cada sistema
│  ├─ assets/         arte, modelos, áudio, fontes e shaders compartilhados
│  └─ tests/          testes headless (ADR-10)
├─ docs/              documentação (ADRs, legado, visão, guias)
├─ Legado/            protótipo original, somente leitura (ADR-02)
└─ .github/workflows/ CI/CD (ADR-08)
```
As features iniciais são: `boot`, `core`, `vehicle`, `joust`, `ai`, `tracks`, `characters`, `ui` e `fx`. Cada pasta tem um README explicando a responsabilidade e o equivalente no legado.

**Idioma**
- **Código em inglês:** identificadores, nomes de arquivos, nós e sinais.
- **Comentários de código e documentação em português.**
- Textos de interface saem de arquivos de tradução desde o início (pt-BR primeiro).

**Convenções**, seguindo o guia de estilo oficial do GDScript:
- Arquivos e pastas em `snake_case`; `class_name` em `PascalCase`; constantes em `UPPER_SNAKE`.
- Membros privados com prefixo `_`.
- Uma cena por arquivo `.tscn`, com o script de mesmo nome ao lado.
- Os arquivos `.uid` gerados pelo Godot 4.4+ **são versionados**.

## 5. Consequências
- **Positivas:** navegação óbvia, alinhamento com a documentação oficial do Godot.
- **Negativas:** mistura de idiomas (código em inglês, docs em português). É aceita conscientemente.

## 6. Como verificar
Revisão de PR. Uma pasta nova em `src/` exige README.

## 7. Quando revisitar
Se o time decidir internacionalizar a documentação.
