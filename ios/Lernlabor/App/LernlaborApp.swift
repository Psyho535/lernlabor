import SwiftUI

@main
struct LernlaborApp: App {
    @State private var modell = AppModell()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(modell)
                .preferredColorScheme(farbschema)
        }
    }

    private var farbschema: ColorScheme? {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-dunkel") { return .dark }
        if args.contains("-hell") { return .light }
        #endif
        switch modell.einstellungen.erscheinung {
        case .automatisch: return nil
        case .hell: return .light
        case .dunkel: return .dark
        }
    }
}

/// Die fünf Bereiche der App, wie in der Web-App.
enum Reiter: Hashable { case start, themen, code, trainieren, suche }

/// Alle Ziele, zu denen man innerhalb eines Bereichs navigieren kann.
enum Ziel: Hashable {
    case modul(String)
    case lernseite(String, String)
    case schicht(Int)
    case fakten
    case karten(String)
    case ueben(UebenArt)
    case pruefung(String)
    case lernkurve
    case themaKurve(String)
    case sprache(String)
    case lektion(String, String)
    case aufgabe(String, String)
    case einstellungen

    /// Ziele, die wie bei Apple aus ihrer Karte heraus aufzoomen.
    var zoomt: Bool {
        switch self {
        case .modul, .lernkurve, .pruefung, .sprache, .themaKurve: return true
        default: return false
        }
    }
}

enum UebenArt: Hashable {
    case tagesmix
    case modulQuiz(String)
    case fehler
    case schicht(Int)
}

struct RootView: View {
    @Environment(AppModell.self) private var modell
    @State private var reiter: Reiter = .start

    var body: some View {
        TabView(selection: $reiter) {
            Tab("Start", systemImage: "house.fill", value: Reiter.start) { StartView() }
            Tab("Themen", systemImage: "square.grid.2x2.fill", value: Reiter.themen) { ThemenView() }
            Tab("Code", systemImage: "chevron.left.forwardslash.chevron.right", value: Reiter.code) { CodeView() }
            Tab("Trainieren", systemImage: "scope", value: Reiter.trainieren) { TrainierenView() }
            Tab(value: Reiter.suche, role: .search) { SucheView() }
        }
        .tabBarMinimizeBehavior(.onScrollDown)
        .sensoryFeedback(.selection, trigger: reiter) { _, _ in modell.einstellungen.haptik }
        #if DEBUG
        .onAppear { startReiterFuerBildschirmfoto() }
        #endif
    }

    #if DEBUG
    private func startReiterFuerBildschirmfoto() {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-reiter"), i + 1 < args.count else { return }
        switch args[i + 1] {
        case "themen": reiter = .themen
        case "code": reiter = .code
        case "trainieren": reiter = .trainieren
        case "suche": reiter = .suche
        default: reiter = .start
        }
    }
    #endif
}

/// Navigation eines Bereichs mit allen Zielen und dem Zoom-Übergang aus Karten heraus.
struct BereichsStack<Wurzel: View>: View {
    @State private var pfad: [Ziel] = []
    @Namespace private var zoom
    let inhalt: (Namespace.ID) -> Wurzel

    init(@ViewBuilder inhalt: @escaping (Namespace.ID) -> Wurzel) { self.inhalt = inhalt }

    var body: some View {
        NavigationStack(path: $pfad) {
            inhalt(zoom)
                .navigationDestination(for: Ziel.self) { ziel in
                    ZielAnsicht(ziel: ziel, zoom: zoom)
                }
        }
        #if DEBUG
        .onAppear { startZielFuerBildschirmfoto() }
        #endif
    }

    #if DEBUG
    private func startZielFuerBildschirmfoto() {
        let args = ProcessInfo.processInfo.arguments
        guard pfad.isEmpty, let i = args.firstIndex(of: "-ziel"), i + 1 < args.count else { return }
        let teile = args[i + 1].split(separator: ":").map(String.init)
        switch teile.first {
        case "lernkurve": pfad = [.lernkurve]
        case "modul" where teile.count > 1: pfad = [.modul(teile[1])]
        case "lernseite" where teile.count > 2: pfad = [.modul(teile[1]), .lernseite(teile[1], teile[2])]
        case "tagesmix": pfad = [.ueben(.tagesmix)]
        case "pruefung" where teile.count > 1: pfad = [.pruefung(teile[1])]
        case "sprache" where teile.count > 1: pfad = [.sprache(teile[1])]
        case "einstellungen": pfad = [.einstellungen]
        default: break
        }
    }
    #endif
}

struct ZielAnsicht: View {
    let ziel: Ziel
    let zoom: Namespace.ID

    var body: some View {
        if ziel.zoomt {
            inhalt.navigationTransition(.zoom(sourceID: ziel, in: zoom))
        } else {
            inhalt
        }
    }

    @ViewBuilder private var inhalt: some View {
        switch ziel {
        case .modul(let id): ModulView(modulID: id)
        case .lernseite(let m, let u): LernseiteView(modulID: m, seitenID: u)
        case .schicht(let n): SchichtView(nummer: n)
        case .fakten: FaktenView()
        case .karten(let m): KartenView(modulID: m)
        case .ueben(let art): UebenView(art: art)
        case .pruefung(let ap): PruefungView(ap: ap)
        case .lernkurve: LernkurveView(modulID: nil)
        case .themaKurve(let m): LernkurveView(modulID: m)
        case .sprache(let s): SpracheView(sprachID: s)
        case .lektion(let s, let l): LektionView(sprachID: s, lektionID: l)
        case .aufgabe(let s, let a): CodeAufgabeView(sprachID: s, aufgabeID: a)
        case .einstellungen: EinstellungenView()
        }
    }
}
