//
//  VerifyIdentitySheet.swift
//  SmartShop
//

import SwiftUI

/// The popup that asks a customer who has not finished verifying to do so.
///
/// Shaped like `GuestGateSheet`, the app's other gate. It has one button and no
/// way to close it: the only way on is to verify, so it cannot be swiped away.
struct VerifyIdentitySheet: View {
    @Environment(\.strings) private var t

    /// Opens More at the Verify identity screen.
    var onVerify: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            OvalIcon(systemName: "exclamationmark.shield", background: Theme.Colors.lime,
                     size: CGSize(width: 64, height: 48))

            Text(t("verify.gate.title"))
                .font(Theme.display(.title3))
                .foregroundStyle(Theme.Colors.ink)
                .multilineTextAlignment(.center)
                .padding(.top, Theme.Spacing.md)

            Text(t("verify.gate.description"))
                .font(Theme.body(.subheadline))
                .foregroundStyle(Theme.Colors.ink.opacity(0.6))
                .multilineTextAlignment(.center)
                .lineSpacing(3)
                .padding(.top, Theme.Spacing.sm)

            Button(t("verify.gate.button"), action: onVerify)
                .buttonStyle(VerifyGateButtonStyle())
                .padding(.top, Theme.Spacing.lg)
                .accessibilityIdentifier("verifyGateButton")
        }
        .padding(Theme.Spacing.lg)
        .frame(maxWidth: 480)
        .frame(maxWidth: .infinity)
        .presentationDetents([.height(360)])
        .presentationCornerRadius(Theme.Radius.card)
        .presentationBackground(.white)
        .interactiveDismissDisabled()
    }
}

private struct VerifyGateButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.display(.body, weight: .bold))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 56)
            .background(Capsule().fill(Theme.Colors.lime))
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}
