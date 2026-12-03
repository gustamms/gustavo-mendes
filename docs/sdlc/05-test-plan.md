# 05 — Plano de testes e relatório de QA: redesign 8 bits

> Fase: QA · 2026-12-02 · Branch `feat/redesign-8bits` (mudanças não commitadas) · Hugo 0.171.0
> Base: `01-discovery.md` (§4 critérios, §10 e §11 decisões), `02-ux.md`, `03-ui.md` (§9 prevalece), `04-architecture.md`.
> Limite do ambiente: sem navegador headless nem `hugo server`. Tudo abaixo é **análise estática do HTML/CSS/JS gerado e dos templates** mais um script automatizado. Itens que dependem de renderização real ficam como **MANUAL** (checklist na seção 5).

## 0. Como executar

```
scripts/qa/check-site.sh              # builda em $TMPDIR/qa-out (--panicOnWarning, baseURL de produção) e verifica
scripts/qa/check-site.sh --no-build   # reusa $TMPDIR/qa-out
scripts/qa/check-site.sh public       # modo CI: verifica um diretório já gerado (é o que o hugo.yml chama)
```

Requer `hugo` (só para o teste de data futura/draft; sem ele esse teste vira SKIP), `python3` (somente stdlib) e `gzip`. Zero npm. Saída `PASS/FAIL/WARN`; `FAIL` derruba o exit code (e portanto o deploy no CI), `WARN` não.

### Resultado da execução (2026-12-02, Hugo 0.171.0)

- Build com `--minify --panicOnWarning` e baseURL de subpath: **OK** (PT 14 páginas, EN 10, 10 aliases, 34 ms).
- Script: **0 FAIL, 2 WARN, 62 PASS**. Também rodado em modo diretório (`check-site.sh <dir>`) com o mesmo resultado.
- Teste de mutação do próprio script (img sem alt, href `/x`, `<script>` de CDN, id duplicado, 2 `<h1>`): todos detectados (6 FAIL), então as verificações não são falsos-positivos "sempre verdes".
- WARN 1: meta description repetida (`/categories/aws/` = home). WARN 2: `robots.txt` sem linha `Sitemap:`.

Medidas obtidas: CSS 29,5 KB min / **6,4 KB gzip** (orçamento 20), `main.js` **2,2 KB gzip** (5), `sfx.js` **0,65 KB gzip** (4), fontes 9,6 KB e 9,4 KB (25), HTML da home 4,1 KB gzip (30), peso estimado da home ~23 KB (200), `og/default.png` 16 KB (150).

## 1. Matriz critério de aceite → teste → status

Legenda: **PASS** = verificado por script/análise estática; **FAIL** = defeito encontrado (ver §2); **MANUAL** = precisa de navegador (checklist §5). `S:` = grupo do `check-site.sh`.

### US-01 Home
| Critério | Como testar | Status | Evidência |
|---|---|---|---|
| Nome, cargo, links das 4 seções acima da dobra | Estático: `<h1>`, `.hero__role`, `.site-nav` no HTML; dobra real = MANUAL | PASS (estático) / MANUAL (dobra) | `index.html`: h1 "Gustavo Mendes", "Tech Manager @ PicPay", nav com 4 links + cards "Escolha sua fase". |
| PRESS START leva ao conteúdo e não bloqueia | Inspeção de `home.html:15` + `main.js` | PASS | É `<a href="#fases" data-start>`; JS só foca o `h2#fases` (`tabindex=-1`). Sem JS o âncora funciona. Alcançável por teclado. |
| Links GitHub, LinkedIn, X, Instagram com rótulo | `S:` conteúdo; inspeção do HTML | PASS | LinkedIn/GitHub no hero; X e Instagram no rodapé (abaixo da dobra, aceitável); texto visível + `rel=noopener`. |

### US-02 Sobre
| Critério | Teste | Status | Evidência |
|---|---|---|---|
| Bio atual, formação, certificação, contatos | `S:` conteúdo PT | PASS | "Tech Manager no PicPay"; Eng. da Computação / Facens 2015–2021; pós PUC Minas; MBA; AWS CP. |
| Graduação = Eng. da Computação (§11) | `S:` | PASS | Contém "Engenharia da Computação", não contém "Engenharia de Software". |
| AWS CP exibida como expirada (§11) | `S:` PT e EN | PASS | "(expirada)" e "(expired)" + selo "desbloqueada antes / unlocked before". |
| EN totalmente em inglês | Leitura de `en/about/index.html` | PASS | Todo o corpo em inglês. |

### US-03 Experiência
| Critério | Teste | Status | Evidência |
|---|---|---|---|
| Ordem cronológica reversa com empresa/cargo/período/resumo | Cabeçalhos do HTML vs `00-linkedin-profile.md` | PASS | PicPay (4 cargos) → Infocensus → TC Brasil → grupo "Fases iniciais" (SICES, SEEN, Editora, Brother's). Datas conferem com o perfil. |
| `current` primeiro e destacado | HTML | PASS | PicPay `world--current` com badge "Nível atual", `<details open>`. |
| Fases iniciais recolhidas (`03-ui §9 R4`) | `S:` | PASS | `<details class=early__box>` sem `open`. |
| Nova entrada no YAML aparece sem mexer em template | Revisão de `experience.html`/`world.html` | PASS (por revisão) | Template itera `data/experience.yaml`. Não executei inclusão real (não posso editar `data/`). |

### US-04 Projetos
| Critério | Teste | Status | Evidência |
|---|---|---|---|
| Cards com nome, descrição, stack, link | HTML de `/projetos/` | PASS | 3 destaques + "Mais itens" (Entendendo Algoritmos). |
| `featured` no topo; `hidden` oculto | Revisão de `projects.html` | PASS (por revisão) / MANUAL (hidden não exercitado) | Ordenação featured/order/year no partial. Recomendo teste manual alterando `hidden: true`. |
| Links externos `rel=noopener` + indicação visual | `S:` | PASS | `target=_blank rel="noopener noreferrer"`, ícone `ext` e `sr-only "(abre em nova aba)"`. |

### US-05 Blog (lista)
| Critério | Teste | Status | Evidência |
|---|---|---|---|
| Ordem decrescente, título, data, descrição, tempo de leitura | HTML `posts/index.html` | PASS | Card com `<time>`, "3 min de leitura", descrição. |
| EN + post só em PT = selo "PT", link sem quebra | HTML `en/posts/index.html` | PASS | `badge` "PT" com `aria-label="Post in Portuguese"`, link para `/posts/...` com `lang=pt-BR`; `S:` links internos resolvem. |
| `draft: true` fora do build | `S:` build real + cópia com post draft | PASS | `kafka-como-comecar` ausente de lista, sitemap, RSS; post `qa-draft` não gerado. |

### US-06 Blog (post)
| Critério | Teste | Status | Evidência |
|---|---|---|---|
| Corpo ≥ 16 px, 60–80 caracteres, line-height ≥ 1.5, fonte não-pixel | CSS: `body` 1rem/1.6 (1.125rem ≥768px), `.prose` `--measure:68ch`, `line-height:1.7`, `--f-body` system-ui | PASS | `tokens.css:21,28`, `prose.css:1`. |
| Código com destaque AA e rolagem horizontal | Contraste calculado (§3.1) e `pre{overflow:auto}` | PASS (estático) / MANUAL (320 px) | Tokens do Chroma 6,3–11,8:1 sobre `--c-sunken`; `<pre tabindex=0>` para rolagem por teclado. |
| URL antiga `/posts/localstack-s3-como-usar/` responde | `S:` rotas | PASS | Arquivo gerado na mesma URL. |
| Fim do post: voltar à lista + anterior/próximo | `posts/page.html:16-19` | **FAIL (B1)** | Só há link "Voltar ao blog" no topo; o `<nav class=post-nav>` do final fica **vazio** (1 post só). |
| Tabelas não quebram o layout no mobile | `prose.css:17-18` | **FAIL (B3)** | `.table-wrap` nunca é gerado; `table{min-width:480px}` estoura 320 px. Sem post com tabela hoje, defeito latente. |

### US-07 Idioma
| Critério | Teste | Status | Evidência |
|---|---|---|---|
| Seletor visível em todas as páginas, também no mobile | `S:` | PASS | `nav.lang` com bandeira SVG + "PT"/"EN" em 100% das páginas reais; header sem breakpoint que o oculte (`layout.css:114-117` só esconde o texto do som). |
| Vai para a página equivalente | `S:` pares PT/EN | PASS | home, experiência, projetos, sobre e blog ligados nos dois sentidos. |
| Sem tradução → home do outro idioma **com aviso discreto** | `lang-switch.html:16`, `i18n pt_only_notice` | **FAIL (B4)** | Só texto `sr-only`; nenhum aviso visível. A chave `pt_only_notice` existe e não é usada. |
| `lang` e `hreflang` corretos | `S:` | PASS | `pt-BR`/`en-US`; 36 alternates recíprocos, `x-default` presente, todos apontam para páginas existentes. |
| `aria-current` no idioma ativo (§11) | `S:` | PASS | `aria-current="true"` em todas as páginas. |
| Sem redirecionamento automático, sem banner "View in English?" | `S:` + `main.js` | PASS | Nenhum código de detecção; texto ausente. |
| Bandeiras SVG pixel, não emoji | `sprite.html`/`icons.svg` | PASS | `#i-flag-br`, `#i-flag-us`, `crispEdges`, `aria-hidden`. |

### US-08 Sons
| Critério | Teste | Status | Evidência |
|---|---|---|---|
| Padrão mudo, nada baixado | `S:` + revisão do JS (§4) | PASS | `sfx.js` só entra por `import()` dentro de `loadSfx()`, chamado em `activate()`. Sem `<link modulepreload>` nem `<script src>` para ele. Sons são síntese Web Audio: **zero** arquivos de áudio. |
| Toggle com teclado, `aria-pressed`, rótulo | HTML + JS | PASS (com ressalva B8) | `<button type=button aria-pressed>` nativo; o `aria-label` muda junto com o estado (redundante). |
| Preferência persiste | `main.js:14-16,31` | PASS (estático) / MANUAL | `localStorage` via `try/catch`. |
| Sem JS não existe controle quebrado | HTML | PASS | `<button hidden>`; JS o revela. |

### US-09 Konami
| Critério | Teste | Status | Evidência |
|---|---|---|---|
| Sequência ↑↑↓↓←→←→BA dispara efeito ≤ 5 s | Revisão `main.js:131-149` | PASS (estático) / MANUAL | `setTimeout(closeOneUp, 5000)`; confete 3,5 s + atraso ≤ 1,2 s = 4,7 s. |
| Reduced motion = versão estática | `main.js` + `components.css:188` | PASS | `calm` pula confete e classe `konami`; banner sem animação, 4 s. |
| Ignorado em campos de texto | `main.js:141-142` | PASS | `closest("input, textarea, select, [contenteditable]")` + `isContentEditable`. |
| Esc fecha, sem bloquear navegação | `main.js:139` | PASS | Banner não modal, sem focus trap. |
| Alternativa mobile | 5 toques no logo | PASS (estático) / MANUAL | Janela de 3 s com `sessionStorage` em `try/catch`. |

### US-10 404
| Critério | Teste | Status | Evidência |
|---|---|---|---|
| Página "GAME OVER", CONTINUE? → home, links das seções | HTML `404.html` | PASS | `/404.html` na raiz (a única que o GitHub Pages serve), botão "Sim/Continuar", links de menu. |
| Idioma padrão + oferece o outro | HTML | PASS | PT com botão "Home in English". |
| `noindex` | `S:` | PASS | |
| Servida em URL inexistente de verdade | Comportamento do Pages | MANUAL | Testar após deploy. |

### US-11 Responsividade
| Critério | Teste | Status | Evidência |
|---|---|---|---|
| 320–1920 px sem rolagem horizontal | CSS: `body{min-width:320px}`, grids com `minmax(min(100%,300px),1fr)`, `overflow-wrap:anywhere` nos títulos | MANUAL | Revisão estática sem achados, exceto tabelas (B3). |
| Alvos ≥ 44×44 | Revisão CSS (§3.4) | PASS (estático) | Logo, idioma, som, botões, social, nav (60 px), fechar 1UP: todos ≥ 44. |
| Pixel art nítida | `image-rendering:pixelated`, `shape-rendering:crispEdges` | PASS | `base.css:46,47`, `layout.css:84`. Avatar 32×32 servido como PNG. |

### US-12 Acessibilidade
| Critério | Teste | Status | Evidência |
|---|---|---|---|
| Axe/Lighthouse ≥ 95, 0 críticas | — | MANUAL | Não executável aqui. CI roda `html-validate`. |
| Contraste ≥ 4,5:1 / 3:1 | Cálculo dos tokens (§3.1) | PASS | Todos os pares usados no CSS passam; menor texto = 4,55:1 (rosa sobre surface, só ícone). |
| Teclado, foco visível, skip link | `S:` + CSS | PASS com ressalva | Skip link é o 1º focável e o alvo `#conteudo` existe em todas as páginas; **foco invisível no idioma ativo (B2)** e no fechar do 1UP (B10). |
| Reduced motion | CSS | PASS | §3.3. |
| Nada pisca > 3×/s | CSS | PASS | Único blink = 1 s, `steps(1)` (1 Hz). Ressalva B9 (2.2.2). |
| Fonte pixel só em UI/títulos | CSS | PASS | Corpo/prosa/código em system-ui/mono. |
| `alt` em imagens | `S:` | PASS | 100% com `alt` (decorativas `alt=""`). |
| 1 `<h1>`, sem saltos de nível | `S:` | PASS (B7: `h2` dentro de seção `h2` na home) | |

### US-13 SEO
| Critério | Teste | Status | Evidência |
|---|---|---|---|
| `<title>`, description, canonical, OG, Twitter por página | `S:` | PASS | 16 páginas reais; 404 sem canonical por ser `noindex` (decisão coerente). |
| Title único por página | `S:` (por idioma) | PASS | |
| Description única | `S:` | **WARN (B5)** | `/categories/aws/` e `/en/categories/` herdam a da home. |
| Imagem OG padrão 1200×630 existente | `S:` + `file` | PASS | `og/default.png` 1200×630, 16 KB, URL absoluta do baseURL. |
| `sitemap.xml` com alternates, `robots.txt`, RSS | `S:` | PASS / **WARN (B6)** | Sitemap índice PT/EN com `xhtml:link`; sem alias/404/draft; RSS do blog só com o post publicado; `robots.txt` sem `Sitemap:`. |
| Subpath: nenhum link/asset sem `/gustavo-mendes/` | `S:` | PASS | 0 `href/src` absolutos fora do subpath; CSS usa `../fonts/` relativo. |
| Sem terceiros | `S:` | PASS | 0 hosts externos em `src`, `link`, CSS `url()`/`@import`, JS `import()/fetch`. |

### US-14 Performance
| Critério | Teste | Status | Evidência |
|---|---|---|---|
| Lighthouse ≥ 90, LCP < 2,5 s, CLS < 0,1 | — | MANUAL | Indicadores favoráveis: HTML+CSS+JS+fonte+avatar ≈ 23 KB; `<img>` com width/height; preload só da Pixelify. |
| Fontes self-hosted, subset, `font-display:swap` | `S:` + `tokens.css:1-2` | PASS | 2 woff2 < 10 KB. |
| Peso < 500 KB sem áudio | `S:` | PASS | ≈ 23 KB. |
| Sem JS tudo funciona | Revisão | PASS | §4. |

### US-15 Manutenção
| Critério | Teste | Status | Evidência |
|---|---|---|---|
| Post por Markdown + push publica | `.github/workflows/hugo.yml` | PASS (por revisão) | Workflow já está em Hugo 0.171.0 com checksum, build, `checks`, deploy; schedule diário publica posts agendados. |
| Post com data futura não publicado | `S:` cópia temporária + post 2099 | PASS | Não aparece em lista, sitemap nem RSS. |
| Editar YAML atualiza páginas | Revisão | PASS (por revisão) | |

### Higiene e URLs antigas (§5, §10)
| Critério | Status | Evidência |
|---|---|---|
| `/about/`, `/pt/`, `/tags/`, `/posts/markdown-cheat-sheet/`, `/posts/kafka-como-comecar/`, `/categories/css/`, `/categories/javascript/` redirecionam (meta refresh + canonical) | PASS | `S:` verifica destino e existência. |
| `markdown-cheat-sheet` apagado; `kafka` draft | PASS | Fora do build. Lembrar de remover o alias do Kafka ao publicá-lo (comentário já existe em `content/posts/_index.md`). |
| `public/`, `node_modules/`, `themes/lowkey` fora do repo | PASS | Aparecem como `D` no `git status`; `.gitignore` cobre `public/`, `resources/_gen/`, `node_modules/`. |

## 2. Bugs encontrados

Nenhum bloqueante. Nenhum alto. Os "médios" não impedem o release, mas B1 e B4 são critérios de aceite não atendidos.

| ID | Sev. | Onde | Passos / esperado vs. obtido | Correção sugerida |
|---|---|---|---|---|
| **B1** | Média | `layouts/posts/page.html:16-19` | Abrir um post. **Esperado (US-06):** ao final, link para voltar à lista e anterior/próximo. **Obtido:** só "Voltar ao blog" no topo; o `<nav class="post-nav" aria-label="Posts">` fica vazio quando não há vizinhos (landmark vazio para leitores de tela). | Renderizar o `nav` só se houver prev/next e sempre incluir um `a.backlink` para a lista no fim do artigo. |
| **B2** | Média | `layout.css:42,44` + `base.css:34` | Tabular até o link do idioma ativo. **Esperado:** anel de foco visível (WCAG 2.4.7). **Obtido:** outline amarelo `-6px` (interno) sobre fundo `--c-yellow` do `aria-current`; razão ≈ 1:1, o anel some. | `.lang a[aria-current]:focus-visible{outline-color:var(--c-ink)}` ou `outline-offset:3px` com o anel fora do botão. |
| **B3** | Média | `prose.css:17-18`; falta `layouts/_markup/render-table.html` | Post com tabela Markdown em 320 px. **Esperado:** tabela rola dentro do contêiner (US-11). **Obtido:** nada gera `.table-wrap`; `min-width:480px` provoca rolagem horizontal da página. Latente (nenhum post tem tabela). | Criar hook que envolve `<table>` em `<div class="table-wrap" tabindex="0" role="region" aria-label="Tabela">`. |
| **B4** | Média | `layouts/_partials/lang-switch.html:16`; `i18n/*.toml:83` | Em um post só PT, clicar em EN. **Esperado (US-07):** chega na home/lista EN com aviso discreto. **Obtido:** nenhum aviso visível (só `sr-only` no link). `pt_only_notice` está definida e sem uso. | Em `/en/posts/` (ou na home EN quando vier de um post) mostrar `.notice` com `pt_only_notice`, ou `title`/tooltip visível no link. Mínimo: aviso na lista EN já que ela mostra posts PT. |
| B5 | Baixa | `layouts/_partials/seo.html:4,12` | `/categories/aws/` e `/en/categories/` usam a description da home (`site.Home.Description`). | Para `term`/`taxonomy`, descrever com `printf` ("Posts na categoria X"). |
| B6 | Baixa | `hugo.toml` (`enableRobotsTXT`), sem `layouts/robots.txt` | `robots.txt` = só `User-agent: *`. | Criar `layouts/robots.txt` com `User-agent: *`, `Allow: /` e `Sitemap: {{ "sitemap.xml" \| absURL }}`. |
| B7 | Baixa | `layouts/_partials/post-card.html:3` (usado em `home.html` "Último post") | Home: `<h2>Último post</h2>` contém `<h2>` do card; hierarquia errada. | Parâmetro de nível (`h3` na home, `h2` nas listas). |
| B8 | Baixa | `assets/js/main.js:41` | `aria-pressed` + `aria-label` que muda ("Som: ligado") ⇒ leitor diz "Som: ligado, botão, pressionado" (estado duplicado e potencialmente contraditório). | Rótulo fixo ("Som") e deixar só o `aria-pressed` comunicar o estado; texto visível pode continuar mudando via `aria-hidden`. |
| B9 | Baixa | `components.css:17`, `home.html:15` | Cursor do PRESS START pisca para sempre (WCAG 2.2.2, nível A: > 5 s sem pausa). Decorativo e 1 Hz, mas a norma não abre exceção. | `animation: blink 1s steps(1) 5` (para após ~5 s) ou só pisca em `:hover/:focus`. |
| B10 | Baixa | `components.css:178-184` | Foco do `×` do banner 1UP: anel amarelo sobre fundo verde (≈ 1,1:1). | `.oneup__close:focus-visible{outline-color:var(--c-ink)}`. |
| B11 | Baixa | `base.css:11` | Barra de navegação fixa no rodapé (mobile) pode cobrir o elemento focado ao tabular (WCAG 2.4.11). Só há `scroll-padding-top`. | `scroll-padding-bottom: calc(var(--tabbar-h) + 16px)`. |
| B12 | Baixa | `footer.html:19-22` | Duas `nav` "Idioma / Language" e dois botões de som na mesma página (landmarks duplicados; `unique-landmark` do html-validate fica em warn). | Distinguir `aria-label` do rodapé ou remover o seletor do rodapé (o do header é sempre visível por decisão do usuário). |
| B13 | Baixa | `i18n/pt.toml:38-40` | Página PT exibe "High scores/High score" em inglês sem `lang="en"`. | Aceitar como termo de jogo e marcar `lang="en"`, ou traduzir ("Recordes"). |
| B14 | Info | `data/experience.yaml:14` vs `i18n role_line` | Cargo é "Technical Manager" na timeline e "Tech Manager" no hero (LinkedIn usa ambos). | Padronizar com o usuário. |
| B15 | Info | `main.js:138` | `keydown` do Konami não filtra `e.repeat`; segurar uma tecla avança a sequência. Irrelevante na prática. | `if (e.repeat) return;` |

Itens verificados e **sem defeito** (para evitar retrabalho): CI já usa Hugo 0.171.0 (os templates exigem ≥ 0.146 por causa de `_partials/`, `_markup/`, `hugo.Data`); aliases geram HTML com `refresh`+`canonical`; o draft e o futuro não vazam para sitemap/RSS; `og:image` tem URL absoluta com subpath.

## 3. Revisão estática de acessibilidade

### 3.1 Contraste dos tokens usados (WCAG 2.1, calculado a partir de `tokens.css`)
| Uso real no CSS | Par | Razão | Mínimo | |
|---|---|---|---|---|
| Corpo | texto `#FFF8E7` / bg `#1B1B3A` | 15,7 | 4,5 | OK |
| Texto em cards, nav, tags | texto / surface · surface-hi · sunken | 12,5 · 10,6 · 17,3 | 4,5 | OK |
| Texto secundário (`--c-text-muted`) | sobre bg · surface · surface-hi · sunken | 8,8 · 7,0 · 5,9 · 9,6 | 4,5 | OK |
| Links | ciano / bg · surface · sunken | 10,7 · 8,5 · 11,8 | 4,5 | OK |
| Link visitado (prosa) | `#C7B5FF` / bg · surface | 9,1 · 7,3 | 4,5 | OK |
| Botão primário, idioma ativo, skip link | tinta / amarelo | 11,5 | 4,5 | OK |
| Botão secundário hover, idioma hover | tinta / ciano | 10,7 | 4,5 | OK |
| Som ligado | tinta / verde | 10,4 | 4,5 | OK |
| Badge padrão | tinta / rosa | 5,7 | 4,5 | OK |
| Cargo no hero, eyebrow | amarelo / bg · sunken | 11,5 · 12,7 | 4,5 | OK |
| Código inline | laranja / sunken | 9,0 | 4,5 | OK |
| Título do alerta | laranja / surface | 6,5 | 4,5 | OK |
| 404 "GAME OVER" (texto grande) | rosa / bg | 5,7 | 3 | OK |
| Ícones rosa em cards (`stage-card__icon`) | rosa / surface | 4,55 | 3 | OK |
| Bordas/linhas (`--c-line`) | `#7F7DD0` / bg · surface | 4,5 · 3,6 | 3 | OK |
| Chroma: palavra-chave, string, número, função, comentário | rosa/verde/laranja/ciano/muted / sunken | 6,3 · 11,5 · 9,0 · 11,8 · 9,6 | 4,5 | OK |
| Botão desabilitado | `#8F8EC4` / surface-hi | 3,65 | isento | OK |
| Foco `--c-focus` (amarelo) | sobre bg escuro | 11,5 | 3 | OK, mas **falha** sobre fundos amarelo/verde (B2, B10) |

Nenhum par de texto usado falha. Pares que falhariam e **não** são usados: texto claro sobre rosa (2,75) e sobre verde (1,5); `--c-soil` (decorativo).

### 3.2 Foco, ARIA e landmarks
- `:focus-visible{outline:4px solid yellow; offset:3px}` global (`base.css:34`); `.btn` com offset 4; cards-link usam `::after` com outline. `main:focus{outline:none}` é aceitável (só recebe foco programático). Exceções com anel invisível: B2, B10.
- `aria-current`: nav usa `page` (exata) e `true` (ancestral, ex.: post → Blog); idioma usa `true`, conforme §11.
- `aria-pressed` no botão de som (B8 sobre o rótulo). Botões duplicados (header e rodapé) são sincronizados por `paint()`.
- `<main id=conteudo tabindex=-1>` + skip link primeiro focável em 16/16 páginas.
- Live regions: `#status` (`role=status`, sempre no DOM, bom) e `#oneup` (`role=status` mas nasce `hidden`; anúncio ao exibir é pouco confiável; o efeito é um easter egg, risco baixo).
- `<details>/<summary>` nativos na timeline, com `<h3>` dentro do `summary`; "Fases iniciais" usa `role=heading aria-level=3`.
- Bandeiras `aria-hidden` + texto "PT"/"EN" visível, `lang` e `hreflang` no link. O nome acessível é só "PT"/"EN" (aceitável; um `aria-label` "Português" melhoraria).

### 3.3 `prefers-reduced-motion` (cobertura de TODAS as animações)
Inventário: `blink`, `oneup-in`, `fall` (confete), transições de `.btn/.cart/.post-card/.score/.stage-card`, `scroll-behavior:smooth`, barra XP (JS), contagem do 404 (JS).
- `base.css:44-51` zera `animation-*` e `transition-duration` globalmente, remove `scroll-behavior`, anula `transform` em hover/active dos componentes e oculta `.xp`.
- `components.css:188` remove a animação do banner e `display:none` no confete.
- `main.js`: `reduceMotion()` impede a barra de XP, o confete, a classe `html.konami` e a contagem do 404 (o número é ocultado).
- Resultado: **cobertura completa**. Único `transform` residual: `.sound:active{translateY(2px)}` (feedback de clique, não é animação).

### 3.4 Alvos de toque ≥ 44 px
Logo 44 (`.logo`), idioma 44×44 (`.lang a`), som 44×44 (`.sound`), botão 48 (`.btn`) / 44 (`.btn--sm`), social 44, nav mobile 60, nav desktop 44, `summary` 44, fechar 1UP e aviso 44, `backlink` 44, card de fase ≥ 56. `.tag` (28 px) **não** é interativo. Links inline na prosa estão isentos (WCAG 2.5.8 exceção "inline").

### 3.5 Konami em campos de texto
`main.js:141-142`: ignora `input, textarea, select, [contenteditable]` e `isContentEditable`; também ignora combinações com Ctrl/Meta/Alt. Hoje não há `input` no site, então o risco é teórico.

## 4. Revisão do JS (`assets/js/main.js` 4,99 KB min, `sfx.js` 1,2 KB min)

| Requisito | Resultado |
|---|---|
| Som só carrega ao ativar | **OK.** `sfxSrc` vem de `data-sfx-src`; `import(sfxSrc)` está só em `loadSfx()`, chamado por `activate()`. Com preferência salva "on", o módulo só é importado no primeiro gesto (`pointerdown`/`keydown`), por regra de autoplay. Sem `modulepreload`. Sem arquivos de áudio. |
| `localStorage` com `try/catch` | **OK.** Wrapper `store.get/set`. `sessionStorage` (5 toques) também protegido em `getItem`, `setItem` e `removeItem`. Modo privado ou storage bloqueado não quebra. |
| Falha de áudio | **OK.** `init()` em `try/catch`; erro mostra `#status` com `data-error`, preferência volta a "off". |
| Sem JS | **OK.** Botão de som `hidden`; `#oneup` `hidden`; nenhum conteúdo depende de JS; "Press start" é âncora; código sem botão "Copiar". Na 404 sem JS o "10" fica estático (decorativo, `aria-hidden`). |
| Erros por elementos ausentes | **OK.** Todas as buscas usam `?.`/guarda (`$("#oneup")`, `[data-logo]`, `.xp__fill`, `#count`). |
| Corrida de ativação | Se a preferência é "on" e o 1º gesto é o clique no próprio toggle, `arm` ativa e em seguida o clique desliga; estado final coerente ("off"). OK. |
| Listeners globais | `mouseover` com filtro por seletor e debounce de 150 ms em `sfx.hover`; custo desprezível. |
| `reduceMotion()` | Lido a cada uso (reage a mudança de preferência). |
| Ressalvas | B8 (rótulo do toggle), B15 (`e.repeat`). `import()` dinâmico não aceita SRI (limitação da plataforma; o arquivo é fingerprinted e do mesmo origin). |

## 5. Checklist MANUAL (navegador real)

Tempo estimado: 20 min. Usar o site publicado (ou `hugo server` na sua máquina).

1. **320 px** (DevTools, iPhone SE): sem rolagem horizontal em Home, Experiência, Projetos, Sobre, Blog, post e 404; header com logo + PT/EN + som sem quebrar; barra de abas inferior com 4 itens legíveis; foco/toque não fica atrás da barra.
2. **768 px**: nav horizontal no topo, cards de fase em 4 colunas, bandeiras no tamanho grande, cursor ▶ ao passar/focar no menu.
3. **Desktop (1280–1920)**: hero em 2 colunas, nada esticado, linha do post em ~68 caracteres.
4. **Teclado** (só Tab/Shift+Tab/Enter/Esc): primeiro Tab mostra "Pular para o conteúdo" e funciona; anel amarelo visível em todos os itens, **inclusive no idioma ativo (B2)** e no `×` do 1UP (B10); PRESS START leva a "Escolha sua fase" e o foco vai para o título; `<details>` da timeline abre com Enter/Espaço.
5. **Leitor de tela** (VoiceOver/NVDA): ordem de leitura; "PT/EN" anunciados com idioma; botão de som anuncia o estado uma vez só (B8); menu informa "página atual"; link externo diz "abre em nova aba"; blocos de código alcançáveis por teclado.
6. **Som**: carga inicial muda (DevTools > Network: nenhum `sfx.*.js` nem áudio); ativar o toggle baixa só `sfx.js` (~1 KB) e toca; recarregar mantém "ligado" e toca após o primeiro clique; desligar para tudo; navegar entre páginas mantém a preferência. Testar também com armazenamento bloqueado (aba anônima com cookies bloqueados): sem erros no console.
7. **Konami**: ↑↑↓↓←→←→B A em qualquer página mostra o 1UP e some em ≤ 5 s; Esc fecha; não dispara ao digitar num campo (se existir); com "Reduzir movimento" ativo não há confete nem animação; no celular, 5 toques rápidos no logo.
8. **Troca de idioma**: PT→EN em Sobre/Experiência/Projetos/Blog/Home cai na página equivalente; em um post (só PT) cai em `/en/` e verificar se há aviso (B4); voltar para PT; confirmar que o site não redireciona sozinho por idioma do navegador.
9. **404**: abrir `https://gustamms.github.io/gustavo-mendes/xyz`; deve servir "GAME OVER" com CONTINUE?, links das seções e botão "Home in English"; contagem 10→0 (parada com reduced motion).
10. **Redirects**: abrir `/about/`, `/pt/`, `/tags/`, `/posts/kafka-como-comecar/` e `/posts/markdown-cheat-sheet/` e confirmar que chegam ao destino.
11. **Lighthouse mobile** (home, post, Projetos): Perf/A11y/BP/SEO ≥ 90 (A11y ≥ 95); LCP < 2,5 s, CLS < 0,1. Axe DevTools nas mesmas páginas.
12. **Compartilhamento**: LinkedIn Post Inspector e X Card Validator na home e no post (imagem 1200×630 deve aparecer).
13. **`hidden: true`** em um projeto de `data/projects.yaml` some da lista e da home; entrada nova em `data/experience.yaml` aparece sem tocar em template.

## 6. Riscos residuais
- Lighthouse, axe, LCP/CLS, rolagem em 320 px e comportamento real de áudio/Konami **não foram medidos** (sem navegador). Os números de peso indicam folga grande, mas a confirmação é manual (§5).
- Pages não faz 301: os redirects são `meta refresh` (SEO aceita, mas há um flash). Sem como testar no Pages real sem deploy.
- `en/404.html` é gerado mas o Pages só serve `/404.html`; inofensivo.
- Um único post publicado: blog parece pequeno (já mitigado com texto "1 post for now").
- Os bugs B1 e B4 são lacunas de critério de aceite (US-06 e US-07). Se o time aceitar o desvio, registrar a decisão.
- CI roda `check-site.sh public` sem `hugo`, então o teste de data futura/draft é pulado lá (roda localmente e no build real o draft já é verificado).

## 7. Veredito

**Pronto para release, condicionado a corrigir B1, B2 e B4** (rápidas; as três têm correção de poucas linhas) e ao checklist manual §5 antes de divulgar. Não há bloqueantes nem altos. Os demais itens (B3, B5–B15) podem entrar em um segundo PR; B3 vira obrigatório assim que um post com tabela for publicado.
