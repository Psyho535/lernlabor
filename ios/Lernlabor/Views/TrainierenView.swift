import SwiftUI

/// Trainieren: Tagesmix, Fehler wiederholen, Probeprüfungen und Üben nach Thema.
struct TrainierenView: View {
    @Environment(AppModell.self) private var modell

    var body: some View {
        BereichsStack { zoom in
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    NavigationLink(value: Ziel.ueben(.tagesmix)) {
                        TrainingsInsel(symbol: "shuffle", farbe: .steigt, titel: "Tagesmix",
                                       text: modell.faelligAnzahl > 0 ? "\(modell.faelligAnzahl) Aufgaben sind fällig" : "Fällige und neue Aufgaben aus allen Themen",
                                       wert: modell.faelligAnzahl > 0 ? "\(modell.faelligAnzahl)" : nil)
                    }
                    .buttonStyle(DruckStil())

                    NavigationLink(value: Ziel.ueben(.fehler)) {
                        TrainingsInsel(symbol: "arrow.uturn.backward", farbe: .faellt, titel: "Fehler wiederholen",
                                       text: modell.fortschritt.wrong.isEmpty ? "Gerade keine falschen Antworten" : "Fragen, die du zuletzt falsch hattest",
                                       wert: modell.fortschritt.wrong.isEmpty ? nil : "\(modell.falscheFragen.count)")
                    }
                    .buttonStyle(DruckStil())
                    .disabled(modell.fortschritt.wrong.isEmpty)

                    HStack(spacing: 12) {
                        ForEach(["AP1", "AP2"], id: \.self) { ap in
                            NavigationLink(value: Ziel.pruefung(ap)) {
                                VStack(alignment: .leading, spacing: 10) {
                                    Image(systemName: "graduationcap.fill").font(.title3).foregroundStyle(ap == "AP1" ? .orange : .pink)
                                    Text("Probeprüfung \(ap)").font(.headline).multilineTextAlignment(.leading)
                                    Text("25 Fragen · 30 Min").font(.footnote).foregroundStyle(.secondary)
                                }
                                .insel()
                            }
                            .buttonStyle(DruckStil())
                            .matchedTransitionSource(id: Ziel.pruefung(ap), in: zoom)
                        }
                    }

                    Text("Nach Thema").font(.title3.weight(.bold)).padding(.top, 8)
                    VStack(spacing: 0) {
                        ForEach(modell.inhalt.modules) { m in
                            NavigationLink(value: Ziel.ueben(.modulQuiz(m.id))) {
                                HStack(spacing: 12) {
                                    ThemenSymbol(symbol: sfSymbol(m.icon), farbe: modell.farbe(m), groesse: 40)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(m.title).font(.subheadline.weight(.semibold))
                                        Text("\(m.questions.count) Fragen · \(m.cards.count) Karten").font(.caption).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Text("\(Int((modell.festigung(modul: m.id) * 100).rounded())) %")
                                        .font(.footnote.weight(.semibold).monospacedDigit()).foregroundStyle(.secondary)
                                    Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                                }
                                .padding(.horizontal, 16).padding(.vertical, 12)
                                .contentShape(.rect)
                            }
                            .buttonStyle(.plain)
                            if m.id != modell.inhalt.modules.last?.id { Divider().padding(.leading, 68) }
                        }
                    }
                    .insel(innen: 0)
                    Text("Der Prozentwert zeigt, wie weit die Übungen im Karteikasten nach vorne gewandert sind.")
                        .font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 4)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
            .background(Color.grund)
            .navigationTitle("Trainieren")
        }
    }
}

private struct TrainingsInsel: View {
    let symbol: String
    let farbe: Color
    let titel: String
    let text: String
    let wert: String?

    var body: some View {
        HStack(spacing: 14) {
            ThemenSymbol(symbol: symbol, farbe: farbe, groesse: 50)
            VStack(alignment: .leading, spacing: 3) {
                Text(titel).font(.title3.weight(.bold))
                Text(text).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.leading)
            }
            Spacer(minLength: 0)
            if let wert {
                Text(wert).font(.system(size: 26, weight: .bold, design: .rounded)).monospacedDigit().foregroundStyle(farbe)
            }
        }
        .insel()
    }
}

struct ThemaErgebnis: Identifiable {
    let modul: Modul
    let richtig: Int
    let anzahl: Int
    var id: String { modul.id }
}

/// Probeprüfung unter Prüfungsbedingungen: 25 zufällige Fragen, 30 Minuten, Auswertung erst am Ende.
struct PruefungView: View {
    @Environment(AppModell.self) private var modell
    let ap: String

    enum Phase { case start, laeuft, ergebnis }
    @State private var phase: Phase = .start
    @State private var fragen: [Frage] = []
    @State private var optionen: [[Runde.Option]] = []
    @State private var antworten: [Int: Int] = [:]
    @State private var index = 0
    @State private var ende = Date()
    @State private var abgebenFragen = false

    private var farbe: Color { ap == "AP1" ? .orange : .pink }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                switch phase {
                case .start: startAnsicht
                case .laeuft: frageAnsicht
                case .ergebnis: ergebnisAnsicht
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 30)
        }
        .background(Color.grund)
        .navigationTitle("Probeprüfung \(ap)")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if phase == .laeuft {
                ToolbarItem(placement: .topBarTrailing) {
                    TimelineView(.periodic(from: .now, by: 1)) { kontext in
                        let rest = max(0, Int(ende.timeIntervalSince(kontext.date)))
                        Text("\(rest / 60):\(String(format: "%02d", rest % 60))")
                            .font(.headline.monospacedDigit())
                            .foregroundStyle(rest < 120 ? Color.faellt : .primary)
                            .onChange(of: rest == 0) { _, null in if null { abschliessen() } }
                    }
                }
                ToolbarItem(placement: .topBarLeading) {
                    Button("Abgeben") { abgebenFragen = true }
                }
            }
        }
        .navigationBarBackButtonHidden(phase == .laeuft)
        .confirmationDialog("Prüfung abgeben?", isPresented: $abgebenFragen, titleVisibility: .visible) {
            Button("Abgeben", role: .destructive) { abschliessen() }
            Button("Weiter bearbeiten", role: .cancel) {}
        } message: {
            Text("Nicht beantwortete Fragen zählen als falsch.")
        }
    }

    private var startAnsicht: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 8) {
                Kicker(text: "Unter Prüfungsbedingungen", farbe: farbe)
                Text("Probeprüfung \(ap)").font(.largeTitle.weight(.bold))
                Text("25 zufällige Fragen, 30 Minuten, ohne Hinweise. Die Auswertung kommt erst am Ende.")
                    .foregroundStyle(.secondary)
            }
            .insel(innen: 22)
            Button {
                fragen = modell.pruefungsFragen(ap)
                optionen = fragen.map { f in f.o.enumerated().map { Runde.Option(text: $0.element, richtig: $0.offset == 0) }.shuffled() }
                antworten = [:]
                index = 0
                ende = Date().addingTimeInterval(30 * 60)
                withAnimation(.smooth) { phase = .laeuft }
                modell.haptik(.mittel)
            } label: {
                Text("Prüfung starten").font(.headline).frame(maxWidth: .infinity).padding(.vertical, 14)
            }
            .buttonStyle(.glassProminent)
            .tint(farbe)
        }
    }

    @ViewBuilder private var frageAnsicht: some View {
        if index < fragen.count {
            let f = fragen[index]
            ProgressView(value: Double(index), total: Double(fragen.count)).tint(farbe)
            Kicker(text: "Frage \(index + 1) von \(fragen.count)", farbe: farbe)
            Text(Rich.text(f.q)).font(.title2.weight(.bold)).fixedSize(horizontal: false, vertical: true)
            VStack(spacing: 10) {
                ForEach(Array(optionen[index].enumerated()), id: \.offset) { i, o in
                    Button {
                        antworten[index] = i
                        modell.haptik(.auswahl)
                        withAnimation(.smooth) {
                            if index + 1 < fragen.count { index += 1 } else { abschliessen() }
                        }
                    } label: {
                        HStack(spacing: 14) {
                            Text(["A", "B", "C", "D"][min(i, 3)]).font(.footnote.weight(.bold))
                                .frame(width: 28, height: 28).background(Color.white.opacity(0.12), in: .circle)
                            Text(Rich.text(o.text)).font(.body.weight(.medium)).multilineTextAlignment(.leading)
                            Spacer(minLength: 0)
                        }
                        .insel(innen: 16)
                    }
                    .buttonStyle(DruckStil())
                }
            }
            .id(index)
            .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .opacity))
        }
    }

    private var richtigAnzahl: Int { fragen.indices.filter { i in antworten[i].map { optionen[i][$0].richtig } ?? false }.count }

    @ViewBuilder private var ergebnisAnsicht: some View {
        let p = fragen.isEmpty ? 0 : Int((Double(richtigAnzahl) / Double(fragen.count) * 100).rounded())
        VStack(alignment: .leading, spacing: 10) {
            Kicker(text: "Probeprüfung \(ap)", farbe: farbe)
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text("\(p)").font(.system(size: 56, weight: .bold, design: .rounded)).monospacedDigit()
                Text("%").font(.system(size: 26, weight: .bold, design: .rounded)).foregroundStyle(.secondary)
            }
            Text("\(richtigAnzahl) von \(fragen.count) richtig").font(.headline)
            Label(p >= 50 ? "Bestanden nach der 50-%-Grenze" : "Noch unter der 50-%-Grenze",
                  systemImage: p >= 50 ? "checkmark.seal.fill" : "xmark.seal")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(p >= 50 ? Color.steigt : .orange)
        }
        .insel(innen: 22)

        let nachThema = modell.inhalt.modules.compactMap { m -> ThemaErgebnis? in
            let idx = fragen.indices.filter { fragen[$0].m == m.id }
            guard !idx.isEmpty else { return nil }
            return ThemaErgebnis(modul: m, richtig: idx.filter { i in antworten[i].map { optionen[i][$0].richtig } ?? false }.count, anzahl: idx.count)
        }
        VStack(spacing: 0) {
            ForEach(nachThema) { t in
                HStack {
                    Text(t.modul.title).font(.subheadline.weight(.semibold))
                    Spacer()
                    Text("\(t.richtig) von \(t.anzahl)").font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
                }
                .padding(.horizontal, 18).padding(.vertical, 12)
                if t.id != nachThema.last?.id { Divider().padding(.leading, 18) }
            }
        }
        .insel(innen: 0)

        let falsch = fragen.indices.filter { i in !(antworten[i].map { optionen[i][$0].richtig } ?? false) }
        if !falsch.isEmpty {
            Text("Zum Nacharbeiten").font(.title3.weight(.bold)).padding(.top, 6)
            ForEach(falsch, id: \.self) { i in
                let f = fragen[i]
                VStack(alignment: .leading, spacing: 8) {
                    Text(Rich.text(f.q)).font(.subheadline.weight(.semibold))
                    if let a = antworten[i] { Label { Text(Rich.text(optionen[i][a].text)) } icon: { Image(systemName: "xmark").foregroundStyle(Color.faellt) }.font(.footnote) }
                    Label { Text(Rich.text(f.o[0])) } icon: { Image(systemName: "checkmark").foregroundStyle(Color.steigt) }.font(.footnote)
                    Text(Rich.text(f.e)).font(.footnote).foregroundStyle(.secondary)
                }
                .insel()
            }
        }

        Button {
            withAnimation(.smooth) { phase = .start }
        } label: {
            Text("Neue Probeprüfung").font(.headline).frame(maxWidth: .infinity).padding(.vertical, 14)
        }
        .buttonStyle(.glassProminent)
        .tint(farbe)
    }

    private func abschliessen() {
        guard phase == .laeuft else { return }
        for (i, f) in fragen.enumerated() {
            let richtig = antworten[i].map { optionen[i][$0].richtig } ?? false
            modell.bewerten(f.id, richtig: richtig, xp: richtig ? 10 : 1)
            modell.frageMerken(f.id, richtig: richtig)
        }
        modell.speichern()
        let p = fragen.isEmpty ? 0 : Double(richtigAnzahl) / Double(fragen.count)
        modell.haptik(p >= 0.5 ? .erfolg : .mittel)
        withAnimation(.smooth) { phase = .ergebnis }
    }
}
