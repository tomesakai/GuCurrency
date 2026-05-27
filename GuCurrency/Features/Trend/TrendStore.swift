import Foundation
import SwiftData
import Observation

/// Loads historical series for both the base-currency pairs (base → each tracked
/// currency) and user-defined custom pairs (arbitrary A → B).
@MainActor
@Observable
final class TrendStore {
    private(set) var baseHistories: [RateHistory] = []
    private(set) var customHistories: [RateHistory] = []
    private(set) var customPairs: [CustomPair] = []
    private(set) var isLoading = false
    private(set) var statusMessage: String?

    var windowDays = 30

    private let fetcher: RateProviding
    private let preferences: SyncedPreferences
    private let context: ModelContext

    private var lastTracked: [CurrencyCode] = []

    init(fetcher: RateProviding, preferences: SyncedPreferences, context: ModelContext) {
        self.fetcher = fetcher
        self.preferences = preferences
        self.context = context
        loadCustomPairs()
    }

    func load(for currencies: [CurrencyCode]) async {
        lastTracked = currencies
        guard !isLoading else { return }
        isLoading = true
        defer { isLoading = false }

        let base = preferences.baseCurrency
        let quotes = currencies.filter { $0 != base }

        baseHistories = await histories(for: quotes.map { (base, $0) })
        customHistories = await histories(for: customPairs.map { ($0.base, $0.quote) })

        let attempted = quotes.count + customPairs.count
        let loaded = baseHistories.count + customHistories.count
        if attempted == 0 {
            statusMessage = String(localized: "No history data")
        } else if loaded == 0 {
            statusMessage = String(localized: "Failed to load history")
        } else {
            statusMessage = nil
        }
    }

    // MARK: Custom pair editing

    func addCustomPair(base: CurrencyCode, quote: CurrencyCode) {
        guard base != quote,
              !customPairs.contains(where: { $0.baseCode == base.code && $0.quoteCode == quote.code })
        else { return }
        context.insert(CustomPair(baseCode: base.code, quoteCode: quote.code, sortIndex: customPairs.count))
        try? context.save()
        loadCustomPairs()
        Task { await reload() }
    }

    func removeCustomPair(base: CurrencyCode, quote: CurrencyCode) {
        for pair in customPairs where pair.baseCode == base.code && pair.quoteCode == quote.code {
            context.delete(pair)
        }
        try? context.save()
        loadCustomPairs()
        Task { await reload() }
    }

    // MARK: Private

    private func reload() async { await load(for: lastTracked) }

    private func loadCustomPairs() {
        let descriptor = FetchDescriptor<CustomPair>(sortBy: [SortDescriptor(\.sortIndex)])
        customPairs = (try? context.fetch(descriptor)) ?? []
    }

    /// Fetches each pair independently so one network failure can't blank the
    /// whole screen — partial results still render.
    private func histories(for pairs: [(CurrencyCode, CurrencyCode)]) async -> [RateHistory] {
        var loaded: [RateHistory] = []
        for (base, quote) in pairs {
            if let history = try? await fetcher.history(base: base, quote: quote, days: windowDays),
               !history.points.isEmpty {
                loaded.append(history)
            }
        }
        return loaded
    }
}
