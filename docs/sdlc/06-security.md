# 06 — Revisão de Segurança e Privacidade (feat/redesign-8bits)

Revisor: sdlc-security, 2026-12-02. Somente leitura; build local com Hugo 0.171.

## Veredito
Runtime limpo: zero cookies, zero terceiros, sem e-mail/telefone publicado, WebP da foto sem EXIF/XMP/ICC, JS sem innerHTML/eval, Konami não interfere em inputs, licenças OFL presentes, sem secrets no histórico. **Release bloqueado só por H1 (CI).**

## Achados e encaminhamento

| ID | Sev. | Achado | Onde | Correção | Dono |
|---|---|---|---|---|---|
| H1 | Alta, **bloqueia** | O CI usa Hugo 0.124.1; os layouts exigem ≥ 0.146 (`_partials/`, `_markup/`, `_shortcodes/`) | `.github/workflows/hugo.yml:30` | Hugo 0.171.0 | DevOps (em andamento) |
| M1 | Média | Download do Hugo sem checksum | `hugo.yml:28-33` | `sha256sum -c` com o checksums.txt da release | DevOps |
| M2 | Média | `pages: write`/`id-token: write` valem para o workflow inteiro | `hugo.yml:13-16` | `contents: read` no topo; pages/id-token só no job deploy | DevOps |
| M3 | Média | Actions pinadas só por tag; checkout sem `persist-credentials: false` | `hugo.yml` | Pinar por SHA com comentário da versão + Dependabot (github-actions); `persist-credentials: false` | DevOps |
| M4 | Média | Sem CSP/referrer | `layouts/_partials/head.html` | Ver a política abaixo | Frontend |
| L1 | Baixa | Sobras do tema: submodules, dart-sass, npm ci | `hugo.yml:31,36,41`, `.gitmodules` | Remover | DevOps |
| L2 | Baixa | `safeURL`/`safeHTML` em render-link; `HasPrefix "http"` casa com `httpfoo` | `layouts/_markup/render-link.html:1` | Remover `safeURL`/`safeHTML`; checar `http://`/`https://` | Frontend |
| L3 | Baixa | `safeURL` em render-image | `layouts/_markup/render-image.html:6` | Remover | Frontend |
| L4 | Info | `noopener` redundante sem `target=_blank` | vários | Nenhuma (coberto pela meta referrer) | — |
| L5 | Baixa | `profile-picture.jpg` é um PNG de 2,3 MB | `assets/img/` | Renomear para `.png` e/ou comprimir | Frontend |
| L6 | Info | Lixo antigo no histórico | git | Não reescrever (decisão aprovada) | — |

## CSP recomendada (meta, logo após o charset)
```html
<meta http-equiv="Content-Security-Policy" content="default-src 'none'; script-src 'self'; style-src 'self' 'unsafe-inline'; img-src 'self'; font-src 'self'; connect-src 'none'; media-src 'none'; manifest-src 'self'; object-src 'none'; base-uri 'none'; form-action 'none'">
<meta name="referrer" content="strict-origin-when-cross-origin">
```
`'unsafe-inline'` em style-src existe só por causa dos atributos `style=` em `home.html:51`, `posts/section.html:15`, `sobre/page.html:15-16` e `_partials/world.html:27`. Trocá-los por classes permite usar `style-src 'self'` (preferível). `frame-ancestors` não funciona via meta; o GitHub Pages não permite headers.
