//
//  AddressSpotTests.swift
//  인생 맛집
//
//  적은 주소로 핀 자리를 찾을 때 어떤 답을 믿는지. 답은 모두 애플 주소 찾기가 실제로 준 것이다.
//

import CoreLocation
import XCTest
@testable import RestaurantMap

final class AddressSpotTests: XCTestCase {

    private let busan = CLLocationCoordinate2D(latitude: 35.1796, longitude: 129.0756)
    private let cityHall = CLLocationCoordinate2D(latitude: 37.5663, longitude: 126.9779)
    private let sejongdaero = AddressSpot.Candidate(
        coordinate: .init(latitude: 37.5744, longitude: 126.9772), road: "세종대로", cities: ["서울특별시"])

    func test_다른_도시의_주소를_적으면_그리로_옮기고_확인해_달라고_한다() {
        for address in ["서울특별시 중구 세종대로 110", "서울 중구 세종대로 110"] {
            let spot = AddressSpot.judge(address, sejongdaero, here: busan)
            XCTAssertEqual(spot.coordinate?.latitude ?? 0, 37.5744, accuracy: 0.0001, address)
            XCTAssertFalse(spot.isExact, address)
        }
        // 위치를 모르는 기기에서도 찾는다
        XCTAssertNotNil(AddressSpot.judge("서울 중구 세종대로 110", sejongdaero, here: nil).coordinate)
    }

    func test_길까지만_찾았고_그_근처에_있으면_지금_자리를_둔다() {
        XCTAssertNil(AddressSpot.judge("서울 중구 세종대로 110", sejongdaero, here: cityHall).coordinate)
    }

    func test_번지까지_찾으면_근처에_있어도_그_자리로_옮긴다() {
        let downing = AddressSpot.Candidate(coordinate: .init(latitude: 51.5035, longitude: -0.1277),
                                            road: "Downing Street", number: "10", cities: ["London"])
        let spot = AddressSpot.judge("10 Downing Street, London", downing, here: .init(latitude: 51.5, longitude: -0.12))
        XCTAssertNotNil(spot.coordinate)
        XCTAssertTrue(spot.isExact)
    }

    func test_적은_글과_맞지_않는_답은_믿지_않는다() {
        // 없는 주소에 사우디아라비아, "123" 에 일본, 도시 없이 적은 "Main St 12" 에 호주가 나왔다
        let saudi = AddressSpot.Candidate(coordinate: .init(latitude: 17.03, longitude: 43.07), cities: [])
        XCTAssertNil(AddressSpot.judge("QA시 시험구 123", saudi, here: busan).coordinate)
        let japan = AddressSpot.Candidate(coordinate: .init(latitude: 35.659, longitude: 139.531), road: "都道123号", cities: ["조후시"])
        XCTAssertNil(AddressSpot.judge("123", japan, here: busan).coordinate)
        let perth = AddressSpot.Candidate(coordinate: .init(latitude: -31.913, longitude: 115.828), road: "Main St", number: "12", cities: ["Osborne Park", "WA"])
        XCTAssertNil(AddressSpot.judge("Main St 12", perth, here: busan).coordinate)
        XCTAssertNil(AddressSpot.judge("Main St 12", perth, here: nil).coordinate)
        // 도시 이름만 적었다
        let seoul = AddressSpot.Candidate(coordinate: cityHall, cities: ["서울특별시"])
        XCTAssertNil(AddressSpot.judge("서울", seoul, here: busan).coordinate)
    }
}
