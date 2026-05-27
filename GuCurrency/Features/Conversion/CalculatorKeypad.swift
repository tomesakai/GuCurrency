import SwiftUI

/// A keystroke from the custom keypad. Lives with the keypad but is consumed by
/// `ConversionStore`, keeping the view free of arithmetic logic.
enum KeypadKey: Hashable {
    case digit(String)
    case decimalPoint
    case operation(Character) // + - × ÷
    case delete
    case clear
    case equals

    var label: String {
        switch self {
        case .digit(let value): return value
        case .decimalPoint: return "."
        case .operation(let glyph): return String(glyph)
        case .delete: return "delete.left"
        case .clear: return "C"
        case .equals: return "="
        }
    }

    var rendersSystemImage: Bool {
        if case .delete = self { return true }
        return false
    }
}

/// SwiftUI-drawn replacement for the system keyboard. No `UIKit`; tactile
/// feedback comes from `.sensoryFeedback` (Haptic Touch).
struct CalculatorKeypad: View {
    let onKey: (KeypadKey) -> Void

    @State private var pulse = 0

    private let layout: [[KeypadKey]] = [
        [.clear, .operation("("), .operation(")"), .operation("÷")],
        [.digit("7"), .digit("8"), .digit("9"), .operation("×")],
        [.digit("4"), .digit("5"), .digit("6"), .operation("-")],
        [.digit("1"), .digit("2"), .digit("3"), .operation("+")],
        [.digit("0"), .decimalPoint, .delete, .equals]
    ]

    var body: some View {
        VStack(spacing: 7) {
            ForEach(Array(layout.enumerated()), id: \.offset) { _, row in
                HStack(spacing: 6) {
                    ForEach(row, id: \.self) { key in
                        Button {
                            pulse += 1
                            onKey(key)
                        } label: {
                            label(for: key)
                        }
                        .buttonStyle(KeypadButtonStyle())
                    }
                }
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 8)
        .background(Color(.systemGroupedBackground))
        .sensoryFeedback(.impact(weight: .light, intensity: 0.7), trigger: pulse)
    }

    @ViewBuilder
    private func label(for key: KeypadKey) -> some View {
        if key.rendersSystemImage {
            Image(systemName: key.label).font(.title2)
        } else {
            Text(key.label)
                .font(.system(size: 24, weight: .regular, design: .default))
                .monospacedDigit()
        }
    }
}

/// Mimics a native iOS keyboard key: light key-cap on the keyboard background,
/// rounded corners, a hairline drop shadow, and a press dim.
private struct KeypadButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(Color.primary)
            .frame(maxWidth: .infinity)
            .frame(height: 48)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(Color(.secondarySystemGroupedBackground))
                    .shadow(color: .black.opacity(0.12), radius: 0, y: 1)
            )
            .opacity(configuration.isPressed ? 0.4 : 1)
    }
}

#Preview {
    CalculatorKeypad { _ in }
        .padding()
}
