import SwiftUI

/// Suche über Lernseiten, OSI-Schichten, Lernkarten, Quizfragen und Code-Lektionen.
struct SucheView: View {
    @Environment(AppModell.self) private var modell
    @State private var text = ""

    struct Treffer: Identifiable {
        let id: String
        let art: String
        let titel: String
        let unter: String
        let symbol: String
        let farbe: Color
        let ziel: Ziel?
    }

    var body: some View {
        BereichsStack { _ in
            List {
                if text.trimmingCharacters(in: .whitespaces).count < 2 {
                    Section {
                        ForEach(modell.inhalt.modules) { m in
                            NavigationLink(value: Ziel.modul(m.id)) {
                                Label { Text(m.title) } icon: { ThemenSymbol(symbol: sfSymbol(m.icon), farbe: modell.farbe(m), groesse: 30) }
                            }
                        }
                    } header: { Text("Themen") }
                } else {
                    let treffer = suchen(text)
                    if treffer.isEmpty {
                        ContentUnavailableView.search(text: text)
                    }
                    ForEach(gruppen(treffer), id: \.self) { art in
                        Section(art) {
                            ForEach(treffer.filter { $0.art == art }.prefix(30)) { t in
                                if let ziel = t.ziel {
                                    NavigationLink(value: ziel) { zeile(t) }
                                } else {
                                    zeile(t)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Suche")
            .searchable(text: $text, prompt: "Themen, Begriffe, Fragen")
        }
    }

    private func zeile(_ t: Treffer) -> some View {
        HStack(spacing: 12) {
            Image(systemName: t.symbol).foregroundStyle(t.farbe).frame(width: 26)
            VStack(alignment: .leading, spacing: 2) {
                Text(t.titel).font(.body.weight(.medium)).lineLimit(2)
                if !t.unter.isEmpty { Text(t.unter).font(.footnote).foregroundStyle(.secondary).lineLimit(2) }
            }
        }
    }

    private func gruppen(_ t: [Treffer]) -> [String] {
        var gesehen: [String] = []
        for x in t where !gesehen.contains(x.art) { gesehen.append(x.art) }
        return gesehen
    }

    private func suchen(_ eingabe: String) -> [Treffer] {
        let q = eingabe.trimmingCharacters(in: .whitespaces)
        func passt(_ s: String?) -> Bool { s.map { Rich.klar($0).localizedStandardContains(q) } ?? false }
        var t: [Treffer] = []
        for m in modell.inhalt.modules {
            let farbe = modell.farbe(m)
            for u in m.units where passt(u.title) || passt(u.sum) || (u.sec ?? []).contains(where: { passt($0.p) || passt($0.h) || passt($0.tip) || ($0.list ?? []).contains(where: passt) }) {
                t.append(Treffer(id: "u.\(m.id).\(u.id)", art: "Lernseiten", titel: u.title, unter: m.title, symbol: "doc.text", farbe: farbe, ziel: .lernseite(m.id, u.id)))
            }
            for k in m.cards where passt(k.f) || passt(k.b) {
                t.append(Treffer(id: "k.\(k.id)", art: "Lernkarten", titel: Rich.klar(k.f), unter: Rich.klar(k.b), symbol: "rectangle.on.rectangle", farbe: farbe, ziel: nil))
            }
            for f in m.questions where passt(f.q) || passt(f.e) {
                t.append(Treffer(id: "f.\(f.id)", art: "Quizfragen", titel: Rich.klar(f.q), unter: "Antwort: \(Rich.klar(f.o.first ?? ""))", symbol: "questionmark.circle", farbe: farbe, ziel: nil))
            }
        }
        for s in modell.inhalt.layers where passt(s.de) || passt(s.en) || passt(s.summary) || (s.protocols ?? []).contains(where: passt) || (s.devices ?? []).contains(where: passt) {
            t.insert(Treffer(id: "s.\(s.n)", art: "OSI-Schichten", titel: "Schicht \(s.n): \(s.de)", unter: s.en, symbol: "square.3.layers.3d", farbe: Color(hex: "#40c8e0"), ziel: .schicht(s.n)), at: 0)
        }
        for l in modell.inhalt.code {
            for lek in l.lessons where passt(lek.title) || passt(lek.sum) {
                t.append(Treffer(id: "l.\(l.id).\(lek.id)", art: "Programmieren", titel: lek.title, unter: l.title, symbol: "chevron.left.forwardslash.chevron.right", farbe: Color(hex: l.color ?? "#0a84ff"), ziel: .lektion(l.id, lek.id)))
            }
        }
        return t
    }
}
