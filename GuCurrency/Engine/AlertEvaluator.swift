import Foundation

/// Declarative description of a rate alert: "notify me when 1 `base` crosses
/// `target` `quote`, in the given direction". Pure value type.
struct RateAlertCondition: Sendable, Equatable, Codable {
    enum Direction: String, Sendable, Codable {
        case rises   // trigger when the rate reaches or exceeds the target
        case falls   // trigger when the rate reaches or drops below the target
    }

    var base: CurrencyCode
    var quote: CurrencyCode
    var target: Decimal
    var direction: Direction
    /// Fractional band (e.g. 0.02 == within 2%) that counts as "approaching".
    var approachBand: Decimal = Decimal(0.02)
}

/// Outcome of comparing a live rate against a condition. `progress` ranges 0...1
/// across the approach band and is what a Live Activity would visualize.
enum AlertStatus: Equatable, Sendable {
    case idle
    case approaching(progress: Decimal)
    case triggered
}

/// Stateless comparison of a current rate against a `RateAlertCondition`.
/// Pure and fully unit-testable.
enum AlertEvaluator {
    static func status(of condition: RateAlertCondition, currentRate: Decimal) -> AlertStatus {
        let target = condition.target
        guard target > 0 else { return .idle }
        let bandWidth = target * condition.approachBand

        switch condition.direction {
        case .rises:
            if currentRate >= target { return .triggered }
            let bandStart = target - bandWidth
            guard currentRate >= bandStart, bandWidth > 0 else { return .idle }
            return .approaching(progress: clampUnit((currentRate - bandStart) / bandWidth))
        case .falls:
            if currentRate <= target { return .triggered }
            let bandEnd = target + bandWidth
            guard currentRate <= bandEnd, bandWidth > 0 else { return .idle }
            return .approaching(progress: clampUnit((bandEnd - currentRate) / bandWidth))
        }
    }

    private static func clampUnit(_ value: Decimal) -> Decimal {
        min(max(value, 0), 1)
    }
}
