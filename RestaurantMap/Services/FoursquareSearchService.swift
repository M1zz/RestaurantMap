import Foundation
import MapKit
import OSLog

/// 한국 밖 검색 보강 — Apple 지도가 못 찾거나 결과가 적을 때만 Foursquare 에 묻는다.
/// 약관(종량제)에 맞춰 쓴다 — https://foursquare.com/legal/terms/apilicenseagreement
///   · 받은 장소 정보는 저장하지 않는다: 저장할 때는 `storable` 이 Apple 지도 것으로 바꾼다.
///   · 다른 데이터와 섞지 않는다: 결과는 Apple 결과와 따로 묶어 보인다.
///   · Foursquare 자료가 보이는 화면(결과 목록 · 지도)에는 'Powered by Foursquare' 를 단다.
/// 키는 레포에 두지 않는다. Config/Secrets.xcconfig → Info.plist (→ Config/App.xcconfig).
enum FoursquareSearchService {
    private static let logger = Logger(subsystem: "com.Ysoup.restaurantmap", category: "Foursquare")

    private static var apiKey: String {
        Bundle.main.object(forInfoDictionaryKey: "FOURSQUARE_SERVICE_KEY") as? String ?? ""
    }

    /// 키가 들어 있는 빌드에서만 쓴다.
    static var isAvailable: Bool { !apiKey.isEmpty }

    private struct Response: Decodable {
        struct Place: Decodable {
            struct Location: Decodable {
                let address: String?
                let locality: String?
                let region: String?
                let postcode: String?
                let country: String?
            }
            let name: String?
            let latitude: Double?
            let longitude: Double?
            let location: Location?
            let tel: String?
        }
        let results: [Place]
    }

    /// 이름으로 찾는다. `near` 가 있으면 그 둘레부터. 실패하면 빈 배열 — 보강일 뿐이라 오류를 띄우지 않는다.
    static func search(_ query: String, near: CLLocationCoordinate2D?) async -> [MKMapItem] {
        guard isAvailable, var parts = URLComponents(string: "https://places-api.foursquare.com/places/search") else { return [] }
        parts.queryItems = [
            URLQueryItem(name: "query", value: query),
            URLQueryItem(name: "limit", value: "15"),
            URLQueryItem(name: "fields", value: "fsq_place_id,name,latitude,longitude,location,tel"),
        ]
        if let near, near.isMappable {
            parts.queryItems?.append(URLQueryItem(name: "ll", value: "\(near.latitude),\(near.longitude)"))
        }
        guard let url = parts.url else { return [] }
        var request = URLRequest(url: url)
        request.timeoutInterval = 10
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("2025-06-17", forHTTPHeaderField: "X-Places-Api-Version")
        request.setValue("application/json", forHTTPHeaderField: "accept")
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else {
                logger.error("Foursquare 응답 \((response as? HTTPURLResponse)?.statusCode ?? 0)")
                return []
            }
            return try JSONDecoder().decode(Response.self, from: data).results.compactMap(item)
        } catch {
            logger.error("Foursquare 실패: \(error.localizedDescription)")
            return []
        }
    }

    /// 고른 Foursquare 결과를 저장할 수 있는 것으로 바꾼다.
    /// 종량제 약관은 장소 ID 말고는 저장(캐시)을 허락하지 않는다 — 이름 · 주소 · 좌표 · 전화는 남길 수 없다.
    /// 그래서 Apple 지도에서 같은 집(150m 안, 이름이 겹침)을 찾아 그것을 쓰고, 없으면 그 자리의 Apple 주소에
    /// 사용자가 친 검색어를 이름으로 붙인다. 어느 쪽이든 Foursquare 가 준 값은 남지 않는다.
    static func storable(_ item: MKMapItem, query: String) async -> MKMapItem {
        let spot = item.placemark.coordinate
        let here = CLLocation(latitude: spot.latitude, longitude: spot.longitude)
        let key = Self.key(item.name ?? query)

        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = item.name ?? query
        request.resultTypes = .pointOfInterest
        request.region = MKCoordinateRegion(center: spot, latitudinalMeters: 600, longitudinalMeters: 600)
        let candidates = (try? await MKLocalSearch(request: request).start().mapItems) ?? []
        let match = candidates
            .filter { ($0.placemark.location?.distance(from: here) ?? .infinity) < 150 }
            .filter { let other = Self.key($0.name ?? ""); return !other.isEmpty && (other.contains(key) || key.contains(other)) }
            .min { ($0.placemark.location?.distance(from: here) ?? 0) < ($1.placemark.location?.distance(from: here) ?? 0) }
        if let match { return match }

        let address = try? await CLGeocoder().reverseGeocodeLocation(here).first
        let fallback = MKMapItem(placemark: address.map(MKPlacemark.init(placemark:)) ?? MKPlacemark(coordinate: spot))
        fallback.name = query
        logger.info("Foursquare 결과를 Apple 지도에서 못 찾음 — 그 자리 주소 + 검색어로 저장")
        return fallback
    }

    /// 이름 견주기용: 소문자, 글자와 숫자만.
    private static func key(_ name: String) -> String {
        String(name.lowercased().unicodeScalars.filter(CharacterSet.alphanumerics.contains).map(Character.init))
    }

    private static func item(_ place: Response.Place) -> MKMapItem? {
        guard let name = place.name, !name.isEmpty, let lat = place.latitude, let lon = place.longitude else { return nil }
        let coordinate = CLLocationCoordinate2D(latitude: lat, longitude: lon)
        guard coordinate.isMappable else { return nil }
        var address: [String: Any] = [:]
        if let v = place.location?.address { address["Street"] = v }
        if let v = place.location?.locality { address["City"] = v }
        if let v = place.location?.region { address["State"] = v }
        if let v = place.location?.postcode { address["ZIP"] = v }
        if let v = place.location?.country { address["CountryCode"] = v }
        let item = MKMapItem(placemark: MKPlacemark(coordinate: coordinate, addressDictionary: address))
        item.name = name
        item.phoneNumber = place.tel
        return item
    }
}
