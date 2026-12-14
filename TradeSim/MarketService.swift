import Foundation

/// Live-Kurse: Krypto über Binance-WebSocket (Sekundentakt), Aktien über Yahoo Finance – beides im Sekundentakt.
/// Alle Preise werden in Euro umgerechnet (USD → EUR über den Live-Kurs EURUSDT).
@MainActor
final class MarketService: ObservableObject {
    @Published private(set) var quotes: [String: Quote] = [:]
    @Published private(set) var connected = false

    private var cryptoRaw: [String: (c: Double, o: Double)] = [:]          // in USDT
    private var stockRaw: [String: (p: Double, prev: Double, usd: Bool)] = [:]
    private var usdPerEur: Double = 1.08

    private var ws: URLSessionWebSocketTask?
    private var lastMessage = Date.distantPast
    private var timers: [Timer] = []
    private let session: URLSession
    private let symbolToId: [String: String]

    init() {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 15
        session = URLSession(configuration: cfg)
        var map: [String: String] = [:]
        for a in Catalog.crypto { if let s = a.binanceSymbol { map[s] = a.id } }
        symbolToId = map
    }

    func price(_ id: String) -> Double? { quotes[id]?.price }

    // MARK: Start / Reconnect

    func start() {
        guard timers.isEmpty else { return }
        Task { await loadCryptoREST(); await pollStocks() }
        connectWS()
        timers.append(Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor in await self?.pollStocksIfIdle() }
        })
        timers.append(Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.watchdog() }
        })
    }

    func reconnect() {
        guard !timers.isEmpty else { return }
        connectWS()
        Task { await loadCryptoREST(); await pollStocks() }
    }

    private func watchdog() {
        if Date().timeIntervalSince(lastMessage) > 12 {
            connected = false
            reconnect()
        }
    }

    // MARK: Binance WebSocket

    private func connectWS() {
        ws?.cancel(with: .goingAway, reason: nil)
        let syms = Catalog.crypto.compactMap { $0.binanceSymbol } + ["EURUSDT"]
        let streams = syms.map { "\($0.lowercased())@miniTicker" }.joined(separator: "/")
        guard let url = URL(string: "wss://stream.binance.com:9443/stream?streams=\(streams)") else { return }
        let task = session.webSocketTask(with: url)
        ws = task
        lastMessage = Date()
        task.resume()
        receive(task)
    }

    private func receive(_ task: URLSessionWebSocketTask) {
        task.receive { [weak self] result in
            Task { @MainActor in
                guard let self, self.ws === task else { return }
                switch result {
                case .success(let msg):
                    self.connected = true
                    self.lastMessage = Date()
                    switch msg {
                    case .string(let s): self.handle(Data(s.utf8))
                    case .data(let d): self.handle(d)
                    @unknown default: break
                    }
                    self.receive(task)
                case .failure:
                    self.connected = false
                }
            }
        }
    }

    private func handle(_ data: Data) {
        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let d = obj["data"] as? [String: Any],
              let s = d["s"] as? String,
              let c = Double(d["c"] as? String ?? ""),
              let o = Double(d["o"] as? String ?? "") else { return }
        if s == "EURUSDT" {
            usdPerEur = c
            recomputeAll()
        } else if let id = symbolToId[s] {
            cryptoRaw[id] = (c, o)
            quotes[id] = cryptoQuote(c, o)
        }
    }

    private func cryptoQuote(_ c: Double, _ o: Double) -> Quote {
        Quote(price: c / usdPerEur, change: o > 0 ? (c - o) / o : 0)
    }

    private func recomputeAll() {
        var q = quotes
        for (id, r) in cryptoRaw { q[id] = cryptoQuote(r.c, r.o) }
        for (id, r) in stockRaw { q[id] = stockQuote(r) }
        quotes = q
    }

    // MARK: Binance REST (Startwerte + Charts)

    private func loadCryptoREST() async {
        let syms = Catalog.crypto.compactMap { $0.binanceSymbol } + ["EURUSDT"]
        let json = "[" + syms.map { "\"\($0)\"" }.joined(separator: ",") + "]"
        guard let enc = json.addingPercentEncoding(withAllowedCharacters: .alphanumerics),
              let url = URL(string: "https://api.binance.com/api/v3/ticker/24hr?symbols=\(enc)"),
              let res = try? await session.data(from: url),
              let arr = try? JSONSerialization.jsonObject(with: res.0) as? [[String: Any]] else { return }
        for t in arr {
            guard let s = t["symbol"] as? String,
                  let c = Double(t["lastPrice"] as? String ?? ""),
                  let o = Double(t["openPrice"] as? String ?? "") else { continue }
            if s == "EURUSDT" { usdPerEur = c } else if let id = symbolToId[s] { cryptoRaw[id] = (c, o) }
        }
        recomputeAll()
    }

    // MARK: Yahoo Finance (Aktien)

    private struct YChart: Decodable { let chart: YC }
    private struct YC: Decodable { let result: [YR]? }
    private struct YR: Decodable { let meta: YMeta; let timestamp: [Double]?; let indicators: YInd? }
    private struct YMeta: Decodable {
        let regularMarketPrice: Double?
        let chartPreviousClose: Double?
        let previousClose: Double?
        let currency: String?
    }
    private struct YInd: Decodable { let quote: [YQ]? }
    private struct YQ: Decodable { let close: [Double?]? }

    private nonisolated static func yahoo(_ symbol: String, range: String, interval: String, host: String = "query1") async -> YR? {
        guard let url = URL(string: "https://\(host).finance.yahoo.com/v8/finance/chart/\(symbol)?range=\(range)&interval=\(interval)") else { return nil }
        var req = URLRequest(url: url)
        req.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X)", forHTTPHeaderField: "User-Agent")
        req.timeoutInterval = 8
        req.cachePolicy = .reloadIgnoringLocalCacheData
        guard let res = try? await URLSession.shared.data(for: req),
              let chart = try? JSONDecoder().decode(YChart.self, from: res.0) else { return nil }
        return chart.chart.result?.first
    }

    private var stockPollRunning = false
    private var stockBackoffUntil = Date.distantPast
    private var stockHost = 0

    /// Wird jede Sekunde aufgerufen; überspringt, falls die letzte Abfrage noch läuft
    /// oder Yahoo gerade bremst (dann kurze Pause).
    private func pollStocksIfIdle() async {
        guard !stockPollRunning, Date() >= stockBackoffUntil else { return }
        await pollStocks()
    }

    func pollStocks() async {
        stockPollRunning = true
        defer { stockPollRunning = false }
        stockHost += 1
        let host = stockHost % 2 == 0 ? "query1" : "query2"
        let jobs: [(String, String)] = Catalog.stocks.compactMap { a in a.yahooSymbol.map { (a.id, $0) } }
        let results: [(String, Double, Double, Bool)] = await withTaskGroup(of: (String, Double, Double, Bool)?.self) { group in
            for (id, y) in jobs {
                group.addTask {
                    guard let r = await MarketService.yahoo(y, range: "1d", interval: "1m", host: host),
                          let p = r.meta.regularMarketPrice else { return nil }
                    let prev = r.meta.chartPreviousClose ?? r.meta.previousClose ?? p
                    return (id, p, prev, (r.meta.currency ?? "USD") == "USD")
                }
            }
            var out: [(String, Double, Double, Bool)] = []
            for await r in group { if let r { out.append(r) } }
            return out
        }
        if results.isEmpty && !jobs.isEmpty {
            stockBackoffUntil = Date().addingTimeInterval(5)   // vermutlich Rate-Limit
        }
        for r in results { stockRaw[r.0] = (r.1, r.2, r.3) }
        recomputeAll()
    }

    private func stockQuote(_ r: (p: Double, prev: Double, usd: Bool)) -> Quote {
        let f = r.usd ? 1 / usdPerEur : 1
        return Quote(price: r.p * f, change: r.prev > 0 ? (r.p - r.prev) / r.prev : 0)
    }

    // MARK: Historie für Charts

    func history(for a: Asset, range: ChartRange) async -> [PricePoint] {
        switch a.kind {
        case .crypto:
            guard let sym = a.binanceSymbol else { return [] }
            let (interval, limit): (String, Int) = {
                switch range {
                case .day: return ("5m", 288)
                case .week: return ("1h", 168)
                case .month: return ("4h", 180)
                case .year: return ("1d", 365)
                }
            }()
            guard let url = URL(string: "https://api.binance.com/api/v3/klines?symbol=\(sym)&interval=\(interval)&limit=\(limit)"),
                  let res = try? await session.data(from: url),
                  let arr = try? JSONSerialization.jsonObject(with: res.0) as? [[Any]] else { return [] }
            let f = usdPerEur
            return arr.compactMap { k in
                guard k.count > 4,
                      let t = (k[0] as? NSNumber)?.doubleValue,
                      let c = Double(k[4] as? String ?? "") else { return nil }
                return PricePoint(t: Date(timeIntervalSince1970: t / 1000), p: c / f)
            }
        case .stock:
            guard let sym = a.yahooSymbol else { return [] }
            let (r, i): (String, String) = {
                switch range {
                case .day: return ("1d", "5m")
                case .week: return ("5d", "30m")
                case .month: return ("1mo", "60m")
                case .year: return ("1y", "1d")
                }
            }()
            guard let res = await MarketService.yahoo(sym, range: r, interval: i),
                  let ts = res.timestamp,
                  let closes = res.indicators?.quote?.first?.close else { return [] }
            let f = (res.meta.currency ?? "USD") == "USD" ? 1 / usdPerEur : 1
            var out: [PricePoint] = []
            for (idx, t) in ts.enumerated() where idx < closes.count {
                if let c = closes[idx] { out.append(PricePoint(t: Date(timeIntervalSince1970: t), p: c * f)) }
            }
            return out
        }
    }
}
