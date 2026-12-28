import XCTest

/// 설정 화면(공통 틀)의 줄과 '앞으로 만들 기능' 의 기능 제안.
final class QASettingsTests: XCTestCase {
    override func setUp() { continueAfterFailure = true }

    private func openSettings(_ app: XCUIApplication) {
        app.tabBars.buttons.element(boundBy: 1).tap()
        qaAllowSystemAlert(wait: 1)
        let more = app.navigationBars.firstMatch.buttons.element(boundBy: 1) // 더 보기
        XCTAssertTrue(more.waitForExistence(timeout: 8), "지도 위 막대에 더 보기 단추가 없음")
        more.tap()
        let gear = app.buttons["gearshape"]
        XCTAssertTrue(gear.waitForExistence(timeout: 5), "지도 ▸ 더 보기에 설정이 없음")
        gear.tap(); sleep(1)
    }

    /// 설정을 위에서 아래까지 내리며 보이는 단추 이름을 모은다.
    private func settingsLabels(lang: String, locale: String) -> Set<String> {
        let app = qaLaunch(lang: lang, locale: locale)
        qaSkipOnboarding(app)
        openSettings(app)
        var labels = Set<String>()
        for i in 0..<5 {
            for b in app.buttons.allElementsBoundByIndex { labels.insert(b.label) }
            if i == 1 || i == 2 { qaShot("\(lang)-settings-rows-\(i)") }
            app.swipeUp(velocity: .slow); sleep(1)
        }
        app.terminate()
        return labels
    }

    private func has(_ labels: Set<String>, _ prefix: String) -> Bool { labels.contains { $0.hasPrefix(prefix) } }

    func testFiveRows_ko() {
        let l = settingsLabels(lang: "ko", locale: "ko_KR")
        for row in ["사진으로 지난 맛집 불러오기", "구글 지도에서 가져오기", "식당 · 방문 기록 CSV로 내보내기", "iCloud에 백업", "iCloud에서 복구"] {
            XCTAssertTrue(has(l, row), "한국어 설정에 '\(row)' 줄이 없음")
        }
    }

    func testFiveRows_en() {
        let l = settingsLabels(lang: "en", locale: "en_US")
        for row in ["Import Past Restaurants from Photos", "Import from Google Maps", "Export Restaurants & Visits as CSV", "Back Up to iCloud", "Restore from iCloud"] {
            XCTAssertTrue(has(l, row), "영어 설정에 '\(row)' 줄이 없음")
        }
        let hangul = l.filter { !$0.contains("QA") }.filter { $0.unicodeScalars.contains { (0xAC00...0xD7A3).contains($0.value) } }
        XCTAssertTrue(hangul.isEmpty, "영어 설정에 한글 줄이 보임: \(hangul)")
    }

    // 앞으로 만들 기능 ▸ 기능 제안 단추 ▸ 의견 쓰기 화면 (보내지는 않는다)
    func testRoadmap_suggestOpensFeedbackForm() {
        let app = qaStart(tab: 1)
        qaOpenSettings(app)
        let r = app.buttons["앞으로 만들 기능"]
        qaScrollTo(r, app, max: 10)
        XCTAssertTrue(r.exists, "설정에 '앞으로 만들 기능' 이 없음")
        r.tap()
        XCTAssertTrue(app.navigationBars["앞으로 만들 기능"].waitForExistence(timeout: 5), "앞으로 만들 기능 화면이 안 열림")
        let suggest = app.buttons["이런 기능이 있으면 좋겠어요"]
        qaScrollTo(suggest, app, max: 14)
        XCTAssertTrue(suggest.exists && suggest.isHittable, "기능을 제안하는 단추가 없음")
        qaShot("roadmap-suggest-button")
        suggest.tap(); sleep(2)
        qaDump(app, "roadmap-suggest-opened")
        // 글을 쓸 칸이 있는 화면이 열려야 한다
        let canWrite = app.textViews.firstMatch.waitForExistence(timeout: 5) || app.textFields.firstMatch.exists
        XCTAssertTrue(canWrite, "기능 제안을 눌렀는데 의견을 쓸 칸이 있는 화면이 열리지 않음")
        // 보내지 않고 닫을 길이 있는지
        let close = app.buttons.matching(NSPredicate(format: "label IN {'취소', '닫기'}")).allElementsBoundByIndex.last
        XCTAssertNotNil(close, "의견 쓰기 화면에 닫을 단추가 없음")
        close?.tap(); sleep(1)
        XCTAssertTrue(app.navigationBars["앞으로 만들 기능"].exists, "의견 쓰기를 닫았는데 앞으로 만들 기능으로 돌아오지 않음")
    }
}
