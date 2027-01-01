import XCTest

/// 주요 화면의 단추를 하나씩 눌러 ① 반응이 있는지 ② 죽지 않는지 ③ 돌아갈 길이 있는지 본다. (ko 고정)
/// 결제 확정 · 모든 데이터 삭제 · iCloud 복구 · 바깥 링크는 누르지 않는다.
final class QAButtonTests: XCTestCase {
    override func setUp() { continueAfterFailure = true }
    private var menuOpen = false

    private func sig(_ app: XCUIApplication) -> String {
        app.debugDescription.components(separatedBy: "\n")
            .compactMap { l -> String? in
                guard let r = l.range(of: "label: '") else { return nil }
                return String(l[r.upperBound...])
            }.joined(separator: "|")
    }

    /// 한 겹 뒤로: 뒤로 · 닫기 · 취소 · 나중에 · 완료 → 팝업 바깥 → 시트 쓸어내리기
    private func back(_ app: XCUIApplication) {
        let sb = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        if sb.alerts.firstMatch.exists { sb.alerts.buttons.element(boundBy: 0).tap(); return }
        if app.alerts.firstMatch.exists {
            let c = app.alerts.buttons["취소"]
            (c.exists ? c : app.alerts.buttons.element(boundBy: 0)).tap(); return
        }
        for id in ["BackButton", "닫기", "취소", "나중에", "Close", "Cancel", "Done"] {
            let q = app.buttons.matching(NSPredicate(format: "identifier == %@ OR label == %@", id, id))
            let n = q.count
            if n > 0 {
                let b = q.element(boundBy: n - 1)
                if b.isHittable { b.tap(); return }
            }
        }
        // 펼침 메뉴(음식 종류 고르기 등)는 바깥 빈 곳을 눌러 닫는다
        if app.collectionViews.count > 1 && app.navigationBars.count <= 2 && !app.keyboards.firstMatch.exists && menuOpen {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.12, dy: 0.93)).tap(); menuOpen = false; return
        }
        let pop = app.otherElements["PopoverDismissRegion"]
        if pop.exists { pop.tap(); return }
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.12))
            .press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.95)))
    }

    /// 단추를 누르고 반응 · 생존 · 돌아오기를 본다. home 은 "돌아왔다" 를 가리는 요소.
    private func press(_ app: XCUIApplication, _ el: XCUIElement, _ name: String, home: XCUIElement) {
        qaScrollTo(el, app)
        guard el.exists, el.isHittable else { XCTFail("[\(name)] 단추를 찾지 못함"); return }
        let before = sig(app)
        el.tap(); sleep(2)
        if app.state != .runningForeground {
            // 바깥 앱(설정 등)으로 나갔거나 죽음
            let crashed = app.state == .notRunning
            qaShot("btn-\(name)-left")
            XCTAssertFalse(crashed, "[\(name)] 누르니 앱이 죽음")
            app.activate(); sleep(1)
            return
        }
        qaDump(app, "btn-\(name)")
        XCTAssertNotEqual(sig(app), before, "[\(name)] 눌러도 화면에 아무 변화가 없음")
        var tries = 0
        while !(home.exists && home.isHittable) && tries < 4 { back(app); sleep(1); tries += 1 }
        XCTAssertTrue(home.exists && home.isHittable, "[\(name)] 열린 화면에서 돌아갈 길을 못 찾음")
    }

    func testSettingsButtons() {
        // 위에서 아래 차례. 리뷰 남기기 · 개인정보 처리방침 · 지원 페이지(바깥) · iCloud에서 복구 · 모든 데이터 삭제는 누르지 않는다
        let items = ["지금 쓰는 요금제", "Plus · Pro 보기", "개발자 응원하기", "선물하기", "음식 종류 관리", "맛 항목 관리",
                     "사진으로 지난 맛집 불러오기", "구글 지도에서 가져오기", "언어", "iCloud에 백업",
                     "피드백 보내기", "앞으로 만들 기능", "친구에게 소개하기", "Siri와 단축어", "공유 창 맨 앞에 두기",
                     "함께 쓰는 앱", "내 데이터는 어디에", "백업 및 복원"]
        var app = qaStart(tab: 1)
        qaOpenSettings(app)
        for item in items {
            if !(app.navigationBars["설정"].exists && app.navigationBars["설정"].isHittable) {
                app.terminate(); app = qaStart(tab: 1); qaOpenSettings(app)
            }
            let el = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", item)).firstMatch
            if !el.exists { for _ in 0..<3 { app.swipeDown() } } // 위쪽 줄이면 맨 위로
            qaScrollTo(el, app, max: 10)
            press(app, el, "설정-\(item)", home: app.navigationBars["설정"])
        }
    }

    // 무료 사용자가 'iCloud에서 복구' 를 누르면 무언가 알려 준다(요금제 · 로그인 안내 · 확인 창). 되돌리기 확정은 누르지 않는다
    func testRestoreFromICloud_freeUser_responds() {
        let app = qaStart(tab: 1)
        qaOpenSettings(app)
        press(app, app.buttons["iCloud에서 복구"].firstMatch, "설정-iCloud에서 복구", home: app.navigationBars["설정"])
    }

    // 상세 ▸ 공유(펼침 메뉴): 두 항목 모두 무언가 열리고 상세로 돌아온다. '맛집 카드' 는 Pro 라 무료에서는 요금제가 뜬다
    func testDetailShareMenu() {
        let name = qaName("QA공유")
        var app = qaStart(tab: 2)
        qaAddRestaurant(app, name: name)
        for item in ["맛집 카드", "친구에게 보내기"] {
            app = qaRelaunch(app, tab: 2)
            qaFindRow(app, name)?.tap(); sleep(1)
            app.buttons["공유"].firstMatch.tap()
            let b = app.buttons[item].firstMatch
            XCTAssertTrue(b.waitForExistence(timeout: 3), "공유 메뉴에 '\(item)' 이 없음")
            b.tap(); sleep(3)
            // 공유 창은 처음 뜰 때 늦을 수 있어 15초까지 더 기다린다
            for _ in 0..<15 where !(app.buttons["나중에"].exists || app.otherElements["ActivityListView"].exists || app.navigationBars.count > 2) { sleep(1) }
            qaDump(app, "share-\(item)")
            let opened = app.buttons["나중에"].exists || app.otherElements["ActivityListView"].exists || app.navigationBars.count > 2
            XCTAssertTrue(opened, "'\(item)' 을 눌렀는데 아무것도 열리지 않음")
        }
        app = qaRelaunch(app, tab: 2)
        qaDeleteFromList(app, name)
    }

    func testListAndDetailButtons() {
        let name = qaName("QA단추")
        var app = qaStart(tab: 2)
        qaAddRestaurant(app, name: name)
        _ = qaFindRow(app, name)
        app.terminate()

        // 식당 추가 양식 안의 단추
        for item in ["새 음식 종류 만들기", "음식 종류 정리", "100점 만점으로 매기기", "위치 고치기"] {
            app = qaStart(tab: 2)
            app.buttons["식당 추가"].firstMatch.tap()
            let nav = app.navigationBars["식당 추가"]
            _ = nav.waitForExistence(timeout: 5)
            qaAllowSystemAlert(wait: 1)
            let el = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", item)).firstMatch
            press(app, el, "추가-\(item)", home: nav.buttons["취소"])
            app.terminate()
        }
        // 상세 화면의 단추
        for item in ["메뉴 관리", "안 갈 곳으로"] {
            app = qaStart(tab: 2)
            qaFindRow(app, name)?.tap(); sleep(1)
            let el = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", item)).firstMatch
            press(app, el, "상세-\(item)", home: app.buttons["편집"])
            app.terminate()
        }
        // 목록 위 단추
        for item in ["맛집 리스트 카드", "이름 붙이기"] {
            app = qaStart(tab: 2)
            press(app, app.buttons[item].firstMatch, "목록-\(item)", home: app.tabBars.buttons.element(boundBy: 2))
            app.terminate()
        }
        app = qaStart(tab: 2)
        qaDeleteFromList(app, name)
    }

    func testOtherTabButtons() {
        // '모두 보기' · '나라별로' 는 취향을 적어야 나온다
        var app = qaStart(tab: 4)
        qaSetSelfTaste(app)
        app.terminate()
        for item in ["모두 보기", "도시 고르기", "나라별로 가볼 만한 곳", "기록이 말하는 취향"] {
            app = qaStart(tab: 4)
            let el = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", item)).firstMatch
            press(app, el, "취향-\(item)", home: app.tabBars.buttons.element(boundBy: 4))
            app.terminate()
        }
        for item in ["주변 식당 보기", "추적"] {
            app = qaStart(tab: 1)
            press(app, app.buttons[item].firstMatch, "지도-\(item)", home: app.tabBars.buttons.element(boundBy: 1))
            app.terminate()
        }
        for item in ["순서대로 돌기", "저장된 식당만 보기", "검증된 식당 숨기기"] {
            app = qaStart(tab: 1)
            app.buttons["더 보기"].firstMatch.tap()
            press(app, app.buttons[item].firstMatch, "지도메뉴-\(item)", home: app.tabBars.buttons.element(boundBy: 1))
            // 토글은 원래대로
            if item != "순서대로 돌기" {
                app.buttons["더 보기"].firstMatch.tap()
                let b = app.collectionViews.buttons.element(boundBy: item == "저장된 식당만 보기" ? 1 : 2)
                if b.waitForExistence(timeout: 2) { b.tap() }
            }
            app.terminate()
        }
        app = qaStart(tab: 3)
        app.buttons["더 보기"].firstMatch.tap()
        press(app, app.buttons["후기 규칙"], "후기-후기 규칙", home: app.tabBars.buttons.element(boundBy: 3))
        app.terminate()

        app = qaStart(tab: 0)
        press(app, app.buttons["다녀온 곳 기록하기"], "여정-다녀온 곳 기록하기", home: app.tabBars.buttons.element(boundBy: 0))
        app.terminate()
    }

    // 식당 추가 ▸ 음식 종류: 펼침 메뉴에서 고르면 그 종류로 바뀐다
    func testAddForm_cuisinePicker() {
        let app = qaStart(tab: 2)
        app.buttons["식당 추가"].firstMatch.tap()
        qaAllowSystemAlert(wait: 3) // 새로 깐 앱은 여기서 위치 권한을 묻는다
        let picker = app.buttons.matching(NSPredicate(format: "label BEGINSWITH '음식 종류,'")).firstMatch
        XCTAssertTrue(picker.waitForExistence(timeout: 5))
        picker.tap()
        let sushi = app.buttons["🍣 초밥"]
        XCTAssertTrue(sushi.waitForExistence(timeout: 3), "음식 종류를 눌렀는데 고를 목록이 안 뜸")
        sushi.tap(); sleep(1)
        XCTAssertTrue(picker.label.contains("초밥"), "초밥을 골랐는데 음식 종류가 안 바뀜: \(picker.label)")
        XCTAssertTrue(app.navigationBars["식당 추가"].buttons["취소"].isHittable, "고른 뒤 양식으로 못 돌아옴")
    }

    // 취향 ▸ 검증된 식당 줄을 누르면 그 식당이 열리고, 돌아올 수 있다
    func testTaste_verifiedRow() {
        var app = qaStart(tab: 4)
        qaSetSelfTaste(app) // 취향을 적어야 검증된 식당이 나온다
        app = qaRelaunch(app, tab: 4)
        app.swipeUp(velocity: .slow); sleep(1)
        let rows = app.collectionViews.buttons.matching(NSPredicate(format: "label CONTAINS ' · '"))
        var row = rows.firstMatch
        for i in 0..<rows.count {
            let r = rows.element(boundBy: i)
            if r.isHittable && r.frame.midY > 200 && r.frame.midY < 700 { row = r; break }
        }
        press(app, row, "취향-검증된 식당 줄", home: app.tabBars.buttons.element(boundBy: 4))
    }

    // 취향 ▸ 식당 제보하기(글자 위)를 누르면 무언가 열린다
    func testTaste_suggestRestaurant() {
        let app = qaStart(tab: 4)
        let el = app.buttons["식당 제보하기"].firstMatch
        qaScrollTo(el, app)
        if el.frame.midY > 700 { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(el.isHittable && el.frame.midY < 760, "식당 제보하기 단추를 탭 막대 위로 못 올림")
        el.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.5)).tap(); sleep(4)
        let left = app.state != .runningForeground
        qaDump(app, "btn-취향-식당 제보하기-글자")
        let opened = left || app.navigationBars.count > 1 || app.alerts.count > 0 || app.sheets.count > 0 || !el.isHittable
        XCTAssertTrue(opened, "식당 제보하기 글자를 눌렀는데 4초 뒤에도 아무것도 열리지 않음")
        if left { app.activate() }
    }
}
