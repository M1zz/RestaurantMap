//
//  RoutePlannerTests.swift
//  인생 맛집
//
//  가볼 곳 순서대로 돌기 — 정답을 아는 배치에서 가장 짧은 순서를 내는지,
//  빈 목록 · 한 곳 · 내 위치를 모를 때도 빠짐없이 한 번씩 도는지 본다.
//

import XCTest
import CoreLocation
@testable import RestaurantMap

final class RoutePlannerTests: XCTestCase {
    private func c(_ lat: Double, _ lon: Double) -> CLLocationCoordinate2D { .init(latitude: lat, longitude: lon) }

    func testEmptyAndSingle() {
        XCTAssertEqual(RoutePlanner.order(from: c(37.5, 127), stops: []), [])
        XCTAssertEqual(RoutePlanner.order(from: nil, stops: [c(37.5, 127)]), [0])
    }

    /// 한 줄로 선 네 집을 뒤섞어 넣어도 가까운 쪽부터 차례로 간다.
    func testStopsOnALineAreVisitedInOrder() {
        let stops = [c(37.53, 127), c(37.51, 127), c(37.54, 127), c(37.52, 127)]
        XCTAssertEqual(RoutePlanner.order(from: c(37.50, 127), stops: stops), [1, 3, 0, 2])
    }

    /// 가까운 곳부터만 고르면 멀리 갔다 되돌아오는 배치 — 엇갈림을 풀어 더 짧게 간다.
    func testBeatsNearestNeighborOnATrap() {
        let start = c(0, 0)
        let stops = [c(0, 0.010), c(0, -0.012), c(0, 0.030), c(0, -0.031)]
        let order = RoutePlanner.order(from: start, stops: stops)
        let best = RoutePlanner.length(of: [1, 3, 0, 2], from: start, stops: stops)
        XCTAssertLessThanOrEqual(RoutePlanner.length(of: order, from: start, stops: stops), best + 1)
    }

    /// 내 위치를 모르면 끝에 있는 집에서 출발해 한 방향으로 간다.
    func testWithoutStartPicksAnEnd() {
        let stops = [c(37.52, 127), c(37.50, 127), c(37.53, 127), c(37.51, 127)]
        let order = RoutePlanner.order(from: nil, stops: stops)
        XCTAssertTrue(order == [1, 3, 0, 2] || order == [2, 0, 3, 1], "\(order)")
    }

    /// 흩어진 여러 곳 — 모두 한 번씩만 간다.
    func testVisitsEveryStopOnce() {
        var rng = SystemRandomNumberGenerator()
        let stops = (0..<15).map { _ in c(.random(in: 37.4...37.6, using: &rng), .random(in: 126.9...127.1, using: &rng)) }
        let order = RoutePlanner.order(from: c(37.5, 127), stops: stops)
        XCTAssertEqual(order.sorted(), Array(0..<15))
    }
}
