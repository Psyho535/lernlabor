import SwiftUI
import UIKit

/// Eine Übung im Wiederholsystem: Lernkarte oder Quizfrage.
struct Uebung: Hashable, Identifiable {
    enum Art: Hashable { case karte, frage }
    let art: Art
    let id: String
    let modul: String
    let schicht: Int
}

struct WochenTag: Identifiable {
    let name: String
    let anzahl: Int
    let istHeute: Bool
    var id: String { name }
}

/// Ein Punkt der Lernkurve.
struct KurvenPunkt: Identifiable, Hashable {
    let tag: Int
    let datum: Date
    let wert: Int
    var id: Int { tag }
}

/// Zentrales Modell: Inhalte, Lernstand, Einstellungen und die Lernlogik (Leitner-Karteikasten mit 5 Fächern, XP, Serie).
@MainActor
@Observable
final class AppModell {
    let inhalt: Inhalt
    private(set) var fortschritt: Fortschritt
    var einstellungen: Einstellungen { didSet { einstellungenSpeichern() } }

    let modulNachID: [String: Modul]
    let frageNachID: [String: Frage]
    let karteNachID: [String: Karte]
    let uebungen: [Uebung]

    init() {
        let inhalt = Inhalt.laden()
        self.inhalt = inhalt
        modulNachID = Dictionary(uniqueKeysWithValues: inhalt.modules.map { ($0.id, $0) })
        var fragen: [String: Frage] = [:], karten: [String: Karte] = [:], liste: [Uebung] = []
        for m in inhalt.modules {
            for k in m.cards { karten[k.id] = k; liste.append(Uebung(art: .karte, id: k.id, modul: m.id, schicht: k.L ?? 0)) }
            for f in m.questions { fragen[f.id] = f; liste.append(Uebung(art: .frage, id: f.id, modul: m.id, schicht: f.L ?? 0)) }
        }
        frageNachID = fragen
        karteNachID = karten
        uebungen = liste
        fortschritt = Speicher.laden(Fortschritt.self, datei: "fortschritt.json") ?? Fortschritt()
        einstellungen = Speicher.laden(Einstellungen.self, datei: "einstellungen.json") ?? Einstellungen()
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-testdaten") { fortschritt = Testdaten.fortschritt(fuer: self) }
        #endif
    }

    // MARK: Speichern

    func speichern() {
        fortschritt.updatedAt = Date().timeIntervalSince1970 * 1000
        Speicher.sichern(fortschritt, datei: "fortschritt.json")
    }
    private func einstellungenSpeichern() { Speicher.sichern(einstellungen, datei: "einstellungen.json") }

    func ersetzen(durch neu: Fortschritt) {
        var f = neu
        f.known = f.known.filter { karteNachID[$0] != nil }
        f.wrong = f.wrong.filter { frageNachID[$0] != nil }
        fortschritt = f
        speichern()
    }

    func zuruecksetzen() {
        fortschritt = Fortschritt()
        speichern()
    }

    // MARK: Tage

    /// Tagesnummer nach Ortszeit, gleiche Zählung wie in der Web-App.
    static func heute() -> Int {
        let sek = Date().timeIntervalSince1970 + Double(TimeZone.current.secondsFromGMT())
        return Int((sek / 86_400).rounded(.down))
    }
    var heute: Int { AppModell.heute() }

    static func datum(tag: Int) -> Date {
        let utc = Date(timeIntervalSince1970: Double(tag) * 86_400)
        return utc.addingTimeInterval(Double(-TimeZone.current.secondsFromGMT(for: utc)) + 12 * 3600)
    }

    // MARK: Leitner-Karteikasten

    var faecherTage: [Int] { inhalt.srsDays }

    func istFaellig(_ id: String) -> Bool {
        guard let f = fortschritt.srs[id] else { return false }
        return f.d <= heute
    }
    var faelligAnzahl: Int { uebungen.filter { istFaellig($0.id) }.count }

    /// Richtig: ein Fach weiter. Falsch: zurück in Fach 1.
    func bewerten(_ id: String, richtig: Bool, xp: Int) {
        let alt = fortschritt.srs[id] ?? Fortschritt.Fach(b: 0, d: 0)
        let b = richtig ? min(faecherTage.count - 1, alt.b + 1) : 0
        fortschritt.srs[id] = Fortschritt.Fach(b: b, d: heute + faecherTage[b])
        let modul = karteNachID[id]?.m ?? frageNachID[id]?.m
        tagZaehlen(xp: xp, modul: modul)
    }

    func wiederText(_ id: String, richtig: Bool, gleichNochmal: Bool) -> String {
        if !richtig {
            return gleichNochmal ? "Zurück in Fach 1 von 5. Kommt in dieser Runde gleich noch mal."
                                 : "Zurück in Fach 1 von 5. Kommt beim nächsten Üben wieder dran."
        }
        let f = fortschritt.srs[id]
        let t = (f?.d ?? heute) - heute
        let fach = min(f?.b ?? 0, faecherTage.count - 1) + 1
        let wann: String
        switch t {
        case ...0: wann = "kommt bald wieder"
        case 1: wann = "kommt morgen wieder"
        case 7: wann = "kommt in einer Woche wieder"
        case 30: wann = "kommt in einem Monat wieder"
        default: wann = "kommt in \(t) Tagen wieder"
        }
        return "Fach \(fach) von 5, \(wann)."
    }

    private func tagZaehlen(xp: Int, modul: String?) {
        let d = heute
        if fortschritt.day.d != d { fortschritt.day = Fortschritt.Tag(d: d, n: 0) }
        fortschritt.day.n += 1
        let k = modul ?? "x"
        fortschritt.act[String(d), default: [:]][k, default: 0] += xp
        fortschritt.act = fortschritt.act.filter { (Int($0.key) ?? d) >= d - 400 }
        fortschritt.cnt[String(d)] = fortschritt.day.n
        fortschritt.cnt = fortschritt.cnt.filter { (Int($0.key) ?? d) >= d - 400 }
        if fortschritt.streak.last != d {
            fortschritt.streak = Fortschritt.Serie(n: fortschritt.streak.last == d - 1 ? fortschritt.streak.n + 1 : 1, last: d)
        }
        fortschritt.xp += xp
    }

    func karteGewusst(_ id: String, _ gewusst: Bool) {
        if gewusst { if !fortschritt.known.contains(id) { fortschritt.known.append(id) } }
        else { fortschritt.known.removeAll { $0 == id } }
    }
    func frageMerken(_ id: String, richtig: Bool) {
        if richtig { fortschritt.wrong.removeAll { $0 == id } }
        else if !fortschritt.wrong.contains(id) { fortschritt.wrong.append(id) }
    }

    // MARK: Kennzahlen

    var serie: Int { fortschritt.streak.last >= heute - 1 ? fortschritt.streak.n : 0 }
    var heuteErledigt: Int { fortschritt.day.d == heute ? fortschritt.day.n : 0 }
    var falscheFragen: [Frage] { fortschritt.wrong.compactMap { frageNachID[$0] } }

    /// Anteil der Übungen in höheren Fächern (0 bis 1).
    func festigung(_ liste: [Uebung]) -> Double {
        guard !liste.isEmpty else { return 0 }
        let max = Double(faecherTage.count - 1)
        let summe = liste.reduce(0.0) { $0 + Double(min(fortschritt.srs[$1.id]?.b ?? 0, faecherTage.count - 1)) }
        return summe / (Double(liste.count) * max)
    }
    func festigung(modul id: String) -> Double { festigung(uebungen.filter { $0.modul == id }) }

    func gelesen(_ m: Modul) -> (Int, Int) {
        if m.istOSI { return (inhalt.layers.filter { fortschritt.learned[String($0.n)] == true }.count, inhalt.layers.count) }
        return (m.units.filter { fortschritt.unitsDone["\(m.id).\($0.id)"] == true }.count, m.units.count)
    }

    /// Fortschritt eines Themas: 40 % gelesene Lernseiten, 60 % gefestigte Karten und Fragen.
    func fortschrittProzent(_ m: Modul) -> Int {
        let (g, n) = gelesen(m)
        let lesen = n > 0 ? Double(g) / Double(n) : 0
        return Int(((lesen * 0.4 + festigung(modul: m.id) * 0.6) * 100).rounded())
    }
    var gesamtProzent: Int {
        let mods = inhalt.modules
        guard !mods.isEmpty else { return 0 }
        return Int((Double(mods.reduce(0) { $0 + fortschrittProzent($1) }) / Double(mods.count)).rounded())
    }

    func istGelesen(modul: String, seite: String) -> Bool { fortschritt.unitsDone["\(modul).\(seite)"] == true }
    func setzeGelesen(modul: String, seite: String, _ wert: Bool) {
        fortschritt.unitsDone["\(modul).\(seite)"] = wert ? true : nil
        speichern()
    }
    func istGelernt(schicht n: Int) -> Bool { fortschritt.learned[String(n)] == true }
    func setzeGelernt(schicht n: Int, _ wert: Bool) {
        fortschritt.learned[String(n)] = wert ? true : nil
        speichern()
    }

    /// Nächste ungelesene Lernseite, in der Reihenfolge der Themen.
    var alsNaechstes: (modul: Modul, ziel: Ziel, titel: String)? {
        for m in inhalt.modules {
            if m.istOSI {
                if let s = inhalt.layers.first(where: { !istGelernt(schicht: $0.n) }) {
                    return (m, .schicht(s.n), "Schicht \(s.n): \(s.de)")
                }
            } else if let u = m.units.first(where: { !istGelesen(modul: m.id, seite: $0.id) }) {
                return (m, .lernseite(m.id, u.id), u.title)
            }
        }
        return nil
    }

    // MARK: XP und Lernkurve

    func xp(tag: Int, modul: String? = nil) -> Int {
        guard let a = fortschritt.act[String(tag)] else { return 0 }
        if let modul { return a[modul] ?? 0 }
        return a.values.reduce(0, +)
    }

    var ersterTag: Int? { fortschritt.act.keys.compactMap(Int.init).min() }

    /// Gesamt-XP am Ende jedes Tages der letzten n Tage, rückwärts aus dem heutigen Stand berechnet.
    func kurve(tage n: Int, modul: String? = nil) -> [KurvenPunkt] {
        let h = heute
        var stand = modul == nil ? fortschritt.xp : fortschritt.act.values.reduce(0) { $0 + ($1[modul!] ?? 0) }
        var punkte: [KurvenPunkt] = []
        for t in stride(from: h, to: h - n, by: -1) {
            punkte.append(KurvenPunkt(tag: t, datum: AppModell.datum(tag: t), wert: max(0, stand)))
            stand -= xp(tag: t, modul: modul)
        }
        return punkte.reversed()
    }

    func xpSumme(von: Int, bis: Int, modul: String? = nil) -> Int {
        guard von <= bis else { return 0 }
        return (von...bis).reduce(0) { $0 + xp(tag: $1, modul: modul) }
    }

    /// Aufgaben pro Tag der aktuellen Woche (Montag bis Sonntag).
    var woche: [WochenTag] {
        let h = heute
        let wochentag = (Calendar(identifier: .gregorian).component(.weekday, from: Date()) + 5) % 7 // Montag = 0
        let montag = h - wochentag
        let namen = ["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"]
        return (0..<7).map { i in WochenTag(name: namen[i], anzahl: fortschritt.cnt[String(montag + i)] ?? 0, istHeute: montag + i == h) }
    }
    var aktiveTage7: Int { (0..<7).filter { (fortschritt.cnt[String(heute - $0)] ?? 0) > 0 }.count }

    // MARK: Runden zusammenstellen

    /// Zuerst Fälliges, dann Neues aus den schwächsten Themen (Karte und Frage im Wechsel), sonst das Unsicherste.
    func runde(schicht: Int = 0, modul: String? = nil, groesse: Int? = nil) -> [Uebung] {
        var alle = uebungen.filter { (schicht == 0 || ($0.modul == "osi" && $0.schicht == schicht)) && (modul == nil || $0.modul == modul) }
        let nur: [Uebung]
        switch einstellungen.mix {
        case .gemischt: nur = alle
        case .karten: nur = alle.filter { $0.art == .karte }
        case .fragen: nur = alle.filter { $0.art == .frage }
        }
        if !nur.isEmpty { alle = nur }
        let fach: (Uebung) -> Int = { self.fortschritt.srs[$0.id]?.b ?? 0 }
        let faellig = alle.filter { istFaellig($0.id) }.shuffled().sorted { fach($0) < fach($1) }
        let schwach = Dictionary(uniqueKeysWithValues: inhalt.modules.map { ($0.id, festigung(modul: $0.id)) })
        func neue(_ art: Uebung.Art) -> [Uebung] {
            alle.filter { $0.art == art && fortschritt.srs[$0.id] == nil }.shuffled().sorted { (schwach[$0.modul] ?? 0) < (schwach[$1.modul] ?? 0) }
        }
        var karten = neue(.karte), fragen = neue(.frage), frisch: [Uebung] = []
        while !karten.isEmpty || !fragen.isEmpty {
            if !karten.isEmpty { frisch.append(karten.removeFirst()) }
            if !fragen.isEmpty { frisch.append(fragen.removeFirst()) }
        }
        let rest = alle.filter { fortschritt.srs[$0.id] != nil && !istFaellig($0.id) }.shuffled().sorted { fach($0) < fach($1) }
        return Array((faellig + frisch + rest).prefix(groesse ?? einstellungen.runde))
    }

    /// Themen-Quiz: zuerst Fälliges und Falsches, dann Neues, was lange sitzt, kommt zuletzt.
    func quizFragen(modul: String, anzahl: Int) -> [Uebung] {
        let alle = uebungen.filter { $0.modul == modul && $0.art == .frage }
        let rang: (Uebung) -> Int = { u in
            guard let f = self.fortschritt.srs[u.id] else { return 1 }
            return f.d <= self.heute ? 0 : 2 + f.b
        }
        return Array(alle.shuffled().sorted { rang($0) < rang($1) }.prefix(anzahl)).shuffled()
    }

    func fehlerRunde() -> [Uebung] {
        fortschritt.wrong.shuffled().prefix(max(einstellungen.runde, 10)).compactMap { id in
            frageNachID[id].map { Uebung(art: .frage, id: id, modul: $0.m ?? "", schicht: $0.L ?? 0) }
        }
    }

    func pruefungsFragen(_ ap: String) -> [Frage] {
        let pool = inhalt.modules.flatMap { m in m.questions.filter { m.istOSI || $0.ap == ap || $0.ap == "both" } }
        return Array(pool.shuffled().prefix(25))
    }

    /// Ergebnis einer Runde übernehmen.
    func uebungAbschliessen(_ u: Uebung, richtig: Bool, xp: Int) {
        bewerten(u.id, richtig: richtig, xp: xp)
        if u.art == .karte { karteGewusst(u.id, richtig) } else { frageMerken(u.id, richtig: richtig) }
        speichern()
    }

    // MARK: Haptik

    func haptik(_ art: HaptikArt) {
        guard einstellungen.haptik else { return }
        switch art {
        case .auswahl: UISelectionFeedbackGenerator().selectionChanged()
        case .leicht: UIImpactFeedbackGenerator(style: .light).impactOccurred()
        case .mittel: UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        case .erfolg: UINotificationFeedbackGenerator().notificationOccurred(.success)
        case .fehler: UINotificationFeedbackGenerator().notificationOccurred(.error)
        }
    }

    // MARK: Farben

    func farbe(_ m: Modul) -> Color { Color(hex: m.color ?? "#0a84ff") }
    func farbe(modul id: String) -> Color { modulNachID[id].map(farbe) ?? .accentColor }
}

enum HaptikArt { case auswahl, leicht, mittel, erfolg, fehler }

/// Speichert JSON-Dateien im Programmordner der App.
enum Speicher {
    static func url(_ datei: String) -> URL {
        let ordner = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: ordner, withIntermediateDirectories: true)
        return ordner.appendingPathComponent(datei)
    }
    static func laden<T: Decodable>(_ typ: T.Type, datei: String) -> T? {
        guard let daten = try? Data(contentsOf: url(datei)) else { return nil }
        return try? JSONDecoder().decode(typ, from: daten)
    }
    static func sichern<T: Encodable>(_ wert: T, datei: String) {
        guard let daten = try? JSONEncoder().encode(wert) else { return }
        try? daten.write(to: url(datei), options: .atomic)
    }
}
