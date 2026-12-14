import SwiftUI

struct MarketsView: View {
    @EnvironmentObject var market: MarketService
    @State private var kind: AssetKind = .crypto
    @State private var search = ""

    private var list: [Asset] {
        let base = kind == .crypto ? Catalog.crypto : Catalog.stocks
        guard !search.isEmpty else { return base }
        return base.filter { $0.name.localizedCaseInsensitiveContains(search) || $0.id.localizedCaseInsensitiveContains(search) }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    Picker("", selection: $kind) {
                        Text("Krypto").tag(AssetKind.crypto)
                        Text("Aktien").tag(AssetKind.stock)
                    }
                    .pickerStyle(.segmented)

                    LazyVStack(spacing: 0) {
                        ForEach(list) { a in
                            NavigationLink(value: a) {
                                MarketRow(asset: a, quote: market.quotes[a.id])
                            }
                            .buttonStyle(.plain)
                            if a.id != list.last?.id {
                                Divider().overlay(Theme.card2).padding(.leading, 66)
                            }
                        }
                    }
                    .background(Theme.card)
                    .clipShape(RoundedRectangle(cornerRadius: 18))

                    if kind == .stock {
                        Text("Aktienkurse aktualisieren sich jede Sekunde, bewegen sich aber nur zu Börsenzeiten.")
                            .font(.caption).foregroundStyle(Theme.text2)
                    }
                }
                .padding()
            }
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("Märkte")
            .searchable(text: $search, prompt: "Suchen")
            .navigationDestination(for: Asset.self) { AssetDetailView(asset: $0) }
            .toolbar { ToolbarItem(placement: .topBarTrailing) { LiveDot(on: market.connected) } }
        }
    }
}

struct MarketRow: View {
    let asset: Asset
    let quote: Quote?

    var body: some View {
        HStack(spacing: 12) {
            AssetIcon(asset: asset, size: 42)
            VStack(alignment: .leading, spacing: 3) {
                Text(asset.name).font(.headline)
                Text(asset.id).font(.caption).foregroundStyle(Theme.text2)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 4) {
                Text(quote.map { Fmt.eur($0.price) } ?? "–")
                    .font(.headline).monospacedDigit()
                    .contentTransition(.numericText())
                    .animation(.default, value: quote?.price)
                if let q = quote { ChangePill(value: q.change).scaleEffect(0.9, anchor: .trailing) }
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 12)
        .contentShape(Rectangle())
    }
}
