//
//  WishShelf.swift
//  인생 맛집 · 위젯과 앱이 함께 쓴다
//
//  '가볼 곳' 을 위젯에 건네는 작은 목록. 위젯은 저장소(SwiftData · iCloud)를 열지 않는다 (→ SharedPlace.swift 의 까닭).
//

import CoreLocation
import Foundation

/// 가볼 곳 하나. 위젯과 주말 점심 알림이 보여 줄 만큼만 담는다.
struct WishPlace: Codable, Equatable {
    var name: String
    var address: String
    var symbol: String
    var latitude: Double
    var longitude: Double

    func distance(from here: CLLocation) -> CLLocationDistance {
        here.distance(from: CLLocation(latitude: latitude, longitude: longitude))
    }

    /// 위젯을 누르면 여는 주소. 앱이 이름으로 식당을 찾아 연다.
    var url: URL? {
        var parts = URLComponents()
        parts.scheme = "com.ysoup.restaurantmap"
        parts.host = "place"
        parts.queryItems = [URLQueryItem(name: "name", value: name)]
        return parts.url
    }

    /// `url` 의 반대. 이 주소가 아니면 nil.
    static func name(in url: URL) -> String? {
        guard url.scheme?.lowercased() == "com.ysoup.restaurantmap", url.host == "place" else { return nil }
        return URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "name" }?.value
    }
}

/// 앱 그룹에 둔 목록. 앱이 적고 위젯이 읽는다. 나중에 담은 곳이 앞에 온다.
enum WishShelf {
    static let widgetKind = "WishWidget"
    private static let key = "wishShelf"
    private static var defaults: UserDefaults? { UserDefaults(suiteName: ShareInbox.appGroup) }

    static var places: [WishPlace] {
        get {
            guard let data = defaults?.data(forKey: key) else { return [] }
            return (try? JSONDecoder().decode([WishPlace].self, from: data)) ?? []
        }
        set { defaults?.set(try? JSONEncoder().encode(newValue), forKey: key) }
    }

    /// 지금 자리에서 가장 가까운 곳. 자리를 모르면 가장 나중에 담은 곳.
    static func pick(from places: [WishPlace], near here: CLLocation?) -> WishPlace? {
        guard let here else { return places.first }
        return places.min { $0.distance(from: here) < $1.distance(from: here) }
    }
}
