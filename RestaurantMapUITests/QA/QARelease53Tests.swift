import XCTest

/// 2026.53.2 릴리즈노트가 약속한 것과 스토어 설명의 나머지(단골 · 취향). (ko 고정)
final class QARelease53Tests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func openAdd(_ app: XCUIApplication, name: String, address: String) {
        app.buttons["식당 추가"].firstMatch.tap()
        let f = qaField(app, placeholderContains: "식당 이름")
        qaFormReady(app, f)
        XCTAssertTrue(f.waitForExistence(timeout: 8), "식당 추가 양식이 안 뜸")
        qaAllowSystemAlert(wait: 1)
        qaType(f, name)
        qaType(qaField(app, placeholderContains: "주소"), address)
    }

    private func save(_ app: XCUIApplication) {
        let nav = app.navigationBars["식당 추가"]
        nav.buttons["저장"].tap()
        XCTAssertTrue(nav.waitForNonExistence(timeout: 10), "저장을 눌렀는데 양식이 닫히지 않음")
        qaDismissSurvey(app)
    }

    /// 사진 추가 ▸ 보관함에서 첫 사진들 중 하나를 고른다
    private func pickPhoto(_ app: XCUIApplication, index: Int, tag: String) {
        let add = app.buttons["사진 추가"].firstMatch
        qaCenter(add, app)
        add.tap()
        let album = app.buttons["앨범에서 선택"].firstMatch
        XCTAssertTrue(album.waitForExistence(timeout: 5), "사진 추가를 눌렀는데 고를 길이 안 나옴")
        album.tap(); sleep(4)
        qaDump(app, "\(tag)-picker")
        let photos = app.images.matching(NSPredicate(format: "identifier == 'PXGGridLayout-Info'"))
        XCTAssertTrue(photos.firstMatch.waitForExistence(timeout: 15), "사진을 고를 화면이 안 뜸")
        photos.element(boundBy: index).tap(); sleep(1)
        for l in ["추가", "완료"] where app.navigationBars.buttons[l].exists && app.navigationBars.buttons[l].isHittable {
            app.navigationBars.buttons[l].tap(); break
        }
        sleep(3)
        qaDump(app, "\(tag)-picked")
    }

    // "카드첩에 같은 식당이 한 장만 나와요": 같은 집에 사진 든 방문을 두 번 남겨도 카드는 한 장
    func testCardShelf_onePerRestaurant_survivesRelaunch() {
        let name = qaName("QA카드")
        var app = qaStart(tab: 2)
        for i in 0..<2 {
            openAdd(app, name: name, address: "QA시 카드구 31")
            pickPhoto(app, index: i, tag: "card-\(i)")
            save(app)
        }
        func cards(_ app: XCUIApplication) -> [String] {
            app.tabBars.buttons.element(boundBy: 0).tap(); sleep(3)
            return app.scrollViews.buttons.matching(NSPredicate(format: "label CONTAINS %@", name))
                .allElementsBoundByIndex.filter { $0.frame.height > 200 }.map { $0.label }
        }
        var c = cards(app); qaDump(app, "card-shelf")
        XCTAssertEqual(c.count, 1, "사진 든 방문을 두 번 남긴 한 집의 카드가 한 장이 아님: \(c)")
        app = qaRelaunch(app, tab: 2)
        c = cards(app); qaDump(app, "card-shelf-relaunch")
        XCTAssertEqual(c.count, 1, "껐다 켜니 한 집의 카드가 한 장이 아님: \(c)")
        // 방문은 둘 다 남아 있어야 한다
        // 발자취 줄은 '이름, 1월 2일 …' 이다. 아래 '단골이 되어 가는 집' 의 같은 이름 줄은 세지 않는다
        let trail = app.buttons.matching(NSPredicate(format: "label MATCHES %@", "\(name), [0-9]+월 [0-9]+일.*"))
        app.swipeUp(); sleep(1); qaDump(app, "card-trail")
        XCTAssertEqual(trail.allElementsBoundByIndex.filter { $0.frame.height < 200 }.count, 2, "두 번의 방문이 최근 발자취에 둘로 남지 않음")
        app.tabBars.buttons.element(boundBy: 2).tap()
        qaDeleteFromList(app, name)
    }

    // "지도를 움직여도 고른 자리가 그대로예요": 핀을 꽂고 지도를 민 뒤 고른 자리가 저장까지 간다
    func testPickedSpot_staysAfterDrag_andIsSaved() {
        let name = qaName("QA핀")
        var app = qaStart(tab: 2)
        openAdd(app, name: name, address: "QA시 핀구 9")
        let fix = app.buttons["위치 고치기"].firstMatch
        qaScrollTo(fix, app); fix.tap()
        let pin = app.descendants(matching: .any)["locationPin"].firstMatch
        XCTAssertTrue(pin.waitForExistence(timeout: 10), "핀이 없음")
        sleep(2)
        let w = app.windows.firstMatch
        func at(_ x: CGFloat, _ y: CGFloat) -> XCUICoordinate { w.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y)) }
        at(0.4, 0.45).tap(); sleep(1)
        let before = pin.frame
        at(0.5, 0.6).press(forDuration: 0.05, thenDragTo: at(0.7, 0.7), withVelocity: .slow, thenHoldForDuration: 0.5)
        sleep(1)
        qaDump(app, "pin-dragged")
        XCTAssertEqual(pin.frame.midX - before.midX, w.frame.width * 0.2, accuracy: 25, "지도를 밀었는데 핀이 고른 자리에 붙어 있지 않음")
        XCTAssertEqual(pin.frame.midY - before.midY, w.frame.height * 0.1, accuracy: 25, "지도를 밀었는데 핀이 고른 자리에 붙어 있지 않음")
        app.navigationBars["위치 선택"].buttons["선택"].tap()
        XCTAssertTrue(app.navigationBars["위치 선택"].waitForNonExistence(timeout: 5)); sleep(1)
        qaDump(app, "pin-form")
        save(app)
        app = qaRelaunch(app, tab: 1); sleep(4)
        qaDump(app, "pin-map")
        let onMap = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", name)).firstMatch
        XCTAssertTrue(onMap.waitForExistence(timeout: 8), "자리를 골라 저장한 식당이 껐다 켠 지도에 없음")
        app.tabBars.buttons.element(boundBy: 2).tap()
        qaDeleteFromList(app, name)
    }

    // "같은 집을 네 번 가면 단골": 서로 다른 날 네 번을 적으면 여정의 단골이 0 → 1
    func testFourDays_becomesRegular_survivesRelaunch() {
        let name = qaName("QA단골")
        var app = qaStart(tab: 0)
        XCTAssertTrue(app.staticTexts["0, 단골"].waitForExistence(timeout: 5), "단골 0곳에서 시작해야 하는 시험")
        app.tabBars.buttons.element(boundBy: 2).tap()
        qaAddRestaurant(app, name: name, stars: 4) // 오늘 한 번
        qaFindRow(app, name)?.tap()
        for day in [8, 15, 22] {
            let add = app.buttons.matching(NSPredicate(format: "label CONTAINS '방문 기록 추가'")).firstMatch
            qaScrollTo(add, app); add.tap()
            let nav = app.navigationBars["방문 기록 추가"]
            XCTAssertTrue(nav.waitForExistence(timeout: 5), "방문 기록 양식이 안 뜸")
            let date = app.buttons["날짜 선택기"].firstMatch
            qaScrollTo(date, app, max: 3); date.tap(); sleep(1)
            if day == 8 { qaDump(app, "regular-datepicker") }
            app.buttons.matching(NSPredicate(format: "label IN {'이전 달', '지난달', '이전달'}")).firstMatch.tap(); sleep(1)
            app.buttons.matching(NSPredicate(format: "label CONTAINS ' \(day)일'")).firstMatch.tap(); sleep(1)
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)).tap(); sleep(1) // 달력 닫기
            app.buttons["4점"].firstMatch.tap()
            if day == 8 { qaDump(app, "regular-form") }
            // 먹은 메뉴까지 적어야 저장이 켜진다(날짜 · 별점만으로는 꺼져 있다)
            let menu = qaField(app, placeholderContains: "먹은 메뉴")
            qaCenter(menu, app); qaType(menu, "단골국밥"); sleep(1)
            if day == 8 { qaDump(app, "regular-form-menu") }
            XCTAssertTrue(nav.buttons["저장"].isEnabled, "날짜 · 별점 · 메뉴를 적었는데 저장이 꺼져 있음")
            nav.buttons["저장"].tap()
            XCTAssertTrue(nav.waitForNonExistence(timeout: 8), "방문 기록 저장을 눌렀는데 닫히지 않음")
            qaDismissSurvey(app, wait: 2)
        }
        sleep(1); qaDump(app, "regular-detail")
        app = qaRelaunch(app, tab: 0); sleep(1)
        qaDump(app, "regular-journey")
        XCTAssertTrue(app.staticTexts["4, 다녀온 날"].waitForExistence(timeout: 5), "서로 다른 날 네 번을 적었는데 다녀온 날이 4가 아님")
        XCTAssertTrue(app.staticTexts["1, 단골"].exists, "서로 다른 날 네 번 갔는데 단골로 인정되지 않음")
        app.tabBars.buttons.element(boundBy: 2).tap()
        qaDeleteFromList(app, name)
    }

    // 취향: '내가 생각하는 나' 를 적으면 비슷한 검증된 식당이 나오고, 껐다 켜도 그대로다. 도시 목록도 본다
    func testTaste_selfPoint_showsVerified_survivesRelaunch() {
        var app = qaStart(tab: 4)
        let rich = app.otherElements["진하기, 담백 – 진함"], kick = app.otherElements["자극, 순함 – 자극적"]
        qaSetSelfTaste(app)
        sleep(1); qaDump(app, "taste-set")
        qaCenter(rich, app) // 적자마자 위에 식당이 나와 아래로 밀린다
        let v1 = rich.value as? String, v2 = kick.value as? String
        XCTAssertNotEqual(v1, "적지 않음", "진하기를 눌렀는데 적히지 않음")
        XCTAssertNotEqual(v2, "적지 않음", "자극을 눌렀는데 적히지 않음")
        app = qaRelaunch(app, tab: 4); sleep(1)
        let rows = app.collectionViews.buttons.matching(NSPredicate(format: "label CONTAINS ' · '"))
        app.swipeUp(velocity: .slow); sleep(1); qaDump(app, "taste-verified")
        XCTAssertGreaterThan(rows.count, 0, "내가 생각하는 나를 적었는데 비슷한 검증된 식당이 안 나옴")
        let city = app.buttons["도시 고르기"].firstMatch
        qaScrollTo(city, app); city.tap(); sleep(2); qaDump(app, "taste-cities")
        app.swipeUp(); sleep(1); qaDump(app, "taste-cities-b")
        app = qaRelaunch(app, tab: 4)
        qaCenter(rich, app)
        XCTAssertEqual(rich.value as? String, v1, "껐다 켜니 진하기가 바뀜")
        XCTAssertEqual(kick.value as? String, v2, "껐다 켜니 자극이 바뀜")
    }

    // 이미 저장한 집을 다시 추가하며 준 별점도 그 방문에 남는다
    func testSecondVisitFromAddForm_keepsStars() {
        let name = qaName("QA두별")
        let app = qaStart(tab: 2)
        openAdd(app, name: name, address: "QA시 두별구 3"); save(app)
        openAdd(app, name: name, address: "QA시 두별구 3")
        qaType(qaField(app, placeholderContains: "먹은 메뉴"), "둘째국수")
        let five = app.buttons["5점"].firstMatch
        qaCenter(five, app); five.tap(); sleep(1)
        qaDump(app, "second-stars")
        save(app)
        app.tabBars.buttons.element(boundBy: 0).tap(); sleep(2)
        qaDump(app, "second-journey")
        let trail = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@ AND label CONTAINS '둘째국수'", name)).firstMatch
        XCTAssertTrue(trail.waitForExistence(timeout: 5), "두 번째 방문이 발자취에 없음")
        XCTAssertEqual(trail.value as? String, "5점", "두 번째 방문에 별 5개를 줬는데 발자취에 별점이 없음")
        app.tabBars.buttons.element(boundBy: 2).tap()
        qaDeleteFromList(app, name)
    }
}
