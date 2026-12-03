import SwiftUI
import UIKit

// MARK: Farben

extension Color {
    init(hex: String) {
        var s = hex.trimmingCharacters(in: .whitespaces)
        if s.hasPrefix("#") { s.removeFirst() }
        var wert: UInt64 = 0
        Scanner(string: s).scanHexInt64(&wert)
        self.init(.sRGB,
                  red: Double((wert >> 16) & 0xFF) / 255,
                  green: Double((wert >> 8) & 0xFF) / 255,
                  blue: Double(wert & 0xFF) / 255,
                  opacity: 1)
    }

    /// Farbe, die im hellen und dunklen Modus verschieden ist.
    init(hell: UIColor, dunkel: UIColor) {
        self.init(uiColor: UIColor { $0.userInterfaceStyle == .dark ? dunkel : hell })
    }

    /// Schwarze Inseln auf hellem Grund, im Dunkeln ein tiefes Grau.
    static let insel = Color(hell: .black, dunkel: UIColor(white: 0.11, alpha: 1))
    static let grund = Color(hell: UIColor(red: 0.949, green: 0.949, blue: 0.969, alpha: 1), dunkel: .black)
    static let steigt = Color(hex: "#30d158")
    static let faellt = Color(hex: "#ff453a")
}

// MARK: Inseln

/// Eine schwarze, stark abgerundete Fläche mit heller Schrift. Darin gilt das dunkle Farbschema.
struct InselStil: ViewModifier {
    var innen: CGFloat = 18
    func body(content: Content) -> some View {
        content
            .padding(innen)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.insel, in: .rect(cornerRadius: 30, style: .continuous))
            .environment(\.colorScheme, .dark)
    }
}

extension View {
    func insel(innen: CGFloat = 18) -> some View { modifier(InselStil(innen: innen)) }
}

/// Inseln und Zeilen geben beim Drücken federnd nach.
struct DruckStil: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(duration: 0.35, bounce: 0.25), value: configuration.isPressed)
    }
}

/// Kleine Überschrift in Großbuchstaben, wie in Apples Apps.
struct Kicker: View {
    let text: String
    var farbe: Color = .secondary
    var body: some View {
        Text(text.uppercased())
            .font(.caption.weight(.semibold))
            .tracking(0.6)
            .foregroundStyle(farbe)
    }
}

/// Symbol eines Themas in einem abgerundeten Farbfeld.
struct ThemenSymbol: View {
    let symbol: String
    let farbe: Color
    var groesse: CGFloat = 48
    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: groesse * 0.42, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: groesse, height: groesse)
            .background(farbe.gradient, in: .rect(cornerRadius: groesse * 0.28, style: .continuous))
    }
}

/// Dünner Fortschrittsbalken.
struct Balken: View {
    let wert: Double
    var farbe: Color = .accentColor
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.14))
                Capsule().fill(farbe).frame(width: max(4, g.size.width * min(1, max(0, wert))))
            }
        }
        .frame(height: 5)
        .accessibilityValue("\(Int(wert * 100)) Prozent")
    }
}

/// SF-Symbol für die Themen-Symbole der Web-App.
func sfSymbol(_ name: String?) -> String {
    switch name {
    case "schichten": return "square.3.layers.3d"
    case "globe": return "globe"
    case "lock": return "lock.fill"
    case "server": return "server.rack"
    case "device": return "desktopcomputer"
    case "tasks": return "briefcase.fill"
    default: return "book.closed.fill"
    }
}

// MARK: Text mit einfachem HTML aus den Inhalten

enum Rich {
    /// Wandelt die wenigen HTML-Auszeichnungen der Inhalte (br, p, li, code, b, strong) in formatierten Text.
    static func text(_ html: String) -> AttributedString {
        var ergebnis = AttributedString()
        var code = false, fett = false
        var i = html.startIndex
        var puffer = ""
        func flush() {
            guard !puffer.isEmpty else { return }
            var teil = AttributedString(entities(puffer))
            var intent: InlinePresentationIntent = []
            if code { intent.insert(.code) }
            if fett { intent.insert(.stronglyEmphasized) }
            if !intent.isEmpty { teil.inlinePresentationIntent = intent }
            ergebnis += teil
            puffer = ""
        }
        while i < html.endIndex {
            let c = html[i]
            if c == "<", let ende = html[i...].firstIndex(of: ">") {
                let tag = html[html.index(after: i)..<ende].lowercased()
                let zu = tag.hasPrefix("/")
                let name = tag.drop(while: { $0 == "/" }).prefix(while: { $0.isLetter })
                flush()
                switch name {
                case "br": puffer = "\n"; flush()
                case "p", "div": if zu { puffer = "\n"; flush() }
                case "li": if !zu { puffer = "\n• "; flush() }
                case "code": code = !zu
                case "b", "strong": fett = !zu
                default: break
                }
                i = html.index(after: ende)
                continue
            }
            puffer.append(c)
            i = html.index(after: i)
        }
        flush()
        while ergebnis.characters.last == "\n" { ergebnis.characters.removeLast() }
        while ergebnis.characters.first == "\n" { ergebnis.characters.removeFirst() }
        return ergebnis
    }

    static func klar(_ html: String) -> String { String(text(html).characters) }

    private static func entities(_ s: String) -> String {
        s.replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&#39;", with: "'")
            .replacingOccurrences(of: "&nbsp;", with: "\u{00A0}")
            .replacingOccurrences(of: "&amp;", with: "&")
    }
}

// MARK: Zahlen

extension Int {
    /// Tausenderpunkte wie im Deutschen.
    var punkte: String { formatted(.number.locale(Locale(identifier: "de_DE"))) }
}
