//
//  MitIDCallback.swift
//  SmartShop
//

import Foundation

/// The MitID deep link, parsed.
///
/// The server's `/mobile/identity/mitid/callback` finishes a MitID round trip by
/// redirecting the browser to one of:
///
///     smartshop://mitid?status=success&reference=<one-time ref>&state=<state>
///     smartshop://mitid?status=error&reason=<reason>&state=<state>
///
/// The OIDC `code` never appears here by design: a code in browser history is
/// replayable, whereas the reference is single-use and worthless once redeemed.
nonisolated struct MitIDCallback: Sendable, Equatable {
    enum Outcome: Sendable, Equatable {
        /// Redeem this at `/auth/mitid/complete`.
        case success(reference: String)
        /// `cancelled`, `session_expired`, and so on. See `MitIDFailureReason`.
        case failure(reason: String?)
    }

    var outcome: Outcome
    /// Echoed from the session that started this. Absent when the callback was
    /// reached without one.
    var state: String?

    /// Parses a `smartshop://mitid` URL, and returns nil for anything else.
    init?(url: URL) {
        guard url.scheme?.lowercased() == "smartshop" else { return nil }

        // The host carries the route for `smartshop://mitid?…`, but a URL
        // written `smartshop:///mitid` puts it in the path instead.
        let route = (url.host() ?? url.path().trimmingCharacters(in: CharacterSet(charactersIn: "/")))
            .lowercased()
        guard route == "mitid" else { return nil }

        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        func value(_ name: String) -> String? {
            items.first { $0.name == name }?.value?.nilIfEmpty
        }

        state = value("state")

        if let reference = value("reference"), value("status") != "error" {
            outcome = .success(reference: reference)
        } else {
            outcome = .failure(reason: value("reason"))
        }
    }

    /// Whether this callback belongs to the sign-in attempt that was started.
    ///
    /// The reference is single-use server-side, but that protects the server,
    /// not the app: without this check a deep link injected from anywhere hands
    /// the app a reference it never asked for, and it would sign the user in as
    /// whoever minted it.
    ///
    /// A callback with no state is **not** a match. Treating a missing state as
    /// acceptable would defeat the whole check.
    func matches(state expected: String) -> Bool {
        state == expected
    }
}

/// The server's `reason` on a `status=error` return, read the same way by
/// sign-in and verification.
///
/// The values are the backend's (`MITID_MOBILE_OPEN_QUESTIONS.md` §3).
/// `access_denied` and `user_cancelled` are the broker's spellings, which the
/// server normalises to `cancelled`; they are kept as aliases so a change of
/// broker or server cannot turn a cancel back into an error.
nonisolated enum MitIDFailureReason: Sendable, Equatable {
    /// The customer backed out inside MitID. Not an error.
    case cancelled
    /// More than ten minutes passed, or the session was never found.
    case expired
    /// That MitID identity is already on another account. Retrying never helps.
    case alreadyLinked
    /// The account is closed. Retrying never helps.
    case accountClosed
    /// Sign-up reached the server without accepted terms.
    case termsNotAccepted
    /// `verification_failed`, `provider_error`, `missing_code`, or a code we do
    /// not know yet. The server may add codes; they land here, never in a crash.
    case other

    init(_ reason: String?) {
        switch reason {
        case "cancelled", "access_denied", "user_cancelled": self = .cancelled
        case "session_expired": self = .expired
        case "already_linked": self = .alreadyLinked
        case "account_closed": self = .accountClosed
        case "terms_not_accepted": self = .termsNotAccepted
        default: self = .other
        }
    }

    /// The translation key to show, or nil for a cancel, which shows nothing.
    var messageKey: String? {
        switch self {
        case .cancelled: nil
        case .expired: "mitid.errorExpired"
        case .alreadyLinked: Self.alreadyLinkedKey
        case .accountClosed: Self.accountClosedKey
        case .termsNotAccepted: "mitid.errorTerms"
        case .other: "mitid.errorGeneric"
        }
    }

    private static let alreadyLinkedKey = "mitid.errorAlreadyLinked"
    private static let accountClosedKey = "mitid.errorAccountClosed"

    /// Whether offering MitID again could succeed after this message.
    ///
    /// False only for the two outcomes a retry cannot change. A generic "try
    /// again" there sends the customer round a loop that never ends.
    static func allowsRetry(afterMessageKey key: String) -> Bool {
        key != alreadyLinkedKey && key != accountClosedKey
    }
}

nonisolated private extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}
