import SwiftUI
import Charts

/// Zeiträume wie in der Aktien-App.
enum Spanne: String, CaseIterable, Identifiable {
    case woche = "1W", monat = "1M", quartal = "3M", halbjahr = "6M", jahr = "1J", alles = "Alles"
    var id: String { rawValue }
    var name: String {
        switch self {
        case .woche: "1 Woche"
        case .monat: "1 Monat"
        case .quartal: "3 Monate"
        case .halbjahr: "6 Monate"
        case .jahr: "1 Jahr"
        case .alles: "Seit Beginn"
        }
    }
    func tage(ersterTag: Int?, heute: Int) -> Int {
        switch self {
        case .woche: 7
        case .monat: 30
        case .quartal: 91
        case .halbjahr: 182
        case .jahr: 365
        case .alles: max(7, heute - (ersterTag ?? heute) + 1)
        }
    }
}

/// Lernkurve: Gesamt-XP über die Zeit. Ein Finger zeigt einen Tag, zwei Finger den Unterschied zwischen zwei Tagen.
/// Mit modulID zeigt sie nur die XP eines Themas.
struct LernkurveView: View {
    @Environment(AppModell.self) private var modell
    let modulID: String?
    @State private var spanne: Spanne = .monat
    @State private var auswahl: Date?
    @State private var bereich: ClosedRange<Date>?

    /// Tag unter dem Finger, damit beim Ziehen pro Tag ein Tick kommt.
    private var gewaehlterTag: Int? { auswahl.map { Int($0.timeIntervalSince1970 / 86_400) } }

    var body: some View {
        let n = spanne.tage(ersterTag: modell.ersterTag, heute: modell.heute)
        let punkte = modell.kurve(tage: n, modul: modulID)
        let start = punkte.first?.wert ?? 0, ende = punkte.last?.wert ?? 0
        let plus = ende - start
        let farbe: Color = plus > 0 ? .steigt : (plus < 0 ? .faellt : .secondary)
        let modul = modulID.flatMap { modell.modulNachID[$0] }

        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                kopf(punkte: punkte, plus: plus, start: start, farbe: farbe, modul: modul)

                diagramm(punkte: punkte, farbe: farbe)
                    .frame(height: 260)

                SpannenWahl(auswahl: $spanne)

                kennzahlen(punkte: punkte)

                if modulID == nil { themenListe }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 30)
        }
        .background(Color.grund)
        .navigationTitle(modul?.title ?? "Lernkurve")
        .navigationBarTitleDisplayMode(.inline)
        .sensoryFeedback(.selection, trigger: gewaehlterTag) { _, _ in modell.einstellungen.haptik }
        .sensoryFeedback(.selection, trigger: spanne) { _, _ in modell.einstellungen.haptik }
    }

    // MARK: Kopf mit Wert, Veränderung und Datum (folgt beim Ziehen dem Finger)

    @ViewBuilder
    private func kopf(punkte: [KurvenPunkt], plus: Int, start: Int, farbe: Color, modul: Modul?) -> some View {
        let gewaehlt = auswahl.flatMap { d in punkte.min { abs($0.datum.timeIntervalSince(d)) < abs($1.datum.timeIntervalSince(d)) } }
        let bereichPunkte = bereich.map { r in punkte.filter { r.contains($0.datum) } }
        VStack(alignment: .leading, spacing: 4) {
            Kicker(text: modul == nil ? "XP gesamt" : "XP im Thema")
            if let b = bereichPunkte, let a = b.first, let z = b.last {
                let diff = z.wert - a.wert
                Text("\(diff >= 0 ? "+" : "")\(diff.punkte) XP")
                    .font(.system(size: 40, weight: .bold, design: .rounded)).monospacedDigit()
                    .foregroundStyle(diff > 0 ? Color.steigt : .primary)
                Text("\(a.datum.formatted(.dateTime.day().month(.abbreviated))) bis \(z.datum.formatted(.dateTime.day().month(.abbreviated)))")
                    .font(.subheadline).foregroundStyle(.secondary)
            } else if let g = gewaehlt {
                Text("\(g.wert.punkte) XP")
                    .font(.system(size: 40, weight: .bold, design: .rounded)).monospacedDigit()
                Text(g.datum.formatted(.dateTime.weekday(.wide).day().month(.wide).year()))
                    .font(.subheadline).foregroundStyle(.secondary)
            } else {
                Text("\((punkte.last?.wert ?? 0).punkte) XP")
                    .font(.system(size: 40, weight: .bold, design: .rounded)).monospacedDigit()
                    .contentTransition(.numericText())
                HStack(spacing: 6) {
                    Text(plus > 0 ? "▲ +\(plus.punkte)" : "\(plus.punkte)")
                        .font(.subheadline.weight(.semibold)).foregroundStyle(farbe)
                    if start > 0 {
                        Text("(\(Int((Double(plus) / Double(start) * 100).rounded())) %)").font(.subheadline.weight(.semibold)).foregroundStyle(farbe)
                    }
                    Text(spanne.name).font(.subheadline).foregroundStyle(.secondary)
                }
            }
        }
        .animation(.smooth(duration: 0.25), value: spanne)
        .accessibilityElement(children: .combine)
    }

    // MARK: Diagramm

    private func diagramm(punkte: [KurvenPunkt], farbe: Color) -> some View {
        let basis = punkte.map(\.wert).min() ?? 0
        let gewaehlt = auswahl.flatMap { d in punkte.min { abs($0.datum.timeIntervalSince(d)) < abs($1.datum.timeIntervalSince(d)) } }
        return Chart {
            ForEach(punkte) { p in
                AreaMark(x: .value("Tag", p.datum), yStart: .value("Basis", basis), yEnd: .value("XP", p.wert))
                    .foregroundStyle(LinearGradient(colors: [farbe.opacity(0.28), farbe.opacity(0.0)], startPoint: .top, endPoint: .bottom))
                    .interpolationMethod(.monotone)
                LineMark(x: .value("Tag", p.datum), y: .value("XP", p.wert))
                    .foregroundStyle(farbe)
                    .lineStyle(StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
                    .interpolationMethod(.monotone)
            }
            if let erster = punkte.first {
                RuleMark(y: .value("Start", erster.wert))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [2, 4]))
                    .foregroundStyle(.secondary.opacity(0.5))
            }
            if let r = bereich {
                RectangleMark(xStart: .value("Von", r.lowerBound), xEnd: .value("Bis", r.upperBound))
                    .foregroundStyle(.primary.opacity(0.08))
            }
            if let g = gewaehlt, bereich == nil {
                RuleMark(x: .value("Auswahl", g.datum))
                    .foregroundStyle(.secondary)
                    .lineStyle(StrokeStyle(lineWidth: 1))
                PointMark(x: .value("Auswahl", g.datum), y: .value("XP", g.wert))
                    .foregroundStyle(farbe)
                    .symbolSize(90)
            }
        }
        .chartXSelection(value: $auswahl)
        .chartXSelection(range: $bereich)
        .chartYScale(domain: .automatic(includesZero: false))
        .chartYAxis {
            AxisMarks(position: .trailing, values: .automatic(desiredCount: 3)) { _ in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5)).foregroundStyle(.quaternary)
                AxisValueLabel().foregroundStyle(.secondary)
            }
        }
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 4)) { _ in
                AxisValueLabel(format: .dateTime.day().month(.abbreviated)).foregroundStyle(.secondary)
            }
        }
        .animation(.smooth(duration: 0.45), value: spanne)
        .accessibilityLabel("Lernkurve")
        .accessibilityValue("\(punkte.last?.wert ?? 0) XP")
    }

    // MARK: Kennzahlen unter dem Diagramm, nur aus gespeicherten Daten

    private func kennzahlen(punkte: [KurvenPunkt]) -> some View {
        let h = modell.heute
        let n = punkte.count
        let tageMitXP = punkte.filter { modell.xp(tag: $0.tag, modul: modulID) > 0 }.count
        let summe = modell.xpSumme(von: h - n + 1, bis: h, modul: modulID)
        let dieseWoche = modell.xpSumme(von: h - 6, bis: h, modul: modulID)
        let vorwoche = modell.xpSumme(von: h - 13, bis: h - 7, modul: modulID)
        let veraenderung = vorwoche > 0 ? Int((Double(dieseWoche - vorwoche) / Double(vorwoche) * 100).rounded()) : nil
        let aufgaben = punkte.reduce(0) { $0 + (modell.fortschritt.cnt[String($1.tag)] ?? 0) }
        return VStack(spacing: 0) {
            Zeile(titel: "XP im Zeitraum", wert: summe.punkte)
            Zeile(titel: "Aktive Tage", wert: "\(tageMitXP) von \(n)")
            Zeile(titel: "Ø pro aktivem Tag", wert: tageMitXP > 0 ? "\((summe / tageMitXP).punkte) XP" : "–")
            Zeile(titel: "Diese Woche", wert: "\(dieseWoche.punkte) XP")
            Zeile(titel: "Gegenüber Vorwoche", wert: veraenderung.map { "\($0 >= 0 ? "+" : "")\($0) %" } ?? "–",
                  farbe: veraenderung.map { $0 > 0 ? Color.steigt : ($0 < 0 ? Color.faellt : .primary) } ?? .primary)
            if modulID == nil {
                Zeile(titel: "Aufgaben im Zeitraum", wert: aufgaben.punkte)
                Zeile(titel: "Lernserie", wert: "\(modell.serie) \(modell.serie == 1 ? "Tag" : "Tage")", letzte: true)
            } else if let m = modulID.flatMap({ modell.modulNachID[$0] }) {
                let (g, t) = modell.gelesen(m)
                Zeile(titel: "Lernseiten gelesen", wert: "\(g) von \(t)")
                Zeile(titel: "Fortschritt", wert: "\(modell.fortschrittProzent(m)) %", letzte: true)
            }
        }
        .insel(innen: 0)
    }

    private struct Zeile: View {
        let titel: String
        let wert: String
        var farbe: Color = .primary
        var letzte = false
        var body: some View {
            VStack(spacing: 0) {
                HStack {
                    Text(titel).foregroundStyle(.secondary)
                    Spacer()
                    Text(wert).fontWeight(.semibold).monospacedDigit().foregroundStyle(farbe)
                }
                .font(.subheadline)
                .padding(.horizontal, 18)
                .padding(.vertical, 13)
                if !letzte { Divider().padding(.leading, 18) }
            }
        }
    }

    // MARK: Jedes Thema mit eigener Kurve

    private var themenListe: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Nach Thema").font(.title3.weight(.bold)).padding(.top, 6)
            VStack(spacing: 0) {
                ForEach(modell.inhalt.modules) { m in
                    NavigationLink(value: Ziel.themaKurve(m.id)) { ThemaZeile(modul: m, tage: spanne.tage(ersterTag: modell.ersterTag, heute: modell.heute)) }
                        .buttonStyle(.plain)
                    if m.id != modell.inhalt.modules.last?.id { Divider().padding(.leading, 70) }
                }
            }
            .insel(innen: 0)
        }
    }

    private struct ThemaZeile: View {
        @Environment(AppModell.self) private var modell
        let modul: Modul
        let tage: Int
        var body: some View {
            let punkte = modell.kurve(tage: tage, modul: modul.id)
            let plus = (punkte.last?.wert ?? 0) - (punkte.first?.wert ?? 0)
            let farbe: Color = plus > 0 ? .steigt : .secondary
            HStack(spacing: 12) {
                ThemenSymbol(symbol: sfSymbol(modul.icon), farbe: modell.farbe(modul), groesse: 40)
                VStack(alignment: .leading, spacing: 2) {
                    Text(modul.title).font(.subheadline.weight(.semibold)).lineLimit(1)
                    Text("\(modell.fortschrittProzent(modul)) % gelernt").font(.caption).foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                Chart(punkte) { p in
                    LineMark(x: .value("Tag", p.datum), y: .value("XP", p.wert))
                        .foregroundStyle(farbe)
                        .lineStyle(StrokeStyle(lineWidth: 1.6))
                        .interpolationMethod(.monotone)
                }
                .chartXAxis(.hidden).chartYAxis(.hidden)
                .chartYScale(domain: .automatic(includesZero: false))
                .frame(width: 64, height: 28)
                Text(plus > 0 ? "+\(plus.punkte)" : "0")
                    .font(.footnote.weight(.semibold).monospacedDigit())
                    .foregroundStyle(.white)
                    .frame(minWidth: 58, alignment: .trailing)
                    .padding(.vertical, 5).padding(.horizontal, 8)
                    .background(plus > 0 ? Color.steigt : Color.white.opacity(0.16), in: .rect(cornerRadius: 7, style: .continuous))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .contentShape(.rect)
        }
    }
}

/// Auswahl des Zeitraums. Die gewählte Glasfläche gleitet zwischen den Einträgen (Liquid Glass mit glassEffectID).
struct SpannenWahl: View {
    @Binding var auswahl: Spanne
    @Namespace private var glas

    var body: some View {
        GlassEffectContainer(spacing: 8) {
            HStack(spacing: 2) {
                ForEach(Spanne.allCases) { s in
                    Button {
                        withAnimation(.smooth(duration: 0.4)) { auswahl = s }
                    } label: {
                        Text(s.rawValue)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(auswahl == s ? .primary : .secondary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 9)
                            .modifier(GewaehltGlas(aktiv: auswahl == s, ns: glas))
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(auswahl == s ? .isSelected : [])
                    .accessibilityLabel(s.name)
                }
            }
        }
    }

    private struct GewaehltGlas: ViewModifier {
        let aktiv: Bool
        let ns: Namespace.ID
        func body(content: Content) -> some View {
            if aktiv {
                content
                    .glassEffect(.regular.interactive(), in: .capsule)
                    .glassEffectID("auswahl", in: ns)
            } else {
                content
            }
        }
    }
}
