// Efeitos sonoros 8 bits via Web Audio (síntese, sem arquivos). Carregado só ao ligar o som.
let ctx, master, lastHover = 0;

export function init() {
  if (ctx) return true;
  try {
    ctx = new (window.AudioContext || window.webkitAudioContext)();
    master = ctx.createGain();
    master.gain.value = 0.08;
    master.connect(ctx.destination);
    return true;
  } catch (e) {
    return false;
  }
}

export function resume() {
  return ctx ? ctx.resume() : Promise.resolve();
}

export const running = () => !!ctx && ctx.state === "running";

function tone(freq, start, dur, { type = "square", peak = 0.06, glideTo = null } = {}) {
  const t0 = ctx.currentTime + start;
  const o = ctx.createOscillator();
  const g = ctx.createGain();
  o.type = type;
  o.frequency.setValueAtTime(freq, t0);
  if (glideTo) o.frequency.exponentialRampToValueAtTime(glideTo, t0 + dur);
  g.gain.setValueAtTime(0.0001, t0);
  g.gain.linearRampToValueAtTime(peak, t0 + 0.002);
  g.gain.exponentialRampToValueAtTime(0.0001, t0 + dur);
  o.connect(g).connect(master);
  o.start(t0);
  o.stop(t0 + dur + 0.02);
}

const sounds = {
  hover() {
    const n = performance.now();
    if (n - lastHover < 150) return;
    lastHover = n;
    tone(660, 0, 0.04, { peak: 0.04 });
  },
  select() { tone(880, 0, 0.06); tone(1320, 0.06, 0.06); },
  start() { [523.25, 659.25, 783.99, 1046.5].forEach((f, i) => tone(f, i * 0.07, 0.07)); },
  oneUp() {
    [523.25, 659.25, 783.99, 1046.5].forEach((f, i) => tone(f, i * 0.06, 0.06, { peak: 0.07 }));
    tone(1318.5, 0.24, 0.18, { type: "triangle", peak: 0.07 });
  },
  coin() { tone(987.77, 0, 0.05); tone(1318.5, 0.05, 0.16); },
  gameOver() {
    [392, 330, 262].forEach((f, i) => tone(f, i * 0.12, 0.12, { peak: 0.07 }));
    tone(262, 0.36, 0.35, { type: "triangle", peak: 0.07, glideTo: 98 });
  },
};

export function play(name) {
  if (running() && sounds[name]) sounds[name]();
}
