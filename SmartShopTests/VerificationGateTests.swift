//
//  VerificationGateTests.swift
//  SmartShopTests
//

import Testing
@testable import SmartShop

@Suite("Verification gate")
struct VerificationGateTests {
    private func info(
        _ status: VerificationStatus, phone: Bool = true, email: Bool = true
    ) -> VerificationInfo {
        VerificationInfo(status: status, phoneVerified: phone, emailVerified: email)
    }

    @Test("no document, or a rejected one, restricts the app")
    func noneAndRejected() {
        #expect(VerificationGate.isRestricted(info(.none)))
        #expect(VerificationGate.isRestricted(info(.rejected)))
    }

    /// Nothing more the customer can do until a person has looked at it.
    @Test("a document under review does not restrict the app")
    func pendingIsOpen() {
        #expect(!VerificationGate.isRestricted(info(.pending)))
        #expect(!VerificationGate.isRestricted(info(.verified)))
    }

    @Test("an unverified phone or email restricts the app, even with the identity done")
    func phoneAndEmail() {
        #expect(VerificationGate.isRestricted(info(.verified, phone: false)))
        #expect(VerificationGate.isRestricted(info(.verified, email: false)))
        #expect(VerificationGate.isRestricted(info(.pending, phone: false)))
    }

    @MainActor
    @Test("the gate starts unknown, which is not restricted")
    func startsOpen() {
        let gate = VerificationGate()
        #expect(gate.state == .unknown)
        #expect(!gate.isRestricted)
    }
}
