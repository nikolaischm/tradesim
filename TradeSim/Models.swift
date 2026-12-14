import Foundation

enum AssetKind: String, Codable, Hashable { case crypto, stock }

struct Asset: Identifiable, Hashable {
    let id: String
    let name: String
    let kind: AssetKind
    let binanceSymbol: String?   // z. B. BTCUSDT
    let yahooSymbol: String?     // z. B. AAPL oder SAP.DE
    let colorHex: String

    var maxLeverage: Int { kind == .crypto ? 100 : 20 }
    var short: String { String(id.prefix(4)) }
}

enum Catalog {
    static let crypto: [Asset] = [
        c("BTC", "Bitcoin", "F7931A"),
        c("ETH", "Ethereum", "627EEA"),
        c("SOL", "Solana", "9945FF"),
        c("XRP", "XRP", "1E88E5"),
        c("BNB", "BNB", "E5A800"),
        c("ADA", "Cardano", "0033AD"),
        c("DOGE", "Dogecoin", "C2A633"),
        c("AVAX", "Avalanche", "E84142"),
        c("LINK", "Chainlink", "2A5ADA"),
        c("DOT", "Polkadot", "E6007A"),
        c("LTC", "Litecoin", "345D9D"),
        c("PEPE", "Pepe", "3D9A3D"),
    ]

    static let stocks: [Asset] = [
        s("AAPL", "Apple", "AAPL", "555555"),
        s("MSFT", "Microsoft", "MSFT", "00A4EF"),
        s("NVDA", "NVIDIA", "NVDA", "76B900"),
        s("TSLA", "Tesla", "TSLA", "CC0000"),
        s("AMZN", "Amazon", "AMZN", "FF9900"),
        s("GOOGL", "Alphabet", "GOOGL", "4285F4"),
        s("META", "Meta", "META", "0866FF"),
        s("SAP", "SAP", "SAP.DE", "0070F2"),
        s("SIE", "Siemens", "SIE.DE", "009999"),
        s("ALV", "Allianz", "ALV.DE", "003781"),
        s("RHM", "Rheinmetall", "RHM.DE", "6B6B6B"),
        s("DTE", "Dt. Telekom", "DTE.DE", "E20074"),
    ]

    static let all = crypto + stocks
    private static let byId = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })
    static func asset(_ id: String) -> Asset? { byId[id] }

    private static func c(_ id: String, _ name: String, _ hex: String) -> Asset {
        Asset(id: id, name: name, kind: .crypto, binanceSymbol: "\(id)USDT", yahooSymbol: nil, colorHex: hex)
    }
    private static func s(_ id: String, _ name: String, _ y: String, _ hex: String) -> Asset {
        Asset(id: id, name: name, kind: .stock, binanceSymbol: nil, yahooSymbol: y, colorHex: hex)
    }
}

enum Side: String, Codable, Hashable { case long, short }

struct Position: Identifiable, Codable, Hashable {
    var id = UUID()
    let assetId: String
    let side: Side
    let leverage: Double
    let spot: Bool
    let margin: Double        // eingesetztes Geld in €
    let entryPrice: Double
    let quantity: Double
    let openedAt: Date

    var notional: Double { margin * leverage }

    func pnl(at p: Double) -> Double {
        side == .long ? quantity * (p - entryPrice) : quantity * (entryPrice - p)
    }
    func value(at p: Double) -> Double { max(0, margin + pnl(at: p)) }
    func pnlPct(at p: Double) -> Double { margin > 0 ? pnl(at: p) / margin : 0 }

    var liquidationPrice: Double? {
        guard !spot else { return nil }
        let mm = PortfolioStore.maintenance
        return side == .long
            ? entryPrice * (1 - 1 / leverage + mm)
            : entryPrice * (1 + 1 / leverage - mm)
    }

    var label: String { spot ? "Spot" : "\(side == .long ? "Long" : "Short") \(Fmt.lev(leverage))" }
}

struct ClosedTrade: Identifiable, Codable, Hashable {
    var id = UUID()
    let assetId: String
    let label: String
    let margin: Double
    let entryPrice: Double
    let exitPrice: Double
    let pnl: Double
    let openedAt: Date
    let closedAt: Date
    let liquidated: Bool
}

struct ValuePoint: Codable, Hashable {
    let t: Date
    let v: Double
}

struct PricePoint: Identifiable, Hashable {
    var id: Date { t }
    let t: Date
    let p: Double
}

struct Quote: Equatable {
    var price: Double
    var change: Double   // 24h bzw. seit Vortagesschluss
}

enum ChartRange: String, CaseIterable, Identifiable {
    case day = "1T", week = "1W", month = "1M", year = "1J"
    var id: String { rawValue }
}
