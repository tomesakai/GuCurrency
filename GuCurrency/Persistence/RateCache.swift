import Foundation
import SwiftData

/// Reads and writes `CachedRate` rows so the calculation engine can be rebuilt
/// offline. Operates on a `ModelContext` supplied by the caller (main actor).
@MainActor
struct RateCache {
    let context: ModelContext

    /// Persists a freshly fetched snapshot, replacing any prior rows for its base.
    func store(_ snapshot: RateSnapshot) {
        let base = snapshot.base.code
        let existing = (try? context.fetch(
            FetchDescriptor<CachedRate>(predicate: #Predicate { $0.base == base })
        )) ?? []
        for row in existing { context.delete(row) }

        for (code, rate) in snapshot.rates {
            context.insert(CachedRate(base: base, code: code, rate: rate, fetchedAt: snapshot.date))
        }
        try? context.save()
    }

    /// Rebuilds an engine from cached rows for the given base, if any exist.
    func loadEngine(base: CurrencyCode) -> CurrencyCalculationEngine? {
        let code = base.code
        let rows = (try? context.fetch(
            FetchDescriptor<CachedRate>(predicate: #Predicate { $0.base == code })
        )) ?? []
        guard !rows.isEmpty else { return nil }
        let rates = Dictionary(rows.map { ($0.code, $0.rate) }, uniquingKeysWith: { first, _ in first })
        return CurrencyCalculationEngine(base: base, rates: rates)
    }

    /// Timestamp of the most recent cached row, used to show data freshness.
    func lastUpdated(base: CurrencyCode) -> Date? {
        let code = base.code
        var descriptor = FetchDescriptor<CachedRate>(predicate: #Predicate { $0.base == code })
        descriptor.sortBy = [SortDescriptor(\.fetchedAt, order: .reverse)]
        descriptor.fetchLimit = 1
        return (try? context.fetch(descriptor))?.first?.fetchedAt
    }
}
