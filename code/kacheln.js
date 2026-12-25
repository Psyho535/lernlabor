/*! IT-Lernlabor · © 2026 Alexander S. · Alle Rechte vorbehalten. Nutzung nur nach LICENSE. */
/* Große flache Blöcke, die Dinge aus der App zeichnen: deine Themen als Ebenen, deine Woche, die Prüfung, Netzpläne.
   Ebenen klappen als Ganzes auf, dazwischen fliegen die Blöcke auseinander und setzen sich neu zusammen.
   Jede Ebene ist eine Platte mit einem Streifen vorn, auf dem ihr Name steht. Flach und ohne Licht, eigenes WebGL2 ohne Bibliothek.
   Kacheln.bild[name](w, h, daten) -> Liste [x, y, größe, farbe, takt, form, ebene] in Bildpunkten, Ursprung oben links
     farbe: Platz in der Palette, 0 ist die Platte einer Ebene
     takt:  0 bis 1 = wann die Welle den Block trifft, -1 = nie, 2 = heute dran, 3 bis 4 = fällt in dieser Reihenfolge herein,
            5 bis 6 = wie 0 bis 1, der Block wird dabei blau (ein Signal läuft durch)
     form:  0 = flach zum Betrachter, 1 = liegt in einer schrägen Ebene
   Kacheln.neu(canvas) -> {bilder(listen), farben(palette), zeichne({stand, ein, zeit, wild, ebenen, fall, finger, boden}), groesse(), ende()} */
(() => {
"use strict";
const GRUND = 0, VOLL = 1, BLASS = 2, MITTEL = 3, HEUTE = 4, FREI = 5;

/* ---------- Bilder ---------- */
const zufallAus = saat => () => { saat = (saat * 16807) % 2147483647; return saat / 2147483647; };
/* Aufbau einer Platte mit Kantenlänge s und n Blöcken je Seite: vorn an beiden Kanten ein Streifen für Name und Prozent */
const platte = (s, n) => { const steg = s * .115, p = (s - steg * 1.35) / n; return {steg, p, o:-s / 2 + steg * .35 + p / 2}; };
/* Zeichen auf einer Platte. b und m = gefüllt, g = Signal, Punkt = leer */
const ZEICHEN = {
  netz:["bb.......bb", "bb.......bb", "..m.....m..", "...m...m...", "....bbb....", "....bbb....", "....bbb....", "...m...m...", "..m.....m..", "bb.......bb", "bb.......bb"],
  sicher:["...mmmmm...", "..mm...mm..", "..m.....m..", "..m.....m..", ".bbbbbbbbb.", ".bbbbbbbbb.", ".bbb...bbb.", ".bbbb.bbbb.", ".bbbb.bbbb.", ".bbbbbbbbb.", ".bbbbbbbbb."],
  admin:["bbbbbbbbbbb", "bg.g...mmmb", "bbbbbbbbbbb", "...........", "bbbbbbbbbbb", "bg.g...mmmb", "bbbbbbbbbbb", "...........", "bbbbbbbbbbb", "bg.g...mmmb", "bbbbbbbbbbb"],
  platz:["bbbbbbbbbbb", "b.........b", "b.mmm.gg..b", "b.........b", "b.mmmmm...b", "b.........b", "bbbbbbbbbbb", "....bbb....", "....bbb....", "..bbbbbbb..", "..........."],
  wiso:["...........", ".........bb", ".........bb", "......bb.bb", "......bb.bb", "...bb.bb.bb", "...bb.bb.bb", "bb.bb.bb.bb", "bb.bb.bb.bb", "bb.bb.bb.bb", "bb.bb.bb.bb"],
  osi:["...........", "...........", ".......bbb.", "......mbbb.", ".....mmbbb.", "....mmmbbb.", "...mmmmbbb.", "..mmmmmbbb.", ".mmmmmmbbb.", "...........", "..........."],
  themen:["...........", "bbb.bbb.bbb", "bbb.bbb.bbb", "bbb.bbb.bbb", "bbb.bbb.bbb", "...........", "bbb.bbb.bbb", "bbb.bbb.bbb", "bbb.bbb.bbb", "bbb.bbb.bbb", "..........."],
  code:["...........", "...........", ".bbbbb....g", ".bbbbb...gg", "....bb..gg.", "....bb.gg..", "....bb.....", "....bb.....", "...........", "...........", "..........."],
  ziel:["...........", ".bbbbbbbbb.", ".b.......b.", ".b.bbbbb.b.", ".b.b...b.b.", ".b.b.g.b.b.", ".b.b...b.b.", ".b.bbbbb.b.", ".b.......b.", ".bbbbbbbbb.", "..........."],
  pruefung:["...........", ".......bb..", ".......bb..", ".......bb..", ".......bb..", ".......bb..", ".......bb..", ".bbbbbbbb..", ".bbbbbbbb..", "...........", "..........."]
};
/* Wann das Signal einen Block trifft: Pakete laufen von der Mitte zu den Geräten, eine Prüfzeile durchs Schloss, Lampen einzeln … */
const SIGNAL = {
  netz:(x, y) => Math.max(Math.abs(x - 5), Math.abs(y - 5)) * .055 + (x > 5 ? .5 : 0) + (y > 5 ? .25 : 0),
  sicher:(x, y, z) => z ? y * .035 : -1,
  admin:(x, y, z) => z === "m" ? (x * .31 + y * .17) % 1 : -1,
  platz:(x, y, z) => z === "m" ? y * .08 + x * .02 : -1,
  wiso:x => x * .03,
  osi:(x, y, z) => z ? y * .07 : -1,
  themen:(x, y, z) => z ? Math.floor(x / 4) * .16 + (y > 5 ? .48 : 0) : -1,
  code:(x, y, z) => z && z !== "g" ? (x < 5 && y < 4 ? x : y + 2) * .05 : -1,
  ziel:(x, y, z) => z ? .5 - Math.max(Math.abs(x - 5), Math.abs(y - 5)) * .1 : -1,
  pruefung:(x, y, z) => z ? (x < 7 ? x : 14 - y) * .04 : -1
};
/* Plätze einer Ebene, hinten zuerst, damit angehobene Blöcke vor ihren Nachbarn liegen. Gezählt wird ab der vorderen Ecke */
const folgen = {};
const folge = n => folgen[n] || (folgen[n] = Array.from({length:n * n}, (_, k) => [Math.floor(k / n), k % n]).sort((a, b) => b[0] + b[1] - a[0] - a[1] || a[0] - b[0]).map((o, k) => [...o, k]).reverse());
const bild = {
  /* Ebenen übereinander, schräg von oben. ebenen = [{voll, heute, betont}], oberste zuerst; n Blöcke je Seite.
     Gefüllt wird von der vorderen Ecke aus, damit man es auch bei verdeckten Ebenen sieht. */
  stapel({x, y, s, luft, n, ebenen}) {
    const l = [], {p, o} = platte(s, n), T = ebenen.length;
    for (let e = T - 1; e >= 0; e--) {
      const cy = y + luft * e, {voll, heute = 0} = ebenen[e];
      l.push([x, cy, s, GRUND, -1, 1, e]);
      folge(n).forEach(([i, j, k]) => {
        const a = o + i * p, b = o + j * p, dran = k >= voll && k < voll + heute;
        l.push([x + (a - b) * .7071, cy + (a + b) * .3536, p * .86, k < voll ? VOLL : dran ? HEUTE : BLASS, dran ? 2 : (e / T * .5 + (i + j) * .018) % 1, 1, e]);
      });
    }
    return Object.assign(l, {fest:true});
  },
  /* Dieselben Ebenen, aufgeklappt zu Tafeln nebeneinander. orte = [[x, y]] je Mitte. Gleiche Reihenfolge wie im Stapel */
  tafeln({orte, s, n, ebenen}) {
    const l = [], {p} = platte(s, n);
    for (let e = ebenen.length - 1; e >= 0; e--) {
      const [x, y] = orte[e], {voll, heute = 0} = ebenen[e];
      l.push([x, y, s, GRUND, -1, 0, e]);
      folge(n).forEach(([i, j, k]) => { l.push([x + (i - (n - 1) / 2) * p, y + (j - (n - 1) / 2) * p, p * .86, k < voll ? VOLL : k < voll + heute ? HEUTE : BLASS, -1, 0, e]); });
    }
    return Object.assign(l, {fest:true});
  },
  /* Kopf eines Themas: ein Zeichen aus Blöcken auf der obersten Platte, darunter leere Platten */
  zeichen({name, x, y, s, luft, ebenen}) {
    const z = ZEICHEN[name], n = z.length, l = [], {p, o} = platte(s, n);
    for (let e = ebenen - 1; e >= 0; e--) {
      const cy = y + luft * e;
      l.push([x, cy, s, GRUND, -1, 1, e]);
      folge(n).forEach(([i, j]) => {
        if (e && i < n - 4 && j < n - 4) return;
        const a = o + i * p, b = o + j * p, c = z[j][i], t = SIGNAL[name](i, j, c === "." ? "" : c);
        l.push([x + (a - b) * .7071, cy + (a + b) * .3536, p * .86, e || c === "." ? BLASS : c === "g" ? HEUTE : VOLL, e || c === "." || t < 0 ? -1 : 5 + t % 1, 1, e]);
      });
    }
    return Object.assign(l, {fest:true});
  },
  /* Deine Woche: eine Kachel je gelöster Aufgabe, blasse Plätze bis zum Tagesziel. rand = Abstand der Spalten wie im Text darunter */
  woche(w, h, {werte, heute, ziel, rand = 0}) {
    const l = [], sp = (w - rand * 2) / 7, hoechst = Math.max(ziel, ...werte);
    const wahl = [1, 2].map(breit => { const je = Math.max(1, Math.ceil(hoechst / breit / 24)), zeilen = Math.ceil(hoechst / je / breit); return {breit, je, p:Math.min(sp / (breit + .3), h / zeilen, 58)}; }).sort((a, b) => b.p * b.breit - a.p * a.breit)[0], {breit, je, p} = wahl;
    for (let t = 0; t < 7; t++) {
      const x0 = rand + sp * (t + .5) - (breit - 1) * p / 2, voll = Math.ceil(werte[t] / je), plaetze = Math.ceil(ziel / je);
      for (let k = 0; k < Math.max(voll, plaetze); k++) l.push([x0 + (k % breit) * p, h - p / 2 - Math.floor(k / breit) * p, p * .86, k < voll ? t === heute ? HEUTE : VOLL : BLASS, -1, 0]);
    }
    return l;
  },
  /* Die Probeprüfung: ein Block je Frage, der blaue ist die Frage, bei der du gerade bist */
  pruefung(w, h, {fragen}) {
    const sp = w > h * 1.4 ? Math.ceil(fragen / 3) : Math.ceil(Math.sqrt(fragen)), ze = Math.ceil(fragen / sp), p = Math.min(w / sp, h / ze, 118);
    return Array.from({length:fragen}, (_, i) => [w / 2 + (i % sp - (sp - 1) / 2) * p, h / 2 + (Math.floor(i / sp) - (ze - 1) / 2) * p, p * .86, i % 7 === 3 || i % 5 === 1 ? MITTEL : FREI, i / fragen, 0]);
  }
};

/* ---------- Zeichnen ---------- */
const VS = `#version 300 es
precision highp float;
layout(location=0) in vec2 ecke;
layout(location=1) in vec4 a; layout(location=2) in vec3 a2;
layout(location=3) in vec4 b; layout(location=4) in vec3 b2;
layout(location=5) in vec4 z;
uniform float t, ein, zeit, wild, fall, breite; uniform vec2 feld, licht; uniform vec3 finger, boden, farbe[6]; uniform vec2 ebenen[8];
out vec2 q; out vec4 f; flat out float halb, rund;
float glatt(float x){ x = clamp(x, 0., 1.); return x*x*x*(x*(6.*x - 15.) + 10.); }
// Weiche Strömung: Nachbarn bekommen fast dieselbe Richtung
vec2 stroemung(vec2 p, float s){
  vec2 k = p*.0105;
  return vec2(sin(k.y*1.7 + 1.9*sin(k.x*.8 + s) + s*1.3) + .5*sin(k.y*3.1 - k.x*1.3 + s*2.1),
              cos(k.x*1.5 + 1.7*sin(k.y*.9 - s) + s*.9) + .5*cos(k.x*2.7 + k.y*1.1 - s*1.7));
}
bool unterlage(float f){ return f < .5; }
float welle(float takt, float tempo){ if (takt > 4.5) takt -= 5.; if (takt < -.5 || takt > 1.5) return 0.; float d = fract(zeit*tempo - takt) / breite; return smoothstep(0., .03, d) * (1. - smoothstep(.05, .13, d)); }
// Wo ein Block in einem Bild sitzt: Ort, Größe, Deckkraft und wie seine Fläche liegt
struct Platz { vec2 ort; float gr, deckt; mat2 lage; };
Platz platz(vec4 p, vec3 q2, float tempo){
  if (q2.y < .5) return Platz(p.xy, p.z, 1., mat2(1.));
  // Ebenen: jede hat ihren eigenen Hub, Blöcke heben sich mit der Welle, was heute dran ist, schwebt
  vec2 e = ebenen[int(q2.z + .5)], ort = p.xy + vec2(0., e.x);
  float deckt = e.y;
  // Nur die oberste Platte hat Platz nach oben. Darunter würden angehobene Blöcke bis auf dünne Striche verschwinden
  ort.y -= p.z * (q2.z < .5 ? .34 : .05) * welle(p.w, tempo);
  if (p.w > 1.5 && p.w < 2.5) ort.y -= p.z * (.16 + .16 * sin(zeit * 2.6));
  if (p.w > 2.5 && p.w < 4.5) { float r = clamp((fall * 1.45 - (p.w - 3.)) / .45, 0., 1.), k = 1. - r; ort.y -= feld.y * .5 * k * k * k + p.z * .5 * sin(3.14159 * clamp((r - .72) / .28, 0., 1.)) ; deckt *= smoothstep(0., .25, r); }
  return Platz(ort, p.z, deckt, mat2(.7071, .3536, -.7071, .3536));
}
void main(){
  bool la = unterlage(a2.x), lb = unterlage(b2.x), lage = la || lb;
  // Fliegen (wild 1): die Bewegung läuft als Welle durch das Bild. Klappen (wild 0): Ebene für Ebene, die oberste zuerst
  float versatz = mix(a2.z / 6., clamp(z.w*.75 + z.x*.25, 0., 1.), wild);
  float u = glatt(t*1.55 - versatz*.55), h = 1. - glatt(ein*1.6 - versatz*.6);
  Platz pa = platz(a, a2, licht.x), pb = platz(b, b2, licht.y);
  float unterwegs = sin(3.14159265*u), weit = unterwegs*unterwegs*wild;
  vec2 ort = mix(pa.ort, pb.ort, u);
  float gr = mix(pa.gr, pb.gr, u);
  vec2 s = stroemung(mix(pa.ort, pb.ort, u*.5), t*1.7 + z.y*.35);
  if (!lage) {
    ort += s * feld * (.15 + .12*z.y) * weit + vec2(0., -1.) * feld.y*.05*weit*(z.z - .5);
    ort += (stroemung(ort, 2.)*feld*.10 + vec2(0., feld.y*.16)) * h;
    // Unterwegs sind alle Blöcke kleiner und sichtbar, auch die, die im ruhenden Bild nicht gebraucht werden
    gr = max(gr * (1. - .45*weit), weit * (5. + 7.*z.y)) * (1. - h);
  }
  // Die Farbe springt je Block, ein Überblenden wäre schmutzig. Wechselt der Boden, springt sie, sobald er unter dem Block liegt
  bool neu = boden.z > 0. ? abs(ort.x - boden.x)/.7071 + abs(ort.y - boden.y)/.3536 < boden.z : u + (z.x - .5)*.24*wild >= .5;
  vec3 c = !neu ? farbe[int(a2.x + .5)] : farbe[int(b2.x + .5)];
  bool vorn = t < .5; float form = vorn ? a2.y : b2.y, schein = (vorn ? welle(a.w, licht.x) : welle(b.w, licht.y)) * (1. - smoothstep(0., .12, unterwegs)) * (1. - h);
  if (form < .5 || (vorn ? a.w : b.w) > 4.5) { if (schein > .5) c = farbe[4]; }
  if (form < .5) gr *= 1. + .16*schein;
  float deckt = mix(pa.deckt, pb.deckt, u);
  // Platten bleiben, solange es auf beiden Seiten eine gibt, sonst verschwinden sie, sobald der neue Boden unter ihnen liegt
  if (lage && !(la && lb)) { gr = vorn ? (la ? a.z : 0.) : (lb ? b.z : 0.); ort = vorn ? pa.ort : pb.ort; c = vorn ? farbe[int(a2.x + .5)] : farbe[int(b2.x + .5)]; deckt = vorn ? 1. - smoothstep(.02, .1, t) : smoothstep(.9, .98, t); }
  // Blöcke weichen dem Finger aus
  vec2 fd = ort - finger.xy; float fl = length(fd);
  if (!lage) ort += fd/(fl + .01) * 20. * finger.z * exp(-fl*fl/2600.);
  float dreh = weit * (s.x*.9 + (z.y - .5)*.8), co = cos(dreh), si = sin(dreh);
  halb = max(gr*.5, .0); rund = lage ? halb*.1 : min(halb*.32, 9.);
  vec2 e = ecke * (halb + 1.);
  q = e;
  e = mat2(co, si, -si, co) * e;
  ort += (pa.lage*(1. - u) + pb.lage*u) * e;
  f = vec4(c, gr < .15 ? 0. : min(1., gr*.9)*deckt);
  gl_Position = vec4(ort.x/feld.x*2. - 1., 1. - ort.y/feld.y*2., 0., 1.);
}`;
const FS = `#version 300 es
precision highp float;
in vec2 q; in vec4 f; flat in float halb, rund; out vec4 o;
void main(){
  float r = rund; vec2 d = abs(q) - (halb - r);
  float s = length(max(d, 0.)) + min(max(d.x, d.y), 0.) - r, w = max(fwidth(s), .0001);
  float a = f.a * (1. - smoothstep(-w*.5, w*.5, s));
  if (a < .004) discard;
  o = vec4(f.rgb*a, a);
}`;

const RUHIG = Array.from({length:8}, () => [0, 1]);
const glatt = x => { x = Math.min(1, Math.max(0, x)); return x * x * x * (x * (6 * x - 15) + 10); };
function neu(canvas) {
  const g = canvas.getContext("webgl2", {alpha:true, antialias:false, premultipliedAlpha:true});
  if (!g) return null;
  const teil = (typ, src) => { const x = g.createShader(typ); g.shaderSource(x, src); g.compileShader(x); if (!g.getShaderParameter(x, g.COMPILE_STATUS)) throw new Error(g.getShaderInfoLog(x)); return x; };
  const p = g.createProgram();
  g.attachShader(p, teil(g.VERTEX_SHADER, VS)); g.attachShader(p, teil(g.FRAGMENT_SHADER, FS)); g.linkProgram(p);
  if (!g.getProgramParameter(p, g.LINK_STATUS)) throw new Error(g.getProgramInfoLog(p));
  g.useProgram(p);
  const U = Object.fromEntries(["t", "ein", "zeit", "wild", "fall", "breite", "feld", "licht", "finger", "farbe", "ebenen", "boden"].map(k => [k, g.getUniformLocation(p, k)]));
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
      // Unterlagen belegen eigene Plätze in der Reihenfolge, die in den anderen Bildern leer bleiben
      const unter = new Set();
      listen.forEach(l => { if (l.fest) l.forEach((k, i) => { if (k[3] === GRUND) unter.add(i); }); });
      zahl = Math.max(...listen.map(l => l.fest ? l.length : l.length + unter.size));
      const r = zufallAus(5), z = new Float32Array(zahl * 4), frei = zahl - unter.size;
      /* Damit der Schwarm fließt, wird jede Liste räumlich sortiert: Block i sitzt in jedem Bild ungefähr an derselben
         Stelle der Reihenfolge. Ebenen behalten ihre Folge, dort steht Block i immer für dieselbe Stelle desselben Themas.
         Hat ein Bild weniger Blöcke, teilen sich mehrere Nachbarn einen Platz und verschmelzen dort. */
      const breit = Math.max(...listen.flat().map(k => k[0])) || 1;
      stufen = listen.map((l, nr) => {
        const s = l.fest ? l : l.slice().sort((a, b) => Math.floor(a[0] / 34) - Math.floor(b[0] / 34) || a[1] - b[1]), d = new Float32Array(zahl * 7);
        let zuletzt = -1, nummer = 0;
        for (let i = 0; i < zahl; i++) {
          if (!nr) z.set([r(), r(), r(), (s[Math.min(i, s.length - 1)][0] || 0) / breit], i * 4);
          if (!l.fest && unter.has(i)) { d.set([0, 0, 0, -1, BLASS, 0, 0], i * 7); continue; }
          const j = l.fest ? Math.min(i, s.length - 1) : Math.min(s.length - 1, Math.floor(nummer++ * s.length / frei)), k = s[j], voll = j !== zuletzt;
          zuletzt = j;
          d.set([k[0], k[1], voll ? k[2] : 0, k[4], k[3], k[5], k[6] || 0], i * 7);
        }
        const b = g.createBuffer(); g.bindBuffer(g.ARRAY_BUFFER, b); g.bufferData(g.ARRAY_BUFFER, d, g.STATIC_DRAW); return b;
      });
      g.bindBuffer(g.ARRAY_BUFFER, rausch); g.bufferData(g.ARRAY_BUFFER, z, g.STATIC_DRAW); attr(5, rausch, 4, 0, 0, 1);
    },
    zeichne({stand = 0, ein = 1, zeit = 0, tempo = [], wild = 1, fall = 1, breite = 1, ebenen = RUHIG, finger = [0, 0, 0], boden = [0, 0, 0]}) {
      const n = stufen.length, k = Math.min(Math.max(0, n - 2), Math.max(0, Math.floor(stand))), m = Math.min(n - 1, k + 1), t = Math.min(1, Math.max(0, stand - k));
      if (paar !== k + ":" + m) { paar = k + ":" + m; attr(1, stufen[k], 4, 28, 0, 1); attr(2, stufen[k], 3, 28, 16, 1); attr(3, stufen[m], 4, 28, 0, 1); attr(4, stufen[m], 3, 28, 16, 1); }
      g.uniform1f(U.t, t); g.uniform1f(U.ein, ein); g.uniform1f(U.zeit, zeit); g.uniform2f(U.feld, W, H);
      g.uniform1f(U.wild, wild); g.uniform1f(U.fall, fall); g.uniform1f(U.breite, breite); g.uniform2fv(U.ebenen, ebenen.flat());
      g.uniform2f(U.licht, tempo[k] || 0, tempo[m] || 0); g.uniform3f(U.finger, ...finger); g.uniform3f(U.boden, ...boden);
      g.clear(g.COLOR_BUFFER_BIT); g.drawArraysInstanced(g.TRIANGLE_STRIP, 0, 4, zahl);
    },
    ende() { const x = g.getExtension("WEBGL_lose_context"); if (x) x.loseContext(); }
  };
}
window.Kacheln = {bild, neu, glatt, platte};
})();
