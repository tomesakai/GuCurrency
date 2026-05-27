import SwiftUI
import Charts

enum TrendScope: String, CaseIterable, Identifiable {
    case base, custom
    var id: String { rawValue }
    var title: LocalizedStringKey { self == .base ? "Base Pairs" : "Custom Pairs" }
}

struct RateTrendView: View {
    @Bindable var store: TrendStore
    @Environment(SyncedPreferences.self) private var preferences
    let currencies: [CurrencyCode]

    @State private var scope: TrendScope = .base
    @State private var isAddingPair = false

    private var histories: [RateHistory] {
        scope == .base ? store.baseHistories : store.customHistories
    }

    var body: some View {
        Group {
            if histories.isEmpty {
                emptyState
            } else {
                list
            }
        }
        .navigationTitle("Trend")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Picker("View", selection: $scope) {
                    ForEach(TrendScope.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.menu)
            }
            ToolbarItemGroup(placement: .topBarTrailing) {
                if scope == .custom {
                    Button { isAddingPair = true } label: { Image(systemName: "plus") }
                }
                Button {
                    Task { await store.load(for: currencies) }
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .disabled(store.isLoading)
            }
        }
        .sheet(isPresented: $isAddingPair) {
            AddCustomPairView { base, quote in store.addCustomPair(base: base, quote: quote) }
        }
        .overlay { if store.isLoading { ProgressView() } }
        .task(id: currencies) { await store.load(for: currencies) }
    }

    private var list: some View {
        List {
            Section {
                ForEach(histories) { history in
                    NavigationLink {
                        TrendDetailView(history: history)
                    } label: {
                        TrendRow(
                            title: scope == .base ? history.quote.code : "\(history.base.code)/\(history.quote.code)",
                            history: history,
                            showsFlag: preferences.showsFlags
                        )
                    }
                }
                .onDelete(perform: customDeleteAction)
            } footer: {
                if scope == .base {
                    Text("Past \(store.windowDays) days · base \(preferences.baseCurrency.code)")
                } else {
                    Text("Past \(store.windowDays) days")
                }
            }
        }
        .listStyle(.insetGrouped)
        .refreshable { await store.load(for: currencies) }
    }

    private var customDeleteAction: ((IndexSet) -> Void)? {
        guard scope == .custom else { return nil }
        return deleteCustom
    }

    private func deleteCustom(_ offsets: IndexSet) {
        for index in offsets {
            let history = store.customHistories[index]
            store.removeCustomPair(base: history.base, quote: history.quote)
        }
    }

    private var emptyState: some View {
        ContentUnavailableView {
            Label("Trend Data", systemImage: "chart.xyaxis.line")
        } description: {
            Text(store.statusMessage ?? (scope == .custom
                ? String(localized: "Tap + to add a custom pair")
                : String(localized: "Select a currency to see its history")))
        } actions: {
            if scope == .custom {
                Button("Add Pair") { isAddingPair = true }
            }
            Button("Retry") { Task { await store.load(for: currencies) } }
        }
    }
}

/// One Stocks-style row: identity on the left, a short wide sparkline in the
/// middle, the latest value and change on the right.
private struct TrendRow: View {
    let title: String
    let history: RateHistory
    let showsFlag: Bool

    var body: some View {
        HStack(spacing: 12) {
            if showsFlag {
                Text(history.quote.flag)
                    .font(.title2)
                    .frame(width: 30)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.headline)
                Text(history.quote.localizedName)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            Chart(history.points) { point in
                LineMark(
                    x: .value("Date", point.date),
                    y: .value("Rate", point.rate.doubleValue)
                )
                .foregroundStyle(history.trendColor)
                .interpolationMethod(.monotone)
            }
            .chartXAxis(.hidden)
            .chartYAxis(.hidden)
            .chartYScale(domain: .automatic(includesZero: false))
            .chartLegend(.hidden)
            .frame(width: 76, height: 36)

            VStack(alignment: .trailing, spacing: 2) {
                Text(history.latest.formatted(.number.precision(.fractionLength(0...4))))
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
                Text(history.changeRatio.formatted(.percent.precision(.fractionLength(2))))
                    .font(.caption)
                    .foregroundStyle(history.trendColor)
                    .monospacedDigit()
            }
            .frame(minWidth: 72, alignment: .trailing)
        }
        .padding(.vertical, 4)
    }
}

/// Full-screen interactive chart with drag-to-scrub and summary statistics.
private struct TrendDetailView: View {
    let history: RateHistory

    @State private var selectedDate: Date?

    private var selectedPoint: RatePoint? {
        guard let selectedDate else { return nil }
        return history.points.min {
            abs($0.date.timeIntervalSince(selectedDate)) < abs($1.date.timeIntervalSince(selectedDate))
        }
    }

    private var high: Decimal { history.points.map(\.rate).max() ?? 0 }
    private var low: Decimal { history.points.map(\.rate).min() ?? 0 }

    var body: some View {
        List {
            Section {
                Chart {
                    ForEach(history.points) { point in
                        LineMark(
                            x: .value("Date", point.date),
                            y: .value("Rate", point.rate.doubleValue)
                        )
                        .foregroundStyle(history.trendColor)
                        .interpolationMethod(.monotone)
                    }

                    if let selectedPoint {
                        RuleMark(x: .value("Date", selectedPoint.date))
                            .foregroundStyle(Color(.tertiaryLabel))
                            .annotation(position: .top, overflowResolution: .init(x: .fit(to: .chart))) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(selectedPoint.date, format: .dateTime.month().day())
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                    Text(selectedPoint.rate.formatted(.number.precision(.fractionLength(0...4))))
                                        .font(.callout.weight(.semibold))
                                        .monospacedDigit()
                                }
                            }
                        PointMark(
                            x: .value("Date", selectedPoint.date),
                            y: .value("Rate", selectedPoint.rate.doubleValue)
                        )
                        .foregroundStyle(history.trendColor)
                    }
                }
                .chartYScale(domain: .automatic(includesZero: false))
                .chartXSelection(value: $selectedDate)
                .frame(height: 260)
                .padding(.vertical, 8)
            }

            Section {
                LabeledContent("Latest") {
                    Text(history.latest.formatted(.number.precision(.fractionLength(0...4)))).monospacedDigit()
                }
                LabeledContent("Change") {
                    Text(history.changeRatio.formatted(.percent.precision(.fractionLength(2))))
                        .monospacedDigit()
                        .foregroundStyle(history.trendColor)
                }
                LabeledContent("High") {
                    Text(high.formatted(.number.precision(.fractionLength(0...4)))).monospacedDigit()
                }
                LabeledContent("Low") {
                    Text(low.formatted(.number.precision(.fractionLength(0...4)))).monospacedDigit()
                }
            }
        }
        .navigationTitle("\(history.base.code) → \(history.quote.code)")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Sheet to define a new custom pair from two currency pickers.
private struct AddCustomPairView: View {
    let onAdd: (CurrencyCode, CurrencyCode) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var base: CurrencyCode = .usd
    @State private var quote: CurrencyCode = .jpy

    var body: some View {
        NavigationStack {
            Form {
                Picker("From", selection: $base) {
                    ForEach(CurrencyCode.sortedCatalog) { Text("\($0.code) — \($0.localizedName)").tag($0) }
                }
                Picker("To", selection: $quote) {
                    ForEach(CurrencyCode.sortedCatalog) { Text("\($0.code) — \($0.localizedName)").tag($0) }
                }
            }
            .navigationTitle("Add Pair")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Close") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Add") { onAdd(base, quote); dismiss() }
                        .disabled(base == quote)
                }
            }
        }
    }
}

extension RateHistory: Identifiable {
    public var id: String { "\(base.code)-\(quote.code)" }
    var latest: Decimal { points.last?.rate ?? 0 }
    var firstRate: Decimal { points.first?.rate ?? 0 }
    var changeRatio: Decimal { firstRate == 0 ? 0 : (latest - firstRate) / firstRate }
    var isUp: Bool { latest >= firstRate }
    var trendColor: Color { isUp ? .green : .red }
}

extension Decimal {
    var doubleValue: Double { NSDecimalNumber(decimal: self).doubleValue }
}
