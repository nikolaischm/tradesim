import SwiftUI

struct HistoryView: View {
    @EnvironmentObject var store: PortfolioStore

    var body: some View {
        let realized = store.history.reduce(0) { $0 + $1.pnl }
        let wins = store.history.filter { $0.pnl > 0 }.count
        let rate = store.history.isEmpty ? 0 : Double(wins) / Double(store.history.count)

        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 12) {
                        Card {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Realisiert").font(.caption).foregroundStyle(Theme.text2)
                                Text(Fmt.signedEur(realized)).font(.headline).monospacedDigit()
                                    .foregroundStyle(Theme.color(for: realized))
                            }
                        }
                        Card {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Trefferquote").font(.caption).foregroundStyle(Theme.text2)
                                Text(String(format: "%.0f %%", rate * 100)).font(.headline)
                            }
                        }
                    }

                    if store.history.isEmpty {
                        Card {
                            Text("Hier erscheinen deine geschlossenen Trades.")
                                .foregroundStyle(Theme.text2)
                        }
                    } else {
                        VStack(spacing: 0) {
                            ForEach(store.history) { t in
                                HistoryRow(trade: t)
                                if t.id != store.history.last?.id {
                                    Divider().overlay(Theme.card2).padding(.leading, 66)
                                }
                            }
                        }
                        .background(Theme.card)
                        .clipShape(RoundedRectangle(cornerRadius: 18))
                    }
                }
                .padding()
            }
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("Verlauf")
        }
    }
}

struct HistoryRow: View {
    let trade: ClosedTrade
    var body: some View {
        let asset = Catalog.asset(trade.assetId)
        HStack(spacing: 12) {
            if let asset { AssetIcon(asset: asset, size: 42) }
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(asset?.name ?? trade.assetId).font(.headline)
                    Tag(text: trade.label)
                    if trade.liquidated { Tag(text: "Liquidiert", color: Theme.red) }
                }
                Text(Fmt.date(trade.closedAt)).font(.caption).foregroundStyle(Theme.text2)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 4) {
                Text(Fmt.signedEur(trade.pnl)).font(.headline).monospacedDigit()
                    .foregroundStyle(Theme.color(for: trade.pnl))
                Text(Fmt.pct(trade.margin > 0 ? trade.pnl / trade.margin : 0))
                    .font(.caption).foregroundStyle(Theme.text2)
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 12)
    }
}
