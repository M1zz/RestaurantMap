//
//  FoodCategoryTests.swift
//  인생 맛집
//
//  음식 종류 숨기기 — 숨긴 기본 종류는 고르는 목록 · 자동 분류에서 빠지고, '일반' 은 숨길 수 없다.
//  지도 분류 이름은 칸에 현재 언어로 보이되 저장값은 그대로 남는지 본다.
//

import XCTest
import SwiftUI
@testable import RestaurantMap

final class FoodCategoryTests: XCTestCase {
    private let repository = FoodCategoryRepository.shared
    private var savedHidden: Set<UUID> = []

    override func setUp() {
        savedHidden = repository.hiddenBuiltInIDs
        FoodCategoryRepository.builtInCategories.forEach { repository.setHidden(false, for: $0) }
    }

    override func tearDown() {
        FoodCategoryRepository.builtInCategories.forEach { repository.setHidden(savedHidden.contains($0.id), for: $0) }
    }

    private func builtIn(_ name: String) -> FoodCategory {
        FoodCategoryRepository.builtInCategories.first { $0.name == name }!
    }

    func testHiddenCategoryLeavesPickerList() {
        let pizza = builtIn("피자")
        XCTAssertTrue(repository.pickableCategories.contains(pizza))
        repository.setHidden(true, for: pizza)
        XCTAssertFalse(repository.pickableCategories.contains(pizza))
        // 고르는 목록에서만 빠진다 — 저장된 식당이 찾는 전체 목록에는 남는다
        XCTAssertEqual(repository.findCategory(by: pizza.id), pizza)
        repository.setHidden(false, for: pizza)
        XCTAssertTrue(repository.pickableCategories.contains(pizza))
    }

    func testGeneralCannotBeHidden() {
        let general = FoodCategoryRepository.builtInCategories[0]
        XCTAssertFalse(FoodCategoryRepository.canHide(general))
        repository.setHidden(true, for: general)
        XCTAssertTrue(repository.pickableCategories.contains(general))
    }

    func testGuessSkipsHiddenCategory() {
        XCTAssertEqual(FoodCategoryRepository.guess(from: ["Pizza Hut"]).name, "피자")
        repository.setHidden(true, for: builtIn("피자"))
        XCTAssertEqual(FoodCategoryRepository.guess(from: ["Pizza Hut"]), FoodCategoryRepository.builtInCategories[0])
    }

    func testCategoryFieldShowsDisplayNameButKeepsStoredValue() {
        var stored = "레스토랑"
        let field = POICategoryMapper.editable(Binding(get: { stored }, set: { stored = $0 }))
        XCTAssertEqual(field.wrappedValue, POICategoryMapper.displayName("레스토랑"))
        XCTAssertEqual(stored, "레스토랑")
        field.wrappedValue = "小馆"
        XCTAssertEqual(stored, "小馆")
        XCTAssertEqual(POICategoryMapper.displayName("음식점"), POICategoryMapper.displayName("레스토랑"))
    }
}
