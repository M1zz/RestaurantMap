//
//  SamePlaceTests.swift
//  인생 맛집
//
//  식당은 한 곳, 방문은 여러 번 — 같은 집을 알아보는지, 합칠 때 잃는 기록이 없는지.
//

import CoreLocation
import SwiftData
import XCTest
@testable import RestaurantMap

@MainActor
final class SamePlaceTests: XCTestCase {

    private var container: ModelContainer!
    private var context: ModelContext { container.mainContext }
    private var defaults: UserDefaults!

    override func setUp() async throws {
        let schema = Schema([Restaurant.self, TasteProfile.self, Visit.self, VisitPhoto.self, MenuItem.self])
        container = try ModelContainer(
            for: schema,
            configurations: ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        )
        defaults = UserDefaults(suiteName: "SamePlaceTests")
        defaults.removePersistentDomain(forName: "SamePlaceTests")
    }

    override func tearDown() async throws { container = nil }

    private let day = Date(timeIntervalSince1970: 1_790_000_000)

    private func place(_ name: String, _ address: String = "", at latitude: Double = 36.0, wish: Bool = false) -> Restaurant {
        let r = Restaurant(name: name, address: address, latitude: latitude, longitude: 120.3, visitDate: day,
                           listType: wish ? .wishlist : .visited)
        context.insert(r)
        return r
    }

    @discardableResult
    private func visit(_ r: Restaurant, daysAgo: Int = 0, score: Int? = nil, menu: String = "") -> Visit {
        let v = Visit(restaurant: r, visitDate: day.addingTimeInterval(-86_400 * Double(daysAgo)), rating: 4)
        v.score = score
        v.menuItem = menu
        context.insert(v)
        return v
    }

    private func count<T: PersistentModel>(_ type: T.Type) throws -> Int { try context.fetchCount(FetchDescriptor<T>()) }

    // MARK: 같은 집인가

    /// 의견에 온 그 집: 괄호가 전각 · 반각으로 다르고 좌표가 조금 다르다.
    func testRecognizesReportedPlace() {
        let a = place("粥饼故事 (鑫江水青花都2期店)"), b = place("粥饼故事（鑫江水青花都2期店）", at: 36.001)
        XCTAssertTrue(a.isSamePlace(as: b))
        XCTAssertEqual(SamePlace.duplicates(in: [a, b], defaults: defaults).count, 1)
    }

    func testOtherBranchOrFarPlaceIsNotSame() {
        let a = place("群意馅饼 (福临万家店)", "青岛市")
        XCTAssertFalse(a.isSamePlace(as: place("群意馅饼 (台东店)", "青岛市")))
        // 이름과 도시가 같아도 5km 떨어지면 다른 지점
        XCTAssertFalse(a.isSamePlace(as: place("群意馅饼 (福临万家店)", "青岛市", at: 36.05)))
    }

    func testSameStreetAddressIsSameEvenIfPinIsOff() {
        XCTAssertTrue(place("럭키 식당", "성수동 12-3").isSamePlace(as: place("럭키식당", "성수동 12-3", at: 36.05)))
    }

    func testKeptApartIsNotAskedAgain() {
        let group = [place("럭키 식당"), place("럭키 식당", at: 36.002)]
        SamePlace.keepApart(group, defaults: defaults)
        XCTAssertTrue(SamePlace.duplicates(in: group, defaults: defaults).isEmpty)
        // 하나가 더 생기면 다시 묻는다
        XCTAssertEqual(SamePlace.duplicates(in: group + [place("럭키 식당", at: 36.001)], defaults: defaults).count, 1)
    }

    // MARK: 합치기

    func testMergeKeepsEveryVisitPhotoAndMenu() async throws {
        let keeper = place("粥饼故事"), other = place("粥饼故事", "江山路 7", at: 36.001)
        other.phoneNumber = "0532"
        other.notes = "早上人少"
        visit(keeper, score: 87)
        let moved = visit(other, daysAgo: 3, score: 82)
        let photo = VisitPhoto(data: Data([1, 2, 3]), sortOrder: 0)
        moved.photos = [photo]
        let congee = MenuItem(name: "皮蛋粥", restaurant: keeper), sameCongee = MenuItem(name: "皮蛋粥 ", price: 12, restaurant: other)
        let pie = MenuItem(name: "肉饼", restaurant: other)
        [congee, sameCongee, pie].forEach { context.insert($0) }
        congee.isSignature = true
        moved.menu = sameCongee
        try context.save()

        try await SamePlace.merge([other], into: keeper, in: context)

        XCTAssertEqual(try count(Restaurant.self), 1)
        XCTAssertEqual(try count(Visit.self), 2)
        XCTAssertEqual(try count(VisitPhoto.self), 1)
        XCTAssertEqual(try count(MenuItem.self), 2)
        XCTAssertEqual(Set((keeper.visits ?? []).compactMap(\.score)), [87, 82])
        // 같은 메뉴는 하나로 남고, 두 쪽에 적은 것(대표 메뉴 · 가격)이 모두 그 하나에 있다
        let left = try XCTUnwrap(keeper.menus?.first { $0.name.nameKey == "皮蛋粥" })
        XCTAssertTrue(moved.menu === left)
        XCTAssertTrue(left.isSignature)
        XCTAssertEqual(left.price, 12)
        XCTAssertEqual(keeper.address, "江山路 7")
        XCTAssertEqual(keeper.phoneNumber, "0532")
        XCTAssertEqual(keeper.notes, "早上人少")
    }

    /// 가볼 곳과 가본 곳을 합치면 가본 곳이고, 방문 없이 저장한 옛 기록의 날짜는 방문이 된다.
    func testMergeWishWithVisitedWithoutVisit() async throws {
        let wish = place("럭키 식당", wish: true), visited = place("럭키 식당")
        try await SamePlace.merge([visited], into: wish, in: context)
        XCTAssertFalse(wish.isWishlist)
        XCTAssertEqual(wish.visits?.map(\.visitDate), [day])
    }

    // MARK: 메뉴판

    func testMenusWithDifferentPhotosStay() {
        let r = place("럭키 식당")
        for byte in [UInt8(1), 2] {
            let menu = MenuItem(name: "국밥", restaurant: r)
            menu.photoData = Data([byte])
            context.insert(menu)
        }
        XCTAssertTrue(r.foldMenus().isEmpty)
    }

    func testEatenMenuGoesOnBoardAndLinksVisits() {
        let r = place("럭키 식당")
        let first = visit(r, menu: "국밥"), second = visit(r, daysAgo: 1, menu: "국 밥")
        XCTAssertEqual(r.eatenOffMenu, ["국밥"])
        r.addEatenMenu("국밥", in: context)
        XCTAssertEqual(first.menu?.name, "국밥")
        XCTAssertEqual(second.menu?.name, "국밥")
        XCTAssertTrue(r.eatenOffMenu.isEmpty)
    }
}
