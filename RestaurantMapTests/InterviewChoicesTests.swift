//
//  InterviewChoicesTests.swift
//  인생 맛집
//
//  설문의 "어떤 일에 쓰세요?" 보기 — 허브가 세는 id 는 그대로여야 하고, 어느 언어로 써도 그 언어로 보여야 한다.
//

import XCTest
@testable import RestaurantMap

final class InterviewChoicesTests: XCTestCase {
    /// 허브가 이 이름으로 센다. 바꾸면 앞에 받은 답과 이어지지 않는다.
    func testIDsStayTheSame() {
        XCTAssertEqual(RestaurantMapSpec.interview.useChoices.map(\.id),
                       ["wishlist", "diary", "again", "share", "trip"])
    }

    func testEveryLanguageHasItsOwnWords() throws {
        let keys = ["가 보고 싶은 식당 모아 두기", "다녀온 식당 기록하기", "맛있던 식당 다시 찾기",
                    "친구에게 맛집 알려 주기", "여행 가서 먹을 곳 찾기"]
        let languages = Bundle.main.localizations.filter { $0 != "Base" }
        XCTAssertGreaterThanOrEqual(languages.count, 24)
        for language in languages {
            let path = try XCTUnwrap(Bundle.main.path(forResource: language, ofType: "lproj"), language)
            let bundle = try XCTUnwrap(Bundle(path: path), language)
            let words = keys.map { bundle.localizedString(forKey: $0, value: "없음", table: nil) }
            XCTAssertFalse(words.contains("없음"), language)
            XCTAssertEqual(Set(words).count, keys.count, language)
            if language != "ko" { XCTAssertTrue(Set(words).isDisjoint(with: keys), language) }
        }
    }
}
