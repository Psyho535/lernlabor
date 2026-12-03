import Foundation

/// Lernstand. Gleiches Format wie der Export der Web-App, damit sich der Fortschritt übernehmen lässt.
struct Fortschritt: Codable, Equatable {
    struct Fach: Codable, Equatable {
        /// Leitner-Fach 0 bis 4 (angezeigt als Fach 1 bis 5)
        var b: Int
        /// Tag, an dem die Aufgabe wieder fällig ist
        var d: Int
    }
    struct Serie: Codable, Equatable { var n: Int; var last: Int }
    struct Tag: Codable, Equatable { var d: Int; var n: Int }

    var learned: [String: Bool] = [:]
    var quizBest: Int = 0
    var quizRuns: Int = 0
    var quizHist: [Int] = []
    var wrong: [String] = []
    var known: [String] = []
    var sortRounds: Int = 0
    var sortBest: Int?
    var orderBest: Int?
    var srs: [String: Fach] = [:]
    var xp: Int = 0
    var streak = Serie(n: 0, last: 0)
    var day = Tag(d: 0, n: 0)
    /// XP pro Tag und Thema: act["Tag"]["Thema"]
    var act: [String: [String: Int]] = [:]
    /// Aufgaben pro Tag
    var cnt: [String: Int] = [:]
    var unitsDone: [String: Bool] = [:]
    /// Felder aus der Web-App, die die iPhone-App noch nicht nutzt, bleiben beim Import und Export erhalten.
    var mq: JSONWert?
    var code: JSONWert?
    var updatedAt: Double?

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        learned = (try? c.decodeIfPresent([String: Bool].self, forKey: .learned)) ?? [:]
        quizBest = (try? c.decodeIfPresent(Int.self, forKey: .quizBest)) ?? 0
        quizRuns = (try? c.decodeIfPresent(Int.self, forKey: .quizRuns)) ?? 0
        quizHist = (try? c.decodeIfPresent([Int].self, forKey: .quizHist)) ?? []
        wrong = (try? c.decodeIfPresent([String].self, forKey: .wrong)) ?? []
        known = (try? c.decodeIfPresent([String].self, forKey: .known)) ?? []
        sortRounds = (try? c.decodeIfPresent(Int.self, forKey: .sortRounds)) ?? 0
        sortBest = try? c.decodeIfPresent(Int.self, forKey: .sortBest)
        orderBest = try? c.decodeIfPresent(Int.self, forKey: .orderBest)
        srs = (try? c.decodeIfPresent([String: Fach].self, forKey: .srs)) ?? [:]
        xp = (try? c.decodeIfPresent(Int.self, forKey: .xp)) ?? 0
        streak = (try? c.decodeIfPresent(Serie.self, forKey: .streak)) ?? Serie(n: 0, last: 0)
        day = (try? c.decodeIfPresent(Tag.self, forKey: .day)) ?? Tag(d: 0, n: 0)
        act = (try? c.decodeIfPresent([String: [String: Int]].self, forKey: .act)) ?? [:]
        cnt = (try? c.decodeIfPresent([String: Int].self, forKey: .cnt)) ?? [:]
        unitsDone = (try? c.decodeIfPresent([String: Bool].self, forKey: .unitsDone)) ?? [:]
        mq = try? c.decodeIfPresent(JSONWert.self, forKey: .mq)
        code = try? c.decodeIfPresent(JSONWert.self, forKey: .code)
        updatedAt = try? c.decodeIfPresent(Double.self, forKey: .updatedAt)
        // Früher gab es 6 Fächer, jetzt 5: Das alte 6. Fach wird zum 5.
        for (k, f) in srs where f.b > 4 { srs[k]?.b = 4 }
    }
}

/// Beliebiger JSON-Wert, damit unbekannte Felder beim Speichern nicht verloren gehen.
enum JSONWert: Codable, Equatable {
    case null
    case bool(Bool)
    case zahl(Double)
    case text(String)
    case liste([JSONWert])
    case objekt([String: JSONWert])

    init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if c.decodeNil() { self = .null }
        else if let b = try? c.decode(Bool.self) { self = .bool(b) }
        else if let z = try? c.decode(Double.self) { self = .zahl(z) }
        else if let t = try? c.decode(String.self) { self = .text(t) }
        else if let l = try? c.decode([JSONWert].self) { self = .liste(l) }
        else { self = .objekt(try c.decode([String: JSONWert].self)) }
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
        case .null: try c.encodeNil()
        case .bool(let b): try c.encode(b)
        case .zahl(let z): try c.encode(z)
        case .text(let t): try c.encode(t)
        case .liste(let l): try c.encode(l)
        case .objekt(let o): try c.encode(o)
        }
    }
}

/// Einstellungen pro Gerät.
struct Einstellungen: Codable, Equatable {
    enum Erscheinung: String, Codable, CaseIterable, Identifiable {
        case automatisch, hell, dunkel
        var id: String { rawValue }
        var name: String { ["automatisch": "Automatisch", "hell": "Hell", "dunkel": "Dunkel"][rawValue] ?? rawValue }
    }
    enum Mix: String, Codable, CaseIterable, Identifiable {
        case gemischt, karten, fragen
        var id: String { rawValue }
        var name: String { ["gemischt": "Gemischt", "karten": "Nur Lernkarten", "fragen": "Nur Quizfragen"][rawValue] ?? rawValue }
    }

    var erscheinung: Erscheinung = .automatisch
    var tagesziel: Int = 10
    var runde: Int = 10
    var mix: Mix = .gemischt
    var haptik: Bool = true
    var einfach: Bool = false

    init() {}
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        erscheinung = (try? c.decodeIfPresent(Erscheinung.self, forKey: .erscheinung)) ?? .automatisch
        tagesziel = (try? c.decodeIfPresent(Int.self, forKey: .tagesziel)) ?? 10
        runde = (try? c.decodeIfPresent(Int.self, forKey: .runde)) ?? 10
        mix = (try? c.decodeIfPresent(Mix.self, forKey: .mix)) ?? .gemischt
        haptik = (try? c.decodeIfPresent(Bool.self, forKey: .haptik)) ?? true
        einfach = (try? c.decodeIfPresent(Bool.self, forKey: .einfach)) ?? false
    }
}
