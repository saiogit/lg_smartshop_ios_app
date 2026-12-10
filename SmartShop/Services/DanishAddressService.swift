//
//  DanishAddressService.swift
//  SmartShop
//

import Foundation

/// Danish address lookup, all through the Mobile API: street suggestions from
/// `/mobile/addresses/autocomplete`, postcode and town from
/// `/mobile/addresses/postcodes`. DAWA is shut down and no longer called.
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

    /// One row of `GET /mobile/addresses/postcodes`.
    private nonisolated struct PostcodeRow: Decodable, Sendable {
        var postalCode: String?
        var city: String?
    }

    /// One endpoint answers both directions: a postcode gives its town, the
    /// start of a town name gives its postcodes. `[]` is a normal answer (no
    /// provider configured yet) and so is a failed call: the fields stay free
    /// text.
    private func postcodes(matching q: String) async -> [PostcodeRow] {
        let request = APIRequest.get(
            "/mobile/addresses/postcodes",
            query: [URLQueryItem(name: "q", value: q), URLQueryItem(name: "limit", value: "8")],
            auth: .forbidden
        )
        let rows: [PostcodeRow]? = try? await LiveAPIClient(configuration: .current).send(request)
        return rows ?? []
    }

    /// Town for a four-digit postcode.
    func city(forPostalCode code: String) async -> String? {
        guard code.count == 4, code.allSatisfy(\.isNumber) else { return nil }
        return await postcodes(matching: code).first { $0.postalCode == code }?.city
    }

    /// Postcode for a town name, only when the match is unambiguous. A town can
    /// have several postcodes, and the person chooses among those, not us.
    func postalCode(forCity name: String) async -> (code: String, city: String)? {
        let n = name.trimmingCharacters(in: .whitespaces)
        guard n.count >= 3 else { return nil }
        let rows = await postcodes(matching: n)
        guard rows.count == 1, let code = rows[0].postalCode else { return nil }
        return (code, rows[0].city ?? n)
    }
}
