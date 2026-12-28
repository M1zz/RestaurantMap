import XCTest

/// 언어별로 주요 화면을 돌며 번역 안 된 글 · 키가 그대로 보이는 것을 잡는다.
/// 문구가 아니라 자리(탭 순서 · 막대 안 단추 순서)와 식별자로 찾는다. 새로 깐 앱에서 돈다.
final class QALocaleTests: XCTestCase {
    private var offenders: [String] = []
    private var lang = "ko"
    /// 사용자가 적은 자료(식당 이름 · 카테고리)는 번역 대상이 아니다
    private let userData = ["QALOC", "QA Street"]

    override func setUp() { continueAfterFailure = true }

    private func check(_ app: XCUIApplication, _ screen: String) {
        qaDump(app, "\(lang)-\(screen)")
        let tree = app.debugDescription
        let rx = try! NSRegularExpression(pattern: "(?:label|value|placeholderValue): '(.*?)'(?:,|$| <)")
        for line in tree.components(separatedBy: "\n") {
            if line.contains("VKPointFeature") || line.contains("Key, ") || line.contains("Map, ") { continue }
            let ns = line as NSString
            for m in rx.matches(in: line, range: NSRange(location: 0, length: ns.length)) {
                let s = ns.substring(with: m.range(at: 1))
                if userData.contains(where: { s.contains($0) }) { continue }
                let hangul = s.unicodeScalars.contains { (0xAC00...0xD7A3).contains($0.value) }
                let keyLike = s.range(of: "^[a-z0-9]+([._][a-zA-Z0-9_]+)+$", options: .regularExpression) != nil
                if (lang != "ko" && hangul) || keyLike {
                    let o = "[\(screen)] \(s)"
                    if !offenders.contains(o) { offenders.append(o) }
                }
            }
        }
    }

    private func tour(lang: String, locale: String) {
        self.lang = lang
        let app = qaLaunch(lang: lang, locale: locale)
        // 새로 깐 앱이면 첫 실행 안내가 뜬다
        sleep(5); check(app, "onboarding0")
        qaSkipOnboarding(app)
        if !app.tabBars.firstMatch.waitForExistence(timeout: 5) {
            XCTFail("\(lang): 첫 실행 안내 뒤 탭 화면이 안 뜸"); return
        }
        sleep(1)
        let tip = app.buttons["xmark"]
        if tip.exists { tip.tap() }
        let tabs = app.tabBars.buttons
        XCTAssertEqual(tabs.count, 5, "\(lang): 탭이 5개가 아님")
        for i in 0..<tabs.count {
            tabs.element(boundBy: i).tap(); sleep(2)
            qaAllowSystemAlert(wait: 1)
            check(app, "tab\(i)")
            if i == 4 { app.swipeUp(); sleep(1); check(app, "tab4-b"); app.swipeUp(); sleep(1); check(app, "tab4-c") }
        }
        // 식당 추가 양식: 목록 위 막대의 둘째 단추
        tabs.element(boundBy: 2).tap(); sleep(1)
        check(app, "list-empty")
        // 추가 단추: 위 막대에서 + 그림이 든 단추(이름은 언어마다 다르다)
        let plus = app.navigationBars.buttons.containing(.image, identifier: "plus").firstMatch
        XCTAssertTrue(plus.waitForExistence(timeout: 8), "\(lang): 목록 위 막대에 추가 단추가 없음")
        plus.tap()
        qaAllowSystemAlert(wait: 2)
        let fields = app.textFields
        _ = fields.firstMatch.waitForExistence(timeout: 8)
        sleep(1)
        check(app, "add-a")
        if fields.count >= 2 {
            qaType(fields.element(boundBy: 0), "QALOC Diner")
            qaType(fields.element(boundBy: 1), "QA Street 7")
            sleep(1); check(app, "add-typed")
            app.swipeUp(); sleep(1); check(app, "add-b")
            app.swipeUp(); sleep(1); check(app, "add-c")
            let bars = app.navigationBars.allElementsBoundByIndex
            let save = bars[bars.count - 1].buttons.allElementsBoundByIndex.last!
            save.tap(); sleep(3)
            check(app, "after-save")
            for l in ["다음에", "Not Now", "Later", "Maybe Later"] where app.buttons[l].exists { app.buttons[l].firstMatch.tap(); sleep(1); break }
        } else { XCTFail("\(lang): 식당 추가 양식에 칸이 안 보임") }
        check(app, "list")
        // 정렬 메뉴: 목록 위 막대의 첫 단추
        app.navigationBars.buttons.containing(.image, identifier: "line.3.horizontal.decrease.circle").firstMatch.tap(); sleep(1); check(app, "sort")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.93)).tap(); sleep(1)
        // 상세
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS 'QALOC'")).firstMatch
        if row.waitForExistence(timeout: 3) {
            row.tap(); sleep(2); check(app, "detail-a")
            app.swipeUp(); sleep(1); check(app, "detail-b")
            app.swipeUp(); sleep(1); check(app, "detail-c")
            app.swipeDown(); app.swipeDown(); sleep(1)
            let bars = app.navigationBars.allElementsBoundByIndex
            bars[bars.count - 1].buttons.allElementsBoundByIndex.last!.tap(); sleep(1) // 편집
            check(app, "edit-a")
            app.swipeUp(); sleep(1); check(app, "edit-b")
            app.swipeUp(); sleep(1); check(app, "edit-c")
            app.terminate(); app.launch(); sleep(3)
        } else { XCTFail("\(lang): 저장한 식당이 목록에 안 보임") }
        // 지도 ▸ 더 보기 ▸ 설정
        app.tabBars.buttons.element(boundBy: 1).tap(); sleep(1)
        app.navigationBars.firstMatch.buttons.element(boundBy: 1).tap(); sleep(1); check(app, "mapmenu")
        app.buttons["gearshape"].tap(); sleep(2)
        for n in ["a", "b", "c", "d"] { check(app, "settings-\(n)"); app.swipeUp(velocity: .slow); sleep(1) }
        for _ in 0..<5 { app.swipeDown() }
        sleep(1)
        // 요금제 (상표 이름 'Plus · Pro' 는 언어와 상관없이 같다)
        let plan = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Plus · Pro'")).firstMatch
        if plan.waitForExistence(timeout: 3) {
            plan.tap(); sleep(4)
            check(app, "paywall-a")
            app.swipeUp(); sleep(1); check(app, "paywall-b")
            app.swipeUp(); sleep(1); check(app, "paywall-c")
        } else { XCTFail("\(lang): 설정에 요금제를 여는 줄이 안 보임") }
        app.terminate()
    }

    /// 켤 때 뜨는 '한 곳으로 합치기' 물음(앱이 주는 예시 기록)
    private func mergeAsk(lang: String, locale: String) {
        self.lang = lang
        let app = XCUIApplication()
        app.launchArguments = ["-screenshotScene", "duplicates", "-welcome.regulars.seen", "YES", "-AppleLanguages", "(\(lang))", "-AppleLocale", locale]
        app.launch()
        sleep(8)
        XCTAssertGreaterThanOrEqual(app.navigationBars.count, 2, "\(lang): 둘로 저장된 집이 있는데 묻는 창이 안 뜸")
        check(app, "merge-ask")
        app.terminate()
    }

    private func report() {
        let a = XCTAttachment(string: offenders.joined(separator: "\n")); a.name = "tree-\(lang)-offenders"; a.lifetime = .keepAlways; add(a)
        XCTAssertTrue(offenders.isEmpty, "\(lang): 번역 안 된 글 \(offenders.count)개 — \(offenders.prefix(12).joined(separator: " | "))")
    }

    func testLocale_enUS() { tour(lang: "en", locale: "en_US"); report() }
    func testLocale_enUS_mergeAsk() { mergeAsk(lang: "en", locale: "en_US"); report() }
    func testLocale_ko() { tour(lang: "ko", locale: "ko_KR"); report() }
}
