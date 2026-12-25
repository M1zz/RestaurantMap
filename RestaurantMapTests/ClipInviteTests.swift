//
//  ClipInviteTests.swift
//  친구에게 보내는 내 이름을 건 맛집 링크 (→ ClipInvite.swift)
//

import XCTest
@testable import RestaurantMap

final class ClipInviteTests: XCTestCase {
    private let base = "https://appclip.apple.com/id?p=com.Ysoup.restaurantmap.Clip"

    /// 목록 이름 · 종류 · 이름 · 음식 종류 · 점수 · 좌표가 링크를 거쳐 그대로 돌아온다. 이름에 쉼표가 있어도 된다.
    func testInviteLinkRoundTrips() throws {
        let invite = ClipInvite(title: "레오의 맛집", kind: "cafe", places: [
            .init(name: "커피, 그리고 빵", category: "커피", score: 92, latitude: 37.5665, longitude: 126.978),
            .init(name: "을지면옥", category: "한식", score: 88, latitude: 37.5663, longitude: 126.9918),
        ])
        XCTAssertEqual(invite.url.host, "appclip.apple.com")
        let received = try XCTUnwrap(ClipInvite(url: invite.url))
        XCTAssertEqual(received, invite)
        XCTAssertEqual(received.places.first?.name, "커피, 그리고 빵")
        XCTAssertEqual(received.kind, "cafe")
    }

    /// 여섯 곳까지만, 좌표 없는 곳은 빼고, 링크는 짧게 머문다.
    func testInviteKeepsSixMappablePlaces() {
        let places = (0..<9).map { ClipInvite.Place(name: "맛집\($0)", category: "한식", score: 80, latitude: $0 == 0 ? 0 : 37.5, longitude: $0 == 0 ? 0 : 127) }
        let invite = ClipInvite(title: nil, kind: "meal", places: places)
        XCTAssertEqual(invite.places.count, 6)
        XCTAssertFalse(invite.places.contains { $0.name == "맛집0" })
        XCTAssertLessThan(invite.url.absoluteString.count, 1000)
    }

    /// 남의 주소 · 빈 목록 · 모르는 종류 · 범위 밖 좌표와 점수 · 너무 긴 이름은 거른다.
    func testInviteRejectsOddLinks() {
        XCTAssertNil(ClipInvite(url: URL(string: "https://example.com/id?s=37.5,127,90,한식,집")))
        XCTAssertNil(ClipInvite(url: URL(string: base)))
        XCTAssertNil(ClipInvite(url: URL(string: base + "&k=bar&s=37.5,127,90,x,집")))
        XCTAssertNil(ClipInvite(url: URL(string: base + "&s=137.5,127,90,x,집")))
        XCTAssertNil(ClipInvite(url: URL(string: base + "&s=37.5,127,190,x,집")))
        XCTAssertNil(ClipInvite(url: URL(string: base + "&s=0,0,90,x,집")))
        XCTAssertNil(ClipInvite(url: URL(string: base + "&s=37.5,127,90,x,")))
        XCTAssertNil(ClipInvite(url: URL(string: base + "&s=37.5,127,90,x," + String(repeating: "a", count: 31))))
        let mixed = ClipInvite(url: URL(string: base + "&s=nope&s=37.5,127,90,x,집"))
        XCTAssertEqual(mixed?.places.map(\.name), ["집"])
    }

    /// 보내는 것은 웹 주소다. 맛집은 # 뒤에만 있고, 그 글을 앱 클립 주소에 붙이면 같은 맛집이 된다(웹 화면이 하는 일).
    func testWebLinkCarriesPicksAfterHash() throws {
        let invite = ClipInvite(title: "A&B #1", kind: "cafe", places: [
            .init(name: "커피+빵, 100% (본점)", category: "커피", score: 92, latitude: 37.5665, longitude: -126.978),
        ])
        let text = invite.webURL.absoluteString
        XCTAssertTrue(text.hasPrefix("https://m1zz.github.io/RestaurantMap/friend/#t="))
        XCTAssertFalse(text.hasSuffix(")"))
        let hash = try XCTUnwrap(text.split(separator: "#", maxSplits: 1).last)
        XCTAssertEqual(ClipInvite(url: URL(string: base + "&" + hash)), invite)
    }

    /// 한 곳만 보내도 링크를 거쳐 돌아오고, 받은 사람이 담으면 '가볼 곳' 보관함에 같은 이름 · 자리로 들어간다.
    func testOnePlaceCanBeSentAndSaved() throws {
        let restaurant = Restaurant(name: "을지면옥", address: "", latitude: 37.5663, longitude: 126.9918)
        let sent = try XCTUnwrap(ClipInvite(place: restaurant))
        let place = try XCTUnwrap(ClipInvite(url: sent.url)?.places.first)
        XCTAssertEqual(place.score, 0)
        XCTAssertEqual(place.shared.name, "을지면옥")
        XCTAssertEqual(place.shared.latitude, 37.5663, accuracy: 0.0001)
        XCTAssertNil(ClipInvite(place: Restaurant(name: "위치 모름", address: "", latitude: 0, longitude: 0)))
    }
}
