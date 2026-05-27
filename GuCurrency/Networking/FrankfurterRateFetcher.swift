import Foundation

/// `RateProviding` backed by the keyless, ECB-sourced Frankfurter API.
/// Decodes rate numbers straight into `Decimal` so no precision is lost in transit.
struct FrankfurterRateFetcher: RateProviding {
    enum FetchError: Error {
        case invalidURL
        case badResponse(status: Int)
    }

    private let host = "https://api.frankfurter.dev/v1"
    private let session: URLSession

    init(session: URLSession = .shared) {
        self.session = session
    }

    func latestRates(base: CurrencyCode, symbols: [CurrencyCode]) async throws -> RateSnapshot {
        var components = URLComponents(string: "\(host)/latest")
        var query = [URLQueryItem(name: "base", value: base.code)]
        if !symbols.isEmpty {
            query.append(URLQueryItem(name: "symbols", value: symbols.map(\.code).joined(separator: ",")))
        }
        components?.queryItems = query
        guard let url = components?.url else { throw FetchError.invalidURL }

        let payload: LatestPayload = try await get(url)
        return RateSnapshot(
            base: CurrencyCode(payload.base),
            date: Self.day.date(from: payload.date) ?? .now,
            rates: payload.rates
        )
    }

    func history(base: CurrencyCode, quote: CurrencyCode, days: Int) async throws -> RateHistory {
        let end = Date.now
        let start = Calendar.current.date(byAdding: .day, value: -max(days, 1), to: end) ?? end
        let range = "\(Self.day.string(from: start))..\(Self.day.string(from: end))"

        var components = URLComponents(string: "\(host)/\(range)")
        components?.queryItems = [
            URLQueryItem(name: "base", value: base.code),
            URLQueryItem(name: "symbols", value: quote.code)
        ]
        guard let url = components?.url else { throw FetchError.invalidURL }

        let payload: HistoryPayload = try await get(url)
        let points = payload.rates
            .compactMap { key, value -> RatePoint? in
                guard let date = Self.day.date(from: key), let rate = value[quote.code] else { return nil }
                return RatePoint(date: date, rate: rate)
            }
            .sorted { $0.date < $1.date }
        return RateHistory(base: base, quote: quote, points: points)
    }

    private func get<T: Decodable>(_ url: URL) async throws -> T {
        let (data, response) = try await session.data(from: url)
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw FetchError.badResponse(status: http.statusCode)
        }
        return try JSONDecoder().decode(T.self, from: data)
    }

    private static let day: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()
}

private struct LatestPayload: Decodable {
    let base: String
    let date: String
    let rates: [String: Decimal]
}

private struct HistoryPayload: Decodable {
    let base: String
    let rates: [String: [String: Decimal]]
}
