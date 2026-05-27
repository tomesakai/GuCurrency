import Foundation

/// Deterministic offline `RateProviding` for SwiftUI previews and tests.
struct StubRateFetcher: RateProviding {
    var base: CurrencyCode = .usd
    var fixedRates: [String: Decimal] = [
        "USD": 1, "EUR": Decimal(0.92), "JPY": Decimal(156.4),
        "GBP": Decimal(0.79), "AUD": Decimal(1.51), "CAD": Decimal(1.37)
    ]

    func latestRates(base: CurrencyCode, symbols: [CurrencyCode]) async throws -> RateSnapshot {
        RateSnapshot(base: base, date: .now, rates: fixedRates)
    }

    func history(base: CurrencyCode, quote: CurrencyCode, days: Int) async throws -> RateHistory {
        let anchor = fixedRates[quote.code] ?? 1
        let points = (0..<max(days, 1)).map { offset -> RatePoint in
            let date = Calendar.current.date(byAdding: .day, value: -offset, to: .now) ?? .now
            let wobble = Decimal(sin(Double(offset) / 4) * 0.03)
            return RatePoint(date: date, rate: anchor + anchor * wobble)
        }
        return RateHistory(base: base, quote: quote, points: points.reversed())
    }
}
