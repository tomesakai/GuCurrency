import AppIntents
import Foundation

/// An `AppEntity` wrapper so widget configuration can present a searchable
/// dropdown of the supported currencies.
struct CurrencyEntity: AppEntity {
    let id: String

    static var typeDisplayRepresentation: TypeDisplayRepresentation { "Currency" }
    static var defaultQuery: CurrencyEntityQuery { CurrencyEntityQuery() }

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(id)", subtitle: "\(CurrencyCode(id).localizedName)")
    }

    static let usd = CurrencyEntity(id: "USD")
    static let jpy = CurrencyEntity(id: "JPY")
}

struct CurrencyEntityQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [CurrencyEntity] {
        identifiers.map(CurrencyEntity.init(id:))
    }

    func suggestedEntities() async throws -> [CurrencyEntity] {
        CurrencyCode.catalog.map { CurrencyEntity(id: $0.code) }
    }

    func defaultResult() -> CurrencyEntity? { .usd }
}

/// Widget configuration for the pair-trend widget: pick the two currencies.
struct SelectPairIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource { "Select Pair" }
    static var description: IntentDescription { "Choose the currency pair to chart." }

    @Parameter(title: "From") var base: CurrencyEntity?
    @Parameter(title: "To") var quote: CurrencyEntity?

    init() {}
}
