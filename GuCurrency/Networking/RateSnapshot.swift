import Foundation

/// An immutable set of rates for one base currency at one point in time.
/// `rates[X]` is units of `X` per one unit of `base`.
struct RateSnapshot: Sendable, Equatable {
    let base: CurrencyCode
    let date: Date
    let rates: [String: Decimal]
}

/// A single dated rate observation for one currency pair, used for trend charts.
struct RatePoint: Sendable, Equatable, Identifiable {
    let date: Date
    let rate: Decimal
    var id: Date { date }
}

/// Historical series of a single `base`→`quote` pair.
struct RateHistory: Sendable, Equatable {
    let base: CurrencyCode
    let quote: CurrencyCode
    let points: [RatePoint]
}
