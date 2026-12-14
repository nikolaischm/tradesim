import SwiftUI

struct PortfolioView: View {
    @EnvironmentObject var store: PortfolioStore
    @EnvironmentObject var market: MarketService
    @State private var selected: Position?
    @State private var scrub: PricePoint?

    private var prices: [String: Double] { market.quotes.mapValues(\.price) }

    var body: some View {
        let total = store.equity(prices)
        let pnl = total - store.startCapital
        let pnlPct = store.startCapital > 0 ? pnl / store.startCapital : 0
        let points = store.valueHistory.map { PricePoint(t: $0.t, p: $0.v) } + [PricePoint(t: Date(), p: total)]

        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(scrub.map { Fmt.date($0.t) } ?? "Gesamtwert")
                            .font(.subheadline).foregroundStyle(Theme.text2)
                        Text(Fmt.eur(scrub?.p ?? total))
                            .font(.system(size: 40, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .contentTransition(.numericText())
                        HStack(spacing: 8) {
                            ChangePill(value: pnlPct)
                            Text(Fmt.signedEur(pnl))
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Theme.color(for: pnl))
                            Text("gesamt").font(.subheadline).foregroundStyle(Theme.text2)
                        }
                    }

                    if points.count > 2 {
                        PriceChart(points: points, color: Theme.color(for: pnl), scrub: $scrub)
                            .frame(height: 170)
                    }

                    HStack(spacing: 12) {
                        Card {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Verfügbar").font(.caption).foregroundStyle(Theme.text2)
                                Text(Fmt.eur(store.cash)).font(.headline).monospacedDigit()
                            }
                        }
                        Card {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("In Positionen").font(.caption).foregroundStyle(Theme.text2)
                                Text(Fmt.eur(store.invested(prices))).font(.headline).monospacedDigit()
                            }
                        }
                    }

                    Text("Deine Positionen").font(.title3.bold())

                    if store.positions.isEmpty {
                        Card {
                            VStack(alignment: .leading, spacing: 6) {
                                Text("Noch keine Positionen").font(.headline)
                                Text("Geh zu „Märkte“, wähle Bitcoin oder eine Aktie und starte deinen ersten Trade.")
                                    .font(.subheadline).foregroundStyle(Theme.text2)
                            }
                        }
                    } else {
                        VStack(spacing: 0) {
                            ForEach(store.positions) { p in
                                PositionRow(position: p, price: prices[p.assetId])
                                    .contentShape(Rectangle())
                                    .onTapGesture { selected = p }
                                if p.id != store.positions.last?.id {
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
            .navigationTitle("Portfolio")
            .toolbar { ToolbarItem(placement: .topBarTrailing) { LiveDot(on: market.connected) } }
            .sheet(item: $selected) { PositionSheet(position: $0) }
        }
    }
}

struct PositionRow: View {
    let position: Position
    let price: Double?

    var body: some View {
        let asset = Catalog.asset(position.assetId)
        let p = price ?? position.entryPrice
        HStack(spacing: 12) {
            if let asset { AssetIcon(asset: asset, size: 42) }
            VStack(alignment: .leading, spacing: 4) {
                Text(asset?.name ?? position.assetId).font(.headline)
                Tag(text: position.label,
                    color: position.spot ? Theme.text2 : (position.side == .long ? Theme.accent : Theme.red))
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 4) {
                Text(Fmt.eur(position.value(at: p))).font(.headline).monospacedDigit()
                Text("\(Fmt.signedEur(position.pnl(at: p))) (\(Fmt.pct(position.pnlPct(at: p))))")
                    .font(.caption.weight(.semibold)).monospacedDigit()
                    .foregroundStyle(Theme.color(for: position.pnl(at: p)))
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 12)
    }
}

struct PositionSheet: View {
    let position: Position
    @EnvironmentObject var store: PortfolioStore
    @EnvironmentObject var market: MarketService
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let asset = Catalog.asset(position.assetId)
        let price = market.price(position.assetId) ?? position.entryPrice
        let pnl = position.pnl(at: price)

        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    VStack(spacing: 8) {
                        if let asset { AssetIcon(asset: asset, size: 56) }
                        Text(asset?.name ?? position.assetId).font(.title2.bold())
                        Tag(text: position.label,
                            color: position.spot ? Theme.text2 : (position.side == .long ? Theme.accent : Theme.red))
                    }
                    VStack(spacing: 4) {
                        Text(Fmt.signedEur(pnl))
                            .font(.system(size: 36, weight: .bold, design: .rounded)).monospacedDigit()
                            .foregroundStyle(Theme.color(for: pnl))
                        ChangePill(value: position.pnlPct(at: price))
                    }
                    Card {
                        VStack(spacing: 12) {
                            InfoRow(title: "Aktueller Wert", value: Fmt.eur(position.value(at: price)))
                            InfoRow(title: "Eingesetzt", value: Fmt.eur(position.margin))
                            InfoRow(title: "Positionsgröße", value: Fmt.eur(position.quantity * price))
                            InfoRow(title: "Menge", value: "\(Fmt.qty(position.quantity)) \(position.assetId)")
                            InfoRow(title: "Einstiegskurs", value: Fmt.eur(position.entryPrice))
                            InfoRow(title: "Aktueller Kurs", value: Fmt.eur(price))
                            if let liq = position.liquidationPrice {
                                InfoRow(title: "Liquidationspreis", value: Fmt.eur(liq), color: Theme.red)
                            }
                            InfoRow(title: "Eröffnet", value: Fmt.date(position.openedAt))
                        }
                    }
                }
                .padding()
            }
            .background(Theme.bg.ignoresSafeArea())
            .safeAreaInset(edge: .bottom) {
                Button {
                    store.close(position, price: price)
                    store.notice = "Position geschlossen: \(Fmt.signedEur(pnl))"
                    UINotificationFeedbackGenerator().notificationOccurred(.success)
                    dismiss()
                } label: {
                    Text(position.spot ? "Verkaufen" : "Position schließen")
                        .font(.headline).foregroundStyle(.black)
                        .frame(maxWidth: .infinity).padding(.vertical, 16)
                        .background(Theme.accent).clipShape(Capsule())
                }
                .padding()
                .background(Theme.bg)
            }
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Fertig") { dismiss() } } }
        }
        .presentationDragIndicator(.visible)
    }
}
