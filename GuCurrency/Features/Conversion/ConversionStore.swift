import Foundation
import SwiftData
import Observation
import WidgetKit

/// View-facing state for the conversion screen. Owns the tracked-currency list,
/// the live editing expression, and the engine, and keeps every row in sync from
/// the single active input. `@MainActor` because it touches `ModelContext`.
@MainActor
@Observable
final class ConversionStore {
    private(set) var tracked: [CurrencyCode] = []
    private(set) var engine: CurrencyCalculationEngine?
    var activeCurrency: CurrencyCode = .usd
    private(set) var expression: String = ""

    private(set) var lastUpdated: Date?
    private(set) var isRefreshing = false
    private(set) var statusMessage: String?

    private let fetcher: RateProviding
    private let preferences: SyncedPreferences
    private let context: ModelContext
    private var cache: RateCache { RateCache(context: context) }

    init(fetcher: RateProviding, preferences: SyncedPreferences, context: ModelContext) {
        self.fetcher = fetcher
        self.preferences = preferences
        self.context = context
        loadTracked()
        engine = cache.loadEngine(base: preferences.baseCurrency)
        lastUpdated = cache.lastUpdated(base: preferences.baseCurrency)
        syncShared()
    }

    /// Publishes the tracked list to the App Group and refreshes widgets.
    private func syncShared() {
        SharedStore.trackedCodes = tracked
        WidgetCenter.shared.reloadAllTimelines()
    }

    // MARK: Derived values

    /// The evaluated amount currently entered, expressed in the active currency.
    var activeAmount: Decimal {
        ArithmeticEvaluator.value(of: expression) ?? 0
    }

    func value(for currency: CurrencyCode) -> Decimal {
        if currency == activeCurrency { return activeAmount }
        guard let engine else { return 0 }
        return engine.convert(activeAmount, from: activeCurrency, to: currency) ?? 0
    }

    /// What a row should render: the raw expression while it's the active field,
    /// otherwise the converted, grouped numeric value.
    func display(for currency: CurrencyCode) -> String {
        if currency == activeCurrency, !expression.isEmpty {
            return expression
        }
        return value(for: currency).formatted(
            .number.grouping(.automatic).precision(.fractionLength(0...4))
        )
    }

    var canConvert: Bool { engine != nil }

    // MARK: Keypad input

    func input(_ key: KeypadKey) {
        switch key {
        case .digit(let digit):
            expression += digit
        case .decimalPoint:
            appendDecimalPoint()
        case .operation(let glyph):
            appendOperator(glyph)
        case .delete:
            if !expression.isEmpty { expression.removeLast() }
        case .clear:
            expression = ""
        case .equals:
            if let result = ArithmeticEvaluator.value(of: expression) {
                expression = Self.plainString(result)
            }
        }
    }

    func select(_ currency: CurrencyCode) {
        guard currency != activeCurrency else { return }
        let carried = value(for: currency)
        activeCurrency = currency
        expression = carried == 0 ? "" : Self.plainString(carried)
    }

    // MARK: Tracked list editing

    func addCurrency(_ currency: CurrencyCode) {
        guard !tracked.contains(currency) else { return }
        context.insert(TrackedCurrency(code: currency.code, sortIndex: tracked.count))
        try? context.save()
        tracked.append(currency)
        syncShared()
    }

    func removeCurrencies(at offsets: IndexSet) {
        let removed = offsets.map { tracked[$0] }
        tracked.remove(atOffsets: offsets)
        deleteRows(for: removed)
        persistOrdering()
        if !tracked.contains(activeCurrency) { activeCurrency = tracked.first ?? .usd }
        syncShared()
    }

    func moveCurrencies(from source: IndexSet, to destination: Int) {
        tracked.move(fromOffsets: source, toOffset: destination)
        persistOrdering()
        syncShared()
    }

    // MARK: Refresh

    func refresh() async {
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }
        do {
            let snapshot = try await fetcher.latestRates(
                base: preferences.baseCurrency,
                symbols: CurrencyCode.catalog
            )
            engine = CurrencyCalculationEngine(snapshot: snapshot)
            lastUpdated = snapshot.date
            statusMessage = nil
            cache.store(snapshot)
            SharedStore.ratesBase = snapshot.base
            SharedStore.rates = snapshot.rates.mapValues { NSDecimalNumber(decimal: $0).doubleValue }
            WidgetCenter.shared.reloadAllTimelines()
        } catch {
            if let cached = cache.loadEngine(base: preferences.baseCurrency) {
                engine = cached
                lastUpdated = cache.lastUpdated(base: preferences.baseCurrency)
                statusMessage = String(localized: "Offline: showing cached rates")
            } else {
                statusMessage = String(localized: "Failed to fetch rates")
            }
        }
    }

    // MARK: Private

    private func loadTracked() {
        let descriptor = FetchDescriptor<TrackedCurrency>(
            sortBy: [SortDescriptor(\.sortIndex)]
        )
        let rows = (try? context.fetch(descriptor)) ?? []
        if rows.isEmpty {
            for (index, currency) in CurrencyCode.defaults.enumerated() {
                context.insert(TrackedCurrency(code: currency.code, sortIndex: index))
            }
            try? context.save()
            tracked = CurrencyCode.defaults
        } else {
            tracked = rows.map(\.currency)
        }
        activeCurrency = tracked.first ?? .usd
    }

    private func persistOrdering() {
        let rows = (try? context.fetch(FetchDescriptor<TrackedCurrency>())) ?? []
        let indexByCode = Dictionary(uniqueKeysWithValues: tracked.enumerated().map { ($1.code, $0) })
        for row in rows {
            if let index = indexByCode[row.code] { row.sortIndex = index }
        }
        try? context.save()
    }

    private func deleteRows(for currencies: [CurrencyCode]) {
        let codes = Set(currencies.map(\.code))
        let rows = (try? context.fetch(FetchDescriptor<TrackedCurrency>())) ?? []
        for row in rows where codes.contains(row.code) { context.delete(row) }
    }

    private func appendDecimalPoint() {
        let currentNumber = expression.split(whereSeparator: { "+-×÷".contains($0) }).last ?? ""
        if currentNumber.contains(".") { return }
        if expression.isEmpty || "+-×÷".contains(expression.last!) {
            expression += "0."
        } else {
            expression += "."
        }
    }

    private func appendOperator(_ glyph: Character) {
        guard let last = expression.last else {
            if glyph == "-" { expression = "-" }
            return
        }
        if "+-×÷".contains(last) {
            expression.removeLast()
        }
        expression.append(glyph)
    }

    static func plainString(_ value: Decimal) -> String {
        var input = value
        var rounded = Decimal()
        NSDecimalRound(&rounded, &input, 6, .plain)
        return NSDecimalNumber(decimal: rounded).stringValue
    }
}
