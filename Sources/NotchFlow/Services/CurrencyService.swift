import Combine
import Foundation

struct CurrencyInfo: Identifiable, Hashable {
    let code: String
    let name: String
    let symbol: String
    let flag: String

    var id: String { code }

    static let supported: [CurrencyInfo] = [
        CurrencyInfo(code: "HKD", name: "Hong Kong Dollar", symbol: "HK$", flag: "🇭🇰"),
        CurrencyInfo(code: "USD", name: "US Dollar", symbol: "$", flag: "🇺🇸"),
        CurrencyInfo(code: "JPY", name: "Japanese Yen", symbol: "¥", flag: "🇯🇵"),
        CurrencyInfo(code: "CNY", name: "Chinese Yuan", symbol: "¥", flag: "🇨🇳"),
        CurrencyInfo(code: "EUR", name: "Euro", symbol: "€", flag: "🇪🇺"),
        CurrencyInfo(code: "GBP", name: "British Pound", symbol: "£", flag: "🇬🇧"),
        CurrencyInfo(code: "TWD", name: "Taiwan Dollar", symbol: "NT$", flag: "🇹🇼"),
        CurrencyInfo(code: "KRW", name: "South Korean Won", symbol: "₩", flag: "🇰🇷"),
        CurrencyInfo(code: "SGD", name: "Singapore Dollar", symbol: "S$", flag: "🇸🇬"),
        CurrencyInfo(code: "AUD", name: "Australian Dollar", symbol: "A$", flag: "🇦🇺"),
        CurrencyInfo(code: "CAD", name: "Canadian Dollar", symbol: "C$", flag: "🇨🇦"),
        CurrencyInfo(code: "CHF", name: "Swiss Franc", symbol: "CHF", flag: "🇨🇭"),
        CurrencyInfo(code: "THB", name: "Thai Baht", symbol: "฿", flag: "🇹🇭"),
        CurrencyInfo(code: "MYR", name: "Malaysian Ringgit", symbol: "RM", flag: "🇲🇾"),
        CurrencyInfo(code: "NZD", name: "New Zealand Dollar", symbol: "NZ$", flag: "🇳🇿"),
        CurrencyInfo(code: "INR", name: "Indian Rupee", symbol: "₹", flag: "🇮🇳")
    ]

    static func info(for code: String) -> CurrencyInfo {
        supported.first(where: { $0.code == code }) ?? CurrencyInfo(code: code, name: code, symbol: code, flag: "💱")
    }
}

private struct ExchangeRateAPIResponse: Codable {
    let result: String?
    let time_last_update_unix: TimeInterval?
    let rates: [String: Double]?
}

private struct CachedExchangeRates: Codable {
    let fetchedAt: Date
    let rates: [String: Double]
}

final class CurrencyService: ObservableObject {
    @Published var amountText: String = "100"
    @Published var fromCode: String {
        didSet { UserDefaults.standard.set(fromCode, forKey: "notchflow.currency.from") }
    }
    @Published var toCode: String {
        didSet { UserDefaults.standard.set(toCode, forKey: "notchflow.currency.to") }
    }
    @Published private(set) var ratesUSD: [String: Double]
    @Published private(set) var lastUpdated: Date?
    @Published private(set) var isRefreshing: Bool = false
    @Published private(set) var copiedCode: String?

    private let cacheURL: URL
    private let quickCodes = ["HKD", "USD", "JPY", "CNY", "EUR", "GBP"]

    // Sensible built-in fallback rates (base USD) so converter works offline immediately
    private static let fallbackRates: [String: Double] = [
        "USD": 1.0,
        "HKD": 7.78,
        "JPY": 154.0,
        "CNY": 7.25,
        "EUR": 0.92,
        "GBP": 0.79,
        "TWD": 32.4,
        "KRW": 1390.0,
        "SGD": 1.34,
        "AUD": 1.54,
        "CAD": 1.40,
        "CHF": 0.88,
        "THB": 34.5,
        "MYR": 4.45,
        "NZD": 1.69,
        "INR": 84.5
    ]

    init() {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let dir = caches.appendingPathComponent("NotchFlow", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        cacheURL = dir.appendingPathComponent("currency_rates.json")

        fromCode = UserDefaults.standard.string(forKey: "notchflow.currency.from") ?? "HKD"
        toCode = UserDefaults.standard.string(forKey: "notchflow.currency.to") ?? "USD"
        ratesUSD = Self.fallbackRates

        loadCachedRates()
        refreshRatesIfStale()
    }

    var parsedAmount: Double {
        let cleaned = amountText
            .replacingOccurrences(of: ",", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return Double(cleaned) ?? 0
    }

    func convert(_ amount: Double, from: String, to: String) -> Double {
        guard let fromRate = ratesUSD[from], fromRate > 0,
              let toRate = ratesUSD[to], toRate > 0 else {
            return amount
        }
        return (amount / fromRate) * toRate
    }

    var convertedResult: Double {
        convert(parsedAmount, from: fromCode, to: toCode)
    }

    var unitRate: Double {
        convert(1.0, from: fromCode, to: toCode)
    }

    var quickConversions: [(info: CurrencyInfo, value: Double)] {
        let targets = quickCodes.filter { $0 != fromCode }.prefix(6)
        return targets.map { code in
            (CurrencyInfo.info(for: code), convert(parsedAmount, from: fromCode, to: code))
        }
    }

    func swapCurrencies() {
        let oldFrom = fromCode
        fromCode = toCode
        toCode = oldFrom
    }

    func markCopied(code: String) {
        copiedCode = code
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in
            if self?.copiedCode == code {
                self?.copiedCode = nil
            }
        }
    }

    func refreshRatesIfStale() {
        if let updated = lastUpdated, Date().timeIntervalSince(updated) < 6 * 3600 {
            return
        }
        refreshRates()
    }

    func refreshRates() {
        guard !isRefreshing else { return }
        guard let url = URL(string: "https://open.er-api.com/v6/latest/USD") else { return }
        isRefreshing = true

        Task { [weak self] in
            guard let self = self else { return }
            defer {
                DispatchQueue.main.async { self.isRefreshing = false }
            }
            do {
                let (data, response) = try await URLSession.shared.data(from: url)
                guard let http = response as? HTTPURLResponse, http.statusCode == 200 else { return }
                let decoded = try JSONDecoder().decode(ExchangeRateAPIResponse.self, from: data)
                guard let newRates = decoded.rates, !newRates.isEmpty else { return }
                let now = Date()
                let cached = CachedExchangeRates(fetchedAt: now, rates: newRates)
                if let encoded = try? JSONEncoder().encode(cached) {
                    try? encoded.write(to: self.cacheURL, options: .atomic)
                }
                await MainActor.run {
                    self.ratesUSD = newRates
                    self.lastUpdated = now
                }
            } catch {
                // Keep cached / fallback rates quietly
            }
        }
    }

    private func loadCachedRates() {
        guard let data = try? Data(contentsOf: cacheURL),
              let cached = try? JSONDecoder().decode(CachedExchangeRates.self, from: data) else {
            return
        }
        ratesUSD = cached.rates
        lastUpdated = cached.fetchedAt
    }

    static func formatMoney(_ value: Double, code: String) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.groupingSeparator = ","
        if code == "JPY" || code == "KRW" {
            formatter.minimumFractionDigits = 0
            formatter.maximumFractionDigits = 0
        } else {
            formatter.minimumFractionDigits = 2
            formatter.maximumFractionDigits = 2
        }
        return formatter.string(from: NSNumber(value: value)) ?? String(format: "%.2f", value)
    }
}
