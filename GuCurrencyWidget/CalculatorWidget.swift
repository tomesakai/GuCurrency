import WidgetKit
import SwiftUI
import AppIntents

// MARK: - Interactive keypad intents

/// A single keystroke on the widget keypad. Mutates the shared input string and
/// lets WidgetKit reload the timeline automatically.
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

struct CalcSwapIntent: AppIntent {
    static var title: LocalizedStringResource { "Swap Direction" }
    func perform() async throws -> some IntentResult {
        SharedStore.calcReversed.toggle()
        return .result()
    }
}

// MARK: - Timeline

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

    func snapshot(for configuration: SelectPairIntent, in context: Context) async -> CalcEntry {
        entry(configuration)
    }

    func timeline(for configuration: SelectPairIntent, in context: Context) async -> Timeline<CalcEntry> {
        Timeline(entries: [entry(configuration)], policy: .never)
    }

    private func entry(_ configuration: SelectPairIntent) -> CalcEntry {
        let a = CurrencyCode(configuration.base?.id ?? SharedStore.baseCurrency.code)
        let b = CurrencyCode(configuration.quote?.id ?? "JPY")
        let (from, to) = SharedStore.calcReversed ? (b, a) : (a, b)
        let input = SharedStore.calcInput
        let amount = Decimal(string: input.isEmpty ? "0" : input) ?? 0
        return CalcEntry(date: .now, from: from, to: to, input: input.isEmpty ? "0" : input,
                         converted: SharedStore.convert(amount, from: from, to: to))
    }
}

// MARK: - View

struct CalculatorView: View {
    let entry: CalcEntry

    private let keys: [[String]] = [
        ["7", "8", "9", "DEL"],
        ["4", "5", "6", "C"],
        ["1", "2", "3", "."],
        ["0", "00", "000", "SWAP"]
    ]

    var body: some View {
        VStack(spacing: 8) {
            readout
            keypad
        }
    }

    private var readout: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 1) {
                Text(entry.from.code).font(.caption2).foregroundStyle(.secondary)
                Text(entry.input).font(.title3.weight(.semibold)).monospacedDigit()
                    .lineLimit(1).minimumScaleFactor(0.6)
            }
            Image(systemName: "arrow.right").font(.caption2).foregroundStyle(.tertiary)
            VStack(alignment: .trailing, spacing: 1) {
                Text(entry.to.code).font(.caption2).foregroundStyle(.secondary)
                Text(entry.converted, format: .number.precision(.fractionLength(0...2)))
                    .font(.title3.weight(.semibold)).monospacedDigit()
                    .lineLimit(1).minimumScaleFactor(0.6)
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
    }

    private var keypad: some View {
        Grid(horizontalSpacing: 6, verticalSpacing: 6) {
            ForEach(keys, id: \.self) { row in
                GridRow {
                    ForEach(row, id: \.self) { key in
                        keyButton(key)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func keyButton(_ key: String) -> some View {
        if key == "SWAP" {
            Button(intent: CalcSwapIntent()) { glyph(key) }
                .buttonStyle(KeyStyle(tint: true))
        } else {
            Button(intent: CalcKeyIntent(key)) { glyph(key) }
                .buttonStyle(KeyStyle(tint: key == "C" || key == "DEL"))
        }
    }

    @ViewBuilder
    private func glyph(_ key: String) -> some View {
        switch key {
        case "DEL": Image(systemName: "delete.left")
        case "SWAP": Image(systemName: "arrow.left.arrow.right")
        default: Text(key).monospacedDigit()
        }
    }
}

private struct KeyStyle: ButtonStyle {
    var tint: Bool
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.callout.weight(.medium))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .foregroundStyle(tint ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary))
            .background(.fill.quaternary, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .opacity(configuration.isPressed ? 0.5 : 1)
    }
}

struct CalculatorWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(
            kind: "CalculatorWidget",
            intent: SelectPairIntent.self,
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
