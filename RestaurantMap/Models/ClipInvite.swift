//
//  ClipInvite.swift
//  인생 맛집 · RestaurantMapClip
//
//  친구에게 내 이름을 건 맛집 보내기 — 링크 하나로 앱 없이 지도에서 본다.
//  보내는 것은 웹 주소(webURL)다. 안드로이드 · PC 는 거기서 바로 보고, 아이폰은 단추 하나로 앱 클립 주소(url)로 넘어간다.
//  앱 클립 주소는 Apple 이 앱 클립마다 주는 기본 주소다. 앱이 깔려 있으면 앱이, 없으면 앱 클립이 열린다.
//  링크에는 목록 이름 · 종류(식당 · 카페 · 디저트) · 여섯 곳까지의 이름 · 음식 종류 · 평균 점수 · 좌표만 담는다.
//  사진 · 메모 · 방문 기록은 담지 않는다.
//

import Foundation

struct ClipInvite: Equatable, Identifiable {
    struct Place: Equatable, Identifiable {
        var name: String
        var category: String
        /// 평균 점수, 100점 만점 (반올림). 0 은 아직 매기지 않은 것.
        var score: Int
        var latitude: Double
        var longitude: Double

        var id: String { "\(name)|\(latitude)|\(longitude)" }

        /// '가볼 곳' 보관함에 넣을 모양 — 앱이 꺼내 식당으로 만든다 (→ ShareInboxReceiver).
        var shared: SharedPlace {
            SharedPlace(name: name, address: "", phone: "", category: category, categoryHints: [category],
                        latitude: latitude, longitude: longitude, link: "", fromFriend: true)
        }
    }

    /// "레오의 맛집" — 보낸 사람이 보던 제목 그대로. 없으면 nil.
    var title: String?
    /// `PlaceKind` 의 저장값(meal · cafe · dessert). 주소에 쓰는 이름이라 바꾸지 않는다.
    var kind: String
    var places: [Place]

    var id: String { url.absoluteString }

    static let kinds = ["meal", "cafe", "dessert"]
    static let maxPlaces = 6

    private static let base = "https://appclip.apple.com/id?p=com.Ysoup.restaurantmap.Clip"
    private static let web = "https://m1zz.github.io/RestaurantMap/friend/"
    private static let group = "group.com.Ysoup.restaurantmap"
    private static let handoffKey = "clipInvite"

    init(title: String?, kind: String, places: [Place]) {
        self.title = title.map { String($0.prefix(40)) }.flatMap { $0.isEmpty ? nil : $0 }
        self.kind = Self.kinds.contains(kind) ? kind : "meal"
        // 좌표가 없는 곳(0, 0)은 지도에 못 놓으니 뺀다.
        self.places = places.filter { $0.latitude != 0 || $0.longitude != 0 }.prefix(Self.maxPlaces).map {
            Place(name: String($0.name.prefix(30)), category: String($0.category.prefix(12)),
                  score: min(max($0.score, 0), 100), latitude: $0.latitude, longitude: $0.longitude)
        }
    }

    init?(url: URL?) {
        guard let url, url.host == "appclip.apple.com",
              let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems else { return nil }
        func value(_ name: String) -> String? { items.first { $0.name == name }?.value }
        let places = items.filter { $0.name == "s" }.prefix(Self.maxPlaces).compactMap { Self.place(from: $0.value) }
        guard !places.isEmpty else { return nil }
        let kind = value("k") ?? "meal"
        guard Self.kinds.contains(kind) else { return nil }
        self.kind = kind
        self.title = value("t").map(Self.oneLine).flatMap { $0.isEmpty || $0.count > 40 ? nil : $0 }
        self.places = places
    }

    /// 앱 클립 주소.
    var url: URL {
        var parts = URLComponents(string: Self.base)!
        parts.queryItems = (parts.queryItems ?? []) + items
        return parts.url!
    }

    /// 친구에게 보내는 주소 (→ scripts/friend.template.html). 맛집은 # 뒤에 두어 웹 서버로 보내지 않는다.
    /// 메신저가 주소 끝의 괄호 · 마침표를 잘라 내지 않게 글자와 숫자만 그대로 둔다.
    var webURL: URL {
        let text = items.map { "\($0.name)=\($0.value?.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? "")" }
        return URL(string: Self.web + "#" + text.joined(separator: "&"))!
    }

    private var items: [URLQueryItem] {
        var items: [URLQueryItem] = []
        if let title { items.append(URLQueryItem(name: "t", value: title)) }
        if kind != "meal" { items.append(URLQueryItem(name: "k", value: kind)) }
        for place in places {
            let text = [String(format: "%.4f", place.latitude), String(format: "%.4f", place.longitude),
                        String(place.score), place.category, place.name].joined(separator: ",")
            items.append(URLQueryItem(name: "s", value: text))
        }
        return items
    }

    /// "위도,경도,점수,음식 종류,이름" — 이름에는 쉼표가 들어가도 된다(마지막 칸).
    private static func place(from text: String?) -> Place? {
        guard let text, text.count <= 120 else { return nil }
        let parts = text.split(separator: ",", maxSplits: 4, omittingEmptySubsequences: false).map(String.init)
        guard parts.count == 5,
              let latitude = Double(parts[0]), (-90...90).contains(latitude),
              let longitude = Double(parts[1]), (-180...180).contains(longitude),
              latitude != 0 || longitude != 0,
              let score = Int(parts[2]), (0...100).contains(score) else { return nil }
        let category = oneLine(parts[3])
        let name = oneLine(parts[4])
        guard !name.isEmpty, name.count <= 30, category.count <= 12 else { return nil }
        return Place(name: name, category: category, score: score, latitude: latitude, longitude: longitude)
    }

    private static func oneLine(_ text: String) -> String {
        String(text.filter { !$0.isNewline && $0.unicodeScalars.first?.properties.generalCategory != .control })
            .trimmingCharacters(in: .whitespaces)
    }

    // MARK: 앱 클립 → 앱

    /// 앱 클립이 담아 둔다 — 앱을 받아 처음 열면 친구의 맛집이 그대로 뜬다.
    func keepForApp() {
        UserDefaults(suiteName: Self.group)?.set(url.absoluteString, forKey: Self.handoffKey)
    }

    /// 앱이 한 번 꺼내 간다.
    static func takeFromClip() -> ClipInvite? {
        guard let defaults = UserDefaults(suiteName: group), let text = defaults.string(forKey: handoffKey) else { return nil }
        defaults.removeObject(forKey: handoffKey)
        return ClipInvite(url: URL(string: text))
    }
}
