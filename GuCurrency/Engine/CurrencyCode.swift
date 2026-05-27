import Foundation

/// An ISO 4217 currency identifier with presentation metadata derived on demand.
/// Pure value type with no UI dependency so it is usable from the engine and tests.
struct CurrencyCode: Identifiable, Hashable, Sendable, Codable, Comparable {
    let code: String

    init(_ code: String) {
        self.code = code.uppercased()
    }

    var id: String { code }

    /// Localized display name, e.g. "US Dollar". Falls back to the raw code.
    var localizedName: String {
        Locale.current.localizedString(forCurrencyCode: code) ?? code
    }

    /// Currency symbol when known (e.g. "$", "¥"), otherwise the raw code.
    var symbol: String {
        Self.symbols[code] ?? code
    }

    /// Emoji flag derived from the leading region letters, with overrides for
    /// supranational or metal codes that have no two-letter country prefix.
    var flag: String {
        if let override = Self.flagOverrides[code] { return override }
        let region = String(code.prefix(2))
        let base: UInt32 = 0x1F1E6 - 0x41 // regional indicator 'A'
        var scalars = String.UnicodeScalarView()
        for char in region.unicodeScalars {
            guard let scalar = Unicode.Scalar(base + char.value) else { return "🏳️" }
            scalars.append(scalar)
        }
        return String(scalars)
    }

    static func < (lhs: CurrencyCode, rhs: CurrencyCode) -> Bool {
        lhs.code < rhs.code
    }
}

extension CurrencyCode {
    /// Currencies supported by the ECB-backed Frankfurter data source.
    static let catalog: [CurrencyCode] = [
        "AUD", "BGN", "BRL", "CAD", "CHF", "CNY", "CZK", "DKK", "EUR", "GBP",
        "HKD", "HUF", "IDR", "ILS", "INR", "ISK", "JPY", "KRW", "MXN", "MYR",
        "NOK", "NZD", "PHP", "PLN", "RON", "SEK", "SGD", "THB", "TRY", "USD",
        "ZAR"
    ].map(CurrencyCode.init)

    /// Catalog ordered by localized currency name in the current app language,
    /// so pickers read naturally (e.g. alphabetical by country/currency name).
    static var sortedCatalog: [CurrencyCode] {
        catalog.sorted { $0.localizedName.localizedStandardCompare($1.localizedName) == .orderedAscending }
    }

    static let usd = CurrencyCode("USD")
    static let eur = CurrencyCode("EUR")
    static let jpy = CurrencyCode("JPY")
    static let gbp = CurrencyCode("GBP")

    /// Sensible starter list for a first launch.
    static let defaults: [CurrencyCode] = [usd, eur, jpy, gbp]

    private static let flagOverrides: [String: String] = [
        "EUR": "🇪🇺"
    ]

    private static let symbols: [String: String] = [
        "USD": "$", "EUR": "€", "JPY": "¥", "GBP": "£", "AUD": "A$",
        "CAD": "C$", "CHF": "Fr", "CNY": "¥", "HKD": "HK$", "INR": "₹",
        "KRW": "₩", "SGD": "S$", "NZD": "NZ$", "BRL": "R$", "ZAR": "R",
        "THB": "฿", "PHP": "₱", "TRY": "₺", "ILS": "₪", "PLN": "zł",
        "SEK": "kr", "NOK": "kr", "DKK": "kr", "CZK": "Kč", "HUF": "Ft",
        "MXN": "$", "IDR": "Rp", "MYR": "RM", "RON": "lei", "BGN": "лв",
        "ISK": "kr"
    ]
}
