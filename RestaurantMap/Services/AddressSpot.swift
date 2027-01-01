//
//  AddressSpot.swift
//  인생 맛집
//
//  손으로 적은 주소로 핀 꽂을 자리를 찾는다.
//
//  애플의 주소 찾기는 한국 주소를 길까지만 알려 주고, 모르는 주소에는 엉뚱한 나라의 답을 주기도 한다
//  (2027-01 실측: "세종대로 110" → 900m 떨어진 세종대로, 없는 주소 → 사우디아라비아).
//  그래서 적은 글과 맞는 답만 믿고, 정확하지 않으면 그렇다고 알린다.
//

import CoreLocation

enum AddressSpot {
    /// 주소 찾기가 내놓은 답에서 판단에 쓰는 것만.
    struct Candidate {
        var coordinate: CLLocationCoordinate2D
        /// 길 이름, 없으면 동네 이름. 도시나 나라만 찾은 답에는 없다.
        var road: String?
        var number: String?
        var cities: [String]
    }

    struct Spot {
        /// 핀을 옮길 자리. nil 이면 있던 자리에 둔다.
        var coordinate: CLLocationCoordinate2D?
        /// 번지까지 찾았나. 아니면 핀을 확인해 달라고 알린다.
        var isExact: Bool
        static let unknown = Spot(coordinate: nil, isExact: false)
    }

    static func find(_ address: String, here: CLLocationCoordinate2D?) async -> Spot {
        let geocoder = CLGeocoder()
        // 연결이 느리면 저장을 오래 붙잡지 않는다
        let timeout = Task {
            try await Task.sleep(for: .seconds(4))
            geocoder.cancelGeocode()
        }
        defer { timeout.cancel() }
        guard let mark = try? await marks(geocoder, address, here: here).first,
              let coordinate = mark.location?.coordinate, coordinate.isMappable else { return .unknown }
        return judge(address, Candidate(
            coordinate: coordinate,
            road: mark.thoroughfare ?? mark.subLocality,
            number: mark.subThoroughfare,
            cities: [mark.locality, mark.subAdministrativeArea, mark.administrativeArea].compactMap { $0 }
        ), here: here)
    }

    private static func marks(_ geocoder: CLGeocoder, _ address: String, here: CLLocationCoordinate2D?) async throws -> [CLPlacemark] {
        let locale = locale(for: address)
        #if os(visionOS)
        guard let here else { return try await geocoder.geocodeAddressString(address) }
        return try await geocoder.geocodeAddressString(address, inRegionCenteredAt: here, inRegionRadius: 50_000, preferredLocale: locale)
        #else
        let region = here.map { CLCircularRegion(center: $0, radius: 50_000, identifier: "here") }
        return try await geocoder.geocodeAddressString(address, in: region, preferredLocale: locale)
        #endif
    }

    /// 답을 믿을지 가른다.
    static func judge(_ address: String, _ found: Candidate, here: CLLocationCoordinate2D?) -> Spot {
        // 도시나 나라만 맞은 답, 적은 글에 없는 길을 내놓은 답은 그 주소가 아니다
        guard let road = found.road, address.localizedStandardContains(road) else { return .unknown }

        let distance = here.map {
            CLLocation(latitude: $0.latitude, longitude: $0.longitude)
                .distance(from: CLLocation(latitude: found.coordinate.latitude, longitude: found.coordinate.longitude))
        }
        // 이름이 같은 길은 어디에나 있다. 먼 곳이면 도시 이름까지 적었을 때만 믿는다
        let namesCity = found.cities.contains { address.localizedStandardContains($0) || (isKorean($0) && address.contains($0.prefix(2))) }
        guard namesCity || (distance ?? .infinity) < 50_000 else { return .unknown }

        if let number = found.number, address.localizedStandardContains(number) {
            return Spot(coordinate: found.coordinate, isExact: true)
        }
        // 길까지만 찾았다. 그 길 근처에 있으면 지금 있는 자리가 더 정확하다
        if let distance, distance < 2_000 { return .unknown }
        return Spot(coordinate: found.coordinate, isExact: false)
    }

    /// 답의 길 이름을 적은 글과 견주려면 같은 말로 받아야 한다.
    private static func locale(for address: String) -> Locale? {
        if isKorean(address) { return Locale(identifier: "ko_KR") }
        return address.allSatisfy(\.isASCII) ? Locale(identifier: "en_US") : nil
    }

    private static func isKorean(_ text: String) -> Bool {
        text.unicodeScalars.contains { (0xAC00...0xD7A3).contains($0.value) }
    }
}
