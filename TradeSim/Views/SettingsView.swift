import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var store: PortfolioStore
    @EnvironmentObject var market: MarketService
    @State private var custom = ""
    @State private var pending: Double?

    private let presets: [Double] = [10, 100, 1_000, 10_000]

    var body: some View {
        NavigationStack {
            Form {
                Section("Konto") {
                    InfoRow(title: "Startkapital", value: Fmt.eur(store.startCapital))
                    InfoRow(title: "Aktueller Wert", value: Fmt.eur(store.equity(market.quotes.mapValues(\.price))))
                    InfoRow(title: "Offene Positionen", value: "\(store.positions.count)")
                }
                .listRowBackground(Theme.card)

                Section {
                    ForEach(presets, id: \.self) { p in
                        Button("Mit \(Fmt.eur(p)) neu starten") { pending = p }
                    }
                    HStack {
                        TextField("Eigener Betrag", text: $custom).keyboardType(.decimalPad)
                        Button("Start") {
                            let v = Double(custom.replacingOccurrences(of: ",", with: ".")) ?? 0
                            if v > 0 { pending = v }
                        }
                        .disabled(custom.isEmpty)
                    }
                } header: {
                    Text("Neu starten")
                } footer: {
                    Text("Setzt Guthaben, Positionen und Verlauf zurück.")
                }
                .listRowBackground(Theme.card)
                .tint(Theme.accent)

                Section("Info") {
                    Text("Krypto-Kurse kommen live von Binance (jede Sekunde), Aktienkurse von Yahoo Finance (jede Sekunde, Bewegung nur zu Börsenzeiten). Alle Preise in Euro.")
                    Text("Gebühr pro Trade: 0,1 % der Positionsgröße. Hebel bis 100x (Krypto) bzw. 20x (Aktien). Liquidation, wenn die Margin aufgebraucht ist.")
                    Text("Nur Simulation mit Spielgeld – kein echtes Geld, keine Anlageberatung.")
                        .foregroundStyle(Theme.text2)
                }
                .font(.subheadline)
                .listRowBackground(Theme.card)
            }
            .scrollContentBackground(.hidden)
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("Konto")
            .confirmationDialog("Alles zurücksetzen?",
                                isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } }),
                                titleVisibility: .visible) {
                Button("Mit \(Fmt.eur(pending ?? 0)) neu starten", role: .destructive) {
                    if let p = pending { store.reset(capital: p); custom = "" }
                    pending = nil
                }
            }
        }
    }
}
