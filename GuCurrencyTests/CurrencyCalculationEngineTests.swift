import Testing
import Foundation
@testable import GuCurrency

struct CurrencyCalculationEngineTests {
    private let engine = CurrencyCalculationEngine(
        base: .usd,
        rates: ["EUR": Decimal(string: "0.90")!, "JPY": Decimal(string: "150")!]
    )

    @Test func baseCurrencyHasImplicitUnitRate() {
        #expect(engine.rate(for: .usd) == 1)
    }

    @Test func convertsThroughBase() {
        // 100 EUR -> base 111.11... USD -> JPY. Route via base, not pairwise.
        let result = engine.convert(Decimal(90), from: .eur, to: .jpy)
        #expect(result == Decimal(string: "15000"))
    }

    @Test func convertingToSameCurrencyIsIdentity() {
        #expect(engine.convert(Decimal(42), from: .eur, to: .eur) == 42)
    }

    @Test func projectsManyCurrenciesInOnePass() {
        let projection = engine.project(
            amount: Decimal(10),
            from: .usd,
            onto: [.eur, .jpy, .usd]
        )
        #expect(projection[.eur] == Decimal(string: "9"))
        #expect(projection[.jpy] == Decimal(string: "1500"))
        #expect(projection[.usd] == 10)
    }

    @Test func missingCurrencyReturnsNil() {
        #expect(engine.convert(Decimal(1), from: .usd, to: CurrencyCode("ZZZ")) == nil)
    }
}
