/*! IT-Lernlabor · © 2026 Alexander S. · Alle Rechte vorbehalten. Nutzung nur nach LICENSE. */
/* Feine Kacheln, die Dinge aus der App zeichnen: Netzpläne, Schichten, deine Woche, den Fragenvorrat.
   Beim Scrollen fließen sie wie ein Schwarm von einem Bild ins nächste. Nachbarn bleiben Nachbarn, deshalb wirkt es
   wie ein Stoff und nicht wie eine Explosion. Flach und ohne Licht, eigenes WebGL2 ohne Bibliothek.
   Kacheln.bild[name](w, h, daten) -> Liste [x, y, größe, farbe, takt, form] in Bildpunkten, Ursprung oben links
     farbe: Platz in der Palette, takt: 0 bis 1 = wann der Lichtlauf die Kachel trifft, -1 = nie
     form:  0 = flach zum Betrachter, 1 = liegt in der schrägen Ebene
   Kacheln.neu(canvas) -> {bilder(listen), farben(palette), zeichne({stand, ein, zeit, finger}), groesse(), ende()} */
(() => {
"use strict";
const GRUND = 0, BLAU = 1, BLASS = 2, MITTEL = 3, GELB = 4, FEIN = 5;

/* ---------- Bilder ---------- */
const zufallAus = saat => () => { saat = (saat * 16807) % 2147483647; return saat / 2147483647; };
/* Punktraster mit einem Zeichen darin: Buchstaben im Muster werden groß, der Rest bleibt ein feiner Punkt */
function raster(w, h, muster, farbeVon, taktVon) {
  const zeilen = muster.length, spalten = Math.max(...muster.map(z => z.length)), p = Math.min((h - 16) / (zeilen + 2), w / (spalten + 4), 14);
  const sx = Math.floor(w / p), sy = Math.floor(h / p), l = [];
  const ox = (w - (sx - 1) * p) / 2, oy = (h - (sy - 1) * p) / 2, mx = Math.round((sx - spalten) / 2), my = Math.round((sy - zeilen) / 2);
  for (let y = 0; y < sy; y++) for (let x = 0; x < sx; x++) {
    const z = (muster[y - my] || "")[x - mx] || " ";
    const [f, g] = z === " " || z === "." ? [FEIN, .2] : [farbeVon(z), .74];
    l.push([ox + x * p, oy + y * p, p * g, f, z === " " || z === "." ? -1 : taktVon(x - mx, y - my, z, spalten, zeilen), 0]);
  }
  return l;
}
const FARBE = z => ({b:BLAU, m:MITTEL, h:BLASS, g:GELB}[z] || BLAU);
const bild = {
  /* Sieben Lagen, schräg von oben. Der Lichtlauf wandert von Schicht 7 nach 1 und breitet sich auf jeder Lage aus. */
  osi(w, h) {
    const n = 13, s = Math.min(w * .72 / ((n - 1) * 1.4142), h * .40 / ((n - 1) * .7071)), l = [], hoch = (n - 1) * s * .7071;
    const luft = (h - hoch - 24) / 6, cx = w / 2, oben = 12 + hoch / 2;
    for (let e = 1; e <= 7; e++) {
      const cy = oben + (7 - e) * luft;
      // Unterlage in der Farbe des Grunds: sie verdeckt die Lagen darunter, so bleibt das Bild ruhig
      l.push([cx, cy, (n + .1) * s, GRUND, -1, 1]);
      for (let i = 0; i < n; i++) for (let j = 0; j < n; j++) {
        const a = i - (n - 1) / 2, b = j - (n - 1) / 2, rand = Math.max(Math.abs(a), Math.abs(b)) === (n - 1) / 2;
        l.push([cx + (a - b) * s * .7071, cy + (a + b) * s * .3536, s * .62, e === 7 ? BLAU : rand ? MITTEL : BLASS, ((7 - e) * .118 + Math.hypot(a, b) * .011) % 1, 1]);
      }
    }
    return l;
  },
  /* Netzplan: Geräte als Punktwolken, Leitungen als Punktlinien, darauf laufen Pakete */
  netz(w, h) {
    const s = Math.min(w / 375, h / 300), cx = w / 2, cy = h / 2, l = [];
    const k = [[0, 0, 4], [-118, -72, 3], [-128, 58, 3], [-14, -112, 2], [112, -80, 3], [132, 34, 2], [62, 106, 3], [-52, 112, 2], [-160, -8, 1], [164, -36, 1], [28, -62, 1]].map(([x, y, r]) => [cx + x * s, cy + y * s, r]);
    const linien = [[0, 1], [0, 2], [0, 4], [0, 5], [0, 6], [0, 7], [1, 3], [3, 10], [4, 10], [1, 8], [2, 8], [4, 9], [5, 9], [6, 7], [2, 7], [5, 6]];
    const p = 8.6 * s;
    linien.forEach(([a, b], i) => {
      const [ax, ay, ar] = k[a], [bx, by, br] = k[b], d = Math.hypot(bx - ax, by - ay), von = (ar + 1.1) * p, bis = d - (br + 1.1) * p, zahl = Math.round((bis - von) / p);
      for (let q = 0; q <= zahl; q++) { const t = (von + (bis - von) * q / zahl) / d; l.push([ax + (bx - ax) * t, ay + (by - ay) * t, p * .44, MITTEL, (i * .37 + (i % 2 ? 1 - q / zahl : q / zahl) * .42) % 1, 0]); }
    });
    k.forEach(([x, y, r], i) => { for (let a = -r; a <= r; a++) for (let b = -r; b <= r; b++) if (Math.hypot(a, b) <= r + .3) l.push([x + a * p, y + b * p, p * .74, i === 0 || i === 4 || i === 2 ? BLAU : MITTEL, -1, 0]); });
    return l;
  },
  /* Schloss, eine Prüfzeile läuft von oben nach unten */
  sicher: (w, h) => raster(w, h, [
    "     mmmmm     ", "   mmmmmmmmm   ", "  mmm     mmm  ", "  mm       mm  ", "  mm       mm  ", "  mm       mm  ",
    "bbbbbbbbbbbbbbb", "bbbbbbbbbbbbbbb", "bbbbbb...bbbbbb", "bbbbbb...bbbbbb", "bbbbbbb.bbbbbbb", "bbbbbbb.bbbbbbb", "bbbbbbbbbbbbbbb", "bbbbbbbbbbbbbbb"], FARBE, (x, y) => y * .035),
  /* Serverschrank, die Lampen arbeiten */
  admin: (w, h) => { const r = zufallAus(11); return raster(w, h, [
    "bbbbbbbbbbbbbbbbbbb", "bhhhhhhhhhhhhhhhhhb", "bhghghhhhhmhmhmhmhb", "bhhhhhhhhhhhhhhhhhb", "bbbbbbbbbbbbbbbbbbb", "                   ",
    "bbbbbbbbbbbbbbbbbbb", "bhhhhhhhhhhhhhhhhhb", "bhghghhhhhmhmhmhmhb", "bhhhhhhhhhhhhhhhhhb", "bbbbbbbbbbbbbbbbbbb", "                   ",
    "bbbbbbbbbbbbbbbbbbb", "bhhhhhhhhhhhhhhhhhb", "bhghghhhhhmhmhmhmhb", "bhhhhhhhhhhhhhhhhhb", "bbbbbbbbbbbbbbbbbbb"], z => z === "g" ? BLAU : FARBE(z), (x, y, z) => z === "m" ? r() : -1); },
  /* Bildschirm mit Text */
  platz: (w, h) => raster(w, h, [
    "bbbbbbbbbbbbbbbbbbbbb", "b...................b", "b.mmmm.hhhhhh.......b", "b...................b", "b...mmmmmm.hhh.gggg.b", "b...................b", "b...hhhhhhhhh.mm....b", "b...................b",
    "b.mmm.hhhhh.........b", "b...................b", "bbbbbbbbbbbbbbbbbbbbb", "         bbb         ", "         bbb         ", "      bbbbbbbbb      "], FARBE, (x, y, z) => z === "b" ? -1 : (y * .06 + x * .012) % 1),
  /* Projektplan: Balken nacheinander, der Lichtlauf ist der heutige Tag */
  wiso: (w, h) => raster(w, h, [
    "bbbbbbb                ", "bbbbbbb                ", "                       ", "     mmmmmmmm          ", "     mmmmmmmm          ", "                       ", "          bbbbbbb      ", "          bbbbbbb      ", "                       ",
    "        hhhhhhhhhhhh   ", "        hhhhhhhhhhhh   ", "                       ", "                 mmmmm ", "                 mmmmm ", "                       ", "                     gg", "                     gg"], FARBE, x => x * .03),
  /* Deine Woche: eine Kachel je gelöster Aufgabe, blasse Plätze bis zum Tagesziel. rand = Abstand der Spalten wie im Text darunter */
  woche(w, h, {werte, heute, ziel, rand = 20}) {
    const l = [], sp = (w - rand * 2) / 7, breit = 2, hoechst = Math.max(ziel, ...werte), je = Math.max(1, Math.ceil(hoechst / breit / Math.floor((h - 30) / 11)));
    const zeilen = Math.ceil(hoechst / je / breit), p = Math.min(sp / (breit + .5), (h - 26) / zeilen, w > 430 ? 24 : 17);
    for (let t = 0; t < 7; t++) {
      const x0 = rand + sp * (t + .5) - (breit - 1) * p / 2, voll = Math.ceil(werte[t] / je), plaetze = Math.ceil(ziel / je);
      for (let k = 0; k < Math.max(voll, plaetze); k++) l.push([x0 + (k % breit) * p, h - 14 - Math.floor(k / breit) * p, p * .76, k < voll ? t === heute ? GELB : BLAU : BLASS, -1, 0]);
    }
    return l;
  },
  /* Der ganze Fragenvorrat, daraus gezogen: die Fragen der Prüfung */
  vorrat(w, h, {alle, gezogen, rand = 20}) {
    const b = w - rand * 2, p = Math.min(Math.sqrt(b * (h - 20) / alle) * .985, w > 430 ? 18 : 14), sp = Math.floor(b / p), ze = Math.ceil(alle / sp), r = zufallAus(23), l = [], wahl = new Set();
    while (wahl.size < gezogen) wahl.add(Math.floor(r() * alle));
    const x0 = rand + (b - (sp - 1) * p) / 2, y0 = (h - (ze - 1) * p) / 2;
    for (let i = 0; i < alle; i++) l.push([x0 + (i % sp) * p, y0 + Math.floor(i / sp) * p, p * (wahl.has(i) ? .82 : .62), wahl.has(i) ? BLAU : BLASS, wahl.has(i) ? r() : -1, 0]);
    return l;
  },
  /* Zieldarstellung für die Themenköpfe: alles läuft in eine feine Linie */
  linie: (w, h, {zahl, rand = 20}) => Array.from({length:zahl}, (_, i) => [rand + (w - rand * 2) * (i + .5) / zahl, h - 3, 2.2, BLASS, -1, 0]),
  /* Quelltext aus der Ferne: Wörter als Kachelreihen, der Lichtlauf liest mit */
  code(w, h) {
    const zeilen = ["3b 5m 2h", "", "1 3b 7h 2m", "2 4m 1h 6g", "2 3b 3m 1h 4m", "3 6h 2m", "3 2b 5h 1m 3g", "2 4b", "", "1 3b 6m 3h", "2 5h 1m 7g", "2 6m 2h 3m", "3 2b 8h", "1 4b 2m"];
    const pz = Math.min((h - 24) / zeilen.length, w > 430 ? 28 : 21), p = Math.min(w / 34, pz * .62, 15), l = [], x0 = (w - 25 * p) / 2, y0 = (h - (zeilen.length - 1) * pz) / 2;
    let nr = 0; const gesamt = 190;
    zeilen.forEach((z, y) => {
      let x = 0;
      z.split(" ").forEach(t => { if (!t) return; const n = parseInt(t), f = t.replace(/\d+/, ""); if (!f) { x = n * 2; return; } for (let i = 0; i < n; i++) l.push([x0 + x++ * p, y0 + y * pz, p * .76, FARBE(f), nr++ / gesamt, 0]); x += 1; });
    });
    return l;
  }
};

/* ---------- Zeichnen ---------- */
const VS = `#version 300 es
precision highp float;
layout(location=0) in vec2 ecke;
layout(location=1) in vec4 a; layout(location=2) in vec2 a2;
layout(location=3) in vec4 b; layout(location=4) in vec2 b2;
layout(location=5) in vec4 z;
uniform float t, ein, zeit; uniform vec2 feld, licht; uniform vec3 finger; uniform vec3 farbe[6];
out vec2 q; out vec4 f; flat out float halb;
float glatt(float x){ x = clamp(x, 0., 1.); return x*x*x*(x*(6.*x - 15.) + 10.); }
// Weiche Strömung: Nachbarn bekommen fast dieselbe Richtung
vec2 stroemung(vec2 p, float s){
  vec2 k = p*.0105;
  return vec2(sin(k.y*1.7 + 1.9*sin(k.x*.8 + s) + s*1.3) + .5*sin(k.y*3.1 - k.x*1.3 + s*2.1),
              cos(k.x*1.5 + 1.7*sin(k.y*.9 - s) + s*.9) + .5*cos(k.x*2.7 + k.y*1.1 - s*1.7));
}
void main(){
  bool lage = a2.x < .5 || b2.x < .5;                 // Unterlagen der Schichten: blenden aus, sobald es losgeht
  float versatz = clamp(z.w*.75 + z.x*.25, 0., 1.);   // die Bewegung läuft als Welle durch das Bild
  float u = glatt(t*1.55 - versatz*.55), h = 1. - glatt(ein*1.6 - versatz*.6);
  float unterwegs = sin(3.14159265*u);
  vec2 ort = mix(a.xy, b.xy, u);
  float gr = mix(a.z, b.z, u);
  vec2 s = stroemung(mix(a.xy, b.xy, u*.5), t*1.7 + z.y*.35);
  float weit = unterwegs*unterwegs;
  ort += s * feld * (.17 + .13*z.y) * weit + vec2(0., -1.) * feld.y*.05*weit*(z.z - .5);
  ort += (stroemung(ort, 2.)*feld*.10 + vec2(0., feld.y*.16)) * h;
  // Unterwegs sind alle Kacheln klein und sichtbar, auch die, die im ruhenden Bild nicht gebraucht werden
  gr = max(gr * (1. - .42*weit), weit * (2.6 + 2.8*z.y)) * (1. - h);
  float schraeg = mix(a2.y, b2.y, u);
  // Lichtlauf: ein weicher Schein, der durch das ruhende Bild wandert
  float ruhe = 1. - smoothstep(0., .12, weit) , pa = a.w, pb = b.w, ph = t < .5 ? pa : pb;
  float tempo = t < .5 ? licht.x : licht.y, d = fract(zeit*tempo - ph), schein = ph < -.5 ? 0. : ruhe * smoothstep(.0, .012, d) * (1. - smoothstep(.02, .075, d)) * (1. - h);
  vec3 ca = farbe[int(a2.x + .5)], cb = farbe[int(b2.x + .5)];
  vec3 c = u + (z.x - .5)*.24 < .5 ? ca : cb;
  // Farbe springt, die Größe schwillt weich an: ein Überblenden von Blau nach Gelb wäre grau
  if (schein > .5) c = farbe[4];
  gr *= 1. + .32*schein;
  float deckt = 1.;
  if (lage) { bool hinten = t > .5; gr = hinten ? (b2.x < .5 ? b.z : 0.) : (a2.x < .5 ? a.z : 0.); ort = hinten ? b.xy : a.xy; c = farbe[0]; deckt = (hinten ? smoothstep(.84, .98, t) : 1. - smoothstep(.02, .16, t)) * smoothstep(.86, 1., ein); }
  // Kacheln weichen dem Finger aus
  vec2 fd = ort - finger.xy; float fl = length(fd);
  if (!lage) ort += fd/(fl + .01) * 20. * finger.z * exp(-fl*fl/2600.);
  float dreh = weit * (s.x*.9 + (z.y - .5)*.8), co = cos(dreh), si = sin(dreh);
  halb = max(gr*.5, .0);
  vec2 e = ecke * (halb + 1.);
  q = e;
  e = mat2(co, si, -si, co) * e;
  vec2 iso = vec2((e.x - e.y)*.7071, (e.x + e.y)*.3536);
  ort += mix(e, iso, schraeg);
  f = vec4(c, gr < .15 ? 0. : min(1., gr*.9)*deckt);
  gl_Position = vec4(ort.x/feld.x*2. - 1., 1. - ort.y/feld.y*2., 0., 1.);
}`;
const FS = `#version 300 es
precision highp float;
in vec2 q; in vec4 f; flat in float halb; out vec4 o;
void main(){
  float r = halb*.30; vec2 d = abs(q) - (halb - r);
  float s = length(max(d, 0.)) + min(max(d.x, d.y), 0.) - r, w = max(fwidth(s), .0001);
  float a = f.a * (1. - smoothstep(-w*.5, w*.5, s));
  if (a < .004) discard;
  o = vec4(f.rgb*a, a);
}`;

function neu(canvas) {
  const g = canvas.getContext("webgl2", {alpha:true, antialias:false, premultipliedAlpha:true});
  if (!g) return null;
  const teil = (typ, src) => { const x = g.createShader(typ); g.shaderSource(x, src); g.compileShader(x); if (!g.getShaderParameter(x, g.COMPILE_STATUS)) throw new Error(g.getShaderInfoLog(x)); return x; };
  const p = g.createProgram();
  g.attachShader(p, teil(g.VERTEX_SHADER, VS)); g.attachShader(p, teil(g.FRAGMENT_SHADER, FS)); g.linkProgram(p);
  if (!g.getProgramParameter(p, g.LINK_STATUS)) throw new Error(g.getProgramInfoLog(p));
  g.useProgram(p);
  const U = Object.fromEntries(["t", "ein", "zeit", "feld", "licht", "finger", "farbe"].map(k => [k, g.getUniformLocation(p, k)]));
  const attr = (ort, buf, n, schritt, ab, je) => { g.bindBuffer(g.ARRAY_BUFFER, buf); g.enableVertexAttribArray(ort); g.vertexAttribPointer(ort, n, g.FLOAT, false, schritt, ab); g.vertexAttribDivisor(ort, je); };
  const eck = g.createBuffer(), rausch = g.createBuffer();
  g.bindBuffer(g.ARRAY_BUFFER, eck); g.bufferData(g.ARRAY_BUFFER, new Float32Array([-1, -1, 1, -1, -1, 1, 1, 1]), g.STATIC_DRAW);
  attr(0, eck, 2, 0, 0, 0);
  g.enable(g.BLEND); g.blendFunc(g.ONE, g.ONE_MINUS_SRC_ALPHA); g.clearColor(0, 0, 0, 0);
  let zahl = 0, stufen = [], paar = "", W = 1, H = 1;
  const groesse = () => {
    const dpr = Math.min(3, devicePixelRatio || 1);
    W = canvas.clientWidth || 1; H = canvas.clientHeight || 1;
    canvas.width = Math.round(W * dpr); canvas.height = Math.round(H * dpr);
    g.viewport(0, 0, canvas.width, canvas.height);
  };
  groesse();
  return {
    groesse,
    get w() { return W; }, get h() { return H; },
    farben(liste) { g.uniform3fv(U.farbe, liste.flat()); },
    bilder(listen) {
      stufen.forEach(s => g.deleteBuffer(s)); paar = "";
      zahl = Math.max(...listen.map(l => l.length));
      const r = zufallAus(5), z = new Float32Array(zahl * 4);
      /* Damit der Schwarm fließt, wird jede Liste räumlich sortiert: Kachel i sitzt in jedem Bild ungefähr an derselben
         Stelle der Reihenfolge. Lagen mit Unterlage müssen in ihrer Zeichenfolge bleiben. */
      const breit = Math.max(...listen.flat().map(k => k[0])) || 1;
      stufen = listen.map((l, nr) => {
        const fest = l.some(k => k[3] === GRUND), s = fest ? l : l.slice().sort((a, b) => Math.floor(a[0] / 34) - Math.floor(b[0] / 34) || a[1] - b[1]), d = new Float32Array(zahl * 6);
        for (let i = 0; i < zahl; i++) {
          // Überzählige Kacheln stecken mit Größe 0 in einer anderen und kommen erst im Flug heraus
          const voll = i < s.length, k = s[voll ? i : Math.floor(r() * s.length)];
          d.set([k[0], k[1], voll ? k[2] : 0, k[4], voll ? k[3] : k[3] || BLASS, k[5]], i * 6);
          if (!nr) z.set([r(), r(), r(), k[0] / breit], i * 4);
        }
        const b = g.createBuffer(); g.bindBuffer(g.ARRAY_BUFFER, b); g.bufferData(g.ARRAY_BUFFER, d, g.STATIC_DRAW); return b;
      });
      g.bindBuffer(g.ARRAY_BUFFER, rausch); g.bufferData(g.ARRAY_BUFFER, z, g.STATIC_DRAW); attr(5, rausch, 4, 0, 0, 1);
    },
    zeichne({stand = 0, ein = 1, zeit = 0, tempo = [], finger = [0, 0, 0]}) {
      const n = stufen.length, k = Math.min(Math.max(0, n - 2), Math.max(0, Math.floor(stand))), m = Math.min(n - 1, k + 1), t = Math.min(1, Math.max(0, stand - k));
      if (paar !== k + ":" + m) { paar = k + ":" + m; attr(1, stufen[k], 4, 24, 0, 1); attr(2, stufen[k], 2, 24, 16, 1); attr(3, stufen[m], 4, 24, 0, 1); attr(4, stufen[m], 2, 24, 16, 1); }
      g.uniform1f(U.t, t); g.uniform1f(U.ein, ein); g.uniform1f(U.zeit, zeit); g.uniform2f(U.feld, W, H);
      g.uniform2f(U.licht, tempo[k] || 0, tempo[m] || 0); g.uniform3f(U.finger, ...finger);
      g.clear(g.COLOR_BUFFER_BIT); g.drawArraysInstanced(g.TRIANGLE_STRIP, 0, 4, zahl);
    },
    ende() { const x = g.getExtension("WEBGL_lose_context"); if (x) x.loseContext(); }
  };
}
window.Kacheln = {bild, neu};
})();
