import Foundation
import MapKit
import CoreLocation

/// 영업시간 — 직접 모으지 않는다. Apple 지도의 장소 카드를 띄우고, 나라마다 그곳 사람들이 쓰는 지도 앱으로 넘긴다.
///
/// 사용자 의견(중국어, 2026-12-02): "营业时间 — 方便看时间". 전 세계 영업시간을 앱이 들고 있으려면 Google Places ·
/// 高德 같은 유료 API 와 서버가 든다. 그 대신 장소 카드(영업시간 · 지금 영업 중 · 전화)와 그 나라 지도 앱으로 덮는다.
enum PlaceHours {

    /// 저장한 식당을 Apple 지도의 장소와 잇는다. 이름으로 그 자리 둘레를 찾아 가장 가까운 곳 — 멀면 다른 가게다.
    ///
    /// 장소 ID 를 저장하지 않는 것은 일부러다. 칸을 더하면 iCloud 틀을 다시 배포해야 하고, 공유 · 가져오기 · 옛 백업으로
    /// 들어온 식당에는 어차피 ID 가 없다. 찾기는 Apple 이 무료로 하고, 상세 화면을 열 때 한 번이다.
    static func find(name: String, at coordinate: CLLocationCoordinate2D) async -> MKMapItem? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, coordinate.isMappable else { return nil }
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = trimmed
        request.region = MKCoordinateRegion(center: coordinate, latitudinalMeters: 600, longitudinalMeters: 600)
        request.resultTypes = .pointOfInterest
        guard let response = try? await MKLocalSearch(request: request).start() else { return nil }
        let here = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)
        let nearby = response.mapItems.compactMap { item -> (item: MKMapItem, distance: CLLocationDistance)? in
            let spot = item.placemark.coordinate
            guard spot.isMappable else { return nil }
            let distance = here.distance(from: CLLocation(latitude: spot.latitude, longitude: spot.longitude))
            return distance <= maxDistance ? (item, distance) : nil
        }
        // 이름이 맞는 곳을 먼저, 그다음 가까운 곳.
        let key = normalized(trimmed)
        return nearby.min { a, b in
            let aMatch = normalized(a.item.name ?? "").contains(key) || key.contains(normalized(a.item.name ?? "-"))
            let bMatch = normalized(b.item.name ?? "").contains(key) || key.contains(normalized(b.item.name ?? "-"))
            if aMatch != bMatch { return aMatch }
            return a.distance < b.distance
        }?.item
    }

    /// 이만큼보다 멀면 같은 가게로 보지 않는다(미터). 저장 좌표가 건물 입구 · 길가에 찍히는 것을 넉넉히 본다.
    static let maxDistance: CLLocationDistance = 200

    private static func normalized(_ text: String) -> String {
        text.lowercased().filter { !$0.isWhitespace && !$0.isPunctuation }
    }

    // MARK: - 나라마다 지도 앱

    /// 식당이 있는 곳 — 어느 지도 앱을 내밀지 정한다.
    enum Area: Equatable {
        /// 한국 — 카카오맵 · 네이버 지도. Google 지도는 한국 길찾기 · 가게 정보가 얇다.
        case korea
        /// 중국 본토 — 高德地图. Google 은 막혀 있다. 홍콩 · 마카오 · 대만은 여기가 아니다.
        case mainlandChina
        /// 그 밖 — Google 지도.
        case elsewhere
        /// 아직 모른다(찾는 중 · 실패) — 모두 보인다.
        case unknown

        init(countryCode: String?) {
            switch countryCode?.uppercased() {
            case "KR": self = .korea
            case "CN": self = .mainlandChina
            case nil: self = .unknown
            default: self = .elsewhere
            }
        }
    }

    /// 좌표가 어느 나라인지. 기기 지역이 아니라 **식당 자리**로 본다 — 서울에 사는 사람이 도쿄 식당을 저장하면 Google 지도다.
    static func area(of coordinate: CLLocationCoordinate2D) async -> Area {
        guard coordinate.isMappable else { return .unknown }
        let location = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)
        let placemarks = try? await CLGeocoder().reverseGeocodeLocation(location)
        return Area(countryCode: placemarks?.first?.isoCountryCode)
    }

    /// Google 지도 — 앱이 있으면 앱, 없으면 웹. 이름과 좌표를 같이 넘겨 그 자리의 그 가게가 뜨게 한다.
    static func openInGoogleMaps(name: String, address: String, coordinate: CLLocationCoordinate2D) {
        let query = [name, address].filter { !$0.isEmpty }.joined(separator: " ")
        var app = URLComponents(string: "comgooglemaps://")
        app?.queryItems = [URLQueryItem(name: "q", value: query),
                           URLQueryItem(name: "center", value: "\(coordinate.latitude),\(coordinate.longitude)")]
        var web = URLComponents(string: "https://www.google.com/maps/search/")
        web?.queryItems = [URLQueryItem(name: "api", value: "1"), URLQueryItem(name: "query", value: query)]
        ExternalLink.open(app: app?.url, orWeb: web?.url)
    }

    /// 高德地图 — 앱이 있으면 그 자리에 가게 이름으로 핀, 없으면 高德 웹 지도.
    ///
    /// 중국 본토에서 Apple 지도가 주는 좌표는 이미 GCJ-02(高德과 같은 좌표계)라 `dev=0`(바꾸지 않음)으로 넘긴다.
    static func openInAmap(name: String, coordinate: CLLocationCoordinate2D) {
        var app = URLComponents(string: "iosamap://viewMap")
        app?.queryItems = [URLQueryItem(name: "sourceApplication", value: "RestaurantMap"),
                           URLQueryItem(name: "poiname", value: name),
                           URLQueryItem(name: "lat", value: "\(coordinate.latitude)"),
                           URLQueryItem(name: "lon", value: "\(coordinate.longitude)"),
                           URLQueryItem(name: "dev", value: "0")]
        var web = URLComponents(string: "https://uri.amap.com/marker")
        web?.queryItems = [URLQueryItem(name: "position", value: "\(coordinate.longitude),\(coordinate.latitude)"),
                           URLQueryItem(name: "name", value: name),
                           URLQueryItem(name: "coordinate", value: "gaode")]
        ExternalLink.open(app: app?.url, orWeb: web?.url)
    }
}
