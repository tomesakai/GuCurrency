import WidgetKit
import SwiftUI
import AppIntents

// MARK: - Interactive intents

/// A single keystroke. Mutates the shared input string; WidgetKit reloads after.
struct CalcKeyIntent: AppIntent {
    static var title: LocalizedStringResource { "Key" }

    @Parameter(title: "Key") var key: String

    init() {}
    init(_ key: String) { self.key = key }

    func perform() async throws -> some IntentResult {
        var input = SharedStore.calcInput
        switch key {
        case "C":
            input = ""
        case "DEL":
            if !input.isEmpty { input.removeLast() }
        case ".":
            if !input.contains(".") { input += input.isEmpty ? "0." : "." }
        case "00", "000":
            if !input.isEmpty && input != "0" { input += key }
        default:
            input = (input == "0") ? key : input + key
        }
        SharedStore.calcInput = String(input.prefix(12))
        return .result()
    }
}

/// Advances the currency on one side through the user's tracked list.
struct CalcCycleIntent: AppIntent {
    static var title: LocalizedStringResource { "Change Currency" }

    @Parameter(title: "Side") var side: String

    init() {}
    init(_ side: String) { self.side = side }

    func perform() async throws -> some IntentResult {
        let list = SharedStore.trackedCodes
        guard !list.isEmpty else { return .result() }
        if side == "from" {
            SharedStore.calcFrom = Self.next(list, after: SharedStore.calcFrom, avoiding: SharedStore.calcTo)
        } else {
            SharedStore.calcTo = Self.next(list, after: SharedStore.calcTo, avoiding: SharedStore.calcFrom)
        }
        return .result()
    }

    private static func next(_ list: [CurrencyCode], after current: CurrencyCode, avoiding other: CurrencyCode) -> CurrencyCode {
        let start = list.firstIndex(of: current) ?? -1
        for offset in 1...list.count {
            let candidate = list[((start + offset) % list.count + list.count) % list.count]
            if candidate != other { return candidate }
        }
        return current
    }
}

// MARK: - Timeline

struct CalcConfigIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource { "Currency Calculator" }
    init() {}
}

struct CalcEntry: TimelineEntry {
    let date: Date
    let from: CurrencyCode
    let to: CurrencyCode
    let input: String
    let converted: Decimal
}

struct CalculatorProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> CalcEntry {
        CalcEntry(date: .now, from: .usd, to: .jpy, input: "100", converted: 15900)
    }

    func snapshot(for configuration: CalcConfigIntent, in context: Context) async -> CalcEntry {
        await entry()
    }

    func timeline(for configuration: CalcConfigIntent, in context: Context) async -> Timeline<CalcEntry> {
        Timeline(entries: [await entry()], policy: .never)
    }

    private func entry() async -> CalcEntry {
        let from = SharedStore.calcFrom
        let to = SharedStore.calcTo
        let raw = SharedStore.calcInput
        let input = raw.isEmpty ? "0" : raw
        let amount = Decimal(string: input) ?? 0

        var converted: Decimal
        if from == to {
            converted = amount
        } else {
            converted = SharedStore.convert(amount, from: from, to: to)
            // Fall back to a live fetch when the shared cache can't resolve the pair.
            if converted == 0 && amount != 0,
               let rate = try? await FrankfurterRateFetcher().latestRates(base: from, symbols: [to]).rates[to.code] {
                converted = amount * rate
            }
        }
        return CalcEntry(date: .now, from: from, to: to, input: input, converted: converted)
    }
}

// MARK: - View

struct CalculatorView: View {
    let entry: CalcEntry

    private let keys: [[String]] = [
        ["7", "8", "9", "DEL"],
        ["4", "5", "6", "C"],
        ["1", "2", "3", "."],
        ["0", "00", "000"]
    ]

    var body: some View {
        VStack(spacing: 10) {
            selectors
            result
            Spacer(minLength: 4)
            keypad
        }
    }

    private var selectors: some View {
        HStack(spacing: 10) {
            Button(intent: CalcCycleIntent("from")) { selectorPill(entry.from.code) }
                .buttonStyle(.plain)
            Image(systemName: "arrow.right").font(.footnote).foregroundStyle(.tertiary)
            Button(intent: CalcCycleIntent("to")) { selectorPill(entry.to.code) }
                .buttonStyle(.plain)
        }
    }

    private func selectorPill(_ code: String) -> some View {
        HStack(spacing: 3) {
            Text(code).font(.subheadline.weight(.semibold))
            Image(systemName: "chevron.down").font(.system(size: 9, weight: .bold))
        }
        .foregroundStyle(.tint)
        .padding(.horizontal, 12).padding(.vertical, 6)
        .background(.fill.tertiary, in: Capsule())
    }

    private var result: some View {
        VStack(spacing: 2) {
            Text(entry.input)
                .font(.title3).foregroundStyle(.secondary)
                .monospacedDigit().lineLimit(1).minimumScaleFactor(0.5)
            Text(entry.converted, format: .number.precision(.fractionLength(0...2)))
                .font(.system(size: 46, weight: .semibold))
                .monospacedDigit().lineLimit(1).minimumScaleFactor(0.4)
        }
        .frame(maxWidth: .infinity)
    }

    private var keypad: some View {
        Grid(horizontalSpacing: 6, verticalSpacing: 6) {
            ForEach(keys, id: \.self) { row in
                GridRow {
                    ForEach(row, id: \.self) { key in
                        keyButton(key).gridCellColumns(key == "0" ? 2 : 1)
                    }
                }
            }
        }
    }

    private func keyButton(_ key: String) -> some View {
        Button(intent: CalcKeyIntent(key)) {
            Group {
                if key == "DEL" {
                    Image(systemName: "delete.left")
                } else {
                    Text(key).monospacedDigit()
                }
            }
            .font(.title3.weight(.medium))
            .frame(maxWidth: .infinity)
            .frame(height: 34)
        }
        .buttonStyle(KeyStyle(accent: key == "C" || key == "DEL"))
    }
}

private struct KeyStyle: ButtonStyle {
    var accent: Bool
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(accent ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary))
            .background(.fill.quaternary, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            .opacity(configuration.isPressed ? 0.5 : 1)
    }
}

struct CalculatorWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(
            kind: "CalculatorWidget",
            intent: CalcConfigIntent.self,
            provider: CalculatorProvider()
        ) { entry in
            CalculatorView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Currency Calculator")
        .description("Convert between a pair with a built-in keypad.")
        .supportedFamilies([.systemLarge])
    }
}
