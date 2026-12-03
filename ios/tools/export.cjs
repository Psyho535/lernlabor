// Exportiert alle Inhalte der Web-App (Themen, Lernseiten, Karten, Fragen, OSI-Daten, Code-Lektionen) als JSON für die iPhone-App.
// Lädt die echte index.html in Chrome ohne Fenster, damit genau dieselben Daten entstehen wie in der Web-App.
// Aufruf: node export.cjs <lernlabor-ordner> <ziel.json>
const fs = require("fs"), path = require("path"), cp = require("child_process");
const app = path.resolve(process.argv[2]), out = path.resolve(process.argv[3]);
const NL = String.fromCharCode(10), CR = String.fromCharCode(13);
let html = fs.readFileSync(path.join(app, "index.html"), "utf8").split(CR + NL).join(NL);

// Der Hauptteil der App steckt in einer Funktion. Der Zugriff auf die Daten wird dort hinein gesetzt.
const ANKER = "else boot((hot && hot.data) || {});" + NL + "})();";
const inject = `else boot((hot && hot.data) || {});
window.__LL_DATA = () => {
  const pick = (o, keys) => Object.fromEntries(keys.filter(k => o[k] !== undefined).map(k => [k, o[k]]));
  return {
    version: 1,
    modules: MODS.map(m => ({...pick(m, ["id","title","sub","icon","color","ap","exam","drills","osi"]),
      units: m.units.map(u => pick(u, ["id","title","sum","sec","src","ap"])),
      cards: m.cards.map(c => pick(c, ["id","tag","L","f","b","m"])),
      questions: m.questions.map(q => pick(q, ["id","u","ap","L","q","o","e","m","tag"]))})),
    layers: LAYERS, extras: EXTRAS, encap: ENCAP, facts: FACTS, mnemo: MNEMO, sortPool: SORT_POOL, tagLabel: TAG_LABEL,
    einfach: window.LERN_EINFACH || null, osiSrc: window.LERN_OSI_SRC || null,
    code: CODE, srsDays: SRS_DAYS
  };
};
})();`;
const dump = `<script>
try {
  const data = window.__LL_DATA();
  document.body.innerHTML = "";
  const t = document.createElement("textarea"); t.id = "dump"; t.textContent = JSON.stringify(data); document.body.append(t);
} catch (e) { document.body.innerHTML = "<textarea id=dump>FEHLER " + e + "</textarea>"; }
</script>`;
if (html.split(ANKER).length !== 2) throw new Error("Anker fehlt");
html = html.replace(ANKER, inject);
const ende = html.lastIndexOf("</body>");
html = html.slice(0, ende) + dump + html.slice(ende);
const tmp = path.join(app, "_export.html");
fs.writeFileSync(tmp, html);
try {
  const chrome = "C:/Program Files/Google/Chrome/Application/chrome.exe";
  const url = "file:///" + tmp.split(path.sep).join("/");
  const dom = cp.execFileSync(chrome, ["--headless=new", "--disable-gpu", "--allow-file-access-from-files", "--virtual-time-budget=4000", "--dump-dom", url], {maxBuffer: 1 << 28, stdio: ["ignore", "pipe", "ignore"]}).toString();
  const m = dom.match(/<textarea id="dump">([\s\S]*?)<\/textarea>/);
  if (!m) throw new Error("kein Dump gefunden");
  const txt = m[1].replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&quot;/g, '"').replace(/&#39;/g, "'").replace(/&amp;/g, "&");
  if (txt.startsWith("FEHLER")) throw new Error(txt);
  const data = JSON.parse(txt);
  fs.mkdirSync(path.dirname(out), {recursive: true});
  fs.writeFileSync(out, JSON.stringify(data));
  const sum = k => data.modules.reduce((a, m) => a + m[k].length, 0);
  console.log("ok", data.modules.length, "Themen,", sum("units"), "Lernseiten,", sum("cards"), "Karten,", sum("questions"), "Fragen,", data.code.length, "Sprachen,", (fs.statSync(out).size / 1024).toFixed(0), "KB");
} finally { fs.unlinkSync(tmp); }
