import Foundation

enum TradeError: LocalizedError {
    case amount, funds, noPrice
    var errorDescription: String? {
        switch self {
        case .amount: return "Bitte gib einen Betrag ein."
        case .funds: return "Nicht genug Guthaben (inkl. Gebühr)."
        case .noPrice: return "Noch kein Live-Kurs verfügbar."
        }
    }
}

@MainActor
final class PortfolioStore: ObservableObject {
    static let feeRate = 0.001       // 0,1 % auf die Positionsgröße
    static let maintenance = 0.005   // 0,5 % Maintenance-Margin

    @Published private(set) var startCapital: Double = 10
    @Published private(set) var cash: Double = 10
    @Published private(set) var positions: [Position] = []
    @Published private(set) var history: [ClosedTrade] = []
    @Published private(set) var valueHistory: [ValuePoint] = []
    @Published private(set) var onboarded = false
    @Published var notice: String?

    private struct Saved: Codable {
        var startCapital: Double
        var cash: Double
        var positions: [Position]
        var history: [ClosedTrade]
        var valueHistory: [ValuePoint]
        var onboarded: Bool
    }
    private let key = "tradesim.state.v1"

    init() { load() }

    // MARK: Persistenz

    private func save() {
        let s = Saved(startCapital: startCapital, cash: cash, positions: positions,
                      history: history, valueHistory: valueHistory, onboarded: onboarded)
        if let d = try? JSONEncoder().encode(s) { UserDefaults.standard.set(d, forKey: key) }
    }

    private func load() {
        guard let d = UserDefaults.standard.data(forKey: key),
              let s = try? JSONDecoder().decode(Saved.self, from: d) else { return }
        startCapital = s.startCapital
        cash = s.cash
        positions = s.positions
        history = s.history
        valueHistory = s.valueHistory
        onboarded = s.onboarded
    }

    // MARK: Konto

    func reset(capital: Double) {
        startCapital = capital
        cash = capital
        positions = []
        history = []
        valueHistory = [ValuePoint(t: Date(), v: capital)]
        onboarded = true
        save()
    }

    func equity(_ prices: [String: Double]) -> Double {
        cash + invested(prices)
    }

    func invested(_ prices: [String: Double]) -> Double {
        positions.reduce(0) { $0 + $1.value(at: prices[$1.assetId] ?? $1.entryPrice) }
    }

    func maxMargin(leverage: Double) -> Double {
        max(0, cash / (1 + leverage * Self.feeRate))
    }

    // MARK: Handeln

    func open(asset: Asset, side: Side, leverage: Double, spot: Bool, margin: Double, price: Double?) throws {
        guard let price, price > 0 else { throw TradeError.noPrice }
        guard margin > 0 else { throw TradeError.amount }
        let notional = margin * leverage
        let fee = notional * Self.feeRate
        guard margin + fee <= cash + 0.000001 else { throw TradeError.funds }
        cash = max(0, cash - margin - fee)
        let p = Position(assetId: asset.id, side: side, leverage: leverage, spot: spot,
                         margin: margin, entryPrice: price, quantity: notional / price, openedAt: Date())
        positions.insert(p, at: 0)
        notice = "✅ \(asset.name) · \(p.label) eröffnet"
        save()
    }

    func close(_ pos: Position, price: Double, liquidated: Bool = false) {
        guard let idx = positions.firstIndex(where: { $0.id == pos.id }) else { return }
        positions.remove(at: idx)
        let gross = liquidated ? 0 : pos.value(at: price)
        let fee = liquidated ? 0 : min(gross, pos.quantity * price * Self.feeRate)
        let back = gross - fee
        cash += back
        history.insert(ClosedTrade(assetId: pos.assetId, label: pos.label, margin: pos.margin,
                                   entryPrice: pos.entryPrice, exitPrice: price, pnl: back - pos.margin,
                                   openedAt: pos.openedAt, closedAt: Date(), liquidated: liquidated), at: 0)
        if history.count > 500 { history.removeLast(history.count - 500) }
        save()
    }

    // MARK: Live-Tick

    func tick(_ prices: [String: Double]) {
        var changed = false
        for p in positions {
            guard let liq = p.liquidationPrice, let price = prices[p.assetId] else { continue }
            let hit = p.side == .long ? price <= liq : price >= liq
            if hit {
                close(p, price: liq, liquidated: true)
                let name = Catalog.asset(p.assetId)?.name ?? p.assetId
                notice = "⚠️ \(name) · \(p.label) wurde liquidiert"
                changed = true
            }
        }
        let now = Date()
        if let last = valueHistory.last, now.timeIntervalSince(last.t) < 60 {
            if changed { save() }
            return
        }
        valueHistory.append(ValuePoint(t: now, v: equity(prices)))
        if valueHistory.count > 3000 { valueHistory.removeFirst(valueHistory.count - 3000) }
        save()
    }
}
