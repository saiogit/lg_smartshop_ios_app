//
//  OfferAndPostTests.swift
//  SmartShopTests
//

import Foundation
import Testing
@testable import SmartShop

@Suite("Asset URLs")
struct AssetURLTests {
    /// Dev sends bare storage keys under a field named `imageUrl`.
    @Test("a relative key with no base is no image, not a broken URL")
    func relativeKeyWithoutBase() {
        #expect(AssetURL.resolve("banners/weekly-tuborg.png", base: nil) == nil)
    }

    @Test("a relative key joins the base when there is one")
    func relativeKeyWithBase() {
        let base = URL(string: "https://cdn.example.dk/assets")!
        #expect(AssetURL.resolve("banners/a.png", base: base)?.absoluteString == "https://cdn.example.dk/assets/banners/a.png")
        #expect(AssetURL.resolve("/banners/a.png", base: base)?.absoluteString == "https://cdn.example.dk/assets/banners/a.png")
    }

    @Test("absolute values are used as they are")
    func absolute() {
        #expect(AssetURL.resolve("https://x.dk/a.png", base: nil)?.absoluteString == "https://x.dk/a.png")
        #expect(AssetURL.resolve("//x.dk/a.png", base: nil)?.absoluteString == "https://x.dk/a.png")
        #expect(AssetURL.resolve("data:image/png;base64,AA==", base: nil) != nil)
    }

    @Test("empty and null are no image")
    func empty() {
        #expect(AssetURL.resolve(nil, base: nil) == nil)
        #expect(AssetURL.resolve("  ", base: nil) == nil)
    }
}

@Suite("Offer service")
struct APIOfferServiceTests {
    private func makeService() -> (APIOfferService, StubURLProtocol.Exchange) {
        let (client, exchange) = makeStubbedClient(tokens: FakeTokenStore(access: "a", refresh: "r"))
        return (APIOfferService(client: client), exchange)
    }

    /// Copied from dev on 2026-09-25, `GET /mobile/banners`, plus one banner
    /// in a placement the app does not render.
    private static let liveBanners = """
    {"success":true,"message":"Success","data":[
      {"id":"89a2656e","placement":"weekly","imageUrl":"banners/weekly-tuborg.png","alt":"Ugens tilbud","linkUrl":null,"storeId":null},
      {"id":"ede888ce","placement":"weekend","imageUrl":"banners/weekend-aeg.png","alt":"Weekendtilbud","linkUrl":null,"storeId":null},
      {"id":"x1","placement":"christmas","imageUrl":"https://x.dk/jul.png","alt":null,"linkUrl":"https://x.dk","storeId":null}]}
    """

    @Test("a rail keeps only its own placement, and a bare key is a missing image")
    func weeklyRail() async throws {
        let (service, exchange) = makeService()
        exchange.queue(.init(status: 200, body: Self.liveBanners))

        let weekly = await service.weeklyOffers()
        #expect(weekly.map(\.id) == ["89a2656e"])
        #expect(weekly.first?.artwork == .missing)
        #expect(weekly.first?.altText == "Ugens tilbud")
        let url = try #require(exchange.recorded.first?.url)
        #expect(url.path == "/mobile/banners")
        #expect(url.query?.contains("placement=weekly") == true)
    }

    @Test("a rail sends the preferred store's id as storeId")
    func railStoreScoped() async throws {
        let (service, exchange) = makeService()
        exchange.queue(.init(status: 200, body: Self.liveBanners))

        _ = await service.weeklyOffers(storeID: "s-1")
        let query = try #require(exchange.recorded.first?.url?.query)
        #expect(query.contains("placement=weekly"))
        #expect(query.contains("storeId=s-1"))
    }

    @Test("a rail that fails to load is empty, not an error")
    func railFailure() async {
        let (service, exchange) = makeService()
        exchange.queue(.init(status: 500, body: #"{"success":false,"message":"boom","code":null,"data":null}"#))

        #expect(await service.weekendOffers().isEmpty)
    }

    @Test("a banner with no image is skipped, and the rows keep the order sent")
    func skipsRowsWithoutAnImage() async {
        let (service, exchange) = makeService()
        exchange.queue(.init(status: 200, body: """
        {"success":true,"data":[
          {"id":"b","placement":"weekly","imageUrl":"https://x.dk/b.png","alt":"B","storeId":null},
          {"id":"gap","placement":"weekly","imageUrl":null,"alt":null,"storeId":null},
          {"id":"a","placement":"weekly","imageUrl":"https://x.dk/a.png","alt":"A","storeId":null}]}
        """))

        let banners = await service.weeklyOffers()
        #expect(banners.map(\.id) == ["b", "a"])
    }

    @Test("the dates are read, and a response without them still loads")
    func validDates() async {
        let (service, exchange) = makeService()
        exchange.queue(.init(status: 200, body: """
        {"success":true,"data":[
          {"id":"a","placement":"weekly","imageUrl":"https://x.dk/a.png","alt":null,"validFrom":"2026-07-27","validTo":"2026-08-09","linkUrl":"https://x.dk"},
          {"id":"b","placement":"weekly","imageUrl":"https://x.dk/b.png","alt":null}]}
        """))

        let banners = await service.weeklyOffers()
        #expect(banners.count == 2)
        #expect(banners[0].validFrom == "2026-07-27")
        #expect(banners[0].validTo == "2026-08-09")
        // Before the next backend release the fields are not sent at all.
        #expect(banners[1].validFrom == nil)
    }

    @Test("the weekly list is public: no token is sent, and a 401 is not special")
    func publicRead() async throws {
        let (client, exchange) = makeStubbedClient(tokens: FakeTokenStore())
        let service = APIOfferService(client: client)
        exchange.queue(.init(status: 200, body: Self.liveBanners))

        _ = await service.weeklyOffers(storeID: nil)
        let url = try #require(exchange.recorded.first?.url)
        #expect(url.path == "/mobile/banners")
        #expect(exchange.recorded.first?.value(forHTTPHeaderField: "Authorization") == nil)
    }
}

@Suite("Offer period")
struct OfferPeriodTests {
    private func offer(_ id: String, from: String?, to: String?) -> Offer {
        Offer(id: id, artwork: .missing, altText: nil, validFrom: from, validTo: to)
    }

    @Test("every poster with the same two dates gives a line, without leading zeros")
    func sameDates() {
        let period = OfferPeriod(offers: [
            offer("a", from: "2026-07-27", to: "2026-08-09"),
            offer("b", from: "2026-07-27", to: "2026-08-09"),
        ])
        #expect(period == OfferPeriod(offers: [offer("a", from: "2026-07-27", to: "2026-08-09")]))
        #expect(period?.from == "27/7")
        #expect(period?.to == "9/8")
        #expect(period?.year == 2026)
    }

    @Test("different dates, a missing date, or no posters give no line")
    func noLine() {
        #expect(OfferPeriod(offers: [
            offer("a", from: "2026-07-27", to: "2026-08-09"),
            offer("b", from: "2026-07-28", to: "2026-08-09"),
        ]) == nil)
        #expect(OfferPeriod(offers: [offer("a", from: nil, to: "2026-08-09")]) == nil)
        #expect(OfferPeriod(offers: [offer("a", from: "2026-07-27", to: nil)]) == nil)
        #expect(OfferPeriod(offers: []) == nil)
    }
}

@Suite("Post service")
struct APIPostServiceTests {
    private func makeService() -> (APIPostService, StubURLProtocol.Exchange) {
        let (client, exchange) = makeStubbedClient(tokens: FakeTokenStore())
        return (APIPostService(client: client), exchange)
    }

    @Test("the live payload decodes, with categories mapped from the API's spelling")
    func liveShape() async throws {
        let (service, exchange) = makeService()
        // Copied from dev on 2026-09-25, `GET /mobile/posts`, plus two edge cases.
        exchange.queue(.init(status: 200, body: """
        {"success":true,"message":"Success","data":[
          {"id":"ce673860","date":"2026-09-12","category":"news","title":"Nyt sortiment i butikkerne","body":"Tekst.","media":null,"storeId":null},
          {"id":"bde25e0a","date":"2026-09-05","category":"opening_soon","title":"Ny Smart Shop 24-7 på vej","body":"Tekst.","media":null,"storeId":null},
          {"id":"501b98a5","date":"2026-08-21","category":"from_opening","title":"Tak for en god åbningsdag","body":null,"media":"posts/aabning.jpg","storeId":null},
          {"id":"n4","date":"2026-08-01","category":"recipe","title":"Opskrift","body":"x","media":"https://x.dk/v.mp4","storeId":null}]}
        """))

        let posts = try await service.posts(limit: 2)
        #expect(posts.map(\.categoryKey) == [.news, .openingSoon, .fromOpening, nil])
        #expect(posts[0].title(.de) == "Nyt sortiment i butikkerne")
        // A bare key is no picture yet — the card is text-only, not broken.
        #expect(posts[2].media == nil)
        #expect(posts[2].body(.da) == "")
        #expect(posts[3].media?.type == "video")
        #expect(exchange.recorded.first?.url?.query?.contains("limit=2") == true)
        #expect(exchange.recorded.first?.value(forHTTPHeaderField: "Authorization") == nil)
    }
    @Test("media sent as an object is read, and its type wins")
    func mediaObject() async throws {
        let (service, exchange) = makeService()
        exchange.queue(.init(status: 200, body: """
        {"success":true,"message":"Success","data":[
          {"id":"a","date":"2026-12-01","category":"news","title":"Med billede","body":"x","media":{"url":"https://x.dk/a.jpg","type":"image"}},
          {"id":"b","date":"2026-12-02","category":"news","title":"Uden","body":"x","media":null}]}
        """))

        let posts = try await service.posts(limit: nil)
        #expect(posts.count == 2)
        #expect(posts[0].media?.type == "image")
        #expect(posts[0].media?.url?.absoluteString == "https://x.dk/a.jpg")
        #expect(posts[1].media == nil)
    }

    @Test("a post with a null title and body still loads, and media alt is kept")
    func nullTitleAndAlt() async throws {
        let (service, exchange) = makeService()
        exchange.queue(.init(status: 200, body: """
        {"success":true,"message":"Success","data":[
          {"id":"a","date":"2026-12-01","category":"news","title":null,"body":null,"media":{"type":"image","url":"https://x.dk/a.jpg","alt":"Billede"}},
          {"id":"b","date":"2026-12-02","category":"news","title":"Med titel","body":"x","media":null}]}
        """))

        let posts = try await service.posts(limit: nil)
        #expect(posts.count == 2)
        #expect(posts[0].title(.da) == "")
        #expect(posts[0].media?.alt(.da) == "Billede")
    }

    @Test("a store id is sent as storeId, and left out when there is none")
    func storeScoped() async throws {
        let (service, exchange) = makeService()
        exchange.queue(.init(status: 200, body: #"{"success":true,"message":"Success","data":[]}"#))
        exchange.queue(.init(status: 200, body: #"{"success":true,"message":"Success","data":[]}"#))

        _ = try await service.posts(limit: 5, storeID: "s-1")
        _ = try await service.posts(limit: 5, storeID: nil)
        #expect(exchange.recorded[0].url?.query?.contains("storeId=s-1") == true)
        #expect(exchange.recorded[1].url?.query?.contains("storeId") == false)
    }
}
