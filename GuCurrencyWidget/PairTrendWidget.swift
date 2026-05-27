import WidgetKit
import SwiftUI
import Charts

struct PairEntry: TimelineEntry {
    let date: Date
    let base: CurrencyCode
    let quote: CurrencyCode
    let points: [RatePoint]

    var latest: Decimal { points.last?.rate ?? 0 }
    var first: Decimal { points.first?.rate ?? 0 }
    var change: Decimal { first == 0 ? 0 : (latest - first) / first }
    var isUp: Bool { latest >= first }
}

struct PairTrendProvider: AppIntentTimelineProvider {
    private let fetcher = FrankfurterRateFetcher()

    func placeholder(in context: Context) -> PairEntry {
        PairEntry(date: .now, base: .usd, quote: .jpy, points: Self.sample)
    }

    func snapshot(for configuration: SelectPairIntent, in context: Context) async -> PairEntry {
        await load(configuration)
    }

    func timeline(for configuration: SelectPairIntent, in context: Context) async -> Timeline<PairEntry> {
        let entry = await load(configuration)
        return Timeline(entries: [entry], policy: .after(.now.addingTimeInterval(3 * 3600)))
    }

    private func load(_ configuration: SelectPairIntent) async -> PairEntry {
        let base = CurrencyCode(configuration.base?.id ?? "USD")
        let quote = CurrencyCode(configuration.quote?.id ?? "JPY")
        let points = (try? await fetcher.history(base: base, quote: quote, days: 30).points) ?? []
        return PairEntry(date: .now, base: base, quote: quote, points: points)
    }

    static let sample: [RatePoint] = (0..<30).map {
        RatePoint(date: .now.addingTimeInterval(Double($0 - 30) * 86400), rate: Decimal(150 + ($0 % 6)))
    }
}

struct PairTrendView: View {
    @Environment(\.widgetFamily) private var family
    let entry: PairEntry

    private var color: Color { entry.isUp ? .green : .red }

    private var isLarge: Bool { family == .systemLarge }

    var body: some View {
        VStack(alignment: .leading, spacing: isLarge ? 8 : 4) {
            HStack(spacing: 4) {
                Text("\(entry.base.code)/\(entry.quote.code)")
                    .font(isLarge ? .title3.weight(.semibold) : .subheadline.weight(.semibold))
                Spacer()
                Image(systemName: entry.isUp ? "arrow.up.right" : "arrow.down.right")
                    .font(.caption2).foregroundStyle(color)
            }

            Text(entry.latest, format: .number.precision(.fractionLength(0...4)))
                .font(isLarge ? .system(size: 40, weight: .semibold) : .title2.weight(.semibold))
                .monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)

            Text(entry.change, format: .percent.precision(.fractionLength(2)))
                .font(.caption).foregroundStyle(color).monospacedDigit()

            Spacer(minLength: 2)

            if entry.points.isEmpty {
                Text("—").foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .center)
            } else {
                Chart(entry.points) { point in
                    LineMark(
                        x: .value("Date", point.date),
                        y: .value("Rate", point.rate.doubleValue)
                    )
                    .foregroundStyle(color)
                    .interpolationMethod(.monotone)
                }
                .chartXAxis(isLarge ? .automatic : .hidden)
                .chartYAxis(isLarge ? .automatic : .hidden)
                .chartYScale(domain: .automatic(includesZero: false))
                .frame(height: isLarge ? 150 : 44)
            }
        }
    }
}

struct PairTrendWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(
            kind: "PairTrendWidget",
            intent: SelectPairIntent.self,
            provider: PairTrendProvider()
        ) { entry in
            PairTrendView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Pair Trend")
        .description("Trend chart for a currency pair.")
        .supportedFamilies([.systemSmall, .systemLarge])
    }
}
