//
//  VisitIntentTests.swift
//  인생 맛집
//
//  Siri '방문 기록 남기기' · '마지막 방문' 이 쓰는 것 — 메뉴 이름 찾기와 말할 날짜.
//

import XCTest
import SwiftData
@testable import RestaurantMap

@MainActor
final class VisitIntentTests: XCTestCase {

    func test_같은_이름의_메뉴는_다시_쓰고_없으면_만든다() throws {
        let container = try ModelContainer(for: Restaurant.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none))
        let context = container.mainContext
        let restaurant = Restaurant(name: "명동교자", address: "", latitude: 37.56, longitude: 126.98)
        context.insert(restaurant)
        let first = try XCTUnwrap(restaurant.menu(named: " 칼국수 ", in: context))
        try context.save()
        XCTAssertEqual(first.name, "칼국수")
        XCTAssertTrue(restaurant.menu(named: "칼국수", in: context) === first)
        XCTAssertNil(restaurant.menu(named: "   ", in: context))
    }

    func test_올해면_연도를_빼고_말한다() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Seoul")!
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 7))!
        let thisYear = calendar.date(from: DateComponents(year: 2026, month: 11, day: 14))!
        let lastYear = calendar.date(from: DateComponents(year: 2025, month: 11, day: 14))!
        let year = lastYear.formatted(.dateTime.year())
        XCTAssertFalse(RestaurantLibrary.dayText(thisYear, now: now, calendar: calendar).contains(year))
        XCTAssertTrue(RestaurantLibrary.dayText(lastYear, now: now, calendar: calendar).contains(year))
    }
}
