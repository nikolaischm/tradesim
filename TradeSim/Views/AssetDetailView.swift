import SwiftUI

struct TradeIntent: Identifiable {
    let id = UUID()
    let side: Side
    let leveraged: Bool
}

struct AssetDetailView: View {
    let asset: Asset
    @EnvironmentObject var market: MarketService
    @EnvironmentObject var store: PortfolioStore
    @State private var range: ChartRange = .day
    @State private var points: [PricePoint] = []
    @State private var loading = true
    @State private var scrub: PricePoint?
    @State private var trade: TradeIntent?
    @State private var selected: Position?

    var body: some View {
        let quote = market.quotes[asset.id]
        let display = displayPoints(quote)
        let first = display.first?.p ?? 0
        let last = quote?.price ?? display.last?.p ?? 0
        let rangeChange = first > 0 ? (last - first) / first : (quote?.change ?? 0)
        let myPositions = store.positions.filter { $0.assetId == asset.id }

        return ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 12) {
                    AssetIcon(asset: asset, size: 44)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(asset.name).font(.title3.bold())
                        Text(asset.id + (asset.kind == .crypto ? " · Krypto" : " · Aktie"))
                            .font(.caption).foregroundStyle(Theme.text2)
                    }
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text(Fmt.eur(scrub?.p ?? last))
                        .font(.system(size: 38, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .animation(.default, value: last)
                    HStack(spacing: 8) {
                        if let s = scrub {
                            Text(Fmt.date(s.t)).font(.subheadline).foregroundStyle(Theme.text2)
                        } else {
                            ChangePill(value: rangeChange)
                            Text(range == .day ? "heute" : "im Zeitraum \(range.rawValue)")
                                .font(.subheadline).foregroundStyle(Theme.text2)
                        }
                    }
                }

                ZStack {
                    if display.count > 1 {
                        PriceChart(points: display, color: Theme.color(for: rangeChange), scrub: $scrub)
                    } else if loading {
                        ProgressView().tint(Theme.accent)
                    } else {
                        Text("Keine Chartdaten").foregroundStyle(Theme.text2)
                    }
                }
                .frame(height: 240)

                RangePicker(range: $range)

                Card {
                    VStack(spacing: 12) {
                        InfoRow(title: asset.kind == .crypto ? "24h Veränderung" : "Seit Vortag",
                                value: Fmt.pct(quote?.change ?? 0),
                                color: Theme.color(for: quote?.change ?? 0))
                        InfoRow(title: "Max. Hebel", value: "\(asset.maxLeverage)x")
                        InfoRow(title: "Gebühr", value: "0,1 %")
                        InfoRow(title: "Datenquelle", value: asset.kind == .crypto ? "Binance (live)" : "Yahoo Finance")
                    }
                }

                if !myPositions.isEmpty {
                    Text("Deine \(asset.name)-Positionen").font(.headline)
                    VStack(spacing: 0) {
                        ForEach(myPositions) { p in
                            PositionRow(position: p, price: quote?.price)
                                .contentShape(Rectangle())
                                .onTapGesture { selected = p }
                        }
                    }
                    .background(Theme.card)
                    .clipShape(RoundedRectangle(cornerRadius: 18))
                }
            }
            .padding()
            .padding(.bottom, 80)
        }
        .scrollDisabled(scrub != nil)
        .background(Theme.bg.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            HStack(spacing: 12) {
                Button { trade = TradeIntent(side: .short, leveraged: true) } label: {
                    Label("Short", systemImage: "arrow.down.right")
                        .font(.headline).foregroundStyle(.white)
                        .frame(maxWidth: .infinity).padding(.vertical, 16)
                        .background(Theme.red).clipShape(Capsule())
                }
                Button { trade = TradeIntent(side: .long, leveraged: false) } label: {
                    Label("Kaufen", systemImage: "arrow.up.right")
                        .font(.headline).foregroundStyle(.black)
                        .frame(maxWidth: .infinity).padding(.vertical, 16)
                        .background(Theme.accent).clipShape(Capsule())
                }
            }
            .padding(.horizontal).padding(.vertical, 10)
            .background(.ultraThinMaterial)
        }
        .task(id: range) {
            loading = true
            points = await market.history(for: asset, range: range)
            loading = false
        }
        .sheet(item: $trade) { t in
            TradeSheet(asset: asset, side: t.side, leveraged: t.leveraged)
        }
        .sheet(item: $selected) { PositionSheet(position: $0) }
    }

    private func displayPoints(_ quote: Quote?) -> [PricePoint] {
        guard let q = quote, !points.isEmpty else { return points }
        return points + [PricePoint(t: Date(), p: q.price)]
    }
}
