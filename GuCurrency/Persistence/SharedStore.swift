import Foundation

/// Lightweight bridge between the app and its widget extension via an App Group.
/// Stores only the few values widgets need (base currency, tracked codes) so the
/// widget can render and fetch without touching the app's SwiftData store.
enum SharedStore {
    static let suiteName = "group.Tomesakai.GuCurrency"

    private static var defaults: UserDefaults {
        UserDefaults(suiteName: suiteName) ?? .standard
    }

    private static let baseKey = "base_currency"
    private static let trackedKey = "tracked_codes"
    private static let ratesBaseKey = "rates_base"
    private static let ratesKey = "rates_map"
    private static let calcInputKey = "calc_input"
    private static let calcFromKey = "calc_from"
    private static let calcToKey = "calc_to"

    static var baseCurrency: CurrencyCode {
        get { (defaults.string(forKey: baseKey)).map(CurrencyCode.init) ?? .usd }
        set { defaults.set(newValue.code, forKey: baseKey) }
    }

    static var trackedCodes: [CurrencyCode] {
        get { (defaults.array(forKey: trackedKey) as? [String])?.map(CurrencyCode.init) ?? CurrencyCode.defaults }
        set { defaults.set(newValue.map(\.code), forKey: trackedKey) }
    }

    // MARK: Cached latest rates (for the offline calculator widget)

    /// Base currency the cached `rates` are expressed against.
    static var ratesBase: CurrencyCode {
        get { (defaults.string(forKey: ratesBaseKey)).map(CurrencyCode.init) ?? .usd }
        set { defaults.set(newValue.code, forKey: ratesBaseKey) }
    }

    /// `code -> units per one unit of ratesBase`. Stored as Double (plist-friendly).
    static var rates: [String: Double] {
        get { defaults.dictionary(forKey: ratesKey) as? [String: Double] ?? [:] }
        set { defaults.set(newValue, forKey: ratesKey) }
    }

    // MARK: Calculator widget state

    static var calcInput: String {
        get { defaults.string(forKey: calcInputKey) ?? "" }
        set { defaults.set(newValue, forKey: calcInputKey) }
    }

    static var calcFrom: CurrencyCode {
        get { (defaults.string(forKey: calcFromKey)).map(CurrencyCode.init) ?? baseCurrency }
        set { defaults.set(newValue.code, forKey: calcFromKey) }
    }

    static var calcTo: CurrencyCode {
        get {
            if let stored = defaults.string(forKey: calcToKey) { return CurrencyCode(stored) }
            return trackedCodes.first { $0 != baseCurrency } ?? .jpy
        }
        set { defaults.set(newValue.code, forKey: calcToKey) }
    }

    /// Cross-rate conversion using the cached snapshot. Returns 0 when unknown.
    static func convert(_ amount: Decimal, from: CurrencyCode, to: CurrencyCode) -> Decimal {
        func rate(_ code: CurrencyCode) -> Decimal? {
            if code == ratesBase { return 1 }
            return rates[code.code].map { Decimal($0) }
        }
        guard let rf = rate(from), let rt = rate(to), rf != 0 else { return 0 }
        return amount * rt / rf
    }
}
