// Aprimoramento progressivo: o site funciona sem este script.
// Responsabilidades: toggle de som, PRESS START, Konami / 5 toques no logo, copiar código, XP de leitura, contagem do 404.
const doc = document;
const $ = (s, r = doc) => r.querySelector(s);
const $$ = (s, r = doc) => Array.from(r.querySelectorAll(s));
const reduceMotion = () => matchMedia("(prefers-reduced-motion: reduce)").matches;
const store = {
  get: (k) => { try { return localStorage.getItem(k); } catch (e) { return null; } },
  set: (k, v) => { try { localStorage.setItem(k, v); } catch (e) { /* ignore */ } },
};

// ---------- status ----------
const statusEl = $("#status");
let statusTimer;
function say(text, kind) {
  if (!statusEl) return;
  statusEl.className = "status" + (kind ? " status--" + kind : "");
  statusEl.textContent = text;
  clearTimeout(statusTimer);
  statusTimer = setTimeout(() => { statusEl.textContent = ""; }, 4000);
}

// ---------- som (módulo carregado só ao ligar) ----------
const sfxSrc = $("script[data-sfx-src]")?.dataset.sfxSrc;
const buttons = $$(".sound");
let sfx = null;
let soundOn = store.get("sound") === "on";
let loading = null;

function loadSfx() {
  if (!loading) loading = import(sfxSrc).then((m) => { sfx = m; return m; });
  return loading;
}
function paint() {
  buttons.forEach((b) => {
    b.hidden = false;
    b.setAttribute("aria-pressed", String(soundOn));
    const state = soundOn ? b.dataset.textOn : b.dataset.textOff;
    $(".sound__state", b).textContent = state;
    $("use", b).setAttribute("href", soundOn ? "#i-sound-on" : "#i-sound-off");
  });
}
const play = (name) => { if (soundOn && sfx) sfx.play(name); };

async function activate() {
  const m = await loadSfx();
  if (!m.init()) throw new Error("audio");
  await m.resume();
  if (!m.running()) throw new Error("suspended");
}
async function toggleSound() {
  if (soundOn) {
    soundOn = false; store.set("sound", "off"); paint();
    return;
  }
  try {
    await activate();
    soundOn = true; store.set("sound", "on"); paint();
    play("select");
  } catch (e) {
    soundOn = false; store.set("sound", "off"); paint();
    say(buttons[0]?.dataset.error || "", "error");
  }
}
buttons.forEach((b) => b.addEventListener("click", toggleSound));
paint();
// preferência salva como "ligado": só ativa após o primeiro gesto (regra de autoplay)
if (soundOn) {
  const arm = async () => {
    removeEventListener("pointerdown", arm, true);
    removeEventListener("keydown", arm, true);
    try { await activate(); } catch (e) { soundOn = false; store.set("sound", "off"); paint(); }
  };
  addEventListener("pointerdown", arm, true);
  addEventListener("keydown", arm, true);
}

// sons de interface (só se o som estiver ligado)
doc.addEventListener("click", (e) => {
  const t = e.target.closest("[data-start]");
  if (t) {
    play("start");
    const target = $(t.getAttribute("href"));
    if (target) setTimeout(() => target.focus({ preventScroll: true }), 50);
    return;
  }
  if (e.target.closest(".sound")) return;
  if (e.target.closest("[data-sfx], .site-nav a, .btn, .lang a")) play("select");
});
let lastHoverEl = null;
doc.addEventListener("mouseover", (e) => {
  const el = e.target.closest(".site-nav a, .cart, .post-card, .stage-card");
  if (el && el !== lastHoverEl) play("hover");
  lastHoverEl = el;
});
doc.addEventListener("focusin", (e) => {
  if (e.target.closest(".site-nav a, .stage-card")) play("hover");
});

// ---------- 1UP: Konami e 5 toques no logo ----------
const oneup = $("#oneup");
let oneupTimer;
function closeOneUp() {
  if (!oneup || oneup.hidden) return;
  oneup.hidden = true;
  doc.documentElement.classList.remove("konami");
  $$(".oneup__fx").forEach((n) => n.remove());
  clearTimeout(oneupTimer);
}
function triggerOneUp() {
  if (!oneup) return;
  closeOneUp();
  oneup.hidden = false;
  // reinicia a animação do banner
  oneup.style.animation = "none"; void oneup.offsetWidth; oneup.style.animation = "";
  const calm = reduceMotion();
  if (!calm) {
    doc.documentElement.classList.add("konami");
    const colors = ["#FF5D8F", "#FFD23F", "#6BE675", "#4DE1FF"];
    for (let i = 0; i < 24; i++) {
      const n = doc.createElement("span");
      n.className = "oneup__fx";
      n.style.left = Math.random() * 100 + "vw";
      n.style.background = colors[i % 4];
      n.style.animationDelay = (Math.random() * 1.2).toFixed(2) + "s";
      doc.body.appendChild(n);
    }
  }
  play("oneUp");
  oneupTimer = setTimeout(closeOneUp, calm ? 4000 : 5000);
}
$(".oneup__close")?.addEventListener("click", closeOneUp);
oneup?.addEventListener("click", closeOneUp);

const code = ["ArrowUp", "ArrowUp", "ArrowDown", "ArrowDown", "ArrowLeft", "ArrowRight", "ArrowLeft", "ArrowRight", "b", "a"];
let pos = 0;
doc.addEventListener("keydown", (e) => {
  if (e.key === "Escape") { closeOneUp(); return; }
  if (e.repeat) return;
  if (e.ctrlKey || e.metaKey || e.altKey) return;
  const t = e.target;
  if (t && (t.closest?.("input, textarea, select, [contenteditable]") || t.isContentEditable)) return;
  const k = e.key.length === 1 ? e.key.toLowerCase() : e.key;
  if (k === code[pos]) {
    pos++;
    if (pos === code.length) { pos = 0; triggerOneUp(); }
  } else {
    pos = k === code[0] ? 1 : 0;
  }
});

// 5 toques em até 3 s no logo (alternativa para mobile); o contador sobrevive à navegação
const logo = $("[data-logo]");
if (logo) {
  logo.addEventListener("click", (e) => {
    let st; try { st = JSON.parse(sessionStorage.getItem("taps") || "null"); } catch (err) { st = null; }
    const now = Date.now();
    if (!st || now - st.t > 3000) st = { n: 0, t: now };
    st.n++;
    try { sessionStorage.setItem("taps", JSON.stringify(st)); } catch (err) { /* ignore */ }
    const sameUrl = new URL(logo.href, location.href).pathname === location.pathname;
    if (st.n >= 2 || sameUrl) e.preventDefault();
    if (st.n >= 5) { try { sessionStorage.removeItem("taps"); } catch (err) { /* ignore */ } triggerOneUp(); }
  });
}

// ---------- copiar código ----------
const labels = {
  copy: doc.documentElement.lang.startsWith("pt") ? "Copiar" : "Copy",
  copied: doc.documentElement.lang.startsWith("pt") ? "Copiado!" : "Copied!",
  fail: doc.documentElement.lang.startsWith("pt") ? "Não deu para copiar. Selecione o código manualmente." : "Could not copy. Please select the code manually.",
};
$$(".prose pre").forEach((pre) => {
  const codeEl = $("code", pre);
  if (!codeEl || !navigator.clipboard) return;
  const block = pre.parentElement.classList.contains("highlight") ? pre.parentElement : pre;
  const wrap = doc.createElement("div");
  wrap.className = "code";
  const bar = doc.createElement("div");
  bar.className = "code__bar";
  const lang = doc.createElement("span");
  lang.className = "code__lang";
  lang.textContent = codeEl.dataset.lang || "code";
  const btn = doc.createElement("button");
  btn.type = "button";
  btn.className = "btn btn--secondary btn--sm";
  btn.textContent = labels.copy;
  btn.addEventListener("click", async () => {
    try {
      await navigator.clipboard.writeText(codeEl.textContent);
      btn.textContent = labels.copied;
      say(labels.copied, "ok");
      play("coin");
      setTimeout(() => { btn.textContent = labels.copy; }, 2000);
    } catch (e) {
      say(labels.fail, "error");
    }
  });
  bar.append(lang, btn);
  block.parentNode.insertBefore(wrap, block);
  wrap.append(bar, block);
});

// ---------- XP de leitura ----------
const xp = $(".xp__fill");
if (xp && !reduceMotion()) {
  let ticking = false;
  const update = () => {
    const h = doc.documentElement;
    const max = h.scrollHeight - h.clientHeight;
    xp.style.setProperty("--p", (max > 0 ? Math.min(100, (h.scrollTop / max) * 100) : 0).toFixed(1) + "%");
    ticking = false;
  };
  addEventListener("scroll", () => { if (!ticking) { ticking = true; requestAnimationFrame(update); } }, { passive: true });
  update();
}

// ---------- 404: contagem decorativa (sem redirecionamento) ----------
const count = $("#count");
if (count && !reduceMotion()) {
  let n = 10;
  const iv = setInterval(() => {
    n--; count.textContent = String(Math.max(n, 0));
    if (n <= 0) { clearInterval(iv); play("gameOver"); }
  }, 1000);
} else if (count) {
  count.hidden = true;
}
