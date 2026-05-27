import SwiftUI

struct CurrencyRowView: View {
    let currency: CurrencyCode
    let display: String
    let isActive: Bool
    var showsFlag: Bool = true

    var body: some View {
        HStack(spacing: 14) {
            if showsFlag {
                Text(currency.flag)
                    .font(.title2)
                    .frame(width: 34)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(currency.code)
                    .font(.headline)
                Text(currency.localizedName)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 12)

            Text(display)
                .font(.title3.weight(isActive ? .semibold : .regular))
                .monospacedDigit()
                .foregroundStyle(isActive ? Color.accentColor : .primary)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .contentTransition(.numericText())
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
    }
}
