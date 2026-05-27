import Testing
import Foundation
@testable import GuCurrency

struct AlertEvaluatorTests {
    private func condition(_ direction: RateAlertCondition.Direction, target: Double) -> RateAlertCondition {
        RateAlertCondition(
            base: .usd,
            quote: .jpy,
            target: Decimal(target),
            direction: direction,
            approachBand: Decimal(string: "0.10")!
        )
    }

    @Test func risingTriggersAtOrAboveTarget() {
        #expect(AlertEvaluator.status(of: condition(.rises, target: 150), currentRate: Decimal(151)) == .triggered)
    }

    @Test func fallingTriggersAtOrBelowTarget() {
        #expect(AlertEvaluator.status(of: condition(.falls, target: 150), currentRate: Decimal(149)) == .triggered)
    }

    @Test func reportsApproachingInsideBand() {
        // band = 150 * 0.10 = 15, so 140 is inside [135, 150) for a rising alert.
        let status = AlertEvaluator.status(of: condition(.rises, target: 150), currentRate: Decimal(140))
        guard case .approaching(let progress) = status else {
            Issue.record("expected approaching, got \(status)")
            return
        }
        #expect(progress > 0 && progress < 1)
    }

    @Test func farFromTargetIsIdle() {
        #expect(AlertEvaluator.status(of: condition(.rises, target: 150), currentRate: Decimal(100)) == .idle)
    }
}
