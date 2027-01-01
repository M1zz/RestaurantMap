import XCTest

/// 스토어가 약속한 핵심 기능을 첫 화면에서 결과까지, 그리고 껐다 켠 뒤까지 본다. (ko 고정)
final class QACoreTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    // 가본 곳을 추가하면 목록에 뜨고, 껐다 켜도 남는다
    func testAddVisited_inList_survivesRelaunch() {
        let name = qaName("QA가본")
        var app = qaStart(tab: 2)
        qaAddRestaurant(app, name: name, stars: 4, menu: "시험국밥")
        XCTAssertNotNil(qaFindRow(app, name), "저장했는데 목록에 없음")
        app = qaRelaunch(app, tab: 2)
        let row = qaFindRow(app, name)
        XCTAssertNotNil(row, "껐다 켜니 목록에서 사라짐")
        XCTAssertTrue(row!.label.hasPrefix("가본 곳"), "가본 곳으로 저장했는데: \(row!.label)")
        XCTAssertEqual(row!.value as? String, "4점", "별 4개를 줬는데 목록의 별점이 다름")
        qaDeleteFromList(app, name)
    }

    // 가볼 곳으로 추가하면 가볼 곳으로 남는다
    func testAddWishlist_survivesRelaunch() {
        let name = qaName("QA가볼")
        var app = qaStart(tab: 2)
        qaAddRestaurant(app, name: name, wishlist: true)
        XCTAssertNotNil(qaFindRow(app, name), "저장했는데 목록에 없음")
        app = qaRelaunch(app, tab: 2)
        let row = qaFindRow(app, name)
        XCTAssertNotNil(row, "껐다 켜니 목록에서 사라짐")
        XCTAssertFalse(row!.label.hasPrefix("가본 곳"), "가볼 곳으로 저장했는데 가본 곳 줄로 나옴: \(row!.label)")
        row!.tap()
        let kind = app.staticTexts["구분, 가볼 곳"]
        qaScrollTo(kind, app, max: 3)
        XCTAssertTrue(kind.exists, "가볼 곳으로 저장했는데 상세의 구분이 가볼 곳이 아님")
        app.buttons["닫기"].firstMatch.tap()
        qaDeleteFromList(app, name)
    }

    // 지운 식당은 껐다 켜도 돌아오지 않는다
    func testDelete_staysDeleted() {
        let name = qaName("QA삭제")
        var app = qaStart(tab: 2)
        qaAddRestaurant(app, name: name)
        XCTAssertNotNil(qaFindRow(app, name), "저장했는데 목록에 없음")
        qaDeleteFromList(app, name)
        XCTAssertFalse(qaRow(app, containing: name).exists, "지웠는데 목록에 남음")
        app = qaRelaunch(app, tab: 2)
        XCTAssertNil(qaFindRow(app, name, swipes: 2), "지운 식당이 껐다 켜니 돌아옴")
    }

    // 상세에서 식당 삭제 단추로도 지워진다
    func testDeleteFromDetail() {
        let name = qaName("QA상세삭제")
        let app = qaStart(tab: 2)
        qaAddRestaurant(app, name: name)
        qaFindRow(app, name)?.tap()
        // '식당 삭제' 는 편집 화면 맨 아래에 있다(탐색에서 확인)
        app.buttons["편집"].tap()
        let del = app.buttons["식당 삭제"]
        qaScrollTo(del, app, max: 10)
        del.tap(); sleep(1)
        qaDump(app, "detail-delete-confirm")
        app.buttons["삭제"].tap()
        sleep(2)
        XCTAssertFalse(qaRow(app, containing: name).exists, "상세에서 지웠는데 목록에 남음")
    }

    // 이름을 고치면 껐다 켜도 고친 이름이다
    func testRename_survivesRelaunch() {
        let name = qaName("QA이름")
        var app = qaStart(tab: 2)
        qaAddRestaurant(app, name: name)
        qaFindRow(app, name)?.tap()
        app.buttons["편집"].tap()
        let f = qaField(app, placeholderContains: "식당 이름")
        qaScrollTo(f, app)
        qaType(f, "수정")
        app.buttons["완료"].tap()
        sleep(1)
        qaDump(app, "rename-after-done")
        app.buttons["닫기"].firstMatch.tap()
        app = qaRelaunch(app, tab: 2)
        XCTAssertNotNil(qaFindRow(app, name + "수정"), "고친 이름이 껐다 켠 목록에 없음")
        qaDeleteFromList(app, name)
    }

    // 방문 기록(별점 · 메뉴 · 미식 기준)을 남기면 상세에 쌓이고 껐다 켜도 남는다
    func testVisitRecord_survivesRelaunch() {
        let name = qaName("QA방문")
        var app = qaStart(tab: 2)
        qaAddRestaurant(app, name: name, wishlist: true)
        qaFindRow(app, name)?.tap()
        let add = app.buttons.matching(NSPredicate(format: "label CONTAINS '방문 기록 추가'")).firstMatch
        qaScrollTo(add, app)
        add.tap()
        let nav = app.navigationBars["방문 기록 추가"]
        XCTAssertTrue(nav.waitForExistence(timeout: 5), "방문 기록 양식이 안 뜸")
        app.buttons["5점"].tap()
        // 미식 기준 '재료' 에 4를 준다
        let ingredient = app.otherElements["재료"]
        if ingredient.exists {
            ingredient.staticTexts["4"].tap()
            XCTAssertNotEqual(ingredient.value as? String, "적지 않음", "재료 4를 눌렀는데 적히지 않음")
        }
        let menu = qaField(app, placeholderContains: "먹은 메뉴")
        qaScrollTo(menu, app)
        menu.tap(); menu.typeText("QA메뉴")
        XCTAssertTrue(nav.buttons["저장"].isEnabled, "메뉴까지 적었는데 저장이 꺼져 있음")
        nav.buttons["저장"].tap()
        sleep(2)
        qaDump(app, "visit-after-save")
        let hasMenu = NSPredicate(format: "label CONTAINS 'QA메뉴'")
        XCTAssertTrue(app.staticTexts.matching(hasMenu).firstMatch.exists || app.buttons.matching(hasMenu).firstMatch.exists,
                      "방문 기록을 저장했는데 상세에 먹은 메뉴가 안 보임")
        app = qaRelaunch(app, tab: 2)
        let row = qaFindRow(app, name)
        XCTAssertNotNil(row, "껐다 켜니 식당이 없음")
        XCTAssertEqual(row!.value as? String, "5점", "방문에 별 5개를 줬는데 목록 별점이 다름")
        row!.tap(); sleep(1)
        qaDump(app, "visit-after-relaunch")
        XCTAssertTrue(app.staticTexts.matching(hasMenu).firstMatch.exists || app.buttons.matching(hasMenu).firstMatch.exists,
                      "껐다 켜니 방문 기록의 메뉴가 사라짐")
        app.buttons["닫기"].firstMatch.tap()
        qaDeleteFromList(app, name)
    }

    // 추가하면 여정의 식당 수가 하나 는다
    func testJourneyCount_increments() {
        func count(_ app: XCUIApplication) -> Int? {
            let t = app.staticTexts.matching(NSPredicate(format: "label ENDSWITH ', 식당'")).firstMatch
            guard t.waitForExistence(timeout: 5) else { return nil }
            return Int(t.label.components(separatedBy: ",")[0])
        }
        let name = qaName("QA여정")
        let app = qaStart(tab: 0)
        guard let before = count(app) else { return XCTFail("여정에 식당 수가 안 보임") }
        app.tabBars.buttons.element(boundBy: 2).tap()
        qaAddRestaurant(app, name: name)
        _ = qaFindRow(app, name)
        app.tabBars.buttons.element(boundBy: 0).tap()
        XCTAssertEqual(count(app), before + 1, "식당을 하나 추가했는데 여정의 식당 수가 안 늘어남")
        app.tabBars.buttons.element(boundBy: 2).tap()
        qaDeleteFromList(app, name)
    }

    // 저장한 곳은 지도에 표시된다
    func testSavedPlace_onMap() {
        let name = qaName("QA지도")
        let app = qaStart(tab: 2)
        qaAddRestaurant(app, name: name)
        _ = qaFindRow(app, name)
        app.tabBars.buttons.element(boundBy: 1).tap()
        qaAllowSystemAlert(wait: 1)
        sleep(3)
        qaDump(app, "map-after-add")
        let pin = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", name)).firstMatch
        XCTAssertTrue(pin.waitForExistence(timeout: 5), "저장한 식당이 지도에 안 보임")
        app.tabBars.buttons.element(boundBy: 2).tap()
        qaDeleteFromList(app, name)
    }

    // 목록 검색은 이름으로 걸러 준다
    func testListSearch_filters() {
        let name = qaName("QA검색")
        let app = qaStart(tab: 2)
        qaAddRestaurant(app, name: name)
        _ = qaFindRow(app, name)
        app.swipeDown()
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5), "목록에 검색 칸이 없음")
        search.tap(); search.typeText("없는가게zzz")
        sleep(1)
        XCTAssertFalse(qaRow(app, containing: name).exists, "맞지 않는 말로 찾았는데 식당이 그대로 보임")
        search.buttons.firstMatch.tap() // 지우기
        search.typeText(name)
        sleep(1)
        XCTAssertTrue(qaRow(app, containing: name).exists, "이름으로 찾았는데 안 나옴")
        qaDump(app, "search-hit")
        app.terminate()
        let app2 = qaStart(tab: 2)
        qaDeleteFromList(app2, name)
    }

    // 정렬을 바꾸면 껐다 켜도 그 정렬이다
    func testSort_survivesRelaunch() {
        var app = qaStart(tab: 2)
        app.buttons["정렬과 거르기"].firstMatch.tap()
        app.buttons["이름 순"].tap()
        app = qaRelaunch(app, tab: 2)
        app.buttons["정렬과 거르기"].firstMatch.tap()
        let byName = app.buttons["이름 순"]
        XCTAssertTrue(byName.waitForExistence(timeout: 5))
        let kept = byName.isSelected
        app.buttons["최근 방문 순"].tap() // 원래대로
        XCTAssertTrue(kept, "이름 순으로 바꿨는데 껐다 켜니 정렬이 돌아감")
    }

    // 설정 '나만 쓰기' 를 켜면 후기 탭이 사라지고, 껐다 켜도 그대로다
    func testSoloMode_survivesRelaunch() {
        var app = qaStart(tab: 1)
        let tabsBefore = app.tabBars.buttons.count
        qaOpenSettings(app)
        let sw = app.switches["나만 쓰기"].firstMatch
        qaScrollTo(sw, app)
        if (sw.value as? String) == "0" { sw.switches.firstMatch.exists ? sw.switches.firstMatch.tap() : sw.tap() }
        sleep(1)
        XCTAssertEqual(sw.value as? String, "1", "나만 쓰기를 눌렀는데 켜지지 않음")
        app = qaRelaunch(app, tab: 1)
        let tabsAfter = app.tabBars.buttons.count
        let hasReview = app.tabBars.buttons["후기"].exists
        qaOpenSettings(app)
        let sw2 = app.switches["나만 쓰기"].firstMatch
        qaScrollTo(sw2, app)
        let kept = (sw2.value as? String) == "1"
        if kept { sw2.switches.firstMatch.exists ? sw2.switches.firstMatch.tap() : sw2.tap() } // 원래대로
        XCTAssertTrue(kept, "나만 쓰기를 켰는데 껐다 켜니 꺼져 있음")
        XCTAssertFalse(hasReview, "나만 쓰기를 켰는데 후기 탭이 남아 있음 (탭 \(tabsBefore) → \(tabsAfter))")
    }

    // CSV 내보내기는 내보낼 창을 연다
    func testCSVExport_opens() {
        // 기록이 하나도 없으면 내보내기 줄이 꺼져 있다(탐색에서 확인). 한 곳을 넣고 본다
        let name = qaName("QA내보내기")
        let app = qaStart(tab: 2)
        qaAddRestaurant(app, name: name)
        _ = qaFindRow(app, name)
        qaOpenSettings(app)
        let b = app.buttons["식당 · 방문 기록 CSV로 내보내기"]
        qaScrollTo(b, app)
        XCTAssertTrue(b.isEnabled, "식당이 있는데 CSV 내보내기가 꺼져 있음")
        b.tap(); sleep(3)
        qaDump(app, "csv-export")
        let share = app.otherElements["ActivityListView"]
        let anySheet = share.exists || app.sheets.firstMatch.exists || app.navigationBars.matching(NSPredicate(format: "identifier CONTAINS 'UIActivity' OR identifier CONTAINS 'csv'")).firstMatch.exists || app.collectionViews.cells.matching(NSPredicate(format: "label CONTAINS 'AirDrop'")).firstMatch.exists
        XCTAssertTrue(anySheet, "CSV 내보내기를 눌렀는데 내보낼 창이 안 뜸")
    }

    // 요금제 화면이 열리고 닫힌다 (결제는 누르지 않는다)
    func testPaywall_opensAndCloses() {
        let app = qaStart(tab: 1)
        qaOpenSettings(app)
        app.buttons.matching(NSPredicate(format: "label == 'Plus · Pro 보기'")).firstMatch.tap()
        let later = app.buttons["나중에"]
        XCTAssertTrue(later.waitForExistence(timeout: 8), "요금제 화면이 안 뜸")
        sleep(3)
        qaDump(app, "paywall0")
        app.swipeUp(); sleep(1); qaDump(app, "paywall1")
        app.swipeUp(); sleep(1); qaDump(app, "paywall2")
        later.tap()
        XCTAssertTrue(app.navigationBars["설정"].waitForExistence(timeout: 5), "요금제를 닫았는데 설정으로 안 돌아옴")
    }

    // 지도 검색 결과를 가볼 곳에 저장하면 목록에 들어가고 껐다 켜도 남는다 (네트워크 필요)
    func testMapSearch_saveToWishlist_survivesRelaunch() {
        var app = qaStart(tab: 1)
        app.buttons["식당이나 장소 검색"].tap()
        let f = app.textFields.firstMatch
        XCTAssertTrue(f.waitForExistence(timeout: 5))
        f.typeText("스타벅스\n")
        let hit = app.buttons.matching(NSPredicate(format: "value == '검색 결과'")).firstMatch
        XCTAssertTrue(hit.waitForExistence(timeout: 15), "스타벅스를 찾았는데 지도에 결과가 없음")
        sleep(2); qaDump(app, "mapsearch-results")
        // 결과가 여럿이면 목록이 먼저 올라온다 — 목록의 첫 줄을 고른다
        if app.buttons["목록 닫기"].exists {
            app.collectionViews.buttons.matching(NSPredicate(format: "label CONTAINS '스타벅스'")).firstMatch.tap(); sleep(2)
            qaDump(app, "mapsearch-picked")
        } else { hit.tap() }
        let save = app.buttons["가볼 곳에 저장"]
        XCTAssertTrue(save.waitForExistence(timeout: 5), "장소 정보에 저장 단추가 없음")
        save.tap(); sleep(2)
        qaDump(app, "mapsave-after")
        app = qaRelaunch(app, tab: 2)
        // 카페는 목록의 '☕️ 카페' 칸에 들어간다. 식당이 하나도 없으면 칸 없이 바로 나온다
        let cafe = app.buttons.matching(NSPredicate(format: "label == '☕️ 카페'")).firstMatch
        if cafe.waitForExistence(timeout: 3) { cafe.tap(); sleep(1) }
        let row = qaFindRow(app, "스타벅스")
        qaDump(app, "mapsave-list")
        XCTAssertNotNil(row, "지도에서 가볼 곳에 저장했는데 껐다 켠 목록에 없음")
        qaDeleteFromList(app, "스타벅스")
        let food = app.buttons.matching(NSPredicate(format: "label == '🍽️ 식당'")).firstMatch
        if food.exists { food.tap() }
    }

    // 메뉴를 등록하면 상세에 메뉴와 가격이 보이고 껐다 켜도 남는다
    func testMenuItem_survivesRelaunch() {
        let name = qaName("QA메뉴판")
        var app = qaStart(tab: 2)
        qaAddRestaurant(app, name: name)
        qaFindRow(app, name)?.tap()
        app.buttons["메뉴 관리"].tap()
        app.buttons["첫 메뉴 추가하기"].tap(); sleep(1)
        qaDump(app, "menu-form")
        let nameField = app.textFields.element(boundBy: 0)
        XCTAssertTrue(nameField.waitForExistence(timeout: 5), "메뉴 추가 양식이 안 뜸")
        nameField.tap(); nameField.typeText("QA짜장면")
        let price = app.textFields.element(boundBy: 1)
        if price.exists { price.tap(); price.typeText("7000") }
        qaDump(app, "menu-filled")
        let save = app.buttons.matching(NSPredicate(format: "label IN {'저장', '추가', '완료'}")).firstMatch
        XCTAssertTrue(save.exists && save.isEnabled, "메뉴 이름 · 가격을 적었는데 저장할 단추가 없음")
        save.tap(); sleep(1)
        qaDump(app, "menu-saved")
        app = qaRelaunch(app, tab: 2)
        qaFindRow(app, name)?.tap(); sleep(1)
        qaDump(app, "menu-relaunch-detail")
        // 상세에는 '메뉴 관리, 1개' 로 보이고, 들어가면 이름과 가격이 있다
        let manage = app.buttons.matching(NSPredicate(format: "label BEGINSWITH '메뉴 관리'")).firstMatch
        XCTAssertTrue(manage.label.contains("1개"), "메뉴를 하나 등록했는데 껐다 켠 상세의 메뉴 수가 다름: \(manage.label)")
        manage.tap()
        let item = app.buttons.matching(NSPredicate(format: "label CONTAINS 'QA짜장면' AND label CONTAINS '7,000'")).firstMatch
        XCTAssertTrue(item.waitForExistence(timeout: 3), "등록한 메뉴와 가격이 껐다 켠 메뉴 목록에 없음")
        app.buttons["BackButton"].firstMatch.tap()
        app.buttons["닫기"].firstMatch.tap()
        qaDeleteFromList(app, name)
    }

    // 뒷정리: 시험이 남긴 QA 식당을 모두 지운다(다른 시험이 실패해 남긴 것 포함)
    func testZZ_cleanup() {
        let app = qaStart(tab: 2)
        var n = 0
        while qaRow(app, containing: "QA").waitForExistence(timeout: 3), n < 15 {
            qaDeleteFromList(app, "QA"); n += 1
        }
        XCTAssertFalse(qaRow(app, containing: "QA").exists, "시험 자료가 지워지지 않고 남음")
    }
}
