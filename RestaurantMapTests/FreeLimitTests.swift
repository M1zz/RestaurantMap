//
//  FreeLimitTests.swift
//  인생 맛집
//
//  무료 한도 — 처음 쓰는 사람은 10곳, 한도가 바뀌기 전부터 쓰던 사람은 30곳 그대로.
//  쓰던 사람이 쓰던 것을 잃으면 안 된다(요금제 규칙). 한 번 옛 사용자로 적히면 바뀌지 않는다.
//

import XCTest
@testable import RestaurantMap

final class FreeLimitTests: XCTestCase {
    private var defaults: UserDefaults!
    private let suite = "FreeLimitTests"

    override func setUp() {
        defaults = UserDefaults(suiteName: suite)
        defaults.removePersistentDomain(forName: suite)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suite)
    }

    func testNewInstallGetsTen() {
        RestaurantPlan.settleFreeLimit(priorLaunches: 0, defaults: defaults)
        XCTAssertFalse(RestaurantPlan.isEarlyUser(in: defaults))
        XCTAssertEqual(RestaurantPlan.newFreeRestaurants, 10)
    }

    func testSomeoneWhoLaunchedBeforeKeepsThirty() {
        RestaurantPlan.settleFreeLimit(priorLaunches: 12, defaults: defaults)
        XCTAssertTrue(RestaurantPlan.isEarlyUser(in: defaults))
        XCTAssertEqual(RestaurantPlan.earlyFreeRestaurants, 30)
    }

    /// 정한 뒤에는 다음 실행에서 다시 정하지 않는다 — 새 사용자가 두 번째 실행에 옛 사용자가 되지 않게.
    func testDecisionSticks() {
        RestaurantPlan.settleFreeLimit(priorLaunches: 0, defaults: defaults)
        RestaurantPlan.settleFreeLimit(priorLaunches: 1, defaults: defaults)
        XCTAssertFalse(RestaurantPlan.isEarlyUser(in: defaults))
    }

    /// 새 기기에서 백업 · iCloud 로 옛 식당을 옮겨 온 사람은 30곳을 지킨다.
    func testRestoredOldRestaurantsKeepThirty() {
        RestaurantPlan.settleFreeLimit(priorLaunches: 0, defaults: defaults)
        RestaurantPlan.noteSavedDates([Date()], defaults: defaults)
        XCTAssertFalse(RestaurantPlan.isEarlyUser(in: defaults))
        let old = Calendar(identifier: .gregorian).date(byAdding: .day, value: -1, to: RestaurantPlan.limitChangeDate)!
        RestaurantPlan.noteSavedDates([Date(), old], defaults: defaults)
        XCTAssertTrue(RestaurantPlan.isEarlyUser(in: defaults))
    }
}
