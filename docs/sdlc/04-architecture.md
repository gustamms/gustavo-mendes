# 04 — Arquitetura: redesign 8 bits do site pessoal

> Fase: Arquitetura · Data: 2026-12-02 · Base: `00-inputs.md`, `00-linkedin-profile.md`, `01-discovery.md` (seção 10 aprovada), inspeção do repositório e do site publicado.
> Status: **proposta, aguardando aprovação do usuário** (ver seção 11).
> A UX (`02-ux.md`) está sendo feita em paralelo. Esta arquitetura não depende dela: define fronteiras (onde fica CSS, fontes, sons, dados) e orçamentos (peso, JS, fontes), não a aparência.

---

## 0. Achados da inspeção (verificados em 2026-12-02)

| # | Achado | Evidência | Consequência |
|---|---|---|---|
| A1 | **O post `localstack-s3-como-usar` nunca foi publicado.** Tem `date: 2025-08-25`, mas o commit (e o último deploy) é de 2025-08-14. Hugo não publica datas futuras (`buildFuture = false`) e o deploy só roda em push. | `curl .../posts/localstack-s3-como-usar/` → **404**; ausente do `sitemap.xml` publicado. | A "URL antiga" desse post não existe em produção. Qualquer build novo o publica. Datas futuras exigem um build agendado (ver ADR-007). |
| A2 | Submodule `themes/lowkey` não inicializado localmente (pasta vazia); `.gitmodules` lista também `themes/enchanted-lowkey`, que não existe na árvore. | `git submodule status` → `-b35362d themes/lowkey`. | Hoje não dá para buildar localmente sem `git submodule update --init`. Remover os dois. |
| A3 | Config duplicada: `hugo.toml`/`menus.toml`/`params.toml` na raiz (exemplo do tema, `theme = 'enchanted-lowkey'`, `baseURL = example.org`) + `config/_default/` (a real). | Arquivos. | Ambiguidade de qual config vale. Manter só `config/_default/`. |
| A4 | Lixo versionado: `public/` (241 arquivos), `node_modules/` (4.101 arquivos), `resources/_gen/`, `.idea/`, `.DS_Store`, `.hugo_build.lock`. Não existe `.gitignore`. | `git ls-files`. | Remover do índice e criar `.gitignore`. |
| A5 | O site publicado já sofre com subpath: `<link rel=robots href=/robots.txt>` aponta para a raiz do domínio; e carrega MathJax 2.7 de CDN em todas as páginas. | HTML de `https://gustamms.github.io/gustavo-mendes/`. | Regra de URL (seção 5.3) e "zero JS de terceiros". |
| A6 | URLs hoje em produção: `/`, `/posts/`, `/posts/kafka-como-comecar/`, `/posts/markdown-cheat-sheet/`, `/categories/` + termos (`kafka`, `hello`, `css`, `javascript`, `uncategories`), `/tags/`, `/about/`, `/index.xml`, `/sitemap.xml`. | `sitemap.xml` publicado. | Base do plano de redirects (seção 5.4). |
| A7 | Hugo **não está instalado** localmente (`hugo: command not found`); Node v26 está. Última versão do Hugo: **v0.171.0** (API de releases do GitHub). O CI usa 0.124.1. | `hugo version`, `node --version`. | Instalar com `brew install hugo`. Pinar versão no CI. Upgrade 0.124 → 0.171 tem depreciações (seção 5.1). |
| A8 | Imagem de perfil original só existe em `public/img/profile-picture.jpg` (o tema que a continha não está no repo). | `find`. | Copiar para `assets/img/` **antes** de remover `public/`. |
| A9 | Experiência tem empresa com **vários cargos** (PicPay: 4 cargos de 2021 a hoje). | `00-linkedin-profile.md`. | Schema `empresa → roles[]` (seção 3.1). |

---

## 1. Visão geral

Site 100% estático. Não há backend, API, banco nem segredos. O "sistema" é um gerador estático rodando no GitHub Actions, que transforma arquivos versionados (Markdown + YAML + assets) em HTML/CSS/JS publicados no GitHub Pages.

```mermaid
flowchart LR
  subgraph Repo["Repositório (master)"]
    C["content/\nposts .md, páginas\n(pt e .en.md)"]
    D["data/\nexperience.yaml\nprojects.yaml\neducation.yaml"]
    L["layouts/\ntemplates próprios"]
    A["assets/\nCSS, JS, sprites, imagens"]
    S["static/\nfontes woff2, og padrão, favicon"]
    I["i18n/\npt.toml, en.toml"]
    CFG["config/_default/"]
  end

  subgraph CI["GitHub Actions"]
    B["hugo --gc --minify\n(binário único, sem Node)"]
    Q["checks: html-validate,\nlychee offline, Lighthouse CI"]
    U["upload-pages-artifact"]
  end

  subgraph Pages["GitHub Pages"]
    P["https://gustamms.github.io/gustavo-mendes/\n/ (pt) · /en/ (en) · 404.html"]
  end

  Browser["Navegador"]

  Repo -->|push/PR| B --> Q --> U -->|deploy (só master)| P
  P --> Browser
  Browser -.->|"só se o usuário ativar o som:\nimport() de sfx.js (Web Audio, sem arquivos)"| P
```

**Fronteiras.**
- **Conteúdo** (o que o Gustavo edita): `content/`, `data/`, `i18n/`, imagens de post. Nunca exige tocar em `layouts/`.
- **Apresentação** (o que o front-end edita): `layouts/`, `assets/`, `static/`.
- **Plataforma**: `config/_default/`, `.github/workflows/`.

**Fluxo em runtime.** HTML completo e navegável sem JS. Um único script pequeno (`main.js`, `defer`) adiciona: toggle de som, Konami code, comportamento do "PRESS START". O módulo de áudio só é baixado com `import()` quando o usuário liga o som.

---

## 2. ADR-001 — Stack

### Contexto
Site pessoal pequeno (4 seções + blog com 1–3 posts), bilíngue, estático, no GitHub Pages sob subpath. Mantenedor único, dev PHP/Go e Tech Manager, com pouco tempo; publicar post precisa ser "criar um .md". O redesign troca 100% do visual, então o tema atual (lowkey) vai embora de qualquer forma. A pergunta é: qual gerador?

### Opções avaliadas

Notas de 1 (ruim) a 5 (ótimo) para este caso.

| Critério | **Hugo + tema próprio no repo** | **Astro** | **Eleventy (11ty)** |
|---|---|---|---|
| **Manutenção** (deps, atualizações, quebra no tempo) | **5**: binário único em Go, zero `node_modules`; upgrade = trocar 1 número no workflow. Risco: depreciações entre versões (aviso antes de remover). | **2**: ecossistema npm (dezenas a centenas de deps transitivas), majors frequentes (v2→v5 em ~3 anos), Dependabot constante. | **3**: menos deps que Astro, mas ainda npm; v3 migrou para ESM; plugins da comunidade com manutenção irregular. |
| **i18n** | **5**: multilíngue nativo; `index.md` + `index.en.md` no mesmo bundle; `hreflang`, `.Translations`, sitemap com alternates, i18n de strings, `defaultContentLanguageInSubdir=false` (PT na raiz) prontos. | **4**: roteamento i18n nativo desde v4 (PT na raiz possível com `prefixDefaultLocale: false`), mas a ligação entre traduções de posts, `hreflang` e fallback precisam de código próprio. | **2**: plugin i18n básico; ligação de traduções, `hreflang`, sitemap bilíngue e fallback são todos feitos à mão. |
| **Performance do site** | **5**: zero JS por padrão; Hugo Pipes minifica/faz fingerprint de CSS e empacota JS com esbuild **embutido** (sem Node). | **5**: zero JS por padrão (ilhas). Excelente. | **5**: gera só o que você escreve. |
| **Migração do conteúdo** | **5**: o conteúdo já é Hugo (bundles, front matter, `/posts/<slug>/`). Nenhuma conversão; URLs preservadas por padrão. | **3**: Markdown entra em content collections, mas front matter vira schema Zod, URLs e taxonomias têm de ser recriadas; `aliases` vira config de redirect. | **3**: Markdown entra fácil; permalinks, taxonomias e aliases recriados à mão. |
| **Curva de aprendizado** (para o dono) | **4**: escrever post = criar `.md` (já faz isso hoje). Templates Go (`{{ }}`) são familiares para dev Go. Mexer em template tem curva, mas é raro. | **3**: JSX-like + TypeScript + Vite; tranquilo para dev front, mas fora do dia a dia PHP/Go. | **4**: Nunjucks/Liquid simples, mas muitas decisões "monte você mesmo". |
| **CI** | **5**: já existe workflow Hugo → Pages; só ajustar. Build em < 1 s. | **3**: `actions/setup-node` + `npm ci` + cache; build de alguns segundos; workflow oficial do Astro para Pages existe. | **3**: idem Node. |
| **Total** | **29** | **20** | **20** |

Outras descartadas rapidamente: **Jekyll** (nativo do Pages, mas Ruby, i18n fraco e o dono não usa Ruby); **HTML puro** (blog, RSS, i18n e sitemap viram trabalho manual); **Next.js/SvelteKit export** (framework de app para um site de conteúdo; JS de hidratação contra o orçamento de "pouquíssimo JS").

### Decisão
**Manter Hugo, sem tema de terceiros.** Os templates passam a viver em `layouts/` na raiz do projeto (tema "embutido"), sem submodule. Versão pinada **Hugo extended v0.171.0** (última estável verificada em 2026-12-02). Sem Node, sem PostCSS, sem Tailwind, sem Dart Sass no build.

### Motivo
É o único caminho que melhora tudo e não piora nada: o conteúdo e as URLs já estão em Hugo, o i18n que o produto exige (PT na raiz, EN em `/en/`, traduções opcionais por post, `hreflang`, sitemap bilíngue) já vem pronto, e o build é um binário Go sem árvore de dependências npm para manter. Astro seria a escolha se o site tivesse componentes interativos ricos (ilhas); ele não terá: o máximo é um toggle de som e um easter egg.

### Consequências
- (+) Repo sem `package.json`/`node_modules`; upgrade = trocar `HUGO_VERSION`.
- (+) Publicar post continua sendo criar `content/posts/<slug>/index.md`.
- (−) Templates Go/Hugo têm sintaxe própria; alterar layout exige ler a doc do Hugo. Mitigação: poucos templates, comentados, e um `README` com "como adicionar post/projeto/experiência".
- (−) Upgrade 0.124 → 0.171 cruza a mudança do sistema de templates (0.146) e renomes de config (0.158). Como os templates serão escritos do zero, já nascem no formato novo. Custo real: baixo.
- (−) Node continua necessário **só no CI** para as ferramentas de checagem (html-validate, Lighthouse CI), via `npx`, sem `package.json` no repo.

---

## 3. Estrutura de diretórios

### 3.1 Estrutura alvo

```
gustavo-mendes/
├── .github/workflows/
│   ├── deploy.yml            # build + checks + deploy (push na master, manual, cron diário)
│   └── ci.yml                # build + checks em pull_request (sem deploy) [pode ser o mesmo arquivo com if:]
├── .gitignore
├── README.md                 # como rodar local, criar post, editar experiência/projetos
├── archetypes/
│   └── posts.md              # front matter padrão de post (hugo new posts/<slug>/index.md)
├── assets/                   # processado por Hugo Pipes (minify + fingerprint)
│   ├── css/
│   │   ├── tokens.css        # cores, espaçamentos, escala tipográfica (vem da UX)
│   │   ├── base.css          # reset, tipografia, foco, reduced-motion
│   │   ├── layout.css
│   │   ├── components.css    # botões pixel, cards, timeline, badges
│   │   └── prose.css         # corpo de post + syntax highlighting
│   ├── js/
│   │   ├── main.js           # entrada: PRESS START, toggle de som, Konami (≤ 3 KB min+gz)
│   │   └── sfx.js            # Web Audio, carregado via import() só ao ligar o som
│   ├── img/
│   │   ├── avatar.png        # pixel art (fonte pequena, escalada em múltiplos inteiros)
│   │   └── profile-picture.jpg  # foto original (resgatada de public/img)
│   └── sprites/
│       └── icons.svg         # sprite SVG (ícones sociais, setas, som on/off)
├── config/_default/
│   ├── hugo.toml             # config global + [languages]
│   ├── menus.pt.toml         # menu PT
│   ├── menus.en.toml         # menu EN
│   ├── params.toml           # social links, imagem OG padrão
│   └── markup.toml           # goldmark + highlight (classes, não inline)
├── content/
│   ├── _index.md             # home PT (título/descrição; layout faz o resto)
│   ├── _index.en.md          # home EN
│   ├── sobre/index.md        # PT  → /sobre/       (aliases: /about/)
│   ├── sobre/index.en.md     # EN  → /en/about/    (slug: about)
│   ├── experiencia/_index.md + _index.en.md     → /experiencia/ · /en/experience/
│   ├── projetos/_index.md + _index.en.md        → /projetos/ · /en/projects/
│   └── posts/
│       ├── _index.md + _index.en.md              → /posts/ · /en/posts/
│       ├── localstack-s3-como-usar/index.md      → /posts/localstack-s3-como-usar/
│       └── kafka-como-comecar/index.md           (draft: true)
├── data/
│   ├── experience.yaml
│   ├── projects.yaml
│   └── education.yaml        # formação + certificações (exibidos no Sobre)
├── i18n/
│   ├── pt.toml
│   └── en.toml
├── layouts/                  # formato de templates do Hugo ≥ 0.146
│   ├── baseof.html
│   ├── home.html
│   ├── page.html             # páginas simples (Sobre) e posts
│   ├── section.html          # lista de posts
│   ├── taxonomy.html / term.html   # /categories/ (lista simples)
│   ├── 404.html              # GAME OVER
│   ├── experiencia/section.html    # ou layout: experience no front matter
│   ├── projetos/section.html
│   ├── _partials/            # head, seo, header, lang-switch, sound-toggle, footer, i18n-field, post-card
│   ├── _shortcodes/
│   └── _markup/              # render-image (lazy + dimensões), render-link (externos), render-heading (âncoras)
├── static/
│   ├── fonts/                # woff2 subsetados + OFL.txt
│   ├── og/default.png        # 1200×630, 8 bits
│   └── favicon.ico, favicon.svg, apple-touch-icon.png
└── docs/sdlc/
```

Notas:
- `scripts/` não é necessário no MVP. O subset de fontes é feito uma vez localmente (comando documentado em 6.1) e o resultado é versionado.
- Páginas de seção (`experiencia`, `projetos`) são **listas renderizadas a partir de `data/`**, não coleções de páginas. O `_index.md` só carrega título, descrição e um texto introdutório opcional.

### 3.2 O que remover

| Item | Ação | Comando/nota |
|---|---|---|
| `themes/lowkey` (submodule) e entrada `themes/enchanted-lowkey` | Remover | `git submodule deinit -f themes/lowkey && git rm -f themes/lowkey && rm -rf .git/modules/themes`; apagar `.gitmodules`. |
| `hugo.toml`, `menus.toml`, `params.toml` na raiz | Remover | Exemplos do tema; config real fica em `config/_default/`. |
| `config/_default/*` atual | Reescrever | `theme = 'lowkey'`, `paginate`, `languageCode`, giscus/disqus/emoji saem. |
| `public/` | Remover do git | `git rm -r --cached public` (antes, copiar `public/img/profile-picture.jpg` para `assets/img/`). |
| `node_modules/`, `package.json`, `package-lock.json` | Remover | Herdados do tema (Tailwind); o novo build não usa Node. |
| `resources/_gen/` | Remover do git | Cache de build; no CI vai para `actions/cache`. |
| `.idea/`, `.DS_Store`, `.hugo_build.lock` | Remover do git | Vão para `.gitignore`. |
| `content/categories/**` | Remover | Stubs do tema (`css`, `javascript`, `uncategories`). As páginas de categoria passam a ser geradas automaticamente pela taxonomia. |
| `content/posts/markdown-cheat-sheet/` | Remover | Decisão P6. Redirect na seção 5.4. |
| `content/posts/kafka-como-comecar/cat.jpg` | Remover | Imagem de exemplo; post vira `draft: true`. |

`.gitignore` proposto:

```gitignore
# build do Hugo
/public/
/resources/_gen/
.hugo_build.lock
# Node (apenas ferramentas locais/CI)
node_modules/
# checks locais
/_check/
/.lighthouseci/
# SO / IDE
.DS_Store
.idea/
.vscode/
*.swp
```

---

## 4. Modelo de dados

Princípio: **campos traduzíveis são mapas `{pt, en}`**; o resto é escrito uma vez. Se `en` faltar, o template usa `pt` (fallback). Isso evita dois arquivos que saem de sincronia (datas, URLs e stacks são as mesmas nos dois idiomas).

Partial `i18n-field` (contrato): recebe um valor; se for mapa, devolve `index . <código do idioma atual>` com fallback para `pt`; se for string, devolve a string. Campos obrigatórios ausentes geram `errorf` e **quebram o build** com mensagem clara (validação de schema sem dependência externa).

### 4.1 `data/experience.yaml`

```yaml
# Ordem: o template ordena por data de início do cargo mais recente (desc).
# Datas: "YYYY-MM". end ausente = atual.
- company: PicPay                      # obrigatório
  company_url: https://picpay.com      # opcional
  logo: logos/picpay.png               # opcional, em assets/img/ (pixel art)
  location: { pt: "São Paulo, Brasil", en: "São Paulo, Brazil" }   # opcional
  roles:                               # obrigatório, ≥ 1, mais recente primeiro
    - title: { pt: "Tech Manager", en: "Tech Manager" }            # obrigatório
      start: 2026-08                   # obrigatório
      end:                             # vazio = atual -> selo "NÍVEL ATUAL"
      interim: false                   # opcional (ex.: Tech Manager interino)
      summary:                         # obrigatório, 1–3 linhas
        pt: "Lidero o time de Prevenção a Fraudes Backoffice ..."
        en: "I lead the Backoffice Fraud Prevention team ..."
      highlights:                      # opcional, 0–4 itens
        - { pt: "...", en: "..." }
      stack: [PHP, Laravel, MongoDB]   # opcional, tags sem tradução
    - title: { pt: "Engenheiro de Software Sênior", en: "Senior Software Engineer" }
      start: 2024-07
      end: 2026-07
      summary: { pt: "...", en: "..." }
      highlights:
        - { pt: "Reduziu o custo com MongoDB em 43%", en: "Cut MongoDB costs by 43%" }
      stack: [PHP, Laravel, MongoDB, Python, AWS Lambda, S3, SQS]
- company: Infocensus Tecnologia
  roles:
    - title: { pt: "Desenvolvedor Full-Stack", en: "Full-Stack Developer" }
      start: 2020-12
      end: 2021-06
      summary: { pt: "...", en: "..." }
```

Regras: `current` **não é campo**; é derivado de `end` vazio (evita inconsistência). Período exibido formatado por idioma ("ago/2026 – atual" / "Aug 2026 – present") via `time.Format` + strings de `i18n/`. Cargos antigos de suporte podem ter `hidden: true` (opcional) se o dono quiser uma timeline mais curta.

### 4.2 `data/projects.yaml`

```yaml
- slug: sussurros-da-mata              # obrigatório, único, usado como id/âncora
  name: Sussurros da Mata               # obrigatório (nome próprio, sem tradução)
  description:                         # obrigatório, ≤ 140 caracteres por idioma
    pt: "Jogo inspirado no Gambit."
    en: "A game inspired by Gambit."
  stack: [Godot]                       # obrigatório (≥ 1)
  repo_url: https://github.com/gustamms/sussurros-da-mata   # opcional
  demo_url:                            # opcional
  image: projects/sussurros.png        # opcional, em assets/img/; fallback = ícone pixel genérico
  status: active                       # opcional: active | done | archived (rótulo via i18n)
  year: 2026                           # opcional
  featured: true                       # opcional: topo da lista e home
  order: 1                             # opcional: desempate manual (menor primeiro)
  hidden: false                        # opcional
- slug: rinha-de-backend-2024
  name: Rinha de Backend 2024
  description: { pt: "Mesma API em Go e em PHP/Hyperf ...", en: "..." }
  stack: [Go, PHP, Hyperf]
  links:                               # opcional, para cards com mais de um repo
    - { label: "Go", url: https://github.com/gustamms/golang-rinha-be-2024 }
    - { label: "PHP/Hyperf", url: https://github.com/gustamms/hyperf-rinha-2024 }
  featured: true
  order: 3
```

Ordenação: `featured` desc → `order` asc → `year` desc. `status` usa chaves em inglês (`active`) e o rótulo vem de `i18n/` ("EM ANDAMENTO" / "IN PROGRESS"), evitando enum bilíngue no dado.

### 4.3 `data/education.yaml`

```yaml
education:
  - institution: PUC Minas
    course: { pt: "Especialização em Arquitetura de Software Distribuído", en: "Graduate Certificate in Distributed Software Architecture" }
    start: 2022-08
    end: 2024-03
certifications:
  - name: AWS Cloud Practitioner
    issuer: Amazon Web Services
    year: 2023                          # opcional
    url:                                # opcional (link de verificação)
```

### 4.4 Front matter de posts

```yaml
---
title: "Usando Localstack com S3"          # obrigatório
description: "Como e por que usar ..."     # obrigatório (meta description, OG, card da lista; ≤ 160 caracteres)
date: 2025-08-25T09:00:00-03:00            # obrigatório; data de publicação
lastmod: 2026-12-10                        # opcional; exibido como "atualizado em"
draft: false                               # true = não sai em produção
categories: [AWS]                          # opcional; gera /categories/aws/
images: [cover.png]                        # opcional; imagem OG do post (no bundle). Ausente = static/og/default.png
translationKey: localstack-s3              # opcional; só se o slug EN for diferente do PT
aliases: []                                # opcional; URLs antigas que redirecionam para este post
---
```

**Tradução opcional.** Para traduzir, cria-se `index.en.md` no **mesmo diretório** do post. O Hugo liga as duas versões automaticamente pelo caminho (sem `translationKey`). Se o slug EN for diferente (`slug: localstack-s3-how-to`), continua funcionando por estar no mesmo bundle.

**Selo "PT".** Não é campo de front matter: é **derivado**. Na lista de posts EN, o template monta a lista assim:
1. posts EN existentes;
2. mais posts PT **sem tradução EN** (`not (.Translations)` para `en`), linkados para a URL PT, com `lang="pt-BR"` no título, `hreflang="pt-BR"` no link e o selo "PT" (texto de `i18n/en.toml`, com `aria-label` "Post in Portuguese").

Ordenados juntos por data. Assim o dono nunca precisa marcar nada. O RSS EN contém só posts EN (feed coerente com o idioma). O RSS PT contém todos os posts PT.

**Tempo de leitura:** `.ReadingTime` nativo. **Archetype** `archetypes/posts.md` pré-preenche o front matter acima com `draft: true` e data atual.

---

## 5. i18n, URLs, baseURL e redirects

### 5.1 Configuração (formato Hugo ≥ 0.158)

```toml
# config/_default/hugo.toml (trecho)
baseURL = "https://gustamms.github.io/gustavo-mendes/"
defaultContentLanguage = "pt"
defaultContentLanguageInSubdir = false     # PT na raiz, EN em /en/
enableRobotsTXT = true

[taxonomies]                               # só categories; tags deixam de existir
  category = "categories"

[pagination]
  pagerSize = 10                           # substitui o antigo `paginate`

[languages.pt]
  locale = "pt-BR"                         # substitui `languageCode` (depreciado em 0.158)
  label = "Português"                      # substitui `languageName`
  title = "Gustavo Mendes"
  weight = 1
[languages.en]
  locale = "en-US"
  label = "English"
  title = "Gustavo Mendes"
  weight = 2
```

Antes de fechar o primeiro PR, rodar `hugo build --logLevel info` e eliminar todo aviso de depreciação (ex.: `site.Data` → `hugo.Data`, `.Site.LanguageCode` → `.Language.Locale`).

### 5.2 Mapa de URLs

| Página | PT (padrão, raiz) | EN |
|---|---|---|
| Home | `/` | `/en/` |
| Sobre | `/sobre/` | `/en/about/` |
| Experiência | `/experiencia/` | `/en/experience/` |
| Projetos | `/projetos/` | `/en/projects/` |
| Blog (lista) | `/posts/` (rótulo de menu "Blog") | `/en/posts/` |
| Post | `/posts/<slug>/` (**preservado**) | `/en/posts/<slug-en>/` (se traduzido) |
| Categorias | `/categories/` e `/categories/<termo>/` (**preservado**) | `/en/categories/...` |
| RSS | `/index.xml` (home) e `/posts/index.xml` | `/en/index.xml`, `/en/posts/index.xml` |
| Sitemap | `/sitemap.xml` (índice) → `/sitemap.xml` por idioma, com `xhtml:link` alternates | idem |
| 404 | `/404.html` (servido pelo Pages para qualquer caminho inexistente) | `/en/404.html` (gerado, mas o Pages só serve o da raiz; a 404 PT oferece link para EN) |

Todas as URLs acima são relativas ao baseURL (prefixo `/gustavo-mendes/` hoje).

- **Sem detecção automática de idioma** (decisão P4). `<html lang>` vem de `.Language.Locale`; `<link rel="alternate" hreflang>` para cada tradução existente + `x-default` apontando para PT.
- **Seletor de idioma:** se a página tem tradução, aponta para ela; senão, aponta para a home do outro idioma e o link indica isso no texto acessível ("English (home)"). Sem JS.

### 5.3 Regras de baseURL/subpath (evitar o bug A5)

1. Toda URL interna sai de `.RelPermalink`, `relLangURL`, `relURL` ou de `resources` (que já devolvem com o prefixo `/gustavo-mendes/`).
2. **Nunca** passar string com `/` inicial para `relURL`/`absURL` (o Hugo trata como relativo ao host e perde o subpath). Ex.: `{{ "og/default.png" | absURL }}`, não `"/og/default.png"`.
3. Menus com `pageRef` (resolve página e idioma), não `url`.
4. Canonical, OG `og:url`/`og:image` e sitemap usam URL absoluta (`.Permalink`, `absURL`).
5. `relativeURLs = false` (padrão). A 404 é servida em caminhos arbitrários e precisa de URLs root-relative com prefixo, que é o que a regra 1 já produz.
6. Dentro de CSS, `url()` usa caminho relativo ao arquivo CSS (`../fonts/x.woff2`), que funciona com e sem subpath.
7. Em Markdown, links internos via `{{< ref >}}`/`relref` ou caminhos relativos; o render hook `render-link` resolve e falha o build em referência quebrada (`refLinksErrorLevel = "ERROR"`).

**Domínio próprio no futuro:** trocar `baseURL`, adicionar `static/CNAME` e configurar DNS/HTTPS no Pages. O workflow já passa `--baseURL` a partir de `actions/configure-pages`, então o CI acompanha sozinho. Nenhum template muda. As URLs antigas em `gustamms.github.io/gustavo-mendes/...` passam a ser redirecionadas pelo próprio GitHub (o Pages redireciona project pages para o domínio customizado do usuário quando configurado no repositório de usuário; validar na hora da troca).

**robots.txt:** em subpath, `/gustavo-mendes/robots.txt` é ignorado pelos crawlers (eles leem a raiz do host). Continua sendo gerado (vale quando houver domínio próprio). O sitemap deve ser enviado no Google Search Console. Remover o `<link rel=robots>` inválido.

### 5.4 Redirects (GitHub Pages não faz 301)

Mecanismo: **`aliases` do Hugo**, que gera uma página HTML com `<meta http-equiv="refresh" content="0; url=...">`, `<link rel="canonical">` e `noindex`. Funciona sem JS.

| URL antiga (em produção) | Destino | Onde declarar |
|---|---|---|
| `/about/` | `/sobre/` | `aliases: ["/about/"]` em `content/sobre/index.md` |
| `/posts/markdown-cheat-sheet/` | `/posts/` | `aliases` em `content/posts/_index.md` |
| `/posts/kafka-como-comecar/` | `/posts/` (enquanto for draft) | `aliases` em `content/posts/_index.md`; **remover o alias quando o post for publicado** |
| `/categories/hello/`, `/css/`, `/javascript/`, `/uncategories/`, `/kafka/` | `/categories/` ou `/posts/` | `aliases` em `content/categories/_index.md` (os que ainda tiverem posts continuam existindo naturalmente) |
| `/tags/` | `/posts/` | `aliases` em `content/posts/_index.md` |
| `/posts/localstack-s3-como-usar/` | mantém (200) | nada a fazer (nunca esteve no ar; ver A1) |

Nota: aliases em páginas de idioma não padrão recebem o prefixo `/en/`; as acima estão todas em PT (raiz), então ficam no caminho exato.

---

## 6. Assets

### Orçamento de peso (home, mobile, sem áudio)

| Recurso | Orçamento |
|---|---|
| HTML | ≤ 30 KB (gzip) |
| CSS | ≤ 20 KB (gzip), 1 arquivo, render-blocking aceitável nesse tamanho |
| JS | ≤ 5 KB (gzip) carregado com `defer`; `sfx.js` ≤ 4 KB sob demanda |
| Fontes | ≤ 2 arquivos woff2, ≤ 25 KB cada |
| Imagens acima da dobra | ≤ 60 KB |
| **Total** | **≤ 200 KB** (meta da Descoberta: < 500 KB) |
| Terceiros | **zero** (sem CDN, sem MathJax, sem analytics, sem Google Fonts) |

### 6.1 Fontes pixel

- **Licença:** apenas SIL OFL 1.1 (ou equivalente livre). Candidatas: *Press Start 2P* (mais icônica, muito larga, só para logo/H1 curtos), *Pixelify Sans* (mais legível, tem acentos, boa para títulos e menu), *Silkscreen* (só caixa alta, bom para rótulos). Escolha final é da UX; a arquitetura limita a **no máximo 2 arquivos** de fonte pixel.
- **Corpo de texto e código:** stack de fontes do sistema (`system-ui, -apple-system, "Segoe UI", Roboto, sans-serif` e `ui-monospace, SFMono-Regular, Menlo, Consolas, monospace`). Zero bytes, máxima legibilidade, atende "fonte pixel só em UI/títulos".
- **Self-hosted** em `static/fonts/` com `OFL.txt` e créditos no README/rodapé.
- **Subset** feito uma vez localmente (fonttools), cobrindo Latin básico + Latin-1 (acentos PT) + pontuação tipográfica + setas (usadas no Konami/UI):
  ```bash
  pip install fonttools brotli
  pyftsubset PixelifySans.ttf --flavor=woff2 --layout-features='*' \
    --unicodes="U+0020-007E,U+00A0-00FF,U+2013-2014,U+2018-201D,U+2022,U+2026,U+2190-2193,U+25B6" \
    --output-file=static/fonts/pixelify-sans-latin.woff2
  ```
- `@font-face` com `font-display: swap` + `size-adjust`/`ascent-override` em fallback para reduzir CLS; `<link rel="preload" as="font" type="font/woff2" crossorigin>` só da fonte usada acima da dobra.

### 6.2 CSS: sem framework

**Decisão: CSS puro com custom properties, sem Tailwind/Sass/PostCSS.** Motivo: o design é um sistema pequeno e muito específico (bordas pixel, sombras duras, paleta curta). Tailwind traria Node e um passo de build para um site de ~8 templates; Sass não é necessário com custom properties, `@layer`, nesting nativo de CSS (suportado nos navegadores-alvo) e `clamp()`.

- Arquivos em `assets/css/` concatenados e processados por Hugo Pipes: `resources.Concat` → `css.Build`/`minify` → `fingerprint` (SRI `integrity`). Um único `<link>`.
- Tokens (`tokens.css`) recebem a paleta da UX. Contraste AA validado na definição dos tokens.
- Efeitos 8 bits só com CSS: `box-shadow` em degraus para bordas pixel, `steps()` em animações, scanlines opcionais via `background` em pseudo-elemento.
- `@media (prefers-reduced-motion: reduce)` desliga animações globais em `base.css`.
- Syntax highlighting: `markup.highlight.noClasses = false` e CSS gerado uma vez com `hugo gen chromastyles --style=<estilo>` em `prose.css` (estilo escolhido pela UX, com contraste AA checado). Isso remove os estilos inline do HTML atual (`noClasses = true`).

### 6.3 JS mínimo (progressive enhancement)

- `assets/js/main.js` empacotado com **`js.Build` (esbuild embutido no Hugo, sem Node)**, `format: esm`, minificado, fingerprint, `<script type="module" defer>`.
- Responsabilidades:
  1. **Som:** botão `<button aria-pressed="false">` renderizado no HTML **escondido por padrão** (`hidden`) e revelado pelo JS (sem JS não aparece um controle que não funciona). Preferência em `localStorage` (`sfx=on|off`, padrão `off`). Ao ligar: `await import(sfxUrl)` e cria o `AudioContext` dentro do gesto do usuário (exigência de autoplay dos navegadores).
  2. **Konami code:** listener de `keydown` que ignora eventos com foco em `input`, `textarea`, `select` ou `[contenteditable]`. Dispara classe no `<html>` por ≤ 5 s; `Esc` encerra; com `prefers-reduced-motion`, mostra só um badge estático. Um gatilho alternativo para quem não tem teclado físico (mobile) não é exigido; fica a critério da UX.
  3. **PRESS START:** é um `<a href="#menu">` (funciona sem JS); o JS só adiciona animação/som.
- **Sem** frameworks, sem jQuery, sem bundles de terceiros, sem inline scripts (permite CSP restritiva por `<meta>` no futuro).
- O caminho do `sfx.js` é injetado como `data-sfx-src` no `<script>` (já com fingerprint e subpath), evitando URL hardcoded.

### 6.4 Sons

**Decisão: síntese com Web Audio API (osciladores `square`/`triangle` + envelope), sem arquivos de áudio.**

- Peso: o "banco de sons" é uma tabela de notas/durações em `sfx.js` (≤ 4 KB). Nenhum `.wav/.mp3` baixado, nem quando ligado.
- Som autêntico de chip 8 bits (o NES usa exatamente ondas quadradas/triangulares).
- Sons: `hover` (blip curto), `select` (clique), `nav` (transição), `konami` (jingle de ~1 s). Todos < 1 s, volume baixo (gain ≤ 0,2), sem repetição em hover rápido (throttle).
- Licença: autorais por construção (não há asset de terceiros).
- Alternativa descartada: arquivos pequenos (ex.: CC0 de jsfxr) — exigem gestão de licença, requests extras e decodificação; não acrescentam nada perceptível aqui.

### 6.5 Imagens e sprites

| Tipo | Formato | Regra |
|---|---|---|
| Ícones (sociais, som, setas, idioma) | **SVG** em sprite `assets/sprites/icons.svg` (inline no HTML via partial, `<use href="#id">`) | Desenhados em grade de pixels com `shape-rendering="crispEdges"`; `aria-hidden="true"` + texto acessível no link/botão. |
| Avatar e sprites decorativos | **PNG** pequeno (ex.: 32×32 ou 64×64) em `assets/img/` | Escalado por CSS em **múltiplos inteiros** (×4, ×6) com `image-rendering: pixelated` (fallback `crisp-edges`). `width`/`height` explícitos (CLS 0). Decorativos: `alt=""`. |
| Imagens de post / screenshots de projeto | PNG/JPG no bundle do post ou em `assets/img/` | Render hook `render-image` usa processamento do Hugo: gera **WebP** redimensionado, `srcset`, `loading="lazy"`, `decoding="async"`, `width`/`height`. |
| Imagem OG padrão | **PNG 1200×630** em `static/og/default.png` (< 150 KB) | Arte 8 bits com nome e cargo; versões por idioma opcionais (`default-en.png`). Por post: `images:` no front matter. |
| Favicon | `favicon.svg` (pixel) + `favicon.ico` 32×32 + `apple-touch-icon.png` 180×180 | Em `static/`. |

SEO/OG: usar os templates internos do Hugo (`_internal/opengraph.html`, `_internal/twitter_cards.html`) ou um partial próprio equivalente, com `og:locale` + `og:locale:alternate` por idioma e fallback para `params.images` (imagem padrão).

---

## 7. Build e CI

### 7.1 Mudanças no workflow

| Item | Hoje | Alvo | MVP? |
|---|---|---|---|
| Versão do Hugo | 0.124.1 extended | **0.171.0 extended**, em `env.HUGO_VERSION` | MVP |
| Dart Sass (`snap install dart-sass`) | instalado | **remover** | MVP |
| `npm ci` | condicional | **remover** | MVP |
| `submodules: recursive` | sim | **remover** (`fetch-depth: 0` para `.Lastmod` via `enableGitInfo`) | MVP |
| Comando de build | `hugo --minify --baseURL ...` | `hugo build --gc --minify --panicOnWarning --printPathWarnings --printI18nWarnings --baseURL "${{ steps.pages.outputs.base_url }}/"` | MVP |
| Cache | nenhum | `actions/cache` em `${{ runner.temp }}/hugo_cache` (`HUGO_CACHEDIR`), chave por hash de `assets/**` e imagens de `content/**` | MVP (barato) |
| Gatilhos | push master, manual | push master, manual, **`pull_request` (build + checks, sem deploy)**, **`schedule` diário** (publica posts com data futura, corrigindo A1) | MVP |
| Versões das actions | checkout v4, configure-pages v5, upload-pages-artifact v3, deploy-pages v4 | atualizar para as majors vigentes (ex.: `upload-pages-artifact` v4), pinadas por major; Dependabot para `github-actions` | MVP |
| Node | via npm ci | `actions/setup-node` (LTS) **apenas no job de checks** | MVP (para html-validate) |

Estrutura de jobs: `build` → `checks` (consome o artefato) → `deploy` (só em `push`/`schedule`/`workflow_dispatch` na master e se `checks` passar).

### 7.2 Checks

O site é servido em `/gustavo-mendes/`. Para checar offline com caminhos corretos, o job monta `_check/gustavo-mendes -> public` (cópia ou symlink) e aponta as ferramentas para `_check/`.

| Check | Ferramenta | Falha o build? | Classificação |
|---|---|---|---|
| Avisos do Hugo (depreciação, i18n faltando, colisão de paths, refs quebradas) | flags `--panicOnWarning`, `refLinksErrorLevel = "ERROR"` | Sim | **MVP** |
| Schema de `data/*.yaml` | `errorf` nos templates (campos obrigatórios, enum de `status`, formato de data) | Sim | **MVP** |
| Validação HTML | `npx --yes html-validate@<versão pinada> "public/**/*.html"` com preset `html-validate:recommended` ajustado ao HTML minificado | Sim | **MVP** |
| Links internos | `lycheeverse/lychee-action` com `--offline --root-dir _check` (inclui âncoras com `--include-fragments`) | Sim | **MVP** |
| Links externos | lychee online, `schedule` semanal, abre issue em vez de falhar | Não | Opcional |
| Lighthouse | `@lhci/cli` com `staticDistDir: _check`, URLs `/gustavo-mendes/`, `/gustavo-mendes/posts/localstack-s3-como-usar/`, `/gustavo-mendes/projetos/`, `/gustavo-mendes/en/`; asserts: performance, accessibility, best-practices e seo ≥ 0,9 (a11y ≥ 0,95) | Sim em PR | Opcional no 1º PR, **MVP antes do go-live** |
| axe (a11y) | `@axe-core/cli` ou Pa11y-CI sobre as mesmas URLs | Sim | Opcional (o Lighthouse já cobre parte) |
| Orçamento de peso | `budget.json` do Lighthouse (seção 6) | Aviso | Opcional |
| OG/preview | manual: LinkedIn Post Inspector, validador de cards do X | — | Checklist de go-live |

### 7.3 Fluxo local do dono

```bash
brew install hugo                    # uma vez (instala a versão atual; o CI pina a 0.171.0)
hugo server -D                       # http://localhost:1313/gustavo-mendes/ com drafts
hugo new content posts/meu-post/index.md   # cria post com o archetype
```

---

## 8. Requisitos não funcionais

| NFR | Meta | Como é atendida |
|---|---|---|
| Performance | Lighthouse mobile ≥ 90; LCP < 2,5 s; CLS < 0,1; ≤ 200 KB na home | HTML estático, 1 CSS, ≤ 5 KB JS, fontes subsetadas e com preload, imagens com dimensões, zero terceiros. |
| Acessibilidade | WCAG 2.1 AA; Lighthouse a11y ≥ 95; 0 violações sérias no axe | HTML semântico, skip link, foco visível, controles nativos (`a`, `button`), `aria-pressed` no som, `lang` por página/trecho, reduced motion, contraste nos tokens. Checado no CI. |
| Disponibilidade | a do GitHub Pages | Estático; sem dependências em runtime. |
| Segurança | sem segredos; sem terceiros | Nada executa no servidor; links externos com `rel="noopener noreferrer"`; SRI nos assets; sem inline script (CSP via `<meta>` possível depois). Pages força HTTPS. |
| Privacidade | sem cookies/rastreamento | Único armazenamento: `localStorage.sfx`. |
| Observabilidade | build e deploy rastreáveis | Logs do Actions; Lighthouse CI salva relatórios como artefato; link checker semanal abre issue. Analytics fora do MVP. |
| Manutenção | post/projeto/experiência sem tocar em template | `content/` + `data/` + archetype + README; schema validado no build. |
| Custo | zero | Pages + Actions gratuitos para repo público. |
| Portabilidade | trocar para domínio próprio sem mexer em templates | Regras da seção 5.3. |

---

## 9. ADRs complementares

**ADR-002 — PT na raiz, EN em `/en/`, sem detecção automática.**
Contexto: URLs atuais são PT na raiz; Pages não faz negociação de idioma no servidor. Decisão: `defaultContentLanguageInSubdir = false`; seletor manual. Consequências: URLs antigas preservadas; nenhum redirect por JS (bom para SEO e acessibilidade); visitante EN clica uma vez.

**ADR-003 — Experiência/Projetos em `data/*.yaml` com campos `{pt, en}`.**
Contexto: dados estruturados, mesmos fatos nos dois idiomas, só textos mudam. Alternativas: um arquivo por idioma (dados duplicados que divergem) ou páginas de conteúdo (um `.md` por cargo: verboso para listas). Decisão: um YAML por tipo, campos traduzíveis como mapa, fallback para PT, validação por `errorf`. Consequências: editar = 1 arquivo; tradução faltante não quebra (aparece em PT); YAML exige atenção à indentação (o build acusa erro de sintaxe).

**ADR-004 — CSS puro, sem Tailwind/Sass.** Ver 6.2. Consequência: sem Node no build; o front-end escreve CSS à mão, com tokens.

**ADR-005 — Sons por síntese Web Audio.** Ver 6.4. Consequência: zero bytes de áudio; timbre limitado a ondas simples (que é exatamente a estética desejada).

**ADR-006 — Redirects via `aliases` (meta refresh).** Contexto: Pages não faz 301. Decisão: aliases do Hugo com canonical e `noindex`. Consequência: funciona sem JS; para buscadores, o canonical transfere a relevância; cada alias é um HTML minúsculo.

**ADR-007 — Build agendado diário.** Contexto: achado A1 (posts com data futura nunca publicados). Decisão: `schedule: cron` diário no workflow de deploy. Alternativa: `buildFuture = true` (publicaria rascunhos agendados antes da hora). Consequência: posts agendados entram no ar em até 24 h após a data; custo de Actions desprezível.

---

## 10. Riscos, trade-offs e plano de migração

### 10.1 Riscos

| Risco | Prob. | Impacto | Mitigação |
|---|---|---|---|
| Upgrade 0.124 → 0.171 quebra algo | Média | Baixo | Templates escritos do zero no formato novo; `--panicOnWarning`; nada do tema antigo é reaproveitado. |
| Subpath quebra assets/links (já acontece hoje, A5) | Alta se não houver regra | Médio | Regras 5.3 + lychee offline com `root-dir` simulando o subpath + teste manual da 404 em URL profunda. |
| Fonte pixel prejudica leitura/CLS | Média | Médio | Pixel só em UI/títulos; corpo em fonte do sistema; subset, preload e métricas de fallback. |
| Paleta vibrante falha contraste | Média | Alto | Contraste validado nos tokens; Lighthouse/axe no CI. |
| Sintaxe de template Hugo vira barreira para o dono | Baixa | Médio | Dono só edita `content/` e `data/`; README com receitas; archetype. |
| YAML de dados com erro de indentação | Média | Baixo | Erro de build com arquivo/linha; exemplos comentados no topo do arquivo. |
| Remover `public/` apaga a única cópia da foto de perfil | Alta se esquecido | Médio | Passo 1 do plano copia para `assets/img/` antes. |
| Histórico do git com 30+ MB de `node_modules`/`public` | Certa | Baixo | Remover do índice resolve daqui pra frente. Reescrever histórico (`git filter-repo`) é **opcional** e exige force-push: não recomendado. |
| Deploy quebrado durante a migração derruba o site | Baixa | Médio | Migração em branch, com PR rodando build+checks; master só recebe o PR quando verde. O site atual continua no ar até o merge. |

### 10.2 Trade-offs aceitos
- Templates Go em vez de componentes JS: menos ergonômico para UI complexa, mas o site não tem UI complexa.
- Sem framework CSS: um pouco mais de CSS escrito à mão, em troca de zero dependências e controle total do visual pixel.
- RSS EN só com posts EN: o leitor EN não recebe posts PT no feed (eles aparecem na lista com selo).
- `robots.txt` sem efeito enquanto estiver em subpath.

### 10.3 Plano de migração (passos pequenos e verificáveis)

Cada passo = 1 commit (ou 1 PR pequeno) numa branch `feat/redesign-8bits`. A master só recebe o merge final (ou merges incrementais quando o site intermediário for apresentável).

| # | Passo | Verificação |
|---|---|---|
| 0 | Copiar `public/img/profile-picture.jpg` para `assets/img/`. | Arquivo existe fora de `public/`. |
| 1 | **Higiene:** criar `.gitignore`; `git rm -r --cached public node_modules resources/_gen .idea .DS_Store .hugo_build.lock`; apagar `package*.json`, configs da raiz, `content/categories/**`. | `git ls-files \| wc -l` cai de ~4.400 para < 30. |
| 2 | **Remover submodules** (`themes/lowkey`, `.gitmodules`). | `git submodule status` vazio. |
| 3 | **Config nova** (`config/_default/` da seção 5.1) + `layouts/baseof.html` + `home.html` + `page.html` + `section.html` + `404.html` mínimos (HTML semântico, sem estilo). | `hugo build --panicOnWarning` sem erros; `hugo server` mostra `/`, `/en/`, `/posts/`, `/posts/localstack-s3-como-usar/`, `/404.html`. |
| 4 | **Conteúdo:** apagar `markdown-cheat-sheet`; `kafka` → `draft: true`; criar `sobre/` PT/EN; `_index.en.md` das seções; aliases da seção 5.4. | `public/about/index.html`, `public/posts/markdown-cheat-sheet/index.html` são páginas de redirect; links do sitemap todos 200. |
| 5 | **Workflow:** Hugo 0.171.0, sem Sass/npm/submodules, `pull_request`, `schedule`, cache, job `checks` com html-validate + lychee offline. | PR mostra build e checks verdes; artefato contém `index.html`, `en/index.html`, `404.html`, `sitemap.xml`. |
| 6 | **SEO base:** partial `seo` (title, description, canonical, hreflang, OG/Twitter, imagem OG padrão), RSS por idioma, sitemap com alternates. | `view-source` mostra tags; validador de RSS; sitemap com `xhtml:link`. |
| 7 | **Dados:** `data/experience.yaml`, `projects.yaml`, `education.yaml` com o conteúdo de `00-linkedin-profile.md` e da Descoberta; templates de Experiência/Projetos/Sobre com `i18n-field` e validação. | Remover um campo obrigatório quebra o build com mensagem clara; adicionar um projeto aparece sem tocar em template. |
| 8 | **Lista de posts EN com selo "PT".** | `/en/posts/` lista o post do LocalStack com selo e link para a URL PT. |
| 9 | **Design system** (depende da UX): tokens, fontes subsetadas, CSS de componentes, sprites, avatar pixel, OG 1200×630. | Lighthouse local ≥ 90/95; contraste AA; sem rolagem horizontal de 320 a 1920 px. |
| 10 | **JS:** `main.js` (PRESS START, toggle de som, Konami) + `sfx.js` sob demanda. | Com JS desligado, tudo navegável; com som desligado, aba Network não mostra `sfx.js`; Konami ignorado em inputs; Esc fecha. |
| 11 | **Lighthouse CI + axe** no job de checks. | Asserts passando nas 4 URLs. |
| 12 | **Go-live:** merge na master; checklist (URLs antigas, OG no LinkedIn/X, 404 em URL profunda, `/en/`). Enviar sitemap ao Search Console. | `curl` 200 em todas as URLs da tabela 5.2 e redirect nas da 5.4. |

### 10.4 Tarefas por papel (para paralelizar)

**Plataforma/backend-ish (pode começar já, não depende da UX):** passos 0–8 e 11, `README.md`, archetype, schema de dados, partials de SEO/i18n, workflow.

**Frontend (depende da UX para o visual, não para a estrutura):** passos 9–10; render hooks de imagem/link/heading; sprite SVG; avatar pixel; OG padrão; CSS de syntax highlighting.

**Conteúdo (com o Gustavo):** textos PT/EN de Sobre, Experiência (a partir do LinkedIn), descrições de projetos; revisão do post do LocalStack.

O "contrato" que libera frontend e conteúdo em paralelo é: o mapa de URLs (5.2), o schema de dados (seção 4) e o front matter (4.4).

---

## 11. Pontos que exigem aprovação do usuário

1. **Stack:** manter Hugo (v0.171.0) com templates próprios no repo, sem tema, sem Node/Tailwind no build (ADR-001, ADR-004).
2. **URLs novas das páginas:** `/sobre/`, `/experiencia/`, `/projetos/` (PT) e `/en/about/`, `/en/experience/`, `/en/projects/` (EN); blog continua em `/posts/` com rótulo "Blog" no menu. `/about/` antigo redireciona para `/sobre/`.
3. **Sons por síntese (Web Audio), sem arquivos de áudio** (ADR-005).
4. **Corpo de texto com fonte do sistema**; fonte pixel (OFL, máx. 2 arquivos) só em títulos/UI.
5. **Build agendado diário** para publicar posts com data futura (ADR-007). Atenção: o post do LocalStack **nunca foi ao ar** por esse motivo (achado A1).
6. **Não reescrever o histórico do git** (os 30+ MB de `node_modules`/`public` ficam no histórico; só saem do índice).
7. **Categorias mantidas** (`/categories/...`) como lista simples; **tags** desligadas (`/tags/` redireciona para `/posts/`).

---

## Aprovação do usuário — portão de Arquitetura (APROVADO em 2026-12-02)
- Stack e demais pontos da seção 11: **aprovados** (Hugo 0.171 extended, tema próprio, sem Node/Tailwind, Web Audio, fonte pixel só em títulos/UI, categorias sim e tags não, sem reescrever o histórico).
- **Build agendado diário: aprovado** (ADR-007).
- **Timeline:** mostrar **todos** os cargos. Os anteriores a dev (Brother's Film, Editora Cidade Nova, SEEN, SICES) aparecem como "fases iniciais", compactos e recolhidos por padrão (`<details>`); **não** usar `hidden: true`.
- **Seletor de idioma:** bandeiras pixel-art SVG 🇧🇷/🇺🇸 + texto "PT"/"EN" no header (ver 01-discovery.md §11). Sem banner "View in English?".
- **Hugo local:** autorizado a instalar via Homebrew para validar o build.
