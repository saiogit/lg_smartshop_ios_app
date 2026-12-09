//
//  MyStoreModel.swift
//  SmartShop
//

import Foundation
import Observation

/// The user's chosen store plus every store sorted by distance from home.
/// Port of `hooks/useMyStore.ts`.
///
/// The home address is geocoded once through DAWA and the coordinates cached
/// on the profile, so later pages can sort without another lookup.
@MainActor
@Observable
final class MyStoreModel {
    private(set) var profile: StoreProfile?
    private(set) var loaded = false
    private(set) var saving = false
    private var geoFailed = false

    private let profiles: any ProfileService

    init(profiles: any ProfileService) {
        self.profiles = profiles
    }

    var slug: String? { profile?.favoriteStore }
    var store: Store? { slug.flatMap(Store.named) }
    var hasAddress: Bool { !(profile?.adresse.trimmingCharacters(in: .whitespaces).isEmpty ?? true) }
    var locating: Bool { hasAddress && profile?.home == nil && !geoFailed }
    var sorted: [(store: Store, km: Double?)] { Store.byDistance(from: profile?.home) }
    var nearest: (store: Store, km: Double?)? { profile?.home == nil ? nil : sorted.first }

    func load() async {
        profile = try? await profiles.storeProfile()
        loaded = true
        // The server geocodes the address on file while it builds the profile
        // (`POST /me/home-location`), so a missing point here means it could
        // not place the address, or has no provider configured yet. The app no
        // longer geocodes itself: DAWA, which it used, is shut down. Without a
        // point the screen shows the list without distances.
        if let p = profile, p.home == nil, hasAddress { geoFailed = true }
    }

    func setStore(_ slug: String) async {
        saving = true
        defer { saving = false }
        guard (try? await profiles.setFavoriteStore(slug, home: nil)) != nil else { return }
        profile?.favoriteStore = slug
    }
}
