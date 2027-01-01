//
//  SendToFriendTests.swift
//  RestaurantMapUITests
//
//  식당 상세 ▸ 공유 ▸ 친구에게 보내기 를 누르면 링크를 보내는 창이 뜬다.
//

import XCTest

final class SendToFriendTests: XCTestCase {
    func testSendToFriendOpensShareSheet() {
        continueAfterFailure = false
        let app = qaStart(tab: 2)
        let name = qaName("보내기")
        qaAddRestaurant(app, name: name)
        guard let row = qaFindRow(app, name) else { return XCTFail("더한 식당이 목록에 없음") }
        row.tap()
        let share = app.buttons["공유"].firstMatch
        XCTAssertTrue(share.waitForExistence(timeout: 5))
        share.tap()
        let send = app.buttons["친구에게 보내기"].firstMatch
        XCTAssertTrue(send.waitForExistence(timeout: 5), "공유 메뉴에 '친구에게 보내기' 가 없음")
        send.tap()
        let opened = app.otherElements["ActivityListView"].waitForExistence(timeout: 30)
        qaDump(app, "send-to-friend")
        XCTAssertTrue(opened, "'친구에게 보내기' 를 눌렀는데 공유 창이 안 뜸")
    }
}
