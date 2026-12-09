//
//  DanishAddressService.swift
//  SmartShop
//

import Foundation

/// Danish address lookup. Suggestions come from the Mobile API; the postcode,
/// town and geocoding calls below still go to DAWA, which is shut down (see
/// the open question for backend).
/// Port of `AddressAutocomplete.tsx` and `usePostalCitySync.ts`.
struct DanishAddressService: Sendable {
    struct Suggestion: Identifiable, Hashable, Sendable {
        var id: String { text }
        var text: String
        /// Street and number, e.g. "Egedalvej 11".
        var street: String
        var postalCode: String
        var city: String
    }

    private static let base = "https://api.dataforsyningen.dk"

    /// The wire shape of one suggestion from `GET /mobile/addresses/autocomplete`.
    private nonisolated struct Row: Decodable, Sendable {
        var text: String?
        var addressLine1: String?
        var postalCode: String?
        var city: String?
    }

    /// Up to eight matches for a partial address (three characters or more),
    /// from the Mobile API, which replaced DAWA after DAWA was shut down.
    ///
    /// `[]` is a normal answer: the server returns it, never an error, when its
    /// address provider is down or not configured yet. A failed call is the
    /// same, so the street field stays free text and sign-up is never blocked
    /// on a suggestion.
    func suggestions(for query: String) async -> [Suggestion] {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard q.count >= 3 else { return [] }
        let request = APIRequest.get(
            "/mobile/addresses/autocomplete",
            query: [URLQueryItem(name: "q", value: q), URLQueryItem(name: "limit", value: "8")],
            auth: .forbidden
        )
        guard let rows: [Row] = try? await LiveAPIClient(configuration: .current).send(request) else { return [] }
        return rows.compactMap { row in
            guard let street = row.addressLine1, !street.isEmpty,
                  let postnr = row.postalCode, !postnr.isEmpty else { return nil }
            return Suggestion(text: row.text ?? street, street: street, postalCode: postnr, city: row.city ?? "")
        }
    }

    /// Town for a four-digit postcode.
    func city(forPostalCode code: String) async -> String? {
        guard code.count == 4, code.allSatisfy(\.isNumber) else { return nil }
        struct Row: Decodable { var navn: String? }
        let row: Row? = await get(URL(string: Self.base + "/postnumre/\(code)"))
        return row?.navn
    }

    /// Postcode for a town name, only when the match is unambiguous.
    func postalCode(forCity name: String) async -> (code: String, city: String)? {
        let n = name.trimmingCharacters(in: .whitespaces)
        guard n.count >= 3 else { return nil }
        var components = URLComponents(string: Self.base + "/postnumre")!
        components.queryItems = [URLQueryItem(name: "navn", value: n)]
        struct Row: Decodable { var nr: String?; var navn: String? }
        guard let rows: [Row] = await get(components.url), rows.count == 1, let nr = rows[0].nr else { return nil }
        return (nr, rows[0].navn ?? n)
    }

    private func get<T: Decodable>(_ url: URL?) async -> T? {
        guard let url else { return nil }
        var request = URLRequest(url: url)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200
        else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }
}
