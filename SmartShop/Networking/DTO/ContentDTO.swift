//
//  ContentDTO.swift
//  SmartShop
//

import Foundation

// Wire types for:
//
//   GET /mobile/pages
//   GET /mobile/pages/{key}
//   GET /mobile/posts
//   GET /mobile/posts/{id}
//   GET /mobile/banners
//
// Posts and banners are typed by the spec and were checked against dev on
// 2026-09-25. Their image fields are keys or URLs — see `AssetURL`.
//
// Page CONTENT comes from here; UI LABELS come from /mobile/translations. The
// two are deliberately separate.

nonisolated struct PageDTO: Decodable, Sendable {
    var key: String
    var title: String
    var body: String
    var updatedAt: Date?
}

/// `PostDto`. The text arrives already translated into the language sent as
/// `x-localization` (`da` or `en`), so it is one string per response.
nonisolated struct PostDTO: Decodable, Sendable {
    var id: String
    /// `YYYY-MM-DD`, newest first.
    var date: String
    /// `news`, `opening_soon`, `from_opening` on dev — an open set, so a
    /// string rather than an enum.
    var category: String?
    /// Can be null on the server, so an empty string stands in.
    var title: String
    var body: String?
    /// An image key or URL.
    ///
    /// The server sends `{ type, url, alt }` or null. A plain string is still
    /// read, harmlessly: a post must not vanish, or take the whole board with
    /// it, over the shape of one field.
    var media: String?
    /// `image` or `video` when the server says; nil for the plain-string shape.
    var mediaType: String?
    var mediaAlt: String?

    enum CodingKeys: String, CodingKey {
        case id, date, category, title, body, media
    }

    private struct MediaObject: Decodable {
        var url: String?
        var type: String?
        var alt: String?
    }

    init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        date = try c.decode(String.self, forKey: .date)
        category = try c.decodeIfPresent(String.self, forKey: .category)
        title = (try? c.decodeIfPresent(String.self, forKey: .title)) ?? ""
        body = try c.decodeIfPresent(String.self, forKey: .body)
        if let text = try? c.decodeIfPresent(String.self, forKey: .media) {
            media = text
            mediaType = nil
            mediaAlt = nil
        } else if let object = try? c.decodeIfPresent(MediaObject.self, forKey: .media) {
            media = object.url
            mediaType = object.type
            mediaAlt = object.alt
        } else {
            media = nil
            mediaType = nil
            mediaAlt = nil
        }
    }
}

/// `BannerDto`: promotional artwork, not a discount.
nonisolated struct BannerDTO: Decodable, Sendable {
    var id: String
    /// `weekly` or `weekend` today, but not a constrained column: filter to
    /// the placements the app renders and ignore the rest.
    var placement: String
    var imageUrl: String?
    var alt: String?
    /// Deprecated by the server; ignored.
    var linkUrl: String?
    /// First and last day live (`YYYY-MM-DD`), or missing/null. Absent until
    /// the next backend release reaches dev.
    var validFrom: String?
    var validTo: String?
}
