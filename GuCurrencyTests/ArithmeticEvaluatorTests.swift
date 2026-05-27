import Testing
import Foundation
@testable import GuCurrency

struct ArithmeticEvaluatorTests {
    @Test func respectsOperatorPrecedence() throws {
        #expect(try ArithmeticEvaluator.evaluate("100+20*3") == 160)
    }

    @Test func handlesParentheses() throws {
        #expect(try ArithmeticEvaluator.evaluate("(100+20)*3") == 360)
    }

    @Test func handlesUnaryMinus() throws {
        #expect(try ArithmeticEvaluator.evaluate("-5+10") == 5)
        #expect(try ArithmeticEvaluator.evaluate("3*-2") == -6)
    }

    @Test func normalizesGlyphOperators() throws {
        #expect(try ArithmeticEvaluator.evaluate("6÷2×4") == 12)
    }

    @Test func preservesDecimalPrecision() throws {
        // 0.1 + 0.2 must be exactly 0.3, not 0.30000000000000004.
        #expect(try ArithmeticEvaluator.evaluate("0.1+0.2") == Decimal(string: "0.3"))
    }

    @Test func divisionByZeroThrows() {
        #expect(throws: ArithmeticEvaluator.EvaluationError.divisionByZero) {
            try ArithmeticEvaluator.evaluate("5/0")
        }
    }

    @Test func mismatchedParenthesesThrows() {
        #expect(throws: ArithmeticEvaluator.EvaluationError.self) {
            try ArithmeticEvaluator.evaluate("(1+2")
        }
    }

    @Test func emptyInputThrows() {
        #expect(throws: ArithmeticEvaluator.EvaluationError.empty) {
            try ArithmeticEvaluator.evaluate("   ")
        }
    }

    @Test func bestEffortValueReturnsNilForPartialInput() {
        #expect(ArithmeticEvaluator.value(of: "12+") == nil)
        #expect(ArithmeticEvaluator.value(of: "12") == 12)
    }
}
