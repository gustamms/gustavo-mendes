#!/usr/bin/env bash
# QA estático do site (sem npm). Requer: hugo, python3 (somente stdlib), gzip.
# Uso: scripts/qa/check-site.sh              (builda em $TMPDIR/qa-out e verifica)
#      scripts/qa/check-site.sh --no-build   (reusa $TMPDIR/qa-out)
#      scripts/qa/check-site.sh public       (CI: verifica um diretório já gerado; sem build)
# O teste de post com data futura precisa do hugo; é pulado (SKIP) se ele não existir.
# Saída: PASS/FAIL por verificação; exit 1 se houver FAIL.
set -u
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
BASE="https://gustamms.github.io/gustavo-mendes/"
TMP="${TMPDIR:-/tmp}"; TMP="${TMP%/}"
OUT="$TMP/qa-out"
FUT="$TMP/qa-future"
FAILS=0
ok()   { echo "PASS  $*"; }
bad()  { echo "FAIL  $*"; FAILS=$((FAILS+1)); }

ARG="${1:-}"
if [ -n "$ARG" ] && [ "$ARG" != "--no-build" ]; then
  [ -d "$ARG" ] || { echo "FAIL  diretório não encontrado: $ARG"; exit 1; }
  OUT="$(cd "$ARG" && pwd)"
  echo "INFO  verificando diretório pronto: $OUT"
elif [ "$ARG" != "--no-build" ]; then
  rm -rf "$OUT"
  if (cd "$ROOT" && hugo --minify --panicOnWarning --baseURL "$BASE" -d "$OUT" >"$TMP/qa-build.log" 2>&1); then
    ok "build (hugo --minify --panicOnWarning)"
  else
    bad "build falhou; veja $TMP/qa-build.log"; tail -20 "$TMP/qa-build.log"; exit 1
  fi
fi

# ---------- análise de HTML/CSS/JS (python stdlib) ----------
python3 -I - "$OUT" "$BASE" <<'PY'
import sys, os, re, gzip, html
from html.parser import HTMLParser
from urllib.parse import urlparse, urljoin

out, base = sys.argv[1], sys.argv[2]
sub = urlparse(base).path          # /gustavo-mendes/
host = urlparse(base).netloc
fails = 0
def ok(m): print("PASS ", m)
def bad(m):
    global fails; fails += 1; print("FAIL ", m)
def warn(cond, okmsg, badmsg):
    print(("PASS  " + okmsg) if cond else ("WARN  " + badmsg))
def check(cond, okmsg, badmsg):
    ok(okmsg) if cond else bad(badmsg)

def rd(p): return open(os.path.join(out, p), encoding="utf-8").read()
def ex(p): return os.path.exists(os.path.join(out, p))

# 1. Rotas esperadas
routes = ["index.html","experiencia/index.html","projetos/index.html","sobre/index.html","posts/index.html",
  "posts/localstack-s3-como-usar/index.html","categories/index.html","404.html",
  "en/index.html","en/experience/index.html","en/projects/index.html","en/about/index.html","en/posts/index.html","en/404.html",
  "index.xml","posts/index.xml","en/index.xml","sitemap.xml","robots.txt","favicon.ico","favicon.svg","apple-touch-icon.png","og/default.png"]
miss = [r for r in routes if not ex(r)]
check(not miss, f"rotas PT/EN e artefatos presentes ({len(routes)})", f"rotas ausentes: {miss}")

# 2. Aliases/redirects
aliases = {"about/":"sobre/","pt/":"","posts/markdown-cheat-sheet/":"posts/","posts/kafka-como-comecar/":"posts/","tags/":"posts/",
           "categories/css/":"categories/","categories/javascript/":"categories/"}
for a, t in aliases.items():
    p = a + "index.html"
    if not ex(p): bad(f"alias ausente: /{a}"); continue
    s = rd(p)
    check(f'url={base}{t}' in s, f"alias /{a} -> /{t}", f"alias /{a} não redireciona para {base}{t}")
    tp = (t or "") + "index.html"
    check(ex(tp), f"destino de /{a} existe", f"destino de /{a} não existe")

# 3. Rascunho / futuro no build real
check(not ex("posts/kafka-como-comecar/index.xml") and "kafka-como-comecar" not in rd("posts/index.html")
      and "kafka-como-comecar" not in rd("sitemap.xml") and "kafka-como-comecar" not in rd("pt/sitemap.xml"),
      "post draft (kafka) fora de lista/sitemap", "post draft aparece na lista ou sitemap")
check("markdown-cheat-sheet" not in rd("posts/index.html") and "markdown-cheat-sheet" not in rd("pt/sitemap.xml"),
      "cheat sheet removido de lista/sitemap", "cheat sheet ainda listado")

# Parser
class P(HTMLParser):
    def __init__(s):
        super().__init__(convert_charrefs=True)
        s.tags=[]; s.ids=[]; s.h=[]; s.inh=None; s.title=None; s.intitle=False; s.metas={}; s.links=[]; s.imgs=[]
        s.res=[]; s.hrefs=[]; s.lang=None; s.focus=[]; s.skip=None; s.first_focusable=None
    def handle_starttag(s, t, a):
        a=dict(a); s.tags.append(t)
        if t=="html": s.lang=a.get("lang")
        if "id" in a: s.ids.append(a["id"])
        if t in ("h1","h2","h3","h4","h5","h6"): s.h.append(int(t[1]))
        if t=="title": s.intitle=True
        if t=="meta":
            k=a.get("name") or a.get("property") or a.get("http-equiv")
            if k: s.metas.setdefault(k,[]).append(a.get("content",""))
        if t=="link": s.links.append(a)
        if t=="img": s.imgs.append(a); s.res.append(("img",a.get("src")))
        if t=="script" and a.get("src"): s.res.append(("script",a["src"]))
        if t in ("iframe","source","video","audio","embed","object") and (a.get("src") or a.get("data")): s.res.append((t,a.get("src") or a.get("data")))
        if t=="link" and a.get("href"): s.res.append(("link:"+(a.get("rel") or ""),a["href"]))
        if t=="a" and "href" in a:
            s.hrefs.append(a["href"])
            if s.first_focusable is None: s.first_focusable=(a.get("class",""),a["href"])
        if t=="button" and s.first_focusable is None: s.first_focusable=("button","")
    def handle_endtag(s,t):
        if t=="title": s.intitle=False
    def handle_data(s,d):
        if s.intitle: s.title=(s.title or "")+d

pages={}
for dp,_,fs in os.walk(out):
    for f in fs:
        if f.endswith(".html"):
            rel=os.path.relpath(os.path.join(dp,f),out)
            s=open(os.path.join(dp,f),encoding="utf-8").read()
            pages[rel]=s
real={r:s for r,s in pages.items() if 'http-equiv=refresh' not in s}
alias={r for r in pages if r not in real}
ok(f"{len(real)} páginas reais e {len(alias)} páginas de redirect analisadas")
parsed={}
for r,s in real.items():
    p=P(); p.feed(s); parsed[r]=p

def url_of(rel):
    if rel.endswith("index.html"): return base+rel[:-10]
    return base+rel

# 4. lang / hreflang
errs=[]
for r,p in parsed.items():
    exp="en-US" if r.startswith("en/") else "pt-BR"
    if p.lang!=exp: errs.append(f"{r}: lang={p.lang} esperado {exp}")
check(not errs,"html lang correto em todas as páginas",f"lang incorreto: {errs}")
errs=[]
alts_total=0
allurls={url_of(r) for r in pages}
for r,p in parsed.items():
    alts=[l for l in p.links if l.get("rel")=="alternate" and l.get("hreflang")]
    if r=="404.html" or r=="en/404.html": continue
    for l in alts:
        alts_total+=1
        if l["href"] not in allurls: errs.append(f"{r}: hreflang {l['hreflang']} -> {l['href']} inexistente")
    if alts:
        hl={l["hreflang"] for l in alts}
        if not {"pt-BR","en-US","x-default"}<=hl: errs.append(f"{r}: hreflang incompleto {hl}")
        # reciprocidade
        for l in alts:
            tr=l["href"][len(base):]
            tp=(tr+"index.html") if (tr=="" or tr.endswith("/")) else tr
            if tp in parsed:
                back={x["href"] for x in parsed[tp].links if x.get("rel")=="alternate" and x.get("hreflang")}
                if url_of(r) not in back: errs.append(f"{r}: sem reciprocidade em {tp}")
check(not errs,f"hreflang válido e recíproco ({alts_total} alternates)",f"hreflang: {errs}")
# pares de tradução esperados
pairs=[("index.html","en/index.html"),("experiencia/index.html","en/experience/index.html"),("projetos/index.html","en/projects/index.html"),
       ("sobre/index.html","en/about/index.html"),("posts/index.html","en/posts/index.html")]
errs=[]
for a,b in pairs:
    if a in parsed and b in parsed and not any(l.get("href")==url_of(b) for l in parsed[a].links):
        errs.append(f"{a} sem alternate para {b}")
check(not errs,"pares PT/EN ligados por hreflang",f"{errs}")
# seletor de idioma aponta para equivalente
errs=[]
for a,b in pairs:
    if a in real and (f'href={urlparse(url_of(b)).path}' not in real[a]): errs.append(f"{a}: seletor sem link para {b}")
    if b in real and (f'href={urlparse(url_of(a)).path}' not in real[b]): errs.append(f"{b}: seletor sem link para {a}")
check(not errs,"seletor de idioma leva à página equivalente",f"{errs}")
check(all('aria-current=true' in real[r] and 'hreflang=' in real[r] for r in real),"seletor de idioma com aria-current e hreflang em todas as páginas","seletor sem aria-current/hreflang em alguma página")

# 5. head: title, description, OG, canonical, twitter
errs=[]; titles={}; descs={}
for r,p in parsed.items():
    m=p.metas
    if not p.title or not p.title.strip(): errs.append(f"{r}: sem <title>")
    for k in ("description","og:title","og:description","og:image","og:url","og:locale","twitter:card","twitter:image"):
        if not m.get(k) or not m[k][0].strip(): errs.append(f"{r}: sem {k}")
    canon=[l for l in p.links if l.get("rel")=="canonical"]
    if not canon and not r.endswith("404.html"): errs.append(f"{r}: sem canonical")
    for l in canon:
        if not l["href"].startswith(base): errs.append(f"{r}: canonical fora do baseURL")
    if not r.endswith("404.html"):
        lg=r.startswith("en/")
        titles.setdefault((lg,p.title),[]).append(r); descs.setdefault((lg,(m.get("description") or [""])[0]),[]).append(r)
    for k in ("og:image","twitter:image","og:url"):
        for v in m.get(k,[]):
            if not v.startswith(base): errs.append(f"{r}: {k} sem baseURL ({v})")
check(not errs,"title/description/OG/Twitter/canonical em todas as páginas","head incompleto: "+"; ".join(errs[:15]))
dt={t[1]:v for t,v in titles.items() if len(v)>1}
check(not dt,"<title> único por página","<title> repetido: "+str(dt))
dd={t[1][:50]:v for t,v in descs.items() if len(v)>1}
warn(not dd,"meta description única por página","description repetida em: "+str(dd))
# og:image existe
for r,p in parsed.items():
    for v in p.metas.get("og:image",[]):
        if v.startswith(base) and not ex(v[len(base):]):
            bad(f"{r}: og:image não existe no build: {v}"); break
else: ok("og:image aponta para arquivo existente")

# 6. alt em img
errs=[f"{r}: <img src={a.get('src')}> sem alt" for r,p in parsed.items() for a in p.imgs if "alt" not in a]
check(not errs,"todas as <img> têm alt","; ".join(errs))
errs=[f"{r}: <img> sem width/height" for r,p in parsed.items() for a in p.imgs if not (a.get("width") and a.get("height"))]
check(not errs,"todas as <img> com width/height (CLS)","; ".join(errs[:5]))

# 7. ids duplicados
errs=[]
for r,p in parsed.items():
    d={i for i in p.ids if p.ids.count(i)>1}
    if d: errs.append(f"{r}: {sorted(d)}")
check(not errs,"sem ids duplicados","ids duplicados: "+"; ".join(errs))

# 8. h1 único e hierarquia
errs=[]; skips=[]
for r,p in parsed.items():
    if p.h.count(1)!=1: errs.append(f"{r}: {p.h.count(1)} <h1>")
    prev=0
    for lv in p.h:
        if prev and lv>prev+1: skips.append(f"{r}: h{prev}->h{lv}"); break
        prev=lv
check(not errs,"exatamente um <h1> por página","; ".join(errs))
check(not skips,"hierarquia de headings sem saltos","saltos de heading: "+"; ".join(skips))

# 9. skip link, main, landmarks
errs=[]
for r,p in parsed.items():
    s=real[r]
    if not p.first_focusable or "skip-link" not in p.first_focusable[0]: errs.append(f"{r}: skip link não é o 1º focável")
    m=re.search(r'class=skip-link href=#([\w-]+)',s)
    if not m or m.group(1) not in p.ids: errs.append(f"{r}: alvo do skip link ausente")
    if p.tags.count("main")!=1: errs.append(f"{r}: {p.tags.count('main')} <main>")
check(not errs,"skip link primeiro e com alvo válido; 1 <main>","; ".join(errs))

# 10. links internos sem subpath e quebrados
errs=[]; broken=[]
for r,p in parsed.items():
    allrefs=[v for _,v in p.res if v]+p.hrefs
    for v in allrefs:
        if v.startswith("//"): errs.append(f"{r}: protocolo relativo {v}")
        elif v.startswith("/") and not v.startswith(sub): errs.append(f"{r}: {v}")
    for v in p.hrefs:
        if v.startswith(sub) :
            path=v[len(sub):].split("#")[0].split("?")[0]
            cand=[path, path+"index.html", path.rstrip("/")+"/index.html"]
            if not any(os.path.isfile(os.path.join(out,c)) for c in cand if c) and path!="":
                broken.append(f"{r}: {v}")
        elif v.startswith("#") and v[1:] not in p.ids and len(v)>1: broken.append(f"{r}: âncora {v}")
check(not errs,"nenhum href/src absoluto sem subpath /gustavo-mendes/","links sem subpath: "+"; ".join(errs[:10]))
check(not broken,"links internos e âncoras resolvem","links quebrados: "+"; ".join(broken[:10]))

# 11. terceiros em recursos
errs=[]
for r,p in parsed.items():
    for kind,v in p.res:
        if not v: continue
        if kind in("link:alternate",): continue
        if v.startswith(("http://","https://","//")) and urlparse(v).netloc!=host:
            errs.append(f"{r}: {kind} {v}")
for f in os.listdir(os.path.join(out,"css"))+[]:
    pass
for dp,_,fs in os.walk(out):
    for f in fs:
        if f.endswith((".css",".js")):
            t=open(os.path.join(dp,f),encoding="utf-8").read()
            for m in re.finditer(r'(?:url\(|@import\s*|import\(|fetch\()\s*["\']?(https?:)?//([^"\')/\s]+)',t):
                errs.append(f"{f}: {m.group(0)}")
check(not errs,"nenhum recurso (src/href de assets, CSS, JS) de terceiros","recursos de terceiros: "+"; ".join(errs[:10]))
# links externos: rel noopener
errs=[]
for r,s in real.items():
    for m in re.finditer(r'<a [^>]*href="?(https?://[^ >"]+)[^>]*>',s):
        if urlparse(m.group(1)).netloc!=host and "noopener" not in m.group(0): errs.append(f"{r}: {m.group(1)}")
check(not errs,"links externos com rel=noopener","externos sem noopener: "+"; ".join(errs[:5]))

# 12. orçamentos
def gz(p): return len(gzip.compress(open(p,"rb").read(),9))
css=[os.path.join(out,"css",f) for f in os.listdir(os.path.join(out,"css"))]
js=[os.path.join(out,"js",f) for f in os.listdir(os.path.join(out,"js"))]
cg=sum(gz(f) for f in css); 
check(cg<=20*1024,f"CSS {cg/1024:.1f} KB gzip (<= 20 KB)",f"CSS {cg/1024:.1f} KB gzip excede 20 KB")
for f in js:
    n=os.path.basename(f); g=gz(f); lim=4*1024 if n.startswith("sfx") else 5*1024
    check(g<=lim,f"{n.split('.')[0]}.js {g/1024:.2f} KB gzip (<= {lim//1024} KB)",f"{n} {g/1024:.2f} KB gzip excede {lim//1024} KB")
fonts=[os.path.join(out,"fonts",f) for f in os.listdir(os.path.join(out,"fonts")) if f.endswith(".woff2")]
check(len(fonts)<=2 and all(os.path.getsize(f)<=25*1024 for f in fonts),f"{len(fonts)} fontes woff2, todas <= 25 KB","fontes acima do orçamento")
hs=gz(os.path.join(out,"index.html"))
check(hs<=30*1024,f"HTML home {hs/1024:.1f} KB gzip",f"HTML home {hs/1024:.1f} KB")
tot=hs+cg+sum(gz(f) for f in js if os.path.basename(f).startswith("main"))+sum(os.path.getsize(f) for f in fonts[:1])
imgs=[os.path.join(out,x) for x in ("img/avatar.png",)]
tot+=sum(os.path.getsize(x) for x in imgs)
check(tot<=200*1024,f"peso estimado da home {tot/1024:.0f} KB (<= 200 KB)",f"peso da home {tot/1024:.0f} KB")
check(os.path.getsize(os.path.join(out,"og/default.png"))<150*1024,"og/default.png < 150 KB","og/default.png >= 150 KB")
# sfx nunca carregado estaticamente
home=real["index.html"]
check("sfx." not in re.sub(r'data-sfx-src=\S+',"",home) and 'rel=modulepreload' not in home,"sfx.js não é pré-carregado nem referenciado por <script src>/<link>","sfx.js referenciado estaticamente")
check(re.search(r'<script[^>]*type=module[^>]*src=',home) is not None and 'rel=modulepreload' not in home,"JS = 1 <script type=module> (deferido por padrão)","JS não é module")
check("fonts/pixelify" in home and "press-start" not in home,"preload só de Pixelify Sans","preload de fonte inesperado")

# Tag de layout escapada e exibida como texto (ex.: &lt;h2 class=...&gt;). Ocorre quando o nome do
# elemento vem de variável no template. Ignora <pre>/<code> (posts podem citar HTML legitimamente)
# e só olha nomes de tag usados em layouts.
bad_esc=[]
for r,s in real.items():
    t=re.sub(r'<pre\b.*?</pre>|<code\b.*?</code>',"",s,flags=re.S)
    f=re.findall(r'&lt;/?(?:h[1-6]|a|p|div|span|li|ul|article|section|time)[\s>&]',t)
    if f: bad_esc.append(f"{r}: {f[0]}")
check(not bad_esc,"nenhuma tag HTML escapada visível como texto","tag escapada visível: "+"; ".join(bad_esc[:10]))

# 13. feeds e sitemap
sm=rd("pt/sitemap.xml")+rd("en/sitemap.xml")
check("404" not in sm and "kafka-como" not in sm and base+"about/" not in sm and base+"pt/" not in sm and base+"tags/" not in sm,"sitemap sem 404/alias/draft","sitemap contém 404/alias/draft")
rb=rd("robots.txt")
warn("Sitemap:" in rb,"robots.txt declara Sitemap","robots.txt sem linha Sitemap:")
check("noindex" in rd("404.html"),"404 com noindex","404 sem noindex")
rss=rd("posts/index.xml")
check("kafka" not in rss.lower() and "localstack" in rss.lower(),"RSS do blog só com post publicado","RSS inconsistente")

# 14. conteúdo-chave (decisões §10/§11)
sobre=rd("sobre/index.html"); sobre_en=rd("en/about/index.html")
check("Engenharia da Computação" in sobre and "Facens" in sobre,"Sobre PT: Eng. da Computação Facens","Sobre PT sem Eng. da Computação/Facens")
check("Engenharia de Software" not in sobre,"Sobre PT sem 'Engenharia de Software'","Sobre PT cita Engenharia de Software")
check("AWS Cloud Practitioner (expirada)" in sobre,"AWS CP rotulada (expirada) em PT","AWS CP sem rótulo (expirada)")
check("AWS Cloud Practitioner (expired)" in sobre_en,"AWS CP rotulada (expired) em EN","AWS CP sem rótulo (expired)")
exp=rd("experiencia/index.html")
for c in ("PicPay","Fases iniciais"): check(c in exp,f"Experiência PT contém '{c}'",f"Experiência PT sem '{c}'")
check(exp.count("<details")>=1,"Fases iniciais em <details>","sem <details>")
check("<details open" not in exp.split("Fases iniciais")[0][-300:] ,"Fases iniciais recolhidas por padrão","Fases iniciais abertas")
for c in ("1UP","oneup"): pass
check("View in English" not in rd("index.html") and "View in English" not in rd("sobre/index.html"),"sem banner 'View in English?'","banner de idioma presente")
home_en=rd("en/index.html")
check("Skip to" in home_en or "Skip" in home_en,"EN com skip link traduzido","skip link EN não traduzido")
for r in ("sobre/index.html","experiencia/index.html","projetos/index.html","posts/index.html","index.html"):
    for net in ("x.com","instagram.com"):
        pass
foot=rd("index.html")
check("x.com/gustamms" in foot and "instagram.com/gustamms" in foot,"links X e Instagram presentes na home (US-01)","X/Instagram ausentes da home")

print(f"\nPython: {fails} falha(s)")
sys.exit(1 if fails else 0)
PY
PYRC=$?

# ---------- post com data futura não é publicado ----------
rm -rf "$FUT"; mkdir -p "$FUT"
if ! command -v hugo >/dev/null 2>&1; then
  echo "SKIP  teste de data futura/draft (hugo ausente)"
elif (cd "$ROOT" && tar --exclude=.git --exclude=public --exclude=docs --exclude=resources -cf - . ) | (cd "$FUT" && tar -xf -); then
  mkdir -p "$FUT/content/posts/qa-futuro"
  printf -- '---\ntitle: "QA futuro"\ndate: 2099-01-01T10:00:00Z\ndescription: "teste"\n---\ncorpo\n' > "$FUT/content/posts/qa-futuro/index.md"
  mkdir -p "$FUT/content/posts/qa-draft"
  printf -- '---\ntitle: "QA draft"\ndraft: true\ndate: 2020-01-01T10:00:00Z\ndescription: "teste"\n---\ncorpo\n' > "$FUT/content/posts/qa-draft/index.md"
  if (cd "$FUT" && hugo --minify --baseURL "$BASE" -d "$FUT/out" >"$TMP/qa-future.log" 2>&1); then
    if [ ! -e "$FUT/out/posts/qa-futuro" ] && ! grep -q "qa-futuro" "$FUT/out/posts/index.html" "$FUT/out/pt/sitemap.xml" "$FUT/out/posts/index.xml"; then ok "post com data futura não publicado"; else bad "post com data futura foi publicado"; fi
    if [ ! -e "$FUT/out/posts/qa-draft" ]; then ok "post draft não publicado"; else bad "post draft publicado"; fi
  else bad "build da cópia com post futuro falhou ($TMP/qa-future.log)"; fi
else bad "não foi possível copiar o projeto para teste de data futura"; fi

[ $PYRC -ne 0 ] && FAILS=$((FAILS+1))
echo; echo "Total de grupos com falha (shell): $FAILS"
[ $FAILS -eq 0 ]
