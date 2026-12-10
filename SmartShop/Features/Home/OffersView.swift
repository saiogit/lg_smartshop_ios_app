//
//  OffersView.swift
//  SmartShop
//

import SwiftUI

/// All of this week's top offers in a two-column grid. Port of
/// `routes/_authenticated/tilbud.tsx`.
///
/// The posters are the same weekly banners as the home rail, from
/// `GET /mobile/banners?placement=weekly`. Tapping one opens the full-screen
/// viewer. The design has no discount codes, so none are shown, and the page is
/// public: guests see it too.
struct OffersView: View {
    @Environment(\.strings) private var t
    @Environment(AppEnvironment.self) private var environment

    @State private var offers: [Offer] = []
    @State private var loaded = false
    @State private var lightbox: Int?

    var body: some View {
        AppPageLayout(title: t("home.offersPageTitle")) {
            Text(t("home.weeklyOffersTitle"))
                .font(Theme.display(.title3, weight: .heavy))
                .foregroundStyle(Theme.Colors.green)

            // Only when every poster has the same two dates; never fixed text.
            if let period = OfferPeriod(offers: offers) {
                Text(t("home.offersPeriod")
                    .replacingOccurrences(of: "{from}", with: period.from)
                    .replacingOccurrences(of: "{to}", with: period.to)
                    .replacingOccurrences(of: "{year}", with: String(period.year)))
                    .font(Theme.body(.subheadline))
                    .foregroundStyle(Theme.Colors.green.opacity(0.7))
                    .padding(.top, 2)
            }

            if loaded && offers.isEmpty {
                Text(t("home.offersEmpty"))
                    .font(Theme.body(.subheadline))
                    .foregroundStyle(Theme.Colors.green.opacity(0.6))
                    .padding(.top, Theme.Spacing.md)
            }

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                ForEach(Array(offers.enumerated()), id: \.element.id) { offset, offer in
                    Button { lightbox = offset } label: {
                        PosterCard(offer: offer)
                            .aspectRatio(1, contentMode: .fit)
                    }
                    .buttonStyle(PressScaleButtonStyle())
                    .accessibilityLabel(offer.alt(t))
                }
            }
            .padding(.top, Theme.Spacing.md)
        }
        .lightbox(images: offers.map { $0.lightboxImage(t) }, index: $lightbox)
        .task { await load() }
        .refreshable { await load() }
    }

    private func load() async {
        // The customer's own store's posters join the chain-wide ones. A guest
        // has no store and gets the chain-wide posters.
        let storeID = await environment.profileService.preferredStoreID()
        offers = await environment.offerService.weeklyOffers(storeID: storeID)
        loaded = true
    }
}
