# Lernlabor als native iPhone-App

SwiftUI-App für iOS 26 mit Liquid Glass. Die Web-App im Hauptordner bleibt unverändert.

- Inhalte: `Lernlabor/Resources/inhalt.json`, erzeugt aus der Web-App mit `node tools/export.cjs .. Lernlabor/Resources/inhalt.json`
- Projekt: `xcodegen generate` erzeugt `Lernlabor.xcodeproj`
- Bauen ohne eigenen Mac: GitHub Actions (`.github/workflows/ios.yml`) baut bei jedem Push auf den Zweig `ios` und macht Bildschirmfotos im Simulator
- Nicht im App Store veröffentlicht
