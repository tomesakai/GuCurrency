import Foundation

/// Converts amounts between currencies by routing every value through a single
/// base currency (the Single Source of Truth), turning the otherwise O(N²)
/// pairwise problem into O(N). Pure and `Sendable`; no UI dependency.
///
/// Rate convention: `rates[X]` is the number of units of `X` per one unit of
/// `base`. The base currency itself always has an implicit rate of 1.
struct CurrencyCalculationEngine: Sendable, Equatable {
    let base: CurrencyCode
    private let rates: [String: Decimal]

    init(base: CurrencyCode, rates: [String: Decimal]) {
        self.base = base
        var table = rates
        table[base.code] = 1
        self.rates = table
    }

    init(snapshot: RateSnapshot) {
        self.init(base: snapshot.base, rates: snapshot.rates)
    }

    func rate(for currency: CurrencyCode) -> Decimal? {
        rates[currency.code]
    }

    var availableCurrencies: [CurrencyCode] {
        rates.keys.map(CurrencyCode.init).sorted()
    }

    /// Converts `amount` of `source` into `target`. Returns `nil` if either
    /// currency is missing from the rate table.
    func convert(_ amount: Decimal, from source: CurrencyCode, to target: CurrencyCode) -> Decimal? {
        guard let baseValue = baseValue(of: amount, in: source) else { return nil }
        return value(ofBase: baseValue, in: target)
    }

    /// The amount expressed in the base currency — the canonical intermediate.
    func baseValue(of amount: Decimal, in currency: CurrencyCode) -> Decimal? {
        guard let rate = rates[currency.code], rate != 0 else { return nil }
        return amount / rate
    }

    /// Projects a base-currency value into a target currency.
    func value(ofBase baseValue: Decimal, in currency: CurrencyCode) -> Decimal? {
        guard let rate = rates[currency.code] else { return nil }
        return baseValue * rate
    }

    /// Given one driving amount, returns the equivalent value for each requested
    /// currency in a single base-routed pass.
    func project(
        amount: Decimal,
        from source: CurrencyCode,
        onto currencies: [CurrencyCode]
    ) -> [CurrencyCode: Decimal] {
        guard let baseValue = baseValue(of: amount, in: source) else { return [:] }
        var result: [CurrencyCode: Decimal] = [:]
        for currency in currencies {
            if let projected = value(ofBase: baseValue, in: currency) {
                result[currency] = projected
            }
        }
        return result
    }
}
