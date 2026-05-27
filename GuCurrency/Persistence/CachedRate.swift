import Foundation
import SwiftData

/// One persisted rate row enabling fully offline conversion. Stored relative to
/// a base currency so the engine can be rebuilt without a network call.
@Model
final class CachedRate {
    @Attribute(.unique) var key: String   // "BASE>CODE"
    var base: String
    var code: String
    var rate: Decimal
    var fetchedAt: Date

    init(base: String, code: String, rate: Decimal, fetchedAt: Date) {
        self.key = "\(base)>\(code)"
        self.base = base
        self.code = code
        self.rate = rate
        self.fetchedAt = fetchedAt
    }
}
