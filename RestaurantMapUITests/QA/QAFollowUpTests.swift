import XCTest
import UIKit

/// 지난 보고서에서 못 가린 것을 더 따라간다. (ko 고정)
final class QAFollowUpTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    // 친구에게 보내기 ▸ 복사: 링크가 담기고 상세로 돌아온다. 링크 내용은 시험 밖에서 simctl pbpaste 로 읽는다
    func testSendToFriend_copyLink_returnsToDetail() {
        let name = "QA링크국수"
        let app = qaStart(tab: 2)
        qaAddRestaurant(app, name: name, address: "서울특별시 중구 세종대로 110", stars: 4)
        guard let row = qaFindRow(app, name) else { return XCTFail("저장한 식당이 목록에 없음") }
        row.tap()
        let share = app.buttons["공유"].firstMatch
        XCTAssertTrue(share.waitForExistence(timeout: 5)); share.tap()
        let send = app.buttons["친구에게 보내기"].firstMatch
        XCTAssertTrue(send.waitForExistence(timeout: 5)); send.tap()
        let sheet = app.otherElements["ActivityListView"]
        XCTAssertTrue(sheet.waitForExistence(timeout: 30), "공유 창이 안 뜸")
        let copy = app.cells.matching(NSPredicate(format: "label == '복사'")).firstMatch
        XCTAssertTrue(copy.waitForExistence(timeout: 5), "공유 창에 복사가 없음")
        copy.tap()
        XCTAssertTrue(sheet.waitForNonExistence(timeout: 8), "복사를 눌렀는데 공유 창이 안 닫힘")
        XCTAssertTrue(app.buttons["편집"].firstMatch.isHittable, "공유 창이 닫힌 뒤 상세로 안 돌아옴")
        qaDump(app, "followup-copied")
    }

    // 찾을 수 없는 주소로 저장: 알려 주는 말이 있는지, 핀이 어디 꽂히는지를 남긴다(위치는 밖에서 부산으로 둔다)
    func testUnknownAddress_whatHappens() {
        let name = "QA없는주소"
        var app = qaStart(tab: 2)
        qaAddRestaurant(app, name: name, address: "zzqq없는동 99999")
        qaDump(app, "followup-unknown-saved")
        guard let row = qaFindRow(app, name) else { return XCTFail("저장한 식당이 목록에 없음") }
        row.tap(); sleep(2)
        qaDump(app, "followup-unknown-detail")
        app.swipeUp(); sleep(2)
        qaDump(app, "followup-unknown-detail-b")
        app = qaRelaunch(app, tab: 1); sleep(4)
        qaDump(app, "followup-unknown-map")
        app.tabBars.buttons.element(boundBy: 2).tap()
        qaDeleteFromList(app, name)
    }

    // 복사한 것을 글 칸에 붙여 넣으면 링크가 들어 있다. 이름만 붙으면 받은 사람이 열 것이 없다
    func testSendToFriend_copiedText_hasLinkWhenPasted() {
        continueAfterFailure = true
        let name = "QA링크붙임"
        let app = qaStart(tab: 2)
        qaAddRestaurant(app, name: name, address: "서울특별시 중구 세종대로 110", stars: 4)
        guard let row = qaFindRow(app, name) else { return XCTFail("저장한 식당이 목록에 없음") }
        row.tap()
        let share = app.buttons["공유"].firstMatch
        XCTAssertTrue(share.waitForExistence(timeout: 5)); share.tap()
        app.buttons["친구에게 보내기"].firstMatch.tap()
        let copy = app.cells.matching(NSPredicate(format: "label == '복사'")).firstMatch
        XCTAssertTrue(copy.waitForExistence(timeout: 30), "공유 창에 복사가 없음")
        copy.tap(); sleep(2)
        app.buttons["닫기"].firstMatch.tap(); sleep(1)
        // 식당 추가 양식의 이름 칸에 붙여 넣는다(저장하지 않는다)
        app.buttons["식당 추가"].firstMatch.tap()
        let f = qaField(app, placeholderContains: "식당 이름")
        qaFormReady(app, f)
        f.tap(); sleep(1); f.press(forDuration: 1.3)
        let paste = app.descendants(matching: .any).matching(NSPredicate(format: "label == '붙여넣기'")).firstMatch
        XCTAssertTrue(paste.waitForExistence(timeout: 5), "붙여넣기가 안 뜸")
        paste.tap(); sleep(3)
        qaDump(app, "followup-pasted")
        let v = (f.value as? String) ?? ""
        let a = XCTAttachment(string: v); a.name = "tree-pasted-value"; a.lifetime = .keepAlways; add(a)
        XCTAssertTrue(v.contains("http"), "복사해 붙여 넣으니 링크가 없음: \(v)")
        // 링크 자체는 시험 쪽에서도 읽어 남긴다
        let u = XCTAttachment(string: UIPasteboard.general.urls?.map(\.absoluteString).joined(separator: "\n") ?? "없음")
        u.name = "tree-pasted-url"; u.lifetime = .keepAlways; add(u)
    }

    // 도시 고르기에서 끈 도시는 껐다 켜도 꺼져 있다
    func testCityChoice_survivesRelaunch() {
        func openCities(_ app: XCUIApplication) -> XCUIElement {
            let c = app.buttons["도시 고르기"].firstMatch
            qaScrollTo(c, app)
            if c.frame.midY > 740 { app.swipeUp(velocity: .slow); sleep(1) }
            c.tap(); sleep(2)
            return app.buttons.matching(NSPredicate(format: "label BEGINSWITH '강릉'")).firstMatch
        }
        var app = qaStart(tab: 4)
        var city = openCities(app)
        XCTAssertTrue(city.waitForExistence(timeout: 5), "도시 목록에 강릉이 없음")
        let before = city.isSelected
        city.tap(); sleep(1); qaDump(app, "followup-city-off")
        XCTAssertNotEqual(city.isSelected, before, "도시를 눌렀는데 고른 표시가 안 바뀜")
        app = qaRelaunch(app, tab: 4)
        city = openCities(app)
        XCTAssertTrue(city.waitForExistence(timeout: 5)); qaDump(app, "followup-city-relaunch")
        XCTAssertNotEqual(city.isSelected, before, "끈 도시가 껐다 켜니 돌아옴")
        city.tap() // 원래대로
    }

    // 받은 쪽: 링크를 열어 '가볼 곳에 담기' 를 누르면 그 식당이 앱의 가볼 곳에 들어온다
    // 링크는 이 앱이 만든 것(시험용 이름)을 그대로 적었다
    func testReceivedLink_savesToWishlist() throws {
        let app = qaStart(tab: 2)
        XCTAssertFalse(qaRow(app, containing: "QA링크붙임").exists, "그 식당이 없는 상태에서 시작해야 하는 시험")
        app.terminate()
        XCUIDevice.shared.system.open(URL(string: "https://m1zz.github.io/RestaurantMap/friend/#s=35%2E1796%2C129%2E0756%2C0%2C%EC%9D%BC%EB%B0%98%2CQA%EB%A7%81%ED%81%AC%EB%B6%99%EC%9E%84")!)
        let safari = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
        let save = safari.descendants(matching: .any).matching(NSPredicate(format: "label == '가볼 곳에 담기'")).firstMatch
        XCTAssertTrue(save.waitForExistence(timeout: 30), "링크를 열었는데 담기 단추가 없음")
        save.tap(); sleep(4)
        qaShot("received-tapped")
        #if targetEnvironment(simulator)
        // 담기는 App Clip 주소(appclip.apple.com)를 연다. 시뮬레이터는 App Clip 을 받아 오지 못해 여기까지만 본다
        throw XCTSkip("App Clip 은 실기기에서 볼 것")
        #endif
        // '인생맛집에서 여시겠습니까?' 물음이 뜨면 연다
        for host in [safari, XCUIApplication(bundleIdentifier: "com.apple.springboard")] {
            for l in ["열기", "Open"] where host.buttons[l].firstMatch.exists { host.buttons[l].firstMatch.tap(); sleep(3); break }
        }
        sleep(3)
        qaDump(safari, "received-after-open"); qaDump(app, "received-app")
        XCTAssertTrue(app.state == .runningForeground, "담기를 눌렀는데 인생맛집이 열리지 않음")
        // 담을지 묻는 화면이 있으면 담는다
        let confirm = app.buttons.matching(NSPredicate(format: "label CONTAINS '담기' OR label CONTAINS '가볼 곳에 저장'")).firstMatch
        if confirm.waitForExistence(timeout: 4) { confirm.tap(); sleep(2) }
        qaDump(app, "received-saved")
        let again = qaRelaunch(app, tab: 2)
        let row = qaFindRow(again, "QA링크붙임")
        qaDump(again, "received-list")
        XCTAssertNotNil(row, "받은 링크를 담았는데 껐다 켠 목록에 없음")
        XCTAssertFalse(row!.label.hasPrefix("가본 곳"), "가볼 곳에 담았는데 가본 곳으로 들어감")
    }

    // 진짜 주소를 적으면 그 주소에 핀이 꽂힌다. 현재 위치는 밖에서 부산으로 두고 서울 주소를 적는다.
    // 저장된 자리는 '친구에게 보내기' 링크의 좌표(s=위도,경도)로 읽는다
    func testRealAddress_pinsAtThatAddress() {
        let name = "QA서울주소"
        let app = qaStart(tab: 2)
        app.buttons["식당 추가"].firstMatch.tap()
        let f = qaField(app, placeholderContains: "식당 이름")
        qaFormReady(app, f)
        qaType(f, name)
        qaType(qaField(app, placeholderContains: "주소"), "서울특별시 중구 세종대로 110\n")
        sleep(8) // 주소를 찾을 시간을 넉넉히 준다
        qaDump(app, "followup-real-form")
        app.navigationBars["식당 추가"].buttons["저장"].tap()
        XCTAssertTrue(app.navigationBars["식당 추가"].waitForNonExistence(timeout: 8))
        qaDismissSurvey(app); sleep(5)
        guard let row = qaFindRow(app, name) else { return XCTFail("저장한 식당이 목록에 없음") }
        row.tap(); sleep(2)
        app.swipeUp(); sleep(3); qaDump(app, "followup-real-detail")
        app.buttons["공유"].firstMatch.tap()
        app.buttons["친구에게 보내기"].firstMatch.tap()
        let copy = app.cells.matching(NSPredicate(format: "label == '복사'")).firstMatch
        XCTAssertTrue(copy.waitForExistence(timeout: 30)); copy.tap(); sleep(2)
        app.buttons["닫기"].firstMatch.tap(); sleep(1)
        app.buttons["식당 추가"].firstMatch.tap()
        qaFormReady(app, f)
        f.tap(); sleep(1); f.press(forDuration: 1.3)
        app.descendants(matching: .any).matching(NSPredicate(format: "label == '붙여넣기'")).firstMatch.tap(); sleep(3)
        let v = ((f.value as? String) ?? "").removingPercentEncoding ?? ""
        let a = XCTAttachment(string: v); a.name = "tree-real-address-link"; a.lifetime = .keepAlways; add(a)
        XCTAssertTrue(v.contains("s=37.5") && v.contains(",126.9"), "서울 세종대로 110 을 적었는데 저장된 자리가 서울이 아님: \(v)")
    }
}

extension QAFollowUpTests {
    // 주소를 적고 바로 별점을 주어도, 그 별점이 저장까지 남는다(주소를 찾는 사이에 누른 것이 사라지지 않는가)
    func testStarsRightAfterAddress_areSaved() {
        continueAfterFailure = true
        for (i, pause) in [UInt32(0), 1, 10].enumerated() {
            let name = "QA별주소\(i)"
            let app = qaStart(tab: 2)
            app.buttons["식당 추가"].firstMatch.tap()
            let f = qaField(app, placeholderContains: "식당 이름")
            qaFormReady(app, f)
            qaType(f, name)
            qaType(qaField(app, placeholderContains: "주소"), "서울특별시 중구 세종대로 110")
            sleep(pause)
            let b = app.buttons["4점"]
            qaCenter(b, app); sleep(1) // 스크롤이 멈춘 뒤 누른다
            qaShot("stars-\(i)-before"); b.tap()
            qaShot("stars-\(i)-tapped"); sleep(5); qaDump(app, "stars-\(i)-after5s")
            app.navigationBars["식당 추가"].buttons["저장"].tap()
            _ = app.navigationBars["식당 추가"].waitForNonExistence(timeout: 8)
            qaDismissSurvey(app)
            let row = qaFindRow(app, name)
            XCTAssertEqual(row?.value as? String, "4점", "주소를 적고 \(pause)초 뒤 별 4개를 줬는데 저장된 별점이 다름")
            app.terminate()
        }
    }
}
