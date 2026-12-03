# gustavo-mendes

Site pessoal (Hugo, sem tema de terceiros, sem Node) com visual 8 bits. PT na raiz, EN em `/en/`.

## Rodar local

```bash
brew install hugo          # Hugo extended; o projeto foi validado com 0.171.0
hugo server -D             # http://localhost:1313/gustavo-mendes/ (com rascunhos)
hugo --gc --minify --panicOnWarning --baseURL "https://gustamms.github.io/gustavo-mendes/" -d /tmp/site   # build de produção
```

## Onde editar

| O que | Arquivo |
|---|---|
| Experiência (cargos, empresas, "Fases iniciais") | `data/experience.yaml` |
| High scores da Experiência | `data/highscores.yaml` |
| Projetos | `data/projects.yaml` |
| Formação e certificações | `data/education.yaml` |
| Stack do Sobre | `data/stack.yaml` |
| Textos de Sobre / páginas | `content/sobre/index.md` (PT) e `index.en.md` (EN) |
| Strings de interface | `i18n/pt.toml` e `i18n/en.toml` |
| Links sociais, imagem OG | `config/_default/params.toml` |

Campos traduzíveis nos YAMLs são mapas `{ pt: "...", en: "..." }`; se faltar `en`, aparece o PT. Campos obrigatórios ausentes quebram o build com mensagem clara.

## Novo post

```bash
hugo new content posts/meu-post/index.md   # usa archetypes/posts.md (draft: true)
```

Para traduzir, crie `index.en.md` na mesma pasta. Posts só em PT aparecem na lista EN com selo "PT".

## Estrutura

- `layouts/`: templates próprios (`_partials/`, `_shortcodes/`, `_markup/`).
- `assets/css`, `assets/js`, `assets/sprites`, `assets/img`: processados pelo Hugo Pipes (minify + fingerprint). JS via `js.Build` (esbuild embutido).
- `static/`: fontes (Pixelify Sans e Press Start 2P, SIL OFL 1.1, subsetadas), favicon, imagem OG.
- Sons: Web Audio (síntese, sem arquivos), carregados só ao ligar o som. Easter egg: código Konami ou 5 toques no logo.

Créditos de fontes: Pixelify Sans e Press Start 2P, SIL OFL 1.1 (licenças em `static/fonts/`).

## Deploy

Hospedagem: GitHub Pages (`https://gustamms.github.io/gustavo-mendes/`), publicado por `.github/workflows/hugo.yml`. Hugo 0.171.0 extended é baixado com verificação de sha256; não há Node, Sass nem submodules no build.

**Pré-requisito manual (uma vez):** em GitHub > Settings > Pages > Build and deployment > Source, escolha **GitHub Actions**.

### Como funciona

| Gatilho | O que roda |
|---|---|
| Pull request para `master` | `build` + `checks` (html-validate, lychee offline, `scripts/qa/check-site.sh`). **Sem deploy.** |
| Push em `master` | `build` + `checks` + `deploy` |
| Agendado (diário, 07:15 UTC = 04:15 em Brasília) | igual ao push; publica posts com `date` futura que já venceu |
| Manual (Actions > Run workflow) | igual ao push |

O build usa `--minify --gc --panicOnWarning`: qualquer aviso do Hugo (campo obrigatório ausente em `data/`, link de i18n quebrado etc.) derruba o build, e o `deploy` só roda se `build` e `checks` passarem.

Supply chain: todas as actions são pinadas por SHA de commit (versão no comentário) e o Dependabot (`.github/dependabot.yml`) abre um PR semanal agrupado para atualizá-las.

### Agendar um post

1. Crie o post com `date` futura (ex.: `date: 2026-12-20T09:00:00-03:00`) e `draft: false`.
2. Faça merge na `master`. O post **não** aparece ainda (Hugo ignora datas futuras).
3. No primeiro build agendado após essa data (até 24 h; o cron roda 04:15 BRT) o post entra no ar. Para antecipar, rode o workflow manualmente depois do horário. Para um horário exato, use "Run workflow" no momento desejado.

Atenção: `draft: true` nunca é publicado, mesmo com a data vencida.

### Rodar localmente

```bash
brew install hugo
hugo server -D        # com rascunhos e datas futuras: -D -F
hugo --gc --minify --panicOnWarning --baseURL "https://gustamms.github.io/gustavo-mendes/" -d "$TMPDIR/site"   # equivalente ao CI
```

### Rollback

- **Rápido (sem commit):** Actions > escolha uma execução verde anterior do workflow na `master` > "Re-run all jobs". Isso reconstrói aquele commit e republica. Atenção: reexecutar refaz o build com o código daquele commit, não reaproveita o artefato antigo.
- **Definitivo:** `git revert <sha>` do commit problemático, push/PR para `master`; o deploy roda sozinho.
- Se um PR já mergeado quebrou apenas o conteúdo, reverta o commit; o histórico da `master` continua linear e auditável.
