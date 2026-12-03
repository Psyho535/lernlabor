import SwiftUI

/// Eine Runde: Tagesmix, Themen-Quiz, Fehler wiederholen oder eine OSI-Schicht üben.
/// Falsches kommt in der Runde ein paar Aufgaben später wieder, bis es sitzt (höchstens 3 Wiederholungen).
@MainActor
@Observable
final class Runde {
    struct Eintrag: Identifiable, Hashable {
        let uebung: Uebung
        let optionen: [Option]
        let wiederholung: Bool
        let nr: Int
        var id: Int { nr }
    }
    struct Option: Hashable { let text: String; let richtig: Bool }

    var liste: [Eintrag] = []
    var index = 0
    var gewaehlt: Int?
    var umgedreht = false
    var fertig = false
    var xp = 0
    var serie = 0
    var besteSerie = 0
    var ersteVersuche = 0
    var ersteRichtig = 0
    private var versuche: [String: Int] = [:]
    private var zaehler = 0

    init(uebungen: [Uebung], modell: AppModell) {
        liste = uebungen.map { eintrag($0, modell: modell, wiederholung: false) }
    }

    var aktuell: Eintrag? { index < liste.count ? liste[index] : nil }

    private func eintrag(_ u: Uebung, modell: AppModell, wiederholung: Bool) -> Eintrag {
        zaehler += 1
        var optionen: [Option] = []
        if u.art == .frage, let f = modell.frageNachID[u.id] {
            optionen = f.o.enumerated().map { Option(text: $0.element, richtig: $0.offset == 0) }
            let zahlen = optionen.allSatisfy { $0.text.first?.isNumber == true }
            optionen = zahlen ? optionen.sorted { $0.text.localizedStandardCompare($1.text) == .orderedAscending } : optionen.shuffled()
        }
        return Eintrag(uebung: u, optionen: optionen, wiederholung: wiederholung, nr: zaehler)
    }

    /// Antwort werten, XP vergeben und Falsches erneut einreihen.
    func werten(richtig: Bool, modell: AppModell) {
        guard let e = aktuell else { return }
        if !e.wiederholung { ersteVersuche += 1; if richtig { ersteRichtig += 1 } }
        serie = richtig ? serie + 1 : 0
        besteSerie = max(besteSerie, serie)
        let basis = e.uebung.art == .frage ? 10 : 5
        let punkte = richtig ? basis + min(10, max(0, serie - 1) * 2) : 1
        xp += punkte
        modell.uebungAbschliessen(e.uebung, richtig: richtig, xp: punkte)
        let v = versuche[e.uebung.id] ?? 0
        if !richtig && v < 3 {
            versuche[e.uebung.id] = v + 1
            liste.insert(eintrag(e.uebung, modell: modell, wiederholung: true), at: min(liste.count, index + 3))
        }
    }

    var kommtGleichNochmal: Bool {
        guard let e = aktuell else { return false }
        return liste[(index + 1)...].contains { $0.uebung.id == e.uebung.id }
    }

    func weiter() {
        index += 1
        gewaehlt = nil
        umgedreht = false
        if index >= liste.count { fertig = true }
    }
}

struct UebenView: View {
    @Environment(AppModell.self) private var modell
    @Environment(\.dismiss) private var dismiss
    let art: UebenArt
    @State private var runde: Runde?

    var body: some View {
        Group {
            if let runde {
                if runde.liste.isEmpty {
                    ContentUnavailableView("Nichts zu üben", systemImage: "checkmark.seal", description: Text("Hier gibt es gerade keine Aufgaben."))
                } else if runde.fertig {
                    RundenErgebnis(runde: runde, nochmal: neueRunde)
                } else if let e = runde.aktuell {
                    AufgabeAnsicht(runde: runde, eintrag: e)
                        .id(e.id)
                        .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .move(edge: .leading).combined(with: .opacity)))
                }
            } else {
                ProgressView()
            }
        }
        .animation(.smooth(duration: 0.4), value: runde?.index)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.grund)
        .navigationTitle(titel)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let runde, !runde.fertig, !runde.liste.isEmpty {
                ToolbarItem(placement: .principal) {
                    Text("\(min(runde.index + 1, runde.liste.count)) von \(runde.liste.count)").font(.headline.monospacedDigit())
                }
            }
        }
        .onAppear { if runde == nil { neueRunde() } }
    }

    private var titel: String {
        switch art {
        case .tagesmix: "Tagesmix"
        case .modulQuiz(let m): modell.modulNachID[m]?.title ?? "Quiz"
        case .fehler: "Fehler wiederholen"
        case .schicht(let n): "Schicht \(n)"
        }
    }

    private func neueRunde() {
        let liste: [Uebung]
        switch art {
        case .tagesmix: liste = modell.runde()
        case .modulQuiz(let m): liste = modell.quizFragen(modul: m, anzahl: 10)
        case .fehler: liste = modell.fehlerRunde()
        case .schicht(let n): liste = modell.runde(schicht: n)
        }
        runde = Runde(uebungen: liste, modell: modell)
        modell.haptik(.mittel)
    }
}

/// Eine Aufgabe: Lernkarte zum Umdrehen oder Quizfrage mit vier Antworten.
private struct AufgabeAnsicht: View {
    @Environment(AppModell.self) private var modell
    @Bindable var runde: Runde
    let eintrag: Runde.Eintrag

    var body: some View {
        let farbe = modell.farbe(modul: eintrag.uebung.modul)
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ProgressView(value: Double(runde.index), total: Double(max(1, runde.liste.count)))
                    .tint(farbe)
                HStack {
                    Kicker(text: herkunft + (eintrag.wiederholung ? " · noch ein Versuch" : ""), farbe: farbe)
                    Spacer()
                    if runde.serie >= 2 {
                        Label("\(runde.serie)er-Serie", systemImage: "flame.fill").font(.caption.weight(.semibold)).foregroundStyle(.orange)
                    }
                }
                if eintrag.uebung.art == .karte { karte(farbe: farbe) } else { frage(farbe: farbe) }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 30)
        }
    }

    private var herkunft: String {
        let m = modell.modulNachID[eintrag.uebung.modul]
        if eintrag.uebung.modul == "osi", eintrag.uebung.schicht > 0 { return "OSI-Modell · Schicht \(eintrag.uebung.schicht)" }
        if let f = modell.frageNachID[eintrag.uebung.id], let u = f.u, let seite = m?.units.first(where: { $0.id == u }) {
            return "\(m?.title ?? "") · \(seite.title)"
        }
        return m?.title ?? ""
    }

    // MARK: Lernkarte

    @ViewBuilder private func karte(farbe: Color) -> some View {
        if let k = modell.karteNachID[eintrag.uebung.id] {
            ZStack {
                kartenSeite(text: k.f, hinweis: "Tippen zum Umdrehen", gross: true)
                    .opacity(runde.umgedreht ? 0 : 1)
                kartenSeite(text: k.b, hinweis: nil, gross: false)
                    .rotation3DEffect(.degrees(180), axis: (x: 0, y: 1, z: 0))
                    .opacity(runde.umgedreht ? 1 : 0)
            }
            .rotation3DEffect(.degrees(runde.umgedreht ? 180 : 0), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
            .animation(.spring(duration: 0.55, bounce: 0.15), value: runde.umgedreht)
            .onTapGesture {
                runde.umgedreht.toggle()
                modell.haptik(.leicht)
            }
            .accessibilityAddTraits(.isButton)
            .accessibilityHint("Dreht die Karte um")

            GlassEffectContainer(spacing: 12) {
                HStack(spacing: 12) {
                    Button { antwort(false) } label: {
                        Label("Nochmal", systemImage: "arrow.counterclockwise").font(.headline).frame(maxWidth: .infinity).padding(.vertical, 14)
                    }
                    .buttonStyle(.glass)
                    Button { antwort(true) } label: {
                        Label("Gewusst", systemImage: "checkmark").font(.headline).frame(maxWidth: .infinity).padding(.vertical, 14)
                    }
                    .buttonStyle(.glassProminent)
                    .tint(.steigt)
                }
            }
            .padding(.top, 6)
        }
    }

    private func kartenSeite(text: String, hinweis: String?, gross: Bool) -> some View {
        VStack(spacing: 14) {
            Spacer(minLength: 0)
            Text(Rich.text(text))
                .font(gross ? .title.weight(.bold) : .title3.weight(.medium))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            if let hinweis { Text(hinweis).font(.footnote).foregroundStyle(.secondary) }
        }
        .frame(maxWidth: .infinity, minHeight: 300)
        .insel(innen: 26)
    }

    private func antwort(_ gewusst: Bool) {
        runde.werten(richtig: gewusst, modell: modell)
        modell.haptik(gewusst ? .erfolg : .leicht)
        runde.weiter()
    }

    // MARK: Quizfrage

    @ViewBuilder private func frage(farbe: Color) -> some View {
        if let f = modell.frageNachID[eintrag.uebung.id] {
            Text(Rich.text(f.q)).font(.title2.weight(.bold)).fixedSize(horizontal: false, vertical: true)
            VStack(spacing: 10) {
                ForEach(Array(eintrag.optionen.enumerated()), id: \.offset) { i, o in
                    Button { waehlen(i) } label: { optionZeile(i, o) }
                        .buttonStyle(DruckStil())
                        .disabled(runde.gewaehlt != nil)
                }
            }
            if let g = runde.gewaehlt {
                let richtig = eintrag.optionen[g].richtig
                VStack(alignment: .leading, spacing: 8) {
                    Label(richtig ? "Richtig" : "Nicht ganz", systemImage: richtig ? "checkmark.circle.fill" : "lightbulb.fill")
                        .font(.headline)
                        .foregroundStyle(richtig ? Color.steigt : .orange)
                    Text(Rich.text(f.e)).font(.callout).fixedSize(horizontal: false, vertical: true)
                    Text(modell.wiederText(eintrag.uebung.id, richtig: richtig, gleichNochmal: !richtig && runde.kommtGleichNochmal))
                        .font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
                }
                .insel()
                .transition(.move(edge: .bottom).combined(with: .opacity))

                Button {
                    modell.haptik(.leicht)
                    runde.weiter()
                } label: {
                    Text(runde.index + 1 < runde.liste.count ? "Weiter" : "Runde abschließen")
                        .font(.headline).frame(maxWidth: .infinity).padding(.vertical, 14)
                }
                .buttonStyle(.glassProminent)
                .tint(farbe)
            }
        }
    }

    private func optionZeile(_ i: Int, _ o: Runde.Option) -> some View {
        let beantwortet = runde.gewaehlt != nil
        let gewaehlt = runde.gewaehlt == i
        let farbe: Color = beantwortet ? (o.richtig ? .steigt : (gewaehlt ? .faellt : .clear)) : .clear
        return HStack(spacing: 14) {
            Text(["A", "B", "C", "D", "E"][min(i, 4)])
                .font(.footnote.weight(.bold))
                .frame(width: 28, height: 28)
                .background(beantwortet && (o.richtig || gewaehlt) ? farbe : Color.white.opacity(0.12), in: .circle)
            Text(Rich.text(o.text)).font(.body.weight(.medium)).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            if beantwortet && o.richtig { Image(systemName: "checkmark").font(.headline).foregroundStyle(Color.steigt) }
            if beantwortet && gewaehlt && !o.richtig { Image(systemName: "xmark").font(.headline).foregroundStyle(Color.faellt) }
        }
        .insel(innen: 16)
        .overlay(RoundedRectangle(cornerRadius: 30, style: .continuous).strokeBorder(farbe, lineWidth: 2))
        .opacity(beantwortet && !o.richtig && !gewaehlt ? 0.5 : 1)
        .modifier(Wackeln(an: beantwortet && gewaehlt && !o.richtig))
    }

    private func waehlen(_ i: Int) {
        guard runde.gewaehlt == nil else { return }
        let richtig = eintrag.optionen[i].richtig
        withAnimation(.smooth(duration: 0.35)) { runde.gewaehlt = i }
        runde.werten(richtig: richtig, modell: modell)
        modell.haptik(richtig ? .erfolg : .fehler)
    }
}

/// Gedämpftes Wackeln bei einer falschen Antwort.
struct Wackeln: ViewModifier {
    let an: Bool
    func body(content: Content) -> some View {
        content.keyframeAnimator(initialValue: CGFloat(0), trigger: an) { inhalt, x in
            inhalt.offset(x: x)
        } keyframes: { _ in
            KeyframeTrack {
                CubicKeyframe(-7, duration: 0.07)
                CubicKeyframe(7, duration: 0.09)
                CubicKeyframe(-5, duration: 0.09)
                CubicKeyframe(4, duration: 0.09)
                CubicKeyframe(-2, duration: 0.08)
                CubicKeyframe(0, duration: 0.08)
            }
        }
    }
}

/// Ende einer Runde.
private struct RundenErgebnis: View {
    @Environment(AppModell.self) private var modell
    @Environment(\.dismiss) private var dismiss
    let runde: Runde
    let nochmal: () -> Void
    @State private var bestaetigt = false

    var body: some View {
        let quote = runde.ersteVersuche > 0 ? Int((Double(runde.ersteRichtig) / Double(runde.ersteVersuche) * 100).rounded()) : 0
        ScrollView {
            VStack(spacing: 18) {
                ErfolgsZeichen(bestaetigt: bestaetigt)
                    .frame(width: 120, height: 120)
                    .padding(.top, 30)
                Text("Runde geschafft").font(.largeTitle.weight(.bold))
                HStack(spacing: 0) {
                    Kennzahl(wert: "\(quote)", einheit: " %", titel: "Auf Anhieb")
                    Kennzahl(wert: "+\(runde.xp)", titel: "XP")
                    Kennzahl(wert: "\(runde.besteSerie)", titel: "Beste Serie")
                }
                .insel()
                GlassEffectContainer(spacing: 12) {
                    VStack(spacing: 12) {
                        Button { nochmal() } label: {
                            Text("Noch eine Runde").font(.headline).frame(maxWidth: .infinity).padding(.vertical, 14)
                        }
                        .buttonStyle(.glassProminent)
                        Button { dismiss() } label: {
                            Text("Fertig").font(.headline).frame(maxWidth: .infinity).padding(.vertical, 14)
                        }
                        .buttonStyle(.glass)
                    }
                }
            }
            .padding(.horizontal, 16)
        }
        .onAppear {
            Task {
                try? await Task.sleep(for: .milliseconds(650))
                withAnimation(.spring(duration: 0.5, bounce: 0.3)) { bestaetigt = true }
                modell.haptik(.erfolg)
            }
        }
    }
}

/// Eigenes Erfolgszeichen: Ein Punktering tastet sich ab, dann erscheint ein grüner Haken.
struct ErfolgsZeichen: View {
    let bestaetigt: Bool
    @State private var drehung = 0.0

    var body: some View {
        ZStack {
            ZStack {
                ForEach(0..<28, id: \.self) { i in
                    Circle()
                        .fill(Color.secondary)
                        .frame(width: 5, height: 5)
                        .offset(y: -52)
                        .rotationEffect(.degrees(Double(i) / 28 * 360))
                        .opacity(0.2 + 0.8 * Double(i) / 28)
                }
            }
            .rotationEffect(.degrees(drehung))
            .opacity(bestaetigt ? 0 : 1)
            Circle()
                .trim(from: 0, to: bestaetigt ? 1 : 0)
                .stroke(Color.steigt, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .padding(6)
            Image(systemName: "checkmark")
                .font(.system(size: 46, weight: .bold))
                .foregroundStyle(Color.steigt)
                .scaleEffect(bestaetigt ? 1 : 0.4)
                .opacity(bestaetigt ? 1 : 0)
        }
        .onAppear { withAnimation(.linear(duration: 0.9).repeatForever(autoreverses: false)) { drehung = 360 } }
        .accessibilityLabel(bestaetigt ? "Geschafft" : "")
    }
}

/// Lernkarten eines Themas: zuerst die noch nicht gewussten.
struct KartenView: View {
    @Environment(AppModell.self) private var modell
    let modulID: String

    var body: some View {
        UebenStapel(modulID: modulID)
    }
}

private struct UebenStapel: View {
    @Environment(AppModell.self) private var modell
    let modulID: String
    @State private var runde: Runde?

    var body: some View {
        Group {
            if let runde {
                if runde.fertig {
                    RundenErgebnis(runde: runde) { neu() }
                } else if let e = runde.aktuell {
                    AufgabeAnsicht(runde: runde, eintrag: e).id(e.id)
                        .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .move(edge: .leading).combined(with: .opacity)))
                }
            }
        }
        .animation(.smooth(duration: 0.4), value: runde?.index)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.grund)
        .navigationTitle("Lernkarten")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { if runde == nil { neu() } }
    }

    private func neu() {
        guard let m = modell.modulNachID[modulID] else { return }
        let bekannt = Set(modell.fortschritt.known)
        let offen = m.cards.filter { !bekannt.contains($0.id) }.shuffled()
        let gewusst = m.cards.filter { bekannt.contains($0.id) }.shuffled()
        let karten = (offen + gewusst).prefix(max(modell.einstellungen.runde, 10))
        runde = Runde(uebungen: karten.map { Uebung(art: .karte, id: $0.id, modul: m.id, schicht: $0.L ?? 0) }, modell: modell)
    }
}
