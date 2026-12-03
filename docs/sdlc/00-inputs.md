# Insumos iniciais (coletados pelo orquestrador em 2026-12-02)

## Pedido original
"Esse é um projeto de um site pessoal que está hospedado no GitHub Pages, quero mudar ele. Quero deixar ele mais alegre, mais divertido, estou pensando em fazer ele como se fosse um jogo 8bits, mas quero mostrar a experiência, projetos, sobre, blog."

## Respostas do usuário
- Nível de "jogo": **visual + interações leves** (site navegável normal com estética 8 bits, fonte pixel, cores vibrantes, sprites, menu "PRESS START", animações, sons opcionais, easter eggs). NÃO é jogo jogável nem mapa navegável.
- Stack: **deixar o arquiteto decidir** (hoje: Hugo + tema lowkey via submodule, GitHub Actions → GitHub Pages).
- Conteúdo de Experiência/Projetos: **usar LinkedIn/GitHub** (GitHub coletado abaixo; LinkedIn pendente — URL não informada).
- Idiomas/extras: **PT-BR + EN**, **efeitos sonoros desligados por padrão** (com botão de mudo), **easter eggs** (ex.: Konami code).

## Estado atual do repositório
- Hugo, tema `lowkey` (submodule nixentric/Lowkey-Hugo-Theme), config em `config/_default/` (pt-BR, baseURL http://gustavomendes.dev/) e arquivos duplicados na raiz (`hugo.toml`, `menus.toml`, `params.toml` com config de exemplo do tema).
- Deploy: `.github/workflows/hugo.yml` (Hugo 0.124.1 extended) → GitHub Pages. Perfil do GitHub aponta para https://gustamms.github.io/gustavo-mendes/.
- `public/` e `node_modules/` estão versionados no git (lixo de build).
- Conteúdo: `content/_index.md` (Sobre: Eng. de Software, pós em Arquitetura de Sistemas Distribuídos, AWS Cloud Practitioner, trabalha no PicPay); posts: `kafka-como-comecar`, `localstack-s3-como-usar`, `markdown-cheat-sheet` (este último parece exemplo do tema).
- Redes: x.com/gustamms, instagram.com/gustamms, github.com/gustamms.

## Perfil GitHub (gustamms)
- Bio: "Tech Manager @PicPay" — Brasil.

| Repo | Descrição | Linguagem | Último push |
|---|---|---|---|
| sussurros-da-mata | Jogo inspirado no gambit. | — | 2026-11 |
| estante-reader | Biblioteca e leitor digital para quadrinhos, EPUBs e PDFs, com leitura guiada e OCR. | Kotlin | 2026-11 |
| blog | blog (https://blog-zeta-two-82.vercel.app) | TypeScript | 2026-04 |
| gustavo-mendes | Portfólio Gustavo Mendes (este repo) | HTML | 2025-08 |
| lazyvim-conf | minhas configurações do lazyvim | Lua | 2025-07 |
| golang-rinha-be-2024 | Rinha de Backend 2024 | Go | 2024-02 |
| hyperf-rinha-2024 | Rinha de Backend 2024 (Hyperf/PHP) | — | 2024-02 |
| anotacooes-entendendo-algoritmos | Anotações do livro Entendendo Algoritmos | PHP | 2023-07 |
| financeira-backend | — | PHP | 2023-11 |
| orcamento-pessoal | Challenge Alura Back-end | PHP | 2022-06 |
| gustamms | README do perfil | — | 2026-10 |

## LinkedIn
- URL: https://www.linkedin.com/in/gustamms/ (adicionar aos links sociais do site).
- Não deu para ler automaticamente: o LinkedIn bloqueia acesso sem login (HTTP 999). O conteúdo de Experiência depende do usuário colar o texto ou mandar o PDF do perfil. Até lá, usar placeholders (cargo atual conhecido: Tech Manager @ PicPay).
