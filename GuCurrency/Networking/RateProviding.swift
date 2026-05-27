import Foundation

/// Abstraction over a remote rate source so the live `URLSession` implementation
/// can be swapped for a deterministic stub in tests and previews.
protocol RateProviding: Sendable {
    /// Latest rates for `base` covering `symbols` (all catalog currencies if empty).
    func latestRates(base: CurrencyCode, symbols: [CurrencyCode]) async throws -> RateSnapshot

    /// Daily history of a single pair across the trailing `days` window.
    func history(base: CurrencyCode, quote: CurrencyCode, days: Int) async throws -> RateHistory
}
