//
//  StoreCatalog.swift
//  SmartShop
//

import Foundation
import Observation
import CoreLocation

/// The app's view of the store list and which of them are favourites.
///
/// Replaces reading `Store.all` directly and the `UserDefaults`-backed
/// `FavoritesStore`. One type owns both because the API answers both in one
/// call: each row from `/mobile/stores` already says whether it is a favourite.
///
/// ## No bundled fallback
///
/// The list starts empty and the screens show a spinner until the first load
/// answers. The bundled `stores.json` is no longer shown: it was in a different
/// order from the server's and carried no distances, so it flashed and then
/// reordered. `Store.named` still reads it for a lookup by slug.
@MainActor
@Observable
final class StoreCatalog {
    /// Empty until the first load answers. The bundled list is deliberately
    /// not shown in the meantime: it is in a different order from the server's
    /// and has none of its distances, so showing it first made the list jump.
    private(set) var stores: [Store] = []
    private(set) var isLoading = false
    /// False until a load has finished, successfully or not. The screens show
    /// a spinner until then, so an empty list never flashes "no results".
    private(set) var hasLoaded = false
    /// Set when the last load failed.
    private(set) var lastLoadError: (any Error)?

    private let service: any StoreService
    /// Favourites for someone who is not signed in.
    ///
    /// Guest mode has no account to put them on, so they stay on the device,
    /// exactly as they did before. Signing in does not migrate them: the
    /// account's own list wins, because that is the one that survives a new
    /// phone.
    private let localFavourites: LocalFavourites

    /// Where the phone is, or nil when there is no permission or no fix.
    /// Injectable so tests never ask for location.
    private let locate: @MainActor () async -> CLLocationCoordinate2D?

    init(
        service: any StoreService,
        localFavourites: LocalFavourites = LocalFavourites(),
        locate: @escaping @MainActor () async -> CLLocationCoordinate2D? = {
            guard let point = try? await LocationFinder().current() else { return nil }
            return CLLocationCoordinate2D(latitude: point.lat, longitude: point.lng)
        }
    ) {
        self.service = service
        self.localFavourites = localFavourites
        self.locate = locate
    }

    // MARK: - Loading

    /// Finds the phone, then loads the list once, so the server can sort
    /// nearest first and fill in each row's distance. Without permission or a
    /// fix it loads without a point: the server answers alphabetically, or by
    /// the home address on file.
    ///
    /// Locating comes first, and the spinner covers it, so there is never an
    /// alphabetical list on screen that then reorders.
    func loadNearby() async {
        isLoading = true
        let point = await locate()
        await load(near: point)
    }

    func load(near: CLLocationCoordinate2D? = nil) async {
        isLoading = true
        defer {
            isLoading = false
            hasLoaded = true
        }
        do {
            stores = try await service.stores(near: near, matching: nil)
            lastLoadError = nil
        } catch {
            // The list from the last good load, if any, stays; there is no
            // bundled one to fall back on.
            lastLoadError = error
        }
    }

    func store(slug: String) -> Store? {
        stores.first { $0.slug == slug } ?? Store.named(slug)
    }

    // MARK: - Favourites

    /// Slugs, because that is what every screen already holds.
    var favouriteSlugs: [String] {
        let fromAccount = stores.filter { $0.isFavourite == true }.map(\.slug)
        return fromAccount.isEmpty ? localFavourites.slugs : fromAccount
    }

    var favourites: [Store] {
        favouriteSlugs.compactMap { store(slug: $0) }
    }

    func isFavourite(_ slug: String) -> Bool {
        favouriteSlugs.contains(slug)
    }

    /// Adds or removes a favourite.
    ///
    /// Tries the account first and falls back to the device when nobody is
    /// signed in — which is how guest mode keeps working without the screens
    /// needing to know which case they are in.
    func toggleFavourite(_ slug: String) async {
        let wasFavourite = isFavourite(slug)

        guard let remoteID = store(slug: slug)?.remoteID else {
            localFavourites.toggle(slug)
            return
        }

        // Optimistic: the heart should fill on the tap, not on the round trip.
        setFavouriteLocally(slug, to: !wasFavourite)

        do {
            if wasFavourite {
                try await service.removeFavourite(storeID: remoteID)
            } else {
                try await service.addFavourite(storeID: remoteID)
            }
        } catch APIError.unauthorized {
            // Guest mode. Keep it on the device instead.
            localFavourites.toggle(slug)
        } catch {
            // Put the heart back rather than leaving the screen claiming
            // something the account does not agree with.
            setFavouriteLocally(slug, to: wasFavourite)
        }
    }

    private func setFavouriteLocally(_ slug: String, to isFavourite: Bool) {
        guard let index = stores.firstIndex(where: { $0.slug == slug }) else { return }
        stores[index].isFavourite = isFavourite
    }
}

/// Device-local favourite stores, as a list of store slugs.
///
/// Port of `src/lib/favorites.ts`, which keeps them in `localStorage`. Only
/// used when nobody is signed in — an account's favourites live on the account,
/// which is what makes them survive a reinstall.
@MainActor
@Observable
final class LocalFavourites {
    private static let key = "smartshop.favorites"

    private(set) var slugs: [String]
    /// Injectable so tests get a store of their own — sharing
    /// `UserDefaults.standard` let one test's favourite invert the next one's
    /// toggle.
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        slugs = defaults.stringArray(forKey: Self.key) ?? []
    }

    func toggle(_ slug: String) {
        if let index = slugs.firstIndex(of: slug) {
            slugs.remove(at: index)
        } else {
            slugs.append(slug)
        }
        defaults.set(slugs, forKey: Self.key)
    }
}
