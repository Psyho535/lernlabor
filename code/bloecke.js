/*! IT-Lernlabor · © 2026 Alexander S. · Alle Rechte vorbehalten. Nutzung nur nach LICENSE. */
/* Viele kleine Blöcke, die sich zu Formen zusammensetzen, beim Scrollen auseinanderfliegen und die nächste Form bauen.
   Eigenes WebGL2 ohne Bibliothek: Die Grafikkarte rechnet den Flug jedes Blocks selbst, die App gibt nur den Stand vor.
   window.Bloecke.form(name, daten)  -> Liste von Blöcken [x, y, z, farbe]
   Eine Form ist {blocks, gier, nick, mass, flach}: Drehung, Neigung, Größe und Dicke der Blöcke.
   window.Bloecke.neu(canvas, formen) -> {zeichne(stand, einflug), groesse(), ende()} oder null ohne WebGL2 */
(() => {
"use strict";
const W = 0, B = 1, H = 2, G = 3, N = 4; // Weiß, Blau, Hellblau, Gelb, Nachtblau
const FARBE = [[.955, .965, .99], [.118, .31, .847], [.66, .755, .97], [.965, .775, .26], [.075, .12, .27]];

/* ---------- Formen ---------- */
const kasten = (x0, x1, y0, y1, z0, z1, f, hohl = true) => {
  const l = [];
  for (let x = x0; x <= x1; x++) for (let y = y0; y <= y1; y++) for (let z = z0; z <= z1; z++) {
    if (hohl && x > x0 && x < x1 && y > y0 && y < y1 && z > z0 && z < z1) continue;
    const c = typeof f === "function" ? f(x, y, z) : f;
    if (c != null) l.push([x, y, z, c]);
  }
  return l;
};
const schrift = (zeilen, farbe, tief = 2) => {
  const l = [], h = zeilen.length, b = zeilen[0].length;
  zeilen.forEach((z, r) => [...z].forEach((c, s) => { if (c !== " ") for (let t = 0; t < tief; t++) l.push([s - (b - 1) / 2, (h - 1) / 2 - r, t - (tief - 1) / 2, farbe(c)]); }));
  return l;
};
const FORMEN = {
  osi: () => {
    const l = [];
    for (let n = 0; n < 7; n++) l.push(...kasten(-4, 4, 0, 0, -4, 4, (x, y, z) => n === 6 ? B : (Math.abs(x) === 4 || Math.abs(z) === 4) ? H : (x + z) % 2 ? null : W).map(([x, , z, c]) => [x, (n - 3) * 2, z, c]));
    l.push([0, 6.35, 0, G]);
    return l;
  },
  netz: () => {
    const l = [], r = 4.9;
    for (let x = -5; x <= 5; x++) for (let y = -5; y <= 5; y++) for (let z = -5; z <= 5; z++) {
      const d = Math.hypot(x, y, z);
      if (d > r + .25 || d < r - .72) continue;
      l.push([x, y, z, y === 0 || y === 3 || y === -3 || x === 0 || z === 0 ? B : W]);
    }
    [[20, G], [140, B], [260, G]].forEach(([w, c]) => { const a = w * Math.PI / 180; l.push([Math.cos(a) * 7.1, Math.sin(a) * 2.6, Math.sin(a) * 6.4, c]); });
    return l;
  },
  sicher: () => {
    const l = kasten(-4, 4, -6, 1, -1, 1, (x, y, z) => z === 1 && ((Math.abs(x) <= 1 && y <= -1 && y >= -2) || (x === 0 && y <= -3 && y >= -4)) ? W : B);
    for (let w = 0; w <= 180; w += 15) for (const z of [0]) l.push([Math.cos(w * Math.PI / 180) * 2.7, 3.6 + Math.sin(w * Math.PI / 180) * 2.7, z, H]);
    for (const x of [-2.7, 2.7]) for (const y of [1.9, 2.8]) l.push([x, y, 0, H]);
    return l;
  },
  admin: () => {
    const l = [];
    for (let e = -1; e <= 1; e++) l.push(...kasten(-5, 5, -1, 1, -2, 2, (x, y, z) => z === 2 && y === 0 && x < -1 && x > -5 ? [B, G, B][(x + 9 + e) % 3] : z === 2 && y === 0 && x > 0 && x < 5 ? H : W).map(([x, y, z, c]) => [x, y + e * 3.7, z, c]));
    return l;
  },
  platz: () => {
    const zeile = [[-5, -1, H], [-4, 0, W], [-4, 3, G], [-3, 1, H], [-5, -2, W]];
    const l = kasten(-7, 7, -3, 6, 0, 0, (x, y) => {
      if (Math.abs(x) === 7 || y === -3 || y === 6) return W;
      const z = zeile[(5 - y) / 1.6 | 0];
      return (5 - y) % 2 === 1 && z && x >= z[0] && x <= z[1] ? z[2] : N;
    });
    l.push(...kasten(0, 0, -5, -4, 0, 0, W), ...kasten(-2, 2, -6, -6, -1, 1, W), ...kasten(-5, 5, -6, -6, 4, 5, (x, y, z) => (x + z) % 2 ? H : W));
    return l;
  },
  wiso: () => {
    const l = kasten(-7, 7, -6, -6, -2, 2, (x, y, z) => Math.abs(x) === 7 || Math.abs(z) === 2 ? W : null);
    [[-5, -2, H], [-1, 1, H], [3, 5, B]].forEach(([x, h, c], i) => l.push(...kasten(x, x + 2, -5, h, -1, 1, i === 1 ? (a, b) => B : c)));
    [[-6, -.6], [-5, .2], [-4, 1], [-3, 1.9], [-2, 2.7], [-1, 3.3], [0, 3.2], [1, 3.6], [2, 4.6], [3, 5.6], [4, 6.6], [5, 7.6], [4, 7.6], [3, 7.6], [5, 6.6], [5, 5.6]].forEach(([x, y]) => l.push([x + .5, y, 2.6, G]));
    return l;
  },
  // Wochenbalken aus echten Zahlen: daten = [{v, heute, offen}], max = höchster Wert
  woche: ({werte, heute, max}) => {
    const l = [];
    werte.forEach((v, i) => {
      const x = (i - 3) * 2.15, h = v ? Math.max(1, Math.round(v / max * 10)) : 0;
      for (let k = 0; k < 2; k++) for (let z = 0; z < 2; z++) {
        l.push([x + k, -5.4, z - .5, i === heute ? G : H]);
        for (let y = 0; y < h; y++) l.push([x + k, -4.4 + y, z - .5, i === heute ? G : B]);
      }
    });
    return l.map(([x, y, z, c]) => [x - .5, y + 1, z, c]);
  },
  ap: () => schrift([
    "  AAA    PPPP ",
    " AAAAA   PPPPP",
    "AA   AA  P  PP",
    "AA   AA  PP PP",
    "AAAAAAA  PPPPP",
    "AAAAAAA  PPPP ",
    "AA   AA  PP   ",
    "AA   AA  PP   ",
    "AA   AA  PP   "].map(z => z.replace("P  PP", "PP PP")), c => c === "A" ? B : G),
  code: () => schrift([
    "    B     G  B    ",
    "   BB    GG  BB   ",
    "  BB     G    BB  ",
    " BB     GG     BB ",
    "BB      G       BB",
    " BB    GG      BB ",
    "  BB   G      BB  ",
    "   BB GG     BB   ",
    "    B G      B    "], c => c === "B" ? B : G)
};

/* ---------- Würfel mit gebrochenen Kanten ---------- */
function wuerfel(f = .09) {
  const p = [], n = [], a = .5, i = .5 - f;
  const flaeche = (pts, nn) => {
    const [q, r, t] = pts, u = r.map((v, j) => v - q[j]), v = t.map((x, j) => x - q[j]);
    if ((u[1] * v[2] - u[2] * v[1]) * nn[0] + (u[2] * v[0] - u[0] * v[2]) * nn[1] + (u[0] * v[1] - u[1] * v[0]) * nn[2] < 0) pts = pts.slice().reverse();
    for (let k = 1; k < pts.length - 1; k++) [pts[0], pts[k], pts[k + 1]].forEach(q => { p.push(...q); n.push(...nn); }); };
  const dreh = (v, d) => d === 0 ? v : d === 1 ? [v[2], v[0], v[1]] : [v[1], v[2], v[0]];
  for (let d = 0; d < 3; d++) for (const s of [-1, 1]) {
    const q = [[-i, -i], [i, -i], [i, i], [-i, i]].map(([x, y]) => dreh([x, y, s * a], d));
    flaeche(q, dreh([0, 0, s], d));
    // Kanten: jede Kante einmal, zwischen Achse d und der nächsten
    for (const u of [-1, 1]) {
      const k = [[-i, u * i, s * a], [i, u * i, s * a], [i, u * a, s * i], [-i, u * a, s * i]].map(v => dreh(v, d));
      flaeche(k, dreh([0, u * .7071, s * .7071], d));
    }
  }
  for (const x of [-1, 1]) for (const y of [-1, 1]) for (const z of [-1, 1]) {
    const e = [[x * a, y * i, z * i], [x * i, y * a, z * i], [x * i, y * i, z * a]];
    flaeche(e, [x * .5774, y * .5774, z * .5774]);
  }
  return {p:new Float32Array(p), n:new Float32Array(n), zahl:p.length / 3};
}

const VS = `#version 300 es
precision highp float;
layout(location=0) in vec3 p; layout(location=1) in vec3 n;
layout(location=2) in vec4 a; layout(location=3) in vec3 ca;
layout(location=4) in vec4 b; layout(location=5) in vec3 cb;
layout(location=6) in vec4 z;
uniform float t, ein; uniform mat3 dreh; uniform vec3 lage; uniform vec3 feld; uniform vec2 mitte, schieb, flach;
out vec3 fn; out vec3 fc;
mat3 um(vec3 k, float w){ float c=cos(w), s=sin(w), d=1.-c; return mat3(c+k.x*k.x*d, k.x*k.y*d+k.z*s, k.x*k.z*d-k.y*s, k.x*k.y*d-k.z*s, c+k.y*k.y*d, k.y*k.z*d+k.x*s, k.x*k.z*d+k.y*s, k.y*k.z*d-k.x*s, c+k.z*k.z*d); }
void main(){
  // Jeder Block startet etwas versetzt
  float u = clamp(t*1.5 - z.w*.5, 0., 1.), e = u*u*(3.-2.*u), s = sin(3.14159265*u);
  float h = clamp(ein*1.6 - z.w*.6, 0., 1.); h = 1. - h; h = h*h*h;
  float weit = max(s*s, h);
  float gr = mix(a.w, b.w, e) * (1. + .1*weit);
  vec3 ziel = dreh * mix(a.xyz, b.xyz, e);
  // Wolke: über den ganzen Schirm verteilt, dreht sich beim Flug
  vec3 q = z.xyz*2. - 1.;
  float dw = (u - .5)*1.5 + h*1.2, c = cos(dw), si = sin(dw);
  vec3 wolke = vec3(q.x*c - q.z*si, q.y, q.x*si + q.z*c) * feld + vec3(mitte, 0.);
  vec3 o = mix(ziel, wolke, weit);
  mat3 r = um(normalize(q + .001), weit * (2.4 + 3.*z.x)) ;
  mat3 m = r * dreh;
  vec3 w = o + m * (p * vec3(1., mix(flach.x, flach.y, e), 1.)) * gr;
  fn = m * n;
  // Farbwechsel im Flug, jeder Block zu seiner Zeit: ein Überblenden von Gelb nach Blau wäre grau
  float fw = .36 + .28*z.y;
  fc = mix(ca, cb, smoothstep(fw - .02, fw + .02, u));
  float d = lage.z - w.z;
  gl_Position = vec4(w.x*lage.x + schieb.x*d, w.y*lage.y + schieb.y*d, ((d - 1.)/90.*2. - 1.)*d, d);
}`;
const FS = `#version 300 es
precision highp float;
in vec3 fn; in vec3 fc; out vec4 o;
void main(){
  vec3 n = normalize(fn);
  float l = max(dot(n, normalize(vec3(-.42,.78,.55))), 0.), r = max(dot(n, normalize(vec3(.75,.1,.5))), 0.);
  float s = pow(max(dot(n, normalize(vec3(-.25,.55,1.))), 0.), 26.);
  vec3 c = fc * (vec3(.735,.765,.86) + l*vec3(.33,.30,.20) + r*vec3(.04,.05,.08)) + s*.09;
  o = vec4(min(c, 1.), 1.);
}`;

function neu(canvas, formen) {
  const g = canvas.getContext("webgl2", {alpha:true, antialias:true, premultipliedAlpha:true, powerPreference:"high-performance"});
  if (!g) return null;
  const sh = (typ, src) => { const x = g.createShader(typ); g.shaderSource(x, src); g.compileShader(x); if (!g.getShaderParameter(x, g.COMPILE_STATUS)) throw new Error(g.getShaderInfoLog(x)); return x; };
  const pr = g.createProgram();
  g.attachShader(pr, sh(g.VERTEX_SHADER, VS)); g.attachShader(pr, sh(g.FRAGMENT_SHADER, FS)); g.linkProgram(pr);
  if (!g.getProgramParameter(pr, g.LINK_STATUS)) throw new Error(g.getProgramInfoLog(pr));
  g.useProgram(pr);
  const U = Object.fromEntries(["t", "ein", "dreh", "lage", "feld", "mitte", "schieb", "flach"].map(k => [k, g.getUniformLocation(pr, k)]));
  // Zufall mit festem Start: gleiche Form, gleicher Flug
  let saat = 7;
  const zufall = () => { saat = (saat * 16807) % 2147483647; return saat / 2147483647; };
  const zahl = Math.max(...formen.map(f => f.blocks.length));
  const puffer = daten => { const x = g.createBuffer(); g.bindBuffer(g.ARRAY_BUFFER, x); g.bufferData(g.ARRAY_BUFFER, daten, g.STATIC_DRAW); return x; };
  const stufen = formen.map(f => {
    const d = new Float32Array(zahl * 7), folge = Array.from({length:zahl}, (_, i) => i);
    for (let i = zahl - 1; i > 0; i--) { const j = Math.floor(zufall() * (i + 1)); [folge[i], folge[j]] = [folge[j], folge[i]]; }
    const m = f.mass || 1;
    folge.forEach((platz, i) => {
      // Überzählige Blöcke stecken unsichtbar in einem anderen
      const q = f.blocks[i % f.blocks.length], c = FARBE[q[3]];
      d.set([q[0] * m, q[1] * m, q[2] * m, i < f.blocks.length ? m * .985 : 0, ...c], platz * 7);
    });
    return puffer(d);
  });
  const w = wuerfel(), vp = puffer(w.p), vn = puffer(w.n);
  const z = new Float32Array(zahl * 4);
  for (let i = 0; i < z.length; i++) z[i] = zufall();
  const vz = puffer(z);
  const attr = (ort, buf, n, schritt, ab, je) => { g.bindBuffer(g.ARRAY_BUFFER, buf); g.enableVertexAttribArray(ort); g.vertexAttribPointer(ort, n, g.FLOAT, false, schritt, ab); g.vertexAttribDivisor(ort, je); };
  attr(0, vp, 3, 0, 0, 0); attr(1, vn, 3, 0, 0, 0); attr(6, vz, 4, 0, 0, 1);
  g.enable(g.DEPTH_TEST); g.enable(g.CULL_FACE); g.clearColor(0, 0, 0, 0);
  let B0 = 0, H0 = 0, paar = -1;
  const D = 46;
  const groesse = () => {
    const dpr = Math.min(2.5, devicePixelRatio || 1);
    B0 = canvas.clientWidth; H0 = canvas.clientHeight;
    canvas.width = Math.round(B0 * dpr); canvas.height = Math.round(H0 * dpr);
    g.viewport(0, 0, canvas.width, canvas.height);
  };
  groesse();
  return {
    zahl, groesse,
    /* stand: 0 = erste Form, 1 = zweite … dazwischen fliegen die Blöcke; ein: 0 bis 1 beim Öffnen;
       oben: Höhe des freien Platzes für die Form in Pixeln; mx: waagerechte Mitte der Form (0 bis 1) */
    zeichne(stand, ein, oben, mx = .5, breit = 1) {
      const k = Math.min(formen.length - 2, Math.max(0, Math.floor(stand))), t = Math.min(1, Math.max(0, stand - k));
      if (k !== paar) { paar = k; [[k, 2, 3], [k + 1, 4, 5]].forEach(([s, p, c]) => { attr(p, stufen[s], 4, 28, 0, 1); attr(c, stufen[s], 3, 28, 16, 1); }); }
      const e = t * t * (3 - 2 * t), A = formen[k], C = formen[k + 1], misch = (a, b) => a + (b - a) * e;
      const gier = misch(A.gier, C.gier) + (stand - Math.round(stand)) * .5 + (1 - ein) * -1.2, nick = misch(A.nick, C.nick);
      const einheit = Math.min(B0 * breit / 17.2, oben / 15.5); // Pixel je Block
      const cy = Math.cos(gier), sy = Math.sin(gier), cx = Math.cos(nick), sx = Math.sin(nick);
      g.uniformMatrix3fv(U.dreh, false, [cy, sx * sy, -cx * sy, 0, cx, sx, sy, -sx * cy, cx * cy]);
      const fx = 2 * einheit * D / B0, fy = 2 * einheit * D / H0;
      g.uniform3f(U.lage, fx, fy, D);
      const hy = H0 / einheit / 2, hx = B0 / einheit / 2, my = (H0 / 2 - oben / 2) / einheit, mxx = (mx - .5) * B0 / einheit;
      // Die Form sitzt oben, die Wolke füllt den ganzen Schirm
      g.uniform2f(U.mitte, -mxx, -my);
      g.uniform3f(U.feld, hx * 1.15, hy * 1.08, 17);
      g.uniform2f(U.schieb, mxx * fx / D, my * fy / D);
      g.uniform2f(U.flach, A.flach || 1, C.flach || 1);
      g.uniform1f(U.t, t); g.uniform1f(U.ein, ein);
      g.clear(g.COLOR_BUFFER_BIT | g.DEPTH_BUFFER_BIT);
      g.drawArraysInstanced(g.TRIANGLES, 0, w.zahl, zahl);
    },
    ende() { const x = g.getExtension("WEBGL_lose_context"); if (x) x.loseContext(); }
  };
}
window.Bloecke = {form:(name, daten) => (FORMEN[name] || FORMEN.osi)(daten), neu, namen:Object.keys(FORMEN)};
})();
