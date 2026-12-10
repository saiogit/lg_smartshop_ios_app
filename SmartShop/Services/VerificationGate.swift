//
//  VerificationGate.swift
//  SmartShop
//

import Foundation
import Observation

/// Whether the signed-in customer has finished verifying, and so whether the
/// app is open or restricted.
///
/// Someone who leaves sign-up half way can still sign in. They land on Home
/// with a popup asking them to verify, and nothing but the Verify identity
/// screen in More works until they have.
///
/// One gate covers everything the Verification screen holds: the ID document,
/// the phone number and the email address.
@MainActor
@Observable
final class VerificationGate {
    enum State: Equatable {
        /// Not read yet. The app is not restricted while it waits.
        case unknown
        case restricted
        case clear
    }

    private(set) var state: State = .unknown

    var isRestricted: Bool { state == .restricted }

    /// Restricted when the identity is not verified, or the phone or email is
    /// not. A document that is **pending** review is not restricted: there is
    /// nothing more the customer can do until a person has looked at it.
    nonisolated static func isRestricted(_ info: VerificationInfo) -> Bool {
        switch info.status {
        case .none, .rejected: return true
        case .pending, .verified: return !info.phoneVerified || !info.emailVerified
        }
    }

    /// Reads the flags again. A failed read leaves the state as it was: being
    /// offline must not lock a verified customer out, nor unlock a restricted
    /// one.
    func refresh(using service: any VerificationService) async {
        guard let info = try? await service.info() else { return }
        state = Self.isRestricted(info) ? .restricted : .clear
    }

    /// For the UI tests that need the restricted app.
    func forceRestricted() {
        state = .restricted
    }

    /// For the UI tests, which run on demo data that has nothing verified.
    func disable() {
        state = .clear
    }
}
