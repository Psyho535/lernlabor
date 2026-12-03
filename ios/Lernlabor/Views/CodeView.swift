import SwiftUI

/// Programmieren: fünf Sprachen mit Lektionen und Aufgaben.
/// Code ausführen kommt in einem späteren Schritt (JavaScriptCore, SQLite und eine eingebettete Laufzeit für Python).
struct CodeView: View {
    @Environment(AppModell.self) private var modell

    var body: some View {
        BereichsStack { zoom in
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(modell.inhalt.code) { s in
                        NavigationLink(value: Ziel.sprache(s.id)) { SprachInsel(sprache: s) }
                            .buttonStyle(DruckStil())
                            .matchedTransitionSource(id: Ziel.sprache(s.id), in: zoom)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
            .background(Color.grund)
            .navigationTitle("Programmieren")
        }
    }
}

struct SprachAbzeichen: View {
    let sprache: Sprache
    var groesse: CGFloat = 52
    var body: some View {
        Text(Rich.klar(sprache.badge ?? String(sprache.title.prefix(2))))
            .font(.system(size: groesse * 0.34, weight: .heavy, design: .monospaced))
            .foregroundStyle(.white)
            .frame(width: groesse, height: groesse)
            .background(Color(hex: sprache.color ?? "#0a84ff").gradient, in: .rect(cornerRadius: groesse * 0.28, style: .continuous))
    }
}

private struct SprachInsel: View {
    let sprache: Sprache
    var body: some View {
        HStack(spacing: 14) {
            SprachAbzeichen(sprache: sprache)
            VStack(alignment: .leading, spacing: 3) {
                Text(sprache.title).font(.title3.weight(.bold))
                if let sub = sprache.sub { Text(Rich.text(sub)).font(.subheadline).foregroundStyle(.secondary).lineLimit(2).multilineTextAlignment(.leading) }
                Text("\(sprache.lessons.count) Lektionen · \(sprache.tasks.count) Aufgaben").font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
        }
        .insel()
    }
}

struct SpracheView: View {
    @Environment(AppModell.self) private var modell
    let sprachID: String

    var body: some View {
        if let s = modell.inhalt.code.first(where: { $0.id == sprachID }) {
            let farbe = Color(hex: s.color ?? "#0a84ff")
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 8) {
                        SprachAbzeichen(sprache: s, groesse: 56)
                        Text(s.title).font(.largeTitle.weight(.bold))
                        if let why = s.why { Text(Rich.text(why)).foregroundStyle(.secondary) }
                        if let v = s.version { Text(Rich.text(v)).font(.footnote).foregroundStyle(.tertiary) }
                    }
                    .insel(innen: 22)

                    if modell.einstellungen.einfach, let e = s.easy {
                        Hinweis(symbol: "face.smiling", farbe: farbe, text: e)
                    }

                    Text("Lektionen").font(.title3.weight(.bold))
                    VStack(spacing: 0) {
                        ForEach(Array(s.lessons.enumerated()), id: \.element.id) { i, l in
                            NavigationLink(value: Ziel.lektion(s.id, l.id)) {
                                SeitenZeile(nummer: i + 1, titel: l.title, unter: l.sum, fertig: false, farbe: farbe)
                            }
                            .buttonStyle(.plain)
                            if i < s.lessons.count - 1 { Divider().padding(.leading, 62) }
                        }
                    }
                    .insel(innen: 0)

                    Text("Aufgaben").font(.title3.weight(.bold))
                    VStack(spacing: 0) {
                        ForEach(Array(s.tasks.enumerated()), id: \.element.id) { i, a in
                            NavigationLink(value: Ziel.aufgabe(s.id, a.id)) {
                                SeitenZeile(nummer: i + 1, titel: a.title, unter: stufe(a.level), fertig: false, farbe: farbe)
                            }
                            .buttonStyle(.plain)
                            if i < s.tasks.count - 1 { Divider().padding(.leading, 62) }
                        }
                    }
                    .insel(innen: 0)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 30)
            }
            .background(Color.grund)
            .navigationTitle(s.title)
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private func stufe(_ l: Int?) -> String {
        switch l ?? 1 { case 1: "Einstieg"; case 2: "Übung"; default: "Knobelei" }
    }
}

struct LektionView: View {
    @Environment(AppModell.self) private var modell
    let sprachID: String
    let lektionID: String

    var body: some View {
        if let s = modell.inhalt.code.first(where: { $0.id == sprachID }), let l = s.lessons.first(where: { $0.id == lektionID }) {
            let farbe = Color(hex: s.color ?? "#0a84ff")
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 6) {
                        Kicker(text: s.title, farbe: farbe)
                        Text(l.title).font(.largeTitle.weight(.bold))
                        if let sum = l.sum { Text(Rich.text(sum)).foregroundStyle(.secondary) }
                    }
                    .insel(innen: 22)
                    if modell.einstellungen.einfach, let e = l.easy {
                        Hinweis(symbol: "face.smiling", farbe: farbe, text: e)
                    }
                    ForEach(Array((l.sec ?? []).enumerated()), id: \.offset) { _, b in
                        BlockAnsicht(block: Block(p: b.p, h: b.h, table: b.table, list: b.list, tip: b.tip, warn: b.warn, code: b.code, run: b.run, lang: b.lang ?? (b.run != nil ? s.title : nil)), farbe: farbe)
                    }
                    if let src = l.src, !src.isEmpty { QuellenAnsicht(quellen: src) }
                    if let t = l.task, s.tasks.contains(where: { $0.id == t }) {
                        NavigationLink(value: Ziel.aufgabe(s.id, t)) {
                            Label("Passende Aufgabe", systemImage: "hammer").font(.headline).frame(maxWidth: .infinity).padding(.vertical, 14)
                        }
                        .buttonStyle(.glassProminent)
                        .tint(farbe)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 30)
            }
            .background(Color.grund)
            .navigationTitle(l.title)
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

struct CodeAufgabeView: View {
    @Environment(AppModell.self) private var modell
    let sprachID: String
    let aufgabeID: String
    @State private var hinweise = 0
    @State private var loesungZeigen = false

    var body: some View {
        if let s = modell.inhalt.code.first(where: { $0.id == sprachID }), let a = s.tasks.first(where: { $0.id == aufgabeID }) {
            let farbe = Color(hex: s.color ?? "#0a84ff")
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 8) {
                        Kicker(text: s.title, farbe: farbe)
                        Text(a.title).font(.title.weight(.bold))
                        Text(Rich.text(a.text))
                    }
                    .insel(innen: 22)

                    if let start = a.start, !start.isEmpty {
                        Kicker(text: "Startcode")
                        CodeKasten(code: start, sprache: s.title)
                    }

                    Hinweis(symbol: "info.circle", farbe: .secondary, text: "Code ausführen und prüfen gibt es in der iPhone-App noch nicht. Bis dahin helfen Hinweise und die Musterlösung.")

                    if let h = a.hints, !h.isEmpty {
                        ForEach(0..<min(hinweise, h.count), id: \.self) { i in
                            Hinweis(symbol: "lightbulb.fill", farbe: .steigt, text: h[i])
                        }
                        if hinweise < h.count {
                            Button { withAnimation(.smooth) { hinweise += 1 }; modell.haptik(.leicht) } label: {
                                Label(hinweise == 0 ? "Hinweis zeigen" : "Noch ein Hinweis", systemImage: "lightbulb").font(.headline).frame(maxWidth: .infinity).padding(.vertical, 12)
                            }
                            .buttonStyle(.glass)
                        }
                    }

                    if let l = a.solution {
                        Button { withAnimation(.smooth) { loesungZeigen.toggle() }; modell.haptik(.leicht) } label: {
                            Label(loesungZeigen ? "Musterlösung ausblenden" : "Musterlösung zeigen", systemImage: "eye").font(.headline).frame(maxWidth: .infinity).padding(.vertical, 12)
                        }
                        .buttonStyle(.glass)
                        if loesungZeigen {
                            CodeKasten(code: l, sprache: s.title)
                            if let e = a.explain { Text(Rich.text(e)).font(.callout).foregroundStyle(.secondary) }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 30)
            }
            .background(Color.grund)
            .navigationTitle("Aufgabe")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}
