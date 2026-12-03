# 01 — Descoberta: redesign 8 bits do site pessoal

> Fase: Descoberta (PM) · Data: 2026-12-02 · Base: `docs/sdlc/00-inputs.md`, `content/`, `config/_default/`
> Decisões já fechadas pelo usuário (não reabrir): estética 8 bits com interações leves (não é jogo jogável); seções Experiência, Projetos, Sobre, Blog; PT-BR + EN; sons opcionais desligados por padrão com mudo; easter eggs (Konami code); stack decidida pelo arquiteto; conteúdo de Experiência/Projetos vem de LinkedIn/GitHub.

---

## 1. Problema e objetivos

**Problema.** O site atual é um tema Hugo genérico (lowkey), sóbrio e sem identidade. O "Sobre" está desatualizado (fala em "desenvolvimento de software no PicPay", enquanto o GitHub diz "Tech Manager @PicPay"); não há seção de Experiência nem de Projetos; um dos 3 posts é exemplo do tema (`markdown-cheat-sheet`) e o post `kafka-como-comecar` tem corpo de placeholder (é o cheat sheet com outro título). O repo tem config duplicada e `public/`/`node_modules/` versionados. Resultado: o site não comunica quem o Gustavo é nem o que faz, e não dá vontade de voltar.

**Objetivos.**
1. **Identidade:** um site memorável, alegre, com estética 8 bits, que reflita a personalidade do Gustavo (inclusive o interesse por jogos — ver `sussurros-da-mata`).
2. **Clareza profissional:** em menos de 10 segundos, qualquer visitante entende quem ele é, cargo atual e como contatá-lo.
3. **Vitrine:** Experiência e Projetos organizados e fáceis de atualizar.
4. **Blog legível:** a diversão não pode atrapalhar a leitura de texto técnico longo.
5. **Base sustentável:** repo limpo, deploy automático, conteúdo em arquivos versionados, fácil de manter sozinho.

**Sucesso** = site publicado com as 4 seções em PT-BR e EN, Lighthouse ≥ 90 nas 4 categorias, WCAG AA, URLs antigas funcionando, e o Gustavo conseguindo adicionar um post/projeto/experiência editando só um arquivo de conteúdo.

## 2. Públicos e o que precisam achar em < 10 s

| Público | Contexto | Precisa achar em < 10 s |
|---|---|---|
| **Recrutador / tech lead / par de mercado** | Chega via LinkedIn/GitHub/link no CV, muitas vezes no celular, tempo curto | Nome, cargo atual (Tech Manager @ PicPay), áreas de foco, atalho para Experiência e contato (LinkedIn/GitHub/e-mail) |
| **Dev leitor do blog** | Chega via busca ou link compartilhado direto num post | Título, data, tempo de leitura, texto legível, código com destaque de sintaxe; link para outros posts |
| **Comunidade/curioso (amigos, Rinha, devs BR)** | Navegação casual, gosta do tema | A "brincadeira": PRESS START, sprites, sons opcionais, easter egg; projetos pessoais |
| **Visitante internacional** | Não lê PT | Seletor EN visível e conteúdo principal traduzido |

Persona principal do MVP: **recrutador/tech lead**. Desempate de decisões: clareza profissional > diversão.

## 3. Escopo

### MVP (entra)
- Home com "tela de título" (nome, cargo, CTA "PRESS START" que leva ao conteúdo, sem bloquear o acesso) e menu com as 4 seções.
- Páginas: Sobre, Experiência (timeline), Projetos (cards), Blog (lista + post), 404 "Game Over".
- Bilíngue PT-BR (padrão) e EN com seletor em todas as páginas; posts podem existir só em um idioma.
- Sons 8 bits opcionais (hover/clique/navegação), desligados por padrão, toggle de mudo persistido.
- 1 easter egg (Konami code) com efeito visual curto, sem impacto em quem não usa.
- Responsivo (mobile first), acessível (WCAG 2.1 AA), `prefers-reduced-motion`, fonte pixel só em títulos/UI e fonte legível no corpo de texto.
- SEO básico: title/description por página, OG/Twitter cards, sitemap, robots, `hreflang`, RSS do blog.
- Manutenção das URLs atuais dos posts (ou redirect).
- Conteúdo de Experiência e Projetos em arquivos de dados versionados (sem chamada a API em runtime).
- Limpeza do repo: remover `public/`, `node_modules/` versionados e configs duplicadas.

### Fora de escopo (non-goals do MVP)
- Jogo jogável, mapa de fases, personagem controlável.
- Comentários, newsletter, formulário de contato com backend.
- CMS/painel de edição; conteúdo é Markdown/dados no repo.
- Analytics com cookies (avaliar opção sem cookie no futuro — ver perguntas).
- Sincronização automática com API do GitHub/LinkedIn em runtime.
- Busca no blog, tags/categorias navegáveis elaboradas (categorias atuais podem ser apenas exibidas).
- Tradução obrigatória de todos os posts antigos.
- Temas alternativos (claro/escuro múltiplos), música de fundo, múltiplos easter eggs.

### Futuro (backlog)
Analytics sem cookie (ex.: GoatCounter/Plausible), busca client-side, mais easter eggs/conquistas ("achievements"), geração de Projetos a partir da API do GitHub em build time, página "Now/Uses", modo "CRT" com scanlines como toggle.

## 4. User stories (MoSCoW) com critérios de aceite

Legenda: **M** = Must, **S** = Should, **C** = Could, **W** = Won't (agora).

### US-01 Home / tela de título — **M**
Como recrutador, quero ver em segundos quem é o Gustavo e para onde ir.
- **Given** um visitante abre `/` em desktop ou mobile, **When** a página carrega, **Then** nome, cargo atual e links para Experiência, Projetos, Sobre e Blog aparecem acima da dobra sem precisar de interação.
- **Given** a home exibe "PRESS START", **When** o usuário clica, toca ou pressiona Enter, **Then** é levado ao menu/conteúdo principal; **And** o conteúdo nunca fica bloqueado atrás desse CTA (links acessíveis por teclado e leitores de tela).
- **Given** a home, **Then** há links para GitHub, LinkedIn e redes sociais (X, Instagram) com rótulos acessíveis.

### US-02 Sobre — **M**
- **Given** o visitante abre Sobre, **Then** vê bio curta atualizada (cargo Tech Manager @ PicPay), formação (Eng. de Software; pós em Arquitetura de Sistemas Distribuídos), certificação (AWS Cloud Practitioner) e links de contato.
- **Given** o idioma EN está ativo, **Then** a página Sobre é exibida inteiramente em inglês.

### US-03 Experiência — **M**
- **Given** o visitante abre Experiência, **Then** vê as posições em ordem cronológica reversa, cada uma com empresa, cargo, período (início–fim ou "atual") e resumo de 1–3 linhas.
- **Given** uma posição com `current: true`, **Then** ela aparece primeiro e é destacada visualmente (ex.: "NÍVEL ATUAL").
- **Given** o mantenedor adiciona uma entrada no arquivo de dados, **When** o site é publicado, **Then** a nova posição aparece sem alterar templates.

### US-04 Projetos — **M**
- **Given** o visitante abre Projetos, **Then** vê cards com nome, descrição curta, tecnologias e link para o repositório (e demo, se houver).
- **Given** um projeto com `featured: true`, **Then** ele aparece no topo da lista (e pode ser exibido na home).
- **Given** um projeto marcado `hidden: true` no arquivo de dados, **Then** ele não aparece no site.
- **Given** um card, **Then** os links externos abrem com `rel="noopener"` e indicam visualmente que são externos.

### US-05 Blog — lista — **M**
- **Given** o visitante abre o Blog, **Then** vê posts em ordem decrescente de data com título, data, descrição e tempo de leitura estimado.
- **Given** o idioma EN e um post existente só em PT, **Then** o post é listado com indicação "PT" (ou a lista mostra apenas posts do idioma — ver pergunta P5), sem link quebrado.
- **Given** posts com `draft: true`, **Then** eles não aparecem no build de produção.

### US-06 Blog — post — **M**
- **Given** um leitor abre um post, **Then** o corpo usa fonte não-pixel legível, ≥ 16 px, linha de 60–80 caracteres e line-height ≥ 1.5.
- **Given** um bloco de código, **Then** há destaque de sintaxe com contraste AA e rolagem horizontal sem quebrar o layout no mobile.
- **Given** a URL antiga `/posts/localstack-s3-como-usar/`, **When** acessada, **Then** retorna o post (200) ou redireciona para a nova URL.
- **Given** o final do post, **Then** há link para voltar à lista e para post anterior/próximo.

### US-07 Troca de idioma — **M**
- **Given** qualquer página, **Then** existe um seletor PT/EN visível no cabeçalho.
- **Given** o usuário está em uma página com tradução, **When** troca o idioma, **Then** vai para a página equivalente no outro idioma; **When** não há tradução, **Then** vai para a home/lista do outro idioma com aviso discreto.
- **Given** o `<html>`, **Then** o atributo `lang` reflete o idioma da página e há `<link rel="alternate" hreflang>` para as versões existentes.
- **Given** primeira visita, **Then** o idioma padrão é PT-BR (sem redirecionamento automático por navegador — ver P4).

### US-08 Sons — **S**
- **Given** primeira visita, **Then** nenhum som toca (padrão: mudo).
- **Given** o usuário ativa o som no toggle, **When** interage com elementos de navegação, **Then** ouve efeitos curtos (< 1 s) 8 bits; **And** a preferência persiste entre páginas e visitas (localStorage).
- **Given** o toggle, **Then** é operável por teclado, tem `aria-pressed` e rótulo acessível.
- **Given** os sons estão mudos, **Then** nenhum arquivo de áudio é baixado (carregamento sob demanda).

### US-09 Easter egg (Konami code) — **S**
- **Given** qualquer página, **When** o usuário digita ↑ ↑ ↓ ↓ ← → ← → B A, **Then** dispara um efeito visual temporário (≤ 5 s) e, se o som estiver ativo, um jingle.
- **Given** `prefers-reduced-motion: reduce`, **Then** o efeito é uma versão estática (ex.: mensagem/badge), sem animação intensa.
- **Given** o foco está em um campo de texto, **Then** a sequência não é capturada.
- **Given** o easter egg ativado, **Then** não há bloqueio de navegação e pode ser fechado com Esc.

### US-10 404 "Game Over" — **M**
- **Given** uma URL inexistente, **Then** o servidor serve a página 404 temática "GAME OVER" com opção "CONTINUE?" levando à home e links para as seções.
- **Given** a 404, **Then** está no idioma padrão e oferece o outro idioma.

### US-11 Responsividade / mobile — **M**
- **Given** larguras de 320 px a 1920 px, **Then** não há rolagem horizontal no layout (exceto blocos de código) e nenhum conteúdo é cortado.
- **Given** mobile, **Then** o menu é acessível por toque com alvos ≥ 44×44 px.
- **Given** sprites/pixel art, **Then** são renderizados nítidos (`image-rendering: pixelated`) em telas de alta densidade.

### US-12 Acessibilidade — **M**
- **Given** qualquer página, **When** auditada (axe/Lighthouse), **Then** zero violações críticas/sérias e score Lighthouse Acessibilidade ≥ 95.
- **Given** a paleta vibrante, **Then** todo texto tem contraste ≥ 4.5:1 (≥ 3:1 para texto grande/ícones).
- **Given** navegação só por teclado, **Then** todos os elementos interativos são alcançáveis, com foco visível, e há link "pular para o conteúdo".
- **Given** `prefers-reduced-motion: reduce`, **Then** animações não essenciais (parallax, blink, scanlines animadas, transições de "fase") são desativadas.
- **Given** nenhum elemento pisca mais de 3 vezes por segundo.
- **Given** fonte pixel, **Then** é usada apenas em títulos, menu e elementos de UI; parágrafos e posts usam fonte legível.
- **Given** imagens/sprites informativos, **Then** têm `alt`; decorativos têm `alt=""`/`aria-hidden`.

### US-13 SEO e compartilhamento — **M**
- **Given** qualquer página, **Then** tem `<title>` e `meta description` únicos, `canonical` e tags OG/Twitter (title, description, image, url, locale).
- **Given** um post compartilhado no LinkedIn/X/WhatsApp, **Then** o preview mostra título, descrição e imagem (imagem padrão 8 bits 1200×630 se o post não tiver).
- **Given** o build, **Then** gera `sitemap.xml` (com alternates de idioma), `robots.txt` e RSS do blog.

### US-14 Performance — **M**
- **Given** home, um post e Projetos medidos com Lighthouse mobile, **Then** Performance, Acessibilidade, Boas Práticas e SEO ≥ 90.
- **Given** a home, **Then** LCP < 2,5 s, CLS < 0,1 em conexão 4G simulada; peso total transferido < 500 KB sem áudio.
- **Given** a fonte pixel, **Then** é self-hosted, com subset e `font-display: swap`.
- **Given** JS desabilitado, **Then** todo o conteúdo e a navegação funcionam (sons/easter egg são aprimoramento progressivo).

### US-15 Manutenção de conteúdo — **S**
- **Given** o mantenedor cria um arquivo Markdown de post com front matter (title, date, description, tags, lang), **When** faz push na `master`, **Then** o post é publicado automaticamente.
- **Given** o mantenedor edita o arquivo de dados de Experiência/Projetos, **Then** a página é atualizada sem tocar em código.

### Won't (agora)
Comentários, busca, analytics, CMS, jogo jogável, música de fundo, múltiplos easter eggs.

## 5. Requisitos não-funcionais e restrições

- **Hospedagem:** GitHub Pages, site 100% estático, sem backend; build e deploy via GitHub Actions. Sem segredos no front.
- **Domínio / baseURL — inconsistência a resolver:** a config usa `http://gustavomendes.dev/` (sem HTTPS), mas não há `CNAME` evidente e o perfil do GitHub aponta para `https://gustamms.github.io/gustavo-mendes/` (subpath de project page). Isso afeta links absolutos, OG, canonical, sitemap e caminhos de assets. **Default proposto:** se o domínio `gustavomendes.dev` estiver registrado e apontado, usar `https://gustavomendes.dev/` com `CNAME` e HTTPS forçado; senão, usar `https://gustamms.github.io/gustavo-mendes/` e garantir que tudo funcione sob subpath. (Pergunta P1.)
- **URLs existentes:** preservar `/posts/<slug>/` (padrão Hugo atual) para PT. Se a nova estrutura mudar (ex.: `/pt/blog/<slug>/`), gerar páginas de redirect (meta refresh + canonical), pois GitHub Pages não suporta redirects HTTP 301.
- **i18n:** PT-BR na raiz (`/`) e EN em `/en/` (default proposto, preserva URLs atuais).
- **Conteúdo existente:** `markdown-cheat-sheet` → remover (exemplo do tema). `kafka-como-comecar` → corpo é placeholder; marcar `draft: true` até ser escrito (P6). `localstack-s3-como-usar` → manter.
- **Higiene do repo:** remover `public/` e `node_modules/` do versionamento (+ `.gitignore`), remover configs duplicadas da raiz, remover submodule do tema se a stack mudar.
- **Navegadores:** últimas 2 versões de Chrome, Safari (iOS incluso), Firefox, Edge.
- **Licença de assets:** fontes, sprites e sons com licença que permita uso (OFL, CC0, CC-BY com crédito) ou autorais.
- **Privacidade:** sem cookies e sem rastreamento de terceiros no MVP; único armazenamento local é preferência de som/idioma.
- **Custo:** zero (afora domínio, se houver).

## 6. Modelo de conteúdo

### Experiência (`experience`, um item por posição, por idioma ou com campos traduzidos)
| Campo | Tipo | Obrig. | Nota |
|---|---|---|---|
| `company` | string | sim | |
| `company_url` | url | não | |
| `logo` | imagem | não | idealmente versão pixelada |
| `role` | string (i18n) | sim | ex.: "Tech Manager" |
| `start` | `YYYY-MM` | sim | |
| `end` | `YYYY-MM` ou vazio | não | vazio = atual |
| `current` | bool | não | derivável de `end` vazio |
| `location` / `mode` | string | não | ex.: "Remoto, Brasil" |
| `summary` | texto curto (i18n) | sim | 1–3 linhas |
| `highlights` | lista (i18n) | não | 2–4 conquistas, preferir impacto mensurável |
| `stack` | lista de tags | não | |

Também cabe na mesma estrutura: `education` (instituição, curso, período) e `certifications` (nome, emissor, ano, URL de verificação), exibidos no Sobre.

**Dados conhecidos hoje:** PicPay — Tech Manager (atual; data de início e cargos anteriores no PicPay desconhecidos). Histórico anterior depende do LinkedIn (P2).

### Projetos (`projects`)
| Campo | Tipo | Obrig. | Nota |
|---|---|---|---|
| `slug` | string | sim | |
| `name` | string | sim | |
| `description` | texto curto (i18n) | sim | 1 frase, ≤ 140 caracteres |
| `stack` | lista de tags | sim | |
| `repo_url` | url | não | |
| `demo_url` | url | não | |
| `image` | imagem | não | screenshot ou sprite; fallback = ícone pixel genérico |
| `featured` | bool | não | destaque na home/topo |
| `status` | enum `ativo` / `concluído` / `arquivado` | não | rótulo tipo "EM ANDAMENTO" |
| `year` | número | não | |
| `order` | número | não | ordenação manual |
| `hidden` | bool | não | |

### Rascunho de Projetos a partir do GitHub

| Repo | Proposta | Motivo |
|---|---|---|
| `sussurros-da-mata` | **Destacar** | Jogo autoral, ativo (nov/2026) e casa com o tema 8 bits. Falta descrição/linguagem/demo (P3). |
| `estante-reader` | **Destacar** | Produto real e ativo em Kotlin (leitor de quadrinhos/EPUB/PDF com OCR); mostra amplitude além do backend. |
| `golang-rinha-be-2024` + `hyperf-rinha-2024` | **Destacar como 1 card** "Rinha de Backend 2024" (Go e PHP/Hyperf) | Mostra performance/concorrência e comunidade; agrupar evita repetição. |
| `blog` (Vercel) | **Esclarecer antes** (P7) | É um blog separado em Next/TS. Pode competir com a seção Blog deste site. |
| `anotacooes-entendendo-algoritmos` | Listar (não destacado) ou omitir | Estudo; relevante para leitores, fraco para recrutador. Default: listar, não destacado. |
| `financeira-backend` | Omitir | Sem descrição; contexto desconhecido. |
| `orcamento-pessoal` | Omitir (ou listar como "arquivado") | Challenge Alura de 2022; antigo. |
| `lazyvim-conf` | Omitir | Dotfiles, não é projeto. |
| `gustavo-mendes` | Omitir da lista (pode virar link "código deste site" no rodapé) | É o próprio site. |
| `gustamms` | Omitir | README do perfil. |

Default: 3 destaques (Sussurros da Mata, Estante Reader, Rinha de Backend 2024) + 1 listado (Entendendo Algoritmos).

## 7. Riscos e perguntas em aberto

### Riscos
| Risco | Impacto | Mitigação |
|---|---|---|
| Estética 8 bits prejudica legibilidade/acessibilidade | Alto (recrutador e leitor abandonam) | Fonte pixel só em UI/títulos; testes de contraste; reduced motion; persona principal = recrutador |
| Conteúdo de Experiência indisponível (LinkedIn não informado) | Alto (seção vazia no lançamento) | Lançar com dados mínimos do PicPay e preencher depois; bloqueio de go-live só se seção estiver vazia |
| Tradução EN dobra o esforço de conteúdo | Médio | EN obrigatório só para Home, Sobre, Experiência, Projetos, 404; posts opcionais |
| Quebra de URLs/SEO ao trocar estrutura | Médio | Manter `/posts/<slug>/` ou gerar redirects; checklist de URLs antes do deploy |
| Confusão de domínio (gustavomendes.dev vs github.io) | Médio (OG/canonical errados, assets quebrados em subpath) | Resolver P1 antes da arquitetura |
| Blog duplicado (repo `blog` no Vercel) | Médio (conteúdo dividido) | Resolver P7 |
| Assets (fonte, sprites, sons) com licença incompatível | Baixo/Médio | Usar só OFL/CC0 ou autorais; registrar créditos |
| Escopo inflar com "mais gamificação" | Médio | Non-goals explícitos; novas ideias vão ao backlog |
| Blog com pouco conteúdo real (1 post válido) | Médio (seção parece abandonada) | Esconder posts placeholder; considerar exibir "últimos posts" só se ≥ 1 post |

### Perguntas em aberto (com default proposto)
| # | Pergunta | Default se não houver resposta |
|---|---|---|
| P1 | Qual o domínio oficial: `gustavomendes.dev` está registrado e apontado para o GitHub Pages? | Usar `https://gustamms.github.io/gustavo-mendes/` agora, com estrutura pronta para trocar para domínio próprio via `CNAME` |
| P2 | URL informada: https://www.linkedin.com/in/gustamms/ (bloqueia leitura automática). Falta o PDF/texto da Experiência. | Lançar Experiência só com PicPay (Tech Manager, atual) e placeholder "mais níveis em breve" oculto; preencher depois |
| P3 | `sussurros-da-mata`: o que é, tem demo/link jogável, pode ser público como destaque? | Destacar com descrição do repo e link para o repo, sem demo |
| P4 | Idioma na primeira visita: sempre PT-BR ou detectar idioma do navegador? | Sempre PT-BR, com seletor visível (sem redirect automático, melhor para SEO e GitHub Pages) |
| P5 | Posts: traduzir para EN ou manter só PT? Na lista EN, mostrar posts PT? | Posts não são traduzidos obrigatoriamente; lista EN mostra posts PT com selo "PT" |
| P6 | `kafka-como-comecar` tem corpo de placeholder: escrever, despublicar ou apagar? E `markdown-cheat-sheet`? | Kafka → `draft: true`; cheat sheet → remover |
| P7 | O repo `blog` (Vercel) é o blog "oficial"? Deve ser unificado com este site, linkado, ou ignorado? | Blog deste site é o oficial; repo `blog` fica fora do MVP (sem link) até decisão |
| P8 | E-mail de contato público? Manter X e Instagram nos links? | Sem e-mail público; links: LinkedIn, GitHub, X, Instagram |
| P9 | Foto/avatar: usar foto real, avatar pixel art, ou ambos? | Avatar pixel art gerado a partir da foto do GitHub (com foto real no Sobre, opcional) |
| P10 | Bio atualizada: o foco ainda é "espalhar a palavra do PHP" ou agora liderança/arquitetura? | Reescrever com foco em Tech Manager + arquitetura de sistemas distribuídos; o Gustavo revisa |
| P11 | Prazo desejado para o lançamento? | Sem prazo rígido; MVP em entregas incrementais (base + Sobre/Projetos → Blog → Experiência → extras) |
| P12 | Quer analytics simples no futuro (sem cookie)? | Não no MVP; backlog |

## 8. Métricas de sucesso

**Qualidade (medidas no lançamento, critério de go-live):**
- Lighthouse mobile ≥ 90 em Performance, Boas Práticas, SEO e ≥ 95 em Acessibilidade (home, post, Projetos).
- 0 violações críticas/sérias no axe; contraste AA em 100% dos textos.
- 100% das URLs de posts publicados antes do redesign respondendo 200 ou redirect.
- Previews OG válidos (testados no LinkedIn Post Inspector e cards do X).
- 4 seções + 404 disponíveis em PT e EN (posts: conforme P5).

**Produto (qualitativo, primeiros 3 meses, sem analytics):**
- Teste de 5 segundos com 3–5 pessoas (inclusive ao menos 1 recrutador/tech lead): ≥ 80% conseguem dizer nome, cargo atual e como contatar.
- Gustavo publica ≥ 1 post novo ou atualiza Projetos/Experiência editando só arquivos de conteúdo, sem tocar em templates.
- Feedback espontâneo positivo (mensagens/menções) sobre o site.

**Operação:**
- Deploy automático em < 5 min após push na `master`; repo sem `public/`/`node_modules/` versionados.

## 9. Próximos especialistas sugeridos
1. **Arquiteto de software:** escolher stack (manter Hugo ou migrar), i18n e estrutura de URLs, estratégia de redirects, domínio/baseURL (P1), pipeline e limpeza do repo.
2. **UX/UI designer (pixel art):** design system 8 bits (paleta com contraste AA, tipografia pixel + leitura, sprites, estados de foco), telas Home/PRESS START, cards, timeline, 404, comportamento com reduced motion.
3. **Redator/conteúdo (com o Gustavo):** bio PT/EN, Experiência (após P2), descrições de projetos, decisão sobre posts placeholder.
4. **Especialista em acessibilidade/QA:** checklist WCAG AA, testes de teclado/leitor de tela, Lighthouse/axe no CI.
5. **Dev front-end:** implementação, sons sob demanda, Konami code, performance.

---

## 10. Decisões do usuário — portão de Descoberta (APROVADO em 2026-12-02)
- **P1 Domínio:** usar `https://gustamms.github.io/gustavo-mendes/` (subpath!) por enquanto. Deixar preparado para domínio próprio no futuro (baseURL configurável, sem caminhos absolutos hardcoded).
- **P6 Posts placeholder:** apagar `markdown-cheat-sheet`; `kafka-como-comecar` vira `draft: true`. O blog lança com o post do LocalStack.
- **P7 Blog oficial:** o blog deste site é o oficial. O repo `blog` (Vercel) pode aparecer no máximo como projeto secundário.
- **P2 LinkedIn:** https://www.linkedin.com/in/gustamms/. Experiência detalhada pendente (o usuário vai mandar PDF/texto). Lançar com Tech Manager @ PicPay.
- **Demais perguntas:** valem os defaults propostos. Idioma inicial PT-BR sem detecção automática; posts não traduzidos aparecem na lista EN com selo "PT"; sem e-mail público; bio com foco em liderança/arquitetura; avatar pixel derivado da foto atual (`static/img/profile-picture.jpg` no tema/public).
- **Atualização P2 (resolvida):** o usuário enviou o PDF do LinkedIn. O conteúdo completo de Experiência, Formação e Sobre está em `docs/sdlc/00-linkedin-profile.md`. A seção Experiência lança completa: 7 empresas, 4 cargos no PicPay. Pendente confirmar: graduação (Eng. de Software vs. Eng. da Computação) e a certificação AWS Cloud Practitioner.

## 11. Decisões do usuário — conteúdo e idioma (2026-12-02)
- **Graduação:** Bacharelado em **Engenharia da Computação** (Facens, 2015–2021). Corrigir o "Sobre" atual, que diz Engenharia de Software.
- **AWS Cloud Practitioner:** o usuário teve a certificação, que está **expirada**. Exibir como certificação anterior, com rótulo explícito (ex.: "AWS Cloud Practitioner (expirada)" / "(expired)") e sem passar a impressão de que está ativa.
- **Seletor de idioma:** **bandeiras do Brasil 🇧🇷 e dos EUA 🇺🇸 no topo da página** (header), sempre visíveis, também no mobile. Para acessibilidade, cada bandeira acompanha o texto "PT"/"EN" (ou aria-label "Português"/"English") e `hreflang`; o idioma atual fica marcado com `aria-current`. Bandeiras em pixel art SVG (não emoji, que renderiza diferente em cada SO). Isso **substitui o banner "View in English?"** do 02-ux.md (D6): não haverá banner.
