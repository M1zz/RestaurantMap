import Foundation
import MapKit
import OSLog

/// 한국 밖 검색 보강 — Apple 지도가 못 찾거나 결과가 적을 때만 Foursquare 에 묻는다.
/// 약관상 받은 장소 정보는 캐시하지 않는다: 결과는 화면에 띄우고 버린다.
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
