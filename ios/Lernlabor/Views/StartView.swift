import SwiftUI
import Charts

/// Übersicht: als Nächstes, heute, Lernkurve, Woche, Prüfungen. Schwarze Inseln auf hellem Grund.
struct StartView: View {
    @Environment(AppModell.self) private var modell

    var body: some View {
        BereichsStack { zoom in
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text(Date.now.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(Locale(identifier: "de_DE"))).uppercased())
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 4)

                    if let naechstes = modell.alsNaechstes {
                        NavigationLink(value: naechstes.ziel) { AlsNaechstesInsel(modul: naechstes.modul, titel: naechstes.titel) }
                            .buttonStyle(DruckStil())
                    }

                    HeuteInsel()

                    NavigationLink(value: Ziel.lernkurve) { LernkurveInsel() }
                        .buttonStyle(DruckStil())
                        .matchedTransitionSource(id: Ziel.lernkurve, in: zoom)

                    WocheInsel()

                    HStack(spacing: 12) {
                        ForEach(["AP1", "AP2"], id: \.self) { ap in
                            NavigationLink(value: Ziel.pruefung(ap)) { PruefungsInsel(ap: ap) }
                                .buttonStyle(DruckStil())
                                .matchedTransitionSource(id: Ziel.pruefung(ap), in: zoom)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
            .background(Color.grund)
            .navigationTitle("Übersicht")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink(value: Ziel.einstellungen) { Image(systemName: "gearshape") }
                        .accessibilityLabel("Einstellungen")
                }
            }
        }
    }
}

private struct AlsNaechstesInsel: View {
    @Environment(AppModell.self) private var modell
    let modul: Modul
    let titel: String

    var body: some View {
        let farbe = modell.farbe(modul)
        let (g, n) = modell.gelesen(modul)
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 14) {
                ThemenSymbol(symbol: sfSymbol(modul.icon), farbe: farbe, groesse: 52)
                VStack(alignment: .leading, spacing: 3) {
                    Kicker(text: "Als Nächstes", farbe: farbe)
                    Text(modul.title).font(.title3.weight(.bold))
                    Text(titel).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer(minLength: 0)
                Image(systemName: "play.fill")
                    .font(.headline)
                    .frame(width: 44, height: 44)
                    .glassEffect(.regular.tint(farbe).interactive(), in: .circle)
            }
            HStack(spacing: 10) {
                Text("\(g) von \(n) gelesen").font(.footnote).foregroundStyle(.secondary)
                Balken(wert: n > 0 ? Double(g) / Double(n) : 0, farbe: farbe)
                Text("\(modell.fortschrittProzent(modul)) %").font(.footnote.monospacedDigit()).foregroundStyle(.secondary)
            }
        }
        .insel()
    }
}

/// Heute: Kennzahlen wie in einer Kursübersicht, ohne Ringe.
private struct HeuteInsel: View {
    @Environment(AppModell.self) private var modell

    var body: some View {
        let ziel = modell.einstellungen.tagesziel
        let erledigt = modell.heuteErledigt
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Kicker(text: "Heute")
                Spacer()
                if modell.serie > 0 {
                    Label("\(modell.serie) \(modell.serie == 1 ? "Tag" : "Tage") Serie", systemImage: "flame.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.orange)
                }
            }
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Kennzahl(wert: "\(erledigt)", einheit: "/\(ziel)", titel: "Aufgaben")
                Kennzahl(wert: "\(modell.aktiveTage7)", einheit: "/7", titel: "Aktive Tage")
                Kennzahl(wert: "\(modell.gesamtProzent)", einheit: " %", titel: "Gelernt")
            }
            Balken(wert: Double(erledigt) / Double(max(1, ziel)), farbe: erledigt >= ziel ? .steigt : .accentColor)
            NavigationLink(value: Ziel.ueben(.tagesmix)) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Tagesmix").font(.headline)
                        Text(modell.faelligAnzahl > 0 ? "\(modell.faelligAnzahl) fällig" : "Neue Aufgaben").font(.subheadline).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text("Los").font(.headline).padding(.horizontal, 22).padding(.vertical, 10)
                        .glassEffect(.regular.tint(.steigt).interactive(), in: .capsule)
                }
            }
            .buttonStyle(.plain)
        }
        .insel()
    }
}

struct Kennzahl: View {
    let wert: String
    var einheit: String = ""
    let titel: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Text(wert).font(.system(size: 30, weight: .bold, design: .rounded))
                    .contentTransition(.numericText())
                Text(einheit).font(.system(size: 17, weight: .semibold, design: .rounded)).foregroundStyle(.secondary)
            }
            .monospacedDigit()
            Text(titel.uppercased()).font(.caption2.weight(.semibold)).tracking(0.5).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// Lernkurve als kleine Kurse-Insel mit Verlauf der letzten 30 Tage.
private struct LernkurveInsel: View {
    @Environment(AppModell.self) private var modell

    var body: some View {
        let punkte = modell.kurve(tage: 30)
        let plus = (punkte.last?.wert ?? 0) - (punkte.first?.wert ?? 0)
        let farbe: Color = plus > 0 ? .steigt : .secondary
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Lernkurve", systemImage: "chart.line.uptrend.xyaxis").font(.headline)
                Spacer()
                Text("30 Tage").font(.subheadline).foregroundStyle(.secondary)
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
            }
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(modell.fortschritt.xp.punkte).font(.system(size: 34, weight: .bold, design: .rounded)).monospacedDigit()
                    Text("XP gesamt").font(.caption).foregroundStyle(.secondary)
                    Text(plus > 0 ? "▲ +\(plus.punkte) XP" : "Noch keine XP in 30 Tagen")
                        .font(.caption.weight(.semibold)).foregroundStyle(farbe)
                }
                Spacer(minLength: 16)
                Chart(punkte) { p in
                    AreaMark(x: .value("Tag", p.datum), yStart: .value("Basis", punkte.first?.wert ?? 0), yEnd: .value("XP", p.wert))
                        .foregroundStyle(LinearGradient(colors: [farbe.opacity(0.35), farbe.opacity(0)], startPoint: .top, endPoint: .bottom))
                        .interpolationMethod(.monotone)
                    LineMark(x: .value("Tag", p.datum), y: .value("XP", p.wert))
                        .foregroundStyle(farbe)
                        .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round))
                        .interpolationMethod(.monotone)
                }
                .chartXAxis(.hidden)
                .chartYAxis(.hidden)
                .chartYScale(domain: .automatic(includesZero: false))
                .frame(width: 150, height: 64)
                .accessibilityHidden(true)
            }
        }
        .insel()
    }
}

/// Aufgaben pro Wochentag als schlichte Säulen.
private struct WocheInsel: View {
    @Environment(AppModell.self) private var modell

    var body: some View {
        let woche = modell.woche
        let max = Swift.max(modell.einstellungen.tagesziel, woche.map(\.anzahl).max() ?? 0)
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("Diese Woche", systemImage: "calendar").font(.headline)
                Spacer()
                Text("\(woche.map(\.anzahl).reduce(0, +)) Aufgaben").font(.subheadline).foregroundStyle(.secondary)
            }
            HStack(alignment: .bottom, spacing: 10) {
                ForEach(woche) { tag in
                    VStack(spacing: 6) {
                        GeometryReader { g in
                            VStack {
                                Spacer(minLength: 0)
                                RoundedRectangle(cornerRadius: 5, style: .continuous)
                                    .fill(tag.anzahl >= modell.einstellungen.tagesziel ? Color.steigt : (tag.istHeute ? Color.accentColor : Color.white.opacity(0.35)))
                                    .frame(height: Swift.max(4, g.size.height * Double(tag.anzahl) / Double(Swift.max(1, max))))
                            }
                        }
                        .frame(height: 70)
                        Text(tag.name).font(.caption2.weight(tag.istHeute ? .bold : .regular)).foregroundStyle(tag.istHeute ? .primary : .secondary)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(tag.name): \(tag.anzahl) Aufgaben")
                }
            }
        }
        .insel()
    }
}

private struct PruefungsInsel: View {
    let ap: String
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: "graduationcap.fill")
                .font(.title3)
                .foregroundStyle(ap == "AP1" ? .orange : .pink)
            Text(ap).font(.title2.weight(.bold))
            Text("25 Fragen · 30 Min").font(.footnote).foregroundStyle(.secondary)
        }
        .insel()
    }
}
