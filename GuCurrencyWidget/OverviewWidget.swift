import WidgetKit
import SwiftUI
import AppIntents

struct OverviewConfigIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource { "Rates Overview" }
    static var description: IntentDescription { "Currency pairs from your base currency." }
    init() {}
}

struct OverviewRow: Identifiable, Sendable {
    let quote: CurrencyCode
    let rate: Decimal
    let change: Decimal
    var id: String { quote.code }
}

struct OverviewEntry: TimelineEntry {
    let date: Date
    let base: CurrencyCode
    let rows: [OverviewRow]
}

struct OverviewProvider: AppIntentTimelineProvider {
    private let fetcher = FrankfurterRateFetcher()

    func placeholder(in context: Context) -> OverviewEntry {
        OverviewEntry(date: .now, base: .usd, rows: Self.sample)
    }

    func snapshot(for configuration: OverviewConfigIntent, in context: Context) async -> OverviewEntry {
        await load()
    }

    func timeline(for configuration: OverviewConfigIntent, in context: Context) async -> Timeline<OverviewEntry> {
        let entry = await load()
        return Timeline(entries: [entry], policy: .after(.now.addingTimeInterval(3 * 3600)))
    }

    private func load() async -> OverviewEntry {
        let base = SharedStore.baseCurrency
        let quotes = SharedStore.trackedCodes.filter { $0 != base }
        let fetcher = self.fetcher

        let rows = await withTaskGroup(of: OverviewRow?.self) { group in
            for quote in quotes {
                group.addTask {
                    guard let history = try? await fetcher.history(base: base, quote: quote, days: 7) else { return nil }
                    let last = history.points.last?.rate ?? 0
                    let first = history.points.first?.rate ?? last
                    let change = first == 0 ? 0 : (last - first) / first
                    return OverviewRow(quote: quote, rate: last, change: change)
                }
            }
            var collected: [OverviewRow] = []
            for await row in group { if let row { collected.append(row) } }
            return collected
        }

        let order = Dictionary(uniqueKeysWithValues: quotes.enumerated().map { ($1.code, $0) })
        let sorted = rows.sorted { (order[$0.quote.code] ?? 0) < (order[$1.quote.code] ?? 0) }
        return OverviewEntry(date: .now, base: base, rows: sorted)
    }

    static let sample: [OverviewRow] = [
        OverviewRow(quote: .eur, rate: 0.92, change: 0.004),
        OverviewRow(quote: .jpy, rate: 156.2, change: -0.006),
        OverviewRow(quote: .gbp, rate: 0.78, change: 0.002)
    ]
}

struct OverviewView: View {
    @Environment(\.widgetFamily) private var family
    let entry: OverviewEntry

    private var limit: Int { family == .systemLarge ? 8 : 4 }

    var body: some View {
        VStack(alignment: .leading, spacing: family == .systemLarge ? 9 : 6) {
            HStack {
                Text("Rates").font(.headline)
                Spacer()
                Text(entry.base.code).font(.caption).foregroundStyle(.secondary)
            }

            if entry.rows.isEmpty {
                Spacer()
                Text("—").foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .center)
                Spacer()
            } else {
                ForEach(entry.rows.prefix(limit)) { row in
                    HStack(spacing: 8) {
                        Text(row.quote.code)
                            .font(.subheadline.weight(.medium))
                        Spacer()
                        Text(row.rate, format: .number.precision(.fractionLength(0...4)))
                            .font(.subheadline).monospacedDigit()
                        Text(row.change, format: .percent.precision(.fractionLength(1)))
                            .font(.caption2).monospacedDigit()
                            .foregroundStyle(row.change >= 0 ? .green : .red)
                            .frame(width: 52, alignment: .trailing)
                    }
                }
                if family == .systemLarge { Spacer(minLength: 0) }
            }
        }
    }
}

struct OverviewWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(
            kind: "OverviewWidget",
            intent: OverviewConfigIntent.self,
            provider: OverviewProvider()
        ) { entry in
            OverviewView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Rates Overview")
        .description("Multiple currency pairs from your base currency.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}
