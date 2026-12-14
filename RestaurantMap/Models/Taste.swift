//
//  Taste.swift
//  인생 맛집
//
//  맛 기록 — "어떤 맛이었나". 잘 만들었는지는 미식 기준(Gourmet.swift)이 따로 본다.
//
//  세 층 (docs/engineering/TASTE.md):
//   1. 미식 기준 — 재료 · 조리 · 조화 · 개성. 모든 방문. 종류가 달라도 견준다 (Gourmet.swift).
//   2. 기본 맛 — 진하기 · 자극. 모든 방문. 취향 탭의 맛 지도가 된다.
//   3. 계열별 맛 — 고기는 굽기 · 기름기 · 육향처럼, 음식 계열에 딸린 취향 축 두세 개. 접어 둔다.
//  축은 모두 양 끝이 있는 1~5 이고, 좋고 나쁨이 아니라 어느 쪽이었는지를 적는다. 적지 않아도 된다.
//

import Foundation
import SwiftData

// MARK: - 계열

/// 음식 종류를 묶는 계열. 계열마다 딸린 맛 축이 다르다. 직접 만든 종류는 만들 때 계열을 고른다.
enum TasteFamily: String, Codable, CaseIterable, Identifiable {
    case basic, meat, seafood, noodle, sweet, drink

    var id: String { rawValue }

    var title: String {
        switch self {
        case .basic: String(localized: "기본", comment: "Taste family: no extra taste notes")
        case .meat: String(localized: "고기", comment: "Taste family: meat")
        case .seafood: String(localized: "생선", comment: "Taste family: fish and seafood")
        case .noodle: String(localized: "면", comment: "Taste family: noodles")
        case .sweet: String(localized: "디저트 · 커피", comment: "Taste family: desserts and coffee")
        case .drink: String(localized: "술", comment: "Taste family: wine and drinks")
        }
    }

    var emoji: String {
        switch self {
        case .basic: "🍽️"
        case .meat: "🥩"
        case .seafood: "🐟"
        case .noodle: "🍜"
        case .sweet: "🍰"
        case .drink: "🍷"
        }
    }

    /// 이 계열에만 딸린 축. 기본 계열은 없다.
    var axes: [TasteAxis] {
        switch self {
        case .basic: []
        case .meat: [.doneness, .fat, .meatiness]
        case .seafood: [.aging, .wasabi, .riceSeasoning]
        case .noodle: [.noodleBite, .broth]
        case .sweet: [.sweetness, .heaviness, .acidity]
        case .drink: [.body, .dryness, .drinkAcidity]
        }
    }
}

// MARK: - 축

/// 맛 축 하나. rawValue 가 저장 키라 바꾸지 않는다.
enum TasteAxis: String, CaseIterable, Identifiable {
    // 기본 — 모든 방문
    case depth, kick
    // 고기
    case doneness, fat, meatiness
    // 생선
    case aging, wasabi, riceSeasoning
    // 면
    case noodleBite, broth
    // 디저트 · 커피
    case sweetness, heaviness, acidity
    // 술
    case body, dryness, drinkAcidity

    var id: String { rawValue }

    /// 모든 방문에 묻는 두 축. 맛 지도의 가로(진하기) · 세로(자극)다.
    static let basic: [TasteAxis] = [.depth, .kick]

    var title: String {
        switch self {
        case .depth: String(localized: "진하기", comment: "Taste axis title")
        case .kick: String(localized: "자극", comment: "Taste axis title: spicy, salty, punchy")
        case .doneness: String(localized: "굽기", comment: "Taste axis title: meat doneness")
        case .fat: String(localized: "기름기", comment: "Taste axis title")
        case .meatiness: String(localized: "육향", comment: "Taste axis title: meaty aroma")
        case .aging: String(localized: "숙성", comment: "Taste axis title: fish aging")
        case .wasabi: String(localized: "와사비", comment: "Taste axis title")
        case .riceSeasoning: String(localized: "샤리 간", comment: "Taste axis title: seasoning of sushi rice")
        case .noodleBite: String(localized: "면", comment: "Taste axis title: noodle texture")
        case .broth: String(localized: "국물", comment: "Taste axis title")
        case .sweetness: String(localized: "단맛", comment: "Taste axis title")
        case .heaviness: String(localized: "식감", comment: "Taste axis title: dessert texture")
        case .acidity: String(localized: "산미", comment: "Taste axis title: coffee or dessert acidity")
        case .body: String(localized: "바디", comment: "Taste axis title: body of a drink")
        case .dryness: String(localized: "당도", comment: "Taste axis title: dry or sweet drink")
        case .drinkAcidity: String(localized: "산도", comment: "Taste axis title: acidity of a drink")
        }
    }

    /// 1 쪽 끝.
    var low: String {
        switch self {
        case .depth: String(localized: "담백", comment: "Taste axis low end: light, clean")
        case .kick: String(localized: "순함", comment: "Taste axis low end: mild")
        case .doneness: String(localized: "레어", comment: "Taste axis low end")
        case .fat: String(localized: "담백", comment: "Taste axis low end: light, clean")
        case .meatiness: String(localized: "은은함", comment: "Taste axis low end: subtle")
        case .aging: String(localized: "활어", comment: "Taste axis low end: freshly killed fish")
        case .wasabi: String(localized: "약하게", comment: "Taste axis low end")
        case .riceSeasoning: String(localized: "순하게", comment: "Taste axis low end: lightly seasoned")
        case .noodleBite: String(localized: "부드러움", comment: "Taste axis low end: soft noodles")
        case .broth: String(localized: "맑음", comment: "Taste axis low end: clear broth")
        case .sweetness: String(localized: "은은함", comment: "Taste axis low end: subtle")
        case .heaviness: String(localized: "가벼움", comment: "Taste axis low end: light texture")
        case .acidity, .drinkAcidity: String(localized: "낮음", comment: "Taste axis low end")
        case .body: String(localized: "가벼움", comment: "Taste axis low end: light texture")
        case .dryness: String(localized: "드라이", comment: "Taste axis low end: dry wine")
        }
    }

    /// 5 쪽 끝.
    var high: String {
        switch self {
        case .depth: String(localized: "진함", comment: "Taste axis high end: rich, intense")
        case .kick: String(localized: "자극적", comment: "Taste axis high end: spicy, salty, punchy")
        case .doneness: String(localized: "웰던", comment: "Taste axis high end")
        case .fat: String(localized: "기름짐", comment: "Taste axis high end: fatty")
        case .meatiness: String(localized: "진함", comment: "Taste axis high end: rich, intense")
        case .aging: String(localized: "숙성", comment: "Taste axis high end: aged fish")
        case .wasabi: String(localized: "세게", comment: "Taste axis high end")
        case .riceSeasoning: String(localized: "새콤짭짤", comment: "Taste axis high end: strongly seasoned sushi rice")
        case .noodleBite: String(localized: "쫄깃함", comment: "Taste axis high end: chewy noodles")
        case .broth: String(localized: "진함", comment: "Taste axis high end: rich, intense")
        case .sweetness: String(localized: "진함", comment: "Taste axis high end: rich, intense")
        case .heaviness: String(localized: "꾸덕함", comment: "Taste axis high end: dense, rich texture")
        case .acidity, .drinkAcidity: String(localized: "높음", comment: "Taste axis high end")
        case .body: String(localized: "묵직함", comment: "Taste axis high end: full-bodied")
        case .dryness: String(localized: "스위트", comment: "Taste axis high end: sweet wine")
        }
    }

}

// MARK: - 축의 공통 꼴

/// 양 끝이 있는 1~5 축 하나 — 앱이 정한 축(`TasteAxis`)과 내가 만든 축(`CustomTasteAxis`)이 같이 따른다.
/// 적고 보여 주는 화면(TasteViews.swift)은 이 꼴만 읽는다.
protocol TasteScale {
    var title: String { get }
    /// 1 쪽 끝.
    var low: String { get }
    /// 5 쪽 끝.
    var high: String { get }
}

extension TasteScale {
    /// 값을 한 마디로 — "레어 쪽", "가운데", "웰던 쪽".
    func describe(_ value: Double) -> String {
        if value < 2.5 { return String(localized: "\(low) 쪽", comment: "Taste axis reading, e.g. 'Rare side'") }
        if value > 3.5 { return String(localized: "\(high) 쪽", comment: "Taste axis reading, e.g. 'Well-done side'") }
        return String(localized: "가운데", comment: "Taste axis reading: middle")
    }
}

extension TasteAxis: TasteScale {}

// MARK: - 내가 만든 맛 항목

/// 사용자가 직접 만든 맛 축 — "얼얼함: 약하게 ↔ 세게" 처럼. 계열 축만으로는 너무 넓다는 요청에서 나왔다.
/// 모든 방문에 묻거나, 한 음식 종류의 식당에서만 묻는다. 방문에는 `custom.<id>` 키로 같은 `tasteData` 에 담긴다.
struct CustomTasteAxis: Codable, Identifiable, Hashable, TasteScale {
    static let keyPrefix = "custom."

    let id: UUID
    var title: String
    var low: String
    var high: String
    /// 이 음식 종류의 식당에서만 묻는다. nil 이면 모든 방문.
    var categoryID: UUID?
    /// 템플릿에서 가져왔으면 그 항목 id (→ `TasteTemplate.Item`). 이미 가져왔는지 알려고 둔다. 고쳐도 남는다.
    var templateItemID: String?

    var key: String { Self.keyPrefix + id.uuidString }

    func applies(to category: FoodCategory) -> Bool {
        categoryID == nil || categoryID == category.id
    }

    /// 어디에 묻는지 한 마디 — "모든 방문" 또는 "🌶️ 마라탕".
    var scopeName: String {
        guard let categoryID else { return String(localized: "모든 방문", comment: "Custom taste item scope: every visit") }
        return FoodCategoryRepository.shared.findCategory(by: categoryID)?.displayName
            ?? String(localized: "지운 음식 종류", comment: "Custom taste item scope: the food type was deleted")
    }
}

/// 내가 만든 맛 항목 목록. 직접 만든 음식 종류처럼 기기에 두고, iCloud 백업에 함께 담는다.
class CustomTasteRepository: ObservableObject {
    static let shared = CustomTasteRepository()

    @Published private(set) var axes: [CustomTasteAxis] = []

    private let storageKey = "customTasteAxes"

    private init() { load() }

    /// 이 종류의 식당에서 묻는 항목 — 모든 방문용 먼저, 만든 순서대로.
    func axes(for category: FoodCategory) -> [CustomTasteAxis] {
        axes.filter { $0.categoryID == nil } + axes.filter { $0.categoryID != nil && $0.applies(to: category) }
    }

    func find(_ id: UUID) -> CustomTasteAxis? {
        axes.first { $0.id == id }
    }

    @discardableResult
    func add(title: String, low: String, high: String, categoryID: UUID?, templateItemID: String? = nil) -> CustomTasteAxis {
        let axis = CustomTasteAxis(id: UUID(),
                                   title: title.trimmingCharacters(in: .whitespacesAndNewlines),
                                   low: low.trimmingCharacters(in: .whitespacesAndNewlines),
                                   high: high.trimmingCharacters(in: .whitespacesAndNewlines),
                                   categoryID: categoryID,
                                   templateItemID: templateItemID)
        axes.append(axis)
        save()
        return axis
    }

    /// 이름 · 양 끝 · 묻는 곳을 고친다. id 가 그대로라 방문에 적어 둔 값도 그대로 따라온다.
    func update(_ axis: CustomTasteAxis) {
        guard let index = axes.firstIndex(where: { $0.id == axis.id }) else { return }
        var fixed = axis
        fixed.title = axis.title.trimmingCharacters(in: .whitespacesAndNewlines)
        fixed.low = axis.low.trimmingCharacters(in: .whitespacesAndNewlines)
        fixed.high = axis.high.trimmingCharacters(in: .whitespacesAndNewlines)
        axes[index] = fixed
        save()
    }

    func move(from source: IndexSet, to destination: Int) {
        axes.move(fromOffsets: source, toOffset: destination)
        save()
    }

    /// 템플릿 항목을 이미 가져왔나.
    func hasAdded(_ item: TasteTemplate.Item) -> Bool {
        axes.contains { $0.templateItemID == item.id }
    }

    /// 템플릿 항목을 내 항목으로 복사한다 — 지금 언어의 말로 담기고, 그다음부터는 내 것이라 마음대로 고친다.
    func add(_ item: TasteTemplate.Item, from template: TasteTemplate) {
        guard !hasAdded(item) else { return }
        add(title: item.title, low: item.low, high: item.high, categoryID: template.category?.id, templateItemID: item.id)
    }

    /// 항목만 지운다. 방문에 적어 둔 값은 남지만 보이지 않는다 (같은 항목을 백업에서 되살리면 다시 보인다).
    func delete(id: UUID) {
        axes.removeAll { $0.id == id }
        save()
    }

    /// iCloud 백업에서 되살린 항목을 더한다. 이미 있는 것(같은 id)은 그대로 둔다.
    func merge(_ restored: [CustomTasteAxis]) {
        let known = Set(axes.map(\.id))
        let added = restored.filter { !known.contains($0.id) }
        guard !added.isEmpty else { return }
        axes.append(contentsOf: added)
        save()
    }

    private func save() {
        if let encoded = try? JSONEncoder().encode(axes) {
            UserDefaults.standard.set(encoded, forKey: storageKey)
        }
    }

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: storageKey) else { return }
        guard let decoded = try? JSONDecoder().decode([CustomTasteAxis].self, from: data) else {
            // 못 읽은 원본을 옆에 남긴다 — 다음 저장이 덮어써도 되찾을 수 있게
            UserDefaults.standard.set(data, forKey: storageKey + ".unreadable")
            return
        }
        axes = decoded
    }
}

// MARK: - 미리 만든 맛 항목 (템플릿)

/// 미리 만든 맛 항목 묶음. 골라서 내 항목으로 가져오고, 가져온 다음에는 이름 · 양 끝 · 묻는 곳을 마음대로 고친다.
/// 계열 축(앱이 늘 묻는 것)이 바탕이고, 템플릿은 더 구체적으로 적고 싶은 사람을 위한 꾸러미다.
struct TasteTemplate: Identifiable {
    struct Item: Identifiable {
        /// 저장 키 — "mala.numbing". 바꾸지 않는다 (가져왔는지를 이것으로 안다).
        let id: String
        let title: String
        let low: String
        let high: String
    }

    let id: String
    let emoji: String
    let title: String
    /// 가져오면 이 기본 종류의 식당에서만 묻는다. nil 이면 모든 방문.
    let categoryName: String?
    let items: [Item]

    var category: FoodCategory? {
        categoryName.flatMap { name in FoodCategoryRepository.builtInCategories.first { $0.name == name } }
    }

    /// 이 종류의 식당에 맞는 템플릿 먼저 — 기록하던 식당에서 열었을 때 바로 고르게.
    static func sorted(for category: FoodCategory?) -> [TasteTemplate] {
        guard let category else { return all }
        return all.filter { $0.category == category } + all.filter { $0.category != category }
    }

    /// 말은 부를 때마다 지금 언어로 읽는다.
    static var all: [TasteTemplate] {
        [
            TasteTemplate(id: "mala", emoji: "🌶️", title: String(localized: "마라 · 훠궈", comment: "Taste template name"), categoryName: "훠궈", items: [
                .init(id: "mala.numbing", title: String(localized: "얼얼함", comment: "Taste template item title"),
                      low: String(localized: "약하게", comment: "Taste template item low end"), high: String(localized: "세게", comment: "Taste template item high end")),
                .init(id: "mala.spicy", title: String(localized: "매운맛", comment: "Taste template item title"),
                      low: String(localized: "순하게", comment: "Taste template item low end"), high: String(localized: "맵게", comment: "Taste template item high end")),
                .init(id: "mala.oil", title: String(localized: "국물 기름", comment: "Taste template item title"),
                      low: String(localized: "맑게", comment: "Taste template item low end"), high: String(localized: "기름지게", comment: "Taste template item high end")),
            ]),
            TasteTemplate(id: "bbq", emoji: "🍖", title: String(localized: "바비큐 · 구이", comment: "Taste template name"), categoryName: "바비큐", items: [
                .init(id: "bbq.smoke", title: String(localized: "불향", comment: "Taste template item title"),
                      low: String(localized: "은은함", comment: "Taste template item low end"), high: String(localized: "진함", comment: "Taste template item high end")),
                .init(id: "bbq.marinade", title: String(localized: "양념", comment: "Taste template item title"),
                      low: String(localized: "소금구이", comment: "Taste template item low end"), high: String(localized: "양념 진하게", comment: "Taste template item high end")),
                .init(id: "bbq.juicy", title: String(localized: "육즙", comment: "Taste template item title"),
                      low: String(localized: "퍽퍽함", comment: "Taste template item low end"), high: String(localized: "촉촉함", comment: "Taste template item high end")),
            ]),
            TasteTemplate(id: "omakase", emoji: "🍣", title: String(localized: "스시 오마카세", comment: "Taste template name"), categoryName: "초밥", items: [
                .init(id: "omakase.neta", title: String(localized: "네타 두께", comment: "Taste template item title"),
                      low: String(localized: "얇게", comment: "Taste template item low end"), high: String(localized: "두툼하게", comment: "Taste template item high end")),
                .init(id: "omakase.shariTemp", title: String(localized: "샤리 온도", comment: "Taste template item title"),
                      low: String(localized: "차갑게", comment: "Taste template item low end"), high: String(localized: "따뜻하게", comment: "Taste template item high end")),
                .init(id: "omakase.shariSize", title: String(localized: "샤리 크기", comment: "Taste template item title"),
                      low: String(localized: "작게", comment: "Taste template item low end"), high: String(localized: "크게", comment: "Taste template item high end")),
            ]),
            TasteTemplate(id: "ramen", emoji: "🍜", title: String(localized: "라멘 취향", comment: "Taste template name"), categoryName: "라멘", items: [
                .init(id: "ramen.thickness", title: String(localized: "면 굵기", comment: "Taste template item title"),
                      low: String(localized: "가늘게", comment: "Taste template item low end"), high: String(localized: "굵게", comment: "Taste template item high end")),
                .init(id: "ramen.salt", title: String(localized: "짠맛", comment: "Taste template item title"),
                      low: String(localized: "싱겁게", comment: "Taste template item low end"), high: String(localized: "짜게", comment: "Taste template item high end")),
                .init(id: "ramen.oil", title: String(localized: "기름", comment: "Taste template item title"),
                      low: String(localized: "적게", comment: "Taste template item low end"), high: String(localized: "많이", comment: "Taste template item high end")),
            ]),
            TasteTemplate(id: "fried", emoji: "🍗", title: String(localized: "치킨 · 튀김", comment: "Taste template name"), categoryName: "치킨", items: [
                .init(id: "fried.batter", title: String(localized: "튀김옷", comment: "Taste template item title"),
                      low: String(localized: "얇게", comment: "Taste template item low end"), high: String(localized: "두껍게", comment: "Taste template item high end")),
                .init(id: "fried.crisp", title: String(localized: "바삭함", comment: "Taste template item title"),
                      low: String(localized: "부드러움", comment: "Taste template item low end"), high: String(localized: "바삭함", comment: "Taste template item high end")),
                .init(id: "fried.brine", title: String(localized: "밑간", comment: "Taste template item title"),
                      low: String(localized: "싱겁게", comment: "Taste template item low end"), high: String(localized: "짭짤하게", comment: "Taste template item high end")),
            ]),
            TasteTemplate(id: "pizza", emoji: "🍕", title: String(localized: "피자", comment: "Taste template name"), categoryName: "피자", items: [
                .init(id: "pizza.dough", title: String(localized: "도우", comment: "Taste template item title"),
                      low: String(localized: "얇게", comment: "Taste template item low end"), high: String(localized: "두툼하게", comment: "Taste template item high end")),
                .init(id: "pizza.cheese", title: String(localized: "치즈 양", comment: "Taste template item title"),
                      low: String(localized: "적게", comment: "Taste template item low end"), high: String(localized: "많이", comment: "Taste template item high end")),
                .init(id: "pizza.crust", title: String(localized: "크러스트", comment: "Taste template item title"),
                      low: String(localized: "부드러움", comment: "Taste template item low end"), high: String(localized: "바삭함", comment: "Taste template item high end")),
            ]),
            TasteTemplate(id: "burger", emoji: "🍔", title: String(localized: "버거", comment: "Taste template name"), categoryName: "버거", items: [
                .init(id: "burger.patty", title: String(localized: "패티 두께", comment: "Taste template item title"),
                      low: String(localized: "얇게", comment: "Taste template item low end"), high: String(localized: "두툼하게", comment: "Taste template item high end")),
                .init(id: "burger.bun", title: String(localized: "번", comment: "Taste template item title"),
                      low: String(localized: "부드러움", comment: "Taste template item low end"), high: String(localized: "쫄깃함", comment: "Taste template item high end")),
                .init(id: "burger.sauce", title: String(localized: "소스", comment: "Taste template item title"),
                      low: String(localized: "적게", comment: "Taste template item low end"), high: String(localized: "많이", comment: "Taste template item high end")),
            ]),
            TasteTemplate(id: "coffee", emoji: "☕", title: String(localized: "커피 원두", comment: "Taste template name"), categoryName: "커피", items: [
                .init(id: "coffee.roast", title: String(localized: "로스팅", comment: "Taste template item title"),
                      low: String(localized: "약배전", comment: "Taste template item low end"), high: String(localized: "강배전", comment: "Taste template item high end")),
                .init(id: "coffee.bitter", title: String(localized: "쓴맛", comment: "Taste template item title"),
                      low: String(localized: "약하게", comment: "Taste template item low end"), high: String(localized: "강하게", comment: "Taste template item high end")),
                .init(id: "coffee.aroma", title: String(localized: "향", comment: "Taste template item title"),
                      low: String(localized: "은은함", comment: "Taste template item low end"), high: String(localized: "풍부함", comment: "Taste template item high end")),
            ]),
            TasteTemplate(id: "bread", emoji: "🥐", title: String(localized: "빵", comment: "Taste template name"), categoryName: "베이커리", items: [
                .init(id: "bread.crust", title: String(localized: "겉", comment: "Taste template item title"),
                      low: String(localized: "부드러움", comment: "Taste template item low end"), high: String(localized: "바삭함", comment: "Taste template item high end")),
                .init(id: "bread.crumb", title: String(localized: "속", comment: "Taste template item title"),
                      low: String(localized: "쫄깃함", comment: "Taste template item low end"), high: String(localized: "폭신함", comment: "Taste template item high end")),
                .init(id: "bread.butter", title: String(localized: "버터 향", comment: "Taste template item title"),
                      low: String(localized: "은은함", comment: "Taste template item low end"), high: String(localized: "진함", comment: "Taste template item high end")),
            ]),
            TasteTemplate(id: "tea", emoji: "🧋", title: String(localized: "차 · 음료", comment: "Taste template name"), categoryName: "차 · 음료", items: [
                .init(id: "tea.sugar", title: String(localized: "당도", comment: "Taste template item title"),
                      low: String(localized: "무가당", comment: "Taste template item low end"), high: String(localized: "달게", comment: "Taste template item high end")),
                .init(id: "tea.strength", title: String(localized: "차 맛", comment: "Taste template item title"),
                      low: String(localized: "연하게", comment: "Taste template item low end"), high: String(localized: "진하게", comment: "Taste template item high end")),
                .init(id: "tea.ice", title: String(localized: "얼음", comment: "Taste template item title"),
                      low: String(localized: "적게", comment: "Taste template item low end"), high: String(localized: "많이", comment: "Taste template item high end")),
            ]),
            TasteTemplate(id: "beer", emoji: "🍺", title: String(localized: "맥주 · 술", comment: "Taste template name"), categoryName: "술집", items: [
                .init(id: "beer.carbonation", title: String(localized: "탄산", comment: "Taste template item title"),
                      low: String(localized: "약하게", comment: "Taste template item low end"), high: String(localized: "강하게", comment: "Taste template item high end")),
                .init(id: "beer.bitter", title: String(localized: "쓴맛", comment: "Taste template item title"),
                      low: String(localized: "약하게", comment: "Taste template item low end"), high: String(localized: "강하게", comment: "Taste template item high end")),
                .init(id: "beer.strength", title: String(localized: "도수 느낌", comment: "Taste template item title"),
                      low: String(localized: "가볍게", comment: "Taste template item low end"), high: String(localized: "세게", comment: "Taste template item high end")),
            ]),
            TasteTemplate(id: "curry", emoji: "🍛", title: String(localized: "카레 · 향신료", comment: "Taste template name"), categoryName: "카레", items: [
                .init(id: "curry.spice", title: String(localized: "향신료", comment: "Taste template item title"),
                      low: String(localized: "은은함", comment: "Taste template item low end"), high: String(localized: "강렬함", comment: "Taste template item high end")),
                .init(id: "curry.spicy", title: String(localized: "매운맛", comment: "Taste template item title"),
                      low: String(localized: "순하게", comment: "Taste template item low end"), high: String(localized: "맵게", comment: "Taste template item high end")),
                .init(id: "curry.thick", title: String(localized: "걸쭉함", comment: "Taste template item title"),
                      low: String(localized: "묽게", comment: "Taste template item low end"), high: String(localized: "걸쭉하게", comment: "Taste template item high end")),
            ]),
            TasteTemplate(id: "korean", emoji: "🍚", title: String(localized: "한식 손맛", comment: "Taste template name"), categoryName: "한식", items: [
                .init(id: "korean.salt", title: String(localized: "간", comment: "Taste template item title"),
                      low: String(localized: "싱겁게", comment: "Taste template item low end"), high: String(localized: "짜게", comment: "Taste template item high end")),
                .init(id: "korean.sweet", title: String(localized: "단맛", comment: "Taste template item title"),
                      low: String(localized: "덜 달게", comment: "Taste template item low end"), high: String(localized: "달게", comment: "Taste template item high end")),
                .init(id: "korean.garlic", title: String(localized: "마늘", comment: "Taste template item title"),
                      low: String(localized: "약하게", comment: "Taste template item low end"), high: String(localized: "강하게", comment: "Taste template item high end")),
            ]),
            TasteTemplate(id: "everyday", emoji: "🍽️", title: String(localized: "모든 음식", comment: "Taste template name"), categoryName: nil, items: [
                .init(id: "everyday.portion", title: String(localized: "양", comment: "Taste template item title"),
                      low: String(localized: "적게", comment: "Taste template item low end"), high: String(localized: "푸짐하게", comment: "Taste template item high end")),
                .init(id: "everyday.temperature", title: String(localized: "온도", comment: "Taste template item title"),
                      low: String(localized: "미지근함", comment: "Taste template item low end"), high: String(localized: "뜨거움", comment: "Taste template item high end")),
                .init(id: "everyday.salt", title: String(localized: "짠맛", comment: "Taste template item title"),
                      low: String(localized: "싱겁게", comment: "Taste template item low end"), high: String(localized: "짜게", comment: "Taste template item high end")),
            ]),
        ]
    }
}

// MARK: - 방문에 적는 맛

extension Visit {
    /// 저장된 그대로 — 앱 축(`depth` …)과 내가 만든 항목(`custom.<id>`)이 한 칸에 있다. 백업이 이것을 통째로 옮긴다.
    var allTasteEntries: [String: Int] {
        get {
            guard let tasteData, let raw = try? JSONDecoder().decode([String: Int].self, from: tasteData) else { return [:] }
            return raw
        }
        set { tasteData = try? JSONEncoder().encode(newValue) }
    }

    /// 적은 맛 (축 → 1~5). 적지 않은 축은 들어 있지 않다. 바꿔도 내가 만든 항목의 값은 그대로 둔다.
    var tastes: [TasteAxis: Int] {
        get {
            Dictionary(uniqueKeysWithValues: allTasteEntries.compactMap { key, value in TasteAxis(rawValue: key).map { ($0, value) } })
        }
        set {
            var raw = allTasteEntries.filter { TasteAxis(rawValue: $0.key) == nil }
            for (axis, value) in newValue { raw[axis.rawValue] = value }
            allTasteEntries = raw
        }
    }

    /// 내가 만든 항목에 적은 맛 (항목 id → 1~5). 바꿔도 앱 축의 값은 그대로 둔다.
    var customTastes: [UUID: Int] {
        get {
            Dictionary(allTasteEntries.compactMap { key, value -> (UUID, Int)? in
                guard key.hasPrefix(CustomTasteAxis.keyPrefix),
                      let id = UUID(uuidString: String(key.dropFirst(CustomTasteAxis.keyPrefix.count))) else { return nil }
                return (id, value)
            }, uniquingKeysWith: { first, _ in first })
        }
        set {
            var raw = allTasteEntries.filter { !$0.key.hasPrefix(CustomTasteAxis.keyPrefix) }
            for (id, value) in newValue { raw[CustomTasteAxis.keyPrefix + id.uuidString] = value }
            allTasteEntries = raw
        }
    }

    /// 지금 남아 있는 내가 만든 항목 중 이 방문에 적은 것, 만든 순서대로.
    var notedCustomTasteAxes: [CustomTasteAxis] {
        let noted = customTastes
        return CustomTasteRepository.shared.axes.filter { noted[$0.id] != nil }
    }

    subscript(axis: TasteAxis) -> Int? {
        get { tastes[axis] }
        set { var all = tastes; all[axis] = newValue; tastes = all }
    }

    var hasTasteNote: Bool { !tastes.isEmpty || !notedCustomTasteAxes.isEmpty }

    /// 별을 많이 준 방문일수록 취향을 더 크게 끌어당긴다. 별을 안 줬으면 가운데(3)로 센다.
    var tasteWeight: Double { Double(rating > 0 ? rating : 3) }
}

// MARK: - 식당 · 여러 방문

extension Restaurant {
    var tasteFamily: TasteFamily { foodCategory.tasteFamily }

    /// 이 집에서 적은 맛의 평균. 적은 방문이 없으면 nil.
    func tasteAverage(_ axis: TasteAxis) -> Double? {
        let values = (visits ?? []).compactMap { $0[axis] }
        guard !values.isEmpty else { return nil }
        return Double(values.reduce(0, +)) / Double(values.count)
    }

    /// 이 집에서 내가 만든 항목에 적은 값의 평균.
    func customTasteAverage(_ id: UUID) -> Double? {
        let values = (visits ?? []).compactMap { $0.customTastes[id] }
        guard !values.isEmpty else { return nil }
        return Double(values.reduce(0, +)) / Double(values.count)
    }

    /// 이 집에서 한 번이라도 적은, 지금 남아 있는 내가 만든 항목.
    var notedCustomTasteAxes: [CustomTasteAxis] {
        let noted = Set((visits ?? []).flatMap { $0.customTastes.keys })
        return CustomTasteRepository.shared.axes.filter { noted.contains($0.id) }
    }

    /// 이 집에서 한 번이라도 적은 축 — 기본 먼저, 그다음 계열 순서.
    var notedTasteAxes: [TasteAxis] {
        let noted = Set((visits ?? []).flatMap { $0.tastes.keys })
        return TasteAxis.allCases.filter(noted.contains)
    }
}

// MARK: - 옛 맛 평가 옮기기

extension Visit {
    /// 옛 평가 칸(0~10)에서 뜻이 같은 것만 새 축(1~5)으로 옮긴다. 한 번만 옮긴다(`tasteData` 가 생기면 끝).
    /// 옛 화면은 손대지 않은 칸도 5(가운데)로 저장했다 — 그 묶음이 모두 가운데면 고르지 않은 것으로 보고 옮기지 않는다.
    func migrateLegacyTaste() {
        guard tasteData == nil else { return }
        var moved: [TasteAxis: Int] = [:]
        func take(_ pairs: [(Double?, TasteAxis)], group: [Double?]) {
            let touched = group.contains { $0 != nil && $0 != 5 }
            guard touched else { return }
            // 유한한 값만 — NaN · 무한대를 Int 로 바꾸면 그 자리에서 죽는다 (옛 백업 · 동기화로 들어온 값).
            for case let (value?, axis) in pairs where value.isFinite {
                moved[axis] = min(max(Int((min(max(value, 0), 10) / 2.5).rounded()) + 1, 1), 5)
            }
        }
        take([(boldness, .depth), (spicy, .kick)],
             group: [spicy, boldness, sweetness, saltiness, richness, naturalTaste])
        take([(steakDoneness, .doneness), (steakMarbling, .fat), (steakFlavor, .meatiness)],
             group: [steakDoneness, steakJuiciness, steakTenderness, steakSeasoning, steakFlavor, steakMarbling])
        take([(sushiWasabi, .wasabi)],
             group: [sushiShari, sushiNeta, sushiWasabi, sushiBalance, sushiGrip, sushiTemperature])
        take([(ramenNoodle, .noodleBite), (ramenBroth, .broth)],
             group: [ramenBroth, ramenNoodle, ramenChashu, ramenTopping, ramenTemperature, ramenBalance])
        take([(wineBody, .body), (wineAcidity, .drinkAcidity)],
             group: [wineBody, wineTannin, wineAcidity, wineAroma, wineFinish, wineBalance])
        take([(coffeeAcidity, .acidity), (coffeeBody, .heaviness), (coffeeSweetness, .sweetness)],
             group: [coffeeAcidity, coffeeBody, coffeeFlavor, coffeeAftertaste, coffeeSweetness, coffeeBalance])
        tastes = moved
    }
}

enum TasteMigration {
    /// 앱을 열 때와 백업을 되살린 뒤에 한 번씩. 이미 옮긴 방문은 건너뛴다.
    @MainActor
    static func run(_ context: ModelContext) {
        let pending = FetchDescriptor<Visit>(predicate: #Predicate { $0.tasteData == nil })
        guard let visits = try? context.fetch(pending), !visits.isEmpty else { return }
        visits.forEach { $0.migrateLegacyTaste() }
        try? context.save()
    }
}

// MARK: - 기록이 말하는 취향

/// 취향 탭이 그리는 것 — 묻지 않고 방문 기록에서 센다.
struct TasteReport {
    /// 맛 지도의 점 하나 = 기본 두 축을 적은 집 하나.
    struct Spot: Identifiable {
        let restaurant: Restaurant
        let depth: Double
        let kick: Double
        var id: PersistentIdentifier { restaurant.persistentModelID }
    }

    struct Favorite: Identifiable {
        let category: FoodCategory
        let days: Int
        let regulars: Int
        var id: UUID { category.id }
    }

    struct FamilyNote: Identifiable {
        let family: TasteFamily
        let visits: Int
        let axes: [(axis: TasteAxis, value: Double)]
        var id: String { family.rawValue }
    }

    /// 계열 취향을 말하려면 그 계열에서 이만큼은 적어야 한다.
    static let familyMinimum = 3
    /// 별과 같이 움직이는 기준을 말하려면 이만큼은 적어야 한다.
    static let criterionMinimum = 5

    let spots: [Spot]
    /// 기록의 나 — 별을 많이 준 방문일수록 더 끌어당긴 기본 두 축의 평균.
    let center: (depth: Double, kick: Double)?
    let favorites: [Favorite]
    /// 별점과 가장 같이 움직이는 미식 기준. 기록이 모자라거나 뚜렷하지 않으면 nil.
    let drivingCriterion: GourmetCriterion?
    let families: [FamilyNote]

    init(restaurants: [Restaurant]) {
        let visited = restaurants.filter { !$0.isWishlist }
        let visits = visited.flatMap { $0.visits ?? [] }

        spots = visited.compactMap { restaurant in
            guard let depth = restaurant.tasteAverage(.depth), let kick = restaurant.tasteAverage(.kick) else { return nil }
            return Spot(restaurant: restaurant, depth: depth, kick: kick)
        }

        let weighted = visits.filter { $0[.depth] != nil && $0[.kick] != nil }
        let total = weighted.map(\.tasteWeight).reduce(0, +)
        center = total > 0 ? (
            weighted.map { Double($0[.depth]!) * $0.tasteWeight }.reduce(0, +) / total,
            weighted.map { Double($0[.kick]!) * $0.tasteWeight }.reduce(0, +) / total
        ) : nil

        favorites = Dictionary(grouping: visited, by: \.foodCategory)
            .map { category, places in
                Favorite(category: category,
                         days: places.map(\.regular.days).reduce(0, +),
                         regulars: places.filter { $0.regular.level >= .regular }.count)
            }
            .filter { $0.days > 0 }
            .sorted { ($0.days, $0.regulars) > ($1.days, $1.regulars) }
            .prefix(3)
            .map { $0 }

        drivingCriterion = Self.criterion(movingWithStarsIn: visits)

        families = TasteFamily.allCases.filter { !$0.axes.isEmpty }.compactMap { family in
            let noted = visits.filter { visit in family.axes.contains { visit[$0] != nil } }
            guard noted.count >= Self.familyMinimum else { return nil }
            let axes = family.axes.compactMap { axis -> (axis: TasteAxis, value: Double)? in
                let pairs = noted.compactMap { visit in visit[axis].map { (Double($0), visit.tasteWeight) } }
                let weight = pairs.map(\.1).reduce(0, +)
                guard weight > 0 else { return nil }
                return (axis, pairs.map { $0.0 * $0.1 }.reduce(0, +) / weight)
            }
            return FamilyNote(family: family, visits: noted.count, axes: axes)
        }
    }

    /// 기준 점수와 별점의 상관이 가장 큰 기준. 0.3 을 넘어야 "같이 움직인다"고 말한다.
    private static func criterion(movingWithStarsIn visits: [Visit]) -> GourmetCriterion? {
        let scored = GourmetCriterion.allCases.compactMap { criterion -> (GourmetCriterion, Double)? in
            let pairs = visits.compactMap { visit -> (Double, Double)? in
                guard visit.rating > 0, let value = visit[criterion] else { return nil }
                return (Double(value), Double(visit.rating))
            }
            guard pairs.count >= criterionMinimum, let r = correlation(pairs) else { return nil }
            return (criterion, r)
        }
        guard let best = scored.max(by: { $0.1 < $1.1 }), best.1 > 0.3 else { return nil }
        return best.0
    }

    private static func correlation(_ pairs: [(Double, Double)]) -> Double? {
        let n = Double(pairs.count)
        let mx = pairs.map(\.0).reduce(0, +) / n, my = pairs.map(\.1).reduce(0, +) / n
        let sxy = pairs.map { ($0.0 - mx) * ($0.1 - my) }.reduce(0, +)
        let sxx = pairs.map { pow($0.0 - mx, 2) }.reduce(0, +), syy = pairs.map { pow($0.1 - my, 2) }.reduce(0, +)
        guard sxx > 0, syy > 0 else { return nil }
        return sxy / (sxx * syy).squareRoot()
    }
}

extension GourmetCriterion {
    /// "별을 많이 주는 집" 한 줄.
    var starSentence: String {
        switch self {
        case .ingredient: String(localized: "재료가 좋은 집에 별을 많이 줘요", comment: "Taste insight")
        case .technique: String(localized: "솜씨가 정확한 집에 별을 많이 줘요", comment: "Taste insight")
        case .harmony: String(localized: "맛이 잘 어울리는 집에 별을 많이 줘요", comment: "Taste insight")
        case .personality: String(localized: "그 집만의 맛이 있는 곳에 별을 많이 줘요", comment: "Taste insight")
        }
    }
}

// MARK: - 미식가 — 사람과 식당을 같은 말로

/// 미식가 한 사람을 세 면으로 그린다: **맛**(진하기 · 자극) · **계열**(즐겨 먹는 음식) · **보는 눈**(별을 많이 주는 미식 기준).
/// 나는 기록에서 세고(`init(report:selfPoint:)`), 유명 식당은 "이 집이 맞는 사람"을 자료에서 읽는다(`FamousPlace.gourmand`).
/// 꼴이 같아서 "나는 어떤 미식가인가" 와 "이 집은 어떤 미식가에게 맞나" 를 같은 문장으로 쓰고, 둘이 얼마나 가까운지 잰다.
struct Gourmand: Equatable {
    var taste: TastePoint?
    var families: Set<TasteFamily>
    var eye: GourmetCriterion?

    init(taste: TastePoint?, families: Set<TasteFamily>, eye: GourmetCriterion?) {
        self.taste = taste
        self.families = families.subtracting([.basic])
        self.eye = eye
    }

    /// 나의 미식 — 맛은 기록의 나(없으면 내가 찍은 점), 계열은 자주 간 종류 둘, 보는 눈은 별과 같이 움직이는 기준.
    init(report: TasteReport, selfPoint: TastePoint?) {
        let taste = report.center.map { TastePoint(depth: $0.depth, kick: $0.kick) } ?? selfPoint
        let families = report.favorites.map(\.category.tasteFamily).filter { $0 != .basic }.prefix(2)
        self.init(taste: taste, families: Set(families), eye: report.drivingCriterion)
    }

    var isEmpty: Bool { taste == nil && families.isEmpty && eye == nil }

    /// 한 줄 — "진하고 순한 맛 · 면 · 솜씨를 보는 눈". 아는 것만 잇는다.
    var line: String {
        var parts: [String] = []
        if let taste, let phrase = Self.phrase(taste) { parts.append(phrase) }
        parts += TasteFamily.allCases.filter(families.contains).map(\.title)
        if let eye { parts.append(eye.eyePhrase) }
        return parts.joined(separator: " · ")
    }

    /// 이 집이 나에게서 얼마나 먼가 — 작을수록 맞다.
    /// 맛 거리(두 축, 1~5)가 바탕이고, 보는 눈이 같으면 0.5, 즐겨 먹는 계열이면 0.3 당긴다. 맛을 모르면 가운데쯤(1.5)으로 친다.
    func distance(to place: Gourmand) -> Double {
        var d = 1.5
        if let taste, let other = place.taste { d = taste.distance(to: other) }
        if let eye, eye == place.eye { d -= 0.5 }
        if !families.isDisjoint(with: place.families) { d -= 0.3 }
        return d
    }

    /// 맛 지도의 자리를 말로 — 두 축 모두 가운데면 말하지 않는다.
    private static func phrase(_ p: TastePoint) -> String? {
        let depth = p.depth < 2.5 ? -1 : (p.depth > 3.5 ? 1 : 0)
        let kick = p.kick < 2.5 ? -1 : (p.kick > 3.5 ? 1 : 0)
        switch (depth, kick) {
        case (-1, -1): return String(localized: "담백하고 순한 맛", comment: "Gourmand: taste map position")
        case (-1, 0): return String(localized: "담백한 맛", comment: "Gourmand: taste map position")
        case (-1, 1): return String(localized: "담백하고 자극적인 맛", comment: "Gourmand: taste map position")
        case (0, -1): return String(localized: "순한 맛", comment: "Gourmand: taste map position")
        case (0, 1): return String(localized: "자극적인 맛", comment: "Gourmand: taste map position")
        case (1, -1): return String(localized: "진하고 순한 맛", comment: "Gourmand: taste map position")
        case (1, 0): return String(localized: "진한 맛", comment: "Gourmand: taste map position")
        case (1, 1): return String(localized: "진하고 자극적인 맛", comment: "Gourmand: taste map position")
        default: return nil
        }
    }
}

extension GourmetCriterion {
    /// 미식가의 '보는 눈' — 이 기준에 별을 많이 주는 사람.
    var eyePhrase: String {
        switch self {
        case .ingredient: String(localized: "재료를 보는 눈", comment: "Gourmand: judges by ingredients")
        case .technique: String(localized: "솜씨를 보는 눈", comment: "Gourmand: judges by cooking technique")
        case .harmony: String(localized: "어울림을 보는 눈", comment: "Gourmand: judges by harmony of flavours")
        case .personality: String(localized: "그 집만의 맛을 보는 눈", comment: "Gourmand: judges by a place's own character")
        }
    }
}
