import Foundation

/// Evaluates a four-function arithmetic string (e.g. "100+20*3") entirely in
/// `Decimal` to avoid the precision loss of `NSExpression`'s `Double` path.
///
/// Supports `+ - * /`, parentheses, unary minus, and decimal points, with
/// standard operator precedence via a shunting-yard conversion to RPN.
enum ArithmeticEvaluator {
    enum EvaluationError: Error, Equatable {
        case empty
        case unexpectedCharacter(Character)
        case mismatchedParentheses
        case malformedExpression
        case divisionByZero
    }

    /// Tokens use ASCII operators; UI glyphs (× ÷ −) are normalized before tokenizing.
    private enum Token: Equatable {
        case number(Decimal)
        case op(Character)
        case leftParen
        case rightParen
        case unaryMinus
    }

    static func evaluate(_ raw: String) throws -> Decimal {
        let normalized = normalize(raw)
        guard !normalized.isEmpty else { throw EvaluationError.empty }
        let tokens = try tokenize(normalized)
        guard !tokens.isEmpty else { throw EvaluationError.empty }
        let rpn = try toRPN(tokens)
        return try reduce(rpn)
    }

    /// Best-effort evaluation: returns `nil` for partial/invalid input instead of
    /// throwing, which suits live keypad feedback.
    static func value(of raw: String) -> Decimal? {
        try? evaluate(raw)
    }

    private static func normalize(_ raw: String) -> String {
        raw
            .replacingOccurrences(of: "×", with: "*")
            .replacingOccurrences(of: "÷", with: "/")
            .replacingOccurrences(of: "−", with: "-")
            .replacingOccurrences(of: ",", with: "")
            .filter { !$0.isWhitespace }
    }

    private static func tokenize(_ input: String) throws -> [Token] {
        var tokens: [Token] = []
        let chars = Array(input)
        var index = 0

        func previousAllowsUnary() -> Bool {
            switch tokens.last {
            case nil, .op, .leftParen, .unaryMinus: return true
            default: return false
            }
        }

        while index < chars.count {
            let char = chars[index]
            if char.isNumber || char == "." {
                var literal = ""
                while index < chars.count, chars[index].isNumber || chars[index] == "." {
                    literal.append(chars[index])
                    index += 1
                }
                guard let number = Decimal(string: literal), literal.filter({ $0 == "." }).count <= 1 else {
                    throw EvaluationError.malformedExpression
                }
                tokens.append(.number(number))
                continue
            }

            switch char {
            case "+", "*", "/":
                tokens.append(.op(char))
            case "-":
                tokens.append(previousAllowsUnary() ? .unaryMinus : .op("-"))
            case "(":
                tokens.append(.leftParen)
            case ")":
                tokens.append(.rightParen)
            default:
                throw EvaluationError.unexpectedCharacter(char)
            }
            index += 1
        }
        return tokens
    }

    private static func precedence(of op: Character) -> Int {
        switch op {
        case "+", "-": return 1
        case "*", "/": return 2
        default: return 0
        }
    }

    private static func toRPN(_ tokens: [Token]) throws -> [Token] {
        var output: [Token] = []
        var stack: [Token] = []

        for token in tokens {
            switch token {
            case .number:
                output.append(token)
            case .unaryMinus:
                stack.append(token)
            case .op(let op):
                while let top = stack.last {
                    if case .op(let topOp) = top, precedence(of: topOp) >= precedence(of: op) {
                        output.append(stack.removeLast())
                    } else if case .unaryMinus = top {
                        output.append(stack.removeLast())
                    } else {
                        break
                    }
                }
                stack.append(.op(op))
            case .leftParen:
                stack.append(token)
            case .rightParen:
                var foundLeft = false
                while let top = stack.popLast() {
                    if case .leftParen = top { foundLeft = true; break }
                    output.append(top)
                }
                guard foundLeft else { throw EvaluationError.mismatchedParentheses }
            }
        }

        while let top = stack.popLast() {
            if case .leftParen = top { throw EvaluationError.mismatchedParentheses }
            output.append(top)
        }
        return output
    }

    private static func reduce(_ rpn: [Token]) throws -> Decimal {
        var stack: [Decimal] = []
        for token in rpn {
            switch token {
            case .number(let value):
                stack.append(value)
            case .unaryMinus:
                guard let operand = stack.popLast() else { throw EvaluationError.malformedExpression }
                stack.append(-operand)
            case .op(let op):
                guard let rhs = stack.popLast(), let lhs = stack.popLast() else {
                    throw EvaluationError.malformedExpression
                }
                switch op {
                case "+": stack.append(lhs + rhs)
                case "-": stack.append(lhs - rhs)
                case "*": stack.append(lhs * rhs)
                case "/":
                    guard rhs != 0 else { throw EvaluationError.divisionByZero }
                    stack.append(lhs / rhs)
                default: throw EvaluationError.malformedExpression
                }
            case .leftParen, .rightParen:
                throw EvaluationError.malformedExpression
            }
        }
        guard stack.count == 1, let result = stack.first else {
            throw EvaluationError.malformedExpression
        }
        return result
    }
}
