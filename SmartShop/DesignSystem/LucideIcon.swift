//
//  LucideIcon.swift
//  SmartShop
//

import SwiftUI

/// An icon from the client's design, which draws its icons with Lucide
/// (lucide.dev, ISC licence). The shapes come from the prototype's own code, so
/// they match it exactly. They live in the asset catalog as `lucide-<name>`
/// vectors, and take the colour of the surrounding `foregroundStyle`.
struct LucideIcon: View {
    private let name: String
    private let size: CGFloat

    init(_ name: String, size: CGFloat = 20) {
        self.name = name
        self.size = size
    }

    var body: some View {
        // Decorative: the button or row around it carries the label.
        Image(decorative: "lucide-\(name)")
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
    }

    /// The Lucide icon the design uses for an SF Symbol the app used to draw.
    /// Nil when the design has no counterpart, and the SF Symbol stays.
    static func name(forSymbol symbol: String) -> String? {
        switch symbol {
        case "arrow.left": "arrow-left"
        case "arrow.right": "arrow-right"
        case "arrow.counterclockwise": "rotate-ccw"
        case "checkmark": "check"
        case "checkmark.circle.fill": "circle-check"
        case "checkmark.seal.fill": "badge-check"
        case "checkmark.shield": "shield-check"
        case "xmark.shield": "shield-x"
        case "exclamationmark.shield": "shield-alert"
        case "exclamationmark.triangle": "triangle-alert"
        case "chevron.left": "chevron-left"
        case "chevron.right": "chevron-right"
        case "chevron.down": "chevron-down"
        case "clock": "clock"
        case "calendar": "calendar-days"
        case "ticket": "ticket"
        case "mappin.and.ellipse": "map-pin"
        case "location.north.line": "navigation"
        case "phone": "phone"
        case "envelope": "mail"
        case "envelope.badge.shield.half.filled": "mail-check"
        case "lock.fill": "lock"
        case "magnifyingglass": "search"
        case "xmark": "x"
        case "key": "key-round"
        case "info.circle": "info"
        case "globe": "globe"
        case "questionmark.circle": "circle-question-mark"
        case "book": "book-open"
        case "person.badge.plus": "user-plus"
        case "person.text.rectangle": "id-card"
        case "square.and.arrow.up": "upload"
        case "iphone": "smartphone"
        case "wave.3.right": "nfc"
        case "door.left.hand.open": "door-open"
        case "barcode.viewfinder": "scan-line"
        case "doc.text": "receipt-text"
        case "house": "house"
        case "gift": "gift"
        case "square.grid.2x2": "layout-grid"
        case "eye": "eye"
        case "eye.slash": "eye-off"
        case "heart": "heart"
        case "heart.fill": "heart-fill"
        default: nil
        }
    }
}

/// An icon passed around as an SF Symbol name. Draws the design's Lucide icon
/// when it has one for that name, and the SF Symbol otherwise.
struct SymbolImage: View {
    let name: String
    var size: CGFloat = 20

    var body: some View {
        if let lucide = LucideIcon.name(forSymbol: name) {
            LucideIcon(lucide, size: size)
        } else {
            Image(systemName: name).font(.system(size: size, weight: .semibold))
        }
    }
}

extension Label where Title == Text, Icon == SymbolImage {
    /// `Label(title, systemImage:)` with the design's icon where it has one.
    nonisolated init(_ title: String, symbol: String, size: CGFloat = 16) {
        self.init {
            Text(title)
        } icon: {
            SymbolImage(name: symbol, size: size)
        }
    }
}
