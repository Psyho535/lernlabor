import SwiftUI

/// Themen: alle Register als schwarze Inseln mit Fortschritt.
struct ThemenView: View {
    @Environment(AppModell.self) private var modell

    var body: some View {
        BereichsStack { zoom in
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 0) {
                        Kennzahl(wert: "\(modell.gesamtProzent)", einheit: " %", titel: "Gelernt")
                        Kennzahl(wert: "\(modell.inhalt.modules.count)", titel: "Themen")
                        Kennzahl(wert: "\(modell.inhalt.modules.reduce(0) { $0 + modell.gelesen($1).1 })", titel: "Lernseiten")
                    }
                    .insel()

                    ForEach(modell.inhalt.modules) { m in
                        NavigationLink(value: Ziel.modul(m.id)) { ModulInsel(modul: m) }
                            .buttonStyle(DruckStil())
                            .matchedTransitionSource(id: Ziel.modul(m.id), in: zoom)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
            .background(Color.grund)
            .navigationTitle("Themen")
        }
    }
}

struct ModulInsel: View {
    @Environment(AppModell.self) private var modell
    let modul: Modul

    var body: some View {
        let farbe = modell.farbe(modul)
        let (g, n) = modell.gelesen(modul)
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 14) {
                ThemenSymbol(symbol: sfSymbol(modul.icon), farbe: farbe, groesse: 56)
                VStack(alignment: .leading, spacing: 3) {
                    if let ap = modul.ap { Kicker(text: ap, farbe: farbe) }
                    Text(modul.title).font(.title3.weight(.bold)).multilineTextAlignment(.leading)
                    if let sub = modul.sub { Text(sub).font(.subheadline).foregroundStyle(.secondary).lineLimit(1) }
                }
                Spacer(minLength: 0)
                HStack(alignment: .firstTextBaseline, spacing: 1) {
                    Text("\(modell.fortschrittProzent(modul))")
                        .font(.system(size: 26, weight: .bold, design: .rounded)).monospacedDigit()
                    Text("%").font(.system(size: 15, weight: .semibold, design: .rounded))
                }
                .foregroundStyle(farbe)
            }
            HStack(spacing: 10) {
                Text("\(g) von \(n) gelesen").font(.footnote).foregroundStyle(.secondary)
                Balken(wert: n > 0 ? Double(g) / Double(n) : 0, farbe: farbe)
                Text("\(modul.cards.count) Karten").font(.footnote).foregroundStyle(.secondary)
            }
        }
        .insel()
    }
}

/// Ein Thema: Kopf, Lernseiten, Üben.
struct ModulView: View {
    @Environment(AppModell.self) private var modell
    let modulID: String

    var body: some View {
        if let m = modell.modulNachID[modulID] {
            let farbe = modell.farbe(m)
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 8) {
                        ThemenSymbol(symbol: sfSymbol(m.icon), farbe: farbe, groesse: 54)
                        if let ap = m.ap { Kicker(text: ap, farbe: farbe) }
                        Text(m.title).font(.largeTitle.weight(.bold))
                        if let exam = m.exam { Text(exam).font(.subheadline).foregroundStyle(.secondary) }
                        HStack(spacing: 0) {
                            Kennzahl(wert: "\(modell.fortschrittProzent(m))", einheit: " %", titel: "Gelernt")
                            Kennzahl(wert: "\(modell.gelesen(m).0)", einheit: "/\(modell.gelesen(m).1)", titel: "Gelesen")
                            Kennzahl(wert: "\(m.cards.count + m.questions.count)", titel: "Übungen")
                        }
                        .padding(.top, 8)
                    }
                    .insel(innen: 22)

                    ueben(m, farbe: farbe)

                    Text("Lernseiten").font(.title3.weight(.bold)).padding(.top, 4)
                    VStack(spacing: 0) {
                        if m.istOSI {
                            ForEach(modell.inhalt.layers) { s in
                                NavigationLink(value: Ziel.schicht(s.n)) {
                                    SeitenZeile(nummer: s.n, titel: s.de, unter: s.en, fertig: modell.istGelernt(schicht: s.n), farbe: farbe)
                                }
                                .buttonStyle(.plain)
                                Divider().padding(.leading, 62)
                            }
                            NavigationLink(value: Ziel.fakten) {
                                SeitenZeile(nummer: nil, titel: "Fakten", unter: "Geschichte und Zahlen zum OSI-Modell", fertig: false, farbe: farbe)
                            }
                            .buttonStyle(.plain)
                        } else {
                            ForEach(Array(m.units.enumerated()), id: \.element.id) { i, u in
                                NavigationLink(value: Ziel.lernseite(m.id, u.id)) {
                                    SeitenZeile(nummer: i + 1, titel: u.title, unter: u.sum, fertig: modell.istGelesen(modul: m.id, seite: u.id), farbe: farbe)
                                }
                                .buttonStyle(.plain)
                                if i < m.units.count - 1 { Divider().padding(.leading, 62) }
                            }
                        }
                    }
                    .insel(innen: 0)

                    NavigationLink(value: Ziel.themaKurve(m.id)) {
                        Label("Lernkurve dieses Themas", systemImage: "chart.line.uptrend.xyaxis")
                            .font(.headline)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .insel()
                    }
                    .buttonStyle(DruckStil())
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 30)
            }
            .background(Color.grund)
            .navigationTitle(m.title)
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private func ueben(_ m: Modul, farbe: Color) -> some View {
        GlassEffectContainer(spacing: 12) {
            HStack(spacing: 12) {
                NavigationLink(value: Ziel.karten(m.id)) {
                    Label("Lernkarten", systemImage: "rectangle.on.rectangle.angled")
                        .font(.headline).frame(maxWidth: .infinity).padding(.vertical, 14)
                }
                .buttonStyle(.glass)
                NavigationLink(value: Ziel.ueben(.modulQuiz(m.id))) {
                    Label("Quiz", systemImage: "checkmark.circle")
                        .font(.headline).frame(maxWidth: .infinity).padding(.vertical, 14)
                }
                .buttonStyle(.glassProminent)
                .tint(farbe)
            }
        }
    }
}

struct SeitenZeile: View {
    let nummer: Int?
    let titel: String
    let unter: String?
    let fertig: Bool
    let farbe: Color

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle().fill(fertig ? farbe : Color.white.opacity(0.12))
                if fertig { Image(systemName: "checkmark").font(.footnote.weight(.bold)).foregroundStyle(.white) }
                else if let nummer { Text("\(nummer)").font(.footnote.weight(.bold)).foregroundStyle(.secondary) }
                else { Image(systemName: "sparkles").font(.footnote).foregroundStyle(.secondary) }
            }
            .frame(width: 32, height: 32)
            VStack(alignment: .leading, spacing: 2) {
                Text(titel).font(.body.weight(.semibold)).multilineTextAlignment(.leading)
                if let unter { Text(Rich.klar(unter)).font(.footnote).foregroundStyle(.secondary).lineLimit(2).multilineTextAlignment(.leading) }
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
        .accessibilityValue(fertig ? "gelesen" : "")
    }
}

/// Eine Lernseite mit allen Abschnitten, Quellen und „Gelesen“.
struct LernseiteView: View {
    @Environment(AppModell.self) private var modell
    let modulID: String
    let seitenID: String

    var body: some View {
        if let m = modell.modulNachID[modulID], let u = m.units.first(where: { $0.id == seitenID }) {
            let farbe = modell.farbe(m)
            let gelesen = modell.istGelesen(modul: m.id, seite: u.id)
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 6) {
                        Kicker(text: m.title, farbe: farbe)
                        Text(u.title).font(.largeTitle.weight(.bold))
                        if let sum = u.sum { Text(Rich.text(sum)).font(.body).foregroundStyle(.secondary) }
                    }
                    .insel(innen: 22)

                    if modell.einstellungen.einfach, let e = modell.inhalt.einfach?.units?["\(m.id).\(u.id)"] {
                        EinfachBox(text: e, farbe: farbe)
                    }

                    ForEach(Array((u.sec ?? []).enumerated()), id: \.offset) { _, b in
                        BlockAnsicht(block: b, farbe: farbe)
                    }

                    if let src = u.src, !src.isEmpty { QuellenAnsicht(quellen: src) }

                    Button {
                        withAnimation(.smooth) { modell.setzeGelesen(modul: m.id, seite: u.id, !gelesen) }
                        modell.haptik(gelesen ? .leicht : .erfolg)
                    } label: {
                        Label(gelesen ? "Gelesen" : "Als gelesen markieren", systemImage: gelesen ? "checkmark.circle.fill" : "circle")
                            .font(.headline).frame(maxWidth: .infinity).padding(.vertical, 14)
                    }
                    .buttonStyle(.glassProminent)
                    .tint(gelesen ? .steigt : farbe)
                    .padding(.top, 6)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 30)
            }
            .background(Color.grund)
            .navigationTitle(u.title)
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

/// Eine OSI-Schicht.
struct SchichtView: View {
    @Environment(AppModell.self) private var modell
    let nummer: Int

    var body: some View {
        if let s = modell.inhalt.layers.first(where: { $0.n == nummer }) {
            let farbe = Color(hex: "#40c8e0")
            let gelernt = modell.istGelernt(schicht: nummer)
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 6) {
                        Kicker(text: "Schicht \(s.n)", farbe: farbe)
                        Text(s.de).font(.largeTitle.weight(.bold))
                        Text(s.en).font(.title3).foregroundStyle(.secondary)
                        if let summary = s.summary { Text(Rich.text(summary)).padding(.top, 6) }
                    }
                    .insel(innen: 22)

                    if modell.einstellungen.einfach, let e = modell.inhalt.einfach?.layers?[String(s.n)] {
                        EinfachBox(text: e, farbe: farbe)
                    }

                    VStack(spacing: 0) {
                        if let pdu = s.pdu { Eigenschaft(titel: "Dateneinheit (PDU)", wert: pdu) }
                        if let addr = s.addr { Eigenschaft(titel: "Adressierung", wert: addr) }
                        if let tcpip = s.tcpip { Eigenschaft(titel: "TCP/IP-Modell", wert: tcpip) }
                        if let alias = s.alias { Eigenschaft(titel: "Auch genannt", wert: alias) }
                    }
                    .insel(innen: 0)

                    if let t = s.tasks { ListenAbschnitt(titel: "Aufgaben", punkte: t) }
                    if let p = s.protocols { ListenAbschnitt(titel: "Protokolle", punkte: p) }
                    if let d = s.devices { ListenAbschnitt(titel: "Geräte", punkte: d) }
                    if let a = s.analogy { BlockAnsicht(block: Block(p: a, h: "Zum Vorstellen", table: nil, list: nil, tip: nil, warn: nil, code: nil, run: nil, lang: nil), farbe: farbe) }
                    if let e = s.example { BlockAnsicht(block: Block(p: e, h: "Beispiel", table: nil, list: nil, tip: nil, warn: nil, code: nil, run: nil, lang: nil), farbe: farbe) }
                    if let f = s.faults { ListenAbschnitt(titel: "Typische Fehler", punkte: f) }
                    if let tip = s.tip { BlockAnsicht(block: Block(p: nil, h: nil, table: nil, list: nil, tip: tip, warn: nil, code: nil, run: nil, lang: nil), farbe: farbe) }

                    GlassEffectContainer(spacing: 12) {
                        HStack(spacing: 12) {
                            Button {
                                withAnimation(.smooth) { modell.setzeGelernt(schicht: s.n, !gelernt) }
                                modell.haptik(gelernt ? .leicht : .erfolg)
                            } label: {
                                Label(gelernt ? "Gelernt" : "Als gelernt markieren", systemImage: gelernt ? "checkmark.circle.fill" : "circle")
                                    .font(.headline).frame(maxWidth: .infinity).padding(.vertical, 14)
                            }
                            .buttonStyle(.glassProminent)
                            .tint(gelernt ? .steigt : farbe)
                            NavigationLink(value: Ziel.ueben(.schicht(s.n))) {
                                Label("Üben", systemImage: "checkmark.circle").font(.headline).padding(.vertical, 14).padding(.horizontal, 8)
                            }
                            .buttonStyle(.glass)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 30)
            }
            .background(Color.grund)
            .navigationTitle("Schicht \(s.n)")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private struct Eigenschaft: View {
        let titel: String
        let wert: String
        var body: some View {
            VStack(alignment: .leading, spacing: 3) {
                Text(titel.uppercased()).font(.caption2.weight(.semibold)).tracking(0.5).foregroundStyle(.secondary)
                Text(Rich.text(wert)).font(.body)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 18).padding(.vertical, 12)
            .overlay(alignment: .bottom) { Divider().padding(.leading, 18) }
        }
    }
}

struct FaktenView: View {
    @Environment(AppModell.self) private var modell
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(Array(modell.inhalt.facts.enumerated()), id: \.offset) { i, f in
                    HStack(alignment: .top, spacing: 12) {
                        Text("\(i + 1)").font(.headline.monospacedDigit()).foregroundStyle(Color(hex: "#40c8e0")).frame(width: 26)
                        Text(Rich.text(f)).font(.body)
                    }
                    .insel()
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 30)
        }
        .background(Color.grund)
        .navigationTitle("Fakten")
    }
}

// MARK: Bausteine für Lernseiten und Lektionen

struct ListenAbschnitt: View {
    let titel: String
    let punkte: [String]
    var body: some View {
        BlockAnsicht(block: Block(p: nil, h: titel, table: nil, list: punkte, tip: nil, warn: nil, code: nil, run: nil, lang: nil), farbe: .accentColor)
    }
}

/// Zeigt einen Abschnitt: Absatz, Überschrift, Tabelle, Liste, Tipp, Warnung oder Code.
struct BlockAnsicht: View {
    let block: Block
    let farbe: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let h = block.h { Text(Rich.text(h)).font(.title3.weight(.bold)) }
            if let p = block.p { Text(Rich.text(p)).font(.body).lineSpacing(3).fixedSize(horizontal: false, vertical: true) }
            if let list = block.list {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(Array(list.enumerated()), id: \.offset) { _, punkt in
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            Circle().fill(farbe).frame(width: 6, height: 6).offset(y: -2)
                            Text(Rich.text(punkt)).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
            if let t = block.table { TabellenAnsicht(tabelle: t) }
            if let tip = block.tip { Hinweis(symbol: "lightbulb.fill", farbe: .steigt, text: tip) }
            if let warn = block.warn { Hinweis(symbol: "exclamationmark.triangle.fill", farbe: .orange, text: warn) }
            if let code = block.code ?? block.run { CodeKasten(code: code, sprache: block.lang) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct Hinweis: View {
    let symbol: String
    let farbe: Color
    let text: String
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol).foregroundStyle(farbe).font(.body)
            Text(Rich.text(text)).font(.callout).fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(farbe.opacity(0.12), in: .rect(cornerRadius: 18, style: .continuous))
    }
}

struct TabellenAnsicht: View {
    let tabelle: Tabelle
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 10) {
                GridRow {
                    ForEach(Array(tabelle.head.enumerated()), id: \.offset) { _, k in
                        Text(Rich.text(k).uppercased()).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    }
                }
                Divider().gridCellUnsizedAxes(.horizontal)
                ForEach(Array(tabelle.rows.enumerated()), id: \.offset) { i, zeile in
                    GridRow {
                        ForEach(Array(zeile.enumerated()), id: \.offset) { j, zelle in
                            Text(Rich.text(zelle))
                                .font(.subheadline.weight(j == 0 ? .semibold : .regular))
                                .frame(maxWidth: 240, alignment: .leading)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    if i < tabelle.rows.count - 1 { Divider().gridCellUnsizedAxes(.horizontal) }
                }
            }
            .padding(18)
        }
        .insel(innen: 0)
    }
}

extension AttributedString {
    func uppercased() -> AttributedString { AttributedString(String(characters).uppercased()) }
}

struct CodeKasten: View {
    let code: String
    var sprache: String?
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let sprache { Text(sprache.uppercased()).font(.caption2.weight(.semibold)).foregroundStyle(.secondary) }
            ScrollView(.horizontal, showsIndicators: false) {
                Text(code)
                    .font(.system(.footnote, design: .monospaced))
                    .textSelection(.enabled)
                    .fixedSize(horizontal: true, vertical: true)
            }
        }
        .insel(innen: 16)
    }
}

struct QuellenAnsicht: View {
    let quellen: [[String]]
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Kicker(text: "Quellen")
            ForEach(Array(quellen.enumerated()), id: \.offset) { _, q in
                if q.count > 1, let url = URL(string: q[1]) {
                    Link(destination: url) {
                        Label(q[0], systemImage: "arrow.up.right.square").font(.subheadline)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// „Einfach erklärt“: kurz gesagt, Vergleich und das Wichtigste.
struct EinfachBox: View {
    let text: EinfachText
    let farbe: Color
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Einfach erklärt", systemImage: "face.smiling").font(.headline).foregroundStyle(farbe)
            if let k = text.k { Text(Rich.text(k)).font(.body.weight(.medium)) }
            if let b = text.b { Text(Rich.text(b)).font(.callout).foregroundStyle(.secondary) }
            if let m = text.m {
                ForEach(Array(m.enumerated()), id: \.offset) { _, punkt in
                    Label { Text(Rich.text(punkt)) } icon: { Image(systemName: "checkmark").foregroundStyle(farbe) }.font(.callout)
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(farbe.opacity(0.12), in: .rect(cornerRadius: 24, style: .continuous))
    }
}
