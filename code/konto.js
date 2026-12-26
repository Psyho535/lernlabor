/*! IT-Lernlabor · © 2026 Alexander S. · Alle Rechte vorbehalten. Nutzung nur nach LICENSE. */
/* Konten: Anmeldung und Lernstand über Supabase, direkt über dessen REST-Schnittstelle und ohne Bibliothek.
   Solange unter DIENST keine Adresse steht, gibt es keine Konten und die App läuft wie bisher nur auf dem Gerät.
   key ist der öffentliche Schlüssel (publishable key), er darf im Quelltext stehen: Wer was lesen und schreiben darf,
   regeln die Regeln in supabase/schema.sql. Der geheime Schlüssel (secret / service_role) gehört niemals hierher.
   mail: erst true, wenn im Projekt ein eigener Mailversand (SMTP) eingerichtet ist. Vorher kämen Mails nicht an. */
(() => {
"use strict";
const DIENST = {url:"", key:"", mail:false};
const SITZ = "itlernlabor.konto", BASIS = "itlernlabor.konto.basis";

const lesen = k => { try { return JSON.parse(localStorage.getItem(k) || "null"); } catch (e) { return null; } };
const legen = (k, v) => { try { if (v == null) localStorage.removeItem(k); else localStorage.setItem(k, JSON.stringify(v)); } catch (e) {} };
/* Fehler tragen eine Art, die App macht daraus einen verständlichen Satz */
const fehler = (art, status = 0) => Object.assign(new Error(art), {art, status});
const ARTEN = {invalid_credentials:"falsch", user_already_exists:"vergeben", email_exists:"vergeben", weak_password:"schwach", same_password:"gleich", email_address_invalid:"mail", validation_failed:"mail",
  email_not_confirmed:"unbestaetigt", over_request_rate_limit:"oft", over_email_send_rate_limit:"oft", signup_disabled:"zu", email_provider_disabled:"zu"};

let sitz = DIENST.url ? lesen(SITZ) : null, laeuft = null;
const merken = d => {
  sitz = {id:d.user.id, mail:d.user.email, zugang:d.access_token, frisch:d.refresh_token, bis:Date.now() + (d.expires_in || 3600) * 1000};
  legen(SITZ, sitz);
};

async function ruf(weg, {art = "GET", inhalt, kopf = {}, zugang, schluss = false} = {}) {
  const halt = new AbortController(), uhr = setTimeout(() => halt.abort(), 15000), text = inhalt === undefined ? undefined : JSON.stringify(inhalt);
  let r, d = null;
  try {
    r = await fetch(DIENST.url + weg, {method:art, body:text, signal:halt.signal, cache:"no-store", keepalive:schluss && (!text || text.length < 60000),
      headers:{apikey:DIENST.key, ...(text ? {"Content-Type":"application/json"} : {}), ...(zugang ? {Authorization:"Bearer " + zugang} : {}), ...kopf}});
    const t = await r.text();
    d = t ? JSON.parse(t) : null;
  } catch (e) { if (!r || r.ok) throw fehler("netz"); }
  finally { clearTimeout(uhr); }
  if (r.ok) return d;
  throw fehler(ARTEN[d && (d.error_code || d.code)] || (r.status === 429 ? "oft" : r.status >= 500 ? "dienst" : "sonst"), r.status);
}
/* Der Zugang gilt nur kurz und wird vorher erneuert. Lehnt der Server das ab, ist die Anmeldung zu Ende */
function erneuern() {
  return laeuft || (laeuft = (async () => {
    const neu = lesen(SITZ);
    if (neu && neu.id === sitz.id && neu.frisch !== sitz.frisch && neu.bis > Date.now() + 60000) { sitz = neu; return; }
    try { merken(await ruf("/auth/v1/token?grant_type=refresh_token", {art:"POST", inhalt:{refresh_token:sitz.frisch}})); }
    catch (e) {
      if (![400, 401, 403].includes(e.status)) throw e;
      sitz = null; legen(SITZ, null);
      if (Konto.beiEnde) Konto.beiEnde();
      throw fehler("abgemeldet");
    }
  })().finally(() => { laeuft = null; }));
}
async function mitZugang(weg, o = {}) {
  if (!sitz) throw fehler("abgemeldet");
  if (sitz.bis < Date.now() + 60000) await erneuern();
  try { return await ruf(weg, {...o, zugang:sitz.zugang}); }
  catch (e) {
    if (e.status !== 401 || !sitz) throw e;
    await erneuern();
    return ruf(weg, {...o, zugang:sitz.zugang});
  }
}
const adresse = m => m.trim().toLowerCase();

const Konto = window.Konto = {
  an:!!DIENST.url, mitMail:DIENST.mail, passwortNeu:false, hinweis:"", beiEnde:null,
  nutzer:() => sitz && {id:sitz.id, mail:sitz.mail},
  async anmelden(mail, passwort) { merken(await ruf("/auth/v1/token?grant_type=password", {art:"POST", inhalt:{email:adresse(mail), password:passwort}})); },
  /* true = angemeldet, false = erst muss die Adresse über den Link in der E-Mail bestätigt werden */
  async erstellen(mail, passwort) {
    const d = await ruf("/auth/v1/signup", {art:"POST", inhalt:{email:adresse(mail), password:passwort}});
    if (!d || !d.access_token) return false;
    merken(d);
    return true;
  },
  vergessen:mail => ruf("/auth/v1/recover?redirect_to=" + encodeURIComponent(location.origin + location.pathname), {art:"POST", inhalt:{email:adresse(mail)}}),
  async neuesPasswort(neu, alt) {
    if (alt !== undefined) await Konto.anmelden(sitz.mail, alt);
    await mitZugang("/auth/v1/user", {art:"PUT", inhalt:{password:neu}});
    Konto.passwortNeu = false;
  },
  async abmelden() {
    const z = sitz && sitz.zugang;
    sitz = null; legen(SITZ, null); legen(BASIS, null);
    if (z) await ruf("/auth/v1/logout?scope=local", {art:"POST", zugang:z}).catch(() => {});
  },
  async loeschen(passwort) {
    await Konto.anmelden(sitz.mail, passwort);
    await mitZugang("/rest/v1/rpc/konto_loeschen", {art:"POST", inhalt:{}});
    sitz = null; legen(SITZ, null); legen(BASIS, null);
  },
  /* Lernstand: Jede Fassung hat eine Nummer. basis ist die, auf der dieses Gerät aufbaut.
     Geschrieben wird nur, wenn im Konto noch genau diese liegt, sonst war ein anderes Gerät schneller */
  basis() { const b = lesen(BASIS); return b && sitz && b.id === sitz.id ? b.nr : null; },
  /* true = der Lernstand auf diesem Gerät gehört zu einem anderen Konto */
  fremd() { const b = lesen(BASIS); return !!(b && sitz && b.id !== sitz.id); },
  gleich(nr) { legen(BASIS, {id:sitz.id, nr, zeit:Date.now()}); },
  zuletzt() { const b = lesen(BASIS); return b ? b.zeit : 0; },
  // Der Zusatz mit der Uhrzeit filtert nichts, er macht die Adresse einmalig, damit nie eine alte Antwort aus einem Zwischenspeicher kommt
  async laden() { const l = await mitZugang(`/rest/v1/lernstand?select=stand,nr&user_id=eq.${sitz.id}&nr=neq.-${Date.now()}`); return l[0] || null; },
  async sichern(stand, nr, basis, schluss) {
    if (basis == null) {
      try { await mitZugang("/rest/v1/lernstand", {art:"POST", inhalt:{user_id:sitz.id, stand, nr}, kopf:{Prefer:"return=minimal"}, schluss}); return true; }
      catch (e) { if (e.status === 409) return false; throw e; }
    }
    const l = await mitZugang(`/rest/v1/lernstand?select=nr&user_id=eq.${sitz.id}&nr=eq.${basis}`, {art:"PATCH", inhalt:{stand, nr}, kopf:{Prefer:"return=representation"}, schluss});
    return l.length > 0;
  }
};

/* Aus einem Link in einer E-Mail: Adresse bestätigt oder neues Passwort gewünscht. Die Angaben stehen hinter dem # */
if (Konto.an && Konto.mitMail && /(^|&)(access_token|error_code)=/.test(location.hash.slice(1))) {
  const w = new URLSearchParams(location.hash.slice(1));
  history.replaceState(null, "", location.pathname + location.search);
  if (w.get("error_code")) Konto.hinweis = "Der Link ist abgelaufen oder wurde schon benutzt. Fordere einen neuen an.";
  else Konto.ausLink = ruf("/auth/v1/user", {zugang:w.get("access_token")}).then(user => {
    merken({user, access_token:w.get("access_token"), refresh_token:w.get("refresh_token"), expires_in:+w.get("expires_in")});
    Konto.passwortNeu = w.get("type") === "recovery";
  }).catch(() => { Konto.hinweis = "Der Link hat nicht funktioniert. Fordere einen neuen an."; });
}
/* In einem anderen Tab an- oder abgemeldet */
addEventListener("storage", e => { if (Konto.an && e.key === SITZ) { const vorher = sitz && sitz.id; sitz = lesen(SITZ); if ((sitz && sitz.id) !== vorher) location.reload(); } });
})();
