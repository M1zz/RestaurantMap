//
//  SamePlace.swift
//  인생 맛집
//
//  식당은 한 곳, 방문은 그 아래 여러 번, 메뉴판은 식당에 하나.
//
//  같은 집을 또 저장하면 식당이 아니라 방문이 는다(사용자 의견 "添加一样的餐厅不应出现两次", 2026-12-27).
//  "같은 집인가" 는 식당을 넣는 모든 길(직접 추가 · 지도 · 사진 · 구글 · 공유 · 후기)이 여기 한 곳에서 묻는다.
//  이미 둘로 저장된 집은 앱이 찾아서 합칠지 묻는다 (→ MergeViews.swift).
//

import CoreLocation
import Foundation
import SwiftData

extension String {
    /// 이름을 견줄 때 쓰는 꼴: 대소문자 · 전각 반각 · 빈칸 · 문장부호의 차이를 지운다.
    /// "粥饼故事（2期店）" 와 "粥饼故事 (2期店)" 은 같고, 지점 이름이 다르면 다르다.
    var nameKey: String {
        let folded = folding(options: [.caseInsensitive, .widthInsensitive], locale: nil)
        let key = folded.filter { !$0.isWhitespace && !$0.isPunctuation }
        return key.isEmpty ? folded.trimmingCharacters(in: .whitespacesAndNewlines) : key
    }
}

enum SamePlace {
    /// 묻지 않고 같은 집으로 볼 거리(m).
    static let certain: CLLocationDistance = 200
    /// 사람에게 물어볼 거리(m). 중국 본토는 지도 좌표와 기기 위치가 수백 m 어긋난다.
    static let likely: CLLocationDistance = 700

    /// 같은 집으로 보이는 묶음. 묶음의 첫째가 남길 식당이다. 따로 두기로 한 묶음은 뺀다.
    static func duplicates(in restaurants: [Restaurant], defaults: UserDefaults = .standard) -> [[Restaurant]] {
        let apart = Set(defaults.stringArray(forKey: apartKey) ?? [])
        let sameNames = Dictionary(grouping: restaurants.filter { !$0.isGone && !$0.name.nameKey.isEmpty }, by: \.name.nameKey)
        return sameNames.values.filter { $0.count > 1 }.flatMap { places in
            places.reduce(into: [[Restaurant]]()) { groups, place in
                if let index = groups.firstIndex(where: { $0.contains { $0.isSamePlace(as: place) } }) {
                    groups[index].append(place)
                } else {
                    groups.append([place])
                }
            }
        }
        .filter { $0.count > 1 && !apart.contains(fingerprint($0)) }
        .map { $0.sorted(by: keepsFirst) }
        .sorted { $0[0].name.localizedStandardCompare($1[0].name) == .orderedAscending }
    }

    /// 이 묶음은 서로 다른 집이다 — 다시 묻지 않는다.
    static func keepApart(_ group: [Restaurant], defaults: UserDefaults = .standard) {
        var apart = defaults.stringArray(forKey: apartKey) ?? []
        apart.append(fingerprint(group))
        defaults.set(apart, forKey: apartKey)
    }

    /// `others` 를 `keeper` 한 곳으로 합친다. 방문 · 사진 · 메뉴는 지우지 않고 옮긴다.
    @MainActor
    static func merge(_ others: [Restaurant], into keeper: Restaurant, in context: ModelContext) async throws {
        // 두 곳 다 후기를 올렸으면 하나만 남긴다 — 그대로 합치면 내릴 수 없는 후기가 남는다
        var hasReview = keeper.sharedReviewID?.isEmpty == false
        for other in others where other.sharedReviewID?.isEmpty == false {
            if hasReview { try await RegularReviews.shared.remove(for: other) }
            hasReview = true
        }
        // 서버를 다녀오는 사이 지워졌을 수 있다
        guard !keeper.isGone else { return }
        let others = others.filter { !$0.isGone && $0 !== keeper }

        // 다른 화면의 고침을 먼저 내려야, 실패했을 때 이번 것만 되돌린다
        try context.save()
        do {
            for other in others { keeper.absorb(other, in: context) }
            let spareMenus = keeper.foldMenus()
            // 옮긴 것을 먼저 저장하고 지운다 — 식당을 지우면 거기 달린 방문도 같이 지워진다
            try context.save()
            for menu in spareMenus { context.delete(menu) }
            for other in others { context.delete(other) }
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
        Task { await RegularReviews.shared.refreshSnapshot(for: keeper) }
    }

    private static let apartKey = "samePlace.keptApart"

    private static func fingerprint(_ group: [Restaurant]) -> String {
        group.map { "\($0.name.nameKey)|\(String(format: "%.4f,%.4f", $0.latitude, $0.longitude))" }.sorted().joined(separator: " ")
    }

    /// 남길 식당: 방문이 많은 집, 후기를 올린 집, 먼저 저장한 집. 어느 기기에서 합쳐도 같은 집이 남는다.
    private static func keepsFirst(_ a: Restaurant, _ b: Restaurant) -> Bool {
        if a.visitCount != b.visitCount { return a.visitCount > b.visitCount }
        let (aShared, bShared) = (a.sharedReviewID != nil, b.sharedReviewID != nil)
        if aShared != bShared { return aShared }
        return (a.visitDate, a.latitude, a.longitude) < (b.visitDate, b.latitude, b.longitude)
    }
}

extension Restaurant {
    /// 이름이 같고, 가깝거나 번지까지 같은 주소면 같은 집이다. 위치를 모르는 집은 주소가 어긋나지 않으면 같은 집으로 본다.
    func isSamePlace(name: String, address: String, coordinate: CLLocationCoordinate2D?,
                     within distance: CLLocationDistance = SamePlace.certain) -> Bool {
        guard !isGone, !name.nameKey.isEmpty, self.name.nameKey == name.nameKey else { return false }
        let (mine, theirs) = (self.address.nameKey, address.nameKey)
        // 도시 이름뿐인 주소는 다른 지점끼리도 같다 — 번지가 있을 때만 믿는다
        if mine == theirs, mine.contains(where: \.isNumber) { return true }
        guard let here = self.coordinate.location, let there = coordinate?.location else {
            return mine == theirs || mine.isEmpty || theirs.isEmpty
        }
        return here.distance(from: there) < distance
    }

    func isSamePlace(as other: Restaurant) -> Bool {
        isSamePlace(name: other.name, address: other.address, coordinate: other.coordinate, within: SamePlace.likely)
    }

    /// 다른 저장분의 기록을 이 식당으로 옮긴다. 이 식당에 적은 것이 먼저고, 빈칸만 채운다.
    fileprivate func absorb(_ other: Restaurant, in context: ModelContext) {
        recordUnwrittenVisit(in: context)
        other.recordUnwrittenVisit(in: context, unless: visits ?? [])
        for visit in other.visits ?? [] { visit.restaurant = self }
        for menu in other.menus ?? [] { menu.restaurant = self }

        if address.isEmpty { address = other.address }
        if phoneNumber.isEmpty { phoneNumber = other.phoneNumber }
        if sourceLink.isEmpty { sourceLink = other.sourceLink }
        if category.isEmpty {
            category = other.category
            categoryIcon = other.categoryIcon
        }
        // '일반' 은 고르지 않은 것과 같다
        if foodCategory.id == FoodCategoryRepository.builtInCategories[0].id { foodCategoryId = other.foodCategoryId }
        if coordinate.location == nil { (latitude, longitude) = (other.latitude, other.longitude) }
        if rating == 0 { rating = other.rating }
        notes = notes.adding(other.notes)
        regularWord = regularWord.adding(other.regularWord)
        visitDate = min(visitDate, other.visitDate)
        isAvoided = isAvoided || other.isAvoided
        isWishlist = isWishlist && other.isWishlist
        if sharedReviewID?.isEmpty != false {
            sharedReviewID = other.sharedReviewID
            other.sharedReviewID = nil
        }
    }

    /// 가본 곳인데 방문이 하나도 없는 옛 기록: 식당에만 적혀 있던 날짜와 별점을 방문으로 옮긴다.
    private func recordUnwrittenVisit(in context: ModelContext, unless written: [Visit] = []) {
        guard !isWishlist, !hasVisits,
              !written.contains(where: { Calendar.current.isDate($0.visitDate, inSameDayAs: visitDate) }) else { return }
        context.insert(Visit(restaurant: self, visitDate: visitDate, rating: rating))
    }
}

extension Sequence where Element == Restaurant {
    /// 이미 저장한 같은 집. 여럿이면 가장 가까운 집.
    func samePlace(name: String, address: String, coordinate: CLLocationCoordinate2D?,
                   within distance: CLLocationDistance = SamePlace.certain) -> Restaurant? {
        let matches = filter { $0.isSamePlace(name: name, address: address, coordinate: coordinate, within: distance) }
        guard matches.count > 1, let here = coordinate?.location else { return matches.first }
        return matches.min {
            ($0.coordinate.location?.distance(from: here) ?? .infinity) < ($1.coordinate.location?.distance(from: here) ?? .infinity)
        }
    }
}

// MARK: - 메뉴판

extension Restaurant {
    /// 이름이 같은 메뉴를 하나로 모으고, 글로만 적힌 방문을 메뉴판의 같은 메뉴에 잇는다.
    /// 비게 된 메뉴를 돌려준다 — 저장한 뒤에 지운다. 사진이 서로 다르면 둘 다 둔다.
    func foldMenus(keeping preferred: MenuItem? = nil) -> [MenuItem] {
        var board: [String: MenuItem] = [:]
        if let preferred { board[preferred.name.nameKey] = preferred }
        var spare: [MenuItem] = []
        let menus = (menus ?? []).filter { !$0.isDeleted }.sorted { $0.orderCount > $1.orderCount }
        for menu in menus where menu !== preferred {
            guard let kept = board[menu.name.nameKey] else { board[menu.name.nameKey] = menu; continue }
            if let a = kept.photoData, let b = menu.photoData, a != b { continue }
            for visit in menu.visits ?? [] { visit.menu = kept }
            kept.price = kept.price ?? menu.price
            kept.photoData = kept.photoData ?? menu.photoData
            kept.menuDescription = kept.menuDescription.adding(menu.menuDescription)
            kept.isSignature = kept.isSignature || menu.isSignature
            if kept.myRating == 0 { kept.myRating = menu.myRating }
            kept.wouldOrderAgain = kept.wouldOrderAgain ?? menu.wouldOrderAgain
            spare.append(menu)
        }
        for visit in visits ?? [] where visit.menu == nil && !visit.menuItem.isEmpty {
            visit.menu = board[visit.menuItem.nameKey]
        }
        return spare
    }

    /// 방문에 글로만 적혀 있고 메뉴판에는 없는 메뉴, 최근에 먹은 것부터.
    var eatenOffMenu: [String] {
        var seen = Set((menus ?? []).filter { !$0.isDeleted }.map(\.name.nameKey))
        return (visits ?? []).filter { !$0.isDeleted && $0.menu == nil }
            .sorted { $0.visitDate > $1.visitDate }
            .map { $0.menuItem.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty && seen.insert($0.nameKey).inserted }
    }

    /// 먹은 메뉴를 메뉴판에 올리고, 그 메뉴를 먹은 방문을 잇는다.
    func addEatenMenu(_ name: String, in context: ModelContext) {
        guard let menu = menu(named: name, in: context) else { return }
        for visit in visits ?? [] where visit.menu == nil && visit.menuItem.nameKey == name.nameKey { visit.menu = menu }
    }
}

private extension CLLocationCoordinate2D {
    /// 쓸 수 있는 자리면 그 위치. 0,0 은 위치를 모르는 집이다.
    var location: CLLocation? {
        isMappable && (latitude != 0 || longitude != 0) ? CLLocation(latitude: latitude, longitude: longitude) : nil
    }
}

private extension String {
    /// 뒤에 한 줄로 덧붙인다. 비었거나 이미 있는 글이면 그대로.
    func adding(_ other: String) -> String {
        if other.isEmpty || contains(other) { return self }
        return isEmpty ? other : self + "\n" + other
    }
}
