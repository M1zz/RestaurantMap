//
//  CompanionFilter.swift
//  인생 맛집
//
//  지도에서 "누구와 간 곳" 만 보기. 방문에 적은 함께한 사람(`Visit.companions`)으로 식당을 고른다.
//  저장하는 칸은 없다 — 방문 기록에서 그때그때 센다.
//

import Foundation

/// 지도에 남길 식당을 고르는 조건.
enum CompanionFilter: Hashable {
    /// 함께한 사람을 적지 않은 방문이 있는 집.
    case solo
    /// 이 사람과 간 적이 있는 집. 이름은 대소문자를 가리지 않는다.
    case with(String)
}

extension Restaurant {
    /// 지워지지 않은 방문.
    private var liveVisits: [Visit] { (visits ?? []).filter { !$0.isGone } }

    func matches(_ filter: CompanionFilter) -> Bool {
        switch filter {
        case .solo:
            return liveVisits.contains { Visit.cleanedCompanions($0.companions).isEmpty }
        case .with(let name):
            let key = name.lowercased()
            return liveVisits.contains { visit in
                Visit.cleanedCompanions(visit.companions).contains { $0.lowercased() == key }
            }
        }
    }

    /// 이 집에 함께 간 사람들. 최근 방문에 적은 이름부터.
    var companionNames: [String] {
        Visit.cleanedCompanions(liveVisits.sorted { $0.visitDate > $1.visitDate }.flatMap(\.companions))
    }
}

extension Array where Element == Restaurant {
    /// 고를 수 있는 이름. 여러 집을 함께 간 사람부터, 같으면 이름 순.
    var companionNames: [String] {
        var places: [String: (name: String, count: Int)] = [:]
        for restaurant in self where !restaurant.isGone {
            for name in restaurant.companionNames {
                places[name.lowercased(), default: (name, 0)].count += 1
            }
        }
        return places.values
            .sorted { $0.count != $1.count ? $0.count > $1.count : $0.name.localizedStandardCompare($1.name) == .orderedAscending }
            .map(\.name)
    }
}
