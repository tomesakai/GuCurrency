import Foundation
import SwiftData

/// A currency the user has pinned to their conversion list, with an explicit
/// ordering index for drag-to-reorder.
@Model
final class TrackedCurrency {
    @Attribute(.unique) var code: String
    var sortIndex: Int

    init(code: String, sortIndex: Int) {
        self.code = code
        self.sortIndex = sortIndex
    }

    var currency: CurrencyCode { CurrencyCode(code) }
}
