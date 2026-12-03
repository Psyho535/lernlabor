#if DEBUG
import Foundation

/// Nur für Bildschirmfotos beim automatischen Bauen (Startargument -testdaten, nur in Debug-Builds).
/// Die echte App startet immer mit dem gespeicherten Lernstand.
@MainActor
enum Testdaten {
    static func fortschritt(fuer modell: AppModell) -> Fortschritt {
        var f = Fortschritt()
        var zufall = FesterZufall(start: 42)
        let h = AppModell.heute()
        var gesamt = 0
        for t in stride(from: h - 120, through: h, by: 1) {
            guard zufall.naechste() % 10 < 7 else { continue }
            var tag: [String: Int] = [:]
            for m in modell.inhalt.modules where zufall.naechste() % 3 == 0 {
                let xp = 10 + Int(zufall.naechste() % 60)
                tag[m.id] = xp
                gesamt += xp
            }
            if !tag.isEmpty {
                f.act[String(t)] = tag
                f.cnt[String(t)] = 4 + Int(zufall.naechste() % 20)
            }
        }
        f.xp = gesamt + 340
        f.streak = .init(n: 6, last: h)
        f.day = .init(d: h, n: f.cnt[String(h)] ?? 7)
        for (i, u) in modell.uebungen.enumerated() where i % 3 == 0 {
            let b = Int(zufall.naechste() % 5)
            f.srs[u.id] = .init(b: b, d: h + modell.inhalt.srsDays[b] - Int(zufall.naechste() % 3))
        }
        for m in modell.inhalt.modules {
            for u in m.units.prefix(m.units.count / 2) { f.unitsDone["\(m.id).\(u.id)"] = true }
        }
        for n in 1...4 { f.learned[String(n)] = true }
        f.wrong = Array(modell.frageNachID.keys.sorted().prefix(7))
        return f
    }
}

struct FesterZufall {
    var zustand: UInt64
    init(start: UInt64) { zustand = start }
    mutating func naechste() -> UInt64 {
        zustand = zustand &* 6364136223846793005 &+ 1442695040888963407
        return zustand >> 33
    }
}
#endif
