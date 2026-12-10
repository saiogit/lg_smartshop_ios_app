//
//  APIOfferService.swift
//  SmartShop
//

import Foundation

/// `OfferService` over the Mobile API.
///
/// Every poster on the app is a **banner** (`/mobile/banners`): the weekend
/// carousel (`placement=weekend`) and the weekly top offers (`placement=weekly`),
/// which feed both the home rail and the offers page. Both reads are public.
/// `/mobile/offers` is deprecated and no longer called: the design has no
/// discount codes.
nonisolated struct APIOfferService: OfferService {
    private let client: any APIClient

    init(client: any APIClient) {
        self.client = client
    }

    init(configuration: APIConfiguration = .current) {
        self.init(client: LiveAPIClient(configuration: configuration))
    }

    func weekendOffers() async -> [Offer] {
        await banners(placement: "weekend", storeID: nil)
    }

    func weeklyOffers() async -> [Offer] {
        await banners(placement: "weekly", storeID: nil)
    }

    func weekendOffers(storeID: String?) async -> [Offer] {
        await banners(placement: "weekend", storeID: storeID)
    }

    func weeklyOffers(storeID: String?) async -> [Offer] {
        await banners(placement: "weekly", storeID: storeID)
    }

    /// A rail that fails to load is an empty rail, as the bundled one could
    /// never fail — the home screen is not the place for an error. Rows come
    /// back in the order the admin set, and are shown in it.
    private func banners(placement: String, storeID: String?) async -> [Offer] {
        var query = [URLQueryItem(name: "placement", value: placement)]
        if let storeID { query.append(URLQueryItem(name: "storeId", value: storeID)) }
        let request = APIRequest.get("/mobile/banners", query: query, auth: .optional)
        guard let banners: [BannerDTO] = try? await client.send(request) else { return [] }
        // Filtered here too: `placement` is an open set server-side. A row with
        // no image has nothing to show, so it is skipped.
        return banners
            .filter { $0.placement == placement && $0.imageUrl != nil }
            .map {
                Offer(
                    id: $0.id,
                    artwork: Artwork(apiValue: $0.imageUrl),
                    altText: $0.alt,
                    validFrom: $0.validFrom,
                    validTo: $0.validTo
                )
            }
    }
}
