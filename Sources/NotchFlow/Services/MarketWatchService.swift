import Combine
import Foundation
import SwiftUI

enum MarketAssetKind: String, Codable, CaseIterable, Identifiable {
    case stock = "Stock"
    case crypto = "Crypto"

    var id: String { rawValue }
}

struct MarketWatchItem: Identifiable, Codable, Equatable {
    let id: UUID
    var symbol: String          // Normalized display symbol: "AAPL", "0700.HK", "BTC"
    var displayName: String
    var kind: MarketAssetKind
    var price: Double?
    var changePercent: Double?
    var currencyCode: String
    var sparkline: [Double]
    var isPinnedToNotch: Bool
    var lastUpdated: Date?
    var errorMessage: String?

    var isPositive: Bool {
        (changePercent ?? 0) >= 0
    }

    var trendColor: Color {
        guard let change = changePercent else { return .white.opacity(0.65) }
        return change >= 0
            ? Color(red: 0.26, green: 0.84, blue: 0.52)
            : Color(red: 0.96, green: 0.36, blue: 0.36)
    }

    var currencyPrefix: String {
        switch currencyCode.uppercased() {
        case "USD", "USDT": return "$"
        case "HKD": return "HK$"
        case "CNY", "CNH", "JPY": return "¥"
        case "EUR": return "€"
        case "GBP": return "£"
        case "TWD": return "NT$"
        case "KRW": return "₩"
        case "AUD": return "A$"
        case "CAD": return "C$"
        case "SGD": return "S$"
        case "CHF": return "CHF "
        default: return currencyCode.isEmpty ? "$" : "\(currencyCode) "
        }
    }

    var formattedPrice: String {
        guard let price = price else { return "—" }
        let absP = abs(price)
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = true
        if absP >= 1000 {
            formatter.minimumFractionDigits = 0
            formatter.maximumFractionDigits = absP >= 10000 ? 0 : 2
        } else if absP >= 1 {
            formatter.minimumFractionDigits = 2
            formatter.maximumFractionDigits = 2
        } else if absP >= 0.01 {
            formatter.minimumFractionDigits = 4
            formatter.maximumFractionDigits = 4
        } else {
            formatter.minimumFractionDigits = 6
            formatter.maximumFractionDigits = 6
        }
        let numStr = formatter.string(from: NSNumber(value: price)) ?? String(format: "%.2f", price)
        return "\(currencyPrefix)\(numStr)"
    }

    var formattedChange: String {
        guard let change = changePercent else { return "--" }
        let sign = change >= 0 ? "+" : ""
        return String(format: "%@%.2f%%", sign, change)
    }
}

// MARK: - Defensive Public API Response DTOs

private struct BinanceTicker24h: Decodable {
    let symbol: String?
    let lastPrice: String?
    let priceChangePercent: String?
}

private struct YahooChartResponse: Decodable {
    let chart: YahooChartBody?
}

private struct YahooChartBody: Decodable {
    let result: [YahooChartResult]?
}

private struct YahooChartResult: Decodable {
    let meta: YahooChartMeta?
    let indicators: YahooChartIndicators?
}

private struct YahooChartMeta: Decodable {
    let currency: String?
    let symbol: String?
    let shortName: String?
    let longName: String?
    let regularMarketPrice: Double?
    let chartPreviousClose: Double?
    let previousClose: Double?
}

private struct YahooChartIndicators: Decodable {
    let quote: [YahooQuoteSeries]?
}

private struct YahooQuoteSeries: Decodable {
    let close: [Double?]?
}

// MARK: - MarketWatchService

final class MarketWatchService: ObservableObject {
    @Published private(set) var items: [MarketWatchItem] = []
    @Published private(set) var isRefreshing: Bool = false
    @Published private(set) var lastRefreshDate: Date?
    @Published var addErrorMessage: String?

    var pinnedNotchItem: MarketWatchItem? {
        items.first(where: { $0.isPinnedToNotch })
    }

    private let storageKey = "notchflow.marketWatch.v1"
    private var refreshTimer: Timer?
    private var activeTask: Task<Void, Never>?

    private let urlSession: URLSession = {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 8
        config.timeoutIntervalForResource = 12
        config.httpAdditionalHeaders = [
            "User-Agent": "Mozilla/5.0 (Macintosh; Intel Mac OS X 14_0) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Safari/605.1.15",
            "Accept": "application/json"
        ]
        return URLSession(configuration: config)
    }()

    private static let knownCryptoSymbols: [String: String] = [
        "BTC": "Bitcoin",
        "ETH": "Ethereum",
        "SOL": "Solana",
        "BNB": "BNB",
        "XRP": "XRP",
        "DOGE": "Dogecoin",
        "ADA": "Cardano",
        "AVAX": "Avalanche",
        "LINK": "Chainlink",
        "SUI": "Sui",
        "TON": "Toncoin",
        "DOT": "Polkadot",
        "LTC": "Litecoin",
        "SHIB": "Shiba Inu",
        "PEPE": "Pepe",
        "UNI": "Uniswap",
        "ATOM": "Cosmos",
        "NEAR": "NEAR",
        "APT": "Aptos",
        "ARB": "Arbitrum",
        "OP": "Optimism",
        "TRX": "TRON",
        "BCH": "Bitcoin Cash",
        "USDT": "Tether",
        "USDC": "USD Coin",
        "HYPE": "Hyperliquid"
    ]

    static let quickPresets: [(symbol: String, name: String, kind: MarketAssetKind)] = [
        ("TSLA", "Tesla", .stock),
        ("MSFT", "Microsoft", .stock),
        ("9988.HK", "Alibaba HK", .stock),
        ("^HSI", "Hang Seng", .stock),
        ("DOGE", "Dogecoin", .crypto),
        ("XRP", "XRP", .crypto),
        ("BNB", "BNB", .crypto)
    ]

    init() {
        loadItems()
        startAutoRefresh()
        refreshAll()
    }

    deinit {
        refreshTimer?.invalidate()
        activeTask?.cancel()
    }

    // MARK: - Watchlist Management

    func addTicker(raw: String, preferredKind: MarketAssetKind) {
        addErrorMessage = nil
        let normalized = Self.normalizeInput(raw, preferredKind: preferredKind)
        guard !normalized.symbol.isEmpty else {
            addErrorMessage = "Enter a stock or crypto ticker"
            return
        }

        if items.contains(where: { $0.symbol.caseInsensitiveCompare(normalized.symbol) == .orderedSame && $0.kind == normalized.kind }) {
            addErrorMessage = "\(normalized.symbol) is already in your watchlist"
            return
        }

        let newItem = MarketWatchItem(
            id: UUID(),
            symbol: normalized.symbol,
            displayName: normalized.defaultName,
            kind: normalized.kind,
            price: nil,
            changePercent: nil,
            currencyCode: normalized.symbol.hasSuffix(".HK") ? "HKD" : "USD",
            sparkline: [],
            isPinnedToNotch: false,
            lastUpdated: nil,
            errorMessage: nil
        )

        items.insert(newItem, at: 0)
        persistItems()

        Task { [weak self] in
            guard let self = self else { return }
            let fetched = await self.fetchQuote(for: newItem)
            await MainActor.run {
                if let idx = self.items.firstIndex(where: { $0.id == newItem.id }) {
                    self.items[idx] = fetched
                    self.persistItems()
                    if fetched.price == nil {
                        self.addErrorMessage = "Couldn't find quote for \(newItem.symbol)"
                    }
                }
            }
        }
    }

    func removeItem(_ id: UUID) {
        items.removeAll { $0.id == id }
        persistItems()
    }

    func togglePin(_ id: UUID) {
        guard let idx = items.firstIndex(where: { $0.id == id }) else { return }
        let nextState = !items[idx].isPinnedToNotch
        for i in items.indices {
            items[i].isPinnedToNotch = false
        }
        items[idx].isPinnedToNotch = nextState
        persistItems()
    }

    func refreshIfStale(maxAge: TimeInterval = 25) {
        if let last = lastRefreshDate, Date().timeIntervalSince(last) < maxAge {
            return
        }
        refreshAll()
    }

    func refreshAll() {
        guard !items.isEmpty else { return }
        activeTask?.cancel()
        isRefreshing = true
        let snapshot = items

        activeTask = Task { [weak self] in
            guard let self = self else { return }
            var results: [UUID: MarketWatchItem] = [:]

            await withTaskGroup(of: (UUID, MarketWatchItem).self) { group in
                for item in snapshot {
                    group.addTask {
                        let updated = await self.fetchQuote(for: item)
                        return (item.id, updated)
                    }
                }
                for await (id, updated) in group {
                    results[id] = updated
                }
            }

            if Task.isCancelled { return }

            await MainActor.run {
                for i in self.items.indices {
                    let current = self.items[i]
                    if var updated = results[current.id] {
                        // Preserve pin status in case user toggled while refreshing
                        updated.isPinnedToNotch = current.isPinnedToNotch
                        self.items[i] = updated
                    }
                }
                self.isRefreshing = false
                self.lastRefreshDate = Date()
                self.persistItems()
            }
        }
    }

    // MARK: - Polling

    private func startAutoRefresh() {
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 45, repeats: true) { [weak self] _ in
            self?.refreshAll()
        }
    }

    // MARK: - Input Normalization

    private static func normalizeInput(
        _ raw: String,
        preferredKind: MarketAssetKind
    ) -> (symbol: String, kind: MarketAssetKind, defaultName: String) {
        var cleaned = raw
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .uppercased()
            .replacingOccurrences(of: " ", with: "")

        guard !cleaned.isEmpty else { return ("", preferredKind, "") }

        var kind = preferredKind

        // Handle explicit crypto pair inputs like BTC-USD, ETHUSDT, SOL/USD
        if cleaned.hasSuffix("-USD") || cleaned.hasSuffix("/USD") {
            cleaned = String(cleaned.dropLast(4))
            kind = .crypto
        } else if cleaned.hasSuffix("USDT") && cleaned.count > 4 {
            cleaned = String(cleaned.dropLast(4))
            kind = .crypto
        } else if knownCryptoSymbols[cleaned] != nil {
            kind = .crypto
        }

        // Friendly Hong Kong stock code handling: e.g. "700.HK" -> "0700.HK", "0700" -> "0700.HK"
        if kind == .stock {
            if cleaned.hasSuffix(".HK") {
                let prefix = String(cleaned.dropLast(3))
                if !prefix.isEmpty, prefix.allSatisfy(\.isNumber), prefix.count < 4 {
                    cleaned = String(repeating: "0", count: 4 - prefix.count) + prefix + ".HK"
                }
            } else if cleaned.allSatisfy(\.isNumber), cleaned.count >= 1 && cleaned.count <= 5 {
                let padded = cleaned.count < 4
                    ? String(repeating: "0", count: 4 - cleaned.count) + cleaned
                    : cleaned
                cleaned = "\(padded).HK"
            }
        }

        let defaultName = kind == .crypto
            ? (knownCryptoSymbols[cleaned] ?? "\(cleaned) Crypto")
            : cleaned

        return (cleaned, kind, defaultName)
    }

    // MARK: - Live Quote Fetchers (Zero API Keys)

    private func fetchQuote(for item: MarketWatchItem) async -> MarketWatchItem {
        switch item.kind {
        case .crypto:
            if let binance = await fetchBinanceCrypto(for: item) {
                return binance
            }
            if let yahoo = await fetchYahooChart(symbol: "\(item.symbol)-USD", baseItem: item) {
                return yahoo
            }
        case .stock:
            if let yahoo = await fetchYahooChart(symbol: item.symbol, baseItem: item) {
                return yahoo
            }
        }

        var failed = item
        failed.errorMessage = item.price == nil ? "Unavailable" : nil
        return failed
    }

    private func fetchBinanceCrypto(for item: MarketWatchItem) async -> MarketWatchItem? {
        let pair = "\(item.symbol)USDT"
        guard let tickerURL = URL(string: "https://data-api.binance.vision/api/v3/ticker/24hr?symbol=\(pair)") else {
            return nil
        }

        do {
            let (data, response) = try await urlSession.data(from: tickerURL)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                return nil
            }
            let decoded = try JSONDecoder().decode(BinanceTicker24h.self, from: data)
            guard let priceStr = decoded.lastPrice, let price = Double(priceStr) else {
                return nil
            }
            let pct = decoded.priceChangePercent.flatMap(Double.init)

            // Fetch lightweight 24h hourly close sparkline
            let sparkline = await fetchBinanceSparkline(pair: pair)

            var updated = item
            updated.price = price
            updated.changePercent = pct
            updated.currencyCode = "USD"
            if !sparkline.isEmpty {
                updated.sparkline = sparkline
            }
            updated.displayName = Self.knownCryptoSymbols[item.symbol] ?? item.displayName
            updated.lastUpdated = Date()
            updated.errorMessage = nil
            return updated
        } catch {
            return nil
        }
    }

    private func fetchBinanceSparkline(pair: String) async -> [Double] {
        guard let url = URL(string: "https://data-api.binance.vision/api/v3/klines?symbol=\(pair)&interval=1h&limit=24") else {
            return []
        }
        do {
            let (data, response) = try await urlSession.data(from: url)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                return []
            }
            guard let rows = try JSONSerialization.jsonObject(with: data) as? [[Any]] else {
                return []
            }
            return rows.compactMap { row -> Double? in
                guard row.count > 4 else { return nil }
                if let str = row[4] as? String { return Double(str) }
                if let num = row[4] as? Double { return num }
                return nil
            }
        } catch {
            return []
        }
    }

    private func fetchYahooChart(symbol: String, baseItem: MarketWatchItem) async -> MarketWatchItem? {
        guard let encoded = symbol.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) else {
            return nil
        }

        let hosts = ["query1.finance.yahoo.com", "query2.finance.yahoo.com"]
        for host in hosts {
            guard let url = URL(string: "https://\(host)/v8/finance/chart/\(encoded)?interval=15m&range=1d") else {
                continue
            }
            do {
                let (data, response) = try await urlSession.data(from: url)
                guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                    continue
                }
                let decoded = try JSONDecoder().decode(YahooChartResponse.self, from: data)
                guard let first = decoded.chart?.result?.first,
                      let meta = first.meta,
                      let price = meta.regularMarketPrice else {
                    continue
                }

                let prevClose = meta.chartPreviousClose ?? meta.previousClose
                let changePct: Double?
                if let prev = prevClose, prev > 0 {
                    changePct = ((price - prev) / prev) * 100.0
                } else {
                    changePct = baseItem.changePercent
                }

                let closes = (first.indicators?.quote?.first?.close ?? []).compactMap { $0 }
                let sampledSparkline = downsample(closes, maxPoints: 28)

                var updated = baseItem
                updated.price = price
                updated.changePercent = changePct
                updated.currencyCode = meta.currency ?? baseItem.currencyCode
                if let name = meta.shortName ?? meta.longName, !name.isEmpty {
                    // Keep short clean names for crypto (Yahoo returns "Bitcoin USD")
                    if baseItem.kind == .crypto {
                        updated.displayName = Self.knownCryptoSymbols[baseItem.symbol]
                            ?? name.replacingOccurrences(of: " USD", with: "")
                    } else {
                        updated.displayName = name
                    }
                }
                if !sampledSparkline.isEmpty {
                    updated.sparkline = sampledSparkline
                }
                updated.lastUpdated = Date()
                updated.errorMessage = nil
                return updated
            } catch {
                continue
            }
        }
        return nil
    }

    private func downsample(_ values: [Double], maxPoints: Int) -> [Double] {
        guard values.count > maxPoints, maxPoints > 2 else { return values }
        let strideStep = Double(values.count - 1) / Double(maxPoints - 1)
        return (0..<maxPoints).map { idx in
            let pos = Int(round(Double(idx) * strideStep))
            return values[min(values.count - 1, max(0, pos))]
        }
    }

    // MARK: - Persistence

    private func loadItems() {
        if let data = UserDefaults.standard.data(forKey: storageKey),
           let decoded = try? JSONDecoder().decode([MarketWatchItem].self, from: data),
           !decoded.isEmpty {
            self.items = decoded
            return
        }

        // Starter watchlist tailored for US + Hong Kong stocks & major crypto
        self.items = [
            MarketWatchItem(
                id: UUID(), symbol: "AAPL", displayName: "Apple Inc.", kind: .stock,
                price: nil, changePercent: nil, currencyCode: "USD", sparkline: [],
                isPinnedToNotch: false, lastUpdated: nil, errorMessage: nil
            ),
            MarketWatchItem(
                id: UUID(), symbol: "NVDA", displayName: "NVIDIA", kind: .stock,
                price: nil, changePercent: nil, currencyCode: "USD", sparkline: [],
                isPinnedToNotch: false, lastUpdated: nil, errorMessage: nil
            ),
            MarketWatchItem(
                id: UUID(), symbol: "0700.HK", displayName: "Tencent", kind: .stock,
                price: nil, changePercent: nil, currencyCode: "HKD", sparkline: [],
                isPinnedToNotch: false, lastUpdated: nil, errorMessage: nil
            ),
            MarketWatchItem(
                id: UUID(), symbol: "BTC", displayName: "Bitcoin", kind: .crypto,
                price: nil, changePercent: nil, currencyCode: "USD", sparkline: [],
                isPinnedToNotch: false, lastUpdated: nil, errorMessage: nil
            ),
            MarketWatchItem(
                id: UUID(), symbol: "ETH", displayName: "Ethereum", kind: .crypto,
                price: nil, changePercent: nil, currencyCode: "USD", sparkline: [],
                isPinnedToNotch: false, lastUpdated: nil, errorMessage: nil
            ),
            MarketWatchItem(
                id: UUID(), symbol: "SOL", displayName: "Solana", kind: .crypto,
                price: nil, changePercent: nil, currencyCode: "USD", sparkline: [],
                isPinnedToNotch: false, lastUpdated: nil, errorMessage: nil
            )
        ]
    }

    private func persistItems() {
        if let data = try? JSONEncoder().encode(items) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }
}
