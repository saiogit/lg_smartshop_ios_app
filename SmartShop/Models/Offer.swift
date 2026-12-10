//
//  Offer.swift
//  SmartShop
//

import SwiftUI

/// An image the app shows: bundled, remote, or not there at all.
///
/// Offers, banners and posts used to be asset-catalog images. On the Mobile API
/// they are remote — and on dev every one of them is *missing*, because the
/// seeded keys have no files behind them. So the missing case is modelled
/// rather than treated as an error, and every screen that draws one has a
/// placeholder for it.
nonisolated enum Artwork: Hashable, Sendable {
    case bundled(ImageResource)
    case remote(URL)
    case missing

    /// From an API image field, which may be a URL or a bare storage key.
    init(apiValue: String?) {
        self = AssetURL.resolve(apiValue).map(Artwork.remote) ?? .missing
    }
}

/// One promotional poster on the home screen — a **banner**, in the API's terms.
///
/// The web hard-codes these as imports and swaps the files each week. That is
/// fine for a site you redeploy; an app cannot ship a new binary every Friday.
/// So they are data behind `OfferService`.
///
/// The offers page shows the same weekly banners as the home rail: the design
/// has no discount codes, so `/mobile/offers` is no longer called.
nonisolated struct Offer: Identifiable, Hashable, Sendable {
    let id: String
    var artwork: Artwork
    /// Catalog key for the description of a bundled banner.
    var altKey: String?
    /// The server's own description. Used as-is; never invented.
    var altText: String?
    /// First and last day the poster is live, as the server's `YYYY-MM-DD`
    /// (Danish time). Only used for the offers page's period line: everything
    /// the API returns is live now, so nothing is filtered by date.
    var validFrom: String?
    var validTo: String?

    init(id: String, image: ImageResource, altKey: String) {
        self.id = id
        artwork = .bundled(image)
        self.altKey = altKey
    }

    init(id: String, artwork: Artwork, altText: String?, validFrom: String? = nil, validTo: String? = nil) {
        self.id = id
        self.artwork = artwork
        self.altText = altText
        self.validFrom = validFrom
        self.validTo = validTo
    }

    @MainActor
    func alt(_ t: Translator) -> String {
        altText ?? t(altKey ?? "home.offerImageAlt")
    }
}

/// The "Valid from 27/7 through 9/8 2026" line on the offers page.
///
/// Built from the posters' own dates and shown only when every poster has the
/// same two dates, both set. Otherwise there is no line: the text is never
/// fixed in the app.
nonisolated struct OfferPeriod: Equatable, Sendable {
    /// Day and month without leading zeros, e.g. `27/7`.
    var from: String
    var to: String
    /// The year of the last day, written once at the end.
    var year: Int

    init?(offers: [Offer]) {
        guard let first = offers.first,
              let from = first.validFrom, let to = first.validTo,
              offers.allSatisfy({ $0.validFrom == from && $0.validTo == to }),
              let start = Self.parts(from), let end = Self.parts(to)
        else { return nil }
        self.from = "\(start.day)/\(start.month)"
        self.to = "\(end.day)/\(end.month)"
        self.year = end.year
    }

    private static func parts(_ value: String) -> (year: Int, month: Int, day: Int)? {
        let numbers = value.prefix(10).split(separator: "-").compactMap { Int($0) }
        guard numbers.count == 3 else { return nil }
        return (numbers[0], numbers[1], numbers[2])
    }
}

/// Supplies the offer rails on the home screen and the offers page. Both
/// endpoints are public, so guests can read them too.
nonisolated protocol OfferService: Sendable {
    /// The fixed Friday–Sunday strip: banners placed `weekend`.
    func weekendOffers() async -> [Offer]
    /// This week's carousel: banners placed `weekly`.
    func weeklyOffers() async -> [Offer]
    /// The same rails with the customer's preferred store's own banners added
    /// to the chain-wide ones. Nil asks for chain-wide only.
    func weekendOffers(storeID: String?) async -> [Offer]
    func weeklyOffers(storeID: String?) async -> [Offer]
}

nonisolated extension OfferService {
    /// For services with no per-store content, such as the bundled one.
    func weekendOffers(storeID: String?) async -> [Offer] { await weekendOffers() }
    func weeklyOffers(storeID: String?) async -> [Offer] { await weeklyOffers() }
}

/// Reads from the asset catalog. Used by the UI tests and previews.
nonisolated struct BundledOfferService: OfferService {
    // The generated asset symbols are main-actor.
    func weekendOffers() async -> [Offer] {
        await MainActor.run { [
            Offer(id: "weekend-egg", image: .weekendEggBanner, altKey: "home.weekendEggAlt"),
            Offer(id: "weekend-candy", image: .favoriteCandyBanner, altKey: "home.weekendCandyAlt")
        ] }
    }

    func weeklyOffers() async -> [Offer] {
        await MainActor.run { [
            Offer(id: "tuborg", image: .offerTuborg, altKey: "home.offerImageAlt"),
            Offer(id: "isvafler", image: .offerIsvafler, altKey: "home.offerImageAlt"),
            Offer(id: "kakaomaelk", image: .offerKakaomaelk, altKey: "home.offerImageAlt"),
            Offer(id: "vin", image: .offerVin, altKey: "home.offerImageAlt")
        ] }
    }
}
