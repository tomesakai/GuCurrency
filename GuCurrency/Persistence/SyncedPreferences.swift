import Foundation
import WidgetKit

/// User preferences synced across devices via iCloud key-value storage, with a
/// local `UserDefaults` mirror for instant reads and offline launches.
@MainActor
@Observable
final class SyncedPreferences {
    private let cloud = NSUbiquitousKeyValueStore.default
    private let local = UserDefaults.standard
    private let baseKey = "preferred_base_currency"
    private let flagsKey = "shows_currency_flags"

    private(set) var baseCurrency: CurrencyCode

    /// Whether flag emoji are shown next to currency codes. Defaults to on.
    var showsFlags: Bool {
        didSet {
            cloud.set(showsFlags, forKey: flagsKey)
            local.set(showsFlags, forKey: flagsKey)
            cloud.synchronize()
        }
    }

    init() {
        let stored = NSUbiquitousKeyValueStore.default.string(forKey: baseKey)
            ?? UserDefaults.standard.string(forKey: baseKey)
        baseCurrency = stored.map(CurrencyCode.init) ?? .usd

        let cloudHasFlag = NSUbiquitousKeyValueStore.default.object(forKey: flagsKey) != nil
        let localHasFlag = UserDefaults.standard.object(forKey: flagsKey) != nil
        if cloudHasFlag {
            showsFlags = NSUbiquitousKeyValueStore.default.bool(forKey: flagsKey)
        } else if localHasFlag {
            showsFlags = UserDefaults.standard.bool(forKey: flagsKey)
        } else {
            showsFlags = true
        }
        cloud.synchronize()
        SharedStore.baseCurrency = baseCurrency
    }

    func setBaseCurrency(_ currency: CurrencyCode) {
        baseCurrency = currency
        cloud.set(currency.code, forKey: baseKey)
        local.set(currency.code, forKey: baseKey)
        cloud.synchronize()
        SharedStore.baseCurrency = currency
        WidgetCenter.shared.reloadAllTimelines()
    }
}
