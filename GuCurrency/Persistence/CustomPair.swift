import Foundation
import SwiftData

/// A user-defined currency pair (base → quote) tracked on the trend screen,
/// independent of the app's global base currency.
@Model
final class CustomPair {
    var baseCode: String
    var quoteCode: String
    var sortIndex: Int

    init(baseCode: String, quoteCode: String, sortIndex: Int) {
        self.baseCode = baseCode
        self.quoteCode = quoteCode
        self.sortIndex = sortIndex
    }

    var base: CurrencyCode { CurrencyCode(baseCode) }
    var quote: CurrencyCode { CurrencyCode(quoteCode) }
}
