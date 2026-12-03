import SwiftUI
import UniformTypeIdentifiers

/// Einstellungen pro Gerät, dazu Fortschritt exportieren und importieren (gleiches Format wie die Web-App).
struct EinstellungenView: View {
    @Environment(AppModell.self) private var modell
    @State private var exportieren = false
    @State private var importieren = false
    @State private var importDaten: Fortschritt?
    @State private var zuruecksetzenFragen = false
    @State private var meldung: String?

    var body: some View {
        @Bindable var m = modell
        Form {
            Section {
                Picker("Erscheinungsbild", selection: $m.einstellungen.erscheinung) {
                    ForEach(Einstellungen.Erscheinung.allCases) { Text($0.name).tag($0) }
                }
                Toggle("Einfach erklärt", isOn: $m.einstellungen.einfach)
                Toggle("Haptik", isOn: $m.einstellungen.haptik)
            } header: { Text("Darstellung") } footer: {
                Text("„Einfach erklärt“ zeigt auf Lernseiten zusätzlich eine kurze, einfache Erklärung.")
            }

            Section {
                Picker("Tagesziel", selection: $m.einstellungen.tagesziel) {
                    ForEach([5, 10, 15, 20, 30], id: \.self) { Text("\($0) Aufgaben").tag($0) }
                }
                Picker("Aufgaben pro Runde", selection: $m.einstellungen.runde) {
                    ForEach([5, 10, 15, 20], id: \.self) { Text("\($0) Aufgaben").tag($0) }
                }
                Picker("Inhalt im Tagesmix", selection: $m.einstellungen.mix) {
                    ForEach(Einstellungen.Mix.allCases) { Text($0.name).tag($0) }
                }
            } header: { Text("Lernen") } footer: {
                Text("Wiederholt wird nach dem Leitner-Karteikasten mit 5 Fächern: Fach 1 sofort, 2 morgen, 3 in 3 Tagen, 4 in einer Woche, 5 in einem Monat. Richtig rückt ein Fach weiter, falsch zurück in Fach 1.")
            }

            Section {
                Button("Fortschritt exportieren", systemImage: "square.and.arrow.up") { exportieren = true }
                Button("Fortschritt importieren", systemImage: "square.and.arrow.down") { importieren = true }
                Button("Fortschritt zurücksetzen", systemImage: "trash", role: .destructive) { zuruecksetzenFragen = true }
            } header: { Text("Daten") } footer: {
                Text("Der Lernstand liegt nur auf diesem Gerät. Eine Datei aus der Web-App lässt sich hier importieren.")
            }

            Section("Über") {
                LabeledContent("Themen", value: "\(modell.inhalt.modules.count)")
                LabeledContent("Lernkarten", value: "\(modell.inhalt.modules.reduce(0) { $0 + $1.cards.count })")
                LabeledContent("Quizfragen", value: "\(modell.inhalt.modules.reduce(0) { $0 + $1.questions.count })")
                LabeledContent("Code-Lektionen", value: "\(modell.inhalt.code.reduce(0) { $0 + $1.lessons.count })")
            }
        }
        .navigationTitle("Einstellungen")
        .fileExporter(isPresented: $exportieren, document: FortschrittDatei(fortschritt: modell.fortschritt),
                      contentType: .json, defaultFilename: "lernlabor-fortschritt-\(Date.now.formatted(.iso8601.year().month().day()))") { ergebnis in
            if case .success = ergebnis { meldung = "Fortschritt exportiert"; modell.haptik(.erfolg) }
        }
        .fileImporter(isPresented: $importieren, allowedContentTypes: [.json]) { ergebnis in
            guard case .success(let url) = ergebnis else { return }
            let zugriff = url.startAccessingSecurityScopedResource()
            defer { if zugriff { url.stopAccessingSecurityScopedResource() } }
            if let daten = try? Data(contentsOf: url), let f = try? JSONDecoder().decode(Fortschritt.self, from: daten) {
                importDaten = f
            } else {
                meldung = "Die Datei ist kein Lernlabor-Fortschritt."
                modell.haptik(.fehler)
            }
        }
        .alert("Fortschritt ersetzen?", isPresented: Binding(get: { importDaten != nil }, set: { if !$0 { importDaten = nil } })) {
            Button("Ersetzen", role: .destructive) {
                if let f = importDaten { modell.ersetzen(durch: f); meldung = "Fortschritt importiert"; modell.haptik(.erfolg) }
                importDaten = nil
            }
            Button("Abbrechen", role: .cancel) { importDaten = nil }
        } message: {
            Text("Der aktuelle Lernstand auf diesem Gerät wird durch die Datei ersetzt.")
        }
        .confirmationDialog("Fortschritt zurücksetzen?", isPresented: $zuruecksetzenFragen, titleVisibility: .visible) {
            Button("Alles zurücksetzen", role: .destructive) { modell.zuruecksetzen(); modell.haptik(.mittel) }
        } message: {
            Text("XP, Serie, Karteikasten und gelesene Seiten werden gelöscht. Das lässt sich nicht rückgängig machen.")
        }
        .alert(meldung ?? "", isPresented: Binding(get: { meldung != nil }, set: { if !$0 { meldung = nil } })) {
            Button("OK", role: .cancel) {}
        }
    }
}

/// Exportdatei des Lernstands.
struct FortschrittDatei: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var fortschritt: Fortschritt

    init(fortschritt: Fortschritt) { self.fortschritt = fortschritt }
    init(configuration: ReadConfiguration) throws {
        guard let daten = configuration.file.regularFileContents else { throw CocoaError(.fileReadCorruptFile) }
        fortschritt = try JSONDecoder().decode(Fortschritt.self, from: daten)
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        return FileWrapper(regularFileWithContents: try enc.encode(fortschritt))
    }
}
