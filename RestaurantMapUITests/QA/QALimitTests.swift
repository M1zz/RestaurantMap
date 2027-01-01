import XCTest

/// 무료 한도: 스토어 설명은 "식당 10곳까지 무료" 라고 약속한다. 새로 깐 앱에서만 돈다(기록 0곳에서 시작). (ko 고정)
final class QALimitTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func note(_ name: String, _ s: String) {
        let a = XCTAttachment(string: s); a.name = "tree-\(name)"; a.lifetime = .keepAlways; add(a)
    }

    // 10곳까지는 막힘 없이 저장되고, 11번째에서 한도 안내가 뜨며, 그 화면에 10이라는 수와 돈을 내지 않는 길이 함께 보인다
    func testFreeLimit_tenSaved_eleventhShowsLimitWithFreeWay() {
        var app = qaStart(tab: 0)
        let zero = app.staticTexts["0, 식당"]
        XCTAssertTrue(zero.waitForExistence(timeout: 5), "기록 0곳에서 시작해야 하는 시험인데 이미 기록이 있음")
        app.tabBars.buttons.element(boundBy: 2).tap()

        var saved = 0
        var limitTree = ""
        var milestone = ""
        for i in 1...11 {
            let add = app.buttons["식당 추가"].firstMatch
            XCTAssertTrue(add.waitForExistence(timeout: 8), "\(i)번째: 식당 추가 단추가 없음")
            add.tap()
            let name = qaField(app, placeholderContains: "식당 이름")
            if !name.waitForExistence(timeout: 5) {
                // 양식 대신 다른 화면이 떴다 — 한도 안내일 것
                sleep(2); limitTree = app.debugDescription; qaDump(app, "limit-at-\(i)")
                app.swipeUp(); sleep(1); limitTree += app.debugDescription; qaDump(app, "limit-at-\(i)-b")
                break
            }
            qaAllowSystemAlert(wait: 1)
            qaType(name, "QA한도\(i)번")
            qaType(qaField(app, placeholderContains: "주소"), "QA시 한도구 \(i * 111)")
            let nav = app.navigationBars["식당 추가"]
            nav.buttons["저장"].tap()
            if !nav.waitForNonExistence(timeout: 6) {
                sleep(1); limitTree = app.debugDescription; qaDump(app, "limit-on-save-\(i)")
                app.swipeUp(); sleep(1); limitTree += app.debugDescription; qaDump(app, "limit-on-save-\(i)-b")
                break
            }
            qaDismissSurvey(app, wait: 2)
            if app.buttons["나중에"].exists && !app.buttons["식당 추가"].firstMatch.isHittable {
                // 저장 직후 요금제 화면이 떴다. 5곳째에는 "식당 5곳을 모았어요" 축하 겸 요금제가 뜬다(첫 실행에서 확인) — 한도가 아니므로 닫고 계속한다
                let t = app.debugDescription
                qaDump(app, "paywall-after-save-\(i)")
                if i >= 10 { limitTree = t; app.swipeUp(); sleep(1); limitTree += app.debugDescription; qaDump(app, "limit-after-save-\(i)-b"); saved = i; break }
                milestone += "\(i) "
                app.buttons["나중에"].firstMatch.tap(); sleep(1)
            }
            saved = i
        }
        note("limit-saved-count", "\(saved) / 저장 직후 요금제가 뜬 때: \(milestone)")
        XCTAssertGreaterThanOrEqual(saved, 10, "무료로 10곳까지 저장된다고 했는데 \(saved)곳에서 막힘")
        XCTAssertLessThan(saved, 11, "11번째도 그냥 저장됨 — 한도 안내가 없음")
        XCTAssertFalse(limitTree.isEmpty, "11번째에서 한도 안내 화면이 뜨지 않음")
        XCTAssertTrue(limitTree.contains("10곳"), "한도 화면이 말하는 수가 스토어 설명(10곳)과 다르거나 수가 안 보임")
        XCTAssertFalse(limitTree.contains("30곳"), "한도 화면에 옛 한도(30곳)가 보임")
        XCTAssertTrue(limitTree.contains("지우"), "한도 화면에 돈을 내지 않고 계속 쓰는 길(안 가는 식당 지우기)이 안 보임")

        // 껐다 켜도 10곳이 그대로다
        app.terminate()
        app = qaStart(tab: 0)
        XCTAssertTrue(app.staticTexts["10, 식당"].waitForExistence(timeout: 8), "껐다 켜니 여정의 식당 수가 10이 아님")

        // 한도에서도 지우면 그 자리에 다시 저장된다(돈을 내지 않는 길이 실제로 되는가)
        app.tabBars.buttons.element(boundBy: 2).tap()
        qaDeleteFromList(app, "QA한도1번")
        app.swipeDown()
        qaAddRestaurant(app, name: "QA한도다시", address: "QA시 한도구 5")
        XCTAssertNotNil(qaFindRow(app, "QA한도다시"), "한 곳을 지웠는데 그 자리에 새로 저장되지 않음")

        // 영어로 켜서 한도 화면의 문구를 본다(다시 10곳)
        app.terminate()
        app = qaStart(tab: 2, lang: "en", locale: "en_US")
        app.navigationBars.buttons.containing(.image, identifier: "plus").firstMatch.tap(); sleep(2)
        let fields = app.textFields
        if fields.count >= 2 && app.navigationBars.count > 1 {
            qaType(fields.element(boundBy: 0), "QALimit Eleven")
            qaType(fields.element(boundBy: 1), "QA Street 11")
            qaTopRight(app).tap(); sleep(3)
        }
        let en = app.debugDescription; qaDump(app, "limit-en")
        XCTAssertTrue(en.contains("10 restaurants") || en.contains("10 places"), "영어 한도 화면에 10이라는 수가 안 보임")
        XCTAssertTrue(en.range(of: "delete|remove", options: [.regularExpression, .caseInsensitive]) != nil, "영어 한도 화면에 돈을 내지 않는 길이 안 보임")
    }
}
