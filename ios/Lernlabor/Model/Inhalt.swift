import Foundation

/// Alle Lerninhalte. Sie stammen 1:1 aus der Web-App (Export mit `ios/tools/export.cjs` nach `inhalt.json`).
struct Inhalt: Decodable {
    let modules: [Modul]
    let layers: [Schicht]
    let facts: [String]
    let code: [Sprache]
    let einfach: Einfach?
    let srsDays: [Int]

    static func laden() -> Inhalt {
        guard let url = Bundle.main.url(forResource: "inhalt", withExtension: "json"),
              let daten = try? Data(contentsOf: url) else {
            fatalError("inhalt.json fehlt im App-Paket")
        }
        do {
            return try JSONDecoder().decode(Inhalt.self, from: daten)
        } catch {
            fatalError("inhalt.json lässt sich nicht lesen: \(error)")
        }
    }
}

/// Ein Thema (Register), zum Beispiel Netzwerke.
struct Modul: Decodable, Identifiable, Hashable {
    let id: String
    let title: String
    let sub: String?
    let icon: String?
    let color: String?
    let ap: String?
    let exam: String?
    let osi: Bool?
    let drills: [String]?
    let units: [Lernseite]
    let cards: [Karte]
    let questions: [Frage]

    var istOSI: Bool { osi == true }
    static func == (a: Modul, b: Modul) -> Bool { a.id == b.id }
    func hash(into h: inout Hasher) { h.combine(id) }
}

/// Eine Lernseite eines Themas.
struct Lernseite: Decodable, Identifiable, Hashable {
    let id: String
    let title: String
    let sum: String?
    let sec: [Block]?
    let src: [[String]]?

    static func == (a: Lernseite, b: Lernseite) -> Bool { a.id == b.id }
    func hash(into h: inout Hasher) { h.combine(id) }
}

/// Ein Abschnitt auf einer Lernseite oder in einer Code-Lektion.
struct Block: Decodable, Hashable {
    let p: String?
    let h: String?
    let table: Tabelle?
    let list: [String]?
    let tip: String?
    let warn: String?
    let code: String?
    let run: String?
    let lang: String?
}

struct Tabelle: Decodable, Hashable {
    let head: [String]
    let rows: [[String]]
}

/// Eine Lernkarte: Vorderseite f, Rückseite b.
struct Karte: Decodable, Identifiable, Hashable {
    let id: String
    let tag: String?
    let L: Int?
    let f: String
    let b: String
    let m: String?
}

/// Eine Quizfrage. Die erste Option ist immer die richtige.
struct Frage: Decodable, Identifiable, Hashable {
    let id: String
    let u: String?
    let ap: String?
    let L: Int?
    let q: String
    let o: [String]
    let e: String
    let m: String?
}

/// Eine Schicht des OSI-Modells.
struct Schicht: Decodable, Identifiable, Hashable {
    let n: Int
    let de: String
    let en: String
    let alias: String?
    let pdu: String?
    let pduS: String?
    let addr: String?
    let tcpip: String?
    let summary: String?
    let tasks: [String]?
    let protocols: [String]?
    let devices: [String]?
    let analogy: String?
    let example: String?
    let faults: [String]?
    let tip: String?
    var id: Int { n }
}

/// Eine Programmiersprache im Code-Bereich.
struct Sprache: Decodable, Identifiable, Hashable {
    let id: String
    let title: String
    let badge: String?
    let color: String?
    let sub: String?
    let version: String?
    let why: String?
    let easy: String?
    let lessons: [Lektion]
    let tasks: [CodeAufgabe]

    static func == (a: Sprache, b: Sprache) -> Bool { a.id == b.id }
    func hash(into h: inout Hasher) { h.combine(id) }
}

struct Lektion: Decodable, Identifiable, Hashable {
    let id: String
    let title: String
    let sum: String?
    let task: String?
    let easy: String?
    let sec: [Block]?
    let src: [[String]]?

    static func == (a: Lektion, b: Lektion) -> Bool { a.id == b.id }
    func hash(into h: inout Hasher) { h.combine(id) }
}

struct CodeAufgabe: Decodable, Identifiable, Hashable {
    let id: String
    let level: Int?
    let lesson: String?
    let title: String
    let text: String
    let start: String?
    let hints: [String]?
    let solution: String?
    let explain: String?

    static func == (a: CodeAufgabe, b: CodeAufgabe) -> Bool { a.id == b.id }
    func hash(into h: inout Hasher) { h.combine(id) }
}

/// Einfache Erklärungen für den Schalter „Einfach erklärt“.
struct Einfach: Decodable {
    let units: [String: EinfachText]?
    let layers: [String: EinfachText]?
}

struct EinfachText: Decodable {
    let k: String?
    let b: String?
    let m: [String]?
    let w: [[String]]?
}
